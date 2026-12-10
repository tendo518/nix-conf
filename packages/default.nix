# Aggregate all custom packages.
#
# This file exports all packages from the packages/ directory.
# Add new packages by creating a .nix file
# and adding it here. Platform-specific packages should return null
# on unsupported host platforms.
{ pkgs }:
let
  sources = import ./sources.nix { inherit pkgs; };
  gwfoxThemes = pkgs.callPackage ./gwfox.nix { inherit sources; };
  magpiePackages =
    if pkgs.stdenv.hostPlatform.isDarwin || pkgs.stdenv.hostPlatform.isLinux then
      pkgs.callPackage ./magpie.nix { inherit sources; }
    else
      {
        magpie = null;
        magpie-cli = null;
      };
in
{
  # gwfox Firefox theme (Linux)
  "gwfox" = gwfoxThemes.gwfox;

  # GWfox-T Firefox theme (macOS)
  "gwfox-t" = gwfoxThemes.gwfox-t;

  # fcitx5-macos: prebuilt Apple Silicon input method app bundle with Rime
  fcitx5-macos =
    if pkgs.stdenv.hostPlatform.isDarwin && pkgs.stdenv.hostPlatform.isAarch64 then
      pkgs.callPackage ./fcitx5-macos.nix { inherit sources; }
    else
      null;

  tailscale-standalone =
    if pkgs.stdenv.hostPlatform.isDarwin then
      pkgs.callPackage ./tailscale-standalone.nix { inherit sources; }
    else
      null;

  # ticktick only available on darwin
  ticktick =
    if pkgs.stdenv.hostPlatform.isDarwin then
      pkgs.callPackage ./ticktick.nix { inherit sources; }
    else
      null;

  # flclash only available on darwin
  flclash =
    if pkgs.stdenv.hostPlatform.isDarwin then
      pkgs.callPackage ./flclash.nix { inherit sources; }
    else
      null;

  # tencent-meeting only available on darwin
  tencent-meeting =
    if pkgs.stdenv.hostPlatform.isDarwin then
      pkgs.callPackage ./tencent-meeting.nix { inherit sources; }
    else
      null;

  # keepingyouawake only available on darwin
  keepingyouawake =
    if pkgs.stdenv.hostPlatform.isDarwin then
      pkgs.callPackage ./keepingyouawake.nix { inherit sources; }
    else
      null;

  # zotero: official universal DMG on darwin
  zotero =
    if pkgs.stdenv.hostPlatform.isDarwin then
      pkgs.callPackage ./zotero.nix { inherit sources; }
    else
      null;

  # Magpie desktop app on macOS and terminal build on macOS/Linux
  magpie = if pkgs.stdenv.hostPlatform.isDarwin then magpiePackages.magpie else null;
  "magpie-cli" = magpiePackages.magpie-cli;

  # deepseek-harness: DeepSeek desktop client, arm64-only zip on darwin
  deepseek-harness =
    if pkgs.stdenv.hostPlatform.isDarwin then
      pkgs.callPackage ./deepseek-harness.nix { inherit sources; }
    else
      null;

  # dsh-desktop: DeepSeek Harness desktop client, prebuilt deb on Linux
  dsh-desktop =
    if pkgs.stdenv.hostPlatform.isLinux then
      pkgs.callPackage ./dsh-desktop { inherit sources; }
    else
      null;

  openlogi =
    if
      builtins.elem pkgs.stdenv.hostPlatform.system [
        "aarch64-darwin"
        "aarch64-linux"
        "x86_64-linux"
      ]
    then
      pkgs.callPackage ./openlogi.nix { inherit sources; }
    else
      null;

  # coteditor: text editor DMG on darwin
  coteditor =
    if pkgs.stdenv.hostPlatform.isDarwin then
      pkgs.callPackage ./coteditor.nix { inherit sources; }
    else
      null;
}
