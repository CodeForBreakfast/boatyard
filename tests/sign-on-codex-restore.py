"""Restart a disposable herdr yard under a real Codex steward and worker.

Run it under with-herdr-yard, with the skills package as argument. A loopback
server stands in for the model, so this shows what a restored seat is told and
not what a model does with it.
"""
import json
import os
from pathlib import Path
from queue import Empty, Queue
import subprocess
import sys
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
        if any(tool.get("name") == "exec_command" for tool in body.get("tools", [])):
            said = [part.get("text", "") for item in body["input"] if item.get("role") == "user"
                    for part in item["content"]]
            turns.put((self.headers["thread-id"], said))
        item = dict(type="message", id="msg_1", role="assistant",
                    content=[dict(type="output_text", text="Asleep.")])
        for event in [
            dict(type="response.created", response=dict(id="resp_1")),
            dict(type="response.output_item.done", output_index=0, item=item),
            dict(type="response.completed", response=dict(id="resp_1", output=[item])),
        ]:
            self.wfile.write(f"event: {event['type']}\ndata: {json.dumps(event)}\n\n".encode())


def run(*args, **kwargs):
    return subprocess.check_output(args, text=True, **kwargs).strip()


def eventually(what, ready, seconds=30):
    deadline = time.monotonic() + seconds
    while not ready():
        assert time.monotonic() < deadline, what
        time.sleep(0.2)


def at_rest(seat):
    return run("berth", "agent-state", seat) == "at-rest"


def launch(role, prompt, *options, **kwargs):
    seat = run("sign-on", "--agent", "codex", "--role", role, "--cwd", str(project), *options, prompt, **kwargs)
    thread, said = turns.get(timeout=20)
    assert prompt in said, said
    # The host's own hook reports the thread, and only a person can trust one.
    run("herdr", "pane", "report-agent-session", seat, "--source", "herdr:codex",
        "--agent", "codex", "--agent-session-id", thread, "--seq", str(time.time_ns()))
    eventually(f"the {role}'s first turn ends", lambda: at_rest(seat))
    return seat, thread


def server_runs():
    return json.loads(run("herdr", "status", "server", "--json"))["running"]


home = Path.home()
assert home.name.startswith("yard."), "run this under with-herdr-yard, because it stops its yard"
root = Path(sys.argv[1]) / "share/boatyard"
project = home / "project"
project.mkdir()
skills = home / ".codex/skills"
skills.mkdir(parents=True)
for role in ("steward", "worker"):
    (skills / f"boatyard-{role}").symlink_to(root / f"codex/boatyard-{role}")

with ThreadingHTTPServer(("127.0.0.1", 0), Turn) as model:
    threading.Thread(target=model.serve_forever, daemon=True).start()
    (home / ".codex/config.toml").write_text(f"""
sandbox_mode = "read-only"
model = "gpt-5.4"
model_provider = "local"
check_for_update_on_startup = false
[model_providers.local]
name = "Local"
base_url = "http://127.0.0.1:{model.server_port}/v1"
wire_api = "responses"
""")
    steward, steward_thread = launch("steward", "$boatyard-steward t-1", "--as", "independent")
    worker, worker_thread = launch("worker", "$boatyard-worker #forge/paint-t-2", "--as", "worker",
                                   env=dict(os.environ, BERTH_ID=steward))
    # herdr saves its session a moment after a change.
    time.sleep(2)
    assert turns.empty(), "a seat took a turn nobody asked for"

    run("berth", "stop", os.environ["BERTH_YARD"])
    env = {k: v for k, v in os.environ.items() if k not in ("BERTH_BACKEND", "BERTH_YARD")}
    with (home / "restarted.log").open("w") as log, \
            subprocess.Popen(["herdr", "server"], env=env, stdout=log, stderr=log) as server:
        try:
            eventually("the yard comes back", server_runs)
            thread, said = turns.get(timeout=60)
            assert thread == steward_thread, (thread, steward_thread, worker_thread)
            [wake] = [text for text in said if "Reachable, then Reconstruct" in text]
            assert wake.startswith("$boatyard-steward "), wake
            after = said[said.index(wake):]
            assert any(str(root / "skills/steward/SKILL.md") in text for text in after), after
            print(steward, "is told to run the wake ritual, with its skill")
            for seat in (steward, worker):
                eventually(f"{seat} rests", lambda: at_rest(seat), 60)
            assert "Ask Codex to do anything" in run("berth", "read", worker)
            try:
                raise AssertionError(turns.get(timeout=5))
            except Empty:
                print(worker, "is told nothing")
        finally:
            server.terminate()
