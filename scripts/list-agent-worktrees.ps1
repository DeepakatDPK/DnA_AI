Set-Location -LiteralPath (Split-Path -Parent $PSScriptRoot)

$lines = & git worktree list --porcelain
if (-not $lines) {
    Write-Host "No git worktrees found."
    exit 0
}

$items = @()
$current = [ordered]@{
    Path = ""
    Branch = ""
    Head = ""
}

foreach ($line in $lines) {
    if ($line -like "worktree *") {
        if (-not [string]::IsNullOrWhiteSpace($current.Path)) {
            $items += [PSCustomObject]$current
        }
        $current = [ordered]@{
            Path = $line.Substring(9)
            Branch = ""
            Head = ""
        }
        continue
    }
    if ($line -like "branch *") {
        $current.Branch = ($line.Substring(7) -replace "^refs/heads/", "")
        continue
    }
    if ($line -like "HEAD *") {
        $current.Head = $line.Substring(5)
        continue
    }
}

if (-not [string]::IsNullOrWhiteSpace($current.Path)) {
    $items += [PSCustomObject]$current
}

if (-not $items) {
    Write-Host "No git worktrees found."
    exit 0
}

$items | Sort-Object Branch, Path | Format-Table -AutoSize
