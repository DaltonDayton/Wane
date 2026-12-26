# Fading

A ticked group's frames rest hidden and fade in together when one of the group's conditions holds:
the mouse over them, combat, having a target, health or mana not full. They linger for a moment
after the condition ends and then fade out. A group that is not ticked is left alone.

## Sub-features

- `fade-rest` hides a ticked group's frames when nothing calls for them, by fading, not snapping.
- `fade-hover` shows the whole group while the mouse is over any one of its frames or hover areas.
- `fade-combat` shows the group in combat and for its linger time after.
- `fade-target` shows the `Player` group while there is a target.
- `fade-health-mana` shows the `Player` group while health or mana is not full, fading out over
  the last share of the bar.
- `fade-polled` covers the conditions asked on a timer: mounted, in a dungeon or raid, in a group,
  in a city or inn, casting, dead, having a pet, a modifier key held, and custom macro conditionals.
- `fade-hide` sends a group to rest while a condition set to hide holds, whatever else shows it.
- `fade-late-frame` picks up a frame that only exists later, such as a damage meter window.
- `fade-engine` is the timing underneath: fade in, fade out, linger, easing curves, no jump when
  the direction flips.
- `fade-look` is how it looks on the real interface. In game only.

## How to get to it (user POV)

- Type `/wane`, tick a group in the list on the left, and close the window.
- Then play: move the mouse over the frames, take a target, enter combat, lose health.

## Driving it with verify.sh

Preconditions:

- The baseline in the [README](./README.md).

- **Run.** `.claude/skills/verify/verify.sh offline`. `core_test` and `smoke_test` print `checks passed`.
- **Rest and hover.** `tests/smoke_test.lua` checks: `the bars fade out once their group is on, not snap`,
  `and move together`, `the bars rest hidden`, `hovering one bar shows the whole group`,
  `and they hide again after the mouse leaves`, `a bar that is not on screen cannot be hovered`,
  `a child frame can be a hover area`, `the meter's own frame is not its hover area`.
- **Combat and target.** Checks: `combat shows the bars`, `they linger after combat`, `then hide`,
  `a target shows the player frame`, `and leaves the bars alone`, `losing the target hides it`,
  `a condition's alpha caps how far its group shows`.
- **Health and mana.** Checks: `missing health shows the player frame at once`,
  `softened, it fades out over the last of the health`,
  `a softened group follows the bar every frame, not only on its events`, `full health hides it`,
  `missing mana shows it too`, `but not for a class without mana`.
- **Polled and hide.** One check per condition, labelled `<name>: shown while it is`, for
  `mounted`, `instance`, `group`, `resting`, `casting`, `dead`, `pet`, `modifier` and
  `[group:raid]`; then `a battleground is not a dungeon or raid` and
  `but not while a hide condition holds`.
- **Late frames.** Checks: `a frame made after login is picked up`,
  `a hover area made after login still counts`.
- **Engine.** `tests/core_test.lua` checks such as `halfway through the fade in`,
  `no jump when the direction flips`, `the fade out starts when the linger ends`,
  `outCubic is ahead of linear at the midpoint`, `a hide condition wins`.
- **Proof.** The `offline` output with `exit 0`, and the labels that cover the change.

## Gotchas

- Health and mana are secret values in the test as in the real client: arithmetic or ordering on
  one fails the smoke test. The handling in `Secret.lua` still runs against a stand-in for the
  client's curves and status bar; report `fade-health-mana` as proven against that stand-in only.
- A test frame is a table with `SetAlpha`, `IsVisible` and `IsMouseOver`. Anything else the addon
  starts calling on a faded frame needs adding to `fakeFrame` in the smoke test first.
- `MultiBar7` is left out of the fake client on purpose, to prove a missing frame is not an error.
- The custom-condition test knows one conditional, `[group:raid]`; the client's own parser decides
  the rest in the game.
- The smoke test is one long sequence. A new check goes where the state it needs already holds,
  and must leave the state as it found it.
