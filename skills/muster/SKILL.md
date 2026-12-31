---
name: muster
description: Turns a body of work, usually beads that already exist and possibly spread across several projects, into one boatyard effort that a steward can drive cold, then hands it to a steward. Use only when invoked by name, as `/boatyard:muster` or an explicit instruction to muster an effort.
argument-hint: <beads, a label or a query naming the work>
---

# Muster

You turn a body of work into an effort that one steward can drive cold and end to end, and then you hand it to that steward. The work is usually beads that already exist, and it may be spread across several projects.

The steward consumes a wired graph of outcome beads under one top bead and never builds one, and a worker never wires the graph, so building it is your job. The `file-beads` skill holds the method for getting from work to reviewed beads, and you follow it there. This skill holds what only an effort needs: the top bead, the readiness gate, the go-ahead and the handover.

Coordination runs over commy: see its `using-commy` skill for channels, topics and tone. The `steward` skill is what consumes your output, and the `worker` skill is the seat that does the work.

**The bar a good bead meets is written in `references/good-bead.md` under the plugin's root,** which is two directories above this skill's base directory. It covers each bead, the graph that wires them and the top bead. Read it before you build anything, because every bead, edge and top bead you hand over meets it.

## Scale to the work

Muster work of **any size**: one small bead in this project, a handful of local beads, or an effort with slices in several trackers. The steps below are the same in every case, and the ones that don't apply collapse. The top bead may be the one bead. It may also depend directly on a few beads that are each an outcome of the effort in its own right. That graph is complete, not deficient.

## The one principle everything hangs off

**The graph you produce is the steward's entire cold-start input.** A fresh steward rebuilds the whole effort by reading the top bead and following everything it depends on, and from nothing else. So every fact the effort needs must be in the beads and their dependency edges before you hand over. A strand the top bead does not reach through its dependencies is one the steward cannot see, and unseen work never gets pushed.

## Scope the effort

The human points you at the work: bead ids, a label or a query in this project, or a mix of local beads and slices in named projects. Read the local beads directly. Handle foreign slices through their project's channel, never by reading their tracker, as `file-beads` says.

## Choose or file the top bead

An effort is its **top bead** and everything that bead depends on, followed transitively across trackers. The steward is given the top bead and follows its dependency edges. It never walks parent links.

The top bead states the outcome the effort delivers, such as "installed and working for us". Adopt the bead in this project that already states that outcome. Where none does, file one as the top bead. Don't create an epic to anchor the effort.

The top bead is the effort's cold-restart record, as the bar describes. It lives in the project you are running in, which is the project the steward runs in. Whoever closes it has seen the evidence that its outcome is true, and the effort ends when it closes.

## Open the viewer, where your seat will be the steward

**Decide who will steward the effort before you file anything,** as *Start the steward* says. Only a seat that will take the effort over itself follows this section. Any other seat claims nothing and opens no viewer, because the viewer belongs beside the steward, and a separate steward opens its own. A seat in no berth, where `berth id` prints no id, skips this section too.

**Until you have read the top bead in the viewer, the top bead is the only bead you touch.** The human watches the graph grow from its first bead, and a script that files the graph and then opens the viewer shows them only the finished one. Knowing every bead you will file changes nothing. So file or adopt the top bead in a Bash call of its own, and give each step below a call of its own, after the one before has returned. Put no command that files, wires or reviews another bead in any of them, or in a call sent alongside them. A title and a first description are enough for the top bead, because you finish it later.

1. **Claim the top bead and name your berth on it.** Follow `skills/steward/registration.md` under the plugin root first. The viewer folds away a tree with no live agent, so this comes before the viewer opens. The effort's slug names your berth, the viewer and the effort:

   ```bash
   berth name "<slug>"
   bd reclaim --id <top-bead> --older-than 0s
   bd update <top-bead> --claim
   bd update <top-bead> --set-metadata effort_slug=<slug> \
                        --set-metadata agent_pane="$(berth id)" \
                        --set-metadata agent_session="${session:?}"
   ```

   If the claim refuses, another seat holds the effort. Tell the person who holds it, and open no viewer.
2. **Open the viewer** as `skills/steward/viewer.md` under the plugin's root says, with the slug as its label, and keep it fitting the tree as that file says. `berth open` prints the viewer's id.
3. **Read the top bead in the viewer.** This waits for its row and prints it:

   ```bash
   for _ in $(seq 20); do berth read <viewer> | grep -F <top-bead> && break; sleep 1; done
   ```

   Once it prints the row, go on to *File the work as beads*. If it prints nothing, follow *Where it shows no tree* in `viewer.md`.

**The claim does not make you the steward.** Until *Take the effort over*, you follow this skill, after a resume or a compaction too.

**If you stop before you take the effort over, leave nothing of yours on it.** Do the same where the person decides on a separate steward after all, because your claim would keep that steward out. Close the viewer as *Before you close it* in `viewer.md` says, then let the top bead go:

```bash
bd update <top-bead> --unset-metadata agent_pane --unset-metadata agent_session
bd unclaim <top-bead>
```

Rename your berth too, so that nobody takes it for the effort's steward. Where the effort has not passed the readiness gate, also clear its slug with `--unset-metadata effort_slug`, because `tally` offers to start a steward on any effort that carries one.

## File the work as beads

**Where your seat opens the viewer, start here only once you have read the top bead in it,** or once `viewer.md` has told you to stop trying.

In Codex read `skills/file-beads/SKILL.md` under the plugin root. In Claude Code load `boatyard:file-beads` with the Skill tool. Follow the skill for everything in scope, beads that already exist included. In an effort:

- **The goal is the top bead.** Intermediate outcomes sit between it and the work. Where the work really is a flat set of outcomes, each an outcome of the effort in its own right, the top bead says why.
- **A foreign slice that is itself part of the goal** is wired from the top bead. Name the commy topic you agree it in for the effort.
- **The review waits for the top bead.** It covers the whole effort, so finish the top bead first, as below.

## Make the top bead a cold-restart record

Write the top bead to the bar for the top bead. Put the effort's slug in its metadata, unless you did so when you opened the viewer:

```bash
bd update <top-bead> --set-metadata effort_slug=<slug>
```

**Record the agent that the effort's steward runs on,** where the host or a person chose one. A seat that will take the effort over itself records its own agent where nobody chose:

```bash
bd update <top-bead> --set-metadata effort_agent=<claude|codex>
```

This key is the only record of the choice, so leave it out of the description. `tally` builds the effort's restart line from it. With no key the line starts Claude Code, so don't guess one.

**To move an effort to the other agent, set the key again** on the word of the host or a person. A steward that is already running stays where it is, so ask it to park. The effort's next start is then on the new agent.

Record any limits on the effort in the top bead. Record direct authorisation there when the host accepts it. A go-ahead question carries its own answer. Then run the bar's test: a fresh steward holding only the top bead and the graph can rebuild the whole effort.

## Have the effort reviewed

Run the review `file-beads` describes over the whole effort, top bead included. Two lines join the subagent's brief. It also reports work the top bead names that no bead carries, and code work that reaches its evidence through no release or deployment while the top bead gives no reason.

**When your seat will take the effort over itself, include a cold-start review even for one bead.** Ask the reviewer to rebuild the effort from the top bead alone and report any missing facts.

Where delegation is unavailable or forbidden, apply the self-check in `file-beads` to the whole review and report that limitation.

## What waits on the human

Each wait on the human needs an agent watching it. A steward you start, or become, watches them from its first wake. Where no steward starts, because you handed the start back, the effort is held or `sign-on` failed, watch each one and the top bead with beady-eye, and `unwatch` them once the top bead is claimed. The go-ahead your host may require is a wait too, and *Wait for the go-ahead* says who watches it.

## The readiness gate

Once the review's findings are fixed, confirm that the graph can be driven. All of these must hold, and you hand over no effort while one of them fails:

- `bd dep cycles` returns nothing.
- Something in the effort can start now: bdi lists it under `ready` in the top bead's tree. Read the tree from your project's directory, and never scope the read with `--project`, because a blocker in a project left out then reads as not ready. A ready gate, or a ready bead labelled `human`, is a wait and does not count. Your own claim keeps the top bead out of `ready`. So where the top bead is the only work, it counts when bdi lists it under `waiting` with no unmet dependencies.

  ```bash
  bdi --beads --brief <project>:<top-bead> | jq -r '
    (.unread_trees[], .failed_projects[], .behind_the_journal[] | "unread or stale \(tojson)"),
    (.ready[] | "\(.project):\(.id) \(.labels | join(",")) \(.title)")'
  ```
- Resolve missing or stale records at source before relying on the result.
- Every bead, the graph and the top bead meet every rule in the bar.
- `bead-reviewed` reads each bead that holds work as reviewed, the top bead and other projects' beads included. Leave out questions, actions for the human, gates and steps poured from a formula. An edit since the review, such as one this gate asks for, needs the review and its record again.

  ```bash
  bead-reviewed <bead>... <project>:<bead>...
  ```
- Every piece of work the top bead's description names is a bead in the top bead's tree, as the bar's rule for the top bead says. Read the description against the tree bdi printed, and file and wire each bead that is missing.
- Each piece of code work reaches its evidence, as the bar's rule on where the graph ends says. For each bead that merges code, follow the beads that depend on it up to the evidence. Either a release or deployment bead sits on that path, or the top bead's description says why the outcome can be seen at the merge. Where neither holds, file and wire the missing bead, or add the reason to the top bead.
- Every foreign strand is confirmed in good shape by its home project, and wired into the graph as an edge on its home-project id.

## Start the steward

**Where your host requires the human's go-ahead before work starts, check that you have it.** Where the host accepts direct consent, a person who asked this seat to muster in its own berth, or who says yes there, has given it, so carry on as below. Otherwise wait for the go-ahead as *Wait for the go-ahead* says, and start no steward until it comes. Where your host has no such rule, carry on as below.

**Then read the effort's hold, right before you start the steward, hand its start back or take the effort over.** A host can hold an effort at any time, even after the go-ahead. `references/effort-hold.md` under the plugin's root gives the command, and says what to do where it prints anything but `not held`. On a held effort, start no steward and hand back no line to start one. If your seat claimed the top bead, let it go as *If you stop before you take the effort over* says. Then sign off.

Your current role determines who becomes the steward. Decide it from that role, and don't ask the person.

- **A seat a person works in takes the effort over itself,** in the berth where the person talked it through. If the top bead's `effort_agent` names another agent or this seat already stewards an effort, start a separate steward instead.
- **A seat that already stewards an effort starts a separate steward** for the effort it musters.
- **A seat with a standing role hands the start back** when another seat asked it to muster, as *Hand the start back* says. A standing role is one such as answering in a project's channel. The asking seat starts the steward on its own host, so the work runs where it was asked for.
- **A seat with a standing role starts a separate steward** where it runs, when a person asks it to muster or its host's instructions send it to muster.

You create none of the effort's commy topics and no line in the project's `boatyard` index. On a fresh start the steward opens its topics, registers the effort in the index and names its berth.

### Wait for the go-ahead

Ask once, after the readiness gate. The human's yes covers the whole effort.

1. **File the go-ahead as a question bead** labelled `human` and `go-ahead`, worded as your host words a question for the human. It asks whether the effort may start. The `go-ahead` label tells it from any other question the top bead waits on, and it stays on the bead once the question closes. Make the top bead depend on it:

   ```bash
   q=$(bd create --silent --labels human,go-ahead --title "<the question>")
   bd dep add <top-bead> "$q"
   ```
2. **Start no steward, and hand back no line to run now.** Where another seat asked you to muster, reply where it asked with the top bead, the project it lives in and the question bead. Give it the line and the hold command from *Hand the start back*, to run once the question closes with a yes.
3. **Watch the question with beady-eye while your seat runs.** Where your seat stops before the question closes, hand the watch to whoever your host names.
4. **The seat that asked for the work starts the steward** when the question closes with a yes. It learns of the yes through its own watch on the question bead, and it starts the steward on its own host, unless the hold it reads right before says otherwise. Where you asked for the work yourself, that seat is yours, and you start a separate steward as *Start a separate steward* says. A question that closes without a yes starts no steward.

### Take the effort over

Sign off first, as *Sign off* says, because the preparation ends here. In Codex follow `codex/boatyard-steward/SKILL.md` under the plugin root in this thread with the top bead. In Claude Code use the Skill tool with `boatyard:steward` and the top bead. From then on this seat follows the steward skill, not this one. Leave your claim and the viewer as they are, because the steward's start-up keeps both.

Treat the handover as a fresh start in the steward's wake ritual.

### Hand the start back

Reply where the seat asked with the top bead, its project and the matching command from *Start a separate steward*. The asking seat supplies its own checkout path. Give it the command that reads the hold too, from `references/effort-hold.md`, and ask it to run that right before the launch and to start nothing unless it prints `not held`. Leave the launch to that seat.

### Start a separate steward

Use the agent that the top bead's `effort_agent` metadata names, and Claude Code where it names none. Stop and report an agent that the launching host does not authorise or cannot run. Run the matching command once in the top bead's project. Keep the Codex prompt single-quoted.

For Codex run

```bash
sign-on --agent codex --as independent --role steward --cwd <project-checkout> --label <effort> \
  '$boatyard-steward <top-bead>'
```

For Claude Code run

```bash
sign-on --as independent --role steward --cwd <project-checkout> --label <effort> \
  "/boatyard:steward <top-bead>"
```

The steward's berth is independent of yours, so closing your seat leaves the steward running. `sign-on` prints the new berth's id. It births the seat in the project's main checkout, where the top bead's tracker and instructions are.

If `sign-on` fails, report its message and keep the same agent. Where the message says your seat is in no multiplexer, because no backend is named or your seat is in no pane, give the human the prompt from the matching command to start by hand, and say which project the top bead lives in. Where they are not at your seat, file it as an action where your host keeps their actions. Where your host names no such place, file nothing, because `tally` lists the effort as parked with ready work and gives its restart line. Where it opened a berth and then got stuck, its message names that berth, so pass the name on for the human to read and close.

**You do not close your own seat.** A seat with a standing role that musters an effort, whether it started the steward, handed the start back or waits for the go-ahead, has to outlive the preparation. Sign off, and whatever role you had before carries on.

## Sign off

Handing the effort to a steward ends the preparation. A seat that started a separate steward, or handed its start back, does not stay to watch it or to rework the graph, because the steward owns the effort from the moment it runs.

1. **Record the preparation** as your host asks of finished work, such as a journal entry: the effort, the top bead, the beads including foreign ones, the splits and edges you made, and the steward's berth or the seat you handed its start to.
2. **Say plainly that preparation is finished.** Name the top bead and the steward's berth, the seat you handed the start to, the go-ahead question the start waits on, or the hold and its reason. A seat that takes the effort over then loads the steward skill. A seat that already stewards an effort goes back to it. Any other seat stops.

If you could not start the steward and handed the human its line instead, still record and sign off. The graph is the preparation's deliverable, and only the start is left to the human.

## Boundaries

- **You prepare the effort and hand it over. You neither execute nor coordinate.** You never do an effort bead's work. A seat that takes the effort over coordinates it only once it has loaded the steward skill, and then as the steward.
- **Don't work around permission prompts.** If the simplest form of a command you need is denied, ask for it with the question dialog in your own berth.
