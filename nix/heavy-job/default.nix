{ pkgs }:

let
  heavyJob = pkgs.callPackage ./package.nix { };
in
{
  packages.heavy-job = heavyJob;

  checks = {
    heavy-job = pkgs.runCommand "heavy-job-test"
      { nativeBuildInputs = [ heavyJob pkgs.bash pkgs.coreutils pkgs.git pkgs.gnugrep pkgs.jq pkgs.perl ]; } ''
      bash ${../../tests/heavy-job}
      touch $out
    '';

    heavy-job-shellcheck = pkgs.runCommand "heavy-job-shellcheck"
      { nativeBuildInputs = [ pkgs.shellcheck ]; } ''
      shellcheck ${../../tests/heavy-job}
      touch $out
    '';
  } // pkgs.lib.optionalAttrs pkgs.stdenv.hostPlatform.isLinux {
    heavy-job-two-machines = import ./two-machines.nix { inherit pkgs heavyJob; };
  };
}
