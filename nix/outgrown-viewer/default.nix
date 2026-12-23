{ pkgs }:

{
  checks = {
    outgrown-viewer = pkgs.runCommand "outgrown-viewer-test"
      { nativeBuildInputs = [ pkgs.bash pkgs.coreutils pkgs.gnugrep pkgs.jq ]; } ''
      bash ${../../tests/outgrown-viewer} ${../../hooks/outgrown-viewer}
      touch $out
    '';

    outgrown-viewer-shellcheck = pkgs.runCommand "outgrown-viewer-shellcheck"
      { nativeBuildInputs = [ pkgs.shellcheck ]; } ''
      shellcheck ${../../hooks/outgrown-viewer} ${../../tests/outgrown-viewer}
      touch $out
    '';
  };
}
