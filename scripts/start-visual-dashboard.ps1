param(
    [int]$Port = 8090,
    [string]$BindAddress = "127.0.0.1",
    [switch]$OpenBrowser
)

$projectRoot = Split-Path -Parent $PSScriptRoot
$uiRoot = Join-Path $projectRoot "platform\dashboard"
$runtimeConfigRoot = Join-Path $projectRoot "runtime\config"
$controlSettingsPath = Join-Path $runtimeConfigRoot "control-center-settings.json"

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

        if ($path -ieq "api/health") {
            Write-ResponseJson -Response $response -Object ([PSCustomObject]@{ status = "ok" })
            continue
        }

        if ($path -ieq "api/status") {
            Write-ResponseJson -Response $response -Object (Get-StatusPayload)
            continue
        }

        if ($path -ieq "api/settings") {
            if ($request.HttpMethod -ieq "GET") {
                Write-ResponseJson -Response $response -Object (Get-ControlCenterSettings)
                continue
            }
            if ($request.HttpMethod -ieq "POST") {
                $incoming = Read-RequestJson -Request $request
                $saved = Save-ControlCenterSettings -Incoming $incoming
                Write-ResponseJson -Response $response -Object ([PSCustomObject]@{ ok = $true; settings = $saved })
                continue
            }

            Write-ResponseJson -Response $response -Object ([PSCustomObject]@{ ok = $false; error = "Method Not Allowed" }) -StatusCode 405
            continue
        }

        if ($path -ieq "api/activate") {
            if ($request.HttpMethod -ine "POST") {
                Write-ResponseJson -Response $response -Object ([PSCustomObject]@{ ok = $false; error = "Method Not Allowed" }) -StatusCode 405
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
            continue
        }

        if ($path -ieq "api/terminal") {
            if ($request.HttpMethod -ine "POST") {
                Write-ResponseJson -Response $response -Object ([PSCustomObject]@{ ok = $false; error = "Method Not Allowed" }) -StatusCode 405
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

            $result = Invoke-TerminalCommand -Command $command -TimeoutSec $timeoutSec
            Write-ResponseJson -Response $response -Object ([PSCustomObject]@{ ok = $true; result = $result })
            continue
        }

        if ($path -in @("index.html", "settings.html", "mission.html", "terminal.html", "styles.css", "settings.js", "mission.js", "terminal.js", "app.js")) {
            $filePath = Join-Path $uiRoot $path
            Write-ResponseFile -Response $response -Path $filePath
            continue
        }

        Write-ResponseText -Response $response -Body "Not Found" -StatusCode 404
    }
} finally {
    if ($listener.IsListening) {
        $listener.Stop()
    }
    $listener.Close()
}
