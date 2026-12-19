{
  lib,
  stdenvNoCC,
  _7zz,
  autoPatchelfHook,
  dpkg,
  libgcc,
  libglvnd,
  libxcb,
  libxkbcommon,
  vulkan-loader,
  wayland,
  sources,
}:

let
  inherit (stdenvNoCC.hostPlatform) isDarwin system;
  platformSources = {
    aarch64-darwin = sources.openlogi-macos-arm64;
    aarch64-linux = sources.openlogi-linux-arm64;
    x86_64-linux = sources.openlogi-linux-amd64;
  };
  source = platformSources.${system};
in
stdenvNoCC.mkDerivation {
  pname = "openlogi";
  inherit (source) version src;

  nativeBuildInputs =
    if isDarwin then
      [ _7zz ]
    else
      [
        autoPatchelfHook
        dpkg
      ];

  buildInputs = lib.optionals (!isDarwin) [
    libgcc
    libxcb
    libxkbcommon
  ];

  # GPUI loads its graphics backends with dlopen.
  runtimeDependencies = lib.optionals (!isDarwin) [
    libglvnd
    vulkan-loader
    wayland
  ];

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

  # Preserve the signed macOS bundle, including its embedded login items.
  dontFixup = isDarwin;
  dontStrip = true;

  installPhase = ''
    runHook preInstall
  ''
  + (
    if isDarwin then
      ''
        mkdir -p "$out/Applications" "$out/bin"
        cp -a OpenLogi/OpenLogi.app "$out/Applications/"
        bundle="$out/Applications/OpenLogi.app/Contents"
        ln -s "$bundle/MacOS/openlogi" "$out/bin/openlogi"
        ln -s "$bundle/Library/LoginItems/OpenLogi Agent.app/Contents/MacOS/openlogi-agent" "$out/bin/openlogi-agent"
        ln -s "$bundle/Library/LoginItems/OpenLogi Overlay.app/Contents/MacOS/openlogi-overlay" "$out/bin/openlogi-overlay"
      ''
    else
      ''
        mkdir -p "$out"
        cp -r usr/bin usr/share "$out/"
        install -Dm644 etc/udev/rules.d/70-openlogi.rules "$out/lib/udev/rules.d/70-openlogi.rules"
        install -Dm644 usr/lib/systemd/user/openlogi-agent.service "$out/share/systemd/user/openlogi-agent.service"

        substituteInPlace "$out/share/applications/openlogi.desktop" \
          --replace-fail "Exec=openlogi-desktop" "Exec=$out/bin/openlogi-desktop"
        substituteInPlace "$out/share/systemd/user/openlogi-agent.service" \
          --replace-fail "ExecStart=/usr/bin/openlogi-agent" "ExecStart=$out/bin/openlogi-agent"
      ''
  )
  + ''
    runHook postInstall
  '';

  meta = {
    description = "Local-first companion for Logitech HID++ peripherals";
    homepage = "https://github.com/AprilNEA/OpenLogi";
    license = with lib.licenses; [
      mit
      asl20
    ];
    sourceProvenance = with lib.sourceTypes; [ binaryNativeCode ];
    platforms = builtins.attrNames platformSources;
    mainProgram = "openlogi";
  };
}
