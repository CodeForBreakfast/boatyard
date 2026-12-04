# How each repo takes delivery

Some repos take a commit on the default branch. Others take a pull request. That changes **when a bead is done**, so settle it **once per repo**, from the repo, and never from a bead. A repo's rules change without anyone editing a bead.

**A repo that names a delivery formula carries its mode in the formula.** A repo's `CLAUDE.md`, or the `CLAUDE.local.md` beside it, may name a beads formula on a line that starts `Delivery formula`. The worker pours that formula for its bead, makes its bead depend on the poured molecule's step labelled `outcome`, and follows the steps. Each step's title states an outcome, and its description says how the work lands and who acts, including whose the merge is and who takes it when that actor cannot, which is the formula's fallback. So for such a repo you read neither its prose nor GitHub, and you act on the molecule as *A bead delivered by a formula* says. No merge default in this file applies to it.

**A repo that names no formula** is read from the project's own statement first. A repo's `CLAUDE.md`, or the `CLAUDE.local.md` beside it, may say how work lands there. That statement decides the mode, and no probe overrules it, because a private repo on a free plan can hold no branch protection at all, so a project that delivers by policy looks direct to every probe. Only where no project file says anything, probe GitHub for the mode as `delivery-probe.md` in this skill's base directory says.

**Without a formula, a merge is your act or the human's, never a worker's.** By default a worker stops at the merge button, you watch the pull request, and the human merges. Only where the repo's declared policy says its agents merge on green do you merge, and then you do it yourself. The worker reads the rest from the repo: whether a pull request opens as a draft, and what its title must look like.

## A bead closes on merge, never when its pull request opens

The worker opens the pull request and blocks its bead on it with a `gh:pr` gate that names the repo. The gate holds the bead in delivery, and the worker waits there for your word. **You close that bead, or its seat does on your `brief complete`, and only once the pull request merges.** The merge closes the gate, and bdi then lists the bead as `delivered` rather than `ready`, so close it rather than start a worker on it.

**The human's review or merge of a pull request is not an action.** The gate that holds the bead records it, together with any approval gate a round of review has added, as `new-work.md` says. The mark on each gate is how the human finds it while its move is theirs. File nothing else for it and post nothing about it.

A bead closed while its pull request is open lets its dependents start against unmerged work, and the effort becomes a stack of pull requests that can only be reviewed bottom up.

A bead that needs another bead's unlanded code gets a `bd dep add`, never a branch based on the other's pull request. A bead that needs a pull request from outside the effort, such as another person's, waits behind a `gh:pr` gate that names the repo, with the bead left `open`. Mark the gate `outside_effort`, so that nothing reads the bead as in delivery of its own pull request:

```bash
g=$(bd gate create --type=gh:pr --blocks <bead> --await-id=<n> --json | jq -r .id)
bd update "$g" --set-metadata repo=<owner>/<repo> --set-metadata outside_effort=true
```

A bead that merely has to land later, or would edit the same file, gets no edge. Where the cap holds back more than one ready bead, choose which goes next at each wake rather than wiring the choice into the graph, because the graph cannot tell a real dependency from a preference.

## A bead delivered by a formula

The work bead depends on its molecule's outcome step, the one step labelled `outcome`, and stays `open` behind it. The worker pours the molecule when it claims, before it writes any code, so the bead waits there for the whole of its work. The outcome step closes once the work has landed, and only then does bdi list the bead as `delivered`. Close it at that point, rather than start a worker on it. Where its seat is still up, post it `brief complete` instead, and it closes the bead as it finishes. The worker's note on the bead names the molecule and its outcome step.

At each wake, read each open molecule's steps through `bdi`, in your project or another. A step's title states the outcome it reaches, and only its description says who acts, so read the descriptions too:

```bash
bdi --beads --parent <project>:<molecule> \
  | jq -r '.beads[] | "\(.id) \(.status) ready=\(.ready) seat=\(.metadata.agent_pane // "none") blocked_by=\(.blocked_by | join(",")) \(.title)\n  \(.description)"'
```

bdi reads only your own project unless told otherwise, so for a molecule in another project add `--all-projects`.

Act on each open step that is ready by the actor its title and description name. A gate is a step like any other, and it is ready once nothing before it is open:

- **A step that names you is yours.** Do it, such as merging a pull request whose checks are green, and close it when it is done.
- **A step that names the seat or the delivering seat belongs to the worker while its seat is up.** The seat sits on the step it is working, which shows `in_progress` with its berth. It merges, settles the gate and closes the outcome step itself, so leave those steps alone. If that seat has signed off or died with such a step still open, start a seat on the work bead to finish it, even where only the merge is left.
- **A step that names the human is theirs.** Where the step is a gate, the gate is the one record of it, so file nothing and post nothing. Make sure it carries `human-move`, and add the label with `bd update <gate> --add-label human-move` where it is missing. Where that gate is in another project's tracker, ask in that project's channel for the label. A step that is not a gate is an action of theirs, so file it as `human-actions.md` says.
- **A step that names the worker needs a seat**, such as a rework after review. Start a rework seat on the work bead as `starting-a-worker.md` says.

**Where the formula gives the merge to a seat, the human merges only where the formula's fallback hands it to them.** The merge step's description gives that fallback, such as a refusal the seat cannot clear. The seat that meets it hands the merge over as the step says, and the step then names the human. Until then, never label that gate `human-move` and never ask the human to merge.

A `gh:pr` gate carries its pull request. Watch that pull request as `pull-requests.md` says. `bd gate check` closes the gate once the pull request merges.

## The cap: two unmerged pull requests per repo

Count **the pull requests still `OPEN` behind this effort's beads in delivery**, grouped by the repo on each gate. Count each pull request once, however many beads wait on it. Count from your own beads, as the `delivery` lines of step 4 of `waking.md` give them, never from a repo-wide listing, which would include the human's own pull requests and other efforts'. Drop beads outside this effort, and drop any whose pull request has closed or merged.

**At two, don't start a new bead's first pull request in that repo.** Note the cap on the top bead, restate your index line as `boatyard-index.md` says, **skip that strand, and carry on down the push gate.** Other repos and other strands may still be able to start. Once a merge brings the count below two, restate the line again.

**The cap governs new work, not rework.** A worker started on a bead that already has a pull request, for a rebase or a round of review comments, opens no new pull request and is always allowed. Without that exception, two pull requests that both need changes deadlock.

The cap exists because review is one human's serial attention.

## A pull request in another project

The foreign-born worker gates its home bead on the pull request in the same way, in its home tracker, and reports the pull request into your working topic. Your `bd` cannot see that gate, so count the pull request against that repo's cap from the report. When it merges, post to the foreign project's channel so whoever answers there closes the bead, and strike your pointer line in that project's index as `boatyard-index.md` says. Never reach into another project's tracker to do it yourself.
