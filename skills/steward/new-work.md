# Filing new work

Work you discover mid-effort, such as a follow-up a worker raises or a dependency you missed, is durable state. It goes into a bead **before** you act on it, because a strand that is not in the graph is invisible to a restarted you, and invisible work never gets pushed.

## Track discovered work

1. **Open the bead in its home project**, the tracker that owns the work. Your own effort's sub-work is a bead in your project. Where that project has already filed the work, use its bead rather than file a second.
2. **Hang it off the outcome it serves.** Wire it with `bd dep add <waiting-bead> <id>` on the intermediate outcome that needs it, as the bar's rule on intermediate outcomes says. It goes on the top bead only where it is an outcome of the effort in its own right. Where no bead in the graph states the outcome it serves, that outcome is missing too, so file it, hang it where it belongs, and hang the new work off it. Wire a foreign bead by its home-project id. The edge is stored in your tracker, so it is your write. No local bead stands in for the foreign one: a stand-in reads as ready whether or not the foreign work can start. Where the bead needs a pull request from outside the effort, or merely has to land later, wire it as `delivery.md` says.
3. **Hold it to the bar before any seat takes it.** Judge the bead and the edges you wired for it against `references/good-bead.md` under the plugin's root, two directories above this skill's base directory. Then give one throwaway subagent the bar's full path and the ids of the bead and of each bead at the other end of its edges. Its brief is to hunt for every breach of the bar in that bead and those edges, missing blockers included. Keep only its verdict, and fix what it finds. A bead you rewrite gets the same, whether you split it or edit its description.

Then push the home-project bead onto a seat born in that project.

**A bug goes where your host's instructions say,** whoever mentions it.

## A change you ask of a live worker

**A change you ask of a live worker is new work, wherever it comes from.** It may be a review point that the human or one of your own seats made on the worker's pull request, a correction you make after reading its work, or an instruction the human types in your berth.

1. **File it as a bead before you relay it,** hold it to the bar, and make the worker's bead depend on it, as above. The worker's bead is the one its brief names, never a step of its molecule. Each change that is an outcome of its own gets its own bead.
2. **Make the next gate in the worker's delivery depend on it too,** with `bd dep add <gate> <new-bead>`, because the change must land before that gate. Under a delivery formula that gate is the earliest gate of the worker's molecule that is still open. Without one, it is the gate on the worker's pull request, once there is one. The new bead waits on nothing in the molecule, so no gate reads ready while a change it needs is open.
3. **Relay it in the worker's topic,** name the bead, and mention the worker. The worker claims the bead on the relay and closes it once the change is pushed.

Where the changes are sizeable, stand the seat down and start a fresh one on them instead.

## A round of review

**This section takes only a review that the human or your own seats wrote, or a change the human has taken up from anyone else's.** `references/review-text.md` says how to tell the author, and how to report a review by anyone else.

**The graph holds every move a pull request still needs, one bead per move.** A bead is one piece of work, never a back-and-forth. When a review asks for changes, each answer the author owes is new work, filed as above, whether or not a seat is still on the pull request. An answer owed by someone other than a seat is a bead that names them. The reviewer's next approval is a bead of its own, a gate that waits on each answer. The gate that step 2 of *A change you ask of a live worker* names waits on the approval in place of the answers, so the merge waits on the approval:

```bash
a=$(bd gate create --type=human --blocks <gate> --json \
      --title "<reviewer> has approved the changes their review of <bead> asked for" | jq -r .id)
bd dep add "$a" <answer>
bd dep remove <gate> <answer>    # only where you already wired it
```

Where the reviewer is the human, mark the approval gate as your host's rule marks a wait on them. Where your host gives no such rule, the gate's next move is theirs, so it carries `human-move`. Resolve it with `bd gate resolve` once the reviewer approves, which for your own review is when you pass the pull request. A further round of review takes new beads. The reviewer's new review is the move the open approval gate held, so resolve that gate, then file the new round's answers and a fresh approval.
