# Wane

A World of Warcraft addon that keeps the interface out of sight until something calls for it, and fades it in and out when it does.

## Features

- **Groups of frames**: action bars, unit frames and other interface frames fade together as one group. A group you have not ticked is left alone.
- **Conditions you choose**: show a group on mouseover, in combat, with a target, while health or mana is not full, mounted, in a dungeon or raid, in a group, in a city or inn, casting, dead, with a pet, or while a modifier key is held. A condition can also hide a group.
- **Custom conditions**: any macro conditional, such as `[group:raid]`.
- **Your own groups**: make a group, then add frames by pointing at them or by typing their name. This works for other addons' frames too, such as a damage meter window.
- **Tunable fades**: resting alpha, fade-in and fade-out times, easing curves, and a linger time per condition.

## Usage

Type `/wane` or left-click the minimap button, tick a group in the list on the left, and close the window.

## Install

Copy this folder into `Interface/AddOns/` as `Wane`.

## Development

One command checks everything that can be checked outside the game, and CI runs the same one. It needs `lua5.1` and `luajit`:

```sh
.claude/skills/verify/verify.sh offline
```

## License

[MIT](LICENSE). The libraries under `Libs/` keep their own licenses.
