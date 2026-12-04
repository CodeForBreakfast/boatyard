# Finishing a seat

Read this when the steward posts `brief complete` or `stand down` in your topic.

## On `stand down: <why>`

Record where you got to on your bead, hand back the bead you sit on, and close your seat, without claiming the deliverable is done:

```bash
bd update <bead> --unset-metadata working_topic --unset-metadata agent_pane \
                 --unset-metadata agent_session
bd unclaim <bead>
```

Run the same on each other bead you set `in_progress` or claimed, whether a small bead your bead depends on or another bead your brief named. The release is what hands the bead back. A bead left `in_progress` with no seat behind it reads to the steward as a live worker, so nobody ever picks it up again.

Then follow steps 2, 3, 5 and 6 below, and close no bead. In place of step 4, post to your working topic where you got to and that you are standing down, then react `wave` to the brief. A stand-down ends your seat, so step 6 closes your berth.

## On `brief complete`

Wind the seat down in this order. The steward can reclaim your berth the moment it sees your sign-off, so steps 4 to 6 go in one response.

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
