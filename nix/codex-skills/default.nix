{ pkgs }:

let
  skills = pkgs.runCommand "boatyard-codex-skills" { } ''
    root=$out/share/boatyard
    mkdir -p "$root/skills"
    cp -r ${../../skills/worker} "$root/skills/worker"
    cp -r ${../../skills/file-beads} "$root/skills/file-beads"
    cp -r ${../../skills/steward} "$root/skills/steward"
    cp -r ${../../skills/muster} "$root/skills/muster"
    cp -r ${../../references} "$root/references"
    cp -r ${../../codex} "$root/codex"
    chmod -R u+w "$root/codex"
    substituteInPlace "$root"/codex/{worker-instructions.md,*/SKILL.md} --replace-fail '@root@' "$root"
  '';
  tools = [ pkgs.codex pkgs.python3 pkgs.coreutils pkgs.gnused pkgs.bash ];
  exercise = "timeout 120 python3 -u ${../../tests/codex-skills.py} ${skills}";
in
{
  packages.codex-skills = skills;

  # Codex runs file reads under bubblewrap. Some builders forbid creating
  # nested user namespaces, so give the test its own Linux kernel.
  checks.codex-skills =
    if pkgs.stdenv.hostPlatform.isLinux then pkgs.testers.runNixOSTest {
      name = "codex-skills";
      nodes.machine = {
        virtualisation.memorySize = 2048;
        users.users.reader.isNormalUser = true;
        environment.systemPackages = tools ++ [
          pkgs.bubblewrap
          (pkgs.writeShellScriptBin "exercise-skills" exercise)
        ];
      };
      testScript = ''
        machine.wait_for_unit("multi-user.target")
        machine.succeed("su - reader -c exercise-skills")
      '';
    } else pkgs.runCommand "codex-skills-test" { nativeBuildInputs = tools; } ''
      ${exercise}
      touch $out
    '';
}
