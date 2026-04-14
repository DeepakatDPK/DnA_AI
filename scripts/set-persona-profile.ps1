param(
    [ValidateSet("conservative", "balanced", "aggressive")]
    [string]$Persona = "balanced"
)

$projectRoot = Split-Path -Parent $PSScriptRoot
$configDir = Join-Path $projectRoot "runtime\config"
$personaFile = Join-Path $configDir "persona-profile.json"
$policyPath = Join-Path $projectRoot "agents\orchestrator\multi-model-neural-mesh-policy.json"

if (-not (Test-Path -LiteralPath $configDir -PathType Container)) {
    New-Item -ItemType Directory -Path $configDir -Force | Out-Null
}

$settings = [PSCustomObject]@{
    risk_multiplier = 1.0
    veto_sensitivity = "medium"
    repair_aggressiveness = "medium"
}

if (Test-Path -LiteralPath $policyPath -PathType Leaf) {
    try {
        $policy = Get-Content -LiteralPath $policyPath -Raw | ConvertFrom-Json
        if ($policy.personas -and $policy.personas.$Persona) {
            $settings = $policy.personas.$Persona
        }
    } catch {
        # Keep defaults.
    }
}

[PSCustomObject]@{
    persona = $Persona
    settings = $settings
    updated_at = (Get-Date).ToString("s")
    updated_by = $env:USERNAME
} | ConvertTo-Json -Depth 10 | Set-Content -LiteralPath $personaFile -Encoding UTF8

Write-Host ("Persona profile set to '{0}'." -f $Persona)
Write-Host ("Risk multiplier: {0}" -f $settings.risk_multiplier)
Write-Host ("Veto sensitivity: {0}" -f $settings.veto_sensitivity)
Write-Host ("Repair aggressiveness: {0}" -f $settings.repair_aggressiveness)
