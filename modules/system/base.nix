{
  flake.modules.nixos."system/base" =
    { lib, ... }:
    {
      time.timeZone = lib.mkDefault "Asia/Shanghai";

      documentation = {
        enable = true;
        doc.enable = false;
        info.enable = false;

        # Enable man-db
        man.man-db.enable = true;
      };
      # Increase open files for all users
      systemd.user.settings.Manager = {
        DefaultLimitNOFILE = "524288:524288";
      };

      services.journald.settings.Journal = {
        SystemMaxUse = "100M";
        MaxFileSec = "3day";
        MaxRetentionSec = "14day";
      };
    };

  flake.modules.darwin."system/base" =
    { pkgs, hostContext, ... }:
    {
      system.primaryUser = hostContext.user.name;

      security.pam.services.sudo_local.touchIdAuth = true;

      programs.fish.enable = true;
      programs.zsh.enable = true;
      environment.shells = [
        pkgs.fish
        pkgs.zsh
      ];
    };
}
