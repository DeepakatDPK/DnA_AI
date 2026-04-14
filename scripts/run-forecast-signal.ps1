param(
    [string]$DataFile = "",
    [ValidateSet("baseline", "tirex", "moirai")]
    [string]$Provider = "",
    [ValidateSet("baseline", "tirex", "moirai")]
    [string]$FallbackProvider = "baseline",
    [int]$Window = 64,
    [int]$PredictionLength = 1,
    [switch]$AsJson
)

$projectRoot = Split-Path -Parent $PSScriptRoot
if ([string]::IsNullOrWhiteSpace($DataFile)) {
    $DataFile = Join-Path $projectRoot "trading\data\XAUUSD_market.csv"
}

$policyPath = Join-Path $projectRoot "trading\config\forecast-policy.json"
$adapterPy = Join-Path $projectRoot "trading\forecast\forecast_adapter.py"

if (-not (Test-Path -LiteralPath $DataFile -PathType Leaf)) {
    Write-Error "Data file not found: $DataFile"
    exit 1
}
if (-not (Test-Path -LiteralPath $adapterPy -PathType Leaf)) {
    Write-Error "Forecast adapter missing: $adapterPy"
    exit 1
}

$policy = $null
if (Test-Path -LiteralPath $policyPath -PathType Leaf) {
    try {
        $policy = Get-Content -LiteralPath $policyPath -Raw | ConvertFrom-Json
    } catch {
        $policy = $null
    }
}

if ([string]::IsNullOrWhiteSpace($Provider)) {
    if ($policy -and $policy.provider) {
        $Provider = [string]$policy.provider
    } else {
        $Provider = "baseline"
    }
}

if ($policy -and $policy.window -and $Window -eq 64) {
    $Window = [int]$policy.window
}
if ($policy -and $policy.prediction_length -and $PredictionLength -eq 1) {
    $PredictionLength = [int]$policy.prediction_length
}
if ($policy -and $policy.fallback_provider -and $FallbackProvider -eq "baseline") {
    $FallbackProvider = [string]$policy.fallback_provider
}

function Invoke-Provider {
    param(
        [string]$SelectedProvider
    )

    $raw = & python $adapterPy --provider $SelectedProvider --data-file $DataFile --window $Window --prediction-length $PredictionLength
    if ([string]::IsNullOrWhiteSpace($raw)) {
        return $null
    }

    try {
        return ($raw | ConvertFrom-Json)
    } catch {
        return [PSCustomObject]@{
            available = $false
            provider = $SelectedProvider
            action = "hold"
            confidence = 0.0
            predicted_next_close = $null
            reason = "Failed to parse provider JSON output."
            raw = $raw
        }
    }
}

$result = Invoke-Provider -SelectedProvider $Provider
$providerUsed = $Provider

if (($null -eq $result) -or ($result.available -ne $true -and $FallbackProvider -ne $Provider)) {
    $fallback = Invoke-Provider -SelectedProvider $FallbackProvider
    if ($fallback) {
        $fallback | Add-Member -NotePropertyName "provider_requested" -NotePropertyValue $Provider -Force
        $fallback | Add-Member -NotePropertyName "provider_fallback" -NotePropertyValue $FallbackProvider -Force
        $result = $fallback
        $providerUsed = $FallbackProvider
    }
}

if (-not $result) {
    $result = [PSCustomObject]@{
        available = $false
        provider = $providerUsed
        action = "hold"
        confidence = 0.0
        predicted_next_close = $null
        reason = "No forecast output from provider or fallback."
        provider_requested = $Provider
        provider_fallback = $FallbackProvider
    }
}

if (-not $result.PSObject.Properties["provider_requested"]) {
    $result | Add-Member -NotePropertyName "provider_requested" -NotePropertyValue $Provider -Force
}
if (-not $result.PSObject.Properties["provider_fallback"]) {
    $result | Add-Member -NotePropertyName "provider_fallback" -NotePropertyValue $FallbackProvider -Force
}
if (-not $result.PSObject.Properties["provider_used"]) {
    $result | Add-Member -NotePropertyName "provider_used" -NotePropertyValue $providerUsed -Force
}

if ($AsJson) {
    $result | ConvertTo-Json -Depth 10
    exit 0
}

$result | Format-List
