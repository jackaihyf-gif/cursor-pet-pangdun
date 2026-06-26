# Codex Desktop Pet status hook.
# Writes "status|unixtime" and always exits successfully. Keep ASCII-only.
param([string]$Status = 'idle')

$ErrorActionPreference = 'SilentlyContinue'
$validStatuses = @('idle', 'thinking', 'tooling', 'editing', 'running', 'testing', 'approval', 'blocked', 'done', 'error')

function Resolve-Status([string]$DefaultStatus, $Payload) {
    $resolved = $DefaultStatus
    try {
        if ($null -eq $Payload) { return $resolved }
        $eventName = [string]$Payload.hook_event_name
        if ($eventName -eq 'Stop') {
            $stopStatus = [string]$Payload.status
            if ($stopStatus -match '^(error|failed|failure|aborted|cancelled)$') { return 'error' }
            return $resolved
        }
        if ($eventName -eq 'PostToolUse') {
            $failureText = ''
            if ($null -ne $Payload.failure_type) { $failureText = [string]$Payload.failure_type }
            elseif ($null -ne $Payload.tool_output -and $null -ne $Payload.tool_output.failure_type) { $failureText = [string]$Payload.tool_output.failure_type }
            elseif ($null -ne $Payload.tool_output -and $null -ne $Payload.tool_output.error) { $failureText = 'error' }
            if ($failureText -and $failureText -notmatch '^(permission|approval)_') { return 'error' }
            return 'thinking'
        }
    } catch {}
    return $resolved
}

if ($validStatuses -notcontains $Status) {
    $Status = 'idle'
}

try {
    $payload = $null
    $raw = [Console]::In.ReadToEnd()
    if (-not [string]::IsNullOrWhiteSpace($raw)) {
        try { $payload = $raw | ConvertFrom-Json } catch {}
    }

    $Status = Resolve-Status $Status $payload
    if ($validStatuses -notcontains $Status) { $Status = 'idle' }

    $petDir = Join-Path $env:USERPROFILE '.codex-pet'
    if (-not (Test-Path $petDir)) {
        New-Item -ItemType Directory -Path $petDir -Force | Out-Null
    }

    $statusFile = Join-Path $petDir 'status.txt'
    $timestamp = [System.DateTimeOffset]::UtcNow.ToUnixTimeSeconds()
    Set-Content -LiteralPath $statusFile -Value "$Status|$timestamp" -Encoding ASCII -Force
} catch {}

exit 0
