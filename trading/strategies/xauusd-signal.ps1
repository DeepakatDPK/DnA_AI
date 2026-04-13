function Get-XauUsdSignal {
    param(
        [double[]]$Closes,
        [int]$ShortWindow = 5,
        [int]$LongWindow = 20
    )

    if (-not $Closes -or $Closes.Count -lt $LongWindow) {
        return [PSCustomObject]@{
            action = "hold"
            confidence = 0.0
            reason = "Insufficient data for long-window signal."
        }
    }

    $shortSeries = $Closes[($Closes.Count - $ShortWindow)..($Closes.Count - 1)]
    $longSeries = $Closes[($Closes.Count - $LongWindow)..($Closes.Count - 1)]

    $shortAvg = ($shortSeries | Measure-Object -Average).Average
    $longAvg = ($longSeries | Measure-Object -Average).Average

    $delta = $shortAvg - $longAvg
    $confidence = [Math]::Min([Math]::Abs($delta) / [Math]::Max([Math]::Abs($longAvg), 0.0001), 0.05)
    $confidence = [Math]::Round($confidence * 20, 4)

    if ($delta -gt 0.08) {
        return [PSCustomObject]@{
            action = "buy"
            confidence = $confidence
            reason = "Short MA crossed above long MA."
        }
    }
    if ($delta -lt -0.08) {
        return [PSCustomObject]@{
            action = "sell"
            confidence = $confidence
            reason = "Short MA crossed below long MA."
        }
    }

    return [PSCustomObject]@{
        action = "hold"
        confidence = $confidence
        reason = "No strong crossover signal."
    }
}
