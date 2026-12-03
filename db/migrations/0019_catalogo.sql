-- =============================================================================
-- 0019_catalogo.sql
-- Catálogo de productos con secciones (docs/PLAN_APP_MOVIL.md §4, va en Configuración).
--
--   * Secciones por empresa (nombre, orden, activa). Cada producto tiene su sección y su orden
--     dentro de ella. La categoría de texto de hoy se vuelve sección (sin perder nada).
--   * Precio con vigencia: ya existía precio_producto (0001). cambiar_precio cierra el vigente con
--     la fecha del cambio y abre el nuevo; las ventas viejas guardan su propio precio y no cambian.
--   * En qué puntos se vende cada producto, con vigencia. Un producto sin ninguna fila aquí se
--     vende en todos los puntos (así nadie tiene que marcar los 11 puntos de cada producto).
--   * Nada se borra: secciones y productos se desactivan; las asignaciones a punto se cierran.
--   * Lo editan dueño, encargada y soporte, como el resto de maestros (con roles configurables,
--     el permiso «editar productos», docs/ROLES.md).
-- =============================================================================

-- 1. Secciones
create table public.seccion_producto (
  id          uuid primary key default gen_random_uuid(),
  empresa_id  uuid not null references public.empresa (id),
  nombre      text not null check (length(trim(nombre)) > 0),
  orden       int not null default 0,
  activa      boolean not null default true,
  creado_en   timestamptz not null default now(),
  unique (empresa_id, id),
  unique (empresa_id, nombre)
);
create index seccion_producto_empresa_idx on public.seccion_producto (empresa_id, orden);

alter table public.producto
  add column seccion_id uuid,
  add column orden int not null default 0,
  add constraint producto_seccion_fk foreign key (empresa_id, seccion_id) references public.seccion_producto (empresa_id, id);
create index producto_seccion_idx on public.producto (empresa_id, seccion_id, orden);

-- La categoría de texto pasa a ser sección.
insert into public.seccion_producto (empresa_id, nombre)
select distinct empresa_id, trim(categoria) from public.producto where length(trim(coalesce(categoria, ''))) > 0
on conflict (empresa_id, nombre) do nothing;
update public.producto p set seccion_id = s.id
from public.seccion_producto s
where s.empresa_id = p.empresa_id and s.nombre = trim(p.categoria) and p.seccion_id is null;

-- 2. En qué puntos se vende cada producto
create table public.producto_punto (
  id           uuid primary key default gen_random_uuid(),
  empresa_id   uuid not null references public.empresa (id),
  producto_id  uuid not null,
  punto_id     uuid not null,
  desde        date not null default app.hoy(),
  hasta        date,
  nota         text,
  creado_en    timestamptz not null default now(),
  check (hasta is null or hasta >= desde),
  foreign key (empresa_id, producto_id) references public.producto (empresa_id, id),
  foreign key (empresa_id, punto_id) references public.punto_venta (empresa_id, id),
  constraint producto_punto_sin_cruces exclude using gist (
    empresa_id with =, producto_id with =, punto_id with =, (daterange(desde, hasta, '[]')) with &&
  )
);
create index producto_punto_empresa_idx on public.producto_punto (empresa_id, punto_id);

-- 3. Permisos: leen todos los de la empresa; editan dueño, encargada y soporte.
do $$
declare
  t text;
begin
  foreach t in array array['seccion_producto', 'producto_punto'] loop
    execute format('alter table public.%I enable row level security', t);
    execute format($p$create policy %1$s_ver on public.%1$I for select to authenticated
                     using (empresa_id = app.empresa_actual())$p$, t);
    execute format($p$create policy %1$s_crear on public.%1$I for insert to authenticated
                     with check (empresa_id = app.empresa_actual() and app.tiene_rol(array['dueno', 'encargada', 'soporte']))$p$, t);
    execute format($p$create policy %1$s_cambiar on public.%1$I for update to authenticated
                     using (empresa_id = app.empresa_actual() and app.tiene_rol(array['dueno', 'encargada', 'soporte']))
                     with check (empresa_id = app.empresa_actual())$p$, t);
    execute format('create trigger %1$s_auditoria after insert or update or delete on public.%1$I
                    for each row execute function app.registrar_auditoria()', t);
    execute format('revoke truncate on public.%I from anon, authenticated', t);
  end loop;
end $$;
revoke update on public.seccion_producto from anon, authenticated;
grant update (nombre, orden, activa) on public.seccion_producto to authenticated;
revoke update on public.producto_punto from anon, authenticated;
grant update (hasta, nota) on public.producto_punto to authenticated;

-- 4. Cambiar el precio: el vigente se cierra el día antes y el nuevo empieza en p_desde.
create or replace function app.cambiar_precio(p_producto uuid, p_precio bigint, p_desde date)
returns void
language plpgsql security definer set search_path = ''
as $$
declare
  v_empresa uuid := app.empresa_actual();
begin
  if v_empresa is null or not app.tiene_rol(array['dueno', 'encargada', 'soporte']) then
    raise exception 'Su usuario no puede cambiar precios' using errcode = '42501';
  end if;
  if not exists (select 1 from public.producto where id = p_producto and empresa_id = v_empresa) then
    raise exception 'No se encontró ese producto' using errcode = 'P0002';
  end if;
  if p_precio is null or p_precio < 0 or p_desde is null then
    raise exception 'El precio tiene que ser un valor en pesos, 0 o más, con su fecha' using errcode = '22023';
  end if;
  if exists (select 1 from public.precio_producto where producto_id = p_producto and tipo_venta_id is null
             and vigente_desde >= p_desde) then
    raise exception 'Ya hay un precio que empieza ese día o después; elija una fecha posterior' using errcode = '23P01';
  end if;
  update public.precio_producto set vigente_hasta = p_desde - 1
  where producto_id = p_producto and empresa_id = v_empresa and tipo_venta_id is null
    and vigente_desde < p_desde and (vigente_hasta is null or vigente_hasta >= p_desde);
  insert into public.precio_producto (empresa_id, producto_id, precio, vigente_desde)
  values (v_empresa, p_producto, p_precio, p_desde);
end;
$$;
revoke execute on function app.cambiar_precio(uuid, bigint, date) from public, anon;
grant execute on function app.cambiar_precio(uuid, bigint, date) to authenticated;
create or replace function public.cambiar_precio(p_producto uuid, p_precio bigint, p_desde date)
returns void language sql security invoker set search_path = '' as $$ select app.cambiar_precio(p_producto, p_precio, p_desde) $$;

-- 5. El catálogo como lo ve la pantalla: sección, orden, precio de hoy y puntos (vacío = todos).
create view public.v_catalogo with (security_invoker = true) as
select p.id, p.empresa_id, p.codigo, p.codigo_siigo, p.nombre, p.activo, p.orden, p.seccion_id,
       s.nombre as seccion, s.orden as seccion_orden, s.activa as seccion_activa,
       (select pp.precio from public.precio_producto pp
        where pp.producto_id = p.id and pp.tipo_venta_id is null and pp.vigente_desde <= app.hoy()
          and (pp.vigente_hasta is null or pp.vigente_hasta >= app.hoy())
        order by pp.vigente_desde desc limit 1) as precio,
       coalesce((select array_agg(x.punto_id) from public.producto_punto x
                 where x.producto_id = p.id and x.desde <= app.hoy() and (x.hasta is null or x.hasta >= app.hoy())),
                '{}') as puntos
from public.producto p
left join public.seccion_producto s on s.id = p.seccion_id;
