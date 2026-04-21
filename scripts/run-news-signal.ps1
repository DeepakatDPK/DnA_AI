param(
    [string]$PolicyFile = "",
    [string]$EventsFile = "",
    [switch]$AsJson
)

$projectRoot = Split-Path -Parent $PSScriptRoot
$modulePath = Join-Path $projectRoot "trading\news\news-core.psm1"
if (-not (Test-Path -LiteralPath $modulePath -PathType Leaf)) {
    Write-Error "Missing news module: $modulePath"
    exit 1
}
Import-Module $modulePath -Force -DisableNameChecking

if ([string]::IsNullOrWhiteSpace($PolicyFile)) {
    $PolicyFile = Join-Path $projectRoot "trading\config\news-policy.json"
}
if ([string]::IsNullOrWhiteSpace($EventsFile)) {
    $EventsFile = Join-Path $projectRoot "trading\data\news-events.jsonl"
}

$policy = $null
if (Test-Path -LiteralPath $PolicyFile -PathType Leaf) {
    try {
        $policy = Get-Content -LiteralPath $PolicyFile -Raw | ConvertFrom-Json
    } catch {
        $policy = $null
    }
}

if (-not $policy) {
    $policy = [PSCustomObject]@{
        enabled = $false
        rss_feed_url = ""
        max_items = 20
        min_confidence = 0.55
        high_impact_blackout_minutes = 30
        x_enabled = $false
        x_query = '(gold OR xauusd OR "federal reserve" OR fomc) lang:en -is:retweet'
        x_max_items = 20
        x_bearer_token_env = "DNA_X_BEARER_TOKEN"
        bullish_terms = @("gold up", "safe haven demand", "fed cut", "geopolitical risk")
        bearish_terms = @("gold down", "hawkish fed", "yield surge", "dollar strength")
        high_impact_terms = @("cpi", "fomc", "nfp", "powell", "rate decision")
    }
}

# Backward compatibility for older policy files.
if (-not ($policy.PSObject.Properties.Name -contains "x_enabled")) {
    $policy | Add-Member -NotePropertyName x_enabled -NotePropertyValue $false
}
if (-not ($policy.PSObject.Properties.Name -contains "x_query")) {
    $policy | Add-Member -NotePropertyName x_query -NotePropertyValue '(gold OR xauusd OR "federal reserve" OR fomc) lang:en -is:retweet'
}
if (-not ($policy.PSObject.Properties.Name -contains "x_max_items")) {
    $policy | Add-Member -NotePropertyName x_max_items -NotePropertyValue 20
}
if (-not ($policy.PSObject.Properties.Name -contains "x_bearer_token_env")) {
    $policy | Add-Member -NotePropertyName x_bearer_token_env -NotePropertyValue "DNA_X_BEARER_TOKEN"
}

$events = @()
if (Test-Path -LiteralPath $EventsFile -PathType Leaf) {
    $events = @(Get-NewsEventsFromJsonl -Path $EventsFile -MaxItems ([int]$policy.max_items))
}

$rssItems = @()
if ($policy.rss_feed_url) {
    $rssItems = @(Get-RssNewsItems -FeedUrl ([string]$policy.rss_feed_url) -MaxItems ([int]$policy.max_items))
}

$xItems = @()
$xTokenPresent = $false
$xEnabled = ($policy.x_enabled -eq $true)
if ($xEnabled) {
    $xTokenEnv = [string]$policy.x_bearer_token_env
    if ([string]::IsNullOrWhiteSpace($xTokenEnv)) {
        $xTokenEnv = "DNA_X_BEARER_TOKEN"
    }

    $tokenVar = Get-Item -Path ("Env:" + $xTokenEnv) -ErrorAction SilentlyContinue
    $xToken = if ($tokenVar) { [string]$tokenVar.Value } else { "" }
    $xTokenPresent = -not [string]::IsNullOrWhiteSpace($xToken)

    if ($xTokenPresent -and -not [string]::IsNullOrWhiteSpace([string]$policy.x_query)) {
        $xItems = @(Get-XNewsItems -BearerToken $xToken -Query ([string]$policy.x_query) -MaxItems ([int]$policy.x_max_items))
    }
}

$allItems = @()
foreach ($e in $events) {
    $allItems += [PSCustomObject]@{
        title = [string]$e.title
        published_at = [string]$e.published_at
        source = if ($e.source) { [string]$e.source } else { "local-events" }
        link = if ($e.link) { [string]$e.link } else { "" }
    }
}
foreach ($r in $rssItems) {
    $allItems += [PSCustomObject]@{
        title = [string]$r.title
        published_at = [string]$r.published_at
        source = "rss"
        link = [string]$r.link
    }
}
foreach ($x in $xItems) {
    $allItems += [PSCustomObject]@{
        title = [string]$x.title
        published_at = [string]$x.published_at
        source = if ($x.source) { [string]$x.source } else { "x" }
        link = if ($x.link) { [string]$x.link } else { "" }
    }
}

$recentItems = @(
    $allItems |
    Sort-Object -Property @{
        Expression = {
            try { [datetime]$_.published_at } catch { [datetime]::MinValue }
        }
    } -Descending |
    Select-Object -First ([int]$policy.max_items)
)
$totalScore = 0
$highImpactDetected = $false
$directionVotes = @{
    bullish = 0
    bearish = 0
}
$latestHighImpactMinutes = 99999

foreach ($item in $recentItems) {
    $impact = Measure-NewsImpactScore `
        -Text ([string]$item.title) `
        -BullishTerms @($policy.bullish_terms) `
        -BearishTerms @($policy.bearish_terms) `
        -HighImpactTerms @($policy.high_impact_terms)

    $totalScore += [int]$impact.score
    if ($impact.direction -eq "bullish") { $directionVotes.bullish++ }
    if ($impact.direction -eq "bearish") { $directionVotes.bearish++ }

    if ($impact.high_impact) {
        $highImpactDetected = $true
        try {
            $eventTime = [datetime]$item.published_at
            $mins = [int]((Get-Date) - $eventTime).TotalMinutes
            if ($mins -lt $latestHighImpactMinutes) {
                $latestHighImpactMinutes = $mins
            }
        } catch {
            # Keep default if parse fails.
        }
    }
}

$direction = "neutral"
if ($directionVotes.bullish -gt $directionVotes.bearish) {
    $direction = "bullish"
} elseif ($directionVotes.bearish -gt $directionVotes.bullish) {
    $direction = "bearish"
}

$confidenceBase = [Math]::Min(0.95, [Math]::Max(0.35, [Math]::Abs($totalScore) / 8.0))
$confidence = [Math]::Round([double]$confidenceBase, 4)

$blackoutMins = [int]$policy.high_impact_blackout_minutes
$blackoutActive = $false
if ($highImpactDetected -and $latestHighImpactMinutes -le $blackoutMins) {
    $blackoutActive = $true
}

$action = "hold"
if ($direction -eq "bullish" -and $confidence -ge [double]$policy.min_confidence) {
    $action = "buy"
} elseif ($direction -eq "bearish" -and $confidence -ge [double]$policy.min_confidence) {
    $action = "sell"
}

$result = [PSCustomObject]@{
    available = [bool]$policy.enabled
    action = if ($policy.enabled) { $action } else { "hold" }
    confidence = if ($policy.enabled) { $confidence } else { 0.0 }
    direction = $direction
    total_score = $totalScore
    high_impact_detected = $highImpactDetected
    high_impact_blackout_active = $blackoutActive
    latest_high_impact_minutes = if ($latestHighImpactMinutes -eq 99999) { $null } else { $latestHighImpactMinutes }
    items_considered = $recentItems.Count
    source_summary = [PSCustomObject]@{
        local_events = $events.Count
        rss_items = $rssItems.Count
        x_posts = $xItems.Count
        x_enabled = $xEnabled
        x_token_present = $xTokenPresent
    }
    notes = if ($policy.enabled) {
        if ($xEnabled -and -not $xTokenPresent) {
            "News signal computed from local events + optional RSS. X fetch skipped (missing token env $($policy.x_bearer_token_env))."
        } else {
            "News signal computed from local events + optional RSS + optional X."
        }
    } else {
        "News policy disabled."
    }
}

if ($AsJson) {
    $result | ConvertTo-Json -Depth 10
    exit 0
}

$result | Format-List
