param(
    [Parameter(Mandatory = $true)]
    [string]$Query,
    [int]$TopK = 5,
    [int]$MaxSnippetChars = 260,
    [switch]$AsJson
)

$projectRoot = Split-Path -Parent $PSScriptRoot
$itemsFile = Join-Path $projectRoot "runtime\ingestion\connector-items.jsonl"

if (-not (Test-Path -LiteralPath $itemsFile -PathType Leaf)) {
    Write-Error "Ingestion items file not found: $itemsFile"
    exit 1
}

$records = @()
foreach ($line in (Get-Content -LiteralPath $itemsFile)) {
    if ([string]::IsNullOrWhiteSpace($line)) {
        continue
    }
    try {
        $records += @($line | ConvertFrom-Json)
    } catch {
        continue
    }
}

if (-not $records) {
    if ($AsJson) {
        [PSCustomObject]@{ query = $Query; total = 0; items = @() } | ConvertTo-Json -Depth 10
    } else {
        Write-Host "(no ingestion records)"
    }
    exit 0
}

$terms = @($Query.ToLowerInvariant().Split(' ', [System.StringSplitOptions]::RemoveEmptyEntries) | Select-Object -Unique)
if (-not $terms) {
    $terms = @($Query.ToLowerInvariant())
}

$scored = @()
foreach ($record in $records) {
    $content = [string]$record.content
    $source = [string]$record.source
    $haystack = ($content + " `n" + $source).ToLowerInvariant()

    $score = 0
    foreach ($term in $terms) {
        if ([string]::IsNullOrWhiteSpace($term)) {
            continue
        }
        $pattern = [regex]::Escape($term)
        $matches = [regex]::Matches($haystack, $pattern)
        if ($matches.Count -gt 0) {
            $score += $matches.Count
        }
    }

    if ($score -le 0) {
        continue
    }

    $snippet = $content.Trim()
    $snippet = $snippet -replace "\s+", " "
    if ($snippet.Length -gt $MaxSnippetChars) {
        $snippet = $snippet.Substring(0, $MaxSnippetChars)
    }

    $scored += [PSCustomObject]@{
        connector_name = [string]$record.connector_name
        source = $source
        score = $score
        ingested_at = [string]$record.ingested_at
        snippet = $snippet
    }
}

$top = @(
    $scored |
        Sort-Object -Property @{ Expression = "score"; Descending = $true }, @{ Expression = "ingested_at"; Descending = $true } |
        Select-Object -First $TopK
)

if ($AsJson) {
    [PSCustomObject]@{
        query = $Query
        total = $top.Count
        items = $top
    } | ConvertTo-Json -Depth 10
    exit 0
}

if (-not $top) {
    Write-Host "(no matches)"
    exit 0
}

$top |
    Select-Object @{Name="Connector";Expression={$_.connector_name}},
                  @{Name="Score";Expression={$_.score}},
                  @{Name="Source";Expression={$_.source}},
                  @{Name="Snippet";Expression={$_.snippet}} |
    Format-Table -AutoSize
