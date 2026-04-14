function Get-RssNewsItems {
    param(
        [string]$FeedUrl,
        [int]$MaxItems = 20
    )

    if ([string]::IsNullOrWhiteSpace($FeedUrl)) {
        return @()
    }

    try {
        $xml = [xml](Invoke-WebRequest -Uri $FeedUrl -UseBasicParsing -TimeoutSec 15).Content
        $items = @()
        foreach ($item in @($xml.rss.channel.item | Select-Object -First $MaxItems)) {
            $items += [PSCustomObject]@{
                title = [string]$item.title
                published_at = [string]$item.pubDate
                link = [string]$item.link
            }
        }
        return $items
    } catch {
        return @()
    }
}

function Get-NewsEventsFromJsonl {
    param(
        [string]$Path,
        [int]$MaxItems = 40
    )

    if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) {
        return @()
    }

    $rows = @()
    foreach ($line in (Get-Content -LiteralPath $Path | Select-Object -Last $MaxItems)) {
        if ([string]::IsNullOrWhiteSpace($line)) {
            continue
        }
        try {
            $obj = $line | ConvertFrom-Json
            $rows += $obj
        } catch {
            continue
        }
    }
    return $rows
}

function Measure-NewsImpactScore {
    param(
        [string]$Text,
        [string[]]$BullishTerms,
        [string[]]$BearishTerms,
        [string[]]$HighImpactTerms
    )

    if ([string]::IsNullOrWhiteSpace($Text)) {
        return [PSCustomObject]@{
            score = 0
            direction = "neutral"
            high_impact = $false
        }
    }

    $t = $Text.ToLowerInvariant()
    $bull = 0
    $bear = 0
    foreach ($term in $BullishTerms) {
        if ($t -like ("*" + $term.ToLowerInvariant() + "*")) {
            $bull++
        }
    }
    foreach ($term in $BearishTerms) {
        if ($t -like ("*" + $term.ToLowerInvariant() + "*")) {
            $bear++
        }
    }

    $impact = $false
    foreach ($term in $HighImpactTerms) {
        if ($t -like ("*" + $term.ToLowerInvariant() + "*")) {
            $impact = $true
            break
        }
    }

    $score = $bull - $bear
    $direction = "neutral"
    if ($score -gt 0) {
        $direction = "bullish"
    } elseif ($score -lt 0) {
        $direction = "bearish"
    }

    return [PSCustomObject]@{
        score = $score
        direction = $direction
        high_impact = $impact
    }
}

Export-ModuleMember -Function Get-RssNewsItems, Get-NewsEventsFromJsonl, Measure-NewsImpactScore
