-- =============================================================================
-- 0020_roles_base.sql
-- Roles configurables, paso 1 de docs/ROLES.md (D-066, aprobado en D-070): las tablas y la
-- equivalencia. **Nadie ve ni puede nada distinto después de esta migración**: las políticas de hoy
-- siguen usando los roles fijos; el paso 2 (0021) las pasa a permisos, probando celda por celda.
--
--   * permiso: la lista fija de Tino (global, solo lectura).
--   * rol: los roles de cada empresa, un paquete de permisos con nombre. Cada empresa arranca con un
--     rol por cada rol fijo de hoy (equivale = el rol fijo), con exactamente sus permisos.
--   * rol_permiso: qué permisos tiene cada rol. Se quitan desactivando (nada se borra).
--   * usuario.rol_id: el rol de cada usuario. Un trigger lo mantiene igual a usuario.rol mientras
--     dure la migración. El alcance por puntos sigue siendo usuario.punto_id (vacío = todos).
--   * El rol de soporte (sistema) no lo ve ni lo edita el cliente.
--   * Siempre queda al menos un usuario activo con «gestionar_usuarios».
-- =============================================================================

-- 1. Permisos fijos de Tino
create table public.permiso (
  codigo  text primary key check (codigo ~ '^[a-z_]+$'),
  nombre  text not null,
  grupo   text not null,
  orden   int not null
);
alter table public.permiso enable row level security;
create policy permiso_ver on public.permiso for select to authenticated using (true);
revoke insert, update, truncate on public.permiso from anon, authenticated;  -- sin política de borrado: no se borra

insert into public.permiso (codigo, nombre, grupo, orden) values
  ('ver_ventas', 'Ver ventas, metas y ranking', 'Ventas', 10),
  ('poner_metas', 'Poner metas', 'Ventas', 11),
  ('ver_caja', 'Ver la caja de cada día', 'Caja', 20),
  ('registrar_caja', 'Registrar lo del día en caja', 'Caja', 21),
  ('cerrar_dia', 'Cerrar el día', 'Caja', 22),
  ('desbloquear_dia', 'Desbloquear un día cerrado (con nota)', 'Caja', 23),
  ('ver_conciliacion', 'Ver conciliación, transferencias y descuadres', 'Caja', 24),
  ('confirmar_conciliacion', 'Confirmar o rechazar conciliaciones y causas', 'Caja', 25),
  ('subir_archivos', 'Subir archivos y resolver nombres y productos', 'Caja', 26),
  ('facturar', 'Facturar en el programa de facturación', 'Caja', 27),
  ('ver_acompanamiento', 'Ver observaciones, evaluaciones y compromisos', 'Equipo', 30),
  ('registrar_acompanamiento', 'Registrar observaciones, compromisos, evaluaciones y sesiones', 'Equipo', 31),
  ('registrar_dia', 'Llenar el registro del día', 'Equipo', 32),
  ('cambiar_paso', 'Cambiar el paso del ciclo de formación', 'Equipo', 33),
  ('gestionar_personas', 'Crear y editar personas y asignarlas a puntos', 'Equipo', 34),
  ('ajustes_equipo', 'Ajustes de Equipo (catálogo, indicadores, etapas, umbrales)', 'Equipo', 35),
  ('editar_productos', 'Editar productos, secciones y precios', 'Configuración', 40),
  ('ajustes_empresa', 'Configuración de la empresa y puntos', 'Configuración', 41),
  ('ver_usuarios', 'Ver la lista de usuarios', 'Configuración', 42),
  ('gestionar_usuarios', 'Crear usuarios, darles rol y alcance, desactivarlos', 'Configuración', 43),
  ('gestionar_roles', 'Crear y cambiar roles y sus permisos', 'Configuración', 44),
  ('ver_auditoria', 'Ver la auditoría', 'Configuración', 45),
  ('ver_como', 'Mirar Tino como otro rol, sin guardar', 'Configuración', 46);

-- 2. Roles de cada empresa
create table public.rol (
  id           uuid primary key default gen_random_uuid(),
  empresa_id   uuid not null references public.empresa (id),
  nombre       text not null check (length(trim(nombre)) > 0),
  descripcion  text,
  equivale     text check (equivale in ('dueno', 'encargada', 'finanzas', 'asesora', 'soporte', 'lider', 'responsable_punto')),
  sistema      boolean not null default false,
  activo       boolean not null default true,
  creado_en    timestamptz not null default now(),
  unique (empresa_id, id),
  unique (empresa_id, nombre)
);
create index rol_empresa_idx on public.rol (empresa_id);
create unique index rol_equivale_unico on public.rol (empresa_id, equivale) where equivale is not null;

create table public.rol_permiso (
  id          uuid primary key default gen_random_uuid(),
  empresa_id  uuid not null references public.empresa (id),
  rol_id      uuid not null,
  permiso     text not null references public.permiso (codigo),
  activo      boolean not null default true,
  creado_en   timestamptz not null default now(),
  unique (rol_id, permiso),
  foreign key (empresa_id, rol_id) references public.rol (empresa_id, id)
);
create index rol_permiso_empresa_idx on public.rol_permiso (empresa_id, rol_id);

alter table public.usuario
  add column rol_id uuid,
  add constraint usuario_rol_fk foreign key (empresa_id, rol_id) references public.rol (empresa_id, id);
create index usuario_rol_idx on public.usuario (empresa_id, rol_id);

-- 3. Los roles de arranque de una empresa: uno por rol fijo, con sus permisos de hoy (docs/ROLES.md).
create or replace function app.crear_roles_base(p_empresa uuid)
returns void
language plpgsql security definer set search_path = ''
as $$
declare
  r record;
  v_rol uuid;
begin
  for r in select * from (values
    ('dueno', 'Gerencia', false, array['ver_ventas','poner_metas','ver_caja','registrar_caja','cerrar_dia','desbloquear_dia',
      'ver_conciliacion','confirmar_conciliacion','subir_archivos','facturar','ver_acompanamiento','registrar_acompanamiento',
      'registrar_dia','cambiar_paso','gestionar_personas','ajustes_equipo','editar_productos','ajustes_empresa','ver_usuarios',
      'gestionar_usuarios','gestionar_roles','ver_auditoria','ver_como']),
    ('encargada', 'Encargada', false, array['ver_ventas','poner_metas','ver_caja','registrar_caja','cerrar_dia','desbloquear_dia',
      'ver_conciliacion','confirmar_conciliacion','subir_archivos','ver_acompanamiento','registrar_acompanamiento','registrar_dia',
      'cambiar_paso','gestionar_personas','ajustes_equipo','editar_productos','ver_usuarios']),
    ('finanzas', 'Finanzas', false, array['ver_ventas','ver_caja','registrar_caja','ver_conciliacion','confirmar_conciliacion','subir_archivos']),
    ('lider', 'Coordinación', false, array['ver_ventas','poner_metas','ver_acompanamiento','registrar_acompanamiento','registrar_dia',
      'cambiar_paso','gestionar_personas','ajustes_equipo']),
    ('responsable_punto', 'Responsable de punto', false, array['ver_ventas','ver_caja','cerrar_dia','ver_acompanamiento',
      'registrar_acompanamiento','registrar_dia','cambiar_paso']),
    ('asesora', 'Asesora', false, array['ver_ventas','ver_caja','registrar_caja','cerrar_dia']),
    ('soporte', 'Soporte de Tino', true, array['ver_ventas','poner_metas','ver_caja','registrar_caja','ver_conciliacion',
      'confirmar_conciliacion','subir_archivos','ver_acompanamiento','registrar_acompanamiento','cambiar_paso','gestionar_personas',
      'ajustes_equipo','editar_productos','ajustes_empresa','ver_usuarios','gestionar_usuarios','gestionar_roles','ver_auditoria','ver_como'])
  ) as t (equivale, nombre, sistema, permisos)
  loop
    insert into public.rol (empresa_id, nombre, equivale, sistema)
    values (p_empresa, r.nombre, r.equivale, r.sistema)
    on conflict (empresa_id, equivale) where equivale is not null do nothing;
    select id into v_rol from public.rol where empresa_id = p_empresa and equivale = r.equivale;
    insert into public.rol_permiso (empresa_id, rol_id, permiso)
    select p_empresa, v_rol, x from unnest(r.permisos) as x
    on conflict (rol_id, permiso) do nothing;
  end loop;
end;
$$;
revoke execute on function app.crear_roles_base(uuid) from public, anon, authenticated;

create or replace function app.roles_empresa_nueva()
returns trigger language plpgsql security definer set search_path = ''
as $$ begin perform app.crear_roles_base(new.id); return new; end; $$;
create trigger empresa_roles_base after insert on public.empresa
  for each row execute function app.roles_empresa_nueva();

do $$ begin perform app.crear_roles_base(id) from public.empresa; end $$;
update public.usuario u set rol_id = r.id
from public.rol r where r.empresa_id = u.empresa_id and r.equivale = u.rol and u.rol_id is null;

-- Mientras dure la migración, usuario.rol_id sigue a usuario.rol (el rol fijo manda).
create or replace function app.usuario_rol_sincronizar()
returns trigger language plpgsql security definer set search_path = ''
as $$
begin
  if tg_op = 'INSERT' or new.rol is distinct from old.rol or new.rol_id is null then
    select id into new.rol_id from public.rol where empresa_id = new.empresa_id and equivale = new.rol;
  end if;
  return new;
end;
$$;
create trigger usuario_rol_sincronizar before insert or update of rol, rol_id on public.usuario
  for each row execute function app.usuario_rol_sincronizar();

-- 4. ¿Tiene quien consulta este permiso? (Lo usarán las políticas desde 0021.)
create or replace function app.tiene_permiso(p_permiso text)
returns boolean
language sql stable security definer set search_path = ''
as $$
  select exists (
    select 1 from public.usuario u
    join public.rol r on r.id = u.rol_id and r.activo
    join public.rol_permiso rp on rp.rol_id = r.id and rp.activo and rp.permiso = p_permiso
    where u.id = auth.uid() and u.activo
  )
$$;
grant execute on function app.tiene_permiso(text) to authenticated;

-- Los permisos de quien consulta, para la pantalla (esconder botones; la base revisa igual).
create or replace function app.mis_permisos()
returns text[]
language sql stable security definer set search_path = ''
as $$
  select coalesce(array_agg(rp.permiso order by rp.permiso), '{}')
  from public.usuario u
  join public.rol r on r.id = u.rol_id and r.activo
  join public.rol_permiso rp on rp.rol_id = r.id and rp.activo
  where u.id = auth.uid() and u.activo
$$;
grant execute on function app.mis_permisos() to authenticated;
create or replace function public.mis_permisos()
returns text[] language sql stable security invoker set search_path = '' as $$ select app.mis_permisos() $$;

-- 5. Permisos sobre las tablas: la empresa ve sus roles (el de soporte, solo soporte); los cambian
-- dueño y soporte (en 0021, quien tenga «gestionar_roles»).
alter table public.rol enable row level security;
create policy rol_ver on public.rol for select to authenticated
  using (empresa_id = app.empresa_actual() and (not sistema or app.rol_actual() = 'soporte'));
create policy rol_crear on public.rol for insert to authenticated
  with check (empresa_id = app.empresa_actual() and not sistema and equivale is null and app.tiene_rol(array['dueno', 'soporte']));
create policy rol_cambiar on public.rol for update to authenticated
  using (empresa_id = app.empresa_actual() and not sistema and app.tiene_rol(array['dueno', 'soporte']))
  with check (empresa_id = app.empresa_actual() and not sistema);
revoke update on public.rol from anon, authenticated;
grant update (nombre, descripcion, activo) on public.rol to authenticated;

alter table public.rol_permiso enable row level security;
create policy rol_permiso_ver on public.rol_permiso for select to authenticated
  using (empresa_id = app.empresa_actual() and exists (select 1 from public.rol r where r.id = rol_id));
create policy rol_permiso_crear on public.rol_permiso for insert to authenticated
  with check (empresa_id = app.empresa_actual() and app.tiene_rol(array['dueno', 'soporte'])
              and exists (select 1 from public.rol r where r.id = rol_id and not r.sistema));
create policy rol_permiso_cambiar on public.rol_permiso for update to authenticated
  using (empresa_id = app.empresa_actual() and app.tiene_rol(array['dueno', 'soporte'])
         and exists (select 1 from public.rol r where r.id = rol_id and not r.sistema))
  with check (empresa_id = app.empresa_actual());
revoke update on public.rol_permiso from anon, authenticated;
grant update (activo) on public.rol_permiso to authenticated;

do $$
declare t text;
begin
  foreach t in array array['rol', 'rol_permiso'] loop
    execute format('create trigger %1$s_auditoria after insert or update or delete on public.%1$I
                    for each row execute function app.registrar_auditoria()', t);
    execute format('revoke truncate on public.%I from anon, authenticated', t);
  end loop;
end $$;

-- 6. Siempre queda alguien que administre usuarios (sin contar soporte).
create or replace function app.queda_quien_administre(p_empresa uuid)
returns boolean
language sql stable security definer set search_path = ''
as $$
  select exists (
    select 1 from public.usuario u
    join public.rol r on r.id = u.rol_id and r.activo and not r.sistema
    join public.rol_permiso rp on rp.rol_id = r.id and rp.activo and rp.permiso = 'gestionar_usuarios'
    where u.empresa_id = p_empresa and u.activo
  )
$$;

create or replace function app.revisar_ultimo_administrador()
returns trigger language plpgsql security definer set search_path = ''
as $$
begin
  if not app.queda_quien_administre(new.empresa_id)
     and (tg_table_name <> 'usuario'
          or exists (select 1 from public.rol r join public.rol_permiso rp on rp.rol_id = r.id
                     where r.id = old.rol_id and rp.permiso = 'gestionar_usuarios' and rp.activo and r.activo and not r.sistema)) then
    raise exception 'Tiene que quedar al menos una persona que administre usuarios' using errcode = '23514';
  end if;
  return new;
end;
$$;
create constraint trigger rol_permiso_ultimo_admin after update on public.rol_permiso
  deferrable initially immediate for each row execute function app.revisar_ultimo_administrador();
create constraint trigger rol_ultimo_admin after update on public.rol
  deferrable initially immediate for each row execute function app.revisar_ultimo_administrador();
create constraint trigger usuario_ultimo_admin after update of activo, rol, rol_id on public.usuario
  deferrable initially immediate for each row execute function app.revisar_ultimo_administrador();
