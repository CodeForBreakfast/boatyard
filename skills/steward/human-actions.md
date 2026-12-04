# The human's actions and a worker's permission

## The human's actions go on beads

An action is something only the human can do, such as supplying a credential, triggering a deploy or flipping a switch. A question is not an action, and goes on a question bead. A review or merge of a pull request is not one either, as `delivery.md` says.

- **File each action on its own bead, and make the waiting bead depend on it.** Where your host files the human's actions in a tracker of its own, file it there. Where your host names no such place, file it in the effort's own tracker, the top bead's, labelled `human`. That label puts it in the human's queue beside the questions, keeps it out of the work you staff, and shows it in `tally`. The human answers the bead to say the action is done.
- **Take each action from the worker's topic where it was posted.** Workers post their actions there and file none. **An action already in the human's queue is not filed again.** Another project may have wired it, such as a pending-switch bead, so make the waiting bead depend on that bead instead.
- **Word it so the human can act on it cold.** Its title says what to do. Its description says why, what waits on it, and how to do it.
- **Watch it, and name it to any worker that waits on it,** in that worker's topic with a mention, so the worker watches it too.
- **Keep it current.** Close an action the effort no longer needs, with the reason, so the queue never shows a stale ask.
- **Reach the human sooner than their queue only where your host's rule names a way,** such as for an outage. Commy is not a way, because it carries only traffic between agents.
- **Put an action to the human in your berth only while they are typing to you, and only if they can take it there and then.** A question they leave unanswered there goes on a bead. Write any answer they give you there onto its bead in their words. An instruction they give you there for a worker goes on a bead first, as `new-work.md` says.

## A worker's permission waits in its own berth

A permission is the one ask that never goes on a bead. A worker whose permission mode refused a command it needs asks for it with the question dialog in its own berth and waits there. The dialog carries nothing else. A worker stopped at an approval prompt is already waiting. Either way `berth agent-state` reads `blocked`, and the worker's berth id is the `agent_pane` on the bead it sits on.

The human approves in that berth and names the action, or runs the command there themselves. An approval they give anywhere else never reaches the worker, because a permission classifier judges a command by the conversation of the seat that runs it. So don't relay an approval they give you, and don't file a question bead for it.

**Where your host carries a blocked berth to the human itself, don't relay the permission,** because your relay would be a second copy of the host's ask. Where your host names no such route, `tally` lists the blocked berth, and you tell the human which worker is blocked only while they are typing to you. A bead that points at the berth would go stale the moment the human approves, so file none.
