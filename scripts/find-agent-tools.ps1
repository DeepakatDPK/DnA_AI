param(
    [switch]$AsJson
)

$setAgentEnv = Join-Path $PSScriptRoot "set-agent-env.ps1"
if (-not (Test-Path -LiteralPath $setAgentEnv -PathType Leaf)) {
    Write-Error "Missing script: $setAgentEnv"
    exit 1
}

& $setAgentEnv -Quiet

function Get-VersionLine {
    param(
        [string]$ExecutablePath,
        [string[]]$VersionArgs = @("--version")
    )

    if ([string]::IsNullOrWhiteSpace($ExecutablePath)) {
        return ""
    }

    if (-not (Test-Path -LiteralPath $ExecutablePath -PathType Leaf)) {
        return ""
    }

    try {
        $out = & $ExecutablePath @VersionArgs 2>&1
        if ($out) {
            return ($out | Select-Object -First 1).ToString()
        }
    } catch {
        return ""
    }

    return ""
}

$codexPath = (Get-Command codex -ErrorAction SilentlyContinue | Select-Object -First 1 -ExpandProperty Source)

$tools = @(
    [PSCustomObject]@{
        Name = "worktrunk"
        Path = $env:DNA_WORKTRUNK_EXE
        Version = Get-VersionLine -ExecutablePath $env:DNA_WORKTRUNK_EXE
    },
    [PSCustomObject]@{
        Name = "aider"
        Path = $env:DNA_AIDER_EXE
        Version = ""
    },
    [PSCustomObject]@{
        Name = "opencode"
        Path = $env:DNA_OPENCODE_EXE
        Version = Get-VersionLine -ExecutablePath $env:DNA_OPENCODE_EXE
    },
    [PSCustomObject]@{
        Name = "codex"
        Path = $codexPath
        Version = ""
    }
) | ForEach-Object {
    [PSCustomObject]@{
        Tool = $_.Name
        Available = [bool](-not [string]::IsNullOrWhiteSpace($_.Path))
        Path = if ($_.Path) { $_.Path } else { "" }
        Version = if ($_.Version) { $_.Version } else { "" }
    }
}

if ($AsJson) {
    $tools | ConvertTo-Json -Depth 5
} else {
    $tools | Format-Table -AutoSize
}
