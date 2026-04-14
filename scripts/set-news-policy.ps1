param(
    [bool]$Enabled = $true,
    [double]$MinConfidence = 0.55,
    [int]$HighImpactBlackoutMinutes = 45,
    [int]$MaxItems = 20,
    [string]$RssFeedUrl = "https://feeds.reuters.com/reuters/businessNews"
)

$projectRoot = Split-Path -Parent $PSScriptRoot
$policyPath = Join-Path $projectRoot "trading\config\news-policy.json"

if (-not (Test-Path -LiteralPath $policyPath -PathType Leaf)) {
    Write-Error "News policy file not found: $policyPath"
    exit 1
}

$policy = Get-Content -LiteralPath $policyPath -Raw | ConvertFrom-Json
$policy.enabled = $Enabled
$policy.min_confidence = $MinConfidence
$policy.high_impact_blackout_minutes = $HighImpactBlackoutMinutes
$policy.max_items = $MaxItems
$policy.rss_feed_url = $RssFeedUrl

$policy | ConvertTo-Json -Depth 20 | Set-Content -LiteralPath $policyPath -Encoding UTF8

Write-Host "News policy updated."
Write-Host ("Enabled: {0}" -f $Enabled)
Write-Host ("MinConfidence: {0}" -f $MinConfidence)
Write-Host ("BlackoutMinutes: {0}" -f $HighImpactBlackoutMinutes)
Write-Host ("RSS: {0}" -f $RssFeedUrl)
