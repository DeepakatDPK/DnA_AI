param(
    [ValidateSet("demo", "live")]
    [string]$Mode = "demo",
    [string]$Symbol = "XAUUSD",
    [int]$IntervalSec = 3,
    [string]$Mt5TerminalPath = "",
    [string]$Mt5Login = "",
    [string]$Mt5Server = "",
    [string]$Mt5PasswordEnvVar = "DNA_MT5_AUTH"
)

$projectRoot = Split-Path -Parent $PSScriptRoot
$snapshotScript = Join-Path $projectRoot "scripts\get-live-trading-snapshot.ps1"
if (-not (Test-Path -LiteralPath $snapshotScript -PathType Leaf)) {
    Write-Error "Missing snapshot script: $snapshotScript"
    exit 1
}

if ($IntervalSec -lt 1) {
    $IntervalSec = 1
}

while ($true) {
    $raw = & $snapshotScript `
        -Mode $Mode `
        -Symbol $Symbol `
        -Mt5TerminalPath $Mt5TerminalPath `
        -Mt5Login $Mt5Login `
        -Mt5Server $Mt5Server `
        -Mt5PasswordEnvVar $Mt5PasswordEnvVar `
        -AsJson

    $obj = $null
    try {
        $obj = $raw | ConvertFrom-Json
    } catch {
        Clear-Host
        Write-Host "Failed to parse live snapshot JSON." -ForegroundColor Red
        Write-Host $raw
        Start-Sleep -Seconds $IntervalSec
        continue
    }

    Clear-Host
    Write-Host "DnA AI Live PnL Watch" -ForegroundColor Cyan
    Write-Host ("Time: {0}" -f (Get-Date).ToString("s"))
    Write-Host ("Mode: {0} | Symbol: {1}" -f $Mode, $Symbol)
    Write-Host ("Connection: {0}" -f [string]$obj.session.connection_state)
    Write-Host ""

    if (-not [bool]$obj.ok) {
        Write-Host "Live snapshot unavailable." -ForegroundColor Yellow
        if ($obj.snapshot -and $obj.snapshot.reason) {
            Write-Host ("Reason: {0}" -f [string]$obj.snapshot.reason)
        }
        Write-Host ("Retry in {0}s..." -f $IntervalSec)
        Start-Sleep -Seconds $IntervalSec
        continue
    }

    $snap = $obj.snapshot
    [PSCustomObject]@{
        balance = $snap.account.balance
        equity = $snap.account.equity
        floating_unrealized = $snap.pnl.floating_unrealized
        equity_minus_balance = $snap.pnl.equity_minus_balance
        open_positions = $snap.pnl.open_positions
        free_margin = $snap.account.free_margin
    } | Format-List

    $positions = @($snap.positions)
    if ($positions.Count -gt 0) {
        Write-Host "Open Positions:"
        $positions |
            Select-Object ticket, symbol, type, volume, price_open, sl, tp, profit |
            Format-Table -AutoSize
    } else {
        Write-Host "Open Positions: none"
    }

    Write-Host ("Refreshing in {0}s... (Ctrl+C to stop)" -f $IntervalSec) -ForegroundColor DarkGray
    Start-Sleep -Seconds $IntervalSec
}

