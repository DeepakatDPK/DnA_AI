$projectRoot = Split-Path -Parent $PSScriptRoot
$patternFile = Join-Path $projectRoot "platform\patterns\onyx-openhands-patterns.json"

if (-not (Test-Path -LiteralPath $patternFile -PathType Leaf)) {
    Write-Error "Pattern profile file not found: $patternFile"
    exit 1
}

$obj = Get-Content -LiteralPath $patternFile -Raw | ConvertFrom-Json

@($obj.patterns) |
    Select-Object @{Name="Pattern";Expression={$_.name}},
                  @{Name="InspiredBy";Expression={$_.inspired_by}},
                  @{Name="Flow";Expression={(@($_.flow) -join " -> ")}},
                  @{Name="Control";Expression={($_.control | ConvertTo-Json -Compress)}} |
    Format-Table -AutoSize
