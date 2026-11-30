-- =============================================================================
-- Pruebas de 0016_reportes.sql
-- Usa las empresas A y B de 0001 (finanzas A sube; la asesora de A está en el punto A1).
-- =============================================================================

create function pg_temp.como(usuario uuid) returns void language sql as $$
  select set_config('request.jwt.claims', json_build_object('sub', usuario)::text, false);
$$;

create function pg_temp.ok(condicion boolean, prueba text) returns void language plpgsql as $$
begin
  if not coalesce(condicion, false) then raise exception 'FALLÓ: %', prueba; end if;
  raise notice 'OK  %', prueba;
end $$;

create function pg_temp.falla(consulta text, esperado text, prueba text)
returns void language plpgsql as $$
declare
  v_estado text;
begin
  begin
    execute consulta;
  exception when others then
    get stacked diagnostics v_estado = returned_sqlstate;
    if v_estado = esperado then
      raise notice 'OK  %', prueba;
      return;
    end if;
    raise exception 'FALLÓ: % (dio %, se esperaba %: %)', prueba, v_estado, esperado, sqlerrm;
  end;
  raise exception 'FALLÓ: % (no dio error)', prueba;
end $$;

grant execute on all functions in schema pg_temp to authenticated, anon;

-- Medios de pago de A (si 0001 no los creó) y un día de A1 con venta por producto, pagos y caja.
insert into public.medio_pago (empresa_id, codigo, nombre, tipo)
select 'aaaaaaaa-0000-0000-0000-000000000000', c, n, t
from (values ('R16EF', 'Efectivo 16', 'efectivo'), ('R16TA', 'Tarjeta 16', 'tarjeta'), ('R16TR', 'Transferencia 16', 'transferencia')) v (c, n, t)
on conflict do nothing;
create temp table carga (p jsonb);
insert into carga select jsonb_build_object(
  'fuente', 'excel_dia', 'nombre', 'reportes.xlsx', 'hash', repeat('a16', 21) || 'a', 'desde', '2026-12-10', 'hasta', '2026-12-10',
  'jornadas', jsonb_build_array(jsonb_build_object(
    'punto_id', 'aaaaaaaa-0000-0000-0000-000000000011', 'fecha', '2026-12-10', 'turnos', '[]'::jsonb,
    'reporte', jsonb_build_object('fila_origen', 2, 'efectivo_contado', 50000, 'venta_teorica', 180000, 'descuadre', -5000),
    'pagos', jsonb_build_array(
      jsonb_build_object('medio_pago_id', (select id from public.medio_pago where codigo = 'R16EF'), 'monto', 55000, 'fila_origen', 3),
      jsonb_build_object('medio_pago_id', (select id from public.medio_pago where codigo = 'R16TA'), 'monto', 100000, 'fila_origen', 4),
      jsonb_build_object('medio_pago_id', (select id from public.medio_pago where codigo = 'R16TR'), 'monto', 25000, 'fila_origen', 5)),
    'caja', jsonb_build_array(jsonb_build_object('tipo', 'gasto', 'concepto', 'Aseo', 'monto', 5000, 'fila_origen', 6)),
    'venta', jsonb_build_object('total', 180000, 'fila_origen', 7, 'detalle', jsonb_build_array(
      jsonb_build_object('producto_id', 'aaaaaaaa-0000-0000-0000-000000000031', 'texto_producto', 'Producto A', 'cantidad', 3,
                         'precio_lista', 40000, 'valor', 120000, 'fila_origen', 8),
      jsonb_build_object('texto_producto', 'Kit raro', 'cantidad', 2, 'precio_lista', 30000, 'valor', 60000, 'fila_origen', 9))))));
create temp table carga_tarjetas (p jsonb);
insert into carga_tarjetas select jsonb_build_object(
  'fuente', 'bold', 'nombre', 'bold.xlsx', 'hash', repeat('b16', 21) || 'b', 'desde', '2026-12-10', 'hasta', '2026-12-10',
  'movimientos', jsonb_build_array(
    jsonb_build_object('fila_origen', 2, 'fuente', 'bold', 'tipo', 'cobro', 'fecha', '2026-12-10',
                       'punto_id', 'aaaaaaaa-0000-0000-0000-000000000011', 'bruto', 100000, 'comision', 2990,
                       'retenciones', 2900, 'retefuente', 1500, 'reteiva', 400, 'reteica', 1000),
    jsonb_build_object('fila_origen', 3, 'fuente', 'bold', 'tipo', 'cobro', 'fecha', '2026-12-10',
                       'punto_id', 'aaaaaaaa-0000-0000-0000-000000000011', 'bruto', 50000, 'comision', 1495,
                       'retenciones', 1450, 'retefuente', 750, 'reteiva', 200, 'reteica', 500)));
grant select on carga, carga_tarjetas to authenticated;

set role authenticated;

-- 1. Desglose de retenciones al importar ------------------------------------------
select pg_temp.como('a0000000-0000-0000-0000-00000000000f');  -- finanzas A
create temp table arch as select public.importar_archivo((select p from carga)) as dia,
                                 public.importar_archivo((select p from carga_tarjetas)) as tarjetas;
select pg_temp.ok((select count(*) = 2 and sum(retefuente) = 2250 and sum(reteiva) = 600 and sum(reteica) = 1500
                   and sum(retenciones) = 4350 from public.movimiento_externo where archivo_id = (select tarjetas from arch)),
                  'Las retenciones de Bold quedan desglosadas tal como vienen');
select pg_temp.falla($$select public.importar_archivo(jsonb_build_object('fuente', 'bold', 'nombre', 'mal.xlsx',
  'hash', repeat('c16', 21) || 'c', 'movimientos', jsonb_build_array(jsonb_build_object('fila_origen', 2, 'fuente', 'bold',
  'tipo', 'cobro', 'fecha', '2026-12-11', 'bruto', 1000, 'retenciones', 99, 'retefuente', 10, 'reteiva', 10, 'reteica', 10))))$$,
  '23514', 'Si el desglose no suma las retenciones, el archivo no entra');
select app.desglosar_retenciones((select tarjetas from arch), jsonb_build_object('movimientos', jsonb_build_array(
  jsonb_build_object('fila_origen', 2, 'retefuente', 2900, 'reteiva', 0, 'reteica', 0))));
select pg_temp.ok((select retefuente = 1500 from public.movimiento_externo where archivo_id = (select tarjetas from arch) and fila_origen = 2),
                  'El desglose que trajo la liquidación no se reescribe después');

-- 2. Venta por producto y punto -----------------------------------------------------
select pg_temp.ok((select count(*) = 2 and sum(cantidad) = 5 and sum(valor) = 180000
                   from public.reporte_venta_producto('2026-12-01', '2026-12-31')),
                  'Venta por producto: una fila por producto, con cantidad y valor');
select pg_temp.ok(exists (select 1 from public.reporte_venta_producto('2026-12-01', '2026-12-31')
                          where producto_id is null and producto = 'Kit raro' and valor = 60000),
                  'Un producto sin reconocer sale con el nombre del reporte');
select pg_temp.ok((select mes from public.reporte_venta_producto('2026-12-01', '2026-12-31') limit 1) = '2026-12',
                  'Agrupa por mes');

-- 3. Comisiones y retenciones -------------------------------------------------------
select pg_temp.ok((select transacciones = 2 and vendido = 150000 and comision = 4485 and retefuente = 2250 and reteiva = 600
                   and reteica = 1500 and neto = 150000 - 4485 - 4350 and sin_desglose = 0
                   from public.reporte_comisiones('2026-12-01', '2026-12-31') where fuente = 'bold'),
                  'Comisiones por punto y mes: vendido, comisión, cada retención y neto');

-- 4. Recopilado del cuadre ----------------------------------------------------------
select pg_temp.ok((select venta_teorica = 180000 and efectivo_contado = 50000 and descuadre = -5000 and efectivo = 55000
                   and tarjeta = 100000 and transferencia = 25000 and gastos = 5000
                   from public.reporte_cuadre('2026-12-10', '2026-12-10')
                   where punto_id = 'aaaaaaaa-0000-0000-0000-000000000011'),
                  'Cuadre por punto y día: venta, efectivo, descuadre, pagos por medio y gastos');

-- 5. Permisos -----------------------------------------------------------------------
select pg_temp.como('b0000000-0000-0000-0000-00000000000d');  -- dueño B
select pg_temp.ok((select count(*) from public.reporte_venta_producto('2026-12-01', '2026-12-31')) = 0
                  and (select count(*) from public.reporte_comisiones('2026-12-01', '2026-12-31')) = 0
                  and (select count(*) from public.reporte_cuadre('2026-12-01', '2026-12-31')) = 0,
                  'B no ve ningún reporte de A');
select pg_temp.como('a0000000-0000-0000-0000-00000000000d');  -- dueño A
select pg_temp.ok((select count(*) from public.reporte_cuadre('2026-12-10', '2026-12-10')) >= 1,
                  'El dueño de A ve el cuadre');
reset role;
set role anon;
select pg_temp.falla($$select * from public.reporte_cuadre('2026-12-01', '2026-12-31')$$, '42501',
                     'Sin sesión no hay reportes');
reset role;

\echo 'TODAS LAS PRUEBAS DE 0016 PASARON'
