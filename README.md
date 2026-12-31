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

## Release

After CurseForge approves the project:

1. Create a CurseForge API token and save it as the repository secret `CF_API_KEY` (`Settings` → `Secrets and variables` → `Actions`).
2. Push an annotated `v*` tag that matches the new `CHANGELOG.md` entry, or open **Actions** → **release** → **Run workflow** and enter an existing tag.

The packager builds the zip from that tag, uploads it to CurseForge project `1921741`, and creates a GitHub release for the same tag. Later tags read the project id from `Wane.toc`. The workflow also passes `-p 1921741` so a tag whose TOC predates that field still uploads.

To package a tag and create only the GitHub release, run the workflow with **skip_curseforge** checked. That path passes `-L` to the packager, which skips the CurseForge upload.

`v1.0.0` was tagged on `main` before this workflow and the TOC project id landed, so that existing tag will not start a release on its own. Leave the tag where it is. `v1.0.0` is already on CurseForge. To add its GitHub release, run the workflow with tag `v1.0.0` and **skip_curseforge** checked. That run packages the tagged commit: the zip version is `v1.0.0`, and the files are the ones from that tag. Later tags include the metadata now on `main`.

## Development

One command checks everything that can be checked outside the game, and CI runs the same one. It needs `lua5.1` and `luajit`:

```sh
.claude/skills/verify/verify.sh offline
```

## License

[MIT](LICENSE). The libraries under `Libs/` keep their own licenses.
