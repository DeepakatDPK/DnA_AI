$projectRoot = Split-Path -Parent $PSScriptRoot
$indexPath = Join-Path $projectRoot "agents\skills\skills-index.json"

if (-not (Test-Path -LiteralPath $indexPath -PathType Leaf)) {
    Write-Error "Missing skills index: $indexPath"
    exit 1
}

$index = Get-Content -LiteralPath $indexPath -Raw | ConvertFrom-Json
if (-not $index.skills) {
    Write-Host "No skills registered."
    exit 0
}

$rows = foreach ($skill in $index.skills) {
    [PSCustomObject]@{
        SkillId = $skill.id
        Name = $skill.name
        Sources = (($skill.source_inspiration) -join ", ")
    }
}

$rows | Format-Table -AutoSize
