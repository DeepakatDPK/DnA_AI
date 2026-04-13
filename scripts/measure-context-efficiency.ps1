param(
    [string]$JobId = "",
    [int]$RecentJobs = 5
)

$projectRoot = Split-Path -Parent $PSScriptRoot
$jobsRoot = Join-Path $projectRoot "runtime\jobs"

if (-not (Test-Path -LiteralPath $jobsRoot -PathType Container)) {
    Write-Error "Missing jobs directory: $jobsRoot"
    exit 1
}

if (-not [string]::IsNullOrWhiteSpace($JobId)) {
    $jobPath = Join-Path $jobsRoot $JobId
    $tokenMetricsPath = Join-Path $jobPath "token-metrics.json"
    if (-not (Test-Path -LiteralPath $tokenMetricsPath -PathType Leaf)) {
        Write-Error "Missing token metrics for job: $JobId"
        exit 1
    }
    Get-Content -LiteralPath $tokenMetricsPath -Raw
    exit 0
}

$metricFiles = Get-ChildItem -Path $jobsRoot -Recurse -File -Filter token-metrics.json |
    Sort-Object LastWriteTime -Descending |
    Select-Object -First $RecentJobs

if (-not $metricFiles) {
    Write-Host "(no token metric files found)"
    exit 0
}

$rows = @()
foreach ($file in $metricFiles) {
    try {
        $obj = Get-Content -LiteralPath $file.FullName -Raw | ConvertFrom-Json
        $jobName = Split-Path -Leaf (Split-Path -Parent $file.FullName)
        $rows += [PSCustomObject]@{
            JobId = $jobName
            NaiveTokens = $obj.naive_total_tokens
            OptimizedTokens = $obj.optimized_total_tokens
            ReductionPct = $obj.reduction_pct
        }
    } catch {
        continue
    }
}

if (-not $rows) {
    Write-Host "(unable to parse token metrics)"
    exit 0
}

$rows | Format-Table -AutoSize

$avgReduction = [Math]::Round((($rows | Measure-Object -Property ReductionPct -Average).Average), 2)
Write-Host ""
Write-Host "Average reduction across shown jobs: $avgReduction%"
