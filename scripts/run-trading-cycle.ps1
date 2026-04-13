param(
    [ValidateSet("sim", "demo", "live")]
    [string]$Mode = "sim",
    [string]$DataFile = "",
    [switch]$AllowLive,
    [switch]$UpdateGate,
    [switch]$ResetState
)

$projectRoot = Split-Path -Parent $PSScriptRoot
if ([string]::IsNullOrWhiteSpace($DataFile)) {
    $DataFile = Join-Path $projectRoot "trading\data\XAUUSD_market.csv"
}

$coreModule = Join-Path $projectRoot "trading\engine\trading-core.psm1"
$adapterModule = Join-Path $projectRoot "trading\mt5\adapter.psm1"
$strategyFile = Join-Path $projectRoot "trading\strategies\xauusd-signal.ps1"
$policyPath = Join-Path $projectRoot "trading\config\risk-policy.json"
$stateFile = Join-Path $projectRoot "trading\audit\trading-state.json"
$auditFile = Join-Path $projectRoot "trading\audit\trade-execution.jsonl"
$gateFile = Join-Path $projectRoot "trading\gates\gate-status.json"

if (-not (Test-Path -LiteralPath $coreModule -PathType Leaf)) { Write-Error "Missing core module: $coreModule"; exit 1 }
if (-not (Test-Path -LiteralPath $adapterModule -PathType Leaf)) { Write-Error "Missing adapter module: $adapterModule"; exit 1 }
if (-not (Test-Path -LiteralPath $strategyFile -PathType Leaf)) { Write-Error "Missing strategy file: $strategyFile"; exit 1 }
if (-not (Test-Path -LiteralPath $DataFile -PathType Leaf)) { Write-Error "Data file not found: $DataFile"; exit 1 }

Import-Module $coreModule -Force -DisableNameChecking
Import-Module $adapterModule -Force -DisableNameChecking
. $strategyFile

$policy = Load-RiskPolicy -PolicyPath $policyPath

if ($ResetState -or -not (Test-Path -LiteralPath $stateFile -PathType Leaf)) {
    $initialState = [PSCustomObject]@{
        equity = [double]$policy.default_equity_usd
        peak_equity = [double]$policy.default_equity_usd
        open_positions = 0
        current_drawdown_pct = 0.0
        successful_cycles = 0
        successful_demo_cycles = 0
        total_orders = 0
        updated_at = (Get-Date).ToString("s")
    }
    $initialState | ConvertTo-Json -Depth 10 | Set-Content -LiteralPath $stateFile -Encoding UTF8
}

$state = Get-Content -LiteralPath $stateFile -Raw | ConvertFrom-Json
$data = Get-PriceSeriesFromCsv -CsvPath $DataFile -MaxRows 200
$signal = Get-XauUsdSignal -Closes @($data.closes)
$tick = Get-Mt5MarketTick -Symbol ([string]$policy.symbol) -DataFile $DataFile

$auditRecord = [PSCustomObject]@{
    timestamp = (Get-Date).ToString("s")
    symbol = [string]$policy.symbol
    mode = $Mode
    signal = $signal
    tick = $tick
    risk = $null
    order = $null
    outcome = ""
    notes = ""
}

if ([string]$signal.action -eq "hold") {
    $auditRecord.outcome = "no-trade"
    $auditRecord.notes = "Signal returned hold."
    Write-TradeAudit -AuditFile $auditFile -Record $auditRecord
    Write-Host "Trading cycle complete: no trade (hold signal)."
    exit 0
}

$plannedRR = [double]$policy.tp_distance_usd / [double]$policy.sl_distance_usd
$riskResult = Test-TradeRisk -Policy $policy -Mode $Mode -CurrentDrawdownPct ([double]$state.current_drawdown_pct) -OpenPositions ([int]$state.open_positions) -PlannedRiskReward $plannedRR
$auditRecord.risk = $riskResult

if (-not $riskResult.approved) {
    $auditRecord.outcome = "blocked"
    $auditRecord.notes = (@($riskResult.reasons) -join " | ")
    Write-TradeAudit -AuditFile $auditFile -Record $auditRecord
    Write-Host "Trading cycle blocked by risk policy."
    exit 1
}

$entryPrice = if ($signal.action -eq "buy") { [double]$tick.ask } else { [double]$tick.bid }
$stopLoss = if ($signal.action -eq "buy") { $entryPrice - [double]$policy.sl_distance_usd } else { $entryPrice + [double]$policy.sl_distance_usd }
$takeProfit = if ($signal.action -eq "buy") { $entryPrice + [double]$policy.tp_distance_usd } else { $entryPrice - [double]$policy.tp_distance_usd }
$volume = Get-PositionSizeFromRisk -Equity ([double]$state.equity) -RiskPct ([double]$policy.max_risk_per_trade_pct) -StopDistanceUsd ([double]$policy.sl_distance_usd)

$session = Connect-Mt5Adapter -Mode $Mode
$order = Submit-Mt5Order -Session $session -Symbol ([string]$policy.symbol) -Side ([string]$signal.action) -Volume $volume -EntryPrice $entryPrice -StopLoss $stopLoss -TakeProfit $takeProfit -AllowLive:$AllowLive

$auditRecord.order = $order
$auditRecord.outcome = "executed"
$auditRecord.notes = "Order submitted through MT5 adapter abstraction."
Write-TradeAudit -AuditFile $auditFile -Record $auditRecord

$state.open_positions = 0
$totalOrdersProp = $state.PSObject.Properties["total_orders"]
if ($null -eq $totalOrdersProp) {
    $state | Add-Member -NotePropertyName total_orders -NotePropertyValue 0
}
$state.total_orders = [int]$state.total_orders + 1
$state.successful_cycles = [int]$state.successful_cycles + 1
if ($Mode -eq "demo") {
    $state.successful_demo_cycles = [int]$state.successful_demo_cycles + 1
}
$state.updated_at = (Get-Date).ToString("s")
$state | ConvertTo-Json -Depth 10 | Set-Content -LiteralPath $stateFile -Encoding UTF8

if ($UpdateGate -and (Test-Path -LiteralPath $gateFile -PathType Leaf)) {
    $gateObj = Get-Content -LiteralPath $gateFile -Raw | ConvertFrom-Json
    foreach ($gate in @($gateObj.gates)) {
        if ([string]$gate.id -eq "Gate B" -and [int]$state.successful_cycles -ge 3) {
            $gate.status = "passed"
            $gate.notes = "Forward paper trading cycles reached policy minimum."
            $gate.evidence = $auditFile
            $gate.updated_at = (Get-Date).ToString("s")
        }
        if ([string]$gate.id -eq "Gate C" -and [int]$state.successful_demo_cycles -ge 3) {
            $gate.status = "passed"
            $gate.notes = "Demo mode cycles reached policy minimum."
            $gate.evidence = $auditFile
            $gate.updated_at = (Get-Date).ToString("s")
        }
    }
    $gateObj | ConvertTo-Json -Depth 20 | Set-Content -LiteralPath $gateFile -Encoding UTF8
}

Write-Host "Trading cycle complete."
Write-Host ("Order ID: {0}" -f $order.order_id)
Write-Host ("Mode: {0}" -f $Mode)
