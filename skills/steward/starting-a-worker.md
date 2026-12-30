# Starting a worker

A worker needs its own berth, its own commy identity and its own context, and **you start it yourself** with `sign-on`. **Start the seat with no prompt, post its brief, and only then type the seat its prompt.** The brief can then name the seat's berth, so no other reader takes it, and the brief is already there when the worker first reads its topic. A seat that finds its topic empty and waits is not reliably woken when the brief lands.

## Weigh what one brief takes

How many beads one worker takes is your staffing choice, and you make it in the brief, never by filing or merging beads. One bead per seat is not the default, and neither is bundling. Weigh each brief's beads against what a seat costs. Every seat pays the same start-up whatever its brief: it orients, reads the code it changes, pours its delivery, runs the checks, and opens a pull request that waits for review.

- **Beads go together** where they change the same files or passages, where they need the same reading, or where each is small next to a seat's start-up.
- **A bead that waits only on another bead in the brief can join it,** so one seat works the chain through the same passage in order.
- **A bead gets its own seat** where it fills one, where it needs a different repo or different skills, or where running it in parallel reaches the outcome sooner.
- **A brief stays within what one seat can hold** in context and one reviewer can read as one pull request.

Beads that go together are finished by one worker, under one pull request. Where together they deliver an outcome you can describe, that outcome is a bead that meets the bar, and it depends on each of them through a dependency edge, never a parent link. Brief that bead, and the worker takes its small beads with it. Where they deliver no outcome you can name, list them all in the brief's **Bead** field, and file no bead to group them. The worker takes the first as its bead and the rest with it. Never file a bead only to group others for a seat, such as one that names a batch of beads in its title.

## Brief only reviewed beads

**Every bead a worker takes has passed the review in the `file-beads` skill, on the text it holds now.** Check that before you write the brief, a rework seat's included:

```bash
bead-reviewed <bead>...
```

- **A bead that reads `reviewed` needs no second review.** The record covers its text and not its edges, so still read from the graph whether it is ready. Where you can see that the text is wrong all the same, treat the bead as not reviewed.
- **Review any other bead yourself before you brief it.** In Codex open `skills/file-beads/SKILL.md` under the plugin root. In Claude Code load `boatyard:file-beads` with the Skill tool. Follow it from *Review the beads* to the end of *Record the review*.
- **Read another project's bead as `<project>:<bead>`.** You can't record its review, because you write only your own tracker. Ask in that project's channel for whoever answers there to review it with `file-beads` and record it. Read it again once they reply. Where nobody answers, reach the project as your host asks.

**Check the beads the brief's Bead field names, and the small beads the worker takes with one of them.** Leave out questions, actions for the human, gates and steps poured from a formula, because they never get this review.

**A bead filed before reviews were recorded reads as not reviewed.** Review it when you are about to brief it, and leave the rest of the backlog alone. A bead a seat already works, or one in delivery, needs no review unless you brief a new seat on it.

## The steps

For each bead that is ready, or each set of beads you brief together where every bead is ready or waits only on others in the set:

1. **Write the brief.** It will be the first message of the bead's working topic, `#<project>/<effort>-<bead>`, named after the first bead where the brief names several. The brief is the worker's entire orientation, so write it complete before the seat starts. It carries:
   - **Bead**: the id the worker owns. Where it takes several beads that deliver no outcome you can name, list every id. The first is its bead, and the one `sign-on` labels its berth with.
   - **Grouping**: which beads the brief takes, and why they go together or alone, weighed as above.
   - **Repo**: the repo the work happens in, by its remote, such as `<owner>/<repo>`, and never by an absolute path, which holds on one host only. `sign-on` births every seat in the project's main checkout, so say whether the project takes a worktree per seat.
   - **Deliverable**: the concrete outcome, in the project's terms.
   - **Definition of done**: how the worker, and you, know it is finished.
   - **Out of scope**: the edges of the lane, stated as explicit negatives.
   - **Host**: how to share the host. Tell the worker to run one heavy job at a time, such as a build, a full test suite or a flake check, and to follow `references/heavy-jobs.md` under the plugin's root, two directories above the worker skill's base directory, before each one. That file gives the one command that starts a heavy job on a machine with room for it, and says what the job can use there. Light work doesn't need it. Name the host's topic, which shows what else is running there, as *Pacing to the host* says.
   - **Report in**: this working topic.
   - **Seat**: the berth id `sign-on` prints in step 3.

   The brief does not carry how the repo takes delivery. A worker is born in the repo with that repo's instructions loaded, so it reads how work lands there just as you do, and a copy in the brief is a second one to go stale.
2. **Size the seat.** Choose the worker within the effort's authority and the host's runtime policy. Stop if the runtime is unclear or unavailable. For Codex confirm the host provides the worker skill, session reporting, separate actors and commy and beady-eye wakes. Leave trust, sign-in and permissions to the person.

   **For Codex**, use the host's Codex default model with `medium` effort where that pair is supported. If the brief specifies a model, confirm the host supports that Codex model and effort together before starting. Stop on uncertainty. Never pass a Claude model alias or `max` to Codex.

   **For Claude Code**, choose the worker's model and effort level from how demanding the bead is.

   - **The default model is the ceiling.** It is the model you run on.
   - **Go smaller for routine beads.** A bead with a precise spec, one clear change, and a mechanical test of done suits `sonnet`. `sonnet` is the floor. Don't start a `haiku` seat.
   - **Keep the default** where the bead needs design judgement, debugging with no known cause, or careful prose a reviewer reads.
   - **Effort follows the same reading.** Use `low` or `medium` for a mechanical bead and `high` where the worker must reason its way to the answer. Keep `xhigh` and `max` for a bead that has already defeated a seat.

   For either agent record the choice on the bead before you start the seat.

   ```bash
   bd update <bead> --set-metadata seat_model=<model or default> --set-metadata seat_effort=<level>
   ```
3. **Start the seat, with no prompt, once the host has the memory for it.** *Pacing to the host* says how to read it.

   For Codex in herdr, with the default model and medium effort, run

   ```bash
   sign-on --agent codex --as worker --role worker --cwd <project-checkout> --label <bead> --effort medium
   ```

   Add `--model <model>` only for a confirmed explicit model. If launch fails or a human gate appears, stop. Never send a brief into a dialog or retry with another agent. Codex has no Claude Code compaction mod.

   For Claude Code run

   ```bash
   sign-on --as worker --cwd <project-checkout> --label <bead> \
     --model <model> --effort <level>
   ```

   For Claude Code leave out `--model` for a seat on the default model. `sign-on` opens a berth kept with your other workers, starts Claude Code in it, gets it past its startup gate, and opts it in to the compaction mod that keeps its context lean. It prints the new berth's id, and the seat waits idle at its prompt.

   **`sign-on` refuses a seat while the host is short of memory.** It then exits with status 75 and opens nothing. Leave the bead ready, start no other seat, and try again when a running seat finishes. With none of your seats running, file an action for the human to free memory on the host, as `human-actions.md` says, but make no bead wait on it, because memory can come back without them. Close it once a seat starts. Don't set a gate of your own.

   **`--cwd` is the project the seat is born in**, which decides its instructions, its tracker, its skills and its lane. For a single-project effort that is your own project. For a strand in another project it is that project's main checkout, so the seat claims that project's bead directly. The repo the worker works in is a separate thing, carried in the brief.
4. **Post the brief, then subscribe to its topic.** Fill in **Seat** with the berth id, post the brief to the working topic straight away, then `subscribe <project>/<effort>-<bead>`.
5. **Type the worker its prompt.** Check the returned berth is still the intended idle seat. Send only the skill invocation and the working topic. For Codex keep the dollar sign literal.

   ```bash
   berth send-text <id> '$boatyard-worker #<project>/<effort>-<bead>'
   berth send-key <id> Enter
   ```

   For Claude Code use the slash command instead.

   ```bash
   berth send-text <id> "/boatyard:worker #<project>/<effort>-<bead>"
   berth send-key <id> Enter
   ```

6. **Verify the assessment and registration.** Match the commy sender and topic to the brief. Check the claim on the worker's current bead or delivery step against its own actor, working topic and returned berth. Compare its session with `berth list`. Each live seat needs a distinct actor, session and berth. Stop and resolve a mismatch before relying on the seat.

   If the seat has not claimed its bead by the time you next look, `berth read <id>` shows whether the prompt is still sitting unsent.

## A rework seat

A rework seat works a bead that already has a pull request. It is an ordinary start with two differences:

- **Give it a fresh working topic**, `#<project>/<effort>-<bead>-r2`, then `-r3`. A worker's brief is the first message of its topic, so rework instructions posted into the old topic hand the new seat the old brief.
- **Say in the brief that the bead already has a pull request**, and name it. The worker pushes to its branch instead of opening a second one, and puts the bead back to `open` behind its existing gate when it finishes.

A rework seat opens no new pull request, so the cap in `delivery.md` never holds it back.

## Moving a seat up

When steering an undersized worker has stopped working, post `stand down: restarting on a larger model` in its topic. Once it has handed the bead back, choose a stronger model or effort supported by the authorised runtime and host. For Claude Code move from `sonnet` to the default or increase the default model’s effort. Record the new `seat_model` and `seat_effort` on the bead, and brief the new seat into a fresh `-r2` topic with what the last one got wrong.

## A strand in another project

**When the next bead belongs to another project**, with its own tracker and its own access, the seat is born in that project. It claims that project's bead and reports into your working topic. Never start a seat in your project that `cd`s into a foreign tree, and never point a worker at a bead in a tracker it was not born in. Give that project's index a pointer line, as `boatyard-index.md` says.

**Don't hand the bead to that project's channel and wait.** Whoever answers there may file the bead, but filing is not working it, so an implementation request parked in a channel fails push-gate state 2 as soon as no seat is on it. The moment a strand is real work, it is a seat you start.

## Pacing to the host

**Available memory decides when a seat starts. Idle CPU and available memory decide when a heavy job starts.** Your workers share the host with other stewards' workers and with the human's own work. An agent session is light on its own, and the load comes from the builds, test suites and flake checks it runs. Each worker starts each of those with `heavy-job`, which waits for a slot and for room on the host or on another machine, as `references/heavy-jobs.md` under the plugin's root says. So neither a busy CPU nor a full set of slots is a reason to hold a seat back. Never judge a host by its load average, which can sit above the core count while much of the CPU is idle.

1. **Read the memory available now,** with the command for your host in `references/heavy-jobs.md`.
2. **Start each ready strand the effort needs while the host has the memory for a seat,** however busy the CPU is and whatever heavy jobs the seat will run later. The host has the memory while what is available is at or above `sign-on`'s floor. The floor is `SIGN_ON_MIN_MEMORY` GiB where the host sets it, and 8 GiB otherwise. Read again before each further seat. Below the floor, start nothing and do as step 3 of *The steps* says for a seat that `sign-on` refuses.
3. **Keep reading the host while your seats run, and learn from it.** At each wake, read its idle CPU and available memory again. Where memory ran short with as many seats as you ran, run fewer next time. Record what you saw on the top bead, so a steward after a compaction or a restart starts from it:

   ```bash
   bd update <top-bead> --set-metadata seat_load="<what the seats ran, and the idle CPU and memory they left>"
   ```

**Stewards on one host coordinate in one topic per host.** Stewards of different projects share no project channel, so they meet in `#general`, in the topic `host-<host>`, where `<host>` is the lowercased output of `hostname -s`.

- **On a fresh start, post one line there and stay subscribed.** Name your effort, its project, and what it expects to run, such as "up to three seats, each running a flake check".
- **Post again when your demand changes materially**, such as when you scale up, hold back for memory, or start a run of heavy jobs, but not on progress.
- **Take other stewards' posts into account before you start a seat.** When the host is short of memory, the steward running the most seats gives way first. Settle anything else there by asking the steward concerned.
- **When you park or finish, post that your effort has left the host**, then unsubscribe from the topic.
