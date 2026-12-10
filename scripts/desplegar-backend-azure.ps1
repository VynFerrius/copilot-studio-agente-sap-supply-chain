param(
  [string]$ResourceGroup = "rg-sap-agente-demo",
  [string]$Location = "northeurope",
  [Parameter(Mandatory)] [string]$Acr,             # nombre del Azure Container Registry (se crea si no existe)
  [string]$Entorno = "sap-demo-env",
  [string]$App = "sap-compras",
  [Parameter(Mandatory)] [string]$FicheroPassword  # fichero local con la contraseña del usuario técnico "copilot"
)
# Despliega el servicio SAP CAP en Azure Container Apps (alternativa a SAP BTP para la demo).
$ErrorActionPreference = "Stop"
$raiz = Split-Path $PSScriptRoot -Parent
az group create -n $ResourceGroup -l $Location -o none
if (-not (az acr show -n $Acr -g $ResourceGroup -o tsv --query name 2>$null)) { az acr create -n $Acr -g $ResourceGroup -l $Location --sku Basic --admin-enabled true -o none }
az acr build -r $Acr -t sap-compras-demo:latest "$raiz\sap-backend" --no-logs -o none
if (-not (az containerapp env show -n $Entorno -g $ResourceGroup -o tsv --query name 2>$null)) { az containerapp env create -n $Entorno -g $ResourceGroup -l $Location --logs-destination none -o none }
$pwd = (Get-Content $FicheroPassword -Raw).Trim()
$acrPwd = az acr credential show -n $Acr --query "passwords[0].value" -o tsv
$fqdn = az containerapp create -n $App -g $ResourceGroup --environment $Entorno --image "$Acr.azurecr.io/sap-compras-demo:latest" `
  --registry-server "$Acr.azurecr.io" --registry-username $Acr --registry-password $acrPwd `
  --target-port 8080 --ingress external --min-replicas 1 --max-replicas 1 --cpu 0.5 --memory 1.0Gi `
  --secrets "sap-demo-password=$pwd" --env-vars "SAP_DEMO_PASSWORD=secretref:sap-demo-password" `
  --query properties.configuration.ingress.fqdn -o tsv
Write-Host "BACKEND_HOST=$fqdn"
Write-Host "Prueba: https://$fqdn/odata/v4/compras/panelRiesgos (usuario copilot)"
