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

function Get-XNewsItems {
    param(
        [string]$BearerToken,
        [string]$Query,
        [int]$MaxItems = 20,
        [string]$ApiBaseUrl = "https://api.x.com/2"
    )

    if ([string]::IsNullOrWhiteSpace($BearerToken) -or [string]::IsNullOrWhiteSpace($Query)) {
        return @()
    }

    $max = [Math]::Min([Math]::Max($MaxItems, 10), 100)
    $encodedQuery = [System.Uri]::EscapeDataString($Query)
    $requestUrl = "{0}/tweets/search/recent?query={1}&max_results={2}&tweet.fields=created_at,lang,public_metrics&expansions=author_id&user.fields=username,name,verified" -f $ApiBaseUrl.TrimEnd('/'), $encodedQuery, $max

    try {
        $response = Invoke-RestMethod -Method Get -Uri $requestUrl -Headers @{
            Authorization = "Bearer $BearerToken"
        } -TimeoutSec 20

        if (-not $response -or -not $response.data) {
            return @()
        }

        $usersById = @{}
        if ($response.includes -and $response.includes.users) {
            foreach ($u in @($response.includes.users)) {
                $usersById[[string]$u.id] = $u
            }
        }

        $items = @()
        foreach ($post in @($response.data)) {
            $author = $null
            $aid = [string]$post.author_id
            if ($aid -and $usersById.ContainsKey($aid)) {
                $author = $usersById[$aid]
            }

            $items += [PSCustomObject]@{
                id = [string]$post.id
                title = [string]$post.text
                published_at = [string]$post.created_at
                link = if ($post.id) { "https://x.com/i/web/status/{0}" -f [string]$post.id } else { "" }
                author = if ($author -and $author.username) { [string]$author.username } else { "" }
                source = "x"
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

Export-ModuleMember -Function Get-RssNewsItems, Get-XNewsItems, Get-NewsEventsFromJsonl, Measure-NewsImpactScore
