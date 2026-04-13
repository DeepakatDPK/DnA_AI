param(
    [ValidateSet("interactive", "supervised", "scheduled")]
    [string]$Mode
)

$projectRoot = Split-Path -Parent $PSScriptRoot
$configDir = Join-Path $projectRoot "runtime\config"
$modeFile = Join-Path $configDir "operator-mode.json"

if (-not (Test-Path -LiteralPath $configDir -PathType Container)) {
    New-Item -ItemType Directory -Path $configDir -Force | Out-Null
}

if ([string]::IsNullOrWhiteSpace($Mode)) {
    if (Test-Path -LiteralPath $modeFile -PathType Leaf) {
        Get-Content -LiteralPath $modeFile -Raw
        exit 0
    }
    $Mode = "interactive"
}

[PSCustomObject]@{
    mode = $Mode
    updated_at = (Get-Date).ToString("s")
    updated_by = $env:USERNAME
} | ConvertTo-Json -Depth 5 | Set-Content -LiteralPath $modeFile -Encoding UTF8

Write-Host "Operator mode set to '$Mode'."
