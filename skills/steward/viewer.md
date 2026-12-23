# Fitting the bead viewer

The human follows the effort in its viewer, so give the viewer a layout that shows the tree well, and keep it fitting as the tree changes. **Once the human moves or resizes it, the layout is theirs for the rest of the effort,** under every later steward and in every later viewer. `viewer_rearranged` in the top bead's metadata records that.

## Open it

Read the record before you open a viewer:

```bash
bd show <top-bead> --json | jq -r '.[0].metadata.viewer_rearranged // "no"'
```

**Where it prints `yes`, open the viewer with no layout, and never lay it out:**

```bash
berth open --as tender --cwd "$PWD" --label "<effort>" -- bdi <top-bead>
```

Otherwise choose a layout, and ask for it as you open the viewer:

```bash
berth open --as tender --beside|--below --share <percent> --cwd "$PWD" --label "<effort>" -- bdi <top-bead>
```

Where an earlier steward left a viewer with that label in your line of work, `berth` hands it to you as it lies. A viewer opened while no window shows the yard gets no layout either. `berth` says so each time, and the check in `waking.md` comes back to the layout.

## Choose a layout

`--beside` gives the viewer your berth's full height and a share of its width. `--below` gives it the full width and a share of the height. Weigh these:

- **The room.** Before the viewer opens, `berth size` gives what the two of you will share. Afterwards, add your berth's size to the viewer's. It prints `unknown` while nobody is shown your berth. Then go by the tree, and by any size you read earlier.
- **The tree.** A deep tree or long titles need width, because each level indents a row further. A tree of many beads needs height. The viewer folds most closed beads away, so count the open ones:

  ```bash
  bdi --json --all <project>:<top-bead> | jq -c --arg id <top-bead> '
    .trees[] | select(any(.nodes[]; .id == $id))
    | [.nodes[] | select(.status != "closed")] | unique_by(.id)
    | {open_beads: length, levels: (map(.depth) | max), longest_title: (map(.title | length) | max)}'
  ```
- **Your own berth.** The human reads and answers you there, so leave it the room to show a question whole.

## Refit it

Read what the viewer shows with `berth read <viewer>`. **Leave a layout that reads well.** A long title that loses its end still reads well. Change the layout only where titles are cut so short that beads can't be told apart, or where much of the viewer is blank while your own berth is cramped:

```bash
berth layout <viewer> --beside|--below --share <percent>
```

Then read the viewer again. Where `berth` could not apply the layout, such as while a pane is zoomed, leave it until your next wake.
