param(
    [int]$Last = 20
)

$projectRoot = Split-Path -Parent $PSScriptRoot
$logPath = Join-Path $projectRoot "runtime\logs\tool-calls.jsonl"

if (-not (Test-Path -LiteralPath $logPath -PathType Leaf)) {
    Write-Host "(no tool log file yet)"
    exit 0
}

$lines = Get-Content -LiteralPath $logPath | Where-Object { -not [string]::IsNullOrWhiteSpace($_) }
if (-not $lines) {
    Write-Host "(no tool log entries yet)"
    exit 0
}

$rows = @()
foreach ($line in ($lines | Select-Object -Last $Last)) {
    try {
        $obj = $line | ConvertFrom-Json
        $rows += [PSCustomObject]@{
            Timestamp = $obj.timestamp
            TaskId = $obj.task_id
            Tool = $obj.tool
            Status = $obj.status
            ElapsedMs = $obj.elapsed_ms
        }
    } catch {
        continue
    }
}

if (-not $rows) {
    Write-Host "(unable to parse tool log entries)"
    exit 0
}

$rows | Format-Table -AutoSize
