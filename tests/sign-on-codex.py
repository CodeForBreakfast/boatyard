"""Exercise the packaged launcher with an offline Codex in a disposable yard."""
import json
import re
import subprocess
import threading
import time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path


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
        if not self.server.approval.wait(30):
            return
        item = dict(type="function_call", name="exec_command", id="fc_1", call_id="check",
                    arguments=json.dumps(dict(cmd="true", sandbox_permissions="require_escalated",
                                              justification="Run the example command?")))
        for event in [
            dict(type="response.created", response=dict(id="resp_1")),
            dict(type="response.output_item.done", output_index=0, item=item),
            dict(type="response.completed", response=dict(id="resp_1", output=[item])),
        ]:
            self.wfile.write(f"event: {event['type']}\ndata: {json.dumps(event)}\n\n".encode())


def berth(*args):
    return subprocess.check_output(["berth", *args], text=True).rstrip("\n")


def sign_on(cwd, *args):
    result = subprocess.run(
        ["sign-on", "--agent", "codex", "--as", "independent", "--cwd", str(cwd), *args],
        capture_output=True, text=True,
    )
    [seat] = json.loads(berth("list"))
    return result, seat["id"]


def launch(layout, active):
    args = ["--model", "gpt-5.4", "--env", "TERM=xterm-256color"]
    if layout == "blank":
        args += ["--env", "NO_COLOR=1"]
    if active:
        server.approval = threading.Event()
        args += ["Run the example"]
    result, pane = sign_on(project, *args)
    expected = "active" if active else "at-rest"
    deadline = time.monotonic() + 10
    while True:
        state = berth("agent-state", pane)
        screen = berth("read", pane)
        if state == expected and ("esc to interrupt" in screen) == active:
            break
        assert time.monotonic() < deadline, (state, screen)
        time.sleep(0.2)
    edge = r"─{3,}" if layout == "rules" else ""
    assert re.search(rf"(?m)^{edge}\n› Ask Codex to do anything\n{edge}$", screen), screen
    print(layout, state, "open", pane, "returned", repr(result.stdout))
    assert result.returncode == 0 and not result.stderr, result.stderr
    assert result.stdout == pane + "\n"
    subprocess.run(["sign-on", "--pass-gate", pane], check=True)
    if active:
        server.approval.set()
        choice = "› 1. Yes, proceed"
        berth("wait-text", pane, choice, "--timeout", "10")
        screen = berth("read", pane)
        assert "\n\n› Run the example\n\n" in screen, screen
        result = subprocess.run(["sign-on", "--pass-gate", pane], capture_output=True, text=True)
        assert result.returncode == 1 and not result.stdout, result
        assert berth("agent-state", pane) == "blocked"
        assert choice in berth("read", pane)
        print(layout, "approval remains open after previous prompt", pane)
    berth("close", pane)


def dialog(cwd, reason, choice, *args):
    result, pane = sign_on(cwd, *args)
    assert result.returncode == 1 and not result.stdout
    assert f"the berth {pane} shows Codex's {reason}" in result.stderr, result.stderr
    screen = berth("read", pane)
    assert choice in screen, screen
    print(reason, "remains open", pane)
    berth("close", pane)


project = Path.home() / "project"
project.mkdir()
home = Path.home() / ".codex"
home.mkdir(exist_ok=True)
with ThreadingHTTPServer(("127.0.0.1", 0), Turn) as server:
    threading.Thread(target=server.serve_forever, daemon=True).start()
    (home / "config.toml").write_text(f"""
sandbox_mode = "read-only"
model_provider = "local"
check_for_update_on_startup = false
[model_providers.local]
name = "Local"
base_url = "http://127.0.0.1:{server.server_port}/v1"
wire_api = "responses"
""")
    for layout in ("rules", "blank"):
        for active in (False, True):
            launch(layout, active)
    empty = Path.home() / "empty"
    empty.mkdir()
    dialog(project, "sign-in screen", "Sign in with ChatGPT", "--env", f"CODEX_HOME={empty}")
    repo = Path.home() / "repo"
    subprocess.run(["git", "init", "-q", str(repo)], check=True)
    dialog(repo, "folder trust dialog", "› 1. Trust and continue")
