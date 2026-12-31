# Wane

A World of Warcraft addon for WoW Forever that keeps the interface out of sight until something calls for it, and fades it in and out when it does.

<!-- Screenshot still needed: docs/images/resting-interface.png — see docs/SCREENSHOTS.md. Capture it in game; do not invent a stand-in. -->

<!-- Screenshot still needed: docs/images/shown-on-hover.png — see docs/SCREENSHOTS.md. Capture it in game; do not invent a stand-in. -->

## Features

- **Groups of frames**: action bars, unit frames and other interface frames fade together as one group. A group you have not ticked is left alone.
- **Conditions you choose**: show a group on mouseover, in combat, with a target, while health or mana is not full, mounted, in a dungeon or raid, in a group, in a city or inn, casting, dead, with a pet, or while a modifier key is held. A condition can also hide a group.
- **Custom conditions**: any macro conditional, such as `[group:raid]`.
- **Your own groups**: make a group, then add frames by pointing at them or by typing their name. This works for other addons' frames too.
- **Tunable fades**: resting alpha, fade-in and fade-out times, easing curves, and a linger time per condition. Health and mana can soften out over the last of the bar instead of lingering.
- **Range indicator**: an optional dot that turns green when your target is in range of a spell and red when it is not.
- **Nothing hidden on install**: every starter group starts switched off. Tick the ones you want.

## Usage

Type `/wane` or left-click the minimap button, tick a group in the list on the left, and close the window.

| Command | What it does |
| --- | --- |
| `/wane` | Opens or closes the settings window |
| `/wane on` | Switches the addon on |
| `/wane off` | Switches the addon off and shows every frame it had hidden |

Any other word after `/wane` prints those commands. Right-click the minimap button to switch the addon on or off. The **Enabled** tick in the window does the same. Untick **Minimap button** to hide the button.

Starter groups, all switched off until you tick them: Bars, Player, Resource, Meter, XP/Rep Bars, Bags/Menu, and Objective Tracker.

In the window:

- **Fade**: resting alpha, fade times, curves, and each condition's show or hide, alpha, linger, or soften. **Preview** shows the group. **Reset settings** puts that group back, and leaves its tick as it is.
- **Frames**: rename the group, pick a frame, add one by name, or remove one. A frame belongs to one group.
- **+ New group**, **Switch all on**, **Restore defaults**. Restoring brings the starter groups back, switched off, and drops every change.
- **Range indicator**: opens the panel beside the window. The dot is off until you turn it on.

Settings are saved in `WaneDB`.

<!-- Screenshot still needed: docs/images/settings-fade.png — see docs/SCREENSHOTS.md -->

## Install

Get it from [CurseForge](https://www.curseforge.com/wow/addons/wane) with the CurseForge app, or unzip the download into `Interface/AddOns/` so the folder is `Interface/AddOns/Wane`.

## FAQ

**Why is nothing hidden?** A new install hides nothing. Tick a group, or press **Switch all on**.

**A listed frame says "not found yet".** That frame is not in the client yet, often because another addon has not loaded it. Wane picks it up when it appears.

**Why can't health or mana linger or hide?** The client keeps those values secret. Wane never reads them. It asks the client to fade the group, and **Soften** fades it out over the last of the bar. Mana means mana, not rage or energy. A class with no mana skips that condition.

**Is the range dot a distance in yards?** No. The client only says whether one spell would reach the target. Each class has a default hostile spell, and some classes also have a default friendly spell. You can name another. Grey means the client would not say.

**Which instances count as a dungeon or raid?** Party and raid instances. Battlegrounds, arenas, and scenarios do not.

**Can I fade nameplates?** No. The picker skips them, and Wane cannot fade them.

## Development

One command checks everything that can be checked outside the game, and CI runs the same one. It needs `lua5.1` and `luajit`:

```sh
.claude/skills/verify/verify.sh offline
```

In-game shots for this README and the CurseForge page are listed in [docs/SCREENSHOTS.md](docs/SCREENSHOTS.md). Those images still need capturing.

## License

[MIT](LICENSE). The libraries under `Libs/` keep their own licenses.
