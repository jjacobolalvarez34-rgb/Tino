// Revisa Caja › Verificar con la empresa demo (datos inventados), en tamaño de celular: anotar una
// transferencia, conectar un correo (canal), mandar un aviso por /api/avisos como lo hace el Apps
// Script, ver «Llegó» con quién pagó, y descartar un aviso que nadie anotó. Al final apaga el canal.
// Uso: node tests/demo/capturas_verificar.mjs <usuarios.json> <carpeta>
import { readFileSync } from "node:fs";
import { abrir, espera } from "./navegador.mjs";

const [archivo, salida] = process.argv.slice(2);
const claves = JSON.parse(readFileSync(archivo, "utf8"));
const n = await abrir();
const fallas = [];
const revisar = (cond, que) => { console.log((cond ? "OK   " : "FALLA") + " " + que); if (!cond) fallas.push(que); };
const tiene = (texto, ...xs) => xs.every((x) => texto.toLowerCase().includes(x.toLowerCase()));
const poner = (sel, valor) => n.js(`(() => { const e = document.querySelector(${JSON.stringify(sel)}); if (!e) return false;
  const set = Object.getOwnPropertyDescriptor(e.constructor.prototype, "value").set; set.call(e, ${JSON.stringify(valor)});
  e.dispatchEvent(new Event(e.tagName === "SELECT" ? "change" : "input", { bubbles: true })); return true; })()`);
const sello = Date.now().toString(36);
// Valores que no se repiten entre corridas (la demo guarda todo: nada se borra).
const valor = 10000 + (Date.now() % 80000);
const sinPareja = valor + 7;
const pesos = (v) => "$ " + v.toLocaleString("es-CO");
const mandar = async (clave, id, texto) => {
  const r = await fetch("http://localhost:6002/api/avisos", { method: "POST", headers: { "Content-Type": "application/json" },
    body: JSON.stringify({ clave, avisos: [{ id, fecha: new Date().toISOString(), remitente: "alertasynotificaciones@notificacionesbancolombia.com", asunto: "Alertas y Notificaciones", texto }] }) });
  return { estado: r.status, cuerpo: await r.json().catch(() => ({})) };
};

try {
  await n.tamano(390, 844, true);
  await n.entrar(claves["demo.dueno"].correo, claves["demo.dueno"].contrasena);
  await n.ir("/verificar", 9000);
  const punto = await n.js(`(() => { const e = document.querySelector("#v-punto"); return e && e.options.length > 1 ? e.options[1].value : ""; })()`);
  if (punto) { await poner("#v-punto", punto); await espera(3000); }
  let t = await n.texto();
  revisar(tiene(t, "Verificar transferencias", "¿Cuánto transfirió?", "Esperar el aviso"), "La pantalla abre con el campo del valor");

  await poner("#v-monto", String(valor)); await poner("#v-cliente", "Cliente robot");
  await n.tocar("button", "Esperar el aviso"); await espera(3500);
  t = await n.texto();
  revisar(tiene(t, pesos(valor), "Esperando el aviso", "Cliente robot"), `Anota ${pesos(valor)} y queda esperando`);
  await n.foto(salida, "verificar-esperando-390", false);

  // Conectar un correo
  await n.tocar("button", "Conectar un correo"); await espera(500);
  await poner("#c-nombre", "Gmail robot " + sello);
  await n.tocar("button", "Crear y ver la clave"); await espera(3000);
  const clave = await n.js(`document.querySelector("code.m-clave")?.textContent ?? ""`);
  revisar(/^tino_[0-9a-f]{64}$/.test(clave), "Crear el canal muestra la clave una vez");
  t = await n.texto();
  revisar(tiene(t, "Copiar el programa", "script.google.com", "instalar"), "Con la clave salen los pasos para conectar el correo sola");
  const gs = await (await fetch("http://localhost:6002/avisos-gmail.gs")).text();
  revisar(gs.includes("'https://SU-TINO.vercel.app'") && gs.includes("'tino_PEGUE_AQUI_LA_CLAVE'") && gs.includes("function instalar"),
          "El programa tiene las marcas que Tino reemplaza por la dirección y la clave");
  await n.tocar("button", "Ya lo instalé"); await espera(300);

  // El Apps Script manda el aviso
  let r = await mandar("tino_" + "0".repeat(64), "robot-falso-" + sello, "x $1.000");
  revisar(r.estado === 401, "Con una clave inventada /api/avisos responde 401");
  r = await mandar(clave, "robot-" + sello, `Bancolombia te informa recepcion transferencia de PRUEBA ROBOT por $${valor.toLocaleString("en-US")} en la cuenta *0001`);
  revisar(r.estado === 200 && r.cuerpo.nuevos === 1, "El aviso entra por /api/avisos como lo manda el Apps Script");
  await espera(12000);
  t = await n.texto();
  revisar(tiene(t, "Llegó", "PRUEBA ROBOT"), "Sin recargar, la transferencia pasa a «Llegó» con quién pagó");
  await n.foto(salida, "verificar-llego-390", false);

  // Un aviso que nadie anotó
  r = await mandar(clave, "robot-sin-" + sello, `Bancolombia te informa recepcion transferencia de OTRO ROBOT por $${sinPareja.toLocaleString("en-US")}`);
  await n.ir("/verificar", 9000);
  if (punto) { await poner("#v-punto", punto); await espera(3000); }
  t = await n.texto();
  revisar(tiene(t, "Avisos del banco sin pareja hoy", pesos(sinPareja), "Nadie la anotó"), "El aviso sin pareja le sale al dueño");
  await n.foto(salida, "verificar-sin-pareja-390");
  await n.js(`(() => { const li = [...document.querySelectorAll("li")].find((x) => x.textContent.includes(${JSON.stringify(pesos(sinPareja))}) && x.textContent.includes("OTRO ROBOT"));
    [...li.querySelectorAll("button")].find((b) => b.textContent.includes("No es de un cliente")).click(); return true; })()`);
  await espera(500);
  await poner("#v-nota", "Prueba del robot");
  await n.tocar("button", "Descartar"); await espera(3000);
  t = await n.texto();
  revisar(!tiene(t, "OTRO ROBOT"), "Descartar el aviso con nota lo quita de la lista");

  // Limpieza: apagar el canal de prueba
  await n.js(`(() => { const li = [...document.querySelectorAll("li")].find((x) => x.textContent.includes(${JSON.stringify("Gmail robot " + sello)}));
    [...li.querySelectorAll("button")].find((b) => b.textContent.includes("Apagar")).click(); return true; })()`);
  await espera(2500);
  r = await mandar(clave, "robot-apagado-" + sello, "Bancolombia te informa recepcion transferencia de X por $1,000");
  revisar(r.estado === 401, "Con el canal apagado ya no entran avisos");
} catch (e) {
  fallas.push(String(e.message ?? e)); console.log("FALLA " + (e.message ?? e));
} finally {
  n.cerrar();
}
console.log(fallas.length ? `${fallas.length} falla(s)` : "Todo bien");
process.exit(fallas.length ? 1 : 0);
