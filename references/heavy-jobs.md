# Heavy jobs

A heavy job is a build, a full test suite, a flake check, or anything else that keeps several cores busy or takes several gigabytes. Every seat on a host shares its processors and memory, so **run one heavy job at a time in your seat, and start each one in a slot that the whole host shares, once the host has room for it.**

## Read the host

On Linux, the first command prints the percentage of CPU that was idle over five seconds. The `available` column of the second is the memory available, in GiB:

```bash
vmstat 5 2 | tail -1 | awk '{print $15}'
free -g
```

On macOS, the last `CPU usage` line gives the idle CPU over five seconds, and the second command prints the memory available, in GiB:

```bash
top -l 2 -s 5 -n 0 | grep 'CPU usage'
vm_stat | awk '/page size/ {size = $8} /^(Pages free|Pages purgeable|File-backed pages)/ {pages += $NF} END {print int(pages * size / 2^30)}'
```

**Never judge by the load average.** It counts processes that are waiting as well as those that are running, so it can sit above the core count while much of the CPU is idle.

## Start it in a slot

**Start every heavy job with `heavy-slot`, and give it a test of the host with `--when`.** Every seat on the host shares a few slots, whatever project it works in. `heavy-slot` waits for a slot and for the test to pass, then runs the job. You have nothing to free afterwards. On Linux:

```bash
heavy-slot --when 'vmstat 5 2 | awk "END {exit \$15 < 25}" && free -g | awk "/^Mem/ {gib = \$7} END {exit gib < 14}"' <command>
```

On macOS:

```bash
heavy-slot --when 'top -l 2 -s 5 -n 0 | awk "/CPU usage/ {idle = \$7} END {exit idle + 0 < 25}" && vm_stat | awk "/page size/ {size = \$8} /^(Pages free|Pages purgeable|File-backed pages)/ {pages += \$NF} END {exit pages * size / 2^30 < 14}"' <command>
```

The test passes when both of these hold:

- **At least 25% of the CPU is idle.**
- **Enough memory is available.** That is what the job takes at its peak plus 8 GiB, where you know its peak from an earlier run. Put it in place of 14, which is for a job whose peak you don't know.

**Run it in the background,** because the wait can be longer than your tools let a command run. `heavy-slot --list` shows which jobs run and what the others wait for. Do your light work in the meantime, such as reading, editing or running a single test, because it needs no slot and no test. If the wait will carry you past your checkpoint, post what the job waits for and a new checkpoint.

**A job that must have the host to itself,** such as a timing run, takes every slot with `heavy-slot --alone`.
