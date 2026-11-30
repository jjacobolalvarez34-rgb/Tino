-- =============================================================================
-- 0016_reportes.sql
-- Reportes de administración (docs/MAPA.md): venta por producto y punto, comisiones y
-- retenciones de los datáfonos, y el recopilado del cuadre de caja por punto y día.
--
--   * Las retenciones de Bold y Redeban se guardan desglosadas (retefuente, reteIVA, reteICA),
--     tal como vienen en la liquidación. Tino no calcula impuestos: los copia. Lo cargado antes
--     de esta migración queda solo con el total (sin desglose) hasta que se vuelva a cargar.
--   * Los reportes son funciones que corren con los permisos de quien consulta (RLS) y suman
--     en la base: la pantalla recibe una fila por mes, punto y producto, no miles de filas.
--   * Solo cuenta lo vigente: el último archivo cargado de cada día (vistas v_*_vigente).
-- =============================================================================


-- -----------------------------------------------------------------------------
-- 1. Retenciones desglosadas
-- -----------------------------------------------------------------------------

alter table public.movimiento_externo
  add column retefuente bigint,
  add column reteiva bigint,
  add column reteica bigint,
  add constraint movimiento_externo_retenciones_desglose
    check (retefuente is null or reteiva is null or reteica is null
           or retenciones = retefuente + reteiva + reteica);

create or replace view public.v_movimiento_vigente with (security_invoker = true) as
select m.id, m.empresa_id, m.archivo_id, m.fila_origen, m.fuente, m.tipo, m.fecha, m.hora, m.fecha_canje,
       m.punto_id, m.terminal_id, m.cuenta_id, m.referencia, m.descripcion, m.franquicia, m.tipo_tarjeta,
       m.bruto, m.comision, m.retenciones, m.prestamo, m.neto, m.nota, m.creado_en, m.etiqueta,
       m.retefuente, m.reteiva, m.reteica
from public.movimiento_externo m
join public.archivo_importado a on a.id = m.archivo_id and a.estado = 'cargado';

-- Pone el desglose que trae p -> 'movimientos' en las filas de ese archivo. Solo para un archivo
-- de la empresa de quien llama (lo acaba de crear importar_archivo en la misma transacción).
create or replace function app.desglosar_retenciones(p_archivo uuid, p jsonb)
returns void
language plpgsql security definer set search_path = ''
as $$
begin
  if not exists (select 1 from public.archivo_importado
                 where id = p_archivo and empresa_id = app.empresa_actual()) then
    raise exception 'No se encontró ese archivo' using errcode = 'P0002';
  end if;
  update public.movimiento_externo m
  set retefuente = x.retefuente, reteiva = x.reteiva, reteica = x.reteica
  from jsonb_to_recordset(coalesce(p -> 'movimientos', '[]'::jsonb))
       as x(fila_origen int, retefuente bigint, reteiva bigint, reteica bigint)
  where m.archivo_id = p_archivo and m.fila_origen = x.fila_origen
    and (x.retefuente is not null or x.reteiva is not null or x.reteica is not null)
    -- Solo la primera vez: lo que trajo la liquidación no se reescribe después.
    and m.retefuente is null and m.reteiva is null and m.reteica is null;
end;
$$;
revoke execute on function app.desglosar_retenciones(uuid, jsonb) from public, anon;
grant execute on function app.desglosar_retenciones(uuid, jsonb) to authenticated;

-- importar_archivo: la versión de 0011 pasa a app y esta la envuelve. Todo lo demás es igual.
alter function public.importar_archivo(jsonb) rename to importar_archivo_0011;
alter function public.importar_archivo_0011(jsonb) set schema app;
revoke execute on function app.importar_archivo_0011(jsonb) from public;
grant execute on function app.importar_archivo_0011(jsonb) to authenticated;

create or replace function public.importar_archivo(p jsonb)
returns uuid
language plpgsql security invoker set search_path = ''
as $$
declare
  v_archivo uuid := app.importar_archivo_0011(p);
begin
  perform app.desglosar_retenciones(v_archivo, p);
  return v_archivo;
end;
$$;


-- -----------------------------------------------------------------------------
-- 2. Venta por producto y punto, por mes
-- Los productos sin reconocer salen con el nombre que trae el reporte.
-- -----------------------------------------------------------------------------

create or replace function public.reporte_venta_producto(p_desde date, p_hasta date)
returns table (mes text, punto_id uuid, producto_id uuid, producto text, cantidad bigint, valor bigint,
               descuento bigint, regalos bigint)
language sql stable security invoker set search_path = ''
as $$
  select to_char(d.fecha, 'YYYY-MM'), d.punto_id, d.producto_id,
         coalesce(p.nombre, min(d.texto_producto)),
         sum(d.cantidad)::bigint, sum(d.valor)::bigint, sum(d.descuento)::bigint, sum(d.regalos)::bigint
  from public.v_detalle_vigente d
  left join public.producto p on p.id = d.producto_id
  where d.fecha between p_desde and p_hasta
  group by 1, 2, 3, p.nombre, case when d.producto_id is null then app.normalizar_texto(d.texto_producto) end
$$;


-- -----------------------------------------------------------------------------
-- 3. Comisiones y retenciones de los datáfonos por punto y mes (Bold y Redeban)
-- sin_desglose: movimientos cargados antes de 0016, que solo tienen el total de retenciones.
-- -----------------------------------------------------------------------------

create or replace function public.reporte_comisiones(p_desde date, p_hasta date)
returns table (mes text, punto_id uuid, fuente text, transacciones bigint, vendido bigint, comision bigint,
               retefuente bigint, reteiva bigint, reteica bigint, retenciones bigint, neto bigint, sin_desglose bigint)
language sql stable security invoker set search_path = ''
as $$
  select to_char(m.fecha, 'YYYY-MM'), m.punto_id, m.fuente, count(*)::bigint,
         sum(m.bruto)::bigint, sum(m.comision)::bigint,
         sum(coalesce(m.retefuente, 0))::bigint, sum(coalesce(m.reteiva, 0))::bigint, sum(coalesce(m.reteica, 0))::bigint,
         sum(m.retenciones)::bigint, sum(m.neto)::bigint,
         count(*) filter (where m.retenciones <> 0 and m.retefuente is null)::bigint
  from public.v_movimiento_vigente m
  where m.fuente in ('bold', 'redeban') and m.fecha between p_desde and p_hasta
  group by 1, 2, 3
$$;


-- -----------------------------------------------------------------------------
-- 4. Recopilado del cuadre de caja: una fila por punto y día
-- -----------------------------------------------------------------------------

create or replace function public.reporte_cuadre(p_desde date, p_hasta date)
returns table (fecha date, punto_id uuid, estado text, venta_teorica bigint, efectivo_contado bigint,
               descuadre bigint, efectivo bigint, tarjeta bigint, transferencia bigint, otros_pagos bigint,
               gastos bigint, consignaciones bigint, base bigint)
language sql stable security invoker set search_path = ''
as $$
  select j.fecha, j.punto_id, j.estado, j.venta_teorica, j.efectivo_contado,
         coalesce(j.descuadre, j.descuadre_reportado),
         coalesce(pg.efectivo, 0), coalesce(pg.tarjeta, 0), coalesce(pg.transferencia, 0), coalesce(pg.otros, 0),
         coalesce(cj.gastos, 0), coalesce(cj.consignaciones, 0), coalesce(cj.base, 0)
  from public.v_jornada j
  left join lateral (
    select sum(p.monto) filter (where p.medio_tipo = 'efectivo')::bigint as efectivo,
           sum(p.monto) filter (where p.medio_tipo = 'tarjeta')::bigint as tarjeta,
           sum(p.monto) filter (where p.medio_tipo = 'transferencia')::bigint as transferencia,
           sum(p.monto) filter (where p.medio_tipo = 'otro')::bigint as otros
    from public.v_pago_vigente p where p.jornada_id = j.id
  ) pg on true
  left join lateral (
    select sum(c.monto) filter (where c.tipo = 'gasto')::bigint as gastos,
           sum(c.monto) filter (where c.tipo = 'consignacion')::bigint as consignaciones,
           sum(c.monto) filter (where c.tipo = 'base')::bigint as base
    from public.v_caja_vigente c where c.jornada_id = j.id
  ) cj on true
  where j.fecha between p_desde and p_hasta
$$;

grant execute on function public.reporte_venta_producto(date, date), public.reporte_comisiones(date, date),
  public.reporte_cuadre(date, date) to authenticated;
revoke execute on function public.reporte_venta_producto(date, date), public.reporte_comisiones(date, date),
  public.reporte_cuadre(date, date) from public, anon;
