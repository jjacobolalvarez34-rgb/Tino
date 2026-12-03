-- =============================================================================
-- Pruebas de 0020_roles_base.sql: la base de los roles configurables, sin cambiar lo que nadie ve.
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

-- 1. Equivalencia (como dueño de la base) -------------------------------------------------
select pg_temp.ok(not exists (select 1 from public.usuario u left join public.rol r on r.id = u.rol_id
                              where r.id is null or r.equivale is distinct from u.rol or r.empresa_id <> u.empresa_id),
                  'Cada usuario quedó en el rol equivalente a su rol de hoy, en su empresa');
select pg_temp.ok((select count(*) from public.rol where empresa_id = 'aaaaaaaa-0000-0000-0000-000000000000') = 7,
                  'Cada empresa tiene los 7 roles de arranque');
insert into public.empresa (id, nombre) values ('cccc0020-0000-0000-0000-000000000000', 'Empresa Roles');
select pg_temp.ok((select count(*) from public.rol where empresa_id = 'cccc0020-0000-0000-0000-000000000000') = 7,
                  'Una empresa nueva nace con sus roles');

set role authenticated;
select pg_temp.como('a0000000-0000-0000-0000-00000000000d');  -- dueño A
select pg_temp.ok(app.tiene_permiso('gestionar_usuarios') and app.tiene_permiso('ver_como'), 'Gerencia tiene gestionar usuarios y ver como');
select pg_temp.ok((select count(*) from public.rol) = 6, 'El dueño ve sus roles, sin el de soporte');
select pg_temp.como('a0000000-0000-0000-0000-00000000000f');  -- finanzas
select pg_temp.ok(app.tiene_permiso('ver_conciliacion') and not app.tiene_permiso('gestionar_usuarios') and not app.tiene_permiso('ver_acompanamiento'),
                  'Finanzas tiene lo de caja y conciliación, y nada de usuarios ni acompañamiento');
select pg_temp.como('a0000000-0000-0000-0000-00000000000a');  -- asesora
select pg_temp.ok(app.tiene_permiso('ver_caja') and app.tiene_permiso('cerrar_dia') and not app.tiene_permiso('ver_conciliacion'),
                  'La asesora ve su caja y cierra el día, pero no ve conciliación');
select pg_temp.como('a0000000-0000-0000-0000-00000000000e');  -- encargada
select pg_temp.ok('registrar_dia' = any (public.mis_permisos()) and not ('gestionar_usuarios' = any (public.mis_permisos())),
                  'mis_permisos dice lo que la encargada puede (registro del día sí, usuarios no)');
select pg_temp.como('a0000000-0000-0000-0000-00000000000c');  -- soporte
select pg_temp.ok((select count(*) from public.rol) = 7, 'Soporte sí ve el rol de soporte');

-- 2. Roles propios de la empresa ----------------------------------------------------------
select pg_temp.como('a0000000-0000-0000-0000-00000000000d');
insert into public.rol (empresa_id, nombre, descripcion) values ('aaaaaaaa-0000-0000-0000-000000000000', 'Cajera', 'Solo caja');
insert into public.rol_permiso (empresa_id, rol_id, permiso)
select 'aaaaaaaa-0000-0000-0000-000000000000', id, 'ver_caja' from public.rol where nombre = 'Cajera';
select pg_temp.ok((select count(*) from public.rol_permiso rp join public.rol r on r.id = rp.rol_id where r.nombre = 'Cajera') = 1,
                  'El dueño crea un rol propio con sus permisos');
select pg_temp.falla($$insert into public.rol (empresa_id, nombre, sistema) values ('aaaaaaaa-0000-0000-0000-000000000000', 'Falso soporte', true)$$,
                     '42501', 'Nadie crea un rol de sistema');
select pg_temp.falla($$insert into public.rol_permiso (empresa_id, rol_id, permiso)
                       select 'aaaaaaaa-0000-0000-0000-000000000000', id, 'no_existe' from public.rol where nombre = 'Cajera'$$,
                     '23503', 'Solo hay permisos de la lista de Tino');
select pg_temp.falla($$update public.rol_permiso set permiso = 'ver_ventas'$$, '42501', 'Un permiso de un rol no se cambia por otro: se desactiva y se agrega');
with b as (delete from public.rol returning 1) select pg_temp.ok((select count(*) from b) = 0, 'Nadie borra roles');
select pg_temp.como('a0000000-0000-0000-0000-00000000000f');
select pg_temp.falla($$insert into public.rol (empresa_id, nombre) values ('aaaaaaaa-0000-0000-0000-000000000000', 'X')$$,
                     '42501', 'Finanzas no crea roles');
select pg_temp.como('b0000000-0000-0000-0000-00000000000d');
select pg_temp.ok((select count(*) from public.rol where empresa_id = 'aaaaaaaa-0000-0000-0000-000000000000') = 0
                  and (select count(*) from public.rol_permiso where empresa_id = 'aaaaaaaa-0000-0000-0000-000000000000') = 0,
                  'B no ve los roles de A');

-- 3. Siempre queda quien administre ----------------------------------------------------------
select pg_temp.como('a0000000-0000-0000-0000-00000000000d');
select pg_temp.falla($$update public.rol_permiso set activo = false
                       where permiso = 'gestionar_usuarios' and rol_id = (select id from public.rol where equivale = 'dueno')$$,
                     '23514', 'No se le quita gestionar usuarios al único rol que lo tiene');
reset role;
select pg_temp.ok((select rol_id = (select id from public.rol where empresa_id = 'aaaaaaaa-0000-0000-0000-000000000000' and equivale = 'lider')
                   from public.usuario where id = 'a0000000-0000-0000-0000-0000000000e1'),
                  'El rol de cada usuario sigue su rol fijo mientras dura la migración');

\echo 'TODAS LAS PRUEBAS DE 0020 PASARON'
