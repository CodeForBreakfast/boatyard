{ pkgs }:

{
  checks = {
    mac-has-room = pkgs.runCommand "mac-has-room-test"
      { nativeBuildInputs = [ pkgs.bash pkgs.coreutils ]; } ''
      install -D ${../../bin/mac-has-room} "$TMPDIR/bin/mac-has-room"
      patchShebangs "$TMPDIR/bin"
      PATH="$TMPDIR/bin:$PATH" bash ${../../tests/mac-has-room}
      touch $out
    '';

    mac-has-room-shellcheck = pkgs.runCommand "mac-has-room-shellcheck"
      { nativeBuildInputs = [ pkgs.shellcheck ]; } ''
      shellcheck ${../../bin/mac-has-room} ${../../tests/mac-has-room}
      touch $out
    '';
  };
}
