param(
    [int]$TopBridges = 10
)

$projectRoot = Split-Path -Parent $PSScriptRoot
$registryPath = Join-Path $projectRoot "runtime\config\bridge-registry.json"
$repairLogPath = Join-Path $projectRoot "runtime\logs\repair-cycle.jsonl"
$policyPath = Join-Path $projectRoot "agents\orchestrator\multi-model-neural-mesh-policy.json"
$personaPath = Join-Path $projectRoot "runtime\config\persona-profile.json"

Write-Host "Neural Mesh Status" -ForegroundColor Cyan
Write-Host ("Timestamp: {0}" -f (Get-Date).ToString("s"))
Write-Host ""

if (Test-Path -LiteralPath $policyPath -PathType Leaf) {
    try {
        $policy = Get-Content -LiteralPath $policyPath -Raw | ConvertFrom-Json
        Write-Host ("Policy profile: {0}" -f $policy.profile_name)
    } catch {
        Write-Host "Policy profile: (unavailable)"
    }
}

if (Test-Path -LiteralPath $personaPath -PathType Leaf) {
    try {
        $persona = Get-Content -LiteralPath $personaPath -Raw | ConvertFrom-Json
        Write-Host ("Active persona: {0}" -f $persona.persona) -ForegroundColor Magenta
    } catch {
        Write-Host "Active persona: balanced (fallback)" -ForegroundColor Magenta
    }
}

if (Test-Path -LiteralPath $registryPath -PathType Leaf) {
    try {
        $registry = Get-Content -LiteralPath $registryPath -Raw | ConvertFrom-Json
        $bridges = @($registry.bridges)
        Write-Host ("Bridge count: {0}" -f $bridges.Count)
        if ($bridges) {
            $bridges |
                Sort-Object weight -Descending |
                Select-Object -First $TopBridges bridge_id,weight,sample_count,success_count,failure_count,disabled,last_used_at |
                Format-Table -AutoSize
        }
    } catch {
        Write-Host "Bridge registry: failed to parse."
    }
} else {
    Write-Host "Bridge registry: not initialized."
}

if (Test-Path -LiteralPath $repairLogPath -PathType Leaf) {
    $rows = @()
    foreach ($line in (Get-Content -LiteralPath $repairLogPath | Select-Object -Last 10)) {
        if ([string]::IsNullOrWhiteSpace($line)) { continue }
        try { $rows += ($line | ConvertFrom-Json) } catch { continue }
    }
    if ($rows) {
        Write-Host ""
        Write-Host "Recent Repair Cycles:"
        $rows | Select-Object timestamp,job_id,cycle,status,notes | Format-Table -AutoSize
    }
}
