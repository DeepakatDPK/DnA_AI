param(
    [string]$ConnectorName = "",
    [string]$InputPath = "",
    [string]$Url = "",
    [int]$MaxFiles = 20,
    [int]$MaxCharsPerItem = 2400,
    [switch]$Force,
    [switch]$RebuildIndexOnly
)

$projectRoot = Split-Path -Parent $PSScriptRoot
$registryFile = Join-Path $projectRoot "connectors\registry\connector-registry.json"
$ingestionDir = Join-Path $projectRoot "runtime\ingestion"
$itemsFile = Join-Path $ingestionDir "connector-items.jsonl"
$indexFile = Join-Path $ingestionDir "knowledge-index.json"

if (-not (Test-Path -LiteralPath $ingestionDir -PathType Container)) {
    New-Item -ItemType Directory -Path $ingestionDir -Force | Out-Null
}
if (-not (Test-Path -LiteralPath $itemsFile -PathType Leaf)) {
    New-Item -ItemType File -Path $itemsFile -Force | Out-Null
}

function Get-StringHash {
    param([string]$Text)

    $bytes = [System.Text.Encoding]::UTF8.GetBytes($Text)
    $sha = [System.Security.Cryptography.SHA256]::Create()
    try {
        $hashBytes = $sha.ComputeHash($bytes)
        return ([System.BitConverter]::ToString($hashBytes)).Replace("-", "").ToLowerInvariant()
    } finally {
        $sha.Dispose()
    }
}

function Parse-JsonLineFile {
    param([string]$Path)

    if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) {
        return @()
    }

    $result = @()
    foreach ($line in (Get-Content -LiteralPath $Path)) {
        if ([string]::IsNullOrWhiteSpace($line)) {
            continue
        }
        try {
            $result += @($line | ConvertFrom-Json)
        } catch {
            continue
        }
    }
    return $result
}

function Rebuild-KnowledgeIndex {
    param(
        [string]$SourceItemsFile,
        [string]$OutputIndexFile
    )

    $records = Parse-JsonLineFile -Path $SourceItemsFile
    $groups = @($records | Group-Object connector_name)

    $connectorRows = @()
    foreach ($group in $groups) {
        $sortedItems = @($group.Group | Sort-Object ingested_at -Descending)
        $latest = $null
        if ($sortedItems.Count -gt 0) {
            $latest = $sortedItems[0]
        }
        $sources = @($group.Group | ForEach-Object { [string]$_.source } | Sort-Object -Unique)
        $connectorRows += [PSCustomObject]@{
            connector_name = [string]$group.Name
            item_count = $group.Count
            last_ingested_at = if ($latest) { [string]$latest.ingested_at } else { "" }
            sources = $sources
        }
    }

    $indexObject = [PSCustomObject]@{
        generated_at = (Get-Date).ToString("s")
        total_items = @($records).Count
        connectors = @($connectorRows | Sort-Object connector_name)
    }

    $indexObject | ConvertTo-Json -Depth 20 | Set-Content -LiteralPath $OutputIndexFile -Encoding UTF8
    return $indexObject
}

if ($RebuildIndexOnly) {
    $rebuilt = Rebuild-KnowledgeIndex -SourceItemsFile $itemsFile -OutputIndexFile $indexFile
    Write-Host ("Knowledge index rebuilt. Total items: {0}" -f $rebuilt.total_items)
    exit 0
}

$connector = $null
if (-not [string]::IsNullOrWhiteSpace($ConnectorName)) {
    if (-not (Test-Path -LiteralPath $registryFile -PathType Leaf)) {
        Write-Error "Connector registry not found: $registryFile"
        exit 1
    }

    $registry = Get-Content -LiteralPath $registryFile -Raw | ConvertFrom-Json
    foreach ($item in @($registry.connectors)) {
        if ([string]$item.name -eq $ConnectorName) {
            $connector = $item
            break
        }
    }

    if (-not $connector) {
        Write-Error "Connector '$ConnectorName' not found in registry."
        exit 1
    }
    if (-not $Force -and $connector.enabled -ne $true) {
        Write-Error "Connector '$ConnectorName' is disabled. Use -Force to ingest anyway."
        exit 1
    }
}

$resolvedConnectorName = "manual"
$resolvedType = "filesystem"
$resolvedSource = ""
$resolvedTags = @("manual")

if ($connector) {
    $resolvedConnectorName = [string]$connector.name
    $resolvedType = [string]$connector.type
    $resolvedSource = [string]$connector.source
    $resolvedTags = @($connector.tags)
}

if (-not [string]::IsNullOrWhiteSpace($InputPath)) {
    $resolvedType = "filesystem"
    $resolvedSource = $InputPath
    if (-not $connector) {
        $resolvedConnectorName = "manual-filesystem"
    }
}
if (-not [string]::IsNullOrWhiteSpace($Url)) {
    $resolvedType = "url-feed"
    $resolvedSource = $Url
    if (-not $connector) {
        $resolvedConnectorName = "manual-url"
    }
}

if ([string]::IsNullOrWhiteSpace($resolvedSource)) {
    Write-Error "No ingestion source resolved. Provide -ConnectorName, -InputPath, or -Url."
    exit 1
}

$recordsToWrite = @()

if ($resolvedType -eq "filesystem") {
    if (-not (Test-Path -LiteralPath $resolvedSource)) {
        Write-Error "Input path not found: $resolvedSource"
        exit 1
    }

    $allowedExtensions = @(".md", ".txt", ".json", ".yml", ".yaml", ".ps1", ".csv")
    $candidateFiles = @()
    $item = Get-Item -LiteralPath $resolvedSource
    if ($item.PSIsContainer) {
        $candidateFiles = Get-ChildItem -Path $resolvedSource -Recurse -File |
            Where-Object { $allowedExtensions -contains $_.Extension.ToLowerInvariant() } |
            Sort-Object FullName |
            Select-Object -First $MaxFiles
    } else {
        $candidateFiles = @($item)
    }

    foreach ($file in $candidateFiles) {
        try {
            $raw = Get-Content -LiteralPath $file.FullName -Raw -ErrorAction Stop
        } catch {
            continue
        }
        if ([string]::IsNullOrWhiteSpace($raw)) {
            continue
        }
        $content = $raw.Trim()
        if ($content.Length -gt $MaxCharsPerItem) {
            $content = $content.Substring(0, $MaxCharsPerItem)
        }
        $recordsToWrite += [PSCustomObject]@{
            ingested_at = (Get-Date).ToString("s")
            connector_name = $resolvedConnectorName
            source = $file.FullName
            content = $content
            content_chars = $content.Length
            tags = @($resolvedTags)
            hash = Get-StringHash -Text $content
        }
    }
}
elseif ($resolvedType -eq "url-feed" -or $resolvedType -eq "api" -or $resolvedType -eq "webhook") {
    try {
        $resp = Invoke-WebRequest -Uri $resolvedSource -Method Get -TimeoutSec 30
        $raw = [string]$resp.Content
    } catch {
        Write-Error "Failed to fetch URL source: $resolvedSource. $($_.Exception.Message)"
        exit 1
    }

    if ([string]::IsNullOrWhiteSpace($raw)) {
        Write-Error "No content returned from URL source: $resolvedSource"
        exit 1
    }

    $content = $raw.Trim()
    if ($content.Length -gt $MaxCharsPerItem) {
        $content = $content.Substring(0, $MaxCharsPerItem)
    }

    $recordsToWrite += [PSCustomObject]@{
        ingested_at = (Get-Date).ToString("s")
        connector_name = $resolvedConnectorName
        source = $resolvedSource
        content = $content
        content_chars = $content.Length
        tags = @($resolvedTags)
        hash = Get-StringHash -Text $content
    }
}
else {
    Write-Error "Unsupported connector type: $resolvedType"
    exit 1
}

if (-not $recordsToWrite) {
    Write-Error "No records generated for ingestion."
    exit 1
}

foreach ($record in $recordsToWrite) {
    $record | ConvertTo-Json -Depth 10 -Compress | Add-Content -LiteralPath $itemsFile -Encoding UTF8
}

$indexObj = Rebuild-KnowledgeIndex -SourceItemsFile $itemsFile -OutputIndexFile $indexFile

Write-Host ("Ingestion complete: {0} record(s)." -f $recordsToWrite.Count)
Write-Host ("Connector: {0}" -f $resolvedConnectorName)
Write-Host ("Items file: {0}" -f $itemsFile)
Write-Host ("Knowledge index total items: {0}" -f $indexObj.total_items)
