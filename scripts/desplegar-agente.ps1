param(
  [Parameter(Mandatory)] [string]$OrgUrl,  # URL de Dataverse del entorno, p. ej. https://orgxxxx.crm4.dynamics.com
  [string]$ConnectorApi,               # shared_sap-20compras-...
  [string]$ConnectionId,               # id de la conexión creada con usuario/contraseña
  [string]$Schema = "new_centinelaSap",
  [string]$NombreAgente = "SAPiens - Supply Chain Defensa",
  [switch]$Publicar
)
$ErrorActionPreference = "Stop"
$raiz = Split-Path $PSScriptRoot -Parent
$tok = az account get-access-token --resource $OrgUrl --query accessToken -o tsv
$H = @{ Authorization = "Bearer $tok"; Accept = "application/json"; "OData-MaxVersion" = "4.0"; "OData-Version" = "4.0" }
$api = "$OrgUrl/api/data/v9.2"

function Enviar($metodo, $url, $cuerpo) {
  $json = $cuerpo | ConvertTo-Json -Depth 30
  Invoke-RestMethod $url -Method $metodo -Headers ($H + @{ Prefer = "return=representation" }) -ContentType "application/json; charset=utf-8" -Body ([Text.Encoding]::UTF8.GetBytes($json))
}

# 1. Agente
$bot = (Invoke-RestMethod "$api/bots?`$select=botid&`$filter=schemaname eq '$Schema'" -Headers $H).value | Select-Object -First 1
if (-not $bot) {
  $config = @{
    '$kind' = "BotConfiguration"
    channels = @(@{ '$kind' = "ChannelDefinition"; channelId = "MsTeams" }, @{ '$kind' = "ChannelDefinition"; channelId = "Microsoft365Copilot" })
    settings = @{ GenerativeActionsEnabled = $true }
    isAgentConnectable = $true
    gPTSettings = @{ '$kind' = "GPTSettings"; defaultSchemaName = "$Schema.gpt.default" }
    aISettings = @{ '$kind' = "AISettings"; useModelKnowledge = $false; isFileAnalysisEnabled = $true; isSemanticSearchEnabled = $true; contentModeration = "Low"; optInUseLatestModels = $false }
    recognizer = @{ '$kind' = "GenerativeAIRecognizer" }
  } | ConvertTo-Json -Depth 10
  $bot = Enviar Post "$api/bots" @{ name = $NombreAgente; schemaname = $Schema; language = 1034; template = "default-2.1.0"; authenticationmode = 2; accesscontrolpolicy = 0; runtimeprovider = 0; configuration = $config }
  Invoke-RestMethod "$api/bots($($bot.botid))/Microsoft.Dynamics.CRM.PvaProvision" -Method Post -Headers $H -ContentType "application/json" -Body "{}" | Out-Null
  Write-Host "Agente creado y aprovisionado: $($bot.botid)"
} else { Write-Host "Agente existente: $($bot.botid)" }
$botId = $bot.botid

function Componente($schemaname, $nombre, $descripcion, $tipo, $data) {
  $existente = (Invoke-RestMethod "$api/botcomponents?`$select=botcomponentid&`$filter=schemaname eq '$schemaname'" -Headers $H).value | Select-Object -First 1
  $cuerpo = @{ name = $nombre; description = $descripcion; data = $data }
  if ($existente) { Enviar Patch "$api/botcomponents($($existente.botcomponentid))" $cuerpo | Out-Null; "  actualizado  $schemaname" }
  else {
    $cuerpo += @{ schemaname = $schemaname; componenttype = $tipo; "parentbotid@odata.bind" = "/bots($botId)" }
    Enviar Post "$api/botcomponents" $cuerpo | Out-Null; "  creado       $schemaname"
  }
}

# 2. Instrucciones
$instr = (Get-Content "$raiz\agent\instrucciones-agente.txt" -Raw -Encoding utf8).TrimEnd() -split "`r?`n" | ForEach-Object { "  $_" }
$gpt = "kind: GptComponentMetadata`ndisplayName: $NombreAgente`ndescription: Copiloto de compras y supply chain de programas de Defensa conectado a SAP.`ninstructions: |-`n" + ($instr -join "`n")
Componente "$Schema.gpt.default" $NombreAgente "Copiloto de compras y supply chain conectado a SAP" 15 $gpt

# 3. Referencia de conexión
$crName = "$Schema.cr.sapcompras"
if ($ConnectorApi) {
  $cr = (Invoke-RestMethod "$api/connectionreferences?`$select=connectionreferenceid&`$filter=connectionreferencelogicalname eq '$crName'" -Headers $H).value | Select-Object -First 1
  $cuerpoCr = @{ connectionreferencedisplayname = "SAP Compras Defensa (demo)"; connectorid = "/providers/Microsoft.PowerApps/apis/$ConnectorApi"; connectionid = $ConnectionId }
  if ($cr) { Enviar Patch "$api/connectionreferences($($cr.connectionreferenceid))" $cuerpoCr | Out-Null }
  else { Enviar Post "$api/connectionreferences" ($cuerpoCr + @{ connectionreferencelogicalname = $crName }) | Out-Null }
  Write-Host "Referencia de conexión: $crName"
}

# 4. Herramientas (operaciones del conector)
$herramientas = @(
  @{ op = "ConsultarPanelRiesgos"; nombre = "Consultar panel de riesgos de suministro"; desc = "Devuelve de SAP los pedidos abiertos en semáforo rojo o ámbar (retrasos, impacto en hitos de programa, pendientes urgentes), ordenados por gravedad."; inputs = @() },
  @{ op = "ConsultarPedidosPendientes"; nombre = "Consultar pedidos pendientes de aprobación"; desc = "Devuelve de SAP los pedidos en estado Pendiente aprobación con importe, proveedor, control de exportación y nivel de aprobación."; inputs = @() },
  @{ op = "ConsultarFacturasBloqueadas"; nombre = "Consultar facturas bloqueadas"; desc = "Devuelve de SAP las facturas de proveedor bloqueadas por discrepancias de precio o cantidad y su motivo."; inputs = @() },
  @{ op = "ConsultarResumenPrograma"; nombre = "Consultar resumen de un programa"; desc = "Devuelve de SAP el estado de suministro de un programa: hito, días al hito, presupuesto comprometido, retrasos, pendientes, facturas bloqueadas, semáforo y diagnóstico."; inputs = @(@{ n = "programa"; d = "Código del programa: PRG-LTR25, PRG-NGWS, PRG-SIRIO, PRG-ATMTWR o PRG-HALCON." }) },
  @{ op = "ConsultarDetallePedido"; nombre = "Consultar detalle de un pedido"; desc = "Devuelve de SAP el detalle completo de un pedido de compra: estado, fechas, retraso, hito, proveedor, material, stock, facturas y última reclamación."; inputs = @(@{ n = "pedido"; d = "Número de pedido de compra SAP de 10 dígitos que empieza por 45." }) },
  @{ op = "BuscarProveedorAlternativo"; nombre = "Buscar proveedor alternativo"; desc = "Para un pedido retrasado, devuelve de SAP el proveedor alternativo homologado, su rating y OTD, y si ya existe un pedido de cobertura."; inputs = @(@{ n = "pedido"; d = "Número de pedido de compra SAP retrasado." }) },
  @{ op = "AprobarPedido"; nombre = "Aprobar pedido en SAP"; desc = "Aprueba en SAP un pedido pendiente. Úsala SOLO después de que el usuario confirme con 'Sí, confirmo: aprueba el pedido'. SAP puede bloquearla (ITAR, Comité)."; inputs = @(@{ n = "pedido"; d = "Número de pedido." }, @{ n = "comentario"; d = "Comentario de aprobación. Si el usuario no ha dado ninguno, pon Aprobado desde el agente de Copilot Studio. No lo preguntes." }, @{ n = "aprobador"; d = "Nombre del usuario. Si no lo conoces, pon Usuario de Copilot Studio. No lo preguntes." }) },
  @{ op = "RechazarPedido"; nombre = "Rechazar pedido en SAP"; desc = "Rechaza en SAP un pedido pendiente. Úsala SOLO después de que el usuario confirme con 'Sí, confirmo: rechaza el pedido'. El motivo es obligatorio."; inputs = @(@{ n = "pedido"; d = "Número de pedido." }, @{ n = "motivo"; d = "Motivo del rechazo." }, @{ n = "aprobador"; d = "Nombre del usuario. Si no lo conoces, pon Usuario de Copilot Studio. No lo preguntes." }) },
  @{ op = "ReclamarProveedor"; nombre = "Reclamar al proveedor en SAP"; desc = "Registra en SAP una reclamación de fecha de entrega y la envía al proveedor. Úsala SOLO después de que el usuario confirme con 'Sí, envía la reclamación'."; inputs = @(@{ n = "pedido"; d = "Número de pedido." }, @{ n = "mensaje"; d = "Texto de la reclamación: copia literalmente lo que va después de con este texto: en el mensaje de confirmación del usuario. No lo preguntes." }, @{ n = "solicitante"; d = "Nombre del usuario. Si no lo conoces, pon Usuario de Copilot Studio. No lo preguntes." }) }
)
foreach ($t in $herramientas) {
  $ins = if ($t.inputs.Count) { "inputs:`n" + (($t.inputs | ForEach-Object { "  - kind: AutomaticTaskInput`n    propertyName: $($_.n)`n    description: `"$($_.d)`"" }) -join "`n") + "`n" } else { "" }
  $yml = "kind: TaskDialog`n$ins" + "modelDisplayName: $($t.nombre)`nmodelDescription: `"$($t.desc)`"`noutputs: []`naction:`n  kind: InvokeConnectorTaskAction`n  connectionReference: $crName`n  connectionProperties:`n    mode: Maker`n  operationId: $($t.op)`noutputMode: All"
  Componente "$Schema.action.$($t.op)" $t.nombre $t.desc 9 $yml
}

# 4b. Vincular las herramientas a la referencia de conexión (sin esto: ConnectionReferenceNotFound)
if ($ConnectorApi) {
  $crId = (Invoke-RestMethod "$api/connectionreferences?`$select=connectionreferenceid&`$filter=connectionreferencelogicalname eq '$crName'" -Headers $H).value[0].connectionreferenceid
  $ya = (Invoke-RestMethod "$api/connectionreferences($crId)/botcomponent_connectionreference?`$select=botcomponentid" -Headers $H).value.botcomponentid
  $acciones = (Invoke-RestMethod "$api/botcomponents?`$select=botcomponentid&`$filter=_parentbotid_value eq $botId and startswith(schemaname,'$Schema.action.')" -Headers $H).value
  foreach ($a in $acciones | Where-Object { $_.botcomponentid -notin $ya }) {
    $ref = @{ "@odata.id" = "$api/botcomponents($($a.botcomponentid))" } | ConvertTo-Json
    Invoke-RestMethod "$api/connectionreferences($crId)/botcomponent_connectionreference/`$ref" -Method Post -Headers $H -ContentType "application/json" -Body $ref | Out-Null
  }
}

# 5. Topics
foreach ($f in Get-ChildItem "$raiz\agent\topics\*.mcs.yml") {
  $nombreTopic = $f.BaseName -replace '\.mcs$', ''
  $data = Get-Content $f.FullName -Raw -Encoding utf8
  $titulo = if ($data -match 'displayName:\s*(.+)') { $Matches[1].Trim() } else { $nombreTopic }
  if ($nombreTopic -eq "ConversationStart") { $titulo = "Inicio de la conversación" }
  Componente "$Schema.topic.$nombreTopic" $titulo "" 9 $data
}

if ($Publicar) {
  Invoke-RestMethod "$api/bots($botId)/Microsoft.Dynamics.CRM.PvaPublish" -Method Post -Headers $H -ContentType "application/json" -Body "{}" | Out-Null
  Write-Host "Publicación lanzada"
}
Write-Host "BOTID=$botId"
