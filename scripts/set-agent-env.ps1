param(
    [switch]$Quiet
)

$toolDirectories = New-Object System.Collections.Generic.List[string]

function Add-ToolDirectory {
    param(
        [string]$DirectoryPath
    )

    if ([string]::IsNullOrWhiteSpace($DirectoryPath)) {
        return
    }
    if (-not (Test-Path -LiteralPath $DirectoryPath -PathType Container)) {
        return
    }
    if (-not $toolDirectories.Contains($DirectoryPath)) {
        $toolDirectories.Add($DirectoryPath)
    }
}

function Prepend-DirectoryToPath {
    param(
        [string]$DirectoryPath
    )

    $parts = @()
    if (-not [string]::IsNullOrWhiteSpace($env:Path)) {
        $parts = $env:Path -split ';'
    }
    if (-not ($parts | Where-Object { $_ -eq $DirectoryPath })) {
        $env:Path = "$DirectoryPath;$env:Path"
    }
}

$userLocalBin = Join-Path $env:USERPROFILE ".local\bin"
$pythonScriptsBin = Join-Path $env:APPDATA "Python\Python311\Scripts"
$wingetPackagesRoot = Join-Path $env:LOCALAPPDATA "Microsoft\WinGet\Packages"

Add-ToolDirectory -DirectoryPath $userLocalBin
Add-ToolDirectory -DirectoryPath $pythonScriptsBin

$worktrunkPackageDir = $null
$opencodePackageDir = $null
if (Test-Path -LiteralPath $wingetPackagesRoot -PathType Container) {
    $worktrunkPackageDir = Get-ChildItem -Path $wingetPackagesRoot -Directory -Filter "max-sixty.worktrunk*" |
        Sort-Object LastWriteTime -Descending |
        Select-Object -First 1 -ExpandProperty FullName

    $opencodePackageDir = Get-ChildItem -Path $wingetPackagesRoot -Directory -Filter "SST.opencode*" |
        Sort-Object LastWriteTime -Descending |
        Select-Object -First 1 -ExpandProperty FullName
}

Add-ToolDirectory -DirectoryPath $worktrunkPackageDir
Add-ToolDirectory -DirectoryPath $opencodePackageDir

foreach ($dir in $toolDirectories) {
    Prepend-DirectoryToPath -DirectoryPath $dir
}

$worktrunkExe = $null
$worktrunkCandidates = @()
if ($worktrunkPackageDir) {
    $worktrunkCandidates += (Join-Path $worktrunkPackageDir "git-wt.exe")
    $worktrunkCandidates += (Join-Path $worktrunkPackageDir "wt.exe")
}
foreach ($candidate in $worktrunkCandidates) {
    if (Test-Path -LiteralPath $candidate -PathType Leaf) {
        $worktrunkExe = $candidate
        break
    }
}

$opencodeExe = $null
$opencodeCandidates = @()
if ($opencodePackageDir) {
    $opencodeCandidates += (Join-Path $opencodePackageDir "opencode.exe")
}
foreach ($candidate in $opencodeCandidates) {
    if (Test-Path -LiteralPath $candidate -PathType Leaf) {
        $opencodeExe = $candidate
        break
    }
}

$aiderExe = $null
$aiderCandidates = @(
    (Join-Path $userLocalBin "aider.exe"),
    (Join-Path $pythonScriptsBin "aider.exe")
)
foreach ($candidate in $aiderCandidates) {
    if (Test-Path -LiteralPath $candidate -PathType Leaf) {
        $aiderExe = $candidate
        break
    }
}
if (-not $aiderExe) {
    $aiderCommand = Get-Command aider -ErrorAction SilentlyContinue
    if ($aiderCommand) {
        $aiderExe = $aiderCommand.Source
    }
}

$env:DNA_WORKTRUNK_EXE = if ($worktrunkExe) { $worktrunkExe } else { "" }
$env:DNA_OPENCODE_EXE = if ($opencodeExe) { $opencodeExe } else { "" }
$env:DNA_AIDER_EXE = if ($aiderExe) { $aiderExe } else { "" }

if (-not $Quiet) {
    Write-Host "Session agent tooling environment configured."
    Write-Host "Worktrunk: $($env:DNA_WORKTRUNK_EXE)"
    Write-Host "Aider:     $($env:DNA_AIDER_EXE)"
    Write-Host "OpenCode:  $($env:DNA_OPENCODE_EXE)"
}
