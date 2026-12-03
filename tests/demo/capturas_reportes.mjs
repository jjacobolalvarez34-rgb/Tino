// Revisa los reportes de administración con la empresa de demostración (datos inventados):
// Ventas › Metas y Productos, y Reportes de caja (cuadre por día y comisiones), y que
// «Descargar Excel» baje un .xlsx. Uso: node tests/demo/capturas_reportes.mjs <usuarios.json> <carpeta>
import { mkdirSync, readFileSync, readdirSync, rmSync } from "node:fs";
import { abrir, espera } from "./navegador.mjs";

const [archivo, salida] = process.argv.slice(2);
const claves = JSON.parse(readFileSync(archivo, "utf8"));
const descargas = `${salida}/descargas`;
rmSync(descargas, { recursive: true, force: true });
mkdirSync(descargas, { recursive: true });
const tiene = (texto, ...xs) => xs.every((x) => texto.toLowerCase().includes(x.toLowerCase()));
const n = await abrir();
const fallas = [];
const revisar = (cond, que) => { console.log((cond ? "OK   " : "FALLA") + " " + que); if (!cond) fallas.push(que); };

try {
  await n.tamano(1440, 900, false);
  await n.cdp("Browser.setDownloadBehavior", { behavior: "allow", downloadPath: descargas.replace(/\//g, "\\") });
  await n.entrar(claves["demo.dueno"].correo, claves["demo.dueno"].contrasena);
  await n.ir("/ventas", 9000);
  await n.tocar(".m-segmento", "Metas"); await espera(1500);
  let t = await n.texto();
  revisar(tiene(t, 'Le falta', 'Cumpl.') && (t.match(/Activa/gi) ?? []).length >= 8, "Ventas › Metas: todas las personas con su meta");
  await n.foto(salida, "ventas-metas-1440");
  await n.tocar(".m-segmento", "Productos"); await espera(4000);
  t = await n.texto();
  revisar(tiene(t, 'Shampoo nutritivo', 'Unidades'), "Ventas › Productos: venta por producto");
  await n.foto(salida, "ventas-productos-1440");
  const antes = readdirSync(descargas).length;
  await n.tocar("button", "Descargar Excel"); await espera(3000);
  const nuevos = readdirSync(descargas).filter((f) => f.endsWith(".xlsx"));
  revisar(nuevos.some((f) => f.includes("productos")), `Descargar Excel baja el archivo (${nuevos.join(", ")})`);

  await n.ir("/caja/reportes", 9000);
  t = await n.texto();
  revisar(tiene(t, 'Efectivo contado', 'Transferencias', 'Descuadre'), "Reportes de caja › Cuadre por día");
  await n.foto(salida, "caja-cuadre-1440");
  await n.tocar(".m-segmento", "Comisiones y retenciones"); await espera(4000);
  await n.tocar(".m-segmento", "Bold"); await espera(800);
  t = await n.texto();
  revisar(tiene(t, 'Retefuente', 'ReteIVA', 'ReteICA', 'Neto', 'Punto Centro'), "Comisiones y retenciones de Bold por punto");
  await n.foto(salida, "caja-comisiones-1440");

  await n.ir("/transferencias", 8000);
  t = await n.texto();
  revisar(tiene(t, "Día", "Reportes", "Pendientes", "Transferencias", "Por confirmar", "Sin origen", "Descuadres"), "Caja tiene sus partes en pestañas");
  await n.foto(salida, "caja-pestanas-1440", false);
  await n.tocar("button", "Más"); await espera(1200);
  t = await n.texto();
  revisar(tiene(t, "Configuración", "Puntos de venta", "Archivos", "Ajustes de Equipo"), "Más agrupa Configuración");
  await n.foto(salida, "mas-1440", false);

  await n.tamano(390, 844, true);
  await n.ir("/caja/reportes", 8000);
  await n.foto(salida, "caja-cuadre-390", false);
} catch (e) {
  fallas.push(String(e.message ?? e)); console.log("FALLA " + (e.message ?? e));
} finally {
  n.cerrar();
}
console.log(fallas.length ? `${fallas.length} falla(s)` : "Todo bien");
process.exit(fallas.length ? 1 : 0);
