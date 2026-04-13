param(
    [string]$DataFile = ""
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

& $cycleScript -DataFile $DataFile -Mode sim -ResetState -UpdateGate
& $cycleScript -DataFile $DataFile -Mode sim -UpdateGate
& $cycleScript -DataFile $DataFile -Mode sim -UpdateGate

& $cycleScript -DataFile $DataFile -Mode demo -UpdateGate
& $cycleScript -DataFile $DataFile -Mode demo -UpdateGate
& $cycleScript -DataFile $DataFile -Mode demo -UpdateGate

& $statusScript -LastTrades 10

Write-Host "Trading validation suite completed."
