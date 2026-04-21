param(
    [int]$LastTrades = 5,
    [switch]$IncludeLive,
    [ValidateSet("demo", "live")]
    [string]$LiveMode = "demo",
    [string]$Mt5TerminalPath = "",
    [string]$Mt5Login = "",
    [string]$Mt5Server = "",
    [string]$Mt5PasswordEnvVar = "DNA_MT5_AUTH"
)

$projectRoot = Split-Path -Parent $PSScriptRoot
$gatePath = Join-Path $projectRoot "trading\gates\gate-status.json"
$statePath = Join-Path $projectRoot "trading\audit\trading-state.json"
$auditPath = Join-Path $projectRoot "trading\audit\trade-execution.jsonl"

Write-Host "DnA AI Trading Status" -ForegroundColor Cyan
Write-Host ("Timestamp: {0}" -f (Get-Date).ToString("s"))
Write-Host ""

if (Test-Path -LiteralPath $gatePath -PathType Leaf) {
    $gateObj = Get-Content -LiteralPath $gatePath -Raw | ConvertFrom-Json
    Write-Host "Gate Status:"
    @($gateObj.gates) |
        Select-Object id, name, status, updated_at |
        Format-Table -AutoSize
}

if (Test-Path -LiteralPath $statePath -PathType Leaf) {
    $state = Get-Content -LiteralPath $statePath -Raw | ConvertFrom-Json
    Write-Host "Current State:"
    [PSCustomObject]@{
        equity = $state.equity
        open_positions = $state.open_positions
        drawdown_pct = $state.current_drawdown_pct
        successful_cycles = $state.successful_cycles
        successful_demo_cycles = $state.successful_demo_cycles
        total_orders = $state.total_orders
        updated_at = $state.updated_at
    } | Format-List
}

if (Test-Path -LiteralPath $auditPath -PathType Leaf) {
    $rows = @()
    foreach ($line in (Get-Content -LiteralPath $auditPath | Select-Object -Last $LastTrades)) {
        if ([string]::IsNullOrWhiteSpace($line)) { continue }
        try {
            $obj = $line | ConvertFrom-Json
            $rows += [PSCustomObject]@{
                timestamp = $obj.timestamp
                mode = $obj.mode
                persona = if ($obj.persona) { $obj.persona } else { "" }
                signal = $obj.signal.action
                signal_source = if ($obj.signal -and $obj.signal.source) { $obj.signal.source } else { "" }
                outcome = $obj.outcome
                order_id = if ($obj.order) { $obj.order.order_id } else { "" }
            }
        } catch {
            continue
        }
    }

    if ($rows) {
        Write-Host "Recent Trade Audit:"
        $rows | Format-Table -AutoSize
    }
}

if ($IncludeLive) {
    $liveScript = Join-Path $projectRoot "scripts\get-live-trading-snapshot.ps1"
    Write-Host ""
    Write-Host "Live Snapshot:"
    if (-not (Test-Path -LiteralPath $liveScript -PathType Leaf)) {
        Write-Host "Missing snapshot script." -ForegroundColor Yellow
    } else {
        & $liveScript `
            -Mode $LiveMode `
            -Symbol "XAUUSD" `
            -Mt5TerminalPath $Mt5TerminalPath `
            -Mt5Login $Mt5Login `
            -Mt5Server $Mt5Server `
            -Mt5PasswordEnvVar $Mt5PasswordEnvVar
    }
}

