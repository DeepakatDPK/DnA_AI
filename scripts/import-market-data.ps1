param(
    [string]$SourceCsv = "",
    [string]$OutputCsv = "",
    [switch]$GenerateSample,
    [int]$Points = 300,
    [double]$StartPrice = 3320.0
)

$projectRoot = Split-Path -Parent $PSScriptRoot
if ([string]::IsNullOrWhiteSpace($OutputCsv)) {
    $OutputCsv = Join-Path $projectRoot "trading\data\XAUUSD_market.csv"
}

$outDir = Split-Path -Parent $OutputCsv
if (-not (Test-Path -LiteralPath $outDir -PathType Container)) {
    New-Item -ItemType Directory -Path $outDir -Force | Out-Null
}

if (-not [string]::IsNullOrWhiteSpace($SourceCsv)) {
    if (-not (Test-Path -LiteralPath $SourceCsv -PathType Leaf)) {
        Write-Error "Source CSV not found: $SourceCsv"
        exit 1
    }
    Copy-Item -LiteralPath $SourceCsv -Destination $OutputCsv -Force
    Write-Host ("Market data copied to: {0}" -f $OutputCsv)
    exit 0
}

if (-not $GenerateSample) {
    Write-Error "Provide -SourceCsv or use -GenerateSample."
    exit 1
}

$rows = @()
$current = $StartPrice
$startTs = (Get-Date).AddMinutes(-1 * $Points)

for ($i = 0; $i -lt $Points; $i++) {
    $ts = $startTs.AddMinutes($i)
    $drift = (Get-Random -Minimum -35 -Maximum 36) / 100.0

    $open = $current
    $close = [Math]::Round($open + $drift, 3)
    $high = [Math]::Round([Math]::Max($open, $close) + ((Get-Random -Minimum 0 -Maximum 18) / 100.0), 3)
    $low = [Math]::Round([Math]::Min($open, $close) - ((Get-Random -Minimum 0 -Maximum 18) / 100.0), 3)

    $rows += [PSCustomObject]@{
        timestamp = $ts.ToString("s")
        open = [Math]::Round($open, 3)
        high = $high
        low = $low
        close = $close
        volume = Get-Random -Minimum 50 -Maximum 300
    }

    $current = $close
}

$rows | Export-Csv -LiteralPath $OutputCsv -NoTypeInformation -Encoding UTF8
Write-Host ("Sample market data generated: {0}" -f $OutputCsv)
Write-Host ("Rows: {0}" -f $rows.Count)
