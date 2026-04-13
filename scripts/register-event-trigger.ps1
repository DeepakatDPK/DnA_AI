param(
    [Parameter(Mandatory = $true)]
    [string]$Name,
    [ValidateSet("slack", "linear", "github", "custom")]
    [string]$Provider,
    [string[]]$EventTypes = @(),
    [bool]$Enabled = $false,
    [string]$Route = "run-multi-agent-task",
    [string]$Notes = ""
)

$projectRoot = Split-Path -Parent $PSScriptRoot
$registryPath = Join-Path $projectRoot "automation\triggers\trigger-registry.json"

if (-not (Test-Path -LiteralPath $registryPath -PathType Leaf)) {
    Write-Error "Trigger registry not found: $registryPath"
    exit 1
}

$registry = Get-Content -LiteralPath $registryPath -Raw | ConvertFrom-Json
$items = @($registry.triggers)

$existing = $null
foreach ($item in $items) {
    if ([string]$item.name -eq $Name) {
        $existing = $item
        break
    }
}

if ($existing) {
    $existing.provider = $Provider
    $existing.event_types = @($EventTypes)
    $existing.enabled = $Enabled
    $existing.route = $Route
    $existing.notes = $Notes
    $existing | Add-Member -NotePropertyName "updated_at" -NotePropertyValue ((Get-Date).ToString("s")) -Force
    $action = "updated"
} else {
    $newItem = [PSCustomObject]@{
        name = $Name
        provider = $Provider
        event_types = @($EventTypes)
        enabled = $Enabled
        route = $Route
        notes = $Notes
        created_at = (Get-Date).ToString("s")
    }
    $items = @($items) + @($newItem)
    $action = "created"
}

[PSCustomObject]@{ triggers = @($items | Sort-Object name) } | ConvertTo-Json -Depth 20 | Set-Content -LiteralPath $registryPath -Encoding UTF8

Write-Host ("Trigger {0}: {1}" -f $action, $Name)
Write-Host ("Provider: {0} | Enabled: {1}" -f $Provider, $Enabled)
