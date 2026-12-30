# Editing groups

The `Frames` tab of the settings window decides what a group is made of. The player can make a new
group, rename it, add frames by pointing at them or by typing their name, remove frames, delete the
group, and bring back the starter groups. A frame belongs to one group at a time.

## Sub-features

- `edit-new` makes a group, with a number added to a taken name; the starter set is copied on the
  first edit, not changed.
- `edit-rename` renames in place and moves the group's settings; an empty or taken name is refused
  with the reason.
- `edit-add` adds a frame by name, trimmed; a frame another group holds is refused, naming the group.
- `edit-stand-in` adds the experience and reputation bars as their shared parent when either
  container is chosen, and repairs groups saved before that rule.
- `edit-remove` takes a frame out, and it is shown again at once.
- `edit-delete` deletes a group with its settings; its frames are shown again.
- `edit-restore` brings back the starter groups, all switched off.
- `edit-pick-path` turns the frame under the mouse into a name that can be saved, and steps
  outward to the frames around it.
- `edit-pick-overlay` is the picker on screen: the outline, the banner, scroll and click. In game only.

## How to get to it (user POV)

- Type `/wane`, or left-click the minimap button.
- Press `+ New group`, or choose a group on the left and then the `Frames` tab.

## Driving it with verify.sh

Preconditions:

- The baseline in the [README](./README.md).

- **Run.** `.claude/skills/verify/verify.sh offline`. `groups_test`, `frames_test` and
  `smoke_test` print `checks passed`.
- **New and rename.** `tests/groups_test.lua` checks: `the new group comes last`,
  `the starter set is not changed`, `a name can only be used once`, `and says why`,
  `a group needs a name`, `a taken name gets a number`, `renamed`, `its settings moved`,
  `not onto a name in use`.
- **Add and remove.** Checks: `the path is trimmed`, `a frame belongs to one group`,
  `and says which`, `a frame needs a name`, `an added frame is a hover area too`,
  `removed from the frames`, `and from the hover areas`.
- **Stand-ins.** Checks: `the stand-in is what gets added`, `and the caller is told`,
  `the frames it stands in for cannot go to another group`, `takes its hover areas with it`,
  `the stand-in replaces the frame, once`, `a second pass changes nothing`.
- **Delete and restore.** Checks: `deleted`, `with its settings`,
  `deleting a name that is not there deletes nothing`, `back to the starter set`.
- **On the running addon.** `tests/smoke_test.lua` checks: `a new group hides its frame`,
  `and shows it on its conditions`, `editing one group does not disturb the others`,
  `a renamed group carries on where it was`, `a frame taken out of its group is shown again`,
  `a name that is not a frame does not stop the fading`, `as are the frames of a deleted group`,
  `restoring the defaults brings the starter groups back, switched off`.
- **Picker paths.** `tests/frames_test.lua` checks: `a global frame is its name`,
  `a keyed child hangs off its parent, by the first key in order`,
  `a nameless frame its parent has no key for cannot be found again`,
  `steps that cannot be saved are skipped`, `of two the same size, the outer one`.
- **Picker opens.** `tests/smoke_test.lua` calls `ns.PickFrame`, which builds the overlay. It
  passes if no Lua error is raised; there is no label.
- **Proof.** The `offline` output with `exit 0`, and the labels that cover the change.

## Gotchas

- The picker finds the frame under the mouse by asking every frame in the client. The smoke test's
  `EnumerateFrames` returns nothing, so the scan never sees a frame there. Its logic is proven in
  `frames_test.lua` on hand-built frames only.
- The first edit copies all the starter groups into the saved settings. A test of a `Config.lua`
  change needs a database with no `defs`, and a migration test needs one with them;
  `verify.sh state` shows real saved `defs` to model it on.
- Typing a frame that does not exist is accepted, because the frame may be made later.
  A name that matches something other than a frame is accepted too, and shown as `not found yet`.
- The delete and restore popups are plain tables in the test. Their `OnAccept` functions are not
  called by any check; the functions they call are.
