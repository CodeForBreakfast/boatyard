# Heavy jobs

A heavy job is a build, a full test suite, a flake check, or anything else that keeps several cores busy or takes several gigabytes. Every seat on a host shares its processors and memory, so **run one heavy job at a time in your seat, and read the host just before you start each one.**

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

## Start or wait

Start the job when both of these hold:

- **At least 25% of the CPU is idle.**
- **Enough memory is available.** That is what the job takes at its peak plus 8 GiB, where you know its peak from an earlier run. Where you don't, it is 20 GiB.

One command tests both, and exits 0 when the job may start. Put the memory your job needs in place of 20. On Linux:

```bash
vmstat 5 2 | awk "END {exit \$15 < 25}" && free -g | awk "/^Mem/ {gib = \$7} END {exit gib < 20}"
```

On macOS:

```bash
top -l 2 -s 5 -n 0 | awk "/CPU usage/ {idle = \$7} END {exit idle + 0 < 25}" && vm_stat | awk "/page size/ {size = \$8} /^(Pages free|Pages purgeable|File-backed pages)/ {pages += \$NF} END {exit pages * size / 2^30 < 20}"
```

Where either is short, wait a minute and read both again. Do your light work in the meantime, such as reading, editing or running a single test, because it needs no check. If the wait will carry you past your checkpoint, post what the host is short of and a new checkpoint.
