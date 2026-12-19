{ inputs, ... }:
{
  flake.modules.nixos."hardware/firmware" = inputs.nixpkgs.nixosModules.notDetected;
}
