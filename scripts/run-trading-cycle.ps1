param(
    [ValidateSet("sim", "demo", "live")]
    [string]$Mode = "sim",
    [string]$DataFile = "",
    [switch]$AllowLive,
    [switch]$UpdateGate,
    [switch]$ResetState,
    [switch]$DisableForecast,
    [ValidateSet("baseline", "tirex", "moirai")]
    [string]$ForecastProvider = ""
)

$projectRoot = Split-Path -Parent $PSScriptRoot
if ([string]::IsNullOrWhiteSpace($DataFile)) {
    $DataFile = Join-Path $projectRoot "trading\data\XAUUSD_market.csv"
}

$coreModule = Join-Path $projectRoot "trading\engine\trading-core.psm1"
$adapterModule = Join-Path $projectRoot "trading\mt5\adapter.psm1"
$strategyFile = Join-Path $projectRoot "trading\strategies\xauusd-signal.ps1"
$policyPath = Join-Path $projectRoot "trading\config\risk-policy.json"
$forecastPolicyPath = Join-Path $projectRoot "trading\config\forecast-policy.json"
$forecastScript = Join-Path $projectRoot "scripts\run-forecast-signal.ps1"
$stateFile = Join-Path $projectRoot "trading\audit\trading-state.json"
$auditFile = Join-Path $projectRoot "trading\audit\trade-execution.jsonl"
$gateFile = Join-Path $projectRoot "trading\gates\gate-status.json"

if (-not (Test-Path -LiteralPath $coreModule -PathType Leaf)) { Write-Error "Missing core module: $coreModule"; exit 1 }
if (-not (Test-Path -LiteralPath $adapterModule -PathType Leaf)) { Write-Error "Missing adapter module: $adapterModule"; exit 1 }
if (-not (Test-Path -LiteralPath $strategyFile -PathType Leaf)) { Write-Error "Missing strategy file: $strategyFile"; exit 1 }
if (-not (Test-Path -LiteralPath $DataFile -PathType Leaf)) { Write-Error "Data file not found: $DataFile"; exit 1 }
if (-not (Test-Path -LiteralPath $forecastScript -PathType Leaf)) { Write-Error "Missing forecast script: $forecastScript"; exit 1 }

Import-Module $coreModule -Force -DisableNameChecking
Import-Module $adapterModule -Force -DisableNameChecking
. $strategyFile

$policy = Load-RiskPolicy -PolicyPath $policyPath
$forecastPolicy = $null
if (Test-Path -LiteralPath $forecastPolicyPath -PathType Leaf) {
    try {
        $forecastPolicy = Get-Content -LiteralPath $forecastPolicyPath -Raw | ConvertFrom-Json
    } catch {
        $forecastPolicy = $null
    }
}

function Convert-ToSignal {
    param(
        [Parameter(Mandatory = $true)]
        [psobject]$Signal,
        [Parameter(Mandatory = $true)]
        [string]$Source
    )

    return [PSCustomObject]@{
        action = [string]$Signal.action
        confidence = [double]$Signal.confidence
        reason = [string]$Signal.reason
        source = $Source
    }
}

function New-HoldSignal {
    param(
        [string]$Reason,
        [string]$Source = "merged"
    )

    return [PSCustomObject]@{
        action = "hold"
        confidence = 0.0
        reason = $Reason
        source = $Source
    }
}

function Merge-TradeSignals {
    param(
        [Parameter(Mandatory = $true)]
        [psobject]$StrategySignal,
        [psobject]$ForecastSignal,
        [ValidateSet("forecast-priority", "strategy-priority", "consensus")]
        [string]$Mode = "forecast-priority",
        [double]$MinConfidence = 0.55,
        [double]$OverrideGap = 0.15
    )

    $strategyAction = [string]$StrategySignal.action
    $strategyConfidence = [double]$StrategySignal.confidence

    if (-not $ForecastSignal) {
        return $StrategySignal
    }

    $forecastAction = [string]$ForecastSignal.action
    $forecastConfidence = [double]$ForecastSignal.confidence

    switch ($Mode) {
        "strategy-priority" {
            if ($strategyAction -ne "hold") {
                return $StrategySignal
            }
            if ($forecastAction -ne "hold" -and $forecastConfidence -ge $MinConfidence) {
                return $ForecastSignal
            }
            return New-HoldSignal -Reason "Strategy-priority mode produced hold from both signals." -Source "merge"
        }
        "consensus" {
            if ($strategyAction -ne "hold" -and $strategyAction -eq $forecastAction) {
                return [PSCustomObject]@{
                    action = $strategyAction
                    confidence = [Math]::Round((($strategyConfidence + $forecastConfidence) / 2.0), 4)
                    reason = "Consensus between strategy and forecast."
                    source = "consensus"
                }
            }
            return New-HoldSignal -Reason "Consensus mode requires matching non-hold signals." -Source "consensus"
        }
        default {
            if ($forecastAction -ne "hold" -and $forecastConfidence -ge $MinConfidence) {
                if ($strategyAction -ne "hold" -and $strategyAction -ne $forecastAction) {
                    $gap = $forecastConfidence - $strategyConfidence
                    if ($gap -lt $OverrideGap) {
                        return New-HoldSignal -Reason "Forecast/strategy conflict without confidence gap override." -Source "merge"
                    }
                }
                return $ForecastSignal
            }
            if ($strategyAction -ne "hold") {
                return $StrategySignal
            }
            return New-HoldSignal -Reason "Forecast-priority mode returned hold after checks." -Source "merge"
        }
    }
}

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
$strategySignal = Convert-ToSignal -Signal (Get-XauUsdSignal -Closes @($data.closes)) -Source "strategy"
$tick = Get-Mt5MarketTick -Symbol ([string]$policy.symbol) -DataFile $DataFile

$forecastSignal = $null
$forecastContext = $null
$signal = $strategySignal

$forecastEnabled = $false
if (-not $DisableForecast -and $forecastPolicy -and $forecastPolicy.enabled -eq $true) {
    $forecastEnabled = $true
}

if ($forecastEnabled) {
    $provider = if ([string]::IsNullOrWhiteSpace($ForecastProvider)) { [string]$forecastPolicy.provider } else { $ForecastProvider }
    if ([string]::IsNullOrWhiteSpace($provider)) {
        $provider = "baseline"
    }

    $fallbackProvider = [string]$forecastPolicy.fallback_provider
    if ([string]::IsNullOrWhiteSpace($fallbackProvider)) {
        $fallbackProvider = "baseline"
    }

    $window = if ($forecastPolicy.window) { [int]$forecastPolicy.window } else { 64 }
    $predictionLength = if ($forecastPolicy.prediction_length) { [int]$forecastPolicy.prediction_length } else { 1 }

    try {
        $forecastRaw = & $forecastScript -DataFile $DataFile -Provider $provider -FallbackProvider $fallbackProvider -Window $window -PredictionLength $predictionLength -AsJson
        if (-not [string]::IsNullOrWhiteSpace($forecastRaw)) {
            $forecastContext = $forecastRaw | ConvertFrom-Json
            $forecastSignal = [PSCustomObject]@{
                action = [string]$forecastContext.action
                confidence = [double]$forecastContext.confidence
                reason = [string]$forecastContext.reason
                source = ("forecast:" + [string]$forecastContext.provider_used)
            }
        }
    } catch {
        $forecastContext = [PSCustomObject]@{
            available = $false
            action = "hold"
            confidence = 0.0
            reason = "Forecast adapter failed: $($_.Exception.Message)"
            provider_used = $provider
        }
        $forecastSignal = [PSCustomObject]@{
            action = "hold"
            confidence = 0.0
            reason = [string]$forecastContext.reason
            source = "forecast:error"
        }
    }

    $mergeMode = [string]$forecastPolicy.mode
    if ([string]::IsNullOrWhiteSpace($mergeMode)) {
        $mergeMode = "forecast-priority"
    }

    $mergeMinConfidence = if ($forecastPolicy.min_confidence) { [double]$forecastPolicy.min_confidence } else { 0.55 }
    $mergeGap = if ($forecastPolicy.override_confidence_gap) { [double]$forecastPolicy.override_confidence_gap } else { 0.15 }

    $signal = Merge-TradeSignals -StrategySignal $strategySignal -ForecastSignal $forecastSignal -Mode $mergeMode -MinConfidence $mergeMinConfidence -OverrideGap $mergeGap
}

$auditRecord = [PSCustomObject]@{
    timestamp = (Get-Date).ToString("s")
    symbol = [string]$policy.symbol
    mode = $Mode
    strategy_signal = $strategySignal
    forecast_signal = $forecastSignal
    forecast_context = $forecastContext
    signal = $signal
    tick = $tick
    risk = $null
    order = $null
    outcome = ""
    notes = ""
}

if ([string]$signal.action -eq "hold") {
    $auditRecord.outcome = "no-trade"
    $auditRecord.notes = "Signal returned hold. Source=$($signal.source); Reason=$($signal.reason)"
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
$auditRecord.notes = "Order submitted through MT5 adapter abstraction. SignalSource=$($signal.source)"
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
Write-Host ("Signal Source: {0}" -f $signal.source)
