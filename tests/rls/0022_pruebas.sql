-- =============================================================================
-- Pruebas de 0022_politicas_por_permiso.sql: un rol propio de la empresa manda de verdad.
-- (Que cada usuario de hoy siga viendo lo mismo lo prueban las 527 pruebas anteriores, sin cambios.)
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

-- Una persona con el rol propio «Cajera» (de 0020: solo ver_caja), en el punto A1.
insert into auth.users (id) values ('a0000000-0000-0000-0000-0000000022c1');
insert into public.usuario (id, empresa_id, nombre, rol, punto_id)
values ('a0000000-0000-0000-0000-0000000022c1', 'aaaaaaaa-0000-0000-0000-000000000000', 'Cajera de prueba', 'asesora',
        'aaaaaaaa-0000-0000-0000-000000000011');
update public.usuario set rol_id = (select id from public.rol where empresa_id = 'aaaaaaaa-0000-0000-0000-000000000000' and nombre = 'Cajera')
where id = 'a0000000-0000-0000-0000-0000000022c1';
select pg_temp.ok((select r.nombre = 'Cajera' from public.usuario u join public.rol r on r.id = u.rol_id
                   where u.id = 'a0000000-0000-0000-0000-0000000022c1'), 'Un usuario queda con un rol propio de la empresa');

set role authenticated;
select pg_temp.como('a0000000-0000-0000-0000-0000000022c1');
select pg_temp.ok(public.mis_permisos() = array['ver_caja'], 'La cajera tiene solo lo que su rol dice');
select pg_temp.ok((select count(*) from public.conciliacion) = 0 and (select count(*) from public.movimiento_externo) = 0,
                  'Sin ver_conciliacion no ve conciliación ni movimientos del banco');
select pg_temp.falla($$insert into public.producto (empresa_id, codigo, nombre) values ('aaaaaaaa-0000-0000-0000-000000000000', 'C22', 'x')$$,
                     '42501', 'Sin editar_productos no crea productos');
select pg_temp.ok((select count(*) from public.reporte_venta_producto('2026-12-01', '2026-12-31')) = 0,
                  'Sin ver_ventas no ve la venta por producto');

-- El dueño le da dos permisos más al rol.
select pg_temp.como('a0000000-0000-0000-0000-00000000000d');
insert into public.rol_permiso (empresa_id, rol_id, permiso)
select 'aaaaaaaa-0000-0000-0000-000000000000', id, p from public.rol, unnest(array['editar_productos', 'ver_ventas']) as p
where nombre = 'Cajera';
select pg_temp.como('a0000000-0000-0000-0000-0000000022c1');
insert into public.producto (empresa_id, codigo, nombre) values ('aaaaaaaa-0000-0000-0000-000000000000', 'C22', 'Producto de la cajera');
select pg_temp.ok(exists (select 1 from public.producto where codigo = 'C22'), 'Con editar_productos sí crea productos');
select pg_temp.ok((select count(*) > 0 and bool_and(punto_id = 'aaaaaaaa-0000-0000-0000-000000000011')
                   from public.reporte_venta_producto('2026-12-01', '2026-12-31')),
                  'Con ver_ventas ve la venta por producto, solo de su punto (alcance)');

-- Quitarle un permiso al rol se nota enseguida.
select pg_temp.como('a0000000-0000-0000-0000-00000000000d');
update public.rol_permiso set activo = false
where permiso = 'editar_productos' and rol_id = (select id from public.rol where nombre = 'Cajera');
select pg_temp.como('a0000000-0000-0000-0000-0000000022c1');
select pg_temp.falla($$insert into public.producto (empresa_id, codigo, nombre) values ('aaaaaaaa-0000-0000-0000-000000000000', 'C23', 'x')$$,
                     '42501', 'Al desactivar el permiso del rol, deja de poder');

-- Soporte sigue reconociéndose por su rol de sistema.
select pg_temp.como('a0000000-0000-0000-0000-00000000000c');
select pg_temp.ok(app.es_soporte() and (select count(*) from public.rol where sistema) = 1, 'Soporte se reconoce por su rol de sistema');
select pg_temp.como('a0000000-0000-0000-0000-00000000000d');
select pg_temp.ok(not app.es_soporte() and (select count(*) from public.rol where sistema) = 0, 'El dueño no ve el rol de soporte');
reset role;

\echo 'TODAS LAS PRUEBAS DE 0022 PASARON'
