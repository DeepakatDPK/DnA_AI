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
$jobsRoot = Join-Path $projectRoot "runtime\jobs"

if (-not (Test-Path -LiteralPath $contractsPath -PathType Leaf)) {
    Write-Error "Missing role contracts: $contractsPath"
    exit 1
}
if (-not (Test-Path -LiteralPath $jobsRoot -PathType Container)) {
    New-Item -ItemType Directory -Path $jobsRoot -Force | Out-Null
}

if ([string]::IsNullOrWhiteSpace($JobId)) {
    $JobId = "job-" + (Get-Date -Format "yyyyMMdd-HHmmss")
}

$jobDir = Join-Path $jobsRoot $JobId
if (Test-Path -LiteralPath $jobDir) {
    Write-Error "Job directory already exists: $jobDir"
    exit 1
}
New-Item -ItemType Directory -Path $jobDir | Out-Null

$contracts = Get-Content -LiteralPath $contractsPath -Raw | ConvertFrom-Json

function Build-RolePrompt {
    param(
        [string]$RoleId,
        [string]$TaskText,
        [string]$PlannerOutput,
        [string]$ExecutorOutput
    )

    switch ($RoleId) {
        "planner" {
            return @"
You are the planner role.
Task:
$TaskText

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
$($PromptText.Substring(0, [Math]::Min($PromptText.Length, 500)))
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

$timeline = New-Object System.Collections.Generic.List[object]

$plannerPrompt = Build-RolePrompt -RoleId "planner" -TaskText $Task -PlannerOutput "" -ExecutorOutput ""
$plannerOutput = Invoke-Role -RoleId "planner" -PromptText $plannerPrompt -ExecutionMode $Mode -BaseUrl $ApiBaseUrl -ModelName $ModelAlias
$plannerPath = Join-Path $jobDir "01-planner.md"
Set-Content -LiteralPath $plannerPath -Value $plannerOutput -Encoding UTF8
$timeline.Add([PSCustomObject]@{ role = "planner"; file = $plannerPath; mode = $Mode })

$executorPrompt = Build-RolePrompt -RoleId "executor" -TaskText $Task -PlannerOutput $plannerOutput -ExecutorOutput ""
$executorOutput = Invoke-Role -RoleId "executor" -PromptText $executorPrompt -ExecutionMode $Mode -BaseUrl $ApiBaseUrl -ModelName $ModelAlias
$executorPath = Join-Path $jobDir "02-executor.md"
Set-Content -LiteralPath $executorPath -Value $executorOutput -Encoding UTF8
$timeline.Add([PSCustomObject]@{ role = "executor"; file = $executorPath; mode = $Mode })

$reviewerPrompt = Build-RolePrompt -RoleId "reviewer" -TaskText $Task -PlannerOutput $plannerOutput -ExecutorOutput $executorOutput
$reviewerOutput = Invoke-Role -RoleId "reviewer" -PromptText $reviewerPrompt -ExecutionMode $Mode -BaseUrl $ApiBaseUrl -ModelName $ModelAlias
$reviewerPath = Join-Path $jobDir "03-reviewer.md"
Set-Content -LiteralPath $reviewerPath -Value $reviewerOutput -Encoding UTF8
$timeline.Add([PSCustomObject]@{ role = "reviewer"; file = $reviewerPath; mode = $Mode })

$summary = [PSCustomObject]@{
    job_id = $JobId
    task = $Task
    mode = $Mode
    created_at = (Get-Date).ToString("s")
    outputs = $timeline
}
$summaryPath = Join-Path $jobDir "summary.json"
$summary | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath $summaryPath -Encoding UTF8

Write-Host "Multi-agent run complete."
Write-Host "Job ID:   $JobId"
Write-Host "Job Path: $jobDir"
Write-Host "Planner:  $plannerPath"
Write-Host "Executor: $executorPath"
Write-Host "Reviewer: $reviewerPath"
Write-Host "Summary:  $summaryPath"
