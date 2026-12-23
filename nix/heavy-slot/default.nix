{ pkgs }:

{
  checks = {
    heavy-slot = pkgs.runCommand "heavy-slot-test"
      { nativeBuildInputs = [ pkgs.bash pkgs.coreutils pkgs.gnugrep pkgs.jq pkgs.perl ]; } ''
      install -D ${../../bin/heavy-slot} "$TMPDIR/bin/heavy-slot"
      patchShebangs "$TMPDIR/bin"
      PATH="$TMPDIR/bin:$PATH" bash ${../../tests/heavy-slot}
      touch $out
    '';

    heavy-slot-shellcheck = pkgs.runCommand "heavy-slot-shellcheck"
      { nativeBuildInputs = [ pkgs.shellcheck ]; } ''
      shellcheck ${../../tests/heavy-slot}
      touch $out
    '';
  };
}
