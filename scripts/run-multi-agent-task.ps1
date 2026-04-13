param(
    [Parameter(Mandatory = $true)]
    [string]$Task,
    [ValidateSet("simulate", "local-server")]
    [string]$Mode = "simulate",
    [string]$ApiBaseUrl = "http://127.0.0.1:8080/v1",
    [string]$ModelAlias = "local-llm",
    [string]$JobId = "",
    [switch]$Resume
)

$runner = Join-Path (Split-Path -Parent $PSScriptRoot) "agents\orchestrator\run-task.ps1"
if (-not (Test-Path -LiteralPath $runner -PathType Leaf)) {
    Write-Error "Missing orchestrator runner script: $runner"
    exit 1
}

& $runner -Task $Task -Mode $Mode -ApiBaseUrl $ApiBaseUrl -ModelAlias $ModelAlias -JobId $JobId -Resume:$Resume
