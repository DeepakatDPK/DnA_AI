param(
    [Parameter(Mandatory = $true)]
    [string]$Name,
    [ValidateSet("filesystem", "url-feed", "api", "webhook")]
    [string]$Type,
    [Parameter(Mandatory = $true)]
    [string]$Source,
    [bool]$Enabled = $true,
    [string[]]$Tags = @(),
    [string]$Notes = ""
)

$projectRoot = Split-Path -Parent $PSScriptRoot
$registryDir = Join-Path $projectRoot "connectors\registry"
$registryFile = Join-Path $registryDir "connector-registry.json"

if (-not (Test-Path -LiteralPath $registryDir -PathType Container)) {
    New-Item -ItemType Directory -Path $registryDir -Force | Out-Null
}

$registry = [PSCustomObject]@{ connectors = @() }
if (Test-Path -LiteralPath $registryFile -PathType Leaf) {
    try {
        $parsed = Get-Content -LiteralPath $registryFile -Raw | ConvertFrom-Json
        if ($parsed -and $parsed.connectors) {
            $registry = [PSCustomObject]@{ connectors = @($parsed.connectors) }
        }
    } catch {
        $registry = [PSCustomObject]@{ connectors = @() }
    }
}

$connectors = @($registry.connectors)
$existing = $null
foreach ($connector in $connectors) {
    if ([string]$connector.name -eq $Name) {
        $existing = $connector
        break
    }
}

if ($existing) {
    $existing.type = $Type
    $existing.source = $Source
    $existing.enabled = $Enabled
    $existing.tags = @($Tags)
    $existing.notes = $Notes
    $existing.updated_at = (Get-Date).ToString("s")
    $action = "updated"
} else {
    $newConnector = [PSCustomObject]@{
        name = $Name
        type = $Type
        source = $Source
        enabled = $Enabled
        tags = @($Tags)
        notes = $Notes
        created_at = (Get-Date).ToString("s")
    }
    $connectors = @($connectors) + @($newConnector)
    $registry = [PSCustomObject]@{ connectors = $connectors }
    $action = "created"
}

$sorted = @($registry.connectors | Sort-Object name)
[PSCustomObject]@{ connectors = $sorted } | ConvertTo-Json -Depth 20 | Set-Content -LiteralPath $registryFile -Encoding UTF8

Write-Host ("Connector {0}: {1}" -f $action, $Name)
Write-Host ("Type: {0} | Enabled: {1}" -f $Type, $Enabled)
Write-Host ("Source: {0}" -f $Source)
