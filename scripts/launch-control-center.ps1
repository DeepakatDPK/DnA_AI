param(
    [string]$ProjectRoot = (Split-Path -Parent $PSScriptRoot),
    [int]$Port = 8090,
    [string]$BindAddress = "127.0.0.1",
    [switch]$OpenInDefaultBrowser,
    [switch]$OpenAllTabs
)

$serverScript = Join-Path $ProjectRoot "scripts\start-visual-dashboard.ps1"
if (-not (Test-Path -LiteralPath $serverScript -PathType Leaf)) {
    Write-Error "Dashboard server script not found: $serverScript"
    exit 1
}

$baseUrl = "http://$BindAddress`:$Port/"
$healthUrl = "${baseUrl}api/health"
$settingsUrl = "${baseUrl}settings.html"
$missionUrl = "${baseUrl}mission.html"
$terminalUrl = "${baseUrl}terminal.html"

function Test-DashboardOnline {
    param([string]$Url)

    try {
        $resp = Invoke-WebRequest -Uri $Url -UseBasicParsing -TimeoutSec 2
        return ($resp.StatusCode -ge 200 -and $resp.StatusCode -lt 300)
    } catch {
        return $false
    }
}

if (-not (Test-DashboardOnline -Url $healthUrl)) {
    Write-Host "Starting DnA AI control center server..." -ForegroundColor Cyan

    $args = "-NoLogo -NoExit -ExecutionPolicy Bypass -File `"$serverScript`" -Port $Port -BindAddress $BindAddress"
    Start-Process -FilePath "powershell.exe" -ArgumentList $args -WorkingDirectory $ProjectRoot | Out-Null

    $ready = $false
    for ($i = 0; $i -lt 30; $i++) {
        Start-Sleep -Milliseconds 300
        if (Test-DashboardOnline -Url $healthUrl) {
            $ready = $true
            break
        }
    }

    if (-not $ready) {
        Write-Warning "Dashboard did not report healthy status in time. Opening URL anyway."
    }
} else {
    Write-Host "Control center server is already running." -ForegroundColor Green
}

if ($OpenInDefaultBrowser) {
    Start-Process $settingsUrl | Out-Null
    Write-Host "Opened settings in default browser: $settingsUrl" -ForegroundColor Green
    exit 0
}

$edgeCandidates = @(
    "C:\Program Files\Microsoft\Edge\Application\msedge.exe",
    "C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe"
)
$edgePath = $edgeCandidates | Where-Object { Test-Path -LiteralPath $_ -PathType Leaf } | Select-Object -First 1

if ($OpenAllTabs) {
    if ($edgePath) {
        Start-Process -FilePath $edgePath -ArgumentList "--new-window", $settingsUrl, "--new-tab", $missionUrl, "--new-tab", $terminalUrl | Out-Null
        Write-Host "Opened multi-tab control center in Edge:" -ForegroundColor Green
        Write-Host " - $settingsUrl"
        Write-Host " - $missionUrl"
        Write-Host " - $terminalUrl"
        exit 0
    }

    Start-Process $settingsUrl | Out-Null
    Start-Sleep -Milliseconds 250
    Start-Process $missionUrl | Out-Null
    Start-Sleep -Milliseconds 250
    Start-Process $terminalUrl | Out-Null
    Write-Host "Opened control center pages (default browser):" -ForegroundColor Green
    Write-Host " - $settingsUrl"
    Write-Host " - $missionUrl"
    Write-Host " - $terminalUrl"
    exit 0
}

if ($edgePath) {
    Start-Process -FilePath $edgePath -ArgumentList "--app=$settingsUrl", "--new-window" | Out-Null
    Write-Host "Opened app window: $settingsUrl" -ForegroundColor Green
} else {
    Start-Process $settingsUrl | Out-Null
    Write-Host "Edge not found. Opened default browser: $settingsUrl" -ForegroundColor Yellow
}
