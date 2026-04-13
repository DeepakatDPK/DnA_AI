param(
    [Parameter(Mandatory = $true)]
    [string]$JobId,
    [string]$Task = "",
    [ValidateSet("simulate", "local-server")]
    [string]$Mode = "",
    [string]$ApiBaseUrl = "",
    [string]$ModelAlias = ""
)

$projectRoot = Split-Path -Parent $PSScriptRoot
$jobDir = Join-Path $projectRoot ("runtime\jobs\" + $JobId)
$requestFile = Join-Path $jobDir "job-request.json"
$runner = Join-Path $PSScriptRoot "run-multi-agent-task.ps1"

if (-not (Test-Path -LiteralPath $jobDir -PathType Container)) {
    Write-Error "Job directory not found: $jobDir"
    exit 1
}
if (-not (Test-Path -LiteralPath $runner -PathType Leaf)) {
    Write-Error "Runner not found: $runner"
    exit 1
}

$request = $null
if (Test-Path -LiteralPath $requestFile -PathType Leaf) {
    try {
        $request = Get-Content -LiteralPath $requestFile -Raw | ConvertFrom-Json
    } catch {
        $request = $null
    }
}

if ([string]::IsNullOrWhiteSpace($Task) -and $request -and $request.task) {
    $Task = [string]$request.task
}
if ([string]::IsNullOrWhiteSpace($Task)) {
    Write-Error "Task not provided and not found in job-request.json."
    exit 1
}

if ([string]::IsNullOrWhiteSpace($Mode) -and $request -and $request.mode) {
    $Mode = [string]$request.mode
}
if ([string]::IsNullOrWhiteSpace($Mode)) {
    $Mode = "simulate"
}

if ([string]::IsNullOrWhiteSpace($ApiBaseUrl) -and $request -and $request.api_base_url) {
    $ApiBaseUrl = [string]$request.api_base_url
}
if ([string]::IsNullOrWhiteSpace($ApiBaseUrl)) {
    $ApiBaseUrl = "http://127.0.0.1:8080/v1"
}

if ([string]::IsNullOrWhiteSpace($ModelAlias) -and $request -and $request.model_alias) {
    $ModelAlias = [string]$request.model_alias
}
if ([string]::IsNullOrWhiteSpace($ModelAlias)) {
    $ModelAlias = "local-llm"
}

& $runner -Task $Task -Mode $Mode -ApiBaseUrl $ApiBaseUrl -ModelAlias $ModelAlias -JobId $JobId -Resume
