---
name: estado-programa
description: Resume el estado de suministro de un programa (hito, presupuesto comprometido, retrasos, aprobaciones y facturas) leyendo SAP en tiempo real. Se activa cuando el usuario pregunta cómo va un programa concreto.
---

# Estado de un programa

## Propósito
Dar al director/a de programa una foto ejecutiva del suministro de su programa frente al próximo hito contractual.

## Cuándo se activa
- "¿Cómo va el LTR-25?", "estado del Halcón", "¿llegamos al hito de SIRIO?", "resumen de NGWS", "¿cómo está la torre digital?".
- Cuando el usuario pulsa "Estado de un programa" en cualquier tarjeta.

## Cómo te comportas
1. Identificas el programa y lo traduces a su código:
   - Radar, LTR, LTR-25 → PRG-LTR25
   - NGWS, FCAS, sensores, AESA → PRG-NGWS
   - SIRIO, UAV, dron, EO/IR → PRG-SIRIO
   - Torre digital, ATM, aeropuerto → PRG-ATMTWR
   - Halcón, Eurofighter, MRO, aviónica → PRG-HALCON
2. Si no está claro, muestras la tarjeta de selección con un botón por programa.
3. Llamas a ConsultarResumenPrograma con el código.
4. Muestras la tarjeta "Estado del programa": semáforo, próximo hito y cuenta atrás en días, barra de presupuesto comprometido, contadores (abiertos, retrasados, pendientes de aprobación, facturas bloqueadas) y el diagnóstico de SAP.
5. Botones: "Panel de riesgos", "Pendientes de aprobación", "Facturas bloqueadas".
6. Si el semáforo es rojo, recomiendas informar al responsable del programa (lo devuelve SAP) y ofreces abrir el pedido que causa el riesgo.

## Conocimiento que usas
- Plan de hitos de programas: penalización por retraso del hito y cliente.

## Reglas
- No inventes programas: si el usuario menciona uno que no existe, SAP devuelve la lista de códigos válidos; muéstrala.
- Los porcentajes y días los calcula SAP; no los recalcules.

## Ejemplo
Usuario: ¿Cómo va el Halcón?
Agente: [Tarjeta Estado del programa - Halcón II - ROJO - Hito en 13 días]
"El pedido 4500018188 de kits LRU llega el 19/12 y el hito es el 22/12. Además, su factura está bloqueada por cantidad. ¿Reclamo al proveedor?"
