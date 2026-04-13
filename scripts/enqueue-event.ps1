param(
    [ValidateSet("slack", "linear", "github", "custom")]
    [string]$Provider,
    [Parameter(Mandatory = $true)]
    [string]$EventType,
    [string]$TaskHint = "",
    [string]$PayloadJson = "{}",
    [string]$SourceId = "",
    [switch]$Force
)

$projectRoot = Split-Path -Parent $PSScriptRoot
$registryPath = Join-Path $projectRoot "automation\triggers\trigger-registry.json"
$eventsDir = Join-Path $projectRoot "runtime\events"
$queuePath = Join-Path $eventsDir "event-queue.json"

if (-not (Test-Path -LiteralPath $registryPath -PathType Leaf)) {
    Write-Error "Trigger registry not found: $registryPath"
    exit 1
}
if (-not (Test-Path -LiteralPath $eventsDir -PathType Container)) {
    New-Item -ItemType Directory -Path $eventsDir -Force | Out-Null
}

$providerValue = $Provider
if ([string]::IsNullOrWhiteSpace($providerValue)) {
    $providerValue = "custom"
}

$registry = Get-Content -LiteralPath $registryPath -Raw | ConvertFrom-Json
$matchedTriggers = @()
foreach ($trigger in @($registry.triggers)) {
    if ([string]$trigger.provider -ne $providerValue) {
        continue
    }
    if ($trigger.enabled -ne $true) {
        continue
    }
    $eventTypes = @($trigger.event_types | ForEach-Object { [string]$_ })
    if ($eventTypes -contains $EventType) {
        $matchedTriggers += @([string]$trigger.name)
    }
}

if (-not $Force -and $matchedTriggers.Count -eq 0) {
    Write-Error "No enabled trigger matched provider '$providerValue' and event type '$EventType'. Use -Force to queue anyway."
    exit 1
}

$queue = @()
if (Test-Path -LiteralPath $queuePath -PathType Leaf) {
    try {
        $parsed = Get-Content -LiteralPath $queuePath -Raw | ConvertFrom-Json
        if ($parsed -and $parsed.items) {
            $queue = @($parsed.items)
        }
    } catch {
        $queue = @()
    }
}

$eventId = "evt-" + (Get-Date -Format "yyyyMMdd-HHmmss-fff")
$item = [PSCustomObject]@{
    event_id = $eventId
    provider = $providerValue
    event_type = $EventType
    source_id = $SourceId
    task_hint = $TaskHint
    payload_json = $PayloadJson
    matched_triggers = @($matchedTriggers)
    status = "queued"
    run_job_id = ""
    created_at = (Get-Date).ToString("s")
    processed_at = ""
    error = ""
}

$queue = @($queue) + @($item)
[PSCustomObject]@{ items = $queue } | ConvertTo-Json -Depth 20 | Set-Content -LiteralPath $queuePath -Encoding UTF8

Write-Host "Event queued."
Write-Host ("Event ID: {0}" -f $eventId)
Write-Host ("Matched triggers: {0}" -f (@($matchedTriggers) -join ","))
