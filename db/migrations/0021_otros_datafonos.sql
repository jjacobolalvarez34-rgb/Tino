-- =============================================================================
-- 0021_otros_datafonos.sql
-- Cualquier proveedor de datáfono, no solo Bold y Redeban (Credibanco, Wompi, Mercado Pago…).
--
--   * Fuente nueva «datafono» para archivos y movimientos, con el nombre del proveedor en
--     movimiento_externo.proveedor. Bold y Redeban siguen con su fuente de siempre.
--   * Cómo leer el reporte de cada proveedor lo dice el perfil de la empresa (perfil_fuente con
--     fuente 'datafono', un perfil por proveedor): qué columna es la fecha, el valor, la comisión,
--     cada retención y el neto. Nada de un proveedor ni de un cliente queda en el código.
--   * terminal_datafono acepta cualquier proveedor (antes: bold, redeban u otro).
--   * El reporte de comisiones agrupa por proveedor.
-- =============================================================================

alter table public.archivo_importado drop constraint archivo_importado_fuente_check;
alter table public.archivo_importado add constraint archivo_importado_fuente_check
  check (fuente in ('excel_dia', 'siigo', 'banco', 'bold', 'redeban', 'correo', 'datafono'));

alter table public.perfil_fuente drop constraint perfil_fuente_fuente_check;
alter table public.perfil_fuente add constraint perfil_fuente_fuente_check
  check (fuente in ('excel_dia', 'siigo', 'banco', 'bold', 'redeban', 'correo', 'datafono'));

alter table public.terminal_datafono drop constraint terminal_datafono_proveedor_check;
alter table public.terminal_datafono add constraint terminal_datafono_proveedor_check
  check (proveedor ~ '^[a-z0-9_]+$');

alter table public.movimiento_externo drop constraint movimiento_externo_fuente_check;
alter table public.movimiento_externo
  add constraint movimiento_externo_fuente_check check (fuente in ('banco', 'bold', 'redeban', 'correo', 'datafono')),
  add column proveedor text check (proveedor is null or proveedor ~ '^[a-z0-9_]+$');

create or replace view public.v_movimiento_vigente with (security_invoker = true) as
select m.id, m.empresa_id, m.archivo_id, m.fila_origen, m.fuente, m.tipo, m.fecha, m.hora, m.fecha_canje,
       m.punto_id, m.terminal_id, m.cuenta_id, m.referencia, m.descripcion, m.franquicia, m.tipo_tarjeta,
       m.bruto, m.comision, m.retenciones, m.prestamo, m.neto, m.nota, m.creado_en, m.etiqueta,
       m.retefuente, m.reteiva, m.reteica, m.proveedor
from public.movimiento_externo m
join public.archivo_importado a on a.id = m.archivo_id and a.estado = 'cargado';

-- El desglose de 0016 ahora también pone el proveedor de un datáfono (una sola vez: no se reescribe).
create or replace function app.desglosar_retenciones(p_archivo uuid, p jsonb)
returns void
language plpgsql security definer set search_path = ''
as $$
begin
  if not exists (select 1 from public.archivo_importado
                 where id = p_archivo and empresa_id = app.empresa_actual()) then
    raise exception 'No se encontró ese archivo' using errcode = 'P0002';
  end if;
  update public.movimiento_externo m
  set retefuente = x.retefuente, reteiva = x.reteiva, reteica = x.reteica
  from jsonb_to_recordset(coalesce(p -> 'movimientos', '[]'::jsonb))
       as x(fila_origen int, retefuente bigint, reteiva bigint, reteica bigint)
  where m.archivo_id = p_archivo and m.fila_origen = x.fila_origen
    and (x.retefuente is not null or x.reteiva is not null or x.reteica is not null)
    and m.retefuente is null and m.reteiva is null and m.reteica is null;
  update public.movimiento_externo m
  set proveedor = x.proveedor
  from jsonb_to_recordset(coalesce(p -> 'movimientos', '[]'::jsonb)) as x(fila_origen int, proveedor text)
  where m.archivo_id = p_archivo and m.fila_origen = x.fila_origen and x.proveedor is not null and m.proveedor is null;
end;
$$;

-- Un movimiento de datáfono tiene que quedar con su proveedor. importar_archivo guarda la fila
-- antes y desglosar_retenciones le pone el proveedor después, en la misma transacción: por eso se
-- revisa al final de la transacción (constraint trigger diferido) y no con un check.
create or replace function app.exigir_proveedor()
returns trigger language plpgsql set search_path = ''
as $$
begin
  if new.fuente = 'datafono' and (select proveedor from public.movimiento_externo where id = new.id) is null then
    raise exception 'Un movimiento de datáfono necesita su proveedor' using errcode = '23514';
  end if;
  return null;
end;
$$;
create constraint trigger movimiento_externo_exige_proveedor after insert on public.movimiento_externo
  deferrable initially deferred for each row execute function app.exigir_proveedor();

-- Comisiones por proveedor (bold, redeban o el que diga el perfil).
create or replace function public.reporte_comisiones(p_desde date, p_hasta date)
returns table (mes text, punto_id uuid, fuente text, transacciones bigint, vendido bigint, comision bigint,
               retefuente bigint, reteiva bigint, reteica bigint, retenciones bigint, neto bigint, sin_desglose bigint)
language sql stable security invoker set search_path = ''
as $$
  select to_char(m.fecha, 'YYYY-MM'), m.punto_id, coalesce(m.proveedor, m.fuente), count(*)::bigint,
         sum(m.bruto)::bigint, sum(m.comision)::bigint,
         sum(coalesce(m.retefuente, 0))::bigint, sum(coalesce(m.reteiva, 0))::bigint, sum(coalesce(m.reteica, 0))::bigint,
         sum(m.retenciones)::bigint, sum(m.neto)::bigint,
         count(*) filter (where m.retenciones <> 0 and m.retefuente is null)::bigint
  from public.v_movimiento_vigente m
  where m.fuente in ('bold', 'redeban', 'datafono') and m.fecha between p_desde and p_hasta
  group by 1, 2, 3
$$;
