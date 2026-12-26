# Switching on and off

The player can switch the whole addon off, which shows every frame it had hidden at once, and on
again, after which the groups fade back to rest. The choice is remembered across sessions. A new
install hides nothing and prints one chat line saying how to begin.

## Sub-features

- `onoff-slash` switches with `/wane on` and `/wane off`.
- `onoff-window` switches with the `Enabled` tick in the settings window. In game only.
- `onoff-minimap` switches with a right-click on the minimap button; its tooltip names the addon.
- `onoff-minimap-button` hides and shows the minimap button, and remembers it.
- `onoff-help` answers any other word after `/wane` with a line naming the commands.
- `onoff-first-run` prints one line on a new install and hides nothing.

## How to get to it (user POV)

- Type `/wane off` or `/wane on` in chat.
- Type `/wane` or left-click the minimap button, then use the `Enabled` tick at the bottom left.
- Right-click the minimap button.

## Driving it with verify.sh

Preconditions:

- The baseline in the [README](./README.md).

- **Run.** `.claude/skills/verify/verify.sh offline`. `smoke_test` prints `checks passed`.
- **Slash.** `tests/smoke_test.lua` calls `SlashCmdList.WANE("off")` and `("ON")`. Checks:
  `turning the addon off shows everything at once`, `and is remembered`, `and leaves it alone`,
  `turned on during combat, the bars stay up`, `and hide once it ends`.
- **Minimap.** It calls the launcher's `OnClick` with `RightButton`. Checks:
  `right-clicking the minimap button switches the addon off`, `which shows everything`,
  `and on again`, `the tooltip names the addon`.
- **Minimap button.** Checks: `the minimap button keeps its place in the saved settings`,
  `the button can be hidden`, `which is remembered`, `and brought back`.
- **Help and first run.** Checks: `an unknown command explains itself`,
  `a new install says how to begin, and a frame this client lacks is not an error`,
  `and hides nothing until a group is switched on`.
- **Proof.** The `offline` output with `exit 0`, and the labels above.

## Gotchas

- The `Enabled` tick calls the same function as the slash command, but the tick itself is never
  clicked by a test. Report `onoff-window` as not verified.
- The minimap libraries are stubbed in the smoke test. That the real button appears on the minimap
  is not verified.
- `enabled` is absent from the saved settings until the addon has been switched once. Absent means on.
- The test replaces `print`, so the wording of the `Wane: on` and `Wane: off` lines is checked only
  for the first-run and unknown-command lines.
