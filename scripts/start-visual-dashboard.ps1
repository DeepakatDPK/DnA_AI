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
    $llamaRuntime = Get-LlamaServerRuntime
    $liveMap = @{}
    foreach ($folder in @($llamaRuntime.live_model_folders)) {
        if (-not [string]::IsNullOrWhiteSpace([string]$folder)) {
            $liveMap[[string]$folder.ToLowerInvariant()] = $true
        }
    }

    $dirs = @(Get-ChildItem -Path $modelsRoot -Directory)
    $items = @()

    foreach ($dir in $dirs) {
        $files = @(Get-ChildItem -Path $dir.FullName -Recurse -File -ErrorAction SilentlyContinue)
        $ggufFiles = @($files | Where-Object { $_.Extension -ieq ".gguf" })
        $sizeBytes = ($files | Measure-Object -Property Length -Sum).Sum
        if ($null -eq $sizeBytes) {
            $sizeBytes = 0
        }

        $availabilityStatus = "Unknown"
        $capability = ""
        $notes = ""
        if ($registry.ContainsKey($dir.Name)) {
            $availabilityStatus = [string]$registry[$dir.Name].status
            $capability = [string]$registry[$dir.Name].capability
            $notes = [string]$registry[$dir.Name].notes
        }

        $runtimeStatus = "Offline"
        if ($liveMap.ContainsKey($dir.Name.ToLowerInvariant())) {
            $runtimeStatus = "Live"
        }

        $items += [PSCustomObject]@{
            folder = $dir.Name
            status = $runtimeStatus
            availability_status = $availabilityStatus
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
        if ([string]$item.availability_status -eq "Downloaded") {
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

function Get-DefaultModePolicies {
    return @(
        [PSCustomObject]@{
            profile_id = "interaction"
            max_live_models = 2
            allowed_purposes = @("general-chat", "coding", "review-veto")
            preferred_folders = @("Phi-3.5-mini-instruct-Q5_K_M", "WideSeek-R1-4b.Q5_K_M", "Qwen3-Coder-30B-A3B-Instruct-Q5_K_M")
            description = "Coding and daily interaction with planner + fast reviewer."
        },
        [PSCustomObject]@{
            profile_id = "research"
            max_live_models = 2
            allowed_purposes = @("research", "vision", "memory", "coding", "general-chat")
            preferred_folders = @("Qwen3-Embedding-0.6B-GGUF", "Qwen2.5-VL-7B-Instruct-Q5_K_M", "Phi-3.5-mini-instruct-Q5_K_M")
            description = "Retrieval-heavy and evidence exploration mode with visual + memory support."
        },
        [PSCustomObject]@{
            profile_id = "trading"
            max_live_models = 3
            allowed_purposes = @("trading-execution", "forecast", "review-veto", "memory")
            preferred_folders = @("WideSeek-R1-4b.Q5_K_M", "Qwen3-Embedding-0.6B-GGUF", "Phi-3.5-mini-instruct-Q5_K_M")
            description = "Trading runtime with veto and memory-focused reasoning flow."
        }
    )
}

function Get-DefaultLaunchActivities {
    return @(
        [PSCustomObject]@{
            id = "interaction-session"
            name = "Interaction Session"
            profile_id = "interaction"
            description = "Chat + coding assistant workflow."
        },
        [PSCustomObject]@{
            id = "research-sprint"
            name = "Research Sprint"
            profile_id = "research"
            description = "Research and analysis workflow."
        },
        [PSCustomObject]@{
            id = "trading-runtime"
            name = "Trading Runtime"
            profile_id = "trading"
            description = "Trading-focused execution workflow."
        }
    )
}

function Get-ModePolicyByProfile {
    param(
        [string]$ProfileId
    )

    foreach ($policy in @(Get-DefaultModePolicies)) {
        if ([string]$policy.profile_id -ieq [string]$ProfileId) {
            return $policy
        }
    }

    return (Get-DefaultModePolicies | Select-Object -First 1)
}

function Get-LaunchActivityById {
    param(
        [string]$ActivityId
    )

    foreach ($activity in @(Get-DefaultLaunchActivities)) {
        if ([string]$activity.id -ieq [string]$ActivityId) {
            return $activity
        }
    }

    return (Get-DefaultLaunchActivities | Select-Object -First 1)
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

function Test-DirectoryInPath {
    param(
        [string]$DirectoryPath
    )

    if ([string]::IsNullOrWhiteSpace($DirectoryPath)) {
        return $false
    }

    $target = [string]$DirectoryPath
    if ($target.EndsWith("\")) {
        $target = $target.TrimEnd("\")
    }

    foreach ($entry in @($env:Path -split ";")) {
        if ([string]::IsNullOrWhiteSpace($entry)) {
            continue
        }
        $candidate = [string]$entry
        if ($candidate.EndsWith("\")) {
            $candidate = $candidate.TrimEnd("\")
        }
        if ($candidate -ieq $target) {
            return $true
        }
    }

    return $false
}

function Get-LlamaServerRuntime {
    $instances = @()

    $procs = @()
    try {
        $procs = @(Get-CimInstance Win32_Process -Filter "Name='llama-server.exe'" -ErrorAction SilentlyContinue)
    } catch {
        $procs = @()
    }

    foreach ($proc in $procs) {
        $cmd = [string]$proc.CommandLine
        if ([string]::IsNullOrWhiteSpace($cmd)) {
            continue
        }

        $modelPath = ""
        $alias = ""
        $port = 8080

        if ($cmd -match '(?i)(?:^|\s)-m\s+("([^"]+)"|(\S+))') {
            $modelPath = if ($Matches[2]) { [string]$Matches[2] } else { [string]$Matches[3] }
        }
        if ($cmd -match '(?i)(?:^|\s)-a\s+("([^"]+)"|(\S+))') {
            $alias = if ($Matches[2]) { [string]$Matches[2] } else { [string]$Matches[3] }
        }
        if ($cmd -match '(?i)(?:^|\s)--port\s+(\d+)') {
            try {
                $port = [int]$Matches[1]
            } catch {
                $port = 8080
            }
        }

        $modelFolder = ""
        if (-not [string]::IsNullOrWhiteSpace($modelPath)) {
            try {
                $resolvedModel = $modelPath
                if (Test-Path -LiteralPath $modelPath) {
                    $resolvedModel = (Resolve-Path -LiteralPath $modelPath).Path
                }
                $parentDir = Split-Path -Parent $resolvedModel
                if (-not [string]::IsNullOrWhiteSpace($parentDir)) {
                    $modelFolder = Split-Path -Leaf $parentDir
                }
            } catch {
                $modelFolder = ""
            }
        }

        $instances += [PSCustomObject]@{
            pid = [int]$proc.ProcessId
            model_path = $modelPath
            model_folder = $modelFolder
            alias = $alias
            port = $port
            command_line = $cmd
        }
    }

    $liveFolders = @(
        $instances |
        Where-Object { -not [string]::IsNullOrWhiteSpace([string]$_.model_folder) } |
        Select-Object -ExpandProperty model_folder -Unique
    )
    $ports = @(
        $instances |
        Select-Object -ExpandProperty port -Unique |
        Sort-Object
    )
    $aliases = @(
        $instances |
        Where-Object { -not [string]::IsNullOrWhiteSpace([string]$_.alias) } |
        Select-Object -ExpandProperty alias -Unique
    )

    return [PSCustomObject]@{
        running = ($instances.Count -gt 0)
        process_count = $instances.Count
        instances = @($instances)
        live_model_folders = @($liveFolders)
        ports = @($ports)
        aliases = @($aliases)
    }
}

function Get-FirstGgufFromFolder {
    param(
        [string]$FolderPath
    )

    if (-not (Test-Path -LiteralPath $FolderPath -PathType Container)) {
        return ""
    }

    $gguf = @(Get-ChildItem -Path $FolderPath -Recurse -File -Filter *.gguf -ErrorAction SilentlyContinue | Sort-Object FullName)
    if (-not $gguf) {
        return ""
    }

    $nonShard = @($gguf | Where-Object { $_.Name -notmatch '-\d{5}-of-\d{5}\.gguf$' })
    if ($nonShard.Count -gt 0) {
        return [string]$nonShard[0].FullName
    }

    return [string]$gguf[0].FullName
}

function Resolve-ActivationModelPath {
    param(
        [psobject]$Settings
    )

    $modelsRoot = Join-Path $projectRoot "Models"
    $orderedFolders = @()

    if ($Settings -and $Settings.models) {
        foreach ($m in @($Settings.models | Where-Object { [bool]$_.enabled -eq $true })) {
            if ($m.folder) {
                $orderedFolders += [string]$m.folder
            }
        }
    }

    foreach ($folder in $orderedFolders) {
        $candidateFolder = Join-Path $modelsRoot $folder
        $path = Get-FirstGgufFromFolder -FolderPath $candidateFolder
        if (-not [string]::IsNullOrWhiteSpace($path)) {
            return $path
        }
    }

    return ""
}

function Convert-ToAliasSlug {
    param(
        [string]$Text
    )

    if ([string]::IsNullOrWhiteSpace($Text)) {
        return "model"
    }

    $slug = $Text.ToLowerInvariant()
    $slug = [regex]::Replace($slug, "[^a-z0-9]+", "-")
    $slug = $slug.Trim("-")
    if ([string]::IsNullOrWhiteSpace($slug)) {
        $slug = "model"
    }
    return $slug
}

function Resolve-ActivationLaunchPlan {
    param(
        [psobject]$Settings,
        [string]$ProfileId = "",
        [string]$ActivityId = ""
    )

    $targetProfile = if ([string]::IsNullOrWhiteSpace($ProfileId)) {
        if ($Settings -and $Settings.active_profile) { [string]$Settings.active_profile } else { "interaction" }
    } else {
        [string]$ProfileId
    }

    $resolvedActivity = $null
    if (-not [string]::IsNullOrWhiteSpace($ActivityId)) {
        $resolvedActivity = Get-LaunchActivityById -ActivityId $ActivityId
    } elseif ($Settings -and $Settings.selected_activity) {
        $resolvedActivity = Get-LaunchActivityById -ActivityId ([string]$Settings.selected_activity)
    } else {
        $resolvedActivity = Get-LaunchActivityById -ActivityId ""
    }

    if ($resolvedActivity -and $resolvedActivity.profile_id) {
        $targetProfile = [string]$resolvedActivity.profile_id
    }

    $policy = Get-ModePolicyByProfile -ProfileId $targetProfile
    $allowedPurposes = @($policy.allowed_purposes | ForEach-Object { [string]$_ })
    $preferredFolders = @($policy.preferred_folders | ForEach-Object { [string]$_ })
    $preferredLookup = @{}
    for ($i = 0; $i -lt $preferredFolders.Count; $i++) {
        $preferredLookup[$preferredFolders[$i].ToLowerInvariant()] = $i
    }

    $maxLiveModels = 1
    try { $maxLiveModels = [int]$policy.max_live_models } catch { $maxLiveModels = 1 }
    if ($maxLiveModels -lt 1) {
        $maxLiveModels = 1
    }

    $basePort = 8091
    if ($Settings -and (Test-HasProperty -Object $Settings -Name "local_server_base_port")) {
        try {
            $candidate = [int]$Settings.local_server_base_port
            if ($candidate -ge 1 -and $candidate -le 65535) {
                $basePort = $candidate
            }
        } catch {
            $basePort = 8091
        }
    } elseif ($Settings -and (Test-HasProperty -Object $Settings -Name "local_server_port")) {
        try {
            $candidate = [int]$Settings.local_server_port
            if ($candidate -ge 1 -and $candidate -le 65535) {
                $basePort = $candidate
            }
        } catch {
            $basePort = 8091
        }
    }

    $aliasPrefix = "local-llm"
    if ($Settings -and $Settings.local_server_alias) {
        $aliasPrefix = [string]$Settings.local_server_alias
    }
    if ([string]::IsNullOrWhiteSpace($aliasPrefix)) {
        $aliasPrefix = "local-llm"
    }

    $enabledModels = @()
    if ($Settings -and $Settings.models) {
        $enabledModels = @(
            $Settings.models |
            Where-Object { [bool]$_.enabled -eq $true -and [bool]$_.downloaded -eq $true }
        )
    }

    $modelsRoot = Join-Path $projectRoot "Models"
    $candidates = @()
    foreach ($m in $enabledModels) {
        $folder = [string]$m.folder
        if ([string]::IsNullOrWhiteSpace($folder)) {
            continue
        }
        $folderPath = Join-Path $modelsRoot $folder
        $modelPath = Get-FirstGgufFromFolder -FolderPath $folderPath
        if ([string]::IsNullOrWhiteSpace($modelPath)) {
            continue
        }

        $purpose = if ($m.purpose) { [string]$m.purpose } else { "general-chat" }
        $sizeGb = 0.0
        try { $sizeGb = [double]$m.size_gb } catch { $sizeGb = 0.0 }
        if ($sizeGb -le 0 -and (Test-Path -LiteralPath $modelPath -PathType Leaf)) {
            try { $sizeGb = [Math]::Round(((Get-Item -LiteralPath $modelPath).Length / 1GB), 2) } catch { $sizeGb = 0.0 }
        }

        $prefRank = 9999
        if ($preferredLookup.ContainsKey($folder.ToLowerInvariant())) {
            $prefRank = [int]$preferredLookup[$folder.ToLowerInvariant()]
        }

        $purposeAllowed = $false
        if ($allowedPurposes.Count -eq 0) {
            $purposeAllowed = $true
        } else {
            $purposeAllowed = ($allowedPurposes -contains $purpose)
        }

        $candidates += [PSCustomObject]@{
            folder = $folder
            purpose = $purpose
            size_gb = $sizeGb
            model_path = $modelPath
            preferred_rank = $prefRank
            purpose_allowed = $purposeAllowed
        }
    }

    $ordered = @(
        $candidates |
        Sort-Object -Property `
            @{ Expression = { if ($_.purpose_allowed) { 0 } else { 1 } } }, `
            @{ Expression = "preferred_rank"; Ascending = $true }, `
            @{ Expression = "size_gb"; Ascending = $true }, `
            @{ Expression = "folder"; Ascending = $true }
    )

    $selected = @()
    $seen = @{}
    foreach ($item in $ordered) {
        if ($selected.Count -ge $maxLiveModels) {
            break
        }
        $key = [string]$item.folder
        if ($seen.ContainsKey($key)) {
            continue
        }
        $seen[$key] = $true
        $selected += $item
    }

    $launchModels = @()
    for ($i = 0; $i -lt $selected.Count; $i++) {
        $item = $selected[$i]
        $port = $basePort + $i
        if ($port -gt 65535) {
            break
        }
        $alias = "{0}-{1}" -f $aliasPrefix, (Convert-ToAliasSlug -Text ([string]$item.folder))

        $launchModels += [PSCustomObject]@{
            folder = [string]$item.folder
            purpose = [string]$item.purpose
            size_gb = [double]$item.size_gb
            model_path = [string]$item.model_path
            port = [int]$port
            alias = [string]$alias
        }
    }

    return [PSCustomObject]@{
        profile_id = [string]$targetProfile
        activity_id = if ($resolvedActivity) { [string]$resolvedActivity.id } else { "" }
        activity_name = if ($resolvedActivity) { [string]$resolvedActivity.name } else { "" }
        policy = $policy
        base_port = [int]$basePort
        max_live_models = [int]$maxLiveModels
        candidate_count = $candidates.Count
        launch_models = @($launchModels)
    }
}

function Get-ApiModels {
    param(
        [string]$ApiBaseUrl
    )

    try {
        return (Invoke-RestMethod -Method Get -Uri ($ApiBaseUrl + "/models") -TimeoutSec 3)
    } catch {
        return $null
    }
}

function Test-ApiAlias {
    param(
        [psobject]$ModelsResponse,
        [string]$Alias
    )

    if (-not $ModelsResponse) {
        return $false
    }

    if ($ModelsResponse.data) {
        foreach ($entry in @($ModelsResponse.data)) {
            if ([string]$entry.id -ieq $Alias) {
                return $true
            }
            foreach ($a in @($entry.aliases)) {
                if ([string]$a -ieq $Alias) {
                    return $true
                }
            }
        }
    }

    if ($ModelsResponse.models) {
        foreach ($entry in @($ModelsResponse.models)) {
            if ([string]$entry.name -ieq $Alias -or [string]$entry.model -ieq $Alias) {
                return $true
            }
        }
    }

    return $false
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

    $localServerPort = 8091
    if ($stored -and (Test-HasProperty -Object $stored -Name "local_server_port")) {
        try {
            $candidatePort = [int]$stored.local_server_port
            if ($candidatePort -ge 1 -and $candidatePort -le 65535) {
                $localServerPort = $candidatePort
            }
        } catch {
            $localServerPort = 8091
        }
    }

    $localServerBasePort = $localServerPort
    if ($stored -and (Test-HasProperty -Object $stored -Name "local_server_base_port")) {
        try {
            $candidateBasePort = [int]$stored.local_server_base_port
            if ($candidateBasePort -ge 1 -and $candidateBasePort -le 65535) {
                $localServerBasePort = $candidateBasePort
            }
        } catch {
            $localServerBasePort = $localServerPort
        }
    }

    $localServerAlias = "local-llm"
    if ($stored -and $stored.local_server_alias) {
        $localServerAlias = [string]$stored.local_server_alias
    }

    $performanceProfile = "dynamic-max"
    if ($stored -and $stored.performance_profile) {
        $candidate = ([string]$stored.performance_profile).ToLowerInvariant()
        if ($candidate -in @("nvidia-max", "dynamic-max", "balanced", "cpu-only")) {
            $performanceProfile = $candidate
        }
    }

    $autoStartLocalServer = $true
    if ($stored -and (Test-HasProperty -Object $stored -Name "auto_start_local_server")) {
        $autoStartLocalServer = [bool]$stored.auto_start_local_server
    }

    $launchActivities = @(Get-DefaultLaunchActivities)
    $selectedActivity = [string]$launchActivities[0].id
    if ($stored -and $stored.selected_activity) {
        $candidateActivity = [string]$stored.selected_activity
        foreach ($activity in $launchActivities) {
            if ([string]$activity.id -ieq $candidateActivity) {
                $selectedActivity = [string]$activity.id
                break
            }
        }
    }

    $modePolicies = @(Get-DefaultModePolicies)

    $storedMap = @{}
    if ($stored -and $stored.models) {
        foreach ($m in @($stored.models)) {
            if ($m.folder) {
                $storedMap[[string]$m.folder] = $m
            }
        }
    }

    $modelSnapshot = Get-ModelSnapshot
    $llamaRuntime = Get-LlamaServerRuntime
    $liveMap = @{}
    foreach ($folder in @($llamaRuntime.live_model_folders)) {
        if (-not [string]::IsNullOrWhiteSpace([string]$folder)) {
            $liveMap[[string]$folder.ToLowerInvariant()] = $true
        }
    }
    $models = @()

    foreach ($item in @($modelSnapshot.items)) {
        $folder = [string]$item.folder
        $isDownloaded = ([int]$item.gguf_files -gt 0 -or [string]$item.availability_status -eq "Downloaded")
        $enabled = $isDownloaded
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

        $runtimeStatus = "Offline"
        if ($liveMap.ContainsKey($folder.ToLowerInvariant())) {
            $runtimeStatus = "Live"
        }

        $models += [PSCustomObject]@{
            folder = $folder
            enabled = $enabled
            purpose = $purpose
            status = $runtimeStatus
            availability_status = [string]$item.availability_status
            downloaded = [bool]$isDownloaded
            gguf_files = [int]$item.gguf_files
            size_gb = [double]$item.size_gb
        }
    }

    return [PSCustomObject]@{
        schema_version = "1.0.0"
        active_profile = $activeProfile
        mission_active = $missionActive
        activated_at = $activatedAt
        local_server_port = $localServerPort
        local_server_base_port = $localServerBasePort
        local_server_alias = $localServerAlias
        performance_profile = $performanceProfile
        auto_start_local_server = $autoStartLocalServer
        selected_activity = $selectedActivity
        launch_activities = $launchActivities
        mode_policies = $modePolicies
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
    if ($Incoming -and (Test-HasProperty -Object $Incoming -Name "activated_at")) {
        $activatedAt = [string]$Incoming.activated_at
    }
    if ($missionActive -and [string]::IsNullOrWhiteSpace($activatedAt)) {
        $activatedAt = (Get-Date).ToString("s")
    }

    $localServerPort = 8091
    if ($current -and (Test-HasProperty -Object $current -Name "local_server_port")) {
        try {
            $localServerPort = [int]$current.local_server_port
        } catch {
            $localServerPort = 8091
        }
    }

    $localServerBasePort = $localServerPort
    if ($current -and (Test-HasProperty -Object $current -Name "local_server_base_port")) {
        try {
            $localServerBasePort = [int]$current.local_server_base_port
        } catch {
            $localServerBasePort = $localServerPort
        }
    }
    if ($Incoming -and (Test-HasProperty -Object $Incoming -Name "local_server_base_port")) {
        try {
            $candidateBasePort = [int]$Incoming.local_server_base_port
            if ($candidateBasePort -ge 1 -and $candidateBasePort -le 65535) {
                $localServerBasePort = $candidateBasePort
            }
        } catch {
            # Keep current/default.
        }
    }
    if ($Incoming -and (Test-HasProperty -Object $Incoming -Name "local_server_port")) {
        try {
            $candidatePort = [int]$Incoming.local_server_port
            if ($candidatePort -ge 1 -and $candidatePort -le 65535) {
                $localServerPort = $candidatePort
            }
        } catch {
            # Keep current/default.
        }
    }

    $localServerAlias = "local-llm"
    if ($current -and $current.local_server_alias) {
        $localServerAlias = [string]$current.local_server_alias
    }
    if ($Incoming -and $Incoming.local_server_alias) {
        $localServerAlias = [string]$Incoming.local_server_alias
    }

    $performanceProfile = "dynamic-max"
    if ($current -and $current.performance_profile) {
        $performanceProfile = [string]$current.performance_profile
    }
    if ($Incoming -and $Incoming.performance_profile) {
        $candidateProfile = ([string]$Incoming.performance_profile).ToLowerInvariant()
        if ($candidateProfile -in @("nvidia-max", "dynamic-max", "balanced", "cpu-only")) {
            $performanceProfile = $candidateProfile
        }
    }

    $autoStartLocalServer = $true
    if ($current -and (Test-HasProperty -Object $current -Name "auto_start_local_server")) {
        $autoStartLocalServer = [bool]$current.auto_start_local_server
    }
    if ($Incoming -and (Test-HasProperty -Object $Incoming -Name "auto_start_local_server")) {
        $autoStartLocalServer = [bool]$Incoming.auto_start_local_server
    }

    $launchActivities = @(Get-DefaultLaunchActivities)
    $selectedActivity = if ($current -and $current.selected_activity) { [string]$current.selected_activity } else { [string]$launchActivities[0].id }
    if ($Incoming -and $Incoming.selected_activity) {
        $candidateActivity = [string]$Incoming.selected_activity
        foreach ($activity in $launchActivities) {
            if ([string]$activity.id -ieq $candidateActivity) {
                $selectedActivity = [string]$activity.id
                break
            }
        }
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
        local_server_port = $localServerPort
        local_server_base_port = $localServerBasePort
        local_server_alias = $localServerAlias
        performance_profile = $performanceProfile
        auto_start_local_server = $autoStartLocalServer
        selected_activity = $selectedActivity
        updated_at = (Get-Date).ToString("s")
        models = @($persistModels)
    }

    Write-JsonFile -Path $controlSettingsPath -Object $persist
    return (Get-ControlCenterSettings)
}

function Get-ProjectEnvironmentStatus {
    param(
        [psobject]$ControlSettings = $null
    )

    if (-not $ControlSettings) {
        $ControlSettings = Get-ControlCenterSettings
    }

    $llamaRuntime = Get-LlamaServerRuntime

    $llamaBin = Join-Path $projectRoot "llama.cpp\bin"
    $llamaModelsVar = [string]$env:LLAMA_MODELS_DIR
    $llamaPathActive = Test-DirectoryInPath -DirectoryPath $llamaBin
    $llamaEnvActive = [bool]$llamaRuntime.running
    if (-not $llamaEnvActive) {
        $llamaEnvActive = ($llamaPathActive -and -not [string]::IsNullOrWhiteSpace($llamaModelsVar))
    }

    $toolChecks = [ordered]@{
        worktrunk = $false
        aider = $false
        opencode = $false
    }

    if (-not [string]::IsNullOrWhiteSpace([string]$env:DNA_WORKTRUNK_EXE)) {
        $toolChecks.worktrunk = $true
    } elseif ((Get-Command git-wt -ErrorAction SilentlyContinue) -or (Get-Command wt -ErrorAction SilentlyContinue)) {
        $toolChecks.worktrunk = $true
    }

    if (-not [string]::IsNullOrWhiteSpace([string]$env:DNA_AIDER_EXE)) {
        $toolChecks.aider = $true
    } elseif (Get-Command aider -ErrorAction SilentlyContinue) {
        $toolChecks.aider = $true
    }

    if (-not [string]::IsNullOrWhiteSpace([string]$env:DNA_OPENCODE_EXE)) {
        $toolChecks.opencode = $true
    } elseif (Get-Command opencode -ErrorAction SilentlyContinue) {
        $toolChecks.opencode = $true
    }

    $agentToolCount = @($toolChecks.Values | Where-Object { $_ -eq $true }).Count
    $agentEnvActive = ($agentToolCount -gt 0)

    $models = @()
    if ($ControlSettings -and $ControlSettings.models) {
        $models = @($ControlSettings.models)
    }
    $totalModels = $models.Count
    $liveModels = @($models | Where-Object { ([string]$_.status).ToLowerInvariant() -eq "live" }).Count
    $enabledModels = @($models | Where-Object { [bool]$_.enabled -eq $true }).Count

    return [PSCustomObject]@{
        project_active = if ($ControlSettings -and (Test-HasProperty -Object $ControlSettings -Name "mission_active")) { [bool]$ControlSettings.mission_active } else { $false }
        selected_activity = if ($ControlSettings -and (Test-HasProperty -Object $ControlSettings -Name "selected_activity")) { [string]$ControlSettings.selected_activity } else { "" }
        dashboard_active = $true
        dashboard_uptime_sec = [int]((Get-Date) - $script:DashboardStartedAt).TotalSeconds
        llama_environment_active = $llamaEnvActive
        llama_path_in_env = $llamaPathActive
        llama_models_dir_env = $llamaModelsVar
        local_server_running = [bool]$llamaRuntime.running
        local_server_process_count = [int]$llamaRuntime.process_count
        local_server_ports = @($llamaRuntime.ports)
        local_server_aliases = @($llamaRuntime.aliases)
        local_server_instances = @($llamaRuntime.instances)
        live_model_folders = @($llamaRuntime.live_model_folders)
        agent_tools_environment_active = $agentEnvActive
        agent_tools_available = [PSCustomObject]$toolChecks
        agent_tools_available_count = $agentToolCount
        models_live_count = $liveModels
        models_enabled_count = $enabledModels
        models_total_count = $totalModels
    }
}

function Start-ProjectLocalServer {
    param(
        [string]$ModelPath,
        [int]$Port = 8091,
        [string]$Alias = "local-llm",
        [string]$PerformanceProfile = "dynamic-max",
        [int]$StartupTimeoutSec = 90
    )

    $startServerScript = Join-Path $projectRoot "scripts\start-local-server.ps1"
    if (-not (Test-Path -LiteralPath $startServerScript -PathType Leaf)) {
        return [PSCustomObject]@{
            started = $false
            ready = $false
            reused = $false
            port = $Port
            alias = $Alias
            api_base_url = ("http://127.0.0.1:{0}/v1" -f $Port)
            error = "Missing script: $startServerScript"
        }
    }

    $apiBaseUrl = "http://127.0.0.1:$Port/v1"
    $existing = Get-ApiModels -ApiBaseUrl $apiBaseUrl
    if ($existing -and (Test-ApiAlias -ModelsResponse $existing -Alias $Alias)) {
        return [PSCustomObject]@{
            started = $false
            ready = $true
            reused = $true
            port = $Port
            alias = $Alias
            api_base_url = $apiBaseUrl
            pid = $null
            stdout_log = ""
            stderr_log = ""
            error = ""
        }
    }

    if ([string]::IsNullOrWhiteSpace($ModelPath)) {
        return [PSCustomObject]@{
            started = $false
            ready = $false
            reused = $false
            port = $Port
            alias = $Alias
            api_base_url = $apiBaseUrl
            error = "No launchable GGUF model path found for activation."
        }
    }

    $logsRoot = Join-Path $projectRoot "runtime\logs"
    if (-not (Test-Path -LiteralPath $logsRoot -PathType Container)) {
        New-Item -ItemType Directory -Path $logsRoot -Force | Out-Null
    }
    $stamp = Get-Date -Format "yyyyMMdd-HHmmss"
    $stdoutLog = Join-Path $logsRoot ("project-activate-llama-{0}-{1}.out.log" -f $Port, $stamp)
    $stderrLog = Join-Path $logsRoot ("project-activate-llama-{0}-{1}.err.log" -f $Port, $stamp)

    $argText = @(
        "-NoLogo",
        "-NoProfile",
        "-ExecutionPolicy", "Bypass",
        "-File", "`"$startServerScript`"",
        "-Model", "`"$ModelPath`"",
        "-Port", "$Port",
        "-Alias", "`"$Alias`"",
        "-PerformanceProfile", "$PerformanceProfile"
    ) -join " "

    $proc = Start-Process -FilePath "powershell.exe" `
        -ArgumentList $argText `
        -WorkingDirectory $projectRoot `
        -RedirectStandardOutput $stdoutLog `
        -RedirectStandardError $stderrLog `
        -PassThru

    $ready = $false
    $deadline = (Get-Date).AddSeconds($StartupTimeoutSec)
    while ((Get-Date) -lt $deadline) {
        Start-Sleep -Milliseconds 700
        $models = Get-ApiModels -ApiBaseUrl $apiBaseUrl
        if ($models -and (Test-ApiAlias -ModelsResponse $models -Alias $Alias)) {
            $ready = $true
            break
        }

        if ($proc.HasExited) {
            break
        }
    }

    if (-not $ready -and -not $proc.HasExited) {
        try {
            Stop-Process -Id $proc.Id -Force -ErrorAction SilentlyContinue
        } catch {
            # No-op.
        }
    }

    return [PSCustomObject]@{
        started = $true
        ready = $ready
        reused = $false
        port = $Port
        alias = $Alias
        api_base_url = $apiBaseUrl
        pid = $proc.Id
        stdout_log = $stdoutLog
        stderr_log = $stderrLog
        error = if ($ready) { "" } else { "Failed to make local server ready in time." }
    }
}

function Start-ProjectLocalServersFromPlan {
    param(
        [psobject]$Plan,
        [string]$PerformanceProfile = "dynamic-max"
    )

    $results = @()
    foreach ($item in @($Plan.launch_models)) {
        $single = Start-ProjectLocalServer `
            -ModelPath ([string]$item.model_path) `
            -Port ([int]$item.port) `
            -Alias ([string]$item.alias) `
            -PerformanceProfile $PerformanceProfile `
            -StartupTimeoutSec 90

        $results += [PSCustomObject]@{
            folder = [string]$item.folder
            purpose = [string]$item.purpose
            port = [int]$item.port
            alias = [string]$item.alias
            model_path = [string]$item.model_path
            ready = [bool]$single.ready
            started = [bool]$single.started
            reused = [bool]$single.reused
            pid = if ($single.pid -ne $null) { [int]$single.pid } else { $null }
            stdout_log = [string]$single.stdout_log
            stderr_log = [string]$single.stderr_log
            error = [string]$single.error
        }
    }

    $readyCount = @($results | Where-Object { [bool]$_.ready -eq $true }).Count
    $failedCount = @($results | Where-Object { [bool]$_.ready -ne $true }).Count
    $errorMessages = @($results | Where-Object { -not [string]::IsNullOrWhiteSpace([string]$_.error) } | ForEach-Object { [string]$_.error })

    return [PSCustomObject]@{
        plan = $Plan
        started_count = $results.Count
        ready_count = $readyCount
        failed_count = $failedCount
        ready = ($readyCount -gt 0)
        error = if ($failedCount -gt 0) { ($errorMessages -join " | ") } else { "" }
        instances = @($results)
    }
}

function Stop-ProjectLocalServers {
    $stopped = @()

    $procs = @()
    try {
        $procs = @(Get-Process -Name "llama-server" -ErrorAction SilentlyContinue)
    } catch {
        $procs = @()
    }

    foreach ($p in $procs) {
        try {
            Stop-Process -Id $p.Id -Force -ErrorAction Stop
            $stopped += [PSCustomObject]@{
                pid = [int]$p.Id
                name = [string]$p.ProcessName
            }
        } catch {
            # Best-effort stop.
        }
    }

    return [PSCustomObject]@{
        stopped_count = $stopped.Count
        stopped = @($stopped)
    }
}

function Invoke-ProjectActivation {
    param(
        [psobject]$Incoming
    )

    $payload = [PSCustomObject]@{
        active_profile = if ($Incoming -and $Incoming.active_profile) { [string]$Incoming.active_profile } else { "interaction" }
        mission_active = $true
        activated_at = (Get-Date).ToString("s")
        models = if ($Incoming -and $Incoming.models) { @($Incoming.models) } else { @() }
        local_server_port = if ($Incoming -and (Test-HasProperty -Object $Incoming -Name "local_server_port")) { [int]$Incoming.local_server_port } else { $null }
        local_server_base_port = if ($Incoming -and (Test-HasProperty -Object $Incoming -Name "local_server_base_port")) { [int]$Incoming.local_server_base_port } else { $null }
        local_server_alias = if ($Incoming -and $Incoming.local_server_alias) { [string]$Incoming.local_server_alias } else { "" }
        performance_profile = if ($Incoming -and $Incoming.performance_profile) { [string]$Incoming.performance_profile } else { "" }
        auto_start_local_server = if ($Incoming -and (Test-HasProperty -Object $Incoming -Name "auto_start_local_server")) { [bool]$Incoming.auto_start_local_server } else { $true }
        selected_activity = if ($Incoming -and $Incoming.selected_activity) { [string]$Incoming.selected_activity } else { "" }
    }

    $saved = Save-ControlCenterSettings -Incoming $payload

    $setLlamaEnvScript = Join-Path $projectRoot "scripts\set-llama-env.ps1"
    if (Test-Path -LiteralPath $setLlamaEnvScript -PathType Leaf) {
        try { & $setLlamaEnvScript | Out-Null } catch { }
    }

    $setAgentEnvScript = Join-Path $projectRoot "scripts\set-agent-env.ps1"
    if (Test-Path -LiteralPath $setAgentEnvScript -PathType Leaf) {
        try { & $setAgentEnvScript -Quiet | Out-Null } catch { }
    }

    $startResult = [PSCustomObject]@{
        started = $false
        ready = $false
        started_count = 0
        ready_count = 0
        failed_count = 0
        error = ""
        instances = @()
        plan = $null
    }

    if ([bool]$saved.auto_start_local_server) {
        $null = Stop-ProjectLocalServers

        $plan = Resolve-ActivationLaunchPlan `
            -Settings $saved `
            -ProfileId ([string]$saved.active_profile) `
            -ActivityId ([string]$saved.selected_activity)

        $startResult = Start-ProjectLocalServersFromPlan `
            -Plan $plan `
            -PerformanceProfile ([string]$saved.performance_profile)

        if ($startResult.instances.Count -gt 0) {
            $first = $startResult.instances[0]
            $saved = Save-ControlCenterSettings -Incoming ([PSCustomObject]@{
                local_server_port = [int]$first.port
                local_server_base_port = [int]$plan.base_port
                local_server_alias = [string]$first.alias
                selected_activity = [string]$plan.activity_id
                active_profile = [string]$plan.profile_id
            })
        }
    }

    $latest = Get-ControlCenterSettings
    $runtime = Get-ProjectEnvironmentStatus -ControlSettings $latest
    return [PSCustomObject]@{
        ok = $true
        settings = $latest
        runtime = $runtime
        server = $startResult
        selected_activity = [string]$latest.selected_activity
        mission_url = "/mission.html?profile=$($latest.active_profile)"
    }
}

function Invoke-ProjectLaunchActivity {
    param(
        [psobject]$Incoming
    )

    $activityId = ""
    if ($Incoming -and $Incoming.activity_id) {
        $activityId = [string]$Incoming.activity_id
    } elseif ($Incoming -and $Incoming.selected_activity) {
        $activityId = [string]$Incoming.selected_activity
    }

    $activity = Get-LaunchActivityById -ActivityId $activityId
    $policy = Get-ModePolicyByProfile -ProfileId ([string]$activity.profile_id)
    $allowed = @($policy.allowed_purposes | ForEach-Object { [string]$_ })

    $current = Get-ControlCenterSettings
    $modelMap = @{}
    if ($Incoming -and $Incoming.models) {
        foreach ($m in @($Incoming.models)) {
            if ($m.folder) {
                $modelMap[[string]$m.folder] = $m
            }
        }
    }

    $launchModels = @()
    foreach ($m in @($current.models)) {
        $folder = [string]$m.folder
        $purpose = if ($m.purpose) { [string]$m.purpose } else { "general-chat" }
        $downloaded = [bool]$m.downloaded
        $enabled = ($downloaded -and ($allowed -contains $purpose))

        if ($modelMap.ContainsKey($folder)) {
            $incomingModel = $modelMap[$folder]
            if ($incomingModel.purpose) {
                $purpose = [string]$incomingModel.purpose
                $enabled = ($downloaded -and ($allowed -contains $purpose))
            }
        }

        $launchModels += [PSCustomObject]@{
            folder = $folder
            enabled = $enabled
            purpose = $purpose
        }
    }

    $payload = [PSCustomObject]@{
        active_profile = [string]$activity.profile_id
        selected_activity = [string]$activity.id
        mission_active = $true
        activated_at = (Get-Date).ToString("s")
        models = @($launchModels)
        local_server_port = if ($Incoming -and (Test-HasProperty -Object $Incoming -Name "local_server_port")) { [int]$Incoming.local_server_port } else { $null }
        local_server_base_port = if ($Incoming -and (Test-HasProperty -Object $Incoming -Name "local_server_base_port")) { [int]$Incoming.local_server_base_port } else { $null }
        local_server_alias = if ($Incoming -and $Incoming.local_server_alias) { [string]$Incoming.local_server_alias } else { "" }
        performance_profile = if ($Incoming -and $Incoming.performance_profile) { [string]$Incoming.performance_profile } else { "" }
        auto_start_local_server = if ($Incoming -and (Test-HasProperty -Object $Incoming -Name "auto_start_local_server")) { [bool]$Incoming.auto_start_local_server } else { $true }
    }

    $activation = Invoke-ProjectActivation -Incoming $payload
    $activation | Add-Member -NotePropertyName "launched_activity" -NotePropertyValue $activity -Force
    return $activation
}

function Invoke-ProjectDeactivation {
    param(
        [psobject]$Incoming
    )

    $payload = [PSCustomObject]@{
        mission_active = $false
        active_profile = if ($Incoming -and $Incoming.active_profile) { [string]$Incoming.active_profile } else { $null }
        models = if ($Incoming -and $Incoming.models) { @($Incoming.models) } else { @() }
    }
    $saved = Save-ControlCenterSettings -Incoming $payload
    $stopped = Stop-ProjectLocalServers
    $latest = Get-ControlCenterSettings
    $runtime = Get-ProjectEnvironmentStatus -ControlSettings $latest

    return [PSCustomObject]@{
        ok = $true
        settings = $latest
        runtime = $runtime
        stopped = $stopped
    }
}

function Invoke-ProjectTermination {
    param(
        [psobject]$Incoming
    )

    $current = Get-ControlCenterSettings
    $purposeMap = @{}
    if ($Incoming -and $Incoming.models) {
        foreach ($m in @($Incoming.models)) {
            if ($m.folder) {
                $purposeMap[[string]$m.folder] = if ($m.purpose) { [string]$m.purpose } else { "" }
            }
        }
    }

    $terminateModels = @()
    foreach ($m in @($current.models)) {
        $folder = [string]$m.folder
        $purpose = [string]$m.purpose
        if ($purposeMap.ContainsKey($folder) -and -not [string]::IsNullOrWhiteSpace([string]$purposeMap[$folder])) {
            $purpose = [string]$purposeMap[$folder]
        }

        $terminateModels += [PSCustomObject]@{
            folder = $folder
            enabled = $false
            purpose = $purpose
        }
    }

    $payload = [PSCustomObject]@{
        mission_active = $false
        active_profile = if ($Incoming -and $Incoming.active_profile) { [string]$Incoming.active_profile } else { [string]$current.active_profile }
        activated_at = ""
        auto_start_local_server = $false
        models = @($terminateModels)
    }

    $saved = Save-ControlCenterSettings -Incoming $payload
    $stopped = Stop-ProjectLocalServers
    $latest = Get-ControlCenterSettings
    $runtime = Get-ProjectEnvironmentStatus -ControlSettings $latest

    return [PSCustomObject]@{
        ok = $true
        terminated = $true
        settings = $latest
        runtime = $runtime
        stopped = $stopped
    }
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
    $environment = Get-ProjectEnvironmentStatus -ControlSettings $control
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
        environment = $environment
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
                $activation = Invoke-ProjectActivation -Incoming $incoming
                Write-ResponseJson -Response $response -Object $activation
                Complete-ApiMetric -Endpoint "api/activate" -Stopwatch $requestSw -StatusCode 200
                continue
            }

            if ($path -ieq "api/project/activate") {
                if ($request.HttpMethod -ine "POST") {
                    Write-ResponseJson -Response $response -Object ([PSCustomObject]@{ ok = $false; error = "Method Not Allowed" }) -StatusCode 405
                    Complete-ApiMetric -Endpoint "api/project/activate" -Stopwatch $requestSw -StatusCode 405
                    continue
                }

                $incoming = Read-RequestJson -Request $request
                $activation = Invoke-ProjectActivation -Incoming $incoming
                Write-ResponseJson -Response $response -Object $activation
                Complete-ApiMetric -Endpoint "api/project/activate" -Stopwatch $requestSw -StatusCode 200
                continue
            }

            if ($path -ieq "api/project/launch-activity") {
                if ($request.HttpMethod -ine "POST") {
                    Write-ResponseJson -Response $response -Object ([PSCustomObject]@{ ok = $false; error = "Method Not Allowed" }) -StatusCode 405
                    Complete-ApiMetric -Endpoint "api/project/launch-activity" -Stopwatch $requestSw -StatusCode 405
                    continue
                }

                $incoming = Read-RequestJson -Request $request
                $launch = Invoke-ProjectLaunchActivity -Incoming $incoming
                Write-ResponseJson -Response $response -Object $launch
                Complete-ApiMetric -Endpoint "api/project/launch-activity" -Stopwatch $requestSw -StatusCode 200
                continue
            }

            if ($path -ieq "api/project/deactivate") {
                if ($request.HttpMethod -ine "POST") {
                    Write-ResponseJson -Response $response -Object ([PSCustomObject]@{ ok = $false; error = "Method Not Allowed" }) -StatusCode 405
                    Complete-ApiMetric -Endpoint "api/project/deactivate" -Stopwatch $requestSw -StatusCode 405
                    continue
                }

                $incoming = Read-RequestJson -Request $request
                $deactivation = Invoke-ProjectDeactivation -Incoming $incoming
                Write-ResponseJson -Response $response -Object $deactivation
                Complete-ApiMetric -Endpoint "api/project/deactivate" -Stopwatch $requestSw -StatusCode 200
                continue
            }

            if ($path -ieq "api/project/terminate") {
                if ($request.HttpMethod -ine "POST") {
                    Write-ResponseJson -Response $response -Object ([PSCustomObject]@{ ok = $false; error = "Method Not Allowed" }) -StatusCode 405
                    Complete-ApiMetric -Endpoint "api/project/terminate" -Stopwatch $requestSw -StatusCode 405
                    continue
                }

                $incoming = Read-RequestJson -Request $request
                $termination = Invoke-ProjectTermination -Incoming $incoming
                Write-ResponseJson -Response $response -Object $termination
                Complete-ApiMetric -Endpoint "api/project/terminate" -Stopwatch $requestSw -StatusCode 200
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
