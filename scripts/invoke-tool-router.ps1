param(
    [Parameter(Mandatory = $true)]
    [string]$ToolName,
    [string]$TaskId = "default-task",
    [string]$JsonPayload = "{}",
    [string]$WorkDir = "",
    [switch]$Approve
)

$projectRoot = Split-Path -Parent $PSScriptRoot
$registryPath = Join-Path $projectRoot "tools\registry\tool-registry.json"
$browserWorker = Join-Path $projectRoot "tools\browser\browser-worker.ps1"
$logsRoot = Join-Path $projectRoot "runtime\logs"
$budgetFile = Join-Path $logsRoot "tool-budget.json"
$callsLogFile = Join-Path $logsRoot "tool-calls.jsonl"

if (-not (Test-Path -LiteralPath $registryPath -PathType Leaf)) {
    Write-Error "Missing tool registry: $registryPath"
    exit 1
}
if (-not (Test-Path -LiteralPath $logsRoot -PathType Container)) {
    New-Item -ItemType Directory -Path $logsRoot -Force | Out-Null
}
if (-not (Test-Path -LiteralPath $callsLogFile -PathType Leaf)) {
    New-Item -ItemType File -Path $callsLogFile -Force | Out-Null
}

$registry = Get-Content -LiteralPath $registryPath -Raw | ConvertFrom-Json
$tool = @($registry.tools | Where-Object { $_.name -eq $ToolName } | Select-Object -First 1)
if (-not $tool) {
    Write-Error "Tool '$ToolName' not found in registry."
    exit 1
}

if ($tool.policy -eq "deny") {
    Write-Error "Tool '$ToolName' is denied by policy."
    exit 1
}
if ($tool.policy -eq "allow-with-guard" -and -not $Approve) {
    Write-Error "Tool '$ToolName' requires explicit -Approve."
    exit 1
}

$payload = @{}
try {
    if (-not [string]::IsNullOrWhiteSpace($JsonPayload)) {
        $payload = $JsonPayload | ConvertFrom-Json
    }
} catch {
    Write-Error "Invalid JsonPayload. Details: $($_.Exception.Message)"
    exit 1
}

if ([string]::IsNullOrWhiteSpace($WorkDir)) {
    $WorkDir = $projectRoot
}

function Get-BudgetState {
    param(
        [string]$Path
    )

    if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) {
        return @{ tasks = @{} }
    }
    try {
        $raw = Get-Content -LiteralPath $Path -Raw
        if ([string]::IsNullOrWhiteSpace($raw)) {
            return @{ tasks = @{} }
        }
        $parsed = $raw | ConvertFrom-Json
        $state = @{ tasks = @{} }
        if ($parsed -and $parsed.tasks) {
            foreach ($prop in $parsed.tasks.PSObject.Properties) {
                $state.tasks[$prop.Name] = @{
                    count = [int]$prop.Value.count
                    updated_at = [string]$prop.Value.updated_at
                }
            }
        }
        return $state
    } catch {
        return @{ tasks = @{} }
    }
}

function Save-BudgetState {
    param(
        [string]$Path,
        [hashtable]$State
    )

    $State | ConvertTo-Json -Depth 20 | Set-Content -LiteralPath $Path -Encoding UTF8
}

$budgetState = Get-BudgetState -Path $budgetFile
$maxCalls = [int]$registry.default_max_calls_per_task
if (-not $budgetState.tasks.ContainsKey($TaskId)) {
    $budgetState.tasks[$TaskId] = @{
        count = 0
        updated_at = (Get-Date).ToString("s")
    }
}

$currentCount = [int]$budgetState.tasks[$TaskId].count
if ($currentCount -ge $maxCalls) {
    Write-Error "Tool budget exceeded for task '$TaskId'. Max calls: $maxCalls."
    exit 1
}

$started = Get-Date
$result = $null
$status = "success"
$errorText = ""

try {
    switch ($ToolName) {
        "file.read" {
            $path = [string]$payload.path
            if ([string]::IsNullOrWhiteSpace($path)) { throw "Payload requires 'path'." }
            if (-not (Test-Path -LiteralPath $path -PathType Leaf)) { throw "File not found: $path" }
            $text = Get-Content -LiteralPath $path -Raw
            if ($text.Length -gt 8000) { $text = $text.Substring(0, 8000) }
            $result = [PSCustomObject]@{ path = $path; content = $text }
        }
        "file.write" {
            $path = [string]$payload.path
            $content = [string]$payload.content
            if ([string]::IsNullOrWhiteSpace($path)) { throw "Payload requires 'path'." }
            Set-Content -LiteralPath $path -Value $content -Encoding UTF8
            $result = [PSCustomObject]@{ path = $path; written = $true }
        }
        "git.status" {
            $out = & git -C $WorkDir status --short
            $result = [PSCustomObject]@{ workdir = $WorkDir; output = ($out -join "`n") }
        }
        "git.diff" {
            $out = & git -C $WorkDir diff --stat
            $result = [PSCustomObject]@{ workdir = $WorkDir; output = ($out -join "`n") }
        }
        "shell.command" {
            $commandText = [string]$payload.command
            if ([string]::IsNullOrWhiteSpace($commandText)) { throw "Payload requires 'command'." }
            $forbiddenPatterns = @("rm -rf", "Remove-Item.*-Recurse.*-Force", "del /f /s", "format ")
            foreach ($pattern in $forbiddenPatterns) {
                if ($commandText -match $pattern) {
                    throw "Command blocked by safety pattern: $pattern"
                }
            }
            $out = & powershell -NoProfile -Command $commandText 2>&1
            $result = [PSCustomObject]@{ command = $commandText; output = ($out -join "`n") }
        }
        "web.fetch" {
            $url = [string]$payload.url
            if ([string]::IsNullOrWhiteSpace($url)) { throw "Payload requires 'url'." }
            $response = Invoke-WebRequest -Uri $url -UseBasicParsing -TimeoutSec 20
            $content = $response.Content
            if ($content.Length -gt 8000) { $content = $content.Substring(0, 8000) }
            $result = [PSCustomObject]@{ url = $url; content = $content }
        }
        "browser.search" {
            $query = [string]$payload.query
            if ([string]::IsNullOrWhiteSpace($query)) { throw "Payload requires 'query'." }
            $topK = if ($payload.top_k) { [int]$payload.top_k } else { 5 }
            $raw = & $browserWorker -Action search -Query $query -TopK $topK
            $parsed = $raw | ConvertFrom-Json
            $items = @()
            if ($parsed -is [System.Array]) {
                $items = @($parsed)
            } elseif ($parsed.value) {
                $items = @($parsed.value)
            } elseif ($parsed) {
                $items = @($parsed)
            }
            $result = [PSCustomObject]@{ query = $query; items = $items }
        }
        "browser.fetch-page" {
            $url = [string]$payload.url
            if ([string]::IsNullOrWhiteSpace($url)) { throw "Payload requires 'url'." }
            $raw = & $browserWorker -Action fetch -Url $url
            $result = [PSCustomObject]@{ url = $url; data = ($raw | ConvertFrom-Json) }
        }
        default {
            throw "Unsupported tool: $ToolName"
        }
    }
} catch {
    $status = "error"
    $errorText = $_.Exception.Message
}

$elapsedMs = [int]((Get-Date) - $started).TotalMilliseconds
$budgetState.tasks[$TaskId].count = $currentCount + 1
$budgetState.tasks[$TaskId].updated_at = (Get-Date).ToString("s")
Save-BudgetState -Path $budgetFile -State $budgetState

$logEntry = [PSCustomObject]@{
    timestamp = (Get-Date).ToString("s")
    task_id = $TaskId
    tool = $ToolName
    policy = $tool.policy
    status = $status
    elapsed_ms = $elapsedMs
    payload = $payload
    error = $errorText
}
Add-Content -LiteralPath $callsLogFile -Value ($logEntry | ConvertTo-Json -Depth 12 -Compress) -Encoding UTF8

if ($status -eq "error") {
    Write-Error "Tool execution failed: $errorText"
    exit 1
}

[PSCustomObject]@{
    task_id = $TaskId
    tool = $ToolName
    status = $status
    elapsed_ms = $elapsedMs
    remaining_budget = $maxCalls - [int]$budgetState.tasks[$TaskId].count
    result = $result
} | ConvertTo-Json -Depth 12
