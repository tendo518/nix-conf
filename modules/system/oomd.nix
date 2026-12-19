{
  flake.modules.nixos."system/oomd" =
    { lib, ... }:
    {
      systemd.oomd = {
        enableRootSlice = lib.mkDefault true;
        enableSystemSlice = lib.mkDefault true;
        enableUserSlices = lib.mkDefault true;
      };
    };
}
