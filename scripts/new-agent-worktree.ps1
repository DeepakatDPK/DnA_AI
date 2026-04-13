param(
    [Parameter(Mandatory = $true)]
    [string]$TaskName,
    [string]$AgentName = "executor",
    [string]$BaseBranch = "main",
    [string]$WorktreeRoot = "",
    [switch]$UseNativeGit
)

$projectRoot = Split-Path -Parent $PSScriptRoot
Set-Location -LiteralPath $projectRoot

if (-not (Test-Path -LiteralPath (Join-Path $projectRoot ".git"))) {
    Write-Error "This script must run inside a git repository. Missing .git at $projectRoot"
    exit 1
}

$setAgentEnv = Join-Path $PSScriptRoot "set-agent-env.ps1"
if (Test-Path -LiteralPath $setAgentEnv -PathType Leaf) {
    & $setAgentEnv -Quiet
}

function Normalize-Slug {
    param(
        [string]$Value
    )

    $slug = $Value.ToLowerInvariant()
    $slug = [regex]::Replace($slug, "[^a-z0-9]+", "-")
    $slug = $slug.Trim("-")
    if ([string]::IsNullOrWhiteSpace($slug)) {
        $slug = "task-" + (Get-Date -Format "yyyyMMddHHmmss")
    }
    return $slug
}

function Get-WorktreePathByBranch {
    param(
        [string]$BranchName
    )

    $records = & git worktree list --porcelain
    if (-not $records) {
        return ""
    }

    $currentPath = ""
    $currentBranch = ""
    foreach ($line in $records) {
        if ($line -like "worktree *") {
            $currentPath = $line.Substring(9)
            $currentBranch = ""
            continue
        }
        if ($line -like "branch *") {
            $ref = $line.Substring(7)
            $currentBranch = $ref -replace "^refs/heads/", ""
            if ($currentBranch -eq $BranchName) {
                return $currentPath
            }
        }
    }

    return ""
}

$taskSlug = Normalize-Slug -Value $TaskName
$agentSlug = Normalize-Slug -Value $AgentName
$branchName = "agent/$agentSlug/$taskSlug"

if ([string]::IsNullOrWhiteSpace($WorktreeRoot)) {
    $WorktreeRoot = Split-Path -Parent $projectRoot
}

$worktreePath = Join-Path $WorktreeRoot ("DnA-AI-{0}-{1}" -f $agentSlug, $taskSlug)

if (Test-Path -LiteralPath $worktreePath) {
    Write-Error "Target worktree path already exists: $worktreePath"
    exit 1
}

$createdWithWorktrunk = $false
if (-not $UseNativeGit -and -not [string]::IsNullOrWhiteSpace($env:DNA_WORKTRUNK_EXE) -and (Test-Path -LiteralPath $env:DNA_WORKTRUNK_EXE)) {
    try {
        Write-Host "Creating worktree via worktrunk: $branchName"
        & $env:DNA_WORKTRUNK_EXE switch --create $branchName | Out-Host
        $resolvedPath = Get-WorktreePathByBranch -BranchName $branchName
        if (-not [string]::IsNullOrWhiteSpace($resolvedPath)) {
            $worktreePath = $resolvedPath
            $createdWithWorktrunk = $true
        } else {
            Write-Warning "Worktrunk did not expose the created path. Falling back to native git."
        }
    } catch {
        Write-Warning "Worktrunk path failed. Falling back to native git. $_"
    }
}

if (-not $createdWithWorktrunk) {
    Write-Host "Creating worktree via native git: $branchName -> $worktreePath"
    & git worktree add -b $branchName $worktreePath $BaseBranch
    if ($LASTEXITCODE -ne 0) {
        Write-Error "Failed to create worktree with native git."
        exit 1
    }
}

Write-Host ""
Write-Host "Worktree ready."
Write-Host "Branch:       $branchName"
Write-Host "Worktree:     $worktreePath"
Write-Host "Start session: cd `"$worktreePath`""
