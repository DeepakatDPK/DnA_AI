param(
    [string]$ModelsDir = (Join-Path (Split-Path -Parent $PSScriptRoot) "Models")
)

if (-not (Test-Path -LiteralPath $ModelsDir)) {
    Write-Error "Models directory not found: $ModelsDir"
    exit 1
}

Get-ChildItem -Path $ModelsDir -Recurse -File -Filter *.gguf |
    Sort-Object FullName |
    Select-Object FullName, Length, LastWriteTime
