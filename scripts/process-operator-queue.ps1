param(
    [int]$MaxTasks = 3,
    [switch]$Force
)

$projectRoot = Split-Path -Parent $PSScriptRoot
$configDir = Join-Path $projectRoot "runtime\config"
$queueFile = Join-Path $configDir "operator-queue.json"
$modeFile = Join-Path $configDir "operator-mode.json"
$runner = Join-Path $PSScriptRoot "run-multi-agent-task.ps1"

function Save-QueueFile {
    param(
        [string]$Path,
        [object[]]$QueueItems
    )

    @{ items = @($QueueItems) } | ConvertTo-Json -Depth 20 | Set-Content -LiteralPath $Path -Encoding UTF8
}

if (-not (Test-Path -LiteralPath $queueFile -PathType Leaf)) {
    Write-Host "(queue file not found)"
    exit 0
}
if (-not (Test-Path -LiteralPath $runner -PathType Leaf)) {
    Write-Error "Missing runner script: $runner"
    exit 1
}

$mode = "interactive"
if (Test-Path -LiteralPath $modeFile -PathType Leaf) {
    try {
        $modeObj = Get-Content -LiteralPath $modeFile -Raw | ConvertFrom-Json
        if ($modeObj.mode) {
            $mode = [string]$modeObj.mode
        }
    } catch {
        $mode = "interactive"
    }
}

if (-not $Force -and $mode -ne "scheduled") {
    Write-Error "Operator mode is '$mode'. Queue processing requires scheduled mode or -Force."
    exit 1
}

$queueObject = Get-Content -LiteralPath $queueFile -Raw | ConvertFrom-Json
$items = @($queueObject.items)
if (-not $items) {
    Write-Host "(queue is empty)"
    exit 0
}

$processed = 0
foreach ($item in $items) {
    if ($processed -ge $MaxTasks) {
        break
    }
    if ($item.status -ne "queued") {
        continue
    }

    $item.status = "running"
    $safeQueueId = ([string]$item.queue_id) -replace "[^a-zA-Z0-9\-]", ""
    if ([string]::IsNullOrWhiteSpace($safeQueueId)) {
        $safeQueueId = "q" + (Get-Date -Format "yyyyMMddHHmmssfff")
    }
    $jobId = "job-" + $safeQueueId
    $item.run_job_id = $jobId
    Save-QueueFile -Path $queueFile -QueueItems $items

    try {
        & $runner `
            -Task $item.task `
            -Mode $item.execution_mode `
            -ApiBaseUrl $item.api_base_url `
            -ModelAlias $item.model_alias `
            -JobId $jobId `
            -EnableRepair:([bool]$item.enable_repair) `
            -MaxRepairCycles ([int]$item.max_repair_cycles) `
            -Persona ([string]$item.persona)
        $item.status = "completed"
        $item.completed_at = (Get-Date).ToString("s")
        $item.error = ""
    } catch {
        $item.status = "failed"
        $item.completed_at = (Get-Date).ToString("s")
        $item.error = $_.Exception.Message
    }

    $processed++
    Save-QueueFile -Path $queueFile -QueueItems $items
}

Save-QueueFile -Path $queueFile -QueueItems $items

Write-Host ("Processed queue items: {0}" -f $processed)
