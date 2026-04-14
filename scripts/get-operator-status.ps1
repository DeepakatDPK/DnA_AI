param(
    [switch]$Watch,
    [int]$RefreshSeconds = 4
)

$projectRoot = Split-Path -Parent $PSScriptRoot
$modeFile = Join-Path $projectRoot "runtime\config\operator-mode.json"
$personaFile = Join-Path $projectRoot "runtime\config\persona-profile.json"
$jobsRoot = Join-Path $projectRoot "runtime\jobs"
$logsFile = Join-Path $projectRoot "runtime\logs\tool-calls.jsonl"

function Show-Status {
    Clear-Host
    Write-Host "DnA AI Operator Dashboard" -ForegroundColor Cyan
    Write-Host ("Timestamp: {0}" -f (Get-Date).ToString("s"))
    Write-Host ""

    $mode = "interactive"
    if (Test-Path -LiteralPath $modeFile -PathType Leaf) {
        try {
            $modeObj = Get-Content -LiteralPath $modeFile -Raw | ConvertFrom-Json
            if ($modeObj.mode) {
                $mode = $modeObj.mode
            }
        } catch {
            $mode = "interactive"
        }
    }
    Write-Host ("Mode: {0}" -f $mode) -ForegroundColor Yellow

    $persona = "balanced"
    if (Test-Path -LiteralPath $personaFile -PathType Leaf) {
        try {
            $personaObj = Get-Content -LiteralPath $personaFile -Raw | ConvertFrom-Json
            if ($personaObj.persona) {
                $persona = [string]$personaObj.persona
            }
        } catch {
            $persona = "balanced"
        }
    }
    Write-Host ("Persona: {0}" -f $persona) -ForegroundColor Magenta

    $jobDirs = @()
    if (Test-Path -LiteralPath $jobsRoot -PathType Container) {
        $jobDirs = @(Get-ChildItem -Path $jobsRoot -Directory | Where-Object { $_.Name -like "job-*" })
    }
    $completed = 0
    $incomplete = 0
    $activeJobRows = @()
    foreach ($job in $jobDirs) {
        if (Test-Path -LiteralPath (Join-Path $job.FullName "summary.json") -PathType Leaf) {
            $completed++
        } else {
            $incomplete++
            $activeJobRows += [PSCustomObject]@{
                JobId = $job.Name
                Started = $job.CreationTime.ToString("s")
            }
        }
    }

    Write-Host ("Jobs: total={0} completed={1} incomplete={2}" -f $jobDirs.Count, $completed, $incomplete)
    if ($activeJobRows) {
        Write-Host ""
        Write-Host "Active Jobs:"
        $activeJobRows | Sort-Object Started -Descending | Select-Object -First 5 | Format-Table -AutoSize
    }

    $metricFiles = @()
    if (Test-Path -LiteralPath $jobsRoot -PathType Container) {
        $metricFiles = Get-ChildItem -Path $jobsRoot -Recurse -File -Filter token-metrics.json |
            Sort-Object LastWriteTime -Descending |
            Select-Object -First 5
    }
    if ($metricFiles) {
        $rows = @()
        foreach ($file in $metricFiles) {
            try {
                $obj = Get-Content -LiteralPath $file.FullName -Raw | ConvertFrom-Json
                $rows += [PSCustomObject]@{
                    JobId = Split-Path -Leaf (Split-Path -Parent $file.FullName)
                    ReductionPct = $obj.reduction_pct
                }
            } catch {
                continue
            }
        }
        if ($rows) {
            Write-Host ""
            Write-Host "Recent Token Reduction:"
            $rows | Format-Table -AutoSize
        }
    }

    $summaryFiles = @()
    if (Test-Path -LiteralPath $jobsRoot -PathType Container) {
        $summaryFiles = Get-ChildItem -Path $jobsRoot -Recurse -File -Filter summary.json |
            Sort-Object LastWriteTime -Descending |
            Select-Object -First 5
    }
    if ($summaryFiles) {
        $contextRows = @()
        foreach ($file in $summaryFiles) {
            try {
                $summaryObj = Get-Content -LiteralPath $file.FullName -Raw | ConvertFrom-Json
                $memoryChars = 0
                $toolChars = 0
                if ($null -ne $summaryObj.memory_context_chars) {
                    $memoryChars = [int]$summaryObj.memory_context_chars
                }
                if ($null -ne $summaryObj.tool_context_chars) {
                    $toolChars = [int]$summaryObj.tool_context_chars
                }
                $contextRows += [PSCustomObject]@{
                    JobId = [string]$summaryObj.job_id
                    MemoryChars = $memoryChars
                    ToolChars = $toolChars
                    TotalChars = $memoryChars + $toolChars
                }
            } catch {
                continue
            }
        }
        if ($contextRows) {
            Write-Host ""
            Write-Host "Recent Context Load:"
            $contextRows | Format-Table -AutoSize
        }
    }

    if (Test-Path -LiteralPath $logsFile -PathType Leaf) {
        $lines = Get-Content -LiteralPath $logsFile | Where-Object { -not [string]::IsNullOrWhiteSpace($_) } | Select-Object -Last 5
        if ($lines) {
            $logRows = @()
            foreach ($line in $lines) {
                try {
                    $obj = $line | ConvertFrom-Json
                    $logRows += [PSCustomObject]@{
                        Timestamp = $obj.timestamp
                        TaskId = $obj.task_id
                        Tool = $obj.tool
                        Status = $obj.status
                    }
                } catch {
                    continue
                }
            }
            if ($logRows) {
                Write-Host ""
                Write-Host "Recent Tool Calls:"
                $logRows | Format-Table -AutoSize
            }
        }
    }
}

if (-not $Watch) {
    Show-Status
    exit 0
}

while ($true) {
    Show-Status
    Start-Sleep -Seconds $RefreshSeconds
}
