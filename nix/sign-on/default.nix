{ pkgs }:

let
  sign-on = pkgs.callPackage ./package.nix { };
  berth = pkgs.callPackage ../berth/package.nix { };
  inherit ((import ../codex-skills { inherit pkgs; }).packages) codex-skills;

  signOnSuite = name: yard: backend: pkgs.runCommand name
    {
      nativeBuildInputs = [ sign-on berth pkgs.bash pkgs.coreutils pkgs.git pkgs.jq ] ++ backend;
    } ''
    bash ${yard} bash ${../../tests/sign-on}
    touch $out
  '';
in
{
  packages.sign-on = sign-on;

  checks = {
    sign-on-herdr = signOnSuite "sign-on-herdr" ../../tests/with-herdr-yard [ pkgs.herdr ];
    sign-on-herdr-app = signOnSuite "sign-on-herdr-app" ../../tests/with-herdr-app-yard
      [ pkgs.flock pkgs.herdr-core ];

    sign-on-codex = pkgs.runCommand "sign-on-codex"
      {
        nativeBuildInputs = [
          sign-on berth pkgs.bash pkgs.coreutils pkgs.git pkgs.jq pkgs.herdr pkgs.codex pkgs.python3
        ];
      } ''
      export SIGN_ON_MIN_MEMORY=0 SIGN_ON_START_TIMEOUT=6
      bash ${../../tests/with-herdr-yard} timeout 120 python3 -u ${../../tests/sign-on-codex.py}
      touch $out
    '';

    sign-on-codex-restore = pkgs.runCommand "sign-on-codex-restore"
      {
        nativeBuildInputs = [
          sign-on berth pkgs.bash pkgs.coreutils pkgs.git pkgs.jq pkgs.herdr pkgs.codex pkgs.python3
        ];
      } ''
      export SIGN_ON_MIN_MEMORY=0 SIGN_ON_START_TIMEOUT=20
      bash ${../../tests/with-herdr-yard} timeout 180 python3 -u ${../../tests/sign-on-codex-restore.py} ${codex-skills}
      touch $out
    '';

    sign-on-codex-app = pkgs.runCommand "sign-on-codex-app"
      {
        nativeBuildInputs = [
          sign-on berth pkgs.bash pkgs.coreutils pkgs.git pkgs.jq pkgs.flock
          pkgs.herdr-core pkgs.codex pkgs.python3
        ];
      } ''
      export BERTH_APP_ADAPTER=${../../bin/berth-herdr-app}
      export SIGN_ON_MIN_MEMORY=0 SIGN_ON_START_TIMEOUT=10 BERTH_TEST_YARD=harbour
      bash ${../../tests/with-herdr-app-yard} timeout 120 python3 -u ${../../tests/sign-on-codex-app.py}
      touch $out
    '';

    sign-on-caller = pkgs.runCommand "sign-on-caller"
      { nativeBuildInputs = [ sign-on berth pkgs.bash pkgs.coreutils pkgs.git ]; } ''
      bash ${../../tests/sign-on-caller}
      touch $out
    '';

    sign-on-shellcheck = pkgs.runCommand "sign-on-shellcheck"
      { nativeBuildInputs = [ pkgs.shellcheck ]; } ''
      shellcheck ${../../bin/sign-on} ${../../tests/sign-on} ${../../tests/sign-on-caller}
      touch $out
    '';
  };
}
