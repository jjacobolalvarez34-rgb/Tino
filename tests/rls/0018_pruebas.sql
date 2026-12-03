-- =============================================================================
-- Pruebas de 0018_ajustes_reportes_y_registro.sql
-- El reporte por producto ya lo prueban 0016 y 0017 (corren con la versión de 0018 porque se
-- aplican todas las migraciones antes de las pruebas). Aquí: la encargada llena el registro del día.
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

create temp table hecho (n int);
grant select, insert on hecho to authenticated;
set role authenticated;
select pg_temp.como('a0000000-0000-0000-0000-00000000000e');  -- encargada A
insert into hecho select public.guardar_registros_dia(jsonb_build_object(
  'punto_id', 'aaaaaaaa-0000-0000-0000-0000000000f2', 'fecha', app.hoy() - 5,
  'filas', jsonb_build_array(jsonb_build_object('asesora_id', 'aaaaaaaa-0000-0000-0000-0000000015a3', 'clientes_atendidos', 7))));
select pg_temp.ok((select n from hecho) = 1, 'La encargada llena el registro del día en cualquier punto de su empresa');
select pg_temp.ok((select sum(valor) = 250000 from public.reporte_venta_producto('2026-12-01', '2026-12-31')),
                  'La encargada ve la venta por producto de todos los puntos');
select pg_temp.como('a0000000-0000-0000-0000-00000000000f');  -- finanzas A
select pg_temp.ok(not app.registra_dia('aaaaaaaa-0000-0000-0000-000000000011'), 'Finanzas sigue sin llenar el registro del día');
reset role;

\echo 'TODAS LAS PRUEBAS DE 0018 PASARON'
