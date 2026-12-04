{
  lib,
  runCommand,
  writeShellScript,
  sources,
}:
let
  source = sources.tailscale-standalone;
  cli = writeShellScript "tailscale" ''
    export TAILSCALE_BE_CLI=1
    exec /Applications/Tailscale.app/Contents/MacOS/Tailscale "$@"
  '';
in
runCommand "tailscale-standalone-${source.version}"
  {
    pname = "tailscale-standalone";
    inherit (source) version;
    meta = {
      description = "Official Tailscale macOS installer and command-line launcher";
      homepage = "https://tailscale.com/download/mac";
      license = lib.licenses.unfree;
      sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
      platforms = lib.platforms.darwin;
      mainProgram = "tailscale";
    };
  }
  ''
    mkdir -p "$out/bin" "$out/share/tailscale"
    ln -s ${cli} "$out/bin/tailscale"
    ln -s ${source.src} "$out/share/tailscale/Tailscale.pkg"
  ''
