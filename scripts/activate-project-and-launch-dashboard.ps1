param(
    [string]$ProjectRoot = (Split-Path -Parent $PSScriptRoot),
    [int]$Port = 8090,
    [string]$BindAddress = "127.0.0.1",
    [ValidateSet("settings-only", "all-tabs", "default-browser")]
    [string]$LaunchMode = "all-tabs"
)

$ErrorActionPreference = "Stop"

$projectRootResolved = (Resolve-Path -LiteralPath $ProjectRoot).Path
$setLlamaEnvScript = Join-Path $projectRootResolved "scripts\set-llama-env.ps1"
$setAgentEnvScript = Join-Path $projectRootResolved "scripts\set-agent-env.ps1"
$launchDashboardScript = Join-Path $projectRootResolved "scripts\launch-control-center.ps1"

if (-not (Test-Path -LiteralPath $setLlamaEnvScript -PathType Leaf)) {
    throw "Missing script: $setLlamaEnvScript"
}
if (-not (Test-Path -LiteralPath $setAgentEnvScript -PathType Leaf)) {
    throw "Missing script: $setAgentEnvScript"
}
if (-not (Test-Path -LiteralPath $launchDashboardScript -PathType Leaf)) {
    throw "Missing script: $launchDashboardScript"
}

Set-Location -LiteralPath $projectRootResolved

Write-Host ""
Write-Host "Activating DnA AI project environment..." -ForegroundColor Cyan
& $setLlamaEnvScript
& $setAgentEnvScript -Quiet

Write-Host ""
Write-Host "Launching dashboard..." -ForegroundColor Cyan

$launchArgs = @{
    ProjectRoot = $projectRootResolved
    Port = $Port
    BindAddress = $BindAddress
}

switch ($LaunchMode) {
    "all-tabs" {
        $launchArgs["OpenAllTabs"] = $true
    }
    "default-browser" {
        $launchArgs["OpenInDefaultBrowser"] = $true
    }
}

& $launchDashboardScript @launchArgs

Write-Host ""
Write-Host "Activation + dashboard launch complete." -ForegroundColor Green
Write-Host ("Dashboard URL: http://{0}:{1}/settings.html" -f $BindAddress, $Port)
