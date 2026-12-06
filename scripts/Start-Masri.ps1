param([string]$BindAddress = '127.0.0.1')
$ErrorActionPreference = 'Stop'
$repo = Split-Path $PSScriptRoot -Parent
Set-Location -LiteralPath $repo
$python = Join-Path $repo '.venv/Scripts/python.exe'
if (-not (Test-Path -LiteralPath $python)) { throw 'Run Setup-Windows.ps1 first.' }
if (-not (Test-Path -LiteralPath 'backend/masri-config.json')) { throw 'Run Setup-Windows.ps1 first.' }
$env:MASRI_HOST = $BindAddress
Write-Host "Masri is starting on ${BindAddress}:8765. Keep this window and PC awake. Ctrl+C stops it."
if ($BindAddress -eq '127.0.0.1') { Write-Host 'Loopback mode: iPhone cannot connect. Use -BindAddress YOUR_PRIVATE_IPV4 for your home LAN.' }
& $python -m backend.server
