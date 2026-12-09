// Trabajador mínimo para que el navegador ofrezca instalar Tino como app. No guarda nada en caché:
// Tino siempre lee lo último de la base (funcionar sin internet es otra fase: docs/PLAN_APP_MOVIL.md).
self.addEventListener("install", () => self.skipWaiting());
self.addEventListener("activate", (e) => e.waitUntil(self.clients.claim()));
