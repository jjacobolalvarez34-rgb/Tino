-- =============================================================================
-- Pruebas de 0024_rol_editable.sql: a un rol se le cambia el nombre y se activa o desactiva, y el
-- freno de «siempre queda alguien que administre usuarios» sigue funcionando.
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
create temp table r24 as select
  (select id from public.rol where empresa_id = 'aaaaaaaa-0000-0000-0000-000000000000' and nombre = 'Cajera') as cajera,
  (select id from public.rol where empresa_id = 'aaaaaaaa-0000-0000-0000-000000000000' and equivale = 'dueno') as gerencia;
grant select on r24 to authenticated;

set role authenticated;
select pg_temp.como('a0000000-0000-0000-0000-00000000000d');  -- dueño A

update public.rol set nombre = 'Cajera de mostrador', descripcion = 'Cobra y cierra la caja' where id = (select cajera from r24);
select pg_temp.ok((select nombre = 'Cajera de mostrador' from public.rol where id = (select cajera from r24)),
                  'El dueño le cambia el nombre y la descripción a un rol');
update public.rol set activo = false where id = (select cajera from r24);
select pg_temp.ok((select not activo from public.rol where id = (select cajera from r24)), 'El dueño desactiva un rol');
update public.rol set activo = true, nombre = 'Cajera' where id = (select cajera from r24);
select pg_temp.ok((select activo from public.rol where id = (select cajera from r24)), 'Y lo vuelve a activar');
update public.rol set nombre = 'Dirección' where id = (select gerencia from r24);
select pg_temp.ok((select nombre = 'Dirección' from public.rol where id = (select gerencia from r24)),
                  'También se renombra un rol de arranque');
select pg_temp.falla($$update public.rol set activo = false where id = (select gerencia from r24)$$,
                     '23514', 'No se desactiva el único rol que administra usuarios');
select pg_temp.falla($$update public.rol_permiso set activo = false where rol_id = (select gerencia from r24) and permiso = 'gestionar_usuarios'$$,
                     '23514', 'Ni se le quita el permiso de administrar usuarios');
update public.rol set nombre = 'Gerencia' where id = (select gerencia from r24);
reset role;

\echo 'TODAS LAS PRUEBAS DE 0024 PASARON'
