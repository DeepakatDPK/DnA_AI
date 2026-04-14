param(
    [switch]$IncludeDashboardSmoke,
    [switch]$FailOnIssues,
    [switch]$AsJson,
    [string]$OutputFile = ""
)

$ErrorActionPreference = "Stop"
$projectRoot = Split-Path -Parent $PSScriptRoot

$issues = @()

function Add-Issue {
    param(
        [string]$Category,
        [string]$Severity,
        [string]$Message,
        [string]$Path = "",
        [int]$Line = 0
    )

    $issueObj = [PSCustomObject]@{
        category = $Category
        severity = $Severity
        message = $Message
        path = $Path
        line = $Line
    }
    $script:issues += $issueObj
}

# 1) Parse PowerShell files.
$psFiles = @(Get-ChildItem -Path $projectRoot -Recurse -Include *.ps1,*.psm1 -File | Where-Object { $_.FullName -notmatch '\\.git\\' })
foreach ($f in $psFiles) {
    $tokens = $null
    $errs = $null
    [System.Management.Automation.Language.Parser]::ParseFile($f.FullName, [ref]$tokens, [ref]$errs) | Out-Null
    foreach ($err in @($errs)) {
        Add-Issue -Category "powershell-parse" -Severity "error" -Message $err.Message -Path $f.FullName -Line $err.Extent.StartLineNumber
    }
}

# 2) Validate JSON files.
$jsonFiles = @(Get-ChildItem -Path $projectRoot -Recurse -Filter *.json -File | Where-Object {
    $_.FullName -notmatch '\\.git\\' -and
    $_.FullName -notmatch '\\runtime\\logs\\' -and
    $_.FullName -notmatch '\\runtime\\jobs\\' -and
    $_.FullName -notmatch '\\trading\\audit\\'
})

foreach ($f in $jsonFiles) {
    try {
        Get-Content -LiteralPath $f.FullName -Raw | ConvertFrom-Json | Out-Null
    } catch {
        Add-Issue -Category "json-parse" -Severity "error" -Message $_.Exception.Message -Path $f.FullName
    }
}

# 3) JavaScript syntax checks when node is available.
$node = Get-Command node -ErrorAction SilentlyContinue
if ($node) {
    $jsTargets = @(
        "platform/dashboard/settings.js",
        "platform/dashboard/mission.js",
        "platform/dashboard/terminal.js",
        "platform/dashboard/app.js"
    )

    foreach ($rel in $jsTargets) {
        $full = Join-Path $projectRoot $rel
        if (-not (Test-Path -LiteralPath $full -PathType Leaf)) {
            Add-Issue -Category "js-syntax" -Severity "warning" -Message "File not found for syntax check." -Path $full
            continue
        }

        & node --check $full *> $null
        if ($LASTEXITCODE -ne 0) {
            Add-Issue -Category "js-syntax" -Severity "error" -Message "Node syntax check failed." -Path $full
        }
    }
} else {
    Add-Issue -Category "js-syntax" -Severity "warning" -Message "Node not available; JavaScript syntax checks skipped." -Path ""
}

# 4) Doc script reference consistency.
$docs = @(Get-ChildItem -Path (Join-Path $projectRoot "documentation") -Filter *.md -File -ErrorAction SilentlyContinue)
foreach ($doc in $docs) {
    $lines = Get-Content -LiteralPath $doc.FullName
    for ($i = 0; $i -lt $lines.Count; $i++) {
        $line = $lines[$i]
        $matches = [regex]::Matches($line, 'D:\\DnA AI\\scripts\\([A-Za-z0-9\-_.]+\.ps1)')
        foreach ($m in $matches) {
            $scriptPath = Join-Path $projectRoot ("scripts\\" + $m.Groups[1].Value)
            if (-not (Test-Path -LiteralPath $scriptPath -PathType Leaf)) {
                Add-Issue -Category "doc-reference" -Severity "error" -Message "Script reference not found." -Path $doc.FullName -Line ($i + 1)
            }
        }
    }
}

# 5) Secret-pattern scan.
$secretPatterns = @("API_KEY", "SECRET", "PASSWORD", "PRIVATE_KEY", "AKIA", "MT5_PASSWORD")
foreach ($p in $secretPatterns) {
    $hits = & rg -n --glob '!runtime/logs/**' --glob '!runtime/jobs/**' --glob '!documentation/assets/**' --glob '!scripts/run-quality-audit.ps1' $p $projectRoot 2>$null
    if ($LASTEXITCODE -eq 0 -and $hits) {
        foreach ($hit in @($hits | Select-Object -First 50)) {
            Add-Issue -Category "secret-scan" -Severity "warning" -Message ("Pattern match: " + $p) -Path ([string]$hit)
        }
    }
}

# 6) Dashboard smoke checks (optional).
if ($IncludeDashboardSmoke) {
    $smokeScript = Join-Path $PSScriptRoot "run-dashboard-smoke.ps1"
    if (Test-Path -LiteralPath $smokeScript -PathType Leaf) {
        try {
            & $smokeScript -Port 8215 -AsJson | ConvertFrom-Json | Out-Null
        } catch {
            Add-Issue -Category "dashboard-smoke" -Severity "error" -Message $_.Exception.Message -Path $smokeScript
        }
    } else {
        Add-Issue -Category "dashboard-smoke" -Severity "error" -Message "Smoke script missing." -Path $smokeScript
    }
}

$errorCount = @($issues | Where-Object { $_.severity -eq "error" }).Count
$warningCount = @($issues | Where-Object { $_.severity -eq "warning" }).Count

$result = [PSCustomObject]@{
    generated_at = (Get-Date).ToString("s")
    include_dashboard_smoke = [bool]$IncludeDashboardSmoke
    checks = [PSCustomObject]@{
        powershell_files = $psFiles.Count
        json_files = $jsonFiles.Count
        documentation_files = $docs.Count
    }
    issues = @($issues)
    summary = [PSCustomObject]@{
        error_count = $errorCount
        warning_count = $warningCount
        pass = ($errorCount -eq 0)
    }
}

if (-not [string]::IsNullOrWhiteSpace($OutputFile)) {
    $outPath = $OutputFile
    if (-not [System.IO.Path]::IsPathRooted($outPath)) {
        $outPath = Join-Path $projectRoot $outPath
    }
    $dir = Split-Path -Parent $outPath
    if (-not (Test-Path -LiteralPath $dir -PathType Container)) {
        New-Item -ItemType Directory -Path $dir -Force | Out-Null
    }

    $result | ConvertTo-Json -Depth 20 | Set-Content -LiteralPath $outPath -Encoding UTF8
}

if ($AsJson) {
    $result | ConvertTo-Json -Depth 20
} else {
    Write-Host "Quality audit summary" -ForegroundColor Cyan
    Write-Host (" - Errors:   {0}" -f $errorCount)
    Write-Host (" - Warnings: {0}" -f $warningCount)
    Write-Host (" - Pass:     {0}" -f ($errorCount -eq 0))

    if ($issues.Count -gt 0) {
        Write-Host "Issues:" -ForegroundColor Yellow
        foreach ($issue in @($issues | Select-Object -First 40)) {
            Write-Host ("[{0}] {1} :: {2}" -f $issue.severity, $issue.category, $issue.message)
            if (-not [string]::IsNullOrWhiteSpace($issue.path)) {
                $lineSuffix = ""
                if ($issue.line -gt 0) {
                    $lineSuffix = ":" + $issue.line
                }
                Write-Host ("  {0}{1}" -f $issue.path, $lineSuffix)
            }
        }
    }
}

if ($FailOnIssues -and $errorCount -gt 0) {
    exit 1
}
