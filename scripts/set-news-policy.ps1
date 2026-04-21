param(
    [bool]$Enabled = $true,
    [double]$MinConfidence = 0.55,
    [int]$HighImpactBlackoutMinutes = 45,
    [int]$MaxItems = 20,
    [string]$RssFeedUrl = "https://feeds.reuters.com/reuters/businessNews",
    [Nullable[bool]]$XEnabled = $null,
    [string]$XQuery = "",
    [int]$XMaxItems = 20,
    [string]$XBearerTokenEnv = "DNA_X_BEARER_TOKEN"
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

if ($PSBoundParameters.ContainsKey("XEnabled") -and $null -ne $XEnabled) {
    $policy.x_enabled = [bool]$XEnabled
}
if ($PSBoundParameters.ContainsKey("XQuery") -and -not [string]::IsNullOrWhiteSpace($XQuery)) {
    $policy.x_query = $XQuery
}
if ($PSBoundParameters.ContainsKey("XMaxItems")) {
    $policy.x_max_items = $XMaxItems
}
if ($PSBoundParameters.ContainsKey("XBearerTokenEnv") -and -not [string]::IsNullOrWhiteSpace($XBearerTokenEnv)) {
    $policy.x_bearer_token_env = $XBearerTokenEnv
}

$policy | ConvertTo-Json -Depth 20 | Set-Content -LiteralPath $policyPath -Encoding UTF8

Write-Host "News policy updated."
Write-Host ("Enabled: {0}" -f $Enabled)
Write-Host ("MinConfidence: {0}" -f $MinConfidence)
Write-Host ("BlackoutMinutes: {0}" -f $HighImpactBlackoutMinutes)
Write-Host ("RSS: {0}" -f $RssFeedUrl)
Write-Host ("XEnabled: {0}" -f [bool]$policy.x_enabled)
Write-Host ("XQuery: {0}" -f [string]$policy.x_query)
Write-Host ("XMaxItems: {0}" -f [int]$policy.x_max_items)
Write-Host ("XBearerTokenEnv: {0}" -f [string]$policy.x_bearer_token_env)
