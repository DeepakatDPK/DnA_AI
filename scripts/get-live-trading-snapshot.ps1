param(
    [ValidateSet("demo", "live")]
    [string]$Mode = "demo",
    [string]$Symbol = "XAUUSD",
    [string]$Mt5TerminalPath = "",
    [string]$Mt5Login = "",
    [string]$Mt5Server = "",
    [string]$Mt5PasswordEnvVar = "DNA_MT5_AUTH",
    [switch]$AsJson
)

$projectRoot = Split-Path -Parent $PSScriptRoot
$adapterModule = Join-Path $projectRoot "trading\mt5\adapter.psm1"
if (-not (Test-Path -LiteralPath $adapterModule -PathType Leaf)) {
    Write-Error "Missing MT5 adapter module: $adapterModule"
    exit 1
}

Import-Module $adapterModule -Force -DisableNameChecking

$session = Connect-Mt5Adapter -Mode $Mode -TerminalPath $Mt5TerminalPath -Login $Mt5Login -Server $Mt5Server -PasswordEnvVar $Mt5PasswordEnvVar
$snapshot = Get-Mt5LiveSnapshot -Session $session -Symbol $Symbol

$result = [PSCustomObject]@{
    ok = [bool]$snapshot.available
    mode = $Mode
    symbol = $Symbol
    session = [PSCustomObject]@{
        connection_state = if ($session.connection_state) { [string]$session.connection_state } else { "" }
        bridge_available = if ($session.bridge_available) { [bool]$session.bridge_available } else { $false }
    }
    snapshot = $snapshot
    generated_at = (Get-Date).ToString("s")
}

if ($AsJson) {
    $result | ConvertTo-Json -Depth 25
    exit 0
}

if (-not $result.ok) {
    Write-Host "Live snapshot unavailable." -ForegroundColor Yellow
    Write-Host ("Reason: {0}" -f [string]$snapshot.reason)
    Write-Host ("Connection: {0}" -f [string]$result.session.connection_state)
    exit 0
}

Write-Host "DnA AI Live Trading Snapshot" -ForegroundColor Cyan
Write-Host ("Timestamp: {0}" -f [string]$snapshot.timestamp)
Write-Host ("Mode: {0}" -f $Mode)
Write-Host ("Symbol: {0}" -f $Symbol)
Write-Host ""

if ($snapshot.account) {
    [PSCustomObject]@{
        login = $snapshot.account.login
        server = $snapshot.account.server
        currency = $snapshot.account.currency
        balance = $snapshot.account.balance
        equity = $snapshot.account.equity
        margin = $snapshot.account.margin
        free_margin = $snapshot.account.free_margin
    } | Format-List
}

if ($snapshot.pnl) {
    Write-Host "PnL Summary:"
    [PSCustomObject]@{
        floating_unrealized = $snapshot.pnl.floating_unrealized
        equity_minus_balance = $snapshot.pnl.equity_minus_balance
        open_positions = $snapshot.pnl.open_positions
    } | Format-List
}

$positions = @($snapshot.positions)
if ($positions.Count -gt 0) {
    Write-Host "Open Positions:"
    $positions |
        Select-Object ticket, symbol, type, volume, price_open, sl, tp, profit |
        Format-Table -AutoSize
} else {
    Write-Host "Open Positions: none"
}

