# boatyard

boatyard runs Claude Code and Codex agents through one backlog. Each agent works in a terminal multiplexer pane of its own, called a berth. A steward agent drives an effort from its top bead, starts a worker agent for each piece of work that is ready, and keeps track of them until the work lands. The work and its state live in a [beads](https://github.com/gastownhall/beads) tracker, so a seat that dies can be replaced without losing anything.

The Claude Code plugin also compacts a session when the agent is at rest, before it runs low, so the next message lands on a lean session instead of one about to auto-compact mid-turn.

boatyard is one developer's daily setup, published as it is. It runs Claude Code in [herdr](https://github.com/herdrdev/herdr) or the herdr app. The launcher can also start Codex in either frontend. It has no other users yet, so expect rough edges.

## What is in it

- **`berth`** is a small command for opening, naming, reading and closing terminal panes, for asking whether one is still open, and for asking whether the agent in one is busy, at rest or waiting on a person. The skills only ever talk to the multiplexer through it, and herdr is its first backend.
- **`sign-on`** starts Claude Code or Codex in a new berth and waits for the seat to be ready.
- **`bead-reviewed`** says whether a bead's current text has passed the review that `file-beads` gives it. It comes with the plugin, not as a package.
- **`heavy-slot`** runs a build, a full test suite or a flake check in one of the few slots that every seat on a host shares, so that seats don't all start one at once.
- **`heavy-job`** runs such a job on whichever of your machines has room. It asks `heavy-slot` on each one, and on another machine it runs the job in a sandbox.
- **`mac-has-room`** says whether a Mac has the idle CPU and the memory for a heavy job. It comes with the plugin, and the `sign-on` package carries its own copy.
- **The Claude Code plugin** carries five skills, a hook that tells a steward when its bead viewer no longer suits its effort, and a mod that compacts sessions at rest, wakes a resumed steward, and has a compacted steward or worker read its whole skill again:
  - `file-beads` files work as beads, one per outcome, sets what each depends on, and checks them. It starts none of the work.
  - `muster` turns a body of work into an effort a steward can drive.
  - `steward` drives one effort.
  - `worker` does one brief's worth of work inside an effort.
  - `tally` reports every effort that is running and what each one needs from you.

[`docs/design.md`](docs/design.md) is the full design.

## What a host needs

- **herdr**, with the agents running inside it.
- **Claude Code** for the plugin, or **Codex** for the packaged muster, steward and worker skills.
- **A beads tracker** for each project an effort touches, and the `bd` client.
- **[commy](https://github.com/CodeForBreakfast/commy)**, which carries the messages between the steward and its workers. It needs a Zulip realm.
- **[beady-eye](https://github.com/CodeForBreakfast/beady-eye)**, which wakes an agent when a bead it waits on changes, and whose `bdi` reads readiness across trackers.
- **GitHub and its `gh` client**, for a repo that takes work through pull requests. A repo hosted anywhere else takes its work by a direct push.
- **Nix**, if you install the packages from the flake. Without it, you need `bash`, `coreutils`, `git` and `jq` on the path.
- **Perl**, for `heavy-slot` and `heavy-job`. macOS and most Linux systems already have it.

## Install

### The packages

The flake exports `berth`, `sign-on` and `heavy-job`, whose package carries `heavy-slot` too:

```sh
nix profile install github:CodeForBreakfast/boatyard#berth github:CodeForBreakfast/boatyard#sign-on github:CodeForBreakfast/boatyard#heavy-job
```

Without Nix, put the scripts in `bin/` on your path.

Install the packages even though the plugin carries the same scripts. A service manager does not see the plugin's `bin/`, so anything started outside Claude Code needs them on the path.

Under the herdr app, a berth's status text shows only through the flake's `berth-pane` mod. Put the package's folder at `~/.config/herdr-app/mods/berth-pane`, and name `berth-pane` as the pane header in a layout of your own: `"header": { "content": { "mod": "berth-pane" } }`.

### Running an effort in Codex

Build `nix build .#codex-skills`. Under `result/share/boatyard/codex`, link `boatyard-muster`, `boatyard-steward` and `boatyard-worker` into the Codex home's `skills/`. Include the contents of `worker-instructions.md` in that home's `AGENTS.md` so each seat can recover after compaction. Keep the package installed. The entry points refer to its shared rules by absolute path.

The host supplies `bin/bead-reviewed` on the path, herdr's Codex session reporting, separate seat identities and the commy and beady-eye tools with wake delivery to the original conversation. A person settles trust and sign-in first.

In an attended Codex berth, invoke `$boatyard-muster` with the work to prepare. To start a separate Codex steward for an authorised effort, run the following command from the project. The steward chooses workers as work becomes ready and the host has room.

```sh
sign-on --agent codex --as independent --role steward --cwd "$PWD" --label paint '$boatyard-steward t-1'
```

### The plugin

Load the plugin from a checkout of the same revision as the packages:

```sh
git clone https://github.com/CodeForBreakfast/boatyard ~/src/boatyard
claude --plugin-dir ~/src/boatyard
```

If your managed settings allow only your own organization's plugin mods, allow this one too, or the plugin's mod does not load.

### Configuration

`berth` needs to know which multiplexer it drives:

```sh
export BERTH_BACKEND=herdr
```

`sign-on` reads the Claude Code command and its startup settings from the environment. The header of [`bin/sign-on`](bin/sign-on) lists them. The command must include the `--plugin-dir` flag, so that every seat loads the plugin:

```sh
export SIGN_ON_CLAUDE="claude --plugin-dir $HOME/src/boatyard"
```

With Nix, set the same things as package arguments instead:

```nix
boatyard.packages.${system}.sign-on.override {
  claudeCommand = "claude --plugin-dir ${boatyard}";
}
```

`berth` takes `herdr` as an argument in the same way, so a host can supply its own build.

Compaction is off unless a session opts in. `sign-on` opts in every Claude Code seat it launches. To opt in every session, turn on the plugin's `compactAtRest` setting.

`sign-on` launches a Claude Code seat only in a folder that Claude Code already trusts. Each git repository needs trust of its own, even inside a trusted folder. Before a seat's first launch in a new folder, open that folder in Claude Code yourself and answer its trust dialog. `sign-on` never grants that trust, because a folder's hooks, MCP servers and permissions may come from someone else.

### Launching Codex

Choose Codex for one seat at a time. The default is still Claude Code.

```sh
sign-on --agent codex --as independent --cwd "$HOME/src/skiff" "Summarise the build instructions"
```

Omit the prompt for an idle seat. The host supplies `codex` on the path or sets `SIGN_ON_CODEX` (the Nix argument `codexCommand`) to one executable. Use a wrapper for extra flags. Codex applies its own folder and hook trust. If it asks for a decision, `sign-on` leaves the berth open for a person and exits with a diagnostic. The plugin and automatic resume in the app still require Claude Code.

In the herdr app, run the command from an app terminal. The host must supply a [Codex session hook](docs/design.md#the-herdr-app-adapter). The launcher passes `--no-daemon`. A launch with a prompt waits for the hook to identify the conversation. An idle seat can return its berth id before the first turn. Check the session after that turn starts. Use `berth list --all` to include ordinary app terminals.

### Seat permissions and resources

Each seat needs permission to run `berth`, `sign-on` and `bead-reviewed`, and on a Mac `mac-has-room`. Don't allow every `heavy-slot` or `heavy-job` command the same way, because each runs whatever command it is given.

A host runs two heavy jobs at once, and fewer where it lacks the memory they ask for. To change the number, write it to `~/.config/boatyard/heavy-slots`. It takes effect at once. A Nix build that another machine sends to the host counts as one of them for as long as it builds, and needs no setup. `heavy-slot --history` prints how long each job waited and how long it held its slot.

A seat can book a quiet time on a host, such as for timing runs, and no other heavy job starts there until it ends. Before you upgrade or restart a host, read its quiet times. `heavy-slot --bookings` prints one line of JSON for each that has not ended, with `from` and `until` in UTC, and prints nothing where there are none. Where the host's accounts share its slots, run it as one of them or as root. Elsewhere, run it as the account whose seats book.

To take a host back from its seats, such as for your own work or an upgrade, withdraw it from heavy jobs:

```sh
heavy-slot --withdraw upgrade
heavy-slot --put-back
```

The first command prints the heavy jobs that still run, which are left to finish. `heavy-slot --list` shows them until they end. No new heavy job starts until the second command, even if the host restarts in between. Run both as the account whose seats run heavy jobs. Where the host's accounts share its slots, any of them or root can withdraw it, and it is back once each one that did has put it back. Root can do that for another account with `heavy-slot --put-back <account>`. `heavy-slot --withdrawals` prints one line of JSON for each account that has withdrawn the host, and prints nothing where none has.

Each seat finds its role in `BOATYARD_SEAT_ROLE`: `person`, `worker`, `steward`, `desk` or `scheduled`. A hook reads it to treat a seat a person works in differently from one nobody watches. `sign-on --role` names it, and without that flag a worker is a `worker` and any other seat a `person`'s. A seat you start without `sign-on`, such as one a timer starts, needs the variable set in its environment. A seat with none reads as a `person`'s.

### Holding heavy jobs to their memory

A heavy job that takes more memory than it asked for is stopped. On Linux the kernel does that, through systemd, and no account needs sudo for it. The host needs these:

- **systemd 253 or later,** with cgroup v2, which current distributions use.
- **A systemd user manager for each account that runs heavy jobs.** Logging in starts one, over ssh too. It ends at the last logout, and takes the account's heavy jobs with it. So an account whose seats run while nobody is logged in to it needs one that stays. As root:

  ```sh
  loginctl enable-linger seats
  ```

  On NixOS, set `users.users.seats.linger = true;`.
- **`vm.panic_on_oom` at 0 or 1.** It is 0 unless you changed it. At 2, the kernel crashes the host where a job reaches its limit, so `heavy-slot` sets no limit.

To check, run this as the account, in the way that its seats run. It says so where the kernel does not hold the job, and why:

```sh
heavy-slot --memory 0.1 true
```

Where the kernel can't hold a job, and always on a Mac, `heavy-slot` checks the job's memory every second and stops it then. A job that grows fast can take much more than it asked for before that.

The limit does not hold builds that the Nix daemon runs, because they are not the job's own processes.

### Sharing the slots between accounts

Each account on a host has slots of its own until you set the host up to share them. You need this only where more than one account runs heavy jobs, and it works on Linux. As root, make a group for those accounts and one folder:

```sh
groupadd heavy-jobs
usermod -aG heavy-jobs alex
usermod -aG heavy-jobs robin
install -d -m 0755 /var/lib/boatyard
install -d -m 1770 -g heavy-jobs /var/lib/boatyard/heavy-slot
```

On NixOS:

```nix
users.groups.heavy-jobs.members = [ "alex" "robin" ];
systemd.tmpfiles.rules = [
  "d /var/lib/boatyard 0755 root root -"
  "d /var/lib/boatyard/heavy-slot 1770 root heavy-jobs -"
];
```

- **Do this while no heavy job runs or waits,** because jobs that started before it keep to their own account's slots.
- **Restart the seats of each account you add.** A program that is already running does not join the group until its account logs in again. Until then `heavy-slot` refuses to run there, and names the folder.
- **The count moves to `/etc/boatyard/heavy-slots`,** and each account's own file is ignored. Without that file, the host has two slots.
- **Add only accounts you trust to share the host fairly.** Each one sees the command and folder of every heavy job, and can hold up the others' jobs by taking slots. It cannot read their files or stop their jobs, and needs no sudo.

### Running heavy jobs on another machine

`heavy-job` runs a job at home until you name another machine. Write the settings to `~/.config/boatyard/heavy-jobs.json`, or to `/etc/boatyard/heavy-jobs.json` for every account. Where both files are there, both count.

On the machine where your seats run, name the others and the projects that may not leave:

```json
{
  "machines": [{ "name": "workshop", "ssh": "workshop-jobs" }],
  "stay_home": ["git.example.com/client", "~/clients"]
}
```

- **`machines`** names each other machine. `ssh` is the host that ssh knows it by, and may be left out where that is its name.
- **`stay_home`** names the projects whose jobs never leave this machine. An entry is the start of a remote's address, which covers everything beneath it, or a folder that starts with `/` or `~/`, which covers every checkout in it. There are no wildcards. A project stays where any of its remotes matches. Mark a folder where you can, because a remote's address can be written in more ways than `heavy-job` knows.

On each machine that has something only some jobs need, such as a graphics card, name it and the files that a job must have to use it:

```json
{
  "offers": {
    "gpu": ["/dev/nvidia0", "/dev/nvidiactl", "/dev/nvidia-uvm", "/run/opengl-driver"]
  }
}
```

A machine that takes jobs from another needs these:

- **Linux, and [bubblewrap](https://github.com/containers/bubblewrap)** able to make a sandbox without root. A Mac takes no jobs from another machine.
- **An account for the jobs,** with no credentials and no sudo. Jobs from every project share it, and the sandbox keeps them apart. Let it into the machine's shared slots, as above.
- **A login to that account** that needs nobody to type anything, from an ssh key of its own.
- **`heavy-job` on the path** of a command that ssh runs, at the same revision as at home. The package brings everything it runs except systemd.
- **What it takes to hold the jobs to their memory,** as above. The login over ssh starts the account's user manager where the machine's sshd uses PAM. Run the check there with `ssh workshop-jobs heavy-slot --memory 0.1 true`.

A project's jobs can leave their files on that machine for the next one, with `heavy-job --keep`. They are in the account's `~/.local/state/boatyard/heavy-job`, or under `XDG_STATE_HOME` where that is set, in folders whose names start with `kept-`. Each is deleted once no job has used it for 7 days, and the ones unused longest go sooner while less than a tenth of the disk is free. The machine checks whenever another machine sends it a job. `heavy-job --delete-kept`, run in a checkout of the project, deletes all of that project's.

A settings file that `heavy-job` can't read, or that has a name it doesn't know, stops every job. A misspelt `stay_home` could otherwise send a client's work away.

### Keeping claims alive

bd leases every claim for 5 minutes. A claim whose lease lapses looks like a dead seat, and `bd reclaim` hands its bead back. boatyard ships no renewer, so the host runs one for every seat that is running, including a seat that is asleep.

`bd heartbeat` renews one claim, and only as the actor that holds it. This loop renews every claim in a tracker once a minute. Run it from the project's checkout, under a service manager or in a spare pane:

```sh
while true; do
  bd list --status in_progress --json | jq -r '.[] | "\(.id) \(.assignee)"' |
    while read -r id actor; do bd heartbeat --actor "$actor" "$id"; done
  sleep 60
done
```

Each project has its own tracker, so run one loop per project. Leases are kept on the machine that granted them, so run the loop there.

### commy

commy runs on a [Zulip](https://zulip.com) realm, which you host or rent, and boatyard cannot run without one. commy's own README lists what it needs from the realm: a user that may create bots, and that user's API key. Set commy up before you start a seat.

## A first seat

From inside herdr, open a Claude Code seat in a workspace of its own:

```sh
sign-on --as independent --cwd ~/src/example-app --label "example-app" --focus
```

To start an effort, type `/boatyard:muster` and describe the work. Once the work is ready to drive, the seat becomes the effort's steward.

To make an effort wait, set `effort_hold` on its top bead, with your reason as the value. Until you remove the key, no steward starts or restarts the effort, and `tally` shows it as held with your reason:

```sh
bd update t-1 --set-metadata effort_hold="the kiln is booked until Friday"
bd update t-1 --unset-metadata effort_hold
```

A steward that is already running carries on, so ask it to park.

An effort's steward runs on Claude Code unless `effort_agent` on the top bead names `codex`. `tally`'s restart line follows the key. To move an effort, park its steward and set the key again:

```sh
bd update t-1 --set-metadata effort_agent=codex
```

When herdr restores its session, each seat that `sign-on` started comes back as it was launched, on your current Claude Code and the latest version of its model, and past its startup prompt. herdr needs `berth`, `berth-herdr` and `sign-on` on the `PATH` of its panes for that. A Claude Code that a person started by hand stops at the startup prompt. To get it past, have your shell run this in the background in a pane that herdr restores, before Claude Code starts:

```sh
(sign-on --pass-gate &)
```

It prints nothing. Its failures go to the system log with the tag `sign-on`.

## Developing

`nix develop` gives you the toolchain, and `nix flake check` runs every test. [`CLAUDE.md`](CLAUDE.md) has the conventions for a change.

## Licence

Apache 2.0. See [LICENSE](LICENSE).
