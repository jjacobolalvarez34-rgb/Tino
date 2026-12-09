# Avisos del banco: conectar el correo (piloto de verificación en vivo)

Para: quien instala Tino en un negocio nuevo. Regla: docs/REGLAS/verificacion_transferencias.md («En vivo»).

## Antes
- La dueña de la cuenta activa en su banco las **alertas por correo de cada pago recibido**. En Bancolombia
  llegan de `alertasynotificaciones@notificacionesbancolombia.com`. Algunas cuentas empresariales no
  mandan alertas sin un plan o sin QR: preguntarle al banco.
- Que autorice por escrito que un programa lea **solo esos correos** de su Gmail.

## Instalar (10 minutos)
1. En Tino, con un usuario que configura la empresa: Caja › Verificar › Correo del banco ›
   «Conectar un correo». Tino muestra la **clave del canal una sola vez**: copiarla.
2. En la cuenta de Gmail donde llegan las alertas: https://script.google.com › Nuevo proyecto. Pegar el
   archivo `https://<dirección de Tino>/avisos-gmail.gs` completo.
3. Cambiar `TINO` por la dirección de Tino y `CLAVE` por la clave. Si el banco no es Bancolombia, cambiar
   `BUSQUEDA` por el remitente de sus alertas.
4. Elegir la función `instalar` y tocar «Ejecutar». Aceptar los permisos de Google. Desde ahí corre cada
   minuto.
5. Probar: hacer una transferencia pequeña a la cuenta. En Tino, en Correo del banco, «Último aviso» debe
   cambiar en uno o dos minutos. Si no llega nada: en script.google.com › Ejecuciones se ve el error.

## Si algo pasa
- **Se perdió la clave:** crear otro canal y apagar el viejo (Apagar). Cambiar `CLAVE` en el script.
- **Los avisos llegan pero Tino no lee el valor:** quedan «no aplica» con su texto completo. Mandar un
  ejemplo (sin datos personales) para ajustar el lector `app.leer_aviso` con una migración nueva.
- **Tiempos (⚑ T5–T7):** se cambian por empresa en `empresa_config` (`transf_vivo_minutos_*`).
