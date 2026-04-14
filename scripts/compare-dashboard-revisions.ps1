param(
    [Parameter(Mandatory = $true)]
    [string]$BaselineTag,
    [Parameter(Mandatory = $true)]
    [string]$CandidateTag,
    [string]$AssetsDir = "documentation/assets/dashboard-revisions",
    [switch]$FailOnDiff,
    [switch]$AsJson
)

$ErrorActionPreference = "Stop"
$projectRoot = Split-Path -Parent $PSScriptRoot
$root = if ([System.IO.Path]::IsPathRooted($AssetsDir)) { $AssetsDir } else { Join-Path $projectRoot $AssetsDir }

if (-not (Test-Path -LiteralPath $root -PathType Container)) {
    throw "Assets directory not found: $root"
}

$pages = @("settings", "mission", "terminal")
$comparisons = @()

function Get-LatestForTag {
    param(
        [string]$Tag,
        [string]$Page,
        [string]$Dir
    )

    $pattern = "*-$Tag-$Page.png"
    return Get-ChildItem -Path $Dir -Filter $pattern -File | Sort-Object LastWriteTime -Descending | Select-Object -First 1
}

foreach ($page in $pages) {
    $baseFile = Get-LatestForTag -Tag $BaselineTag -Page $page -Dir $root
    $candFile = Get-LatestForTag -Tag $CandidateTag -Page $page -Dir $root

    $status = "missing"
    $same = $false
    $baselineHash = ""
    $candidateHash = ""

    if ($baseFile -and $candFile) {
        $baselineHash = (Get-FileHash -Algorithm SHA256 -LiteralPath $baseFile.FullName).Hash
        $candidateHash = (Get-FileHash -Algorithm SHA256 -LiteralPath $candFile.FullName).Hash
        $same = ($baselineHash -eq $candidateHash)
        $status = if ($same) { "unchanged" } else { "changed" }
    }

    $comparisons += [PSCustomObject]@{
        page = $page
        status = $status
        unchanged = $same
        baseline_file = if ($baseFile) { $baseFile.FullName } else { "" }
        candidate_file = if ($candFile) { $candFile.FullName } else { "" }
        baseline_hash = $baselineHash
        candidate_hash = $candidateHash
    }
}

$changed = @($comparisons | Where-Object { $_.status -eq "changed" }).Count
$missing = @($comparisons | Where-Object { $_.status -eq "missing" }).Count

$result = [PSCustomObject]@{
    generated_at = (Get-Date).ToString("s")
    baseline_tag = $BaselineTag
    candidate_tag = $CandidateTag
    changed_pages = $changed
    missing_pages = $missing
    comparisons = $comparisons
}

if ($AsJson) {
    $result | ConvertTo-Json -Depth 10
} else {
    Write-Host ("Dashboard revision compare: {0} -> {1}" -f $BaselineTag, $CandidateTag) -ForegroundColor Cyan
    foreach ($item in $comparisons) {
        Write-Host (" - {0}: {1}" -f $item.page, $item.status)
    }
}

if ($FailOnDiff -and ($changed -gt 0 -or $missing -gt 0)) {
    exit 1
}
