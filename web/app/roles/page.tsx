"use client";
// Roles (Configuración › Roles, con el permiso gestionar_roles): qué puede hacer cada rol de la
// empresa. Los de arranque (Gerencia, Encargada, Finanzas…) se pueden ajustar; los propios se crean
// desde cero o copiando los permisos de otro. El de soporte de Tino no se ve ni se toca aquí.
// La pantalla solo arma el cambio: la base revisa quién puede y que siempre quede alguien que
// administre usuarios (docs/ROLES.md).
import { useEffect, useMemo, useState } from "react";
import { Marco, useMarco } from "@/components/Marco";
import { Icono } from "@/components/Iconos";
import { base, mensaje, textoDeError } from "@/lib/supabase";

export default function PaginaRoles() {
  return <Marco><Roles /></Marco>;
}

type Rol = { id: string; nombre: string; descripcion: string | null; equivale: string | null; sistema: boolean; activo: boolean };
type Permiso = { codigo: string; nombre: string; grupo: string; orden: number };
type RolPermiso = { id: string; rol_id: string; permiso: string; activo: boolean };

function Roles() {
  const { yo, avisar, puede } = useMarco();
  const [roles, setRoles] = useState<Rol[] | null>(null);
  const [permisos, setPermisos] = useState<Permiso[]>([]);
  const [asignados, setAsignados] = useState<RolPermiso[]>([]);
  const [personas, setPersonas] = useState<Record<string, number>>({});
  const [abierto, setAbierto] = useState<string | null>(null);
  const [nuevo, setNuevo] = useState(false);
  const [error, setError] = useState("");
  const [recarga, setRecarga] = useState(0);
  const permitido = puede("gestionar_roles");

  useEffect(() => {
    if (!permitido) return;
    (async () => {
      try {
        const [r, p, rp, u] = await Promise.all([
          base().from("rol").select("id,nombre,descripcion,equivale,sistema,activo").order("nombre"),
          base().from("permiso").select("codigo,nombre,grupo,orden").order("orden"),
          base().from("rol_permiso").select("id,rol_id,permiso,activo"),
          base().from("usuario").select("rol_id").eq("activo", true),
        ]);
        const er = r.error ?? p.error ?? rp.error ?? u.error;
        if (er) throw new Error(mensaje(er));
        setRoles(((r.data as Rol[]) ?? []).filter((x) => !x.sistema));
        setPermisos((p.data as Permiso[]) ?? []);
        setAsignados((rp.data as RolPermiso[]) ?? []);
        const cuenta: Record<string, number> = {};
        for (const x of (u.data as { rol_id: string | null }[]) ?? []) if (x.rol_id) cuenta[x.rol_id] = (cuenta[x.rol_id] ?? 0) + 1;
        setPersonas(cuenta);
      } catch (e) { setError(textoDeError(e)); }
    })();
  }, [permitido, recarga]);

  const grupos = useMemo(() => {
    const g: { grupo: string; permisos: Permiso[] }[] = [];
    for (const p of permisos) {
      const ultimo = g[g.length - 1];
      if (ultimo && ultimo.grupo === p.grupo) ultimo.permisos.push(p);
      else g.push({ grupo: p.grupo, permisos: [p] });
    }
    return g;
  }, [permisos]);

  const activosDe = (rol: string) => asignados.filter((a) => a.rol_id === rol && a.activo).map((a) => a.permiso);
  const listo = (texto: string) => { avisar(texto); setAbierto(null); setNuevo(false); setRecarga((x) => x + 1); };

  if (!permitido) return <div className="nota aviso"><span>Su usuario no cambia los roles. Si lo necesita, pídaselo al dueño.</span></div>;
  return (
    <>
      <header className="m-encabezado">
        <h1>Roles</h1>
        <p className="m-contexto">Qué puede hacer cada rol. A cada persona se le da un rol en Configuración › Usuarios. Un cambio aquí vale para todas las personas con ese rol desde que vuelven a abrir Tino.</p>
      </header>
      {error && <div className="nota mal" role="alert"><b>{error}</b></div>}
      {!nuevo
        ? <button className="boton secundario" style={{ alignSelf: "flex-start" }} onClick={() => { setNuevo(true); setAbierto(null); }}><Icono id="mas" />Nuevo rol</button>
        : roles && <NuevoRol roles={roles} empresa={yo.empresa_id} activosDe={activosDe} alCerrar={() => setNuevo(false)} alListo={listo} />}
      {!roles && !error && [0, 1, 2].map((i) => <div key={i} className="m-esqueleto" style={{ height: 64 }} />)}
      {roles && (
        <ul className="m-lista">
          {roles.map((r) => (
            <li key={r.id} className="m-usuario">
              <button className="m-fila" aria-expanded={abierto === r.id} onClick={() => { setAbierto(abierto === r.id ? null : r.id); setNuevo(false); }}>
                <span className="m-fila-icono"><Icono id="llave" /></span>
                <span className="m-fila-texto">
                  <b>{r.nombre}</b>
                  <span>{r.descripcion || (r.equivale ? "Rol de arranque de Tino" : "Rol propio de la empresa")}</span>
                  <span>
                    {r.activo
                      ? <span className="chip c-neu">{personas[r.id] ?? 0} {(personas[r.id] ?? 0) === 1 ? "persona" : "personas"} · {activosDe(r.id).length} permisos</span>
                      : <span className="chip c-rev">Desactivado</span>}
                  </span>
                </span>
                <span className="m-girar"><Icono id="derecha" /></span>
              </button>
              {abierto === r.id && (
                <EditarRol rol={r} grupos={grupos} asignados={asignados.filter((a) => a.rol_id === r.id)} empresa={yo.empresa_id}
                  personas={personas[r.id] ?? 0} alCerrar={() => setAbierto(null)} alListo={listo} />
              )}
            </li>
          ))}
        </ul>
      )}
    </>
  );
}

function Casillas({ grupos, marcados, cambiar, deshabilitado }: {
  grupos: { grupo: string; permisos: Permiso[] }[]; marcados: string[]; cambiar: (codigo: string, si: boolean) => void; deshabilitado?: boolean;
}) {
  return (
    <>
      {grupos.map((g) => (
        <fieldset key={g.grupo} className="m-opciones">
          <legend>{g.grupo}</legend>
          {g.permisos.map((p) => (
            <label key={p.codigo} className="m-opcion">
              <input type="checkbox" checked={marcados.includes(p.codigo)} disabled={deshabilitado}
                onChange={(e) => cambiar(p.codigo, e.target.checked)} />{p.nombre}
            </label>
          ))}
        </fieldset>
      ))}
    </>
  );
}

function EditarRol({ rol, grupos, asignados, empresa, personas, alCerrar, alListo }: {
  rol: Rol; grupos: { grupo: string; permisos: Permiso[] }[]; asignados: RolPermiso[]; empresa: string; personas: number;
  alCerrar: () => void; alListo: (texto: string) => void;
}) {
  const { avisar } = useMarco();
  const antes = asignados.filter((a) => a.activo).map((a) => a.permiso);
  const [marcados, setMarcados] = useState<string[]>(antes);
  const [nombre, setNombre] = useState(rol.nombre);
  const [descripcion, setDescripcion] = useState(rol.descripcion ?? "");
  const [ocupado, setOcupado] = useState(false);
  const [desactivar, setDesactivar] = useState(false);
  const cambiar = (c: string, si: boolean) => setMarcados((m) => si ? [...m, c] : m.filter((x) => x !== c));

  async function guardar() {
    if (nombre.trim().length < 3) { avisar("Escriba el nombre del rol."); return; }
    setOcupado(true);
    try {
      if (nombre.trim() !== rol.nombre || descripcion.trim() !== (rol.descripcion ?? "")) {
        const { error } = await base().from("rol").update({ nombre: nombre.trim(), descripcion: descripcion.trim() || null }).eq("id", rol.id);
        if (error) throw new Error(mensaje(error));
      }
      // Primero lo que se agrega y después lo que se quita: así nunca queda un momento sin quien
      // administre usuarios por el orden de los cambios.
      for (const c of marcados.filter((x) => !antes.includes(x))) {
        const fila = asignados.find((a) => a.permiso === c);
        const { error } = fila
          ? await base().from("rol_permiso").update({ activo: true }).eq("id", fila.id)
          : await base().from("rol_permiso").insert({ empresa_id: empresa, rol_id: rol.id, permiso: c });
        if (error) throw new Error(mensaje(error));
      }
      for (const c of antes.filter((x) => !marcados.includes(x))) {
        const fila = asignados.find((a) => a.permiso === c)!;
        const { error } = await base().from("rol_permiso").update({ activo: false }).eq("id", fila.id);
        if (error) throw new Error(mensaje(error));
      }
      alListo(`Rol «${nombre.trim()}» guardado`);
    } catch (e) { avisar(textoDeError(e)); setOcupado(false); }
  }

  async function activo(valor: boolean) {
    setOcupado(true);
    const { error } = await base().from("rol").update({ activo: valor }).eq("id", rol.id);
    setOcupado(false);
    if (error) { avisar(mensaje(error)); return; }
    alListo(valor ? "Rol activo otra vez" : "Rol desactivado");
  }

  if (!rol.activo) {
    return (
      <div className="m-form m-tarjeta-suave">
        <p>Este rol está desactivado: no se le puede dar a nadie. Sus permisos se guardan por si lo vuelve a activar.</p>
        <div className="m-pie-acciones"><button className="boton" disabled={ocupado} onClick={() => activo(true)}>Activar el rol</button></div>
      </div>
    );
  }
  return (
    <div className="m-form m-tarjeta-suave">
      <div className="m-dos">
        <div className="campo"><label htmlFor={`n-${rol.id}`}>Nombre</label>
          <input id={`n-${rol.id}`} type="text" value={nombre} onChange={(e) => setNombre(e.target.value)} maxLength={60} /></div>
        <div className="campo"><label htmlFor={`d-${rol.id}`}>Para qué es (opcional)</label>
          <input id={`d-${rol.id}`} type="text" value={descripcion} onChange={(e) => setDescripcion(e.target.value)} maxLength={140} /></div>
      </div>
      <Casillas grupos={grupos} marcados={marcados} cambiar={cambiar} deshabilitado={ocupado} />
      {personas > 0 && <p className="pequeno">{personas} {personas === 1 ? "persona tiene" : "personas tienen"} este rol: el cambio también es para {personas === 1 ? "ella" : "ellas"}.</p>}
      {desactivar && (
        <div className="nota aviso" role="alert"><span className="cuerpo">
          {personas > 0
            ? <><b>Primero cámbieles el rol a las {personas} {personas === 1 ? "persona" : "personas"} que lo tienen</b><span>Un rol desactivado no da ningún permiso: se quedarían sin poder hacer nada en Tino.</span>
                <span className="m-compromiso-acciones"><button className="boton secundario compacto" onClick={() => setDesactivar(false)}>Entendido</button></span></>
            : <><b>¿Desactivar el rol «{rol.nombre}»?</b><span>No se borra: deja de aparecer al dar roles y lo puede activar otra vez.</span>
                <span className="m-compromiso-acciones">
                  <button className="boton compacto" disabled={ocupado} onClick={() => activo(false)}>Sí, desactivar</button>
                  <button className="boton secundario compacto" onClick={() => setDesactivar(false)}>Cancelar</button>
                </span></>}
        </span></div>
      )}
      <div className="m-pie-acciones">
        {!desactivar && <button type="button" className="boton texto" onClick={() => setDesactivar(true)}>Desactivar el rol</button>}
        <button type="button" className="boton secundario" onClick={alCerrar}>Cancelar</button>
        <button type="button" className="boton" disabled={ocupado} onClick={guardar}>{ocupado ? "Guardando…" : "Guardar"}</button>
      </div>
    </div>
  );
}

function NuevoRol({ roles, empresa, activosDe, alCerrar, alListo }: {
  roles: Rol[]; empresa: string; activosDe: (rol: string) => string[]; alCerrar: () => void; alListo: (texto: string) => void;
}) {
  const { avisar } = useMarco();
  const [nombre, setNombre] = useState("");
  const [descripcion, setDescripcion] = useState("");
  const [plantilla, setPlantilla] = useState("");
  const [ocupado, setOcupado] = useState(false);

  async function crear(e: React.FormEvent) {
    e.preventDefault();
    const n = nombre.trim();
    if (n.length < 3) { avisar("Escriba el nombre del rol."); return; }
    if (roles.some((r) => r.nombre.toLowerCase() === n.toLowerCase())) { avisar("Ya hay un rol con ese nombre."); return; }
    setOcupado(true);
    try {
      const { data, error } = await base().from("rol").insert({ empresa_id: empresa, nombre: n, descripcion: descripcion.trim() || null })
        .select("id").single();
      if (error) throw new Error(mensaje(error));
      const copiar = plantilla ? activosDe(plantilla) : [];
      if (copiar.length) {
        const { error: er } = await base().from("rol_permiso")
          .insert(copiar.map((permiso) => ({ empresa_id: empresa, rol_id: (data as { id: string }).id, permiso })));
        if (er) throw new Error(mensaje(er));
      }
      alListo(copiar.length ? `Rol «${n}» creado con los permisos de «${roles.find((r) => r.id === plantilla)?.nombre}»: ábralo para ajustarlos`
                            : `Rol «${n}» creado: ábralo para darle permisos`);
    } catch (er) { avisar(textoDeError(er)); setOcupado(false); }
  }

  return (
    <form className="m-form m-tarjeta-suave" onSubmit={crear}>
      <div className="m-dos">
        <div className="campo"><label htmlFor="r-nombre">Nombre del rol</label>
          <input id="r-nombre" type="text" value={nombre} onChange={(e) => setNombre(e.target.value)} maxLength={60} autoFocus placeholder="Ej.: Cajera" /></div>
        <div className="campo"><label htmlFor="r-plantilla">Empezar con los permisos de</label>
          <select id="r-plantilla" value={plantilla} onChange={(e) => setPlantilla(e.target.value)}>
            <option value="">Ninguno (sin permisos)</option>
            {roles.filter((r) => r.activo).map((r) => <option key={r.id} value={r.id}>{r.nombre}</option>)}
          </select></div>
      </div>
      <div className="campo"><label htmlFor="r-desc">Para qué es (opcional)</label>
        <input id="r-desc" type="text" value={descripcion} onChange={(e) => setDescripcion(e.target.value)} maxLength={140} /></div>
      <div className="m-pie-acciones">
        <button type="button" className="boton secundario" onClick={alCerrar}>Cancelar</button>
        <button type="submit" className="boton" disabled={ocupado}>{ocupado ? "Creando…" : "Crear el rol"}</button>
      </div>
    </form>
  );
}
