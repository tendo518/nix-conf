{
  lib,
  stdenvNoCC,
  _7zz,
  autoPatchelfHook,
  dpkg,
  fontconfig,
  libgcc,
  libx11,
  libxcb,
  libxcursor,
  libxi,
  libxkbcommon,
  libxrandr,
  wayland,
  sources,
}:

let
  inherit (stdenvNoCC.hostPlatform) isDarwin system;
  platformSources = {
    aarch64-darwin = sources.winc-macos-arm64;
    aarch64-linux = sources.winc-linux-arm64;
    x86_64-linux = sources.winc-linux-x64;
  };
  source = platformSources.${system};

  # Winc dlopens its window-system and font libraries.
  linuxRuntimeLibs = [
    (lib.getLib fontconfig)
    libx11
    libxcb
    libxcursor
    libxi
    libxkbcommon
    libxrandr
    wayland
  ];
in
stdenvNoCC.mkDerivation {
  pname = "winc";
  inherit (source) version src;

  nativeBuildInputs =
    if isDarwin then
      [ _7zz ]
    else
      [
        autoPatchelfHook
        dpkg
      ];

  buildInputs = lib.optionals (!isDarwin) [ libgcc ];
  runtimeDependencies = lib.optionals (!isDarwin) linuxRuntimeLibs;

  sourceRoot = ".";

  unpackPhase = ''
    runHook preUnpack
  ''
  + (
    if isDarwin then
      ''
        7zz x -snld "$src"
      ''
    else
      ''
        dpkg-deb --fsys-tarfile "$src" | tar --extract --no-same-owner
      ''
  )
  + ''
    runHook postUnpack
  '';

  # Keep the signed macOS app bundle untouched.
  dontFixup = isDarwin;
  dontStrip = true;

  installPhase = ''
    runHook preInstall
  ''
  + (
    if isDarwin then
      ''
        mkdir -p "$out/Applications" "$out/bin"
        cp -a Winc/winc.app "$out/Applications/"
        ln -s "$out/Applications/winc.app/Contents/MacOS/winc" "$out/bin/winc"
      ''
    else
      ''
        mkdir -p "$out"
        cp -r usr/bin usr/share "$out/"

        for file in $out/share/applications/*.desktop \
          $out/share/kio/servicemenus/*.desktop \
          $out/share/nemo/actions/*.nemo_action; do
          substituteInPlace "$file" --replace-fail "Exec=winc" "Exec=$out/bin/winc"
        done
      ''
  )
  + ''
    runHook postInstall
  '';

  meta = {
    description = "Native desktop code editor with Git integration and terminal";
    homepage = "https://winc.si";
    license = lib.licenses.gpl3Plus;
    sourceProvenance = with lib.sourceTypes; [ binaryNativeCode ];
    platforms = builtins.attrNames platformSources;
    mainProgram = "winc";
  };
}
