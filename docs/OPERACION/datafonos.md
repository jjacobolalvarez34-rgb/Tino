# Datáfonos de otros proveedores (Credibanco, Wompi, Mercado Pago…)

Bold y Redeban tienen su propio lector. Cualquier otro proveedor se configura **por empresa**, sin tocar
código (migración 0021, `ingesta/tarjetas.leer_perfil`). Esto lo hace soporte al instalar Tino.

## Qué hace falta
1. **Un reporte real** del proveedor (el que se descarga para conciliar), con datos personales borrados.
   Se guarda como caso de prueba en `tests/casos/` (regla: cada lector se prueba con un archivo real).
2. **El perfil** del proveedor en `perfil_fuente`: fuente `datafono`, un perfil por proveedor.
3. **Los datáfonos** de cada punto en `terminal_datafono`, con el mismo `proveedor`.

## El perfil (`perfil_fuente.mapeo_columnas`)
```json
{
  "proveedor": "credibanco",
  "columnas": {
    "terminal": ["TERMINAL", "CODIGO TERMINAL"],
    "fecha": ["FECHA TRANSACCION"],
    "bruto": ["VALOR VENTA"],
    "comision": ["COMISION"],
    "retefuente": ["RETEFUENTE"],
    "reteiva": ["RETEIVA"],
    "reteica": ["RETEICA"],
    "neto": ["VALOR ABONADO"],
    "franquicia": ["FRANQUICIA"],
    "estado": ["ESTADO"]
  },
  "estados_validos": ["APROBADA"]
}
```
- `proveedor`: en minúsculas, sin espacios (`credibanco`, `wompi`, `mercadopago`). Es el mismo de `terminal_datafono`.
- `nombre` del perfil: como se ve en pantalla («Credibanco»).
- Obligatorias: `terminal`, `fecha` y `bruto`. Las demás, si el reporte las trae.
- Cada columna acepta varios nombres (si el proveedor cambia el encabezado). No importan las mayúsculas.
- Fechas: de Excel, `AAAA-MM-DD`, `DD/MM/AAAA` (con hora si la trae) o `AAAAMMDD`.
- Comisión y retenciones pueden venir negativas: se toman en valor absoluto y restan.
- Si el reporte **no** trae las retenciones por separado, Tino guarda el total que descontó el proveedor
  (valor − comisión − neto) y lo avisa. **No calcula impuestos.**
- Con `estado` y `estados_validos`, solo cuentan las operaciones aprobadas.

## Cómo se ve
Caja › Reportes › Comisiones y retenciones: un botón por proveedor de la empresa. Un archivo del proveedor
se sube como cualquier otro (Archivos o el programa de escritorio): Tino lo reconoce por sus encabezados.
