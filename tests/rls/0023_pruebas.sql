-- =============================================================================
-- Pruebas de 0023_roles_asignar_y_ver_como.sql
-- =============================================================================

create function pg_temp.como(usuario uuid) returns void language sql as $$
  select set_config('request.jwt.claims', json_build_object('sub', usuario)::text, false);
$$;
create function pg_temp.mirando(rol uuid, punto uuid) returns void language sql as $$
  select set_config('request.headers', case when rol is null then '{}' else
    json_build_object('x-tino-ver-como', rol, 'x-tino-ver-punto', punto)::text end, false);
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
create temp table r23 as select (select id from public.rol where empresa_id = 'aaaaaaaa-0000-0000-0000-000000000000' and equivale = 'finanzas') as finanzas,
  (select id from public.rol where empresa_id = 'aaaaaaaa-0000-0000-0000-000000000000' and equivale = 'asesora') as asesora,
  (select id from public.rol where empresa_id = 'aaaaaaaa-0000-0000-0000-000000000000' and equivale = 'soporte') as soporte,
  (select id from public.rol where empresa_id = 'aaaaaaaa-0000-0000-0000-000000000000' and nombre = 'Cajera') as cajera,
  (select id from public.rol where empresa_id = 'bbbbbbbb-0000-0000-0000-000000000000' and equivale = 'dueno') as dueno_b;
grant select on r23 to authenticated;

set role authenticated;

-- 1. Dar roles ------------------------------------------------------------------------------
select pg_temp.como('a0000000-0000-0000-0000-00000000000d');  -- dueño A
update public.usuario set rol_id = (select cajera from r23) where id = 'a0000000-0000-0000-0000-0000000022c1';
select pg_temp.ok((select rol_id = (select cajera from r23) from public.usuario where id = 'a0000000-0000-0000-0000-0000000022c1'),
                  'El dueño le da un rol propio a una persona');
update public.usuario set rol_id = (select finanzas from r23) where id = 'a0000000-0000-0000-0000-0000000022c1';
select pg_temp.ok((select rol = 'finanzas' from public.usuario where id = 'a0000000-0000-0000-0000-0000000022c1'),
                  'Con un rol de arranque, el texto viejo del rol lo sigue');
update public.usuario set rol_id = (select cajera from r23) where id = 'a0000000-0000-0000-0000-0000000022c1';
select pg_temp.falla($$update public.usuario set rol_id = (select soporte from r23) where id = 'a0000000-0000-0000-0000-0000000022c1'$$,
                     '42501', 'El dueño no da el rol de soporte');
select pg_temp.falla($$update public.usuario set rol_id = (select dueno_b from r23) where id = 'a0000000-0000-0000-0000-0000000022c1'$$,
                     '23503', 'No se da un rol de otra empresa');

-- 2. Ver como --------------------------------------------------------------------------------
select pg_temp.ok(public.empezar_ver_como((select asesora from r23), 'aaaaaaaa-0000-0000-0000-000000000011') = 'Asesora',
                  'El dueño empieza a ver como Asesora del punto A1');
select pg_temp.mirando((select asesora from r23), 'aaaaaaaa-0000-0000-0000-000000000011');
select pg_temp.ok(public.mis_permisos() = array['cerrar_dia', 'registrar_caja', 'ver_caja', 'ver_ventas'],
                  'Mirando como asesora, tiene los permisos de la asesora');
select pg_temp.ok((select count(*) from public.conciliacion) = 0 and (select count(*) from public.usuario) = 1,
                  'Mirando como asesora, no ve conciliación ni la lista de usuarios');
select pg_temp.ok(app.mi_punto() = 'aaaaaaaa-0000-0000-0000-000000000011', 'Mirando como asesora del punto A1, su alcance es A1');
select pg_temp.falla($$insert into public.observacion (empresa_id, jornada_id, texto)
                       select empresa_id, id, 'x' from public.jornada where punto_id = 'aaaaaaaa-0000-0000-0000-000000000011' limit 1$$,
                     '42501', 'Mirando como otro rol no se guarda nada');
select pg_temp.mirando(null, null);
select pg_temp.ok(app.tiene_permiso('gestionar_usuarios') and (select count(*) from public.usuario) > 1,
                  'Al dejar de mirar, vuelve a ser dueño');
select pg_temp.ok((select count(*) from public.ver_como where rol_id = (select asesora from r23)) = 1,
                  'Queda la constancia de que miró como asesora');

select pg_temp.como('a0000000-0000-0000-0000-00000000000f');  -- finanzas: no tiene ver_como
select pg_temp.falla($$select public.empezar_ver_como((select asesora from r23))$$, '42501', 'Finanzas no puede ver como otro rol');
select pg_temp.mirando((select asesora from r23), null);
select pg_temp.ok(app.tiene_permiso('ver_conciliacion'), 'Si finanzas manda el encabezado igual, no le sirve: sigue con su rol');
select pg_temp.mirando(null, null);
select pg_temp.ok((select count(*) from public.ver_como) = 0, 'Finanzas no ve las constancias de ver como');

select pg_temp.como('b0000000-0000-0000-0000-00000000000d');  -- dueño B
select pg_temp.falla($$select public.empezar_ver_como((select asesora from r23))$$, 'P0002', 'B no mira como un rol de A');
reset role;

\echo 'TODAS LAS PRUEBAS DE 0023 PASARON'
