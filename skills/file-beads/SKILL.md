---
name: file-beads
description: Files beads for engineering work, one per outcome, sets what each one depends on, and checks them before anyone picks them up. It starts none of the work. Use whenever you are about to file, split or rewrite beads, from one small bug to a large piece of work, such as when asked to write work up as beads, raise issues in a beads tracker or break work down. Use it too to review a bead that someone else filed, before a seat takes it. Not for doing the work, nor for filing a question for the human, an action for them or a gate.
argument-hint: <the work, or the beads that hold it>
---

# File beads

You take a body of work and leave it as outcome beads that meet the bar, wired to the outcomes they need and reviewed. The work may be a request in conversation, a document, beads that already exist, or a mix of them.

**Filing is not building.** Filing needs no go-ahead, and it ends once the beads are reviewed. Do none of the work, and start no seat for it.

**The bar a good bead meets is written in `references/good-bead.md` under the plugin's root,** which is two directories above this skill's base directory. Read it before you file anything. An effort is a top bead that a steward drives, with everything that bead depends on. The bar marks the rules that only an effort can meet, and they apply only where your beads belong to one.

**Say what you do as you do it:** beads filed, splits made, edges added, slices agreed. The human interrupts if something looks wrong, so don't stop to wait for approval.

## You write only your own tracker

Never run `bd` against another project's tracker, not even to read it. Two things follow:

1. **Work in another project enters your graph as a dependency on its home-project bead.** `bd dep add <local-bead> <foreign-id>` is written in your tracker, on the local bead that waits for the foreign work. No local bead stands in for it, because a stand-in reads as ready whether or not the foreign work can start. Readiness is read through `bdi`, because `bd ready` does not follow an edge into another tracker.
2. **Another project's tracker work goes through that project's channel, over commy.** You post there, and whoever answers for that project finds, creates and wires the beads in its tracker and reports their ids back to you.

## Find the outcomes

**Start from the outcomes the work names.** Each is one bead. Search the tracker first, and use a bead that already states the outcome rather than file a second. Hold each existing bead in the work to the bar as well. Split one whose title or definition of done holds several outcomes, and flesh out one that is too thin to brief.

**Don't break a single outcome into parts, however big it is.** Where the work names one outcome, file one bead. The worker that takes it splits it at pickup, because the seams show in the code.

**Then work out what the outcomes are for.** Where the work serves a goal, ask what has to be true for the goal to be true, and then what each of those needs, until you reach the outcomes the work names. The answers in between are the intermediate outcomes. Adopt a bead that already states one, and file one where none does. Work that arrives as a flat list gets the same treatment. An effort always has a goal, which is its top bead. A few beads with no effort behind them mostly need no intermediate outcome.

**Stop when you reach an outcome the work names.** Intermediate outcomes sit above the named ones, between them and the goal. Splitting a named outcome would go below it, and that is the worker's to do.

**An outcome that a named one waits for is not a part of it.** Another project's work, a release, a deployment and an answer from the human are each a bead of their own where the bar asks for one, whether or not the work names them.

## Agree other projects' slices over commy

Where nothing belongs to another project, go straight to wiring.

For each other project the work touches, hold a working session in that project's channel with whoever answers there. They know that tracker and that domain, so lean on them. The session produces wired beads that meet the bar and that both sides agree on.

1. **Post the slice's context** in that project's channel, in a topic named for the work: what the work is, and which slice that project owns.
2. **Find or create the beads.** Some slices already have beads and some don't. Work with them to find the beads that cover the slice, or to create new ones, and take their lead on how to decompose the slice, where its edges sit, and whether something already covers it.
3. **Get the slice ready for a worker.** Its beads must meet the bar for each bead, and the slice must be **wired inside its home tracker so that one worker can drive it to done without an unwired stall**. Ask them to review the beads with this skill and record it, because only a seat in that project writes its tracker.
4. **Collect the ids and the ready state** they report, and check that `bead-reviewed <project>:<id>...` reads each bead as reviewed.
5. **Wire it in** with `bd dep add` from the bead that waits for it to the foreign id they reported.

Where nobody answers in that project's channel, reach the project as your host asks. A project that still does not answer, or pushes back on how the work is split or whether it can be done, is a blocker to raise with the human. Don't cover it with an edge to work nobody agreed to.

## Wire the beads

Wire each bead to the outcomes it needs with `bd dep add <waiting-bead> <needed-bead>`, for the reasons the bar allows and no others.

**Where the beads join a graph that already exists, hang each off the outcome it serves.** That is the intermediate outcome that needs it. It is an effort's top bead only where the new bead is an outcome of the effort in its own right. Where no bead states the outcome it serves, that outcome is missing too, so file it, hang it where it belongs, and hang the new bead off it.

**A blocker you raise with the human goes on a question bead** that the held bead depends on. Watch it with beady-eye while your seat runs, unless a steward will. Where your seat stops first, hand the watch to whoever your host names.

`bd dep cycles` returns nothing once the wiring is right.

## Review the beads

No bead goes to a seat before this review. It covers every bead you filed or rewrote, and any bead you were asked to review, whoever filed it.

**First take the fingerprint of each bead's text,** before you or a subagent reads it. Another seat can edit a bead while you review it, and the fingerprint says which text the review read:

```bash
bead-reviewed --fingerprint <id>...
```

How much review a bead gets depends on the graph:

- **A single bead with no dependencies, which no other bead waits on, gets a self-check.** Read it back with `bd show`, take the bar's rules for each bead one at a time, and fix what fails. Start no subagent for it.
- **Anything larger gets one throwaway subagent,** and so does a single bead with an edge in either direction.

Give the subagent the bar's full path, the id of each bead under review, and the id of each bead at the other end of its edges. Say whether the beads belong to an effort, and name its top bead where they do. Its brief is to change nothing and to report:

- every breach of the bar in those beads and edges, missing blockers and unwired work in other projects included
- each bead that others hang off and that holds no check of its own, which is one where nothing would be lost if its dependents were wired straight to its dependencies
- each edge for which it cannot say what the waiting bead's work or evidence takes from the other bead.

Keep only its verdict, and fix what it finds. The review is your own quality check, not a gate on the human. Where your seat may not start subagents, give every bead and edge the self-check instead, and say so when you report.

## Record the review

Once a bead has nothing left to fix, record that its text passed, with the fingerprint you took:

```bash
bead-reviewed --record <id>=<fingerprint>...
```

- **Where you edited a bead to fix a finding,** take a new fingerprint after the edit. Then read the bead back, check that it says what you meant and nothing else changed, and record the new fingerprint.
- **Where the command refuses because the text has changed,** someone else edited the bead during your review. Review the text as it is now.
- **Record only beads that hold work.** A question, an action for the human, a gate and a step poured from a formula get no review and no record.
- **Never record another project's bead.** A seat in that project does.

The record covers the title, description, design and acceptance criteria. It stops counting as soon as any of them changes, so a bead you edit later needs the review and the record again. Edges, notes, labels and status can change freely.

## Finish

Where another skill sent you here, go back to it. Otherwise tell whoever asked which beads hold the work, what each waits on, and which review they had. Then stop, because starting the work is a separate decision.
