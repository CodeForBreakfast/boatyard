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

  # Builds what is missing or older than its source, as make does, and says what
  # it built.
  build = pkgs.writeText "build" ''
    mkdir -p made
    for source in src/*; do
      made=made/''${source#src/}
      if [ ! -e "$made" ] || [ "$source" -nt "$made" ]; then
        cp "$source" "$made"
        echo "built $(cat "$source")"
      fi
    done
  '';

  # Asks the workshop for a job that keeps its files, and never says to start it.
  asks_only = pkgs.writeScript "asks-only" ''
    #!${pkgs.perl}/bin/perl
    use strict;
    use warnings;
    use IPC::Open2;
    my $pid = open2(my $from, my $to, 'ssh', 'workshop', 'heavy-job --serve');
    my $id = 'a' x 32;
    my $request = qq({"version":2,"command":["true"],"memory":0.1,"needs":[],"results":[],"root":"/home/alex/app",)
        . qq("dir":"","home":"/home/alex","keep":{"project":"$id","checkout":"$id"}});
    syswrite $to, pack('a1N', 'Q', length $request) . $request;
    while (1) {
        read($from, my $head, 5) == 5 or exit 1;
        my ($letter, $length) = unpack 'a1N', $head;
        read($from, my $body, $length) if $length;
        last if $letter eq 'R';
    }
    open my $told, '>', '/tmp/told' or die;
    sleep 1000;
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
    say_it('Q', '{"version":2,"command":["touch","/tmp/ran"],"memory":0.1,"needs":[],"results":[],"root":"/home/alex/app","dir":"","home":"/home/alex"}');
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


    def kept(command="", options="", project="app"):
        status, output = laptop.execute(seat(
            f"heavy-job --on workshop --memory 0.1 --keep {options} {command} 2>/tmp/said", project=project
        ))
        assert status == 0, f"{status} {output} {laptop.succeed('cat /tmp/said')}"
        return output


    def kept_folders():
        return workshop.succeed(f"ls {folders} | grep ^kept- || true").split()


    def make_project(path):
        laptop.succeed(seat(
            f"mkdir -p {path}/src && cd {path} && git init -q . && cp ${probe} probe && cp ${build} build && echo one > src/one "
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
        assert result("files") == "./build\n./out/files\n./probe\n./src/one\n", result("files")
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

    with subtest("a job that keeps its folder builds only what changed since the last one"):
        laptop.succeed(seat("echo two > src/two && echo three > src/three && git add src/two src/three"))
        assert kept("sh build") == "built one\nbuilt three\nbuilt two\n"
        assert "starts afresh" in laptop.succeed("cat /tmp/said")
        assert len(kept_folders()) == 1, kept_folders()
        assert kept("sh build") == ""
        laptop.succeed(seat("echo changed > src/two && rm src/three"))
        assert kept("sh -c 'sh build; ls src'") == "built changed\none\ntwo\n"
        # Older than what was built from it, as when it is copied with its date.
        laptop.succeed(seat("echo older > src/two && touch -d '1 day ago' src/two"))
        assert "built older" in kept("sh build")

    with subtest("a file made from another is out of date there where it is at the seat, though git tracks both"):
        # The source comes first by name, and was changed last.
        laptop.succeed(seat("mkdir api && echo made-from-0 > api/made && sleep 0.1 && echo 1 > api/definition && git add api"))
        make = "sh -c 'test api/definition -nt api/made && cp api/definition api/made; cat api/made'"
        assert kept(make) == "1\n"
        # The seat still sends the one that the last job made again.
        assert kept(make) == "1\n"
        laptop.succeed(seat("echo 2 > api/definition"))
        assert kept(make) == "2\n"
        laptop.succeed(seat("echo made-from-2 > api/made"))
        assert kept(make) == "made-from-2\n"
        laptop.succeed(seat("git rm -rqf api"))

    with subtest("a job's results are its own, and not what an earlier job left in the same folder"):
        kept("sh -c 'echo old > out/unit'", "--results out")
        assert result("unit") == "old\n"
        laptop.succeed(seat("echo newer > out/unit"))
        kept("sh -c 'echo new > out/lint'", "--results out")
        assert result("lint") + result("unit") == "new\nnewer\n"
        laptop.succeed(seat("rm -r out"))
        kept("true", "--results out")
        laptop.fail(seat("test -e out/unit || test -e out/lint"))

    with subtest("files that a job made into one file are separate again for the next"):
        laptop.succeed(seat("echo same > run && echo same > text && chmod +x run && git add run text"))
        kept("ln -f run text")
        kept("sh -c 'test -x run && test ! -x text'")
        laptop.succeed(seat("git rm -qf run text"))

    with subtest("a job that does not ask for the kept folder gets a fresh one"):
        output = laptop.succeed(seat("heavy-job --on workshop --memory 0.1 ls 2>/dev/null"))
        assert output == "build\nprobe\nsrc\n", output

    with subtest("a job's home starts with nothing but packages, whatever the last one left there"):
        laptop.succeed(seat("mkdir -p ~/.cache/example && echo lib > ~/.cache/example/lib"))
        packages = "--packages ~/.cache/example"
        kept("sh -c 'echo bad > ~/.cache/example/lib; echo bad > ~/.cache/example/more; echo bad > ~/.profile'", packages)
        output = kept("sh -c 'cd; find . -type f -not -path \"./app/*\"; cat .cache/example/lib'", packages)
        assert output == "./.cache/example/lib\nlib\n", output
        assert kept("sh -c 'ls -A ~'") == "app\n"

    with subtest("a link that a job left in the kept folder is not followed when the next one's files are sent"):
        workshop.succeed("su - jobs -c 'mkdir -p target && echo mine > target/one'")
        kept("sh -c 'rm -r src probe out; ln -s /home/jobs/target src; ln -s /home/jobs/target/one probe; ln -s /home/jobs/target out'")
        kept_folder = f"{folders}/{kept_folders()[0]}"
        workshop.succeed(f"test -L {kept_folder}/files/src && test -L {kept_folder}/files/probe")
        laptop.succeed(seat("rm src/two && rm -rf out"))
        workshop.succeed("su - jobs -c 'echo mine > target/two'")
        output = kept("sh -c 'ls src; test -L src || test -L probe || echo real; echo made > out/result'", "--results out")
        assert output == "one\nreal\n", output
        assert result("result") == "made\n"
        assert workshop.succeed("cd /home/jobs/target && cat *") == "mine\nmine\n"

    with subtest("two jobs of one project at once do not see each other's files"):
        ask("first", "heavy-job --on workshop --memory 0.1 --keep sh -c 'echo first > made/who; sleep 1234; cat made/who'")
        workshop.wait_until_succeeds(is_running(1234), timeout=60)
        assert kept("sh -c 'ls; mkdir made; echo second > made/who'") == "build\nprobe\nsrc\n"
        workshop.succeed("pkill -xf 'sleep 1234'")
        assert status_of("first") == 0
        assert laptop.succeed("cat /tmp/first.out") == "first\n"
        assert len(kept_folders()) == 1, kept_folders()
        assert kept("cat made/who") == "first\n"

    with subtest("no other project's job, and no other worktree's, gets the kept folder"):
        kept("sh -c 'echo secret > notes.txt'")
        assert kept("sh -c 'find / -name notes.txt -not -path \"/proc/*\" 2>/dev/null; ls -d made; true'", project="other") \
            == "/home/alex/other/notes.txt\n"
        workshop.succeed(f"grep -rqx secret {folders}")
        kept("sh -c 'echo changed > notes.txt'", project="other")
        assert kept("cat notes.txt") == "secret\n"
        # Another project that later has the same path.
        laptop.succeed(seat("mv app moved", project=""))
        make_project("app")
        assert kept("ls") == "build\nnotes.txt\nprobe\nsrc\n"
        laptop.succeed(seat("rm -rf app && mv moved app", project=""))
        laptop.succeed(seat(
            "git -c user.name=alex -c user.email=alex@example.invalid commit -q -m base && git worktree add -q ~/worktree"
        ))
        kept("sh -c 'test ! -e made'", project="worktree")
        assert len(kept_folders()) == 4, kept_folders()

    with subtest("one command deletes all that a project's jobs left, and a running job leaves nothing either"):
        ask("running", "heavy-job --on workshop --memory 0.1 --keep sleep 2345", project="worktree")
        workshop.wait_until_succeeds(is_running(2345), timeout=60)
        printed = laptop.succeed(seat("heavy-job --delete-kept 2>&1"))
        assert "kept folders deleted: 1, and jobs still running that will leave none: 1" in printed, printed
        assert len(kept_folders()) == 2, kept_folders()
        workshop.succeed("pkill -xf 'sleep 2345'")
        status_of("running")
        assert len(kept_folders()) == 2, kept_folders()
        kept("sh -c 'test ! -e made'")

    with subtest("a job counts as running from before its files are sent, so that it leaves nothing either"):
        ask("asks-only", "sh -c ${asks_only}")
        laptop.wait_until_succeeds("test -e /tmp/told", timeout=60)
        assert workshop.succeed(f"cat {folders}/job-*/project") == "a" * 32
        laptop.succeed("systemctl stop asks-only")
        no_folder_is_left()

    with subtest("a job cannot leave a folder that is too deep to delete"):
        deep = "i=0; while [ $i -lt 1500 ]; do mkdir dddddddd && cd dddddddd || exit 1; i=$((i + 1)); done; mkdir shut; chmod 0 shut"
        laptop.succeed(seat(f"echo '{deep}' > deep && git add deep"))
        kept("sh -c 'here=$PWD; (. ./deep) && cd && . $here/deep'")
        assert kept("sh -c 'ls -A ~'") == "app\n"
        printed = laptop.succeed(seat("heavy-job --delete-kept 2>&1"))
        assert printed == "heavy-job: workshop: kept folders deleted: 1\n", printed
        laptop.succeed(seat("git rm -qf deep"))

    with subtest("no job gets a kept folder whose deletion was cut short"):
        kept("sh -c 'mkdir many && cd many && seq 60000 | xargs touch'")
        ask("deleting", "heavy-job --delete-kept")
        workshop.wait_until_succeeds(f"test $(find {folders} | wc -l) -lt 60000", timeout=60)
        workshop.execute("pkill -KILL -f 'heavy-job --serv[e]'")
        status_of("deleting")
        assert kept("sh -c 'test ! -e many'") == ""

    with subtest("a job that is stopped leaves nothing for the next"):
        ask("stopped", "heavy-job --on workshop --memory 0.1 --keep sleep 3456")
        workshop.wait_until_succeeds(is_running(3456), timeout=60)
        laptop.succeed("systemctl stop stopped")
        no_folder_is_left()
        assert len(kept_folders()) == 2, kept_folders()

    with subtest("a kept folder goes once it has been unused for a week, or sooner where the disk is nearly full"):
        old, unused = kept_folders()
        workshop.succeed(f"touch -d '8 days ago' {folders}/{old} && touch -d '6 days ago' {folders}/{unused}")
        kept("true")
        assert old not in kept_folders() and unused in kept_folders(), kept_folders()
        free = int(workshop.succeed(f"df -Pk {folders} | tail -1 | awk '{{print $4}}'"))
        size = int(workshop.succeed(f"df -Pk {folders} | tail -1 | awk '{{print $2}}'"))
        spare = 20 * 1024
        workshop.succeed(f"su - jobs -c 'fallocate -l {free - size // 10 - spare}K filler'")
        workshop.succeed(f"fallocate -l {2 * spare}K {folders}/{unused}/files/large")
        newest = next(name for name in kept_folders() if name != unused)
        laptop.succeed(seat("heavy-job --on workshop --memory 0.1 true"))
        workshop.wait_until_fails(f"test -e {folders}/{unused}", timeout=30)
        workshop.succeed(f"test -e {folders}/{newest}")
        workshop.succeed("rm /home/jobs/filler")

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
