-- =============================================================================
-- Pruebas de 0025_transferencias_en_vivo.sql
-- =============================================================================

create function pg_temp.como(usuario uuid) returns void language sql as $$
  select set_config('request.jwt.claims', case when usuario is null then '' else json_build_object('sub', usuario)::text end, false);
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
-- Un aviso como lo manda el Apps Script.
create function pg_temp.aviso(id text, texto text) returns jsonb language sql as $$
  select jsonb_build_array(jsonb_build_object('id', id, 'fecha', now(), 'remitente', 'alertasynotificaciones@notificacionesbancolombia.com',
                                              'asunto', 'Alertas y Notificaciones', 'texto', texto));
$$;
grant execute on all functions in schema pg_temp to authenticated, anon;
create temp table k25 (clave text);
grant all on k25 to authenticated, anon;

-- 1. Leer avisos --------------------------------------------------------------------------------
select pg_temp.ok((select tipo = 'entrada' and monto = 100000 and pagador = 'EMPRESA SAS' from app.leer_aviso(
  'Bancolombia le informa recepcion de pago de EMPRESA SAS por $100,000.00 en su cuenta AHORROS 15:29 10/08/2023')),
  'Lee el aviso de pago de Bancolombia (valor con decimales y quién pagó)');
select pg_temp.ok((select tipo = 'entrada' and monto = 30000 and pagador = 'MARIA LOPEZ' and cuenta = '1234' from app.leer_aviso(
  'Bancolombia te informa recepcion transferencia de MARIA LOPEZ por $30,000 en la cuenta *1234. 10:15 a.m.')),
  'Lee el aviso de transferencia de Bancolombia (cuenta *1234)');
select pg_temp.ok((select tipo = 'entrada' and monto = 45500 and pagador = 'Juan Perez' from app.leer_aviso(
  'Recibiste $45.500 de Juan Perez en tu Nequi')), 'Lee un aviso con puntos de miles');
select pg_temp.ok((select tipo = 'salida' from app.leer_aviso('Bancolombia le informa compra por $10.000 en TIENDA')),
  'Una compra no es una entrada');
select pg_temp.ok((select tipo = 'otro' and monto is null from app.leer_aviso('Su clave fue cambiada')), 'Un aviso sin plata no tiene valor');

-- 2. El dueño crea el canal ---------------------------------------------------------------------
set role authenticated;
select pg_temp.como('a0000000-0000-0000-0000-00000000000d');  -- dueño A
insert into k25 select public.crear_canal_aviso('Gmail de la tienda');
select pg_temp.ok((select clave like 'tino_%' and length(clave) = 69 from k25), 'El dueño crea un canal y ve la clave una vez');
select pg_temp.ok((select count(*) = 1 and bool_and(clave_hash <> (select clave from k25)) from public.canal_aviso),
                  'La base guarda la huella, no la clave');
select pg_temp.como('a0000000-0000-0000-0000-00000000000a');  -- asesora de A1
select pg_temp.falla($$select public.crear_canal_aviso('Otro')$$, '42501', 'La asesora no crea canales');

-- 3. La asesora anota y el aviso llega después ---------------------------------------------------
insert into public.transferencia_vivo (empresa_id, punto_id, monto, cliente)
values ('aaaaaaaa-0000-0000-0000-000000000000', 'aaaaaaaa-0000-0000-0000-000000000011', 50000, 'Cliente uno');
select pg_temp.ok((select estado = 'esperando' and minutos_espera = 15 from public.transferencias_vivo('aaaaaaaa-0000-0000-0000-000000000011')),
                  'La asesora anota una transferencia y queda esperando');
select pg_temp.falla($$insert into public.transferencia_vivo (empresa_id, punto_id, monto)
                       values ('aaaaaaaa-0000-0000-0000-000000000000', 'aaaaaaaa-0000-0000-0000-000000000012', 1000)$$,
                     '42501', 'La asesora no anota en otro punto');
select pg_temp.falla($$select * from public.transferencias_vivo('aaaaaaaa-0000-0000-0000-000000000012')$$,
                     '42501', 'La asesora no ve las de otro punto');
select pg_temp.ok((select count(*) = 0 from public.aviso_banco), 'La asesora no ve los avisos completos del banco');

set role anon;
select pg_temp.como(null);
select pg_temp.ok(public.recibir_avisos((select clave from k25),
  pg_temp.aviso('m1', 'Bancolombia te informa recepcion transferencia de JUAN PEREZ por $50,000 en la cuenta *1234')) = 1,
  'El Apps Script manda el aviso con la clave del canal');
select pg_temp.ok(public.recibir_avisos((select clave from k25),
  pg_temp.aviso('m1', 'Bancolombia te informa recepcion transferencia de JUAN PEREZ por $50,000 en la cuenta *1234')) = 0,
  'El mismo mensaje no entra dos veces');
select pg_temp.falla($$select public.recibir_avisos('tino_inventada', pg_temp.aviso('m2', 'x $1.000'))$$, '42501',
                     'Con una clave inventada no entra nada');
select pg_temp.falla($$select count(*) from public.aviso_banco$$, '42501', 'Sin sesión no se leen avisos');
select pg_temp.falla($$select * from public.transferencias_vivo('aaaaaaaa-0000-0000-0000-000000000011')$$, '42501',
                     'Sin sesión no se leen transferencias');

set role authenticated;
select pg_temp.como('a0000000-0000-0000-0000-00000000000a');
select pg_temp.ok((select estado = 'llego' and como = 'automatico' and pagador = 'JUAN PEREZ' and aviso_en is not null
                   from public.transferencias_vivo('aaaaaaaa-0000-0000-0000-000000000011') where monto = 50000),
                  'Llegó: la asesora ve la hora del aviso y quién pagó');

-- 4. El aviso llega antes de anotarla ----------------------------------------------------------
set role anon;
select pg_temp.como(null);
select public.recibir_avisos((select clave from k25), pg_temp.aviso('m3', 'Bancolombia te informa recepcion transferencia de ANA por $70,000 en la cuenta *1234'));
set role authenticated;
select pg_temp.como('a0000000-0000-0000-0000-00000000000a');
insert into public.transferencia_vivo (empresa_id, punto_id, monto)
values ('aaaaaaaa-0000-0000-0000-000000000000', 'aaaaaaaa-0000-0000-0000-000000000011', 70000);
select pg_temp.ok((select estado = 'llego' and pagador = 'ANA' from public.transferencias_vivo('aaaaaaaa-0000-0000-0000-000000000011')
                   where monto = 70000), 'Si el aviso llegó antes, al anotarla queda «llegó» de una vez');

-- 5. Con duda no se empareja solo ----------------------------------------------------------------
insert into public.transferencia_vivo (empresa_id, punto_id, monto)
values ('aaaaaaaa-0000-0000-0000-000000000000', 'aaaaaaaa-0000-0000-0000-000000000011', 20000);
select pg_temp.como('a0000000-0000-0000-0000-00000000000d');
insert into public.transferencia_vivo (empresa_id, punto_id, monto)
values ('aaaaaaaa-0000-0000-0000-000000000000', 'aaaaaaaa-0000-0000-0000-000000000012', 20000);
set role anon;
select pg_temp.como(null);
select public.recibir_avisos((select clave from k25), pg_temp.aviso('m4', 'Bancolombia te informa recepcion transferencia de LUIS por $20,000 en la cuenta *1234'));
set role authenticated;
select pg_temp.como('a0000000-0000-0000-0000-00000000000d');
select pg_temp.ok((select estado = 'por_revisar' from public.aviso_banco where clave_origen = 'm4')
                  and (select count(*) = 2 from public.transferencia_vivo where monto = 20000 and estado = 'esperando'),
                  'Dos puntos anotaron $20.000: el aviso queda por revisar y ninguna se marca sola');
select pg_temp.falla($$select public.emparejar_a_mano((select id from public.transferencia_vivo where monto = 20000 and punto_id = 'aaaaaaaa-0000-0000-0000-000000000011'),
                       (select id from public.aviso_banco where clave_origen = 'm4'), '')$$, '23514', 'Emparejar a mano exige nota');
select public.emparejar_a_mano((select id from public.transferencia_vivo where monto = 20000 and punto_id = 'aaaaaaaa-0000-0000-0000-000000000011'),
                               (select id from public.aviso_banco where clave_origen = 'm4'), 'La asesora mostró el comprobante');
select pg_temp.ok((select estado = 'llego' and como = 'manual' and decidido_por = 'a0000000-0000-0000-0000-00000000000d'
                   from public.transferencia_vivo where monto = 20000 and punto_id = 'aaaaaaaa-0000-0000-0000-000000000011'),
                  'El dueño la empareja a mano, con nota y su nombre');
select pg_temp.falla($$select public.emparejar_a_mano((select id from public.transferencia_vivo where monto = 20000 and punto_id = 'aaaaaaaa-0000-0000-0000-000000000012'),
                       (select id from public.aviso_banco where clave_origen = 'm4'), 'otra vez')$$, '23514', 'Un aviso no cubre dos transferencias');

-- 6. Anular, compras y otra empresa -------------------------------------------------------------
select pg_temp.como('a0000000-0000-0000-0000-00000000000a');
insert into public.transferencia_vivo (empresa_id, punto_id, monto)
values ('aaaaaaaa-0000-0000-0000-000000000000', 'aaaaaaaa-0000-0000-0000-000000000011', 99999);
select pg_temp.falla($$select public.anular_transferencia_vivo((select id from public.transferencia_vivo where monto = 99999), '')$$,
                     '23514', 'Anular exige nota');
select public.anular_transferencia_vivo((select id from public.transferencia_vivo where monto = 99999), 'Me equivoqué de valor');
set role anon;
select pg_temp.como(null);
select public.recibir_avisos((select clave from k25), pg_temp.aviso('m5', 'Bancolombia te informa recepcion transferencia de X por $99,999'));
select public.recibir_avisos((select clave from k25), pg_temp.aviso('m6', 'Bancolombia le informa compra por $50.000 en TIENDA'));
set role authenticated;
select pg_temp.como('a0000000-0000-0000-0000-00000000000d');
select pg_temp.ok((select estado = 'libre' from public.aviso_banco where clave_origen = 'm5'), 'Lo anulado no se empareja');
select pg_temp.ok((select estado = 'no_aplica' from public.aviso_banco where clave_origen = 'm6'), 'Una compra queda «no aplica»');
select public.descartar_aviso((select id from public.aviso_banco where clave_origen = 'm5'), 'Pago de un proveedor');
select pg_temp.ok((select estado = 'descartado' from public.aviso_banco where clave_origen = 'm5'), 'El dueño descarta un aviso con nota');
select pg_temp.falla($$update public.transferencia_vivo set estado = 'llego'$$, '42501', 'Nadie cambia el estado a mano en la tabla');

select pg_temp.como('a0000000-0000-0000-0000-00000000000f');  -- finanzas: ve la conciliación
select pg_temp.ok((select count(*) = 5 from public.aviso_banco), 'Finanzas ve los 5 avisos');
select pg_temp.como('b0000000-0000-0000-0000-00000000000d');  -- dueño B
select pg_temp.ok((select count(*) = 0 from public.aviso_banco) and (select count(*) = 0 from public.canal_aviso)
                  and (select count(*) = 0 from public.transferencia_vivo), 'B no ve nada de A');
select pg_temp.falla($$select * from public.transferencias_vivo('aaaaaaaa-0000-0000-0000-000000000011')$$, '42501', 'B no lee las transferencias de A');
reset role;
select pg_temp.ok(not exists (select 1 from information_schema.routine_privileges
                              where routine_schema = 'public' and grantee = 'anon'
                                and routine_name in ('transferencias_vivo', 'emparejar_a_mano', 'descartar_aviso', 'anular_transferencia_vivo', 'crear_canal_aviso')),
                  'anon solo puede llamar recibir_avisos');

\echo 'TODAS LAS PRUEBAS DE 0025 PASARON'
