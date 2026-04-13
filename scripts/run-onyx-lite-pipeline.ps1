param(
    [Parameter(Mandatory = $true)]
    [string]$Task,
    [string]$RetrievalQuery = "",
    [ValidateSet("simulate", "local-server")]
    [string]$Mode = "simulate",
    [string]$ApiBaseUrl = "http://127.0.0.1:8080/v1",
    [string]$ModelAlias = "local-llm",
    [int]$TopK = 3
)

$queryScript = Join-Path $PSScriptRoot "query-ingestion-context.ps1"
$runnerScript = Join-Path $PSScriptRoot "run-multi-agent-task.ps1"

if (-not (Test-Path -LiteralPath $queryScript -PathType Leaf)) {
    Write-Error "Missing query script: $queryScript"
    exit 1
}
if (-not (Test-Path -LiteralPath $runnerScript -PathType Leaf)) {
    Write-Error "Missing runner script: $runnerScript"
    exit 1
}

if ([string]::IsNullOrWhiteSpace($RetrievalQuery)) {
    $RetrievalQuery = $Task
}

$searchObj = $null
try {
    $searchRaw = & $queryScript -Query $RetrievalQuery -TopK $TopK -AsJson
    if (-not [string]::IsNullOrWhiteSpace($searchRaw)) {
        $searchObj = $searchRaw | ConvertFrom-Json
    }
} catch {
    $searchObj = $null
}
if (-not $searchObj) {
    $searchObj = [PSCustomObject]@{
        query = $RetrievalQuery
        total = 0
        items = @()
    }
}

$contextLines = New-Object System.Collections.Generic.List[string]
foreach ($item in @($searchObj.items)) {
    $contextLines.Add(("- [{0}] {1}" -f [string]$item.connector_name, [string]$item.snippet))
}

if ($contextLines.Count -eq 0) {
    $contextLines.Add("- No connector context matches found.")
}

$contextBlock = $contextLines -join "`n"
$augmentedTask = @"
$Task

Connector Retrieval Context:
$contextBlock
"@

$jobId = "job-onyx-lite-" + (Get-Date -Format "yyyyMMdd-HHmmss-fff")

& $runnerScript -Task $augmentedTask -Mode $Mode -ApiBaseUrl $ApiBaseUrl -ModelAlias $ModelAlias -JobId $jobId

$projectRoot = Split-Path -Parent $PSScriptRoot
$jobDir = Join-Path $projectRoot ("runtime\jobs\" + $jobId)
$summaryPath = Join-Path $jobDir "onyx-lite-summary.json"

[PSCustomObject]@{
    pattern = "onyx-lite-rag"
    job_id = $jobId
    mode = $Mode
    retrieval_query = $RetrievalQuery
    retrieval_count = [int]$searchObj.total
    retrieval_items = @($searchObj.items)
    created_at = (Get-Date).ToString("s")
} | ConvertTo-Json -Depth 20 | Set-Content -LiteralPath $summaryPath -Encoding UTF8

Write-Host ("Onyx-lite pipeline complete. Job ID: {0}" -f $jobId)
Write-Host ("Pipeline summary: {0}" -f $summaryPath)
