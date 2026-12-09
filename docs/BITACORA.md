# Bitácora

Una entrada por sesión de trabajo, la más reciente arriba. Corta: qué se hizo,
qué falta y qué dudas quedaron.

Plantilla:

```
## AAAA-MM-DD · [tema]
Hecho:
-
Falta:
-
Dudas:
-
```

## 2026-12-09 · Producción al día, latido y roles terminados
Hecho:
- Producción (`bifyhaqlewjlotvnzeil`): 0001 a 0024 aplicadas y verificadas; 70 tablas, sin empresas.
  La primera corrida dijo «aplicada» y la base quedó vacía (no se sabe por qué); se repitió y se
  comprobó en la base. La verificación ignora `rls_auto_enable`, el event trigger que Supabase pone
  en proyectos nuevos.
- Latido (`web/app/api/latido`, `web/vercel.json`): Vercel lo llama a diario para que Supabase no
  pause los proyectos. Probado aquí contra pruebas y producción.
- Roles, pasos 4 a 6 en la web: Configuración › Roles (crear rol copiando otro, permisos por grupo,
  renombrar, activar o desactivar); en Usuarios se da cualquier rol de la empresa y el alcance (un
  punto o todos); «Ver Tino como otro rol» en Más, con franja y «Salir». La API de usuarios
  pregunta por el permiso `gestionar_usuarios`, ya no por el rol viejo.
- 0024: el freno de «siempre queda alguien que administre usuarios» fallaba al cambiar cualquier
  rol (miraba `old.rol_id`, que la tabla rol no tiene). Lo encontró la prueba de navegador.
  558 pruebas locales; `tests/demo/capturas_roles.mjs` 13/13 en tino-pruebas.
- Verificar transferencias en vivo (D-071, 0025), para el piloto de Plaza Imperial: Caja › Verificar
  (anotar, ✔/⏳/✘ con sonido, anular con nota), avisos sin pareja para quien confirma conciliaciones,
  canales con clave, `/api/avisos` y el Apps Script `web/public/avisos-gmail.gs`. Lector probado con los
  dos formatos conocidos de Bancolombia. 590 pruebas locales; `tests/demo/capturas_verificar.mjs` 9/9 en
  tino-pruebas (celular). 0025 aplicada en pruebas y producción. Guía: docs/OPERACION/avisos-banco.md.
- Portada: los precios son una sección (ya no una página aparte; /precios lleva a /#precios) y hay un botón
  «Usar la app» que lleva a /usar: instalar en el celular, en el computador (la misma web como app: manifiesto,
  íconos y un trabajador mínimo, sin caché) o entrar por la web. El .exe sale solo si se define
  NEXT_PUBLIC_TINO_EXE_URL. capturas_portada 16/16 y capturas_usar 9/9 (Chrome la da por instalable).
- Caja › Día más clara: abría en hoy, casi siempre vacío, con una tabla de rayas y «$ 0 en descuadres».
  Ahora un día vacío dice qué hacer (subir archivos, Verificar para lo del momento, «Ver el último día con
  datos»); la tabla trae solo los puntos con algo; la fecha dice «Hoy»/«Ayer»; un día sin revisar ya no
  dice «$ 0 en descuadres». `tests/demo/capturas_caja.mjs` 7/7 con la empresa demo.
Falta:
- Jacobo, en Vercel (lo dejó para después): `CRON_SECRET`, `TINO_LATIDO_EXTRA` (producción),
  `SUPABASE_SERVICE_ROLE_KEY` y Sync fork. Sin eso el latido no corre.
- Piloto (D-072, Milagros · Plaza Imperial): la dueña activa las alertas por correo, conecta el correo
  sola (Caja › Verificar › Correo del banco: Tino le da el programa ya armado) y le da a la responsable de
  Plaza Imperial el permiso «Registrar lo del día en caja» (Configuración › Roles). Probar con una
  transferencia real. Con correos reales, confirmar el lector y los tiempos ⚑ T5–T7.
- Nequi y Daviplata (SMS): faltan mensajes reales. Avisos con la pantalla cerrada: después.
- Paso 7 de roles (dejar `tiene_rol`/`rol_actual` como envoltorios): no urge, ya nada los usa.
Dudas:
- Ninguna nueva.

## 2026-12-03 (4) · Roles: pasos 2 y 3 (en pausa)

Hecho:
- 0022: TODAS las políticas y funciones pasan de roles fijos a permisos. La migración comprueba celda por celda
  (grupo de roles de cada política vs. permiso, para los 7 roles) antes de cambiar nada, y al final exige que
  ninguna política ni función pregunte ya por roles fijos. Dos permisos nuevos: editar_puntos y resolver_nombres.
  El alcance es usuario.punto_id (vacío = todos). Soporte se reconoce por su rol de sistema.
- 537 pruebas de permisos en verde (las 527 de antes sin cambios + 10 de roles propios: una «Cajera» solo ve lo
  de su rol, gana y pierde permisos al instante, alcance por punto). Aplicada en tino-pruebas; Supabase real:
  66 + 12 + 30 + 7 en verde; la guía de la dueña 15/15.
- Paso 3 (web): el marco carga mis_permisos y cada pantalla pregunta puede(permiso) en vez del rol; el punto de
  la persona es su alcance. Compila. **Falta compilar la web completa y probar en el navegador.**

Sigue: compilar y probar (instructivo + capturas), paso 4 (pantalla de Roles y elegir rol en Usuarios: la API
de usuarios todavía guarda el rol fijo), paso 5 (Ver como).

## 2026-12-03 (3) · Guía 15/15, otros datáfonos aplicados y arranque del paso 2 de roles (en pausa)

Hecho:
- Guía de la dueña (docs/INSTRUCTIVO/duena.md) al día: Ventas (metas, productos, Excel), Caja (pestañas y
  reportes), Productos y Más; 15 de 15 pasos comprobados por el agente.
- Cómo van: si el mes en curso no tiene registros, muestra el mes pasado completo y lo dice.
- Demo: registros del día y venta por persona hasta ayer (siembra incremental, sin repetir).
- 0021 (otros datáfonos) aplicada en tino-pruebas; reportes probados de nuevo en el navegador (7/7).
- docs/OPERACION/datafonos.md: cómo configurar un proveedor nuevo por perfil.
- docs/ROLES.md: método del paso 2 (equivalencias por tabla y política, comprobación de las 7 × N celdas).

Sigue (roles, paso 2, migración 0022):
- Las 96 políticas con roles salen de la base local (lista guardada fuera del repo en
  Tino-datos/trabajo/politicas_roles.txt; se vuelve a sacar con la consulta a pg_policies de la bitácora).
- Armar la tabla de equivalencias (tabla, política, grupo de roles → permiso), comprobarla contra los 7 roles,
  reescribir con alter policy y las funciones de ayuda a mano, y exigir las 527 pruebas sin cambios.
- Pedirle a Jacobo reportes reales de otros datáfonos para tests/casos/.
- Producción: "conexion" sigue vacía en produccion.json.

## 2026-12-03 (2) · Otros datáfonos además de Bold y Redeban (en pausa)

Hecho:
- 0021: fuente «datafono» con proveedor (Credibanco, Wompi, Mercado Pago…), terminal_datafono acepta cualquier
  proveedor, el proveedor se exige al final de la importación, comisiones agrupadas por proveedor.
  527 pruebas de permisos en verde. **No está aplicada en tino-pruebas todavía.**
- Lector por perfil (ingesta/tarjetas.leer_perfil): cada empresa dice en perfil_fuente (fuente 'datafono', un
  perfil por proveedor) qué columna es cada dato; entiende fechas DD/MM/AAAA; si el reporte no trae las
  retenciones por separado, queda el total que descontó (sin calcular impuestos). 20 pruebas del lector y 36
  de carga en verde. Empresa y cargar.detectar ya lo usan.
- Web: el filtro de comisiones muestra los proveedores que tenga la empresa. Compila; falta compilar la web
  completa y probar en el navegador.

Sigue:
1. Aplicar 0021 en tino-pruebas, compilar la web y probar.
2. Documentar cómo se configura un proveedor nuevo (docs/OPERACION) y pedirle a Jacobo un reporte real de
   cada proveedor para el caso de prueba (regla: cada importador se prueba con archivos reales anonimizados).
3. Roles, paso 2 (0021 de roles pasa a ser 0022): políticas por permisos con prueba de equivalencia.

## 2026-12-03 · Reportes listos, menú ordenado, catálogo y base de los roles

Hecho:
- Decisiones de Jacobo (D-070): los datos de Milagros se quedan en pruebas; roles aprobados; la encargada
  llena el registro del día.
- 0017 y 0018 aplicadas: venta por producto pasa de 10 s a menos de 1 s (la empresa y el alcance se
  averiguan una vez). La encargada llena el registro del día (base y web).
- Reportes comprobados en el navegador (tests/demo/capturas_reportes.mjs): Metas, Productos, Descargar
  Excel, cuadre por día, comisiones de Bold. Los reportes de caja abren en el último mes con datos.
- Menú ordenado: Caja con pestañas (Día, Reportes, Pendientes, Transferencias, Por confirmar, Sin origen,
  Descuadres); Más con Caja y Configuración (Puntos, Productos, Archivos, Ajustes de Equipo, Usuarios).
- Catálogo (0019): secciones, orden, precio con vigencia (cambiar_precio) y puntos donde se vende (ninguno =
  todos). Pantalla Configuración › Productos, probada en el navegador (tests/demo/capturas_productos.mjs).
- Demo: catálogo con 3 secciones y precios. Se deshicieron dos archivos de la demo que se habían cargado dos
  veces (la huella dependía del día); la siembra ya no duplica.
- Roles, paso 1 (0020): permisos fijos, roles por empresa equivalentes a los de hoy, rol de cada usuario,
  tiene_permiso, mis_permisos, rol de soporte oculto y «siempre queda quien administre». Nadie ve nada
  distinto todavía. 521 pruebas de permisos en verde. Aplicada en tino-pruebas.

Sigue (roles, docs/ROLES.md): 0021 pasa las políticas de roles fijos a permisos con prueba de equivalencia
celda por celda; la web usa mis_permisos; pantalla de Roles; alcance por varios puntos; «Ver como».
Producción: "conexion" sigue vacía en produccion.json.

## 2026-12-02 · Precios de la competencia en restaurantes (anotado desde la sesión de Nef)
Hecho:
- `docs/NEGOCIO/precios-competencia-restaurantes.md`: precios de Fudo, Alegra POS, Vendty, Siigo POS Gastrobar,
  Loggro Restobar y Toteat, con lo que de verdad paga un restaurante y lo que más molesta de cada uno. Enlazado
  desde `docs/NEGOCIO/precios.md`. Pedido de Jacobo para ponerle precio a Tino Restaurante.
Falta:
- Definir el precio de Tino Restaurante (no se decidió nada).
- Confirmar los precios en las páginas oficiales antes de usarlos en una venta.
Dudas:
- Ninguna.

## 2026-11-29 · Reportes de administración (paso 3 del plan, en pausa)

Hecho:
- Descargar Excel en todas las tablas (web/lib/xlsx.ts, sin librerías).
- Ventas › Metas (todas las personas, activas o no) y Ventas › Productos (venta por producto, un punto o todos).
- Caja › Reportes de caja (/caja/reportes): cuadre por punto y día, y comisiones y retenciones de datáfonos
  con filtro Bold o Redeban. En Más, «Reportes de caja» reemplaza la entrada repetida «Caja del día».
- 0016: retefuente, reteIVA y reteICA desglosados (solo la primera vez, no se reescriben) y tres funciones de
  reporte. Aplicada en tino-pruebas. El lector de Bold y Redeban entrega el desglose (17 pruebas en verde).
- 0017: venta por producto rápida (la de 0016 tardaba más de 8 s: revisaba el permiso de cada venta por cada
  producto). 482 pruebas de permisos en verde. **Falta aplicarla en tino-pruebas.**
- Demo: tests/demo/sembrar_caja.py (productos, medios, noviembre de caja y Bold, todo inventado).

Sigue:
- Aplicar 0017 en tino-pruebas (--desde 0017) y repetir tests/demo/capturas_reportes.mjs. Ese guion busca
  títulos de tabla que no son texto visible: cambiar sus comprobaciones por textos de columnas.
- Ordenar el menú (Caja con pestañas, Configuración) y luego catálogo con secciones.
- Producción: "conexion" sigue vacía en produccion.json.

## 2026-11-27 (2) · Arranca el paso 3 del plan (pausado por el límite de uso)

- Producción: "conexion" sigue vacía en produccion.json; no se aplicaron migraciones.
- Hecho: web/lib/xlsx.ts, un .xlsx de una hoja sin librerías (números como números, encabezado en negrita,
  probado abriéndolo con openpyxl). Todavía no está conectado a ninguna pantalla.
- Sigue: botón "Descargar Excel" en components/Tabla.tsx (junto a Copiar como números), luego los 4
  reportes de docs/MAPA.md (cumplimiento de todas las asesoras, venta por producto y punto, recopilado del
  cuadre, comisiones y retenciones con la migración 0016 para separar retefuente, reteIVA y reteICA) y
  ordenar el menú (Caja con pestañas, Configuración).

## 2026-11-27 · Rumbo nuevo: Milagros se va, Tino son tres caras

- Milagros compró un POS con ERP y deja de ser cliente (D-069). El Excel deja de ser entrada.
- Plan actualizado (docs/PLAN.md §0): Administración web (funciona), Vender web y App sin internet
  sobre una sola base (D-068); Administración y Vender en la misma web; la App como versión instalable de Vender.
- docs/PLAN_APP_MOVIL.md sin el choque del Excel; la migración de la app vieja queda como guía para otros clientes.
- docs/MAPA.md (26 nov): mapa de secciones, lo repetido y los 4 reportes que faltan, en espera de aprobación.
- El contexto de la app vieja quedó fuera del repositorio, en Tino-datos/contexto.

Falta (en este orden): producción (lo de Jacobo), kit de venta con videos tutoriales, reportes y menú,
Vender, App, roles.

## 2026-11-26 · Formación y desempeño (tarea 011: A, B y diseño de C)

Hecho:
- **Base (0015)**: registro del día por persona con origen manual o integración (A9), indicadores por
  empresa, etapas del ciclo con su historia, vista de lo que cuenta cada día, plantilla sugerida solo
  con botón. 53 pruebas nuevas (467 en total, las 414 de antes sin cambios). Aplicada en tino-pruebas
  con la verificación de permisos en verde.
- **Web**: Equipo abre con la formación (lo que hay que hacer, cómo van, pasos, calendario de lunes a
  domingo, lista). Registro del día en + Registrar (todas las personas del punto en una pantalla, con
  + y −). Ficha con paso del ciclo y sus indicadores. Ajustes con etapas, indicadores, nombre del
  programa y plantilla. Evaluación sin criterios explica cómo crearlos. Recorrido de Equipo empieza
  por la formación. Para la responsable de punto, "quién necesita apoyo" ya no muestra personas de
  otros puntos (también en Hoy).
- **Portada (B)**: «Buscando la causa…» ya no queda encima de «Causa probable» aunque el sistema pida
  reducir movimiento; el resaltado del cierre va en Punto Plaza; /precios ya mostraba los tres planes
  (lo de Vercel era una versión vieja); el plan Equipo nombra la formación.
- **Roles (C)**: diseño en docs/ROLES.md y D-066. Sin código.
- **Pruebas en el navegador**: tests/demo/navegador.mjs (prende la web y Chrome sin ventana y los
  apaga), capturas_formacion.mjs (la responsable registra 2 personas en 20 toques), capturas_portada.mjs
  e instructivo.mjs, el agente que recorre Tino como la dueña y escribe docs/INSTRUCTIVO/duena.md
  (13 de 13 pasos comprobados).
- La maqueta quedó en docs/pantallas con puntos y programa genéricos; el original, fuera del repositorio.
- La empresa demo tiene formación sembrada (tests/demo/sembrar_formacion.py), con una responsable y una líder.

- A7 (más tarde el mismo día, Jacobo: "los creamos nosotros"): en tino-pruebas, 2 de coordinación (lider) y
  11 encargadas (responsable_punto, una por punto, también Kennedy), con correos inventados, nombres de
  relleno, sin invitar y con clave temporal. Las claves quedaron fuera del repositorio.
- Nombres de octubre (Jacobo): «Angie» de Plaza Imperial = Angie Padilla; «tatiana» de Salitre y Plaza Claro =
  Angie Tatiana Gordo. Se agregaron sus asignaciones a esos puntos con las fechas de los Excel (cerradas) y se
  resolvieron: ya no queda venta de octubre sin persona. Ojo: el alias «tatiana» en Plaza Claro queda para Angie
  Tatiana, y allí también trabajó Tatiana Castro (que en el Excel aparece con nombre completo).
- Comprobado en Supabase (tino-pruebas): separación entre empresas 66/66, operación 12/12, Equipo 30/30 y la cola
  de archivos de punta a punta 7/7. probar_supabase.py ya no cuenta exacto los usuarios de A (otras pruebas crean
  más) ni intenta entrar con los usuarios de la demo.
- Producción: no se aplicaron migraciones. La clave que Jacobo pasó es la de tino-pruebas y no se probó en
  producción (sería adivinar una clave). Falta que Jacobo ponga la conexión de producción.

Falta:
- Aplicar 0012 a 0015 en producción cuando Jacobo lo diga.
- Construir los roles configurables cuando Jacobo apruebe docs/ROLES.md.

Dudas para Jacobo:
- ¿La encargada también llena el registro del día? Hoy no (el brief dice responsable, líder y dueño).
- La clave de la base de tino-pruebas quedó escrita en el chat: cambiarla al pasar a vender.

## 2026-11-20 (tarde, 2) · Clave temporal, sonido apagado y Salitre

- Usuarios sin correo: crear da una clave temporal que se ve una sola vez; al entrar, Tino obliga a
  cambiarla (marca clave_temporal). Botón «Clave temporal nueva». Irina quedó con clave temporal.
- Portada: el sonido de la ventisca está apagado hasta que la persona lo active (botón en la cabecera).
- Salitre cargado en tino-pruebas (31 días, 57.963.607). El perfil de venta por persona en pruebas
  era el viejo (sin «v» ni «No abrió»); se actualizó.

Falta: descartar los «No Abrió», total de octubre por punto, lista de nombres sin reconocer para
Jacobo, y probar la clave temporal en la web.

## 2026-11-20 (tarde) · Ventisca en la portada y acceso de Irina

- La ventisca pasó del programa a la portada (D-065, corrección): al pulsar una sección del menú
  el viento se lleva lo que se ve, suena el soplido y aparece la sección. En el programa se quitó
  (y el interruptor de sonido de Más). `lib/ventisca.ts` ahora elige sola los pedazos visibles.
- Acceso de Irina (dueña) en tino-pruebas, en la empresa Milagros, con un correo inventado y sin
  mandar ningún correo. La clave quedó fuera del repositorio, en Tino-datos.
- Jacobo aplicó 0012, 0013 y 0014 en tino-pruebas (verificado).

Falta: cargar Salitre en pruebas, descartar los "No Abrió", probar la cola (tests/web/probar_cola.py)
y crear a Irina en producción cuando Tino esté listo para ella.

## 2026-11-20 (mañana, 2) · Siigo real, facturar por Siigo, cerrar el día, Caja y ventisca
Hecho:
- docs/PLAN.md: el plan maestro, con el principio de D-061 (Tino reemplaza las herramientas del
  cliente; el Sheet de control no se construye; el Excel de Milagros es un adaptador de transición).
- Siigo con datos reales (solo lectura): 5.495 facturas de octubre en tino-pruebas, todas con punto
  (centro de costo; MAY → punto P12 "Ventas al por mayor"). Error corregido: en Siigo date_end no
  incluye ese día. Hallazgos: venta sin facturar (el Excel dice más que Siigo) y el vendedor de
  Siigo es el usuario de la caja, no la asesora.
- Facturar a través de Siigo (D-063): motor con Idempotency-Key y 13 pruebas sin red; script de
  prueba real solo para la empresa de pruebas de Siigo. Vender sin internet (D-064), en el plan.
- 0014 cerrar el día: cerrar_dias / desbloquear_dia, trigger que exige rol y nota para abrir, candado
  sobre caja, pagos, ventas y deshacer; historial en jornada_cierre. 414 pruebas de permisos.
- Web: pantalla Caja (día por día, cerrar y desbloquear); las pantallas de caja de antes ya van en
  el marco nuevo; portada sin hueco bajo el menú y con el ícono de Tino; ventisca al cambiar de
  pantalla (los elementos se van con el viento, girando, y suena un soplido; se apaga en Más).
- Jacobo no vio la ventisca: el programa respetaba "reducir movimiento". Ahora corre siempre (D-065).
Falta (Claude):
- Pantalla Conciliación completa (conciliado, por confirmar, sin pareja) con la dirección 2.
- Pasar el contenido de Transferencias, Descuadres, Sin origen, Archivos y Puntos a la dirección 2.
- Caja con la empresa demo (sembrarle días) para las capturas.
Falta (Jacobo), recordatorio:
1. Aplicar D:\Repositorios\Tino-datos\aplicar_0012_y_0013.sql en tino-pruebas, y luego la 0014
   (db/migrations/0014_cerrar_el_dia.sql).
2. llave_servicio y conexion en D:\Repositorios\Tino-datos\produccion.json.
3. Vercel: SUPABASE_SERVICE_ROLE_KEY y variables por ambiente; Sync fork en tino-techh/Tino.
4. Supabase Auth: Site URL y /clave en Redirect URLs.
5. Pedir a Siigo una empresa de pruebas (para probar facturar de verdad).
6. Con la dueña: prefijo MAY y por qué el punto 04 figura como mayorista.
7. Dónde guardar la copia propia de respaldos (no en GitHub: los repositorios son públicos).
8. Con un contador: contingencia DIAN para vender sin internet.
Dudas:
- Estados "conciliada" y "bloqueada" de la jornada: las reglas no los definen; no se usan aún.
- Cerrar el día también lo puede hacer la responsable de punto (su punto): supuesto de Claude.

## 2026-11-20 (mañana) · E por cola, Redil y decisiones de Jacobo
Hecho:
- Decisiones de Jacobo: E por cola (D-057), dos respaldos: Supabase Pro y uno propio (D-058),
  Vercel Pro con la primera venta (D-059), más bancos con lo aprendido en el conciliador de Redil
  (D-060). Lo del nombre del cliente en el repositorio público no le preocupa a la dueña.
- Revisión de Redil (D:\Redil proyecto): conciliador contable (auxiliar contra extracto) de Banco
  de Bogotá y Coopcentral, con reglas por banco en JSON. Se toma la lógica, no los datos.
- E · 0013 (archivo_en_cola + carpeta «archivos» en Storage por empresa), Archivos → Subir
  archivos en la web, y el programa de escritorio procesa la cola al abrir y cada 3 minutos.
  394 pruebas de permisos, 2 del procesador. Tino.exe reconstruido.
- MODELO_DATOS.md al día, tareas 009 y 010, prueba del lector tolerante (3 de 3).
Falta:
- Jacobo: aplicar D:\Repositorios\Tino-datos\aplicar_0012_y_0013.sql en tino-pruebas (una sola
  transacción). Después Claude corre tests/web/probar_cola.py y recarga los puntos de octubre.
- Jacobo: llave_servicio y conexion en produccion.json; variables de Vercel; Site URL y /clave.
- La copia propia de respaldo: dónde guardarla (no en GitHub mientras el repositorio sea público).
- Más bancos (D-060): leer Bogotá y Coopcentral como perfiles de banco por empresa.
- Pantallas de caja con la dirección 2.

## 2026-11-20 · Revisión de la dueña: bloques A, B, C (preparado), D y F
Hecho:
- A · punto 02: el perfil acepta varios nombres por columna (su DESC FACT dice «v» en vez de
  FECHA) y el lector usa el diseño del libro cuando en una hoja borraron un encabezado (días 5 y
  30). punto 02 se lee completo: hojas 56.380.107 y resumen 57.963.607; la diferencia es el día 1.
- A · Día 1 de punto 01 y de punto 02: la hoja dice $0 y el resumen no. Ahora es «problema
  del archivo» (tipo archivo_inconsistente, 0012), con su fila; no se cambia ningún valor (D-055).
- A · «No abrió» es día sin venta, no persona. «BOLSAS KIT PROFESIONAL» no era un nombre: es un
  producto sin reconocer (fila de la hoja 31); se resuelve como producto. «tatiana» queda por
  resolver. La lista agrupa los repetidos. 14 pruebas del lector.
- A · Hora de Bogotá en toda la web; «Sin datos de septiembre para comparar»; una sola forma de
  calcular el ticket, con su «?» que lo explica, y la venta sin persona como fila del ranking para
  que cuadre con Hoy; meses en minúscula.
- A8 · Empresa de demostración inventada (tests/demo/sembrar_demo.py) y 11 capturas a 390 y 1440 px
  con Chrome sin ventana (tests/demo/capturas.mjs, perfil en D:). Enviadas a Jacobo.
- B · Archivos → Por resolver: nombre o producto en un toque (resolver_nombre, resolver_producto,
  descartar_error, 0012). 381 pruebas de permisos.
- C · Preparado: aplicar_migraciones.py + verificar.sql (probado en una base nueva: 6 de 6),
  respaldo y restauración probados (44 tablas, 103.825 filas iguales), comparar_totales.py, guía en
  docs/OPERACION/produccion.md con respaldos y costos.
- D · Pantalla Usuarios (dueño y soporte): crear sin invitar, invitar, recuperar clave, rol y
  punto, desactivar y activar; /clave para poner la clave. 12 de 12 con las empresas inventadas.
- F · /precios pública y precios solo en web/lib/precios.ts; docs/NEGOCIO/precios.md; D-053 cierra
  P-003.
- GitHub: el repositorio queda fijo con la cuenta jjacobolalvarez34-rgb (había dos guardadas).
Falta:
- Jacobo: aplicar 0012 en tino-pruebas (D:\Repositorios\Tino-datos\aplicar_0012.sql). Después,
  Claude recarga en pruebas punto 02, punto 01, punto 04, punto 08 y punto 10 con el perfil nuevo
  (borrar sus cargas en octubre/cargas_supabase/ para que se lean otra vez) y descarta con nota los
  «No abrió» ya cargados.
- Jacobo: poner llave_servicio y conexion en produccion.json; variables de Vercel por ambiente;
  Site URL y /clave en Auth; SMTP propio para invitar. Después Claude hace todo el bloque C.
- Decidir respaldos (A, B o C) y Vercel Pro.
- E · Subir archivos desde la web: dos caminos en docs/OPERACION/subir-desde-la-web.md.
- Pasar la dirección visual a las pantallas de caja (aprobado, próxima sesión).
- Prueba automática del lector tolerante con un libro inventado: 3 de 3
  (motores/conciliador/test_lector_tolerante.py). MODELO_DATOS.md al día; tareas 009 y 010.
Dudas:
- Ninguna nueva: lo pendiente depende de Jacobo (0012 en pruebas, llaves de producción, E).

## 2026-11-19 · Equipo, nueva dirección visual y página pública
Hecho:
- Todo pasa a main (D-047). Vercel publica desde un fork que sigue arranque; cada subida va a las dos.
- Web conectada a tino-pruebas en este computador (web/.env.local, fuera del repositorio) y
  `D:\Repositorios\Tino-datos\abrir_web.cmd` para abrirla en http://localhost:6001 con todo en D:.
- 0011_equipo: roles lider y responsable_punto; persona en varios puntos con vigencia;
  venta_asesora_dia aparte de venta (D-048) con reparto ⚑ en partes iguales (D-049); metas por
  período, también desde el Excel (D-050); seguimiento, evaluaciones, sesiones y compromisos
  privados (D-051); recorrido por usuario; plantilla de tipos de observación. 364 pruebas de
  permisos en verde (73 nuevas, dos empresas y cada rol).
- Lector genérico de venta por persona y meta del mes (ingesta/venta_personas.py, 10 pruebas).
  Octubre cargado en la base local: 10 puntos, cuadra con los totales del DESC FACT.
- Nueva dirección visual (DESIGN.md §15, D-046): Hoy, Equipo (lista y ficha), Ventas, Registrar
  (observación, compromiso, evaluación, diagnóstico u objetivo, sesión, meta), Ajustes de
  Equipo y recorrido guiado de 6 pasos (driver.js). Revisadas con UI UX Pro Max.
- Página pública en "/" con el sello de Mamut Herd y animaciones siempre activas (D-052).
- Siigo de Milagros conectado: la API aceptó las credenciales (D:\Repositorios\Tino-datos\siigo.json).
Falta:
- Que Jacobo aplique 0011 en Supabase; después: perfil de venta por persona de Milagros
  (trabajo/scripts/perfil_venta_persona.py) y cargar octubre (cargar_octubre.py supabase).
- Aprobación de Jacobo de la dirección visual antes de pasar a ella las pantallas de caja.
- punto 02: su DESC FACT dice "v" en vez de "FECHA" en el encabezado; se carga cuando lo corrijan.
- punto 01, hoja del día 1: el total suma la columna I en vez de la H (la revisión de
  caja lee 0 ese día; el DESC FACT sí trae los 4.675.000).
- Dos nombres sin reconocer en octubre (uno en punto 01, uno en punto 06).
- Prueba en Supabase con una segunda empresa inventada para las tablas de 0011.
- Dirección web de Mamut Herd para el enlace del sello.
- Etapa sin internet, al final.
Dudas:
- ¿La asesora debería ver sus propios compromisos? Hoy no ve ninguno (no estaba en la tarea).
- Cumplimiento personal: en octubre solo hay metas por punto; "quién necesita apoyo" por
  cumplimiento solo funciona con metas personales.

## 2026-11-13 · Consignaciones, y las migraciones 0008 a 0010 en Supabase
Hecho:
- Señal de las reglas (descuadres.md): consignación anotada que no aparece en el extracto
  ese día ni el siguiente. Se cruza por monto entre todos los puntos (las consignaciones
  llegan sin código). Es señal: no explica plata. Python y TypeScript dan lo mismo en los
  30 días de septiembre. punto 01 anotó 6 y las 6 llegaron el mismo día.
- 0010: la caja del Excel (consignaciones, gastos, base) entra con su fila. 289 pruebas.
- Jacobo reactivó tino-pruebas (estaba pausado) y aplicó 0008, 0009 y 0010. En Supabase
  pasan 57 + 12 pruebas, y el usuario de Milagros entra y ve sus 11 puntos configurados.
- Clave del usuario de Milagros cambiada a pedido de Jacobo.
Falta:
- Que Jacobo punto 08 los archivos de un mes en el `.exe` y lo revise con los datos reales.
- Credenciales de Siigo (tarea 007) y publicar la web (tarea 008).
Dudas:
- Ninguna nueva.

## 2026-11-13 · Extracto completo, Siigo, Ajustes, menú lateral y la web
Hecho:
- Tarea 006 hecha (criterios cumplidos): el `.zip` de Bancolombia se abre solo y entra
  igual que el PDF; la copia queda como "Bancolombia movimientos 1 de septiembre a 30 de
  septiembre del 2026.pdf"; el Excel de transferencias da los mismos totales por punto que
  el conciliador en los 30 días de septiembre; los 18 pagos sin origen son los mismos que
  encuentra el conciliador (Nequi y transferencias de cuenta); al asignar uno, esa
  transferencia pasa de "no llegó" a "llegó".
- Genérico (D-040): `clasificar_linea_banco` en los dos lenguajes (106 casos, 0 diferencias
  al azar); reglas del perfil de cada empresa más las del formato del banco.
- 0008 (extracto completo, asignar con nota) y 0009 (facturas). 284 pruebas locales.
  Falta aplicarlas en Supabase: `D:\Repositorios\Tino-datos\aplicar_0008_y_0009.sql`.
- Siigo (D-041): conector por API, probado con un Siigo inventado según la documentación
  (7 pruebas). Ajustes en el `.exe`: conectar, ver qué trae, asignar puntos y traer.
- Ajustes → Puntos de venta: crear y editar, código de pago, datáfonos, nombres en el Excel.
- Menú al costado (D-043); el `.exe` abre maximizado.
- Web en `web/` para Vercel (D-042): 8 pantallas, revisión en TypeScript igual a Python en
  los 30 días. `next build` pasa. Next.js 14.2.35 (la 14.2.15 tenía una vulnerabilidad).
- Investigación de API de facturación: docs/FUENTES/facturacion_api.md.
Hallazgos:
- ADDI no se puede cuadrar línea por línea: el punto anota lo vendido con ADDI y ADDI
  paga después, en bloques y con otros montos ("PAGO DE PROV…").
- C: bajó de 3,5 GB a 1,9 GB libres durante la sesión sin que Tino escribiera ahí (todo
  quedó en D:). Hay una caché vieja de pip de 2023 en `C:\Users\Admin\AppData\Local\pip`
  (716 MB) que Jacobo puede borrar si necesita espacio.
Falta:
- Aplicar 0008 y 0009 en tino-pruebas (sin eso el `.exe` conectado y la web fallan en
  Transferencias y Sin origen).
- Credenciales de Siigo de Milagros y un Partner-Id para probar con datos reales (tarea 007).
- Publicar la web en Vercel y llevar la carga de archivos a la web (tarea 008).
- Consignaciones: entran ordenadas, pero aún no se cruzan con lo anotado en el Excel.
Dudas:
- ¿Las facturas de Siigo deben compararse con el Excel del día (unidades y formas de pago)?
  Está en las señales de las reglas; falta decidir cuándo.

## 2026-11-03 · Migraciones 0004 a 0007 y el programa conectado a la base
Hecho:
- 0004 (operación diaria), 0005 (bancos, conciliación, verificación y festivos 2024–2030),
  0006 (descuadres, causas y valores D1 a D6) y 0007 (vistas, importar_archivo,
  deshacer_archivo y guardar_revision). 259 pruebas locales con dos empresas y cada rol.
  Jacobo las aplicó en tino-pruebas; 57 + 12 pruebas pasan en Supabase con el cliente real.
- `panel/datos/`: cliente de la API con la sesión del usuario (nunca la llave de servicio),
  la configuración de la empresa leída de la base, la carga de archivos y la revisión
  desde la base. `emparejar` en el contrato y los dos lenguajes.
- Perfiles de Milagros cargados en tino-pruebas: nombres de los puntos en su Excel y el
  datáfono que se ignora. puntos.json ya no hace falta para el programa conectado.
- Base local `tino_local` en D: con los maestros de Milagros, y `tests/local/cliente_psql.py`
  para probar sin PostgREST (el ejecutable descargado fue bloqueado y se borró).
- Septiembre de punto 01, de punta a punta: los 4 archivos suben, se rechazan
  repetidos, y desde la base sale lo mismo que desde los archivos en los 30 días. Deshacer
  y volver a subir deja todo igual (D-039).
- Decisiones D-036 a D-039.
- Pantallas del programa conectado (`panel/tino.html` y `panel/servicio.py`): entrar con
  correo y clave, Archivos (leer antes de subir, historial, Deshacer, nombres por
  resolver), Revisión del día desde la base, Transferencias, Por confirmar, Descuadres
  (con pruebas y cierre con nota) y Ventas con tarjeta. Probadas con la base local y el
  servicio también contra Supabase. Tino.exe abre conectado si encuentra `tino.json`
  (dirección y llave pública), y sin conexión si no.
- Las fotos de pantalla completa capturaron la pantalla de Jacobo mientras usaba el PC:
  se borraron. Las pruebas de la ventana ahora leen su contenido, sin fotos.
- Usuario de Milagros en tino-pruebas: `tino.baseddatos@gmail.com`, dueño. La clave está
  en `D:\Repositorios\Tino-datos\usuario_milagros.json`.
Falta:
- Tarea 006: subir el `.zip` de Bancolombia, copiar el PDF con nombre claro y exportar
  `TRANSFERENCIAS {fecha}.xlsx` como el conciliador (7). Hoy Tino no lo hace.
- `SUPABASE_DB_URL` está vacía en `.env`: Jacobo aplica las migraciones a mano.
- "Angie" en la hoja del 27 de punto 01 no está en los alias de ese punto.
Dudas:
- Ninguna nueva.

## 2026-11-02 · Causas del descuadre: compensación, billete y precios
Hecho:
- `causa_compensacion`, `causa_billete` y `causa_precios` en el contrato y en los dos
  lenguajes: 96 casos pasan en los dos y 0 diferencias en 30.000 comparaciones al azar.
- La revisión las usa. La suma de precios es pista: se muestra y no explica (regla R05 en
  `reglas_sin_peso`). Sin configuración, la causa no se revisa y se avisa.
- Valores tomados del conciliador (`cierre_config.json`), como dicen las reglas. Quedan
  como supuestos D5 y D6 en `docs/REGLAS/descuadres.md`.
- Septiembre de punto 01: 18 días sin causa clara (antes 19). El 29 ahora se
  explica por compensación con el 28. Ningún descuadre del mes es un número justo de
  billetes. Los demás siguen sin causa clara: es lo correcto, no hay una que los explique.
Falta:
- Jacobo confirma D5 y D6.
Dudas:
- Ninguna nueva.

## 2026-11-02 · Primer Tino.exe
Hecho:
- `panel/app.py` y `panel/inicio.html`: una ventana con dos pestañas, revisión del día y
  ventas con tarjeta, en HTML con los tokens de DESIGN.md (D-035). La primera versión, en
  Tk, no tenía la estética de Tino y se reemplazó. Busca `puntos.json` junto al programa o
  en una carpeta `Tino-datos` de más arriba, y guarda los HTML junto a él, en `revisiones/`
  y `tableros/`. Cada resultado abre en otra ventana.
- `panel/construir_exe.py` empaca todo con PyInstaller como carpeta (D-034), con el ícono
  de Tino. Construido en `D:\Repositorios\Tino-datos\app\Tino\Tino.exe`, 63 MB; C: no cambió.
- Con los archivos de septiembre, el `.exe` saca los mismos HTML, byte por byte, que la
  versión en Python. La ventana se probó tocando los botones: error junto al campo sin
  Excel, archivos elegidos, revisión abierta en otra ventana, error claro con un archivo
  que no es reporte.
- La primera vez que abre, la ventana queda en negro unos 10 segundos mientras el motor de
  Edge prepara su carpeta. Después abre rápido.
Falta:
- Jacobo dijo que al motor de transferencias le falta arreglar algo, pero no dijo qué.
  Preguntarle.
- Lo mismo que en la entrada anterior: causas de billete, compensación y precios.
Dudas:
- Ninguna nueva.

## 2026-11-02 · Primera versión de la revisión de la mañana
Hecho:
- `causas_de_cruce` en el contrato y en los dos lenguajes: 0 diferencias.
- Lectores del Excel diario (adaptador sobre el lector del conciliador) y del extracto.
- `motores/revision.py` y `panel/revision/`: la revisión de un día, por punto. Probada con
  todo septiembre de un punto real, y su pantalla corre sin errores en Node.
- Redeban sí distingue débito y crédito (`TIPO TARJETA`).
Falta:
- Causas que aún no revisa: error de billete, compensación entre días y combinación de
  precios. Por eso muchos días salen "sin causa clara".
- Excels de los otros 10 puntos en D: para probarla completa.
- Cruce de los depósitos de Bold y Redeban contra el banco dentro de la revisión.
Dudas:
- Ninguna nueva.

## 2026-11-02 · Reglas reescritas con datos reales
Hecho:
- Con permiso de Jacobo, se reescribieron los tres archivos de `docs/REGLAS/` con lo que
  mostraron los datos reales y lo que hace el conciliador. Cierra las contradicciones
  H-14 a H-26. Es un borrador: quedan supuestos ⚑ para Jacobo.
Falta:
- Jacobo revisa las reglas y elige los casos de control (tarea 004).
Dudas:
- ¿Redeban distingue débito y crédito? Su reporte tiene una columna `TIPO TARJETA`.

## 2026-11-02 · Corrección de Cajas y Kits, y migración 0003
Hecho:
- Jacobo aclaró que Caja y Kit son productos distintos. Se había asumido lo contrario: las
  Cajas quedaron sin código y los Kits son productos aparte. Nada se borró.
- `0003_importacion.sql`: archivos y errores de importación, con hash único por empresa y
  archivos que se deshacen sin borrarse. Probada en local. **Aún no está aplicada.**
- Tarea 003 cerrada, con la salvedad de D-032.
Falta:
- Jacobo aplica 0003 en el editor SQL.
- Jacobo apaga el registro abierto.
- Definir la tarea 004 antes de escribir 0004.
Dudas:
- Falta el código de Siigo de las Cajas y de un acondicionador.

## 2026-11-02 · Milagros cargada en tino-pruebas
Hecho:
- Maestros de Milagros cargados: puntos, asesoras con código, alias por punto, productos,
  datáfonos y códigos de pago. Verificado leyendo la base.
- Un punto queda de tipo mayorista y ADDI sin conciliar, por decisión de Jacobo.
- Copia actualizada de `mapeo_siigo` en `D:\Repositorios\Tino-datos\`, con los productos que
  faltaban. Códigos sacados de reportes de Siigo; uno no apareció y queda sin código.
Falta:
- Jacobo revisa 10 alias al azar.
- Jacobo apaga el registro abierto en Authentication, y cambia las llaves.
- Siguiente migración: importación y operación diaria.
Dudas:
- Se asumió que "Caja" en el Excel es "Kit" en Siigo, por el nombre. Jacobo debe confirmarlo.

## 2026-11-02 · Cargador de maestros y simulacro de Milagros
Hecho:
- `ingesta/maestros.py`: genérico, con simulacro por defecto y sin datos de ningún cliente.
- Simulacro de Milagros contra `tino-pruebas`, solo leyendo: sin avisos. No se cargó nada.
- Decisiones D-032 y D-033.
Falta:
- La orden de Jacobo para cargar.
- Jacobo apaga el registro abierto en Authentication.
Dudas:
- Productos del Excel que no están en `mapeo_siigo`, y productos sin código de Siigo.

## 2026-11-02 · Asesoras leídas de Google Drive
Hecho:
- 0002 aplicada por Jacobo en Supabase y verificada por la API.
- Con permiso de Jacobo se leyó en Drive, solo lectura, la columna de asesoras de
  septiembre y octubre de los 11 puntos. El borrador queda en D:, sin cargar nada.
- Hallazgos: las asesoras rotan mucho entre puntos; hay filas que no son personas (domingo,
  festivo, no abrió); los nombres vienen con errores; y la hoja se llama distinto entre
  meses, así que el lector debe buscarla por nombre normalizado.
Falta:
- Jacobo resuelve los nombres dudosos y un apellido.
- Cargador genérico con simulacro, y carga de Milagros en `tino-pruebas` (tarea 003).
- Jacobo apaga el registro abierto en Authentication: sigue encendido.
Dudas:
- Existe una hoja de Bodega además de los 11 puntos. ¿Se carga como punto de tipo bodega?

## 2026-11-02 · Migración 0002 y decisiones de asesoras
Hecho:
- Consulta final de 0001 en Supabase: 45 políticas, 17 triggers, ninguna tabla sin RLS y
  sin permiso de TRUNCATE, como se esperaba.
- `0002_asesoras.sql`: código automático y alias por punto (D-030). 101 pruebas en verde en
  Postgres local, con los datos del servidor en D:. **Aún no está aplicada en Supabase.**
- Tipos de venta de Milagros definidos (D-031).
- Simulacro de maestros, sin escribir en Supabase: el lector viejo funciona con el Excel
  real si se usa `LibroXlsx` directo. `leer_libro` no se usa porque guarda caché en C:.
Falta:
- Jacobo aplica 0002 en el editor SQL.
- Jacobo apaga el registro abierto en Authentication: sigue encendido.
- Faltan los Excels diarios de 10 puntos: en Descargas solo está uno. Sin ellos no hay
  asesoras completas para la tarea 003.
Dudas:
- Algunos productos del Excel no están en `mapeo_siigo` y otros no tienen código de Siigo.
  Jacobo debe revisarlos antes de cargarlos.

## 2026-11-02 · Extracto de julio y corrección de la unión de reportes
Hecho:
- Con el extracto de julio se encontró un error del tablero: los archivos procesados con la
  macro pierden las columnas de estado y de préstamo, y ganaban la unión por traer más
  filas. Ahora gana el reporte con préstamo, y sin columna de estado una venta con depósito
  0 no se cuenta. Salieron del histórico unos 200 cobros fallidos.
- Julio contra el banco: sin bloques con 10 % de menos. El préstamo del reporte da exacto.
  Un bloque llegó un día hábil más tarde: el cruce debe mirar el día siguiente.
- Jacobo aclaró que el conciliador se equivocaba mucho en Bold. Por eso `core.py` no sirve
  de árbitro para Bold: el árbitro es el extracto del banco.
Falta:
- Respuesta de Jacobo sobre tipos de venta y alias por punto, para la tarea 003.
Dudas:
- Dos primeros bloques de julio sin línea en el banco: el extracto puede no cubrirlos.
- Las diferencias pequeñas de agosto y septiembre siguen sin explicación; julio no las tiene.

## 2026-11-02 · 0001 aplicada en tino-pruebas
Hecho:
- Jacobo creó `tino-pruebas` y corrió 0001. Quedó la versión final y la base está vacía.
- Las llaves están en `.env`, que git ignora. Jacobo las va a cambiar después, porque
  pasaron por el chat.
- Prueba de separación en la base real: 57 de 57, con los cinco roles en dos empresas
  inventadas (`tests/rls/probar_supabase.py`). Tarea 002 hecha.
Falta:
- Apagar el registro abierto en Authentication: sigue encendido.
- Consulta final en el editor SQL: políticas, triggers y TRUNCATE.
- Cambiar las llaves cuando termine la configuración.
Dudas:
- Ninguna.

## 2026-11-02 · Tablero histórico y depósitos de Bold contra el banco
Hecho:
- Dos crasheos más mientras corrían procesos míos. Windows registra que el equipo estaba
  entrando en suspensión (`SleepInProgress=1`, sin pantalla azul) y con memoria de sobra:
  no fue por memoria. Hipótesis sin comprobar: C: al 99 % al suspender.
- Regla reforzada en `CLAUDE.md`: nada se escribe en C:. Lo pesado va por tandas, con
  avance en `D:\Repositorios\Tino-datos\trabajo\`, y pidiéndole a Windows no suspenderse.
- Tablero histórico en `D:\Repositorios\Tino-datos\tablero_historico.html`, fuera del
  repositorio: 16 meses y 11 puntos. El código de la pantalla corrió en Node en sus 204
  combinaciones de mes y punto, sin errores. No se revisó en un navegador, porque Edge
  podría escribir en C:.
- 37 extractos contra los depósitos de Bold. De los 44 bloques con línea en el banco, 36
  coinciden exacto.
- El préstamo es anterior a lo que se creía: en mayo de 2026 el banco recibió 10 % menos y
  el reporte no traía la columna. De ahí salía el 90 % del conciliador (D-029).
Falta:
- Lector del Excel diario y extracto como fuente de transferencias.
- Revisar la pantalla en un navegador cuando C: tenga espacio.
Dudas:
- Agosto y septiembre, ya con la columna del préstamo, tienen bloques que llegaron con un
  poco menos que el reporte. Son pocos y pequeños, y no tienen explicación. ¿Bold cobra algo
  que el reporte no muestra? Conviene preguntarle a Bold.
- Faltan extractos de buena parte de junio a agosto en Descargas.
- `Metro AutoSur` y `D209058`: datáfonos de 2025 sin punto asignado. Lo decide Jacobo.
- Septiembre de 2025 no aparece en los reportes.

## 2026-11-02 · Lector probado contra todo el historial de reportes
Hecho:
- Con permiso de Jacobo, el lector pasó por 142 reportes de Bold y Redeban, de mayo de
  2025 a septiembre de 2026, comparados contra `core.py`. Los fallos enseñaron más que
  los aciertos, y quedaron corregidos con su prueba:
  - Las `REVERSION` de Redeban son ventas devueltas y restan. Antes se descartaban y se
    sumaba de más. Entraron al contrato y a los dos lenguajes.
  - El formato anterior de Bold usa `ESTADO ACTUAL` en vez de `OPERACIÓN`. Sin leerla, un
    `COBRO NO REALIZADO` contaba como venta. **El conciliador actual tiene ese error**: no
    se corrigió ahí, porque es la referencia.
  - Encabezados repetidos a la derecha, datos en otra hoja, y totales o encabezados en
    medio de los datos ya no tumban el lector.
- `unir_reportes` evita contar dos veces cuando un mes está descargado varias veces.
- El tablero ya tiene filtro por mes y una gráfica por mes para ver todo el periodo.
- Depósitos de Bold de septiembre contra el extracto: ningún bloque necesitó el 90 %, así
  que `bold_porcentajes_deposito` salió de 0001 (D-029). 88 pruebas de permisos en verde.
- El computador se crasheó con C: al 99 %, con dos procesos pesados a la vez. Nada se
  perdió. Se agregó la regla de trabajar solo en D: en `CLAUDE.md`.
Falta:
- Terminar la comparación de depósitos de Bold contra todos los extractos: se cortó con
  el crasheo.
Dudas:
- Dos bloques de septiembre llegaron con menos de lo que dice el reporte. Uno coincide
  exacto con un descuento de préstamo; puede ser casualidad. El otro no tiene explicación.
- El préstamo es una cuota mensual: Bold retiene el 10 % del depósito hasta completarla.
  Agosto y septiembre traen un valor idéntico que no es capital ni intereses, y va primero.
  El reporte no dice qué es. Jacobo puede verlo en el contrato del préstamo.
- Tres nombres de datáfono de 2025 sin punto asignado. Jacobo debe decir de quién son.

## 2026-11-02 · Primera prueba con reportes reales de Bold y Redeban
Hecho:
- Con permiso de Jacobo, se leyeron los reportes de septiembre de Bold y Redeban en su
  PC. El tablero real y `puntos.json` quedaron en `D:\Repositorios\Tino-datos\`, fuera
  del repositorio. No se abrieron los archivos de Siigo ni el PDF del banco.
- Contra `core.py` sobre los mismos archivos: mismos cobros, vendido idéntico y neto
  casi igual. Cada cobro cuadra con máximo 2 pesos de diferencia por redondeo.
- Los datos reales mostraron algo que los inventados no podían: el reporte de Bold trae
  `DEDUCCIÓN DEL PRÉSTAMO`, `ABONO A CAPITAL` e `INTERESES`. El préstamo ahora es un campo
  propio en el contrato, los dos lenguajes y el tablero. 67 casos y 0 diferencias.
- Bold también trae `FRANQUICIA`, y el tablero ya la lee.
- Se revisó que ningún nombre, documento, número de tarjeta ni código de autorización
  haya llegado al tablero real.
Falta:
- Comprobar los depósitos contra el extracto: decide si `bold_porcentajes_deposito`
  sobra (D-027). Necesita permiso para abrir el PDF del banco.
Dudas:
- `ABONO A CAPITAL` más `INTERESES` no suman toda la `DEDUCCIÓN DEL PRÉSTAMO`. ¿Qué es lo demás?
- El reporte de Redeban va por fecha de consignación, así que "septiembre" trae cobros
  del 31 de agosto y deja por fuera los últimos días. Comparar meses exige otro corte.
- Un punto no aparece en ningún reporte. ¿Pasa tarjetas por otro lado?
- Varios puntos de Bold tienen muy pocos cobros en el mes. Jacobo debe confirmar si es normal.
- `TIPO TARJETA` sí distingue débito y crédito, aunque el conciliador dice que no. Serviría
  para comparar contra las listas de débito y crédito del Excel por separado.
- Los reportes de Bold traen nombres y documentos de clientes. No se leen, y por eso esos
  archivos no entran al repositorio aunque sea público (D-020, H-49).

## 2026-11-02 · Tablero de ventas con tarjeta
Hecho:
- Lector de Bold y Redeban en `ingesta/tarjetas.py`, en pesos enteros. Lo que no entiende
  no se cuenta y avisa. 6 pruebas con archivos inventados. Encontraron un error real:
  el archivo quedaba abierto y Windows lo bloqueaba.
- `estadisticas_ventas` en el contrato y en los dos lenguajes (D-028). 66 casos, y 0
  diferencias en la comparación entre Python y TypeScript.
- Tablero en `panel/tablero/`. Referencia con cifras inventadas:
  `docs/pantallas/tablero_ventas.html`. Revisado en Edge a 1280 y 375 px, con filtro por
  punto, avisos, punto sin hora, globo de cada barra y "Copiar como números".
Falta:
- Probarlo con reportes reales. Falta el permiso de Jacobo para usar `septiembre/`, y un
  `puntos.json` con qué datáfono es de cada punto.
- Solo muestra tarjetas: sin efectivo ni transferencias no son las ventas totales.
Dudas:
- Con reportes reales puede salir algo que el lector no espera: los encabezados se
  copiaron de `core.py`, no de un archivo. Las comisiones del generador de prueba son
  inventadas.
- Figtree se carga de internet. Dentro del `.exe` hay que incluir la fuente.

## 2026-11-02 · Códigos de pago y descuento de Bold
Hecho:
- 0001: nueva tabla `codigo_recaudo` (D-026) y
  `empresa_config.bold_porcentajes_deposito` (D-027). Cierra H-52 y H-57. 93 pruebas en
  verde, con 16 tablas, 45 políticas y 17 triggers. Se quitaron las protecciones nuevas
  en una copia y las pruebas lo detectaron.
Falta:
- Crear `tino-pruebas`, leer 0001 con Claude y aplicarla.
- Cuando se carguen los maestros (tarea 003): los 11 códigos en `codigo_recaudo` y
  `{100,90}` en la configuración de Milagros.
Dudas:
- Con el 90 %, ese 10 % debería verse como cuota del préstamo, no como plata perdida.
  Hoy el núcleo solo dice si el depósito coincide; falta definir cómo se muestra.

## 2026-11-02 · Núcleo de cálculo en Python y TypeScript
Hecho:
- Registradas las decisiones D-022 a D-025: dos lenguajes, `.exe` primero, fase 1 a la
  mañana siguiente, permisos de finanzas y soporte. Cierra P-001, H-05, H-06, H-27 y
  H-53. Documentos ajustados: arquitectura, modelo, visión y comandos.
- Tarea 005 hecha: `motores/CONTRATO.md`, núcleo en `motores/nucleo/` (Python) y
  `motores/nucleo_ts/` (TypeScript, escrito por un agente solo desde el contrato), 12
  funciones y 64 casos con datos inventados que corren los dos.
- Resultados: 0 diferencias en 300.000 comparaciones entre lenguajes, incluidas
  entradas raras a propósito. 0 diferencias en 120.000 comparaciones del Python contra
  las funciones reales del conciliador. TypeScript pasa `tsc --strict`, corrido desde
  una carpeta temporal porque el repositorio no lleva dependencias.
- Se metieron 7 errores a propósito en una copia y la comparación detectó los 7.
- El agente encontró 12 huecos del contrato. Quedaron definidos y en los dos lenguajes.
  Uno era un error heredado del conciliador: en `cruzar`, con montos repetidos, una
  fila salía dos veces y otra desaparecía. Los montos daban bien, pero señalaba la fila
  equivocada. Se corrigió en el núcleo; `motores/conciliador/` sigue igual.
- `tests/rls/0001_pruebas.sql` sube a 80 pruebas: finanzas no ve la lista de usuarios.

Falta:
- El `.exe` no existe todavía. Solo está la lógica: faltan los lectores (Excel, Bold,
  Redeban, PDF del banco, Siigo), las reglas de nivel 1, la conexión a Supabase y las
  pantallas.
- Nada se ha probado con datos reales: el núcleo solo ha visto datos inventados.
- `tino-pruebas` lo crea Jacobo. Mientras tanto no se aplica 0001.

Dudas:
- Siguen abiertas H-52 (tabla de código de pago por punto) y H-57 (el 10 % de Bold). El
  porcentaje 90 no está fijo en el núcleo: llega como parámetro.
- Cada cambio de lógica ahora se hace dos veces. Si TypeScript no se usa pronto, va a
  costar mantenerlo al día.

## 2026-11-02 · Corrección de 0001 y lectura del conciliador
Hecho:
- 0001 corregida con el visto bueno de Jacobo (D-018): llaves foráneas con empresa,
  plan y estado solo por llave de servicio, `on delete restrict` en usuarios,
  `medio_pago.tipo`, alias con texto normalizado, precios sin vigencias cruzadas
  (D-019), configuración automática por empresa y sin TRUNCATE. Cierra H-01, H-02,
  H-03, H-04, H-07 (falta confirmar en Supabase), H-08, H-09, H-10, H-13 y los precios
  de H-12.
- `tests/rls/correr.sh` ya corre en Windows y solo acepta un Postgres local. **79
  pruebas en verde** (antes 20), con los cinco roles en las dos empresas. Se quitó cada
  corrección en una copia y la suite la detectó. La excepción fue un índice de
  `precio_producto` que resultó sobrar, y se eliminó.
- Conciliador copiado a `motores/conciliador/` sin datos (detalle en la tarea 001).
  No se corrió, porque necesita datos reales.
- `.gitignore` y `.env.example` creados. Nombre real de punto quitado de la demo.
- Repositorio público (D-020) y solo `tino-pruebas` por ahora (D-021).
- Commit local en la rama `arranque`. No se subió nada a GitHub.

Falta (lo que necesito de Jacobo):
1. Elegir el lenguaje (P-001). Comparación abajo, en H-59.
2. Decidir H-05 y H-06.
3. Leer 0001 con Claude y decidir H-52 antes de aplicarla.
4. Crear `tino-pruebas` y decir si la rama `arranque` se sube a GitHub.
5. Confirmar los supuestos ⚑ contra lo que hace de verdad el conciliador (H-51 a H-58).
   Las reglas de `docs/REGLAS/` no se tocaron y hoy no describen lo que hace.

Dudas (siguen la numeración de la entrada anterior):
- **H-51 · Ni el Excel ni el extracto traen hora.** El Excel trae listas de montos por
  día y punto (transferencias, débito, crédito), y el extracto dice fecha, sin hora.
  Bold sí trae hora. Las ventanas C1, C2 y T2 y el cruce automático por hora no se
  pueden aplicar así. El conciliador cruza monto por monto en el día, contando cuántas
  veces aparece cada uno, y busca en el día vecino solo lo que sobra. Responde H-29: hay
  pagos sueltos, pero sin hora. Con la regla actual, el 95 % sería imposible.
- **H-52 · Una sola cuenta para los 11 puntos.** El punto sale de los últimos 4 dígitos
  de la referencia del QR o la llave. Nequi, PSE y otros no traen código y se asignan a
  mano. `cuenta_recaudo.punto_id` no sirve para esto, y las reglas de "mismo punto por
  cuenta" tampoco. Falta una tabla de código de pago por punto, con vigencia, porque
  ese código puede cambiar. Decidir antes de aplicar 0001.
- **H-53 · Hoy el flujo es a la mañana siguiente, no en minutos.** Se revisa el día
  anterior con el Excel, el extracto, Siigo, Bold y Redeban. No hay comprobantes ni
  correos, así que T1 de 30 minutos no aplica. Responde H-27: la fase 1 puede funcionar
  así, sin app y sin cierre, y la verificación en minutos llegaría con el lector de
  correos. Falta que Jacobo lo confirme.
- H-54 · El descuadre real sale del propio Excel: total menos valor teórico, del día y
  no por medio. Estados: cuadra (hasta 100 pesos), explicado (una causa explica el 80 %)
  o sin explicar. `docs/REGLAS/descuadres.md` usa 1.000 pesos y otras causas. El
  conciliador tiene compensación entre días, billete y combinación de precios, que no
  están en las reglas. Responde H-28 para Milagros: base y efectivo contado salen del Excel.
- H-55 · Tolerancias reales: 50 pesos con el banco y 100 para cuadrar, contra los 1.000
  de C3 y D1.
- H-56 · Bold deposita un solo valor por bloque, al siguiente día hábil, y el fin de
  semana junta varios días. Redeban va por punto, franquicia y fecha de canje. Los
  festivos se marcan a mano. Los grupos son por fecha, no pagos consecutivos como dice C4.
- H-57 · ¿Qué es el 10 %? `core.py` deduce el 10 % del depósito de Bold y `verify.py`
  acepta el total o el 90 %. Si es una tarifa, choca con "no se calcula con tarifas".
- H-58 · Faltan en documentos y modelo: ADDI, domicilios, sencillo, efectivo apartado,
  regalos, dañados, devoluciones y descuentos Idunn. Excel y Siigo tienen papeles
  distintos: el Excel es la verdad de los ingresos y Siigo solo se compara en unidades.
- H-59 · Lenguaje (P-001). Python: conserva 7.500 líneas probadas y buenas librerías de
  Excel y PDF, pero son dos lenguajes y necesita dónde correr. Todo en TypeScript: un
  solo lenguaje, pero hay que reescribir y volver a probar cada cruce. Recomendado:
  Python para ingesta y motores, y TypeScript para el panel. El programa actual es una
  app de escritorio y usa `float`: eso se corrige en cualquiera de los dos caminos.
- H-60 · Qué sirve de cada parte: Bold, Redeban y banco sirven para cualquier cliente,
  cambiando solo la configuración. El lector del Excel y las reglas de plantilla (R01,
  R10, R11) son de Milagros. Las reglas de descuadre (R03, R04, R05, R30, R33) son
  generales.
- H-61 · El alias debería poder ser por punto: el conciliador une nombres "en el mismo
  punto", y 0001 los deja únicos por empresa (H-11).

## 2026-11-02 · Revisión de documentos y preparación de tareas 001 a 003
Hecho:
- Se descomprimió `tino-repositorio.zip` en la raíz del repositorio, que es la raíz
  `tino/` de `docs/ARQUITECTURA.md`. El zip sigue ahí. Nada se pisó.
- Se leyeron `CLAUDE.md`, todo `docs/` y `tareas/`, la migración 0001 y las pruebas.
- Se ajustó la referencia a los plugins de diseño en `CLAUDE.md` y en
  `docs/DESIGN.md`, sección 13.
- Se crearon `ingesta/`, `motores/`, `panel/` y `app/` con un README corto en cada
  una.
- Se escribió el plan de las tareas 001, 002 y 003 en sus Notas. Son propuestas: no
  se ejecutó ningún paso que dependa de aprobación.
- Se corrió `tests/rls/correr.sh`. Resultado: **0001 migra sin errores y pasan las
  20 pruebas**, exit 0, en PostgreSQL 16.3. Quedan 15 tablas con RLS, 42 políticas
  (ninguna de DELETE) y 14 triggers.
  - Cómo se corrió: el servicio `postgresql-x64-16` está detenido y sin permisos de
    admin no se puede iniciar. Se usó un Postgres temporal aparte, en el puerto
    55432, ya apagado. El servicio instalado no se tocó.
  - El script no corre tal cual en Windows (H-13). Se corrió sin editarlo, con un
    envoltorio temporal que pone la URL al final.
- Se comprobaron los huecos de 0001 con una sonda aparte, con datos inventados. La
  sonda no quedó en el repositorio.
- No se tocó Supabase, ni datos reales, ni `db/migrations/`, ni `docs/REGLAS/`. No
  se hizo ningún commit.

Falta (lo que necesito de Jacobo, en este orden):
1. Decidir si 0001 se corrige antes de aplicarla (recomendado) o después, y aprobar
   los cambios de la tarea 002. Recomiendo no aplicarla todavía por H-01, H-02 y H-03.
2. Entregar el código del conciliador y un día de octubre con su resultado anterior.
   Sin eso no avanzan la tarea 001, P-001 ni la tarea 004.
3. Confirmar que el repositorio de GitHub es privado (`gh` no tiene sesión y no se
   pudo comprobar) y resolver H-43 antes del primer push.
4. Crear `tino-pruebas` y `tino-produccion` en Supabase.
5. Decidir las contradicciones de reglas H-14 a H-18 dentro de la tarea 004. El motor
   no se puede programar bien sin esas respuestas.
6. Decidir H-27 y H-29 antes de escribir 0003: cambian el diseño de `pago` y `jornada`.
7. Dar acceso a los Sheets maestros y a `mapeo_siigo`, y la lista oficial de tipos de
   venta (tarea 003).
8. Decir si se hace commit de lo de hoy. Antes de hacerlo hay que crear `.gitignore`
   (paso 1 de la tarea 001): hoy no existe y `git add .` subiría el zip.

Dudas: abajo, numeradas. Las citan los planes de las tareas.

### Seguridad de 0001 (comprobado en local, salvo H-04 y H-06, de lectura)
- **H-01 · Se pueden cruzar empresas por llave foránea.** El dueño de A creó un alias
  apuntando a una asesora de B y un datáfono apuntando a un punto de B, y le puso a un
  usuario de A un punto de B. RLS revisa el `empresa_id` de la fila, no a qué apunta.
  Además, un id inexistente da error y uno de B no, así que se puede averiguar si un
  id existe en otra empresa. Choca con "ninguna empresa puede ver ni tocar datos de
  otra". Las 20 pruebas no lo cubren.
- **H-02 · El dueño puede cambiar su `plan` y su `estado`.** Con la empresa
  suspendida pasó a `activa` y `completo` con un UPDATE. Y `suspendida` no hace nada:
  esa empresa sigue viendo sus datos. Falta definir qué significa.
- **H-03 · Borrar un usuario en Auth borra su fila en `usuario`** (`on delete
  cascade`). Choca con D-005 y con "nada se borra".
- H-04 · Las pruebas no cubren `finanzas` ni `soporte`, y en B solo hay dueño. `CLAUDE.md`
  y `docs/MODELO_DATOS.md` piden cada rol en dos empresas. Tampoco prueban `anon`, ni
  borrar con cada rol. En la sonda, `anon` no vio ni escribió nada, y un dueño no pudo
  alterar `auditoria`. Eso está bien, pero falta dejarlo como prueba.
- H-05 · Finanzas solo se ve a sí misma en `usuario`; la matriz de roles dice que ve
  "Todo" de su empresa. ¿Se corrige la matriz o la política?
- H-06 · Soporte es Jacobo, pero cada usuario pertenece a una sola empresa. Hoy
  soporte necesitaría una cuenta por cliente. P-002 lo aplaza para contadores, pero
  soporte lo necesita desde el segundo cliente.
- H-07 · A verificar en Supabase: creo que allá `authenticated` recibe todos los
  permisos en tablas nuevas, TRUNCATE incluido, y RLS no aplica a TRUNCATE. El simulador
  local no lo da, así que las pruebas no lo ven. No lo pude comprobar sin Supabase.

### Modelo de 0001
- H-08 · `medio_pago` no dice de qué tipo es. Las reglas hablan de efectivo, tarjeta y
  transferencia, y eligen C1 o C2 por medio, pero el glosario tiene Bold y Redeban como
  medios separados. Sin `tipo`, el motor tendría que conocer los códigos de cada empresa.
- H-09 · `precio_producto` y `terminal_datafono` no tienen índice completo por
  `empresa_id`. `docs/ARQUITECTURA.md` dice que toda tabla lo tiene.
- H-10 · `empresa_config`: nada crea su fila al crear una empresa; su auditoría queda
  con `registro_id` vacío porque no tiene columna `id`; `actualizado_en` no cambia con
  un UPDATE.
- H-11 · `asesora_alias.texto_original` se documenta en minúsculas y sin tildes, pero
  el nombre dice lo contrario y la base acepta `CARO M` y `caro m` a la vez. Además, un
  alias es único por empresa: dos Leidy de puntos distintos no caben. Igual en
  `producto_alias`.
- H-12 · La base acepta dos precios vigentes el mismo día. El principio 7 dice
  `vigente_desde` y `vigente_hasta`, pero `terminal_datafono` usa `activo_desde` y
  `activo_hasta`, y solo evita duplicados cuando `activo_hasta` está vacío.
- H-13 · `tests/rls/correr.sh` falla en Windows: `psql.exe` ignora las opciones después
  de la URL y sale con "database cuadre_test does not exist". Se arregla poniendo la
  URL al final. Tampoco limpia el prefijo `psql:D:/...`, y nada impide pasarle una URL de
  Supabase: solo lo dice un comentario, y el script borra y crea una base.

### Contradicciones en las reglas (no se tocó `docs/REGLAS/`)
- **H-14 · `sin_causa_clara` no puede salir en efectivo.** `faltante_efectivo` aplica
  cuando ninguna otra causa aplica y vale 0,60, igual a D2, así que siempre llega. Pero
  el caso de ejemplo (P09, −40.000) espera `sin_causa_clara`, igual que la demo. Con la
  tabla actual el motor falla ese caso y además dice una causa que no es causa.
- **H-15 · La causa `comision` no puede ocurrir.** Tarjeta compara pagos contra el
  bruto, y en bruto no hay comisión. La demo del punto 1 compara contra el neto, que la
  regla prohíbe. ¿Se compara también el neto contra el extracto? ¿Dónde?
- **H-16 · "Nada pasa a `confirmada` sin el extracto" choca con "Confirmar a mano".**
  La demo muestra "Confirmada a mano", estado que no existe en las reglas. ¿Es
  otro estado? Importa para "cero transferencias falsas aprobadas".
- **H-17 · Comprobante repetido.** `docs/MODELO_DATOS.md` pide hash único en la tabla;
  las reglas piden guardar el repetido como sospechoso. Con unicidad en la base, el
  segundo ni se guarda. Además, una foto nueva del mismo comprobante da otro hash, y el
  control no lo detecta. Falta el hash sobre datos: banco, referencia, valor y fecha.
- **H-18 · Dos avisos posibles.** Las reglas dicen que queda `pendiente`, pero
  `pendiente` solo dura hasta T1. Pasado T1 sin aviso asignado, ¿queda `sospechosa`?
- H-19 · `digitacion` está mal escrita. "9 veces un dígito" da de 9 a 81 pesos, por
  debajo de D1; debería incluir las potencias de 10. Y un cero de más da 9 veces el pago,
  no un múltiplo de 10. Corregida, sigue el riesgo: 1 de cada 9 valores redondos cumple
  por azar (45.000, 27.000) y a 0,65 pasa D2, o sea que inventaría causas.
- H-20 · El motivo de ejemplo "5 minutos de diferencia" no puede ser propuesta: con C1 y
  C2 ese cruce se confirma solo. La demo lo pone como propuesta (Redeban, 95.000).
- H-21 · "Referencia igual" tiene confianza 0,95, pero no dice cuándo es propuesta y
  cuándo automático, ni qué pasa con referencia igual y valor distinto. "Pago partido" es
  propuesta y no tiene confianza en la tabla. La demo usa 75 % y 78 %, y 82 % sin regla.
- H-22 · El 95 % no tiene denominador claro: ¿con efectivo? ¿por día o en total? El
  ejemplo de conciliación (41 de 45) da 91 % y no pasaría su propio criterio.
- H-23 · `CLAUDE.md` dice que todo lo ⚑ se lee de `empresa_config`, pero C4, D3 y D4 son
  "regla fija", y C5, T3, T4 y T5 viven en otro lado. Y hay valores sin ⚑ ni configuración:
  los 5 minutos de `duplicado`, las confianzas por causa y los 5 minutos del lector.
- H-24 · Transiciones sin definir: un aviso que llega después de T2 no coincide con
  nada y la transferencia sigue sospechosa aunque sea buena; una `rechazada` que aparece
  en el extracto no tiene salida.
- H-25 · "Reportado" cambia de sentido. En efectivo es lo contado; en tarjeta es lo que
  dice la liquidación, y lo que reportó el punto se llama "esperado". La demo usa "reportado"
  al revés. También: D1 es "mínima" pero la regla dice "supera" (¿y justo 1.000?), y
  `docs/DESIGN.md` usa Revisar para "diferencia pequeña", pero bajo D1 no se marca nada.
  ¿Ese punto sale Cuadrado o Revisar?
- H-26 · D4 calcula descuadres al cerrar y con el extracto, pero rechazar una
  transferencia crea uno en cualquier momento. ¿Y si el día ya está cerrado? El sistema
  recalcula sobre días que nadie puede editar sin permiso.

### Huecos del flujo (afectan 0002 en adelante)
- **H-27 · Sin app no hay comprobante ni cierre.** La app es de fase posterior (D-014),
  pero el recorrido empieza cuando la asesora sube el comprobante, y T1 corre desde ahí.
  Los descuadres se calculan al cerrar, y el panel no tiene cierre del día en
  `docs/pantallas/README.md`. Tampoco se dice quién saca valor y hora de la foto. ¿Cómo
  funciona la fase 1? ¿Sale del Excel diario?
- **H-28 · La base de caja y el efectivo contado no tienen dónde vivir.** Son la
  fórmula del efectivo (D3), pero no aparecen en `jornada` ni en `movimiento_caja`, y la
  pantalla de cierre de la demo no pide contar.
- **H-29 · Pagos agregados.** `pago` puede ser el total del día por medio, sin hora.
  Entonces no aplican C1 ni C2, ni `duplicado`, y todo termina como propuesta. Si Milagros
  reporta así, el 95 % es imposible. Depende de qué trae de verdad el Excel diario.
- H-30 · Las liquidaciones llegan después del cierre: al cerrar, toda la tarjeta saldría
  como descuadre. D4 solo recalcula con el extracto, no con la liquidación. Y "extracto del
  día siguiente" falla en domingos y festivos; la demo es un sábado.
- H-31 · Las consignaciones del punto salen en el extracto y podrían cruzarse con una
  transferencia del mismo valor. Falta decir cómo se clasifican.
- H-32 · Daviplata y Nequi son de fase posterior, pero si hoy se cobran así, cada pago
  quedaría `sospechosa` a los 30 minutos. ¿Qué se hace mientras tanto?
- H-33 · No se habla de zona horaria. Supabase trabaja en UTC y Colombia va 5 horas
  atrás: sin cuidado, las ventas de la noche caen en el día siguiente. Tampoco se resuelve
  un pago a las 23:55 con movimiento a las 00:03, por "misma fecha".
- H-34 · "Toda consulta pasa por RLS" no se cumple en dos casos. La llave de servicio de
  importadores y motores se la salta, y una vista normal corre con permisos de su dueño, salvo
  `security_invoker = true` en 0006. Si las `v_*` son materializadas, no tienen RLS.
- H-35 · "Deshacer" de la demo dice "sus datos se quitaron del sistema", contra D-005.
  Además, si el hash es único, un archivo deshecho no se puede volver a subir. Y ese hash
  debe ser único por empresa, no global.
- H-36 · `perfil_fuente` solo guarda columnas y no tiene vigencia, pero hace falta guardar
  hoja, fila de encabezado, codificación y filas a saltar. Para correos: remitente y asunto.
  `docs/VISION.md` dice que los formatos cambian de un día a otro.
- H-37 · Sin definir: diferencia entre `cerrada`, `conciliada` y `bloqueada`; umbral y
  canal de las alertas; estado inicial `abierto` del descuadre; `app.punto_actual()`,
  necesaria para "su punto", cuando una asesora rota de punto; y en la matriz de roles,
  quién cambia `empresa_config` y quién confirma o rechaza transferencias. La matriz
  deja a soporte confirmar conciliaciones de clientes. ¿Es lo que se quiere?

### Tareas
- H-38 · La tarea 003 corre antes de 0002: los maestros no pueden guardar `archivo_id`.
- H-39 · Un script de carga de Milagros choca con "nada específico de un cliente en el
  código". Los caminos están en el plan de la 003.
- H-40 · Los casos de control son días reales, y las reglas de datos prohíben datos
  reales en commits. Falta definir qué es "anonimizado": ¿se cambian también valores,
  fechas y puntos? Si los valores son reales, siguen siendo datos de Milagros.
- H-41 · La revisión de la tarea 002 usa el editor SQL de Supabase, que entra como
  `postgres` y se salta RLS. Ahí parecería que falla la separación. Hay que elegir el
  rol o probar con un inicio de sesión real.
- H-42 · La tarea 001 pide no cambiar el conciliador, pero si trae algo de Milagros
  adentro rompe las reglas de datos. Los caminos están en el plan de la 001.

### Documentos
- H-43 · Resuelto el 2 nov: `docs/pantallas/demo.html` traía el nombre de un punto real
  de Milagros, confirmado en el código del conciliador. Se cambió por "Punto 1". Jacobo
  confirmó que los demás datos de la demo no son reales.
- H-44 · Faltan cosas que los documentos citan: el plan maestro (`docs/VISION.md`, y los
  "pasos del plan" de tareas y modelo), los cinco archivos de `docs/FUENTES/`, y P-004 y
  P-005. D-017 reemplaza P-005, que no aparece en ningún lado, y P-004 tampoco.
- H-45 · `docs/MODELO_DATOS.md` dice 38 tablas en 9 módulos. Las 38 están bien; los
  módulos son 7. El diagrama C se titula "fases posteriores" e incluye `meta` (0003) y
  `auditoria` y `usuario` (0001).
- H-46 · La demo se aparta de `docs/DESIGN.md`, que gana: varios botones principales por
  pantalla, un tipo de botón `plain` y un tamaño de 40 px que no existen, título de 24 y
  cifra de 28 en vez de 28 y 30, y margen de 16 en vez de 24. Dice "entre 14:00 y 16:30"
  donde T2 daría 14:02 a 15:02.
- H-47 · Los estados de transferencia no coinciden. Reglas: `pendiente`, `vista_en_correo`,
  `confirmada`. Demo: Esperando banco, Verificada (con solo el aviso). Falta una tabla que
  los relacione. El glosario no incluye "referencia ya usada" como sospechosa.
- H-48 · Menores: `excel_dia` contra `excel_diario.md`; T3 dice `perfil_fuente` tipo
  `correo` y la columna es `fuente`; `DESIGN.md` habla de "borrar" en el botón de peligro;
  el botón deshabilitado tiene contraste 2,87 contra los 4,5 pedidos (los demás pares
  revisados cumplen); `tipo_venta` "mayor" contra `punto_venta` "mayorista"; agregar un
  proveedor de datáfono exige migración, por el `check` de `bold` y `redeban`.
- H-49 · Datos personales: `CLAUDE.md` dice "con permiso", pero no dónde consta. Hay
  nombres de asesoras y de quienes transfieren, en un servicio que quizá esté fuera de
  Colombia. Vale la pena confirmar por escrito el permiso de Milagros (Ley 1581). No es
  una opinión legal, solo una duda para revisar.
- H-50 · Resuelto el 2 nov: Apple Design quedó instalado a nivel de usuario, con el
  binario que trae la extensión de VS Code, porque `/plugin` no funciona en el chat de
  esa extensión. UI UX Pro Max ya estaba como skill en `~/.claude/skills/`. Sigue
  pendiente aclarar en `docs/DESIGN.md`, sección 13, que los comandos van en el CLI.

## 2026-11-02 · Reglas de negocio
Hecho:
- Reglas de conciliación, descuadres y transferencias redactadas completas, con
  los supuestos marcados ⚑.
- Nueva tabla `empresa_config` en 0001 para esos valores (D-017). 20 pruebas pasan.
Falta:
- Jacobo confirma los supuestos ⚑ y arma los casos de control (tarea 004).
Dudas:
- Formato real de las liquidaciones de Bold y Redeban y de los correos de aviso.

## 2026-11-02 · Nombre y logo
Hecho:
- El producto se llama Tino (D-015). Repositorio renombrado.
- Logo "Visto bueno" elegido (D-016). SVG y PNG en `docs/marca/`; reglas de uso en
  `DESIGN.md`, sección 0.
Falta:
- Confirmar dominio y marca libre en la SIC.
Dudas:
- Ninguna.

## 2026-11-02 · Arranque del repositorio
Hecho:
- Visión, arquitectura, modelo de datos, glosario, decisiones y diseño escritos.
- Primera migración propuesta: empresas, usuarios, permisos, auditoría y
  maestros.
- Tareas de la fase 1 escritas.
Falta:
- Revisar y aprobar la migración 0001 antes de aplicarla.
- Traer el conciliador actual al repositorio.
- Completar `docs/REGLAS/` con las reglas reales.
Dudas:
- Lenguaje de importadores y motores (P-001).
