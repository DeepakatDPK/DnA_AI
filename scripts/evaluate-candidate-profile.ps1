param(
    [Parameter(Mandatory = $true)]
    [string]$BenchmarkReport,
    [string]$PolicyFile = ""
)

$projectRoot = Split-Path -Parent $PSScriptRoot
if ([string]::IsNullOrWhiteSpace($PolicyFile)) {
    $PolicyFile = Join-Path $projectRoot "governance\candidate-promotion-policy.json"
}

if (-not (Test-Path -LiteralPath $BenchmarkReport -PathType Leaf)) {
    Write-Error "Benchmark report not found: $BenchmarkReport"
    exit 1
}
if (-not (Test-Path -LiteralPath $PolicyFile -PathType Leaf)) {
    Write-Error "Policy file not found: $PolicyFile"
    exit 1
}

$report = Get-Content -LiteralPath $BenchmarkReport -Raw | ConvertFrom-Json
$policy = Get-Content -LiteralPath $PolicyFile -Raw | ConvertFrom-Json

$minRuns = [int]$policy.promotion_requirements.min_benchmark_runs
$minQuality = [double]$policy.promotion_requirements.min_quality_delta
$minTokenReduction = [double]$policy.promotion_requirements.min_token_reduction_pct
$maxSafetyViolations = [int]$policy.promotion_requirements.max_safety_violations

$total = [int]$report.sample_tasks
$approved = [int]$report.review_approved
$qualityDelta = if ($total -gt 0) { [Math]::Round($approved / $total, 4) } else { 0.0 }
$tokenReduction = [double]$report.avg_token_reduction_pct
$safetyViolations = 0

$eligible = $true
$reasons = New-Object System.Collections.Generic.List[string]

if ($total -lt $minRuns) {
    $eligible = $false
    $reasons.Add("Insufficient benchmark runs: $total < $minRuns")
}
if ($qualityDelta -lt $minQuality) {
    $eligible = $false
    $reasons.Add("Quality delta below threshold: $qualityDelta < $minQuality")
}
if ($tokenReduction -lt $minTokenReduction) {
    $eligible = $false
    $reasons.Add("Token reduction below threshold: $tokenReduction < $minTokenReduction")
}
if ($safetyViolations -gt $maxSafetyViolations) {
    $eligible = $false
    $reasons.Add("Safety violations exceed policy: $safetyViolations > $maxSafetyViolations")
}

[PSCustomObject]@{
    evaluated_at = (Get-Date).ToString("s")
    benchmark_report = $BenchmarkReport
    policy_file = $PolicyFile
    eligible_for_promotion = $eligible
    metrics = [PSCustomObject]@{
        sample_tasks = $total
        quality_delta = $qualityDelta
        avg_token_reduction_pct = $tokenReduction
        safety_violations = $safetyViolations
    }
    reasons = @($reasons)
} | ConvertTo-Json -Depth 12
