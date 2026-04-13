param(
    [Parameter(Mandatory = $true)]
    [ValidateSet("Gate A", "Gate B", "Gate C", "Gate D")]
    [string]$GateId,
    [Parameter(Mandatory = $true)]
    [ValidateSet("pending", "passed", "failed", "locked")]
    [string]$Status,
    [string]$Notes = "",
    [string]$Evidence = ""
)

$projectRoot = Split-Path -Parent $PSScriptRoot
$gatePath = Join-Path $projectRoot "trading\gates\gate-status.json"

if (-not (Test-Path -LiteralPath $gatePath -PathType Leaf)) {
    Write-Error "Gate status file not found: $gatePath"
    exit 1
}

$gateObj = Get-Content -LiteralPath $gatePath -Raw | ConvertFrom-Json
$updated = $false
foreach ($gate in @($gateObj.gates)) {
    if ([string]$gate.id -eq $GateId) {
        $gate.status = $Status
        if (-not [string]::IsNullOrWhiteSpace($Notes)) {
            $gate.notes = $Notes
        }
        if (-not [string]::IsNullOrWhiteSpace($Evidence)) {
            $gate.evidence = $Evidence
        }
        $gate.updated_at = (Get-Date).ToString("s")
        $updated = $true
        break
    }
}

if (-not $updated) {
    Write-Error "Gate not found: $GateId"
    exit 1
}

$gateObj | ConvertTo-Json -Depth 20 | Set-Content -LiteralPath $gatePath -Encoding UTF8
Write-Host ("Updated {0} to status '{1}'." -f $GateId, $Status)
