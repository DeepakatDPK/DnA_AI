$projectRoot = Split-Path -Parent $PSScriptRoot
$setMode = Join-Path $PSScriptRoot "set-operator-mode.ps1"
$statusScript = Join-Path $PSScriptRoot "get-operator-status.ps1"
$submitScript = Join-Path $PSScriptRoot "submit-operator-task.ps1"
$processScript = Join-Path $PSScriptRoot "process-operator-queue.ps1"

while ($true) {
    Clear-Host
    Write-Host "DnA AI Operator Console" -ForegroundColor Cyan
    Write-Host ""
    Write-Host "[1] Show status"
    Write-Host "[2] Set mode (interactive)"
    Write-Host "[3] Set mode (supervised)"
    Write-Host "[4] Set mode (scheduled)"
    Write-Host "[5] Queue task"
    Write-Host "[6] Process queue"
    Write-Host "[0] Exit"
    Write-Host ""
    $choice = Read-Host "Select option"

    switch ($choice) {
        "1" {
            & $statusScript
            Read-Host "Press Enter to continue" | Out-Null
        }
        "2" {
            & $setMode -Mode "interactive"
            Read-Host "Press Enter to continue" | Out-Null
        }
        "3" {
            & $setMode -Mode "supervised"
            Read-Host "Press Enter to continue" | Out-Null
        }
        "4" {
            & $setMode -Mode "scheduled"
            Read-Host "Press Enter to continue" | Out-Null
        }
        "5" {
            $task = Read-Host "Task text"
            if (-not [string]::IsNullOrWhiteSpace($task)) {
                $executionMode = Read-Host "Execution mode (simulate/local-server, default simulate)"
                if ([string]::IsNullOrWhiteSpace($executionMode)) {
                    $executionMode = "simulate"
                }
                if ($executionMode -ne "simulate" -and $executionMode -ne "local-server") {
                    Write-Host "Invalid mode. Using simulate." -ForegroundColor Yellow
                    $executionMode = "simulate"
                }
                & $submitScript -Task $task -ExecutionMode $executionMode
            }
            Read-Host "Press Enter to continue" | Out-Null
        }
        "6" {
            & $processScript -MaxTasks 3 -Force
            Read-Host "Press Enter to continue" | Out-Null
        }
        "0" {
            break
        }
        default {
            Read-Host "Invalid option. Press Enter to continue" | Out-Null
        }
    }
}
