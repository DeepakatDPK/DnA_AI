param(
    [string]$Model,
    [string]$ListenHost = "127.0.0.1",
    [int]$Port = 8080,
    [int]$Context = 0,
    [string]$GpuLayers = "",
    [string]$Device = "",
    [int]$Threads = 0,
    [string]$Alias = "local-llm",
    [string]$ApiKey,
    [ValidateSet("nvidia-max", "dynamic-max", "balanced", "cpu-only")]
    [string]$PerformanceProfile = "dynamic-max"
)

$projectRoot = Split-Path -Parent $PSScriptRoot
$modelsDir = Join-Path $projectRoot "Models"
$binDir = Join-Path $projectRoot "llama.cpp\bin"
$serverPath = Join-Path $binDir "llama-server.exe"

if (-not (Test-Path -LiteralPath $serverPath)) {
    Write-Error "llama-server.exe not found at: $serverPath"
    exit 1
}

function Resolve-ModelPath {
    param(
        [string]$ModelInput,
        [string]$BaseModelsDir
    )

    if (-not [string]::IsNullOrWhiteSpace($ModelInput)) {
        $resolvedInput = $null
        if (Test-Path -LiteralPath $ModelInput) {
            $resolvedInput = (Resolve-Path -LiteralPath $ModelInput).Path
        } else {
            $candidate = Join-Path $BaseModelsDir $ModelInput
            if (Test-Path -LiteralPath $candidate) {
                $resolvedInput = (Resolve-Path -LiteralPath $candidate).Path
            }
        }

        if (-not $resolvedInput) {
            throw "Model path does not exist: $ModelInput"
        }

        if (Test-Path -LiteralPath $resolvedInput -PathType Container) {
            $dirModel = Get-ChildItem -Path $resolvedInput -File -Filter *.gguf |
                Sort-Object FullName |
                Select-Object -First 1
            if (-not $dirModel) {
                throw "No .gguf model files found in directory: $resolvedInput"
            }
            return $dirModel.FullName
        }

        return $resolvedInput
    }

    $allModels = Get-ChildItem -Path $BaseModelsDir -Recurse -File -Filter *.gguf |
        Sort-Object FullName

    if (-not $allModels) {
        throw "No .gguf model files found under: $BaseModelsDir"
    }

    # Prefer complete single-file GGUF models over split shards by default.
    $nonShard = $allModels | Where-Object { $_.Name -notmatch '-\d{5}-of-\d{5}\.gguf$' }
    if ($nonShard) {
        return ($nonShard | Select-Object -First 1).FullName
    }

    return ($allModels | Select-Object -First 1).FullName
}

function Get-RecommendedContext {
    param(
        [string]$ResolvedModelPath,
        [string]$Profile,
        [int]$RequestedContext
    )

    if ($RequestedContext -gt 0) {
        return $RequestedContext
    }

    $sizeGb = [math]::Round(((Get-Item -LiteralPath $ResolvedModelPath).Length / 1GB), 2)
    switch ($Profile) {
        "nvidia-max" {
            if ($sizeGb -le 4) { return 12288 }
            if ($sizeGb -le 10) { return 8192 }
            if ($sizeGb -le 25) { return 4096 }
            if ($sizeGb -le 50) { return 3072 }
            return 2048
        }
        "dynamic-max" {
            if ($sizeGb -le 4) { return 12288 }
            if ($sizeGb -le 10) { return 8192 }
            if ($sizeGb -le 25) { return 6144 }
            if ($sizeGb -le 50) { return 3072 }
            return 2048
        }
        "balanced" {
            if ($sizeGb -le 10) { return 8192 }
            if ($sizeGb -le 25) { return 4096 }
            return 2048
        }
        "cpu-only" {
            if ($sizeGb -le 10) { return 4096 }
            return 2048
        }
        default {
            return 4096
        }
    }
}

function Get-EffectiveGpuLayers {
    param(
        [string]$RequestedGpuLayers,
        [string]$Profile
    )

    if (-not [string]::IsNullOrWhiteSpace($RequestedGpuLayers)) {
        return $RequestedGpuLayers
    }

    switch ($Profile) {
        "cpu-only" { return "0" }
        "nvidia-max" { return "all" }
        default { return "auto" }
    }
}

function Get-EffectiveDevice {
    param(
        [string]$RequestedDevice,
        [string]$Profile
    )

    if (-not [string]::IsNullOrWhiteSpace($RequestedDevice)) {
        return $RequestedDevice
    }

    switch ($Profile) {
        "nvidia-max" { return "Vulkan1" }
        "cpu-only" { return "none" }
        default { return "" }
    }
}

try {
    $modelPath = Resolve-ModelPath -ModelInput $Model -BaseModelsDir $modelsDir
} catch {
    Write-Error $_
    exit 1
}

$effectiveContext = Get-RecommendedContext -ResolvedModelPath $modelPath -Profile $PerformanceProfile -RequestedContext $Context
$effectiveGpuLayers = Get-EffectiveGpuLayers -RequestedGpuLayers $GpuLayers -Profile $PerformanceProfile
$effectiveDevice = Get-EffectiveDevice -RequestedDevice $Device -Profile $PerformanceProfile

if ($Threads -le 0) {
    $Threads = [Environment]::ProcessorCount
}

Write-Host "Using model: $modelPath"
if ([string]::IsNullOrWhiteSpace($effectiveDevice)) {
    Write-Host "Profile: $PerformanceProfile | GPU layers: $effectiveGpuLayers | Context: $effectiveContext | Threads: $Threads"
} else {
    Write-Host "Profile: $PerformanceProfile | Device: $effectiveDevice | GPU layers: $effectiveGpuLayers | Context: $effectiveContext | Threads: $Threads"
}
Write-Host "Starting server on http://${ListenHost}:$Port ..."

$invokeArgs = @(
    "-m", $modelPath,
    "--host", $ListenHost,
    "--port", $Port,
    "-c", $effectiveContext,
    "-ngl", $effectiveGpuLayers,
    "-t", $Threads,
    "-tb", $Threads,
    "-fit", "on",
    "-a", $Alias,
    "--jinja"
)

if (-not [string]::IsNullOrWhiteSpace($effectiveDevice)) {
    $invokeArgs += @("-dev", $effectiveDevice)
}

if (-not [string]::IsNullOrWhiteSpace($ApiKey)) {
    $invokeArgs += @("--api-key", $ApiKey)
}

& $serverPath @invokeArgs
