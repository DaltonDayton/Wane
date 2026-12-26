# Wane verification map

This directory is the maintained source for verifying what a player can do with Wane, as far as
that can be automated. Read this index, then use the matching feature file to find the checks that
cover a change and the parts no check reaches.

## Baseline preconditions

- Run from the addon root.
- `lua5.1`, `luajit` and `lua` are installed.
- `verify.sh offline` and `verify.sh doctor` both exit 0 before the change is judged.

## Driving conventions

- Everything is driven by `.claude/skills/verify/verify.sh offline`, which runs every test file.
- A sub-feature is proven by named checks. Find one with `grep -n "<label>" tests/<file>`; it
  passed if its file printed `checks passed`, because a file stops at its first failure.
- A change no check reaches gets a new check in the test file the feature names.
- The recipes ask nothing of the user. A one-off in-game check is offered only as the skill's
  `One-off in-game check` section allows, and is never written into a recipe.

## Proof and skip reporting

- Report the feature ID, the test file and the check labels that cover the change.
- Report every sub-feature marked `in game only` as not verified. That is an acceptable result,
  not a gap to close on every run.
- A check added for the change should be seen to fail without the change where practical; say
  whether it was.

## Feature entry contract

Each feature file starts with an H1 title and one paragraph describing what the player sees. It
then uses exactly four H2 sections in this order: `Sub-features`, `How to get to it (user POV)`,
`Driving it with verify.sh`, `Gotchas`.

## Features

- [Switching on and off](./on-off.md) covers the whole addon's switch from chat, the window and the minimap button.
- [Fading](./fading.md) covers groups hiding at rest and showing on hover, combat, a target, and health or mana.
- [Group settings](./group-settings.md) covers the Fade tab: the group tick, alphas, fade times, curves and conditions.
- [Editing groups](./group-editing.md) covers the Frames tab: new groups, renaming, picking and removing frames, deleting, restoring.
- [Range indicator](./range-indicator.md) covers the dot that shows whether the target is in range.
