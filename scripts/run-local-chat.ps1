param(
    [string]$Model,
    [string]$SystemPrompt = "You are a helpful assistant.",
    [string]$Prompt,
    [int]$Context = 8192,
    [string]$GpuLayers = "auto",
    [double]$Temperature = 0.7,
    [int]$Threads = 0,
    [switch]$SingleTurn,
    [int]$Predict = 512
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

try {
    $modelPath = Resolve-ModelPath -ModelInput $Model -BaseModelsDir $modelsDir
} catch {
    Write-Error $_
    exit 1
}

if ($Threads -le 0) {
    $Threads = [Environment]::ProcessorCount
}

Write-Host "Using model: $modelPath"
if ($SingleTurn) {
    Write-Host "Launching single-turn chat..."
} else {
    Write-Host "Launching interactive chat..."
}

$invokeArgs = @(
    "-m", $modelPath,
    "-c", $Context,
    "-ngl", $GpuLayers,
    "--temp", $Temperature,
    "-t", $Threads,
    "-cnv",
    "--jinja",
    "-sys", $SystemPrompt
)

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
