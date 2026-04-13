param(
    [Parameter(Mandatory = $true)]
    [string]$Query,
    [int]$TopK = 5,
    [string]$TaskId = "browser-agent"
)

$router = Join-Path $PSScriptRoot "invoke-tool-router.ps1"
if (-not (Test-Path -LiteralPath $router -PathType Leaf)) {
    Write-Error "Missing tool router script: $router"
    exit 1
}

$payload = @{
    query = $Query
    top_k = $TopK
} | ConvertTo-Json -Depth 5 -Compress

$searchRaw = & $router -ToolName "browser.search" -TaskId $TaskId -JsonPayload $payload
$search = $searchRaw | ConvertFrom-Json

$firstUrl = $null
if ($search.result -and $search.result.items -and $search.result.items.Count -gt 0) {
    $firstUrl = $search.result.items[0].url
}

$pageResult = $null
if (-not [string]::IsNullOrWhiteSpace($firstUrl)) {
    $fetchPayload = @{
        url = $firstUrl
    } | ConvertTo-Json -Depth 5 -Compress
    $fetchRaw = & $router -ToolName "browser.fetch-page" -TaskId $TaskId -JsonPayload $fetchPayload
    $pageResult = $fetchRaw | ConvertFrom-Json
}

[PSCustomObject]@{
    query = $Query
    search = $search
    first_page = $pageResult
} | ConvertTo-Json -Depth 12
