-- =============================================================================
-- Pruebas de 0017_reporte_producto_rapido.sql (sobre los datos que dejó 0016_pruebas en A1)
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

-- Un día en otro punto de A (A Dos), con un producto, para ver quién lo ve.
insert into public.jornada (empresa_id, punto_id, fecha)
values ('aaaaaaaa-0000-0000-0000-000000000000', 'aaaaaaaa-0000-0000-0000-0000000000f2', '2026-12-10');
insert into public.venta (empresa_id, jornada_id, total)
select empresa_id, id, 70000 from public.jornada where punto_id = 'aaaaaaaa-0000-0000-0000-0000000000f2' and fecha = '2026-12-10';
insert into public.venta_detalle (empresa_id, venta_id, texto_producto, cantidad, valor)
select v.empresa_id, v.id, 'Producto de A Dos', 1, 70000 from public.venta v join public.jornada j on j.id = v.jornada_id
where j.punto_id = 'aaaaaaaa-0000-0000-0000-0000000000f2' and j.fecha = '2026-12-10';

set role authenticated;
select pg_temp.como('a0000000-0000-0000-0000-00000000000f');  -- finanzas A: todos los puntos
select pg_temp.ok((select sum(valor) = 250000 and count(distinct punto_id) = 2
                   from public.reporte_venta_producto('2026-12-01', '2026-12-31')),
                  'Finanzas ve la venta por producto de todos los puntos (da lo mismo que en 0016 más A Dos)');
select pg_temp.como('a0000000-0000-0000-0000-00000000000a');  -- asesora de A1
select pg_temp.ok((select count(*) > 0 and bool_and(punto_id = 'aaaaaaaa-0000-0000-0000-000000000011')
                   from public.reporte_venta_producto('2026-12-01', '2026-12-31')),
                  'La asesora solo ve la venta por producto de su punto');
select pg_temp.como('b0000000-0000-0000-0000-00000000000d');  -- dueño B
select pg_temp.ok((select count(*) = 0 from public.reporte_venta_producto('2026-12-01', '2026-12-31')),
                  'B sigue sin ver nada de A');
reset role;
select pg_temp.ok(not exists (select 1 from information_schema.routine_privileges
                              where routine_schema = 'public' and routine_name = 'reporte_venta_producto' and grantee = 'anon'),
                  'anon no puede llamar el reporte');

\echo 'TODAS LAS PRUEBAS DE 0017 PASARON'
