// Revisa Caja › Día con la empresa demo (datos inventados): un día vacío dice qué hacer (no una tabla
// de rayas) y ofrece ir al último día con datos; un día con datos muestra solo los puntos que tienen algo.
// Uso: node tests/demo/capturas_caja.mjs <usuarios.json> <carpeta>
import { readFileSync } from "node:fs";
import { abrir, espera } from "./navegador.mjs";

const [archivo, salida] = process.argv.slice(2);
const claves = JSON.parse(readFileSync(archivo, "utf8"));
const n = await abrir();
const fallas = [];
const revisar = (cond, que) => { console.log((cond ? "OK   " : "FALLA") + " " + que); if (!cond) fallas.push(que); };

try {
  await n.tamano(1440, 900, false);
  await n.entrar(claves["demo.dueno"].correo, claves["demo.dueno"].contrasena);
  await n.ir("/caja", 8000);
  // Hoy casi seguro está vacío en la demo.
  await n.js(`(() => { const e = document.querySelector('input[type="date"]'); const set = Object.getOwnPropertyDescriptor(HTMLInputElement.prototype, "value").set;
    set.call(e, e.max); e.dispatchEvent(new Event("input", { bubbles: true })); e.dispatchEvent(new Event("change", { bubbles: true })); return true; })()`);
  await espera(5000);
  let t = await n.texto();
  revisar(/Hoy · /.test(t), "La fecha dice «Hoy»");
  revisar(/todavía no hay nada en caja/i.test(t) && !/Sin datos\n/.test(t), "Un día vacío explica qué hacer, sin tabla de rayas");
  revisar(/Verificar/.test(t), "Le señala Verificar para las transferencias del momento");
  await n.foto(salida, "caja-vacia-1440", false);
  const hay = await n.js(`[...document.querySelectorAll("button")].some((b) => b.textContent.startsWith("Ver el último día con datos"))`);
  revisar(hay, "Ofrece ir al último día con datos");
  if (hay) {
    await n.tocar("button", "Ver el último día con datos"); await espera(6000);
    t = await n.texto();
    revisar(/vendidos en/.test(t) && !/todavía no hay nada en caja/i.test(t), "El último día con datos muestra la venta y la tabla");
    revisar(!/\$ 0\s*\n\s*en descuadres/.test(t) || !/Sin revisar/.test(t), "Un día sin revisar no dice «$ 0 en descuadres»");
    const filas = await n.js(`document.querySelectorAll("table tbody tr").length`);
    const rayas = await n.js(`[...document.querySelectorAll("table tbody tr")].filter((r) => r.textContent.includes("Sin datos")).length`);
    revisar(filas > 0 && rayas === 0, `La tabla solo trae puntos con algo (${filas} filas, ${rayas} sin datos)`);
    await n.foto(salida, "caja-con-datos-1440", false);
  }
} catch (e) {
  fallas.push(String(e.message ?? e)); console.log("FALLA " + (e.message ?? e));
} finally {
  n.cerrar();
}
console.log(fallas.length ? `${fallas.length} falla(s)` : "Todo bien");
process.exit(fallas.length ? 1 : 0);
