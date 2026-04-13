param(
    [string]$Model,
    [string]$SystemPrompt = "You are a helpful assistant.",
    [string]$Prompt,
    [int]$Context = 0,
    [string]$GpuLayers = "",
    [string]$Device = "",
    [double]$Temperature = 0.7,
    [int]$Threads = 0,
    [switch]$SingleTurn,
    [int]$Predict = 512,
    [ValidateSet("nvidia-max", "dynamic-max", "balanced", "cpu-only")]
    [string]$PerformanceProfile = "dynamic-max"
)

$projectRoot = Split-Path -Parent $PSScriptRoot
$modelsDir = Join-Path $projectRoot "Models"
$binDir = Join-Path $projectRoot "llama.cpp\bin"
$cliPath = Join-Path $binDir "llama-cli.exe"

if (-not (Test-Path -LiteralPath $cliPath)) {
    Write-Error "llama-cli.exe not found at: $cliPath"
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
            if ($sizeGb -le 25) { return 4096 }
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
if ($SingleTurn) {
    Write-Host "Launching single-turn chat..."
} else {
    Write-Host "Launching interactive chat..."
}

$invokeArgs = @(
    "-m", $modelPath,
    "-c", $effectiveContext,
    "-ngl", $effectiveGpuLayers,
    "--temp", $Temperature,
    "-t", $Threads,
    "-tb", $Threads,
    "-fit", "on",
    "-cnv",
    "--jinja",
    "-sys", $SystemPrompt
)

if (-not [string]::IsNullOrWhiteSpace($effectiveDevice)) {
    $invokeArgs += @("-dev", $effectiveDevice)
}

if (-not [string]::IsNullOrWhiteSpace($Prompt)) {
    $invokeArgs += @("-p", $Prompt)
}

if ($SingleTurn) {
    if ([string]::IsNullOrWhiteSpace($Prompt)) {
        Write-Error "Single-turn mode requires -Prompt."
        exit 1
    }
    $invokeArgs += @("-st", "-n", $Predict)
}

& $cliPath @invokeArgs
