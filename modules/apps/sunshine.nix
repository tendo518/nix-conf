{
  # Nix owns the Web-UI credentials through NixOS agenix. Pointing
  # credentials_file at the secret leaves the default file_state
  # (~/.config/sunshine/sunshine_state.json) writable for Moonlight pairings.
  flake.modules.nixos."apps/sunshine" =
    {
      config,
      hostContext,
      lib,
      pkgs,
      ...
    }:
    {
      age.secrets.sunshine-state = {
        file = ../../secrets/sunshine-state.age;
        owner = hostContext.user.name;
        mode = "0400";
      };

      services.sunshine = {
        enable = true;
        openFirewall = true;
        capSysAdmin = true;
        package = lib.mkIf (builtins.elem "nvidia" config.services.xserver.videoDrivers) (
          pkgs.sunshine.override { cudaSupport = true; }
        );
        settings.credentials_file = config.age.secrets.sunshine-state.path;
      };

      users.users.${hostContext.user.name}.extraGroups = [ "uinput" ];
    };
}
