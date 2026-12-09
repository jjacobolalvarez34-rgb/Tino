-- =============================================================================
-- 0023_roles_asignar_y_ver_como.sql
-- Roles configurables, pasos 4 y 5 (docs/ROLES.md):
--   * A cada usuario se le puede dar cualquier rol de su empresa (también los propios). El rol de
--     sistema (soporte) solo lo da soporte. usuario.rol (el texto viejo) ya no decide nada: queda por
--     compatibilidad y se mantiene en el rol equivalente cuando lo hay.
--   * «Ver como»: quien tiene el permiso ver_como mira Tino con los permisos (y el punto) de otro rol,
--     sin poder guardar nada. La web lo pide con el encabezado x-tino-ver-como (id del rol) y, si quiere
--     mirar un solo punto, x-tino-ver-punto. Cada vez queda en la tabla ver_como (y en la auditoría).
--     Mientras se mira como otro rol, cualquier escritura en una tabla con auditoría se rechaza (todas
--     las tablas de datos la tienen).
-- =============================================================================

-- 1. Dar un rol propio: el trigger de 0020 respeta un rol_id puesto a propósito.
create or replace function app.usuario_rol_sincronizar()
returns trigger language plpgsql security definer set search_path = ''
as $$
declare
  v_sistema boolean;
  v_equivale text;
begin
  if tg_op = 'INSERT' and new.rol_id is null then
    select id into new.rol_id from public.rol where empresa_id = new.empresa_id and equivale = new.rol;
  elsif tg_op = 'UPDATE' and new.rol is distinct from old.rol and new.rol_id is not distinct from old.rol_id then
    select id into new.rol_id from public.rol where empresa_id = new.empresa_id and equivale = new.rol;
  end if;
  if new.rol_id is null then
    select id into new.rol_id from public.rol where empresa_id = new.empresa_id and equivale = new.rol;
  end if;
  -- El rol de sistema (soporte de Tino) solo lo da soporte (o la base, sin sesión).
  select sistema into v_sistema from public.rol where id = new.rol_id;
  if coalesce(v_sistema, false) and auth.uid() is not null and not app.es_soporte()
     and (tg_op = 'INSERT' or new.rol_id is distinct from old.rol_id) then
    raise exception 'Solo soporte da el rol de soporte' using errcode = '42501';
  end if;
  -- El texto viejo sigue al rol cuando el rol tiene equivalente (si no, se deja: la base lo revisa).
  if new.rol_id is not null then
    select equivale into v_equivale from public.rol where id = new.rol_id;
    if v_equivale is not null then
      new.rol := v_equivale;
    end if;
  end if;
  return new;
end;
$$;

-- 2. Ver como
create table public.ver_como (
  id          uuid primary key default gen_random_uuid(),
  empresa_id  uuid not null references public.empresa (id),
  usuario_id  uuid not null references public.usuario (id),
  rol_id      uuid not null,
  punto_id    uuid,
  creado_en   timestamptz not null default now(),
  foreign key (empresa_id, rol_id) references public.rol (empresa_id, id)
);
create index ver_como_empresa_idx on public.ver_como (empresa_id, creado_en desc);
alter table public.ver_como enable row level security;
revoke insert, update, truncate on public.ver_como from anon, authenticated;

-- ¿Tiene quien consulta este permiso por su propio rol? (sin mirar como nadie)
create or replace function app.tiene_permiso_propio(p_permiso text)
returns boolean language sql stable security definer set search_path = ''
as $$
  select exists (
    select 1 from public.usuario u
    join public.rol r on r.id = u.rol_id and r.activo
    join public.rol_permiso rp on rp.rol_id = r.id and rp.activo and rp.permiso = p_permiso
    where u.id = auth.uid() and u.activo
  )
$$;

-- El rol que se está mirando, si el encabezado lo pide y quien consulta tiene ver_como. El rol tiene
-- que ser de su empresa; el de sistema solo lo mira soporte.
create or replace function app.ver_como_rol()
returns uuid language plpgsql stable security definer set search_path = ''
as $$
declare
  v_texto text;
  v_rol uuid;
begin
  v_texto := nullif(current_setting('request.headers', true), '')::json ->> 'x-tino-ver-como';
  if v_texto is null or v_texto !~ '^[0-9a-f-]{36}$' then
    return null;
  end if;
  if not app.tiene_permiso_propio('ver_como') then
    return null;
  end if;
  select r.id into v_rol from public.rol r
  where r.id = v_texto::uuid and r.empresa_id = app.empresa_actual() and r.activo
    and (not r.sistema or app.es_soporte());
  return v_rol;
end;
$$;

create or replace function app.ver_como_punto()
returns uuid language plpgsql stable security definer set search_path = ''
as $$
declare
  v_texto text := nullif(current_setting('request.headers', true), '')::json ->> 'x-tino-ver-punto';
begin
  if v_texto is null or v_texto !~ '^[0-9a-f-]{36}$' then
    return null;
  end if;
  return (select id from public.punto_venta where id = v_texto::uuid and empresa_id = app.empresa_actual());
end;
$$;

-- El rol que cuenta: el que se mira, o el propio.
create or replace function app.rol_efectivo()
returns uuid language sql stable security definer set search_path = ''
as $$ select coalesce(app.ver_como_rol(), (select u.rol_id from public.usuario u where u.id = auth.uid() and u.activo)) $$;

create or replace function app.tiene_permiso(p_permiso text)
returns boolean language sql stable security definer set search_path = ''
as $$
  select exists (
    select 1 from public.rol r
    join public.rol_permiso rp on rp.rol_id = r.id and rp.activo and rp.permiso = p_permiso
    where r.id = app.rol_efectivo() and r.activo
  ) and exists (select 1 from public.usuario u where u.id = auth.uid() and u.activo)
$$;

create or replace function app.mis_permisos()
returns text[] language sql stable security definer set search_path = ''
as $$
  select coalesce(array_agg(rp.permiso order by rp.permiso), '{}')
  from public.rol r
  join public.rol_permiso rp on rp.rol_id = r.id and rp.activo
  where r.id = app.rol_efectivo() and r.activo
    and exists (select 1 from public.usuario u where u.id = auth.uid() and u.activo)
$$;

-- Mirando como otro rol: el punto es el que se pidió (vacío = todos).
create or replace function app.mi_punto()
returns uuid language sql stable security definer set search_path = ''
as $$
  select case when app.ver_como_rol() is not null then app.ver_como_punto()
              else (select u.punto_id from public.usuario u where u.id = auth.uid() and u.activo) end
$$;

-- Mirando como otro rol no se guarda nada: toda tabla de datos tiene el trigger de auditoría.
do $$
declare
  v_def text;
  v_nueva text;
begin
  select pg_get_functiondef('app.registrar_auditoria()'::regprocedure) into v_def;
  v_nueva := regexp_replace(v_def, '\nbegin\s*\n',
    E'\nbegin\n  if app.ver_como_rol() is not null then\n    raise exception ''Está viendo Tino como otro rol: no se guarda nada'' using errcode = ''42501'';\n  end if;\n', '');
  if v_nueva = v_def then
    raise exception 'No se pudo poner el freno de «ver como» en la auditoría';
  end if;
  execute v_nueva;
end $$;

-- Empezar a mirar como otro rol: deja la constancia. Lo llama la web antes de mandar el encabezado.
create or replace function app.empezar_ver_como(p_rol uuid, p_punto uuid default null)
returns text
language plpgsql security definer set search_path = ''
as $$
declare
  v_nombre text;
begin
  if not app.tiene_permiso_propio('ver_como') then
    raise exception 'Su usuario no puede ver Tino como otro rol' using errcode = '42501';
  end if;
  select nombre into v_nombre from public.rol
  where id = p_rol and empresa_id = app.empresa_actual() and activo and (not sistema or app.es_soporte());
  if v_nombre is null then
    raise exception 'No se encontró ese rol' using errcode = 'P0002';
  end if;
  if p_punto is not null and not exists (select 1 from public.punto_venta where id = p_punto and empresa_id = app.empresa_actual()) then
    raise exception 'No se encontró ese punto' using errcode = 'P0002';
  end if;
  insert into public.ver_como (empresa_id, usuario_id, rol_id, punto_id) values (app.empresa_actual(), auth.uid(), p_rol, p_punto);
  return v_nombre;
end;
$$;
revoke execute on function app.empezar_ver_como(uuid, uuid) from public, anon;
grant execute on function app.empezar_ver_como(uuid, uuid) to authenticated;
create or replace function public.empezar_ver_como(p_rol uuid, p_punto uuid default null)
returns text language sql security invoker set search_path = '' as $$ select app.empezar_ver_como(p_rol, p_punto) $$;

create policy ver_como_ver on public.ver_como for select to authenticated
  using (empresa_id = app.empresa_actual() and app.tiene_permiso('ver_auditoria'));
create trigger ver_como_auditoria after insert or update or delete on public.ver_como
  for each row execute function app.registrar_auditoria();

grant execute on function app.tiene_permiso_propio(text), app.ver_como_rol(), app.ver_como_punto(), app.rol_efectivo()
  to authenticated;
