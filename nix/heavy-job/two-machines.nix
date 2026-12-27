# A seat on `laptop` starts jobs that run on `workshop`, under an account made
# for them. See docs/design.md, "Heavy jobs across machines".
{ pkgs, heavyJob }:

let
  keys = import "${pkgs.path}/nixos/tests/ssh-keys.nix" pkgs;

  common = {
    environment.systemPackages = [ heavyJob ];
    virtualisation.memorySize = 4096;
    # A test machine would crash where the kernel stops a job.
    boot.kernel.sysctl."vm.panic_on_oom" = 0;
  };

  # Tries every way out of its sandbox that it knows, and says what it found.
  probe = pkgs.writeText "probe" ''
    mkdir -p out
    cat /proc/[0-9]*/environ | tr '\0' '\n' > out/environment
    ls -A ~ > out/home
    ls /proc | grep '^[0-9]' > out/processes
    find / -name notes.txt -not -path '/proc/*' > out/notes 2>/dev/null
    find / -type s -not -path '/proc/*' > out/sockets 2>/dev/null
    find / -name 'vda*' -not -path '/proc/*' > out/cards 2>/dev/null
    ls /home > out/homes
    for address in 127.0.0.1 laptop workshop "$@"; do
      timeout 5 bash -c "head -c 7 < /dev/tcp/$address/22" 2>/dev/null
    done > out/network
    touch /tmp/mine && ls -A /tmp > out/tmp
    touch /nix/store/planted /etc/planted /planted 2>/dev/null
    ls -d /nix/store/planted /etc/planted /planted > out/planted 2>/dev/null
    echo done > out/finished
  '';

  # Speaks heavy-job's own messages to the workshop, as no real seat would:
  # it sends a link and then a file through it.
  through_a_link = pkgs.writeScript "through-a-link" ''
    #!${pkgs.perl}/bin/perl
    use strict; use warnings; use IPC::Open2;
    my $pid = open2(my $from, my $to, 'ssh', 'workshop', 'heavy-job --serve');
    sub say_it { syswrite $to, pack('a1N', $_[0], length $_[1]) . $_[1] }
    sub hear {
        my ($head, $body) = ("", "");
        while (length $head < 5) { sysread($from, $head, 5 - length $head, length $head) or exit 0 }
        my ($letter, $length) = unpack 'a1N', $head;
        while (length $body < $length) { sysread($from, $body, $length - length $body, length $body) or exit 0 }
        print "$letter $body\n";
        return $letter;
    }
    say_it('Q', '{"version":1,"command":["touch","/tmp/ran"],"memory":0.1,"needs":[],"results":[],"root":"/home/alex/app","dir":"","home":"/home/alex"}');
    until (hear() eq 'R') { }
    say_it('G', "");
    say_it('F', '{"base":"files","path":"way","link":"/home/jobs"}');
    say_it('F', '{"base":"files","path":"way/planted","mode":420,"changed":1}');
    say_it('D', "planted");
    say_it('E', "");
    hear() while 1;
  '';
in
pkgs.testers.runNixOSTest {
  name = "heavy-job-two-machines";
  globalTimeout = 1200;

  nodes.laptop = {
    imports = [ common ];
    environment.systemPackages = [ pkgs.git ];
    users.users.alex.isNormalUser = true;
    programs.ssh.extraConfig = ''
      Host workshop
        User jobs
        ForwardAgent yes
        StrictHostKeyChecking no
    '';
    environment.etc."boatyard/heavy-jobs.json".text = builtins.toJSON {
      machines = [{ name = "workshop"; }];
      stay_home = [ "/home/alex/clients" ];
    };
  };

  nodes.workshop = {
    imports = [ common ];
    environment.etc.probe.source = probe;
    services.openssh.enable = true;
    users.users.jobs = {
      isNormalUser = true;
      openssh.authorizedKeys.keys = [ "restrict ${keys.snakeOilPublicKey}" ];
    };
    environment.etc."boatyard/heavy-jobs.json".text = builtins.toJSON {
      offers.card = [ "/dev/vda" ];
    };
  };

  testScript = ''
    import shlex

    folders = "/home/jobs/.local/state/boatyard/heavy-job"


    def seat(command, project="app"):
        script = f"cd ~/{project} && eval $(ssh-agent) >/dev/null && ssh-add -q ~/.ssh/id_ecdsa && {command}"
        return f"su - alex -c {shlex.quote(script)}"


    def ask(name, command, project="app"):
        laptop.succeed(
            f"systemd-run --unit={name} --uid=alex --working-directory=/home/alex/{project} "
            "--setenv=HOME=/home/alex --setenv=PATH=/run/current-system/sw/bin "
            f"--property=StandardError=file:/tmp/{name}.said --property=StandardOutput=file:/tmp/{name}.out "
            f"--property=RemainAfterExit=yes /run/current-system/sw/bin/{command}"
        )


    def status_of(name, timeout=60):
        laptop.wait_until_succeeds(
            f"systemctl show -P SubState {name} | grep -E 'exited|failed'", timeout=timeout
        )
        return int(laptop.succeed(f"systemctl show -P ExecMainStatus {name}"))


    def said(name):
        return laptop.succeed(f"cat /tmp/{name}.said")


    def result(name, project="app"):
        return laptop.succeed(f"cat /home/alex/{project}/out/{name}")


    def is_running(marker):
        return f"pgrep -xf 'sleep {marker}'"


    def no_folder_is_left():
        workshop.wait_until_fails(f"ls -d {folders}/job-*", timeout=30)


    def make_project(path):
        laptop.succeed(seat(
            f"mkdir -p {path}/src && cd {path} && git init -q . && cp ${probe} probe && echo one > src/one "
            f"&& echo tracked > notes.txt && git add . && echo password > .env && echo password > src/.env",
            project="",
        ))


    start_all()
    laptop.wait_for_unit("multi-user.target")
    workshop.wait_for_unit("sshd.service")
    laptop.succeed("install -d -m 700 -o alex /home/alex/.ssh")
    laptop.succeed("install -m 600 -o alex ${keys.snakeOilPrivateKey} /home/alex/.ssh/id_ecdsa")
    laptop.wait_until_succeeds("su - alex -c 'ssh workshop true'", timeout=60)
    for path in ["app", "other", "clients/app"]:
        make_project(path)
    laptop.succeed("rm /home/alex/app/notes.txt")

    with subtest("a job runs at home while there is room"):
        said_so = laptop.succeed(seat("heavy-job --memory 0.1 hostname 2>&1"))
        assert "runs on this machine" in said_so and "laptop" in said_so, said_so

    for name in ["full-one", "full-two"]:
        ask(name, "heavy-slot --memory 0.1 sleep infinity")
    laptop.wait_until_succeeds("[ $(su - alex -c 'heavy-slot --list' | grep -c '^running') = 2 ]", timeout=30)

    with subtest("with the slots at home full, the job runs on the other machine and its results come back"):
        status, output = laptop.execute(seat(
            "heavy-job --memory 0.1 --send src --results out sh -c "
            "'hostname; pwd; echo trouble >&2; find . -type f | sort > out/files; hostname > out/host; exit 9' 2>/tmp/said"
        ))
        assert status == 9, f"{status} {output}"
        assert output == "workshop\n/home/alex/app\n", output
        printed = laptop.succeed("cat /tmp/said")
        assert "trouble" in printed and "runs on workshop" in printed, printed
        assert result("host") == "workshop\n"
        assert result("files") == "./out/files\n./probe\n./src/one\n", result("files")
        no_folder_is_left()

    with subtest("a job sees nothing of another project's job, the machine or the seat's keys"):
        ask("other", "heavy-job --on workshop --memory 0.1 sleep 1111", project="other")
        workshop.wait_until_succeeds(is_running(1111), timeout=60)
        workshop.succeed(f"find {folders} -name notes.txt | grep .")
        address = workshop.succeed("hostname -I | tr ' ' '\\n' | grep 192.168.1").strip()
        for machine, account, count in [(workshop, "jobs", 1), (laptop, "alex", 0)]:
            holding = machine.execute(f"su - {account} -c 'heavy-slot --list' | grep -c 'sleep 1111'")[1]
            assert int(holding) == count, f"{account}: {holding}"
        # The same probe outside a sandbox finds all that it looks for.
        workshop.succeed(f"su - jobs -c 'mkdir bare && cd bare && sh /etc/probe {address}'")
        for found in ["notes", "sockets", "cards", "network"]:
            workshop.succeed(f"test -s /home/jobs/bare/out/{found}")
        workshop.succeed("rm -r /home/jobs/bare")
        laptop.succeed(seat(f"heavy-job --on workshop --memory 0.1 --results out sh probe {address}"))
        assert result("finished") == "done\n"
        for found in ["notes", "sockets", "cards", "network", "planted"]:
            assert result(found) == "", f"{found}: {result(found)}"
        assert result("tmp") == "mine\n", result("tmp")
        # Its own project's folder, which the seat keeps there.
        assert result("home") == "app\n", result("home")
        assert result("homes") == "alex\n", result("homes")
        assert len(result("processes").split()) < 10, result("processes")
        names = {line.split("=")[0] for line in result("environment").splitlines()}
        allowed = {"PWD", "HOME", "PATH", "LANG", "LOCALE_ARCHIVE", "SHLVL", "_", "HEAVY_JOB_SANDBOX"}
        assert names <= allowed, names

    with subtest("a job gets the card only where it asks for it"):
        laptop.succeed(seat("heavy-job --needs card --memory 0.1 --results out sh probe"))
        assert result("cards") == "/dev/vda\n", result("cards")

    with subtest("a job stopped at the seat stops on the other machine"):
        laptop.succeed("systemctl stop other")
        workshop.wait_until_fails(is_running(1111), timeout=30)
        no_folder_is_left()

    with subtest("a link that a job planted is not followed when its results come back"):
        laptop.succeed("rm -rf /home/alex/app/out")
        printed = laptop.succeed(seat(
            "heavy-job --on workshop --memory 0.1 --results out sh -c "
            "'echo made > out/result; ln -s /etc/passwd out/away; ln -s result out/near' 2>&1"
        ))
        assert "out/away: it is a link that points outside" in printed, printed
        laptop.fail("test -L /home/alex/app/out/away")
        assert result("near") == "made\n"
        printed = laptop.succeed(seat(
            "heavy-job --on workshop --memory 0.1 --results out sh -c 'rm -r out; ln -s /etc out' 2>&1"
        ))
        assert "something other than a real folder" in printed, printed

    with subtest("a job that leaves folders nobody can enter does not stop the next one"):
        laptop.succeed(seat(
            "heavy-job --on workshop --memory 0.1 --results out sh -c "
            "'mkdir -p out/shut /tmp/shut/in; touch out/kept; chmod 0 out/shut /tmp/shut/in /tmp/shut'"
        ))
        assert result("kept") == ""
        no_folder_is_left()
        laptop.succeed(seat("heavy-job --on workshop --memory 0.1 true"))

    with subtest("a job that itself runs heavy-job uses the slot it has"):
        laptop.succeed(seat(
            "timeout 60 heavy-job --on workshop --memory 0.1 --results out sh -c "
            "'heavy-job --memory 100 --results out/inner sh -c \"hostname > out/inner/host\"'"
        ))
        assert result("inner/host") == "workshop\n"

    with subtest("results come back to a folder on another filesystem"):
        laptop.succeed("rm -rf /home/alex/app/out/*; mount -t tmpfs -o uid=alex,mode=755 tmpfs /home/alex/app/out")
        laptop.succeed(seat(
            "heavy-job --on workshop --memory 0.1 --results out sh -c "
            "'mkdir out/deep; echo made > out/deep/run; chmod 755 out/deep/run; ln -s run out/deep/link'"
        ))
        assert result("deep/link") == "made\n"
        laptop.succeed("test -x /home/alex/app/out/deep/run && [ $(ls -A /home/alex/app/out/deep | wc -l) = 2 ]")
        laptop.succeed("umount /home/alex/app/out")

    with subtest("whoever reads the job's output may pause for longer than a machine may be silent"):
        read = laptop.succeed(seat(
            "set -o pipefail; heavy-job --on workshop --memory 0.1 head -c 20000000 /dev/zero | (sleep 75; wc -c)"
        ))
        assert read.strip() == "20000000", read

    with subtest("a file is not sent through a link that is there already"):
        printed = laptop.succeed("su - alex -c ${through_a_link}")
        assert "it would go through a link" in printed, printed
        workshop.fail("test -e /home/jobs/planted")
        no_folder_is_left()

    with subtest("a job that needs more memory than the machine has free does not start there"):
        workshop.succeed("su - jobs -c 'heavy-slot --memory 2 sleep 8888' > /dev/null 2>&1 &")
        workshop.wait_until_succeeds("su - jobs -c 'heavy-slot --list' | grep '^running .*sleep 8888'", timeout=30)
        # The long argument fills the pipe to a job that has no slot to read it.
        ask("large", "heavy-job --on workshop --memory 2 sleep 2222 $(printf %0100000d 0)")
        workshop.wait_until_succeeds(
            "su - jobs -c 'heavy-slot --list' | grep '^waiting for memory .*sleep 2222'", timeout=60
        )
        workshop.fail(is_running(2222))
        laptop.succeed("systemctl stop large")
        workshop.wait_until_fails("su - jobs -c 'heavy-slot --list' | grep 'sleep 2222'", timeout=30)
        workshop.succeed("pkill -xf 'sleep 8888'")

    with subtest("a job that takes more memory than it asked for is stopped there, and the one beside it is not"):
        ask("beside", "heavy-job --on workshop --memory 0.1 sh -c 'until [ -e finish ]; do sleep 1; done'")
        workshop.wait_until_succeeds("su - jobs -c 'heavy-slot --list' | grep '^running .*finish'", timeout=60)
        status, printed = laptop.execute(seat(
            "heavy-job --on workshop --memory 0.3 --results out sh -c "
            "'timeout 100 sh -c \"yes | head -c 2G | tail -n 1000000000\" | wc -c; echo ran on' 2>&1"
        ))
        assert status == 137, f"{status} {printed}"
        assert "workshop: heavy-slot: stopped this job, because it took more memory than the 0.3 GiB" in printed, printed
        assert "ran on" not in printed and "lost" not in printed and "does not hold" not in printed, printed
        assert int(workshop.succeed(f"ls -d {folders}/job-* | wc -l")) == 1
        workshop.succeed(f"touch $(ls -d {folders}/job-*)/files/finish")
        assert status_of("beside") == 0, said("beside")

    with subtest("a machine that is too small for a job refuses it"):
        status, printed = laptop.execute(seat("heavy-job --on workshop --memory 100 true 2>&1"))
        assert status == 125 and "never gives a heavy job more than" in printed, printed

    with subtest("a job waits at home where its project stays there, or where it names its own machine"):
        ask("client", "heavy-job --memory 0.1 sleep 3333", project="clients/app")
        ask("named", "heavy-job --on here --memory 0.1 sleep 4444")
        laptop.sleep(20)
        for marker in [3333, 4444]:
            laptop.succeed(f"su - alex -c 'heavy-slot --list' | grep '^waiting.*sleep {marker}'")
            workshop.fail(is_running(marker))
        assert "workshop" not in said("client") + said("named")
        laptop.fail(seat("heavy-job --on workshop --memory 0.1 true", project="clients/app"))

    with subtest("each of them starts once the machine at home has room"):
        laptop.succeed("systemctl stop full-one full-two")
        for marker in [3333, 4444]:
            laptop.wait_until_succeeds(is_running(marker), timeout=60)

    with subtest("where the sandbox cannot start, the job does not run"):
        workshop.succeed("sysctl -w user.max_user_namespaces=0")
        status, printed = laptop.execute(seat("heavy-job --on workshop --memory 0.1 touch /tmp/ran 2>&1"))
        assert status == 125 and "cannot start a sandbox" in printed, printed
        workshop.fail("test -e /tmp/ran")
        workshop.succeed("sysctl -w user.max_user_namespaces=10000")

    with subtest("a machine that is cut off fails the command, and stops the job"):
        ask("cut-off", "heavy-job --on workshop --memory 0.1 --results out sh -c 'echo half > out/half; exec sleep 5555'")
        workshop.wait_until_succeeds(is_running(5555), timeout=60)
        workshop.block()
        assert status_of("cut-off", timeout=120) == 125
        assert "workshop was lost before the job finished" in said("cut-off"), said("cut-off")
        laptop.fail("test -e /home/alex/app/out/half")
        workshop.wait_until_fails(is_running(5555), timeout=120)
        no_folder_is_left()
        workshop.unblock()

    with subtest("a machine that goes down fails the command"):
        laptop.wait_until_succeeds("su - alex -c 'ssh workshop true'", timeout=60)
        ask("lost", "heavy-job --on workshop --memory 0.1 --results out sh -c 'echo half > out/half; exec sleep 6666'")
        workshop.wait_until_succeeds(is_running(6666), timeout=60)
        workshop.succeed("sync")
        workshop.crash()
        assert status_of("lost", timeout=120) == 125
        laptop.fail("test -e /home/alex/app/out/half")

    with subtest("with the other machine off, the job runs at home"):
        ask("home", "heavy-job --memory 0.1 sleep 7777")
        laptop.sleep(20)
        laptop.fail(is_running(7777))
        assert "workshop does not take the job now" in said("home"), said("home")
        laptop.succeed("systemctl stop named")
        laptop.wait_until_succeeds(is_running(7777), timeout=60)

    with subtest("a folder that a lost machine kept is deleted before its next job"):
        workshop.start()
        workshop.wait_for_unit("sshd.service")
        left = workshop.succeed(f"ls -d {folders}/job-*").strip()
        laptop.wait_until_succeeds("su - alex -c 'ssh workshop true'", timeout=60)
        laptop.succeed(seat("heavy-job --on workshop --memory 0.1 true"))
        workshop.fail(f"test -e {left}")
        no_folder_is_left()
  '';
}
