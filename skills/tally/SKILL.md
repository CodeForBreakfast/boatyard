---
name: tally
description: Read-only roll-up of every boatyard effort across projects, and what each one needs from the human right now. Use when it is unclear which efforts are live or parked, such as "what are my stewards doing", "what is the boatyard up to", "which efforts need me" or "which efforts are ready to resume", or when several stewards are running and cannot be told apart.
---

# Tally

One screen that answers one question: **across every project, which efforts are open, and what does each need from the human right now?** This skill reads the trackers through `bdi`, and the berths seated on their beads through `berth`. It never posts or writes, and it never starts a steward.

## What an effort is

An effort is a top bead carrying `effort_slug` metadata, and everything that bead depends on, followed transitively across trackers. Parent links put nothing in an effort, so a child bead with a slug of its own is an effort of its own. Two beads in one project that share a slug are one effort, and the shorter id is its top bead. An effort bead that another effort depends on is part of that effort, and is not listed on its own.

An effort is open while its top bead is unfinished. Its steward is whoever holds a live claim on the top bead, because a steward claims it as it binds and the claim's lease stays live while the steward runs, on whichever machine. A seat that musters an effort it will steward claims the top bead as soon as that exists, so it counts as the steward while it prepares the effort.

## Steps

1. **List the efforts.** Run `efforts`, the script beside this file in the skill's base directory. It prints one JSON line per open effort:

   | Field | Holds |
   |---|---|
   | `project`, `top`, `slug` | Where the effort lives, its top bead, and its slug. `also` lists other beads sharing the slug. |
   | `steward` | The holder of the top bead's claim while its lease is live, or `null` where no live steward holds it. |
   | `ready` | How many beads in the effort are ready to work. A gate and a bead labelled `human` are not counted. |
   | `gates` | The open gates in the effort that are not labelled `human-move`, which wait on a merge or another outside event. |
   | `moves` | The open gates labelled `human-move` in the effort, whose next move is the human's, such as their merge of a pull request. Each comes with its id and title. |
   | `asks` | The open beads labelled `human` in the effort, each with its id and title. Each is a question, or an action only the human can take. |
   | `seats` | Each bead in the effort that names a berth in its `agent_pane`, with that berth's id. |
   | `hold` | The host's reason for holding the effort, or `null` where it is not held. An empty reason still means held. |
   | `restart` | The `sign-on` line that starts a steward on the top bead in its project's checkout, on the agent that the top bead's `effort_agent` metadata records: `codex` or `claude`. With no record it starts Claude Code. It is `null` where there is no line to run, as for a held effort or a record that names any other agent. |

   A project `bdi` could not read is named on stderr, so say its efforts are missing from the tally. An effort whose `effort_agent` names any other agent is named there too. The parked efforts that are ready to resume are the lines with no steward, a restart line and some ready work:

   ```bash
   <base directory>/efforts | jq -c 'select(.steward == null and .restart != null and .ready > 0)'
   ```
2. **Find the seats waiting in their berths.** A seat whose berth reads `blocked` is waiting on the human there, at a permission or at a startup gate its steward could not pass. Only the human can clear it, in that berth. A berth is still its bead's seat only while a yard holds its id with the right label. A worker's berth is labelled with the bead it sits on, and a steward's with the effort's slug:

   ```bash
   berths=$(for yard in $(berth yards); do berth list "$yard"; done | jq -s 'add // []')
   <base directory>/efforts | jq -c --argjson berths "$berths" '
     . as $e | {top, blocked: [.seats[] | . as $s
       | select(any($berths[]; .id == $s.berth and .agent_state == "blocked"
           and (.label == $s.id or ($s.id == $e.top and .label == $e.slug))))]}
     | select(.blocked != [])'
   ```

   Only this machine's yards answer, so say that a seat blocked on any other machine is missing.
3. **Roll up, the efforts that need the human first.** A held effort is only ever 🔴 or 🟣, and its line says that it is held, and why, whichever it is. Where it has a steward, the line also says that the steward is still running. Give no line to start it. Give one line per effort:
   - ⚫ **Parked with ready work.** No steward, and `ready` above zero. Give its `restart` line, or what stderr said where it has none.
   - 🔴 **Waiting on you.** It has an open question or action, a move of yours on a gate, or a seat blocked in its berth.
   - 🟣 **Held by its host.** `hold` is not `null`, and nothing in the effort waits on the human.
   - 🟡 **Waiting on a merge.** No ready work, and open gates. These gates wait on someone other than the human, such as a seat's merge or a check.
   - 🟢 **Running clean.** A steward, and none of the above.
   - ⚪ **Parked with nothing ready.** No steward, and nothing to start one for yet. It waits on a date, a status of `blocked`, or work in another effort.

## Output

A compact list, most urgent first:

```
⚫ ex-8w3 · shipwright/mast-step     · parked, 3 ready: sign-on --as independent --role steward --cwd '/srv/yard/shipwright' --label 'mast-step' '/boatyard:steward ex-8w3'
🔴 ex-4k2 · shipwright/hull-survey   · waiting on you: choose the survey window
🔴 ex-9q7 · chandlery/stock-sync     · waiting on you: ex-9q7.4, which supplier feed to trust
🔴 ex-5h8 · shipwright/sail-loft     · waiting on you: berth b7 is blocked, the seat on ex-5h8.3
🔴 ex-6p2 · shipwright/deck-plan     · waiting on you: ex-6p2.2, merge the pull request for the deck plan
🔴 ex-1t4 · shipwright/keel-bolts    · waiting on you: ex-1t4.1, which bolt grade. Held: the slipway is booked until Friday
🟣 ex-8f6 · chandlery/rope-order     · held: the budget opens in March
🟣 ex-2n9 · shipwright/tiller-fit    · held: the slipway is booked until Friday, steward still running
🟡 ex-3m1 · shipwright/rigging-rules · waiting on 2 merges
🟢 ex-7d5 · chandlery/price-feed     · running clean
⚪ ex-2c6 · chandlery/winter-refit   · parked, nothing ready
```

Keep each to one line: the top bead's id, the project and slug, and what the effort needs. Name a bead in `asks` or a gate in `moves` by its id and title, and a blocked seat by its berth and the bead it sits on. Where an effort has several asks and moves, give the count and name one. The human reads this to decide where to spend attention, then opens the bead or the berth, or runs the restart line.

## Caveats

- **"Running clean" means no open ask and nothing parked. It is not proof of progress.** An effort can still have a pull request in review with nobody on it. Where liveness matters, judge it by recent work product, such as a post, a commit or a bead update. Never judge it by commy's presence, which can report a live seat as offline.
- **The steward check reads only the claim on the top bead.** A steward hands its claim back while a worker checks the evidence for the effort's outcome, so for that short while the effort reads as parked with nothing ready.
- **A waiting merge is usually healthy rather than stalled.** A day is the mechanism working, and a fortnight means the review it waits on has been forgotten. The gate's bead says how long it has waited.

## When not to use it

- To check a single effort you already know, read its tree in `bdi` directly.
- For detail about the workers within one effort, read that effort's working topics. That is the steward's job, not this roll-up's.
