// Tino se instala como app (en el celular y en el computador) desde el navegador: misma web, con
// su ícono y su propia ventana, siempre al día. Ver /usar.
import type { MetadataRoute } from "next";

export default function manifest(): MetadataRoute.Manifest {
  return {
    name: "Tino",
    short_name: "Tino",
    description: "Cuadre diario por punto de venta: transferencias, tarjetas, descuadres y equipo.",
    lang: "es",
    start_url: "/hoy",
    scope: "/",
    display: "standalone",
    background_color: "#F7F5F7",
    theme_color: "#74305F",
    icons: [
      { src: "/icono-192.png", sizes: "192x192", type: "image/png" },
      { src: "/icono-512.png", sizes: "512x512", type: "image/png" },
    ],
  };
}
