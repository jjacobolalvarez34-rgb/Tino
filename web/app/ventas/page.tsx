"use client";
import { textoDeError } from "@/lib/supabase";
// Ventas: ranking por persona y por punto, con ticket promedio, facturas, cumplimiento de
// la meta y la comparación con el período anterior del mismo largo. «Metas» muestra a TODAS las
// personas (activas o no, hayan vendido o no) con su meta y su cumplimiento (docs/MAPA.md).
import Link from "next/link";
import { useRouter } from "next/navigation";
import { useEffect, useMemo, useState } from "react";
import { Marco, useMarco } from "@/components/Marco";
import { Avatar } from "@/components/Avatar";
import { Icono } from "@/components/Iconos";
import { Tabla } from "@/components/Tabla";
import { yaLoVio } from "@/components/Recorrido";
import { Ayuda, AYUDA_TICKET } from "@/components/Ayuda";
import { puntos as leerPuntos } from "@/lib/datos";
import { anterior, hoy, mesDe, metaDelPeriodo, metas, personas, porPersona, ticket, totales, ultimaFecha, ventas,
  type Meta, type Persona, type Totales, type VentaDia } from "@/lib/equipo";
import { fecha, nombreMes, pesos } from "@/lib/formato";
import { ventaProducto, type VentaProducto } from "@/lib/reportes";

export default function PaginaVentas() {
  return <Marco><Ventas /></Marco>;
}

type Datos = { venta: VentaDia[]; antes: VentaDia[]; metas: Meta[] };
const SIN_PERSONA = "sin-persona";
const pct = (a: number, b: number) => (b > 0 ? Math.round((a / b) * 100) : null);
const cambio = (a: number, b: number) => (b > 0 ? Math.round(((a - b) / b) * 100) : null);

function Variacion({ v }: { v: number | null }) {
  if (v == null) return <span className="m-sin-datos">Sin datos antes</span>;
  return <span className={v >= 0 ? "t-ok" : "t-mal"}>{v >= 0 ? "▲ +" : "▼ −"}{Math.abs(v)} %</span>;
}

function Ventas() {
  const { config, avisar, version, verRecorrido } = useMarco();
  const [revisado, setRevisado] = useState(false);
  const t = config.textos;
  const router = useRouter();
  const [rango, setRango] = useState<[string, string] | null>(null);
  const [vista, setVista] = useState<"personas" | "puntos" | "metas" | "productos">("personas");
  const [productos, setProductos] = useState<VentaProducto[] | null>(null);
  const [puntoProd, setPuntoProd] = useState("");
  const [gente, setGente] = useState<Persona[]>([]);
  const [puntos, setPuntos] = useState<Record<string, string>>({});
  const [d, setD] = useState<Datos | null>(null);
  const [error, setError] = useState("");

  useEffect(() => {
    Promise.all([personas(), leerPuntos(), ultimaFecha()]).then(([g, p, u]) => {
      setGente(g); setPuntos(p);
      const [desde, fin] = mesDe(u && u < mesDe(hoy())[0] ? u : hoy());
      setRango([desde, fin < hoy() ? fin : hoy()]);
    }).catch((e) => setError(textoDeError(e)));
  }, []);

  useEffect(() => {
    if (!rango) return;
    const [ad, ah] = anterior(...rango);
    setD(null);
    Promise.all([ventas(...rango), ventas(ad, ah), metas(...rango)])
      .then(([venta, antes, ms]) => setD({ venta, antes, metas: ms })).catch((e) => setError(textoDeError(e)));
  }, [rango, version]);

  // Venta por producto: solo cuando se abre esa vista (ninguna pantalla carga de más).
  useEffect(() => {
    if (vista !== "productos" || !rango) return;
    setProductos(null);
    ventaProducto(...rango).then(setProductos).catch((e) => setError(textoDeError(e)));
  }, [vista, rango, version]);

  // La primera vez, el recorrido de Ventas sale cuando ya hay datos en pantalla.
  useEffect(() => {
    if (!d || revisado) return;
    setRevisado(true);
    yaLoVio("ventas").then((visto) => { if (!visto) setTimeout(() => verRecorrido("ventas"), 300); });
  }, [d, revisado, verRecorrido]);

  function mes(n: number) {
    if (!rango) return;
    const [a, m] = rango[0].split("-").map(Number);
    const ini = new Date(Date.UTC(a, m - 1 + n, 1)).toISOString().slice(0, 10);
    const [desde, fin] = mesDe(ini);
    setRango([desde, fin < hoy() ? fin : hoy()]);
  }

  const nombre = useMemo(() => new Map(gente.map((g) => [g.id, g])), [gente]);
  const filasPersonas = useMemo(() => {
    if (!d || !rango) return [];
    const ahora = porPersona(d.venta), antes = porPersona(d.antes);
    const filas = [...ahora].map(([id, v]) => {
      const meta = metaDelPeriodo(d.metas, rango[0], rango[1], (m) => m.asesora_id === id);
      return { id, nombre: nombre.get(id)?.nombre ?? "Sin nombre", ...v, ticket: ticket(v),
        cumplimiento: meta ? pct(v.venta, meta) : null, cambio: cambio(v.venta, antes.get(id)?.venta ?? 0) };
    }).sort((a, b) => b.venta - a.venta);
    // La venta sin persona va al final, para que el ranking sume lo mismo que los puntos y el
    // ticket y las facturas del total sean los mismos que en Hoy (una sola forma de calcularlos).
    const sin = d.venta.filter((v) => !v.asesora_id);
    if (sin.length) {
      const v = totales(sin), va = totales(d.antes.filter((x) => !x.asesora_id));
      filas.push({ id: SIN_PERSONA, nombre: "Sin persona", ...v, ticket: ticket(v), cumplimiento: null, cambio: cambio(v.venta, va.venta) });
    }
    return filas;
  }, [d, rango, nombre]);
  const filasPuntos = useMemo(() => {
    if (!d || !rango) return [];
    const agrupar = (filas: VentaDia[]) => {
      const m = new Map<string, VentaDia[]>();
      for (const f of filas) m.set(f.punto_id, [...(m.get(f.punto_id) ?? []), f]);
      return new Map([...m].map(([k, v]) => [k, totales(v)]));
    };
    const ahora = agrupar(d.venta), antes = agrupar(d.antes);
    return [...ahora].map(([id, v]) => {
      const meta = metaDelPeriodo(d.metas, rango[0], rango[1], (m) => m.punto_id === id && !m.asesora_id);
      return { id, nombre: puntos[id] ?? t.Punto, ...v, ticket: ticket(v), meta,
        cumplimiento: meta ? pct(v.venta, meta) : null, cambio: cambio(v.venta, antes.get(id)?.venta ?? 0) };
    }).sort((a, b) => b.venta - a.venta);
  }, [d, rango, puntos, t.Punto]);

  // Por producto: un punto, o todos sumados.
  const filasProductos = useMemo(() => {
    if (!productos) return [];
    const m = new Map<string, { id: string; producto: string; puntos: Set<string>; cantidad: number; valor: number; descuento: number; regalos: number }>();
    for (const f of productos) {
      if (puntoProd && f.punto_id !== puntoProd) continue;
      const k = f.producto_id ?? "texto:" + f.producto.toLowerCase();
      const x = m.get(k) ?? { id: k, producto: f.producto, puntos: new Set<string>(), cantidad: 0, valor: 0, descuento: 0, regalos: 0 };
      x.puntos.add(f.punto_id); x.cantidad += Number(f.cantidad); x.valor += Number(f.valor);
      x.descuento += Number(f.descuento); x.regalos += Number(f.regalos);
      m.set(k, x);
    }
    return [...m.values()].sort((a, b) => b.valor - a.valor);
  }, [productos, puntoProd]);

  // Todas las personas, siempre: la que no vendió sale con venta 0 y la que no tiene meta, «sin meta».
  const filasMetas = useMemo(() => {
    if (!d || !rango) return [];
    const ahora = porPersona(d.venta);
    return gente.map((g) => {
      const venta = ahora.get(g.id)?.venta ?? 0;
      const meta = metaDelPeriodo(d.metas, rango[0], rango[1], (m) => m.asesora_id === g.id);
      return { id: g.id, nombre: g.nombre, estado: g.activa ? "Activa" : "Inactiva",
               puntos: g.puntos.filter((a) => !a.hasta || a.hasta >= rango[0]).map((a) => puntos[a.punto_id]).filter(Boolean).join(", "),
               venta, meta: meta || null, cumplimiento: meta ? pct(venta, meta) : null, falta: meta ? Math.max(0, meta - venta) : null };
    }).sort((a, b) => (b.cumplimiento ?? -1) - (a.cumplimiento ?? -1) || b.venta - a.venta || a.nombre.localeCompare(b.nombre, "es"));
  }, [d, rango, gente, puntos]);

  const tot: Totales | null = d ? totales(d.venta) : null;
  const totAntes = d ? totales(d.antes) : null;
  const metaTotal = d && rango ? metaDelPeriodo(d.metas, rango[0], rango[1], (m) => !m.asesora_id) : 0;
  const sinPersona = d ? d.venta.filter((v) => !v.asesora_id).reduce((s, v) => s + v.venta, 0) : 0;
  const mesTexto = rango ? nombreMes(rango[0]) : "";
  const mesAntes = rango ? nombreMes(anterior(...rango)[1], false) : "";
  const hayAntes = !!totAntes && totAntes.venta > 0;
  const max = filasPersonas[0]?.venta ?? 1;

  return (
    <>
      <header className="m-encabezado">
        <h1>Ventas</h1>
        <div className="m-periodo" role="group" aria-label="Período" data-recorrido="ventas-periodo">
          <button className="m-icono-boton" onClick={() => mes(-1)} aria-label="Mes anterior"><Icono id="izquierda" /></button>
          <span className="m-periodo-texto">{mesTexto}</span>
          <button className="m-icono-boton" onClick={() => mes(1)} aria-label="Mes siguiente"
            disabled={!!rango && rango[1] >= hoy()}><Icono id="derecha" /></button>
          {rango && <span className="m-contexto">{fecha(rango[0])} a {fecha(rango[1])}, comparado con los mismos días antes</span>}
        </div>
      </header>
      {error && <div className="nota mal" role="alert"><b>{error}</b></div>}
      {!d && !error && <div className="m-esqueleto" style={{ height: 120 }} />}
      {d && tot && totAntes && (<>
        <div className="m-cifras" data-recorrido="ventas-cifras">
          <div className="m-cifra">
            <span className="m-cifra-valor num">{pesos(tot.venta)}</span>
            <span className="m-cifra-contexto">{hayAntes
              ? <><Variacion v={cambio(tot.venta, totAntes.venta)} /> frente a {pesos(totAntes.venta)} en {mesAntes}</>
              : `Sin datos de ${mesAntes} para comparar`}</span>
          </div>
          <div className="m-cifra">
            <span className="m-cifra-valor m-cifra-media num">{ticket(tot) ? pesos(ticket(tot)) : "—"}</span>
            <span className="m-cifra-contexto">ticket promedio en {Math.round(tot.facturas).toLocaleString("es-CO")} facturas{ticket(totAntes) ? ` · ${mesAntes}: ${pesos(ticket(totAntes))}` : ""}<Ayuda texto={AYUDA_TICKET} /></span>
          </div>
          <div className="m-cifra">
            <span className="m-cifra-valor m-cifra-media num">{metaTotal ? `${pct(tot.venta, metaTotal)} %` : "—"}</span>
            <span className="m-cifra-contexto">{metaTotal ? <>de la meta de <b className="num">{pesos(metaTotal)}</b></> : "Sin metas para este período"}</span>
          </div>
        </div>
        {sinPersona > 0 && (
          <p className="nota aviso"><span>▲ {pesos(sinPersona)} de venta no tienen {t.persona}: el nombre del reporte no se reconoció.{" "}
            <Link className="m-enlace" href="/archivos#por-resolver">Resolverlo en Archivos</Link></span></p>
        )}
        <div className="m-segmentos m-segmentos-chicos" role="group" aria-label="Ver por" data-recorrido="ventas-vista">
          <button className="m-segmento" aria-pressed={vista === "personas"} onClick={() => setVista("personas")}>Por {t.persona}</button>
          <button className="m-segmento" aria-pressed={vista === "puntos"} onClick={() => setVista("puntos")}>Por {t.punto}</button>
          <button className="m-segmento" aria-pressed={vista === "metas"} onClick={() => setVista("metas")}>Metas</button>
          <button className="m-segmento" aria-pressed={vista === "productos"} onClick={() => setVista("productos")}>Productos</button>
        </div>
        {vista === "productos" && (
          <select className="m-select" aria-label={`Ver un ${t.punto}`} value={puntoProd} onChange={(e) => setPuntoProd(e.target.value)}>
            <option value="">Todos los {t.puntos} (sumados)</option>
            {Object.entries(puntos).map(([id, n]) => <option key={id} value={id}>{n}</option>)}
          </select>
        )}
        <div data-recorrido="ventas-tabla">
        {vista === "productos" ? (
          !productos ? <div className="m-esqueleto" style={{ height: 200 }} /> : (
          <Tabla titulo={`Venta por producto${puntoProd ? " · " + (puntos[puntoProd] ?? "") : ""}`}
            archivo={`productos-${rango?.[0].slice(0, 7) ?? ""}${puntoProd ? "-" + (puntos[puntoProd] ?? "") : ""}`}
            avisar={avisar} clave={(f) => f.id} filas={filasProductos}
            vacio="No hay venta por producto en este mes. Sale del Excel del día (la tabla de productos) o de la venta de Tino."
            columnas={[
              { clave: "producto", titulo: "Producto", valor: (f) => f.producto,
                mostrar: (f) => <>{f.producto}{f.id.startsWith("texto:") && <span className="m-sin-datos"> · sin reconocer</span>}</> },
              ...(puntoProd ? [] : [{ clave: "puntos", titulo: t.Puntos, tipo: "numero" as const, valor: (f: (typeof filasProductos)[number]) => f.puntos.size }]),
              { clave: "cantidad", titulo: "Unidades", tipo: "numero", valor: (f) => f.cantidad, total: "suma" },
              { clave: "valor", titulo: "Venta", tipo: "pesos", valor: (f) => f.valor, total: "suma" },
              { clave: "descuento", titulo: "Descuentos", tipo: "pesos", valor: (f) => f.descuento, total: "suma" },
              { clave: "regalos", titulo: "Regalos", tipo: "numero", valor: (f) => f.regalos, total: "suma" },
            ]} />)
        ) : vista === "metas" ? (
          <Tabla titulo={`Cumplimiento de meta por ${t.persona}`} archivo={`metas-${rango?.[0].slice(0, 7) ?? ""}`} avisar={avisar}
            clave={(f) => f.id} filas={filasMetas} vacio={`Todavía no hay ${t.personas}.`}
            alTocar={(f) => router.push(`/equipo?p=${f.id}`)} columnas={[
              { clave: "nombre", titulo: t.Persona, valor: (f) => f.nombre,
                mostrar: (f) => <span className="m-celda-persona"><Avatar id={f.id} nombre={f.nombre} tamano={32} /><b>{f.nombre}</b></span> },
              { clave: "estado", titulo: "Estado", valor: (f) => f.estado,
                mostrar: (f) => <span className={"chip " + (f.estado === "Activa" ? "c-ok" : "c-neu")}>{f.estado}</span> },
              { clave: "puntos", titulo: t.Puntos, valor: (f) => f.puntos || "—" },
              { clave: "venta", titulo: "Venta", tipo: "pesos", valor: (f) => f.venta, total: "suma" },
              { clave: "meta", titulo: "Meta", tipo: "pesos", valor: (f) => f.meta, total: "suma",
                mostrar: (f) => (f.meta ? pesos(f.meta) : <span className="m-sin-datos">Sin meta</span>) },
              { clave: "cumplimiento", titulo: "Cumpl.", tipo: "porcentaje", valor: (f) => f.cumplimiento },
              { clave: "falta", titulo: "Le falta", tipo: "pesos", valor: (f) => f.falta, total: "suma" },
            ]} />
        ) : vista === "personas" ? (
          <Tabla titulo={`Ranking por ${t.persona}`} avisar={avisar} clave={(f) => f.id} filas={filasPersonas}
            alTocar={(f) => router.push(f.id === SIN_PERSONA ? "/archivos" : `/equipo?p=${f.id}`)} columnas={[
              { clave: "nombre", titulo: t.Persona, valor: (f) => f.nombre,
                mostrar: (f) => (
                  <span className="m-celda-persona">
                    <Avatar id={f.id} nombre={f.nombre} tamano={32} />
                    <span><b>{f.nombre}</b>
                      <span className="m-barra-dato" aria-hidden="true"><span style={{ width: `${Math.max(3, (f.venta / max) * 100)}%` }} /></span>
                    </span>
                  </span>) },
              { clave: "venta", titulo: "Venta", tipo: "pesos", valor: (f) => f.venta, total: "suma" },
              { clave: "dias", titulo: "Días", tipo: "numero", valor: (f) => f.dias, total: "suma" },
              { clave: "facturas", titulo: "Facturas", tipo: "numero", valor: (f) => Math.round(f.facturas), total: () => Math.round(tot.facturas) },
              { clave: "ticket", titulo: "Ticket", tipo: "pesos", valor: (f) => f.ticket, total: () => ticket(tot) },
              { clave: "cumplimiento", titulo: "Meta", tipo: "porcentaje", valor: (f) => f.cumplimiento },
              { clave: "cambio", titulo: "Vs. antes", tipo: "porcentaje", valor: (f) => f.cambio, mostrar: (f) => <Variacion v={f.cambio} /> },
            ]} />
        ) : (
          <Tabla titulo={`Ventas por ${t.punto}`} avisar={avisar} clave={(f) => f.id} filas={filasPuntos} columnas={[
            { clave: "nombre", titulo: t.Punto, valor: (f) => f.nombre },
            { clave: "venta", titulo: "Venta", tipo: "pesos", valor: (f) => f.venta, total: "suma" },
            { clave: "meta", titulo: "Meta", tipo: "pesos", valor: (f) => f.meta || null, total: "suma" },
            { clave: "cumplimiento", titulo: "Cumpl.", tipo: "porcentaje", valor: (f) => f.cumplimiento,
              total: () => (metaTotal ? pct(tot.venta, metaTotal) : null) },
            { clave: "facturas", titulo: "Facturas", tipo: "numero", valor: (f) => Math.round(f.facturas), total: () => Math.round(tot.facturas) },
            { clave: "ticket", titulo: "Ticket", tipo: "pesos", valor: (f) => f.ticket, total: () => ticket(tot) },
            { clave: "cambio", titulo: "Vs. antes", tipo: "porcentaje", valor: (f) => f.cambio, mostrar: (f) => <Variacion v={f.cambio} /> },
          ]} />
        )}
        </div>
        <p className="m-contexto">El ticket promedio solo cuenta los días que traen el número de facturas. Las filas «Sin persona» son nombres que el reporte trae y Tino todavía no reconoce: resuélvalos en Archivos.</p>
      </>)}
    </>
  );
}
