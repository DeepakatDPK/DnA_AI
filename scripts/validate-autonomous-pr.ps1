param(
    [string]$BranchName = "",
    [string]$BaseBranch = "main",
    [string]$Title = "",
    [string]$Description = "",
    [string[]]$ChangedFiles = @(),
    [switch]$Strict
)

$projectRoot = Split-Path -Parent $PSScriptRoot
$policyPath = Join-Path $projectRoot "governance\autonomous-pr-policy.json"

if (-not (Test-Path -LiteralPath $policyPath -PathType Leaf)) {
    Write-Error "Governance policy not found: $policyPath"
    exit 1
}

$policy = Get-Content -LiteralPath $policyPath -Raw | ConvertFrom-Json
if ($policy.enabled -ne $true) {
    Write-Host "Governance policy disabled."
    exit 0
}

if ([string]::IsNullOrWhiteSpace($BranchName)) {
    $BranchName = (git rev-parse --abbrev-ref HEAD).Trim()
}

if (-not $ChangedFiles -or $ChangedFiles.Count -eq 0) {
    $diffOutput = git diff --name-only "$BaseBranch...HEAD"
    if ($LASTEXITCODE -eq 0 -and $diffOutput) {
        $ChangedFiles = @($diffOutput | Where-Object { -not [string]::IsNullOrWhiteSpace($_) })
    } else {
        $ChangedFiles = @()
    }
}

$normalizedFiles = @($ChangedFiles | ForEach-Object { ([string]$_).Replace("\\", "/") })

$results = New-Object System.Collections.Generic.List[object]
$failures = 0

function Add-CheckResult {
    param(
        [string]$Check,
        [bool]$Passed,
        [string]$Details
    )

    if (-not $Passed) {
        $script:failures++
    }
    $results.Add([PSCustomObject]@{
        check = $Check
        passed = $Passed
        details = $Details
    })
}

$branchPattern = [string]$policy.branch_pattern
$branchOk = $false
if (-not [string]::IsNullOrWhiteSpace($branchPattern)) {
    $branchOk = [regex]::IsMatch($BranchName, $branchPattern)
} else {
    $branchOk = $true
}
Add-CheckResult -Check "branch_pattern" -Passed $branchOk -Details ("Branch '{0}' vs pattern '{1}'" -f $BranchName, $branchPattern)

$allowedBase = @($policy.allowed_base_branches | ForEach-Object { [string]$_ })
$baseOk = $allowedBase -contains $BaseBranch
Add-CheckResult -Check "allowed_base_branch" -Passed $baseOk -Details ("Base branch '{0}'" -f $BaseBranch)

$maxChanged = [int]$policy.max_changed_files
$fileCountOk = ($normalizedFiles.Count -le $maxChanged)
Add-CheckResult -Check "max_changed_files" -Passed $fileCountOk -Details ("Changed files={0}, max={1}" -f $normalizedFiles.Count, $maxChanged)

$blockedPatterns = @($policy.blocked_paths | ForEach-Object { ([string]$_).Replace("\\", "/") })
$blockedHits = New-Object System.Collections.Generic.List[string]
foreach ($file in $normalizedFiles) {
    foreach ($pattern in $blockedPatterns) {
        if ($file -like $pattern) {
            $blockedHits.Add($file)
            break
        }
    }
}
$blockedOk = ($blockedHits.Count -eq 0)
$blockedDetails = "No blocked paths detected"
if ($blockedHits.Count -gt 0) {
    $blockedDetails = "Blocked files: " + (($blockedHits | Select-Object -Unique) -join ", ")
}
Add-CheckResult -Check "blocked_paths" -Passed $blockedOk -Details $blockedDetails

$requiredDocs = @($policy.required_docs | ForEach-Object { ([string]$_).Replace("\\", "/") })
$missingDocs = New-Object System.Collections.Generic.List[string]
foreach ($doc in $requiredDocs) {
    if (-not ($normalizedFiles -contains $doc)) {
        $missingDocs.Add($doc)
    }
}
$docsOk = ($missingDocs.Count -eq 0)
$docsDetails = "All required docs are included."
if (-not $docsOk) {
    $docsDetails = "Missing docs: " + (($missingDocs | Select-Object -Unique) -join ", ")
}
Add-CheckResult -Check "required_docs_changed" -Passed $docsOk -Details $docsDetails

if ($policy.require_phase_reference -eq $true) {
    $phasePattern = [string]$policy.phase_reference_pattern
    if ([string]::IsNullOrWhiteSpace($phasePattern)) {
        $phasePattern = "P[0-9]+"
    }
    $combined = ($Title + " " + $Description).Trim()
    $phaseOk = -not [string]::IsNullOrWhiteSpace($combined) -and [regex]::IsMatch($combined, $phasePattern)
    Add-CheckResult -Check "phase_reference" -Passed $phaseOk -Details ("Pattern '{0}' in title/description" -f $phasePattern)
}

$results | Format-Table -AutoSize

if ($failures -gt 0) {
    Write-Host ("Autonomous PR governance validation failed: {0} check(s) failed." -f $failures) -ForegroundColor Red
    if ($Strict) {
        exit 1
    }
    exit 1
}

Write-Host "Autonomous PR governance validation passed." -ForegroundColor Green
exit 0
