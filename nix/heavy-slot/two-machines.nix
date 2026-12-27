{ pkgs, heavySlot }:

# Two virtual machines and real Nix. `home` can send a build to `builder`, and
# each build runs until the test lets it finish. Heavy jobs on `builder` run as
# an account that its Nix daemon refuses.
let
  inherit (pkgs) lib;

  keys = import "${pkgs.path}/nixos/tests/ssh-keys.nix" pkgs;

  # Only `builder` has the feature `far` needs, and only `home` has the one
  # `near` needs.
  builds = pkgs.writeText "builds.nix" ''
    let
      build = name: feature: derivation {
        inherit name;
        system = "${pkgs.stdenv.hostPlatform.system}";
        requiredSystemFeatures = [ feature ];
        builder = "/run/current-system/sw/bin/bash";
        args = [ "-c" '''
          PATH=/run/current-system/sw/bin
          # This passes for a connection that builds something, and must not count.
          # Nix waits for all that holds the build's output, so this lets go of it.
          ln -s "$(type -p bash)" nix-daemon
          ./nix-daemon -c "sleep 1000 & wait" --stdio > /dev/null 2>&1 &
          touch /signals/$name.started
          until [ -e /signals/$name.finish ]; do sleep 0.2; done
          echo done > $out
        ''' ];
      };
    in
    {
      far = build "far" "builder-only";
      near = build "near" "home-only";
      far-beside = build "far-beside" "builder-only";
      near-beside = build "near-beside" "home-only";
      far-shared = build "far-shared" "builder-only";
      near-shared = build "near-shared" "home-only";
      sent = build "sent" "builder-only";
      sent-for-memory = build "sent-for-memory" "builder-only";
      sent-to-root = build "sent-to-root" "root-only";
      client-killed = build "client-killed" "builder-only";
      build-killed = build "build-killed" "builder-only";
      connection-killed = build "connection-killed" "builder-only";
    }
  '';

  common = {
    nix.settings = {
      experimental-features = [ "nix-command" "flakes" ];
      # The builds use the system's own shell and wait for files outside.
      sandbox = false;
      substituters = lib.mkForce [ ];
    };
    systemd.tmpfiles.rules = [ "d /signals 1777 root root" ];
  };
in
pkgs.testers.runNixOSTest {
  name = "heavy-slot-two-machines";

  nodes.builder = {
    imports = [ common ];
    virtualisation.memorySize = 2048;
    nix.settings.system-features = [ "builder-only" "root-only" ];
    nix.settings.allowed-users = [ "root" "nix-login" ];
    nix.settings.trusted-users = [ "root" "nix-login" ];
    services.openssh.enable = true;
    users.users.root.openssh.authorizedKeys.keys = [ keys.snakeOilPublicKey ];
    users.users.nix-login = {
      isNormalUser = true;
      openssh.authorizedKeys.keys = [ keys.snakeOilPublicKey ];
    };
    users.users.seat.isNormalUser = true;
    environment.systemPackages = [ heavySlot ];
  };

  nodes.home = {
    imports = [ common ];
    nix.settings.system-features = [ "home-only" ];
    nix.distributedBuilds = true;
    nix.buildMachines = map (login: login // {
      hostName = "builder";
      sshKey = "/root/key";
      system = pkgs.stdenv.hostPlatform.system;
      maxJobs = 2;
    }) [
      { protocol = "ssh-ng"; sshUser = "nix-login"; supportedFeatures = [ "builder-only" ]; }
      { protocol = "ssh"; sshUser = "root"; supportedFeatures = [ "root-only" ]; }
    ];
    programs.ssh.extraConfig = "StrictHostKeyChecking no";
    environment.systemPackages = [ heavySlot ];
    # Nix's daemon does not trust this user, as it trusts no ordinary one.
    users.users.seat.isNormalUser = true;
    users.users.neighbour.isNormalUser = true;
    users.groups.heavy-jobs.members = [ "seat" "neighbour" ];
  };

  testScript = ''
    def as_account(account, command):
        return f"runuser -l {account} -c '{command}'"

    def seat(command):
        return as_account("seat", command)

    def ask(name, command, machine=home, memory=0.1):
        machine.succeed(seat(f"heavy-slot --memory {memory} {command}") + f" > /tmp/{name}.said 2>&1 &")

    def nix_build(*names):
        return "nix build --no-link -f ${builds} " + " ".join(names)

    def finish(machine, name):
        machine.succeed(f"touch /signals/{name}.finish")

    def lists(state):
        return seat("heavy-slot --list") + f" | grep '^{state} .*: nix build'"

    def send(name):
        home.succeed(seat(nix_build(name)) + f" > /tmp/{name}.log 2>&1 &")
        builder.wait_for_file(f"/signals/{name}.started", timeout=120)
        builder.wait_until_succeeds("pgrep -G nixbld -x nix-daemon", timeout=30)
        listed = builder.succeed(seat("heavy-slot --list"))
        assert listed.count("building for another machine ") == 1, listed


    def waits_at_builder(name, reason, memory=0.1):
        ask(name, f"touch /tmp/{name}.ran", machine=builder, memory=memory)
        builder.wait_until_succeeds(
            seat("heavy-slot --list") + f" | grep '^{reason} [0-9]*s with .*: touch /tmp/{name}.ran'", timeout=30
        )
        builder.sleep(3)
        builder.fail(f"test -e /tmp/{name}.ran")


    def starts_at_builder(name):
        builder.wait_for_file(f"/tmp/{name}.ran", timeout=60)
        builder.fail(seat("heavy-slot --list") + " | grep '^building for another machine '")


    def set_slots_at_builder(count):
        builder.succeed(seat(f"mkdir -p .config/boatyard && echo {count} > .config/boatyard/heavy-slots"))


    takes_the_slot = seat("timeout 10 heavy-slot --memory 0.1 true")

    start_all()
    home.wait_for_unit("multi-user.target")
    builder.wait_for_unit("sshd.service")
    home.succeed("install -m 600 ${keys.snakeOilPrivateKey} /root/key")
    for login in ["root", "nix-login"]:
        home.wait_until_succeeds(f"ssh -i /root/key {login}@builder true", timeout=60)
    home.succeed(seat("mkdir -p .config/boatyard && echo 1 > .config/boatyard/heavy-slots"))

    with subtest("a build on the other machine leaves the slot at home free"):
        ask("far", nix_build("far"))
        builder.wait_for_file("/signals/far.started", timeout=120)
        home.wait_until_succeeds(lists("building on another machine"), timeout=30)
        home.succeed(takes_the_slot)
        home.fail("test -e /signals/far.started")
        builder.fail("test -e /signals/far.finish")
        finish(builder, "far")
        home.wait_until_fails(seat("heavy-slot --list") + " | grep nix", timeout=60)

    with subtest("a build at home fills the slot"):
        ask("near", nix_build("near"))
        home.wait_for_file("/signals/near.started", timeout=120)
        home.succeed(lists("running"))
        home.fail(takes_the_slot)
        finish(home, "near")
        home.wait_until_fails(seat("heavy-slot --list") + " | grep nix", timeout=60)
        home.succeed(takes_the_slot)

    with subtest("one command that builds on both fills the slot while it builds at home"):
        ask("both", nix_build("far-beside", "near-beside"))
        builder.wait_for_file("/signals/far-beside.started", timeout=120)
        home.wait_for_file("/signals/near-beside.started", timeout=120)
        home.wait_until_succeeds(lists("running"), timeout=30)
        home.fail(takes_the_slot)
        finish(home, "near-beside")
        home.wait_until_succeeds(lists("building on another machine"), timeout=30)
        home.succeed(takes_the_slot)
        finish(builder, "far-beside")
        home.wait_until_fails(seat("heavy-slot --list") + " | grep nix", timeout=60)

    with subtest("another account that shares the slots takes the one that is free"):
        home.succeed("install -d -m 1770 -g heavy-jobs /var/lib/boatyard/heavy-slot")
        home.succeed("mkdir -p /etc/boatyard && echo 1 > /etc/boatyard/heavy-slots")
        neighbour_takes_the_slot = as_account("neighbour", "timeout 10 heavy-slot --memory 0.1 true")
        ask("shared", nix_build("far-shared", "near-shared"))
        builder.wait_for_file("/signals/far-shared.started", timeout=120)
        home.wait_for_file("/signals/near-shared.started", timeout=120)
        home.wait_until_succeeds(lists("running"), timeout=30)
        home.fail(neighbour_takes_the_slot)
        finish(home, "near-shared")
        home.wait_until_succeeds(neighbour_takes_the_slot, timeout=30)
        home.succeed(lists("building on another machine"))
        finish(builder, "far-shared")
        home.wait_until_fails(seat("heavy-slot --list") + " | grep nix", timeout=60)

    set_slots_at_builder(1)
    asks_the_daemon = "nix store info --store daemon"
    builder.succeed(as_account("nix-login", asks_the_daemon))
    builder.fail(seat(asks_the_daemon))

    for build in ["sent", "sent-to-root"]:
        with subtest(f"a heavy job waits for the slot of a build that came in: {build}"):
            send(build)
            waits_at_builder(f"after-{build}", "waiting")
            finish(builder, build)
            starts_at_builder(f"after-{build}")

    with subtest("a heavy job waits for the memory of a build that came in, with a slot free"):
        set_slots_at_builder(2)
        send("sent-for-memory")
        waits_at_builder("needs-half", "waiting for memory", memory=1)
        builder.succeed(takes_the_slot)
        finish(builder, "sent-for-memory")
        starts_at_builder("needs-half")
        set_slots_at_builder(1)

    kills = {
        "client-killed": lambda: home.succeed("pkill -KILL -u seat -f client-killed"),
        "build-killed": lambda: builder.succeed("pkill -KILL -G nixbld"),
        "connection-killed": lambda: builder.succeed("pkill -KILL -u nix-login -f -- --stdio"),
    }
    for build, kill in kills.items():
        with subtest(f"a heavy job starts once the build is gone: {build}"):
            send(build)
            waits_at_builder(f"after-{build}", "waiting")
            kill()
            starts_at_builder(f"after-{build}")
            builder.fail("pgrep -G nixbld")

    with subtest("a program of root's that anyone can start passes for no build that came in"):
        builder.succeed("install -D -m 4755 ${pkgs.perl}/bin/perl /var/forged/nix-daemon")
        builder.succeed(
            seat('sleep 60 & exec /var/forged/nix-daemon -e "sleep 60" -- --stdio') + " > /tmp/forged.log 2>&1 &"
        )
        builder.wait_until_succeeds("pgrep -u root -f '^/var/forged/nix-daemon'", timeout=30)
        builder.fail(seat("heavy-slot --list") + " | grep '^building for another machine '")

    print(home.succeed("tail -n +1 /tmp/*.said"))
    print(builder.succeed("tail -n +1 /tmp/*.said"))
    home.fail("grep -i error /tmp/*.said")
  '';
}
