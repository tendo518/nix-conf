{
  stdenvNoCC,
  lib,
  _7zz,
  sources,
}:

let
  isDarwin = stdenvNoCC.hostPlatform.isDarwin;
  isAarch64 = stdenvNoCC.hostPlatform.isAarch64;

  # macOS ships one artifact: magpie.app, whose own binary *is* the `magpie`
  # command (upstream's installer symlinks Contents/MacOS/magpie into
  # ~/.local/bin), so the terminal build is not needed there.
  appSource = sources.magpie-arm64;

  # Linux only runs the terminal build here (the `magpie serve` user service);
  # the GUI build is a different artifact and is not packaged.
  cliSource = if isAarch64 then sources.magpie-cli-linux-arm64 else sources.magpie-cli-linux-amd64;

  commonMeta = {
    homepage = "https://usemagpie.ai";
    license = lib.licenses.mit;
    sourceProvenance = with lib.sourceTypes; [ binaryNativeCode ];
  };

  app = stdenvNoCC.mkDerivation {
    pname = "magpie";
    inherit (appSource) version src;

    # Magpie's DMG uses APFS; undmg only supports HFS.
    nativeBuildInputs = [ _7zz ];

    unpackCmd = ''
      7zz x -snld "$curSrc"
    '';

    sourceRoot = ".";

    # Leave the extracted bundle's files alone before ad-hoc signing.
    dontFixup = true;

    installPhase = ''
      runHook preInstall
      mkdir -p $out/Applications
      cp -R magpie.app $out/Applications

      app=$out/Applications/magpie.app

      # The upstream Developer ID signature fails verification. Replace it with
      # an ad-hoc signature and validate the installed bundle in the build.
      rm -f "$app/Contents/CodeResources"
      chmod -R u+w "$app"
      /usr/bin/codesign --force --deep --sign - "$app"
      /usr/bin/codesign --verify --deep --strict "$app"

      # The app binary is also the CLI; link it the way the upstream installer
      # does so `magpie serve`, `magpie update` work from a shell.
      mkdir -p $out/bin
      ln -s ../Applications/magpie.app/Contents/MacOS/magpie $out/bin/magpie

      runHook postInstall
    '';

    meta = commonMeta // {
      description = "One place to pick every AI agent's model (app and CLI)";
      mainProgram = "magpie";
      platforms = [ "aarch64-darwin" ];
    };
  };

  cli = stdenvNoCC.mkDerivation {
    pname = "magpie-cli";
    inherit (cliSource) version src;

    dontUnpack = true;

    # Keep the signed release binary byte-identical.
    dontFixup = true;

    installPhase = ''
      runHook preInstall
      mkdir -p $out/bin
      install -m755 "$src" $out/bin/magpie
      runHook postInstall
    '';

    meta = commonMeta // {
      description = "Terminal build of Magpie for configuring AI agents";
      mainProgram = "magpie";
      platforms = [
        "aarch64-linux"
        "x86_64-linux"
      ];
    };
  };
in
{
  magpie = app;

  # On macOS the app bundle already provides the CLI, so both names resolve to
  # the same derivation there.
  magpie-cli = if isDarwin then app else cli;
}
