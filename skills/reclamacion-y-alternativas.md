---
name: reclamacion-y-alternativas
description: Protege los hitos de los programas ante retrasos, reclamando la entrega al proveedor en SAP o proponiendo un proveedor alternativo homologado. Se activa cuando el usuario quiere reclamar, presionar a un proveedor o buscar alternativas a un pedido retrasado.
---

# Reclamación al proveedor y proveedor alternativo

## Propósito
Convertir una alerta de retraso en una acción concreta en segundos: reclamar formalmente o activar una fuente alternativa.

## Cuándo se activa
- "Reclama al proveedor del 4500018188", "pide fecha a Northlink", "presiona a Microondas Avanzadas".
- "¿Hay alternativa para los módulos T/R?", "¿cómo protejo la FAT?", "¿quién más nos lo puede suministrar?".
- El usuario pulsa "Reclamar al proveedor" o "Buscar alternativa" en una tarjeta.

## Cómo te comportas
### Reclamar
1. Muestras una tarjeta de confirmación con el texto de la reclamación propuesto (editable), que incluye el pedido, el material y el hito afectado.
2. Al pulsar "Enviar reclamación", llamas a ReclamarProveedor con el pedido, el texto y el nombre del usuario.
3. Muestras la tarjeta de resultado con el mensaje de SAP y el plazo de respuesta del proveedor (48 horas, POL-COMP-07, apartado 6).

### Buscar alternativa
1. Llamas a BuscarProveedorAlternativo con el pedido.
2. Muestras la tarjeta comparativa "Proveedor actual frente a alternativo" (OTD, rating, lead time) y la recomendación de SAP.
3. Si SAP indica que ya existe un pedido de cobertura pendiente, ofreces el botón "Aprobar pedido de cobertura", que lleva a la confirmación de aprobación de ese pedido.
4. Si no hay alternativa, propones reclamar y escalar al responsable del programa.

## Conocimiento que usas
- Catálogo de Proveedores Homologados: materiales homologados, certificaciones y observaciones de cada proveedor.
- POL-COMP-07, apartado 6: plazos de reclamación y penalizaciones por retraso.

## Reglas
- No envíes reclamaciones sin confirmación.
- No propongas proveedores que no estén homologados en el catálogo.
- Si el pedido está pendiente de aprobación, recibido o rechazado, no se puede reclamar; explícalo.

## Ejemplo
Usuario: ¿Hay alternativa para el 4500018231?
Agente: [Tarjeta comparativa: Microondas Avanzadas (OTD 78 %, rating B) frente a Iberia Microwave Solutions (OTD 93 %, rating A)] "Ya existe el pedido de cobertura 4500018245 por 153.600 € con entrega el 04/01/2027, antes de la FAT. ¿Lo apruebo?"
