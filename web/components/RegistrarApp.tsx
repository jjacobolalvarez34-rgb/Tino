"use client";
// Registra el trabajador mínimo (public/sw.js) para que el navegador deje instalar Tino como app.
import { useEffect } from "react";

export function RegistrarApp() {
  useEffect(() => {
    if ("serviceWorker" in navigator) navigator.serviceWorker.register("/sw.js").catch(() => undefined);
  }, []);
  return null;
}
