{
  stdenv,
  stdenvNoCC,
  lib,
  unzip,
  appimageTools,
  sources,
}:

let
  macSource = sources."deepseek-harness";
  linuxSource = sources."deepseek-harness-linux-x64";
in
if stdenv.hostPlatform.isDarwin then
  stdenvNoCC.mkDerivation {
    pname = "deepseek-harness";
    inherit (macSource) version src;

    nativeBuildInputs = [ unzip ];

    sourceRoot = ".";

    # Keep the bundle byte-identical to upstream: nixpkgs' fixup rewrites
    # shebangs of the bundled runtime scripts (python/pnpm/dsh), which breaks the
    # Developer ID seal macOS validates at launch.
    dontFixup = true;

    installPhase = ''
      runHook preInstall
      mkdir -p $out/Applications
      cp -R "DeepSeek Harness.app" $out/Applications
      runHook postInstall
    '';

    meta = {
      description = "Plugin-based AI agent desktop application (DeepSeek Harness)";
      homepage = "https://www.deepseek.com/harness/";
      license = lib.licenses.unfree;
      sourceProvenance = with lib.sourceTypes; [ binaryNativeCode ];
      platforms = [ "aarch64-darwin" ];
      mainProgram = "DeepSeek Harness.app";
    };
  }
else
  appimageTools.wrapType2 (finalAttrs: {
    pname = "deepseek-harness";
    inherit (linuxSource) version src;

    extraInstallCommands = ''
      install -Dm644 ${finalAttrs.contents}/deepseek-harness.desktop \
        $out/share/applications/deepseek-harness.desktop
      substituteInPlace $out/share/applications/deepseek-harness.desktop \
        --replace-fail 'Exec=AppRun' "Exec=$out/bin/${finalAttrs.pname}"

      install -Dm644 \
        ${finalAttrs.contents}/usr/share/icons/hicolor/1024x1024/apps/deepseek-harness.png \
        $out/share/icons/hicolor/1024x1024/apps/deepseek-harness.png
    '';

    meta = {
      description = "Plugin-based AI agent desktop application (DeepSeek Harness)";
      homepage = "https://www.deepseek.com/harness/";
      license = lib.licenses.unfree;
      sourceProvenance = with lib.sourceTypes; [ binaryNativeCode ];
      platforms = [ "x86_64-linux" ];
      mainProgram = "deepseek-harness";
    };
  })
