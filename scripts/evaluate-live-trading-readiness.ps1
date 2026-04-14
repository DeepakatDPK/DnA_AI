param(
    [string]$PolicyFile = "",
    [string]$OutputFile = "",
    [switch]$AsJson
)

$ErrorActionPreference = "Stop"
$projectRoot = Split-Path -Parent $PSScriptRoot

if ([string]::IsNullOrWhiteSpace($PolicyFile)) {
    $PolicyFile = Join-Path $projectRoot "governance\live-trading-readiness-policy.json"
}
if (-not (Test-Path -LiteralPath $PolicyFile -PathType Leaf)) {
    throw "Policy file not found: $PolicyFile"
}

$policy = Get-Content -LiteralPath $PolicyFile -Raw | ConvertFrom-Json
$req = $policy.requirements

$checks = @()

function Add-Check {
    param(
        [string]$Name,
        [bool]$Pass,
        [string]$Required,
        [string]$Observed,
        [string]$Notes = ""
    )

    $checkObj = [PSCustomObject]@{
        check = $Name
        pass = $Pass
        required = $Required
        observed = $Observed
        notes = $Notes
    }
    $script:checks += $checkObj
}

# 1) Gate status checks.
$gateFile = Join-Path $projectRoot "trading\gates\gate-status.json"
$gateObj = $null
if (Test-Path -LiteralPath $gateFile -PathType Leaf) {
    try { $gateObj = Get-Content -LiteralPath $gateFile -Raw | ConvertFrom-Json } catch { $gateObj = $null }
}

$gateMap = @{}
if ($gateObj -and $gateObj.gates) {
    foreach ($g in @($gateObj.gates)) {
        $gateMap[[string]$g.id] = [string]$g.status
    }
}

foreach ($name in @($req.required_gate_status.PSObject.Properties.Name)) {
    $requiredStatus = [string]$req.required_gate_status.$name
    $observedStatus = if ($gateMap.ContainsKey($name)) { [string]$gateMap[$name] } else { "missing" }
    Add-Check -Name ("Gate status: " + $name) -Pass ($observedStatus -ieq $requiredStatus) -Required $requiredStatus -Observed $observedStatus
}

# 2) Trade history checks.
$tradeFile = Join-Path $projectRoot "trading\audit\trade-execution.jsonl"
$trades = @()
if (Test-Path -LiteralPath $tradeFile -PathType Leaf) {
    foreach ($line in Get-Content -LiteralPath $tradeFile) {
        if ([string]::IsNullOrWhiteSpace($line)) { continue }
        try { $trades += ($line | ConvertFrom-Json) } catch { continue }
    }
}

$paperLike = @($trades | Where-Object { ([string]$_.mode).ToLowerInvariant() -in @("sim", "paper") })
$paperCount = $paperLike.Count
$failCount = @($paperLike | Where-Object {
    $out = ([string]$_.outcome).ToLowerInvariant()
    $out -match "blocked|fail|error|reject"
}).Count
$failRatio = if ($paperCount -gt 0) { [Math]::Round(($failCount / $paperCount), 4) } else { 1.0 }

Add-Check -Name "Minimum paper trades" -Pass ($paperCount -ge [int]$req.min_paper_trades) -Required (">= " + [int]$req.min_paper_trades) -Observed ([string]$paperCount)
Add-Check -Name "Maximum paper fail ratio" -Pass ($failRatio -le [double]$req.max_paper_fail_ratio) -Required ("<= " + [double]$req.max_paper_fail_ratio) -Observed ([string]$failRatio)

# 3) Benchmark readiness checks.
$benchRoot = Join-Path $projectRoot "runtime\benchmarks"
$benchFiles = @()
if (Test-Path -LiteralPath $benchRoot -PathType Container) {
    $benchFiles = @(Get-ChildItem -Path $benchRoot -Filter *.json -File | Sort-Object LastWriteTime -Descending)
}
$latestBench = $benchFiles | Select-Object -First 1

$benchAgeDays = 9999.0
$benchRuns = 0
$benchApprovalRatio = 0.0
$benchTokenReduction = 0.0

if ($latestBench) {
    $benchAgeDays = [Math]::Round(((Get-Date) - $latestBench.LastWriteTime).TotalDays, 2)
    try {
        $bench = Get-Content -LiteralPath $latestBench.FullName -Raw | ConvertFrom-Json
        $benchRuns = if ($bench.sample_tasks -ne $null) { [int]$bench.sample_tasks } else { 0 }
        $approved = if ($bench.review_approved -ne $null) { [int]$bench.review_approved } else { 0 }
        if ($benchRuns -gt 0) {
            $benchApprovalRatio = [Math]::Round(($approved / $benchRuns), 4)
        }
        $benchTokenReduction = if ($bench.avg_token_reduction_pct -ne $null) { [double]$bench.avg_token_reduction_pct } else { 0.0 }
    } catch {
        # Keep defaults when parsing fails.
    }
}

$benchNotes = "No benchmark file found"
if ($latestBench) {
    $benchNotes = $latestBench.FullName
}
Add-Check -Name "Benchmark recency" -Pass ($benchAgeDays -le [double]$req.max_benchmark_age_days) -Required ("<= " + [double]$req.max_benchmark_age_days + " days") -Observed ([string]$benchAgeDays + " days") -Notes $benchNotes
Add-Check -Name "Minimum benchmark runs" -Pass ($benchRuns -ge [int]$req.min_benchmark_runs) -Required (">= " + [int]$req.min_benchmark_runs) -Observed ([string]$benchRuns)
Add-Check -Name "Minimum approval ratio" -Pass ($benchApprovalRatio -ge [double]$req.min_review_approval_ratio) -Required (">= " + [double]$req.min_review_approval_ratio) -Observed ([string]$benchApprovalRatio)
Add-Check -Name "Minimum avg token reduction" -Pass ($benchTokenReduction -ge [double]$req.min_avg_token_reduction_pct) -Required (">= " + [double]$req.min_avg_token_reduction_pct + "%") -Observed ([string]$benchTokenReduction + "%")

# 4) Kill-switch check.
$killSwitchPath = Join-Path $projectRoot "trading\config\KILL_SWITCH"
$killSwitchPresent = Test-Path -LiteralPath $killSwitchPath -PathType Leaf
if ([bool]$req.require_kill_switch_clear) {
    $killSwitchObserved = "absent"
    if ($killSwitchPresent) {
        $killSwitchObserved = "present"
    }
    Add-Check -Name "Kill-switch clear" -Pass (-not $killSwitchPresent) -Required "KILL_SWITCH absent" -Observed $killSwitchObserved
}

$failed = @($checks | Where-Object { -not $_.pass })
$ready = ($failed.Count -eq 0)

$result = [PSCustomObject]@{
    evaluated_at = (Get-Date).ToString("s")
    policy_file = $PolicyFile
    ready_for_gate_d_unlock = $ready
    failed_count = $failed.Count
    checks = @($checks)
    recommendation = if ($ready) {
        "Eligible to request Gate D unlock with manual approval."
    } else {
        "Not ready for Gate D unlock. Resolve failed checks and re-run evaluation."
    }
}

if (-not [string]::IsNullOrWhiteSpace($OutputFile)) {
    $outPath = if ([System.IO.Path]::IsPathRooted($OutputFile)) { $OutputFile } else { Join-Path $projectRoot $OutputFile }
    $outDir = Split-Path -Parent $outPath
    if (-not (Test-Path -LiteralPath $outDir -PathType Container)) {
        New-Item -ItemType Directory -Path $outDir -Force | Out-Null
    }
    $result | ConvertTo-Json -Depth 20 | Set-Content -LiteralPath $outPath -Encoding UTF8
}

if ($AsJson) {
    $result | ConvertTo-Json -Depth 20
} else {
    Write-Host "Live-trading readiness evaluation" -ForegroundColor Cyan
    Write-Host ("Ready for Gate D unlock: {0}" -f $ready)
    foreach ($item in $checks) {
        $state = "FAIL"
        if ($item.pass) {
            $state = "PASS"
        }
        Write-Host (" - [{0}] {1} | required: {2} | observed: {3}" -f $state, $item.check, $item.required, $item.observed)
    }
}

if (-not $ready) {
    exit 1
}
