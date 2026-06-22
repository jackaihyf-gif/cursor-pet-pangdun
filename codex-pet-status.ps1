# Codex Desktop Pet status hook.
# Writes "status|unixtime" and always exits successfully. Keep ASCII-only.
param([string]$Status = 'idle')

$ErrorActionPreference = 'SilentlyContinue'

if (@('idle', 'thinking', 'done', 'approval', 'blocked', 'tooling') -notcontains $Status) {
    $Status = 'idle'
}

try {
    $petDir = Join-Path $env:USERPROFILE '.codex-pet'
    if (-not (Test-Path $petDir)) {
        New-Item -ItemType Directory -Path $petDir -Force | Out-Null
    }

    $statusFile = Join-Path $petDir 'status.txt'
    $timestamp = [System.DateTimeOffset]::UtcNow.ToUnixTimeSeconds()
    Set-Content -LiteralPath $statusFile -Value "$Status|$timestamp" -Encoding ASCII -Force
} catch {}

exit 0
