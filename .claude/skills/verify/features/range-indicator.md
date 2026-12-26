# Range indicator

A small dot near the middle of the screen shows whether the target is in range of one spell: green
when in range, red when not, grey when the game will not say. The player chooses whether it shows
for hostile and friendly targets and in combat, which spell measures the range, how large the dot
is and where it sits.

## Sub-features

- `range-settings` keeps the settings in the saved table: off until asked for, hostile targets
  watched by default, friendly ones not, shown in combat.
- `range-spell` picks the measuring spell: the class's default, or one the player names for that
  class and kind of target; clearing the name goes back to the default.
- `range-state` turns the client's answer into near, far, unknown, or nothing to show.
- `range-dot` is the dot on screen: its color, size, position, dragging, and hiding in combat or
  while the addon is off. In game only.
- `range-panel` is the `Range indicator` panel beside the settings window. In game only.

## How to get to it (user POV)

- Type `/wane`, or left-click the minimap button, then press `Range indicator` on the left. A panel
  opens beside the window.

## Driving it with verify.sh

Preconditions:

- The baseline in the [README](./README.md).

- **Run.** `.claude/skills/verify/verify.sh offline`. `range_test` and `smoke_test` print `checks passed`.
- **Settings.** `tests/range_test.lua` checks: `the settings are kept in the saved table`,
  `the indicator is off until asked for`, `hostile targets are watched by default`,
  `friendly ones are not`, `it stays in combat`.
- **Spell.** Checks: `a class has a spell to measure with`,
  `a kind of target that is switched off has none`,
  `a class with nothing to cast on a friend has none`,
  `the player's own spell is used over the class's`, `for that class alone`,
  `clearing it goes back to the class's`.
- **State.** Checks: `in range`, `out of range`,
  `a spell that cannot be cast on the target says nothing`,
  `an answer that may not be read is not guessed at`, `with no spell there is nothing to show`.
- **Dot builds.** `tests/smoke_test.lua` runs `ns.RefreshRange` at login and on every
  `/wane on` and `/wane off`. It passes if no Lua error is raised; there is no label.
- **Proof.** The `offline` output with `exit 0`, and the labels that cover the change.

## Gotchas

- `Indicator.lua` has no checks of its own. The dot is drawn on frames that accept any call, and
  the panel is never opened by a test, so a change there is proven only to load. Logic worth
  testing belongs in `Range.lua`, where `range_test.lua` reaches it.
- The class spell names in `Range.lua` are not checked against the client. A name the game does
  not know shows no dot for that class.
- Defaults come from a metatable and are not saved: only a touched setting appears under `range.`
  in `verify.sh state`.
- A typed and then cleared spell leaves an empty table for the class in the saved settings. That
  is expected.
