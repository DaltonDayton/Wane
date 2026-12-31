Wane keeps the interface out of sight until something calls for it, and fades it in and out when it does.

Nothing is hidden when you install it. You tick the groups you want faded.

<!-- Images are uploaded in the CurseForge project's Images tab and embedded by URL. Capture the shots in docs/SCREENSHOTS.md first. Do not invent stand-in images. Suggested embeds: resting-interface, shown-on-hover, and settings-fade, once they have CurseForge image URLs. -->

## Features

- **Groups of frames**: action bars, unit frames and other interface frames fade together as one group. A group you have not ticked is left alone.
- **Conditions you choose**: show a group on mouseover, in combat, with a target, while health or mana is not full, mounted, in a dungeon or raid, in a group, in a city or inn, casting, dead, with a pet, or while a modifier key is held. A condition can also hide a group.
- **Custom conditions**: any macro conditional, such as `[group:raid]`.
- **Your own groups**: make a group, then add frames by pointing at them or by typing their name. This works for other addons' frames too.
- **Tunable fades**: resting alpha, fade-in and fade-out times, easing curves, and a linger time per condition.
- **Range indicator**: an optional dot that turns green when your target is in range of a spell and red when it is not.

## How to use it

Type `/wane` or left-click the minimap button, tick a group in the list on the left, and close the window.

`/wane off` and `/wane on` switch the whole addon, as does a right-click on the minimap button.

Starter groups: Bars, Player, Resource, Meter, XP/Rep Bars, Bags/Menu and Objective Tracker. All start switched off.

## Slash commands

| Command | What it does |
| --- | --- |
| `/wane` | Opens or closes the settings window |
| `/wane on` | Switches the addon on |
| `/wane off` | Switches the addon off and shows every frame it had hidden |

## Compatibility

Built for WoW Forever. A group you have not ticked is left alone, including frames from other addons.

## Feedback

Found a frame that will not fade, or a bug? Open an issue on [GitHub](https://github.com/DaltonDayton/Wane/issues). Source is at [github.com/DaltonDayton/Wane](https://github.com/DaltonDayton/Wane).
