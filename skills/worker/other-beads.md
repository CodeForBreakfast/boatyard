# Beads beside your own

Read this at claim when your bead depends on small beads or your brief names several, and whenever the steward relays a change bead.

**Where your bead depends on small beads that you work together, you take them with it, and you never move between them.** Without a delivery formula you sit on your bead, and set each small bead `in_progress` as you start it. With direct delivery, close each once it is pushed. Where one pull request delivers them, each waits on its merge, as the skill's *Deliver* says.

**Where your brief names several beads, you take them all, and the first is your bead.** No bead covers them all, so you sit on yours and hold the others. Under a delivery formula, each of the others waits on the outcome step, with `bd dep add <other> <outcome-step>` once you have poured, as `through-a-formula.md` says. Without one, claim each of the others now and set your topic on it, so none reads ready and the steward knows whose it is:

```bash
bd update <other> --claim
bd update <other> --set-metadata working_topic=<channel>/<topic>
```

With direct delivery, release each once it is pushed, as the skill's *Claim* says, and then close it. Where one pull request delivers them, each waits on its merge.

**A change bead is not one of those beads.** The steward files one while you work, for a change it asks of you, and names it in a relay in your topic. Your bead depends on it, and so does the next gate of your delivery. Claim it and set your topic on it as soon as the relay reaches you, with the two commands above. Once the change is pushed, release it as the skill's *Claim* says and close it. Never make it wait on the outcome step or on your pull request's gate, because that would hold it open until after the merge it has to come before.

**Every bead you set `in_progress` or claimed is released when you let go**, whether a small bead your bead depends on or another bead your brief named. A stand-down and the wind-down in `finishing.md` both release each one the same way as the bead you sit on.
