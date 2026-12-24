# herdr and herdr-core are arguments so that a host can supply its own builds
# of them. A host can instead name a herdr binary at run time with
# BERTH_HERDR.
{ lib, stdenvNoCC, makeWrapper, bash, coreutils, flock, getent, gnugrep, jq, lsof, unixtools, herdr, herdr-core }:

stdenvNoCC.mkDerivation {
  name = "berth";

  src = lib.fileset.toSource {
    root = ../../bin;
    fileset = lib.fileset.unions [
      ../../bin/berth
      ../../bin/berth-arrangement
      ../../bin/berth-herdr
      ../../bin/berth-herdr-state
      ../../bin/berth-herdr-app
      ../../bin/berth-tender
    ];
  };

  nativeBuildInputs = [ makeWrapper ];
  buildInputs = [ bash ];

  installPhase = ''
    install -Dm755 -t $out/bin berth berth-arrangement berth-herdr berth-herdr-state berth-herdr-app berth-tender
    wrapProgram $out/bin/berth --prefix PATH : ${lib.makeBinPath [ coreutils unixtools.ps ]}
    wrapProgram $out/bin/berth-herdr --prefix PATH : ${lib.makeBinPath [ coreutils jq lsof unixtools.ps ]} \
      --set-default BERTH_HERDR ${herdr}/bin/herdr
    wrapProgram $out/bin/berth-arrangement --prefix PATH : ${lib.makeBinPath [ coreutils jq ]}
    wrapProgram $out/bin/berth-herdr-state --prefix PATH : ${lib.makeBinPath [ jq ]}
    wrapProgram $out/bin/berth-herdr-app --prefix PATH : ${lib.makeBinPath ([ coreutils flock gnugrep jq herdr-core ]
      ++ lib.optional stdenvNoCC.hostPlatform.isLinux getent)}
  '';

  meta.mainProgram = "berth";
}
