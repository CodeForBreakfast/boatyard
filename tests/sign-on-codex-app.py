"""Exercise the app's session label contract with offline Codex conversations."""
import json
import os
import shutil
from pathlib import Path
from queue import Queue
import subprocess
import sys
import threading
import time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer


turns = Queue()
initial_prompts = {}
early_turns = {}


class Turn(BaseHTTPRequestHandler):
    def log_message(self, *args):
        pass

    def do_POST(self):
        body = json.loads(self.rfile.read(int(self.headers["Content-Length"])))
        self.send_response(200)
        self.send_header("Content-Type", "text/event-stream")
        self.end_headers()
        if not any(tool.get("name") == "exec_command" for tool in body.get("tools", [])):
            return
        turns.put((body["input"], self.headers["thread-id"]))
        threading.Event().wait(90)


def turn_of(thread):
    # Restored stewards start their turns by themselves, in any order.
    while thread not in early_turns:
        messages, other = turns.get(timeout=15)
        assert other not in early_turns, other
        early_turns[other] = messages
    return early_turns.pop(thread)


def last_prompt(messages):
    return [part.get("text") for item in messages if item.get("role") == "user"
            for part in item["content"]][-1]


def run(*args):
    return subprocess.check_output(args, text=True).strip()


def hc(verb, *args):
    return json.loads(run("hc", verb, "--json", *args))


def listed(*args):
    return json.loads(run("berth", "list", *args))


def check_session(address, thread, *scope):
    rows = [row for row in listed(*scope) if row["id"] == address]
    assert [row["agent_session"] for row in rows] == [thread], rows
    assert rows[0]["agent_state"] == "active"


def report(address, prompt, *scope, idle=False, leader=None):
    # The host owns SessionStart. Supply its two labels from the actual turn
    # and foreground client in this yard, without installing a trusted hook.
    messages, thread = turns.get(timeout=15)
    initial_prompts[thread] = prompt
    assert thread and any(part.get("text") == prompt for item in messages
                          if item.get("role") == "user" for part in item["content"])
    deadline = time.monotonic() + 6
    while True:
        terminal = hc("get", address)
        if ((terminal.get("status") or {}).get("state") == "working"
                and (not leader or (terminal.get("foreground") or {}).get("name") == leader)):
            break
        assert time.monotonic() < deadline, (address, leader, terminal.get("status"))
        time.sleep(0.1)
    assert Path(terminal["cwd"]) == project
    if Path("/proc/self").exists():
        root = terminal["pid"]
        pid = Path(f"/proc/{root}/stat").read_text().split()[7]
        if leader:
            fg = terminal["foreground"]
            assert fg["name"] == leader and str(fg["pid"]) == pid, fg
            ui = (Path.home() / address).read_text()
            assert Path(f"/proc/{ui}/comm").read_text().strip() == "codex"
            assert Path(f"/proc/{ui}/stat").read_text().split()[4] == str(fg["pid"])
        else:
            ui = pid
        if not idle:
            assert prompt.encode() in Path(f"/proc/{ui}/cmdline").read_bytes().split(b"\0")
    else:
        pid = str(terminal["foreground"]["pid"])
        if not idle:
            assert prompt in terminal["foreground"]["argv"]
    check_session(address, None, *scope)
    if leader:
        run("hc", "label", address, f"codex.session={thread}", f"codex.pid={ui}")
        check_session(address, None, *scope)
    run("hc", "label", address, f"codex.session={thread}", f"codex.pid={pid}")
    if leader == "other-worker":
        check_session(address, None, *scope)
        print(address, "unrelated leader rejected")
        return thread, pid
    check_session(address, thread, *scope)
    print(address, "active with matching thread", thread)
    return thread, pid


def opaque_addresses(terminal, thread):
    state = Path(os.environ["XDG_STATE_HOME"]) / "berth/herdr-app" / os.environ["BERTH_YARD"]
    paths = set()
    for address in ["port", "Port", "port\n", "port.1", "port%2E1", "t8qx", "../deck/port",
                    "--flag", "a * [b]", "Σ\tline\nend", "007", "/" * 100]:
        row = dict(terminal, address=address)
        result = run("bash", "-c", r"""
            source "$BERTH_APP_ADAPTER" yard >/dev/null
            list_rows berths "[$1]"
            kept_command "$1"
            held_text "$2"
        """, "bash", json.dumps(row), address)
        listing, command, held = result.rsplit("\n", 2)
        [listed_row] = json.loads(listing)
        assert listed_row["id"] == address and listed_row["agent_session"] == thread, listing
        for path in [command, held]:
            assert Path(path).parent == state and path.casefold() not in paths, path
            Path(path).touch(exist_ok=False)
            paths.add(path.casefold())
    print("opaque addresses retain the managed session")


def group_launcher(name):
    # Run the real UI as a child of a Python foreground group leader.
    path = Path.home() / name
    path.write_text(f"""#!{sys.executable}
import os
from pathlib import Path
import subprocess
import sys

with subprocess.Popen([{shutil.which("codex")!r}, *sys.argv[1:]]) as ui:
    (Path.home() / os.environ["HC_TERMINAL_ID"]).write_text(str(ui.pid))
    sys.exit(ui.wait())
""")
    path.chmod(0o700)
    return path


def stale_listener(thread):
    launcher = Path.home() / "codex-worker"
    launcher.write_text(f"""#!{sys.executable}
import os
import subprocess
import sys
import time

mode = sys.argv[1]
if mode != "empty":
    options = {{"start_new_session": True}} if mode == "nested" else {{"process_group": 0}}
    child = subprocess.Popen([{shutil.which("codex")!r}, "app-server"], stdin=subprocess.PIPE,
                             stdout=subprocess.DEVNULL, **options)
    print(child.pid, flush=True)
print("\\033]7501;:state=working:app=codex\\033\\\\", flush=True)
time.sleep(60)
""")
    launcher.chmod(0o700)
    for mode in ["empty", "background", "nested"]:
        address = hc("run", "--bg", "--no-parent", "--no-notify", "--cwd", project,
                     "--", "bash", "-mc", '"$1" "$2"; wait', "bash", launcher, mode)["address"]
        deadline = time.monotonic() + 6
        while True:
            terminal = hc("get", address)
            if ((terminal.get("status") or {}).get("app") == "codex"
                    and (terminal.get("foreground") or {}).get("name") == "codex-worker"):
                break
            assert time.monotonic() < deadline, mode
            time.sleep(0.1)
        pid = terminal["foreground"]["pid"]
        if mode != "empty":
            child = int(run("berth", "read", address).splitlines()[0])
            assert Path(f"/proc/{child}/comm").read_text().strip() == "codex"
            assert os.getpgid(child) != pid
            assert (os.getsid(child) != terminal["pid"]) == (mode == "nested")
        run("hc", "label", address, f"codex.session={thread}", f"codex.pid={pid}")
        check_session(address, None, "--all")
        print(mode, "listener rejected")


def launch(opener, relationship, role, prompt, idle=False, leader=None):
    before = {row["id"] for row in listed()}
    env = dict(os.environ, HC_TERMINAL_ID=opener)
    if leader:
        env["SIGN_ON_CODEX"] = str(group_launcher(leader))
    if relationship == "worker":
        env["BERTH_ID"] = opener
    with subprocess.Popen(
        ["sign-on", "--agent", "codex", "--as", relationship, *(["--role", role] if role else []),
         "--cwd", project, *([] if idle else [prompt])], env=env, stdout=subprocess.PIPE,
        stderr=subprocess.PIPE, text=True,
    ) as proc:
        deadline = time.monotonic() + 10
        while True:
            new = [row for row in listed() if row["id"] not in before]
            if new:
                break
            assert proc.poll() is None, proc.communicate()
            assert time.monotonic() < deadline, "no new berth"
            time.sleep(0.1)
        [row] = new
        address = row["id"]
        assert row["relationship"] == relationship
        assert row["parent"] == (opener if relationship == "worker" else None)
        if not idle:
            thread, pid = report(address, prompt, leader=leader)
        out, err = proc.communicate(timeout=15)
        if leader == "other-worker":
            assert proc.returncode == 1 and not out and "no verified foreground" in err, err
            return
        assert (proc.returncode, out, err) == (0, address + "\n", ""), (out, err)
    if idle:
        [current] = [r for r in listed() if r["id"] == address]
        assert current["agent_state"] == "at-rest" and current["agent_session"] is None, current
        assert "› Ask Codex to do anything" in run("berth", "read", address)
        print(address, "idle before the first turn")
        run("berth", "send-text", address, prompt)
        run("berth", "send-key", address, "Enter")
        thread, pid = report(address, prompt, idle=True, leader=leader)
    entries = hc("get", address)["argv"]
    assert f"BOATYARD_SEAT_ROLE={role or 'person'}" in entries
    [actor] = [entry for entry in entries if entry.startswith("BEADS_ACTOR=")]
    assert actor.startswith(f"BEADS_ACTOR={relationship}-")
    return address, thread, pid, actor


def restore(seats, unidentified):
    host = Path(os.environ["BERTH_HOST_COMMANDS"]) / "codex"
    host.write_text(f"""#!{sys.executable}
import os
import sys
from pathlib import Path

address = os.environ["HC_TERMINAL_ID"]
program = {shutil.which("codex")!r}
if address in {[address for address, _, _, _, listener in seats if listener]!r}:
    program = str(Path.home() / "codex-worker")
os.execv(program, [program, *sys.argv[1:]])
""")
    host.chmod(0o700)
    run("berth", "stop", os.environ["BERTH_YARD"])
    with subprocess.Popen(["berth", "serve", os.environ["BERTH_YARD"]],
                          stderr=subprocess.PIPE, text=True) as core:
        try:
            time.sleep(1)
            for address, thread, actor, parent, listener in seats:
                deadline = time.monotonic() + 25
                while True:
                    assert core.poll() is None
                    terminal = hc("get", address)
                    if (terminal.get("status") or {}).get("app") == "codex":
                        break
                    assert time.monotonic() < deadline, (address, terminal.get("labels"))
                    time.sleep(0.2)
                pid = Path(f"/proc/{terminal['pid']}/stat").read_text().split()[7]
                ui = (Path.home() / address).read_text() if listener else pid
                proc = Path("/proc") / ui
                args = (proc / "cmdline").read_bytes().split(b"\0")
                assert b"resume" in args and thread.encode() in args
                environment = (proc / "environ").read_bytes().split(b"\0")
                assert actor.encode() in environment
                role = "worker" if parent else "steward"
                assert f"BOATYARD_SEAT_ROLE={role}".encode() in environment
                if role == "steward":
                    wake = last_prompt(turn_of(thread))
                    assert "Reachable, then Reconstruct" in wake, wake
                    run("berth", "send-key", address, "Escape")
                followup = f"Continue in {address}"
                run("berth", "send-text", address, followup)
                run("berth", "send-key", address, "Enter")
                messages = turn_of(thread)
                prompts = [part.get("text") for item in messages if item.get("role") == "user"
                           for part in item["content"]]
                assert prompts.count(initial_prompts[thread]) == 1 and prompts[-1] == followup, prompts
                run("hc", "label", address, f"codex.pid={pid}", f"codex.session={thread}")
                [row] = [row for row in listed() if row["id"] == address]
                assert row["parent"] == parent and row["agent_session"] == thread, row
                assert actor not in run("berth", "read", address)
                print(address, "resumed", thread)
            assert turns.empty() and not early_turns, "a prompt was replayed"
            outcome = hc("get", unidentified)["labels"].get("berth.restore", "")
            assert "not resumed" in outcome, outcome
        finally:
            core.terminate()
        assert f"the berth {unidentified} is not resumed" in core.communicate(timeout=10)[1]


def untrusted(opener):
    empty = Path.home() / "untrusted"
    empty.mkdir()
    (empty / "config.toml").write_text((home / "config.toml").read_text())
    hook = {"type": "command", "command": "true"}
    (empty / "hooks.json").write_text(json.dumps({"hooks": {"SessionStart": [{"hooks": [hook]}]}}))
    before = {row["id"] for row in listed()}
    result = subprocess.run(
        ["sign-on", "--as", "independent", "--agent", "codex", "--cwd", project,
         "--env", f"CODEX_HOME={empty}"], env=dict(os.environ, HC_TERMINAL_ID=opener),
        capture_output=True, text=True,
    )
    [row] = [row for row in listed() if row["id"] not in before]
    assert result.returncode == 1 and not result.stdout, result
    assert f"the berth {row['id']} shows Codex's hook trust dialog" in result.stderr, result.stderr
    assert row["agent_session"] is None
    screen = run("berth", "read", row["id"])
    assert any(text in screen for text in ("Trust these hooks", "Trust this hook", "Hooks need review"))
    print(row["id"], "hook trust remains unanswered")
    return row["id"]


os.environ["HC_SESSION"] = os.environ["BERTH_YARD"]
project = Path.home() / "project"
project.mkdir()
home = Path.home() / ".codex"
home.mkdir(exist_ok=True)
with ThreadingHTTPServer(("127.0.0.1", 0), Turn) as server:
    threading.Thread(target=server.serve_forever, daemon=True).start()
    (home / "config.toml").write_text(f"""
sandbox_mode = "read-only"
model_provider = "local"
model = "gpt-5.4"
check_for_update_on_startup = false
[model_providers.local]
name = "Local"
base_url = "http://127.0.0.1:{server.server_port}/v1"
wire_api = "responses"
""")
    prompt = "Count the stars"
    caller = hc("run", "--bg", "--no-parent", "--no-notify", "--cwd", project,
                "--", "bash", "-mc", 'codex --no-daemon "$1"; wait', "bash", prompt)["address"]
    unidentified = untrusted(caller)
    first, pid = report(caller, prompt, "--all")
    another = "Name a planet"
    neighbour = hc("run", "--bg", "--no-parent", "--no-notify", "--cwd", project,
                   "--", "codex", "--no-daemon", another)["address"]
    neighbour_thread, neighbour_pid = report(neighbour, another, "--all")
    check_session(caller, first, "--all")
    direct, direct_thread, _, direct_actor = launch(caller, "independent", "steward", "Find Mars")
    direct_worker, direct_child, _, worker_actor = launch(direct, "worker", "worker", "Find Venus")
    assert direct_actor != worker_actor
    listener = "codex-worker" if Path("/proc/self").exists() else None
    seat, second, other, actor = launch(caller, "independent", "steward", "Look at the stars",
                                        leader=listener)
    if listener:
        stale_listener(first)
        manual = []
        for question in ["Name a star", "Name a moon"]:
            address = hc("run", "--bg", "--no-parent", "--no-notify", "--cwd", project,
                         "--", "bash", "-mc", '"$1" --no-daemon "$2"; wait', "bash",
                         group_launcher(listener), question)["address"]
            thread, _ = report(address, question, "--all", leader=listener)
            manual.append((address, thread))
            assert address not in {row["id"] for row in listed()}
        assert manual[0][1] != manual[1][1]
        for address, thread in manual:
            check_session(address, thread, "--all")
        run("hc", "label", seat, "codex.session=river / Σ")
        check_session(seat, "river / Σ")
        run("hc", "label", seat, f"codex.session={second}")
        opaque_addresses(hc("get", seat), second)
        run("hc", "label", seat, f"codex.pid={pid}")
        check_session(seat, None)
        run("hc", "label", seat, f"codex.pid={other}")
        check_session(seat, second)
    worker, third, _, child = launch(seat, "worker", "worker", "Find the moon", idle=True, leader=listener)
    expected = {first, neighbour_thread, direct_thread, direct_child, second, third}
    assert actor != child and len(expected) == 6
    sessions = set()
    for rollout in (home / "sessions").rglob("*.jsonl"):
        with rollout.open() as stream:
            record = json.loads(stream.readline())
        if record["type"] == "session_meta":
            sessions.add(record["payload"]["id"])
    assert sessions >= expected
    if listener:
        for role in ["scheduled", "desk", "person", None]:
            address, thread, _, _ = launch(caller, "independent", role, f"Describe {role}",
                                           leader=listener)
            assert thread not in expected
            expected.add(thread)
            run("berth", "close", address)
    for address, thread in [(seat, second), (worker, third)]:
        check_session(address, thread)
    run("hc", "label", caller, "codex.session=invalid", f"codex.pid={pid}")
    check_session(caller, "invalid", "--all")
    for session, process in [("", ""), ("", pid), (first, ""),
                             (first, "invalid"), (first, other), (second, other),
                             (neighbour_thread, neighbour_pid)]:
        run("hc", "label", caller, f"codex.session={session}", f"codex.pid={process}",
            f"claude.session={second}")
        check_session(caller, None, "--all")
        check_session(seat, second)
    print("missing, invalid and stale labels rejected")
    if listener:
        launch(seat, "worker", "worker", "Find a comet", leader="other-worker")
        restore([(direct, direct_thread, direct_actor, None, False),
                 (direct_worker, direct_child, worker_actor, direct, False),
                 (seat, second, actor, None, True), (worker, third, child, seat, True)], unidentified)
