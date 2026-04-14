param(
    [ValidateSet("add", "search", "recent", "stats", "maintain", "promote")]
    [string]$Action = "stats",
    [string]$Task = "",
    [string]$Content = "",
    [string]$Query = "",
    [int]$TopK = 5,
    [int]$RecentLimit = 8
)

$projectRoot = Split-Path -Parent $PSScriptRoot
$memoryModulePath = Join-Path $projectRoot "agents\orchestrator\memory.psm1"
$memoryRoot = Join-Path $projectRoot "memory"

if (-not (Test-Path -LiteralPath $memoryModulePath -PathType Leaf)) {
    Write-Error "Missing memory module: $memoryModulePath"
    exit 1
}

Import-Module $memoryModulePath -Force -DisableNameChecking
$memoryPaths = Ensure-MemoryStructure -MemoryRoot $memoryRoot

switch ($Action) {
    "add" {
        if ([string]::IsNullOrWhiteSpace($Task) -or [string]::IsNullOrWhiteSpace($Content)) {
            Write-Error "Action 'add' requires -Task and -Content."
            exit 1
        }

        $compressed = Compress-TextBlock -Text $Content -MaxLines 10 -MaxChars 700
        $entry = Add-EpisodicMemoryEntry `
            -EpisodicFile $memoryPaths.EpisodicFile `
            -Task $Task `
            -PlannerSummary $compressed `
            -ExecutorSummary $compressed `
            -ReviewerSummary $compressed `
            -JobId ("manual-" + (Get-Date -Format "yyyyMMdd-HHmmss"))
        Update-RecentContext -RecentFile $memoryPaths.RecentFile -Entry $entry -MaxRecent $RecentLimit
        $entry | ConvertTo-Json -Depth 10
        break
    }
    "search" {
        if ([string]::IsNullOrWhiteSpace($Query)) {
            Write-Error "Action 'search' requires -Query."
            exit 1
        }
        $context = Get-RelevantMemoryContext -EpisodicFile $memoryPaths.EpisodicFile -ProceduralFile $memoryPaths.ProceduralFile -TaskQuery $Query -TopK $TopK -MaxChars 2200
        if ([string]::IsNullOrWhiteSpace($context)) {
            Write-Host "(no relevant memory entries)"
        } else {
            Write-Host $context
        }
        break
    }
    "maintain" {
        $maintenance = Invoke-MemoryMaintenance -EpisodicFile $memoryPaths.EpisodicFile -CompressionIndexFile $memoryPaths.CompressionIndexFile
        $maintenance | ConvertTo-Json -Depth 8
        break
    }
    "promote" {
        $promotion = Promote-ProceduralPatterns -EpisodicFile $memoryPaths.EpisodicFile -ProceduralFile $memoryPaths.ProceduralFile -MinTaskOccurrences 2
        $promotion | ConvertTo-Json -Depth 8
        break
    }
    "recent" {
        if (-not (Test-Path -LiteralPath $memoryPaths.RecentFile -PathType Leaf)) {
            Write-Host "(no recent memory)"
            break
        }
        $raw = Get-Content -LiteralPath $memoryPaths.RecentFile -Raw
        if ([string]::IsNullOrWhiteSpace($raw)) {
            Write-Host "(no recent memory)"
            break
        }
        $parsed = $raw | ConvertFrom-Json
        $rows = @($parsed.recent | Select-Object -First $RecentLimit)
        $rows | ConvertTo-Json -Depth 10
        break
    }
    "stats" {
        $entries = Get-MemoryEntries -EpisodicFile $memoryPaths.EpisodicFile
        $recentCount = 0
        if (Test-Path -LiteralPath $memoryPaths.RecentFile -PathType Leaf) {
            try {
                $recentObj = Get-Content -LiteralPath $memoryPaths.RecentFile -Raw | ConvertFrom-Json
                $recentCount = @($recentObj.recent).Count
            } catch {
                $recentCount = 0
            }
        }

        [PSCustomObject]@{
            memory_root = $memoryRoot
            episodic_file = $memoryPaths.EpisodicFile
            procedural_file = $memoryPaths.ProceduralFile
            compression_index = $memoryPaths.CompressionIndexFile
            episodic_entries = @($entries).Count
            procedural_entries = @(Get-ProceduralEntries -ProceduralFile $memoryPaths.ProceduralFile).Count
            recent_entries = $recentCount
        } | Format-List
        break
    }
}
