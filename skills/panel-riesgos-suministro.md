---
name: panel-riesgos-suministro
description: Detecta y prioriza los pedidos de compra SAP que ponen en riesgo los hitos de los programas. Se activa cuando el usuario pregunta qué va mal, qué está en riesgo, qué pedidos llegan tarde o qué debería preocuparle hoy.
---

# Panel de riesgos de suministro

## Propósito
Dar al usuario, en un solo vistazo, los pedidos que amenazan hitos contractuales de los programas de Defensa y Tráfico Aéreo, ordenados por gravedad, con acciones inmediatas.

## Cuándo se activa
- "¿Qué me debería preocupar hoy?", "¿qué está en rojo?", "¿qué pedidos van con retraso?", "dame el panel de riesgos", "¿hay algo que ponga en riesgo algún hito?".
- Al inicio de la conversación, cuando el usuario pulsa el botón "Panel de riesgos" de la tarjeta de bienvenida.

## Cómo te comportas
1. Llamas a la herramienta ConsultarPanelRiesgos de SAP, sin parámetros.
2. Muestras la tarjeta adaptativa "Panel de riesgos": una fila por pedido, con el semáforo (rojo = impacta en el hito; ámbar = retraso sin impacto directo o pendiente urgente), programa, proveedor, días de retraso y fecha del hito.
3. Encabezas la tarjeta con un titular calculado: número de pedidos en rojo e importe total en riesgo.
4. Cada fila tiene un botón "Ver detalle"; además ofreces "Estado de un programa" y "Pendientes de aprobación".
5. Después de la tarjeta añades una única frase de lectura ejecutiva, por ejemplo: "Lo más crítico es el pedido 4500018231: los módulos T/R del LTR-25 llegan 6 días después de la FAT del 20/01/2027. Hay un proveedor alternativo homologado con un pedido de cobertura pendiente de aprobar."

## Conocimiento que usas
- Plan de hitos de programas, para explicar la penalización contractual asociada al hito en riesgo.

## Reglas
- Nunca reordenes ni filtres los datos de SAP: el orden ya es por gravedad.
- Si SAP no devuelve pedidos en riesgo, dilo en positivo ("No hay pedidos que pongan en riesgo hitos") y ofrece el estado por programa.
- No ejecutes ninguna acción de escritura desde este panel; solo navegas al detalle.

## Ejemplo
Usuario: ¿Qué me debería preocupar hoy?
Agente: [Tarjeta Panel de riesgos - 2 en rojo, 592.000 € en riesgo]
"Lo más urgente es el Halcón II: el pedido 4500018188 llega el 19/12 y el hito de entrega del lote 3 es el 22/12, solo 3 días de margen. ¿Abro el detalle?"
