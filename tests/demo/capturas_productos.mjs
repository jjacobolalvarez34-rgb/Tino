// Revisa Configuración › Productos con la empresa demo (datos inventados): ver por secciones,
// crear un producto con precio, cambiarle el precio y elegir en qué puntos se vende.
// Uso: node tests/demo/capturas_productos.mjs <usuarios.json> <carpeta>
import { readFileSync } from "node:fs";
import { abrir, espera } from "./navegador.mjs";

const [archivo, salida] = process.argv.slice(2);
const claves = JSON.parse(readFileSync(archivo, "utf8"));
const n = await abrir();
const fallas = [];
const revisar = (cond, que) => { console.log((cond ? "OK   " : "FALLA") + " " + que); if (!cond) fallas.push(que); };
const tiene = (texto, ...xs) => xs.every((x) => texto.toLowerCase().includes(x.toLowerCase()));
const escribir = (sel, valor) => n.js(`(() => { const e = document.querySelector(${JSON.stringify(sel)}); if (!e) return false;
  const set = Object.getOwnPropertyDescriptor(e.constructor.prototype, "value").set; set.call(e, ${JSON.stringify(valor)});
  e.dispatchEvent(new Event("input", { bubbles: true })); return true; })()`);
const codigo = "PRUEBA-" + Date.now().toString(36).toUpperCase();

try {
  await n.tamano(1440, 900, false);
  await n.entrar(claves["demo.dueno"].correo, claves["demo.dueno"].contrasena);
  await n.ir("/productos", 9000);
  let t = await n.texto();
  revisar(tiene(t, "Productos", "Cuidado capilar", "Shampoo nutritivo"), "Productos por sección");
  await n.foto(salida, "productos-1440");

  await n.tocar("button", "Nuevo producto"); await espera(600);
  await escribir("#p-codigo", codigo); await escribir("#p-nombre", "Producto de prueba del robot");
  await escribir("#p-precio", "12345");
  await n.tocar("button", "Crear producto"); await espera(3500);
  await n.tocar('input[type="search"]'); await escribir('input[type="search"]', codigo); await espera(800);
  t = await n.texto();
  revisar(tiene(t, "Producto de prueba del robot", "$ 12.345", "Sin sección"), "Crea un producto con precio (queda en «Sin sección»)");

  await n.tocar("button", "Precio"); await espera(500);
  await escribir("#pr-precio", "15000");
  const manana = new Date(Date.now() - 5 * 3600 * 1000 + 86400000).toISOString().slice(0, 10);
  await n.js(`(() => { const e = document.querySelector("#pr-desde"); const set = Object.getOwnPropertyDescriptor(HTMLInputElement.prototype, "value").set; set.call(e, "${manana}"); e.dispatchEvent(new Event("input", { bubbles: true })); e.dispatchEvent(new Event("change", { bubbles: true })); return true; })()`);
  await n.tocar("button", "Cambiar precio"); await espera(3000);
  t = await n.texto();
  revisar(tiene(t, "$ 12.345"), "Un precio que empieza mañana no cambia el de hoy");

  await n.tocar("button", "Puntos"); await espera(500);
  await n.tocar(".m-opcion", "Punto Norte"); await n.tocar("button", "Guardar"); await espera(3000);
  t = await n.texto();
  revisar(/1 punto\b/i.test(t), "Se vende solo en el punto marcado");
  await n.foto(salida, "productos-prueba-1440", false);
  await n.tocar("button", "Desactivar"); await espera(2500);
  t = await n.texto();
  revisar(!tiene(t, "Producto de prueba del robot"), "Desactivado deja de salir en los activos (el robot deja limpio el catálogo)");
} catch (e) {
  fallas.push(String(e.message ?? e)); console.log("FALLA " + (e.message ?? e));
} finally {
  n.cerrar();
}
console.log(fallas.length ? `${fallas.length} falla(s)` : "Todo bien");
process.exit(fallas.length ? 1 : 0);
