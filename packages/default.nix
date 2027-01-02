# Each entry is a named overlay. Flake packages use the same definitions
# with an unmodified package set instead of the overlay fixed point.
let
  call =
    pkgs: path: pkgs.callPackage path { sources = pkgs.callPackage ./_sources/generated.nix { }; };
  darwinPackages = {
    coteditor = ./coteditor.nix;
    flclash = ./flclash.nix;
    keepingyouawake = ./keepingyouawake.nix;
    tailscale-standalone = ./tailscale-standalone.nix;
    tencent-meeting = ./tencent-meeting.nix;
    ticktick = ./ticktick.nix;
    zotero = ./zotero.nix;
  };
in
builtins.mapAttrs (
  name: path: final: prev:
  prev.lib.optionalAttrs prev.stdenv.hostPlatform.isDarwin {
    ${name} = call final path;
  }
) darwinPackages
// {
  gwfox = final: _prev: { inherit (call final ./gwfox.nix) gwfox; };
  gwfox-t = final: _prev: { inherit (call final ./gwfox.nix) gwfox-t; };

  fcitx5-macos =
    final: prev:
    prev.lib.optionalAttrs (prev.stdenv.hostPlatform.isDarwin && prev.stdenv.hostPlatform.isAarch64) {
      fcitx5-macos = call final ./fcitx5-macos.nix;
    };

  deepseek-harness =
    final: prev:
    prev.lib.optionalAttrs
      (builtins.elem prev.stdenv.hostPlatform.system [
        "aarch64-darwin"
        "x86_64-linux"
      ])
      {
        deepseek-harness = call final ./deepseek-harness.nix;
      };

  dsh-desktop =
    final: prev:
    prev.lib.optionalAttrs prev.stdenv.hostPlatform.isLinux {
      dsh-desktop = call final ./dsh-desktop;
    };

  magpie =
    final: prev:
    let
      inherit (prev.stdenv.hostPlatform) isDarwin isLinux;
      packages = call final ./magpie.nix;
    in
    prev.lib.optionalAttrs (isDarwin || isLinux) { inherit (packages) magpie-cli; }
    // prev.lib.optionalAttrs isDarwin { inherit (packages) magpie; };

  nex =
    final: prev:
    prev.lib.optionalAttrs (builtins.elem prev.stdenv.hostPlatform.system [ "x86_64-linux" ]) {
      nex = call final ./nex.nix;
    };

  openlogi =
    final: prev:
    prev.lib.optionalAttrs
      (builtins.elem prev.stdenv.hostPlatform.system [
        "aarch64-darwin"
        "aarch64-linux"
        "x86_64-linux"
      ])
      {
        openlogi = call final ./openlogi.nix;
      };

  winc =
    final: prev:
    prev.lib.optionalAttrs
      (builtins.elem prev.stdenv.hostPlatform.system [
        "aarch64-darwin"
        "aarch64-linux"
        "x86_64-linux"
      ])
      {
        winc = call final ./winc.nix;
      };
}
