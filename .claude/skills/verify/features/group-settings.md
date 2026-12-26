# Group settings

The `Fade` tab of the settings window sets how the selected group fades: whether it is switched
on, how visible it is at rest, how long it takes to fade in and out and on what curve, and which
conditions show or hide it, each with its own alpha and linger time. Every change previews the
group for about a second, and all of it is remembered.

## Sub-features

- `settings-tick` switches one group on or off; switching off shows its frames at once.
- `settings-values` stores a group's resting alpha, fade times and curves, and each condition's
  enabled, alpha, linger, hide and soften, over the group's defaults.
- `settings-custom` adds and removes a macro conditional such as `[group:raid]`, refusing text
  that is not in brackets.
- `settings-preview` shows the group on demand and after each committed change.
- `settings-reset` puts one group back to its defaults, keeping its tick.
- `settings-window` is the window itself: its controls, labels, sliders, tabs, moving and
  resizing. In game only.

## How to get to it (user POV)

- Type `/wane`, or left-click the minimap button.
- Choose a group name on the left, then the `Fade` tab.

## Driving it with verify.sh

Preconditions:

- The baseline in the [README](./README.md).

- **Run.** `.claude/skills/verify/verify.sh offline`. `core_test` and `smoke_test` print `checks passed`.
- **Tick.** `tests/smoke_test.lua` checks: `switching a group off shows its frames at once`,
  `and leaves them alone`, `while the other groups carry on`, `switched back on, it fades out again`.
  `tests/core_test.lua`: `a group is active unless it says otherwise`,
  `a starter group can begin switched off`.
- **Values.** `tests/core_test.lua` checks: `a saved value wins over the default`,
  `and over the group's own value`, `a listed condition can be turned off`,
  `an unlisted one can be turned on`, `a saved zero counts`, `group value stored`,
  `condition value stored`. `tests/smoke_test.lua`:
  `a condition turned off no longer shows the group`.
- **Custom.** `tests/core_test.lua` checks: `brackets mark a custom condition`,
  `it has to be in brackets`, `with nothing after them`, `custom ones come last, in order`,
  `a custom condition can be removed`.
- **Preview.** `tests/smoke_test.lua` checks: `a preview shows the group`, `then lets it go`,
  `a committed change previews at the group's new peak`.
- **Reset.** `tests/smoke_test.lua` checks:
  `resetting a group brings its defaults back, mid-combat included`, `and forgets what was saved`,
  `except that the group is switched on`. `tests/core_test.lua`: `settings forgotten`,
  `still switched on`.
- **Window opens.** `tests/smoke_test.lua` calls `SlashCmdList.WANE("")` twice, which builds,
  opens and closes the window. It passes if no Lua error is raised; there is no label.
- **Proof.** The `offline` output with `exit 0`, and the labels that cover the change.

## Gotchas

- The window is built from frames that accept any call and return more of the same. A misspelled
  method, a wrong anchor or a control that never shows passes the test. Report window changes as
  proven to run without error only.
- The tests change settings through `ns.Store`, `ns.Commit` and `ns.Reset`, the functions the
  window's controls call. No test moves a slider or ticks a box.
- Fake frames return 100 for `Get*Width`, `Get*Height`, `GetVerticalScroll` and `GetValue`. Window
  code that does arithmetic on any other getter needs it added to `anything()` in the smoke test.
- Only changed values are saved; a default is absent from the settings. `verify.sh state` shows
  what a real saved group looks like.
