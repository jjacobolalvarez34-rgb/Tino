// Revisa Configuración › Roles, el rol en Usuarios y «Ver como» con la empresa demo (datos inventados):
// crear un rol copiando otro, cambiarle un permiso, verlo en Usuarios, mirar Tino como Asesora de un
// punto (sin poder guardar) y volver. Al final desactiva el rol de prueba (no se borra nada).
// Uso: node tests/demo/capturas_roles.mjs <usuarios.json> <carpeta>
import { readFileSync } from "node:fs";
import { abrir, espera } from "./navegador.mjs";

const [archivo, salida] = process.argv.slice(2);
const claves = JSON.parse(readFileSync(archivo, "utf8"));
const n = await abrir();
const fallas = [];
const revisar = (cond, que) => { console.log((cond ? "OK   " : "FALLA") + " " + que); if (!cond) fallas.push(que); };
const tiene = (texto, ...xs) => xs.every((x) => texto.toLowerCase().includes(x.toLowerCase()));
const poner = (sel, valor, evento = "input") => n.js(`(() => { const e = document.querySelector(${JSON.stringify(sel)}); if (!e) return false;
  const set = Object.getOwnPropertyDescriptor(e.constructor.prototype, "value").set; set.call(e, ${JSON.stringify(valor)});
  e.dispatchEvent(new Event(${JSON.stringify(evento)}, { bubbles: true })); return true; })()`);
// Elige en un <select> la opción cuyo texto contiene «texto».
const elegir = (sel, texto) => n.js(`(() => { const e = document.querySelector(${JSON.stringify(sel)}); if (!e) return false;
  const o = [...e.options].find((x) => x.textContent.toLowerCase().includes(${JSON.stringify(texto.toLowerCase())})); if (!o) return false;
  const set = Object.getOwnPropertyDescriptor(HTMLSelectElement.prototype, "value").set; set.call(e, o.value);
  e.dispatchEvent(new Event("change", { bubbles: true })); return true; })()`);
const nombre = "Cajera robot " + Date.now().toString(36);

try {
  await n.tamano(1440, 900, false);
  await n.entrar(claves["demo.dueno"].correo, claves["demo.dueno"].contrasena);

  // 1. Roles
  await n.ir("/roles", 9000);
  let t = await n.texto();
  revisar(tiene(t, "Roles", "Gerencia", "Encargada", "Asesora") && !tiene(t, "Soporte de Tino"), "Lista los roles de la empresa, sin el de soporte");
  await n.foto(salida, "roles-1440");
  await n.tocar("button", "Nuevo rol"); await espera(500);
  await poner("#r-nombre", nombre);
  revisar(await elegir("#r-plantilla", "Asesora"), "Se puede empezar con los permisos de Asesora");
  await n.tocar("button", "Crear el rol"); await espera(3500);
  t = await n.texto();
  revisar(tiene(t, nombre, "0 personas", "4 permisos"), "Crea el rol con los 4 permisos de Asesora");

  await n.tocar(".m-fila", nombre); await espera(600);
  await n.tocar(".m-opcion", "Ver conciliación"); await n.tocar("button", "Guardar"); await espera(3500);
  t = await n.texto();
  revisar(tiene(t, nombre, "5 permisos"), "Marcar un permiso más y guardar");
  await n.foto(salida, "roles-nuevo-1440", false);

  // 2. Usuarios: el rol nuevo se puede dar y se ve el alcance
  await n.ir("/usuarios", 9000);
  t = await n.texto();
  revisar(tiene(t, "Usuarios", "Gerencia") && /todos los puntos|solo|punto/i.test(t), "Usuarios muestra el rol y el alcance de cada persona");
  await n.tocar("button", "Nuevo usuario"); await espera(500);
  const opciones = await n.js(`[...document.querySelectorAll("#u-rol option")].map((o) => o.textContent).join("|")`);
  revisar(opciones.includes(nombre), "Al crear un usuario se puede elegir el rol propio");
  await n.tocar("button", "Cancelar"); await espera(300);

  // 3. Ver como Asesora de un punto
  await n.tocar("button", "Más"); await espera(700);
  t = await n.texto();
  revisar(tiene(t, "Roles", "Ver Tino como otro rol"), "Más tiene Roles y «Ver Tino como otro rol»");
  await n.tocar(".m-fila", "Ver Tino como otro rol"); await espera(1500);
  revisar(await elegir("#vc-rol", "Asesora"), "Elegir Asesora");
  const punto = await n.js(`(() => { const e = document.querySelector("#vc-punto"); return e && e.options.length > 1 ? e.options[1].textContent : ""; })()`);
  await elegir("#vc-punto", punto);
  await n.tocar("button", "Ver como este rol"); await espera(9000);
  t = await n.texto();
  revisar(tiene(t, "Está viendo Tino como Asesora", punto), `Franja «Está viendo Tino como Asesora de ${punto}»`);
  await n.foto(salida, "ver-como-1440", false);
  await n.ir("/usuarios", 9000);
  t = await n.texto();
  revisar(tiene(t, "no administra los usuarios", "Está viendo Tino como"), "Mirando como asesora, Usuarios queda cerrado");
  await n.tocar("button", "Más"); await espera(700);
  t = await n.texto();
  revisar(!tiene(t, "Roles\n") && tiene(t, "Salir de ver como"), "En Más ya no está Roles y sí «Salir de ver como»");
  await n.tocar("button", "Salir de ver como"); await espera(9000);
  t = await n.texto();
  revisar(!tiene(t, "Está viendo Tino como") && tiene(t, "Usuarios"), "Al salir vuelve a ser el dueño");

  // 4. Limpieza: el rol de prueba se desactiva (no se borra)
  await n.ir("/roles", 9000);
  await n.tocar(".m-fila", nombre); await espera(600);
  await n.tocar("button", "Desactivar el rol"); await espera(400);
  await n.tocar("button", "Sí, desactivar"); await espera(3000);
  t = await n.texto();
  revisar(tiene(t, nombre, "Desactivado"), "Desactivar el rol de prueba");
} catch (e) {
  fallas.push(String(e.message ?? e)); console.log("FALLA " + (e.message ?? e));
} finally {
  n.cerrar();
}
console.log(fallas.length ? `${fallas.length} falla(s)` : "Todo bien");
process.exit(fallas.length ? 1 : 0);
