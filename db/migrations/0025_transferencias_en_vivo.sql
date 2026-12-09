-- =============================================================================
-- 0025_transferencias_en_vivo.sql
-- Verificar transferencias en minutos con los avisos del banco (docs/REGLAS/verificacion_transferencias.md,
-- «En vivo»). Es una señal para el punto, no la conciliación: nada pasa a confirmada sin el extracto.
--
--   * canal_aviso: por dónde llegan los avisos de una empresa (un Gmail con un Apps Script, o más
--     adelante un celular que reenvía SMS de Nequi o Daviplata). Cada canal tiene una clave propia; la
--     base guarda solo su huella (sha256). Un canal puede ser de un solo punto.
--   * aviso_banco: cada aviso tal como llegó (texto completo) y lo que Tino leyó de él: valor, quién
--     pagó, cuenta. No viene de un archivo: en vez de archivo_id y fila_origen guarda el canal y el id
--     del mensaje (clave_origen), que lo identifican igual o mejor. El mismo mensaje no entra dos veces.
--   * transferencia_vivo: lo que anota el punto cuando un cliente dice que transfirió.
--   * Se emparejan solos solo si no hay duda: mismo valor, dentro de la ventana de minutos (⚑ T5, T6)
--     y una sola transferencia posible. Si hay dos posibles, el aviso queda «por revisar» para quien
--     confirma conciliaciones. Emparejar a mano exige nota.
--   * recibir_avisos(clave, avisos) (esquema «entrada») la llama el Apps Script sin sesión: solo sirve con una clave de
--     canal válida y solo escribe avisos de esa empresa.
-- =============================================================================

-- 1. Valores de la regla (⚑ T5 y T6), por empresa
alter table public.empresa_config
  add column transf_vivo_minutos_antes    int not null default 30  check (transf_vivo_minutos_antes between 0 and 1440),
  add column transf_vivo_minutos_despues  int not null default 180 check (transf_vivo_minutos_despues between 1 and 1440),
  add column transf_vivo_minutos_espera   int not null default 15  check (transf_vivo_minutos_espera between 1 and 240);

-- 2. Tablas
create table public.canal_aviso (
  id               uuid primary key default gen_random_uuid(),
  empresa_id       uuid not null references public.empresa (id),
  nombre           text not null check (length(trim(nombre)) between 3 and 80),
  tipo             text not null default 'correo' check (tipo in ('correo', 'sms')),
  punto_id         uuid,
  clave_hash       text not null unique check (clave_hash ~ '^[0-9a-f]{64}$'),
  activo           boolean not null default true,
  ultimo_aviso_en  timestamptz,
  creado_en        timestamptz not null default now(),
  unique (empresa_id, id),
  foreign key (empresa_id, punto_id) references public.punto_venta (empresa_id, id)
);

create table public.aviso_banco (
  id            uuid primary key default gen_random_uuid(),
  empresa_id    uuid not null references public.empresa (id),
  canal_id      uuid not null,
  punto_id      uuid,
  clave_origen  text not null check (length(clave_origen) between 1 and 200),
  recibido_en   timestamptz not null,
  remitente     text,
  asunto        text,
  texto         text not null check (length(texto) <= 4000),
  tipo          text not null check (tipo in ('entrada', 'salida', 'otro')),
  monto         bigint check (monto > 0),
  pagador       text,
  cuenta        text,
  estado        text not null default 'libre'
                  check (estado in ('libre', 'emparejado', 'por_revisar', 'descartado', 'no_aplica')),
  nota          text,
  creado_en     timestamptz not null default now(),
  unique (empresa_id, id),
  unique (empresa_id, canal_id, clave_origen),
  foreign key (empresa_id, canal_id) references public.canal_aviso (empresa_id, id),
  foreign key (empresa_id, punto_id) references public.punto_venta (empresa_id, id)
);
create index aviso_banco_empresa_idx on public.aviso_banco (empresa_id, recibido_en desc);
create index aviso_banco_libre_idx on public.aviso_banco (empresa_id, monto) where estado in ('libre', 'por_revisar');

create table public.transferencia_vivo (
  id              uuid primary key default gen_random_uuid(),
  empresa_id      uuid not null references public.empresa (id),
  punto_id        uuid not null,
  monto           bigint not null check (monto > 0 and monto < 100000000000),
  cliente         text check (cliente is null or length(cliente) <= 80),
  registrada_en   timestamptz not null default now(),
  registrada_por  uuid default auth.uid() references public.usuario (id),
  estado          text not null default 'esperando' check (estado in ('esperando', 'llego', 'anulada')),
  aviso_id        uuid,
  como            text check (como in ('automatico', 'manual')),
  nota            text,
  decidido_por    uuid references public.usuario (id),
  decidido_en     timestamptz,
  creado_en       timestamptz not null default now(),
  unique (empresa_id, id),
  foreign key (empresa_id, punto_id) references public.punto_venta (empresa_id, id),
  foreign key (empresa_id, aviso_id) references public.aviso_banco (empresa_id, id),
  check ((estado = 'llego') = (aviso_id is not null)),
  check (como is null or estado = 'llego'),
  check (como is distinct from 'manual' or (decidido_por is not null and coalesce(btrim(nota), '') <> ''))
);
-- Un aviso cubre una sola transferencia.
create unique index transferencia_vivo_aviso_unico on public.transferencia_vivo (aviso_id) where aviso_id is not null;
create index transferencia_vivo_punto_idx on public.transferencia_vivo (empresa_id, punto_id, registrada_en desc);
create index transferencia_vivo_espera_idx on public.transferencia_vivo (empresa_id, monto) where estado = 'esperando';

-- 3. Permisos de tabla: leer con RLS; escribir solo lo que se dice aquí
alter table public.canal_aviso enable row level security;
alter table public.aviso_banco enable row level security;
alter table public.transferencia_vivo enable row level security;
revoke insert, update, truncate on public.canal_aviso, public.aviso_banco, public.transferencia_vivo from anon, authenticated;
revoke select on public.canal_aviso, public.aviso_banco, public.transferencia_vivo from anon;
grant insert (empresa_id, punto_id, monto, cliente) on public.transferencia_vivo to authenticated;
grant update (nombre, activo) on public.canal_aviso to authenticated;

create policy canal_aviso_ver on public.canal_aviso for select to authenticated
  using (empresa_id = app.empresa_actual() and (app.tiene_permiso('ajustes_empresa') or app.tiene_permiso('ver_conciliacion')));
create policy canal_aviso_cambiar on public.canal_aviso for update to authenticated
  using (empresa_id = app.empresa_actual() and app.tiene_permiso('ajustes_empresa'))
  with check (empresa_id = app.empresa_actual());

-- El aviso completo (con el nombre de quien pagó) lo ve quien ve la conciliación. El punto ve lo suyo
-- por transferencias_vivo().
create policy aviso_banco_ver on public.aviso_banco for select to authenticated
  using (empresa_id = app.empresa_actual() and app.tiene_permiso('ver_conciliacion')
         and (app.mi_punto() is null or punto_id = app.mi_punto()));

create policy transferencia_vivo_ver on public.transferencia_vivo for select to authenticated
  using (empresa_id = app.empresa_actual() and app.puede_en_punto('ver_caja', punto_id));
create policy transferencia_vivo_crear on public.transferencia_vivo for insert to authenticated
  with check (empresa_id = app.empresa_actual() and app.puede_en_punto('registrar_caja', punto_id));

do $$
declare t text;
begin
  foreach t in array array['canal_aviso', 'aviso_banco', 'transferencia_vivo'] loop
    execute format('create trigger %1$s_auditoria after insert or update or delete on public.%1$I
                    for each row execute function app.registrar_auditoria()', t);
  end loop;
end $$;

-- 4. Leer un aviso. Tolerante: lo que no entiende lo deja vacío y el aviso queda «no aplica»
-- (el texto completo se guarda igual). Formatos conocidos de Bancolombia:
--   «Bancolombia le informa recepcion de pago de EMPRESA por $100,000.00 en su cuenta AHORROS 15:29 10/08/2023»
--   «Bancolombia te informa recepcion transferencia de NOMBRE por $30,000 en la cuenta *1234 ...»
create or replace function app.leer_aviso(p_texto text)
returns table (tipo text, monto bigint, pagador text, cuenta text)
language plpgsql immutable set search_path = ''
as $$
declare
  t text := regexp_replace(coalesce(p_texto, ''), '\s+', ' ', 'g');
  b text;
  v_num text;
begin
  b := lower(t);
  tipo := case
    when b ~ '(compra|retiro|pagaste|transferiste|enviaste|debito|débito|cobro de|pago de tu|pago de su)' then 'salida'
    when b ~ '(recepci[oó]n|recibiste|recibi[oó]|te envi[oó]|te transfiri[oó]|abono|consignaci[oó]n)' then 'entrada'
    else 'otro' end;
  v_num := substring(t from '\$ ?([0-9][0-9.,]*[0-9])');
  if v_num is not null then
    if v_num ~ '[.,][0-9]{2}$' then v_num := left(v_num, length(v_num) - 3); end if;
    v_num := regexp_replace(v_num, '[.,]', '', 'g');
    if v_num ~ '^[0-9]{1,12}$' and v_num::bigint > 0 then monto := v_num::bigint; end if;
  end if;
  pagador := substring(t from '(?:recepci[oó]n|recibiste)[^$]*? de ([^$]+?) por \$');
  if pagador is null then
    -- «Recibiste $45.500 de Juan Perez en tu Nequi»: el nombre va hasta « en », « el » o el punto.
    -- (En Postgres la primera cantidad decide si todo el patrón es codicioso: por eso se recorta aparte.)
    pagador := regexp_replace(substring(t from '\$ ?[0-9.,]+ de ([^.,$]+)'), '\s+(en|el|a)\s.*$', '', 'i');
  end if;
  pagador := nullif(left(btrim(regexp_replace(coalesce(pagador, ''), '^(pago|transferencia) de ', '', 'i')), 80), '');
  cuenta := substring(t from '\*([0-9]{3,6})');
  return next;
end;
$$;

-- 5. Emparejar. Ventana: el aviso puede llegar desde «antes» minutos antes de anotarla (el cliente
-- transfirió y después le dijo a la asesora) hasta «después» minutos después (el banco se demora).
create or replace function app.emparejar_aviso(p_aviso uuid)
returns void language plpgsql security definer set search_path = ''
as $$
declare
  a public.aviso_banco;
  c public.empresa_config;
  v_n int;
  v_t uuid;
begin
  select * into a from public.aviso_banco where id = p_aviso and estado in ('libre', 'por_revisar') for update;
  if not found then return; end if;
  if a.tipo <> 'entrada' or a.monto is null then
    update public.aviso_banco set estado = 'no_aplica' where id = a.id and estado <> 'no_aplica';
    return;
  end if;
  select * into c from public.empresa_config where empresa_id = a.empresa_id;
  select count(*), (array_agg(t.id order by t.registrada_en))[1] into v_n, v_t
  from public.transferencia_vivo t
  where t.empresa_id = a.empresa_id and t.estado = 'esperando' and t.monto = a.monto
    and (a.punto_id is null or t.punto_id = a.punto_id)
    and a.recibido_en between t.registrada_en - make_interval(mins => c.transf_vivo_minutos_antes)
                          and t.registrada_en + make_interval(mins => c.transf_vivo_minutos_despues);
  if v_n = 1 then
    update public.transferencia_vivo set estado = 'llego', aviso_id = a.id, como = 'automatico' where id = v_t;
    update public.aviso_banco set estado = 'emparejado' where id = a.id;
  elsif v_n > 1 then
    update public.aviso_banco set estado = 'por_revisar' where id = a.id and estado <> 'por_revisar';
  end if;
end;
$$;

create or replace function app.emparejar_transferencia(p_transferencia uuid)
returns void language plpgsql security definer set search_path = ''
as $$
declare
  t public.transferencia_vivo;
  c public.empresa_config;
  v_aviso uuid;
begin
  select * into t from public.transferencia_vivo where id = p_transferencia and estado = 'esperando';
  if not found then return; end if;
  select * into c from public.empresa_config where empresa_id = t.empresa_id;
  -- El aviso libre más antiguo del mismo valor dentro de la ventana.
  select a.id into v_aviso from public.aviso_banco a
  where a.empresa_id = t.empresa_id and a.estado = 'libre' and a.tipo = 'entrada' and a.monto = t.monto
    and (a.punto_id is null or a.punto_id = t.punto_id)
    and a.recibido_en between t.registrada_en - make_interval(mins => c.transf_vivo_minutos_antes)
                          and t.registrada_en + make_interval(mins => c.transf_vivo_minutos_despues)
  order by a.recibido_en limit 1;
  if v_aviso is not null then
    -- Si ese aviso le sirve también a otra transferencia que espera, hay duda: lo decide una persona.
    perform app.emparejar_aviso(v_aviso);
  end if;
end;
$$;

create or replace function app.transferencia_vivo_nueva()
returns trigger language plpgsql security definer set search_path = ''
as $$
begin
  perform app.emparejar_transferencia(new.id);
  return null;
end;
$$;
create trigger transferencia_vivo_emparejar after insert on public.transferencia_vivo
  for each row execute function app.transferencia_vivo_nueva();

-- 6. Recibir avisos (Apps Script de Gmail o un reenviador de SMS). Sin sesión: la clave del canal es
-- la que autoriza. Devuelve cuántos avisos nuevos entraron.
-- Vive en un esquema aparte («entrada») para que anon tenga acceso a esta sola función y no al esquema app.
create schema if not exists entrada;
revoke all on schema entrada from public;
grant usage on schema entrada to anon, authenticated;
create or replace function entrada.recibir_avisos(p_clave text, p_avisos jsonb)
returns int language plpgsql security definer set search_path = ''
as $$
declare
  v_canal public.canal_aviso;
  v jsonb;
  v_id uuid;
  v_n int := 0;
  v_texto text;
  v_fecha timestamptz;
  l record;
begin
  select * into v_canal from public.canal_aviso
  where clave_hash = encode(sha256(convert_to(coalesce(p_clave, ''), 'UTF8')), 'hex') and activo;
  if not found then
    raise exception 'Clave de canal no válida' using errcode = '42501';
  end if;
  if jsonb_typeof(p_avisos) <> 'array' or jsonb_array_length(p_avisos) > 200 then
    raise exception 'Mande entre 1 y 200 avisos por vez' using errcode = '22023';
  end if;
  for v in select * from jsonb_array_elements(p_avisos) loop
    v_texto := left(coalesce(v ->> 'texto', ''), 4000);
    if coalesce(v ->> 'id', '') = '' or v_texto = '' then continue; end if;
    begin
      v_fecha := least(coalesce((v ->> 'fecha')::timestamptz, now()), now());
    exception when others then
      v_fecha := now();
    end;
    select * into l from app.leer_aviso(coalesce(v ->> 'asunto', '') || ' ' || v_texto);
    v_id := null;
    insert into public.aviso_banco (empresa_id, canal_id, punto_id, clave_origen, recibido_en, remitente, asunto, texto,
                                    tipo, monto, pagador, cuenta)
    values (v_canal.empresa_id, v_canal.id, v_canal.punto_id, left(v ->> 'id', 200), v_fecha,
            left(v ->> 'remitente', 200), left(v ->> 'asunto', 300), v_texto, l.tipo, l.monto, l.pagador, l.cuenta)
    on conflict (empresa_id, canal_id, clave_origen) do nothing
    returning id into v_id;
    if v_id is not null then
      v_n := v_n + 1;
      perform app.emparejar_aviso(v_id);
    end if;
  end loop;
  if v_n > 0 then
    update public.canal_aviso set ultimo_aviso_en = now() where id = v_canal.id;
  end if;
  return v_n;
end;
$$;

-- 7. Lo que ve el punto: sus transferencias del día, con la hora del aviso y quién pagó.
create or replace function app.transferencias_vivo(p_punto uuid, p_dia date default null)
returns table (id uuid, punto_id uuid, monto bigint, cliente text, registrada_en timestamptz, estado text,
               como text, nota text, aviso_en timestamptz, pagador text, minutos_espera int)
language plpgsql stable security definer set search_path = ''
as $$
declare
  v_dia date := coalesce(p_dia, (now() at time zone 'America/Bogota')::date);
begin
  if not app.puede_en_punto('ver_caja', p_punto)
     or not exists (select 1 from public.punto_venta pv where pv.id = p_punto and pv.empresa_id = app.empresa_actual()) then
    raise exception 'Su usuario no ve ese punto' using errcode = '42501';
  end if;
  return query
  select t.id, t.punto_id, t.monto, t.cliente, t.registrada_en, t.estado, t.como, t.nota, a.recibido_en, a.pagador,
         c.transf_vivo_minutos_espera
  from public.transferencia_vivo t
  join public.empresa_config c on c.empresa_id = t.empresa_id
  left join public.aviso_banco a on a.id = t.aviso_id
  where t.empresa_id = app.empresa_actual() and t.punto_id = p_punto
    and (t.registrada_en at time zone 'America/Bogota')::date = v_dia
  order by t.registrada_en desc;
end;
$$;

-- 8. Decisiones de una persona (con nota): emparejar a mano, descartar un aviso, anular lo anotado.
create or replace function app.emparejar_a_mano(p_transferencia uuid, p_aviso uuid, p_nota text)
returns void language plpgsql security definer set search_path = ''
as $$
declare
  t public.transferencia_vivo;
  a public.aviso_banco;
begin
  if not app.tiene_permiso('confirmar_conciliacion') then
    raise exception 'Su usuario no puede emparejar avisos' using errcode = '42501';
  end if;
  if coalesce(btrim(p_nota), '') = '' then
    raise exception 'Emparejar a mano exige una nota' using errcode = '23514';
  end if;
  select * into t from public.transferencia_vivo where id = p_transferencia and empresa_id = app.empresa_actual() for update;
  select * into a from public.aviso_banco where id = p_aviso and empresa_id = app.empresa_actual() for update;
  if t.id is null or a.id is null or not app.puede_en_punto('ver_caja', t.punto_id) then
    raise exception 'No se encontró' using errcode = 'P0002';
  end if;
  if t.estado <> 'esperando' or a.estado not in ('libre', 'por_revisar') then
    raise exception 'Uno de los dos ya estaba emparejado o anulado' using errcode = '23514';
  end if;
  if a.monto is distinct from t.monto then
    raise exception 'El valor del aviso no es el de la transferencia' using errcode = '23514';
  end if;
  update public.transferencia_vivo set estado = 'llego', aviso_id = a.id, como = 'manual', nota = btrim(p_nota),
         decidido_por = auth.uid(), decidido_en = now() where id = t.id;
  update public.aviso_banco set estado = 'emparejado', nota = btrim(p_nota) where id = a.id;
end;
$$;

create or replace function app.descartar_aviso(p_aviso uuid, p_nota text)
returns void language plpgsql security definer set search_path = ''
as $$
begin
  if not app.tiene_permiso('confirmar_conciliacion') then
    raise exception 'Su usuario no puede descartar avisos' using errcode = '42501';
  end if;
  if coalesce(btrim(p_nota), '') = '' then
    raise exception 'Descartar un aviso exige una nota' using errcode = '23514';
  end if;
  update public.aviso_banco set estado = 'descartado', nota = btrim(p_nota)
  where id = p_aviso and empresa_id = app.empresa_actual() and estado in ('libre', 'por_revisar', 'no_aplica');
  if not found then
    raise exception 'No se encontró, o ya estaba emparejado' using errcode = 'P0002';
  end if;
end;
$$;

create or replace function app.anular_transferencia_vivo(p_transferencia uuid, p_nota text)
returns void language plpgsql security definer set search_path = ''
as $$
declare
  t public.transferencia_vivo;
begin
  if coalesce(btrim(p_nota), '') = '' then
    raise exception 'Anular exige una nota' using errcode = '23514';
  end if;
  select * into t from public.transferencia_vivo where id = p_transferencia and empresa_id = app.empresa_actual() for update;
  if t.id is null or not app.puede_en_punto('registrar_caja', t.punto_id)
     or not (t.registrada_por = auth.uid() or app.tiene_permiso('confirmar_conciliacion')) then
    raise exception 'No se encontró' using errcode = 'P0002';
  end if;
  if t.estado <> 'esperando' then
    raise exception 'Solo se anula lo que sigue esperando' using errcode = '23514';
  end if;
  update public.transferencia_vivo set estado = 'anulada', nota = btrim(p_nota), decidido_por = auth.uid(), decidido_en = now()
  where id = t.id;
end;
$$;

-- 9. Crear un canal: devuelve la clave una sola vez (la base guarda solo su huella).
create or replace function app.crear_canal_aviso(p_nombre text, p_tipo text default 'correo', p_punto uuid default null)
returns text language plpgsql security definer set search_path = ''
as $$
declare
  v_clave text := 'tino_' || replace(gen_random_uuid()::text, '-', '') || replace(gen_random_uuid()::text, '-', '');
begin
  if not app.tiene_permiso('ajustes_empresa') then
    raise exception 'Su usuario no configura los avisos del banco' using errcode = '42501';
  end if;
  insert into public.canal_aviso (empresa_id, nombre, tipo, punto_id, clave_hash)
  values (app.empresa_actual(), btrim(p_nombre), p_tipo, p_punto, encode(sha256(convert_to(v_clave, 'UTF8')), 'hex'));
  return v_clave;
end;
$$;

-- 10. Envoltorios públicos (con los permisos de quien llama) y quién puede llamar qué
revoke execute on function app.leer_aviso(text), app.emparejar_aviso(uuid), app.emparejar_transferencia(uuid),
  app.transferencia_vivo_nueva(), entrada.recibir_avisos(text, jsonb), app.transferencias_vivo(uuid, date),
  app.emparejar_a_mano(uuid, uuid, text), app.descartar_aviso(uuid, text), app.anular_transferencia_vivo(uuid, text),
  app.crear_canal_aviso(text, text, uuid) from public;
grant execute on function entrada.recibir_avisos(text, jsonb) to anon, authenticated;
grant execute on function app.transferencias_vivo(uuid, date), app.emparejar_a_mano(uuid, uuid, text),
  app.descartar_aviso(uuid, text), app.anular_transferencia_vivo(uuid, text), app.crear_canal_aviso(text, text, uuid)
  to authenticated;

create or replace function public.recibir_avisos(p_clave text, p_avisos jsonb)
returns int language sql security invoker set search_path = '' as $$ select entrada.recibir_avisos(p_clave, p_avisos) $$;
create or replace function public.transferencias_vivo(p_punto uuid, p_dia date default null)
returns table (id uuid, punto_id uuid, monto bigint, cliente text, registrada_en timestamptz, estado text,
               como text, nota text, aviso_en timestamptz, pagador text, minutos_espera int)
language sql stable security invoker set search_path = '' as $$ select * from app.transferencias_vivo(p_punto, p_dia) $$;
create or replace function public.emparejar_a_mano(p_transferencia uuid, p_aviso uuid, p_nota text)
returns void language sql security invoker set search_path = '' as $$ select app.emparejar_a_mano(p_transferencia, p_aviso, p_nota) $$;
create or replace function public.descartar_aviso(p_aviso uuid, p_nota text)
returns void language sql security invoker set search_path = '' as $$ select app.descartar_aviso(p_aviso, p_nota) $$;
create or replace function public.anular_transferencia_vivo(p_transferencia uuid, p_nota text)
returns void language sql security invoker set search_path = '' as $$ select app.anular_transferencia_vivo(p_transferencia, p_nota) $$;
create or replace function public.crear_canal_aviso(p_nombre text, p_tipo text default 'correo', p_punto uuid default null)
returns text language sql security invoker set search_path = '' as $$ select app.crear_canal_aviso(p_nombre, p_tipo, p_punto) $$;
revoke execute on function public.transferencias_vivo(uuid, date), public.emparejar_a_mano(uuid, uuid, text),
  public.descartar_aviso(uuid, text), public.anular_transferencia_vivo(uuid, text), public.crear_canal_aviso(text, text, uuid)
  from public, anon;
grant execute on function public.transferencias_vivo(uuid, date), public.emparejar_a_mano(uuid, uuid, text),
  public.descartar_aviso(uuid, text), public.anular_transferencia_vivo(uuid, text), public.crear_canal_aviso(text, text, uuid)
  to authenticated;
grant execute on function public.recibir_avisos(text, jsonb) to anon, authenticated;
