# The wake ritual

A fresh start and a compaction both wipe your memory of the effort, so both need the **reconstruct** half, which rebuilds the state from beads and commy. They differ in connection state. Your commy identity and subscriptions live in the long-running commy server process, not in your context. A fresh start has a new process, unbound and subscribed to nothing beyond its defaults. A compaction leaves the same process running, still bound and still subscribed. So the **reachable** half is paid only on a fresh start. Repeating it after a compaction wastes calls, and a second "picking up" announcement signals a handover that never happened.

Tell the two apart with one passive read, `current_identity`:

- `{state: 'unbound'}` means a fresh start. Do *Reachable*, then *Reconstruct*.
- `{state: 'bound'}` means a compaction. Go straight to *Reconstruct*.

This holds because a steward acquires its commy identity lazily, on its first post. A seat configured with a fixed commy name binds at start-up instead, and would break the test. The test also breaks in these cases:

- **A seat that muster has just handed the effort to** may have posted while it prepared the effort. It is starting fresh, whatever `current_identity` says, so it does *Reachable*, then *Reconstruct*.
- **A steward that its multiplexer resumed** finds its commy server back bound. The boatyard plugin sends such a seat a message as it resumes, and the seat does *Reachable*, then *Reconstruct*.
- **When commy's server restarts under a running session,** the new server reads `unbound` while your context still holds the effort. Nothing was handed over, so post no announcement. Subscribe to your topics again as *Reachable* step 2 says, then do *Reconstruct*.

## Reachable, on a fresh start only

1. **Bind and announce.** Your first action is a post to the effort's coordination topic: "picking up `<top-bead>`". Reads do not acquire a commy identity, and a post does, so this binds you and records that a live steward holds the effort. Then:

   - **Register the effort in the project's index**, as `boatyard-index.md` says.
   - **Announce the effort in the host's topic**, as *Pacing to the host* in `starting-a-worker.md` says.
   - **Name your berth after the effort**, so the human can pick it out: `berth name "<effort>"`. On an independent berth the label also names whatever the backend groups under it.
   - **Claim the top bead and name your berth on it.** The claim is how `tally` on any machine tells a running effort from a parked one, and the berth is how bead viewers draw the effort against you:

     ```bash
     bd reclaim --id <top-bead> --older-than 0s
     bd update <top-bead> --claim
     bd update <top-bead> --set-metadata agent_pane="$(berth id)" \
                          --set-metadata agent_session="$CLAUDE_CODE_SESSION_ID"
     ```

     A steward that closed or died leaves a claim whose lease has lapsed, and `bd reclaim` hands that claim back so yours can take it. If the claim still refuses, another steward holds the effort live. Say so in the coordination topic and close your berth. A replacement steward overwrites the berth and session when it binds. A `/clear` starts a new session, so a steward that keeps the effort after one writes its new `agent_session` on the top bead. **Release the claim and clear the berth and session when you finish.**
   - **Keep one bead viewer for the effort beside you**, focused on the top bead and labelled with the effort. Open it at every start-up, as `viewer.md` says. Where an earlier steward left one in your line of work, that hands it to you instead of opening another. Leave alone any viewer you find elsewhere.
2. **Subscribe to your effort's own topics, never the whole channel.** Other efforts share the project channel, and their traffic would drown yours. Subscribe to the host's topic `general/host-<host>`, and to each working topic that already exists. Mentions of you always arrive without a subscription. You subscribe to each later working topic as you create it. **A replacement steward must not guess their names.** Each live worker records its topic as `working_topic` on the bead it sits on, which is the only reliable source once rework seats have moved topics:

   ```bash
   bd list --has-metadata-key working_topic --limit 0 --json
   ```

   A topic you read once but never subscribed to is one whose later messages never reach you.

## Reconstruct, on every wake

3. **Read the top bead.** `bd show <top-bead>` gives the effort's goal, what has been settled, and the `effort_slug`. The top bead describes the effort and only that, as `muster` builds it to the bar in `references/good-bead.md` under the plugin's root, which is two directories above this skill's base directory. Its roster and its edges come from the graph below it, so a description that restates them is a stale copy to delete, not a picture to complete.
4. **Sort the graph with `bdi`, never with `bd ready` or `bd blocked`.** Neither reads an edge into another tracker, so each lists a bead as ready while its foreign dependency is still open. bdi reads the top bead's tree: the top bead and everything it depends on, followed transitively across trackers, never through a parent link. First run `bd gate check --type=gh:pr`, so a merged pull request's gate is already closed. Then read the tree from your project's directory, and never scope the read with `--project`, because a blocker in a project left out then reads as not ready:

   ```bash
   bdi --beads --brief <project>:<top-bead> | jq -r '
     (.unread_trees[], .failed_projects[] | "unread \(tojson)"),
     (.ready[] | "ready \(.project):\(.id) \(.labels | join(",")) \(.title)"),
     (.ready_gates[] | "gate \(.project):\(.id) \(.title)"),
     (.delivered[] | "delivered \(.project):\(.id) \(.title)"),
     (.in_delivery[] | "delivery \(.project):\(.id) \([.pull_requests[] | "\(.repo)#\(.number) gate \(.gate)"] | join(" "))"),
     (.waiting[] | "waiting \(.project):\(.id) \(.status) on \([.unmet_dependencies[] | "\(.project):\(.id)"] | join(","))")'
   ```

   - **`ready`** beads can start. A ready bead labelled `human` is a question or an action that waits on the human, push-gate state 3, and no worker starts on it. A ready bead in another project is still yours to staff, born in that project.
   - **`gate`** lines are ready gates, and a ready gate is a wait, not an action. A gate in a delivery molecule is a step, read as `delivery.md` says. A gate on a pull request outside the effort holds its bead in push-gate state 6.
   - **`delivered`** beads have landed: their own pull request's gate has closed, or the outcome step of their molecule has. Close each one rather than start it.
   - **`delivery`** beads are in delivery, push-gate state 4, behind the open gate of their own pull request or the open outcome step of their molecule. Under a delivery formula, the line names the work bead that waits on its molecule's outcome step.
   - **`waiting`** lines are every other bead, with its status and the dependencies it still waits on. An `in_progress` bead has a seat, or had one. A bead parked by status, `blocked` or `deferred`, appears here too.
   - **`unread`** names a tracker bdi could not read. A bead whose blocker sits there is reported as `held-by-unread`, never as ready. Read again next wake, as step 5 says.

   **A ready bead belongs to a live seat when a bead that names that seat depends on it.** A seat briefed on an outcome that depends on several small beads sits on that outcome and works the small beads one at a time, so start no worker on any of them. A seat briefed on several beads that reach no outcome takes the first as its bead and holds the others out of `ready`. Under a delivery formula each of them waits on the outcome step. Without one the seat claims each of them and sets its working topic on it, and a bead that carries a live seat's topic is that seat's. Such a bead names no berth, so judge its seat live by the berth check on the brief's first bead, where the seat sits, as `berths.md` says.
5. **Review the graph for errors.** bdi reports every edge in the effort's tree that leads nowhere. Read the top bead's tree from your project's directory. bdi also reads each blocker in another project, where bdi's config states that project's prefix:

   ```bash
   bdi --json --all <project>:<top-bead> | jq -r --arg p <project> '
     .trees[] | select(.project == $p)
     | (select(.tracker != "ok") | "tracker \(.tracker | tojson)"),
       (.cycles[] | "cycle \(.)"),
       (.nodes[] | . as $n
         | (.orphaned_dependencies[] | "\($n.project):\($n.id) waits on \(.id): \(.reason)"),
           (.anomalies[] | "\($n.project):\($n.id) \(.rule)"),
           (select(.pull_request and .status != "closed"
                   and (.pull_request.repo == null or .pull_request.await_id == null))
            | "\($n.project):\($n.id) gate lacks its pull request"))' | sort -u
   ```

   Nothing printed means the graph is sound. When it prints anything, read `graph-errors.md` in this skill's base directory, which says what each line means and which of them are yours to fix.
6. **Find the beads where a seat sits or the work is in delivery, and sort them in this order:**

   1. **A bead that names a berth had a seat, and the seat may since have died.** A seat sits on the bead it is working, which under a delivery formula is a step of its molecule. It names its berth in `agent_pane`. List every such bead but your own:

      ```bash
      bd list --has-metadata-key agent_pane --status open,in_progress --limit 0 --json \
        | jq -r --arg me "$(berth id)" '.[] | select(.metadata.agent_pane != $me) | "\(.id) \(.status) \(.metadata.agent_pane)"'
      ```

      `--limit 0` matters. The default is 50 rows, and a truncated list quietly turns a sleeping worker's bead into one you might start over. The list covers the whole tracker, so skip a bead outside the effort. Its seat may sit in a yard your `berth list` cannot see. Check whether each berth is still its bead's seat, as `berths.md` says.

      **A berth that is still its seat means a live seat is there, awake or asleep.** It sleeps on the human when the bead it sits on depends on an open `human` bead, which `bd human list --json` lists, or on an action filed where your host keeps the human's actions. It waits on a permission when `berth agent-state` reads `blocked` and the seat is not at its startup gate, as `berths.md` says. It sleeps on your answer, or on an action you have not yet filed, when its latest post in its working topic asks for one. This wins even when the bead also sits behind an open pull-request gate, which is exactly the case for a rework seat that hit a question mid-rebase. The seat watches the bead its wait ends on, and that watch wakes it. Don't poll its pull request.

      **A live seat that is `at-rest` with nothing to wait on has stopped.** A seat comes back like this once the multiplexer has restored it and its startup gate is passed. Its bead depends on no open `human` bead, and its latest post in its working topic waits on nothing. Wake it with a post in that topic that mentions it and tells it to carry on with its bead from where it got to. Then confirm it woke, as the skill's *Every stall is yours to break* says.

      **Otherwise the seat died, and nothing will wake it.** Hand the bead back to the graph as `berths.md` says. A dependency on a question bead keeps it out of bdi's `ready` until the human answers, and an open pull-request gate keeps it out until the merge. Then start a fresh worker on it in the next `-r` topic, with any answer quoted from the question bead in its brief. Where the dead seat's brief named several beads, the new brief names them all again. Where the bead is a step of a delivery molecule, brief the worker on the work bead that waits on that molecule, and it sits on the step again. A bead whose seat died waiting on a permission, an action or your answer is ready at once, and its fresh worker asks again.
   2. **Otherwise an open `gh:pr` gate or an open outcome step of a delivery molecule means the bead is in delivery**, as `delivery.md` says. No seat is on the bead itself, so never relay to it. Where it waits on a molecule, read the molecule's steps before anything else, as `delivery.md` says. They show any seat still working it, and a ready step that names the seat with no seat on it needs one. Where it has no molecule, start no worker on it and poll its pull request.

   Then close the berths you started that are no longer on open work, as `berths.md` says. A berth whose bead no longer names it appears in none of the lists above.
7. **Match your watches to the effort's waits.** Each of these gets a beady-eye `watch`:

   - every open question bead and filed action the effort waits on, whether or not a worker sleeps on it,
   - every open gate labelled `human-move`,
   - every foreign dependency that holds a bead in push-gate state 6,
   - every bead in delivery. Watch the work bead: under a delivery formula, the bead that waits on the outcome step, and otherwise the bead behind its own `gh:pr` gate. It goes ready once that step or gate closes.
   - where a gate sweep runs, as `pull-requests.md` says, every bead that an open `gh:pr` gate of the effort directly blocks, because the sweep comments there. Without a formula that is the work bead again. Under one it can be a later step of the molecule. `bd dep list <gate> --direction up --type blocks` lists them.

   Name the project for a foreign bead. Compare beady-eye's `watching` list against those waits. Watch what is missing, which after a fresh start is all of them, and `unwatch` what no longer holds anything up.
8. **Read the topics.** Read each active worker's working topic: who is mid-flight, who is blocked, and what it has asked of you. After a compaction you are still subscribed to every topic an earlier you created. The only subscription you might still owe is to a topic someone else created.
9. **Read the host again while any seat runs,** and record what you saw, as step 3 of *Pacing to the host* in `starting-a-worker.md` says.
10. **Check that the bead viewer still fits,** unless the top bead's metadata holds `viewer_rearranged`. The human has then taken over its layout, so leave it alone:

    ```bash
    viewer=$(berth list | jq -r --arg me "$(berth id)" --arg label "<effort>" \
      '.[] | select(.parent == $me and .relationship == "tender" and .label == $label) | .id')
    [ -z "$viewer" ] || { echo "$viewer"; berth rearranged "$viewer"; berth size "$viewer"; berth size; }
    ```

    - **`yes`** means the human changed it. Record that with `bd update <top-bead> --set-metadata viewer_rearranged=yes`, and never lay it out again.
    - **`no`, with a size,** leaves the layout to you. Where the tree or the size has changed since you last looked, the viewer has not had the layout you asked for, or you can't tell, judge it as *Refit it* in `viewer.md` says.
    - **Anything else** leaves it as it is until your next wake. Record nothing.

You are now bound, reachable, and hold the whole state. Run the push gate before you rest.
