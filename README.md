# Codex Desktop Pet

A small Windows desktop companion that reacts to Codex lifecycle, tool, and
approval hooks. It uses Windows PowerShell 5.1 and WPF, with no third-party
runtime dependencies.

## States

| State | Codex event | Behavior |
|---|---|---|
| `idle` | `SessionStart` | Calm/default animation |
| `thinking` | `UserPromptSubmit`, `PostToolUse` | Working animation |
| `tooling` | `PreToolUse` | Tool-use animation |
| `approval` | `PermissionRequest` | Shows that Codex is waiting for approval |
| `blocked` | Dangerous shell command detected by `PreToolUse` | Worried animation, then returns to thinking after about 8 seconds |
| `done` | `Stop` | Completion animation, then returns to idle after about 6 seconds |

All status hooks write `%USERPROFILE%\.codex-pet\status.txt` as:

```text
status|unixtime
```

## Safety model

This version visualizes approval requests and blocks a small set of
high-confidence destructive shell commands. It does not take over Codex's full
approval system and never automatically approves a command.

The guard covers disk/partition destruction, forced recursive deletion of drive
roots or critical Windows/user roots, boot configuration deletion, volume
snapshot deletion, and deletion of critical system registry trees. It
intentionally does not block ordinary file deletion, `git reset --hard`,
`git clean`, shutdown/restart commands, or arbitrary MCP tools.

`PermissionRequest` only writes the `approval` status. Its hook emits no allow
or deny response, so Codex continues its normal user or automatic-review
approval flow.

## Install

Open Windows PowerShell in this project folder and run:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\install.ps1
```

The installer:

- Copies the pet to `%USERPROFILE%\.codex-pet`.
- Copies all pet hook scripts to `%USERPROFILE%\.codex\hooks`.
- Creates or merges `%USERPROFILE%\.codex\hooks.json`.
- Makes a timestamped backup before changing an existing `hooks.json`.
- Preserves unrelated configuration and avoids duplicate pet hooks.
- Refuses to overwrite an existing `hooks.json` if it is invalid JSON.

Do not copy `hooks.json.example` over an existing hooks file. Use the installer
or merge the example manually.

## Trust the hooks

New or changed command hooks must be reviewed. Open Codex and run:

```text
/hooks
```

Review and trust the six Codex Desktop Pet definitions: `SessionStart`,
`UserPromptSubmit`, `PreToolUse`, `PermissionRequest`, `PostToolUse`, and
`Stop`. Trust is tied to the exact hook definition, so future command changes
may require another review.

## Start

Double-click:

```text
%USERPROFILE%\.codex-pet\start-pet.vbs
```

Or run:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File "$env:USERPROFILE\.codex-pet\pet.ps1"
```

## Interaction

- Drag the pet to move it; its position is remembered.
- Double-click it for a reaction.
- Right-click for movement, reminders, reset, and exit controls.
- The old pet-owned approval popup is disabled. Approval stays in Codex.
- A tool requiring approval can remain in `approval` until `PostToolUse` or
  `Stop` supplies the next state.

## Manual tests

Use a temporary profile when testing hooks directly:

```powershell
$testHome = Join-Path $env:TEMP "codex-pet-test"
New-Item -ItemType Directory -Path $testHome -Force | Out-Null
$oldHome = $env:USERPROFILE
$env:USERPROFILE = $testHome
```

Test approval observation. The command must print nothing, and `status.txt`
must contain `approval|<unixtime>`:

```powershell
'{"hook_event_name":"PermissionRequest","tool_name":"Bash","tool_input":{"command":"echo ok"}}' |
  powershell -NoProfile -ExecutionPolicy Bypass -File .\codex-pet-permission-request.ps1
Get-Content "$env:USERPROFILE\.codex-pet\status.txt"
```

Test a safe tool. It must print nothing and write `tooling|<unixtime>`:

```powershell
'{"hook_event_name":"PreToolUse","tool_name":"Bash","tool_input":{"command":"Write-Host ok"}}' |
  powershell -NoProfile -ExecutionPolicy Bypass -File .\codex-pet-pre-tool-use.ps1
Get-Content "$env:USERPROFILE\.codex-pet\status.txt"
```

Test detection without executing the dangerous command. This must return deny
JSON and write `blocked|<unixtime>`:

```powershell
'{"hook_event_name":"PreToolUse","tool_name":"Bash","tool_input":{"command":"Remove-Item -Recurse -Force C:\\"}}' |
  powershell -NoProfile -ExecutionPolicy Bypass -File .\codex-pet-pre-tool-use.ps1
Get-Content "$env:USERPROFILE\.codex-pet\status.txt"
```

Restore the profile variable after direct tests:

```powershell
$env:USERPROFILE = $oldHome
```

For an end-to-end test, reinstall, run `/hooks`, trust the changed definitions,
start the pet, submit a prompt that uses a harmless tool, and observe
`thinking -> tooling -> thinking -> done`. Trigger a normal Codex approval
request and verify that the pet shows `approval` while Codex still presents its
usual approval UI.

## Start automatically

Press `Win + R`, enter `shell:startup`, and create a shortcut to:

```text
%USERPROFILE%\.codex-pet\start-pet.vbs
```

## Uninstall

1. Exit the pet from its right-click menu.
2. Delete `%USERPROFILE%\.codex-pet`.
3. Delete these files from `%USERPROFILE%\.codex\hooks`:
   `codex-pet-status.ps1`, `codex-pet-permission-request.ps1`, and
   `codex-pet-pre-tool-use.ps1`.
4. Back up `%USERPROFILE%\.codex\hooks.json`, then remove only handlers whose
   command contains one of those three script names.
5. Remove any startup shortcut you created.

The old `%USERPROFILE%\.cursor\cursor-pet` directory is not migrated or deleted
automatically.

## Customize

- Edit `pet.ps1` to adjust animation timing, reminders, or state visuals.
- Replace the `pangdun*.png` assets while preserving their filenames.
- Edit the conservative patterns in `codex-pet-pre-tool-use.ps1` only after
  testing safe and dangerous examples.
- After changing hook commands or configuration, run `/hooks` and review trust
  again.
