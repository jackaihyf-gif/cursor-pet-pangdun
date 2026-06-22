# Codex Desktop Pet PermissionRequest observer.
# Writes approval status but emits no decision, so Codex keeps its normal flow.
# Compatible with Windows PowerShell 5.1. Keep ASCII-only.

$ErrorActionPreference = 'SilentlyContinue'

try {
    [Console]::In.ReadToEnd() | Out-Null
    $petDir = Join-Path $env:USERPROFILE '.codex-pet'
    if (-not (Test-Path -LiteralPath $petDir)) {
        New-Item -ItemType Directory -Path $petDir -Force | Out-Null
    }

    $timestamp = [System.DateTimeOffset]::UtcNow.ToUnixTimeSeconds()
    Set-Content -LiteralPath (Join-Path $petDir 'status.txt') -Value "approval|$timestamp" -Encoding ASCII -Force
} catch {}

exit 0
