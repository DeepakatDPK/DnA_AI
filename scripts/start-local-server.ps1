param(
    [string]$Model,
    [string]$ListenHost = "127.0.0.1",
    [int]$Port = 8080,
    [int]$Context = 8192,
    [string]$GpuLayers = "auto",
    [int]$Threads = 0,
    [string]$Alias = "local-llm",
    [string]$ApiKey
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
Write-Host "Starting server on http://${ListenHost}:$Port ..."

$invokeArgs = @(
    "-m", $modelPath,
    "--host", $ListenHost,
    "--port", $Port,
    "-c", $Context,
    "-ngl", $GpuLayers,
    "-t", $Threads,
    "-a", $Alias,
    "--jinja"
)

if (-not [string]::IsNullOrWhiteSpace($ApiKey)) {
    $invokeArgs += @("--api-key", $ApiKey)
}

& $serverPath @invokeArgs
