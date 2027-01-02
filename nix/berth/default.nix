{ pkgs }:

let
  berth = pkgs.callPackage ./package.nix { };
  sign-on = pkgs.callPackage ../sign-on/package.nix { };

  openByHand = pkgs.writeShellScript "herdr-open-by-hand" ''
    exec bash ${../../tests/herdr-open-by-hand} "$@"
  '';

  # Each suite runs against a herdr server of its own inside the build
  # sandbox.
  herdrSuite = suite: pkgs.runCommand "berth-${suite}"
    { nativeBuildInputs = [ berth sign-on pkgs.bash pkgs.coreutils pkgs.herdr pkgs.jq ]; } ''
    export BERTH_OPEN_BY_HAND=${openByHand} BERTH_SHOW=${showHerdr} BERTH_PERSON=${herdrPerson}
    bash ${../../tests/with-herdr-yard} bash ${../../tests + "/${suite}"}
    touch $out
  '';

  showHerdr = pkgs.writeShellScript "herdr-show" ''
    exec ${pkgs.expect}/bin/expect ${../../tests/herdr-show}
  '';

  herdrPerson = pkgs.writeShellScript "herdr-person" ''
    PATH=${pkgs.lib.makeBinPath [ pkgs.gawk pkgs.unixtools.ps ]}:$PATH exec bash ${../../tests/herdr-person} "$@"
  '';

  openByHandInApp = pkgs.writeShellScript "herdr-app-open-by-hand" ''
    exec bash ${../../tests/herdr-app-open-by-hand} "$@"
  '';

  # Each suite runs against a herdr-core of its own inside the build sandbox.
  # hc cannot type text without pressing Enter, so text that berth holds for
  # the next Enter does not show on screen until then.
  herdrAppSuite = suite: pkgs.runCommand "berth-${suite}-herdr-app"
    { nativeBuildInputs = [ berth sign-on pkgs.bash pkgs.coreutils pkgs.flock pkgs.herdr-core pkgs.jq ]; } ''
    export BERTH_OPEN_BY_HAND=${openByHandInApp}
    export BERTH_CONTRACT_GAPS="unsent-text-shows"
    bash ${../../tests/with-herdr-app-yard} bash ${../../tests + "/${suite}"}
    touch $out
  '';
in
{
  packages.berth = berth;

  checks = {
    berth-contract-herdr = herdrSuite "berth-contract";
    # The core is served as if from a Claude Code seat in a herdr pane, whose
    # dev shell names a shell of its own.
    berth-contract-herdr-app = (herdrAppSuite "berth-contract").overrideAttrs {
      BERTH_SERVED_WITH = "HERDR_PANE_ID=w1:p1 HERDR_ENV=1 BERTH_ID=w1:p1 CLAUDECODE=1 CLAUDE_CODE_CHILD_SESSION=1 SHELL=/seat/bin/bash";
    };
    berth-layout-contract-herdr = herdrSuite "berth-layout-contract";
    berth-layout-contract-herdr-app = herdrAppSuite "berth-layout-contract";
    berth-herdr-app-caller = herdrAppSuite "herdr-app-caller";
    berth-herdr-app-layout = herdrAppSuite "herdr-app-layout";
    berth-herdr-app-long-list = herdrAppSuite "herdr-app-long-list";
    # A yard other than the default one shows a seat taking its yard from
    # the serve rather than from a fallback.
    berth-herdr-app-restore = (herdrAppSuite "herdr-app-restore").overrideAttrs {
      BERTH_TEST_YARD = "spare";
    };
    berth-herdr-app-status = herdrAppSuite "herdr-app-status";
    berth-herdr-app-window = herdrAppSuite "herdr-app-window";
    berth-herdr-layout = herdrSuite "herdr-layout";
    berth-herdr-lost-agent = herdrSuite "herdr-lost-agent";
    berth-herdr-session = herdrSuite "herdr-session";
    berth-herdr-caller = herdrSuite "herdr-caller";
    berth-herdr-shell-start = herdrSuite "herdr-shell-start";
    berth-herdr-binary = herdrSuite "herdr-binary";
    berth-herdr-restore = herdrSuite "herdr-restore";
    berth-herdr-resume = herdrSuite "herdr-resume";
    berth-herdr-roster = herdrSuite "herdr-roster";
    berth-herdr-status = herdrSuite "herdr-status";

    berth-herdr-state = pkgs.runCommand "berth-herdr-state"
      { nativeBuildInputs = [ berth pkgs.bash pkgs.jq ]; } ''
      bash ${../../tests/herdr-state}
      touch $out
    '';

    berth-arrangement = pkgs.runCommand "berth-arrangement"
      { nativeBuildInputs = [ berth pkgs.bash pkgs.jq ]; } ''
      bash ${../../tests/berth-arrangement}
      touch $out
    '';

    berth-tender = pkgs.runCommand "berth-tender"
      { nativeBuildInputs = [ berth pkgs.bash pkgs.coreutils ]; } ''
      bash ${../../tests/berth-tender}
      touch $out
    '';

    berth-usage = pkgs.runCommand "berth-usage"
      { nativeBuildInputs = [ pkgs.bash pkgs.coreutils pkgs.unixtools.ps ]; } ''
      bash ${../../tests/berth-usage} ${../../bin/berth}
      touch $out
    '';

    berth-shellcheck = pkgs.runCommand "berth-shellcheck"
      { nativeBuildInputs = [ pkgs.shellcheck ]; } ''
      shellcheck ${../../bin/berth} ${../../bin/berth-herdr} ${../../bin/berth-herdr-state} \
        ${../../bin/berth-arrangement} ${../../bin/berth-tender} ${../../tests/berth-tender} ${../../tests/berth-arrangement} \
        ${../../tests/herdr-person} ${../../tests/herdr-app-person} \
        ${../../tests/with-herdr-yard} ${../../tests/berth-contract} \
        ${../../tests/berth-layout-contract} ${../../tests/herdr-layout} \
        ${../../tests/herdr-state} ${../../tests/herdr-lost-agent} ${../../tests/herdr-caller} \
        ${../../tests/herdr-shell-start} ${../../tests/herdr-binary} ${../../tests/herdr-session} ${../../tests/herdr-restore} \
        ${../../tests/herdr-roster} ${../../tests/herdr-resume} ${../../tests/herdr-status} ${../../tests/herdr-app-status} \
        ${../../tests/berth-usage} ${../../tests/herdr-open-by-hand} \
        ${../../bin/berth-herdr-app} ${../../tests/with-herdr-app-yard} ${../../tests/herdr-app-open-by-hand} \
        ${../../tests/herdr-app-caller} ${../../tests/herdr-app-layout} ${../../tests/herdr-app-restore} \
        ${../../tests/herdr-app-window} ${../../tests/herdr-app-long-list}
      touch $out
    '';
  };
}
