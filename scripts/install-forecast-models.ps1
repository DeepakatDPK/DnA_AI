param(
    [switch]$IncludeMoirai,
    [switch]$ForceDownload,
    [switch]$InstallRuntime
)

$projectRoot = Split-Path -Parent $PSScriptRoot
$modelsRoot = Join-Path $projectRoot "Models"
$forecastCacheRoot = Join-Path $modelsRoot "Forecast\hf-cache"
$forecastHubCache = Join-Path $forecastCacheRoot "hub"

New-Item -ItemType Directory -Force -Path $modelsRoot | Out-Null
New-Item -ItemType Directory -Force -Path $forecastCacheRoot | Out-Null
New-Item -ItemType Directory -Force -Path $forecastHubCache | Out-Null
New-Item -ItemType Directory -Force -Path (Join-Path $modelsRoot "TiRex") | Out-Null
if ($IncludeMoirai) {
    New-Item -ItemType Directory -Force -Path (Join-Path $modelsRoot "Moirai-2.0-R-small") | Out-Null
}

$env:HF_HOME = $forecastCacheRoot
$env:HF_HUB_CACHE = $forecastHubCache
$env:HUGGINGFACE_HUB_CACHE = $forecastHubCache
$env:DNA_FORECAST_INCLUDE_MOIRAI = if ($IncludeMoirai) { "1" } else { "0" }
$env:DNA_FORECAST_FORCE_DOWNLOAD = if ($ForceDownload) { "1" } else { "0" }
$env:DNA_FORECAST_PROJECT_ROOT = $projectRoot

if ($InstallRuntime) {
    Write-Host "Installing forecast runtime dependencies..."
    python -m pip install torch tirex-ts
    if ($LASTEXITCODE -ne 0) {
        Write-Error "Failed to install TiRex runtime dependencies."
        exit 1
    }

    if ($IncludeMoirai) {
        python -m pip install uni2ts
        if ($LASTEXITCODE -ne 0) {
            Write-Error "Failed to install Moirai runtime dependencies."
            exit 1
        }
    }
}

$python = @'
import os
import sys
from pathlib import Path

try:
    from huggingface_hub import snapshot_download
except Exception as exc:
    print(f"huggingface_hub is required: {exc}", file=sys.stderr)
    sys.exit(1)

project_root = Path(os.environ["DNA_FORECAST_PROJECT_ROOT"])
include_moirai = os.environ.get("DNA_FORECAST_INCLUDE_MOIRAI", "0") == "1"
force_download = os.environ.get("DNA_FORECAST_FORCE_DOWNLOAD", "0") == "1"

targets = [("NX-AI/TiRex", project_root / "Models" / "TiRex")]
if include_moirai:
    targets.append(("Salesforce/moirai-2.0-R-small", project_root / "Models" / "Moirai-2.0-R-small"))

for repo_id, local_dir in targets:
    local_dir.mkdir(parents=True, exist_ok=True)
    print(f"Downloading {repo_id} -> {local_dir}")
    snapshot_download(
        repo_id=repo_id,
        local_dir=str(local_dir),
        force_download=force_download,
    )
    print(f"Completed: {repo_id}")

print("Forecast model download complete.")
'@

$python | python -
if ($LASTEXITCODE -ne 0) {
    Write-Error "Failed to install forecast models."
    exit 1
}

Write-Host "Forecast model install script complete."
Write-Host ("HF cache root: {0}" -f $forecastCacheRoot)
