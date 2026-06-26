# Slipper Interaction Assets

Codex Desktop Pet keeps the slipper as a separate draggable image layer. The
dog body frames only show Pangdun's reaction; they should not draw the loose
slipper unless the frame is a theme-specific `hold` image.

## Current Themes

- `winter`: `pangdun_slipper.png` plus `pangdun_hold.png`.
- `summer`: `pangdun_slipper_summer.png` plus `pangdun_hold_summer.png`.

The active theme is stored in:

```text
%USERPROFILE%\.codex-pet\slipper_theme.txt
```

Use the pet's right-click `Slipper style` menu to switch themes.

## Reach Frames

`pangdun_reach1.png`, `pangdun_reach2.png`, and `pangdun_reach3.png` are shared
by all slipper themes.

- Size: `820x1080`.
- Background: transparent.
- Action: wind-up, main reach, full reach.
- Important: do not draw the slipper in these frames.
- Trigger: the loose slipper is lifted high enough in the pet window
  (`Margin.Top < 148` in `pet.ps1`).

If a reach frame is missing, the pet falls back to the `look` frame while still
tracking the lifted slipper.

## Catch Frames

`pangdun_catch1.png` and `pangdun_catch2.png` are optional shared bridge frames.
They play after the user releases the slipper inside the catch zone and before
the theme-specific `hold` frame.

If catch frames are missing, the pet skips the bridge and keeps the older
happy-to-hold behavior.

## Adding Another Theme

Add a loose slipper PNG and a matching hold PNG, then add a theme entry in
`pet.ps1` with these fields:

```powershell
name = @{ Label = 'Menu label'; Slipper = 'loose.png'; Hold = 'hold.png' }
```

The reach and catch frames can stay shared unless the new theme needs a special
pose.
