# Codex Desktop Pet PreToolUse observer and high-confidence safety guard.
# Safe tools emit no decision. Dangerous shell commands are denied.
# Compatible with Windows PowerShell 5.1. Keep ASCII-only.

$ErrorActionPreference = 'SilentlyContinue'

function Write-PetStatus([string]$Status) {
    try {
        $petDir = Join-Path $env:USERPROFILE '.codex-pet'
        if (-not (Test-Path -LiteralPath $petDir)) {
            New-Item -ItemType Directory -Path $petDir -Force | Out-Null
        }
        $timestamp = [System.DateTimeOffset]::UtcNow.ToUnixTimeSeconds()
        Set-Content -LiteralPath (Join-Path $petDir 'status.txt') -Value "$Status|$timestamp" -Encoding ASCII -Force
    } catch {}
}

function Get-DangerReason([string]$Command) {
    if ([string]::IsNullOrWhiteSpace($Command)) { return $null }

    $text = $Command.Trim()
    $lower = $text.ToLowerInvariant()

    # Disk formatting, partition destruction, and full-disk initialization.
    if ($lower -match '(^|[;&|]\s*)format(\.com)?\s+[a-z]:' -or
        $lower -match '\b(clear-disk|initialize-disk|remove-partition|format-volume)\b' -or
        $lower -match '\b(wipefs|mkfs(\.[a-z0-9]+)?)\b' -or
        ($lower -match '\bdiskpart(\.exe)?\b' -and
         $lower -match '\b(clean|delete\s+(disk|partition|volume)|convert\s+(gpt|mbr)|create\s+partition)\b')) {
        return 'Blocked high-confidence disk or partition destruction.'
    }

    # Boot configuration and volume snapshot destruction.
    if ($lower -match '\bbcdedit(\.exe)?\b.*\s/delete\b' -or
        $lower -match '\b(vssadmin(\.exe)?\s+delete\s+shadows|wmic(\.exe)?\s+shadowcopy\s+delete)\b' -or
        $lower -match '\bdelete\s+shadows\b.*\b(all|/all)\b') {
        return 'Blocked boot configuration or volume snapshot destruction.'
    }

    # Critical system registry removal.
    if ($lower -match '\breg(\.exe)?\s+delete\s+(\"|''|)(hklm|hkey_local_machine)\\(sam|security|system|software)(\\|\"|''|\s|$)') {
        return 'Blocked deletion of a critical system registry tree.'
    }

    # Recursive forced deletion of a drive root or critical Windows/user roots.
    $criticalDelete = @(
        '(?i)\b(remove-item|del|erase|rd|rmdir)\b[^\r\n]*(/s|-recurse|\s-r\b)[^\r\n]*(/q|-force|\s-f\b)[^\r\n]*(["'']?[a-z]:\\["'']?)(\s|$)',
        '(?i)\b(remove-item|del|erase|rd|rmdir)\b[^\r\n]*(/s|-recurse|\s-r\b)[^\r\n]*(/q|-force|\s-f\b)[^\r\n]*(%userprofile%|\$env:userprofile|~[/\\]?)(["'']?)(\s|$)',
        '(?i)\b(remove-item|del|erase|rd|rmdir)\b[^\r\n]*(/s|-recurse|\s-r\b)[^\r\n]*(/q|-force|\s-f\b)[^\r\n]*(%windir%|%systemroot%|\$env:windir|\$env:systemroot|[a-z]:\\windows)(["'']?)(\\|\s|$)',
        '(?i)\brm\b[^\r\n]*\s-(?:[a-z]*r[a-z]*f|[a-z]*f[a-z]*r)[a-z]*\s+(--\s+)?(/|~)(\s|$)'
    )
    foreach ($pattern in $criticalDelete) {
        if ($text -match $pattern) {
            return 'Blocked recursive forced deletion of a critical root.'
        }
    }

    return $null
}

function Get-WorkStatus([string]$ToolName, [string]$Command) {
    $tool = [string]$ToolName
    $cmd = [string]$Command
    $toolLower = $tool.ToLowerInvariant()
    $lower = $cmd.ToLowerInvariant()

    if ($toolLower -match '(apply_patch|write|edit|patch)') { return 'editing' }
    if ($toolLower -match '(search|find|open|read|list|grep|rg|get-content)') { return 'tooling' }
    if ($toolLower -match '(test|pytest|jest|vitest|mocha|rspec|unittest)') { return 'testing' }
    if ($toolLower -match '(build|compile|run|shell|bash|exec)') {
        if ($lower -match '(^|\s)(npm|pnpm|yarn|bun|cargo|go|pytest|python\s+-m|dotnet|mvn|gradle|uv|tox)\s+test\b' -or
            $lower -match '\b(pytest|vitest|jest|mocha|rspec|go test|cargo test|ctest|dotnet test)\b') {
            return 'testing'
        }
        if ($lower -match '\b(build|compile|run|start|serve|dev|watch|install|restore|publish|deploy|exec|powershell|pwsh|python|node|bash|sh|cmd)\b') {
            return 'running'
        }
    }
    return 'tooling'
}

try {
    $raw = [Console]::In.ReadToEnd()
    $payload = $raw | ConvertFrom-Json
    Write-PetStatus 'tooling'

    $toolName = [string]$payload.tool_name
    $command = ''
    if ($null -ne $payload.tool_input -and $null -ne $payload.tool_input.command) {
        if ($payload.tool_input.command -is [System.Array]) {
            $command = (@($payload.tool_input.command) -join ' ')
        } else {
            $command = [string]$payload.tool_input.command
        }
    }

    $workStatus = Get-WorkStatus $toolName $command
    Write-PetStatus $workStatus

    $isShell = $toolName -match '^(Bash|shell_command|exec_command)$'
    if ($isShell) {
        $reason = Get-DangerReason $command
        if ($reason) {
            Write-PetStatus 'blocked'
            $result = @{
                hookSpecificOutput = @{
                    hookEventName = 'PreToolUse'
                    permissionDecision = 'deny'
                    permissionDecisionReason = $reason
                }
            }
            $result | ConvertTo-Json -Compress -Depth 8
        }
    }
} catch {}

exit 0
