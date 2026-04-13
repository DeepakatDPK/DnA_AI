param(
    [Parameter(Mandatory = $true)]
    [string]$Task,
    [ValidateRange(1, 5)]
    [int]$Iterations = 2,
    [ValidateSet("simulate", "local-server")]
    [string]$Mode = "simulate",
    [string]$ApiBaseUrl = "http://127.0.0.1:8080/v1",
    [string]$ModelAlias = "local-llm"
)

$runnerScript = Join-Path $PSScriptRoot "run-multi-agent-task.ps1"
if (-not (Test-Path -LiteralPath $runnerScript -PathType Leaf)) {
    Write-Error "Missing runner script: $runnerScript"
    exit 1
}

$projectRoot = Split-Path -Parent $PSScriptRoot
$logsDir = Join-Path $projectRoot "runtime\logs"
if (-not (Test-Path -LiteralPath $logsDir -PathType Container)) {
    New-Item -ItemType Directory -Path $logsDir -Force | Out-Null
}

$sessionId = "openhands-lite-" + (Get-Date -Format "yyyyMMdd-HHmmss")
$results = @()
$lastReviewerSummary = ""

for ($i = 1; $i -le $Iterations; $i++) {
    $iterationTask = $Task
    if ($i -gt 1 -and -not [string]::IsNullOrWhiteSpace($lastReviewerSummary)) {
        $iterationTask = @"
$Task

Iteration refinement context from prior reviewer summary:
$lastReviewerSummary
"@
    }

    $jobId = "job-openhands-lite-" + (Get-Date -Format "yyyyMMdd-HHmmss") + "-" + $i
    & $runnerScript -Task $iterationTask -Mode $Mode -ApiBaseUrl $ApiBaseUrl -ModelAlias $ModelAlias -JobId $jobId

    $jobDir = Join-Path $projectRoot ("runtime\jobs\" + $jobId)
    $reviewerSummaryPath = Join-Path $jobDir "30-checkpoint-reviewer-summary.md"
    $tokenMetricsPath = Join-Path $jobDir "token-metrics.json"

    $tokenReduction = $null
    if (Test-Path -LiteralPath $tokenMetricsPath -PathType Leaf) {
        try {
            $metrics = Get-Content -LiteralPath $tokenMetricsPath -Raw | ConvertFrom-Json
            $tokenReduction = $metrics.reduction_pct
        } catch {
            $tokenReduction = $null
        }
    }

    if (Test-Path -LiteralPath $reviewerSummaryPath -PathType Leaf) {
        $lastReviewerSummary = Get-Content -LiteralPath $reviewerSummaryPath -Raw
        if ($lastReviewerSummary.Length -gt 900) {
            $lastReviewerSummary = $lastReviewerSummary.Substring(0, 900)
        }
    } else {
        $lastReviewerSummary = ""
    }

    $results += [PSCustomObject]@{
        iteration = $i
        job_id = $jobId
        token_reduction_pct = $tokenReduction
        reviewer_summary_chars = if ($lastReviewerSummary) { $lastReviewerSummary.Length } else { 0 }
    }

    $normalized = $lastReviewerSummary.ToLowerInvariant()
    if ($normalized.Contains("quality verdict") -and ($normalized.Contains("pass") -or $normalized.Contains("approved"))) {
        Write-Host ("Stopping early after iteration {0} based on reviewer signal." -f $i)
        break
    }
}

$sessionSummaryPath = Join-Path $logsDir ($sessionId + ".json")
[PSCustomObject]@{
    pattern = "openhands-lite-loop"
    session_id = $sessionId
    mode = $Mode
    task = $Task
    iterations_requested = $Iterations
    iterations_completed = @($results).Count
    runs = $results
    created_at = (Get-Date).ToString("s")
} | ConvertTo-Json -Depth 20 | Set-Content -LiteralPath $sessionSummaryPath -Encoding UTF8

Write-Host ("OpenHands-lite cycle complete: {0} iteration(s)." -f @($results).Count)
Write-Host ("Session summary: {0}" -f $sessionSummaryPath)
$results | Format-Table -AutoSize
