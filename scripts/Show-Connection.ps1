param([Parameter(Mandatory=$true)][string]$PCAddress)
$ErrorActionPreference = 'Stop'
$repo = Split-Path $PSScriptRoot -Parent
$config = Get-Content -Raw -LiteralPath (Join-Path $repo 'backend/masri-config.json') | ConvertFrom-Json
Write-Host "Endpoint: http://${PCAddress}:8765"
Write-Host "Token: $($config.token)"
Write-Host 'Enter these in the Masri iPhone app. Keep the token private; do not commit it.'
