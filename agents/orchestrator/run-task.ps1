param(
    [Parameter(Mandatory = $true)]
    [string]$Task,
    [ValidateSet("simulate", "local-server")]
    [string]$Mode = "simulate",
    [string]$ApiBaseUrl = "http://127.0.0.1:8080/v1",
    [string]$ModelAlias = "local-llm",
    [string]$JobId = ""
)

$projectRoot = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$contractsPath = Join-Path $projectRoot "agents\roles\role-contracts.json"
$skillsRoot = Join-Path $projectRoot "agents\skills"
$jobsRoot = Join-Path $projectRoot "runtime\jobs"
$memoryRoot = Join-Path $projectRoot "memory"
$toolRouter = Join-Path $projectRoot "scripts\invoke-tool-router.ps1"
$memoryModulePath = Join-Path $PSScriptRoot "memory.psm1"

if (-not (Test-Path -LiteralPath $contractsPath -PathType Leaf)) {
    Write-Error "Missing role contracts: $contractsPath"
    exit 1
}
if (-not (Test-Path -LiteralPath $memoryModulePath -PathType Leaf)) {
    Write-Error "Missing memory module: $memoryModulePath"
    exit 1
}
if (-not (Test-Path -LiteralPath $toolRouter -PathType Leaf)) {
    Write-Error "Missing tool router: $toolRouter"
    exit 1
}
if (-not (Test-Path -LiteralPath $jobsRoot -PathType Container)) {
    New-Item -ItemType Directory -Path $jobsRoot -Force | Out-Null
}

Import-Module $memoryModulePath -Force -DisableNameChecking
$memoryPaths = Ensure-MemoryStructure -MemoryRoot $memoryRoot

if ([string]::IsNullOrWhiteSpace($JobId)) {
    $JobId = "job-" + (Get-Date -Format "yyyyMMdd-HHmmss")
}

$jobDir = Join-Path $jobsRoot $JobId
if (Test-Path -LiteralPath $jobDir) {
    Write-Error "Job directory already exists: $jobDir"
    exit 1
}
New-Item -ItemType Directory -Path $jobDir | Out-Null

function Get-SkillSnippets {
    param(
        [string]$BaseSkillsDir,
        [int]$MaxSkills = 4
    )

    if (-not (Test-Path -LiteralPath $BaseSkillsDir -PathType Container)) {
        return ""
    }

    $skillFiles = Get-ChildItem -Path $BaseSkillsDir -Recurse -File -Filter SKILL.md |
        Sort-Object FullName |
        Select-Object -First $MaxSkills

    $snippets = @()
    foreach ($file in $skillFiles) {
        $raw = Get-Content -LiteralPath $file.FullName -Raw
        if ([string]::IsNullOrWhiteSpace($raw)) {
            continue
        }
        $compressed = Compress-TextBlock -Text $raw -MaxLines 8 -MaxChars 400
        $skillName = Split-Path -Leaf (Split-Path -Parent $file.FullName)
        $snippets += @"
Skill: $skillName
$compressed
"@
    }

    return ($snippets -join "`n`n")
}

function Build-RolePrompt {
    param(
        [string]$RoleId,
        [string]$TaskText,
        [string]$PlannerOutput,
        [string]$ExecutorOutput,
        [string]$MemoryContext,
        [string]$SkillContext,
        [string]$ToolContext
    )

    switch ($RoleId) {
        "planner" {
            return @"
You are the planner role.
Task:
$TaskText

Relevant Memory:
$MemoryContext

Active Skill Snippets:
$SkillContext

Tool Observations:
$ToolContext

Output strict sections:
- Scope
- Plan
- Risks
- Success Criteria
"@
        }
        "executor" {
            return @"
You are the executor role.
Task:
$TaskText

Planner Output:
$PlannerOutput

Relevant Memory:
$MemoryContext

Active Skill Snippets:
$SkillContext

Tool Observations:
$ToolContext

Output strict sections:
- Execution Steps
- Implementation Notes
- Validation Commands
- Rollback Notes
"@
        }
        "reviewer" {
            return @"
You are the reviewer role.
Task:
$TaskText

Planner Output:
$PlannerOutput

Executor Output:
$ExecutorOutput

Relevant Memory:
$MemoryContext

Tool Observations:
$ToolContext

Output strict sections:
- Findings
- Gaps
- Quality Verdict
- Next Actions
"@
        }
        default {
            return "Unsupported role."
        }
    }
}

function Invoke-Role {
    param(
        [string]$RoleId,
        [string]$PromptText,
        [string]$ExecutionMode,
        [string]$BaseUrl,
        [string]$ModelName
    )

    if ($ExecutionMode -eq "simulate") {
        return @"
[$RoleId][simulated]
This is a simulated role response for task:
$Task

Prompt summary:
$($PromptText.Substring(0, [Math]::Min($PromptText.Length, 520)))
"@
    }

    $uri = "$BaseUrl/chat/completions"
    $body = @{
        model = $ModelName
        messages = @(
            @{
                role = "user"
                content = $PromptText
            }
        )
        temperature = 0.2
    } | ConvertTo-Json -Depth 8

    try {
        $response = Invoke-RestMethod -Method Post -Uri $uri -ContentType "application/json" -Body $body -TimeoutSec 120
        $content = $response.choices[0].message.content
        if ([string]::IsNullOrWhiteSpace($content)) {
            throw "Empty response content."
        }
        return $content
    } catch {
        throw "Role '$RoleId' failed in local-server mode. Ensure llama-server is running on $BaseUrl with model alias '$ModelName'. Details: $($_.Exception.Message)"
    }
}

function Get-ToolObservations {
    param(
        [string]$TaskText,
        [string]$TaskIdentifier
    )

    try {
        $searchPayload = @{
            query = $TaskText
            top_k = 3
        } | ConvertTo-Json -Depth 5 -Compress
        $searchRaw = & $toolRouter -ToolName "browser.search" -TaskId $TaskIdentifier -JsonPayload $searchPayload
        $searchObj = $searchRaw | ConvertFrom-Json

        $links = @()
        if ($searchObj.result -and $searchObj.result.items) {
            $links = @($searchObj.result.items)
        }

        $lines = New-Object System.Collections.Generic.List[string]
        $maxLinks = [Math]::Min($links.Count, 3)
        for ($i = 0; $i -lt $maxLinks; $i++) {
            $item = $links[$i]
            $lines.Add("Result $($i + 1): $($item.title) | $($item.url)")
        }

        if ($links.Count -gt 0 -and $links[0].url) {
            $fetchPayload = @{
                url = [string]$links[0].url
            } | ConvertTo-Json -Depth 5 -Compress
            $fetchRaw = & $toolRouter -ToolName "browser.fetch-page" -TaskId $TaskIdentifier -JsonPayload $fetchPayload
            $fetchObj = $fetchRaw | ConvertFrom-Json
            if ($fetchObj.result -and $fetchObj.result.data -and $fetchObj.result.data.content) {
                $content = [string]$fetchObj.result.data.content
                if ($content.Length -gt 800) {
                    $content = $content.Substring(0, 800)
                }
                $lines.Add("Top page snippet: $content")
            }
        }

        $joined = ($lines -join "`n")
        return (Compress-TextBlock -Text $joined -MaxLines 10 -MaxChars 1000)
    } catch {
        return "Tool observation unavailable: $($_.Exception.Message)"
    }
}

$timeline = New-Object System.Collections.Generic.List[object]
$tokenMetrics = New-Object System.Collections.Generic.List[object]

$memoryContext = Get-RelevantMemoryContext -EpisodicFile $memoryPaths.EpisodicFile -TaskQuery $Task -TopK 3 -MaxChars 1400
$skillContext = Get-SkillSnippets -BaseSkillsDir $skillsRoot -MaxSkills 4
$toolContext = Get-ToolObservations -TaskText $Task -TaskIdentifier $JobId

$plannerPrompt = Build-RolePrompt -RoleId "planner" -TaskText $Task -PlannerOutput "" -ExecutorOutput "" -MemoryContext $memoryContext -SkillContext $skillContext -ToolContext $toolContext
$plannerOutput = Invoke-Role -RoleId "planner" -PromptText $plannerPrompt -ExecutionMode $Mode -BaseUrl $ApiBaseUrl -ModelName $ModelAlias
$plannerPath = Join-Path $jobDir "01-planner.md"
Set-Content -LiteralPath $plannerPath -Value $plannerOutput -Encoding UTF8
$timeline.Add([PSCustomObject]@{ role = "planner"; file = $plannerPath; mode = $Mode })

$plannerSummary = Compress-TextBlock -Text $plannerOutput -MaxLines 10 -MaxChars 700
$plannerSummaryPath = Join-Path $jobDir "10-checkpoint-planner-summary.md"
Set-Content -LiteralPath $plannerSummaryPath -Value $plannerSummary -Encoding UTF8

$plannerPromptNaiveTokens = Get-ApproxTokenCount -Text $plannerOutput
$plannerPromptCompressedTokens = Get-ApproxTokenCount -Text $plannerSummary
$plannerReductionPct = if ($plannerPromptNaiveTokens -gt 0) { [Math]::Round((($plannerPromptNaiveTokens - $plannerPromptCompressedTokens) / $plannerPromptNaiveTokens) * 100, 2) } else { 0 }
$tokenMetrics.Add([PSCustomObject]@{
    stage = "planner_summary"
    naive_tokens = $plannerPromptNaiveTokens
    optimized_tokens = $plannerPromptCompressedTokens
    reduction_pct = $plannerReductionPct
})

$executorPrompt = Build-RolePrompt -RoleId "executor" -TaskText $Task -PlannerOutput $plannerSummary -ExecutorOutput "" -MemoryContext $memoryContext -SkillContext $skillContext -ToolContext $toolContext
$executorOutput = Invoke-Role -RoleId "executor" -PromptText $executorPrompt -ExecutionMode $Mode -BaseUrl $ApiBaseUrl -ModelName $ModelAlias
$executorPath = Join-Path $jobDir "02-executor.md"
Set-Content -LiteralPath $executorPath -Value $executorOutput -Encoding UTF8
$timeline.Add([PSCustomObject]@{ role = "executor"; file = $executorPath; mode = $Mode })

$executorSummary = Compress-TextBlock -Text $executorOutput -MaxLines 10 -MaxChars 700
$executorSummaryPath = Join-Path $jobDir "20-checkpoint-executor-summary.md"
Set-Content -LiteralPath $executorSummaryPath -Value $executorSummary -Encoding UTF8

$reviewerPrompt = Build-RolePrompt -RoleId "reviewer" -TaskText $Task -PlannerOutput $plannerSummary -ExecutorOutput $executorSummary -MemoryContext $memoryContext -SkillContext $skillContext -ToolContext $toolContext
$reviewerOutput = Invoke-Role -RoleId "reviewer" -PromptText $reviewerPrompt -ExecutionMode $Mode -BaseUrl $ApiBaseUrl -ModelName $ModelAlias
$reviewerPath = Join-Path $jobDir "03-reviewer.md"
Set-Content -LiteralPath $reviewerPath -Value $reviewerOutput -Encoding UTF8
$timeline.Add([PSCustomObject]@{ role = "reviewer"; file = $reviewerPath; mode = $Mode })

$reviewerSummary = Compress-TextBlock -Text $reviewerOutput -MaxLines 10 -MaxChars 700
$reviewerSummaryPath = Join-Path $jobDir "30-checkpoint-reviewer-summary.md"
Set-Content -LiteralPath $reviewerSummaryPath -Value $reviewerSummary -Encoding UTF8

$entry = Add-EpisodicMemoryEntry `
    -EpisodicFile $memoryPaths.EpisodicFile `
    -Task $Task `
    -PlannerSummary $plannerSummary `
    -ExecutorSummary $executorSummary `
    -ReviewerSummary $reviewerSummary `
    -JobId $JobId
Update-RecentContext -RecentFile $memoryPaths.RecentFile -Entry $entry -MaxRecent 8

$rawContextForExecutor = @"
Task:
$Task

Planner output:
$plannerOutput
"@
$compressedContextForExecutor = @"
Task:
$Task

Planner summary:
$plannerSummary
"@

$rawContextForReviewer = @"
Task:
$Task

Planner output:
$plannerOutput

Executor output:
$executorOutput
"@
$compressedContextForReviewer = @"
Task:
$Task

Planner summary:
$plannerSummary

Executor summary:
$executorSummary
"@

$executorNaive = Get-ApproxTokenCount -Text $rawContextForExecutor
$executorOptimized = Get-ApproxTokenCount -Text $compressedContextForExecutor
$executorReduction = if ($executorNaive -gt 0) { [Math]::Round((($executorNaive - $executorOptimized) / $executorNaive) * 100, 2) } else { 0 }
$tokenMetrics.Add([PSCustomObject]@{
    stage = "executor_prompt"
    naive_tokens = $executorNaive
    optimized_tokens = $executorOptimized
    reduction_pct = $executorReduction
})

$reviewerNaive = Get-ApproxTokenCount -Text $rawContextForReviewer
$reviewerOptimized = Get-ApproxTokenCount -Text $compressedContextForReviewer
$reviewerReduction = if ($reviewerNaive -gt 0) { [Math]::Round((($reviewerNaive - $reviewerOptimized) / $reviewerNaive) * 100, 2) } else { 0 }
$tokenMetrics.Add([PSCustomObject]@{
    stage = "reviewer_prompt"
    naive_tokens = $reviewerNaive
    optimized_tokens = $reviewerOptimized
    reduction_pct = $reviewerReduction
})

$naiveTotal = ($tokenMetrics | Measure-Object -Property naive_tokens -Sum).Sum
$optimizedTotal = ($tokenMetrics | Measure-Object -Property optimized_tokens -Sum).Sum
$overallReduction = if ($naiveTotal -gt 0) { [Math]::Round((($naiveTotal - $optimizedTotal) / $naiveTotal) * 100, 2) } else { 0 }

$tokenReport = [PSCustomObject]@{
    naive_total_tokens = $naiveTotal
    optimized_total_tokens = $optimizedTotal
    reduction_pct = $overallReduction
    stages = $tokenMetrics
}
$tokenReportPath = Join-Path $jobDir "token-metrics.json"
$tokenReport | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath $tokenReportPath -Encoding UTF8

$summary = [PSCustomObject]@{
    job_id = $JobId
    task = $Task
    mode = $Mode
    created_at = (Get-Date).ToString("s")
    memory_context_chars = if ($memoryContext) { $memoryContext.Length } else { 0 }
    tool_context_chars = if ($toolContext) { $toolContext.Length } else { 0 }
    outputs = $timeline
    token_metrics = $tokenReport
}
$summaryPath = Join-Path $jobDir "summary.json"
$summary | ConvertTo-Json -Depth 10 | Set-Content -LiteralPath $summaryPath -Encoding UTF8

Write-Host "Multi-agent run complete."
Write-Host "Job ID:   $JobId"
Write-Host "Job Path: $jobDir"
Write-Host "Planner:  $plannerPath"
Write-Host "Executor: $executorPath"
Write-Host "Reviewer: $reviewerPath"
Write-Host "Summary:  $summaryPath"
Write-Host "Token reduction: $overallReduction% (naive: $naiveTotal, optimized: $optimizedTotal)"
