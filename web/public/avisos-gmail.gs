// Tino · reenviar a Tino los avisos del banco que llegan a este Gmail.
//
// Cómo se instala (una vez, en la cuenta de Gmail donde llegan las alertas del banco):
//   1. Entre a https://script.google.com con esa cuenta y toque «Nuevo proyecto».
//   2. Borre lo que haya y pegue todo este archivo.
//   3. Cambie TINO por la dirección de su Tino y CLAVE por la clave del canal (Tino la muestra una
//      sola vez en Caja › Verificar › Correo del banco).
//   4. Arriba, elija la función «instalar» y toque «Ejecutar». Google pide permiso para leer el
//      correo y conectarse a internet: acéptelo. Desde ahí corre solo cada minuto.
// Solo lee los correos del banco que dice BUSQUEDA; no borra ni cambia nada del correo.

const TINO = 'https://SU-TINO.vercel.app';
const CLAVE = 'tino_PEGUE_AQUI_LA_CLAVE';
// Remitentes de las alertas de Bancolombia. Si su banco es otro, cambie la búsqueda.
const BUSQUEDA = 'from:(alertasynotificaciones@notificacionesbancolombia.com OR alertasynotificaciones@bancolombia.com.co)';

function instalar() {
  ScriptApp.getProjectTriggers().forEach(function (t) { ScriptApp.deleteTrigger(t); });
  ScriptApp.newTrigger('reenviar').timeBased().everyMinutes(1).create();
  PropertiesService.getScriptProperties().setProperty('desde', String(Date.now() - 2 * 3600 * 1000));
  reenviar();
}

function reenviar() {
  const props = PropertiesService.getScriptProperties();
  // Se repasan los últimos minutos otra vez por si un correo llegó tarde: Tino no repite avisos.
  const desde = Number(props.getProperty('desde') || Date.now() - 2 * 3600 * 1000) - 10 * 60 * 1000;
  const hilos = GmailApp.search(BUSQUEDA + ' after:' + Math.floor(desde / 1000), 0, 100);
  const avisos = [];
  let ultimo = desde;
  hilos.forEach(function (h) {
    h.getMessages().forEach(function (m) {
      const fecha = m.getDate().getTime();
      if (fecha < desde) return;
      ultimo = Math.max(ultimo, fecha);
      avisos.push({ id: m.getId(), fecha: m.getDate().toISOString(), remitente: m.getFrom(),
                    asunto: m.getSubject(), texto: m.getPlainBody().slice(0, 4000) });
    });
  });
  for (let i = 0; i < avisos.length; i += 200) {
    const r = UrlFetchApp.fetch(TINO.replace(/\/$/, '') + '/api/avisos', {
      method: 'post', contentType: 'application/json', muteHttpExceptions: true,
      payload: JSON.stringify({ clave: CLAVE, avisos: avisos.slice(i, i + 200) }),
    });
    if (r.getResponseCode() !== 200) {
      console.error('Tino respondió ' + r.getResponseCode() + ': ' + r.getContentText());
      return; // se reintenta en un minuto
    }
  }
  props.setProperty('desde', String(Math.max(ultimo, Date.now() - 10 * 60 * 1000)));
}
