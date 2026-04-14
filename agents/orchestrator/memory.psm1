function Get-ApproxTokenCount {
    param(
        [string]$Text
    )

    if ([string]::IsNullOrWhiteSpace($Text)) {
        return 0
    }

    return [int][Math]::Ceiling($Text.Length / 4.0)
}

function Compress-TextBlock {
    param(
        [string]$Text,
        [int]$MaxLines = 14,
        [int]$MaxChars = 1400
    )

    if ([string]::IsNullOrWhiteSpace($Text)) {
        return ""
    }

    $lines = $Text -split "(`r`n|`n|`r)"
    $cleanLines = @()
    foreach ($line in $lines) {
        $trimmed = $line.Trim()
        if ([string]::IsNullOrWhiteSpace($trimmed)) {
            continue
        }
        if ($trimmed.Length -gt 320) {
            $trimmed = $trimmed.Substring(0, 320)
        }
        $cleanLines += $trimmed
    }

    if (-not $cleanLines) {
        return ""
    }

    $selected = $cleanLines | Select-Object -First $MaxLines
    $compressed = ($selected -join "`n")
    if ($compressed.Length -gt $MaxChars) {
        $compressed = $compressed.Substring(0, $MaxChars)
    }
    return $compressed
}

function Ensure-MemoryStructure {
    param(
        [string]$MemoryRoot
    )

    $shortTermDir = Join-Path $MemoryRoot "short_term"
    $longTermDir = Join-Path $MemoryRoot "long_term"

    foreach ($dir in @($MemoryRoot, $shortTermDir, $longTermDir)) {
        if (-not (Test-Path -LiteralPath $dir -PathType Container)) {
            New-Item -ItemType Directory -Path $dir -Force | Out-Null
        }
    }

    $episodicFile = Join-Path $longTermDir "episodic-memory.jsonl"
    if (-not (Test-Path -LiteralPath $episodicFile -PathType Leaf)) {
        New-Item -ItemType File -Path $episodicFile -Force | Out-Null
    }

    $proceduralFile = Join-Path $longTermDir "procedural-memory.jsonl"
    if (-not (Test-Path -LiteralPath $proceduralFile -PathType Leaf)) {
        New-Item -ItemType File -Path $proceduralFile -Force | Out-Null
    }

    $compressionIndexFile = Join-Path $longTermDir "compression-index.json"
    if (-not (Test-Path -LiteralPath $compressionIndexFile -PathType Leaf)) {
        @{} | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath $compressionIndexFile -Encoding UTF8
    }

    $recentFile = Join-Path $shortTermDir "recent-context.json"
    if (-not (Test-Path -LiteralPath $recentFile -PathType Leaf)) {
        @{
            recent = @()
        } | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath $recentFile -Encoding UTF8
    }

    return [PSCustomObject]@{
        ShortTermDir = $shortTermDir
        LongTermDir = $longTermDir
        EpisodicFile = $episodicFile
        ProceduralFile = $proceduralFile
        CompressionIndexFile = $compressionIndexFile
        RecentFile = $recentFile
    }
}

function Get-MemoryEntries {
    param(
        [string]$EpisodicFile
    )

    if (-not (Test-Path -LiteralPath $EpisodicFile -PathType Leaf)) {
        return @()
    }

    $entries = @()
    $lines = Get-Content -LiteralPath $EpisodicFile
    foreach ($line in $lines) {
        if ([string]::IsNullOrWhiteSpace($line)) {
            continue
        }
        try {
            $entries += ($line | ConvertFrom-Json)
        } catch {
            continue
        }
    }
    return $entries
}

function Add-EpisodicMemoryEntry {
    param(
        [string]$EpisodicFile,
        [string]$Task,
        [string]$PlannerSummary,
        [string]$ExecutorSummary,
        [string]$ReviewerSummary,
        [string]$JobId
    )

    $entry = [PSCustomObject]@{
        created_at = (Get-Date).ToString("s")
        job_id = $JobId
        task = $Task
        planner_summary = $PlannerSummary
        executor_summary = $ExecutorSummary
        reviewer_summary = $ReviewerSummary
        keywords = (($Task -split "[^A-Za-z0-9]+" | Where-Object { $_.Length -ge 4 } | ForEach-Object { $_.ToLowerInvariant() }) | Select-Object -Unique)
    }

    $line = $entry | ConvertTo-Json -Depth 8 -Compress
    Add-Content -LiteralPath $EpisodicFile -Value $line -Encoding UTF8
    return $entry
}

function Update-RecentContext {
    param(
        [string]$RecentFile,
        [object]$Entry,
        [int]$MaxRecent = 8
    )

    $recentObject = @{
        recent = @()
    }
    if (Test-Path -LiteralPath $RecentFile -PathType Leaf) {
        try {
            $raw = Get-Content -LiteralPath $RecentFile -Raw
            if (-not [string]::IsNullOrWhiteSpace($raw)) {
                $parsed = $raw | ConvertFrom-Json
                if ($parsed.recent) {
                    $recentObject.recent = @($parsed.recent)
                }
            }
        } catch {
            $recentObject.recent = @()
        }
    }

    $updated = @($Entry) + @($recentObject.recent)
    if ($updated.Count -gt $MaxRecent) {
        $updated = $updated | Select-Object -First $MaxRecent
    }

    @{
        recent = $updated
    } | ConvertTo-Json -Depth 10 | Set-Content -LiteralPath $RecentFile -Encoding UTF8
}

function Get-ProceduralEntries {
    param(
        [string]$ProceduralFile
    )

    if (-not (Test-Path -LiteralPath $ProceduralFile -PathType Leaf)) {
        return @()
    }

    $entries = @()
    foreach ($line in (Get-Content -LiteralPath $ProceduralFile)) {
        if ([string]::IsNullOrWhiteSpace($line)) {
            continue
        }
        try {
            $entries += ($line | ConvertFrom-Json)
        } catch {
            continue
        }
    }
    return $entries
}

function Invoke-MemoryMaintenance {
    param(
        [string]$EpisodicFile,
        [string]$CompressionIndexFile
    )

    $entries = Get-MemoryEntries -EpisodicFile $EpisodicFile
    if (-not $entries) {
        return [PSCustomObject]@{
            episodic_entries = 0
            unique_tasks = 0
            duplicates_removed = 0
        }
    }

    $seen = @{}
    $unique = New-Object System.Collections.Generic.List[object]
    $duplicatesRemoved = 0
    foreach ($entry in $entries) {
        $taskKey = ""
        if ($entry.task) {
            $taskKey = ([string]$entry.task).Trim().ToLowerInvariant()
        }
        if ([string]::IsNullOrWhiteSpace($taskKey)) {
            $taskKey = "task-" + [string]$entry.job_id
        }
        if ($seen.ContainsKey($taskKey)) {
            $duplicatesRemoved++
            continue
        }
        $seen[$taskKey] = $true
        $unique.Add($entry)
    }

    $lines = @($unique | ForEach-Object { $_ | ConvertTo-Json -Depth 8 -Compress })
    Set-Content -LiteralPath $EpisodicFile -Value $lines -Encoding UTF8

    $compressionIndex = [PSCustomObject]@{
        updated_at = (Get-Date).ToString("s")
        episodic_entries = $entries.Count
        unique_entries = $unique.Count
        duplicates_removed = $duplicatesRemoved
        unique_tasks = @($seen.Keys).Count
    }
    $compressionIndex | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath $CompressionIndexFile -Encoding UTF8

    return [PSCustomObject]@{
        episodic_entries = $entries.Count
        unique_tasks = @($seen.Keys).Count
        duplicates_removed = $duplicatesRemoved
    }
}

function Promote-ProceduralPatterns {
    param(
        [string]$EpisodicFile,
        [string]$ProceduralFile,
        [int]$MinTaskOccurrences = 2
    )

    $entries = Get-MemoryEntries -EpisodicFile $EpisodicFile
    if (-not $entries) {
        return [PSCustomObject]@{
            promoted = 0
            candidates = 0
        }
    }

    $groups = $entries | Group-Object -Property task
    $existingProcedural = Get-ProceduralEntries -ProceduralFile $ProceduralFile
    $existingKeys = @{}
    foreach ($p in $existingProcedural) {
        if ($p.task_key) {
            $existingKeys[[string]$p.task_key] = $true
        }
    }

    $promoted = 0
    foreach ($g in $groups) {
        $taskText = [string]$g.Name
        if ([string]::IsNullOrWhiteSpace($taskText)) {
            continue
        }
        if ($g.Count -lt $MinTaskOccurrences) {
            continue
        }

        $taskKey = $taskText.Trim().ToLowerInvariant()
        if ($existingKeys.ContainsKey($taskKey)) {
            continue
        }

        $latest = @($g.Group | Sort-Object created_at -Descending | Select-Object -First 1)[0]
        $proceduralEntry = [PSCustomObject]@{
            created_at = (Get-Date).ToString("s")
            task_key = $taskKey
            task = $taskText
            occurrences = $g.Count
            recommended_plan = [string]$latest.planner_summary
            recommended_execution = [string]$latest.executor_summary
            recommended_review = [string]$latest.reviewer_summary
        }
        Add-Content -LiteralPath $ProceduralFile -Value ($proceduralEntry | ConvertTo-Json -Depth 8 -Compress) -Encoding UTF8
        $existingKeys[$taskKey] = $true
        $promoted++
    }

    return [PSCustomObject]@{
        promoted = $promoted
        candidates = @($groups).Count
    }
}

function Get-RelevantMemoryContext {
    param(
        [string]$EpisodicFile,
        [string]$ProceduralFile = "",
        [string]$TaskQuery,
        [int]$TopK = 3,
        [int]$MaxChars = 1400
    )

    $entries = Get-MemoryEntries -EpisodicFile $EpisodicFile
    $proceduralEntries = @()
    if (-not [string]::IsNullOrWhiteSpace($ProceduralFile)) {
        $proceduralEntries = Get-ProceduralEntries -ProceduralFile $ProceduralFile
    }

    if ((-not $entries) -and (-not $proceduralEntries)) {
        return ""
    }

    $queryTerms = ($TaskQuery -split "[^A-Za-z0-9]+" | Where-Object { $_.Length -ge 4 } | ForEach-Object { $_.ToLowerInvariant() })
    if (-not $queryTerms) {
        $queryTerms = @()
    }

    $proceduralBlocks = @()
    if ($proceduralEntries) {
        $procScored = foreach ($p in $proceduralEntries) {
            $haystack = (($p.task, $p.recommended_plan, $p.recommended_execution, $p.recommended_review) -join " ").ToLowerInvariant()
            $score = 0
            foreach ($term in $queryTerms) {
                if ($haystack -like "*$term*") {
                    $score += 1
                }
            }
            [PSCustomObject]@{ score = $score; entry = $p }
        }

        $topProc = $procScored | Sort-Object score -Descending | Select-Object -First 2
        foreach ($item in $topProc) {
            if ($item.score -le 0 -and $topProc.Count -gt 1) {
                continue
            }
            $e = $item.entry
            $proceduralBlocks += @(
                "Procedural Task: $($e.task)"
                "Plan Pattern: $($e.recommended_plan)"
                "Execution Pattern: $($e.recommended_execution)"
                "Review Pattern: $($e.recommended_review)"
            ) -join "`n"
        }
    }

    $scored = foreach ($entry in $entries) {
        $haystack = (($entry.task, $entry.planner_summary, $entry.executor_summary, $entry.reviewer_summary) -join " ").ToLowerInvariant()
        $score = 0
        foreach ($term in $queryTerms) {
            if ($haystack -like "*$term*") {
                $score += 1
            }
        }

        [PSCustomObject]@{
            score = $score
            entry = $entry
        }
    }

    $selected = $scored |
        Sort-Object score -Descending |
        Select-Object -First $TopK

    $contextBlocks = @()
    if ($proceduralBlocks) {
        $contextBlocks += @($proceduralBlocks)
    }
    foreach ($item in $selected) {
        if ($item.score -le 0 -and $selected.Count -gt 1) {
            continue
        }
        $e = $item.entry
        $block = @(
            "Task: $($e.task)"
            "Planner: $($e.planner_summary)"
            "Executor: $($e.executor_summary)"
            "Reviewer: $($e.reviewer_summary)"
        ) -join "`n"
        $contextBlocks += $block
    }

    if (-not $contextBlocks) {
        return ""
    }

    $context = $contextBlocks -join "`n`n---`n`n"
    if ($context.Length -gt $MaxChars) {
        $context = $context.Substring(0, $MaxChars)
    }
    return $context
}

Export-ModuleMember -Function `
    Get-ApproxTokenCount, `
    Compress-TextBlock, `
    Ensure-MemoryStructure, `
    Get-MemoryEntries, `
    Add-EpisodicMemoryEntry, `
    Update-RecentContext, `
    Get-ProceduralEntries, `
    Invoke-MemoryMaintenance, `
    Promote-ProceduralPatterns, `
    Get-RelevantMemoryContext
