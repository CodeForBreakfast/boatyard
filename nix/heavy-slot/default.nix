{ pkgs }:

let
  heavySlot = pkgs.runCommand "heavy-slot" { nativeBuildInputs = [ pkgs.bash pkgs.perl ]; } ''
    install -D ${../../bin/heavy-slot} "$out/bin/heavy-slot"
    install -D ${../../bin/mac-has-room} "$out/bin/mac-has-room"
    patchShebangs "$out/bin"
  '';
in
{
  checks = {
    heavy-slot = pkgs.runCommand "heavy-slot-test"
      { nativeBuildInputs = [ heavySlot pkgs.bash pkgs.coreutils pkgs.gnugrep pkgs.jq pkgs.perl pkgs.python3 ]; } ''
      bash ${../../tests/heavy-slot}
      python3 ${../../tests/heavy-slot-terminal}
      HELD_BY=watch bash ${../../tests/heavy-slot-limit}
      touch $out
    '';

    heavy-slot-shellcheck = pkgs.runCommand "heavy-slot-shellcheck"
      { nativeBuildInputs = [ pkgs.shellcheck ]; } ''
      shellcheck ${../../tests/heavy-slot} ${../../tests/heavy-slot-memory} ${../../tests/heavy-slot-limit}
      touch $out
    '';
  } // pkgs.lib.optionalAttrs pkgs.stdenv.hostPlatform.isLinux {
    heavy-slot-accounts = import ./accounts-test.nix { inherit pkgs heavySlot; };
    heavy-slot-limit = import ./limit-test.nix { inherit pkgs heavySlot; };
    heavy-slot-measure = import ./measure.nix { inherit pkgs heavySlot; };
    heavy-slot-two-machines = import ./two-machines.nix { inherit pkgs heavySlot; };
  };
}
