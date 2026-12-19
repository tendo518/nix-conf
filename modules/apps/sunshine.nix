{
  flake.modules.nixos."apps/sunshine" =
    {
      config,
      hostContext,
      lib,
      pkgs,
      ...
    }:
    {
      services.sunshine = {
        enable = true;
        openFirewall = true;
        capSysAdmin = true;
        package = lib.mkIf (builtins.elem "nvidia" config.services.xserver.videoDrivers) (
          pkgs.sunshine.override { cudaSupport = true; }
        );
      };

      users.users.${hostContext.user.name}.extraGroups = [ "uinput" ];
    };
}
