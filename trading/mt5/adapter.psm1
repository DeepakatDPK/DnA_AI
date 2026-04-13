function Connect-Mt5Adapter {
    param(
        [ValidateSet("sim", "demo", "live")]
        [string]$Mode = "sim",
        [string]$TerminalPath = "",
        [string]$Login = "",
        [string]$Server = ""
    )

    return [PSCustomObject]@{
        mode = $Mode
        terminal_path = $TerminalPath
        login = $Login
        server = $Server
        connected_at = (Get-Date).ToString("s")
        connection_state = if ($Mode -eq "sim") { "simulated" } else { "pending_external_bridge" }
    }
}

function Get-Mt5MarketTick {
    param(
        [string]$Symbol = "XAUUSD",
        [string]$DataFile = ""
    )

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

Export-ModuleMember -Function Connect-Mt5Adapter, Get-Mt5MarketTick, Submit-Mt5Order
