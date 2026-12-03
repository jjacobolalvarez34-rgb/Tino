-- =============================================================================
-- Pruebas de 0021_otros_datafonos.sql (empresa A de 0001; datos inventados)
-- =============================================================================

create function pg_temp.como(usuario uuid) returns void language sql as $$
  select set_config('request.jwt.claims', json_build_object('sub', usuario)::text, false);
$$;
create function pg_temp.ok(condicion boolean, prueba text) returns void language plpgsql as $$
begin
  if not coalesce(condicion, false) then raise exception 'FALLÓ: %', prueba; end if;
  raise notice 'OK  %', prueba;
end $$;
grant execute on all functions in schema pg_temp to authenticated, anon;

-- Un datáfono de otro proveedor, asignado al punto A1 (lo hace el dueño de la base, como al configurar).
insert into public.terminal_datafono (empresa_id, codigo_terminal, proveedor, punto_id, activo_desde)
values ('aaaaaaaa-0000-0000-0000-000000000000', 'CB-0001', 'credibanco', 'aaaaaaaa-0000-0000-0000-000000000011', '2026-01-01');
select pg_temp.ok(true, 'Un datáfono puede ser de cualquier proveedor (credibanco)');

set role authenticated;
select pg_temp.como('a0000000-0000-0000-0000-00000000000f');  -- finanzas A
create temp table arch21 as select public.importar_archivo(jsonb_build_object(
  'fuente', 'datafono', 'nombre', 'credibanco-dic.xlsx', 'hash', repeat('d21', 21) || 'd',
  'movimientos', jsonb_build_array(
    jsonb_build_object('fila_origen', 2, 'fuente', 'datafono', 'proveedor', 'credibanco', 'tipo', 'cobro', 'fecha', '2026-12-12',
                       'punto_id', 'aaaaaaaa-0000-0000-0000-000000000011', 'bruto', 80000, 'comision', 1600,
                       'retenciones', 1520, 'retefuente', 1200, 'reteiva', 0, 'reteica', 320)))) as id;
select pg_temp.ok((select proveedor = 'credibanco' and retefuente = 1200 and neto = 80000 - 1600 - 1520
                   from public.movimiento_externo where archivo_id = (select id from arch21)),
                  'El cobro de otro proveedor entra con su proveedor, su desglose y su neto');
select pg_temp.ok((select vendido = 80000 and comision = 1600 and reteica = 320 from public.reporte_comisiones('2026-12-01', '2026-12-31')
                   where fuente = 'credibanco'), 'El reporte de comisiones lo muestra por proveedor');
select pg_temp.ok((select count(*) from public.reporte_comisiones('2026-12-01', '2026-12-31') where fuente = 'bold') = 1,
                  'Bold sigue apareciendo aparte');

do $$
begin
  set constraints all immediate;
  perform public.importar_archivo(jsonb_build_object(
    'fuente', 'datafono', 'nombre', 'sin-proveedor.xlsx', 'hash', repeat('e21', 21) || 'e',
    'movimientos', jsonb_build_array(jsonb_build_object('fila_origen', 2, 'fuente', 'datafono', 'tipo', 'cobro',
                                                         'fecha', '2026-12-12', 'bruto', 1000))));
  raise exception 'FALLÓ: un datáfono sin proveedor entró';
exception when sqlstate '23514' then
  raise notice 'OK  Un cobro de datáfono sin proveedor no entra';
end $$;

select pg_temp.como('b0000000-0000-0000-0000-00000000000d');
select pg_temp.ok((select count(*) from public.reporte_comisiones('2026-12-01', '2026-12-31')) = 0, 'B no ve los datáfonos de A');
reset role;

\echo 'TODAS LAS PRUEBAS DE 0021 PASARON'
