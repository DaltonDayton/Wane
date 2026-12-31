# Screenshot plan

These shots still need capturing in the WoW Forever client. Do not invent stand-in images. After a shot is taken, save it under `docs/images/` with the filename below, then replace the matching placeholder in `README.md`. For CurseForge, upload the same files in the project's **Images** tab and embed each one in the description by the URL CurseForge gives it.

Use the game's screenshot key, or `/run Screenshot()`. Crop to the recommended size. PNG is preferred.

`Alt+Z` hides the whole interface. Use it only when a shot is meant to show the world with the UI gone. Leave the UI visible when the shot is about faded or shown frames.

## 1. Resting interface

- **What to show**: Wane at rest. Bars, Player, Bags/Menu and Objective Tracker are ticked, the mouse is off those frames, you have no target, and you are out of combat. The world is visible where those frames usually sit. Leave the minimap, chat, and Wane's minimap button.
- **Where and how**: a quiet outdoor questing area in daylight, such as Elwynn Forest or Durotar. Stand still. Close the settings window. Do not press `Alt+Z`.
- **Filename**: `docs/images/resting-interface.png`
- **Size**: 1920×1080

## 2. Shown on hover

- **What to show**: the same groups as shot 1, with the mouse over an action bar so the Bars group has faded in. Other ticked groups that nothing is calling stay at rest.
- **Where and how**: same place and camera as shot 1, so the pair can sit side by side. Hover one action bar and wait for the fade to finish. Settings closed. Do not press `Alt+Z`.
- **Filename**: `docs/images/shown-on-hover.png`
- **Size**: 1920×1080

## 3. Settings, Fade tab

- **What to show**: the Wane window with **Player** selected, the **Fade** tab open, and the Player frames outlined. Resting alpha, fade times, curves, and the condition list should be readable, including health and mana with **Soften**.
- **Where and how**: anywhere the Player frame is on screen. Type `/wane`, click **Player**, open **Fade**. Hide bags, the map, and other panels. `Alt+Z` would hide this window too, so leave the UI on.
- **Filename**: `docs/images/settings-fade.png`
- **Size**: 1920×1080. If the window is the subject, a 1600×900 crop that still shows the outlined Player frame is fine.

## 4. Frame picker

- **What to show**: the picker overlay with a frame outlined, the banner naming its path, and the hint line: scroll for the parent, right-click or Escape to cancel.
- **Where and how**: `/wane`, **Frames**, **Pick a frame**. Point at a clear frame such as `PlayerFrame` or an action bar. Keep the settings window closed while picking, which is what the addon already does. Do not press `Alt+Z`.
- **Filename**: `docs/images/frame-picker.png`
- **Size**: 1920×1080

## 5. Range indicator

- **What to show**: a hostile target and the range dot, green if the measuring spell can reach and red if it cannot. The target frame should be in the shot so the color has a subject.
- **Where and how**: `/wane`, **Range indicator**, tick **Show a dot**. Leave **Hostile targets** on. Target a hostile mob at a known distance, then close the panel so the dot is no longer draggable. A training dummy or a quest mob in the open world both work. Do not press `Alt+Z`.
- **Filename**: `docs/images/range-indicator.png`
- **Size**: 1920×1080. A 1280×720 crop around the target and the dot is enough if the full UI is noisy.
