"""Exercise the app's session label contract with offline Codex conversations."""
import json
import os
from pathlib import Path
from queue import Queue
import subprocess
import threading
import time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer


turns = Queue()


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


def report(address, prompt, *scope):
    # The host owns SessionStart. Supply its two labels from the actual turn
    # and foreground client in this yard, without installing a trusted hook.
    messages, thread = turns.get(timeout=15)
    assert thread and any(part.get("text") == prompt for item in messages
                          if item.get("role") == "user" for part in item["content"])
    deadline = time.monotonic() + 6
    while True:
        terminal = hc("get", address)
        if (terminal.get("status") or {}).get("state") == "working":
            break
        assert time.monotonic() < deadline, address
        time.sleep(0.1)
    assert Path(terminal["cwd"]) == project
    if Path("/proc/self").exists():
        root = terminal["pid"]
        pid = Path(f"/proc/{root}/stat").read_text().split()[7]
        assert prompt.encode() in Path(f"/proc/{pid}/cmdline").read_bytes().split(b"\0")
    else:
        pid = str(terminal["foreground"]["pid"])
        assert prompt in terminal["foreground"]["argv"]
    check_session(address, None, *scope)
    run("hc", "label", address, f"codex.session={thread}", f"codex.pid={pid}")
    check_session(address, thread, *scope)
    print(address, "active with matching thread", thread)
    return thread, pid


def launch(opener, relationship, role, prompt):
    before = {row["id"] for row in listed()}
    env = dict(os.environ, HC_TERMINAL_ID=opener)
    if relationship == "worker":
        env["BERTH_ID"] = opener
    with subprocess.Popen(
        ["sign-on", "--agent", "codex", "--as", relationship, "--role", role,
         "--cwd", project, prompt], env=env, stdout=subprocess.PIPE,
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
        thread, pid = report(address, prompt)
        out, err = proc.communicate(timeout=15)
        assert (proc.returncode, out, err) == (0, address + "\n", ""), (out, err)
    entries = hc("get", address)["argv"]
    assert f"BOATYARD_SEAT_ROLE={role}" in entries
    [actor] = [entry for entry in entries if entry.startswith("BEADS_ACTOR=")]
    assert actor.startswith(f"BEADS_ACTOR={relationship}-")
    return address, thread, pid, actor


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
    untrusted(caller)
    first, pid = report(caller, prompt, "--all")
    another = "Name a planet"
    neighbour = hc("run", "--bg", "--no-parent", "--no-notify", "--cwd", project,
                   "--", "codex", "--no-daemon", another)["address"]
    neighbour_thread, neighbour_pid = report(neighbour, another, "--all")
    check_session(caller, first, "--all")
    seat, second, other, actor = launch(caller, "independent", "steward", "Look at the stars")
    worker, third, _, child = launch(seat, "worker", "worker", "Find the moon")
    expected = {first, neighbour_thread, second, third}
    assert actor != child and len(expected) == 4
    sessions = set()
    for rollout in (home / "sessions").rglob("*.jsonl"):
        with rollout.open() as stream:
            record = json.loads(stream.readline())
        if record["type"] == "session_meta":
            sessions.add(record["payload"]["id"])
    assert sessions >= expected
    for address, thread in [(seat, second), (worker, third)]:
        check_session(address, thread)
    for session, process in [("", ""), ("", pid), ("invalid", pid), (first, ""),
                             (first, "invalid"), (first, other), (second, other),
                             (neighbour_thread, neighbour_pid)]:
        run("hc", "label", caller, f"codex.session={session}", f"codex.pid={process}",
            f"claude.session={second}")
        check_session(caller, None, "--all")
        check_session(seat, second)
    print("missing, invalid and stale labels rejected")
