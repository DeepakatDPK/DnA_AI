function Get-ProjectRootFromModule {
    $moduleRoot = Split-Path -Parent $PSScriptRoot
    return (Split-Path -Parent $moduleRoot)
}

function Load-NeuralMeshPolicy {
    param(
        [string]$PolicyPath
    )

    $defaultPolicy = [PSCustomObject]@{
        schema_version = "1.0.0"
        profile_name = "fallback-default"
        model_roles = [PSCustomObject]@{
            strategic_planner = ""
            code_executor = ""
            fast_helper = ""
            reviewer_veto = ""
            visual_analyst = ""
            memory_embedder = ""
            forecast_primary = ""
            forecast_fallback = "baseline"
            forecast_experimental = ""
        }
        neural_bridge_mesh = [PSCustomObject]@{
            enabled = $true
            max_active_bridges = 24
            bridge_creation_min_novelty = 0.55
            bridge_promotion_min_success_rate = 0.67
            bridge_promotion_min_samples = 5
            bridge_decay_half_life_hours = 24
            bridge_disable_on_consecutive_failures = 3
        }
        self_repair = [PSCustomObject]@{
            enabled = $true
            max_repair_cycles_per_task = 3
            require_validation_before_merge = $true
            auto_rollback_on_failed_validation = $true
            escalate_after_repeated_failures = 2
        }
        self_evolution = [PSCustomObject]@{
            enabled = $true
            evaluation_window_tasks = 20
            max_candidates_per_cycle = 5
            quality_delta_min = 0.05
            token_reduction_target_pct = 25
            safety_violation_budget = 0
        }
        veto_policy = [PSCustomObject]@{
            deterministic_gates_first = $true
            reviewer_veto_enabled = $true
            allow_override_with_human_approval_only = $true
        }
        personas = [PSCustomObject]@{
            conservative = [PSCustomObject]@{
                risk_multiplier = 0.6
                veto_sensitivity = "high"
                repair_aggressiveness = "low"
            }
            balanced = [PSCustomObject]@{
                risk_multiplier = 1.0
                veto_sensitivity = "medium"
                repair_aggressiveness = "medium"
            }
            aggressive = [PSCustomObject]@{
                risk_multiplier = 1.3
                veto_sensitivity = "low"
                repair_aggressiveness = "high"
            }
        }
    }

    if ([string]::IsNullOrWhiteSpace($PolicyPath) -or -not (Test-Path -LiteralPath $PolicyPath -PathType Leaf)) {
        return $defaultPolicy
    }

    try {
        $policy = Get-Content -LiteralPath $PolicyPath -Raw | ConvertFrom-Json
        if ($policy) {
            return $policy
        }
    } catch {
        return $defaultPolicy
    }

    return $defaultPolicy
}

function Get-RoleModelAlias {
    param(
        [psobject]$Policy,
        [string]$RoleId,
        [string]$DefaultAlias
    )

    if (-not $Policy -or -not $Policy.model_roles) {
        return $DefaultAlias
    }

    $map = @{
        planner = "strategic_planner"
        executor = "code_executor"
        reviewer = "reviewer_veto"
    }

    if (-not $map.ContainsKey($RoleId)) {
        return $DefaultAlias
    }

    $key = $map[$RoleId]
    $val = ""
    try {
        $val = [string]$Policy.model_roles.$key
    } catch {
        $val = ""
    }

    if ([string]::IsNullOrWhiteSpace($val)) {
        return $DefaultAlias
    }
    return $val
}

function Get-TaskSignature {
    param(
        [string]$Task
    )

    if ([string]::IsNullOrWhiteSpace($Task)) {
        return "task-generic"
    }

    $tokens = $Task.ToLowerInvariant() -split "[^a-z0-9]+" | Where-Object { $_.Length -ge 4 }
    if (-not $tokens) {
        return "task-generic"
    }
    $top = @(
        $tokens |
        Group-Object |
        Sort-Object -Property @{ Expression = "Count"; Descending = $true }, @{ Expression = "Name"; Descending = $false } |
        Select-Object -First 4 |
        ForEach-Object { $_.Name }
    )
    return ($top -join "-")
}

function Get-BridgeRegistryPath {
    param(
        [string]$ProjectRoot
    )

    $runtimeConfig = Join-Path $ProjectRoot "runtime\config"
    if (-not (Test-Path -LiteralPath $runtimeConfig -PathType Container)) {
        New-Item -ItemType Directory -Path $runtimeConfig -Force | Out-Null
    }
    return (Join-Path $runtimeConfig "bridge-registry.json")
}

function Get-BridgeDecisionLogPath {
    param(
        [string]$ProjectRoot
    )

    $logsRoot = Join-Path $ProjectRoot "runtime\logs"
    if (-not (Test-Path -LiteralPath $logsRoot -PathType Container)) {
        New-Item -ItemType Directory -Path $logsRoot -Force | Out-Null
    }
    return (Join-Path $logsRoot "bridge-decisions.jsonl")
}

function Get-RepairLogPath {
    param(
        [string]$ProjectRoot
    )

    $logsRoot = Join-Path $ProjectRoot "runtime\logs"
    if (-not (Test-Path -LiteralPath $logsRoot -PathType Container)) {
        New-Item -ItemType Directory -Path $logsRoot -Force | Out-Null
    }
    return (Join-Path $logsRoot "repair-cycle.jsonl")
}

function Initialize-BridgeRegistryState {
    return [PSCustomObject]@{
        schema_version = "1.0.0"
        bridges = @()
        updated_at = (Get-Date).ToString("s")
    }
}

function Load-BridgeRegistry {
    param(
        [string]$RegistryPath
    )

    if (-not (Test-Path -LiteralPath $RegistryPath -PathType Leaf)) {
        return (Initialize-BridgeRegistryState)
    }

    try {
        $raw = Get-Content -LiteralPath $RegistryPath -Raw
        if ([string]::IsNullOrWhiteSpace($raw)) {
            return (Initialize-BridgeRegistryState)
        }
        $parsed = $raw | ConvertFrom-Json
        if ($parsed -and $parsed.bridges) {
            return $parsed
        }
    } catch {
        return (Initialize-BridgeRegistryState)
    }

    return (Initialize-BridgeRegistryState)
}

function Save-BridgeRegistry {
    param(
        [string]$RegistryPath,
        [psobject]$RegistryState
    )

    $RegistryState.updated_at = (Get-Date).ToString("s")
    $RegistryState | ConvertTo-Json -Depth 20 | Set-Content -LiteralPath $RegistryPath -Encoding UTF8
}

function Get-BridgeId {
    param(
        [string]$FromRole,
        [string]$ToRole,
        [string]$TaskSignature
    )

    return ("{0}->{1}|{2}" -f $FromRole, $ToRole, $TaskSignature)
}

function Get-OrCreateBridge {
    param(
        [psobject]$RegistryState,
        [string]$FromRole,
        [string]$ToRole,
        [string]$TaskSignature
    )

    $bridgeId = Get-BridgeId -FromRole $FromRole -ToRole $ToRole -TaskSignature $TaskSignature
    $bridges = @($RegistryState.bridges)
    $existing = @($bridges | Where-Object { $_.bridge_id -eq $bridgeId } | Select-Object -First 1)
    if ($existing) {
        return $existing
    }

    $newBridge = [PSCustomObject]@{
        bridge_id = $bridgeId
        from_role = $FromRole
        to_role = $ToRole
        task_signature = $TaskSignature
        weight = 0.5
        success_count = 0
        failure_count = 0
        sample_count = 0
        consecutive_failures = 0
        disabled = $false
        last_used_at = (Get-Date).ToString("s")
        created_at = (Get-Date).ToString("s")
    }

    $RegistryState.bridges = @($bridges) + @($newBridge)
    return $newBridge
}

function Apply-BridgeDecay {
    param(
        [psobject]$Bridge,
        [double]$HalfLifeHours = 24.0
    )

    if (-not $Bridge.last_used_at) {
        return $Bridge
    }

    try {
        $last = [datetime]$Bridge.last_used_at
    } catch {
        return $Bridge
    }

    $elapsedHours = ((Get-Date) - $last).TotalHours
    if ($elapsedHours -le 0 -or $HalfLifeHours -le 0) {
        return $Bridge
    }

    $decayFactor = [Math]::Pow(0.5, ($elapsedHours / $HalfLifeHours))
    $weight = [double]$Bridge.weight
    $Bridge.weight = [Math]::Round([Math]::Max(0.05, $weight * $decayFactor), 4)
    return $Bridge
}

function Select-BridgeHint {
    param(
        [psobject]$RegistryState,
        [psobject]$Policy,
        [string]$FromRole,
        [string]$ToRole,
        [string]$TaskSignature
    )

    $bridge = Get-OrCreateBridge -RegistryState $RegistryState -FromRole $FromRole -ToRole $ToRole -TaskSignature $TaskSignature
    $halfLife = 24.0
    try {
        $halfLife = [double]$Policy.neural_bridge_mesh.bridge_decay_half_life_hours
    } catch {
        $halfLife = 24.0
    }
    $bridge = Apply-BridgeDecay -Bridge $bridge -HalfLifeHours $halfLife

    $shouldUse = -not [bool]$bridge.disabled
    $hint = ""
    if ($shouldUse) {
        $hint = "Bridge preference weight=$($bridge.weight), samples=$($bridge.sample_count), success=$($bridge.success_count), failures=$($bridge.failure_count)."
    } else {
        $hint = "Bridge disabled due to repeated failures; use conservative deterministic transfer."
    }

    return [PSCustomObject]@{
        bridge = $bridge
        use_bridge = $shouldUse
        hint = $hint
    }
}

function Update-BridgeOutcome {
    param(
        [psobject]$RegistryState,
        [psobject]$Policy,
        [string]$BridgeId,
        [bool]$Success
    )

    foreach ($bridge in @($RegistryState.bridges)) {
        if ($bridge.bridge_id -ne $BridgeId) {
            continue
        }

        $bridge.sample_count = [int]$bridge.sample_count + 1
        if ($Success) {
            $bridge.success_count = [int]$bridge.success_count + 1
            $bridge.consecutive_failures = 0
            $bridge.weight = [Math]::Round([Math]::Min(1.0, [double]$bridge.weight + 0.08), 4)
        } else {
            $bridge.failure_count = [int]$bridge.failure_count + 1
            $bridge.consecutive_failures = [int]$bridge.consecutive_failures + 1
            $bridge.weight = [Math]::Round([Math]::Max(0.05, [double]$bridge.weight - 0.12), 4)
        }
        $bridge.last_used_at = (Get-Date).ToString("s")

        $maxFailures = 3
        try {
            $maxFailures = [int]$Policy.neural_bridge_mesh.bridge_disable_on_consecutive_failures
        } catch {
            $maxFailures = 3
        }
        if ([int]$bridge.consecutive_failures -ge $maxFailures) {
            $bridge.disabled = $true
        }
    }
}

function Write-BridgeDecisionLog {
    param(
        [string]$LogPath,
        [string]$JobId,
        [string]$TaskSignature,
        [string]$FromRole,
        [string]$ToRole,
        [psobject]$Bridge,
        [bool]$Success,
        [string]$Reason
    )

    $entry = [PSCustomObject]@{
        timestamp = (Get-Date).ToString("s")
        job_id = $JobId
        task_signature = $TaskSignature
        from_role = $FromRole
        to_role = $ToRole
        bridge_id = [string]$Bridge.bridge_id
        bridge_weight = [double]$Bridge.weight
        success = $Success
        reason = $Reason
    }

    Add-Content -LiteralPath $LogPath -Value ($entry | ConvertTo-Json -Depth 10 -Compress) -Encoding UTF8
}

function Write-RepairCycleLog {
    param(
        [string]$LogPath,
        [string]$JobId,
        [int]$Cycle,
        [string]$Status,
        [string]$Notes
    )

    $entry = [PSCustomObject]@{
        timestamp = (Get-Date).ToString("s")
        job_id = $JobId
        cycle = $Cycle
        status = $Status
        notes = $Notes
    }
    Add-Content -LiteralPath $LogPath -Value ($entry | ConvertTo-Json -Depth 10 -Compress) -Encoding UTF8
}

function Test-ReviewerApproval {
    param(
        [string]$ReviewerText
    )

    if ([string]::IsNullOrWhiteSpace($ReviewerText)) {
        return $false
    }

    $text = $ReviewerText.ToLowerInvariant()
    $positive = @("quality verdict: pass", "quality verdict: approved", "quality verdict: ready", "approved", "pass")
    $negative = @("quality verdict: fail", "blocked", "critical", "do not merge", "not ready")

    $hasPositive = $false
    foreach ($p in $positive) {
        if ($text -like "*$p*") {
            $hasPositive = $true
            break
        }
    }

    foreach ($n in $negative) {
        if ($text -like "*$n*") {
            return $false
        }
    }

    return $hasPositive
}

function Resolve-ActivePersona {
    param(
        [string]$ProjectRoot,
        [psobject]$Policy,
        [string]$RequestedPersona
    )

    $personaFile = Join-Path $ProjectRoot "runtime\config\persona-profile.json"
    $persona = $RequestedPersona

    if ([string]::IsNullOrWhiteSpace($persona) -and (Test-Path -LiteralPath $personaFile -PathType Leaf)) {
        try {
            $obj = Get-Content -LiteralPath $personaFile -Raw | ConvertFrom-Json
            if ($obj -and $obj.persona) {
                $persona = [string]$obj.persona
            }
        } catch {
            $persona = ""
        }
    }

    if ([string]::IsNullOrWhiteSpace($persona)) {
        $persona = "balanced"
    }

    $supported = @("conservative", "balanced", "aggressive")
    if (-not ($supported -contains $persona.ToLowerInvariant())) {
        $persona = "balanced"
    }

    $settings = $null
    try {
        $settings = $Policy.personas.$persona
    } catch {
        $settings = $null
    }

    if (-not $settings) {
        $settings = [PSCustomObject]@{
            risk_multiplier = 1.0
            veto_sensitivity = "medium"
            repair_aggressiveness = "medium"
        }
    }

    return [PSCustomObject]@{
        persona = $persona
        settings = $settings
        source = if ($RequestedPersona) { "cli" } elseif (Test-Path -LiteralPath $personaFile -PathType Leaf) { "runtime-config" } else { "default" }
    }
}

Export-ModuleMember -Function `
    Get-ProjectRootFromModule, `
    Load-NeuralMeshPolicy, `
    Get-RoleModelAlias, `
    Get-TaskSignature, `
    Get-BridgeRegistryPath, `
    Get-BridgeDecisionLogPath, `
    Get-RepairLogPath, `
    Load-BridgeRegistry, `
    Save-BridgeRegistry, `
    Select-BridgeHint, `
    Update-BridgeOutcome, `
    Write-BridgeDecisionLog, `
    Write-RepairCycleLog, `
    Test-ReviewerApproval, `
    Resolve-ActivePersona
