{
  flake.modules.homeNixOS."apps/nex" =
    { lib, pkgs, ... }:
    {
      # Upstream ships a Linux x86_64 build only; aarch64 hosts get no package
      # instead of failing evaluation.
      home.packages = lib.optionals pkgs.stdenv.hostPlatform.isx86_64 [ pkgs.nex ];
    };
}
