# Boatyard design

## Purpose

Boatyard runs coding agents in terminal multiplexer panes and coordinates them. It hides the multiplexer behind a port, so that moving to another multiplexer means writing an adapter rather than editing skills. herdr is the first backend, and the herdr desktop app is the second. tuios, Orca and tmux are candidates.

## Scope

In scope now:

- The orchestration skills and the launcher.
- Long-lived agents for a host that runs them under a service manager. `berth serve` runs a yard's backend under the service manager, and `sign-on` opens each agent from a caller that is not a berth.
- Compaction at rest, by a mod in the plugin.
- Waking a steward that a multiplexer resumed, by the same mod.
- Reporting a session's agent state and session id to the herdr app, by the same mod.

Later: the integrations that serve interactive panes only, such as a statusline, review tabs and window-manager keybinds. Until the port serves them, they call their multiplexer directly.

## Layers

| Component | Role | Depends on |
|---|---|---|
| `berth` | The port: a backend-neutral command, plus one adapter per multiplexer | a multiplexer |
| `sign-on` | Launches a seat in a berth and handles each agent’s startup screens | `berth` |
| Compaction mod | Compacts a session at rest before it runs low on context | Claude Code |
| Resume hook | Sends a resumed steward through its whole wake ritual | Claude Code |
| Skill reload hook | Has a compacted steward or worker read its whole skill again | Claude Code |
| Viewer hook | Tells a steward that its bead viewer no longer suits its effort | `berth`, `bd`, `bdi`, Claude Code |
| App status hook | Reports a session's agent state and session id to its herdr app terminal | Claude Code |
| Pane header mod | Shows a berth's status text beside its pane's name in the herdr app | the herdr app |
| `bead-reviewed` | Says whether a bead's current text has passed its review, and records that it has | `bd`, `bdi` |
| `heavy-slot` | Runs a heavy job in one of the few slots that every seat on a host shares | nothing |
| Skills | `file-beads`, `muster`, `steward`, `worker` and `tally` | `sign-on`, `berth`, `bead-reviewed`, `heavy-slot` |

The port knows only terminal mechanics. Its verbs name no agent. The launcher owns the differences between agents at startup. Compaction is useful without any orchestration, so it runs inside every session that loads the plugin, in a berth or not, and does not use the port.

## The port: `berth`

### Principles

- **The port presents what consumers need, in consumer terms.** It does not mirror any multiplexer's model.
- **Adapters compensate.** When a backend cannot supply something the port promises, the adapter makes up for it. Consumers never learn which backend they run on.
- **The port has no concept of groups or workspaces.** All the candidate multiplexers nest panes about three levels deep, but the middle level means something different in each. It is a labelled sidebar entry in herdr, a git worktree in Orca, and one of nine fixed slots in tuios. Layout is each adapter's decision, with one exception.
- **A seat may choose how a tender lies against its opener.** It says which side, beside or below, and the tender's share of the room the two have. Those words mean the same under every multiplexer, and only the seat knows what its tender has to show. A seat that says nothing leaves the choice to the adapter.

### Concepts

- **Yard.** One backend session that holds berths, such as a herdr server session or a herdr-core session.
- **Berth.** One terminal in which a process runs, usually an agent. A berth id is opaque to consumers. An adapter may use its backend's native id, and the herdr adapter does, returning herdr's pane id verbatim.
- **Relationship.** Every berth is opened in a relationship to its opener:
  - **independent**: it starts its own line of work, as a steward or a long-lived agent does.
  - **worker**: it does part of the opener's work. The adapter keeps an opener's workers together.
  - **tender**: an auxiliary view beside the opener, such as a bead-graph viewer. It is usually not an agent.

  Closing an independent berth closes its workers and tenders with it.

  An independent berth opens apart from its opener by default, in a place of its own. It may open **beside** its opener instead, so that a line of work started from a seat a person works in opens next to them. Or it may open in a **tab**, a view of its own near its opener, so that it sits with the opener's line of work without taking room from the opener's screen. A berth beside its opener or in a tab is still independent, so closing either one leaves the other.

### Berth and agent states

A berth's state says only whether its pane is there. It is `open`, or `gone` once the pane no longer exists. A berth does not stand in for its agent, so a berth running a bead viewer, or one whose agent has exited to its shell, is `open`.

The agent in a berth has a state of its own, and a consumer needs only these three:

| Agent state | Meaning |
|---|---|
| `active` | A turn is in flight. |
| `at-rest` | The agent is at its prompt. This includes an agent parked while background work runs, and one whose last turn errored. |
| `blocked` | The agent is waiting on a human, for example at a permission prompt. |

A berth with no agent in it, open or gone, has no agent state.

Each adapter maps its backend's agent states onto these three and corrects its backend's known mistakes. For example, herdr reports a pane parked on background work as working. The herdr adapter detects that case from herdr's rule-evaluation trace and reports `at-rest`.

### Verbs

| Verb | Effect |
|---|---|
| `berth serve <yard>` | Runs the backend for a yard in the foreground, so a service manager can supervise the real process. |
| `berth stop <yard>` | Stops a yard, and every berth in it. From a multiplexer pane it stops only a yard that the pane itself started, and refuses any other, as *Stopping a yard* says. |
| `berth yard` | Prints the yard the caller acts in, resolved as the adapter resolves it for every other verb. |
| `berth yards` | Prints each yard that is up, one per line. |
| `berth id` | Prints the calling berth's id. A caller that is not a berth gets the id of the pane it runs in, which stands in for it as it does for every other verb. |
| `berth open --as independent\|worker\|tender --cwd <dir> [--label <text>] [--beside \| --tab] [--focus] -- <command>` | Opens a berth and prints its id. With `--beside`, an independent berth opens beside its opener rather than apart. With `--tab`, it opens in a tab near its opener. With `--focus`, the person watching the yard lands on the new berth. Without it, their focus stays where it was. A labelled tender opens once in a line of work: where its opener's line of work already holds a tender with that label, `open` makes the opener its parent and prints its id. It runs the command there only where the tender's own is no longer running. `open` fails where a tender's command does not stay up, as *A tender that does not stay up* says. |
| `berth open --as tender --beside\|--below [--share <percent>] …` | Opens a tender with the layout given, as `berth layout` would set it. The tender opens even where the layout cannot be applied, and `berth` then says on standard error that it was not. A tender that is already open keeps its layout, because a person may have changed it, and `berth` says so in the same way. |
| `berth layout [<id>] --beside\|--below [--share <percent>]` | Puts a tender to the right of its opener or below it, with a share of the room the two have, which is half without `--share`. It prints the tender's id, which is a new one if the adapter had to change it. The tender keeps its label, its parent and its line of work. The opener's program, the other berths and the person's focus are left alone. Where it cannot apply the layout, it fails and says so. |
| `berth size [<id>]` | Prints a berth's room as `<columns> <rows>`, or `unknown` where the backend cannot tell it, such as while nobody is shown the yard. For a berth in a tab that is not on show, it is the room the berth takes once shown, and may be a few cells off. |
| `berth rearranged [<id>]` | Prints `yes` where a person has moved or resized a tender since `berth` last laid it out, `no` where nobody has, and `unknown` where `berth` cannot tell. *Who arranged a tender* gives what counts. It fails for a berth that is not a tender. |
| `berth resumable [<id>]` | Has the multiplexer resume the berth's agent, if it restores the berth, with the command the berth was opened with. `sign-on` runs it once a seat is past its startup gate, because a multiplexer may need to see the agent first. It changes nothing for a berth whose command the adapter did not keep, or under an adapter that resumes its own berths. |
| `berth name [<id>] <label>` | Labels a berth. On an independent berth that opened apart or in a tab, the label also names whatever the adapter groups under it. |
| `berth status [<id>] <text>` | Sets a short status text on a berth, which the multiplexer shows beside the berth's name, such as the task its agent is on. A later status replaces it. `berth status [<id>] --clear` clears it. |
| `berth list [<yard>] [--all]` | Prints the berths as JSON: id, label, relationship, parent, state, agent state and agent session. A berth's agent session is the id its agent goes by, such as a Claude Code session id. The agent state and the agent session are both null for a berth with no agent in it, such as one running a bead viewer. With `--all`, it also lists each pane that berth did not open while an agent runs in it, such as a seat a person started by hand. Such a pane has a null relationship and parent. |
| `berth list [<yard>] --no-agent-state` | Prints the berths that `berth list` prints, as JSON with only id, label, relationship and parent. It asks the multiplexer once, however many berths there are. It changes nothing in the yard or in the adapter's own records, so it is the listing for a program that watches a yard. It cannot be combined with `--all`, which needs agent state to tell which panes to list. |
| `berth send-text [<id>] <text>` | Types text into a berth. |
| `berth send-key [<id>] <key>` | Sends one key, such as `Enter`. |
| `berth wait-text [<id>] <text> --timeout <s>` | Blocks until the text appears within one line on screen, or fails at the timeout. The text is literal, because each backend has its own regular expression dialect. |
| `berth read [<id>]` | Prints the visible screen as plain text. |
| `berth state [<id>]` | Prints `open` or `gone`. |
| `berth agent-state [<id>]` | Prints the agent's state, or `none` for a berth with no agent in it. |
| `berth close [<id>]` | Closes a berth. |

A verb given no id acts on `BERTH_ID`, the calling berth. So a worker closes itself with a bare `berth close`.

A berth's label is the name by which a person picks a seat out in the multiplexer, such as in a panel that lists its agents. A seat names itself only through `berth name` or `sign-on --label`, and never through the multiplexer's own agent or title fields. A worker's label stays its bead id, because a steward checks that a seat is alive by matching its berth's label to the bead it sits on.

`read` is for diagnosis only, for example a steward checking on a stalled worker. Coordination state never travels through a screen. The skills state that rule, because the port cannot enforce it.

### A tender that does not stay up

A berth outlives its command, so a tender whose command stops at launch is still an open pane. So `berth open` watches a tender's command for a few seconds once it has started.

- **`open` fails where the command has ended by then, whatever its exit status.** It prints no id. On standard error it says how the command ended and what it printed, and names the tender.
- **The tender stays open at its shell.** The next `open` with its label runs the command it is given there, so a second try takes the place of the first and keeps the layout.
- **A command that ends later is nobody's failure,** because a person may have quit it. `berth` says nothing, and the next `open` with the label starts the command it is given there.

`berth-tender` runs each tender's command and tells the adapter how the launch went. A seat opens a tender for a person to look at, so a command that is meant to finish at once is no tender.

### Who arranged a tender

A tender's layout is its opener's to choose until a person changes it, and then it is theirs. So `berth rearranged` tells a person's change from everything else that moves a pane, on every adapter.

`berth` keeps a record of the tab's splits as it last left them, and compares the part of the tab that the tender takes then and now. The backends keep a split as proportions, so resizing the window changes nothing in that comparison.

- **Other panes don't count.** A pane that opens takes half of the pane it splits, and one that closes gives its share to a neighbour. So `berth` takes out of both arrangements each pane that only one of them has, and compares what is left.
- **A `yes` lasts as long as the tender.** `berth` also looks before each layout it applies, so its own change never hides one a person made earlier. The record outlives a restart of the backend, and any caller reads the same one.
- **`unknown` is for what `berth` cannot see or cannot attribute.** It says so where no window has placed the tender yet, where the splits are in a form it does not know, and where the tender has an uneven split with a pane that opened since `berth` last looked. That last one stays `unknown` until `berth layout` lays the tender out again.

Two changes a person makes are missed. One is a change they exactly undo before `berth` looks again. The other concerns only the herdr app, whose window places a tender later when it opened with no window. If a person moves that tender before `berth` first looks, and leaves it where the window could have put it, `berth` takes it for the window's work.

### Stopping a yard

A stop ends every seat in its yard, so `berth stop` refuses one that a seat runs by mistake. It leaves the yard running, says why and exits non-zero.

- **A caller in no pane may stop any yard.** A service unit, a terminal outside every multiplexer and a CI run are such callers.
- **A caller in a pane may stop only a yard whose server that pane started.** The server's process has to descend from the pane. So a test suite that runs in a seat and serves a throwaway yard can stop that yard. A seat can stop neither the yard it is in nor any other yard it did not start, under either multiplexer.
- **A caller in a pane is refused where `berth` cannot tell who started the yard.** This includes a yard whose server outlived the command that started it, because that server no longer descends from the pane.

`berth` finds the pane from its own environment and from the environment that each process above it started with. A script that unsets its pane's variables is still found, because the shell above it holds them. A person in a pane is refused as a seat is, and stops the yard from outside every pane.

No flag or variable lets a stop through, because a test suite would carry it too, and a suite that ran in a seat's own shell by mistake would then pass the check.

On Linux `berth` reads those environments from `/proc`. On macOS it asks `ps`, which may withhold the environment of a process that the system protects. `berth` knows its own environment either way, so a caller that holds its pane's variables counts as in a pane even where `ps` shows none. Where `ps` withholds the processes above it too, that caller is refused every running yard, its own included. A script that unset its variables is missed there.

### Environment

Every berth carries three variables:

- `BERTH_BACKEND` selects the adapter.
- `BERTH_YARD` names the yard.
- `BERTH_ID` is the berth's own id.

A berth opened from inside another inherits `BERTH_BACKEND` and `BERTH_YARD`. An adapter may set variables of its own, but consumers read only these three.

A caller that is not itself a berth has none of the three: a service manager's unit, or a pane a person opened by hand. The host's environment then names the backend, and the adapter resolves the yard and the calling pane from its backend's own variables.

`BERTH_BACKEND` wins wherever it is set, and every berth sets it. Without it, `berth` takes the backend from the calling pane, so a pane a person opened by hand works on a host that runs herdr and the herdr app side by side. herdr-core's terminal variable `HC_TERMINAL_ID` selects the herdr app, and herdr's pane variable `HERDR_PANE_ID` selects herdr. A caller that has both is refused. This happens where herdr runs inside an app terminal, because herdr's panes inherit the app terminal's variables. A caller that has neither is refused too. Each refusal says which case it is.

Where a verb needs the caller, such as a worker's opener or the opener a berth opens beside, the calling pane stands in for a caller that is not a berth. It stands in only within its own yard. A caller in no pane, or whose pane is in another yard than the one named, is refused with a message that says which.

### Contract for outside consumers

A product outside boatyard may depend on these things, and on nothing else of boatyard's:

- **The three variables** above, inherited by every process a berth runs.
- **`berth list`'s JSON:** an array with one object per berth, each holding exactly the fields `id`, `label`, `relationship`, `parent`, `state`, `agent_state` and `agent_session`, with the values the verbs table and *Berth and agent states* give them. Only `--all` lists a null relationship.
- **`berth list --no-agent-state`'s JSON:** an array with one object per berth, each holding exactly the fields `id`, `label`, `relationship` and `parent`, with the values `berth list` gives them. It fails where the yard is not up, and changes nothing, as the verbs table says.
- **The `claude.session` label:** on a herdr app terminal running a Claude Code session that loads the plugin, the hc label `claude.session` holds that session's id, as *Agent state under the herdr app* says.
- **The efforts output:** the JSON lines that `skills/tally/efforts` prints, one per open effort, each holding at least the fields `project`, `top`, `slug`, `steward`, `ready`, `hold` and `restart`, with the meanings the tally skill gives them. Its other fields, `also`, `status`, `gates`, `moves`, `asks` and `seats`, are not part of the contract.
- **The `effort_hold` key:** a host may set it on an effort's top bead, as *An effort its host holds* says.
- **The `effort_agent` key:** a host may set it on an effort's top bead, as *The agent an effort's steward runs on* says.
- **`bead-reviewed <bead>...`:** its exit status, and a line for each bead that starts `<bead> reviewed` or `<bead> not reviewed`, as *The review record* gives them. The metadata key behind it is not part of the contract.
- **`heavy-slot`:** its options, the exit status it passes on, the file that holds a host's count, and the fields of each `--history` line. The files under its state folder are not part of the contract.

Dropping, renaming or changing the meaning of a variable, a field or the label breaks the contract, and so does a new value that a consumer could not have expected. Boatyard cuts no releases, so the pull request making such a change marks it breaking with a `!` in its title, and the commit it lands as carries the mark on `main`. The port contract suite fails when a field is added, dropped or renamed, so no change to the shape lands unnoticed. The tally efforts check fails when one of the seven efforts fields is dropped or renamed.

### Errors

- A berth that no longer exists reports state `gone`, and agent state `none`, and exits 0. That is an answer, not a failure.
- If the backend is unreachable, or the adapter cannot do what was asked, `berth` exits non-zero with a message that names the adapter.
- Nothing falls back silently.

### The herdr adapter

It is written first. Its obligations beyond straight mapping:

- **Layout.** An independent berth becomes a workspace. One opened beside its opener splits the opener's pane instead, and shares its workspace. One opened in a tab becomes a new tab in the opener's workspace, and takes the berth's label. Naming an independent berth that opened apart names its workspace and the workspace's first tab, which holds the berth. Naming one that opened in a tab names its tab. Workers share a tab in their opener's workspace and split it until a split would leave a pane too short to work in, or too narrow for Claude Code's startup gate to fit on one line. Then they open another tab. A tender splits beside its opener, and a line of work is a workspace when `open` looks for a tender with the same label. The choice of split direction lives here, except for a tender whose opener chose it.
- **Laying out a tender.** `berth layout` leaves a tender that already lies as asked. herdr moves no pane within its own tab, so the adapter moves any other out to a tab of its own and back into a split with its opener. The pane keeps its id. The tender's own focus goes with it, and otherwise the focus stays put. herdr 0.9.5 leaves the terminals of moved panes at their old sizes until a pane is resized, so the adapter then resizes the tender by nothing. herdr moves no pane out of a zoomed tab, and zooming a tab moves the person's focus to it. So the adapter does not unzoom one, and the layout is not applied while a pane there is zoomed.
- **Who arranged a tender.** herdr gives each split of a tab as a ratio, and the adapter compares those. The record is a file beside the berth's saved tokens, because herdr cuts a token short. herdr has no way to change a tab only if it is still as it was read, so a person's change in the moment that `berth layout` runs can be taken for berth's own.
- **Size.** With no client attached, herdr lays its tabs out in a made-up size. herdr does not report its clients, so the adapter counts the connections to the session's client socket, and answers `unknown` where there are none. The size comes from the pane's terminal, because the size herdr reports for a pane includes its borders.
- **The parked-on-background-work correction** described under Berth and agent states.
- **The lost-agent correction.** Where a wrapper renames Claude Code's process, as Nix's does, herdr names it from its argv, and skips reading argv while the process waits on the disk, as under swap. Enough misses clear the agent, and herdr may not look again for minutes. The session reported at Claude Code's start-up survives, so a pane with no agent, a session, and a foreground process other than its shell has the agent state `active`, not none.
- **The agent session.** A berth's agent session is the id that herdr reports as the pane's `agent_session`. herdr keeps that id after the agent leaves, so the adapter lists none for a berth with no agent state.
- **Restore.** When herdr restores a session, each pane keeps its id, cwd and label but loses its metadata tokens, which hold a berth's relationship, place and parent. So the adapter also saves each berth's tokens in a file per pane, under `berth/herdr/<yard>/` in `$XDG_STATE_HOME`, or `~/.local/state` without it. The next `open`, `name`, `list` or `close` puts the saved tokens back on any pane that has lost them, and forgets the panes that have gone. `list --no-agent-state` does neither. It reads the relationship and parent of a pane that has lost its tokens from the saved ones. A restored pane comes back as a bare shell. When `open` adopts a tender whose shell sits alone in the foreground, restored or not, it types the command in again.
- **Resuming a seat.** herdr normally resumes an agent by typing its own command into the restored pane's shell, which would lose everything `sign-on` launched the seat with. herdr 0.9.2 and later types a command that the agent's pane has reported instead, so `berth resumable` reports one. That command names only the berth, because herdr saves it and shows it on the screen. The adapter keeps the berth's own command, which can hold secrets, in a file per pane that only its user can read, under `commands/` beside the saved tokens, and drops it when the berth closes. In the restored pane, the reported command asks the adapter for the kept one. The adapter passes it through `sign-on --relaunch`, which selects the current host command for the seat's agent and the model for its session. The pane's own shell then runs it with the berth's three variables, so the seat's environment is the pane's and not the adapter's. It resumes the session that herdr last had for the pane, so a `/clear` is followed. The adapter also starts `sign-on --pass-gate` for the berth. herdr takes the report only for an agent it can see, and drops it once that agent exits, so an agent a person then starts by hand in the pane is resumed herdr's own way. So is a seat that `sign-on` left stuck at its gate.
- **The server's process.** herdr does not report its server's process id, which `berth stop` needs, so the adapter finds the process that holds the session's socket.
- **The cascade.** herdr keeps a workspace's other panes when its first pane closes, so the adapter closes them itself. It closes a whole workspace only for the independent berth that opened it, and only while no other independent berth lives there. Any other berth closes its own pane.
- **Waiting for the shell.** herdr starts every pane with a shell, so the adapter types the berth's command into it. It types only once the shell has settled alone in the foreground, because a child of the shell's start-up, such as a dev shell's hook, can read the terminal and swallow typed input.
- **Screen source.** `wait-text` matches herdr's recent output, not only the visible frame. A pane shorter than the text it waits for never shows all of it at once.
- **Status text.** herdr's agent sidebar shows a pane's state label in place of the word for that state. The adapter sets the text as the label of the working and idle states, under the source `berth`, so a blocked or finished agent still says so. Clearing it clears only berth's labels.
- **Package parameter.** herdr's package is a parameter, so a host can supply a platform-specific build.
- **The host's herdr.** A host can name the herdr binary the adapter runs, with `BERTH_HERDR` set to its path. Without it, the adapter runs the packaged herdr. A macOS host that re-signs herdr needs this, because macOS ties its Local-Network grant to the binary's path. The adapter takes the binary from a variable and not from the caller's `PATH`, because a herdr host usually has some herdr on its `PATH`, and the packaged one would quietly give way to it.

### The herdr app adapter

The herdr desktop app runs its terminals in its own backend, herdr-core, and never attaches to a herdr server. The adapter drives herdr-core through its command, `hc`. A yard is an hc session, named by `HC_SESSION` and `default` without it. A berth is an hc terminal, and its id is herdr-core's terminal id, verbatim. The relationship, parent, label and line of work live on the terminal as hc labels under `berth.`. Its obligations beyond straight mapping:

- **A yard that is down stays down.** Every hc command starts its session's core when none is running. So the adapter checks for a running core before it asks hc anything. It looks for the lock that a running core holds on `core.lock` in the session's folder under `herdr-core/` in `$XDG_STATE_HOME`. `berth serve` runs `herdr-core serve` in the foreground.
- **Agent state.** herdr-core takes a terminal's agent state only from what its program reports over OSC 7501. `working` is `active`, `blocked` is `blocked`, and `idle`, `done` and `error` are `at-rest`. A terminal with no report has no agent state. A Claude Code session comes from the terminal's `claude.session` label, which the plugin's mod sets, as *Agent state under the herdr app* says. The adapter lists none for a berth with no agent state.
- **Codex identity.** The host's interactive Codex `SessionStart` hook writes `codex.session` and `codex.pid` together with `hc label` on its own `HC_TERMINAL_ID` in its own yard. The first value is the conversation ID as Codex supplies it. The second is the decimal process ID of the foreground group leader. The hook must ignore nested herdr panes and background clients. It must clear both labels on reuse and replace them on each conversation change, even within one process. The app must report Codex activity. Ordinarily `codex` leads the foreground group. If hc omits that process on Linux, the adapter checks the terminal's foreground group in its kernel session. On Linux, hc can also report `codex-worker` as leader. The adapter verifies that the listener and its live `codex` child share the terminal's session and foreground group. A worker still compares the listed session with its own thread ID.
- **The shell after the command.** hc runs a berth's command as the terminal's program, and the terminal finishes when the command exits. So the adapter runs the command under a shell, which becomes the shell that `SHELL` names in herdr-core's environment once the command exits. An agent that leaves for its shell then leaves its berth open, and herdr-core clears its agent state once the shell is back in the foreground. The command takes its `BERTH_ID` from herdr-core's own `HC_TERMINAL_ID`, because hc gives a terminal its id only once it exists.
- **The core's environment is not the berth's.** herdr-core hands every terminal the environment it was started with, and a core started from a herdr pane or a Claude Code session holds that pane's `HERDR_*` variables and `CLAUDE_CODE_CHILD_SESSION`. A berth carrying them would look like that herdr pane, and Claude Code saves no transcript for a session it takes to be another's child. So the adapter drops them from every berth's command, including a command it types into a restored shell.
- **A core the adapter starts carries no seat.** The app's own terminals get the core's environment too, and a seat's dev shell may name a shell that breaks an interactive prompt. So `berth serve`, and every hc command the adapter runs, start from the user's session alone. The session is the systemd user manager's environment, whole, so the terminals carry whatever the host has the user manager hold. The user manager's `PATH` wins over the caller's, because a seat's `PATH` may put its own shell first and a NixOS login shell keeps the `PATH` it is given. The caller adds only the session variables the user manager does not set: the `PATH`, home folder, user, locale, XDG folders, display and session bus. Where no user manager answers, as on macOS, those come from the caller alone. `SHELL` names the user's login shell from the password database, or `/bin/sh` where it names none that runs. The adapter still runs its own hc and herdr-core, which it finds before it sets `PATH`.
- **Text waits for Enter.** hc can paste text and press Enter in one call, but it cannot type text without submitting it. So `send-text` holds the text in the adapter's state, under `berth/herdr-app/<yard>/` in `$XDG_STATE_HOME`, and the next `send-key Enter` submits it with one paste. Text held this way does not show on screen until then. A key other than Enter is refused while text is held, because hc could not type the text in front of it. A later hc that types without submitting closes the gap.
- **Layout.** The window shows a terminal in the space and tab that its `herdr.space` and `herdr.tab` labels name, and makes a new space or tab for an id it does not know. So the adapter places a berth through those labels alone, and placement works while the window is closed. An independent berth that opens apart gets a new space. One opened in a tab gets a new tab in its opener's space. One opened beside its opener, and a tender, join the opener's tab, and the window chooses the split unless the tender's opener did. Workers share a tab in their opener's space, four to a tab, and then open another. The window may be closed, so nothing can measure its panes, and the count stands in for herdr's size floors. A berth whose opener the window does not show stays hidden too.
- **Laying out a tender.** The app has no command that turns a split. The window keeps its spaces, tabs and splits in a document in herdr-core named `herdr-app`, and takes a change to that document at once. So the adapter puts the tender and its opener in a split of their own there. Their terminals keep their ids and their programs, and the focus stays where it was. Where the two shared a split with other panes, the pair takes the room the two had, so the other panes keep theirs.
  The app's guide describes the document, but supports no writing to it and says to use commands instead. An app update may therefore change its form. This was tried with the app at 0.1.18 and herdr-core at 0.1.23. Three rules keep the write safe:
  - The adapter writes only against the version it read. herdr-core refuses the write if the document has changed since, and the adapter then reads it again and starts over, so a change a person makes at the same moment is kept.
  - It changes only the tabs that hold the tender and its opener.
  - Where one of those tabs holds anything it does not recognise, it writes nothing, and the layout is not applied.

  A terminal is in the document only once a window has shown it. So a tender opened with no window open does not get its layout, while a pair that a window has shown can be laid out with the window closed.
- **Who arranged a tender.** The window's document holds each pane's weight in its split, so the adapter compares the document, with a window open or closed. The layout it records is the very one it wrote, against the version it had looked at, so a change a person makes at the same moment is seen. The record is a file beside the berth's kept command, and is named as that is.
  A tender that opens with no window is placed when one next opens. The window puts it on the right of a pane, in half of that pane's room, and it may put the tender first where it places both. At its first look, `berth` says `no` where the tender lies like that. It says `unknown` where a pane of the tab has closed since, or where the window placed several panes at once, because either can leave another arrangement. Anything else is a person's.
- **Size.** A window gives a terminal its real size only while the terminal's tab is on show. In a hidden tab it keeps the last one, whatever has changed since, and with no window herdr-core makes one up. So the adapter asks the window which tab is on show. For a berth in any other, it works the size out: every tab of a window has the same room, so the panes on show give the room, and the document gives the berth's share of it. That leaves out the app's headers and borders, so it is a few cells off. It answers `unknown` where the tab on show holds no terminal of the yard, or where berth does not know the form of either tab. The window resizes a terminal up to half a second after its layout changes, so the adapter waits until the size holds still. The app does not say when a pane is zoomed, so a berth hidden behind a zoomed one reports the size it had before.
- **Names and focus.** Only the window can name a pane, a space or a tab, or move focus, so the adapter asks it through `herdr-app` when one is open. A berth's label names its pane, and its space and tab, as it does under herdr, and a new workers' tab is called `workers`. With no window showing the berth, Herdr's own names stand, and `--focus` does nothing. Naming a pane needs the app at 0.1.17 or later.
- **The window that shows a yard.** The app picks a window by its home, and a window shows the hc session it was started in. A host that runs several yards gives each yard other than the default a window of its own, with the home `herdr-app-<yard>` beside the default home in `$XDG_CONFIG_HOME`, or in `~/.config` without it. The default window may show other yards too, each added to its session as a machine with `hc machine add --session <yard>`. The window then prefixes that yard's ids with the machine's name. So the adapter asks the default window, which `HERDR_APP_HOME` names where it is set to anything but a yard's own home, and then the yard's own window. In each, it looks for the space and tab that the berth's labels name, and the berth's terminal within them. The adapter made the space's id at random, so a terminal with the same id in another yard never matches. It names and focuses the berth by that window's ids for the pane, the space and the tab.
  A bare `herdr-app` command in any terminal of a yard reaches one window, and a program there can find that window by `HERDR_APP_HOME`. Where the folder of the yard's window home exists, the adapter sets the variable to it. The default yard's window home is `herdr-app`. Otherwise the terminal has no `HERDR_APP_HOME`, even where the user manager holds one, and the command reaches the default window. The adapter chooses for a berth when it starts or restores the berth. A terminal the window opens, and one restored as a plain shell, take the variable from the core, so the adapter chooses for them when `berth serve` starts the core. The adapter looks for the folder, not for an open window, because a window opens and closes while the terminals run. A yard given a window home later reaches it only from berths started or restored after that, and from its other terminals once the core restarts. Where the default window shows the yard as a machine, a command there needs the prefixed ids that `herdr-app ls` gives.
- **Restore.** herdr-core brings back only a terminal opened to be kept. A restart gives that terminal its id and labels back, with a bare shell. herdr-core brings back only a program that signs a resume report with its terminal's OSC 7577 token, and Claude Code sends none, so the adapter resumes its own seats. It withholds the token from every berth's command, so herdr-core never brings one back beside the adapter's restore. It opens every berth to be kept, and keeps the berth's command in a file under `berth/herdr-app/<yard>/` that only its user can read, because sign-on passes a seat's environment on the command line. The file is named for the terminal's id and its creation time, so a command never reaches a terminal it was not opened in. One call at a time restores a yard, under a lock in the same folder, so two calls never both type into one shell. The adapter reads `claude.session` or `codex.session` according to the agent in the kept command. herdr-core restarts its terminal with the shell in place of the berth's command, and the adapter acts once that shell sits alone in the foreground. `berth serve` resumes the yard's seats as soon as the core it starts holds them, and goes on as their shells settle until each one is resumed or marked, for up to two minutes. It waits for the core by the stamp on the core's lock, which the core writes once it holds it, because a core that finds its lock taken, even by a check, exits without serving. The next `open`, `name`, `list` or `close` resumes any seat the serve left, except `list --no-agent-state`, which leaves it waiting. The adapter hands the kept command and the seat's session to `sign-on --relaunch`, and writes the result to a private launch file. The shell sees only the command to run that file, which removes itself before launching the agent. The adapter runs `sign-on` in the user session's environment, because a caller may carry a Claude Code command meant for one launch of its own. While that session's `PATH` has no `sign-on`, the seats wait, and a later call resumes them. The berth's `BERTH_YARD` names the yard being restored, which `berth serve` and `berth list` take from their argument. The restored shell has already run its own start-up, which may set up a `PATH` and variables of its own. So whatever the adapter types into it starts under `env -i`, from the core's environment as `hc exec` reports it. From the shell it keeps only the variables herdr-core gives the terminal itself: its id, socket and scope, and the terminal's type and version. A restored seat then has the environment a new berth has. The adapter then starts `sign-on --pass-gate` for the berth in the background. Where `sign-on` refuses the command, or no command was kept, the adapter leaves the shell bare. It says on standard error why it left a shell bare, and which seats it started fresh. The terminal's `berth.restore` label names the shell the adapter acted on and what it did, so a later call leaves it alone. When `open` adopts a tender whose terminal is back at its shell, restored or not, it types the command in again. This restore can go once herdr-core resumes agents itself.
- **Lines of work.** A line of work is a label: an independent berth that opens apart starts one, and every other berth joins its opener's. `open` looks within it for a labelled tender, and closing a berth closes what it opened.
- **Status text.** herdr-core takes a terminal's status only from its own program, so the adapter keeps the text in the terminal's `berth.status` hc label instead. Herdr's own pane header does not show that label. The flake's `berth-pane` mod is a pane header that shows the berth's label as the pane's name, with the status text beside it. Clearing the text removes the label.
- **Package parameter.** herdr-core's package is a parameter, as herdr's is for its adapter.

## `sign-on`

A launch chooses its agent with `--agent claude` (the default) or `--agent codex`. Both share the memory floor, choice of frontend, checkout, relationship, role, actor, environment and placement. The launcher passes the prompt as one argument after `--`, or omits both for an idle seat.

### Codex

A Codex seat needs herdr or a caller in the herdr app. The host names a single executable or wrapper in `SIGN_ON_CODEX` (the Nix argument `codexCommand`), defaulting to `codex`. The launcher passes `--model` and `--add-dir` through and maps `--effort` to the `model_reasoning_effort` configuration key. It rejects `--settings` and `--threshold` before opening a berth.

Codex decides whether to ask about a folder or a hook. The launcher consults no trust store for it and sends no keys. It waits for the input box while the agent is active or at rest. Codex draws a line beginning with `›` between horizontal rules or on a coloured background. For the latter, herdr reports blank rows around the line, so the launcher also checks for the shortcuts hint in the footer. A selected answer can have the same chevron. A trust or sign-in screen stops the launch, and any screen still unrecognised at the startup deadline fails it too. The error identifies the folder and open berth without copying the screen, which may contain private text. A successful launch prints the berth id. In the app, a launch with a prompt waits for a verified session. An idle launch can return the id with a verified foreground process and no labels. This lets the caller send the first prompt. The session remains unknown until the hook reports it. In native herdr both agents register for automatic resume. Only Claude Code seats opt into the compaction mod.

For native herdr the host installs herdr's Codex integration in the seat's Codex home. Its SessionStart hook tells herdr which conversation belongs to the pane. A person decides whether to trust that hook. The host must make the same Codex home visible to `sign-on` on restore, through the pane's environment or the seat's `--env`.

- **A named conversation resumes by id.** The first assignment in the kept command, `BOATYARD_AGENT=codex`, selects the host's current `SIGN_ON_CODEX`. The adapter takes only a Codex session id from that pane. `sign-on` checks the ID against a single matching rollout under `CODEX_HOME/sessions` (by default `~/.codex/sessions`). It reads the last model from the turn context or applied thread settings. An unreadable or ambiguous conversation stops the restore. `resume` and the id replace the launch prompt, and a steward's id is followed by a prompt of its own, as *A resumed steward* says. The launch effort stays. Codex restores extra workspace roots from the conversation itself. Repeating `--add-dir` would ask it to confirm them before it knows the workspace.
- **An unused seat can start afresh.** Codex can show its first prompt before reporting an id. Where native herdr has none, the adapter's private command file dates the launch. A history entry or rollout as new as that file, even for another seat in the same home, makes recovery ambiguous. The berth says why it stopped. With no such activity the original flags and prompt run again. A folder or a time never selects a conversation.
- **The restore watcher sends no keys.** Even a `sign-on --pass-gate` started by the shell consults the saved agent before it looks for a gate. For Codex it waits for the input box and logs a dialog for a person to answer.

### Claude Code

`sign-on` launches Claude Code in a berth:

1. It refuses to launch into a folder that Claude Code does not trust, and names the folder. Claude Code asks about such a folder before it reads its hooks, MCP servers and local permissions, and those may have been written by someone other than the person running the seat. A person decides what a folder may run, so sign-on never records trust in Claude Code's config. A person opens the folder in Claude Code once, reads the dialog and answers it. sign-on reads trust as Claude Code does. A folder is trusted when it, or a folder above it, is trusted in Claude Code's global config, looking no higher than the first folder that holds a `.git`. So trust in a folder covers the plain folders inside it, but each git repository needs trust of its own.
2. It asks `berth yard` which yard it is in, so that it works from a pane that is not a berth, then opens a berth through `berth open`.
   It opens the seat in its caller's own frontend. A host may set one `BERTH_BACKEND` for its whole session, and that value also reaches the panes of the other frontend. So a caller with `HC_TERMINAL_ID` gets the herdr app and a caller with `HERDR_PANE_ID` gets herdr, whatever `BERTH_BACKEND` says. A caller with both gets herdr, because herdr's panes inherit an app terminal's variables when herdr runs inside one. Where the caller's pane overrides `BERTH_BACKEND`, `sign-on` also drops the inherited `BERTH_YARD`, which named a yard of the other backend, and says on standard error what it did. A caller in no pane gets the backend `BERTH_BACKEND` names. A caller who wants a seat in the other frontend signs it on with its own pane's variable unset.
3. It starts the configured Claude Code command in that berth, opted in to the compaction mod.
   It gives the seat a bd actor of its own, its relationship and a random suffix, in `BEADS_ACTOR`. boatyard tells seats apart by their claims, and bd otherwise claims as the git user, which makes every seat the person who runs the host. `sign-on` derives the actor and does not ask the host for one, because a host sets one environment for every seat. An `--env BEADS_ACTOR=…` on the launch wins.
   It tells the seat its role in `BOATYARD_SEAT_ROLE`, so a hook in the seat reads the role rather than inferring it. The role is one of five:

   - `person`: a seat a person works in.
   - `worker`: a seat started to work one brief in an effort.
   - `steward`: a seat started to drive an effort from its top bead.
   - `desk`: a seat with a standing role, such as one that answers in its project's channel.
   - `scheduled`: a seat that a timer or scheduler started.

   A launch may name the role. Without one, a worker is a `worker` and every other seat is a `person`'s. `sign-on` always sets the variable, so a seat never inherits its caller's role. A seat with no role set is one a person works in, so a check that reads the role fails open. A host that starts a seat without `sign-on` sets `BOATYARD_SEAT_ROLE` in the seat's environment itself. The prefix on `BEADS_ACTOR` names the berth's relationship, not the seat's role, so nothing reads a role from it.
4. It gets past the startup gate: `berth wait-text` for the gate's text, with a `berth read` for the trust dialog while it waits, then `berth read` before every `berth send-key Enter`. It presses Enter only while the gate is on the screen and sign-on recognises nothing else there. `wait-text` cannot tell when the gate has gone, because it searches recent output, so the screen says it cleared.
   On Claude Code's trust dialog, or on a screen it does not recognise before its first Enter, sign-on sends no key. It leaves the berth open and exits non-zero, naming the berth, the seat's folder and what it saw. A person decides what a folder may run, so sign-on never answers the trust dialog.
   With no gate configured, it still looks for the trust dialog, because step 1 reads the config that sign-on finds, and the seat may run on another. It returns once the agent is at rest or blocked, or is active with Claude Code's input box on the screen. A backend may call a starting agent active before it has read the screen, so active alone does not say that no dialog follows.

The host supplies the site-specific parts as configuration:

- the Claude Code command, including any wrapper, environment setup and flags;
- the startup gate's text, because the gate comes from the host's flags. With none configured, `sign-on` returns once the agent has started, and the steward finds a gate nobody configured as a blocked agent;
- the MCP start-up timeout;
- how long an agent may take to show its gate, or to show at all;
- the memory the host must have available before a seat starts, 8 GiB by default.

`sign-on` checks that memory before it opens a berth. Below the floor it opens nothing and exits with status 75, so a caller can tell "not now" from a failure.

Each launch states its own relationship, working directory, label and prompt. A launch with no prompt leaves the seat idle at its prompt, past its gate, until a person types. An independent launch may ask to open beside its caller, or in a tab near it. It may ask for focus, so that a caller such as a desktop shortcut lands the person on the seat as soon as it opens. It may name the seat's role, and add a model, an effort level, an extra working directory, environment variables, a settings file and a compaction threshold. A steward's settings file lets it run `sign-on`, and a worker gets none.

A seat is born in its repository's main checkout, never in a linked worktree. Claude Code reads its instructions, skills and trust state from the launch directory and cannot re-read them after a `cd`.

A host that starts long-lived agents from a script calls `sign-on` there too, so the gate logic exists once.

`sign-on --pass-gate [<berth>]` runs step 4 alone, on a seat that is already starting in a berth. Each adapter starts it for the seats it resumes. herdr restores any other Claude Code by typing `claude --resume` into a fresh shell in its pane, so it stops at its gate. A host's shell can start `sign-on --pass-gate` in the background from that pane, and it waits for the gate as a launch does, with the same gate text and limits.

- One run at a time acts on a berth, and a second exits 0 at once, because an Enter too many would answer whatever the seat shows next.
- With no berth named, it acts on the caller's own: `BERTH_ID`, or else the herdr pane in `HERDR_PANE_ID`. A resumed pane keeps only what herdr's server environment held, so where `BERTH_BACKEND` is unset and `HERDR_PANE_ID` is set, it takes herdr as the backend.
- It exits 0 once the gate has cleared, 1 when it is stuck, and 2 on a usage error.
- It prints nothing, because whatever it wrote would land on the seat's screen. Its failures go to the system log through `logger` with the tag `sign-on`. On Linux that is the journal, read with `journalctl -t sign-on`. On macOS it is the unified log, which `log show` reads. A failure names the berth and what it showed, and leaves the berth for a person to pass by hand.
- A usage error goes to standard error, because it is a fault in the caller's script.

`sign-on --relaunch <session>` makes a seat's launch command again, for a backend that restores the seat. It reads the command from standard input and prints the new one, each word ending in a null, so a seat's environment never reaches an argument list. No message repeats any of the command.

For Codex the rules are under [Codex](#codex). For Claude Code the following rules apply.

- **The Claude Code command is the one `sign-on` launches seats with now.** `sign-on` swaps it only in a command it wrote itself, which it knows by the `BOATYARD_COMPACT_THRESHOLD` it sets on every Claude Code launch. The environment, the role and the flags stay.
- **A session with a transcript is resumed.** `--resume <session>` takes the place of the prompt, which `sign-on` puts last, after `--`. It refuses a command with more than a prompt there. Claude Code keeps transcripts under its config folder, which is the command's `CLAUDE_CONFIG_DIR` where it sets one.
- **A session with no transcript never took a turn, so its seat starts afresh** with its prompt. An empty session does the same. A resume's last word is the session, which tells a caller the two apart.
- **The model is the latest version of the family the session is on.** Claude Code resumes a session on the version it last used, unless `--model` names another. So a resume names the family of the session's last answer, which holds a change of model made during the conversation. It names the family by its alias, such as `opus`, even where the launch named an exact version. A suffix such as `[1m]` stays while the session is still on the family it was launched with.
- **An alias can still give an older version.** Claude Code reads what an alias means from a cached catalogue, which may be older than the installed release. Whether it uses the catalogue is a Claude Code setting, which the host owns.

## Compaction

A mod in the plugin compacts a session at the end of a turn once its free context falls below a threshold. The next message then lands on a lean context, rather than the session drifting into Claude Code's own auto-compact mid-turn.

- **The engine supplies the figures.** At the end of each answered turn of the main loop, the mod reads the context fill and the auto-compact point from the session. It compacts with the same call that `/compact` makes.
- **The figure is free context before auto-compact,** as a whole percentage of the space usable before auto-compact. A session with auto-compact off measures against its whole window.
- **A turn with no figure is left alone.** The engine has none until a session's first response, and none straight after a compact, so the mod never compacts twice running. It does not compact after an interrupted turn, which the person is about to follow up, or at the end of a subagent's turn.
- **A session is left alone unless it has opted in,** so a person's interactive session is never compacted by surprise. Setting `BOATYARD_COMPACT_THRESHOLD` in a session's environment opts that session in. A whole number gives the session its own threshold, which wins over the plugin setting, and an empty value keeps the setting's threshold. `sign-on` sets it for every Claude Code seat it launches, to the launch's compaction threshold or else empty. Any other value is logged and ignored, and the session stays opted in at the setting's threshold.
- **The opt-in survives a resume.** A multiplexer may resume a session in a new process without the environment it launched with. So the mod keeps a session's `BOATYARD_COMPACT_THRESHOLD` in the plugin's own store under the session's id, and a session without the variable takes the value kept for its id. A session that never had the variable has nothing kept, so a person's session stays out after a resume too. A session that draws nowhere keeps nothing.
- **Plugin settings can opt in every session and set the threshold.** `compactAtRest` is off by default. The threshold is 70 by default.

## A resumed steward

A multiplexer that restores its session resumes each seat's conversation in a new process. The steward's wake ritual tells a fresh start from a compaction by whether commy is bound, and a resumed seat's commy comes back bound. So a resumed steward is told to run the whole ritual.

In Claude Code the plugin's mod tells it:

- **The mod marks a steward when the steward skill loads,** never by its claim on a top bead, which a seat also holds while it musters the effort. It keeps the mark in the plugin's own store under the session's id, which a resume keeps.
- **On a resume of a marked session, the mod submits one message.** It tells the seat to run the wake ritual's reachable half, then its reconstruct half. A worker, a person's session, a fresh start and a compaction get nothing.
- **The message waits until the session's interface has mounted.** Claude Code runs its start hooks before that, and refuses a prompt until it has. A resumed session with no interface, such as a `-p` run, gets nothing.

In Codex `sign-on --relaunch` tells it:

- **The message is the prompt of the `codex resume` command.** It names `$boatyard-steward`, which loads the steward's instructions again.
- **The role in the kept launch command marks a steward.** A seat launched as anything else gets nothing. That includes a person's seat that took an effort over in place, so the person there tells it to run the ritual.
- **A seat that starts afresh gets its launch prompt alone.**

## A compacted seat

Claude Code keeps only the start of a loaded skill when it compacts a session, and tells the session not to load the skill again. The steward and worker skills are longer than what survives, so a compacted seat would run on the rules it remembers. The plugin's mod gives it the whole skill back, whatever text survived the cut. The muster skill is short enough to survive whole, so the mod leaves a mustering seat alone.

- **The mod records a seat's skill when the steward or worker skill loads.** It keeps the skill file's path in the plugin's own store under the session's id.
- **On a compaction of a recorded session, the mod adds one line of context.** The line tells the seat to read the whole skill file again with the Read tool before it acts. The line arrives with the compaction, so it needs no new turn. Any other session gets nothing.

## A viewer its effort has outgrown

A steward answers most messages without running its wake ritual, so it doesn't notice that its bead viewer has stopped suiting the effort. The plugin notices for it, and the steward still chooses the layout.

- **A command hook judges the viewer as each turn ends.** It runs in the background, so a slow or missing `berth`, `bd` or `bdi` never holds up a turn or fails one. Where it cannot read something, it says nothing. It is not part of the mod, so it also runs where a host's managed settings keep the mod from loading.
- **It acts only for a seat that holds an effort and has a viewer.** That is a steward, or a seat mustering an effort it will steward. The session holds an effort where a bead in progress names it in `agent_session` and carries an `effort_slug`. The viewer is the seat's tender with the seat's own label. What the hook says points at the file with the fitting rules, so a seat can act on it without the steward skill loaded.
- **It reads the tree in the project whose tracker holds the top bead,** which may not be the project of the seat's directory. `bd where` gives that tracker.
- **It works out what the viewer can show from its size and the effort's tree.** It counts the titles cut too short to tell their beads apart and the open beads that do not fit, and sees whether most of the viewer is blank. It reads no screen, because a viewer in a hidden tab may still be drawn at an old size. The widths it allows for branch lines, ids and counts are how bdi draws a tree, and need to follow bdi if that changes.
- **It speaks only where another layout would do better,** so a tree that no layout can hold does not nag. The seat then gets one message with what does not read, which wakes it if it is at rest.
- **It says the same thing once.** It speaks again once the tree or the viewer's size has changed by more than a few beads or cells.
- **A person's layout is never judged.** Where `berth rearranged` prints `yes`, the hook records that on the top bead as `viewer_rearranged`, and is silent for the rest of the effort. It is silent too on `unknown`, and where no size is known.

## Agent state under the herdr app

The herdr app's backend, herdr-core, takes a terminal's agent state only from what its program reports over OSC 7501. It never reads the screen. Claude Code reports its own state, but only when the terminal answers its startup probe within two seconds. A slow start, such as a resume with a large transcript, misses the probe, and the session reports nothing for its whole life. So the plugin's mod reports for it.

- **The mod reports only what Claude Code already knows.** On Claude Code's own events it writes the state to the session's terminal: idle at a session start, working at a prompt, blocked on a permission prompt or a question to the person, working again once the blocked tool has run, done when the turn ends, error when it fails, and clear when the session ends. A compaction reports nothing, because it can come in the middle of a turn. An idle prompt after an interrupted turn reports idle.
- **The report goes to the Claude Code process's own tty.** A hook's child process has no controlling terminal, so it writes to the device that `ps` names for the session's process.
- **The mod records the session id on the terminal** as the hc label `claude.session`, at each session start but a compaction's, so a `/clear` relabels the terminal with its new id. Like herdr's own agent session, it stays after the agent leaves.
- **It acts only in an app terminal.** It acts where `HC_TERMINAL_ID` is set and `HERDR_PANE_ID` is not. herdr panes inherit the app terminal's variables when herdr runs inside one, and herdr has its own integration.
- **A report that fails is logged to the debug log,** and the session carries on.

## Skills

| Skill | Role | Invocation |
|---|---|---|
| `steward` | Drives one multi-agent effort from its top bead. | model-invoked, so `muster` can load it. Its description says to use it only when invoked by name, or when `muster` hands an effort to the seat it runs in. |
| `worker` | Executes the work one brief hands off, as a berth in an effort. The steward starts it with `sign-on`, posts its brief, then types `/boatyard:worker <topic>` into its berth. | slash only |
| `muster` | Turns a body of work into an effort a steward can drive cold, then hands it to a steward. A seat a person works in takes the effort over itself, by loading `steward`. A seat with a standing role, such as one that answers in its project's channel, hands the steward's start back to the seat that asked it, which starts the steward on its own host. Acting on its own judgement, or on a person's direct ask, it launches a separate steward with `sign-on`. Where the host requires the human's go-ahead before work starts, and no person gave it in the seat's own berth, `muster` files the go-ahead as a question bead labelled `go-ahead`, which the top bead depends on, and starts no steward. The seat that asked for the work watches that question, and starts the steward on its own host once the question closes with a yes. | model-invoked, so an agent told to start an effort can run it from its own seat. Its description says to use it only when invoked by name. |
| `file-beads` | Files work as outcome beads that meet the bar, wired to the outcomes they need and reviewed. It starts no seat and needs no go-ahead, because filing is not building. | model-invoked, so any seat asked to file work loads it on its own judgement. |
| `tally` | A read-only roll-up of every live effort and what each needs from a human. | model-invoked, so plain questions reach it. Its description says "boatyard" and "effort". |

An effort is its top bead and everything that bead depends on, followed transitively across trackers. The top bead states the outcome the effort delivers, and parent links put nothing in an effort. `muster` adopts or files the top bead rather than creating an epic to anchor the effort. Its work is filed as observable outcomes, each wired to the outcomes it needs, and the graph ends where the effort's outcome is observed. Each release, each deployment to each host, and any other project's deploy the evidence relies on is a bead in the effort, and a bead that is true only after a release or deployment sits downstream of it. A release belongs to the product and may carry several efforts' work, so an effort joins the product's open release bead or has one filed, names no tag, and never invents a release of its own. Where the release runs through a formula that cannot be poured yet, a plain bead stands in. A bead that others hang off is an outcome with evidence of its own, never a bare epic, and no bead is the parent of a bead it depends on. The steward is started with the top bead, and the effort's slug, index line and berth are keyed on it. The effort ends when someone who has seen the evidence for its outcome closes the top bead.

The bar that each bead, the graph and the top bead meet is written once, in `references/good-bead.md`, and `file-beads`, `muster` and the steward all read it. It also holds for beads filed with no effort behind them, apart from the rules it marks as an effort's.

The method for getting from work to reviewed beads is written once too, in `file-beads`. It finds the outcomes the work names, works out the intermediate outcomes between them and the goal, agrees other projects' slices in their channels, wires the beads, has them reviewed and records that they passed. A filer never splits a single outcome, because the worker that takes it sees the seams. The review scales. A single bead with no dependencies, which no other bead waits on, gets a self-check, and anything larger gets a throwaway subagent. `muster` follows `file-beads` for an effort's work and keeps the top bead, the readiness gate, the go-ahead and the handover. The steward follows it for work it discovers, and keeps how a change asked of a live worker is wired to its delivery gates.

The slash-only skill sets `disable-model-invocation: true`, because plugin skills cannot be disabled one at a time. Claude Code then refuses it to the Skill tool, so only a typed command or a launch prompt starts it.

The `codex-skills` package exposes the shared instructions through `$boatyard-muster`, `$boatyard-steward` and `$boatyard-worker`. A steward records its own thread and the terminal that `berth id` reports, even when started by hand. A Codex worker checks its thread against the session that `berth list` reports before claiming. The host can bind the commy actor at launch. A fresh steward still registers and subscribes before reconstructing the effort. The host delivers wake events to the same thread. After compaction the installed instructions direct the seat back to its current skill.

The skills contain no multiplexer syntax. They call only `sign-on` and `berth`. Coordination runs over [commy](https://github.com/CodeForBreakfast/commy), with each effort indexed in a `boatyard` topic in its project's channel, and the [beads](https://github.com/gastownhall/beads) graph is the system of record. A worker records its berth id as `agent_pane` and its agent session as `agent_session` on the bead it is working, so bead viewers can draw the seat against its work. A steward claims its top bead, and so does a seat mustering an effort it will steward, so `tally` on any machine can tell a running effort from a parked one. A steward paces its seats to the host's available memory, with no fixed limit on seats. Each heavy job takes a slot, as *Heavy-job slots* says, and also finds idle CPU and available memory before it starts. Stewards that share a host coordinate in one topic per host in `#general`.

A steward fits its bead viewer to its effort's tree by judgement, with no table of sizes, until a person moves or resizes the viewer. A seat that musters an effort it will steward opens the viewer itself, as soon as the top bead exists, so the person can watch the graph being built. It reads the top bead in the viewer before it files any other bead, and takes each step up to there in a command of its own, because a seat that already knows the whole graph tends to file it in the command that opens the viewer. `berth open` reports a viewer that fails to launch, and the read finds one that stays up and shows no tree. Neither stops the muster. bdi folds away a tree with no live agent, so the seat first claims the top bead, names its berth and session on it, and names its berth after the effort. The steward's start-up then finds that claim and that viewer already its own. A seat that stops before it takes over gives back all of it, and clears the slug of an effort that is not yet ready to drive, so `tally` does not offer to start it. Closing a steward's berth closes the viewer and what `berth` knew of it, so a person's change is recorded as `viewer_rearranged` on the top bead. Every later steward of the effort reads that before it opens a viewer, and then asks for no layout. An `unknown` from `berth rearranged` is not recorded, because a record lasts for the whole effort.

Readiness comes from `bdi`, the reader in [beady-eye](https://github.com/CodeForBreakfast/beady-eye), because an effort's edges cross trackers and `bd ready` and `bd blocked` do not follow an edge into another tracker. The steward and `muster` judge from the top bead's tree in `bdi` what can start, what waits and what is in delivery, and `tally` reads every effort through it. `bd` stays for looking a record up by id, label, metadata or closed status.

Every wait on a person is marked and watched. A question is a bead labelled `human`, an action only they can take is filed where the host keeps their actions or else as a bead labelled `human` in the effort's own tracker, and a gate whose next move is theirs carries `human-move`. A gate never carries `human`, because answering or dismissing such a bead closes it. Nothing meant for a person goes through commy, which carries only traffic between agents. The steward watches each wait while it runs, and hands the watch to whoever the host names when it parks or finishes. The host's instructions decide where a bug that a seat finds or hears of goes.

Pull requests are GitHub's. The skills read, wait on and merge them with `gh` and bd's `gh:pr` gates, so a repo hosted anywhere else takes its work by a direct push.

### An effort its host holds

A host may want an authorised effort to wait. It says so with the metadata key `effort_hold` on the effort's top bead, before the first start or after the effort was parked. Any value means held, and the value is the host's reason in words. Removing the key releases the effort. Whoever set it removes it, apart from a seat acting on a person's direct word.

- **The steward's own check guards every start.** It comes first in the reachable half of the wake ritual, so it runs on a fresh launch, a handover from muster and a multiplexer restore, before the steward posts or claims anything. A steward that was already running when the host set the hold carries on, so the host asks it to park.
- **A restored steward parks a held effort,** because its workers may have come back with it.
- **Whoever starts a steward reads the hold right before,** `muster` and the seats it hands a start to included, because a host can set it after the go-ahead.
- **No code or skill decides anything from the value.** `tally` prints it, and gives no line to start the effort.
- **A hold that can't be read is reported,** and never taken as no hold. `references/effort-hold.md` holds the one command that reads it, which prints `not held` only for a bead it has read.

### The agent an effort's steward runs on

The metadata key `effort_agent` on the effort's top bead names the agent its steward runs on, `claude` or `codex`, as `sign-on --agent` does. It is the only record of the choice.

- **`muster` writes it and starts the steward from it,** and `tally` builds the restart line from it, so a program that runs the line keeps each effort where it was put.
- **With no key, the steward runs on Claude Code.** With any other value, `tally` gives no line and names the effort on standard error, because starting either agent would be a guess.
- **Setting the key again moves the effort at its next start.** A steward that is already running stays where it is, and one that a multiplexer restores comes back on the agent it was launched with.

### The review record

A bead shows whether its current text has passed the review in `file-beads`. The steward briefs a worker only on a bead whose record is current, and has any other bead reviewed first.

- **The record is a fingerprint of the text that passed,** kept as `reviewed_text` in the bead's metadata, in the bead's own tracker. `bd` lets any seat edit a bead directly, so nothing relies on the editor clearing the record. A reader takes the fingerprint of the text as it is now, and the record counts only while the two match.
- **The fingerprint covers the title, description, design and acceptance criteria.** Those say what the bead asks for, which is what the bar judges and what a worker is briefed from.
- **Edges don't count.** Delivery, questions, change beads and splits all add edges to a bead as it is worked, so every claimed bead would read as not reviewed. The review of a new bead covers the edges it adds, at both ends. Notes, labels, status and other metadata don't count either, because seats write them as they work.
- **`bead-reviewed <bead>...` reads it.** It prints a line per bead, and says of a bead that is not reviewed whether no review is recorded or the text has changed since. It exits 0 where every bead is reviewed, 1 where one is not, and 2 where one could not be read, so a tracker that fails to answer never reads as either.
- **Recording takes the fingerprint of the text that was reviewed.** A seat takes it before the review reads the bead, and `bead-reviewed --record` refuses it once the text has changed, so an edit made during the review is never recorded as passed.
- **A seat records only in its own tracker.** It reads another project's bead as `<project>:<bead>`, through `bdi`, and asks in that project's channel for the review.

## Heavy-job slots

A heavy job is a build, a full test suite or a flake check. Each seat reads the host for itself, so several can see room at the same moment and start together. `heavy-slot <command>` limits how many heavy jobs run at once on a host, whichever project or effort their seats belong to.

- **A host has two slots until it says otherwise.** The count is a number in `~/.config/boatyard/heavy-slots`, or under `XDG_CONFIG_HOME` where that is set. It is a file and not a variable, so every seat reads the same count, and a change reaches jobs that are already waiting. A lower count stops no running job, and no job starts until fewer run than the new count.
- **The slots belong to one account, until the host is set up to share them between its accounts.** They live in the account's state folder, `~/.local/state/boatyard/heavy-slot`, or under `XDG_STATE_HOME` where that is set, so the project a seat works in makes no difference. A host with one account needs no setup. Every seat must see the same folder and the same processes, so a seat in a sandbox that hides either cannot share the slots, and nor can the accounts on a host that hides one account's processes from another.
- **A host shares its slots between accounts through one folder, `/var/lib/boatyard/heavy-slot`.** Where it exists, every account keeps the records of its jobs there, so one queue covers them all. The README says how to set it up.
  - Only root can make the folder, so no account can set the sharing up for the others. After that, no account needs root.
  - An account writes and removes only the records of its own jobs, and the folder's sticky bit holds it to that. Where a job has ended, its record counts for nothing at once, whoever reads it, and goes when its own account next reads the slots. So a slot frees itself even where nothing of the other account is left running.
  - An account reads the others' records, because `--list` shows every job. They hold each job's command, folder, memory need, `--when` test, berth and Claude Code session, and what a Nix job is building on other machines. The history stays in each account's own state folder.
  - An account can hold up the others' heavy jobs by taking slots or memory, so a host lets in only accounts it trusts that far. It gains no way to read their files or to signal their jobs.
  - A record is read only up to 256 KiB, and a longer one counts as damaged. One huge file could otherwise use up a reader's memory while every account waits for the lock. `heavy-slot` keeps its own records under the limit by shortening a very long command, folder or test there. The job still runs what it was given.
  - A message names a damaged record in printable ASCII, with any other byte written as in `\x9b`. The name could otherwise send a command to the reader's terminal.
  - No text in a record reaches the reader's terminal with a control character in it. `--list` prints a space in its place, and so does an error that Perl itself raises about a record. `--bookings` and `--withdrawals` print it escaped, as in `\u001b`.
  - An account that the folder shuts out is refused. Slots of its own would let the host run more jobs than it has slots.
  - One count holds for every account, in `/etc/boatyard/heavy-slots`. Each account's own file is ignored.
  - This works on Linux. Sharing between accounts has not been tried on macOS, where the slots work for one account.
- **Jobs start in the order they asked.** `--alone` asks for the host with no other heavy job on it. Such a job waits at the head of the queue until every slot is free, so later jobs cannot starve it. A job that has stopped while it waits or tests the host, as after Ctrl-Z, keeps its place but holds nobody up.
- **A slot is a count of living jobs, not a lock that a process holds.** A lock held by the command would free the slot while the job ran on, where only the command was killed. A lock the job inherits would last as long as any service the job left behind.
- **A job runs in a process group of its own, and holds its slot while any process in that group lives.** That covers a child that outlives a killed parent, and a job that outlives its seat. A process that moves to another group holds no slot, though the job's memory limit still covers it. That is right for a service. It also means that a signal sent to `heavy-slot`, which goes to the job's group, misses what a script inside the job started through `timeout`, because `timeout` makes a group of its own.
- **At a terminal, a job behaves as it would without `heavy-slot`.** Being in a group of its own would cut it off from Ctrl-C, Ctrl-Z and typed input, so `heavy-slot` passes the terminal to the job and back.
- **Nothing has to clean up.** Whoever next reads the slots finds the jobs that have ended and records them. A process is known by its id and its start time together, so an id that is used again does not keep a slot taken.
- **Every end is recorded, a killed job's included.** A small process apart from the seat notes once a second that the job still runs. Where even that is killed, as by a restart of the host, the last note stands as the end. `--history` prints a line of JSON for each job that has ended, with `waited_seconds` and `held_seconds`. A job that gave up while it waited has no `held_seconds`. A command of tens of thousands of characters is cut short there. A record that is damaged, or a history that cannot be written, costs that line and a warning, and never holds up a job.
- **`--memory <GiB>` states what a job takes at its peak, and the host keeps that much for the job until it ends.** A job that has just started has not taken its memory yet, so the memory that shows as available may be spoken for. A new job starts only where its need fits in what is available, less an eighth of the host's memory, less what each running job was promised and has not taken.
  - The promise lies on the job's record, so every account that shares the slots counts it, and it ends with the job.
  - What a job has taken no longer shows as available, so only the rest of its promise is taken off. A job's memory is what its processes hold that is not a copy of a file: the group's, those of any process they started, and on Linux those of the Nix daemon that builds for the job. Memory that cannot be traced to its job is counted twice, once as taken and once as promised, so a job may wait longer than it has to. There are two such cases:
    - A process that forked and has run no program since shares memory with the one it came from, and each reports all of it. Counting both would give away memory that the job has yet to take, so only processes that have run a program are counted. A job whose forked workers take memory of their own is therefore promised more than it still needs.
    - On macOS, what Nix's daemon takes for a job is not counted, because macOS hides which client the daemon works for.
  - Memory that a program has freed for Linux to take back later, with `MADV_FREE`, reads as available and as still taken. Where a job frees much that way, a new job can be given memory that the first may take again.
  - An eighth of the host's memory is never promised, which leaves room for everything that is not a heavy job to grow. So the needs of the jobs that hold memory never add up to more than the other seven eighths, even where a Mac says it has more available than that.
  - A job that needs more than those seven eighths is refused at once.
  - A job that names no need counts as 8 GiB, or as half the host's memory where that is less. That is meant as a peak, so most builds and test suites stay under it. Half leaves a small host able to run the job beside its own system.
  - A job that waits for memory lets later jobs that fit go ahead, whatever their `--when` tests say. An `--alone` job keeps the slots empty instead, as it does where its test fails.
  - A Nix job keeps its memory while it builds on another machine and holds no slot, because the build may come home and take it.
  - A job inside a job shares the outer job's memory, so the outer one states the need of both.
- **A job that takes more than its need is stopped, with everything it started.** The promise only decides what starts. One job that outgrew its need could still use up the host, and the kernel might then kill the owner's desktop before the job.
  - **On Linux the kernel enforces the limit.** While the job still waits for its first instruction, `heavy-slot` has the account's own systemd move it into a scope. The scope's memory limit is the job's need, and it may use no swap. Once it passes the limit, the kernel kills all of it at once. None of this needs sudo.
  - systemd accepts a limit that the host can't enforce. So `heavy-slot` reads the limit back from the kernel before the job starts. It asks for no limit where `vm.panic_on_oom` is 2, because the kernel would then crash the host at the limit.
  - What a job writes to files counts too, until the disk has taken it. Linux slows such a job down, but not at once. So a job that writes much faster than its disk can be stopped while it holds little memory of its own, and a small limit makes that likelier. In a trial, a virtual machine with 8 GiB of memory wrote a 3.5 GB file three times at each limit. The job was stopped every time at 0.25 GiB, once at 0.5 GiB, and never at 1 or 2 GiB. We don't have the kernel slow a job down as it nears its limit, because one that outgrew its need would then crawl on instead of being stopped.
  - Where the kernel can't hold the job, `heavy-slot` tells the seat why, and watches the job as it does on macOS. Refusing the job would stop every heavy job on a host that nobody has set up yet.
  - **macOS has no kernel limit for a whole job.** `taskpolicy -m` sets one for a single program, and in a trial on macOS 27 a child that the program forked escaped it. So the process that stands apart from the seat reads the job's memory each second, asking the kernel about each of the job's processes in turn. It asks through macOS's own `/usr/bin/perl`, whichever perl runs `heavy-slot`, because Nix's perl has no `syscall` on macOS. It kills them all where they hold more than the job's need. A job can therefore pass its limit for a little over a second, or for longer where the Mac is so busy that the process gets no turn. One that takes 2 GiB a second can be over by about that much.
  - **The limit covers more than the group that holds the slot.** A process that has moved to a group of its own, as under `timeout`, holds no slot but is still under the limit, and is stopped with the job. On Linux that lasts as long as the process does. A service that a job leaves behind therefore keeps the job's limit, though the host no longer sets memory aside for it.
  - The watch knows a process as the job's by its group or its parent, and remembers it from then on. So it misses one that leaves the group and loses its parent before the next look. It ends when the job gives up its slot. Where it stops a job, it also stops what is in any group that one of the job's processes made.
  - Neither covers what the job asks another service to start, such as a build by the Nix daemon or a container.
  - A scope is no part of the service that the seat runs in. So where systemd runs that service for the same account, stopping it stops the scope too. A service whose `KillMode` leaves its processes running leaves the job as well. A service that ends by itself leaves the job running, as any seat does.
  - The scope belongs to the account's user manager, so the job ends where that does, at the account's last logout unless it lingers.
  - The process that stands apart from the seat finds out whether the job was stopped for memory, and `heavy-slot` tells the seat. The job's first process can end by any signal, or by itself, before the kernel gets to it. So `heavy-slot` asks the kernel rather than judging by the job's status, and always exits 137. Where the whole host runs out of memory, the kernel may kill a job that kept to its need. The seat is then not told that the job passed it. `heavy-slot` tells the two apart by the kernel's count of limits reached, because a job's peak also counts the files it read and wrote.
- **`--when <test>` tests the host with the slot taken, and gives the slot up where the test fails.** A reading from before a long wait for a slot is stale by the time the job starts. But a job that keeps its slot while the host has no room for it blocks smaller jobs that would fit. So the job lets later jobs go ahead and tries again after 15 seconds. The time counts as waiting. A job that needs more room than the host has can wait a long time behind smaller ones, and `--list` shows that it waits for the host. The caller supplies the test, and apart from memory `heavy-slot` holds no rule about the host.
- **Of the jobs that wait for room, the first that asked and fits starts first.** Without this rule, whichever job happened to test the host at a quiet moment would start, and the oldest could wait without limit.
  - A job whose test is the same as an earlier job's, word for word, waits behind it and does not test the host. It needs the same room, so it could start only where the earlier job could. An earlier job that waits for memory does not count here. There is no limit on that wait, because it costs the later job nothing.
  - Two tests that differ can still wait for the same thing, such as idle CPU. So where a later job's test passes, it gives the slot up, and each earlier job tests the host at once. The later job starts where theirs fail and its own passes again. A job too large for the host therefore costs a later one a few seconds, not its turn.
  - An `--alone` job takes no part in this. It needs empty slots as well as room, and the next rule says how it waits.
- **An `--alone` job whose test fails keeps the slots empty for up to 5 minutes.** If it gave way at once, it would have to wait for every slot to empty again, and on a busy host it might never run. So it tests again about a second later, and no later job starts. Empty slots cost the host work, so after 5 minutes it lets later jobs go ahead for 15 seconds. Then it is first in the queue again, waits for the slots to empty, and has another 5 minutes.
- **A quiet time keeps the host for the jobs it was booked for.** `--alone` empties the host now, and cannot promise a later time or keep the host between two jobs.
  - A booking is a file beside the job records, so it covers the same accounts as the slots and needs no setup of its own. The folder's sticky bit lets only its own account end it early. An account that the folder shuts out cannot read the bookings, and root can.
  - A booking counts for nothing once its end has passed, whoever reads it. So a seat that has gone holds the host no longer than it booked.
  - Two quiet times never overlap. The second is refused and told which one it meets, because the jobs of both would each expect the host to themselves.
  - A job names the booking it belongs to with `--during`. The seat's session or berth could have told `heavy-slot` that, but a booking may be for several seats' jobs, and not every job of the seat that booked belongs to it. The id is no secret, so a job of another seat could use it. It would have to do so on purpose.
  - A held-back job keeps its place in the queue and holds nobody up. A job whose test of the host is running when the quiet time starts gives its slot up when the test ends.
  - A `--during` job whose booking has ended is refused, because a timing run on a busy host gives a wrong answer and no error.
  - A job that is likely to run on into a quiet time is not held back. `heavy-slot` does not know how long a job takes, and a guess would leave slots empty. `--list` shows whoever booked which earlier jobs still run, and `--alone` waits for them.
- **A withdrawn host starts no new heavy job until it is put back.** Its owner may want it back at any time, or have to take it down, and cannot say for how long.
  - `--withdraw` writes a file beside the job records, so it covers the same accounts as the slots and lasts through a restart. It is no booking, because a booking has an end, may not overlap another, and lets its own jobs start.
  - Any account that shares the slots can withdraw the host, because it could hold up the others' jobs anyway by booking. The folder's sticky bit lets only that account or root undo it. A seat of another account therefore cannot put a host back while its owner still needs it.
  - Each account withdraws the host for itself, and the host stays withdrawn until none does. Otherwise the first to finish with the host would put it back for the others too. So root's own `--put-back` leaves the others' withdrawals, and root names an account to undo that one's.
  - The seats and the person on one account share one withdrawal. A second `--withdraw` there keeps the first, with its reason and start, and says so.
  - The file alone withdraws the host, whatever it holds. A record that is lost in a crash, or that the reader may not open, costs the reason and does not put the host back.
  - A held-back job keeps its place in the queue, as in a quiet time, so a job that can run only there starts once the host is back.
- **On a Mac, `mac-has-room` reads the host, for `heavy-slot`'s memory, for `--when` and for `sign-on`'s memory floor.** Linux reports the memory that new work can take without swapping, and macOS does not. The percentage macOS gives as free counts every program's memory, because it could be compressed. So `mac-has-room` works the figure out from `vm_stat`: the pages macOS can drop at once, and what compressing idle memory frees before the kernel's own limit for swapping. It counts none once macOS reports memory pressure. A host it cannot read stops the job, because a job that waited on a missing reading would wait for ever.
- **A Nix job holds no slot while it builds only on other machines.** Nix chooses a machine for each build as it goes, and one command may build some things here and some elsewhere. So `heavy-slot` has Nix write its log to a file, which names the machine of each build as the build starts. This works for any user of the Nix daemon and needs no setup.
  - The job takes a slot to start, because evaluating is work here and nobody yet knows where Nix will build. It gives the slot up once Nix has sent a build elsewhere and builds nothing here. It counts again when a build starts here, or when Nix has nothing left to build, as where `nix run` goes on to run a program.
  - A build that comes home has already started, so the host can run one more heavy job than it has slots. No new job starts until the count allows it.
  - An `--alone` job waits for a Nix job that builds elsewhere, because that job may come home. A Nix job that itself runs `--alone` keeps the host to itself wherever it builds.
  - Only a command that is Nix itself is followed. A script that calls Nix keeps its slot throughout, because it may do heavy work of its own beside Nix.
  - Only the account that runs a job reads its log, which stays in that account's own state folder. It notes on the job's record where Nix builds, so every account that shares the slots counts the job alike.
  - A job that builds so many things at once that its record would pass the limit is no longer followed, and keeps its slot until it ends.
  - The log needs Nix 2.30 or later. An older Nix warns that it does not know the setting, and its job keeps its slot.
- **A Nix build that another machine sends here holds a slot and memory, as a job started here does.** Nix chooses between machines itself, so such a build comes in through Nix's own login and never runs `heavy-slot`.
  - `heavy-slot` finds the build in the host's list of processes. The other machine starts `nix-daemon --stdio` or `nix-store --serve` here over ssh, and the build runs beneath that process or beneath the one that Nix's daemon started for it, as one of Nix's build users. Every account can see this, even one that Nix's daemon refuses, and the host needs no setup for it.
  - Nothing records the build, so a killed one leaves nothing behind.
  - An account can give a process of its own the name of one of Nix's. So a build counts only where it runs as a member of the group `nixbld`, or an account that the shared slots leave out could hold up the others' jobs. A Nix that uses another group, or picks the user ids itself with `auto-allocate-uids`, has its builds left out.
  - Only the building counts. A connection that copies files holds nothing.
  - The builds that come in over one connection count as one job. Nix opens a connection for each build that it hands to another machine.
  - Nobody says how much memory the build needs, so it counts as a job that names no need.
  - The build never waits for a slot, for memory, for a quiet time to end or for a withdrawn host to be put back. The other machine's Nix does nothing else while it waits for a connection to open, so a build held back here would hold up every build there. The host can therefore run more than its slots allow, and no new heavy job starts until the count allows it.
  - `--list` shows the build, and `--withdraw` prints it among the jobs that still run. `--history` leaves it out, because no account here ran it.
  - macOS hides which client a process of Nix's daemon works for. There, as many open connections from other machines count as the daemon runs builds, so one that only copies files, or a process that only passes for one, can count while the daemon builds something for this host.
  - A build that outlives the Nix process above it no longer counts, though it may still run. That happens only where that process itself is killed.
- **A job inside a job shares its slot,** because waiting for a second slot while holding the first could wait for ever.
- **It is written in Perl,** which macOS and most Linux systems carry. macOS has no `flock` command.

### Heavy jobs across machines

**`heavy-job` runs a heavy job on whichever of a person's machines has room, and boatyard adopts no job scheduler.** Each machine keeps its own slots with `heavy-slot`, with its quiet times and the memory it has promised. Each answers live whether it would start a job now. The machine that asks reaches the others over ssh. There is no central queue, so a machine that is off is only one that does not answer.

A person's machines may be laptops and a desktop that is often off. Some may be Macs, and jobs may run under an account with no sudo. Each scheduler we compared falls short there:

- **fleetq** is the closest. It is one queue for coding agents over ssh, and runs on Linux and macOS. But its daemon serves one account, and a daemon on each of two laptops would know only the jobs it placed itself. It sends committed files only, and brings back logs and a result but not the files a job makes. It samples a job's memory, so the kernel does not enforce the limit. It has no booking, and drains its whole queue rather than one machine.
- **HTCondor** returns files, drains one machine and runs on macOS. But it needs daemons that run as root on each machine before it can limit memory or serve several accounts. It matches no new jobs to machines while its central manager is off. Its documentation gives no memory limit on macOS, and no booking beyond a weekly timetable in its settings.
- **Slurm** has bookings, draining and kernel memory limits. It does not run on macOS, its daemon on each machine runs as root, and it expects the same user ids on every machine.
- **HyperQueue** officially supports Linux only. It counts memory when it places a job but does not limit it. It serves one user, its documentation gives no way to copy files, and its jobs stop when its server does.
- **Kubernetes** limits memory in the kernel and can withdraw one machine. But a Mac cannot be a node, and a node that goes off is a failure that loses its jobs. A job runs in a container image, and its files need storage of their own to come back. It has no booking.

Nix chooses a machine for its own builds, so a build it sends elsewhere bypasses any of these. Counting that build on the machine that runs it is the same work with or without a scheduler.

We read the documentation of all five and the source of fleetq and parts of HTCondor's. We ran none of them.

**Jobs start in the order they asked on each machine, with no one order across machines.** That is the price of having no central queue. The rest of the list above still holds, on Linux and on macOS.

#### Choosing the machine

- **`heavy-job` asks a machine by joining its queue.** The first machine whose `heavy-slot` would start the job runs it, and the job leaves the other queues. An answer that came before the job took its slot could be wrong by the time the job started. So whatever `heavy-slot` learns to weigh counts for jobs from elsewhere with no change to `heavy-job`.
- **`heavy-slot --confirm` holds the slot while `heavy-job` decides.** The command that `heavy-slot` records and runs is then the job itself, so it still knows a Nix build when it sees one.
- **Home is asked first.** The others are asked once home has had 8 seconds, which is longer than its test of the host takes. A job that fits at home is therefore never copied, and a busy home costs a heavy job little.
- **A machine that does not answer is asked again every 30 seconds** while the job waits, so one that is switched on takes work. It never holds up the others.
- **A job copies its files after it has its slot.** The slot stands idle for that time, but no other job can take the room that the machine promised.
- **Marks are kept in a file and matched to the checkout.** A mark is a remote or a folder. All of a checkout's remotes count, and so do the main checkout of a worktree and the folder a clone was made from. A folder is matched by its inode as well as its name, because one folder can have several names on macOS. A settings file that can't be read stops the job, because the mark it holds may be the one that matters. A marked folder that isn't there only draws a warning, because several machines may share one file.

#### A job on another machine

The jobs of every project share one account there. So the account is no barrier between them, and each job runs in a bubblewrap sandbox of its own.

- **A job sees a copy of its checkout, a `/tmp` of its own, and a home that holds only the packages sent with it.** The first two are at the paths they have at the seat, because tools write full paths into what they make. It sees the Nix store and the system's programs, read-only. It has no network but its own loopback, and sees no process, service socket or variable from outside.
- **A machine that can't start the sandbox takes no jobs.** It tries one before it asks for a slot. macOS has no such sandbox, so a Mac only sends jobs.
- **The slot, the copying and the memory limit stay outside the sandbox.** `heavy-slot` starts the part of `heavy-job` that takes the files, runs the sandbox and sends the results. The limit holds all of that.
- **The seat learns from ssh's exit status that its job was stopped for memory.** The kernel may stop `heavy-job` there halfway through a message, so no later message could be read. Nothing is brought back.
- **A thing that only some jobs may use is a name and a list of files.** `offers` in a machine's settings gives them, and a job that asks for the name gets those files.
- **Packages are sent as whole folders.** A list of files would need the same folders named to bound it, and would be one more thing for a seat to get wrong.
- **Neither side trusts the paths it is sent.** `heavy-job` copies with messages of its own, not with `tar` or `rsync`, so that one rule holds in both directions: nothing is written through a link, or read through one. A link comes back only where it leads down from a folder above it, inside the results. A lexical check of a longer path could be fooled by another link.
- **Results wait in a folder inside `.git` until the last has arrived.** So a machine that is lost partway leaves nothing in the checkout, and no commit can pick up half a result. Moving them into place skips each file that git tracks, by name and by inode, and goes into no other repository.
- **Each side gives the other up after about a minute of silence.** ssh watches for the seat, and the seat sends a word every 5 seconds for the other side to watch for, even while whoever reads the job's output pauses. A seat's machine that sleeps for longer loses its job, and so does a `heavy-job` that is suspended.
- **A job's folder is locked while the job runs, and deleted before its results are said to be complete.** A folder with no lock was left by a machine that went down, and is deleted before the next job from elsewhere starts. One that can't be deleted holds up no later job.
- **A job that itself runs `heavy-job` or `heavy-slot` uses the slot it has.** The sandbox hides the slots, so it sets a variable that tells them so.

#### What a project keeps between its jobs

A repeated build is slow without the last one's output. So a job started with `--keep` leaves its copy of the checkout for that checkout's next such job.

- **A clone is known by an id that `heavy-job` makes up and keeps in the clone's `.git`, and each worktree by another in its own git folder.** The path alone would not do, because another project may later be cloned to it and would then see the first one's files. The id of a checkout covers its path too, because one that has moved can't use what was built at the old path.
- **Each worktree has a folder of its own.** Tools write full paths into what they build, and CMake refuses a build folder that has moved. Sharing one between worktrees would break such builds to save the first build in each worktree.
- **A job takes the kept folder into its own, and puts it back when it ends.** So two jobs at once never work in one folder, and no lock makes one wait. The second starts afresh.
- **A job that is stopped leaves nothing.** Its folder goes the way of any that a stopped job leaves. A half-written file is newer than its source, so a build tool would take it for finished.
- **The files that the seat sends arrive in a fresh folder first.** Nothing that an earlier job left is there, so a link it planted can't lead them astray. They then move into the kept folder, where a link in the way is replaced.
- **A file that changed takes the time at which it moves in.** Build tools compare a source's time with that of what they built from it. The seat's own time could be earlier than the last build, where the two clocks differ or git brought back an older file, and the tool would then build from stale output. A file with the same content keeps its date, so nothing is built again for it.
- **Files that changed keep the seat's order, and so does any file the seat changed after one of them.** git may track both a source and a file made from it, and only the order at the seat says that the second is out of date. The other machine can't tell which files belong together, so it sometimes builds more than it has to. Dates are sent to a fraction of a second, because one command may write both files.
- **A results folder is emptied of what earlier jobs left.** Otherwise a job that wrote no report would bring back the last one's as its own.
- **The folder has a list of what the seat sent last.** A file on it that the seat no longer sends is deleted, and what a job made is not. The home holds no such output, so it is made afresh from what was sent.
- **Every file is sent again each time.** `--keep` saves the building, not the copying.
- **Age and free disk decide what goes, not a size for each project.** Measuring a folder means reading all of it, and what matters is whether the disk fills. A folder is renamed before it is deleted, so no job is given one that is half gone. A disk whose free space can't be read counts as full.

## Packaging

- **One repository, one Claude Code plugin, `boatyard`.** It holds the skills and puts the executables in its `bin/`, which reaches the Bash tool's path.
- **One flake exporting four packages:** `berth`, `sign-on`, `berth-pane` and `heavy-job`, which carries `heavy-slot` too. The packages matter as much as the plugin. A service manager does not see the plugin's `bin/`, so a host that runs agents under one installs the packages.
- **A host that runs the herdr app installs the `berth-pane` mod.** It puts the package's folder at `mods/berth-pane` in the home of each window it runs. The default window's home is `~/.config/herdr-app` unless `HERDR_APP_HOME` names another, and a yard's own window has the home *The window that shows a yard* gives. It names the mod as the pane header in the layout the app shows, with `"header": { "content": { "mod": "berth-pane" } }`. The app replaces its shipped layouts when it starts, so that layout is one of the host's own.
- **Host inputs.** The multiplexer package, the agent commands and flags, and the settings path are all package arguments or configuration. A host supplies its own.
- **A host keeps its seats' claims alive.** A bd claim's lease lapses unless something renews it, and `tally` reads a steward as live only while its top bead's lease is. The host renews the claims of every running seat, including a seat that is asleep.
- **A host allows the plugin's mod.** Where a host's managed settings limit mods to its organization's, the plugin's mod does not load until the host allows it.
- **Runtime dependencies.** The scripts in `bin/` state their dependencies, such as `jq`, for readers who do not use nix.
- **One revision per host.** Claude Code puts a plugin's `bin/` after the ambient path, so where a host installs the packages, the packages run and the plugin supplies only the skills. A host that installs both loads the plugin from the same revision as the packages, with `--plugin-dir` on its Claude Code command.

## Testing

- **Port contract suite.** One suite states what every adapter must do: open in each relationship, list, list with `--all` and with `--no-agent-state`, yards, name, status, send-text, send-key, wait-text, read, state, agent state across all three agent states and none, close, the cascade when an independent berth closes, and stop. The stop cases aim only at yards the suite serves itself: a berth inside one, a berth in another yard and a script that unset its pane's variables are each refused, and a berth stops a yard it is serving. It runs against every adapter. Each adapter's run supplies a command that opens a pane as a person would, outside berth, for the `--all` cases. A run may also name the cases that its backend cannot meet yet. The suite reports such a case rather than failing it, and fails it once it holds, so the gap is dropped as soon as the backend closes it. The herdr app's run names the case where text sent without a key shows on screen.
  - A tender's layout, a berth's room and who arranged a tender have a contract suite of their own, `berth-layout-contract`. It tells how a tender lies from the sizes `berth` reports, so it reads nothing of any backend. The run supplies a command that shows the yard to a person, and one that does what a person would do there outside `berth`: drag a border, swap two panes, open and close another, and resize the window. The suite restarts the backend too. herdr's run attaches herdr's own client in a terminal. The herdr app's run in the build sandbox supplies none, so it checks only what holds with no window. For any change to the app adapter's layout, and for a new version of the app, run the suite by hand against a throwaway yard on an X display of its own, with `BERTH_SHOW` naming a command that opens a real window and `BERTH_PERSON` naming one that runs `tests/herdr-app-person`.
  - The comparison behind `berth rearranged` is a script of its own, and its test gives it arrangements directly, with no backend.
  - The herdr app's layout test keeps a document in herdr-core as a window would. It checks what the adapter makes of the document, what it leaves alone, and that no change made at the same moment is lost.
  - For herdr, it runs a throwaway server with `HOME` redirected and every `HERDR_*` variable unset. An inherited `HERDR_SOCKET_PATH` would otherwise drive the live session. The server runs inside the nix build sandbox, so the suite is a flake check.
  - For the herdr app, it runs a throwaway herdr-core in the same way, with `HOME` and the XDG folders redirected and every `HC_*` and `HERDR_*` variable unset. The run then serves that core through `berth serve` as if from a Claude Code seat in a herdr pane, with the pane's variables, the seat's and a shell of its own. The suite checks that neither a berth's command nor a terminal opened by hand carries them, and that a terminal opened by hand has a shell it can run. The seat's `PATH` puts a folder of its own first, and a stand-in `systemctl` there reports the `PATH` the run started with as the user session's. The suite checks that a terminal opened by hand has exactly that `PATH`.
  - No window can open in the build sandbox, so the herdr app's window test runs a stand-in `herdr-app`. A stand-in window lists the terminals that hc labels with a space, prefixing a yard it shows as a machine as the app does, and keeps the commands it is sent. The test serves a second yard whose berths share their ids with the first yard's, and checks that each berth is named and focused in the window that shows its yard, both where one window shows the two yards and where each yard has a window of its own. It also checks which window a bare `herdr-app` command reaches from a new berth and from a restored one, that a berth and a plain terminal, each new and restored, hold the home of their yard's window in a named yard and in the default one and hold none in a yard without one, and that a seat holding its yard's own window home still names and focuses a berth that only the default window shows.
  - herdr treats a process named `claude` as an agent and reads its state from the screen. herdr-core takes the state Claude Code reports over OSC 7501. The suite drives the states with a stand-in process of that name, not with Claude Code, and the stand-in both draws Claude's screens and makes its reports.
- **sign-on.** Its suite runs against a throwaway yard of each backend, set up as for the contract suite. Its stand-in for Claude Code records its session as Claude Code does in a herdr pane and the mod does in an app terminal, so the suite finds each seat it starts in `berth list` with its agent session. The herdr suite also uses an offline Codex stand-in for both forms of launch and for startup dialogs. A separate check runs the packaged launcher with real Codex and herdr. A loopback server holds a turn open so the check can observe both layouts at rest and during a turn. It also checks that the launcher leaves sign-in, folder trust and command approval choices open. A seat that herdr resumed is tested under herdr alone.
- **Resuming under herdr.** A suite of its own launches seats through `sign-on` in a throwaway yard, restarts herdr's server twice, and compares each resumed seat's flags and whole environment with the ones it was launched with. It checks that a resumed seat runs the host's new Claude Code command and names the latest version of its model, whether or not its launch named one. Offline Codex seats exercise separate conversations in the same folder, an unused seat, a missing id and a hook trust prompt.
- **The hold.** A test takes the commands from `references/effort-hold.md` and runs them against the `bd` the flake pins, over held, released, missing and unreadable beads.
- **The review record.** A test runs `bead-reviewed` against the `bd` the flake pins. It reviews a bead, edits each field the fingerprint covers with plain `bd`, and writes what a seat writes as it works. A stand-in `bdi` serves the second project's bead.
- **Heavy-job slots.** A test runs `heavy-slot` from separate processes in several projects' directories, with its slots in a throwaway home. It fills the slots, kills jobs, the command around them and both together, changes the count while jobs wait, gives the host room just as another job asks, withdraws the host and puts it back, damages its records, gives one a name that a terminal would take for a command, forges a control character into each field of each kind, makes one far too long to read, runs a job with a very long command, and reads the times back. A stand-in for Nix writes the log of builds here and elsewhere, and a process that passes for a build from another machine is not counted. A stand-in for the host's memory lets it fill and free that memory at will. A second test drives a shell at a terminal through Ctrl-C, Ctrl-Z and `fg`. A third shares the slots between two accounts on a NixOS virtual machine, set up as the README says. It kills one account's job and sees the other's start, once for the slot and once for the memory, and checks what each account can do to the other's jobs and files. It withdraws the machine, restarts it, and sees both accounts' jobs wait until it is put back. It also runs `tests/heavy-slot-memory`, which promises the host's real memory. A fourth runs real Nix on two virtual machines, one of which sends builds to the other. It takes the slot that such a build leaves free, from the same account and from another that shares the slots. On the machine that builds, an account that the Nix daemon refuses waits for the build's slot and for its memory. Its job starts when the build ends, and when the build, its sender or the connection is killed. A fifth, `tests/heavy-slot-limit`, runs jobs that take more memory than they asked for, beside one that does not. In the build sandbox there is no systemd, so it covers the watch. On a virtual machine with swap it covers the kernel's limit, for an account with no sudo that nobody logs in to. CI runs all five on Linux, and the ones on virtual machines need KVM. For a change to `heavy-slot`, run `tests/heavy-slot`, `tests/heavy-slot-memory`, `tests/heavy-slot-limit`, `tests/heavy-slot-sent-build` and `tests/heavy-slot-terminal` on a Mac by hand too, because it reads processes and memory differently there. Run them twice: against `bin/` with `/usr/bin` first on the path, and against the packaged command, with the `bin` folder of `nix build .#heavy-job` first. The first runs under macOS's perl and the second under Nix's, and the two differ.
- **Heavy jobs across machines.** A test runs `heavy-job` from the seat's side against a stand-in for the other machine, which notes what it is sent and can answer with any lie. It covers which projects may leave, what is sent and what is let back in. A second test runs jobs between two NixOS virtual machines, with the slots at home full. It looks from inside the sandbox for another project's files, processes, sockets and a network, and has a job there take too much memory. It keeps a project's files from one job to the next, while sources change, two jobs run at once, a job plants links and the disk fills up. It cuts the other machine off and crashes it partway through a job. CI runs both on Linux, and the second needs KVM. For a change to `heavy-job`, run `tests/heavy-job` on a Mac by hand too, against `bin/` and against the packaged command.
- **Room on a Mac.** A test runs `mac-has-room` against stand-ins for macOS's commands: a Mac with room, one that is short, one under memory pressure and one that cannot be read. For a change to it, run it on a Mac by hand too, with Nix's `top` first on the path.
- **Choosing a backend.** The front end's usage test covers a host that runs both backends. A caller in an app terminal reaches the app's adapter, one in a herdr pane reaches herdr's, and one in both or in neither is refused.
- **Who may stop a yard.** The same test runs the stop guard against a recording adapter, from no pane, from each multiplexer's pane, and from a pane whose adapter cannot name the yard's server.
- **Unit tests.** The mod's compaction rule, its rules for a resumed steward and a compacted seat, and its reports to the herdr app have their own tests, run by `claude plugin test` against a stand-in engine. So does each adapter's mapping from backend states to the port's agent states, including the herdr parked-on-background-work and lost-agent corrections. The hook that judges a steward's viewer has a test of its own, with stand-ins for `berth`, `bd` and `bdi`.
- **End to end.** One real effort runs on `steward` and `worker`.

## Open decisions

- **The next adapter.** tmux would bring `berth` to the most users. tuios fits the port model most closely. Orca was the original request for a second backend.

## Rejected alternatives

- **Primitive verbs,** which would have given each herdr command a neutral name. The startup gate and screen scraping would have stayed in consumers, and Orca's worktree model would have leaked into them.
- **Teaching the skills several multiplexer dialects.** That doubles the recipes in the documents that are hardest to keep correct.
- **Our own agent-state detection.** Every candidate multiplexer surfaces agent state, so adapters correct their backend instead.
- **Deriving context from the session transcript.** It needs the model's window size, and the transcript format is not documented as stable.
- **A compactor outside the session,** which typed `/compact` into the berth once a statusline tap recorded a low figure. It needed a multiplexer and a tap wired into the user's statusline, and it measured against the whole window rather than the auto-compact point.
