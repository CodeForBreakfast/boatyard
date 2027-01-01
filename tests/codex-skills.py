"""Exercise Codex's skill loader and compaction against a loopback Responses fixture."""

from collections import deque
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import threading
from http.server import BaseHTTPRequestHandler, HTTPServer

root = Path(sys.argv[1]) / "share/boatyard"
requests = []
commands = deque()
worker = root / "skills/worker/SKILL.md"
steward = root / "skills/steward/SKILL.md"
muster = root / "skills/muster/SKILL.md"
roles = ("worker", "steward", "muster")

for role in roles:
    entry = root / f"codex/boatyard-{role}"
    assert str(root / f"skills/{role}/SKILL.md") in (entry / "SKILL.md").read_text()
    assert "allow_implicit_invocation: false" in (entry / "agents/openai.yaml").read_text()
    if role != "worker":
        instructions = (entry / "SKILL.md").read_text()
        for stop in ("missing capability", "sign-on gave you", "muster handed you"):
            assert stop not in instructions, stop

assert "report a missing berth" not in muster.read_text()
registration = (steward.parent / "registration.md").read_text()
for requirement in ("BERTH_ID", "berth list", "sign-on", "herdr"):
    assert requirement not in registration, requirement
assert "berth list" in worker.read_text() and "BERTH_ID" in worker.read_text()

for variable in ("CODEX_THREAD_ID", "CLAUDE_CODE_SESSION_ID"):
    [block] = [part.split("```")[0] for part in registration.split("```bash\n")[1:]
               if variable in part.split("```")[0]]
    for missing in ("BEADS_ACTOR", variable, None):
        env = {"PATH": os.environ["PATH"], "BEADS_ACTOR": "reader", variable: "conversation"}
        if missing:
            del env[missing]
        result = subprocess.run(["bash", "-c", block + '\nprintf "%s" "$session"'],
                                env=env, text=True, capture_output=True)
        if missing:
            assert result.returncode and missing in result.stderr and not result.stdout, result
        else:
            assert (result.returncode, result.stdout, result.stderr) == (0, "conversation", "")


def read_files(paths):
    """Keep each tool result below Codex's output limit, even across compaction."""
    expected = []
    for path in paths:
        lines = path.read_text().splitlines(keepends=True)
        for i in range(0, len(lines), 30):
            commands.append(f"sed -n '{i+1},{i+30}p' {path}")
            expected.append("".join(lines[i:i+30]).strip())
    return expected


class Fixture(BaseHTTPRequestHandler):
    def log_message(self, *args):
        pass

    def do_POST(self):
        assert self.path == "/v1/responses", self.path
        body = json.loads(self.rfile.read(int(self.headers["Content-Length"])))
        requests.append(body)
        self.send_response(200)
        self.send_header("Content-Type", "text/event-stream")
        self.end_headers()
        item = dict(type="message", id="msg_1", role="assistant",
                    content=[dict(type="output_text", text="fixture response")])
        if commands:
            n = len(requests)
            item = dict(type="function_call", name="exec_command", id=f"fc_{n}", call_id=f"read_{n}",
                        arguments=json.dumps(dict(cmd=commands.popleft(), login=False)))
        for event in [
            dict(type="response.created", response=dict(id="resp_1")),
            dict(type="response.output_item.done", output_index=0, item=item),
            dict(type="response.completed", response=dict(id="resp_1", output=[item])),
        ]:
            self.wfile.write(f"event: {event['type']}\ndata: {json.dumps(event)}\n\n".encode())


def exercise(proc):
    def receive(key, value):
        for line in proc.stdout:
            msg = json.loads(line)
            if msg.get(key) == value:
                assert "error" not in msg, msg
                return msg
            assert msg.get("method") != "error", msg
        raise RuntimeError("Codex stopped unexpectedly")

    def call(method, **params):
        print(json.dumps(dict(id=1, method=method, params=params)), file=proc.stdin, flush=True)
        return receive("id", 1)["result"]

    call("initialize", clientInfo=dict(name="trial", version="1"))
    print('{"method":"initialized"}', file=proc.stdin, flush=True)

    def turn(thread, text, files):
        expected = read_files(files)
        start = len(requests)
        call("turn/start", threadId=thread, input=[dict(type="text", text=text)])
        result = receive("method", "turn/completed")["params"]["turn"]
        assert result["status"] == "completed", result.get("error")
        assert len(requests) - start == len(expected) + 1
        for body, chunk in zip(requests[start+1:], expected, strict=True):
            output = body["input"][-1]
            assert output["type"] == "function_call_output"
            assert chunk in output["output"], output["output"][:250]
        return json.dumps(requests[start]["input"])

    def compact(thread, prompt, skill):
        call("thread/compact/start", threadId=thread)
        assert receive("method", "turn/completed")["params"]["turn"]["status"] == "completed"
        entry = root / f"codex/boatyard-{skill.parent.name}/SKILL.md"
        text = turn(thread, "continue", [entry, skill])
        for required in (prompt, str(entry), str(skill)):
            assert required in text, required
        if skill == worker:
            assert "including after every compaction" in text

    # The provider scripts the reads. It cannot demonstrate model judgement.
    for prompt, skill, references in [
        ("$boatyard-muster t-1", muster, [root / "skills/file-beads/SKILL.md",
                                        root / "references/good-bead.md", steward.parent / "viewer.md"]),
        ("$boatyard-steward t-1", steward, [steward.parent / name for name in
                                           ("waking.md", "registration.md", "starting-a-worker.md", "finishing.md")]),
    ]:
        first = call("thread/start")["thread"]["id"]
        text = turn(first, prompt, [skill, *references])
        assert str(skill) in text and f"name: boatyard-{skill.parent.name}" in text
        compact(first, prompt, skill)

    thread = call("thread/start")["thread"]["id"]
    prompt = "$boatyard-worker #forge/paint-t-1"
    text = turn(thread, prompt, [
        worker, root / "skills/file-beads/SKILL.md",
        *(root / "references" / name for name in
          ["good-bead.md", "heavy-jobs.md", "review-text.md"]),
        *(worker.parent / name for name in
          ["other-beads.md", "permission.md", "through-a-formula.md",
           "without-a-formula.md", "finishing.md"]),
    ])
    assert "Check that `BOATYARD_SEAT_ROLE`" in text and str(worker) in text
    assert requests[-1]["reasoning"]["effort"] == "medium"
    compact(thread, prompt, worker)


with tempfile.TemporaryDirectory() as tmp, HTTPServer(("127.0.0.1", 0), Fixture) as server:
    threading.Thread(target=server.serve_forever, daemon=True).start()
    home = Path(tmp) / ".codex"
    (home / "skills").mkdir(parents=True)
    for role in roles:
        name = f"boatyard-{role}"
        (home / "skills" / name).symlink_to(root / "codex" / name)
    shutil.copyfile(root / "codex/worker-instructions.md", home / "AGENTS.md")
    (home / "config.toml").write_text(f"""
model = "gpt-5.4"
model_provider = "fixture"
model_reasoning_effort = "medium"
[model_providers.fixture]
name = "fixture"
base_url = "http://127.0.0.1:{server.server_port}/v1"
wire_api = "responses"
request_max_retries = 0
stream_max_retries = 0
""")
    with subprocess.Popen(["codex", "app-server", "--listen", "stdio://"],
                          cwd=tmp, env=dict(HOME=tmp, CODEX_HOME=str(home), PATH=os.environ["PATH"]),
                          text=True, stdin=subprocess.PIPE, stdout=subprocess.PIPE) as proc:
        try:
            exercise(proc)
        finally:
            proc.terminate()
