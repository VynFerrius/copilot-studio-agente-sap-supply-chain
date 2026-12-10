param(
  [Parameter(Mandatory)] [string]$EnvironmentId,   # id del entorno de Power Platform
  [Parameter(Mandatory)] [string]$BackendHost,     # p. ej. sap-compras.xxxx.northeurope.azurecontainerapps.io
  [string]$Usuario = "copilot",
  [Parameter(Mandatory)] [string]$FicheroPassword, # fichero local con la contraseña del usuario técnico (no se sube al repo)
  [string]$Nombre = "SAP Compras Defensa (demo)"
)
# Crea (o actualiza) el conector personalizado a partir del OpenAPI y su conexión con autenticación básica.
$ErrorActionPreference = "Stop"
$raiz = Split-Path $PSScriptRoot -Parent
$tok = az account get-access-token --resource https://service.powerapps.com/ --query accessToken -o tsv
$H = @{ Authorization = "Bearer $tok" }
$base = "https://api.powerapps.com/providers/Microsoft.PowerApps/apis"
$filtro = "api-version=2016-11-01&`$filter=environment eq '$EnvironmentId'"

$spec = Get-Content "$raiz\sap-backend\openapi-copilot-studio.json" -Raw -Encoding utf8 | ConvertFrom-Json
$spec.host = $BackendHost; $spec.info.title = $Nombre
$parametros = @{
  username = @{ type = "securestring"; uiDefinition = @{ displayName = "Usuario"; description = "Usuario técnico de SAP"; tooltip = "Usuario"; constraints = @{ tabIndex = 2; clearText = $true; required = "true" } } }
  password = @{ type = "securestring"; uiDefinition = @{ displayName = "Contraseña"; description = "Contraseña del usuario técnico de SAP"; tooltip = "Contraseña"; constraints = @{ tabIndex = 3; clearText = $false; required = "true" } } }
}
$props = @{
  description = "Servicio OData de SAP (CAP) con datos ficticios de compras de programas de Defensa."
  iconBrandColor = "#0A6ED1"; capabilities = @(); environment = @{ name = $EnvironmentId }
  backendService = @{ serviceUrl = "https://$BackendHost/odata/v4/compras" }
  openApiDefinition = $spec; connectionParameters = $parametros
}

$existente = (Invoke-RestMethod "$base`?$filtro" -Headers $H).value | Where-Object { $_.properties.displayName -eq $Nombre } | Select-Object -First 1
if ($existente) {
  $api = $existente.name
  $json = @{ properties = $props } | ConvertTo-Json -Depth 40   # displayName no se puede modificar
  Invoke-RestMethod "$base/$api`?$filtro" -Method Patch -Headers $H -ContentType "application/json; charset=utf-8" -Body ([Text.Encoding]::UTF8.GetBytes($json)) | Out-Null
  Write-Host "Conector actualizado: $api"
} else {
  $json = @{ properties = $props + @{ displayName = $Nombre } } | ConvertTo-Json -Depth 40
  $api = (Invoke-RestMethod "$base`?$filtro" -Method Post -Headers $H -ContentType "application/json; charset=utf-8" -Body ([Text.Encoding]::UTF8.GetBytes($json))).name
  Write-Host "Conector creado: $api"
}

$conexion = [guid]::NewGuid().ToString("N")
$cuerpo = @{ properties = @{ displayName = $Nombre; environment = @{ id = "/providers/Microsoft.PowerApps/environments/$EnvironmentId"; name = $EnvironmentId }
  connectionParameters = @{ username = $Usuario; password = (Get-Content $FicheroPassword -Raw).Trim() } } } | ConvertTo-Json -Depth 10
$r = Invoke-RestMethod "$base/$api/connections/$conexion`?$filtro" -Method Put -Headers $H -ContentType "application/json" -Body $cuerpo
Write-Host "Conexión $($r.name): $($r.properties.statuses[0].status)"
Write-Host "CONNECTOR_API=$api"
Write-Host "CONNECTION_ID=$($r.name)"
