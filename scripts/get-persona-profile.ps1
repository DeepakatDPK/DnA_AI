param()

$projectRoot = Split-Path -Parent $PSScriptRoot
$personaFile = Join-Path $projectRoot "runtime\config\persona-profile.json"

if (-not (Test-Path -LiteralPath $personaFile -PathType Leaf)) {
    [PSCustomObject]@{
        persona = "balanced"
        source = "default"
        settings = [PSCustomObject]@{
            risk_multiplier = 1.0
            veto_sensitivity = "medium"
            repair_aggressiveness = "medium"
        }
    } | ConvertTo-Json -Depth 10
    exit 0
}

Get-Content -LiteralPath $personaFile -Raw
