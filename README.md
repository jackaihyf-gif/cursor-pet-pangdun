# Cursor Pet Pangdun

Pangdun is a small WPF desktop pet for Cursor on Windows. It sits on top of the
desktop, reacts to Cursor Agent hooks, shows a pet-native command approval box,
walks around, and lets you drag a little slipper for it to reach.

The app is intentionally local and lightweight: PowerShell + WPF, no package
install required.

## Features

- Cursor Agent states: thinking, editing, running commands, testing, done, and
  error/worried.
- Optional command approval takeover for shell commands, with a pet-side
  Run/Skip box.
- Animated idle, blink, look, happy, worried, slipper hold, and walk frames.
- Draggable slipper toy; when lifted high enough, Pangdun reaches for it.
- Pomodoro and idle-stretch reminders from the right-click menu.

## Repository Layout

```text
.
├── pet.ps1                     # WPF desktop pet
├── start-pet.vbs               # hidden launcher for pet.ps1
├── pangdun*.png                # character frames and toy assets
├── hooks/
│   ├── cursor-pet-status.ps1   # writes status.txt from Cursor hooks
│   └── cursor-pet-approve.ps1  # optional shell-command approval bridge
├── hooks.json.example          # user-level Cursor hooks config example
├── REACH.md                    # art brief for reach-for-slipper frames
└── _*.ps1                      # helper scripts for normalization/restart/checks
```

Runtime files such as `status.txt`, `heartbeat.txt`, `pos.txt`, and
`approve_*.txt` are generated locally and ignored by Git.

## Install

Clone or download this repository, then copy the pet folder into Cursor's user
config area:

```powershell
$repo = "C:\path\to\cursor-pet-pangdun"
$pet = "$env:USERPROFILE\.cursor\cursor-pet"

New-Item -ItemType Directory -Path $pet -Force | Out-Null
Copy-Item "$repo\*" $pet -Recurse -Force
```

Install the hook scripts:

```powershell
$hooks = "$env:USERPROFILE\.cursor\hooks"
New-Item -ItemType Directory -Path $hooks -Force | Out-Null
Copy-Item "$repo\hooks\cursor-pet-status.ps1" $hooks -Force
Copy-Item "$repo\hooks\cursor-pet-approve.ps1" $hooks -Force
```

Then merge `hooks.json.example` into:

```text
%USERPROFILE%\.cursor\hooks.json
```

If you do not already have a hooks file, you can copy it directly:

```powershell
Copy-Item "$repo\hooks.json.example" "$env:USERPROFILE\.cursor\hooks.json"
```

## Start and Restart

Double-click `start-pet.vbs`, or run:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File "$env:USERPROFILE\.cursor\cursor-pet\pet.ps1"
```

To restart after editing assets or scripts:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File "$env:USERPROFILE\.cursor\cursor-pet\_restart.ps1"
```

## Interactions

- Drag Pangdun to move it; position is remembered.
- Right-click Pangdun for petting, walking, Pomodoro, idle reminders, command
  approval takeover, reset, and exit.
- Drag the slipper upward; when it is clearly lifted, Pangdun plays the reach
  animation if `pangdun_reach1.png` ... `pangdun_reach3.png` are present.

## Reach Animation Assets

See `REACH.md` for the art brief. The normalization helper expects:

```text
assets/reach1_raw.png
assets/reach2_raw.png
assets/reach3_raw.png
```

Then run:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File "$env:USERPROFILE\.cursor\cursor-pet\_normreach.ps1"
```

## Uninstall

- Exit the pet.
- Delete `%USERPROFILE%\.cursor\cursor-pet`.
- Remove the `cursor-pet-*` hook scripts from `%USERPROFILE%\.cursor\hooks`.
- Remove the Pangdun hook entries from `%USERPROFILE%\.cursor\hooks.json`.
