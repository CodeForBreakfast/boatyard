# The kernel holds a job to its memory, for accounts with no sudo on a machine
# with swap. A build has no systemd to ask, so this takes a virtual machine.
# See docs/design.md, "Heavy-job slots".
{ pkgs, heavySlot }:

pkgs.testers.runNixOSTest {
  name = "heavy-slot-limit";

  nodes.machine = {
    virtualisation.memorySize = 2048;
    virtualisation.diskSize = 4096;
    # A test machine has no swap otherwise.
    swapDevices = pkgs.lib.mkOverride 0 [{ device = "/swap"; size = 2048; }];
    # A test machine would crash where the kernel stops a job.
    boot.kernel.sysctl."vm.panic_on_oom" = 0;
    users.users = {
      alex.isNormalUser = true;
      # No person logs in to this one, as with an account made for seats.
      seats = { isNormalUser = true; linger = true; };
      visitor.isNormalUser = true;
    };
    environment.systemPackages = [ heavySlot pkgs.perl ];
    environment.etc."heavy-slot-limit".source = ../../tests/heavy-slot-limit;
  };

  testScript = ''
    home = "/home/seats"


    def as_service(account, name, command, *options):
        """Runs a command as a system service does, which logs nobody in."""
        return (
            f"systemd-run --unit={name} --uid={account} --working-directory=/home/{account} "
            f"--setenv=HOME=/home/{account} --setenv=PATH=/run/current-system/sw/bin "
            f"--expand-environment=no {' '.join(options)} {command} 2>&1"
        )


    def suite(account, name, held_by):
        said = machine.succeed(as_service(
            account, name, "${pkgs.bash}/bin/bash /etc/heavy-slot-limit",
            f"--setenv=HELD_BY={held_by}", "--pipe", "--wait",
        ))
        print(said)
        assert "all passed" in said, said
        return said


    def scopes(account):
        return machine.succeed(
            f"systemctl --user --machine={account}@ list-units --all --plain --no-legend 'heavy-slot-*'"
        ).split("\n")[:-1]


    machine.wait_for_unit("multi-user.target")
    machine.wait_for_unit("swap.swap")
    machine.wait_until_succeeds("systemctl is-active user@$(id -u seats)")

    with subtest("the accounts have no sudo, and the machine has swap"):
        for account in ["alex", "seats"]:
            machine.fail(f"su - {account} -c 'sudo -n true'")
        assert int(machine.succeed("awk '$1 == \"SwapFree:\" {print $2}' /proc/meminfo")) > 1500000

    with subtest("the kernel holds a seat's jobs to their memory, and only a job over its need is stopped"):
        suite("seats", "suite", "kernel")
        assert scopes("seats") == [], scopes("seats")

    with subtest("a job that takes its memory at once does not reach the swap"):
        machine.succeed("dmesg --clear")
        before = int(machine.succeed("awk '$1 == \"pswpout\" {print $2}' /proc/vmstat"))
        status, said = machine.execute(as_service(
            "seats", "sudden", "heavy-slot --memory 0.25 perl -e '$held = pack(q(N), 7) x 400000000; sleep 60'",
            "--pipe", "--wait",
        ))
        assert status == 137, status
        assert "because it took more memory than the 0.25 GiB it asked for" in said, said
        swapped = int(machine.succeed("awk '$1 == \"pswpout\" {print $2}' /proc/vmstat")) - before
        assert swapped < 2560, f"{swapped} pages went to swap"

    with subtest("the kernel ends a job because the host has no memory, and the seat is not told that it passed its need"):
        # What the job reads fills it up to its limit, and the kernel then picks the job first.
        machine.succeed(f"head -c 300M /dev/zero > {home}/read; sync; echo 3 > /proc/sys/vm/drop_caches")
        machine.succeed(as_service(
            "seats", "picked", "heavy-slot --memory 0.1 sh -c "
            "'cat read > /dev/null; echo 1000 > /proc/self/oom_score_adj; echo $$ > picked.pid; sleep 1000'",
            f"--property=StandardError=file:{home}/picked.said", "--remain-after-exit",
        ))
        machine.wait_until_succeeds(f"test -s {home}/picked.pid")
        machine.succeed("echo f > /proc/sysrq-trigger")
        machine.wait_until_succeeds("systemctl show -P SubState picked | grep -E 'exited|failed'", timeout=60)
        assert machine.succeed("systemctl show -P ExecMainStatus picked").strip() == "137"
        assert machine.succeed(f"cat {home}/picked.said") == ""

    with subtest("MEASURE: files that a job writes faster than the disk takes them"):
        for need in ["0.1", "0.25", "0.5"]:
            for go in range(3):
                status, said = machine.execute(as_service(
                    "seats", f"writes-{need}-{go}",
                    f"heavy-slot --memory {need} head -c 1200M /dev/zero", f"--property=StandardOutput=truncate:{home}/written",
                    "--wait",
                ))
                print(f"MEASURED {need} GiB, go {go}: status {status}")
                machine.succeed(f"rm {home}/written; sync")

    with subtest("a job ends with the service that its seat runs in"):
        machine.succeed(
            "systemd-run --user --machine=seats@ --unit=seat --setenv=PATH=/run/current-system/sw/bin "
            "heavy-slot --memory 0.1 sh -c 'timeout 1000 sleep 1234; sleep 1000'"
        )
        machine.wait_until_succeeds("pgrep -xf 'sleep 1234'")
        assert len(scopes("seats")) == 1, scopes("seats")
        machine.succeed("systemctl --user --machine=seats@ stop seat")
        machine.wait_until_fails("pgrep -xf 'sleep 1234'", timeout=30)

    with subtest("a job runs on where its service leaves what it started, and does not start the service again"):
        machine.succeed(
            "systemd-run --user --machine=seats@ --unit=launcher --property=KillMode=process "
            "--setenv=PATH=/run/current-system/sw/bin --expand-environment=no "
            "sh -c 'echo ran >> launched; (sleep 2; heavy-slot --memory 0.1 sh -c \"sleep 3; echo finished > left\") & sleep 1'"
        )
        machine.wait_until_succeeds(f"test -s {home}/left", timeout=60)
        assert machine.succeed(f"cat {home}/launched") == "ran\n"

    with subtest("an account with nothing set up is told so, and its jobs are watched instead"):
        said = suite("visitor", "unprepared", "watch")
        assert "the kernel does not hold this job to its memory" in said, said

    with subtest("a kernel that would crash the host at a job's limit is given none"):
        machine.succeed("sysctl vm.panic_on_oom=2")
        said = machine.succeed(as_service("seats", "crashing", "heavy-slot true", "--pipe", "--wait"))
        assert "vm.panic_on_oom=2" in said, said
  '';
}
