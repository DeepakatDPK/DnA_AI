param(
    [switch]$OnlyEnabled
)

$projectRoot = Split-Path -Parent $PSScriptRoot
$registryFile = Join-Path $projectRoot "connectors\registry\connector-registry.json"

if (-not (Test-Path -LiteralPath $registryFile -PathType Leaf)) {
    Write-Error "Connector registry not found: $registryFile"
    exit 1
}

$registry = Get-Content -LiteralPath $registryFile -Raw | ConvertFrom-Json
$rows = @($registry.connectors)
if ($OnlyEnabled) {
    $rows = @($rows | Where-Object { $_.enabled -eq $true })
}

if (-not $rows) {
    Write-Host "(no connectors found)"
    exit 0
}

$rows |
    Sort-Object name |
    Select-Object @{Name="Name";Expression={ [string]$_.name }},
                  @{Name="Type";Expression={ [string]$_.type }},
                  @{Name="Enabled";Expression={ [bool]$_.enabled }},
                  @{Name="Source";Expression={ [string]$_.source }},
                  @{Name="Tags";Expression={ (@($_.tags) -join ",") }} |
    Format-Table -AutoSize
