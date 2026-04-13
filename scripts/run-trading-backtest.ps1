param(
    [string]$DataFile = "",
    [double]$InitialEquity = 0,
    [switch]$UpdateGate
)

$projectRoot = Split-Path -Parent $PSScriptRoot
if ([string]::IsNullOrWhiteSpace($DataFile)) {
    $DataFile = Join-Path $projectRoot "trading\data\XAUUSD_market.csv"
}

$coreModule = Join-Path $projectRoot "trading\engine\trading-core.psm1"
$strategyFile = Join-Path $projectRoot "trading\strategies\xauusd-signal.ps1"
$policyPath = Join-Path $projectRoot "trading\config\risk-policy.json"
$gatePath = Join-Path $projectRoot "trading\gates\gate-status.json"
$reportsDir = Join-Path $projectRoot "trading\audit\backtests"

if (-not (Test-Path -LiteralPath $coreModule -PathType Leaf)) { Write-Error "Missing core module: $coreModule"; exit 1 }
if (-not (Test-Path -LiteralPath $strategyFile -PathType Leaf)) { Write-Error "Missing strategy file: $strategyFile"; exit 1 }
if (-not (Test-Path -LiteralPath $DataFile -PathType Leaf)) { Write-Error "Data file not found: $DataFile"; exit 1 }
if (-not (Test-Path -LiteralPath $reportsDir -PathType Container)) { New-Item -ItemType Directory -Path $reportsDir -Force | Out-Null }

Import-Module $coreModule -Force -DisableNameChecking
. $strategyFile

$policy = Load-RiskPolicy -PolicyPath $policyPath
if ($InitialEquity -le 0) {
    $InitialEquity = [double]$policy.default_equity_usd
}

$data = Get-PriceSeriesFromCsv -CsvPath $DataFile -MaxRows 1000
$rows = @($data.rows)
$closes = @($data.closes)

if ($rows.Count -lt 30) {
    Write-Error "Need at least 30 data points for backtest."
    exit 1
}

$equity = $InitialEquity
$peakEquity = $equity
$maxDrawdownPct = 0.0
$positions = @()
$tradeReturns = @()
$trades = @()
$pointValue = 100.0

for ($i = 20; $i -lt $rows.Count; $i++) {
    $windowCloses = @($closes[0..$i])
    $signal = Get-XauUsdSignal -Closes $windowCloses -ShortWindow 5 -LongWindow 20
    $bar = $rows[$i]
    $close = [double]$bar.close
    $high = [double]$bar.high
    $low = [double]$bar.low

    if ($positions.Count -gt 0) {
        $position = $positions[0]
        $closed = $false
        $exitPrice = $null
        $exitReason = ""

        if ($position.side -eq "buy") {
            if ($low -le $position.stop_loss) {
                $exitPrice = $position.stop_loss
                $exitReason = "stop_loss"
                $closed = $true
            } elseif ($high -ge $position.take_profit) {
                $exitPrice = $position.take_profit
                $exitReason = "take_profit"
                $closed = $true
            } elseif ($signal.action -eq "sell") {
                $exitPrice = $close
                $exitReason = "signal_flip"
                $closed = $true
            }
        } else {
            if ($high -ge $position.stop_loss) {
                $exitPrice = $position.stop_loss
                $exitReason = "stop_loss"
                $closed = $true
            } elseif ($low -le $position.take_profit) {
                $exitPrice = $position.take_profit
                $exitReason = "take_profit"
                $closed = $true
            } elseif ($signal.action -eq "buy") {
                $exitPrice = $close
                $exitReason = "signal_flip"
                $closed = $true
            }
        }

        if ($closed) {
            $direction = if ($position.side -eq "buy") { 1 } else { -1 }
            $pnl = ($exitPrice - $position.entry_price) * $direction * $position.volume * $pointValue
            $prevEquity = $equity
            $equity = [Math]::Round($equity + $pnl, 4)

            if ($prevEquity -gt 0) {
                $tradeReturns += @($pnl / $prevEquity)
            }

            $trades += [PSCustomObject]@{
                entry_time = $position.entry_time
                exit_time = [string]$bar.timestamp
                side = $position.side
                entry_price = $position.entry_price
                exit_price = [Math]::Round($exitPrice, 3)
                volume = $position.volume
                pnl = [Math]::Round($pnl, 4)
                exit_reason = $exitReason
            }

            $positions = @()
        }
    }

    if ($positions.Count -eq 0 -and ($signal.action -eq "buy" -or $signal.action -eq "sell")) {
        $volume = Get-PositionSizeFromRisk -Equity $equity -RiskPct ([double]$policy.max_risk_per_trade_pct) -StopDistanceUsd ([double]$policy.sl_distance_usd)
        $entry = $close
        if ($signal.action -eq "buy") {
            $sl = $entry - [double]$policy.sl_distance_usd
            $tp = $entry + [double]$policy.tp_distance_usd
        } else {
            $sl = $entry + [double]$policy.sl_distance_usd
            $tp = $entry - [double]$policy.tp_distance_usd
        }

        $positions = @([PSCustomObject]@{
            side = $signal.action
            entry_time = [string]$bar.timestamp
            entry_price = [Math]::Round($entry, 3)
            stop_loss = [Math]::Round($sl, 3)
            take_profit = [Math]::Round($tp, 3)
            volume = $volume
        })
    }

    if ($equity -gt $peakEquity) {
        $peakEquity = $equity
    }
    if ($peakEquity -gt 0) {
        $dd = (($peakEquity - $equity) / $peakEquity) * 100.0
        if ($dd -gt $maxDrawdownPct) {
            $maxDrawdownPct = $dd
        }
    }
}

if ($positions.Count -gt 0) {
    $lastBar = $rows[$rows.Count - 1]
    $position = $positions[0]
    $direction = if ($position.side -eq "buy") { 1 } else { -1 }
    $exitPrice = [double]$lastBar.close
    $pnl = ($exitPrice - $position.entry_price) * $direction * $position.volume * $pointValue
    $prevEquity = $equity
    $equity = [Math]::Round($equity + $pnl, 4)
    if ($prevEquity -gt 0) {
        $tradeReturns += @($pnl / $prevEquity)
    }

    $trades += [PSCustomObject]@{
        entry_time = $position.entry_time
        exit_time = [string]$lastBar.timestamp
        side = $position.side
        entry_price = $position.entry_price
        exit_price = [Math]::Round($exitPrice, 3)
        volume = $position.volume
        pnl = [Math]::Round($pnl, 4)
        exit_reason = "final_close"
    }
}

$totalTrades = $trades.Count
$wins = @($trades | Where-Object { $_.pnl -gt 0 }).Count
$losses = @($trades | Where-Object { $_.pnl -le 0 }).Count
$winRate = if ($totalTrades -gt 0) { [Math]::Round(($wins / $totalTrades) * 100.0, 2) } else { 0.0 }
$netPnl = [Math]::Round($equity - $InitialEquity, 4)
$maxDrawdownPct = [Math]::Round($maxDrawdownPct, 4)

$sharpe = 0.0
if ($tradeReturns.Count -gt 1) {
    $avg = ($tradeReturns | Measure-Object -Average).Average
    $variance = 0.0
    foreach ($r in $tradeReturns) {
        $variance += [Math]::Pow(($r - $avg), 2)
    }
    $variance = $variance / ($tradeReturns.Count - 1)
    $std = [Math]::Sqrt($variance)
    if ($std -gt 0) {
        $sharpe = [Math]::Round(($avg / $std) * [Math]::Sqrt($tradeReturns.Count), 4)
    }
}

$pass = ($totalTrades -ge 3 -and $winRate -ge 35 -and $maxDrawdownPct -le ([double]$policy.max_daily_drawdown_pct * 3))

$timestamp = Get-Date -Format "yyyyMMdd-HHmmss"
$reportPath = Join-Path $reportsDir ("backtest-" + $timestamp + ".json")
$summaryPath = Join-Path $reportsDir ("backtest-" + $timestamp + ".md")

$report = [PSCustomObject]@{
    symbol = [string]$policy.symbol
    data_file = $DataFile
    initial_equity = $InitialEquity
    final_equity = $equity
    net_pnl = $netPnl
    total_trades = $totalTrades
    wins = $wins
    losses = $losses
    win_rate_pct = $winRate
    max_drawdown_pct = $maxDrawdownPct
    sharpe = $sharpe
    pass = $pass
    generated_at = (Get-Date).ToString("s")
    trades = $trades
}

$report | ConvertTo-Json -Depth 20 | Set-Content -LiteralPath $reportPath -Encoding UTF8

$md = @"
# XAUUSD Backtest Report

- Symbol: $($policy.symbol)
- Data File: $DataFile
- Generated At: $((Get-Date).ToString("s"))
- Pass Criteria: $(if ($pass) { "PASS" } else { "FAIL" })

## Metrics

- Initial Equity: $InitialEquity
- Final Equity: $equity
- Net PnL: $netPnl
- Total Trades: $totalTrades
- Win Rate (%): $winRate
- Max Drawdown (%): $maxDrawdownPct
- Sharpe (approx): $sharpe
"@

$md | Set-Content -LiteralPath $summaryPath -Encoding UTF8

if ($UpdateGate -and (Test-Path -LiteralPath $gatePath -PathType Leaf)) {
    $gateObj = Get-Content -LiteralPath $gatePath -Raw | ConvertFrom-Json
    foreach ($gate in @($gateObj.gates)) {
        if ([string]$gate.id -eq "Gate A") {
            $gate.status = if ($pass) { "passed" } else { "failed" }
            $gate.notes = if ($pass) { "Backtest criteria met." } else { "Backtest criteria not met." }
            $gate.evidence = $reportPath
            $gate.updated_at = (Get-Date).ToString("s")
        }
    }
    $gateObj | ConvertTo-Json -Depth 20 | Set-Content -LiteralPath $gatePath -Encoding UTF8
}

Write-Host "Backtest complete."
Write-Host ("Report: {0}" -f $reportPath)
Write-Host ("Summary: {0}" -f $summaryPath)
Write-Host ("Pass: {0}" -f $pass)
