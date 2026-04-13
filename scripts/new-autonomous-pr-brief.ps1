param(
    [Parameter(Mandatory = $true)]
    [string]$Title,
    [Parameter(Mandatory = $true)]
    [string]$Summary,
    [Parameter(Mandatory = $true)]
    [string]$Phase,
    [string]$BaseBranch = "main",
    [string]$BranchName = "",
    [ValidateSet("low", "medium", "high")]
    [string]$RiskLevel = "medium",
    [ValidateSet("slack", "linear", "github", "manual")]
    [string]$TriggerSource = "manual",
    [string[]]$ChangedFiles = @()
)

$projectRoot = Split-Path -Parent $PSScriptRoot
$prDir = Join-Path $projectRoot "runtime\events\pr-requests"
$validator = Join-Path $PSScriptRoot "validate-autonomous-pr.ps1"

if (-not (Test-Path -LiteralPath $prDir -PathType Container)) {
    New-Item -ItemType Directory -Path $prDir -Force | Out-Null
}
if (-not (Test-Path -LiteralPath $validator -PathType Leaf)) {
    Write-Error "Validator script missing: $validator"
    exit 1
}

if ([string]::IsNullOrWhiteSpace($BranchName)) {
    $BranchName = (git rev-parse --abbrev-ref HEAD).Trim()
}

$validationPassed = $true
$validationOutput = ""
try {
    $validatorRaw = & $validator `
        -BranchName $BranchName `
        -BaseBranch $BaseBranch `
        -Title $Title `
        -Description $Summary `
        -ChangedFiles $ChangedFiles 2>&1
    $validatorExit = $LASTEXITCODE
    $validationOutput = $validatorRaw | Out-String
    $validationPassed = ($validatorExit -eq 0)
} catch {
    $validationPassed = $false
    $validationOutput = $_.Exception.Message
}

$effectiveChangedFiles = @($ChangedFiles)
if (-not $effectiveChangedFiles -or $effectiveChangedFiles.Count -eq 0) {
    $diffOutput = git diff --name-only "$BaseBranch...HEAD"
    if ($LASTEXITCODE -eq 0 -and $diffOutput) {
        $effectiveChangedFiles = @($diffOutput | Where-Object { -not [string]::IsNullOrWhiteSpace($_) })
    }
}

$timestamp = Get-Date -Format "yyyyMMdd-HHmmss"
$filePath = Join-Path $prDir ("pr-" + $timestamp + ".md")

$md = @"
## Autonomous PR Brief

- Title: $Title
- Phase: $Phase
- Trigger Source: $TriggerSource
- Risk Level: $RiskLevel
- Base Branch: $BaseBranch
- Branch: $BranchName
- Governance Validation: $(if ($validationPassed) { "PASS" } else { "FAIL" })

### Summary

$Summary

### Changed Files Snapshot

$(if ($effectiveChangedFiles.Count -gt 0) { ($effectiveChangedFiles | ForEach-Object { "- $_" }) -join "`n" } else { "- (no diff detected against base branch)" })

### Validation Output

```text
$validationOutput
```

### Required Checks

- [ ] docs_updated
- [ ] validation_commands_executed
- [ ] risk_review_completed
"@

$md | Set-Content -LiteralPath $filePath -Encoding UTF8

Write-Host ("PR brief created: {0}" -f $filePath)
if (-not $validationPassed) {
    Write-Host "Governance validation failed. Review brief before opening PR." -ForegroundColor Yellow
    exit 1
}

Write-Host "Governance validation passed. PR brief is ready." -ForegroundColor Green
