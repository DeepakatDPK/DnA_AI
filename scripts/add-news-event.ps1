param(
    [Parameter(Mandatory = $true)]
    [string]$Title,
    [string]$Source = "manual",
    [string]$Link = ""
)

$projectRoot = Split-Path -Parent $PSScriptRoot
$dataDir = Join-Path $projectRoot "trading\data"
$eventsFile = Join-Path $dataDir "news-events.jsonl"

if (-not (Test-Path -LiteralPath $dataDir -PathType Container)) {
    New-Item -ItemType Directory -Path $dataDir -Force | Out-Null
}
if (-not (Test-Path -LiteralPath $eventsFile -PathType Leaf)) {
    New-Item -ItemType File -Path $eventsFile -Force | Out-Null
}

$entry = [PSCustomObject]@{
    published_at = (Get-Date).ToString("s")
    title = $Title
    source = $Source
    link = $Link
}

Add-Content -LiteralPath $eventsFile -Value ($entry | ConvertTo-Json -Depth 8 -Compress) -Encoding UTF8
Write-Host ("News event appended: {0}" -f $Title)
