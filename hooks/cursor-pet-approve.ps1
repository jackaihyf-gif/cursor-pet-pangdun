# Cursor Pet approval hook (beforeShellExecution).
#
# When the pet's "takeover" toggle is ON *and* the pet process is alive, this
# hook hands the approval decision to the desktop pet: it writes a request file
# that the pet turns into an on-screen [Run]/[Skip] option box, then blocks
# until the user clicks. Otherwise it returns an empty decision so Cursor keeps
# its normal behavior.
#
# Safety: if no choice is made within ~115s (or the pet dies), it returns
# permission "ask" so Cursor's native approval UI takes over -- you are never
# stuck. Keep this file ASCII-only (Windows PowerShell 5.1 codepage parsing).

$ErrorActionPreference = 'SilentlyContinue'

function Respond($obj) {
    ($obj | ConvertTo-Json -Compress) | Write-Output
    exit 0
}

# Drain stdin as raw UTF-8 bytes. Cursor pipes UTF-8 JSON (sometimes with a BOM);
# reading via [Console]::In uses the OEM codepage on localized Windows (e.g. GBK),
# which corrupts the leading bytes and breaks JSON parsing. Decode the bytes ourselves.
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
# strip UTF-8 BOM / zero-width marks and surrounding whitespace
$raw = $raw.TrimStart([char]0xFEFF, [char]0xFFFE).Trim()

$dir   = Join-Path $env:USERPROFILE '.cursor\cursor-pet'
$onF   = Join-Path $dir 'approve_on.txt'
$beatF = Join-Path $dir 'heartbeat.txt'
$reqF  = Join-Path $dir 'approve_req.txt'
$respF = Join-Path $dir 'approve_resp.txt'

# Feature disabled -> stay out of the way (Cursor decides normally).
if (-not (Test-Path $onF)) { Respond @{} }

# Pet must be alive (heartbeat within 5s) or nobody can answer.
$alive = $false
try {
    if (Test-Path $beatF) {
        $b   = [int64]((Get-Content $beatF -Raw).Trim())
        $now = [System.DateTimeOffset]::UtcNow.ToUnixTimeSeconds()
        if (($now - $b) -le 5) { $alive = $true }
    }
} catch {}
if (-not $alive) { Respond @{} }

# Extract the command text for the preview.
$cmd = ''
try { $cmd = [string]((($raw | ConvertFrom-Json)).command) } catch {}
if (-not $cmd) { $cmd = '(command)' }
$oneline = ($cmd -replace '\s+', ' ').Trim()
if ($oneline.Length -gt 220) { $oneline = $oneline.Substring(0, 220) + '...' }

$id = [guid]::NewGuid().ToString('N')
Remove-Item $respF -ErrorAction SilentlyContinue
try {
    $line = '{0}|{1}|{2}' -f $id, ([System.DateTimeOffset]::UtcNow.ToUnixTimeSeconds()), $oneline
    Set-Content -Path $reqF -Value $line -Encoding UTF8 -Force
} catch { Respond @{} }

# Wait for the user's click (~115s), bailing early if the pet dies.
$decision = $null
for ($i = 0; $i -lt 1150; $i++) {
    Start-Sleep -Milliseconds 100
    if (Test-Path $respF) {
        try {
            $parts = ((Get-Content $respF -Raw).Trim()).Split('|')
            if ($parts[0] -eq $id) { $decision = $parts[1]; break }
        } catch {}
    }
    if (($i % 20) -eq 0) {
        try {
            $b2   = [int64]((Get-Content $beatF -Raw).Trim())
            $now2 = [System.DateTimeOffset]::UtcNow.ToUnixTimeSeconds()
            if (($now2 - $b2) -gt 6) { break }
        } catch { break }
    }
}

Remove-Item $reqF  -ErrorAction SilentlyContinue
Remove-Item $respF -ErrorAction SilentlyContinue

if ($decision -eq 'allow') {
    Respond @{ permission = 'allow' }
} elseif ($decision -eq 'deny') {
    Respond @{
        permission    = 'deny'
        user_message  = 'Skipped via Pangdun.'
        agent_message = 'The user skipped this command via the desktop pet. Do not retry it; ask the user how they want to proceed instead.'
    }
} else {
    # No answer in time (or pet gone) -> let Cursor show its native prompt.
    Respond @{ permission = 'ask' }
}
