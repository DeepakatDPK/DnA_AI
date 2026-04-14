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

$structuredEvidence = [PSCustomObject]@{
    query = $Query
    source_url = $firstUrl
    extracted_facts = @()
    risk_flags = @()
    confidence = 0.35
}

if ($pageResult -and $pageResult.result -and $pageResult.result.data -and $pageResult.result.data.content) {
    $content = [string]$pageResult.result.data.content
    $sentences = $content -split "(?<=[\\.!?])\\s+" | Where-Object { -not [string]::IsNullOrWhiteSpace($_) }
    $queryTerms = $Query.ToLowerInvariant() -split "[^a-z0-9]+" | Where-Object { $_.Length -ge 4 }
    $factList = New-Object System.Collections.Generic.List[string]

    foreach ($s in $sentences) {
        $line = ($s -replace "\\s+", " ").Trim()
        if ([string]::IsNullOrWhiteSpace($line)) { continue }
        $lower = $line.ToLowerInvariant()
        $matches = 0
        foreach ($term in $queryTerms) {
            if ($lower -like ("*" + $term + "*")) { $matches++ }
        }
        if ($matches -gt 0) {
            $factList.Add($line)
        }
        if ($factList.Count -ge 5) { break }
    }

    if ($factList.Count -eq 0) {
        $fallback = $sentences | Select-Object -First 3
        foreach ($f in $fallback) {
            $factList.Add((($f -replace "\\s+", " ").Trim()))
        }
    }

    $riskFlags = New-Object System.Collections.Generic.List[string]
    $riskTerms = @("unconfirmed", "rumor", "speculation", "breaking", "volatile")
    foreach ($term in $riskTerms) {
        if ($content.ToLowerInvariant() -like ("*" + $term + "*")) {
            $riskFlags.Add("contains:" + $term)
        }
    }

    $confidence = 0.45
    if ($factList.Count -ge 3) { $confidence += 0.15 }
    if ($riskFlags.Count -gt 0) { $confidence -= 0.10 }
    $confidence = [Math]::Round([Math]::Max(0.25, [Math]::Min(0.9, $confidence)), 2)

    $structuredEvidence = [PSCustomObject]@{
        query = $Query
        source_url = $firstUrl
        extracted_facts = @($factList)
        risk_flags = @($riskFlags)
        confidence = $confidence
    }
}

[PSCustomObject]@{
    query = $Query
    search = $search
    first_page = $pageResult
    structured_evidence = $structuredEvidence
} | ConvertTo-Json -Depth 12
