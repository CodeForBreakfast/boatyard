# The host's site-specific parts are arguments, so that a host supplies its
# own agent commands and Claude Code gate. callPackage fills an argument from nixpkgs
# wherever nixpkgs has an attribute of that name, so none of these may share
# one.
#
# berth is not a dependency: sign-on uses whichever the host puts on the path.
{ lib, stdenvNoCC, makeWrapper, bash, coreutils, flock, git, jq, util-linux
, claudeCommand ? "claude"
, codexCommand ? "codex"
, startupGate ? null
, mcpStartupTimeout ? null
, startupTimeout ? 180
, minAvailableMemory ? 8
}:

stdenvNoCC.mkDerivation {
  name = "sign-on";

  src = lib.fileset.toSource {
    root = ../../bin;
    fileset = lib.fileset.unions [ ../../bin/sign-on ../../bin/mac-has-room ];
  };

  nativeBuildInputs = [ makeWrapper ];
  buildInputs = [ bash ];

  # logger comes after the caller's path, so a host's own system logger wins.
  # macOS has one in /usr/bin.
  installPhase = ''
    install -Dm755 -t $out/bin sign-on
    install -Dm755 -t $out/libexec mac-has-room
    wrapProgram $out/bin/sign-on --prefix PATH : $out/libexec:${lib.makeBinPath [ coreutils flock git jq ]} \
      ${lib.optionalString stdenvNoCC.hostPlatform.isLinux "--suffix PATH : ${lib.makeBinPath [ util-linux ]}"} \
      --set-default SIGN_ON_CLAUDE ${lib.escapeShellArg claudeCommand} \
      --set-default SIGN_ON_CODEX ${lib.escapeShellArg codexCommand} \
      --set-default SIGN_ON_START_TIMEOUT ${toString startupTimeout} \
      --set-default SIGN_ON_MIN_MEMORY ${toString minAvailableMemory} \
      ${lib.optionalString (startupGate != null) "--set-default SIGN_ON_GATE ${lib.escapeShellArg startupGate}"} \
      ${lib.optionalString (mcpStartupTimeout != null) "--set-default SIGN_ON_MCP_TIMEOUT ${toString mcpStartupTimeout}"}
  '';

  meta.mainProgram = "sign-on";
}
