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

function Get-RelevantMemoryContext {
    param(
        [string]$EpisodicFile,
        [string]$TaskQuery,
        [int]$TopK = 3,
        [int]$MaxChars = 1400
    )

    $entries = Get-MemoryEntries -EpisodicFile $EpisodicFile
    if (-not $entries) {
        return ""
    }

    $queryTerms = ($TaskQuery -split "[^A-Za-z0-9]+" | Where-Object { $_.Length -ge 4 } | ForEach-Object { $_.ToLowerInvariant() })
    if (-not $queryTerms) {
        $queryTerms = @()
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
    Get-RelevantMemoryContext
