param(
    [int]$Port = 8210,
    [string]$BindAddress = "127.0.0.1",
    [int]$StartupWaitMs = 12000,
    [switch]$AsJson
)

$ErrorActionPreference = "Stop"
$projectRoot = Split-Path -Parent $PSScriptRoot
$serverScript = Join-Path $PSScriptRoot "start-visual-dashboard.ps1"

if (-not (Test-Path -LiteralPath $serverScript -PathType Leaf)) {
    throw "Dashboard server script not found: $serverScript"
}

$base = "http://$BindAddress`:$Port/"
$healthUrl = "${base}api/health"
$targets = @(
    "settings.html",
    "mission.html",
    "terminal.html",
    "api/health",
    "api/status",
    "api/settings",
    "api/security"
)

$argLine = "-NoProfile -ExecutionPolicy Bypass -File `"$serverScript`" -Port $Port -BindAddress $BindAddress"
$proc = Start-Process -FilePath "powershell.exe" -ArgumentList $argLine -WorkingDirectory $projectRoot -PassThru -WindowStyle Hidden

$result = [ordered]@{
    generated_at = (Get-Date).ToString("s")
    port = $Port
    bind_address = $BindAddress
    startup_ok = $false
    checks = @()
    failed_checks = @()
}

try {
    $ready = $false
    $deadline = (Get-Date).AddMilliseconds($StartupWaitMs)
    while ((Get-Date) -lt $deadline) {
        try {
            $h = Invoke-WebRequest -Uri $healthUrl -UseBasicParsing -TimeoutSec 2
            if ($h.StatusCode -eq 200) {
                $ready = $true
                break
            }
        } catch {
            Start-Sleep -Milliseconds 250
        }
    }

    $result.startup_ok = $ready
    if (-not $ready) {
        $result.failed_checks += "startup"
        throw "Dashboard startup health check failed on $healthUrl"
    }

    foreach ($target in $targets) {
        $url = "$base$target"
        $ok = $false
        $statusCode = 0
        $message = ""

        try {
            $resp = Invoke-WebRequest -Uri $url -UseBasicParsing -TimeoutSec 4
            $statusCode = [int]$resp.StatusCode
            $ok = ($statusCode -ge 200 -and $statusCode -lt 300)
        } catch {
            $message = $_.Exception.Message
            if ($_.Exception.Response -and $_.Exception.Response.StatusCode) {
                try { $statusCode = [int]$_.Exception.Response.StatusCode } catch { $statusCode = 0 }
            }
        }

        $check = [PSCustomObject]@{
            target = $target
            status_code = $statusCode
            ok = $ok
            error = $message
        }
        $result.checks += $check
        if (-not $ok) {
            $result.failed_checks += $target
        }
    }

    $result.overall_ok = (@($result.failed_checks).Count -eq 0)
} finally {
    if ($proc -and -not $proc.HasExited) {
        Stop-Process -Id $proc.Id -Force
    }
}

if ($AsJson) {
    $result | ConvertTo-Json -Depth 10
} else {
    if (-not $result.overall_ok) {
        Write-Host "Dashboard smoke checks failed:" -ForegroundColor Red
        $result.checks | ForEach-Object {
            $state = if ($_.ok) { "ok" } else { "failed" }
            Write-Host (" - {0} => {1} ({2})" -f $_.target, $_.status_code, $state)
        }
    } else {
        Write-Host "Dashboard smoke checks passed." -ForegroundColor Green
    }
}

if (-not $result.overall_ok) {
    exit 1
}
