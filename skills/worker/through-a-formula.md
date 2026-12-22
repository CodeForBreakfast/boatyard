# Delivering through a formula

A repo names a beads formula for its delivery on a line of one of these shapes:

```
Delivery formula: `<formula>`
Delivery formula for <kind of work>: `<formula>`
```

The first line names the default. A line with `for` names the formula for one kind of work. Use the formula for your bead's kind of work where a line names one, and the default otherwise. The formula's steps say how the work lands and who acts at each step, so they replace the rest of the skill's *Deliver*, except that any branch you push is still based on the default branch.

1. **Pour the formula, rewire its merge gate, and make your bead wait on its outcome step.** You do this at claim, before you write any code. Each formula labels one step `outcome`, the step that closes once the work has landed:

   ```bash
   j=$(bd mol pour <formula> --var bead=<id> --var repo=<owner>/<repo> --json)
   # rewire the gate here, as the formula's description says
   bd list --parent <molecule> --label outcome --include-gates --json
   bd dep add <id> <outcome-step>
   bd note <id> "Delivering through <formula>, molecule <molecule>, outcome step <outcome-step>."
   ```

   The molecule's id is `new_epic_id` in the output. `id_mapping` gives each step's id under `<formula>.<step>`, and a gated step's gate under `<formula>.gate-<step>`. One pour delivers one pull request. Where your bead depends on small beads that you work together, the pour names it, and each small bead the pull request delivers waits on the outcome step too. Where your brief names several beads, the pour names the first, and each of the others waits on the outcome step too.

   **A formula's `gh:pr` gate is its merge step, so rewire it straight after the pour.** bd pours the gate in front of the step that declares it. Turn that edge round so the gate waits on the steps before it, make every following step wait on the gate, and give the gate its title. Where the merge is the outcome, the gate takes the `outcome` label, which is why the lookup above includes gates. `bd formula show <formula>` prints the formula's description, which gives the commands. Rewire before you look up the outcome step, or you will find none.

   **If your bead already depends on an outcome step, a seat before you poured its molecule.** Carry on with that molecule rather than pour a second. A rework seat finds the step its coding belongs to closed, so it runs `bd reopen <step>` and sits on that step.

   Then the bead you sit on is the formula's first open step whose description names the seat, the one your coding, pull request and CI belong to.
2. **Work the steps in order, and sit on each one that is yours while you work it.** `bd mol current <molecule>` shows which steps are done and which are ready. A step's title states the outcome it reaches, and its description says who acts. Read the description with `bd show <step>`. A step whose description names the seat or the delivering seat is yours, merges included. Claim each as the skill's *Claim* says before you start it. When it is done, let it go and close it:

   ```bash
   bd update <step> --unset-metadata agent_pane --unset-metadata agent_session \
                    --unset-metadata working_topic
   bd unclaim <step>
   bd close <step>
   ```

   A `gh:pr` gate is poured without its pull request. Once you open the pull request, give the gate its number with `bd update <gate> --await-id <n>`.
3. **Stay up until the checks are green for the commit you pushed**, which `gh pr checks <n> --watch` waits on. A failing check is yours to fix. Where the merge gate names the delivering seat, wait until bd reads it ready, because a round of review makes it wait on the reviewer's approval too. Then sit on it, merge as it says, and clear your keys from it and release it before `bd gate check` closes it. Then do the steps after it whose descriptions name you, such as closing the molecule. A merge your permission mode refuses goes to the human as `permission.md` says.
4. **Stop at the first step whose description names someone else**, such as a review, or a merge that names the steward or the human. Don't sit on it. Where that step is a gate whose next move is the human's, make sure it carries the `human-move` label before you leave it. Post the pull request's address, or what the step waits on, to the working topic, then wait for the steward's word as the skill's *Finish* says. The steward acts on the molecule from here.

   **No step of yours holds a review's back-and-forth.** Where a review asks for changes, each change and the reviewer's next approval are new beads, which the steward files. Where a review reaches you before the steward has filed its beads, post its address to your working topic. Take each change bead as `other-beads.md` says, and leave the approval to its reviewer.

   **Leave your bead open.** The outcome step holds it, and the bead goes ready only once that step closes. `finishing.md` says when you close it.

**A rework seat under a formula** sits on the reopened step, as step 1 says, and releases and closes it again once the checks are green. Push to the pull request's existing branch, and never open a second pull request for the same bead.
