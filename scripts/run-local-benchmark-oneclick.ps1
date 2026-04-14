param(
    [string]$ProjectRoot = (Split-Path -Parent $PSScriptRoot),
    [string]$Model = "",
    [int]$Port = 8091,
    [string]$Alias = "local-llm",
    [ValidateSet("nvidia-max", "dynamic-max", "balanced", "cpu-only")]
    [string]$PerformanceProfile = "dynamic-max",
    [int]$SampleTasks = 5,
    [string]$BenchmarkOutputFile = "",
    [switch]$StopServerOnExit,
    [int]$StartupTimeoutSec = 120
)

$ErrorActionPreference = "Stop"

function Get-PreferredModelPath {
    param(
        [string]$ModelsDir
    )

    $allModels = Get-ChildItem -Path $ModelsDir -Recurse -File -Filter *.gguf |
        Sort-Object FullName
    if (-not $allModels) {
        throw "No .gguf model files found under: $ModelsDir"
    }

    $nonShard = $allModels | Where-Object { $_.Name -notmatch '-\d{5}-of-\d{5}\.gguf$' }
    if ($nonShard) {
        return ($nonShard | Select-Object -First 1).FullName
    }

    return ($allModels | Select-Object -First 1).FullName
}

function Get-ServerModels {
    param(
        [string]$ApiBaseUrl
    )

    try {
        return (Invoke-RestMethod -Method Get -Uri ($ApiBaseUrl + "/models") -TimeoutSec 3)
    } catch {
        return $null
    }
}

function Wait-ForServer {
    param(
        [string]$ApiBaseUrl,
        [int]$TimeoutSec,
        [System.Diagnostics.Process]$Process
    )

    $deadline = (Get-Date).AddSeconds($TimeoutSec)
    while ((Get-Date) -lt $deadline) {
        $response = Get-ServerModels -ApiBaseUrl $ApiBaseUrl
        if ($response -and $response.data) {
            return $response
        }

        if ($Process -and $Process.HasExited) {
            return $null
        }

        Start-Sleep -Seconds 1
    }

    return $null
}

function Test-ServerAlias {
    param(
        [psobject]$ModelsResponse,
        [string]$ExpectedAlias
    )

    if (-not $ModelsResponse -or -not $ModelsResponse.data) {
        return $false
    }

    foreach ($entry in @($ModelsResponse.data)) {
        if ([string]$entry.id -ieq $ExpectedAlias) {
            return $true
        }

        foreach ($alias in @($entry.aliases)) {
            if ([string]$alias -ieq $ExpectedAlias) {
                return $true
            }
        }
    }

    return $false
}

$projectRootResolved = (Resolve-Path -LiteralPath $ProjectRoot).Path
$startServerScript = Join-Path $projectRootResolved "scripts\start-local-server.ps1"
$benchmarkScript = Join-Path $projectRootResolved "scripts\run-platform-benchmarks.ps1"
$readinessScript = Join-Path $projectRootResolved "scripts\evaluate-live-trading-readiness.ps1"
$modelsDir = Join-Path $projectRootResolved "Models"
$logsDir = Join-Path $projectRootResolved "runtime\logs"
$benchmarksDir = Join-Path $projectRootResolved "runtime\benchmarks"

if (-not (Test-Path -LiteralPath $startServerScript -PathType Leaf)) {
    throw "Missing script: $startServerScript"
}
if (-not (Test-Path -LiteralPath $benchmarkScript -PathType Leaf)) {
    throw "Missing script: $benchmarkScript"
}
if (-not (Test-Path -LiteralPath $readinessScript -PathType Leaf)) {
    throw "Missing script: $readinessScript"
}
if (-not (Test-Path -LiteralPath $modelsDir -PathType Container)) {
    throw "Models directory not found: $modelsDir"
}
if (-not (Test-Path -LiteralPath $logsDir -PathType Container)) {
    New-Item -ItemType Directory -Path $logsDir -Force | Out-Null
}
if (-not (Test-Path -LiteralPath $benchmarksDir -PathType Container)) {
    New-Item -ItemType Directory -Path $benchmarksDir -Force | Out-Null
}

if ([string]::IsNullOrWhiteSpace($BenchmarkOutputFile)) {
    $BenchmarkOutputFile = Join-Path $benchmarksDir "benchmark-latest.json"
} elseif (-not [System.IO.Path]::IsPathRooted($BenchmarkOutputFile)) {
    $BenchmarkOutputFile = Join-Path $projectRootResolved $BenchmarkOutputFile
}

if ($SampleTasks -lt 1) {
    $SampleTasks = 1
}

$apiBaseUrl = "http://127.0.0.1:$Port/v1"
$serverStartedByScript = $false
$serverProcess = $null
$stdoutLog = ""
$stderrLog = ""

try {
    Write-Host ""
    Write-Host "Project root: $projectRootResolved" -ForegroundColor Cyan
    Write-Host "API base URL: $apiBaseUrl" -ForegroundColor Cyan
    Write-Host ""

    $modelsResponse = Get-ServerModels -ApiBaseUrl $apiBaseUrl
    if (-not $modelsResponse) {
        if ([string]::IsNullOrWhiteSpace($Model)) {
            $Model = Get-PreferredModelPath -ModelsDir $modelsDir
        } else {
            if (-not (Test-Path -LiteralPath $Model)) {
                $candidateModel = Join-Path $modelsDir $Model
                if (Test-Path -LiteralPath $candidateModel) {
                    $Model = (Resolve-Path -LiteralPath $candidateModel).Path
                } else {
                    throw "Model path does not exist: $Model"
                }
            } else {
                $Model = (Resolve-Path -LiteralPath $Model).Path
            }
        }

        $stamp = Get-Date -Format "yyyyMMdd-HHmmss"
        $stdoutLog = Join-Path $logsDir ("oneclick-llama-server-{0}-{1}.out.log" -f $Port, $stamp)
        $stderrLog = Join-Path $logsDir ("oneclick-llama-server-{0}-{1}.err.log" -f $Port, $stamp)
        $startArgs = @(
            "-NoLogo",
            "-NoProfile",
            "-ExecutionPolicy", "Bypass",
            "-File", "`"$startServerScript`"",
            "-Model", "`"$Model`"",
            "-Port", "$Port",
            "-Alias", "`"$Alias`"",
            "-PerformanceProfile", "$PerformanceProfile"
        ) -join " "

        Write-Host "No running local server detected on port $Port. Starting llama-server..." -ForegroundColor Yellow
        Write-Host ("Model: {0}" -f $Model)

        $serverProcess = Start-Process -FilePath "powershell.exe" `
            -ArgumentList $startArgs `
            -RedirectStandardOutput $stdoutLog `
            -RedirectStandardError $stderrLog `
            -PassThru
        $serverStartedByScript = $true

        $modelsResponse = Wait-ForServer -ApiBaseUrl $apiBaseUrl -TimeoutSec $StartupTimeoutSec -Process $serverProcess
        if (-not $modelsResponse) {
            throw ("Timed out waiting for llama-server on {0}. Logs: {1} | {2}" -f $apiBaseUrl, $stdoutLog, $stderrLog)
        }
    } else {
        Write-Host "Detected existing llama-server. Reusing it." -ForegroundColor Green
    }

    if (-not (Test-ServerAlias -ModelsResponse $modelsResponse -ExpectedAlias $Alias)) {
        throw ("Local server is running but alias '{0}' is not available on {1}. Start server with this alias and retry." -f $Alias, $apiBaseUrl)
    }

    Write-Host "Server ready. Running benchmark..." -ForegroundColor Green
    & $benchmarkScript `
        -SampleTasks $SampleTasks `
        -ExecutionMode local-server `
        -ApiBaseUrl $apiBaseUrl `
        -ModelAlias $Alias `
        -UseSingleModelAlias `
        -OutputFile $BenchmarkOutputFile

    if (-not (Test-Path -LiteralPath $BenchmarkOutputFile -PathType Leaf)) {
        throw "Benchmark output file was not created: $BenchmarkOutputFile"
    }

    $benchmarkReport = Get-Content -LiteralPath $BenchmarkOutputFile -Raw | ConvertFrom-Json
    $approvalRatio = 0.0
    if ([int]$benchmarkReport.sample_tasks -gt 0) {
        $approvalRatio = [Math]::Round(([double]$benchmarkReport.review_approved / [double]$benchmarkReport.sample_tasks), 4)
    }

    Write-Host ""
    Write-Host "Running Gate D readiness evaluation..." -ForegroundColor Green
    $readinessRaw = & powershell -NoLogo -NoProfile -ExecutionPolicy Bypass -File $readinessScript -AsJson
    $readinessExitCode = $LASTEXITCODE
    if ([string]::IsNullOrWhiteSpace($readinessRaw)) {
        throw "Readiness script returned no output."
    }
    $readinessReport = $readinessRaw | ConvertFrom-Json
    $readinessOutPath = Join-Path $benchmarksDir "live-readiness-latest.json"
    $readinessRaw | Set-Content -LiteralPath $readinessOutPath -Encoding UTF8

    Write-Host ""
    Write-Host "One-click run complete." -ForegroundColor Cyan
    Write-Host ("Benchmark report: {0}" -f $BenchmarkOutputFile)
    Write-Host ("Readiness report: {0}" -f $readinessOutPath)
    Write-Host ("Completed tasks: {0}/{1}" -f $benchmarkReport.completed, $benchmarkReport.sample_tasks)
    Write-Host ("Approved: {0} (ratio: {1})" -f $benchmarkReport.review_approved, $approvalRatio)
    Write-Host ("Average token reduction: {0}%" -f $benchmarkReport.avg_token_reduction_pct)
    Write-Host ("Ready for Gate D unlock: {0}" -f $readinessReport.ready_for_gate_d_unlock)

    if ($readinessExitCode -ne 0 -and -not [bool]$readinessReport.ready_for_gate_d_unlock) {
        Write-Host "Readiness policy is not satisfied yet." -ForegroundColor Yellow
    } else {
        Write-Host "Readiness policy checks are passing." -ForegroundColor Green
    }

    if ($serverStartedByScript -and -not $StopServerOnExit) {
        Write-Host ""
        Write-Host ("llama-server is still running on port {0} (PID {1})." -f $Port, $serverProcess.Id) -ForegroundColor Yellow
        Write-Host "Stop it with: Get-Process -Name llama-server | Stop-Process -Force"
    }
} catch {
    Write-Host ""
    Write-Host ("One-click benchmark failed: {0}" -f $_.Exception.Message) -ForegroundColor Red
    if (-not [string]::IsNullOrWhiteSpace($stdoutLog) -or -not [string]::IsNullOrWhiteSpace($stderrLog)) {
        Write-Host ("Server logs: {0} | {1}" -f $stdoutLog, $stderrLog) -ForegroundColor Yellow
    }
    exit 1
} finally {
    if ($StopServerOnExit -and $serverStartedByScript -and $serverProcess) {
        try {
            Stop-Process -Id $serverProcess.Id -Force -ErrorAction SilentlyContinue
            Write-Host ""
            Write-Host "Stopped one-click launched llama-server." -ForegroundColor Yellow
        } catch {
            # No-op.
        }
    }
}
