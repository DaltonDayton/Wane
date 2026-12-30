# Wane

A World of Warcraft addon for the `_forever_` client. Run the `verify` skill after any change to
the Lua or the `.toc`.

The tests run before every commit through `.githooks/pre-commit`. A new clone switches that on
with `git config core.hooksPath .githooks`.

## Rules and what enforces them

Add a row when the operator corrects a mistake. Prefer a row whose enforcer fails on its own; drop
a row once its mistake cannot happen.

| Rule | Enforced by |
| --- | --- |
| A built-in condition is named once, in `CONDITIONS` in `Core.lua`, and reported from exactly one of `ns.Announced`, `ns.Lifts`, `ns.Checks`. | `tests/smoke_test.lua`: "is reported from exactly one place", "is in the list of conditions in Core.lua" |
| Never do arithmetic on, order or concatenate a value the client keeps secret (health, mana, a lifted alpha). Hand it to the client: `ns.Max`, `SetAlpha`, a curve. | `tests/smoke_test.lua`: its fake health and mana raise "the addon used a secret value" |
| Never test a possibly secret value for truth or with `==` before `issecretvalue` says it is plain. | Nothing: Lua cannot trap either. Judgment. |
| Every file in `Wane.toc` loads without error against the fake client. | `tests/smoke_test.lua` reads its file list from `Wane.toc` |
| The addon version is the release tag, never typed in. | `@project-version@` in `Wane.toc`; the packager fills it in. |
| Only the files players need go in the release zip. | `verify.sh offline` fails on any other file and names `.pkgmeta` `ignore:` or `SHIP_EXTRA` as the fix. |
| Every file the `.toc` loads is in the release zip. | `verify.sh offline`. |
| A change to a file players get comes with a new top entry in `CHANGELOG.md`. | `verify.sh offline` compares against the last `v*` tag. |
| Checks run one way: `.claude/skills/verify/verify.sh offline`. | `.github/workflows/verify.yml` runs that command on every push and pull request. |
| Routine verification has no steps for the user in the game. A one-off check is asked for once, when a change needs it. | Nothing: judgment. Stated in `.claude/skills/verify/SKILL.md` |
| Never send keys or clicks to the game window. | Nothing. Stated in `.claude/skills/verify/SKILL.md` |
