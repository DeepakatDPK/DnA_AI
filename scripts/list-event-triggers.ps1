param(
    [switch]$OnlyEnabled
)

$projectRoot = Split-Path -Parent $PSScriptRoot
$registryPath = Join-Path $projectRoot "automation\triggers\trigger-registry.json"

if (-not (Test-Path -LiteralPath $registryPath -PathType Leaf)) {
    Write-Error "Trigger registry not found: $registryPath"
    exit 1
}

$registry = Get-Content -LiteralPath $registryPath -Raw | ConvertFrom-Json
$rows = @($registry.triggers)
if ($OnlyEnabled) {
    $rows = @($rows | Where-Object { $_.enabled -eq $true })
}

if (-not $rows) {
    Write-Host "(no triggers found)"
    exit 0
}

$rows |
    Sort-Object name |
    Select-Object @{Name="Name";Expression={$_.name}},
                  @{Name="Provider";Expression={$_.provider}},
                  @{Name="Enabled";Expression={$_.enabled}},
                  @{Name="EventTypes";Expression={(@($_.event_types) -join ",")}},
                  @{Name="Route";Expression={$_.route}} |
    Format-Table -AutoSize
