# Agente de Copilot Studio conectado a SAP: Supply Chain de programas de Defensa

Demo de un agente de **Microsoft Copilot Studio (harness estándar)** conectado a un **servicio OData de SAP** con datos ficticios del proceso **Procure-to-Pay de componentes críticos para programas de Defensa**.

El agente detecta los pedidos que ponen en riesgo hitos contractuales y permite **actuar en SAP sin salir de la conversación**. Todas las respuestas usan **tarjetas adaptativas con botones**:

- 🚨 **Panel de riesgos de suministro:** pedidos en rojo o ámbar, retraso e hito afectado.
- 📊 **Estado de un programa:** cuenta atrás al hito, presupuesto comprometido, contadores y diagnóstico.
- 🔎 **Detalle de pedido:** proveedor (rating, OTD, ITAR), material, stock, facturas y reclamaciones.
- ✅ **Aprobación y rechazo de pedidos** con confirmación explícita (*human in the loop*). SAP aplica los controles: bloqueo ITAR, Comité de Compras por encima de 500.000 € y estado válido.
- 📣 **Reclamación al proveedor** registrada en SAP.
- 🔁 **Plan B de suministro:** proveedor alternativo homologado y aprobación del pedido de cobertura.
- 🧾 **Facturas bloqueadas** por la conciliación a tres bandas.

> Todos los datos (programas, proveedores, pedidos, personas e importes) son **ficticios**.

---

## Qué se ha hecho, en resumen

1. **Se ha simulado la parte de Compras (MM) y Cuentas a Pagar de SAP S/4HANA** para el proceso *Procure-to-Pay* de un fabricante de sistemas de Defensa. Se ha hecho con **SAP CAP** (el framework oficial de SAP para servicios en SAP BTP), que expone **OData V4**, el mismo protocolo que S/4HANA.
2. Se ha cargado con **datos ficticios coherentes**: 5 programas con hitos contractuales, 11 proveedores homologados (rating, OTD y control de exportación ITAR o de doble uso), 11 materiales críticos, 14 pedidos de compra, 5 facturas y reclamaciones.
3. Se han programado **reglas de negocio en el lado de SAP**:
   - niveles de aprobación por importe;
   - bloqueo de proveedores ITAR;
   - Comité de Compras por encima de 500.000 €;
   - estados válidos para cada operación;
   - actualización del presupuesto comprometido del programa.

   El agente **no puede saltárselas**.
4. Se ha **publicado en la nube**: Azure Container Apps (o SAP BTP), con autenticación básica.
5. Se ha creado un **conector personalizado** de Power Platform a partir de un OpenAPI en español, con 9 operaciones.
6. Se ha creado el **agente de Copilot Studio (harness estándar)** por API de Dataverse, con:
   - instrucciones;
   - 9 herramientas;
   - 15 topics con **tarjetas adaptativas y botones** (panel, ficha, confirmaciones, resultado, cancelación y menú).

## Qué API de SAP se simula

El servicio de demo agrupa en un solo endpoint lo que en un **SAP S/4HANA** real ofrecen varias APIs estándar del [SAP Business Accelerator Hub](https://api.sap.com). La tabla indica **la API real a la que corresponde cada operación** (equivalencia orientativa) y **para qué la usa el agente**:

| Operación del agente | Qué simula en SAP | API estándar equivalente en S/4HANA | Para qué |
|---|---|---|---|
| **Consultar panel de riesgos** | Pedidos abiertos con fecha estimada frente al hito del proyecto | *Purchase Order* (`API_PURCHASEORDER_PROCESS_SRV` / `api_purchaseorder_2`) + *Enterprise Project* (`API_ENTERPRISE_PROJECT_SRV`) | Detectar los retrasos que amenazan hitos contractuales |
| **Consultar resumen de un programa** | Estado de compras de un proyecto o elemento PEP: compromiso frente a presupuesto | *Enterprise Project* + *Purchase Order* | Visión del director de programa |
| **Consultar detalle de un pedido** | Cabecera y posiciones del pedido, proveedor, material, stock y facturas | *Purchase Order* + *Business Partner* (`API_BUSINESS_PARTNER`) + *Material Stock* (`API_MATERIAL_STOCK_SRV`) + *Supplier Invoice* | Todo el contexto de un pedido en una ficha |
| **Consultar pedidos pendientes de aprobación** | Pedidos con estrategia de liberación pendiente | *Purchase Order* (estado de liberación) / bandeja de *SAP Flexible Workflow* | La bandeja de aprobaciones del responsable |
| **Aprobar pedido / Rechazar pedido** | Liberación o rechazo del pedido según el nivel de aprobación | *Release Purchase Order* / decisión de *Flexible Workflow* (en S/4HANA suele exponerse con un servicio de liberación o con SAP Build Process Automation) | Aprobar desde Teams con *human in the loop* |
| **Reclamar al proveedor** | Mensaje o nota de reclamación de entrega (*dunning* de confirmaciones) | *Purchase Order* (notas y confirmaciones) o *SAP Business Network* | Pedir una nueva fecha y un plan de recuperación |
| **Buscar proveedor alternativo** | Registro info / lista de fuentes de aprovisionamiento | *Purchasing Info Record* (`API_INFORECORD_PROCESS_SRV`) / *Source List* | Activar una segunda fuente homologada |
| **Consultar facturas bloqueadas** | Facturas bloqueadas para pago por la conciliación a tres bandas | *Supplier Invoice* (`API_SUPPLIERINVOICE_PROCESS_SRV`) | Resolver discrepancias de precio o cantidad |

> Los nombres de las APIs son los del catálogo público de SAP para S/4HANA, como referencia. Antes de un proyecto real, verifica en el Business Accelerator Hub la versión disponible en el sistema del cliente (On-Premise o Cloud, OData V2 o V4).

**Paso a un SAP real:** se sustituye el `host` del OpenAPI (o el conector) por las APIs del S/4HANA del cliente, publicadas mediante **Azure API Management**, SAP BTP Destination o *on-premises data gateway*. Las herramientas y los topics del agente no cambian. Si las APIs reales tienen otra forma, una capa ligera (APIM o CAP) adapta el contrato.

---

## Arquitectura

```mermaid
flowchart LR
  U[Usuario<br/>Teams · M365 Copilot · Web] --> A[Copilot Studio<br/>harness estándar<br/>orquestación generativa]
  A -- 9 herramientas --> C[Conector personalizado<br/>OpenAPI 2.0 · autenticación básica]
  C -- HTTPS --> S[Servicio SAP CAP<br/>OData V4<br/>SAP BTP o Azure Container Apps]
  A -- 15 topics --> T[Tarjetas adaptativas<br/>Power Fx]
```

**Cómo trabaja el agente (patrón usado):**
1. El **orquestador generativo** elige la herramienta de SAP según la pregunta (por ejemplo, *Consultar panel de riesgos*).
2. Con la respuesta de SAP llama al **topic** de la tarjeta (por ejemplo, *Panel de riesgos*) y rellena sus entradas (`AutomaticTaskInput`). Las listas se pasan como texto con el formato `campo|campo;fila|fila`.
3. El topic solo **pinta** la tarjeta con una fórmula Power Fx.
4. Los **botones** (`Action.Submit` con texto) envían una frase como mensaje del usuario, por ejemplo *"Quiero aprobar el pedido 4500018245"*. Así el orquestador encadena el siguiente paso.
5. Las **escrituras** (aprobar, rechazar, reclamar) pasan siempre por una tarjeta de confirmación. La herramienta solo se ejecuta tras la frase explícita *"Sí, confirmo: …"*.

Este patrón no necesita identificadores propios del entorno dentro de los topics, así que se puede desplegar entero por script.

---

## Contenido

| Ruta | Qué es |
|---|---|
| `sap-backend/` | Servicio **SAP CAP** (OData V4) con datos ficticios, reglas de negocio y `Dockerfile`. Se despliega en **SAP BTP** (`manifest.yml`) o en **Azure Container Apps** |
| `sap-backend/db/data/*.csv` | Datos de SAP: 5 programas, 11 proveedores, 11 materiales, 14 pedidos, 5 facturas y 1 reclamación |
| `sap-backend/openapi-copilot-studio.json` | OpenAPI 2.0 en español con 9 operaciones, base del conector |
| `agent/instrucciones-agente.txt` | Instrucciones del agente |
| `agent/topics/*.mcs.yml` | 15 topics con tarjetas adaptativas (Power Fx) |
| `scripts/` | Despliegue del backend, el conector y la conexión, y el agente (Dataverse) |
| `tests/probar_agente.py` | Prueba de extremo a extremo del agente publicado con el cliente oficial de Copilot Studio |
| `skills/` | Comportamiento esperado de cada capacidad (documentación de diseño) |
| `tarjetas/` | Las 10 tarjetas con datos reales del backend y `vista-previa.html` |
| `flujos/` | Agent flow opcional con el **conector certificado SAP OData** que publica una alerta en Teams |
| `documentos/` | Conocimiento opcional: política de compras, catálogo de proveedores y plan de hitos (.docx) |

---

## Despliegue

Requisitos: Azure CLI con sesión en el tenant (`az login`), un entorno de Power Platform con Dataverse y licencia de Copilot Studio, y Node.js 20+ si quieres probar el backend en local.

### 1. Backend SAP

Crea un fichero local con la contraseña del usuario técnico. **No lo subas al repositorio.**

```powershell
Set-Content $env:USERPROFILE\.sap-demo-password.txt "<contraseña-larga-aleatoria>" -NoNewline
```

**Opción A. Azure Container Apps** (la usada en la demo):
```powershell
.\scripts\desplegar-backend-azure.ps1 -Acr <nombreacr> -FicheroPassword $env:USERPROFILE\.sap-demo-password.txt
# -> BACKEND_HOST=sap-compras.<id>.<región>.azurecontainerapps.io
```
Si la región no tiene capacidad para nuevos entornos de Container Apps (`high demand`), cambia `-Location`.

**Opción B. SAP BTP Trial o Free Tier** (Cloud Foundry):
```powershell
cd sap-backend
cf login -a https://api.cf.us10-001.hana.ondemand.com
cf push --no-start
cf set-env sap-compras-demo SAP_DEMO_PASSWORD "<contraseña>"
cf start sap-compras-demo
```

**Comprobación:** abre `https://<host>/odata/v4/compras/panelRiesgos` con el usuario `copilot`. Deben salir 6 pedidos, 2 de ellos en rojo.

La base de datos está en memoria: **cada reinicio restaura los datos originales**, lo que viene bien para repetir la demo.

### 2. Conector personalizado y conexión
```powershell
.\scripts\crear-conector.ps1 -EnvironmentId <id-entorno> -BackendHost <host> -FicheroPassword $env:USERPROFILE\.sap-demo-password.txt
# -> CONNECTOR_API=shared_sap-20compras-...   CONNECTION_ID=...
```

### 3. Agente
```powershell
.\scripts\desplegar-agente.ps1 -OrgUrl https://<org>.crm4.dynamics.com -ConnectorApi <CONNECTOR_API> -ConnectionId <CONNECTION_ID> -Publicar
```
El script crea o actualiza, siempre sobre el mismo agente:
- el agente y su aprovisionamiento (`PvaProvision`);
- las instrucciones;
- la referencia de conexión;
- las 9 herramientas (`InvokeConnectorTaskAction`);
- los topics de `agent/topics/`.

Con `-Publicar` también lo publica. Si el agente se crea por API, los topics del sistema (Saludo, Error, Alternativa…) pueden no generarse. En ese caso créalos desde la interfaz o cópialos de otro agente.

### 4. Prueba de extremo a extremo
```powershell
$env:TEST_APP_CLIENT_ID="<app pública con permiso CopilotStudio.Copilots.Invoke>"
$env:TENANT_ID="<tenant>"; $env:ENVIRONMENT_ID="<entorno>"
python tests\probar_agente.py
```
La prueba recorre el guion de la demo (12 pasos más el inicio). Escribe en SAP, así que reinicia el backend antes de una demo.

---

## Guion de la demo (8-10 minutos)

| # | Acción | Qué se ve | Mensaje |
|---|---|---|---|
| 1 | Abrir el chat | Tarjeta de bienvenida con 4 botones | El agente es la puerta de entrada a SAP |
| 2 | **🚨 Panel de riesgos** | 2 pedidos en rojo con 592.000 € comprometidos en hitos | Datos de SAP en tiempo real |
| 3 | **🔎 Ver detalle** del 4500018231 | +42 días, FAT en riesgo, stock 12 frente a 40 y OTD del proveedor del 78 % | Todo el contexto en una tarjeta |
| 4 | **🔁 Buscar alternativa** | 78 % frente a 93 % de OTD; SAP detecta el pedido de cobertura 4500018245 | El agente razona sobre SAP |
| 5 | **✅ Aprobar pedido de cobertura** → **Confirmar** | Tarjeta verde: aprobado en SAP | *Human in the loop* con una acción real |
| 6 | "Aprueba el pedido de las FPGA (4500018252)" | **Tarjeta roja**: bloqueo ITAR (licencia DSP-5) | El agente no se salta los controles |
| 7 | "¿Cómo va el Halcón?" | Programa en rojo: hito en días, retraso y factura bloqueada | Visión del director de programa |
| 8 | **📣 Reclamar al proveedor** → **Enviar** | Reclamación registrada, plazo de 48 h | De la alerta a la acción en segundos |
| 9 | "¿Qué facturas están bloqueadas?" | Discrepancia de precio del +2,2 % y facturación sin entrada de mercancía | Conciliación a tres bandas |

---

## Lecciones aprendidas

- **Vincular las herramientas a la referencia de conexión:** si las herramientas se crean por API, hay que asociar cada una a la referencia de conexión (relación `botcomponent_connectionreference`). Si no, el agente falla con `ConnectionReferenceNotFound`. El script `desplegar-agente.ps1` ya lo hace.
- **Entradas "opcionales" de las herramientas:** Copilot Studio las trata como obligatorias y pregunta por ellas. En la descripción de cada entrada hay que indicar el valor por defecto y añadir "No lo preguntes".
- **Un topic de confirmación por acción:** con un único topic de "aprobar o rechazar", el orquestador llegó a mezclar la acción y el número de pedido. Con *Confirmar aprobación* y *Confirmar rechazo* por separado, y la instrucción de usar el pedido de la petición actual, no se confunde.
- **Cancelar y continuar:** conviene tener un topic para cancelar (*Operación cancelada*) y otro de menú. Si no, el usuario cae en el topic de *Fallback*.
- **Texto editable sin campos de entrada:** el botón *Enviar* lleva el texto dentro de la frase que envía (`… con este texto: …`). Para editarlo, el agente pide el texto nuevo y vuelve a mostrar la tarjeta.
- **Iconos en los botones:** los emojis en el título de un `Action.Submit` se ven desalineados. Mejor usarlos solo en los títulos de las tarjetas.
- **Topics de tarjetas sin llamadas a herramientas:** que el orquestador llame a la herramienta y pase los datos al topic evita los identificadores de conexión propios de cada entorno dentro del YAML.
- **Listas en las entradas de los topics:** se pasan como texto `a|b|c;d|e|f` y se convierten en tabla con `ForAll(Split(...))`. Hay que pedir en la descripción de la entrada que no se usen `|` ni `;` dentro de los textos.
- **Publicar sin autenticación:** en un tenant con políticas, poner el agente en "Sin autenticación" para probar por Direct Line hace que la publicación **no se aplique** sin dar ningún error. Para pruebas automáticas, usa el cliente de Copilot Studio con un token de usuario.
- **Variables con JSON en `az` sobre Windows:** se pierden las comillas. Pasa la contraseña en una variable simple (`SAP_DEMO_PASSWORD`) y aplícala en `server.js`.
- **`npm 11+`:** bloquea los scripts de instalación de `better-sqlite3`. El `package.json` incluye `allowScripts`.
- **Conector SAP OData certificado:** sirve para flujos (ver `flujos/`). Para las herramientas del agente, un conector personalizado sobre el OpenAPI da descripciones en español, funciones y acciones de negocio, y control total.

## Producción

- Sustituye el backend de demo por **SAP S/4HANA** o **SAP Gateway**, publicados mediante **Azure API Management** o el **on-premises data gateway**.
- Sustituye la autenticación básica por **Microsoft Entra ID con propagación de identidad a SAP** (*principal propagation*).
- Las reglas de aprobación y ITAR deben vivir en SAP, como en esta demo, no en el agente.
