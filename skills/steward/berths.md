# Watching the berths you started

- **What ties a seat to its work** is the `agent_pane` and `agent_session` on the bead the seat sits on. That is the bead you briefed it on, the first where you briefed several, or under a delivery formula the step of that bead's molecule it is working. `sign-on` labels the berth with the bead you brief, the worker names its berth after each bead it moves to, and you set neither yourself.
- **`berth agent-state <id>` reads `blocked` when a worker is waiting at a permission prompt, or at its startup gate.** `berth read <id>` shows which. Only the human can clear a permission, as `human-actions.md` says. A seat stops at its startup gate when the multiplexer restores it, and your host may pass that gate itself. Leave Codex dialogs to the human. Where a Claude Code seat is still at its startup gate when you look, pass it with `sign-on --pass-gate <id>`. If the seat is still at its gate afterwards, it needs the human in its berth, as a permission does.
- **A bead names a berth only while that berth is its seat.** A seat that dies before it finishes leaves its berth on its bead, and a berth id is reused once its berth closes. A stale `agent_pane` then joins the bead to whatever seat takes the id next. The berth is still the bead's seat only while `berth list` holds its id, labelled with the bead's id, with an agent in it. A berth whose agent has exited to its shell is still open, but it holds no agent, so its seat is dead:

  ```bash
  berth list | jq --arg id <berth> --arg bead <bead> \
    'any(.[]; .id == $id and .label == $bead and .agent_state != null)'
  ```

  When that prints `false`, and whenever you close a berth yourself, clear the bead in the same step. A seat briefed on several beads without a delivery formula also claimed each of the others and set its topic on it. Before you clear the bead, list those by the topic it carries, and release each of them as below:

  ```bash
  bd list --metadata-field working_topic=<channel>/<topic> --status open,in_progress --limit 0 --json | jq -r '.[].id'
  ```

  A bead left `in_progress` is also released from its dead seat's claim, because a claimed bead with no seat reads as a live worker and refuses every other seat's claim and close:

  ```bash
  bd update <bead> --unset-metadata agent_pane --unset-metadata agent_session \
                 --unset-metadata working_topic
  bd unclaim <bead> --if-assignee "<worker>"    # only a bead left in_progress
  ```

  `<worker>` is the dead seat's own name, the sender of its posts in its working topic. `bd unclaim` releases only an `in_progress` bead, and leaves it `open`. Where another seat now holds the bead, it changes nothing and names the holder, so leave that claim alone.

  Only a bead in your own tracker is yours to clear. For a seat born in another project, post the bead and its berth in that project's channel.
- **Clean up the berths you started at every wake.** On the success path a finished worker posts its sign-off, reacts `wave` to its brief, and closes its own berth. A worker that stops short of that leaves its berth open, and so does a seat that never took up its brief. The beads cannot find either berth, because its bead no longer names it or never did. So walk the berths themselves. Yours are the worker berths whose parent is your own berth:

  ```bash
  berth list | jq -r --arg me "$(berth id)" \
    '.[] | select(.parent == $me and .relationship == "worker") | "\(.id) \(.agent_state // "none") \(.label)"'
  ```

  A berth's label is the bead its seat sits on. Read that bead with `bd show`, and close the berth with `berth close <id>` when any of these holds:

  - **The bead is closed.**
  - **The berth holds no agent.** Its agent has exited to the shell, so the seat is dead whatever its bead says. `sign-on` returns only once the agent has shown, so a seat you started is never caught still starting.
  - **The bead does not name the berth in `agent_pane`, and the berth's agent reads `at-rest`.** The worker let the bead go and stopped, or the seat never claimed it. A seat moving to its next bead reads `active`, so it is left alone.

  Then clear the bead as the bullet above says. A seat whose latest post in its working topic waits on you, such as for a missing brief or a refused claim, is asleep on you, so answer it instead. A label your tracker does not hold belongs to a seat born in another project, so leave that berth alone.

  **Never close the berth of a sleeping worker.** Its bead still names its berth, so the clean-up never reaches it, and step 6 of `waking.md` says how to tell one. That worker is asleep on purpose, waiting for you to wake it. The exception is a worker you have confirmed dark: you relayed, and it never acknowledged by its checkpoint. Close its berth and hand its bead back as step 6 of `waking.md` says for a seat that died.
- **Use `berth read` only to diagnose a stalled worker.** Read a worker's progress from its topic, and relay by posting there, as the skill's *Boundaries* says.
