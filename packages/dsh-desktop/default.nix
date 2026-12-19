{
  lib,
  stdenv,
  dpkg,
  xz,
  autoPatchelfHook,
  autoAddDriverRunpath,
  makeWrapper,
  python3,
  alsa-lib,
  at-spi2-core,
  cairo,
  cups,
  dbus,
  expat,
  gdk-pixbuf,
  glib,
  gsettings-desktop-schemas,
  gtk3,
  libdrm,
  libgbm,
  libglvnd,
  libnotify,
  libsecret,
  libx11,
  libxcb,
  libxcomposite,
  libxcrypt-legacy,
  libxdamage,
  libxext,
  libxfixes,
  libxkbcommon,
  libxrandr,
  libxscrnsaver,
  libxtst,
  nspr,
  nss,
  pango,
  systemd,
  zlib,
  sources,
}:

let
  source =
    if stdenv.hostPlatform.isAarch64 then sources.dsh-desktop-arm64 else sources.dsh-desktop-amd64;
in
stdenv.mkDerivation {
  pname = "dsh-desktop";
  inherit (source) version src;

  nativeBuildInputs = [
    autoPatchelfHook
    autoAddDriverRunpath
    dpkg
    makeWrapper
    python3
    xz
  ];

  buildInputs = [
    alsa-lib
    at-spi2-core
    cairo
    cups
    dbus
    expat
    gdk-pixbuf
    glib
    gsettings-desktop-schemas
    gtk3
    libdrm
    libgbm
    libglvnd
    libnotify
    libsecret
    libx11
    libxcb
    libxcomposite
    libxcrypt-legacy
    libxdamage
    libxext
    libxfixes
    libxkbcommon
    libxrandr
    libxscrnsaver
    libxtst
    nspr
    nss
    pango
    systemd
    zlib
  ];

  # The bundle carries its own Node and Python runtime plus native modules for
  # every supported OS and libc; rewriting their shebangs or stripping them is
  # pointless churn on a 1.3 GiB tree.
  dontPatchShebangs = true;
  dontStrip = true;

  # Only the data archive is of interest: the maintainer scripts and the
  # AppArmor profile target Ubuntu.
  unpackPhase = ''
    runHook preUnpack
    dpkg-deb --fsys-tarfile "$src" | tar --extract --no-same-owner
    runHook postUnpack
  '';

  # Native modules built against musl are never loaded on NixOS.
  autoPatchelfIgnoreMissingDeps = [
    "libc.musl-aarch64.so.1"
    "libc.musl-x86_64.so.1"
  ];

  # Chromium dlopen()s libEGL/libGL from the GPU process, which autoPatchelf
  # cannot see as a NEEDED entry. The driver runpath added by
  # autoAddDriverRunpath is what lets libglvnd find the host's Mesa stack.
  runtimeDependencies = [ libglvnd ];

  installPhase = ''
    runHook preInstall
    mkdir -p $out/{bin,libexec,share}
    cp -R "opt/DSH NEXT" $out/libexec/dsh-desktop
    chmod -R u+w $out/libexec/dsh-desktop

    cp -R usr/share/icons $out/share/icons
    install -Dm644 usr/share/applications/dsh-desktop-next.desktop \
      $out/share/applications/dsh-desktop-next.desktop
    substituteInPlace $out/share/applications/dsh-desktop-next.desktop \
      --replace-fail '"/opt/DSH NEXT/dsh-desktop-next"' "$out/bin/dsh-desktop"

    # Chromium derives its "ui scale" from GTK/Xft DPI when GTK settings cannot
    # be loaded, and then multiplies it by the Wayland output scale. On a
    # fractional-scaled KDE output (e.g. 1.75) that yields 1.75^2 and the whole
    # window -- text included -- opens 1.75x too large. GTK only loads its
    # settings when the GSettings schemas are on XDG_DATA_DIRS; sessions that
    # launch the app directly (KRunner, dock) do not provide that entry, while
    # terminals started from a wrapped GTK app usually do. Appending the
    # schemas here keeps Electron's ui scale at 1 on every launch path.
    makeWrapper "$out/libexec/dsh-desktop/dsh-desktop-next" $out/bin/dsh-desktop \
      --suffix XDG_DATA_DIRS : \
      "${gsettings-desktop-schemas}/share/gsettings-schemas/${gsettings-desktop-schemas.name}"

    # Electron draws a native menu bar on the main window; hide it the way other
    # Electron apps do (menu installed, bar auto-hidden, Alt reveals it).
    python3 ${./patch-menu.py} "$out/libexec/dsh-desktop/resources/app.asar"

    runHook postInstall
  '';

  meta = {
    description = "Desktop client for DeepSeek Harness (DSH NEXT channel)";
    homepage = "https://github.com/anywhere-labs/dsh-desktop";
    license = lib.licenses.mit;
    sourceProvenance = with lib.sourceTypes; [ binaryNativeCode ];
    platforms = [
      "aarch64-linux"
      "x86_64-linux"
    ];
    mainProgram = "dsh-desktop";
  };
}
