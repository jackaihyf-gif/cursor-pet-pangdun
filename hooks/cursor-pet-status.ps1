# Cursor Pet status hook helper.
# Writes the current agent status to the pet's status file as "status|unixtime".
# Always exits 0 and never blocks the agent. Keep ASCII-only.
#
# The first argument selects a MODE:
#   thinking | editing            -> write that status verbatim
#   shell                         -> read stdin command; testing vs running
#   fail                          -> read stdin; write error (unless interrupt / permission_denied)
#   stop                          -> read stdin status; completed->done, error->error, aborted->idle
param([string]$Mode = 'idle')

$ErrorActionPreference = 'SilentlyContinue'

# Drain stdin as raw UTF-8 (Cursor pipes UTF-8 JSON, sometimes with a BOM).
$raw = ''
try {
    if ([Console]::IsInputRedirected) {
        $stdin = [Console]::OpenStandardInput()
        $ms = New-Object System.IO.MemoryStream
        $stdin.CopyTo($ms)
        $raw = [System.Text.Encoding]::UTF8.GetString($ms.ToArray())
        $ms.Dispose()
    }
} catch {}
$raw = $raw.TrimStart([char]0xFEFF, [char]0xFFFE).Trim()
$obj = $null
if ($raw) { try { $obj = $raw | ConvertFrom-Json } catch {} }

$status = $null
switch ($Mode) {
    'thinking' { $status = 'thinking' }
    'editing'  { $status = 'editing' }
    'shell' {
        $cmd = ''
        if ($obj) { $cmd = [string]$obj.command }
        $status = 'running'
        $testRe = '(?i)(pytest|jest|vitest|mocha|rspec|phpunit|ctest|unittest|\btox\b|go\s+test|cargo\s+test|dotnet\s+test|mvn\s+test|gradle\w*\s+test|rails\s+test|(npm|yarn|pnpm|bun)\s+(run\s+)?test)'
        if ($cmd -match $testRe) { $status = 'testing' }
    }
    'fail' {
        $ft = ''; $intr = $false
        if ($obj) { $ft = [string]$obj.failure_type; $intr = [bool]$obj.is_interrupt }
        if (-not $intr -and ($ft -eq 'error' -or $ft -eq 'timeout')) { $status = 'error' }
    }
    'stop' {
        $st = 'completed'
        if ($obj -and $obj.status) { $st = [string]$obj.status }
        if     ($st -eq 'error')   { $status = 'error' }
        elseif ($st -eq 'aborted') { $status = 'idle' }
        else                       { $status = 'done' }
    }
    default { $status = $Mode }
}

if ($status) {
    try {
        $dir = Join-Path $env:USERPROFILE '.cursor\cursor-pet'
        if (-not (Test-Path $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
        $file = Join-Path $dir 'status.txt'
        $ts = [System.DateTimeOffset]::UtcNow.ToUnixTimeSeconds()
        Set-Content -Path $file -Value "$status|$ts" -Encoding ASCII -Force
    } catch {}
}

Write-Output '{}'
exit 0
