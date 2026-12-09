"use client";
// «Usar la app»: las tres formas de usar Tino. En el celular y en el computador se instala la misma
// web como app (con su ícono y su ventana, siempre al día); o se entra por el navegador.
// El programa de Windows (.exe) sale solo si NEXT_PUBLIC_TINO_EXE_URL dice dónde descargarlo.
import Link from "next/link";
import { useEffect, useState } from "react";
import { Icono } from "@/components/presentacion/Lucide";
import { LogoTino } from "@/components/presentacion/Marcas";
import s from "./usar.module.css";

type Pedido = Event & { prompt: () => Promise<void>; userChoice: Promise<{ outcome: "accepted" | "dismissed" }> };
const EXE = process.env.NEXT_PUBLIC_TINO_EXE_URL;

export default function Usar() {
  const [pedido, setPedido] = useState<Pedido | null>(null);
  const [instalada, setInstalada] = useState(false);
  const [equipo, setEquipo] = useState<"iphone" | "android" | "pc">("pc");
  const [direccion, setDireccion] = useState("");

  useEffect(() => {
    setDireccion(window.location.host);
    const ua = navigator.userAgent;
    setEquipo(/iPhone|iPad|iPod/i.test(ua) ? "iphone" : /Android/i.test(ua) ? "android" : "pc");
    setInstalada(window.matchMedia("(display-mode: standalone)").matches);
    const guardar = (e: Event) => { e.preventDefault(); setPedido(e as Pedido); };
    const lista = () => { setInstalada(true); setPedido(null); };
    window.addEventListener("beforeinstallprompt", guardar);
    window.addEventListener("appinstalled", lista);
    return () => { window.removeEventListener("beforeinstallprompt", guardar); window.removeEventListener("appinstalled", lista); };
  }, []);

  async function instalar() {
    if (!pedido) return;
    await pedido.prompt();
    const { outcome } = await pedido.userChoice;
    if (outcome === "accepted") setInstalada(true);
    setPedido(null);
  }

  const enCelular = equipo !== "pc";
  const botonInstalar = (aqui: boolean) => instalada && aqui
    ? <p className={s.listo}>✓ Ya está instalada en este {enCelular ? "celular" : "computador"}.</p>
    : pedido && aqui
      ? <button className={s.boton} onClick={instalar}>Instalar en este {enCelular ? "celular" : "computador"}</button>
      : null;

  return (
    <div className={s.pagina}>
      <header className={s.cabecera}>
        <Link href="/" aria-label="Tino, inicio" className={s.logo}><LogoTino alto={32} decorativo /></Link>
        <Link href="/" className={s.volver}>Qué es Tino</Link>
      </header>
      <main className={s.contenido}>
        <h1 className={s.titulo}>Usar Tino</h1>
        <p className={s.principal}>Es la misma cuenta y los mismos datos en el celular, en el computador y en la web. Elija dónde.</p>

        <div className={s.opciones}>
          <section className={s.opcion} aria-labelledby="o-celular">
            <span className={s.icono}><Icono nombre="smartphone" tamano={26} /></span>
            <h2 id="o-celular">En el celular</h2>
            <p>Queda con su ícono en la pantalla de inicio y abre como una app. Ideal para el punto de venta.</p>
            {botonInstalar(enCelular)}
            {!(instalada && enCelular) && !(pedido && enCelular) && (
              equipo === "iphone"
                ? <ol className={s.pasos}><li>Abra esta página en <b>Safari</b>.</li><li>Toque <b>Compartir</b> (el cuadro con la flecha hacia arriba).</li><li>Elija <b>Agregar a inicio</b> y toque <b>Agregar</b>.</li></ol>
                : equipo === "android"
                  ? <ol className={s.pasos}><li>Abra esta página en <b>Chrome</b>.</li><li>Toque el menú <b>⋮</b> de arriba a la derecha.</li><li>Elija <b>Instalar app</b> o <b>Agregar a la pantalla principal</b>.</li></ol>
                  : <p className={s.nota}>Abra esta misma dirección en el celular: <b>{direccion}/usar</b></p>
            )}
          </section>

          <section className={s.opcion} aria-labelledby="o-pc">
            <span className={s.icono}><Icono nombre="monitor" tamano={26} /></span>
            <h2 id="o-pc">En el computador</h2>
            <p>Abre en su propia ventana, con su ícono en el escritorio y en la barra de tareas.</p>
            {botonInstalar(!enCelular)}
            {!enCelular && !instalada && !pedido && (
              <ol className={s.pasos}><li>Abra esta página en <b>Chrome</b> o <b>Edge</b>.</li><li>En la barra de la dirección, toque el ícono de <b>instalar</b> (una pantalla con una flecha), o en el menú <b>⋮</b> elija <b>Instalar Tino</b>.</li></ol>
            )}
            {EXE && <a className={s.secundario} href={EXE}>Descargar el programa para Windows (.exe)</a>}
          </section>

          <section className={s.opcion} aria-labelledby="o-web">
            <span className={s.icono}><Icono nombre="globe" tamano={26} /></span>
            <h2 id="o-web">En la web</h2>
            <p>Sin instalar nada: desde cualquier navegador, en cualquier equipo.</p>
            <Link className={s.boton} href="/entrar">Entrar a Tino</Link>
          </section>
        </div>
        <p className={s.nota}>¿No tiene usuario? Se lo crea quien administra Tino en su empresa (Configuración › Usuarios).</p>
      </main>
    </div>
  );
}
