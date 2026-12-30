---
name: verify
description: Verify the Wane World of Warcraft addon (fades action bars, unit frames and other interface frames in and out on the _forever_ client). Use after any change to Wane's Lua or .toc. Automated - runs the tests against a fake client and checks that the real game will load this checkout. The routine run asks the user for nothing; behavior that only shows in the game is reported as not verified, with a one-off in-game check offered only when a change really needs one.
---

# Verify Wane

Wane runs inside the WoW `_forever_` client, which an agent cannot drive. Verification is therefore
what can be automated: the whole addon loaded against a fake client and walked through login,
hover, combat, targets, settings and group edits, plus a check that the real game will load this
checkout. Everything else is reported as not verified, and that is acceptable.

Two rules:

- The routine run has no manual steps. The user does not want in-game steps, screenshots or a
  `/reload` asked of them as a regular part of verifying. Say what was not verified and stop there.
  A one-off in-game check is fine when a change really needs it; see the section below.
- Never send keys or clicks to the game window (`wtype`, `ydotool`, `hyprctl dispatch` and the
  like). It is the user's live account, and automated input breaks the game's terms of use.

All commands run from the addon root (`Wane/`). The helper is `.claude/skills/verify/verify.sh`.

## Launch

There is nothing to start and nothing to tear down:

```
.claude/skills/verify/verify.sh offline
```

It syntax-checks every file in `Wane.toc` with `luajit` and runs every `tests/*_test.lua` with
`lua5.1`, the Lua version the game runs. Ready, and passed, means one `checks passed` line per
test file and `exit 0`. A test file stops at its first failed check and prints the check's label
with what it wanted and got.

It then checks the release: the files the packager would zip are exactly the `.toc`, the files it
loads and `SHIP_EXTRA` in `verify.sh`, and a change to any of them since the last `v*` tag comes
with a new top entry in `CHANGELOG.md`. CI runs the same command (`.github/workflows/verify.yml`).

Do not launch, close or restart the game. It loads this checkout through a symlink in its
`Interface/AddOns` folder, so the user's next `/reload` runs whatever is on disk: a syntax error
here breaks their session. Run `offline` before leaving an edit in place.

## Doctor

```
.claude/skills/verify/verify.sh doctor
```

Read-only. It answers whether the game will load this checkout as it stands: the game's `Wane`
folder points here, every file in `Wane.toc` exists, any `.lua` file the `.toc` leaves out (the
game would never load it), the `.toc` Interface number against the installed client, whether the
game is running, and when the settings file was last written. Run it after adding, renaming or
removing a file, and whenever a result looks wrong.

## Drive

1. Run `offline`. Stop on a failure and fix it.
2. Run `doctor`. A `FAIL` line is a real defect in the checkout or the install.
3. Open the feature file in [features/](features/README.md) for what changed. It names the test
   file and the check labels that prove each sub-feature, and what no test reaches.
4. If the change is not reached by a check, add one to the test file the feature names, see it
   fail without the change where that is practical, and run `offline` again.
5. Report: which checks cover the change, and which sub-features stay unverified in the game.

The tests drive the addon the way the game does, not through internals where a user path exists:
`tests/smoke_test.lua` loads every file in `.toc` order, fires the game's events
(`PLAYER_LOGIN`, `PLAYER_REGEN_DISABLED`, `PLAYER_TARGET_CHANGED`, `UNIT_HEALTH`), advances the
clock through the addon's own `OnUpdate`, calls `SlashCmdList.WANE("off")` and the minimap
launcher's `OnClick`, and reads the alpha the addon set on each fake frame. The other test files
cover one module each: `core_test.lua` the fade engine and settings, `groups_test.lua` group
editing, `frames_test.lua` the frame picker's path finding, `range_test.lua` the range logic.

To see what the game last saved, read-only:

```
.claude/skills/verify/verify.sh state
```

It prints `WaneDB` from the game's settings file as sorted `path = value` lines: `enabled`,
`groups.<name>.active`, `groups.<name>.conditions.<condition>.<key>`, `defs[<name>].frames.<n>`,
`range.<key>`, `minimap.hide`. Use it to see the shape of real saved data when writing a test or a
migration, such as groups saved by an older version. It shows the last `/reload` or logout, not
the present, and it is not a proof of anything done in this session.

## One-off in-game check

Not part of the routine run. Offer one only when a change cannot be judged without the real
client, such as a first use of a game API the fake client stubs, or a change whose whole point is
how something looks. Ask once, say what the check is and how long it takes, and wait for a yes.
Never repeat it on later runs, and never add it to a feature file as a standing step.

What is known to work on this client:

- The game writes its settings only on `/reload` or logout. `verify.sh state` then shows them; note
  the `written` time before and after, since an unchanged time means no reload happened.
- The save before the last one is kept as `Wane.lua.bak` beside the settings file.
- `/run Screenshot()` writes `WoWScrnShot_<MMDDYY>_<HHMMSS>.jpg` to the game's `Screenshots`
  folder, which the Read tool can open. Chat text fades within seconds, so a chat line is in the
  picture only if the screenshot is taken at once.
- Copy any screenshot used as evidence into `.verify/`; never write under the game's folders.

## Evidence

Every helper run keeps its full output in `.verify/<date>-<time>-<command>-<pid>.txt` and prints
the path. A proof is the `offline` output with `exit 0`, the `doctor` output with `exit 0`, and
the names of the checks that cover the change.

Proof standards:

- A passing suite proves the change only if a check reaches it. Name the check, or add one.
- The fake client accepts any call on the settings window, the picker and the range panel, so
  those are proven to build and open without a Lua error, not to look or lay out right.
- The fake client supplies health and mana as secret values that raise an error on arithmetic,
  ordering and joining to text. It cannot catch one tested for truth or compared with `==`
  against a plain value, and frames never answer with secrets there, so those uses are not proven.
- Never write "works in game". Write what the checks proved and list the rest as not verified in
  the game.

## Cleanup

The helper starts no processes and writes only under `.verify/`, which git ignores. Keep that
folder; it is the evidence. Never write under the game's folders.

## Helpers

- `verify.sh offline | doctor | state`, executable. Run with no argument for the list.
- It needs `lua5.1` and `luajit` for `offline`, and `lua` (5.4 or later) to read the settings file.
- `WANE_GAME_DIR` overrides the game folder (default is the Battle.net `_forever_` install under
  `~/Games/battlenet`). `WANE_ACCOUNT_DIR` overrides the account folder, which is otherwise the
  single one under `WTF/Account`.

## Limits

- Nothing here observes the real client. How a fade looks, where the window's controls sit, the
  picker's outline and the range dot's color on screen are never verified.
- A game API the addon calls that the fake client stubs can differ in the real client. A new API
  call is proven only as far as its stub is faithful; say so when adding one.
