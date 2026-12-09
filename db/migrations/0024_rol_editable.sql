-- =============================================================================
-- 0024_rol_editable.sql
-- Corrige el freno de «siempre queda alguien que administre usuarios» (0020).
--
-- app.revisar_ultimo_administrador() corre en tres tablas (usuario, rol, rol_permiso) y miraba
-- old.rol_id en todas. La tabla rol no tiene esa columna, así que cualquier cambio a un rol
-- (nombre, descripción, activar o desactivar) fallaba con «record old has no field rol_id».
-- Lo encontró la prueba de navegador de la pantalla de Roles (9 dic 2026). Ahora old.rol_id solo
-- se mira cuando el cambio es de un usuario. La regla no cambia:
--   * Si después del cambio queda alguien activo con gestionar_usuarios (sin contar soporte), pasa.
--   * Si no queda: en rol y rol_permiso se rechaza; en usuario se rechaza solo si esa persona era
--     quien administraba (así no se le impide nada a una empresa que ya estaba sin administrador).
-- =============================================================================

create or replace function app.revisar_ultimo_administrador()
returns trigger language plpgsql security definer set search_path = ''
as $$
declare
  v_quitaba boolean := true;
begin
  if app.queda_quien_administre(new.empresa_id) then
    return new;
  end if;
  if tg_table_name = 'usuario' then
    select exists (select 1 from public.rol r join public.rol_permiso rp on rp.rol_id = r.id
                   where r.id = old.rol_id and rp.permiso = 'gestionar_usuarios' and rp.activo and r.activo and not r.sistema)
      into v_quitaba;
  end if;
  if v_quitaba then
    raise exception 'Tiene que quedar al menos una persona que administre usuarios' using errcode = '23514';
  end if;
  return new;
end;
$$;
