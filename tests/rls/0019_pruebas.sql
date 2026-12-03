-- =============================================================================
-- Pruebas de 0019_catalogo.sql (empresas A y B de 0001; Producto A es aaaa…31)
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
declare v_estado text;
begin
  begin
    execute consulta;
  exception when others then
    get stacked diagnostics v_estado = returned_sqlstate;
    if v_estado = esperado then raise notice 'OK  %', prueba; return; end if;
    raise exception 'FALLÓ: % (dio %, se esperaba %: %)', prueba, v_estado, esperado, sqlerrm;
  end;
  raise exception 'FALLÓ: % (no dio error)', prueba;
end $$;
grant execute on all functions in schema pg_temp to authenticated, anon;

set role authenticated;

-- 1. Secciones -------------------------------------------------------------------
select pg_temp.como('a0000000-0000-0000-0000-00000000000e');  -- encargada A
insert into public.seccion_producto (empresa_id, nombre, orden) values
  ('aaaaaaaa-0000-0000-0000-000000000000', 'Cuidado capilar', 1), ('aaaaaaaa-0000-0000-0000-000000000000', 'Accesorios', 2);
update public.producto set seccion_id = (select id from public.seccion_producto where nombre = 'Cuidado capilar'), orden = 3
where id = 'aaaaaaaa-0000-0000-0000-000000000031';
select pg_temp.ok((select seccion = 'Cuidado capilar' and orden = 3 from public.v_catalogo where id = 'aaaaaaaa-0000-0000-0000-000000000031'),
                  'La encargada crea secciones y pone el producto en su sección con su orden');
select pg_temp.falla($$insert into public.seccion_producto (empresa_id, nombre) values ('aaaaaaaa-0000-0000-0000-000000000000', 'Cuidado capilar')$$,
                     '23505', 'No hay dos secciones con el mismo nombre en la empresa');
update public.seccion_producto set activa = false where nombre = 'Accesorios';
select pg_temp.ok((select not activa from public.seccion_producto where nombre = 'Accesorios'), 'Una sección se desactiva');
with b as (delete from public.seccion_producto returning 1) select pg_temp.ok((select count(*) from b) = 0, 'Nadie borra secciones');
select pg_temp.como('a0000000-0000-0000-0000-00000000000f');  -- finanzas A
select pg_temp.falla($$insert into public.seccion_producto (empresa_id, nombre) values ('aaaaaaaa-0000-0000-0000-000000000000', 'X')$$,
                     '42501', 'Finanzas no edita el catálogo');
select pg_temp.ok((select count(*) from public.seccion_producto) = 2, 'Finanzas sí ve las secciones');
select pg_temp.como('b0000000-0000-0000-0000-00000000000d');  -- dueño B
select pg_temp.ok((select count(*) from public.seccion_producto) = 0 and (select count(*) from public.v_catalogo where empresa_id = 'aaaaaaaa-0000-0000-0000-000000000000') = 0,
                  'B no ve el catálogo de A');

-- 2. Precio con vigencia --------------------------------------------------------------
select pg_temp.como('a0000000-0000-0000-0000-00000000000d');  -- dueño A
select public.cambiar_precio('aaaaaaaa-0000-0000-0000-000000000031', 40000, app.hoy() - 30);
select public.cambiar_precio('aaaaaaaa-0000-0000-0000-000000000031', 45000, app.hoy());
select pg_temp.ok((select precio = 45000 from public.v_catalogo where id = 'aaaaaaaa-0000-0000-0000-000000000031'),
                  'El catálogo muestra el precio de hoy');
select pg_temp.ok((select vigente_hasta = app.hoy() - 1 from public.precio_producto
                   where producto_id = 'aaaaaaaa-0000-0000-0000-000000000031' and precio = 40000),
                  'El precio anterior queda guardado, cerrado el día antes del cambio');
select pg_temp.falla($$select public.cambiar_precio('aaaaaaaa-0000-0000-0000-000000000031', 50000, app.hoy() - 1)$$,
                     '23P01', 'No se pone un precio que se cruce con uno posterior');
select pg_temp.falla($$select public.cambiar_precio('aaaaaaaa-0000-0000-0000-000000000031', -1, app.hoy() + 1)$$,
                     '22023', 'Un precio no es negativo');
select pg_temp.falla($$select public.cambiar_precio('bbbbbbbb-0000-0000-0000-000000000031', 1000, app.hoy() + 1)$$,
                     'P0002', 'No se cambia el precio de un producto de otra empresa');
select pg_temp.como('a0000000-0000-0000-0000-00000000000a');  -- asesora
select pg_temp.falla($$select public.cambiar_precio('aaaaaaaa-0000-0000-0000-000000000031', 1000, app.hoy() + 1)$$,
                     '42501', 'La asesora no cambia precios');

-- 3. En qué puntos se vende ------------------------------------------------------------
select pg_temp.como('a0000000-0000-0000-0000-00000000000e');
select pg_temp.ok((select puntos = '{}' from public.v_catalogo where id = 'aaaaaaaa-0000-0000-0000-000000000031'),
                  'Sin asignaciones, el producto se vende en todos los puntos');
insert into public.producto_punto (empresa_id, producto_id, punto_id, desde)
values ('aaaaaaaa-0000-0000-0000-000000000000', 'aaaaaaaa-0000-0000-0000-000000000031', 'aaaaaaaa-0000-0000-0000-000000000011', app.hoy() - 10);
select pg_temp.ok((select puntos = array['aaaaaaaa-0000-0000-0000-000000000011'::uuid] from public.v_catalogo
                   where id = 'aaaaaaaa-0000-0000-0000-000000000031'), 'Con asignaciones, solo en esos puntos');
select pg_temp.falla($$insert into public.producto_punto (empresa_id, producto_id, punto_id)
                       values ('aaaaaaaa-0000-0000-0000-000000000000', 'aaaaaaaa-0000-0000-0000-000000000031', 'aaaaaaaa-0000-0000-0000-000000000011')$$,
                     '23P01', 'No hay dos asignaciones cruzadas del mismo producto al mismo punto');
select pg_temp.falla($$update public.producto_punto set punto_id = 'aaaaaaaa-0000-0000-0000-0000000000f2'$$,
                     '42501', 'Una asignación no cambia de punto: se cierra y se crea otra');
update public.producto_punto set hasta = app.hoy() - 1 where producto_id = 'aaaaaaaa-0000-0000-0000-000000000031';
select pg_temp.ok((select puntos = '{}' from public.v_catalogo where id = 'aaaaaaaa-0000-0000-0000-000000000031'),
                  'Al cerrar la asignación, vuelve a venderse en todos');
reset role;

\echo 'TODAS LAS PRUEBAS DE 0019 PASARON'
