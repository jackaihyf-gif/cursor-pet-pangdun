# Installs Codex Desktop Pet and safely merges its lifecycle hooks.
# Compatible with Windows PowerShell 5.1. Keep ASCII-only.
[CmdletBinding()]
param(
    [string]$SourceDir,
    [string]$UserProfile
)

$ErrorActionPreference = 'Stop'

if ([string]::IsNullOrWhiteSpace($SourceDir)) {
    if (-not [string]::IsNullOrWhiteSpace($PSScriptRoot)) {
        $SourceDir = $PSScriptRoot
    } elseif ($MyInvocation.MyCommand.Path) {
        $SourceDir = Split-Path -Parent $MyInvocation.MyCommand.Path
    } else {
        $SourceDir = (Get-Location).Path
    }
}

if ([string]::IsNullOrWhiteSpace($UserProfile)) {
    if (-not [string]::IsNullOrWhiteSpace($env:USERPROFILE)) {
        $UserProfile = $env:USERPROFILE
    } else {
        $UserProfile = [Environment]::GetFolderPath('UserProfile')
    }
}

$petDir = Join-Path $UserProfile '.codex-pet'
$codexDir = Join-Path $UserProfile '.codex'
$hookDir = Join-Path $codexDir 'hooks'
$hooksFile = Join-Path $codexDir 'hooks.json'
$hookFiles = @(
    'codex-pet-status.ps1',
    'codex-pet-permission-request.ps1',
    'codex-pet-pre-tool-use.ps1'
)

$petFiles = @(
    'pet.ps1',
    'start-pet.vbs',
    'pangdun.png',
    'pangdun_blink.png',
    'pangdun_happy.png',
    'pangdun_hold.png',
    'pangdun_look.png',
    'pangdun_pixel.png',
    'pangdun_slipper.png',
    'pangdun_think.png',
    'pangdun_walk1.png',
    'pangdun_walk2.png',
    'pangdun_walk3.png',
    'pangdun_walk4.png',
    'pangdun_walk5.png',
    'pangdun_walk6.png',
    'pangdun_walk7.png',
    'pangdun_walk8.png',
    'pangdun_walk9.png',
    'pangdun_walk10.png',
    'pangdun_walk11.png',
    'pangdun_worry.png'
)

foreach ($name in $petFiles + $hookFiles + @('hooks.json.example')) {
    $source = Join-Path $SourceDir $name
    if (-not (Test-Path -LiteralPath $source -PathType Leaf)) {
        throw "Required source file is missing: $source"
    }
}

New-Item -ItemType Directory -Path $petDir, $hookDir -Force | Out-Null
foreach ($name in $petFiles) {
    Copy-Item -LiteralPath (Join-Path $SourceDir $name) -Destination (Join-Path $petDir $name) -Force
}
foreach ($name in $hookFiles) {
    Copy-Item -LiteralPath (Join-Path $SourceDir $name) -Destination (Join-Path $hookDir $name) -Force
}

$examplePath = Join-Path $SourceDir 'hooks.json.example'
$petConfig = Get-Content -LiteralPath $examplePath -Raw | ConvertFrom-Json
$utf8NoBom = New-Object System.Text.UTF8Encoding($false)

if (-not (Test-Path -LiteralPath $hooksFile)) {
    $json = $petConfig | ConvertTo-Json -Depth 32
    [System.IO.File]::WriteAllText($hooksFile, $json, $utf8NoBom)
    Write-Host "Created $hooksFile"
} else {
    $stamp = Get-Date -Format 'yyyyMMdd-HHmmss-fff'
    $backup = "$hooksFile.bak-$stamp"
    Copy-Item -LiteralPath $hooksFile -Destination $backup
    Write-Host "Backed up existing hooks to $backup"

    try {
        $config = Get-Content -LiteralPath $hooksFile -Raw | ConvertFrom-Json
    } catch {
        throw "Existing hooks.json is not valid JSON. It was not changed. Backup: $backup"
    }

    if ($null -eq $config.hooks) {
        $config | Add-Member -MemberType NoteProperty -Name hooks -Value ([pscustomobject]@{})
    }

    foreach ($prop in @($config.hooks.PSObject.Properties)) {
        $cleanGroups = @($prop.Value | Where-Object { $null -ne $_ })
        $config.hooks.$($prop.Name) = $cleanGroups
    }

    foreach ($eventName in @('SessionStart', 'UserPromptSubmit', 'PreToolUse', 'PermissionRequest', 'PostToolUse', 'Stop')) {
        $desiredGroup = $petConfig.hooks.$eventName[0]
        $existingGroups = @()
        if ($config.hooks.PSObject.Properties.Name -contains $eventName) {
            $existingGroups = @($config.hooks.$eventName | Where-Object { $null -ne $_ })
        }
        $alreadyInstalled = $false
        $desiredCommands = @($desiredGroup.hooks | ForEach-Object { [string]$_.command })

        foreach ($group in $existingGroups) {
            foreach ($handler in @($group.hooks)) {
                if ($desiredCommands -contains [string]$handler.command) {
                    $alreadyInstalled = $true
                }
            }
        }

        if (-not $alreadyInstalled) {
            $mergedGroups = @($existingGroups) + @($desiredGroup)
            if ($config.hooks.PSObject.Properties.Name -contains $eventName) {
                $config.hooks.$eventName = $mergedGroups
            } else {
                $config.hooks | Add-Member -MemberType NoteProperty -Name $eventName -Value $mergedGroups
            }
        }
    }

    $json = $config | ConvertTo-Json -Depth 32
    [System.IO.File]::WriteAllText($hooksFile, $json, $utf8NoBom)
    Write-Host "Merged Codex Desktop Pet hooks into $hooksFile"
}

Write-Host "Installed pet files to $petDir"
Write-Host "Installed hook scripts to $hookDir"
Write-Host "Open Codex, run /hooks, and trust the new hook definitions."
