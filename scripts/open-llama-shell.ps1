param(
    [string]$ProjectRoot = "D:\DnA AI",
    [Nullable[int]]$AutoSelectNumber = $null,
    [switch]$ListOnly
)

$projectRootResolved = (Resolve-Path -LiteralPath $ProjectRoot).Path
$setEnvScript = Join-Path $projectRootResolved "scripts\set-llama-env.ps1"
$modelsDir = Join-Path $projectRootResolved "Models"
$runChatScript = Join-Path $projectRootResolved "scripts\run-local-chat.ps1"

if (-not (Test-Path -LiteralPath $setEnvScript)) {
    Write-Error "Missing script: $setEnvScript"
    exit 1
}

Set-Location -LiteralPath $projectRootResolved
& $setEnvScript

function Get-ModelEntries {
    param(
        [string]$ModelsRoot
    )

    $allFiles = Get-ChildItem -Path $ModelsRoot -Recurse -File -Filter *.gguf | Sort-Object FullName
    if (-not $allFiles) {
        return @()
    }

    $grouped = $allFiles | Group-Object DirectoryName
    $entries = @()

    foreach ($group in $grouped) {
        $folderPath = $group.Name
        $folderName = Split-Path -Leaf $folderPath
        $files = $group.Group | Sort-Object Name
        $totalSizeGb = [math]::Round((($files | Measure-Object -Property Length -Sum).Sum) / 1GB, 2)

        $nonShard = $files | Where-Object { $_.Name -notmatch '-\d{5}-of-\d{5}\.gguf$' }
        $status = "Ready"
        $detail = "single-file"
        $entryPath = $null

        if ($nonShard) {
            $entryPath = ($nonShard | Select-Object -First 1).FullName
        } else {
            $shardMatches = @()
            foreach ($f in $files) {
                if ($f.Name -match '^(?<base>.+)-(?<idx>\d{5})-of-(?<total>\d{5})\.gguf$') {
                    $shardMatches += [PSCustomObject]@{
                        FilePath = $f.FullName
                        Index = [int]$Matches['idx']
                        Total = [int]$Matches['total']
                    }
                }
            }

            if (-not $shardMatches) {
                $status = "Unknown"
                $detail = "unrecognized naming"
            } else {
                $totals = $shardMatches | Select-Object -ExpandProperty Total -Unique
                if (($totals | Measure-Object).Count -ne 1) {
                    $status = "Mixed"
                    $detail = "mixed shard totals"
                } else {
                    $expectedTotal = $totals[0]
                    $presentIndices = $shardMatches | Select-Object -ExpandProperty Index -Unique | Sort-Object
                    $presentCount = ($presentIndices | Measure-Object).Count

                    if (($presentCount -eq $expectedTotal) -and ($presentIndices -contains 1)) {
                        $status = "Ready"
                        $detail = "sharded $presentCount/$expectedTotal"
                        $entryPath = ($shardMatches | Where-Object { $_.Index -eq 1 } | Select-Object -First 1).FilePath
                    } else {
                        $status = "Downloading"
                        $detail = "sharded $presentCount/$expectedTotal"
                    }
                }
            }
        }

        $entries += [PSCustomObject]@{
            FolderName = $folderName
            FolderPath = $folderPath
            FileCount = ($files | Measure-Object).Count
            SizeGB = $totalSizeGb
            Status = $status
            Detail = $detail
            LaunchPath = $entryPath
        }
    }

    return $entries | Sort-Object FolderName
}

Write-Host ""
Write-Host "llama.cpp is ready in this terminal." -ForegroundColor Green
Write-Host "Project root: $projectRootResolved"
Write-Host ""
Write-Host "Available models (numbered):" -ForegroundColor Cyan

$entries = Get-ModelEntries -ModelsRoot $modelsDir
if (-not $entries) {
    Write-Host "  (No .gguf files found under $modelsDir)"
    return
}

for ($i = 0; $i -lt $entries.Count; $i++) {
    $n = $i + 1
    $entry = $entries[$i]
    Write-Host ("  [{0}] {1} | {2} | {3} | {4} files | {5} GB" -f $n, $entry.FolderName, $entry.Status, $entry.Detail, $entry.FileCount, $entry.SizeGB)
}

Write-Host ""
Write-Host "Pick a number to launch that model now." -ForegroundColor Yellow
Write-Host "Press Enter to skip launch." -ForegroundColor Yellow
Write-Host ""
Write-Host "Manual command:" -ForegroundColor Yellow
Write-Host ("  powershell -ExecutionPolicy Bypass -File `"{0}`" -Model `"<model-path-or-folder>`" -PerformanceProfile dynamic-max" -f $runChatScript)

if ($ListOnly) {
    return
}

$choiceRaw = $null
if ($null -ne $AutoSelectNumber) {
    $choiceRaw = [string]$AutoSelectNumber
    Write-Host ("Auto-selecting model: {0}" -f $choiceRaw)
} else {
    $choiceRaw = Read-Host "Model number"
}

if ([string]::IsNullOrWhiteSpace($choiceRaw)) {
    return
}

[int]$choice = 0
if (-not [int]::TryParse($choiceRaw, [ref]$choice)) {
    Write-Host "Invalid input. Enter a number shown in the list." -ForegroundColor Red
    return
}

if ($choice -lt 1 -or $choice -gt $entries.Count) {
    Write-Host "Out of range. Enter a number shown in the list." -ForegroundColor Red
    return
}

$selected = $entries[$choice - 1]
if ([string]::IsNullOrWhiteSpace($selected.LaunchPath)) {
    Write-Host ("Cannot launch '{0}' yet: {1} ({2})." -f $selected.FolderName, $selected.Status, $selected.Detail) -ForegroundColor Red
    Write-Host "Finish the download/shards first, then try again."
    return
}

Write-Host ("Launching [{0}] {1}" -f $choice, $selected.FolderName) -ForegroundColor Green
Write-Host ("Model file: {0}" -f $selected.LaunchPath)
& $runChatScript -Model $selected.LaunchPath -PerformanceProfile "dynamic-max"
