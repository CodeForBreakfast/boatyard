# Heavy jobs

A heavy job is a build, a full test suite, a flake check, or anything else that keeps several cores busy or takes several gigabytes. Every seat on a machine shares its processors and memory, so **run one heavy job at a time in your seat, and start each one with `heavy-job`.**

## Start a heavy job

```bash
heavy-job --memory 6 --results out -- make test
```

`heavy-job` asks your own machine first. Where that has no room, it also asks each other machine that may take the job, and the first with room runs it. Where none has, the job waits. It says which machine runs the job, prints the job's output and exits with the job's own status. Where another machine was lost partway or could not run the job, it says so on a line that starts `heavy-job:` and exits 125. Nothing has come back then, so start the job again.

- **Say what comes back.** On another machine, the job's files are deleted when it ends. Name each folder the job writes its results to with `--results`, whichever machine you expect to run it. The folder has to be inside your checkout. It need not be there yet, and git may ignore it. A job on your own machine writes to it directly. A result never replaces a file that git tracks.
- **Say how much memory the job takes** at its peak with `--memory`, in GiB, such as `6` or `0.5`, for all the processes it runs together. The machine keeps that much for the job until it ends, and an eighth of its memory stays free besides, so add no margin. A machine takes a job once it has the memory and at least 25% of its CPU is idle.
- **Leave `--memory` out where you don't know the peak.** The job then counts as 8 GiB, or as half the machine's memory where that is less. State more where you expect it to take more. A machine that is too small for the job refuses it at once.
- **A job that takes more than that is stopped at once,** with everything it started. Nothing else on the machine is. `heavy-job` then says that the job was stopped for memory and how much it had asked for, and exits 137. If the job really needs more, start it again with a higher `--memory`. No results come back from another machine. On Linux, files that the job writes to a folder kept in memory count too, as `/tmp` often is.
- **The limit does not hold what the Nix daemon builds.** `nix build` and `nix flake check` can therefore still use up the machine, so state their real peak.
- **Say what else it needs.** `--needs gpu` runs the job only where there is a graphics card. The settings on each machine name what it offers.
- **Keep the job on one machine** with `--on <machine>`, or `--on here` for your own. Where that machine is off, `heavy-job` says within a few seconds that it does not take the job. It then runs the job nowhere and waits for that machine, so stop it if you can't wait. A timing run needs `--on here --alone`, which also waits until no other heavy job runs. Where several such jobs need the machine for a while, or need it at a set time, [book a quiet time](#book-a-quiet-time).
- **Run it in the background,** because the wait can be longer than your tools let a command run. `heavy-slot --list` shows which jobs run on your machine and what the others wait for, with the memory a new job could have now. Do your light work in the meantime, such as reading, editing or running a single test, because it needs no slot. If the wait will carry you past your checkpoint, post what the job waits for and a new checkpoint.
- **A machine can be withdrawn from heavy jobs,** such as while its owner needs it. No new job starts there until it is put back, so `heavy-job` runs yours on another machine that has room. A job that can run only there keeps its place and waits, however long that is. `heavy-slot --list` on that machine says who withdrew it and why. Leave putting it back to whoever withdrew it.

A path you give is read from the folder you are in, and the job starts in that same folder.

You have nothing to free or clean up afterwards. To stop a job, stop `heavy-job`, and the job stops wherever it runs.

## What a job has on another machine

It has a copy of your checkout and nothing else of yours. It runs in a sandbox with no network, no credentials and an empty home, and sees no other project's files.

- **Only files that git tracks are sent,** as they stand in your checkout now, changes included. A submodule's files are not sent, and neither is `.git`. Name each untracked file that the job needs with `--send <file>`. Naming a folder doesn't bring its untracked files, because one of them could hold a password.
- **Fetch packages before you start the job,** because it can't download any. Name each folder they were fetched into with `--packages <folder>`, and all of it is sent. The folder has to be in your checkout or your home, and the job finds it at the same path. `heavy-job` refuses a folder that holds a file git tracks or another checkout.
- **A package tool's own home can hold a login, so name only the folder of packages inside it.** For example, cargo keeps `credentials.toml` in `~/.cargo`, so name `~/.cargo/registry`, never `~/.cargo`. Its `~/.cargo/git` is refused, because it holds whole repositories. For packages that come from git, run `cargo vendor` and name the folder that it makes.
- **It can use only tools that are already on that machine,** in its Nix store or its system folders. Where a tool is missing there, use `--on here`.
- **It can't use the Nix daemon.** `nix build`, `nix develop` and `nix flake check` therefore run only on your own machine, and `heavy-job` keeps them there. It can't see inside a script, so give a script that calls Nix `--on here`.
- **Limit the copying with `--copy-limit <MiB>`** a second where it would slow your network for others.

**Every job for another machine goes through `heavy-job`, never through a login of your own.** Nothing on that machine enforces this. A job started over your own ssh login has no sandbox, so it can read other projects' files.

**A result may be run only for the same project.** Never release or deploy something that another machine built, put it in a shared cache or hand it to another project.

Some projects' jobs never leave your machine. The settings say which, and `heavy-job` keeps to them.

## Read the host

`heavy-job` tests a machine for you. To read your own yourself on Linux, the first command prints the percentage of CPU that was idle over five seconds. The `available` column of the second is the memory available, in GiB:

```bash
vmstat 5 2 | tail -1 | awk '{print $15}'
free -g
```

On macOS, one command prints both:

```bash
mac-has-room
```

**Never judge by the load average.** It counts processes that are waiting as well as those that are running, so it can sit above the core count while much of the CPU is idle.

## Book a quiet time

**No other heavy job starts on the host during a quiet time.** Each one waits until it ends, so you have nobody to tell. Book it on the machine that the jobs run on, and say what it is for:

```bash
heavy-slot --book 2030-01-31T08:00 2030-01-31T14:00 'timing runs'
```

The start is `now` or a time, and the end is a time or a length such as `90m` or `6h`. A time is on the host's own clock, or in UTC with a `Z` after it. The command prints the booking's id. It books nothing where the time overlaps another quiet time, and says which one.

**Start your own jobs in it with `heavy-slot` and that id,** not with `heavy-job`, or they wait like everyone else's:

```bash
heavy-slot --during <id> --alone --memory <GiB> <command>
```

- **A job that began before the quiet time runs on into it.** `heavy-slot --list` shows it as running, and the jobs started with your id carry the id there. With `--alone`, your job waits for the earlier ones to end. Without it, your job can run beside them. Nothing holds back a job that is likely to run on, so book from a little earlier than you need.
- **A job you ask for early waits for the quiet time to start.** One that has not started when the quiet time ends does not run, and exits 2. One that is still running then runs on, and other jobs can start beside it.
- **End it as soon as you have finished,** because other jobs are waiting:

  ```bash
  heavy-slot --unbook <id>
  ```

  Only the account that booked it can do that. Otherwise it ends by itself at the time you gave.

`heavy-slot --bookings` prints a line of JSON for each quiet time that has not ended, for a program to read.
