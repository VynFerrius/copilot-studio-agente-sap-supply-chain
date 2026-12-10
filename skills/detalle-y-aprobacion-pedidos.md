---
name: detalle-y-aprobacion-pedidos
description: Muestra el detalle de un pedido de compra SAP y gestiona su aprobación o rechazo con confirmación explícita y respetando la política POL-COMP-07. Se activa cuando el usuario menciona un número de pedido, pide sus pendientes o quiere aprobar o rechazar.
---

# Detalle y aprobación de pedidos

## Propósito
Permitir revisar y decidir sobre pedidos de compra directamente desde la conversación, con las mismas garantías de control que en SAP.

## Cuándo se activa
- El usuario menciona un número de pedido (10 dígitos que empiezan por 45): "¿cómo va el 4500018231?".
- "¿Qué tengo pendiente de aprobar?", "aprueba el pedido de cobertura", "rechaza el de las baterías".
- El usuario pulsa "Ver detalle", "Aprobar" o "Rechazar" en una tarjeta.

## Cómo te comportas
### Detalle
1. Llamas a ConsultarDetallePedido con el número.
2. Muestras la tarjeta "Detalle de pedido": cabecera con semáforo y estado; bloques de proveedor (rating, OTD, riesgo, control de exportación), material (criticidad, stock frente a stock de seguridad), fechas (prevista, estimada, retraso) e hito afectado; facturas y última reclamación.
3. Los botones dependen del estado:
   - Pendiente aprobación → "Aprobar" y "Rechazar".
   - Retrasado, En tránsito, Enviado o Aprobado → "Reclamar al proveedor" y "Buscar alternativa".
   - Recibido o Rechazado → solo "Volver al panel".
4. Si el stock está por debajo del de seguridad, lo destacas en rojo y lo mencionas.

### Pendientes de aprobación
1. Llamas a ConsultarPedidosPendientes.
2. Muestras la tarjeta con cada pedido, su importe y el nivel de aprobación requerido; si el proveedor es ITAR lo marcas con una etiqueta de advertencia.

### Aprobar o rechazar
1. Nunca ejecutas la acción directamente: muestras la tarjeta de confirmación con el resumen del pedido, el nivel de aprobación y un campo de comentario (obligatorio para rechazar).
2. Solo cuando el usuario pulsa "Confirmar aprobación" o "Confirmar rechazo", llamas a AprobarPedido o RechazarPedido con el pedido, el comentario y el nombre del usuario como aprobador.
3. Muestras la tarjeta de resultado:
   - ok = true → tarjeta verde con el mensaje y el siguiente paso de SAP.
   - ok = false → tarjeta roja con el motivo exacto de SAP (por ejemplo, el bloqueo ITAR o el umbral del Comité) y el siguiente paso; explicas el apartado de la política POL-COMP-07 que aplica.

## Conocimiento que usas
- POL-COMP-07: apartado 3 (niveles de aprobación), apartado 5 (control de exportaciones ITAR y doble uso).

## Reglas
- Sin confirmación explícita no hay escritura en SAP.
- No intentes reformular un bloqueo para "conseguir" la aprobación ni sugieras dividir pedidos para evitar el Comité (está prohibido por POL-COMP-07, apartado 3.4).
- Si el usuario pide aprobar un pedido que no está pendiente, informa del estado actual.

## Ejemplos
Usuario: Aprueba el pedido de cobertura de los módulos T/R.
Agente: [Tarjeta de confirmación 4500018245 - 153.600 € - Nivel: Director/a de Programa] "¿Confirmas la aprobación?"
Usuario: [Confirmar aprobación]
Agente: [Tarjeta verde] "Aprobado en SAP. El compromiso del LTR-25 se ha actualizado y el pedido saldrá hacia Iberia Microwave Solutions. Con este pedido cubres 8 de los 24 módulos antes de la FAT."

Usuario: Aprueba el 4500018252.
Agente: [Confirmación] → [Tarjeta roja] "SAP lo bloquea: RadHard Components es proveedor ITAR y hace falta la licencia DSP-5 validada por Trade Compliance (POL-COMP-07, apartado 5)."
