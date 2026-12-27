# heavy-job with the heavy-slot it asks, and what the two of them run. An
# account that takes jobs from another machine needs only this.
{ lib, stdenvNoCC, makeWrapper, bubblewrap, coreutils, gawk, git, openssh, perl, procps }:

stdenvNoCC.mkDerivation {
  name = "heavy-job";

  src = lib.fileset.toSource {
    root = ../../bin;
    fileset = lib.fileset.unions [ ../../bin/heavy-job ../../bin/heavy-slot ../../bin/mac-has-room ];
  };

  nativeBuildInputs = [ makeWrapper ];
  buildInputs = [ perl ];

  # These come after the caller's path, so a host's own ssh and git win. macOS
  # has its own ssh and tests the host with mac-has-room.
  installPhase = ''
    install -Dm755 -t $out/libexec heavy-job heavy-slot mac-has-room
    for command in heavy-job heavy-slot; do
      makeWrapper $out/libexec/$command $out/bin/$command --suffix PATH : ${lib.makeBinPath
        ([ git ] ++ lib.optionals stdenvNoCC.hostPlatform.isLinux [ bubblewrap coreutils gawk openssh procps ])}
    done
  '';

  meta.mainProgram = "heavy-job";
}
