param(
    [int]$MaxEvents = 3,
    [ValidateSet("simulate", "local-server")]
    [string]$ExecutionMode = "simulate",
    [string]$ApiBaseUrl = "http://127.0.0.1:8080/v1",
    [string]$ModelAlias = "local-llm",
    [switch]$Force
)

$projectRoot = Split-Path -Parent $PSScriptRoot
$eventsDir = Join-Path $projectRoot "runtime\events"
$queuePath = Join-Path $eventsDir "event-queue.json"
$modePath = Join-Path $projectRoot "runtime\config\operator-mode.json"
$runner = Join-Path $PSScriptRoot "run-multi-agent-task.ps1"

function Save-Queue {
    param(
        [string]$Path,
        [object[]]$Items
    )

    [PSCustomObject]@{ items = @($Items) } | ConvertTo-Json -Depth 20 | Set-Content -LiteralPath $Path -Encoding UTF8
}

if (-not (Test-Path -LiteralPath $queuePath -PathType Leaf)) {
    Write-Host "(event queue file not found)"
    exit 0
}
if (-not (Test-Path -LiteralPath $runner -PathType Leaf)) {
    Write-Error "Runner script missing: $runner"
    exit 1
}

$operatorMode = "interactive"
if (Test-Path -LiteralPath $modePath -PathType Leaf) {
    try {
        $modeObj = Get-Content -LiteralPath $modePath -Raw | ConvertFrom-Json
        if ($modeObj.mode) {
            $operatorMode = [string]$modeObj.mode
        }
    } catch {
        $operatorMode = "interactive"
    }
}

if (-not $Force -and $operatorMode -eq "interactive") {
    Write-Error "Operator mode is 'interactive'. Use scheduled/supervised mode or pass -Force."
    exit 1
}

$queueObj = Get-Content -LiteralPath $queuePath -Raw | ConvertFrom-Json
$items = @($queueObj.items)
if (-not $items) {
    Write-Host "(event queue is empty)"
    exit 0
}

$processed = 0
foreach ($event in $items) {
    if ($processed -ge $MaxEvents) {
        break
    }
    if ([string]$event.status -ne "queued") {
        continue
    }

    $event.status = "running"
    Save-Queue -Path $queuePath -Items $items

    $taskText = [string]$event.task_hint
    if ([string]::IsNullOrWhiteSpace($taskText)) {
        $payloadPreview = [string]$event.payload_json
        if ($payloadPreview.Length -gt 420) {
            $payloadPreview = $payloadPreview.Substring(0, 420)
        }
        $taskText = "Handle {0}:{1} event. Analyze payload and produce actionable response.`nPayload:`n{2}" -f [string]$event.provider, [string]$event.event_type, $payloadPreview
    }

    $safeEventId = ([string]$event.event_id) -replace "[^a-zA-Z0-9\-]", ""
    if ([string]::IsNullOrWhiteSpace($safeEventId)) {
        $safeEventId = "evt" + (Get-Date -Format "yyyyMMddHHmmssfff")
    }
    $jobId = "job-event-" + $safeEventId
    $event.run_job_id = $jobId

    try {
        & $runner -Task $taskText -Mode $ExecutionMode -ApiBaseUrl $ApiBaseUrl -ModelAlias $ModelAlias -JobId $jobId
        $event.status = "completed"
        $event.processed_at = (Get-Date).ToString("s")
        $event.error = ""
    } catch {
        $event.status = "failed"
        $event.processed_at = (Get-Date).ToString("s")
        $event.error = $_.Exception.Message
    }

    $processed++
    Save-Queue -Path $queuePath -Items $items
}

Write-Host ("Processed events: {0}" -f $processed)
