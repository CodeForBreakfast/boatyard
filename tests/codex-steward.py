"""Run under each with-*-yard on Linux, with the skills package as argument.

Use an empty environment apart from PATH with berth, codex, bd and bdi.
The listener runs the packaged examples in the terminal on each scripted turn.
"""
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
import json
import os
from pathlib import Path
from queue import Empty, Queue
import shutil
import subprocess
import sys
import threading
import time


def run(*args, **kwargs):
    return subprocess.check_output(args, text=True, **kwargs).strip()


def example(path, start):
    for section in (root / path).read_text().split("```bash\n")[1:]:
        block = section.split("```")[0].strip()
        if block.startswith(start):
            return block.replace("<top-bead>", top).replace("<slug>", slug)
    raise AssertionError(start)


class Turn(BaseHTTPRequestHandler):
    def log_message(self, *args):
        pass

    def do_POST(self):
        body = json.loads(self.rfile.read(int(self.headers["Content-Length"])))
        self.send_response(200)
        self.send_header("Content-Type", "text/event-stream")
        self.end_headers()
        if any(tool.get("name") == "exec_command" for tool in body.get("tools", [])):
            turns.put((self.headers["thread-id"], json.dumps(body["input"])))
            threading.Event().wait(90)


def register(role):
    actor = f"reader-{role}"
    prompt = f"$boatyard-{role} {top}"
    pane = run("bash", tests / f"{backend}-open-by-hand", "env", f"BEADS_ACTOR={actor}",
               launcher, prompt, cwd=home / "shell")
    try:
        thread, body = turns.get(timeout=20)
    except Empty:
        raise AssertionError(run("berth", "read", pane)) from None
    assert thread and prompt in body and str(root / f"skills/{role}/SKILL.md") in body
    if backend == "herdr":
        run("herdr", "pane", "report-agent-session", pane, "--source", "herdr:codex",
            "--agent", "codex", "--agent-session-id", thread, "--seq", str(time.time_ns()))
    else:
        pid = (home / f"{role}.pid").read_text()
        run("hc", "label", pane, f"codex.session={thread}", f"codex.pid={pid}")
    deadline = time.monotonic() + 10
    while True:
        rows = json.loads(run("berth", "list", "--all"))
        if any(r["id"] == pane and r["agent_session"] == thread for r in rows):
            break
        assert time.monotonic() < deadline, rows
        time.sleep(0.2)
    (home / f"{role}.thread").write_text(thread)
    deadline = time.monotonic() + 40
    while not (home / f"{role}.done").exists():
        if (home / f"{role}.failed").exists() or time.monotonic() >= deadline:
            raise AssertionError((home / f"{role}.log").read_text())
        time.sleep(0.2)
    [record] = json.loads(run("bd", "show", top, "--json"))
    assert record["assignee"] == actor and record["status"] == "in_progress"
    assert record["metadata"]["agent_pane"] == pane
    assert record["metadata"]["agent_session"] == thread
    [viewer] = [r for r in json.loads(run("berth", "list"))
                if r["parent"] == pane and r["relationship"] == "tender"]
    run("berth", "wait-text", viewer["id"], top, "--timeout", "10")
    print(backend, role, top, actor, pane, thread, viewer["id"])
    return thread


root = Path(sys.argv[1]) / "share/boatyard"
tests = Path(__file__).resolve().parent
backend = os.environ["BERTH_BACKEND"]
home = Path.home()
assert home.name.startswith("yard.") and not os.getenv("BERTH_ID")
assert not any(key.startswith(("BEADS_", "CODEX_")) for key in os.environ)
os.environ["HC_SESSION"] = os.environ["BERTH_YARD"]
project = home / "project"
(home / "shell").mkdir()
project.mkdir()
os.chdir(project)
run("bd", "init", "--prefix", "sample", "--skip-agents", "--non-interactive", "--quiet")
skills = home / ".codex/skills"
skills.mkdir(parents=True)
for role in ("steward", "muster"):
    (skills / f"boatyard-{role}").symlink_to(root / f"codex/boatyard-{role}")
launcher = home / "codex-worker"
launcher.write_text(f"""#!{sys.executable}
from pathlib import Path
import os, subprocess, sys, time

prefix = Path.home() / os.environ["BEADS_ACTOR"].split("-")[1]
prefix.with_suffix(".pid").write_text(str(os.getpid()))
with subprocess.Popen([{shutil.which("codex")!r}, "--no-daemon", sys.argv[1]]) as ui:
    while not prefix.with_suffix(".thread").exists():
        time.sleep(0.1)
    os.environ["CODEX_THREAD_ID"] = prefix.with_suffix(".thread").read_text()
    with prefix.with_suffix(".log").open("w") as log:
        result = subprocess.run(["bash", prefix.with_suffix(".sh")], stdout=log, stderr=log)
    prefix.with_suffix(".failed" if result.returncode else ".done").touch()
    ui.wait()
""")
launcher.chmod(0o700)
turns = Queue()
with ThreadingHTTPServer(("127.0.0.1", 0), Turn) as server:
    threading.Thread(target=server.serve_forever, daemon=True).start()
    (home / ".codex/config.toml").write_text(f"""
sandbox_mode = "read-only"
model = "gpt-5.4"
model_provider = "local"
check_for_update_on_startup = false
[model_providers.local]
name = "Local"
base_url = "http://127.0.0.1:{server.server_port}/v1"
wire_api = "responses"
""")
    threads = set()
    for role, slug in [("muster", "paint"), ("steward", "polish")]:
        top = run("bd", "create", "--silent", "--title", slug)
        if role == "steward":
            run("bd", "update", top, "--set-metadata", f"effort_slug={slug}")
        claim = (example("skills/muster/SKILL.md", "berth name") if role == "muster" else
                 f"berth name {slug}\n" + example("skills/steward/waking.md", "bd reclaim"))
        hold = example("references/effort-hold.md", "bd show")
        (home / f"{role}.sh").write_text(f"""
set -exo pipefail
test -z "$BERTH_ID"
cd "$HOME/project"
test "$({hold})" = 'not held'
{example("skills/steward/registration.md", "set -eo")}
{claim}
viewer=$(berth open --as tender --beside --share 45 --cwd "$PWD" --label {slug} -- bdi project:{top})
berth wait-text "$viewer" {top} --timeout 10 || {{ berth read "$viewer"; exit 1; }}
test "$({hold})" = 'not held'
bd show {top}
bd list --has-metadata-key working_topic --limit 0 --json
bd gate check --type=gh:pr
{example("skills/steward/waking.md", "bdi --beads").replace("<project>", "project")}
{example("skills/steward/waking.md", "bdi --json").replace("<project>", "project")}
{example("skills/steward/waking.md", "bd list --has-metadata-key agent_pane")}
""")
        threads.add(register(role))
    assert len(threads) == 2
