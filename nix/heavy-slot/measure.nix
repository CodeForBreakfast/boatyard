{ pkgs, heavySlot }:

pkgs.testers.runNixOSTest {
  name = "heavy-slot-measure";
  nodes.machine = {
    virtualisation.memorySize = 8192;
    virtualisation.diskSize = 6144;
    boot.kernel.sysctl."vm.panic_on_oom" = 0;
    users.users.seats = { isNormalUser = true; linger = true; };
    environment.systemPackages = [ heavySlot ];
  };
  testScript = ''
    machine.wait_for_unit("multi-user.target")
    machine.wait_until_succeeds("systemctl is-active user@$(id -u seats)")
    for need in ["0.25", "0.5", "1", "2"]:
        for go in range(3):
            status, said = machine.execute(
                f"systemd-run --unit=writes-{need}-{go} --uid=seats --working-directory=/home/seats --wait "
                "--setenv=HOME=/home/seats --setenv=PATH=/run/current-system/sw/bin "
                "--property=StandardOutput=truncate:/home/seats/written "
                f"heavy-slot --memory {need} head -c 3500M /dev/zero 2>&1"
            )
            took = [line for line in said.splitlines() if "runtime" in line.lower()]
            print(f"MEASURED {need} GiB, go {go}: status {status} {took}")
            machine.succeed("rm /home/seats/written; sync")
  '';
}
