# Fitting the bead viewer

The human follows the effort in its viewer, so give the viewer a layout that shows the tree well, and keep it fitting as the tree changes. The effort's steward does this, and so does a seat that is still mustering an effort it will steward. **Once the human moves or resizes it, the layout is theirs for the rest of the effort,** under every later steward and in every later viewer, even where they change it while the effort is still being mustered. `viewer_rearranged` in the top bead's metadata records that.

## Open it

Read the record before you open a viewer:

```bash
bd show <top-bead> --json | jq -r '.[0].metadata.viewer_rearranged // "no"'
```

**Where it prints `yes`, open the viewer with no layout, and never lay it out:**

```bash
berth open --as tender --cwd "$PWD" --label "<effort>" -- bdi <project>:<top-bead>
```

Otherwise choose a layout, and ask for it as you open the viewer:

```bash
berth open --as tender --beside|--below --share <percent> --cwd "$PWD" --label "<effort>" -- bdi <project>:<top-bead>
```

`<project>` is the one whose tracker holds the top bead, by the name bdi knows it. That need not be the project of your own directory, and bdi refuses a bare id from another project's tracker.

Where a viewer with that label already lies in your line of work, from the muster or an earlier steward, `berth` hands it to you as it lies. If bdi is no longer running in it, `berth` starts it again there. A viewer opened while no window shows the yard may get no layout either, and the window then gives it half your room when it opens. `berth` says so each time, and *Refit it* below comes back to the layout.

**Where `berth open` fails, you have no working viewer.** It fails when bdi stops just after it starts, and says what bdi printed. Put right what that names, and run the command once more with the same label. If that fails too, stop trying. Close the viewer it names, and raise it with the human, with what bdi printed: in your berth while they are talking to you there, and otherwise as an action, as `human-actions.md` beside this file says. Go on with the effort meanwhile.

### Where it shows no tree

`berth open` does not notice a viewer that stays up and shows no tree. Read the whole of such a viewer with `berth read <viewer>`. While it says it is still reading the tracker, wait, for a minute at most. Otherwise put right what it names, close it as *Before you close it* says, and open it once more. If the new one shows no tree either, stop trying. Close it, raise it with the human as above, and go on with the effort.

## Choose a layout

`--beside` gives the viewer your berth's full height and a share of its width. `--below` gives it the full width and a share of the height. Weigh these:

- **The room.** Before the viewer opens, `berth size` gives what the two of you will share. Afterwards, add your berth's size to the viewer's. It prints `unknown` while no window shows the yard. Then go by the tree, and by any size you read earlier.
- **The tree.** A deep tree or long titles need width, because each level indents a row further. A tree of many beads needs height: the viewer draws a row for each open bead, and about ten more around the tree. Height beyond that stays blank, so in a tall window a tree of a few beads belongs below you, with a share that just holds its rows. The viewer folds most closed beads away, so count the open ones:

  ```bash
  bdi --json --all <project>:<top-bead> | jq -c --arg id <top-bead> '
    .trees[] | select(any(.nodes[]; .id == $id))
    | [.nodes[] | select(.status != "closed")] | unique_by(.id)
    | {open_beads: length, levels: (map(.depth) | max), longest_title: (map(.title | length) | max)}'
  ```
- **The beads still to come.** While an effort is being mustered, its tree starts as one bead. Choose a layout for the tree you expect once the work is filed.
- **Your own berth.** The human reads and answers you there, so leave it the room to show a question whole.

## Refit it

**The plugin checks the viewer each time you end a turn, and wakes you when it no longer suits the effort.** It says nothing while the viewer reads well, or while no window shows the yard. It also records the human's change on the top bead, and says nothing from then on. So you never check the layout yourself, but **refit it as soon as you are told**, because nobody else will. A viewer that lies where you didn't put it is not proof that the human moved it, because a window can place one too. Only `berth rearranged` tells.

Read what the viewer shows with `berth read <viewer>`, and its room with `berth size <viewer>`. A viewer in a tab nobody has on show may still be drawn at an older size. So judge how much of its room the tree's rows and titles will fill, not how the screen looks. **Leave a layout that reads well.** A long title that loses its end still reads well, and room that beads you have yet to file will fill is not blank. Change the layout only where titles are cut so short that beads can't be told apart, where open beads don't fit, or where most of the viewer is blank and another layout would leave less of it so:

```bash
berth layout <viewer> --beside|--below --share <percent>
```

Then read both again. Where `berth` could not apply the layout, such as while a pane is zoomed, try again when you next act, because you are told only once until the tree or the size changes.

## Before you close it

Closing the viewer, or your berth with it, loses what `berth` knew of the human's change. So record the change first:

```bash
if [ "$(berth rearranged <viewer>)" = yes ]; then
  bd update <top-bead> --set-metadata viewer_rearranged=yes
fi
```

Closing your berth then closes the viewer. Where your berth stays open, close the viewer with `berth close <viewer>`.
