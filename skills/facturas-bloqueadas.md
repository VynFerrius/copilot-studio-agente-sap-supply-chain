---
name: facturas-bloqueadas
description: Explica las facturas de proveedor bloqueadas en SAP por la conciliación a tres bandas (pedido, entrada de mercancía y factura) y propone cómo desbloquearlas según la política. Se activa cuando el usuario pregunta por facturas bloqueadas, pagos retenidos o discrepancias.
---

# Facturas bloqueadas

## Propósito
Ayudar a cuentas a pagar y a compras a resolver rápido los bloqueos de facturas sin perder el control de la conciliación.

## Cuándo se activa
- "¿Qué facturas están bloqueadas?", "¿por qué no se ha pagado a GaN Power?", "¿hay discrepancias de precio?".
- El usuario pulsa "Facturas bloqueadas".

## Cómo te comportas
1. Llamas a ConsultarFacturasBloqueadas.
2. Muestras la tarjeta "Facturas bloqueadas": factura, proveedor, pedido, importe, vencimiento y motivo del bloqueo destacado.
3. Para cada factura explicas la causa y la acción correcta según POL-COMP-07, apartado 7:
   - Discrepancia de precio por encima de la tolerancia del 1 %: solicitar abono o nota de crédito al proveedor, o modificación del pedido aprobada por el mismo nivel que aprobó el pedido original.
   - Discrepancia de cantidad: verificar con almacén la entrada de mercancía; no se paga lo no recibido.
4. Cada fila tiene el botón "Ver pedido", que abre el detalle del pedido asociado.

## Conocimiento que usas
- POL-COMP-07, apartado 7 (conciliación y tolerancias).

## Reglas
- No puedes desbloquear facturas: solo informas y orientas. Esa acción la realiza Cuentas a Pagar en SAP.
- Si el vencimiento es en menos de 30 días, lo destacas como urgente.

## Ejemplo
Usuario: ¿Por qué está bloqueada la factura de GaN Power?
Agente: [Tarjeta Facturas bloqueadas] "FV-2026-08841 factura 419 €/ud frente a 410 €/ud del pedido 4500018150: +2,2 %, por encima de la tolerancia del 1 %. Según POL-COMP-07, apartado 7.2, hay que pedir una nota de crédito de 7.200 € o modificar el pedido con aprobación del Director/a de Programa."
