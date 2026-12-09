// Revisa «Usar la app»: el botón en la portada (celular y computador), la página /usar con sus tres
// opciones, y que Chrome considere a Tino instalable como app (manifiesto, íconos y trabajador).
// Uso: node tests/demo/capturas_usar.mjs <carpeta>
import { abrir, espera } from "./navegador.mjs";

const [salida] = process.argv.slice(2);
const n = await abrir();
const fallas = [];
const revisar = (cond, que) => { console.log((cond ? "OK   " : "FALLA") + " " + que); if (!cond) fallas.push(que); };

try {
  for (const [ancho, alto, movil] of [[390, 844, true], [1440, 900, false]]) {
    await n.tamano(ancho, alto, movil);
    await n.ir("/", 6000);
    const enCabecera = await n.js(`(() => { const a = [...document.querySelectorAll("header a")].find((x) => x.getAttribute("href") === "/usar");
      if (!a) return false; const r = a.getBoundingClientRect(); return r.width > 0 && r.right <= window.innerWidth + 1; })()`);
    revisar(enCabecera, `(${ancho}) «Usar la app» se ve en la cabecera, sin salirse`);
    const desborda = await n.js(`document.documentElement.scrollWidth > window.innerWidth + 1`);
    revisar(!desborda, `(${ancho}) la portada no se sale de lado`);
    await n.foto(salida, `portada-app-${ancho}`, false);
    await n.ir("/usar", 5000);
    const t = await n.texto();
    revisar(/En el celular/.test(t) && /En el computador/.test(t) && /En la web/.test(t) && /Entrar a Tino/.test(t), `(${ancho}) /usar muestra las tres opciones`);
    await n.foto(salida, `usar-${ancho}`);
  }
  const m = await (await fetch("http://localhost:6002/manifest.webmanifest")).json();
  revisar(m.name === "Tino" && m.display === "standalone" && m.icons?.some((i) => i.sizes === "512x512"), "El manifiesto dice Tino, ventana propia e ícono de 512");
  await espera(2000);
  const sw = await n.js(`navigator.serviceWorker.getRegistration().then((r) => !!r)`);
  revisar(sw, "El trabajador mínimo quedó registrado");
  const respuesta = await n.cdp("Page.getInstallabilityErrors");
  const installabilityErrors = respuesta.result?.installabilityErrors ?? [{ errorId: respuesta.error?.message ?? "sin respuesta" }];
  revisar(installabilityErrors.length === 0, `Chrome la considera instalable${installabilityErrors.length ? ": " + installabilityErrors.map((e) => e.errorId).join(", ") : ""}`);
} catch (e) {
  fallas.push(String(e.message ?? e)); console.log("FALLA " + (e.message ?? e));
} finally {
  n.cerrar();
}
console.log(fallas.length ? `${fallas.length} falla(s)` : "Todo bien");
process.exit(fallas.length ? 1 : 0);
