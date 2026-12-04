-- =============================================================================
-- 0022_politicas_por_permiso.sql
-- Roles configurables, paso 2 (docs/ROLES.md): las políticas y funciones dejan de preguntar por roles
-- fijos y preguntan por permisos. **Cada usuario de hoy ve y puede exactamente lo mismo**: antes de
-- cambiar una sola política, esta migración comprueba para los 7 roles de hoy que «el rol estaba en la
-- regla» sea igual a «el rol equivalente tiene el permiso». Si una celda no coincide, no se aplica nada.
--
--   * Dos permisos nuevos para que todo coincida exacto: editar_puntos (puntos, datáfonos, medios de
--     pago, cuentas y lo administrativo de los días) y resolver_nombres (asignar nombres y productos que
--     traen los archivos).
--   * El alcance por puntos: usuario.punto_id. Vacío = todos los puntos; con valor = solo ese punto
--     (así funcionan hoy la asesora y el responsable). app.puede_en_punto lo combina con el permiso.
--   * El rol de soporte se reconoce por su rol de sistema (app.es_soporte), no por el texto del rol.
-- =============================================================================

-- 1. Permisos nuevos, y a quién se los da cada rol de arranque
insert into public.permiso (codigo, nombre, grupo, orden) values
  ('editar_puntos', 'Editar puntos, datáfonos, medios de pago y cuentas', 'Configuración', 39),
  ('resolver_nombres', 'Resolver nombres y productos que traen los archivos', 'Caja', 28);

insert into public.rol_permiso (empresa_id, rol_id, permiso)
select r.empresa_id, r.id, p
from public.rol r
cross join lateral unnest(case r.equivale
  when 'dueno' then array['editar_puntos', 'resolver_nombres']
  when 'encargada' then array['editar_puntos', 'resolver_nombres']
  when 'soporte' then array['editar_puntos', 'resolver_nombres']
  when 'finanzas' then array['resolver_nombres']
  when 'lider' then array['resolver_nombres']
  else array[]::text[] end) as p
on conflict (rol_id, permiso) do nothing;

-- Los permisos de cada rol de arranque, en un solo lugar: los usan crear_roles_base y la comprobación
-- de abajo. Es la tabla de docs/ROLES.md más los dos permisos nuevos.
create or replace function app.permisos_base(p_equivale text)
returns text[] language sql immutable set search_path = ''
as $$
  select case p_equivale
    when 'dueno' then array['ver_ventas','poner_metas','ver_caja','registrar_caja','cerrar_dia','desbloquear_dia',
      'ver_conciliacion','confirmar_conciliacion','subir_archivos','resolver_nombres','facturar','ver_acompanamiento',
      'registrar_acompanamiento','registrar_dia','cambiar_paso','gestionar_personas','ajustes_equipo','editar_productos',
      'editar_puntos','ajustes_empresa','ver_usuarios','gestionar_usuarios','gestionar_roles','ver_auditoria','ver_como']
    when 'encargada' then array['ver_ventas','poner_metas','ver_caja','registrar_caja','cerrar_dia','desbloquear_dia',
      'ver_conciliacion','confirmar_conciliacion','subir_archivos','resolver_nombres','ver_acompanamiento',
      'registrar_acompanamiento','registrar_dia','cambiar_paso','gestionar_personas','ajustes_equipo','editar_productos',
      'editar_puntos','ver_usuarios']
    when 'finanzas' then array['ver_ventas','ver_caja','registrar_caja','ver_conciliacion','confirmar_conciliacion',
      'subir_archivos','resolver_nombres']
    when 'lider' then array['ver_ventas','poner_metas','ver_acompanamiento','registrar_acompanamiento','registrar_dia',
      'cambiar_paso','gestionar_personas','ajustes_equipo','resolver_nombres']
    when 'responsable_punto' then array['ver_ventas','ver_caja','cerrar_dia','ver_acompanamiento','registrar_acompanamiento',
      'registrar_dia','cambiar_paso']
    when 'asesora' then array['ver_ventas','ver_caja','registrar_caja','cerrar_dia']
    when 'soporte' then array['ver_ventas','poner_metas','ver_caja','registrar_caja','ver_conciliacion','confirmar_conciliacion',
      'subir_archivos','resolver_nombres','ver_acompanamiento','registrar_acompanamiento','cambiar_paso','gestionar_personas',
      'ajustes_equipo','editar_productos','editar_puntos','ajustes_empresa','ver_usuarios','gestionar_usuarios',
      'gestionar_roles','ver_auditoria','ver_como']
    else array[]::text[] end
$$;

-- Los roles de arranque de una empresa nueva salen de esa tabla.
create or replace function app.crear_roles_base(p_empresa uuid)
returns void
language plpgsql security definer set search_path = ''
as $$
declare
  r record;
  v_rol uuid;
begin
  for r in select * from (values ('dueno', 'Gerencia', false), ('encargada', 'Encargada', false), ('finanzas', 'Finanzas', false),
                                 ('lider', 'Coordinación', false), ('responsable_punto', 'Responsable de punto', false),
                                 ('asesora', 'Asesora', false), ('soporte', 'Soporte de Tino', true)) as t (equivale, nombre, sistema)
  loop
    insert into public.rol (empresa_id, nombre, equivale, sistema)
    values (p_empresa, r.nombre, r.equivale, r.sistema)
    on conflict (empresa_id, equivale) where equivale is not null do nothing;
    select id into v_rol from public.rol where empresa_id = p_empresa and equivale = r.equivale;
    insert into public.rol_permiso (empresa_id, rol_id, permiso)
    select p_empresa, v_rol, x from unnest(app.permisos_base(r.equivale)) as x
    on conflict (rol_id, permiso) do nothing;
  end loop;
end;
$$;
revoke execute on function app.crear_roles_base(uuid) from public, anon, authenticated;

-- El alcance: solo la asesora y el responsable de punto tienen punto hoy. Si algún otro usuario tenía
-- un punto puesto, no le servía de nada (veía todo); se limpia para que siga viendo todo.
update public.usuario set punto_id = null
where rol not in ('asesora', 'responsable_punto') and punto_id is not null;

-- 2. Funciones de permiso y alcance
create or replace function app.mi_punto()
returns uuid language sql stable security definer set search_path = ''
as $$ select u.punto_id from public.usuario u where u.id = auth.uid() and u.activo $$;

-- Tiene el permiso y el punto está en su alcance (vacío = todos).
create or replace function app.puede_en_punto(p_permiso text, p_punto uuid)
returns boolean language sql stable security definer set search_path = ''
as $$ select app.tiene_permiso(p_permiso) and (app.mi_punto() is null or app.mi_punto() = p_punto) $$;

-- Soporte de Tino: su rol es de sistema.
create or replace function app.es_soporte()
returns boolean language sql stable security definer set search_path = ''
as $$
  select exists (select 1 from public.usuario u join public.rol r on r.id = u.rol_id
                 where u.id = auth.uid() and u.activo and r.sistema)
$$;
grant execute on function app.mi_punto(), app.puede_en_punto(text, uuid), app.es_soporte() to authenticated;

-- 3. Qué permiso reemplaza cada grupo de roles, política por política
create temp table equivalencia (tabla text, politica text, permiso text, primary key (tabla, politica));
insert into equivalencia values
  -- Archivos, importación y lo que se carga de ellos
  ('archivo_en_cola', 'archivo_en_cola_ver', 'subir_archivos'), ('archivo_en_cola', 'archivo_en_cola_crear', 'subir_archivos'),
  ('archivo_en_cola', 'archivo_en_cola_cambiar', 'subir_archivos'),
  ('archivo_importado', 'archivo_importado_ver', 'subir_archivos'), ('archivo_importado', 'archivo_importado_crear', 'subir_archivos'),
  ('archivo_importado', 'archivo_importado_cambiar', 'subir_archivos'),
  ('error_importacion', 'error_importacion_ver', 'subir_archivos'), ('error_importacion', 'error_importacion_crear', 'subir_archivos'),
  ('error_importacion', 'error_importacion_cambiar', 'subir_archivos'),
  ('jornada', 'jornada_crear', 'subir_archivos'),
  ('reporte_caja', 'reporte_caja_crear', 'subir_archivos'), ('reporte_caja', 'reporte_caja_cambiar', 'subir_archivos'),
  ('pago', 'pago_crear', 'subir_archivos'), ('pago', 'pago_cambiar', 'subir_archivos'),
  ('movimiento_caja', 'movimiento_caja_crear', 'subir_archivos'), ('movimiento_caja', 'movimiento_caja_cambiar', 'subir_archivos'),
  ('observacion', 'observacion_crear', 'subir_archivos'), ('observacion', 'observacion_cambiar', 'subir_archivos'),
  ('venta_detalle', 'venta_detalle_crear', 'subir_archivos'), ('venta_detalle', 'venta_detalle_cambiar', 'subir_archivos'),
  ('venta_asesora_dia', 'venta_asesora_dia_crear', 'subir_archivos'),
  ('producto_alias', 'producto_alias_crear', 'subir_archivos'),
  ('movimiento_externo', 'movimiento_externo_crear', 'subir_archivos'), ('movimiento_externo', 'movimiento_externo_cambiar', 'subir_archivos'),
  ('turno', 'turno_crear', 'subir_archivos'), ('turno', 'turno_cambiar', 'subir_archivos'),
  ('venta', 'venta_crear', 'subir_archivos'), ('venta', 'venta_cambiar', 'subir_archivos'),
  ('verificacion_transferencia', 'verificacion_transferencia_ver', 'ver_conciliacion'),
  ('verificacion_transferencia', 'verificacion_transferencia_crear', 'confirmar_conciliacion'),
  ('verificacion_transferencia', 'verificacion_transferencia_cambiar', 'confirmar_conciliacion'),
  -- Conciliación y descuadres
  ('movimiento_externo', 'movimiento_externo_ver', 'ver_conciliacion'),
  ('conciliacion', 'conciliacion_ver', 'ver_conciliacion'), ('conciliacion', 'conciliacion_crear', 'confirmar_conciliacion'),
  ('conciliacion', 'conciliacion_cambiar', 'confirmar_conciliacion'),
  ('descuadre', 'descuadre_ver', 'ver_conciliacion'), ('descuadre', 'descuadre_crear', 'confirmar_conciliacion'),
  ('descuadre', 'descuadre_cambiar', 'confirmar_conciliacion'),
  ('descuadre_evidencia', 'descuadre_evidencia_ver', 'ver_conciliacion'),
  ('descuadre_evidencia', 'descuadre_evidencia_crear', 'confirmar_conciliacion'),
  ('descuadre_evidencia', 'descuadre_evidencia_cambiar', 'confirmar_conciliacion'),
  ('causa_descuadre', 'causa_descuadre_ver', 'ver_conciliacion'),
  -- Resolver nombres y productos (0012)
  ('asesora_alias', 'asesora_alias_crear', 'resolver_nombres'), ('venta_asesora_dia', 'venta_asesora_dia_cambiar', 'resolver_nombres'),
  -- Personas y Equipo
  ('asesora', 'asesora_crear', 'gestionar_personas'), ('asesora', 'asesora_cambiar', 'gestionar_personas'),
  ('asesora_alias', 'asesora_alias_cambiar', 'gestionar_personas'),
  ('asesora_punto', 'asesora_punto_crear', 'gestionar_personas'), ('asesora_punto', 'asesora_punto_cambiar', 'gestionar_personas'),
  ('equipo_catalogo', 'equipo_catalogo_crear', 'ajustes_equipo'), ('equipo_catalogo', 'equipo_catalogo_cambiar', 'ajustes_equipo'),
  ('indicador_dia', 'indicador_dia_crear', 'ajustes_equipo'), ('indicador_dia', 'indicador_dia_cambiar', 'ajustes_equipo'),
  ('meta_periodo', 'meta_periodo_cambiar', 'poner_metas'),
  ('archivo_importado', 'archivo_importado_ver_equipo', 'ver_acompanamiento'),
  -- Productos
  ('producto', 'producto_crear', 'editar_productos'), ('producto', 'producto_cambiar', 'editar_productos'),
  ('producto_alias', 'producto_alias_cambiar', 'editar_productos'),
  ('precio_producto', 'precio_producto_crear', 'editar_productos'), ('precio_producto', 'precio_producto_cambiar', 'editar_productos'),
  ('seccion_producto', 'seccion_producto_crear', 'editar_productos'), ('seccion_producto', 'seccion_producto_cambiar', 'editar_productos'),
  ('producto_punto', 'producto_punto_crear', 'editar_productos'), ('producto_punto', 'producto_punto_cambiar', 'editar_productos'),
  ('tipo_venta', 'tipo_venta_crear', 'editar_productos'), ('tipo_venta', 'tipo_venta_cambiar', 'editar_productos'),
  -- Puntos, datáfonos, medios, cuentas y lo administrativo de días y metas viejas
  ('punto_venta', 'punto_venta_crear', 'editar_puntos'), ('punto_venta', 'punto_venta_cambiar', 'editar_puntos'),
  ('medio_pago', 'medio_pago_crear', 'editar_puntos'), ('medio_pago', 'medio_pago_cambiar', 'editar_puntos'),
  ('terminal_datafono', 'terminal_datafono_crear', 'editar_puntos'), ('terminal_datafono', 'terminal_datafono_cambiar', 'editar_puntos'),
  ('cuenta_recaudo', 'cuenta_recaudo_crear', 'editar_puntos'), ('cuenta_recaudo', 'cuenta_recaudo_cambiar', 'editar_puntos'),
  ('codigo_recaudo', 'codigo_recaudo_crear', 'editar_puntos'), ('codigo_recaudo', 'codigo_recaudo_cambiar', 'editar_puntos'),
  ('asesora', 'asesora_ver', 'ver_ventas'),
  ('jornada', 'jornada_cambiar', 'editar_puntos'),
  ('meta', 'meta_crear', 'editar_puntos'), ('meta', 'meta_cambiar', 'editar_puntos'),
  -- Empresa, configuración, usuarios, roles y auditoría
  ('empresa', 'empresa_cambiar', 'ajustes_empresa'),
  ('empresa_config', 'empresa_config_crear', 'ajustes_empresa'), ('empresa_config', 'empresa_config_cambiar', 'ajustes_empresa'),
  ('perfil_fuente', 'perfil_fuente_crear', 'ajustes_empresa'), ('perfil_fuente', 'perfil_fuente_cambiar', 'ajustes_empresa'),
  ('usuario', 'usuario_ver', 'ver_usuarios'), ('usuario', 'usuario_crear', 'gestionar_usuarios'),
  ('usuario', 'usuario_cambiar', 'gestionar_usuarios'),
  ('auditoria', 'auditoria_ver', 'ver_auditoria'),
  ('rol', 'rol_crear', 'gestionar_roles'), ('rol', 'rol_cambiar', 'gestionar_roles'),
  ('rol_permiso', 'rol_permiso_crear', 'gestionar_roles'), ('rol_permiso', 'rol_permiso_cambiar', 'gestionar_roles');

-- Políticas que se pasan a mano (combinan rol con punto o con otra condición): sesion_formacion_*,
-- meta_periodo_crear y rol_ver. Abajo, en la sección 5.
create temp table a_mano (tabla text, politica text);
insert into a_mano values ('sesion_formacion', 'sesion_formacion_ver'), ('sesion_formacion', 'sesion_formacion_crear'),
  ('sesion_formacion', 'sesion_formacion_cambiar'), ('meta_periodo', 'meta_periodo_crear'), ('rol', 'rol_ver');

-- 4. Comprobación y cambio automático
do $$
declare
  pol record;
  v_perm text;
  v_grupo text[];
  v_texto text;
  v_rol text;
  v_tiene boolean;
  v_using text;
  v_check text;
  -- archivo_importado_ver_equipo da a lider y responsable lo que ya daba; que dueño, encargada y soporte
  -- también lo tengan por aquí no cambia nada: ya lo ven por archivo_importado_ver.
  v_union_ok text[] := array['archivo_importado.archivo_importado_ver_equipo'];
begin
  for pol in
    select tablename, policyname, cmd, qual, with_check from pg_policies
    where schemaname = 'public' and (coalesce(qual, '') ~ 'tiene_rol|rol_actual' or coalesce(with_check, '') ~ 'tiene_rol|rol_actual')
  loop
    continue when exists (select 1 from a_mano m where m.tabla = pol.tablename and m.politica = pol.policyname);
    select e.permiso into v_perm from equivalencia e where e.tabla = pol.tablename and e.politica = pol.policyname;
    if v_perm is null then
      raise exception 'Sin equivalencia para la política %.%', pol.tablename, pol.policyname;
    end if;
    v_texto := coalesce(pol.qual, '') || ' ' || coalesce(pol.with_check, '');
    if v_texto ~ 'rol_actual' or (select count(*) from regexp_matches(v_texto, 'tiene_rol\(', 'g')) <> 1
       and pol.qual is not null and pol.with_check is not null and pol.qual ~ 'tiene_rol' and pol.with_check ~ 'tiene_rol' then
      raise exception 'La política %.% tiene una forma que se pasa a mano', pol.tablename, pol.policyname;
    end if;
    -- El grupo de roles de la política.
    v_grupo := (select array_agg(m[1]) from regexp_matches(substring(v_texto from 'tiene_rol\(ARRAY\[([^\]]*)\]'), '''([a-z_]+)''', 'g') as m);
    -- Celda por celda, para los 7 roles de hoy.
    if not ((pol.tablename || '.' || pol.policyname) = any (v_union_ok)) then
      foreach v_rol in array array['dueno', 'encargada', 'finanzas', 'asesora', 'soporte', 'lider', 'responsable_punto'] loop
        v_tiene := v_perm = any (app.permisos_base(v_rol));
        if (v_rol = any (v_grupo)) <> v_tiene then
          raise exception 'No coincide %.%: el rol % % estaba y % tiene «%»', pol.tablename, pol.policyname, v_rol,
            case when v_rol = any (v_grupo) then 'sí' else 'no' end, case when v_tiene then 'sí' else 'no' end, v_perm;
        end if;
      end loop;
    end if;
    -- El cambio: app.tiene_rol(ARRAY[...]) → app.tiene_permiso('...').
    v_using := regexp_replace(pol.qual, 'app\.tiene_rol\(ARRAY\[[^\]]*\]\)', format('app.tiene_permiso(%L)', v_perm), 'g');
    v_check := regexp_replace(pol.with_check, 'app\.tiene_rol\(ARRAY\[[^\]]*\]\)', format('app.tiene_permiso(%L)', v_perm), 'g');
    if pol.qual is not null and pol.with_check is not null then
      execute format('alter policy %I on public.%I using (%s) with check (%s)', pol.policyname, pol.tablename, v_using, v_check);
    elsif pol.qual is not null then
      execute format('alter policy %I on public.%I using (%s)', pol.policyname, pol.tablename, v_using);
    else
      execute format('alter policy %I on public.%I with check (%s)', pol.policyname, pol.tablename, v_check);
    end if;
  end loop;
end $$;

-- 5. Las que combinan rol y punto u otra condición
alter policy sesion_formacion_ver on public.sesion_formacion
  using (empresa_id = app.empresa_actual() and app.tiene_permiso('registrar_acompanamiento')
         and (app.mi_punto() is null or punto_id is null or punto_id = app.mi_punto()));
alter policy sesion_formacion_crear on public.sesion_formacion
  with check (empresa_id = app.empresa_actual() and app.tiene_permiso('registrar_acompanamiento')
              and (app.mi_punto() is null or punto_id = app.mi_punto()));
alter policy sesion_formacion_cambiar on public.sesion_formacion
  using (empresa_id = app.empresa_actual() and app.tiene_permiso('registrar_acompanamiento')
         and (app.mi_punto() is null or punto_id = app.mi_punto()))
  with check (empresa_id = app.empresa_actual() and app.tiene_permiso('registrar_acompanamiento')
              and (app.mi_punto() is null or punto_id = app.mi_punto()));
alter policy meta_periodo_crear on public.meta_periodo
  with check (empresa_id = app.empresa_actual()
              and (app.tiene_permiso('poner_metas') or (app.tiene_permiso('subir_archivos') and archivo_id is not null)));
alter policy rol_ver on public.rol
  using (empresa_id = app.empresa_actual() and (not sistema or app.es_soporte()));

-- 6. Funciones de ayuda: la misma regla, con permisos y alcance
create or replace function app.ve_punto(p_punto uuid)
returns boolean language sql stable security definer set search_path = ''
as $$ select app.puede_en_punto('ver_ventas', p_punto) $$;

create or replace function app.ve_equipo(p_punto uuid)
returns boolean language sql stable security definer set search_path = ''
as $$ select app.puede_en_punto('ver_acompanamiento', p_punto) $$;

create or replace function app.registra_dia(p_punto uuid)
returns boolean language sql stable security definer set search_path = ''
as $$ select app.puede_en_punto('registrar_dia', p_punto) $$;

create or replace function app.ve_persona(p_asesora uuid)
returns boolean language sql stable security definer set search_path = ''
as $$
  select app.tiene_permiso('ver_acompanamiento')
     and (app.mi_punto() is null
          or exists (select 1 from public.asesora_punto ap
                     where ap.asesora_id = p_asesora and ap.punto_id = app.mi_punto() and ap.empresa_id = app.empresa_actual()
                       and ap.desde <= app.hoy() and (ap.hasta is null or ap.hasta >= app.hoy())))
$$;

create or replace function app.guardar_config_equipo(p jsonb)
returns void
language plpgsql security definer set search_path = ''
as $$
begin
  if not app.tiene_permiso('ajustes_equipo') then
    raise exception 'Sin permiso para cambiar la configuración de equipo' using errcode = '42501';
  end if;
  update public.empresa_config set
    equipo_umbral_cumplimiento = case when p ? 'equipo_umbral_cumplimiento'
      then (p ->> 'equipo_umbral_cumplimiento')::int else equipo_umbral_cumplimiento end,
    equipo_umbral_dias_sin_seguimiento = case when p ? 'equipo_umbral_dias_sin_seguimiento'
      then (p ->> 'equipo_umbral_dias_sin_seguimiento')::int else equipo_umbral_dias_sin_seguimiento end,
    equipo_umbral_compromisos_vencidos = case when p ? 'equipo_umbral_compromisos_vencidos'
      then (p ->> 'equipo_umbral_compromisos_vencidos')::int else equipo_umbral_compromisos_vencidos end,
    equipo_dias_proximos = case when p ? 'equipo_dias_proximos'
      then (p ->> 'equipo_dias_proximos')::int else equipo_dias_proximos end
  where empresa_id = app.empresa_actual();
end;
$$;

-- 7. Las demás funciones: solo cambia la revisión de rol (cada grupo coincide con su permiso para los
-- 7 roles de hoy: dueño y encargada = desbloquear_dia; dueño, encargada y soporte = editar_productos;
-- dueño, encargada, finanzas y soporte = subir_archivos; dueño, encargada, soporte y lider = ajustes_equipo;
-- cerrar el día: dueño y encargada en todos los puntos, asesora y responsable en el suyo = cerrar_dia).
do $$
declare
  c record;
  v_def text;
  v_nueva text;
begin
  for c in select * from (values
    ('al_cambiar_estado', $r$app\.tiene_rol\(array\['dueno', 'encargada'\]\)$r$, $r$app.tiene_permiso('desbloquear_dia')$r$),
    ('desbloquear_dia', $r$app\.tiene_rol\(array\['dueno', 'encargada'\]\)$r$, $r$app.tiene_permiso('desbloquear_dia')$r$),
    ('cambiar_precio', $r$app\.tiene_rol\(array\['dueno', 'encargada', 'soporte'\]\)$r$, $r$app.tiene_permiso('editar_productos')$r$),
    ('candado_detalle', $r$app\.tiene_rol\(array\['dueno', 'encargada', 'finanzas', 'soporte'\]\)$r$, $r$app.tiene_permiso('subir_archivos')$r$),
    ('candado_por_jornada', $r$app\.tiene_rol\(array\['dueno', 'encargada', 'finanzas', 'soporte'\]\)$r$, $r$app.tiene_permiso('subir_archivos')$r$),
    ('usar_plantilla_formacion', $r$app\.tiene_rol\(array\['dueno', 'encargada', 'soporte', 'lider'\]\)$r$, $r$app.tiene_permiso('ajustes_equipo')$r$),
    ('cerrar_dias', $r$\(app\.tiene_rol\(array\['dueno', 'encargada'\]\)\s+or \(app\.tiene_rol\(array\['asesora', 'responsable_punto'\]\) and j\.punto_id = app\.punto_actual\(\)\)\)$r$,
                    $r$app.puede_en_punto('cerrar_dia', j.punto_id)$r$)
  ) as t (fn, patron, reemplazo)
  loop
    select pg_get_functiondef(p.oid) into v_def from pg_proc p join pg_namespace n on n.oid = p.pronamespace
    where n.nspname = 'app' and p.proname = c.fn;
    v_nueva := regexp_replace(v_def, c.patron, c.reemplazo, 'g');
    if v_nueva = v_def or v_nueva ~ 'tiene_rol|rol_actual' then
      raise exception 'La función app.% no quedó pasada a permisos', c.fn;
    end if;
    execute v_nueva;
  end loop;
end $$;

-- La venta por producto (0018): todos los puntos si tiene ver_ventas y no tiene punto; si tiene punto, solo ese.
create or replace function app.reporte_venta_producto(p_desde date, p_hasta date)
returns table (mes text, punto_id uuid, producto_id uuid, producto text, cantidad bigint, valor bigint,
               descuento bigint, regalos bigint)
language plpgsql stable security definer set search_path = ''
as $$
declare
  v_empresa uuid := app.empresa_actual();
  v_ve      boolean := app.tiene_permiso('ver_ventas');
  v_punto   uuid := app.mi_punto();
begin
  if v_empresa is null or not v_ve then
    return;
  end if;
  return query
  with dias as (
    select j.id, j.fecha, j.punto_id
    from public.jornada j
    where j.empresa_id = v_empresa and j.fecha between p_desde and p_hasta
      and (v_punto is null or j.punto_id = v_punto)
  ), ventas as (
    select v.id, d.fecha, d.punto_id
    from dias d
    join public.venta v on v.jornada_id = d.id and not v.anulada
  )
  select to_char(x.fecha, 'YYYY-MM'), x.punto_id, dt.producto_id,
         coalesce(p.nombre, min(dt.texto_producto)),
         sum(dt.cantidad)::bigint, sum(dt.valor)::bigint, sum(dt.descuento)::bigint, sum(dt.regalos)::bigint
  from ventas x
  join public.venta_detalle dt on dt.venta_id = x.id
  left join public.archivo_importado a on a.id = dt.archivo_id
  left join public.producto p on p.id = dt.producto_id
  where dt.archivo_id is null or a.estado = 'cargado'
  group by 1, 2, 3, p.nombre, case when dt.producto_id is null then app.normalizar_texto(dt.texto_producto) end;
end;
$$;

-- 8. Comprobación final: ninguna política ni función de la app pregunta ya por roles fijos.
do $$
begin
  if exists (select 1 from pg_policies where schemaname = 'public'
             and (coalesce(qual, '') ~ 'tiene_rol|rol_actual' or coalesce(with_check, '') ~ 'tiene_rol|rol_actual')) then
    raise exception 'Quedó una política con roles fijos';
  end if;
  if exists (select 1 from pg_proc p join pg_namespace n on n.oid = p.pronamespace
             where n.nspname in ('app', 'public') and p.prosrc ~ 'tiene_rol\(|rol_actual\(\)|punto_actual\(\)'
               and p.proname not in ('tiene_rol', 'rol_actual', 'punto_actual')) then
    raise exception 'Quedó una función con roles fijos';
  end if;
end $$;
