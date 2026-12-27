# Heavy jobs

A heavy job is a build, a full test suite, a flake check, or anything else that keeps several cores busy or takes several gigabytes. Every seat on a host shares its processors and memory, so **run one heavy job at a time in your seat, and start each one in a slot that the whole host shares, once the host has the memory and the idle CPU for it.**

## Read the host

On Linux, the first command prints the percentage of CPU that was idle over five seconds. The `available` column of the second is the memory available, in GiB:

```bash
vmstat 5 2 | tail -1 | awk '{print $15}'
free -g
```

On macOS, one command prints both:

```bash
mac-has-room
```

**Never judge by the load average.** It counts processes that are waiting as well as those that are running, so it can sit above the core count while much of the CPU is idle.

## Start it in a slot

**Start every heavy job with `heavy-slot`. Say how much memory it needs with `--memory`, and test the CPU with `--when`.** Every seat on the host shares a few slots, whatever project it works in. `heavy-slot` waits for a slot, for the memory and for the test to pass, then runs the job. You have nothing to free afterwards. On Linux:

```bash
heavy-slot --memory <GiB> --when 'vmstat 5 2 | awk "END {exit \$15 < 25}"' <command>
```

On macOS:

```bash
heavy-slot --memory <GiB> --when 'mac-has-room 0' <command>
```

The test passes when at least 25% of the CPU is idle.

**`--memory` takes the job's peak in GiB,** such as `6` or `0.5`, for all the processes it runs together. The host keeps that much for the job until it ends, so no other heavy job is promised it.

- **State the peak alone.** `heavy-slot` leaves an eighth of the host's memory free by itself, so add no margin for the host.
- **Leave the option out where you don't know the peak.** The job then counts as 8 GiB, or as half the host's memory where that is less. State more where you expect it to take more, because too low a figure can run the host out of memory.
- **A job too big for the host is refused at once.** Make it smaller, such as with fewer parallel builds, or run it on a bigger host.

**Run it in the background,** because the wait can be longer than your tools let a command run. `heavy-slot --list` shows which jobs run, what the others wait for and the memory a new job could have now. Do your light work in the meantime, such as reading, editing or running a single test, because it needs no slot and no test. If the wait will carry you past your checkpoint, post what the job waits for and a new checkpoint.

**A job that must have the host to itself,** such as a timing run, takes every slot with `heavy-slot --alone`.
