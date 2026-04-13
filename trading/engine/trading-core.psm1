function Load-RiskPolicy {
    param(
        [Parameter(Mandatory = $true)]
        [string]$PolicyPath
    )

    if (-not (Test-Path -LiteralPath $PolicyPath -PathType Leaf)) {
        throw "Risk policy file not found: $PolicyPath"
    }
    return (Get-Content -LiteralPath $PolicyPath -Raw | ConvertFrom-Json)
}

function Get-PriceSeriesFromCsv {
    param(
        [Parameter(Mandatory = $true)]
        [string]$CsvPath,
        [int]$MaxRows = 300
    )

    if (-not (Test-Path -LiteralPath $CsvPath -PathType Leaf)) {
        throw "Market data file not found: $CsvPath"
    }

    $rows = Import-Csv -LiteralPath $CsvPath
    if (-not $rows) {
        throw "No data rows found in market data file: $CsvPath"
    }

    if ($rows.Count -gt $MaxRows) {
        $rows = $rows[($rows.Count - $MaxRows)..($rows.Count - 1)]
    }

    $closes = @()
    foreach ($row in $rows) {
        try {
            $closes += @([double]$row.close)
        } catch {
            continue
        }
    }

    return [PSCustomObject]@{
        rows = $rows
        closes = $closes
    }
}

function Get-PositionSizeFromRisk {
    param(
        [double]$Equity,
        [double]$RiskPct,
        [double]$StopDistanceUsd
    )

    if ($Equity -le 0 -or $RiskPct -le 0 -or $StopDistanceUsd -le 0) {
        return 0.0
    }

    $riskUsd = $Equity * ($RiskPct / 100.0)
    $usdPerLotPerDollarMove = 100.0
    $volume = $riskUsd / ($StopDistanceUsd * $usdPerLotPerDollarMove)
    return [Math]::Max([Math]::Round($volume, 4), 0.01)
}

function Test-TradeRisk {
    param(
        [Parameter(Mandatory = $true)]
        [psobject]$Policy,
        [ValidateSet("sim", "demo", "live")]
        [string]$Mode,
        [double]$CurrentDrawdownPct,
        [int]$OpenPositions,
        [double]$PlannedRiskReward
    )

    $reasons = New-Object System.Collections.Generic.List[string]

    $allowedModes = @($Policy.allowed_execution_modes | ForEach-Object { [string]$_ })
    if (-not ($allowedModes -contains $Mode)) {
        $reasons.Add("Execution mode '$Mode' not allowed by policy.")
    }

    if ($CurrentDrawdownPct -gt [double]$Policy.max_daily_drawdown_pct) {
        $reasons.Add("Drawdown limit exceeded.")
    }

    if ($OpenPositions -ge [int]$Policy.max_open_positions) {
        $reasons.Add("Max open positions reached.")
    }

    if ($PlannedRiskReward -lt [double]$Policy.min_risk_reward_ratio) {
        $reasons.Add("Risk/reward below minimum policy threshold.")
    }

    $killSwitchRelative = [string]$Policy.kill_switch_file
    if (-not [string]::IsNullOrWhiteSpace($killSwitchRelative)) {
        $projectRoot = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
        $killSwitchPath = Join-Path $projectRoot $killSwitchRelative
        if (Test-Path -LiteralPath $killSwitchPath -PathType Leaf) {
            $reasons.Add("Kill switch file is active: $killSwitchPath")
        }
    }

    return [PSCustomObject]@{
        approved = ($reasons.Count -eq 0)
        reasons = @($reasons)
    }
}

function Write-TradeAudit {
    param(
        [Parameter(Mandatory = $true)]
        [string]$AuditFile,
        [Parameter(Mandatory = $true)]
        [psobject]$Record
    )

    $dir = Split-Path -Parent $AuditFile
    if (-not (Test-Path -LiteralPath $dir -PathType Container)) {
        New-Item -ItemType Directory -Path $dir -Force | Out-Null
    }

    $Record | ConvertTo-Json -Depth 20 -Compress | Add-Content -LiteralPath $AuditFile -Encoding UTF8
}

Export-ModuleMember -Function Load-RiskPolicy, Get-PriceSeriesFromCsv, Get-PositionSizeFromRisk, Test-TradeRisk, Write-TradeAudit
