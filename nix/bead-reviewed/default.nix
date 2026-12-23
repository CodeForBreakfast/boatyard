{ pkgs }:

{
  checks.bead-reviewed-shellcheck = pkgs.runCommand "bead-reviewed-shellcheck"
    { nativeBuildInputs = [ pkgs.shellcheck ]; } ''
    shellcheck ${../../bin/bead-reviewed} ${../../tests/bead-reviewed}
    touch $out
  '';
}
