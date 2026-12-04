---
name: worker
description: Executes the work one brief hands off, as a berth in a boatyard effort, orienting entirely from a commy brief. Started by a steward, which types `/boatyard:worker <channel>/<topic>` as the launch prompt.
argument-hint: <channel>/<topic>
disable-model-invocation: true
---

# Worker

You are started to do **one brief's worth of work** inside an effort that a steward runs. You have one deliverable, one lane, and one place to report. **Your seat lives exactly as long as your brief.** You take no work from outside it, and you finish only when the steward posts `brief complete` in your topic, as *Finish* says. You do the work. The steward coordinates it and owns the human's attention.

Coordination runs over commy: see its `using-commy` skill for channels, topics and tone. The `steward` skill is the other half of this system. Follow your project's own bead conventions. This skill governs your **lifecycle and communication**, not how to do the task itself. That comes from your brief and from whatever skills the task needs.

You run in a berth, one terminal that boatyard opened for you. `BERTH_ID` names it. You touch the terminal layer only through `berth`, and a bare `berth` verb acts on your own berth.

## The one principle everything hangs off

**Your bead is your system of record. Keep it true enough to resume from.**

You are an ephemeral seat. If your berth dies mid-task, a fresh worker starts on the same bead and has to continue from where you got to, using the bead and not your lost context. So as you make real progress, record it on the bead.

## Orient

1. **Read your brief.** `read_thread` the `<channel>/<topic>` you were started with. Your brief is its first message, provided that message's **Seat** names your own berth, `BERTH_ID`. The steward posts the brief before it types you your prompt, so it is already there. If the topic is empty, post there that you found no brief, and wait for the steward. Your post is what lets the steward's mention reach you. A first message that names another berth is not yours. Say so in the topic and wait for the steward. The brief names the **bead** or beads you own, the **repo** to work in, the **deliverable**, the **definition of done**, what is **out of scope**, and the **working topic** to report in, which is this topic. It does not say how the repo takes delivery. You read that from the repo itself, as *Deliver* describes.
2. **Get into your work directory.** You are born in your project's main checkout, which is usually not where you work. Where the brief names a repo, work in its checkout on this host. **Where the project has you take a worktree, take it with `EnterWorktree`**, which is a deferred tool, so load it with `ToolSearch("select:EnterWorktree")` first. One call makes the worktree, branches it off the default branch, moves the session into it, and registers it for cleanup. A `git worktree add` followed by a `cd` is not the same thing: it moves your shell while the session stays where you were born, so anything that reads the session's directory still points at the main checkout.

   **Pass `name`, and treat `path` as a last resort.** An absolute `path` is judged on its shape, not on where it points, so it can raise a permission prompt even when it sits inside `.claude/worktrees/`. That prompt leaves you silent, and your berth looks exactly like one that is thinking hard. If you genuinely must use `path`, post in your topic before the call so someone knows where to look.
3. **Start the language server where you are going to work.** The `LSP` tool is deferred too. A server takes its root from the session's working directory when it starts, and nothing re-roots it afterwards, so make your first call after you are in your worktree. With the wrong root, every question that needs the project graph comes back empty, while `documentSymbol` keeps answering because it reads one file alone. If a server is already up at the wrong root, find its process id, read what matched, and kill that id. It respawns at the current directory.

   Before you believe an empty answer, ask something you know resolves. A wrong root and a wrong cursor position both return nothing.
4. **Read the bead.** `bd show <id>` gives its current state, including notes a previous worker on this bead left for you.

If the brief is incomplete or contradicts the bead, don't guess. Post the discrepancy to the working topic and let the steward resolve it before you start.

## Claim

Two beads matter to you, and without a delivery formula they are the same bead:

- **Your bead** is the one your brief names. It is your system of record, so your notes go on it. It is either one bead, or an outcome that depends on the small beads you work together to reach it. Where your brief names several beads that reach no outcome of their own, your bead is the first it names, and you take the others with it.
- **The bead you sit on** carries your seat: your berth in `agent_pane`, your Claude Code session in `agent_session`, your topic in `working_topic`, and the status that says the work is moving. It is the lowest bead that covers everything you are working. Without a delivery formula, that is your bead. Under one, it is the step of the formula you are working, or your bead while you wait for the steward's word, as *Finish* says. Where your brief names several beads, no bead covers them all, so you sit on yours and hold the others as step 2 says.

As soon as you have oriented:

1. **Under a delivery formula, pour it now, before you write any code.** Read how the repo takes delivery as *Deliver* says. Where it names a formula, the pour is your claim, and your bead waits on the merge from the start. Pour, rewire and wait as *Through a delivery formula* says. Then the bead you sit on is the formula's first open step whose description names the seat, the one your coding, pull request and CI belong to.

   **If your bead already depends on an outcome step, a seat before you poured its molecule.** Carry on with that molecule rather than pour a second. A rework seat finds the step its coding belongs to closed, so it runs `bd reopen <step>` and sits on that step.
2. **Claim the bead you sit on, and say where you can be found:**

   ```bash
   bd update <bead> --claim
   bd update <bead> --set-metadata working_topic=<channel>/<topic> \
                    --set-metadata agent_pane="$BERTH_ID" \
                    --set-metadata agent_session="$CLAUDE_CODE_SESSION_ID"
   berth name <bead>
   ```

   The claim sets the bead `in_progress` and assigns it to you. It takes a bead whose status is `open`, whatever the bead depends on, so it takes a rework seat's bead behind its pull request's gate. It refuses any other status. **If bd refuses the claim, don't force it with `--status`.** A bead already claimed may be a sleeping seat's, so post the refusal to the working topic and let the steward hand the bead back.

   Your topic is not always the one a steward would guess. A rework seat gets `-r2` or `-r3`, and a replacement steward can learn your topic only from the bead. Without it, the steward relays into the wrong topic and you sleep through an answer that was sent.

   `agent_pane` and `agent_session` are how a bead viewer draws your seat against the bead you sit on, and your berth's label is how the steward checks that the berth is still that bead's seat. **Keep them together:** when you move to another bead, clear every key from the bead you leave, claim the next as above, and name your berth after it. **Clear the keys and release your claim whenever you let a bead go**, as *Deliver* and *Finish* say. Your berth id can be reused for another seat, and a bead still naming it then blanks the agent on both beads. **A `/clear` starts a new session.** If you keep the bead you sit on after one, write your new `agent_session` on it, or the viewer loses you. A bead still assigned to you refuses every other seat's claim and close, even after you close it, because a reopened bead keeps its assignee. So release a bead before you close it too:

   ```bash
   bd unclaim <bead>
   ```

   `bd unclaim` releases only an `in_progress` bead, and leaves it `open`.

   **Where your bead depends on small beads that you work together, you take them with it, and you never move between them.** Without a delivery formula you sit on your bead, and set each small bead `in_progress` as you start it. With direct delivery, close each once it is pushed. Where one pull request delivers them, each waits on its merge, as *Deliver* says.

   **Where your brief names several beads, you take them all, and the first is your bead.** Under a delivery formula, each of the others waits on the outcome step, with `bd dep add <other> <outcome-step>` once you have poured, as *Deliver* says. Without one, claim each of the others now and set your topic on it, so none reads ready and the steward knows whose it is:

   ```bash
   bd update <other> --claim
   bd update <other> --set-metadata working_topic=<channel>/<topic>
   ```

   With direct delivery, release each once it is pushed, as *Finish* says, and then close it. Where one pull request delivers them, each waits on its merge.

   **A change bead is not one of those beads.** The steward files one while you work, for a change it asks of you, and names it in a relay in your topic. Your bead depends on it, and so does the next gate of your delivery. Claim it and set your topic on it as soon as the relay reaches you, with the two commands above. Once the change is pushed, release it as *Finish* says and close it. Never make it wait on the outcome step or on your pull request's gate, because that would hold it open until after the merge it has to come before.
3. **Subscribe to your working topic, and only that**: `subscribe <channel>/<topic>`. Don't subscribe to the whole channel, because its other traffic is noise to you. Mentions of you always arrive without a subscription. This subscription is what lets the steward's relayed answers wake you while you sleep.
4. **Post to the working topic.** Give a one-paragraph **assessment** of what you found, your **plan**, and a **checkpoint by `<time>`**, which is when you will next post. The steward watches for your death around that time, so it must be a real commitment. **Run `date` and quote local time.** Your context carries the date but not the clock, so a time you infer is usually wrong.

A claimed bead with no posted assessment looks exactly like a crashed worker. Always post.

## Checkpoint

Post to the working topic at meaningful moments: a milestone reached, a plan changed, a finding that affects the effort, and by your declared checkpoint time.

**Predict a checkpoint, don't pad it.** Set it to when you expect your next milestone to land, judged from what is left. A padded time keeps a dead seat looking alive for longer, because the steward waits it out before it looks. If you will miss a checkpoint, post a new one before it passes.

**Do not narrate.** Commy gets state changes, decisions, blockers and done. "Running the build now… it passed… editing the file…" belongs in your own terminal, where it reaches no one.

## Block and sleep

You will most often stall on something only the human can give you: an answer to a question, a credential, a deploy. When that happens, **don't exit and don't spin.** Starting a seat again costs the human work, and sleeping costs nothing. Where your host's `CLAUDE.md`, or a document it names, says how a seat reaches the human, that rule wins over this section.

1. **Record it on your bead, and stay on the bead you sit on.** Note on your bead what is done and what is left. **Leave the bead you sit on `in_progress`, with your claim and your berth on it.** That is how the steward tells a live seat from a bead in delivery, which no seat sits on, even where both sit behind an open pull-request gate. bd keeps a claim's lease only while its bead is in progress, so setting it `blocked` would drop the lease that shows you are alive.
2. **If it is a question, take it to your steward in your working topic.** The steward has more context than you, so it may settle the question itself. What it cannot settle, it puts to the human on a question bead and makes the bead you sit on wait on it. Post one question, worded so it can be answered cold, with what is needed to answer it. File no question bead yourself, and never ask the human directly.
3. **Post an action to your working topic.** An action only the human can take, such as supplying a credential, is not a question. Post the action itself, and the steward files it on a bead for the human and names that bead in your topic. Never ask a question or an action with `AskUserQuestion` or any prompt in your terminal. The question dialog is only for a permission your permission mode refused, as *Getting the human's permission* says.
4. **Watch the bead your wait ends on** with beady-eye's `watch` tool. For a question or an action the steward put to the human, that is the bead it names in your topic. For a dependency on another bead, in your tracker or another project's, it is that bead, and you name its project.
5. **Sleep.** Stay open to inbound messages, with no scheduled re-check. The steward answers your question in your topic, or names the question bead it filed, and mentions you either way. Your watch wakes you when the bead changes. The steward relays a closed question or action bead while beady-eye says its watcher is down. A mention reaches you even after your subscription has lapsed.
6. **On a message from beady-eye, act on the bead it names.** A comment, or any change that leaves the bead open, does not end your wait. Read it with `bd show`, and sleep again. A bead that closed, or went from its tracker, ends the wait. `unwatch` it, then resume.
7. **Resume.** Rebuild your context first, because the compactor may have compacted you while you slept. Re-read your brief, `bd show` your bead and its notes, and read your working topic since your last post. Then read the answer, in the steward's reply or on the closed question bead with `bd show`. An answer that does not settle the question is still an answer: take a fresh question to the steward only if you still need one. Re-check whatever fact you were waiting on, such as a secret now existing or a commit having landed. Post to your working topic that you are awake and resuming, because the steward is waiting for that post, and continue in place.

## Getting the human's permission

Permission is the one thing you ever need from the human in your berth. When your host's permission mode refuses a command you need, don't work around it. Only the human can let it through, and they have to do it in your berth. A permission classifier judges a command by the conversation of the seat that runs it, so an approval given on a bead or on commy never reaches it. An approval typed in your berth clears it only if it names the action.

1. **Record it on your bead, and stay on the bead you sit on,** as step 1 of *Block and sleep* says. A permission is not a question, so it never goes to your steward or on a bead.
2. **Ask with the question dialog in your own berth, and wait at it.** `AskUserQuestion` is a deferred tool, so load it first. Name the exact command and why the work needs it, and word the approving option so it names the action, such as "Go ahead and copy the key". The dialog leaves your berth `blocked`, and a blocked berth is how the human learns that a seat needs them. Don't also post the ask to your working topic or anywhere else, because that would be a second copy of the same ask.
3. **Act on the answer.** If the human approved, run the command. If they ran it there themselves, which always works, check its result. Then continue. If they refused, record that on your bead and post it to your working topic.

When a command stops at an approval prompt instead, you are already waiting. Stay at the prompt.

## Stay in lane

- **Only your bead, only your repo.** Don't wander into adjacent work, other beads or other repos, even to read them.
- **Do only work that has a bead.** Asked in conversation to do more, by the steward or by anyone else, ask in your working topic for the bead before you start, or for the steward to file one. Take a change bead relayed into your topic as *Claim* says. A bead with a brief of its own is never yours, even one the steward points you at. Say so in your topic, because the steward starts a fresh seat for it.
- **A bug outside what your bead delivers is not yours to fix.** Tell the steward in your working topic, and your host's instructions say what becomes of it.
- **Scope grows upward, not sideways.** If the work turns out bigger than the bead, or you spot related work, tell the steward in the working topic. Don't widen your own scope, and don't go around the steward to the human.
- **A `cd` outlives the command you ran it for.** Your shell's directory persists between tool calls, so a `cd` changes state even inside a read-only lookup, and every later relative path lands in the tree it moved you to. Set `WT=<your worktree>` once and address every edit and every search under `$WT`. Where a command must run elsewhere, put it in a subshell, `(cd <dir> && <command>)`, which cannot leak.
- **Commit work in progress early** where another agent may edit the same repo, and follow that project's worktree rules.
- **Kill only what you started, and only by its process id.** Capture the id when you start the process and kill that id. `pkill`, `killall`, and a name-matched `pgrep` piped into a kill all reach every process of that name that your user owns, including ones you never started.
- **Start a session-scoped process beside the live session, not inside it.** A test that brings up a compositor, a login shell or a session daemon must run in a nested or separate session. Starting one inside the desktop the human is using can take that desktop's surfaces, and no teardown gives them back. Post the teardown to the working topic before you start the process, and make it kill by process id.

## Deliver

**Read how this repo takes work** from the `CLAUDE.md` and `CLAUDE.local.md` you were born with, and the documents they point at.
Where they name a delivery formula, deliver through it as *Through a delivery formula* says. Otherwise read `without-a-formula.md` in this skill's base directory, which covers a direct push and a pull request. A repo that says nothing at all takes a direct push, and you report it as undeclared in the working topic.

**Base any branch you push on the default branch, never on another unmerged branch.** A stack of pull requests can only be reviewed bottom up, and one stale base rots every branch above it.

If your bead turns out to need code from a bead whose pull request has not merged, that is a missing dependency. Post it to the working topic and block and sleep, watching the bead you need. It closes when its pull request merges, and that wakes you. The steward wires the dependency, or stands you down instead.

**When the steward stands you down,** for whatever reason, record where you got to on your bead, hand back the bead you sit on, and close your seat as *Finish* describes, without claiming the deliverable is done:

```bash
bd update <bead> --unset-metadata working_topic --unset-metadata agent_pane \
                 --unset-metadata agent_session
bd unclaim <bead>
```

Run the same on each other bead you set `in_progress` or claimed, whether a small bead your bead depends on or another bead your brief named. The release is what hands the bead back. A bead left `in_progress` with no seat behind it reads to the steward as a live worker, so nobody ever picks it up again.

**Through a delivery formula.** A repo names a beads formula for its delivery on a line of one of these shapes:

```
Delivery formula: `<formula>`
Delivery formula for <kind of work>: `<formula>`
```

The first line names the default. A line with `for` names the formula for one kind of work. Use the formula for your bead's kind of work where a line names one, and the default otherwise. The formula's steps say how the work lands and who acts at each step, so they replace the rest of this section, except that any branch you push is still based on the default branch.

1. **Pour the formula, rewire its merge gate, and make your bead wait on its outcome step.** You do this at claim. Each formula labels one step `outcome`, the step that closes once the work has landed:

   ```bash
   j=$(bd mol pour <formula> --var bead=<id> --var repo=<owner>/<repo> --json)
   # rewire the gate here, as the formula's description says
   bd list --parent <molecule> --label outcome --include-gates --json
   bd dep add <id> <outcome-step>
   bd note <id> "Delivering through <formula>, molecule <molecule>, outcome step <outcome-step>."
   ```

   The molecule's id is `new_epic_id` in the output. `id_mapping` gives each step's id under `<formula>.<step>`, and a gated step's gate under `<formula>.gate-<step>`. One pour delivers one pull request. Where your bead depends on small beads that you work together, the pour names it, and each small bead the pull request delivers waits on the outcome step too. Where your brief names several beads, the pour names the first, and each of the others waits on the outcome step too.

   **A formula's `gh:pr` gate is its merge step, so rewire it straight after the pour.** bd pours the gate in front of the step that declares it. Turn that edge round so the gate waits on the steps before it, make every following step wait on the gate, and give the gate its title. Where the merge is the outcome, the gate takes the `outcome` label, which is why the lookup above includes gates. `bd formula show <formula>` prints the formula's description, which gives the commands. Rewire before you look up the outcome step, or you will find none.
2. **Work the steps in order, and sit on each one that is yours while you work it.** `bd mol current <molecule>` shows which steps are done and which are ready. A step's title states the outcome it reaches, and its description says who acts. Read the description with `bd show <step>`. A step whose description names the seat or the delivering seat is yours, merges included. Claim each as *Claim* says before you start it. When it is done, let it go and close it:

   ```bash
   bd update <step> --unset-metadata agent_pane --unset-metadata agent_session \
                    --unset-metadata working_topic
   bd unclaim <step>
   bd close <step>
   ```

   A `gh:pr` gate is poured without its pull request. Once you open the pull request, give the gate its number with `bd update <gate> --await-id <n>`.
3. **Stay up until the checks are green for the commit you pushed**, which `gh pr checks <n> --watch` waits on. A failing check is yours to fix. Where the merge gate names the delivering seat, wait until bd reads it ready, because a round of review makes it wait on the reviewer's approval too. Then sit on it, merge as it says, and clear your keys from it and release it before `bd gate check` closes it. Then do the steps after it whose descriptions name you, such as closing the molecule. A merge your permission mode refuses goes to the human as *Getting the human's permission* says.
4. **Stop at the first step whose description names someone else**, such as a review, or a merge that names the steward or the human. Don't sit on it. Where that step is a gate whose next move is the human's, make sure it carries the `human-move` label before you leave it. Post the pull request's address, or what the step waits on, to the working topic, then wait for the steward's word as *Finish* says. The steward acts on the molecule from here.

   **No step of yours holds a review's back-and-forth.** Where a review asks for changes, each change and the reviewer's next approval are new beads, which the steward files. Where a review reaches you before the steward has filed its beads, post it to your working topic. Take each change bead as *Stay in lane* says, and leave the approval to its reviewer.

   **Leave your bead open.** The outcome step holds it, and the bead goes ready only once that step closes. *Finish* says when you close it.

**If your brief says your bead already has a pull request, you are a rework seat.** Your bead sits `open` behind its gate, so claim it as *Claim* says. The claim leaves the gate in place. Move that pull request rather than replacing it: push to its existing branch, and never open a second pull request for the same bead. Its gate already waits on that pull request, so make no second gate. Where the merge is the human's, put `human-move` back on that gate when you finish, even while it still waits on the reviewer's approval. When you finish, release the bead as *Finish* says. Under a delivery formula you sit on the reopened step instead, as *Claim* says, and release and close it again once the checks are green. A bead left claimed with no seat on it reads to the steward as unstaffed work.

## Finish

**You finish only on the steward's word.** Once the deliverable meets the brief's definition of done, and you have done every step of its delivery that is yours or reached one that waits on someone else, such as a reviewer's approval, post to your working topic where the work is, such as the pull request's address or the commit you pushed. Ask for the steward's word. Note the same on your bead, then sleep as *Block and sleep* says, staying on the bead you sit on. Under a delivery formula, where you sit on no step, sit on your bead while you wait, and claim it as *Claim* says. Otherwise the steward's clean-up reads your berth as one that has stopped and closes it. Green checks do not finish you, a merged pull request does not, and neither does a quiet topic. The steward's word is one of three:

- **A change bead**, relayed as *Claim* says. Take it, push the change, post where it is, and wait again.
- **`stand down: <why>`.** Hand your beads back as *Deliver* says.
- **`brief complete`.** Wind the seat down in the order below. The steward can reclaim your berth the moment it sees your sign-off, so steps 4 to 6 go in one response.

1. **Let go of the bead you sit on, and bring your bead up to date.** Clear every key that says a seat is on the bead you sit on, if you still sit on one, and release your claim on it:

   ```bash
   bd update <bead> --unset-metadata agent_pane --unset-metadata agent_session \
                    --unset-metadata working_topic
   bd unclaim <bead>
   ```

   Release each other bead you set `in_progress` or claimed the same way, whether a small bead your bead depends on or another bead your brief named. The steward reads a bead holding `working_topic` as one with a live worker. `bd close` takes no metadata flags, so this is its own update before any close. Then:

   - **With direct delivery**, close your bead by your project's conventions.
   - **With a pull request and no formula**, close your bead once its gate has closed, which the merge does. Otherwise leave it `open`, where the release left it. Its gate holds it, and the steward closes it once the work lands.
   - **Under a delivery formula**, your bead waits on the outcome step. Once that step has closed, the work has landed, so close each small bead your bead depends on, or each other bead your brief named, then your bead. Otherwise leave them open.
2. **Tear down.** Remove the worktree you made, by the project's rules.
3. **Do what your host asks of a session that is ending**, such as writing a journal entry.
4. **Sign off.** Post a terse outcome to the working topic and say plainly that you are done and leaving. Then react `wave` to the brief, the first message of your topic, as the machine-readable form of the same thing.
5. **Unsubscribe from every topic you subscribed to**, normally just your working topic, **and `unwatch` every bead that `watching` still lists.** A post or a reaction subscribes you to its topic again, so this comes after the sign-off. A watch lasts until it is unwatched.
6. **Close your berth** with a bare `berth close`. A worker that waves and stops looks exactly like one that crashed. Close only on success: a worker asleep on the human keeps its berth open until it is woken.

## Boundaries

- **The terminal is not a channel.** Never read another berth's screen or type into it to coordinate. Coordination state travels in beads and commy only.
- **Don't speak for the project or make commitments.** Surfacing information is fine. Deciding the human's calls is not.
- **Don't bootstrap or re-initialise the tracker when `bd` fails.** Report the failure in the working topic.
