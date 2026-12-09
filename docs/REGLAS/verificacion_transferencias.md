# Reglas de verificación de transferencias

Borrador del 2 nov 2026, reescrito con lo que mostraron los datos reales de Milagros.
Reemplaza el borrador anterior, que suponía comprobantes con hora y una cuenta por punto.
Jacobo lo revisa: lo que lleva ⚑ todavía es un supuesto.

## Supuestos a confirmar

| ⚑ | Supuesto | Valor inicial | Dónde se configura |
| --- | --- | --- | --- |
| T1 | Días vecinos donde se busca una transferencia antes de decir que no llegó | 1 antes y 1 después | `empresa_config` (nuevo) |
| T2 | Los pagos sin código (Nequi, PSE, interbancarios) se asignan a mano | Sí | Regla fija |
| T3 | Un punto que anotó transferencias y no tiene ninguna en el banco, el mismo día que llegan pagos sin código, puede tener el QR cambiado | Sí | Regla fija |
| T4 | Verificación en minutos con los correos del banco | Construida (en vivo, D-071) | — |
| T5 | Un aviso puede llegar hasta estos minutos **antes** de que la asesora anote la transferencia | 30 | `empresa_config.transf_vivo_minutos_antes` |
| T6 | …y hasta estos minutos **después** (el banco se demora) | 180 | `empresa_config.transf_vivo_minutos_despues` |
| T7 | Minutos sin aviso para mostrar «✘ No ha llegado el aviso» | 15 | `empresa_config.transf_vivo_minutos_espera` |

## Cómo funciona hoy (fase 1, D-024)

Se revisa **a la mañana siguiente**, con dos fuentes:

1. **Lo anotado:** la lista de transferencias de cada punto en el Excel del día. Trae
   montos, sin hora ni referencia.
2. **Lo que llegó:** el extracto de Bancolombia. Hay **una sola cuenta para todos los
   puntos**. Cada pago con QR o llave trae una referencia, y sus **últimos 4 dígitos dicen
   de qué punto es** (`codigo_recaudo`, D-026).

## El cruce

- Por punto y por día, **monto por monto**, contando repeticiones. Es el mismo cruce de
  las tarjetas, sin horas.
- Lo que no cruza se busca en el día anterior y el siguiente (T1), solo entre lo que le
  sobra a esos días: los pagos de la noche suelen caer en otra fecha.
- Un monto anotado y uno recibido que parecen el mismo mal escrito se proponen como mal
  digitado.

## Resultados por transferencia

| Resultado | Qué significa | Qué hace Tino |
| --- | --- | --- |
| Llegó | Está en el extracto del mismo día | Confirmada |
| Llegó otro día | Está el día anterior o el siguiente | Propuesta |
| Mal digitada | Parece la misma con un número distinto | Propuesta |
| **No llegó** | No está en ninguno de los tres días | **Sospechosa**: pasa a descuadres |
| Llegó sin anotar | Está en el banco y no en el Excel | Señal para revisar |

## Pagos sin código

- Nequi, PSE e interbancarios llegan **sin referencia de punto**. Tino no adivina de qué
  punto son: quedan como "sin origen" hasta que alguien los asigne (T2).
- Si ese día un punto tiene transferencias que no llegaron por el mismo monto que un pago
  sin código, Tino lo sugiere como posible pareja, sin confirmarlo.
- Si un punto anotó transferencias y no recibió ninguna con su código, el mismo día que
  llegan pagos sin código, puede que le hayan cambiado el QR (T3).

## Reglas
- Una misma línea del banco no verifica dos transferencias.
- Nada pasa a confirmada sin el extracto.
- Confirmar a mano exige una nota y queda en auditoría.
- Una transferencia sospechosa que aparece después en el extracto pasa a confirmada, con
  la nota "Confirmada por extracto después de sospecha".

## En vivo: verificación en minutos (D-071, 0025)
Es una **señal para el punto**, no la conciliación: nada pasa a confirmada sin el extracto.

- **Lo anotado:** en Caja › Verificar, la asesora escribe el valor (y si quiere, el cliente) cuando el cliente
  dice que transfirió.
- **Lo que avisó el banco:** cada alerta del correo del banco, reenviada por un Apps Script del Gmail
  (`web/public/avisos-gmail.gs`). Se guarda el texto completo y lo que Tino leyó: valor, quién pagó, cuenta.
  Si no se entiende, queda «no aplica» con su texto. Compras y retiros no cuentan.
- **Emparejar solo:** mismo valor, el aviso dentro de la ventana (T5, T6) y **una sola** transferencia
  esperando que le sirva. El orden no importa: si el aviso llegó antes, al anotar queda «llegó» de una vez.
- **Con duda:** si dos transferencias que esperan tienen el mismo valor, el aviso queda «por revisar» y lo
  empareja a mano quien confirma conciliaciones, con nota. Un aviso cubre una sola transferencia.
- **Lo que ve el punto:** ✔ Llegó (hora y quién pagó), ⏳ Esperando, ✘ No ha llegado el aviso (T7). Si el
  aviso llega tarde, cambia sola a ✔. La asesora puede anular lo que anotó mal, con nota.
- **Avisos sin pareja:** nadie anotó ese pago; los ve quien confirma conciliaciones y los empareja o los
  descarta («no es de un cliente») con nota.

## Fase posterior
Avisos al celular con la pantalla cerrada (notificaciones o WhatsApp/Telegram). Daviplata y Nequi directos
(SMS reenviados): falta ver mensajes reales para leer su formato.
El acceso al buzón lo autoriza por escrito la dueña de la cuenta (el Apps Script corre en su Gmail y solo
lee los correos del banco). Faltan correos reales de su banco para confirmar el formato y los tiempos.

## Casos de control
Jacobo elige transferencias reales: varias normales, una que llegó al día siguiente, una
que no llegó y, si existe, un pago sin código que era de un punto. Van en
`tests/casos/transferencias/` con el resultado esperado.

Criterio: cero transferencias que no llegaron marcadas como confirmadas.
