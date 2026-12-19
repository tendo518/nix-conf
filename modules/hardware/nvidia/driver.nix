{
  flake.modules.nixos."hardware/nvidia/driver" =
    { lib, ... }:
    {
      hardware.graphics.enable = true;
      services.xserver.videoDrivers = [ "nvidia" ];

      hardware.nvidia = {
        modesetting.enable = true;
        nvidiaPersistenced = true;
        powerManagement.enable = lib.mkDefault true;
        open = lib.mkDefault true;
        nvidiaSettings = false;
      };
    };
}
