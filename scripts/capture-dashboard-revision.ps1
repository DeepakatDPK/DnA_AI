param(
    [string]$RevisionTag = "manual",
    [string]$OutputDir = "documentation/assets/dashboard-revisions",
    [int]$Port = 8220,
    [string]$BindAddress = "127.0.0.1",
    [switch]$AsJson
)

$ErrorActionPreference = "Stop"
$projectRoot = Split-Path -Parent $PSScriptRoot
$serverScript = Join-Path $PSScriptRoot "start-visual-dashboard.ps1"

if (-not (Test-Path -LiteralPath $serverScript -PathType Leaf)) {
    throw "Server script missing: $serverScript"
}

$outRoot = if ([System.IO.Path]::IsPathRooted($OutputDir)) { $OutputDir } else { Join-Path $projectRoot $OutputDir }
if (-not (Test-Path -LiteralPath $outRoot -PathType Container)) {
    New-Item -ItemType Directory -Path $outRoot -Force | Out-Null
}

$edgeCandidates = @(
    "C:\\Program Files\\Microsoft\\Edge\\Application\\msedge.exe",
    "C:\\Program Files (x86)\\Microsoft\\Edge\\Application\\msedge.exe"
)
$edgePath = $edgeCandidates | Where-Object { Test-Path -LiteralPath $_ -PathType Leaf } | Select-Object -First 1
if (-not $edgePath) {
    throw "Microsoft Edge not found. Install Edge or capture manually."
}

$dateTag = Get-Date -Format "yyyy-MM-dd"
$cleanTag = ($RevisionTag -replace "[^A-Za-z0-9\-_]", "-").Trim("-")
if ([string]::IsNullOrWhiteSpace($cleanTag)) {
    $cleanTag = "manual"
}

$targets = @(
    @{ name = "settings"; path = "settings.html" },
    @{ name = "mission"; path = "mission.html" },
    @{ name = "terminal"; path = "terminal.html" }
)

$argLine = "-NoProfile -ExecutionPolicy Bypass -File `"$serverScript`" -Port $Port -BindAddress $BindAddress"
$proc = Start-Process -FilePath "powershell.exe" -ArgumentList $argLine -WorkingDirectory $projectRoot -PassThru -WindowStyle Hidden

$result = [ordered]@{
    captured_at = (Get-Date).ToString("s")
    revision_tag = $cleanTag
    output_dir = $outRoot
    files = @()
}

try {
    $ready = $false
    for ($i = 0; $i -lt 40; $i++) {
        Start-Sleep -Milliseconds 250
        try {
            $h = Invoke-WebRequest -Uri "http://$BindAddress`:$Port/api/health" -UseBasicParsing -TimeoutSec 2
            if ($h.StatusCode -eq 200) {
                $ready = $true
                break
            }
        } catch {
            # retry
        }
    }

    if (-not $ready) {
        throw "Dashboard did not become healthy for capture."
    }

    foreach ($target in $targets) {
        $fileName = "{0}-{1}-{2}.png" -f $dateTag, $cleanTag, $target.name
        $filePath = Join-Path $outRoot $fileName
        $url = "http://$BindAddress`:$Port/$($target.path)"

        & $edgePath --headless --disable-gpu --hide-scrollbars --window-size=1600,1000 --virtual-time-budget=6000 "--screenshot=$filePath" $url | Out-Null

        if (-not (Test-Path -LiteralPath $filePath -PathType Leaf)) {
            throw "Failed to capture: $filePath"
        }

        $fileInfo = Get-Item -LiteralPath $filePath
        $result.files += [PSCustomObject]@{
            page = $target.name
            file = $filePath
            size_kb = [Math]::Round(($fileInfo.Length / 1KB), 1)
        }
    }
} finally {
    if ($proc -and -not $proc.HasExited) {
        Stop-Process -Id $proc.Id -Force
    }
}

if ($AsJson) {
    $result | ConvertTo-Json -Depth 10
} else {
    Write-Host ("Captured dashboard revision '{0}'" -f $cleanTag) -ForegroundColor Green
    foreach ($f in $result.files) {
        Write-Host (" - {0}: {1} ({2} KB)" -f $f.page, $f.file, $f.size_kb)
    }
}
