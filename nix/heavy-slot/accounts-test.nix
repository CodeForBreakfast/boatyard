# Two accounts on one machine share its slots, set up as the README says. A
# build runs as one account, so this takes a virtual machine. See
# docs/design.md, "Heavy-job slots".
{ pkgs, heavySlot }:

pkgs.testers.runNixOSTest {
  name = "heavy-slot-accounts";

  nodes.machine = {
    virtualisation.memorySize = 2048;
    users.users = {
      alex.isNormalUser = true;
      robin.isNormalUser = true;
      visitor.isNormalUser = true;
    };
    users.groups.heavy-jobs.members = [ "alex" "robin" ];
    systemd.tmpfiles.rules = [
      "d /var/lib/boatyard 0755 root root -"
      "d /var/lib/boatyard/heavy-slot 1770 root heavy-jobs -"
    ];
    environment.systemPackages = [
      heavySlot
      (pkgs.writeShellScriptBin "job" ''
        echo $$ > "$HOME/$1.pid"
        exec sleep infinity
      '')
    ];
  };

  testScript = ''
    import json

    shared = "/var/lib/boatyard/heavy-slot"


    def as_account(account, command):
        return f"su - {account} -c '{command}'"


    def ask(account, name, options="", memory=0.01):
        # The narrowest umask, so that a record is not readable by luck.
        machine.succeed(
            f"systemd-run --unit={name} --uid={account} --working-directory=/home/{account} "
            "--property=UMask=0077 --setenv=PATH=/run/current-system/sw/bin "
            f"/run/current-system/sw/bin/heavy-slot --memory {memory} {options} job {name}"
        )


    def starts(account, name):
        machine.wait_until_succeeds(f"test -s /home/{account}/{name}.pid", timeout=30)


    def waits(account, name, state="waiting"):
        for reader in ["alex", "robin"]:
            machine.wait_until_succeeds(
                as_account(reader, "heavy-slot --list")
                + f" | grep '^{state} .*: job {name}, in /home/{account}$'",
                timeout=30,
            )
        machine.sleep(3)
        machine.fail(f"test -e /home/{account}/{name}.pid")


    withheld = "waiting for the host to be put back"


    def reads_as_withdrawn_by(*accounts):
        for reader in ["alex", "robin", "root"]:
            withdrawals = machine.succeed(as_account(reader, "heavy-slot --withdrawals")).splitlines()
            assert sorted(json.loads(w)["account"] for w in withdrawals) == sorted(accounts), withdrawals


    def record_of(name):
        return machine.succeed(f"grep -l '\"{name}\"' {shared}/*.json").strip()


    machine.wait_for_unit("multi-user.target")

    with subtest("two accounts fill the slots between them, in one queue"):
        ask("alex", "alex-first")
        starts("alex", "alex-first")
        ask("robin", "robin-first")
        starts("robin", "robin-first")
        ask("robin", "robin-second")
        waits("robin", "robin-second")
        ask("alex", "alex-second")
        waits("alex", "alex-second")

    with subtest("neither account can stop the other's job or touch its files"):
        for account, other in [("alex", "robin"), ("robin", "alex")]:
            machine.succeed(as_account(other, "echo private > notes && cat notes"))
            machine.fail(as_account(account, f"cat /home/{other}/notes"))
            pid = machine.succeed(f"cat /home/{other}/{other}-first.pid").strip()
            for target in [pid, f"-- -{pid}"]:
                refusal = machine.fail(as_account(account, f"kill -9 {target} 2>&1"))
                assert "not permitted" in refusal, refusal
            machine.succeed(f"kill -0 {pid}")
            record = record_of(f"{other}-first")
            machine.succeed(as_account(account, f"cat {record}"))
            machine.fail(as_account(account, f"rm -f {record}"))
            machine.fail(as_account(account, f"mv {record} {record}.moved"))
            machine.fail(as_account(account, f"echo >> {record}"))

    with subtest("a link or a pipe that one account plants does the other no harm"):
        machine.succeed(as_account("robin", f"ln -s /home/alex/notes {record_of('alex-second')}.part"))
        machine.succeed(as_account("robin", f"ln -s /home/alex/notes {shared}/0-link.json"))
        machine.succeed(as_account("robin", f"mkfifo -m 644 {shared}/0-pipe.json"))
        machine.succeed(as_account("alex", "timeout 10 heavy-slot --list"))

    with subtest("a job killed with all that ran it frees its slot for the other account"):
        machine.succeed("systemctl kill --signal=KILL alex-first")
        starts("robin", "robin-second")
        waits("alex", "alex-second")

    with subtest("a job killed alone frees its slot for the other account"):
        machine.succeed("kill -9 $(cat /home/robin/robin-first.pid)")
        starts("alex", "alex-second")
        machine.succeed("grep -x private /home/alex/notes")

    with subtest("each account keeps its own history"):
        history = machine.succeed(as_account("alex", "heavy-slot --history"))
        assert "alex-first" in history and "robin" not in history, history
        machine.fail(as_account("robin", "cat /home/alex/.local/state/boatyard/heavy-slot/history.jsonl"))

    with subtest("one count holds for every account"):
        machine.succeed("mkdir -p /etc/boatyard && echo 3 > /etc/boatyard/heavy-slots")
        for account in ["alex", "robin"]:
            machine.succeed(as_account(account, "mkdir -p .config/boatyard && echo 9 > .config/boatyard/heavy-slots"))
            machine.succeed(as_account(account, "heavy-slot --list") + " | grep '^3 slots$'")

    with subtest("a job waits for memory that the other account's job was promised and has not used"):
        machine.succeed("systemctl kill --signal=KILL alex-second robin-second")
        listed = as_account("alex", "heavy-slot --list")
        machine.wait_until_fails(f"{listed} | grep running", timeout=30)
        free = float(machine.succeed(f"{listed} | sed -n 2p").split()[0])
        most_of_it = f"{free * 0.7:.2f}"
        ask("alex", "alex-large", memory=most_of_it)
        starts("alex", "alex-large")
        ask("robin", "robin-large", memory=most_of_it)
        waits("robin", "robin-large", "waiting for memory")
        print(machine.succeed(listed))
        machine.succeed("kill -9 $(cat /home/alex/alex-large.pid)")
        starts("robin", "robin-large")
        machine.succeed("kill -9 $(cat /home/robin/robin-large.pid)")

    with subtest("a job too big for the machine is refused, and one that names no need runs"):
        status, said = machine.execute(as_account("alex", "heavy-slot --memory 2 touch ran 2>&1"))
        assert status == 2 and "this job needs 2 GiB" in said, said
        machine.fail("test -e /home/alex/ran")
        machine.succeed(as_account("alex", "timeout 30 heavy-slot true"))

    with subtest("one account's jobs are promised this machine's own memory"):
        print(machine.succeed("runuser -u visitor -- ${pkgs.bash}/bin/bash ${../../tests/heavy-slot-memory}"))

    with subtest("a record that one account damages does not stop the other"):
        damaged = f"{shared}/0-damaged.json"
        machine.succeed(as_account("robin", f"echo {{}} > {damaged} && chmod 644 {damaged}"))
        said = machine.succeed(as_account("alex", "heavy-slot echo done 2>&1"))
        assert "done" in said and damaged in said, said
        machine.succeed(f"test -e {damaged}")
        machine.succeed(as_account("robin", "heavy-slot true"))
        machine.fail(f"test -e {damaged}")

    with subtest("no name that one account gives a record sends the other's terminal a command"):
        name = r"0-\302\233\233\033[31m\n0.json"
        machine.succeed(f"cd {shared} && runuser -u robin -- sh -c 'umask 022 && echo {{}} > \"$(printf \"$1\")\"' sh '{name}'")
        said = machine.succeed(as_account("alex", "heavy-slot echo done 2>&1"))
        assert "done" in said and rf"{shared}/0-\xc2\x9b\x9b\x1b[31m\x0a0.json is damaged" in said, said
        assert all(line.isascii() and line.isprintable() for line in said.splitlines()), said
        machine.succeed(as_account("robin", "heavy-slot true"))

    with subtest("a huge record that one account leaves does not use up the other's memory"):
        for huge in [f"{shared}/0-huge.json", f"{shared}/0-huge.booking"]:
            machine.succeed(as_account("robin", f"truncate -s 1G {huge} && chmod 644 {huge}"))
            said = machine.succeed(as_account("alex", "ulimit -v 524288 && heavy-slot echo done 2>&1"))
            assert "done" in said and f"{huge} is damaged" in said, said
            machine.succeed(as_account("robin", "heavy-slot true"))
            machine.fail(f"test -e {huge}")

    with subtest("a quiet time that one account books holds back the other"):
        booked = machine.succeed(as_account("alex", "heavy-slot --book now 1h timing-runs")).strip()
        for reader in ["alex", "robin", "root"]:
            bookings = machine.succeed(as_account(reader, "heavy-slot --bookings")).splitlines()
            assert [(b["id"], b["account"], b["reason"]) for b in map(json.loads, bookings)] == [
                (booked, "alex", "timing-runs")
            ], bookings
        ask("robin", "robin-held")
        waits("robin", "robin-held")
        ask("alex", "alex-timing", f"--during {booked}")
        starts("alex", "alex-timing")
        machine.succeed("kill -9 $(cat /home/alex/alex-timing.pid)")
        refusal = machine.fail(as_account("robin", "heavy-slot --book now 5m 2>&1"))
        assert booked in refusal and "alex" in refusal, refusal
        waits("robin", "robin-held")

    with subtest("only the account that booked a quiet time can end it"):
        refusal = machine.fail(as_account("robin", f"heavy-slot --unbook {booked} 2>&1"))
        assert "alex" in refusal, refusal
        waits("robin", "robin-held")
        machine.succeed(as_account("alex", f"heavy-slot --unbook {booked}"))
        starts("robin", "robin-held")

    with subtest("a quiet time ends by itself, with nothing of its account left running"):
        machine.succeed("kill -9 $(cat /home/robin/robin-held.pid)")
        machine.succeed(as_account("alex", "heavy-slot --book now 1m"))
        ask("robin", "robin-later")
        waits("robin", "robin-later")
        machine.wait_until_succeeds("test -s /home/robin/robin-later.pid", timeout=90)
        assert machine.succeed(as_account("robin", "heavy-slot --bookings")) == ""

    with subtest("on a withdrawn machine, both accounts' jobs wait while an earlier one finishes"):
        machine.succeed("kill -9 $(cat /home/robin/robin-later.pid)")
        ask("alex", "alex-runs-on")
        starts("alex", "alex-runs-on")
        shown = machine.succeed(as_account("alex", "heavy-slot --withdraw upgrade")).splitlines()
        assert len(shown) == 1 and "job alex-runs-on, in /home/alex" in shown[0], shown
        for account in ["alex", "robin"]:
            ask(account, f"{account}-withheld")
            waits(account, f"{account}-withheld", withheld)
        machine.succeed("kill -0 $(cat /home/alex/alex-runs-on.pid)")
        machine.succeed("kill -9 $(cat /home/alex/alex-runs-on.pid)")
        machine.wait_until_fails(as_account("alex", "heavy-slot --list") + " | grep running", timeout=30)
        for account in ["alex", "robin"]:
            waits(account, f"{account}-withheld", withheld)

    with subtest("every account reads that the machine is withdrawn, and only the one that did it can put it back"):
        reads_as_withdrawn_by("alex")
        refusal = machine.fail(as_account("robin", "heavy-slot --put-back 2>&1"))
        assert "alex" in refusal, refusal
        reads_as_withdrawn_by("alex")
        machine.succeed(as_account("alex", "heavy-slot --put-back"))
        for account in ["alex", "robin"]:
            starts(account, f"{account}-withheld")
            machine.succeed(f"kill -9 $(cat /home/{account}/{account}-withheld.pid)")
            assert machine.succeed(as_account(account, "heavy-slot --withdrawals")) == ""

    with subtest("a machine that two accounts withdrew stays withdrawn until both put it back"):
        for account in ["alex", "robin"]:
            machine.succeed(as_account(account, "heavy-slot --withdraw"))
        reads_as_withdrawn_by("alex", "robin")
        refusal = machine.fail(as_account("alex", "heavy-slot --put-back 2>&1"))
        assert "robin" in refusal and "alex" not in refusal, refusal
        reads_as_withdrawn_by("robin")

    with subtest("a machine that restarts is still withdrawn, until root puts it back"):
        machine.shutdown()
        machine.start()
        machine.wait_for_unit("multi-user.target")
        reads_as_withdrawn_by("robin")
        for account in ["alex", "robin"]:
            ask(account, f"{account}-restarted")
            waits(account, f"{account}-restarted", withheld)
        machine.succeed("heavy-slot --withdraw upgrade")
        reads_as_withdrawn_by("robin", "root")
        refusal = machine.fail("heavy-slot --put-back 2>&1")
        assert "robin" in refusal, refusal
        reads_as_withdrawn_by("robin")
        machine.fail(as_account("alex", "heavy-slot --put-back robin"))
        reads_as_withdrawn_by("robin")
        machine.succeed("heavy-slot --put-back robin")
        for account in ["alex", "robin"]:
            starts(account, f"{account}-restarted")

    with subtest("an account that is not let in is told so, and takes no slot of its own"):
        status, said = machine.execute(as_account("visitor", "heavy-slot touch ran 2>&1"))
        assert status == 2 and shared in said, said
        machine.fail("test -e /home/visitor/ran")
  '';
}
