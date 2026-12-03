"use client";
// Configuración › Productos (0019): el catálogo por secciones. Buscar, crear, editar, ordenar,
// cambiar el precio con fecha (el anterior queda guardado), elegir en qué puntos se vende (ninguno
// marcado = todos) y desactivar. Nada se borra. Editan dueño, encargada y soporte; los demás miran.
import { useEffect, useMemo, useState } from "react";
import { Marco, useMarco } from "@/components/Marco";
import { Icono } from "@/components/Iconos";
import { puntos as leerPuntos } from "@/lib/datos";
import { hoyBogota, pesos } from "@/lib/formato";
import { base, leer, mensaje, textoDeError } from "@/lib/supabase";

export default function PaginaProductos() {
  return <Marco><Productos /></Marco>;
}

type Seccion = { id: string; nombre: string; orden: number; activa: boolean };
type Producto = { id: string; codigo: string; codigo_siigo: string | null; nombre: string; activo: boolean; orden: number;
  seccion_id: string | null; seccion: string | null; precio: number | null; puntos: string[] };
type Abierto = { id: string; que: "editar" | "precio" | "puntos" } | null;

const pesosAEntero = (t: string) => Number(t.replace(/\D/g, "")) || 0;
const formatoPesos = (t: string) => { const n = t.replace(/\D/g, ""); return n ? "$ " + Number(n).toLocaleString("es-CO") : ""; };

function Productos() {
  const { yo, avisar, config, version } = useMarco();
  const t = config.textos;
  const puede = ["dueno", "encargada", "soporte"].includes(yo.rol);
  const [secciones, setSecciones] = useState<Seccion[] | null>(null);
  const [productos, setProductos] = useState<Producto[] | null>(null);
  const [puntos, setPuntos] = useState<Record<string, string>>({});
  const [buscar, setBuscar] = useState("");
  const [inactivos, setInactivos] = useState(false);
  const [abierto, setAbierto] = useState<Abierto>(null);
  const [nuevo, setNuevo] = useState(false);
  const [nuevaSeccion, setNuevaSeccion] = useState("");
  const [error, setError] = useState("");
  const [recarga, setRecarga] = useState(0);

  useEffect(() => {
    Promise.all([
      leer<Seccion>("seccion_producto", "id,nombre,orden,activa", [], "orden"),
      leer<Producto>("v_catalogo", "id,codigo,codigo_siigo,nombre,activo,orden,seccion_id,seccion,precio,puntos", [], "orden"),
      leerPuntos(),
    ]).then(([s, p, pts]) => { setSecciones(s); setProductos(p); setPuntos(pts); }).catch((e) => setError(textoDeError(e)));
  }, [recarga, version]);
  const listo = () => setRecarga((r) => r + 1);

  const grupos = useMemo(() => {
    if (!secciones || !productos) return [];
    const q = buscar.trim().toLowerCase();
    const visibles = productos.filter((p) => (inactivos ? !p.activo : p.activo)
      && (!q || p.nombre.toLowerCase().includes(q) || p.codigo.toLowerCase().includes(q) || (p.codigo_siigo ?? "").toLowerCase().includes(q)));
    const orden = [...secciones].sort((a, b) => a.orden - b.orden || a.nombre.localeCompare(b.nombre, "es"));
    const g = orden.map((s) => ({ seccion: s as Seccion | null, productos: visibles.filter((p) => p.seccion_id === s.id) }));
    g.push({ seccion: null, productos: visibles.filter((p) => !p.seccion_id) });
    return g.filter((x) => x.productos.length || (x.seccion && !q && !inactivos)).map((x) => ({
      ...x, productos: x.productos.sort((a, b) => a.orden - b.orden || a.nombre.localeCompare(b.nombre, "es")) }));
  }, [secciones, productos, buscar, inactivos]);

  async function hacer(accion: () => PromiseLike<{ error: { code?: string; message?: string } | null }>, ok: string, errores: Record<string, string> = {}) {
    const { error: er } = await accion();
    if (er) { avisar(errores[er.code ?? ""] ?? mensaje(er)); return false; }
    avisar(ok); setAbierto(null); listo(); return true;
  }

  async function mover(lista: Producto[], i: number, d: -1 | 1) {
    const j = i + d;
    if (j < 0 || j >= lista.length) return;
    // Se reescribe el orden de la sección completa (0, 10, 20…) para que subir y bajar siempre funcione.
    const nueva = [...lista];
    [nueva[i], nueva[j]] = [nueva[j], nueva[i]];
    for (const [k, p] of nueva.entries()) {
      if (p.orden === k * 10) continue;
      const { error: er } = await base().from("producto").update({ orden: k * 10 }).eq("id", p.id);
      if (er) { avisar(mensaje(er)); return; }
    }
    listo();
  }
  async function moverSeccion(i: number, d: -1 | 1) {
    if (!secciones) return;
    const lista = [...secciones].sort((a, b) => a.orden - b.orden);
    const j = i + d;
    if (j < 0 || j >= lista.length) return;
    [lista[i], lista[j]] = [lista[j], lista[i]];
    for (const [k, s] of lista.entries()) {
      if (s.orden === k * 10) continue;
      const { error: er } = await base().from("seccion_producto").update({ orden: k * 10 }).eq("id", s.id);
      if (er) { avisar(mensaje(er)); return; }
    }
    listo();
  }

  const total = productos?.filter((p) => p.activo).length ?? 0;
  return (
    <>
      <header className="m-encabezado">
        <h1>Productos</h1>
        <p className="m-contexto">{productos ? `${total} producto${total === 1 ? "" : "s"} activo${total === 1 ? "" : "s"} en ${secciones?.filter((s) => s.activa).length ?? 0} ${(secciones?.filter((s) => s.activa).length ?? 0) === 1 ? "sección" : "secciones"}` : "Cargando…"}. Nada se borra: lo que ya no se venda, desactívelo.</p>
      </header>
      <div className="m-filtros">
        <input type="search" aria-label="Buscar producto" placeholder="Buscar por nombre o código" value={buscar} onChange={(e) => setBuscar(e.target.value)} />
        <div className="m-segmentos m-segmentos-chicos" role="group" aria-label="Mostrar">
          <button className="m-segmento" aria-pressed={!inactivos} onClick={() => setInactivos(false)}>Activos</button>
          <button className="m-segmento" aria-pressed={inactivos} onClick={() => setInactivos(true)}>Desactivados</button>
        </div>
      </div>
      {puede && (
        <div className="m-pie-acciones" style={{ justifyContent: "flex-start" }}>
          <button className="boton" onClick={() => setNuevo(true)}><Icono id="mas" />Nuevo producto</button>
          <form className="m-agregar" onSubmit={async (e) => {
            e.preventDefault();
            const nombre = nuevaSeccion.trim();
            if (!nombre || !secciones) return;
            const orden = Math.max(0, ...secciones.map((s) => s.orden)) + 10;
            if (await hacer(() => base().from("seccion_producto").insert({ empresa_id: yo.empresa_id, nombre, orden }), "Sección creada",
              { "23505": "Ya hay una sección con ese nombre." })) setNuevaSeccion("");
          }}>
            <input type="text" aria-label="Nueva sección" placeholder="Nueva sección (ej.: Shampoos)" maxLength={60} value={nuevaSeccion} onChange={(e) => setNuevaSeccion(e.target.value)} />
            <button className="boton secundario compacto" type="submit"><Icono id="mas" />Agregar sección</button>
          </form>
        </div>
      )}
      {nuevo && secciones && <FormProducto secciones={secciones} alCerrar={() => setNuevo(false)} alGuardar={async (f) => {
        const { data, error: er } = await base().from("producto").insert({ empresa_id: yo.empresa_id, codigo: f.codigo, nombre: f.nombre,
          codigo_siigo: f.codigo_siigo || null, seccion_id: f.seccion_id || null, orden: 9999 }).select("id");
        if (er) { avisar(er.code === "23505" ? "Ya hay un producto con ese código." : mensaje(er)); return; }
        if (f.precio > 0) {
          const { error: e2 } = await base().rpc("cambiar_precio", { p_producto: data![0].id, p_precio: f.precio, p_desde: hoyBogota() });
          if (e2) { avisar(mensaje(e2)); }
        }
        avisar("Producto creado"); setNuevo(false); listo();
      }} />}
      {error && <div className="nota mal" role="alert"><b>{error}</b></div>}
      {(!secciones || !productos) && !error && [0, 1, 2].map((i) => <div key={i} className="m-esqueleto" style={{ height: 80 }} />)}
      {secciones && productos && !grupos.length && <p className="m-vacio">{buscar ? "Ningún producto coincide." : inactivos ? "No hay productos desactivados." : "Todavía no hay productos. Cree el primero."}</p>}

      {grupos.map((g, gi) => {
        const idx = secciones ? [...secciones].sort((a, b) => a.orden - b.orden).findIndex((s) => s.id === g.seccion?.id) : -1;
        return (
          <section key={g.seccion?.id ?? "sin"} className="m-grupo" aria-label={g.seccion?.nombre ?? "Sin sección"}>
            <div className="m-seccion-cabeza">
              <h2>{g.seccion?.nombre ?? "Sin sección"}<span className="m-cuenta num">{g.productos.length}</span>
                {g.seccion && !g.seccion.activa && <span className="chip c-neu">Desactivada</span>}</h2>
              {puede && g.seccion && (
                <span className="m-compromiso-acciones">
                  <button className="m-icono-boton" aria-label={`Subir la sección ${g.seccion.nombre}`} disabled={idx <= 0} onClick={() => moverSeccion(idx, -1)}>↑</button>
                  <button className="m-icono-boton" aria-label={`Bajar la sección ${g.seccion.nombre}`} disabled={idx < 0 || idx >= (secciones?.length ?? 0) - 1} onClick={() => moverSeccion(idx, 1)}>↓</button>
                  <button className="boton texto compacto" onClick={() => hacer(() => base().from("seccion_producto").update({ activa: !g.seccion!.activa }).eq("id", g.seccion!.id),
                    g.seccion!.activa ? "Sección desactivada: sus productos dejan de salir en la app" : "Sección activada")}>{g.seccion.activa ? "Desactivar" : "Activar"}</button>
                </span>
              )}
            </div>
            {!g.productos.length && <p className="m-frase-nota">Sin productos todavía.</p>}
            <ul className="m-lista">
              {g.productos.map((p, i) => (
                <li key={p.id} className="m-producto">
                  <div className="m-producto-fila">
                    <span className="m-fila-texto">
                      <b className={p.activo ? "" : "t-neu"}>{p.nombre}</b>
                      <span>{p.codigo}{p.codigo_siigo ? ` · Siigo ${p.codigo_siigo}` : ""} · {p.puntos.length ? `${p.puntos.length} ${p.puntos.length === 1 ? t.punto : t.puntos}` : `Todos los ${t.puntos}`}</span>
                    </span>
                    <span className="m-producto-precio num">{p.precio != null ? pesos(p.precio) : <span className="m-sin-datos">Sin precio</span>}</span>
                  </div>
                  {puede && (
                    <div className="m-compromiso-acciones">
                      <button className="m-icono-boton" aria-label={`Subir ${p.nombre}`} disabled={i === 0} onClick={() => mover(g.productos, i, -1)}>↑</button>
                      <button className="m-icono-boton" aria-label={`Bajar ${p.nombre}`} disabled={i === g.productos.length - 1} onClick={() => mover(g.productos, i, 1)}>↓</button>
                      <button className="boton texto compacto" onClick={() => setAbierto({ id: p.id, que: "editar" })}><Icono id="lapiz" />Editar</button>
                      <button className="boton texto compacto" onClick={() => setAbierto({ id: p.id, que: "precio" })}>Precio</button>
                      <button className="boton texto compacto" onClick={() => setAbierto({ id: p.id, que: "puntos" })}><Icono id="tienda" />{t.Puntos}</button>
                      <button className="boton texto compacto" onClick={() => hacer(() => base().from("producto").update({ activo: !p.activo }).eq("id", p.id),
                        p.activo ? "Desactivado: deja de salir en la app; su historia queda" : "Activado")}>{p.activo ? "Desactivar" : "Activar"}</button>
                    </div>
                  )}
                  {abierto?.id === p.id && abierto.que === "editar" && secciones && (
                    <FormProducto secciones={secciones} producto={p} alCerrar={() => setAbierto(null)} alGuardar={(f) => {
                      hacer(() => base().from("producto").update({ nombre: f.nombre, codigo_siigo: f.codigo_siigo || null, seccion_id: f.seccion_id || null }).eq("id", p.id), "Guardado");
                    }} />
                  )}
                  {abierto?.id === p.id && abierto.que === "precio" && (
                    <FormPrecio actual={p.precio} alCerrar={() => setAbierto(null)} alGuardar={(precio, desde) =>
                      hacer(() => base().rpc("cambiar_precio", { p_producto: p.id, p_precio: precio, p_desde: desde }),
                        "Precio cambiado. El anterior queda guardado con su fecha.", { "23P01": "Ya hay un precio desde esa fecha o después: elija una fecha posterior." })} />
                  )}
                  {abierto?.id === p.id && abierto.que === "puntos" && (
                    <FormPuntos producto={p} puntos={puntos} alCerrar={() => setAbierto(null)} alListo={() => { setAbierto(null); listo(); }} />
                  )}
                </li>
              ))}
            </ul>
          </section>
        );
      })}
    </>
  );
}

function FormProducto({ secciones, producto, alCerrar, alGuardar }: {
  secciones: Seccion[]; producto?: Producto; alCerrar: () => void;
  alGuardar: (f: { codigo: string; nombre: string; codigo_siigo: string; seccion_id: string; precio: number }) => void;
}) {
  const [codigo, setCodigo] = useState(producto?.codigo ?? "");
  const [nombre, setNombre] = useState(producto?.nombre ?? "");
  const [siigo, setSiigo] = useState(producto?.codigo_siigo ?? "");
  const [seccion, setSeccion] = useState(producto?.seccion_id ?? "");
  const [precio, setPrecio] = useState("");
  const [error, setError] = useState("");
  return (
    <form className="m-form m-form-caja" onSubmit={(e) => {
      e.preventDefault();
      if (!producto && codigo.trim().length < 1) { setError("Escriba el código."); return; }
      if (nombre.trim().length < 2) { setError("Escriba el nombre."); return; }
      alGuardar({ codigo: codigo.trim(), nombre: nombre.trim(), codigo_siigo: siigo.trim(), seccion_id: seccion, precio: pesosAEntero(precio) });
    }}>
      <div className="m-dos">
        {!producto && <div className="campo"><label htmlFor="p-codigo">Código</label>
          <input id="p-codigo" type="text" maxLength={40} value={codigo} onChange={(e) => setCodigo(e.target.value)} /></div>}
        <div className="campo"><label htmlFor="p-nombre">Nombre</label>
          <input id="p-nombre" type="text" maxLength={120} value={nombre} onChange={(e) => setNombre(e.target.value)} /></div>
        <div className="campo"><label htmlFor="p-seccion">Sección</label>
          <select id="p-seccion" value={seccion} onChange={(e) => setSeccion(e.target.value)}>
            <option value="">Sin sección</option>
            {secciones.filter((s) => s.activa || s.id === seccion).map((s) => <option key={s.id} value={s.id}>{s.nombre}</option>)}
          </select></div>
        <div className="campo"><label htmlFor="p-siigo">Código en el programa de facturación (opcional)</label>
          <input id="p-siigo" type="text" maxLength={40} value={siigo} onChange={(e) => setSiigo(e.target.value)} /></div>
        {!producto && <div className="campo"><label htmlFor="p-precio">Precio (opcional)</label>
          <input id="p-precio" type="text" inputMode="numeric" className="num" placeholder="$ 0" value={precio} onChange={(e) => setPrecio(formatoPesos(e.target.value))} /></div>}
      </div>
      {error && <p className="error-campo" role="alert">{error}</p>}
      <div className="m-pie-acciones">
        <button type="button" className="boton secundario" onClick={alCerrar}>Cancelar</button>
        <button type="submit" className="boton">{producto ? "Guardar" : "Crear producto"}</button>
      </div>
    </form>
  );
}

function FormPrecio({ actual, alCerrar, alGuardar }: { actual: number | null; alCerrar: () => void; alGuardar: (precio: number, desde: string) => void }) {
  const [precio, setPrecio] = useState("");
  const [desde, setDesde] = useState(hoyBogota());
  return (
    <form className="m-form m-form-caja" onSubmit={(e) => { e.preventDefault(); const n = pesosAEntero(precio); if (n >= 0 && precio) alGuardar(n, desde); }}>
      <p className="m-contexto">Precio de hoy: <b className="num">{actual != null ? pesos(actual) : "sin precio"}</b>. El nuevo empieza en la fecha que elija; el anterior queda guardado y las ventas viejas no cambian.</p>
      <div className="m-dos">
        <div className="campo"><label htmlFor="pr-precio">Precio nuevo</label>
          <input id="pr-precio" type="text" inputMode="numeric" className="num" placeholder="$ 0" value={precio} onChange={(e) => setPrecio(formatoPesos(e.target.value))} /></div>
        <div className="campo"><label htmlFor="pr-desde">Desde</label>
          <input id="pr-desde" type="date" value={desde} onChange={(e) => e.target.value && setDesde(e.target.value)} /></div>
      </div>
      <div className="m-pie-acciones">
        <button type="button" className="boton secundario" onClick={alCerrar}>Cancelar</button>
        <button type="submit" className="boton" disabled={!precio}>Cambiar precio</button>
      </div>
    </form>
  );
}

// Ninguno marcado = se vende en todos. Marcar crea la asignación; desmarcar la cierra (no se borra).
function FormPuntos({ producto, puntos, alCerrar, alListo }: { producto: Producto; puntos: Record<string, string>; alCerrar: () => void; alListo: () => void }) {
  const { yo, avisar, config } = useMarco();
  const t = config.textos;
  const [marcados, setMarcados] = useState<string[]>(producto.puntos);
  const [ocupado, setOcupado] = useState(false);
  async function guardar() {
    setOcupado(true);
    const hoy = hoyBogota();
    const quitar = producto.puntos.filter((x) => !marcados.includes(x));
    const poner = marcados.filter((x) => !producto.puntos.includes(x));
    for (const pid of quitar) {
      const { data } = await base().from("producto_punto").select("id,desde").eq("producto_id", producto.id).eq("punto_id", pid).is("hasta", null);
      for (const f of data ?? []) {
        const hasta = f.desde < hoy ? new Date(Date.parse(hoy) - 86400000).toISOString().slice(0, 10) : f.desde;
        const { error: er } = await base().from("producto_punto").update({ hasta }).eq("id", f.id);
        if (er) { avisar(mensaje(er)); setOcupado(false); return; }
      }
    }
    if (poner.length) {
      const { error: er } = await base().from("producto_punto").insert(poner.map((pid) => ({ empresa_id: yo.empresa_id, producto_id: producto.id, punto_id: pid, desde: hoy })));
      if (er) { avisar(mensaje(er)); setOcupado(false); return; }
    }
    setOcupado(false);
    avisar(marcados.length ? `Se vende en ${marcados.length} ${marcados.length === 1 ? t.punto : t.puntos}` : `Se vende en todos los ${t.puntos}`);
    alListo();
  }
  return (
    <div className="m-form m-form-caja">
      <fieldset className="m-opciones">
        <legend>¿En qué {t.puntos} se vende? Si no marca ninguno, se vende en todos.</legend>
        {Object.entries(puntos).map(([id, n]) => (
          <label key={id} className="m-opcion">
            <input type="checkbox" checked={marcados.includes(id)} onChange={(e) => setMarcados((m) => e.target.checked ? [...m, id] : m.filter((x) => x !== id))} />{n}
          </label>
        ))}
      </fieldset>
      <div className="m-pie-acciones">
        <button type="button" className="boton secundario" onClick={alCerrar}>Cancelar</button>
        <button type="button" className="boton" disabled={ocupado} onClick={guardar}>{ocupado ? "Guardando…" : "Guardar"}</button>
      </div>
    </div>
  );
}
