# Agent flow: Alerta de hitos en riesgo (conector SAP OData → Teams)

Este flujo es el momento "wow" final de la demo: el agente no solo responde, **avisa por iniciativa propia**. Consulta SAP con el conector certificado **SAP OData** de Power Platform y publica en Teams una tarjeta adaptativa con los pedidos que ponen en riesgo un hito, con botones para actuar.

> Se usa el conector **SAP OData** (el mismo que se usa contra S/4HANA o SAP Gateway) apuntando al servicio de SAP BTP. Así la demo enseña la integración SAP "de verdad", además de la herramienta REST API que usan los topics.

---

## 1. Dónde se crea

1. En Copilot Studio, abre el agente **Supply Chain Defensa (SAP)**.
2. Pestaña **Flujos** → **+ Nuevo flujo de agente**.
3. Nombre: `Alerta de hitos en riesgo (SAP)`.

## 2. Desencadenador

Hay dos variantes. Para la demo en directo usa la **A**. La **B** sirve para enseñar que funciona solo.

**A. "Cuando un agente llama al flujo"** (*When an agent calls the flow*)
- Entrada `canalAviso` (texto): "teams" o "chat". Descripción: "Dónde publicar la alerta".

**B. Periódico** (*Recurrence*): todos los días laborables a las 08:00 (zona horaria de Madrid). *Verifica que tu entorno permite desencadenadores programados en flujos de agente; si no, crea el mismo flujo en Power Automate.*

## 3. Acciones paso a paso

### 3.1 Consultar SAP: pedidos que amenazan hitos
- Conector: **SAP OData** → acción **Query OData entities** (Consultar entidades OData).
- Conexión (la primera vez):
  - Tipo de autenticación: **Basic authentication**.
  - Usuario: `copilot` · Contraseña: la que definiste en BTP (ver la guía de montaje).
  - *OData Base URI*: `https://<tu-app>.cfapps.<región>.hana.ondemand.com/odata/v4/compras`
- Parámetros:
  - *Entity set*: `PedidosCompra`
  - *$filter*: `impactoHito eq true and estado ne 'Recibido'`
  - *$expand*: `proveedor($select=nombre,contacto),programa($select=nombre,proximoHito,fechaHito,responsable)`
  - *$orderby*: `diasRetraso desc`

### 3.2 Condición: ¿hay pedidos en riesgo?
- `length(body('Query_OData_entities')?['value'])` es mayor que `0`.
- **No**: termina con la salida `resumen = "Sin hitos en riesgo hoy"`.

### 3.3 Componer las filas de la tarjeta
- Acción **Seleccionar** (*Select*) sobre `value`, con este mapa (modo texto):
```json
{
  "type": "Container", "separator": true,
  "items": [
    { "type": "TextBlock", "weight": "Bolder", "wrap": true, "text": "🔴 @{item()?['ID']} · @{item()?['descripcion']}" },
    { "type": "TextBlock", "spacing": "None", "isSubtle": true, "wrap": true, "text": "@{item()?['programa']?['nombre']} · @{item()?['proveedor']?['nombre']}" },
    { "type": "TextBlock", "color": "Attention", "wrap": true, "text": "+@{item()?['diasRetraso']} días · hito '@{item()?['programa']?['proximoHito']}' el @{formatDateTime(item()?['programa']?['fechaHito'],'dd/MM/yyyy')}" }
  ]
}
```

### 3.4 Publicar en Teams
- Conector **Microsoft Teams** → **Publicar tarjeta en un chat o canal** (*Post card in a chat or channel*).
- Publicar como: **Flow bot** · Publicar en: **Chat de grupo** o **Canal** (por ejemplo, el canal "Supply Chain Defensa").
- Tarjeta adaptativa (sustituye `SELECT` por la salida de la acción Seleccionar):
```json
{
  "type": "AdaptiveCard",
  "$schema": "http://adaptivecards.io/schemas/adaptive-card.json",
  "version": "1.5",
  "body": [
    { "type": "Container", "style": "attention", "bleed": true, "items": [
      { "type": "TextBlock", "text": "🛡️ SUPPLY CHAIN DEFENSA · Alerta de hitos en riesgo", "weight": "Bolder", "size": "Medium" },
      { "type": "TextBlock", "text": "@{length(body('Query_OData_entities')?['value'])} pedidos ponen en riesgo hitos contractuales · @{formatDateTime(utcNow(),'dd/MM/yyyy HH:mm')}", "wrap": true, "spacing": "None" }
    ]},
    { "type": "Container", "items": @{body('Select')} }
  ],
  "actions": [
    { "type": "Action.OpenUrl", "title": "💬 Abrir el agente", "url": "https://teams.microsoft.com/l/chat/0/0?users=28:<id-del-bot>" }
  ]
}
```

### 3.5 Respuesta al agente
- Acción **Responder al agente** (*Respond to the agent*), salidas:
  - `numeroPedidos` (número): `length(body('Query_OData_entities')?['value'])`
  - `resumen` (texto): `join(xpath(...))` o, más sencillo, un texto fijo "Alerta publicada en Teams".

## 4. Conectarlo al agente

1. Guarda y **publica** el flujo.
2. En el agente → **Herramientas** → **+ Agregar una herramienta** → **Flujo** → `Alerta de hitos en riesgo (SAP)`.
3. Descripción de la herramienta (la usa el orquestador):
   *"Publica en el canal de Teams de Supply Chain una alerta con los pedidos de SAP que ponen en riesgo hitos contractuales. Úsala cuando el usuario pida avisar, alertar o compartir los riesgos con el equipo."*

## 5. Datos de prueba

- Frase en el chat: **"Avisa al equipo en Teams de los hitos en riesgo"**.
- Resultado esperado con los datos de demo: 2 pedidos (4500018231 del LTR-25 con +42 días y 4500018188 del Halcón II con +14 días).
- Prueba del filtro directamente en el navegador (te pedirá usuario y contraseña):
  `https://<tu-app>.cfapps.<región>.hana.ondemand.com/odata/v4/compras/PedidosCompra?$filter=impactoHito eq true`
