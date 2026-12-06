param([switch]$Benchmark)
$ErrorActionPreference = 'Stop'
$repo = Split-Path $PSScriptRoot -Parent
Set-Location -LiteralPath $repo
if (-not (Test-Path -LiteralPath '.venv/Scripts/python.exe')) {
    py -3.11 -m venv .venv
    if ($LASTEXITCODE -ne 0) { throw 'Install Python 3.11 x64 from python.org, including the py launcher.' }
}
$python = Join-Path $repo '.venv/Scripts/python.exe'
$requirements = if ($Benchmark) { 'backend/requirements-dev.txt' } else { 'backend/requirements.txt' }
& $python -m pip install -r $requirements
if ($LASTEXITCODE -ne 0) { throw 'Dependency installation failed.' }
# Default: the benchmark-selected Masrawy and Egyptian-to-English models.
# --all additionally downloads NLLB and the comparison Marian model.
if ($Benchmark) { & $python -m backend.download_models --all }
else { & $python -m backend.download_models }
if ($LASTEXITCODE -ne 0) { throw 'Model download failed.' }
$config = Join-Path $repo 'backend/masri-config.json'
if (-not (Test-Path -LiteralPath $config)) {
    $random = New-Object byte[] 32
    $rng = [Security.Cryptography.RandomNumberGenerator]::Create()
    $rng.GetBytes($random); $rng.Dispose()
    @{ token = [Convert]::ToBase64String($random) } | ConvertTo-Json | Set-Content -Encoding utf8 -LiteralPath $config
}
Write-Host 'Setup complete. Run scripts/Start-Masri.ps1 to start your private backend.'
