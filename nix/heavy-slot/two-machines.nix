{ pkgs, heavySlot }:

# Two virtual machines and real Nix. `home` can send a build to `builder`, and
# each build runs until the test lets it finish.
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
    nix.settings.system-features = [ "builder-only" ];
    services.openssh.enable = true;
    users.users.root.openssh.authorizedKeys.keys = [ keys.snakeOilPublicKey ];
  };

  nodes.home = {
    imports = [ common ];
    nix.settings.system-features = [ "home-only" ];
    nix.distributedBuilds = true;
    nix.buildMachines = [{
      hostName = "builder";
      protocol = "ssh-ng";
      sshUser = "root";
      sshKey = "/root/key";
      system = pkgs.stdenv.hostPlatform.system;
      maxJobs = 2;
      supportedFeatures = [ "builder-only" ];
    }];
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

    def ask(name, command):
        home.succeed(seat(f"heavy-slot --memory 0.1 {command}") + f" > /tmp/{name}.said 2>&1 &")

    def nix_build(*names):
        return "nix build --no-link -f ${builds} " + " ".join(names)

    def finish(machine, name):
        machine.succeed(f"touch /signals/{name}.finish")

    def lists(state):
        return seat("heavy-slot --list") + f" | grep '^{state} .*: nix build'"

    takes_the_slot = seat("timeout 10 heavy-slot --memory 0.1 true")

    start_all()
    home.wait_for_unit("multi-user.target")
    builder.wait_for_unit("sshd.service")
    home.succeed("install -m 600 ${keys.snakeOilPrivateKey} /root/key")
    home.wait_until_succeeds("ssh -i /root/key root@builder true", timeout=60)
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

    print(home.succeed("tail -n +1 /tmp/*.said"))
    home.fail("grep -i error /tmp/*.said")
  '';
}
