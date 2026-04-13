param(
    [int]$MaxEvents = 3,
    [int]$MaxTasks = 3,
    [ValidateSet("simulate", "local-server")]
    [string]$ExecutionMode = "simulate",
    [switch]$Force
)

$processEvents = Join-Path $PSScriptRoot "process-event-queue.ps1"
$processTasks = Join-Path $PSScriptRoot "process-operator-queue.ps1"

if (-not (Test-Path -LiteralPath $processEvents -PathType Leaf)) {
    Write-Error "Missing event processor: $processEvents"
    exit 1
}
if (-not (Test-Path -LiteralPath $processTasks -PathType Leaf)) {
    Write-Error "Missing operator queue processor: $processTasks"
    exit 1
}

& $processEvents -MaxEvents $MaxEvents -ExecutionMode $ExecutionMode -Force:$Force
& $processTasks -MaxTasks $MaxTasks -Force:$Force

Write-Host "Org automation cycle completed."
