# An effort that its host holds

A host may hold an effort, so that no steward starts or restarts it yet. The hold is the metadata key `effort_hold` on the effort's top bead. **Any value means held,** and the value is the host's reason in words. Decide nothing from what it says. Removing the key releases the effort.

## Read it

**Read the hold right before each start,** even where you read it earlier, because a host can set it at any time:

```bash
bd show <top-bead> --json | jq -r '.[] | select(.id == "<top-bead>") | .metadata // {}
  | if has("effort_hold") then "held: \(.effort_hold)" else "not held" end'
```

For a top bead in another project, put `bdi read <project> show <top-bead>` in place of `bd show <top-bead> --json`.

- **`not held`** lets the start go ahead.
- **`held: <reason>`** means that no steward starts. Do as *When it is held* says.
- **Anything else, or nothing at all, means that you could not read the hold.** Never take that as no hold. Start nothing, and report what the command printed to whoever asked for the start. The start is still yours, so read the hold again once the tracker answers.

## When it is held

**Tell whoever asked for the start that the effort is held, and why.** Your host's instructions say who starts it once it is released. Tell them too, giving the top bead and the reason but no line to run. Leave the hold in place, because whoever set it removes it. A yes on the go-ahead question does not release a hold.

**A person's direct word wins over the hold.** When a person tells you to start a held effort, tell them first that it is held, and why. If they still want it started, remove the hold, then start the steward:

```bash
bd update <top-bead> --unset-metadata effort_hold
```
