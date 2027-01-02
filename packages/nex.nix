{
  lib,
  stdenvNoCC,
  autoPatchelfHook,
  wrapGAppsHook4,
  cairo,
  fontconfig,
  gdk-pixbuf,
  glib,
  graphene,
  gsettings-desktop-schemas,
  gtk4,
  harfbuzz,
  libgcc,
  pango,
  sources,
}:

let
  source = sources.nex-linux-x86_64;
in
stdenvNoCC.mkDerivation {
  pname = "nex";
  inherit (source) version src;

  nativeBuildInputs = [
    autoPatchelfHook
    wrapGAppsHook4
  ];

  buildInputs = [
    cairo
    fontconfig
    gdk-pixbuf
    glib
    graphene
    gsettings-desktop-schemas
    gtk4
    harfbuzz
    libgcc
    pango
  ];

  # Leave the upstream binary unstripped, like the other prebuilt packages.
  dontStrip = true;

  sourceRoot = "Nex";

  # Upstream ships one directory holding the app, the session server (`nexd`)
  # and the NSH bundle. Nex resolves `nsh` relative to the executable, so keep
  # the directory intact and only link the two commands into `bin`.
  installPhase = ''
    runHook preInstall

    mkdir -p $out/libexec $out/bin
    cp -R . $out/libexec/nex
    chmod -R u+w $out/libexec/nex

    ln -s ../libexec/nex/Nex $out/bin/nex
    ln -s ../libexec/nex/nexd $out/bin/nexd

    install -Dm644 $out/libexec/nex/com.huacnlee.nex.desktop \
      $out/share/applications/com.huacnlee.nex.desktop
    install -Dm644 $out/libexec/nex/com.huacnlee.nex.metainfo.xml \
      $out/share/metainfo/com.huacnlee.nex.metainfo.xml
    install -Dm644 $out/libexec/nex/com.huacnlee.nex.png \
      $out/share/icons/hicolor/256x256/apps/com.huacnlee.nex.png

    # The desktop entry names the bare `Nex`; point it at the wrapped launcher.
    substituteInPlace $out/share/applications/com.huacnlee.nex.desktop \
      --replace-fail 'Exec=Nex' "Exec=$out/bin/nex"

    runHook postInstall
  '';

  meta = {
    description = "Cross-platform terminal with sessions, tabs and splits";
    homepage = "https://github.com/huacnlee/nex";
    license = lib.licenses.mit;
    sourceProvenance = with lib.sourceTypes; [ binaryNativeCode ];
    platforms = [ "x86_64-linux" ];
    mainProgram = "nex";
  };
}
