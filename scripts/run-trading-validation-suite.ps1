param(
    [string]$DataFile = "",
    [switch]$DisableForecastForValidation = $true,
    [switch]$DisableNewsForValidation = $true
)

$projectRoot = Split-Path -Parent $PSScriptRoot
if ([string]::IsNullOrWhiteSpace($DataFile)) {
    $DataFile = Join-Path $projectRoot "trading\data\XAUUSD_market.csv"
}

$importScript = Join-Path $PSScriptRoot "import-market-data.ps1"
$backtestScript = Join-Path $PSScriptRoot "run-trading-backtest.ps1"
$cycleScript = Join-Path $PSScriptRoot "run-trading-cycle.ps1"
$statusScript = Join-Path $PSScriptRoot "get-trading-status.ps1"

if (-not (Test-Path -LiteralPath $DataFile -PathType Leaf)) {
    & $importScript -GenerateSample -OutputCsv $DataFile -Points 320
}

& $backtestScript -DataFile $DataFile -UpdateGate

$cycleSplat = @{}
if ($DisableForecastForValidation) {
    $cycleSplat.DisableForecast = $true
}
if ($DisableNewsForValidation) {
    $cycleSplat.DisableNews = $true
}

& $cycleScript -DataFile $DataFile -Mode sim -ResetState -UpdateGate @cycleSplat
& $cycleScript -DataFile $DataFile -Mode sim -UpdateGate @cycleSplat
& $cycleScript -DataFile $DataFile -Mode sim -UpdateGate @cycleSplat

& $cycleScript -DataFile $DataFile -Mode demo -UpdateGate @cycleSplat
& $cycleScript -DataFile $DataFile -Mode demo -UpdateGate @cycleSplat
& $cycleScript -DataFile $DataFile -Mode demo -UpdateGate @cycleSplat

& $statusScript -LastTrades 10

Write-Host "Trading validation suite completed."
