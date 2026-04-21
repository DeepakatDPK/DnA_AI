function Test-IsTruthyFlag {
    param(
        [string]$Value
    )

    if ([string]::IsNullOrWhiteSpace($Value)) {
        return $false
    }

    $v = $Value.Trim().ToLowerInvariant()
    return @("1", "true", "yes", "on") -contains $v
}

function Resolve-PythonCommand {
    if (-not [string]::IsNullOrWhiteSpace($env:DNA_MT5_PYTHON)) {
        return [string]$env:DNA_MT5_PYTHON
    }

    $py = Get-Command python -ErrorAction SilentlyContinue
    if ($py) {
        return "python"
    }

    $pyLauncher = Get-Command py -ErrorAction SilentlyContinue
    if ($pyLauncher) {
        return "py"
    }

    return ""
}

function Invoke-Mt5Bridge {
    param(
        [Parameter(Mandatory = $true)]
        [string]$Action,
        [hashtable]$Payload = @{}
    )

    if (-not (Test-IsTruthyFlag -Value ([string]$env:DNA_MT5_BRIDGE_ENABLED))) {
        return [PSCustomObject]@{
            ok = $false
            error = "MT5 bridge disabled. Set DNA_MT5_BRIDGE_ENABLED=1 to enable."
            bridge_enabled = $false
        }
    }

    $scriptPath = Join-Path $PSScriptRoot "mt5_bridge.py"
    if (-not (Test-Path -LiteralPath $scriptPath -PathType Leaf)) {
        return [PSCustomObject]@{
            ok = $false
            error = "MT5 bridge script not found: $scriptPath"
            bridge_enabled = $true
        }
    }

    $python = Resolve-PythonCommand
    if ([string]::IsNullOrWhiteSpace($python)) {
        return [PSCustomObject]@{
            ok = $false
            error = "Python runtime not found. Install Python 3 and/or set DNA_MT5_PYTHON."
            bridge_enabled = $true
        }
    }

    $args = @()
    if ($python -ieq "py") {
        $args += "-3"
    }
    $args += @($scriptPath, "--action", $Action)

    foreach ($k in @($Payload.Keys | Sort-Object)) {
        $v = $Payload[$k]
        if ($null -eq $v) {
            continue
        }
        $s = [string]$v
        if ([string]::IsNullOrWhiteSpace($s)) {
            continue
        }
        $args += @("--$k", $s)
    }

    $raw = & $python @args 2>&1
    $exitCode = $LASTEXITCODE
    $rawText = if ($raw -is [System.Array]) { ($raw | ForEach-Object { [string]$_ }) -join "`n" } else { [string]$raw }

    if ($exitCode -ne 0) {
        return [PSCustomObject]@{
            ok = $false
            error = "MT5 bridge execution failed with exit code $exitCode. Output: $rawText"
            bridge_enabled = $true
        }
    }

    if ([string]::IsNullOrWhiteSpace($rawText)) {
        return [PSCustomObject]@{
            ok = $false
            error = "MT5 bridge returned no output."
            bridge_enabled = $true
        }
    }

    try {
        return ($rawText | ConvertFrom-Json)
    } catch {
        return [PSCustomObject]@{
            ok = $false
            error = "MT5 bridge returned non-JSON output: $rawText"
            bridge_enabled = $true
        }
    }
}

function Connect-Mt5Adapter {
    param(
        [ValidateSet("sim", "demo", "live")]
        [string]$Mode = "sim",
        [string]$TerminalPath = "",
        [string]$Login = "",
        [string]$Server = "",
        [string]$PasswordEnvVar = "DNA_MT5_AUTH"
    )

    $bridge = $null
    if ($Mode -ne "sim") {
        $bridge = Invoke-Mt5Bridge -Action "health" -Payload @{
            terminal_path = $TerminalPath
            login = $Login
            server = $Server
            password_env = $PasswordEnvVar
        }
    }

    $bridgeAvailable = $false
    if ($bridge -and $bridge.PSObject.Properties["ok"] -and [bool]$bridge.ok) {
        $bridgeAvailable = $true
    }

    return [PSCustomObject]@{
        mode = $Mode
        terminal_path = $TerminalPath
        login = $Login
        server = $Server
        password_env = $PasswordEnvVar
        connected_at = (Get-Date).ToString("s")
        connection_state = if ($Mode -eq "sim") {
            "simulated"
        } elseif ($bridgeAvailable) {
            "connected_bridge"
        } else {
            "pending_external_bridge"
        }
        bridge_available = $bridgeAvailable
        bridge_health = $bridge
    }
}

function Get-Mt5MarketTick {
    param(
        [string]$Symbol = "XAUUSD",
        [string]$DataFile = "",
        [psobject]$Session = $null
    )

    if (
        $Session -and
        $Session.mode -ne "sim" -and
        $Session.PSObject.Properties["bridge_available"] -and
        [bool]$Session.bridge_available
    ) {
        $bridgeTick = Invoke-Mt5Bridge -Action "tick" -Payload @{
            symbol = $Symbol
            terminal_path = $Session.terminal_path
            login = $Session.login
            server = $Session.server
            password_env = $Session.password_env
        }

        if ($bridgeTick -and $bridgeTick.PSObject.Properties["ok"] -and [bool]$bridgeTick.ok -and $bridgeTick.tick) {
            return [PSCustomObject]@{
                symbol = if ($bridgeTick.tick.symbol) { [string]$bridgeTick.tick.symbol } else { $Symbol }
                bid = [double]$bridgeTick.tick.bid
                ask = [double]$bridgeTick.tick.ask
                timestamp = if ($bridgeTick.tick.timestamp) { [string]$bridgeTick.tick.timestamp } else { (Get-Date).ToString("s") }
                source = "mt5-bridge"
            }
        }
    }

    $price = 0.0
    if (-not [string]::IsNullOrWhiteSpace($DataFile) -and (Test-Path -LiteralPath $DataFile -PathType Leaf)) {
        try {
            $rows = Import-Csv -LiteralPath $DataFile
            if ($rows -and $rows.Count -gt 0) {
                $last = $rows[$rows.Count - 1]
                $closeValue = [double]$last.close
                $price = [Math]::Round($closeValue, 3)
            }
        } catch {
            $price = 0.0
        }
    }

    if ($price -le 0) {
        $price = [Math]::Round((3320 + (Get-Random -Minimum -200 -Maximum 200) / 10.0), 3)
    }

    return [PSCustomObject]@{
        symbol = $Symbol
        bid = $price
        ask = [Math]::Round($price + 0.2, 3)
        timestamp = (Get-Date).ToString("s")
        source = "simulated"
    }
}

function Submit-Mt5Order {
    param(
        [Parameter(Mandatory = $true)]
        [psobject]$Session,
        [string]$Symbol = "XAUUSD",
        [ValidateSet("buy", "sell")]
        [string]$Side,
        [double]$Volume,
        [double]$EntryPrice,
        [double]$StopLoss,
        [double]$TakeProfit,
        [switch]$AllowLive
    )

    if ($Session.mode -eq "live" -and -not $AllowLive) {
        throw "Live execution blocked. Use -AllowLive only after manual authorization."
    }

    if (
        $Session.mode -ne "sim" -and
        $Session.PSObject.Properties["bridge_available"] -and
        [bool]$Session.bridge_available
    ) {
        $bridgeOrder = Invoke-Mt5Bridge -Action "order" -Payload @{
            symbol = $Symbol
            side = $Side
            volume = [Math]::Round($Volume, 4)
            entry_price = [Math]::Round($EntryPrice, 3)
            stop_loss = [Math]::Round($StopLoss, 3)
            take_profit = [Math]::Round($TakeProfit, 3)
            allow_live = if ($AllowLive) { "1" } else { "0" }
            terminal_path = $Session.terminal_path
            login = $Session.login
            server = $Session.server
            password_env = $Session.password_env
        }

        if ($bridgeOrder -and $bridgeOrder.PSObject.Properties["ok"] -and [bool]$bridgeOrder.ok) {
            return [PSCustomObject]@{
                order_id = if ($bridgeOrder.order_id) { [string]$bridgeOrder.order_id } else { "ord-" + (Get-Date -Format "yyyyMMdd-HHmmss-fff") }
                mode = [string]$Session.mode
                symbol = $Symbol
                side = $Side
                volume = [Math]::Round($Volume, 4)
                entry_price = [Math]::Round($EntryPrice, 3)
                stop_loss = [Math]::Round($StopLoss, 3)
                take_profit = [Math]::Round($TakeProfit, 3)
                submitted_at = (Get-Date).ToString("s")
                status = if ($bridgeOrder.status) { [string]$bridgeOrder.status } else { "submitted-bridge" }
                bridge_result = $bridgeOrder
            }
        }
    }

    return [PSCustomObject]@{
        order_id = "ord-" + (Get-Date -Format "yyyyMMdd-HHmmss-fff")
        mode = [string]$Session.mode
        symbol = $Symbol
        side = $Side
        volume = [Math]::Round($Volume, 4)
        entry_price = [Math]::Round($EntryPrice, 3)
        stop_loss = [Math]::Round($StopLoss, 3)
        take_profit = [Math]::Round($TakeProfit, 3)
        submitted_at = (Get-Date).ToString("s")
        status = if ($Session.mode -eq "sim") { "filled-simulated" } else { "submitted-external" }
    }
}

function Get-Mt5LiveSnapshot {
    param(
        [Parameter(Mandatory = $true)]
        [psobject]$Session,
        [string]$Symbol = "XAUUSD"
    )

    if ($Session.mode -eq "sim") {
        return [PSCustomObject]@{
            available = $false
            reason = "Live snapshot unavailable in sim mode."
            mode = $Session.mode
            symbol = $Symbol
            timestamp = (Get-Date).ToString("s")
        }
    }

    if (-not ($Session.PSObject.Properties["bridge_available"] -and [bool]$Session.bridge_available)) {
        return [PSCustomObject]@{
            available = $false
            reason = "MT5 bridge unavailable. Configure DNA_MT5_BRIDGE_ENABLED=1 and MetaTrader5 runtime."
            mode = $Session.mode
            symbol = $Symbol
            timestamp = (Get-Date).ToString("s")
        }
    }

    $snap = Invoke-Mt5Bridge -Action "snapshot" -Payload @{
        symbol = $Symbol
        terminal_path = $Session.terminal_path
        login = $Session.login
        server = $Session.server
        password_env = $Session.password_env
    }

    if ($snap -and $snap.PSObject.Properties["ok"] -and [bool]$snap.ok) {
        return [PSCustomObject]@{
            available = $true
            mode = $Session.mode
            symbol = $Symbol
            timestamp = if ($snap.timestamp) { [string]$snap.timestamp } else { (Get-Date).ToString("s") }
            account = if ($snap.account) { $snap.account } else { [PSCustomObject]@{} }
            tick = if ($snap.tick) { $snap.tick } else { [PSCustomObject]@{} }
            positions = if ($snap.positions) { @($snap.positions) } else { @() }
            pnl = if ($snap.pnl) { $snap.pnl } else { [PSCustomObject]@{} }
        }
    }

    return [PSCustomObject]@{
        available = $false
        reason = if ($snap -and $snap.error) { [string]$snap.error } else { "Snapshot failed." }
        mode = $Session.mode
        symbol = $Symbol
        timestamp = (Get-Date).ToString("s")
        bridge_response = $snap
    }
}

Export-ModuleMember -Function Connect-Mt5Adapter, Get-Mt5MarketTick, Submit-Mt5Order, Get-Mt5LiveSnapshot

