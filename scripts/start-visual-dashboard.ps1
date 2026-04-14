param(
    [int]$Port = 8090,
    [string]$BindAddress = "127.0.0.1",
    [switch]$OpenBrowser
)

$projectRoot = Split-Path -Parent $PSScriptRoot
$uiRoot = Join-Path $projectRoot "platform\dashboard"
$runtimeConfigRoot = Join-Path $projectRoot "runtime\config"
$controlSettingsPath = Join-Path $runtimeConfigRoot "control-center-settings.json"
$terminalPolicyPath = Join-Path $projectRoot "governance\control-center-terminal-policy.json"

$script:DashboardStartedAt = Get-Date
$script:ApiMetricStore = @{}

if (-not (Test-Path -LiteralPath $uiRoot -PathType Container)) {
    Write-Error "Dashboard UI folder not found: $uiRoot"
    exit 1
}
if (-not (Test-Path -LiteralPath $runtimeConfigRoot -PathType Container)) {
    New-Item -ItemType Directory -Path $runtimeConfigRoot -Force | Out-Null
}

function Test-HasProperty {
    param(
        [psobject]$Object,
        [string]$Name
    )

    return ($null -ne $Object -and ($Object.PSObject.Properties.Name -contains $Name))
}

function Read-JsonFile {
    param([string]$Path)

    if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) {
        return $null
    }

    try {
        return (Get-Content -LiteralPath $Path -Raw | ConvertFrom-Json)
    } catch {
        return $null
    }
}

function Write-JsonFile {
    param(
        [string]$Path,
        [psobject]$Object
    )

    $dir = Split-Path -Parent $Path
    if (-not (Test-Path -LiteralPath $dir -PathType Container)) {
        New-Item -ItemType Directory -Path $dir -Force | Out-Null
    }

    $Object | ConvertTo-Json -Depth 30 | Set-Content -LiteralPath $Path -Encoding UTF8
}

function Read-JsonlTail {
    param(
        [string]$Path,
        [int]$Last = 20
    )

    if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) {
        return @()
    }

    $rows = @()
    foreach ($line in (Get-Content -LiteralPath $Path | Select-Object -Last $Last)) {
        if ([string]::IsNullOrWhiteSpace($line)) {
            continue
        }
        try {
            $rows += ($line | ConvertFrom-Json)
        } catch {
            continue
        }
    }
    return @($rows)
}

function Read-RequestJson {
    param([System.Net.HttpListenerRequest]$Request)

    try {
        $reader = New-Object System.IO.StreamReader($Request.InputStream, $Request.ContentEncoding)
        $raw = $reader.ReadToEnd()
        $reader.Close()
        if ([string]::IsNullOrWhiteSpace($raw)) {
            return $null
        }
        return ($raw | ConvertFrom-Json)
    } catch {
        return $null
    }
}

function Get-DefaultTerminalPolicy {
    return [PSCustomObject]@{
        schema_version = "1.0.0"
        terminal_api = [PSCustomObject]@{
            enabled = $true
            require_token = $false
            token_header = "X-DNA-Token"
            token_env_var = "DNA_CONTROL_CENTER_TOKEN"
            max_timeout_sec = 60
            allow_unlisted_commands = $false
            allowed_command_regex = @(
                "^(git\s+status)$",
                "^powershell\s+-ExecutionPolicy\s+Bypass\s+-File\s+scripts\\[A-Za-z0-9\\-_.]+\\.ps1(\s+.*)?$",
                "^(Get-Date|Get-Location|Get-ChildItem|ls|pwd)(\s+.*)?$",
                "^Write-Output\s+.+$"
            )
            blocked_command_regex = @(
                "(^|\s)(Remove-Item|del|rmdir|format|diskpart|shutdown|restart-computer)(\s|$)",
                "git\s+reset\s+--hard",
                "git\s+clean\s+-fd",
                "(Invoke-Expression|iex)\s+",
                "(curl|Invoke-WebRequest)\s+.*\|"
            )
        }
    }
}

function Get-TerminalPolicy {
    $default = Get-DefaultTerminalPolicy

    if (-not (Test-Path -LiteralPath $terminalPolicyPath -PathType Leaf)) {
        Write-JsonFile -Path $terminalPolicyPath -Object $default
        return $default
    }

    $src = Read-JsonFile -Path $terminalPolicyPath
    if (-not $src) {
        return $default
    }

    $srcApi = $null
    if ($src -and $src.terminal_api) {
        $srcApi = $src.terminal_api
    }

    $allowRegex = @()
    if ($srcApi -and $srcApi.allowed_command_regex) {
        $allowRegex = @($srcApi.allowed_command_regex | ForEach-Object { [string]$_ })
    }
    if ($allowRegex.Count -eq 0) {
        $allowRegex = @($default.terminal_api.allowed_command_regex)
    }

    $blockedRegex = @()
    if ($srcApi -and $srcApi.blocked_command_regex) {
        $blockedRegex = @($srcApi.blocked_command_regex | ForEach-Object { [string]$_ })
    }
    if ($blockedRegex.Count -eq 0) {
        $blockedRegex = @($default.terminal_api.blocked_command_regex)
    }

    return [PSCustomObject]@{
        schema_version = if ($src.schema_version) { [string]$src.schema_version } else { [string]$default.schema_version }
        terminal_api = [PSCustomObject]@{
            enabled = if ($srcApi -and (Test-HasProperty -Object $srcApi -Name "enabled")) { [bool]$srcApi.enabled } else { [bool]$default.terminal_api.enabled }
            require_token = if ($srcApi -and (Test-HasProperty -Object $srcApi -Name "require_token")) { [bool]$srcApi.require_token } else { [bool]$default.terminal_api.require_token }
            token_header = if ($srcApi -and $srcApi.token_header) { [string]$srcApi.token_header } else { [string]$default.terminal_api.token_header }
            token_env_var = if ($srcApi -and $srcApi.token_env_var) { [string]$srcApi.token_env_var } else { [string]$default.terminal_api.token_env_var }
            max_timeout_sec = if ($srcApi -and (Test-HasProperty -Object $srcApi -Name "max_timeout_sec")) { [int]$srcApi.max_timeout_sec } else { [int]$default.terminal_api.max_timeout_sec }
            allow_unlisted_commands = if ($srcApi -and (Test-HasProperty -Object $srcApi -Name "allow_unlisted_commands")) { [bool]$srcApi.allow_unlisted_commands } else { [bool]$default.terminal_api.allow_unlisted_commands }
            allowed_command_regex = $allowRegex
            blocked_command_regex = $blockedRegex
        }
    }
}

function Get-TerminalSecuritySummary {
    $policy = Get-TerminalPolicy
    $api = $policy.terminal_api

    return [PSCustomObject]@{
        terminal_api_enabled = [bool]$api.enabled
        require_token = [bool]$api.require_token
        token_header = [string]$api.token_header
        token_env_var = [string]$api.token_env_var
        max_timeout_sec = [int]$api.max_timeout_sec
        allow_unlisted_commands = [bool]$api.allow_unlisted_commands
        allowed_pattern_count = @($api.allowed_command_regex).Count
        blocked_pattern_count = @($api.blocked_command_regex).Count
    }
}

function Test-TerminalCommandPolicy {
    param(
        [string]$Command,
        [System.Net.HttpListenerRequest]$Request
    )

    $policy = Get-TerminalPolicy
    $api = $policy.terminal_api

    if (-not [bool]$api.enabled) {
        return [PSCustomObject]@{
            allowed = $false
            status_code = 403
            error = "Terminal API is disabled by policy."
            max_timeout_sec = [int]$api.max_timeout_sec
        }
    }

    if ([bool]$api.require_token) {
        $headerName = [string]$api.token_header
        if ([string]::IsNullOrWhiteSpace($headerName)) {
            $headerName = "X-DNA-Token"
        }

        $tokenVar = [string]$api.token_env_var
        $expectedToken = [Environment]::GetEnvironmentVariable($tokenVar)
        if ([string]::IsNullOrWhiteSpace($expectedToken)) {
            return [PSCustomObject]@{
                allowed = $false
                status_code = 500
                error = "Terminal API token policy is enabled but token env var '$tokenVar' is not set."
                max_timeout_sec = [int]$api.max_timeout_sec
            }
        }

        $actualToken = [string]$Request.Headers[$headerName]
        if ($actualToken -ne $expectedToken) {
            return [PSCustomObject]@{
                allowed = $false
                status_code = 401
                error = "Unauthorized terminal request."
                max_timeout_sec = [int]$api.max_timeout_sec
            }
        }
    }

    foreach ($pattern in @($api.blocked_command_regex)) {
        if ([string]::IsNullOrWhiteSpace([string]$pattern)) {
            continue
        }
        try {
            if ([regex]::IsMatch($Command, [string]$pattern, [System.Text.RegularExpressions.RegexOptions]::IgnoreCase)) {
                return [PSCustomObject]@{
                    allowed = $false
                    status_code = 403
                    error = "Command blocked by terminal policy."
                    max_timeout_sec = [int]$api.max_timeout_sec
                }
            }
        } catch {
            continue
        }
    }

    if (-not [bool]$api.allow_unlisted_commands) {
        $matchedAllow = $false
        foreach ($pattern in @($api.allowed_command_regex)) {
            if ([string]::IsNullOrWhiteSpace([string]$pattern)) {
                continue
            }
            try {
                if ([regex]::IsMatch($Command, [string]$pattern, [System.Text.RegularExpressions.RegexOptions]::IgnoreCase)) {
                    $matchedAllow = $true
                    break
                }
            } catch {
                continue
            }
        }

        if (-not $matchedAllow) {
            return [PSCustomObject]@{
                allowed = $false
                status_code = 403
                error = "Command not in allowed policy set."
                max_timeout_sec = [int]$api.max_timeout_sec
            }
        }
    }

    return [PSCustomObject]@{
        allowed = $true
        status_code = 200
        error = ""
        max_timeout_sec = [int]$api.max_timeout_sec
    }
}

function Complete-ApiMetric {
    param(
        [string]$Endpoint,
        [System.Diagnostics.Stopwatch]$Stopwatch,
        [int]$StatusCode
    )

    if ([string]::IsNullOrWhiteSpace($Endpoint)) {
        $Endpoint = "unknown"
    }

    $durationMs = 0.0
    if ($Stopwatch) {
        if ($Stopwatch.IsRunning) {
            $Stopwatch.Stop()
        }
        $durationMs = [Math]::Round([double]$Stopwatch.Elapsed.TotalMilliseconds, 2)
    }

    if (-not $script:ApiMetricStore.ContainsKey($Endpoint)) {
        $script:ApiMetricStore[$Endpoint] = @{
            requests = 0
            total_ms = 0.0
            errors = 0
            last_status = 0
            last_duration_ms = 0.0
            last_at = ""
            recent_ms = New-Object System.Collections.Generic.List[double]
        }
    }

    $bucket = $script:ApiMetricStore[$Endpoint]
    $bucket.requests = [int]$bucket.requests + 1
    $bucket.total_ms = [double]$bucket.total_ms + [double]$durationMs
    if ($StatusCode -ge 400) {
        $bucket.errors = [int]$bucket.errors + 1
    }
    $bucket.last_status = [int]$StatusCode
    $bucket.last_duration_ms = [double]$durationMs
    $bucket.last_at = (Get-Date).ToString("s")
    $bucket.recent_ms.Add([double]$durationMs)
    while ($bucket.recent_ms.Count -gt 40) {
        $bucket.recent_ms.RemoveAt(0)
    }
}

function Get-PercentileValue {
    param(
        [double[]]$Values,
        [double]$Percentile
    )

    if (-not $Values -or $Values.Count -eq 0) {
        return 0
    }

    $sorted = @($Values | Sort-Object)
    $index = [Math]::Ceiling(($Percentile / 100.0) * $sorted.Count) - 1
    if ($index -lt 0) { $index = 0 }
    if ($index -ge $sorted.Count) { $index = $sorted.Count - 1 }
    return [Math]::Round([double]$sorted[$index], 2)
}

function Get-ApiMetricsSnapshot {
    $items = @()
    $totalRequests = 0
    $totalErrors = 0
    $allRecent = @()

    foreach ($key in @($script:ApiMetricStore.Keys | Sort-Object)) {
        $bucket = $script:ApiMetricStore[$key]
        $recent = @($bucket.recent_ms)
        $avgMs = 0
        if ([int]$bucket.requests -gt 0) {
            $avgMs = [Math]::Round(([double]$bucket.total_ms / [int]$bucket.requests), 2)
        }

        $p95 = Get-PercentileValue -Values @($recent | ForEach-Object { [double]$_ }) -Percentile 95
        $recentRounded = @($recent | Select-Object -Last 20 | ForEach-Object { [Math]::Round([double]$_, 2) })

        $items += [PSCustomObject]@{
            endpoint = [string]$key
            requests = [int]$bucket.requests
            errors = [int]$bucket.errors
            avg_ms = $avgMs
            p95_ms = $p95
            last_status = [int]$bucket.last_status
            last_duration_ms = [Math]::Round([double]$bucket.last_duration_ms, 2)
            last_at = [string]$bucket.last_at
            recent_ms = $recentRounded
        }

        $totalRequests += [int]$bucket.requests
        $totalErrors += [int]$bucket.errors
        $allRecent += $recent
    }

    $overallAvg = 0
    if ($allRecent.Count -gt 0) {
        $overallAvg = [Math]::Round((($allRecent | Measure-Object -Average).Average), 2)
    }

    return [PSCustomObject]@{
        overall = [PSCustomObject]@{
            requests = $totalRequests
            errors = $totalErrors
            error_rate_pct = if ($totalRequests -gt 0) { [Math]::Round((100.0 * $totalErrors / $totalRequests), 2) } else { 0 }
            avg_response_ms = $overallAvg
            p95_response_ms = Get-PercentileValue -Values @($allRecent | ForEach-Object { [double]$_ }) -Percentile 95
            recent_response_ms = @($allRecent | Select-Object -Last 20 | ForEach-Object { [Math]::Round([double]$_, 2) })
        }
        endpoints = @($items)
    }
}

function Get-SystemTelemetry {
    $cpuPct = 0.0
    try {
        $cpuVals = @(
            Get-CimInstance -ClassName Win32_Processor -ErrorAction Stop |
            ForEach-Object { [double]$_.LoadPercentage }
        )
        if ($cpuVals.Count -gt 0) {
            $cpuPct = [Math]::Round((($cpuVals | Measure-Object -Average).Average), 2)
        }
    } catch {
        $cpuPct = 0.0
    }

    $memTotalGb = 0.0
    $memFreeGb = 0.0
    try {
        $os = Get-CimInstance -ClassName Win32_OperatingSystem -ErrorAction Stop
        $memTotalGb = [Math]::Round(([double]$os.TotalVisibleMemorySize / 1MB), 2)
        $memFreeGb = [Math]::Round(([double]$os.FreePhysicalMemory / 1MB), 2)
    } catch {
        $memTotalGb = 0.0
        $memFreeGb = 0.0
    }
    $memUsedGb = [Math]::Round(($memTotalGb - $memFreeGb), 2)
    if ($memUsedGb -lt 0) { $memUsedGb = 0 }
    $memPct = 0.0
    if ($memTotalGb -gt 0) {
        $memPct = [Math]::Round((100.0 * $memUsedGb / $memTotalGb), 2)
    }

    $gpus = @()
    try {
        $nvidiaRaw = & nvidia-smi --query-gpu=name,utilization.gpu,memory.total,memory.used,temperature.gpu --format=csv,noheader,nounits 2>$null
        if ($LASTEXITCODE -eq 0 -and $nvidiaRaw) {
            foreach ($line in @($nvidiaRaw)) {
                $parts = @($line -split "," | ForEach-Object { $_.Trim() })
                if ($parts.Count -lt 5) { continue }
                $gpus += [PSCustomObject]@{
                    name = [string]$parts[0]
                    vendor = "NVIDIA"
                    utilization_pct = if ($parts[1] -match '^\d+(\.\d+)?$') { [double]$parts[1] } else { $null }
                    memory_total_mb = if ($parts[2] -match '^\d+(\.\d+)?$') { [double]$parts[2] } else { $null }
                    memory_used_mb = if ($parts[3] -match '^\d+(\.\d+)?$') { [double]$parts[3] } else { $null }
                    temperature_c = if ($parts[4] -match '^\d+(\.\d+)?$') { [double]$parts[4] } else { $null }
                }
            }
        }
    } catch {
        # Fallback only.
    }

    try {
        $controllers = @(Get-CimInstance -ClassName Win32_VideoController -ErrorAction SilentlyContinue)
        foreach ($ctrl in $controllers) {
            $name = [string]$ctrl.Name
            if ([string]::IsNullOrWhiteSpace($name)) { continue }
            $already = @($gpus | Where-Object { [string]$_.name -eq $name }).Count -gt 0
            if ($already) { continue }

            $vendor = "Unknown"
            if ($name -match "NVIDIA") { $vendor = "NVIDIA" }
            elseif ($name -match "AMD|Radeon") { $vendor = "AMD" }
            elseif ($name -match "Intel") { $vendor = "Intel" }

            $memTotalMb = $null
            try {
                if ($ctrl.AdapterRAM -ne $null -and [double]$ctrl.AdapterRAM -gt 0) {
                    $memTotalMb = [Math]::Round(([double]$ctrl.AdapterRAM / 1MB), 2)
                }
            } catch {
                $memTotalMb = $null
            }

            $gpus += [PSCustomObject]@{
                name = $name
                vendor = $vendor
                utilization_pct = $null
                memory_total_mb = $memTotalMb
                memory_used_mb = $null
                temperature_c = $null
            }
        }
    } catch {
        # Ignore controller fallback errors.
    }

    $gpuUtilVals = @(
        $gpus |
        Where-Object { $_.utilization_pct -ne $null } |
        ForEach-Object { [double]$_.utilization_pct }
    )
    $gpuOverall = 0.0
    if ($gpuUtilVals.Count -gt 0) {
        $gpuOverall = [Math]::Round((($gpuUtilVals | Measure-Object -Average).Average), 2)
    }

    return [PSCustomObject]@{
        captured_at = (Get-Date).ToString("s")
        cpu_percent = $cpuPct
        memory = [PSCustomObject]@{
            total_gb = $memTotalGb
            used_gb = $memUsedGb
            free_gb = $memFreeGb
            used_percent = $memPct
        }
        gpu_overall_percent = $gpuOverall
        gpus = @($gpus)
    }
}

function Get-GitSnapshot {
    Push-Location $projectRoot
    try {
        $branch = ""
        $commit = ""
        $remote = ""
        $clean = $true

        try { $branch = (git branch --show-current 2>$null).Trim() } catch { $branch = "" }
        try { $commit = (git rev-parse --short HEAD 2>$null).Trim() } catch { $commit = "" }
        try { $remote = (git remote get-url origin 2>$null).Trim() } catch { $remote = "" }

        try {
            $status = @(git status --porcelain 2>$null)
            $clean = ($status.Count -eq 0)
        } catch {
            $clean = $true
        }

        return [PSCustomObject]@{
            branch = $branch
            commit = $commit
            remote = $remote
            clean = $clean
        }
    } finally {
        Pop-Location
    }
}

function Get-PhaseSnapshot {
    $docPath = Join-Path $projectRoot "documentation\DOC-070-Multi-Agent-Platform-Master-Plan.md"
    if (-not (Test-Path -LiteralPath $docPath -PathType Leaf)) {
        return @()
    }

    $rows = @()
    foreach ($line in (Get-Content -LiteralPath $docPath)) {
        if ($line -match '^\|\s*(P\d+)\s*\|\s*([^|]+)\|\s*([^|]+)\|\s*(.+?)\s*\|\s*$') {
            $rows += [PSCustomObject]@{
                phase = $Matches[1].Trim()
                status = $Matches[2].Trim()
                date = $Matches[3].Trim()
                notes = $Matches[4].Trim()
            }
        }
    }

    return @($rows)
}

function Get-OperatorMode {
    $modeFile = Join-Path $projectRoot "runtime\config\operator-mode.json"
    $mode = "interactive"
    $obj = Read-JsonFile -Path $modeFile
    if ($obj -and $obj.mode) {
        $mode = [string]$obj.mode
    }
    return $mode
}

function Get-Persona {
    $personaFile = Join-Path $projectRoot "runtime\config\persona-profile.json"
    $persona = "balanced"
    $obj = Read-JsonFile -Path $personaFile
    if ($obj -and $obj.persona) {
        $persona = [string]$obj.persona
    }
    return $persona
}

function Parse-ModelRegistryTable {
    param([string]$ReadmePath)

    $map = @{}
    if (-not (Test-Path -LiteralPath $ReadmePath -PathType Leaf)) {
        return $map
    }

    foreach ($line in (Get-Content -LiteralPath $ReadmePath)) {
        if ($line -notmatch '^\|\s*`[^`]+`\s*\|') {
            continue
        }

        $parts = @($line.Split('|') | ForEach-Object { $_.Trim() } | Where-Object { $_ -ne "" })
        if ($parts.Count -lt 6) {
            continue
        }

        $folder = $parts[0].Trim('`')
        $map[$folder] = [PSCustomObject]@{
            status = $parts[1]
            capability = $parts[2].Trim('`')
            notes = $parts[5]
        }
    }

    return $map
}

function Get-ModelSnapshot {
    $modelsRoot = Join-Path $projectRoot "Models"
    $readmePath = Join-Path $modelsRoot "README.md"

    if (-not (Test-Path -LiteralPath $modelsRoot -PathType Container)) {
        return [PSCustomObject]@{
            totals = [PSCustomObject]@{ folders = 0; gguf_files = 0; total_size_gb = 0; downloaded = 0 }
            items = @()
        }
    }

    $registry = Parse-ModelRegistryTable -ReadmePath $readmePath
    $dirs = @(Get-ChildItem -Path $modelsRoot -Directory)
    $items = @()

    foreach ($dir in $dirs) {
        $files = @(Get-ChildItem -Path $dir.FullName -Recurse -File -ErrorAction SilentlyContinue)
        $ggufFiles = @($files | Where-Object { $_.Extension -ieq ".gguf" })
        $sizeBytes = ($files | Measure-Object -Property Length -Sum).Sum
        if ($null -eq $sizeBytes) {
            $sizeBytes = 0
        }

        $status = "Unknown"
        $capability = ""
        $notes = ""
        if ($registry.ContainsKey($dir.Name)) {
            $status = [string]$registry[$dir.Name].status
            $capability = [string]$registry[$dir.Name].capability
            $notes = [string]$registry[$dir.Name].notes
        }

        $items += [PSCustomObject]@{
            folder = $dir.Name
            status = $status
            capability = $capability
            gguf_files = $ggufFiles.Count
            size_gb = [Math]::Round(([double]$sizeBytes / 1GB), 2)
            notes = $notes
        }
    }

    $totalGguf = 0
    $totalSize = 0.0
    $downloaded = 0
    foreach ($item in $items) {
        $totalGguf += [int]$item.gguf_files
        $totalSize += [double]$item.size_gb
        if ([string]$item.status -eq "Downloaded") {
            $downloaded++
        }
    }

    return [PSCustomObject]@{
        totals = [PSCustomObject]@{
            folders = $items.Count
            gguf_files = $totalGguf
            total_size_gb = [Math]::Round($totalSize, 2)
            downloaded = $downloaded
        }
        items = @($items | Sort-Object folder)
    }
}

function Get-JobSnapshot {
    $jobsRoot = Join-Path $projectRoot "runtime\jobs"
    if (-not (Test-Path -LiteralPath $jobsRoot -PathType Container)) {
        return [PSCustomObject]@{
            total = 0
            completed = 0
            incomplete = 0
            avg_token_reduction_pct = 0
            recent = @()
        }
    }

    $jobDirs = @(Get-ChildItem -Path $jobsRoot -Directory)
    $completed = 0
    $recent = @()

    foreach ($dir in $jobDirs) {
        $summaryPath = Join-Path $dir.FullName "summary.json"
        if (Test-Path -LiteralPath $summaryPath -PathType Leaf) {
            $completed++
            $summary = Read-JsonFile -Path $summaryPath
            if ($summary) {
                $reduction = 0
                try {
                    if ($summary.token_metrics -and $summary.token_metrics.reduction_pct -ne $null) {
                        $reduction = [double]$summary.token_metrics.reduction_pct
                    }
                } catch {
                    $reduction = 0
                }

                $recent += [PSCustomObject]@{
                    job_id = [string]$summary.job_id
                    task = [string]$summary.task
                    mode = [string]$summary.mode
                    persona = if ($summary.persona) { [string]$summary.persona } else { "" }
                    review_approved = [bool]$summary.review_approved
                    repair_cycles = if ($summary.repair_cycles_executed -ne $null) { [int]$summary.repair_cycles_executed } else { 0 }
                    token_reduction_pct = [Math]::Round($reduction, 2)
                    created_at = [string]$summary.created_at
                }
            }
        }
    }

    $avgReduction = 0
    if ($recent.Count -gt 0) {
        $avgMetric = $recent | Measure-Object -Property token_reduction_pct -Average
        if ($avgMetric -and $avgMetric.Average -ne $null) {
            $avgReduction = [Math]::Round([double]$avgMetric.Average, 2)
        }
    }

    $sortedRecent = @($recent | Sort-Object created_at -Descending | Select-Object -First 12)

    return [PSCustomObject]@{
        total = $jobDirs.Count
        completed = $completed
        incomplete = ($jobDirs.Count - $completed)
        avg_token_reduction_pct = $avgReduction
        recent = $sortedRecent
    }
}

function Get-MeshSnapshot {
    $registryPath = Join-Path $projectRoot "runtime\config\bridge-registry.json"
    $repairPath = Join-Path $projectRoot "runtime\logs\repair-cycle.jsonl"

    $registry = Read-JsonFile -Path $registryPath
    $bridges = @()
    if ($registry -and $registry.bridges) {
        $bridges = @($registry.bridges)
    }

    $topBridges = @(
        $bridges |
        Sort-Object weight -Descending |
        Select-Object -First 12 `
            @{Name="bridge_id";Expression={[string]$_.bridge_id}},
            @{Name="weight";Expression={[Math]::Round([double]$_.weight,4)}},
            @{Name="sample_count";Expression={[int]$_.sample_count}},
            @{Name="success_count";Expression={[int]$_.success_count}},
            @{Name="failure_count";Expression={[int]$_.failure_count}},
            @{Name="disabled";Expression={[bool]$_.disabled}},
            @{Name="last_used_at";Expression={[string]$_.last_used_at}}
    )

    $repairs = @(
        Read-JsonlTail -Path $repairPath -Last 18 |
        Select-Object `
            @{Name="timestamp";Expression={[string]$_.timestamp}},
            @{Name="job_id";Expression={[string]$_.job_id}},
            @{Name="cycle";Expression={[int]$_.cycle}},
            @{Name="status";Expression={[string]$_.status}},
            @{Name="notes";Expression={[string]$_.notes}}
    )

    return [PSCustomObject]@{
        bridge_count = $bridges.Count
        top_bridges = $topBridges
        recent_repairs = $repairs
    }
}

function Get-TradingSnapshot {
    $gatePath = Join-Path $projectRoot "trading\gates\gate-status.json"
    $statePath = Join-Path $projectRoot "trading\audit\trading-state.json"
    $auditPath = Join-Path $projectRoot "trading\audit\trade-execution.jsonl"

    $gatesObj = Read-JsonFile -Path $gatePath
    $stateObj = Read-JsonFile -Path $statePath
    $trades = @(
        Read-JsonlTail -Path $auditPath -Last 18 |
        ForEach-Object {
            [PSCustomObject]@{
                timestamp = [string]$_.timestamp
                mode = [string]$_.mode
                persona = if ($_.persona) { [string]$_.persona } else { "" }
                action = if ($_.signal -and $_.signal.action) { [string]$_.signal.action } else { "" }
                signal_source = if ($_.signal -and $_.signal.source) { [string]$_.signal.source } else { "" }
                outcome = [string]$_.outcome
                order_id = if ($_.order -and $_.order.order_id) { [string]$_.order.order_id } else { "" }
            }
        }
    )

    return [PSCustomObject]@{
        gates = if ($gatesObj -and $gatesObj.gates) { @($gatesObj.gates) } else { @() }
        state = if ($stateObj) { $stateObj } else { [PSCustomObject]@{} }
        recent_trades = $trades
    }
}

function Get-ControlProfiles {
    return @(
        [PSCustomObject]@{ id = "interaction"; name = "Interaction"; description = "Balanced interactive assistant flow for coding and daily operations." },
        [PSCustomObject]@{ id = "research"; name = "Research"; description = "Tool-heavy retrieval, evidence review, and analytical exploration mode." },
        [PSCustomObject]@{ id = "trading"; name = "Trading AI"; description = "Risk-first execution mode with forecast/news/trading governance focus." }
    )
}

function Get-PurposeOptions {
    return @(
        "general-chat",
        "coding",
        "review-veto",
        "vision",
        "memory",
        "forecast",
        "research",
        "trading-execution",
        "inactive"
    )
}

function Get-DefaultModelPurpose {
    param([string]$Folder)

    $name = $Folder.ToLowerInvariant()
    if ($name -match "coder|qwen3-coder") { return "coding" }
    if ($name -match "wideseek|phi") { return "review-veto" }
    if ($name -match "vl") { return "vision" }
    if ($name -match "embedding") { return "memory" }
    if ($name -match "tirex|moirai|forecast") { return "forecast" }
    return "general-chat"
}

function Get-ControlCenterSettings {
    $profiles = Get-ControlProfiles
    $profileIds = @($profiles | ForEach-Object { $_.id })
    $purposeOptions = Get-PurposeOptions

    $stored = Read-JsonFile -Path $controlSettingsPath

    $activeProfile = "interaction"
    if ($stored -and $stored.active_profile -and ($profileIds -contains [string]$stored.active_profile)) {
        $activeProfile = [string]$stored.active_profile
    }

    $missionActive = $false
    if ($stored -and (Test-HasProperty -Object $stored -Name "mission_active")) {
        $missionActive = [bool]$stored.mission_active
    }

    $activatedAt = ""
    if ($stored -and $stored.activated_at) {
        $activatedAt = [string]$stored.activated_at
    }

    $storedMap = @{}
    if ($stored -and $stored.models) {
        foreach ($m in @($stored.models)) {
            if ($m.folder) {
                $storedMap[[string]$m.folder] = $m
            }
        }
    }

    $modelSnapshot = Get-ModelSnapshot
    $models = @()

    foreach ($item in @($modelSnapshot.items)) {
        $folder = [string]$item.folder
        $enabled = ([string]$item.status -eq "Downloaded")
        $purpose = Get-DefaultModelPurpose -Folder $folder

        if ($storedMap.ContainsKey($folder)) {
            $storedEntry = $storedMap[$folder]
            if (Test-HasProperty -Object $storedEntry -Name "enabled") {
                $enabled = [bool]$storedEntry.enabled
            }
            if ($storedEntry.purpose -and ($purposeOptions -contains [string]$storedEntry.purpose)) {
                $purpose = [string]$storedEntry.purpose
            }
        }

        $models += [PSCustomObject]@{
            folder = $folder
            enabled = $enabled
            purpose = $purpose
            status = [string]$item.status
            gguf_files = [int]$item.gguf_files
            size_gb = [double]$item.size_gb
        }
    }

    return [PSCustomObject]@{
        schema_version = "1.0.0"
        active_profile = $activeProfile
        mission_active = $missionActive
        activated_at = $activatedAt
        updated_at = if ($stored -and $stored.updated_at) { [string]$stored.updated_at } else { "" }
        profiles = $profiles
        purpose_options = $purposeOptions
        models = @($models)
    }
}

function Save-ControlCenterSettings {
    param(
        [psobject]$Incoming
    )

    $current = Get-ControlCenterSettings
    $profileIds = @($current.profiles | ForEach-Object { $_.id })
    $purposeOptions = @($current.purpose_options)

    $activeProfile = [string]$current.active_profile
    if ($Incoming -and $Incoming.active_profile -and ($profileIds -contains [string]$Incoming.active_profile)) {
        $activeProfile = [string]$Incoming.active_profile
    }

    $missionActive = [bool]$current.mission_active
    if ($Incoming -and (Test-HasProperty -Object $Incoming -Name "mission_active")) {
        $missionActive = [bool]$Incoming.mission_active
    }

    $activatedAt = [string]$current.activated_at
    if ($Incoming -and $Incoming.activated_at) {
        $activatedAt = [string]$Incoming.activated_at
    }
    if ($missionActive -and [string]::IsNullOrWhiteSpace($activatedAt)) {
        $activatedAt = (Get-Date).ToString("s")
    }

    $incomingMap = @{}
    if ($Incoming -and $Incoming.models) {
        foreach ($m in @($Incoming.models)) {
            if ($m.folder) {
                $incomingMap[[string]$m.folder] = $m
            }
        }
    }

    $persistModels = @()
    foreach ($m in @($current.models)) {
        $folder = [string]$m.folder
        $enabled = [bool]$m.enabled
        $purpose = [string]$m.purpose

        if ($incomingMap.ContainsKey($folder)) {
            $incomingModel = $incomingMap[$folder]
            if (Test-HasProperty -Object $incomingModel -Name "enabled") {
                $enabled = [bool]$incomingModel.enabled
            }
            if ($incomingModel.purpose -and ($purposeOptions -contains [string]$incomingModel.purpose)) {
                $purpose = [string]$incomingModel.purpose
            }
        }

        $persistModels += [PSCustomObject]@{
            folder = $folder
            enabled = $enabled
            purpose = $purpose
        }
    }

    $persist = [PSCustomObject]@{
        schema_version = "1.0.0"
        active_profile = $activeProfile
        mission_active = $missionActive
        activated_at = $activatedAt
        updated_at = (Get-Date).ToString("s")
        models = @($persistModels)
    }

    Write-JsonFile -Path $controlSettingsPath -Object $persist
    return (Get-ControlCenterSettings)
}

function Invoke-TerminalCommand {
    param(
        [string]$Command,
        [int]$TimeoutSec = 20
    )

    if ([string]::IsNullOrWhiteSpace($Command)) {
        return [PSCustomObject]@{
            command = $Command
            exit_code = -1
            timed_out = $false
            duration_ms = 0
            stdout = ""
            stderr = "Command is empty."
        }
    }

    if ($TimeoutSec -lt 1) { $TimeoutSec = 1 }
    if ($TimeoutSec -gt 120) { $TimeoutSec = 120 }

    $encoded = [Convert]::ToBase64String([System.Text.Encoding]::Unicode.GetBytes($Command))

    $psi = New-Object System.Diagnostics.ProcessStartInfo
    $psi.FileName = "powershell.exe"
    $psi.Arguments = "-NoProfile -ExecutionPolicy Bypass -EncodedCommand $encoded"
    $psi.WorkingDirectory = $projectRoot
    $psi.RedirectStandardOutput = $true
    $psi.RedirectStandardError = $true
    $psi.UseShellExecute = $false
    $psi.CreateNoWindow = $true

    $proc = New-Object System.Diagnostics.Process
    $proc.StartInfo = $psi

    $sw = [System.Diagnostics.Stopwatch]::StartNew()
    $null = $proc.Start()
    $finished = $proc.WaitForExit($TimeoutSec * 1000)

    if (-not $finished) {
        try { $proc.Kill() } catch {}
        $sw.Stop()
        return [PSCustomObject]@{
            command = $Command
            exit_code = -1
            timed_out = $true
            duration_ms = [int]$sw.ElapsedMilliseconds
            stdout = ""
            stderr = "Command timed out after $TimeoutSec seconds."
        }
    }

    $stdout = $proc.StandardOutput.ReadToEnd()
    $stderr = $proc.StandardError.ReadToEnd()
    $sw.Stop()

    return [PSCustomObject]@{
        command = $Command
        exit_code = [int]$proc.ExitCode
        timed_out = $false
        duration_ms = [int]$sw.ElapsedMilliseconds
        stdout = $stdout
        stderr = $stderr
    }
}

function Get-StatusPayload {
    $control = Get-ControlCenterSettings
    return [PSCustomObject]@{
        generated_at = (Get-Date).ToString("s")
        uptime_sec = [int]((Get-Date) - $script:DashboardStartedAt).TotalSeconds
        project_root = $projectRoot
        git = Get-GitSnapshot
        operator_mode = Get-OperatorMode
        persona = Get-Persona
        phases = Get-PhaseSnapshot
        jobs = Get-JobSnapshot
        mesh = Get-MeshSnapshot
        models = Get-ModelSnapshot
        trading = Get-TradingSnapshot
        control = $control
        security = Get-TerminalSecuritySummary
        system = Get-SystemTelemetry
        api_metrics = Get-ApiMetricsSnapshot
    }
}

function Write-ResponseText {
    param(
        [System.Net.HttpListenerResponse]$Response,
        [string]$Body,
        [string]$ContentType = "text/plain; charset=utf-8",
        [int]$StatusCode = 200
    )

    $bytes = [System.Text.Encoding]::UTF8.GetBytes($Body)
    $Response.StatusCode = $StatusCode
    $Response.ContentType = $ContentType
    $Response.ContentLength64 = $bytes.Length
    $Response.OutputStream.Write($bytes, 0, $bytes.Length)
    $Response.OutputStream.Close()
}

function Write-ResponseJson {
    param(
        [System.Net.HttpListenerResponse]$Response,
        [psobject]$Object,
        [int]$StatusCode = 200
    )

    $json = $Object | ConvertTo-Json -Depth 30
    Write-ResponseText -Response $Response -Body $json -ContentType "application/json; charset=utf-8" -StatusCode $StatusCode
}

function Write-ResponseFile {
    param(
        [System.Net.HttpListenerResponse]$Response,
        [string]$Path
    )

    if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) {
        Write-ResponseText -Response $Response -Body "Not Found" -StatusCode 404
        return
    }

    $ext = [System.IO.Path]::GetExtension($Path).ToLowerInvariant()
    $contentType = switch ($ext) {
        ".html" { "text/html; charset=utf-8" }
        ".css" { "text/css; charset=utf-8" }
        ".js" { "application/javascript; charset=utf-8" }
        ".json" { "application/json; charset=utf-8" }
        default { "application/octet-stream" }
    }

    $raw = [System.IO.File]::ReadAllBytes($Path)
    $Response.StatusCode = 200
    $Response.ContentType = $contentType
    $Response.ContentLength64 = $raw.Length
    $Response.OutputStream.Write($raw, 0, $raw.Length)
    $Response.OutputStream.Close()
}

$prefix = "http://$BindAddress`:$Port/"
$listener = New-Object System.Net.HttpListener
$listener.Prefixes.Add($prefix)

try {
    $listener.Start()
} catch {
    Write-Error "Failed to start dashboard server on $prefix. $($_.Exception.Message)"
    exit 1
}

Write-Host "DnA AI visual dashboard running at $prefix" -ForegroundColor Green
Write-Host "Open settings page: $prefix`settings.html" -ForegroundColor Cyan
Write-Host "Press Ctrl+C to stop." -ForegroundColor Yellow

if ($OpenBrowser) {
    Start-Process "$prefix`settings.html" | Out-Null
}

try {
    while ($listener.IsListening) {
        $context = $listener.GetContext()
        $request = $context.Request
        $response = $context.Response

        $path = $request.Url.AbsolutePath.TrimStart('/')
        if ([string]::IsNullOrWhiteSpace($path)) {
            $path = "settings.html"
        }
        $requestSw = [System.Diagnostics.Stopwatch]::StartNew()

        try {
            if ($path -ieq "api/health") {
                Write-ResponseJson -Response $response -Object ([PSCustomObject]@{ status = "ok" })
                Complete-ApiMetric -Endpoint "api/health" -Stopwatch $requestSw -StatusCode 200
                continue
            }

            if ($path -ieq "api/status") {
                Write-ResponseJson -Response $response -Object (Get-StatusPayload)
                Complete-ApiMetric -Endpoint "api/status" -Stopwatch $requestSw -StatusCode 200
                continue
            }

            if ($path -ieq "api/security") {
                Write-ResponseJson -Response $response -Object ([PSCustomObject]@{ security = Get-TerminalSecuritySummary })
                Complete-ApiMetric -Endpoint "api/security" -Stopwatch $requestSw -StatusCode 200
                continue
            }

            if ($path -ieq "api/settings") {
                if ($request.HttpMethod -ieq "GET") {
                    Write-ResponseJson -Response $response -Object (Get-ControlCenterSettings)
                    Complete-ApiMetric -Endpoint "api/settings:get" -Stopwatch $requestSw -StatusCode 200
                    continue
                }
                if ($request.HttpMethod -ieq "POST") {
                    $incoming = Read-RequestJson -Request $request
                    $saved = Save-ControlCenterSettings -Incoming $incoming
                    Write-ResponseJson -Response $response -Object ([PSCustomObject]@{ ok = $true; settings = $saved })
                    Complete-ApiMetric -Endpoint "api/settings:post" -Stopwatch $requestSw -StatusCode 200
                    continue
                }

                Write-ResponseJson -Response $response -Object ([PSCustomObject]@{ ok = $false; error = "Method Not Allowed" }) -StatusCode 405
                Complete-ApiMetric -Endpoint "api/settings" -Stopwatch $requestSw -StatusCode 405
                continue
            }

            if ($path -ieq "api/activate") {
                if ($request.HttpMethod -ine "POST") {
                    Write-ResponseJson -Response $response -Object ([PSCustomObject]@{ ok = $false; error = "Method Not Allowed" }) -StatusCode 405
                    Complete-ApiMetric -Endpoint "api/activate" -Stopwatch $requestSw -StatusCode 405
                    continue
                }

                $incoming = Read-RequestJson -Request $request
                $payload = [PSCustomObject]@{
                    active_profile = if ($incoming -and $incoming.active_profile) { [string]$incoming.active_profile } else { "interaction" }
                    mission_active = $true
                    activated_at = (Get-Date).ToString("s")
                    models = if ($incoming -and $incoming.models) { @($incoming.models) } else { @() }
                }

                $saved = Save-ControlCenterSettings -Incoming $payload
                $missionUrl = "/mission.html?profile=$($saved.active_profile)"
                Write-ResponseJson -Response $response -Object ([PSCustomObject]@{ ok = $true; active_profile = $saved.active_profile; mission_url = $missionUrl; settings = $saved })
                Complete-ApiMetric -Endpoint "api/activate" -Stopwatch $requestSw -StatusCode 200
                continue
            }

            if ($path -ieq "api/terminal") {
                if ($request.HttpMethod -ine "POST") {
                    Write-ResponseJson -Response $response -Object ([PSCustomObject]@{ ok = $false; error = "Method Not Allowed" }) -StatusCode 405
                    Complete-ApiMetric -Endpoint "api/terminal" -Stopwatch $requestSw -StatusCode 405
                    continue
                }

                $incoming = Read-RequestJson -Request $request
                $command = ""
                $timeoutSec = 20

                if ($incoming -and $incoming.command) {
                    $command = [string]$incoming.command
                }
                if ($incoming -and (Test-HasProperty -Object $incoming -Name "timeout_sec")) {
                    try { $timeoutSec = [int]$incoming.timeout_sec } catch { $timeoutSec = 20 }
                }

                $decision = Test-TerminalCommandPolicy -Command $command -Request $request
                if (-not $decision.allowed) {
                    Write-ResponseJson -Response $response -Object ([PSCustomObject]@{
                        ok = $false
                        error = $decision.error
                        security = Get-TerminalSecuritySummary
                    }) -StatusCode ([int]$decision.status_code)
                    Complete-ApiMetric -Endpoint "api/terminal" -Stopwatch $requestSw -StatusCode ([int]$decision.status_code)
                    continue
                }

                $maxTimeout = [int]$decision.max_timeout_sec
                if ($maxTimeout -lt 1) { $maxTimeout = 1 }
                if ($timeoutSec -gt $maxTimeout) {
                    $timeoutSec = $maxTimeout
                }

                $result = Invoke-TerminalCommand -Command $command -TimeoutSec $timeoutSec
                Write-ResponseJson -Response $response -Object ([PSCustomObject]@{
                    ok = $true
                    result = $result
                    security = Get-TerminalSecuritySummary
                })
                Complete-ApiMetric -Endpoint "api/terminal" -Stopwatch $requestSw -StatusCode 200
                continue
            }

            if ($path -in @("index.html", "settings.html", "mission.html", "terminal.html", "styles.css", "settings.js", "mission.js", "terminal.js", "app.js")) {
                $filePath = Join-Path $uiRoot $path
                Write-ResponseFile -Response $response -Path $filePath
                Complete-ApiMetric -Endpoint "static/$path" -Stopwatch $requestSw -StatusCode 200
                continue
            }

            Write-ResponseText -Response $response -Body "Not Found" -StatusCode 404
            Complete-ApiMetric -Endpoint "404" -Stopwatch $requestSw -StatusCode 404
        } catch {
            try {
                Write-ResponseJson -Response $response -Object ([PSCustomObject]@{
                    ok = $false
                    error = $_.Exception.Message
                }) -StatusCode 500
            } catch {
                # response might already be closed
            }

            Complete-ApiMetric -Endpoint "internal-error" -Stopwatch $requestSw -StatusCode 500
        }
    }
} finally {
    if ($listener.IsListening) {
        $listener.Stop()
    }
    $listener.Close()
}
