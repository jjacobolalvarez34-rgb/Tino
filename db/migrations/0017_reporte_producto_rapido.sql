-- =============================================================================
-- 0017_reporte_producto_rapido.sql
-- reporte_venta_producto de 0016 tardaba más de 8 s con datos reales: al pasar por la vista con
-- RLS, la base revisaba el permiso de cada venta una vez por cada producto vendido (decenas de
-- miles de veces). Esta versión revisa el permiso una vez por día y punto (app.ve_punto, la
-- misma regla de venta_ver) y filtra por la empresa de quien consulta. Da lo mismo que antes.
-- =============================================================================

create or replace function app.reporte_venta_producto(p_desde date, p_hasta date)
returns table (mes text, punto_id uuid, producto_id uuid, producto text, cantidad bigint, valor bigint,
               descuento bigint, regalos bigint)
language sql stable security definer set search_path = ''
as $$
  select to_char(j.fecha, 'YYYY-MM'), j.punto_id, d.producto_id,
         coalesce(p.nombre, min(d.texto_producto)),
         sum(d.cantidad)::bigint, sum(d.valor)::bigint, sum(d.descuento)::bigint, sum(d.regalos)::bigint
  from public.jornada j
  join public.venta v on v.jornada_id = j.id and v.empresa_id = j.empresa_id and not v.anulada
  join public.venta_detalle d on d.venta_id = v.id and d.empresa_id = j.empresa_id
  left join public.archivo_importado a on a.id = d.archivo_id
  left join public.producto p on p.id = d.producto_id
  where j.empresa_id = app.empresa_actual()
    and j.fecha between p_desde and p_hasta
    and app.ve_punto(j.punto_id)
    and (d.archivo_id is null or a.estado = 'cargado')
  group by 1, 2, 3, p.nombre, case when d.producto_id is null then app.normalizar_texto(d.texto_producto) end
$$;
revoke execute on function app.reporte_venta_producto(date, date) from public, anon;
grant execute on function app.reporte_venta_producto(date, date) to authenticated;

create or replace function public.reporte_venta_producto(p_desde date, p_hasta date)
returns table (mes text, punto_id uuid, producto_id uuid, producto text, cantidad bigint, valor bigint,
               descuento bigint, regalos bigint)
language sql stable security invoker set search_path = ''
as $$ select * from app.reporte_venta_producto(p_desde, p_hasta) $$;
