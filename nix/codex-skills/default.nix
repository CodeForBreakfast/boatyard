{ pkgs }:

let
  skills = pkgs.runCommand "boatyard-codex-skills" { } ''
    root=$out/share/boatyard
    mkdir -p "$root/skills"
    cp -r ${../../skills/worker} "$root/skills/worker"
    cp -r ${../../skills/file-beads} "$root/skills/file-beads"
    cp -r ${../../skills/steward} "$root/skills/steward"
    cp -r ${../../references} "$root/references"
    cp -r ${../../codex} "$root/codex"
    chmod -R u+w "$root/codex"
    substituteInPlace "$root"/codex/{worker-instructions.md,*/SKILL.md} --replace-fail '@root@' "$root"
  '';
in
{
  packages.codex-skills = skills;
  checks.codex-skills = pkgs.runCommand "codex-skills-test"
    { nativeBuildInputs = [ pkgs.codex pkgs.python3 pkgs.coreutils pkgs.gnused pkgs.bash ] ++ pkgs.lib.optionals pkgs.stdenv.hostPlatform.isLinux [ pkgs.bubblewrap ]; } ''
    timeout 90 python3 -u ${../../tests/codex-skills.py} ${skills}
    touch $out
  '';
}
