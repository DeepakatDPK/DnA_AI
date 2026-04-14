param(
    [bool]$Enabled = $true,
    [ValidateSet("baseline", "tirex", "moirai")]
    [string]$Provider = "baseline",
    [ValidateSet("baseline", "tirex", "moirai")]
    [string]$FallbackProvider = "baseline",
    [ValidateSet("forecast-priority", "strategy-priority", "consensus")]
    [string]$Mode = "forecast-priority",
    [double]$MinConfidence = 0.55,
    [double]$OverrideConfidenceGap = 0.15,
    [int]$Window = 64,
    [int]$PredictionLength = 1
)

$projectRoot = Split-Path -Parent $PSScriptRoot
$policyPath = Join-Path $projectRoot "trading\config\forecast-policy.json"

if (-not (Test-Path -LiteralPath $policyPath -PathType Leaf)) {
    Write-Error "Forecast policy file not found: $policyPath"
    exit 1
}

$policy = Get-Content -LiteralPath $policyPath -Raw | ConvertFrom-Json
$policy.enabled = $Enabled
$policy.provider = $Provider
$policy.fallback_provider = $FallbackProvider
$policy.mode = $Mode
$policy.min_confidence = $MinConfidence
$policy.override_confidence_gap = $OverrideConfidenceGap
$policy.window = $Window
$policy.prediction_length = $PredictionLength

$policy | ConvertTo-Json -Depth 20 | Set-Content -LiteralPath $policyPath -Encoding UTF8

Write-Host "Forecast policy updated."
Write-Host ("Enabled: {0}" -f $Enabled)
Write-Host ("Provider: {0} (fallback: {1})" -f $Provider, $FallbackProvider)
Write-Host ("Mode: {0}, MinConfidence: {1}, Window: {2}, PredLen: {3}" -f $Mode, $MinConfidence, $Window, $PredictionLength)
