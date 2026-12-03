-- =============================================================================
-- 0018_ajustes_reportes_y_registro.sql
--
-- 1. reporte_venta_producto, otra vez más rápido. La versión de 0017 seguía tardando ~10 s en
--    Supabase: dentro de la función, la base volvía a calcular app.empresa_actual() (que consulta
--    la tabla de usuarios) unas 35.000 veces al cruzar ventas y productos. Ahora la empresa, el
--    alcance (todos los puntos o el suyo) se averiguan una sola vez al empezar, y el cruce va
--    día → venta → producto por sus índices. Misma regla de quién ve qué (app.ve_punto).
-- 2. La encargada también llena el registro del día (decisión de Jacobo, 3 dic 2026; D-070).
-- =============================================================================

create or replace function app.reporte_venta_producto(p_desde date, p_hasta date)
returns table (mes text, punto_id uuid, producto_id uuid, producto text, cantidad bigint, valor bigint,
               descuento bigint, regalos bigint)
language plpgsql stable security definer set search_path = ''
as $$
declare
  v_empresa uuid := app.empresa_actual();
  v_todos   boolean := app.tiene_rol(array['dueno', 'encargada', 'finanzas', 'soporte', 'lider']);
  v_punto   uuid := case when app.tiene_rol(array['asesora', 'responsable_punto']) then app.punto_actual() end;
begin
  if v_empresa is null or (not v_todos and v_punto is null) then
    return;
  end if;
  return query
  with dias as (
    select j.id, j.fecha, j.punto_id
    from public.jornada j
    where j.empresa_id = v_empresa and j.fecha between p_desde and p_hasta
      and (v_todos or j.punto_id = v_punto)
  ), ventas as (
    select v.id, d.fecha, d.punto_id
    from dias d
    join public.venta v on v.jornada_id = d.id and not v.anulada
  )
  select to_char(x.fecha, 'YYYY-MM'), x.punto_id, dt.producto_id,
         coalesce(p.nombre, min(dt.texto_producto)),
         sum(dt.cantidad)::bigint, sum(dt.valor)::bigint, sum(dt.descuento)::bigint, sum(dt.regalos)::bigint
  from ventas x
  join public.venta_detalle dt on dt.venta_id = x.id
  left join public.archivo_importado a on a.id = dt.archivo_id
  left join public.producto p on p.id = dt.producto_id
  where dt.archivo_id is null or a.estado = 'cargado'
  group by 1, 2, 3, p.nombre, case when dt.producto_id is null then app.normalizar_texto(dt.texto_producto) end;
end;
$$;
revoke execute on function app.reporte_venta_producto(date, date) from public, anon;
grant execute on function app.reporte_venta_producto(date, date) to authenticated;


-- Quién llena el registro del día: dueño, encargada y lider en todos los puntos; el responsable,
-- solo en el suyo.
create or replace function app.registra_dia(p_punto uuid)
returns boolean
language sql stable security definer set search_path = ''
as $$
  select app.tiene_rol(array['dueno', 'encargada', 'lider'])
      or (app.rol_actual() = 'responsable_punto' and p_punto = app.punto_actual())
$$;
