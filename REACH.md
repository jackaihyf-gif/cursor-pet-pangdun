# Reach animation (slipper) — art brief

## 中文摘要

- **3 张**：`pangdun_reach1` → `pangdun_reach2` → `pangdun_reach3` 硬切循环。
- **动作**：双前爪上举去够；**肉垫/掌心朝向观众**；图里不要画拖鞋、不要叼鞋（叼鞋仍用 `hold`）。
- **触发**：拖鞋在窗口里 **明显举高**（`Margin.Top < 148`，在 `pet.ps1` 搜 `reachYThresh` 可调）。
- **流程**：`assets/reach1_raw.png` … `reach3_raw.png` → 运行 `_normreach.ps1` → 重启胖墩。缺图时够拖鞋阶段会退回 `look`。

## Goal

Three hard-cut frames `pangdun_reach1.png` … `pangdun_reach3.png` (820×1080, same style as `pangdun.png`): the dog **raises both forepaws upward** toward the draggable slipper, **palms/paw pads visible** (tilted toward the camera), in a short **wind-up → full reach → hold or slight overshoot** rhythm.

## When it plays in the app

- Only when the slipper is **clearly lifted high** inside the pet window: `Margin.Top < 148` (see `$script:reachYThresh` in `pet.ps1`; raise the number if you want a lower bar, lower the number if you want an earlier reaction).
- Cycles **reach1 → reach2 → reach3 → reach1** at ~7 timer ticks per frame (~8.5 changes/sec at 17 ms tick).

## Frame breakdown (suggested)

1. **reach1** — Slight crouch / weight shift; paws leaving the ground or just lifting; eyes already tracking up.
2. **reach2** — Main pose: both paws up, **pads facing the viewer**, elbows bent; head tilted up toward the slipper zone (upper-right of the 204×250 window is typical).
3. **reach3** — Same idea as reach2 with a small change: paws a bit higher or wider, or a tiny lean, so the loop does not look like a 2-frame flip-flop.

Do **not** draw the slipper into these frames (it stays a separate UI layer). Do **not** show the slipper in the mouth here; the existing `hold` frame handles “got it”.

## Style locks

- Match `pangdun.png`: white Westie, line weight, eye style, ear shape.
- Transparent background on delivery (or near-white for auto-key in `_normreach.ps1`).
- **Foot baseline** must match idle after normalization (use `_normreach.ps1`).

## Pipeline

1. Export AI or hand art as `assets/reach1_raw.png`, `reach2_raw.png`, `reach3_raw.png` (any reasonable resolution).
2. Run:

   ```powershell
   powershell -NoProfile -ExecutionPolicy Bypass -File "$env:USERPROFILE\.cursor\cursor-pet\_normreach.ps1"
   ```

3. Confirm outputs under `%USERPROFILE%\.cursor\cursor-pet\`: `pangdun_reach1.png` … `pangdun_reach3.png`.
4. Restart the pet.

If any `pangdun_reachN.png` is missing, the pet **falls back to the old `look` frame** while reaching (still reacts to height).

## Optional reference

You can keep a single photo (e.g. puppy standing on hind legs) in `assets/reach_ref_photo.png` as a **pose hint only**; final art should still match the chibi `pangdun` model, not the photo literally.
