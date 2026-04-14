param(
    [switch]$Force
)

$ErrorActionPreference = "Stop"
$projectRoot = Split-Path -Parent $PSScriptRoot
$gitDir = Join-Path $projectRoot ".git"

if (-not (Test-Path -LiteralPath $gitDir -PathType Container)) {
    Write-Error "Git directory not found at $gitDir"
    exit 1
}

$hooksDir = Join-Path $gitDir "hooks"
if (-not (Test-Path -LiteralPath $hooksDir -PathType Container)) {
    New-Item -ItemType Directory -Path $hooksDir -Force | Out-Null
}

$hookPath = Join-Path $hooksDir "pre-push"
if ((Test-Path -LiteralPath $hookPath -PathType Leaf) -and -not $Force) {
    Write-Error "Hook already exists: $hookPath (use -Force to overwrite)"
    exit 1
}

$hookScript = @'
#!/usr/bin/env bash
set -euo pipefail

PROJECT_ROOT=\"$(cd \"$(dirname \"$0\")/../..\" && pwd)\"

if command -v pwsh >/dev/null 2>&1; then
  pwsh -NoProfile -ExecutionPolicy Bypass -File \"$PROJECT_ROOT/scripts/run-quality-audit.ps1\" -IncludeDashboardSmoke -FailOnIssues
else
  powershell -NoProfile -ExecutionPolicy Bypass -File \"$PROJECT_ROOT/scripts/run-quality-audit.ps1\" -IncludeDashboardSmoke -FailOnIssues
fi
'@

Set-Content -LiteralPath $hookPath -Value $hookScript -Encoding UTF8
$hookScript = $hookScript -replace "`r`n", "`n"
$utf8NoBom = New-Object System.Text.UTF8Encoding($false)
[System.IO.File]::WriteAllText($hookPath, $hookScript, $utf8NoBom)

try {
    & git update-index --chmod=+x .git/hooks/pre-push 2>$null | Out-Null
} catch {
    # non-fatal on Windows
}

Write-Host "Installed git pre-push quality hook: $hookPath" -ForegroundColor Green
