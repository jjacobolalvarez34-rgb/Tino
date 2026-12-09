"use client";
// Usuarios: quién entra a Tino, con qué rol y en qué puntos. Con el permiso gestionar_usuarios.
// El rol es cualquiera de la empresa (Configuración › Roles); el alcance es un punto o todos. Crear no manda ningún
// correo: Tino da una clave temporal que se muestra una sola vez para entregarla en persona, y la
// persona la cambia la primera vez que entra. Invitar por correo queda para cuando haya correo.
import { useEffect, useState } from "react";
import { Marco, useMarco } from "@/components/Marco";
import { Avatar } from "@/components/Avatar";
import { Icono } from "@/components/Iconos";
import { puntos as leerPuntos } from "@/lib/datos";
import { fechaHora } from "@/lib/formato";
import { base, textoDeError } from "@/lib/supabase";

export default function PaginaUsuarios() {
  return <Marco><Usuarios /></Marco>;
}

type Usuario = { id: string; nombre: string; rol: string; rol_id: string | null; punto_id: string | null; activo: boolean; correo: string;
  ultimo_ingreso: string | null; invitado_en: string | null; clave_temporal: boolean; es_yo: boolean };
type Entrega = { nombre: string; correo: string; clave: string };

const CON_PUNTO = ["asesora", "responsable_punto"];
export type RolCorto = { id: string; nombre: string; equivale: string | null; sistema: boolean; activo: boolean };

async function api(metodo: "GET" | "POST", cuerpo?: Record<string, unknown>) {
  const { data } = await base().auth.getSession();
  const r = await fetch("/api/usuarios", {
    method: metodo, headers: { "Content-Type": "application/json", Authorization: `Bearer ${data.session?.access_token ?? ""}` },
    body: cuerpo ? JSON.stringify(cuerpo) : undefined,
  });
  const j = await r.json().catch(() => ({}));
  if (!r.ok) throw new Error(j.error ?? "Algo salió mal.");
  return j;
}

function Usuarios() {
  const { avisar, config, puede: permite } = useMarco();
  const t = config.textos;
  const [roles, setRoles] = useState<RolCorto[]>([]);
  const [lista, setLista] = useState<Usuario[] | null>(null);
  const [puntos, setPuntos] = useState<Record<string, string>>({});
  const [error, setError] = useState("");
  const [nuevo, setNuevo] = useState(false);
  const [confirmar, setConfirmar] = useState<{ u: Usuario; accion: "invitar" | "recuperar" | "desactivar" | "clave_temporal" } | null>(null);
  const [entrega, setEntrega] = useState<Entrega | null>(null);
  const [editando, setEditando] = useState<string | null>(null);
  const [recarga, setRecarga] = useState(0);
  const puede = permite("gestionar_usuarios");

  useEffect(() => {
    if (!puede) return;
    Promise.all([api("GET"), leerPuntos(), base().from("rol").select("id,nombre,equivale,sistema,activo").order("nombre")])
      .then(([r, p, ro]) => { setLista(r.usuarios); setPuntos(p); setRoles((ro.data as RolCorto[] | null) ?? []); })
      .catch((e) => setError(textoDeError(e)));
  }, [recarga, puede]);

  async function hacer(cuerpo: Record<string, unknown>, ok: string, quien?: { nombre: string; correo: string }) {
    try {
      const r = await api("POST", cuerpo);
      avisar(ok); setConfirmar(null); setEditando(null); setNuevo(false); setRecarga((x) => x + 1);
      if (r.clave && quien) setEntrega({ ...quien, clave: r.clave });
    }
    catch (e) { avisar(textoDeError(e)); }
  }

  function estado(u: Usuario) {
    if (!u.activo) return <span className="chip c-neu">Desactivado</span>;
    if (u.clave_temporal) return <span className="chip c-rev">▲ Clave temporal: la cambia al entrar</span>;
    if (u.ultimo_ingreso) return <span className="chip c-ok">● Activo · entró {fechaHora(u.ultimo_ingreso)}</span>;
    if (u.invitado_en) return <span className="chip c-esp">Invitado {fechaHora(u.invitado_en)}</span>;
    return <span className="chip c-rev">▲ Sin invitar</span>;
  }

  const nombreRol = (u: Usuario) => roles.find((r) => r.id === u.rol_id)?.nombre ?? "Sin rol";
  if (!puede) return <div className="nota aviso"><span>Su usuario no administra los usuarios. Si lo necesita, pídaselo al dueño.</span></div>;
  return (
    <>
      <header className="m-encabezado">
        <h1>Usuarios</h1>
        <p className="m-contexto">Quién entra a Tino, con qué rol y en qué {t.puntos}. Lo que puede hacer cada rol se cambia en Configuración › Roles. Crear un usuario no manda ningún correo: Tino le da una clave temporal para entregarla en persona, y la primera vez que entre se la pide cambiar.</p>
      </header>
      {error && <div className="nota mal" role="alert"><b>{error}</b></div>}
      {entrega && <ClaveTemporal entrega={entrega} alCerrar={() => setEntrega(null)} />}
      {!nuevo
        ? <button className="boton secundario" style={{ alignSelf: "flex-start" }} onClick={() => setNuevo(true)}><Icono id="mas" />Nuevo usuario</button>
        : <Formulario roles={roles} puntos={puntos} alCerrar={() => setNuevo(false)}
            alGuardar={(c) => hacer({ accion: "crear", ...c }, "Usuario creado", { nombre: c.nombre, correo: c.correo })} />}
      {!lista && !error && [0, 1, 2].map((i) => <div key={i} className="m-esqueleto" style={{ height: 64 }} />)}
      {lista && (
        <ul className="m-lista">
          {lista.map((u) => (
            <li key={u.id} className="m-usuario">
              <div className="m-usuario-quien">
                <Avatar id={u.id} nombre={u.nombre} />
                <span className="m-fila-texto">
                  <b>{u.nombre}{u.es_yo ? " (usted)" : ""}</b>
                  <span>{u.correo} · {nombreRol(u)} · {u.punto_id ? puntos[u.punto_id] ?? "" : `Todos los ${t.puntos}`}</span>
                  <span>{estado(u)}</span>
                </span>
              </div>
              {editando === u.id ? (
                <Formulario roles={roles} puntos={puntos} usuario={u} alCerrar={() => setEditando(null)}
                  alGuardar={(c) => hacer({ accion: "cambiar", id: u.id, rol_id: c.rol_id, punto_id: c.punto_id }, "Cambio guardado")} />
              ) : (
                <div className="m-compromiso-acciones">
                  {u.activo && !u.es_yo && <button className="boton secundario compacto" onClick={() => setConfirmar({ u, accion: "clave_temporal" })}>Clave temporal nueva</button>}
                  {u.activo && !u.ultimo_ingreso && <button className="boton secundario compacto" onClick={() => setConfirmar({ u, accion: "invitar" })}>Invitar</button>}
                  {u.activo && u.ultimo_ingreso && <button className="boton texto compacto" onClick={() => setConfirmar({ u, accion: "recuperar" })}>Recuperar clave</button>}
                  {!u.es_yo && <button className="boton texto compacto" onClick={() => setEditando(u.id)}><Icono id="lapiz" />Rol y {t.punto}</button>}
                  {!u.es_yo && (u.activo
                    ? <button className="boton texto compacto" onClick={() => setConfirmar({ u, accion: "desactivar" })}>Desactivar</button>
                    : <button className="boton texto compacto" onClick={() => hacer({ accion: "activar", id: u.id }, "Activo otra vez")}>Activar</button>)}
                </div>
              )}
              {confirmar?.u.id === u.id && (
                <div className="nota aviso" role="alert">
                  <span className="cuerpo">
                    <b>{confirmar.accion === "desactivar" ? `¿Desactivar a ${u.nombre}?` : confirmar.accion === "invitar" ? `¿Invitar a ${u.nombre}?`
                      : confirmar.accion === "clave_temporal" ? `¿Darle a ${u.nombre} una clave temporal nueva?` : `¿Mandar a ${u.nombre} un correo para cambiar la clave?`}</b>
                    <span>{confirmar.accion === "desactivar"
                      ? "Deja de poder entrar desde ya. No se borra nada: lo que registró se queda y lo puede activar otra vez."
                      : confirmar.accion === "clave_temporal"
                        ? "Su clave de ahora deja de servir. Tino le muestra la nueva una sola vez para que se la entregue, y al entrar la cambia."
                        : `Le llega un correo a ${u.correo} con un enlace para poner su clave.`}</span>
                    <span className="m-compromiso-acciones">
                      <button className="boton compacto" onClick={() => hacer({ accion: confirmar.accion, id: u.id },
                        confirmar.accion === "desactivar" ? "Desactivado" : confirmar.accion === "clave_temporal" ? "Clave temporal lista" : "Correo enviado",
                        { nombre: u.nombre, correo: u.correo })}>
                        {confirmar.accion === "desactivar" ? "Sí, desactivar" : confirmar.accion === "clave_temporal" ? "Sí, dar clave nueva" : "Sí, enviar el correo"}</button>
                      <button className="boton secundario compacto" onClick={() => setConfirmar(null)}>Cancelar</button>
                    </span>
                  </span>
                </div>
              )}
            </li>
          ))}
        </ul>
      )}
    </>
  );
}

// La clave temporal se ve una sola vez: Tino no la guarda. Se entrega en persona o por un
// mensaje privado, y la persona la cambia al entrar.
function ClaveTemporal({ entrega, alCerrar }: { entrega: Entrega; alCerrar: () => void }) {
  const [copiada, setCopiada] = useState(false);
  async function copiar() {
    try { await navigator.clipboard.writeText(entrega.clave); setCopiada(true); } catch { setCopiada(false); }
  }
  return (
    <div className="nota ok" role="status">
      <span className="cuerpo">
        <b>Clave temporal de {entrega.nombre}</b>
        <span>Entrar con <b>{entrega.correo}</b> y la clave <code className="m-clave">{entrega.clave}</code></span>
        <span className="pequeno">Désela en persona o por un mensaje privado. Tino no la vuelve a mostrar; si se pierde, dele otra. Al entrar la primera vez, Tino le pide cambiarla.</span>
        <span className="m-compromiso-acciones">
          <button className="boton compacto" onClick={copiar}>{copiada ? "Copiada" : "Copiar la clave"}</button>
          <button className="boton secundario compacto" onClick={alCerrar}>Ya la entregué</button>
        </span>
      </span>
    </div>
  );
}

function Formulario({ roles, puntos, usuario, alCerrar, alGuardar }: {
  roles: RolCorto[]; puntos: Record<string, string>; usuario?: Usuario;
  alCerrar: () => void; alGuardar: (c: { correo: string; nombre: string; rol_id: string; punto_id: string | null }) => void;
}) {
  const { config } = useMarco();
  const t = config.textos;
  const activos = roles.filter((r) => r.activo || r.id === usuario?.rol_id);
  const [correo, setCorreo] = useState("");
  const [nombre, setNombre] = useState("");
  const [rol, setRol] = useState(usuario?.rol_id ?? activos.find((r) => r.equivale === "encargada")?.id ?? "");
  const [punto, setPunto] = useState(usuario?.punto_id ?? "");
  const [falta, setFalta] = useState("");
  const necesitaPunto = CON_PUNTO.includes(roles.find((r) => r.id === rol)?.equivale ?? "");
  return (
    <form className="m-form m-tarjeta-suave" onSubmit={(e) => {
      e.preventDefault();
      if (!usuario && !/^[^@\s]+@[^@\s]+\.[^@\s]+$/.test(correo.trim())) { setFalta("Escriba un correo válido."); return; }
      if (!usuario && nombre.trim().length < 3) { setFalta("Escriba el nombre."); return; }
      if (!rol) { setFalta("Elija un rol."); return; }
      if (necesitaPunto && !punto) { setFalta(`Ese rol necesita un ${t.punto}.`); return; }
      alGuardar({ correo: correo.trim(), nombre: nombre.trim(), rol_id: rol, punto_id: punto || null });
    }}>
      {!usuario && <>
        <div className="campo"><label htmlFor="u-nombre">Nombre</label>
          <input id="u-nombre" type="text" value={nombre} onChange={(e) => setNombre(e.target.value)} maxLength={120} autoFocus /></div>
        <div className="campo"><label htmlFor="u-correo">Correo</label>
          <input id="u-correo" type="email" inputMode="email" value={correo} onChange={(e) => setCorreo(e.target.value)} maxLength={160} /></div>
      </>}
      <div className="m-dos">
        <div className="campo"><label htmlFor="u-rol">Rol</label>
          <select id="u-rol" value={rol} onChange={(e) => setRol(e.target.value)}>
            <option value="">Elija el rol</option>
            {activos.map((r) => <option key={r.id} value={r.id}>{r.nombre}{r.activo ? "" : " (desactivado)"}</option>)}
          </select></div>
        <div className="campo"><label htmlFor="u-punto">Qué {t.puntos} ve</label>
          <select id="u-punto" value={punto} onChange={(e) => setPunto(e.target.value)}>
            <option value="">{necesitaPunto ? `Elija el ${t.punto}` : `Todos los ${t.puntos}`}</option>
            {Object.entries(puntos).map(([k, v]) => <option key={k} value={k}>Solo {v}</option>)}
          </select></div>
      </div>
      {falta && <p className="error-campo" role="alert">{falta}</p>}
      <div className="m-pie-acciones">
        <button type="button" className="boton secundario" onClick={alCerrar}>Cancelar</button>
        <button type="submit" className="boton">{usuario ? "Guardar" : "Crear y ver la clave temporal"}</button>
      </div>
    </form>
  );
}
