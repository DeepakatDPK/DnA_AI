param(
    [int]$SampleTasks = 5,
    [switch]$IncludeTradingCheck,
    [ValidateSet("simulate", "local-server")]
    [string]$ExecutionMode = "simulate",
    [string]$ApiBaseUrl = "http://127.0.0.1:8080/v1",
    [string]$ModelAlias = "local-llm",
    [switch]$UseSingleModelAlias,
    [string]$OutputFile = ""
)

$projectRoot = Split-Path -Parent $PSScriptRoot
$runner = Join-Path $PSScriptRoot "run-multi-agent-task.ps1"
$jobsRoot = Join-Path $projectRoot "runtime\jobs"
$benchRoot = Join-Path $projectRoot "runtime\benchmarks"

if (-not (Test-Path -LiteralPath $benchRoot -PathType Container)) {
    New-Item -ItemType Directory -Path $benchRoot -Force | Out-Null
}
if ([string]::IsNullOrWhiteSpace($OutputFile)) {
    $OutputFile = Join-Path $benchRoot ("benchmark-" + (Get-Date -Format "yyyyMMdd-HHmmss") + ".json")
}

$taskPool = @(
    "Create a deterministic implementation plan for adding feature flags.",
    "Review a patch and list regression risks by severity.",
    "Propose test strategy for a PowerShell module refactor.",
    "Summarize memory optimization improvements for agent prompts.",
    "Design rollback-safe workflow for autonomous code repair.",
    "Assess tool routing policy for safety gaps and mitigations.",
    "Create checklist for documentation consistency and versioning."
)

if ($SampleTasks -lt 1) { $SampleTasks = 1 }
if ($SampleTasks -gt $taskPool.Count) { $SampleTasks = $taskPool.Count }

$selected = $taskPool | Select-Object -First $SampleTasks
$results = New-Object System.Collections.Generic.List[object]

foreach ($task in $selected) {
    $jobId = "bench-" + (Get-Date -Format "yyyyMMdd-HHmmss-fff")
    try {
        $runnerArgs = @{
            Task = $task
            Mode = $ExecutionMode
            JobId = $jobId
            EnableRepair = $true
            MaxRepairCycles = 2
            Persona = "balanced"
            ApiBaseUrl = $ApiBaseUrl
            ModelAlias = $ModelAlias
            UseSingleModelAlias = [bool]$UseSingleModelAlias
        }
        & $runner @runnerArgs | Out-Null
        $summaryPath = Join-Path (Join-Path $jobsRoot $jobId) "summary.json"
        $tokenReduction = 0
        $approved = $false
        if (Test-Path -LiteralPath $summaryPath -PathType Leaf) {
            $summary = Get-Content -LiteralPath $summaryPath -Raw | ConvertFrom-Json
            if ($summary.token_metrics -and $summary.token_metrics.reduction_pct -ne $null) {
                $tokenReduction = [double]$summary.token_metrics.reduction_pct
            }
            if ($summary.review_approved -ne $null) {
                $approved = [bool]$summary.review_approved
            }
        }
        $results.Add([PSCustomObject]@{
            job_id = $jobId
            task = $task
            status = "completed"
            review_approved = $approved
            token_reduction_pct = $tokenReduction
        })
    } catch {
        $results.Add([PSCustomObject]@{
            job_id = $jobId
            task = $task
            status = "failed"
            review_approved = $false
            token_reduction_pct = 0
            error = $_.Exception.Message
        })
    }
}

$tradingCheck = $null
if ($IncludeTradingCheck) {
    $statusScript = Join-Path $PSScriptRoot "get-trading-status.ps1"
    try {
        $statusOutput = & $statusScript -LastTrades 3 | Out-String
        $tradingCheck = [PSCustomObject]@{
            executed = $true
            output_snippet = ($statusOutput.Substring(0, [Math]::Min($statusOutput.Length, 1200)))
        }
    } catch {
        $tradingCheck = [PSCustomObject]@{
            executed = $false
            error = $_.Exception.Message
        }
    }
}

$completed = @($results | Where-Object { $_.status -eq "completed" }).Count
$approvedCount = @($results | Where-Object { $_.review_approved -eq $true }).Count
$avgReduction = 0.0
if ($completed -gt 0) {
    $avgMetric = @($results | Where-Object { $_.status -eq "completed" } | Measure-Object -Property token_reduction_pct -Average)
    if ($avgMetric -and $avgMetric[0].Average -ne $null) {
        $avgReduction = [Math]::Round([double]$avgMetric[0].Average, 2)
    }
}

$report = [PSCustomObject]@{
    generated_at = (Get-Date).ToString("s")
    execution_mode = $ExecutionMode
    api_base_url = $ApiBaseUrl
    model_alias = $ModelAlias
    use_single_model_alias = [bool]$UseSingleModelAlias
    sample_tasks = $SampleTasks
    completed = $completed
    review_approved = $approvedCount
    avg_token_reduction_pct = $avgReduction
    results = $results.ToArray()
    trading_check = $tradingCheck
}

$report | ConvertTo-Json -Depth 15 | Set-Content -LiteralPath $OutputFile -Encoding UTF8
Write-Host ("Benchmark report generated: {0}" -f $OutputFile)
Write-Host ("Completed: {0}/{1} | Approved: {2} | Avg token reduction: {3}%" -f $completed, $SampleTasks, $approvedCount, $avgReduction)
