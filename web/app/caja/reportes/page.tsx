"use client";
// Reportes de Caja (docs/MAPA.md, 0016): el recopilado del cuadre por punto y día, para finanzas, y
// las comisiones y retenciones de los datáfonos por punto y mes, con filtro por proveedor (Bold,
// Redeban o los que tenga la empresa en su perfil, 0021). Las
// cifras de los datáfonos son las de sus liquidaciones: Tino no calcula impuestos.
import { useEffect, useMemo, useState } from "react";
import { Marco, useMarco } from "@/components/Marco";
import { Icono } from "@/components/Iconos";
import { Tabla } from "@/components/Tabla";
import { puntos as leerPuntos } from "@/lib/datos";
import { fecha, hoyBogota, nombreMes, pesos } from "@/lib/formato";
import { comisiones as leerComisiones, cuadre as leerCuadre, type Comision, type CuadreDia } from "@/lib/reportes";
import { base, textoDeError } from "@/lib/supabase";

export default function PaginaReportesCaja() {
  return <Marco><Reportes /></Marco>;
}

function mesDe(f: string): [string, string] {
  const [a, m] = f.split("-").map(Number);
  const fin = new Date(Date.UTC(a, m, 0)).toISOString().slice(0, 10);
  return [`${f.slice(0, 7)}-01`, fin];
}

function Reportes() {
  const { config, avisar, version } = useMarco();
  const t = config.textos;
  const [vista, setVista] = useState<"cuadre" | "comisiones">("cuadre");
  const [mes, setMes] = useState<string | null>(null);
  const [fuente, setFuente] = useState("");
  const [puntos, setPuntos] = useState<Record<string, string>>({});
  const [cuadre, setCuadre] = useState<CuadreDia[] | null>(null);
  const [coms, setComs] = useState<Comision[] | null>(null);
  const [error, setError] = useState("");

  const [desde, finMes] = mesDe((mes ?? hoyBogota().slice(0, 7)) + "-01");
  const hasta = finMes < hoyBogota() ? finMes : hoyBogota();
  useEffect(() => { leerPuntos().then(setPuntos).catch((e) => setError(textoDeError(e))); }, []);
  // Abre en el último mes con días cargados (el 1 de cada mes, el mes en curso todavía está vacío).
  useEffect(() => {
    base().from("jornada").select("fecha").order("fecha", { ascending: false }).limit(1)
      .then(({ data }) => setMes((data?.[0]?.fecha as string | undefined)?.slice(0, 7) ?? hoyBogota().slice(0, 7)));
  }, []);
  useEffect(() => {
    if (!mes) return;
    setError("");
    if (vista === "cuadre") { setCuadre(null); leerCuadre(desde, hasta).then(setCuadre).catch((e) => setError(textoDeError(e))); }
    else { setComs(null); leerComisiones(desde, hasta).then(setComs).catch((e) => setError(textoDeError(e))); }
  }, [vista, desde, hasta, version, mes]);

  function moverMes(n: number) {
    if (!mes) return;
    const [a, m] = mes.split("-").map(Number);
    setMes(new Date(Date.UTC(a, m - 1 + n, 1)).toISOString().slice(0, 7));
  }

  const filasCuadre = useMemo(() => (cuadre ?? []).map((f) => ({ ...f, clave: f.fecha + f.punto_id }))
    .sort((a, b) => (a.fecha < b.fecha ? -1 : a.fecha > b.fecha ? 1 : (puntos[a.punto_id] ?? "").localeCompare(puntos[b.punto_id] ?? "", "es"))),
  [cuadre, puntos]);
  const filasComs = useMemo(() => {
    const m = new Map<string, Comision & { clave: string }>();
    for (const c of coms ?? []) {
      if (fuente && c.fuente !== fuente) continue;
      const k = c.punto_id ?? "sin";
      const x = m.get(k) ?? { ...c, clave: k, transacciones: 0, vendido: 0, comision: 0, retefuente: 0, reteiva: 0, reteica: 0, retenciones: 0, neto: 0, sin_desglose: 0 };
      for (const campo of ["transacciones", "vendido", "comision", "retefuente", "reteiva", "reteica", "retenciones", "neto", "sin_desglose"] as const)
        x[campo] = Number(x[campo]) + Number(c[campo]);
      m.set(k, x);
    }
    return [...m.values()].sort((a, b) => b.vendido - a.vendido);
  }, [coms, fuente]);
  const sinDesglose = filasComs.reduce((s, f) => s + f.sin_desglose, 0);
  // Los proveedores que de verdad tiene la empresa en el mes (Bold, Redeban, Credibanco…).
  const proveedores = useMemo(() => [...new Set((coms ?? []).map((c) => c.fuente))].sort(), [coms]);
  const nombreProveedor = (f: string) => ({ bold: "Bold", redeban: "Redeban", credibanco: "Credibanco", wompi: "Wompi",
    mercadopago: "Mercado Pago" } as Record<string, string>)[f] ?? f.charAt(0).toUpperCase() + f.slice(1).replace(/_/g, " ");
  const estado = (e: string) => (e === "abierta" ? ["Abierto", "c-esp"] : ["Cerrado", "c-ok"]) as [string, string];

  return (
    <>
      <header className="m-encabezado">
        <h1>Reportes de caja</h1>
        <p className="m-contexto">Para finanzas: el cuadre de cada {t.punto} y día, y lo que cobran los datáfonos.</p>
      </header>
      <div className="m-formacion-controles">
        <div className="m-segmentos m-segmentos-chicos" role="group" aria-label="Reporte">
          <button className="m-segmento" aria-pressed={vista === "cuadre"} onClick={() => setVista("cuadre")}>Cuadre por día</button>
          <button className="m-segmento" aria-pressed={vista === "comisiones"} onClick={() => setVista("comisiones")}>Comisiones y retenciones</button>
        </div>
        <div className="m-periodo" role="group" aria-label="Mes">
          <button className="m-icono-boton" onClick={() => moverMes(-1)} aria-label="Mes anterior"><Icono id="izquierda" /></button>
          <span className="m-periodo-texto">{nombreMes(desde)}</span>
          <button className="m-icono-boton" onClick={() => moverMes(1)} aria-label="Mes siguiente" disabled={!mes || mes >= hoyBogota().slice(0, 7)}><Icono id="derecha" /></button>
        </div>
        {vista === "comisiones" && (
          <div className="m-segmentos m-segmentos-chicos" role="group" aria-label="Datáfono">
            <button className="m-segmento" aria-pressed={fuente === ""} onClick={() => setFuente("")}>Todos</button>
            {proveedores.map((p) => (
              <button key={p} className="m-segmento" aria-pressed={fuente === p} onClick={() => setFuente(p)}>{nombreProveedor(p)}</button>
            ))}
          </div>
        )}
      </div>
      {error && <div className="nota mal" role="alert"><b>{error}</b></div>}

      {vista === "cuadre" && (!cuadre && !error ? <div className="m-esqueleto" style={{ height: 240 }} /> : cuadre && (
        <Tabla titulo={`Cuadre por ${t.punto} y día · ${nombreMes(desde)}`} archivo={`cuadre-${mes ?? ""}`} avisar={avisar}
          clave={(f) => f.clave} filas={filasCuadre} vacio="No hay días cargados en este mes."
          columnas={[
            { clave: "fecha", titulo: "Día", valor: (f) => f.fecha, mostrar: (f) => fecha(f.fecha) },
            { clave: "punto", titulo: t.Punto, valor: (f) => puntos[f.punto_id] ?? "" },
            { clave: "estado", titulo: "Estado", valor: (f) => estado(f.estado)[0], mostrar: (f) => <span className={"chip " + estado(f.estado)[1]}>{estado(f.estado)[0]}</span> },
            { clave: "venta", titulo: "Venta", tipo: "pesos", valor: (f) => f.venta_teorica, total: "suma" },
            { clave: "efectivo", titulo: "Efectivo", tipo: "pesos", valor: (f) => f.efectivo, total: "suma" },
            { clave: "tarjeta", titulo: "Tarjeta", tipo: "pesos", valor: (f) => f.tarjeta, total: "suma" },
            { clave: "transferencia", titulo: "Transferencias", tipo: "pesos", valor: (f) => f.transferencia, total: "suma" },
            { clave: "otros", titulo: "Otros pagos", tipo: "pesos", valor: (f) => f.otros_pagos, total: "suma" },
            { clave: "gastos", titulo: "Gastos", tipo: "pesos", valor: (f) => f.gastos, total: "suma" },
            { clave: "consignaciones", titulo: "Consignaciones", tipo: "pesos", valor: (f) => f.consignaciones, total: "suma" },
            { clave: "contado", titulo: "Efectivo contado", tipo: "pesos", valor: (f) => f.efectivo_contado, total: "suma" },
            { clave: "descuadre", titulo: "Descuadre", tipo: "pesos", valor: (f) => f.descuadre, total: "suma",
              mostrar: (f) => (f.descuadre ? <span className={f.descuadre < 0 ? "t-mal" : ""}>{pesos(f.descuadre)}</span> : "—") },
          ]} />
      ))}

      {vista === "comisiones" && (!coms && !error ? <div className="m-esqueleto" style={{ height: 240 }} /> : coms && (<>
        {sinDesglose > 0 && (
          <p className="nota aviso"><span>▲ {sinDesglose} movimiento(s) se cargaron antes de guardar el desglose: tienen el total de retenciones pero no retefuente, reteIVA ni reteICA. Vuelva a cargar esas liquidaciones para verlo completo.</span></p>
        )}
        <Tabla titulo={`Comisiones y retenciones${fuente ? " · " + nombreProveedor(fuente) : ""} · ${nombreMes(desde)}`}
          archivo={`comisiones-${fuente || "todos"}-${mes ?? ""}`} avisar={avisar} clave={(f) => f.clave} filas={filasComs}
          vacio="No hay liquidaciones de datáfonos en este mes. Se suben en Archivos (Bold, Redeban o el proveedor que tenga configurado)."
          columnas={[
            { clave: "punto", titulo: t.Punto, valor: (f) => (f.punto_id ? puntos[f.punto_id] ?? "" : `Sin ${t.punto} asignado`) },
            { clave: "transacciones", titulo: "Transacciones", tipo: "numero", valor: (f) => f.transacciones, total: "suma" },
            { clave: "vendido", titulo: "Vendido", tipo: "pesos", valor: (f) => f.vendido, total: "suma" },
            { clave: "comision", titulo: "Comisión", tipo: "pesos", valor: (f) => f.comision, total: "suma" },
            { clave: "retefuente", titulo: "Retefuente", tipo: "pesos", valor: (f) => f.retefuente, total: "suma" },
            { clave: "reteiva", titulo: "ReteIVA", tipo: "pesos", valor: (f) => f.reteiva, total: "suma" },
            { clave: "reteica", titulo: "ReteICA", tipo: "pesos", valor: (f) => f.reteica, total: "suma" },
            { clave: "neto", titulo: "Neto", tipo: "pesos", valor: (f) => f.neto, total: "suma" },
          ]} />
        <p className="m-contexto">Las cifras son las de las liquidaciones de cada proveedor, tal como vienen. Neto = vendido − comisión − retenciones (y préstamos, si los hay).</p>
      </>))}
    </>
  );
}
