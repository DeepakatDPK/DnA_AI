param(
    [Parameter(Mandatory = $true)]
    [string]$Task,
    [ValidateSet("simulate", "local-server")]
    [string]$ExecutionMode = "simulate",
    [string]$ApiBaseUrl = "http://127.0.0.1:8080/v1",
    [string]$ModelAlias = "local-llm",
    [switch]$EnableRepair,
    [int]$MaxRepairCycles = 3,
    [ValidateSet("conservative", "balanced", "aggressive")]
    [string]$Persona = "balanced"
)

$projectRoot = Split-Path -Parent $PSScriptRoot
$configDir = Join-Path $projectRoot "runtime\config"
$queueFile = Join-Path $configDir "operator-queue.json"

if (-not (Test-Path -LiteralPath $configDir -PathType Container)) {
    New-Item -ItemType Directory -Path $configDir -Force | Out-Null
}

$queue = @()
if (Test-Path -LiteralPath $queueFile -PathType Leaf) {
    try {
        $parsed = Get-Content -LiteralPath $queueFile -Raw | ConvertFrom-Json
        if ($parsed -and $parsed.items) {
            $queue = @($parsed.items)
        }
    } catch {
        $queue = @()
    }
}

$item = [PSCustomObject]@{
    queue_id = "q-" + (Get-Date -Format "yyyyMMdd-HHmmss-fff")
    task = $Task
    execution_mode = $ExecutionMode
    api_base_url = $ApiBaseUrl
    model_alias = $ModelAlias
    enable_repair = [bool]$EnableRepair
    max_repair_cycles = [int]$MaxRepairCycles
    persona = $Persona
    status = "queued"
    submitted_at = (Get-Date).ToString("s")
    run_job_id = ""
    completed_at = ""
    error = ""
}

$queue = @($queue) + @($item)
@{ items = $queue } | ConvertTo-Json -Depth 10 | Set-Content -LiteralPath $queueFile -Encoding UTF8

Write-Host "Task queued."
Write-Host ("Queue ID: {0}" -f $item.queue_id)
