param(
    [string]$LlamaBin = (Join-Path (Split-Path -Parent $PSScriptRoot) "llama.cpp\bin"),
    [string]$ModelsDir = (Join-Path (Split-Path -Parent $PSScriptRoot) "Models")
)

if (-not (Test-Path -LiteralPath $LlamaBin)) {
    Write-Error "llama.cpp bin directory not found: $LlamaBin"
    exit 1
}

if (-not (Test-Path -LiteralPath $ModelsDir)) {
    Write-Error "Models directory not found: $ModelsDir"
    exit 1
}

if (-not ($env:Path -split ';' | Where-Object { $_ -eq $LlamaBin })) {
    $env:Path = "$LlamaBin;$env:Path"
}

$env:LLAMA_MODELS_DIR = $ModelsDir

Write-Host "Session environment configured."
Write-Host "Llama bin:   $LlamaBin"
Write-Host "Models dir:  $ModelsDir"
Write-Host "Path updated for current PowerShell session."
