{
  flake.modules.nixos."apps/gaming" =
    { pkgs, ... }:
    {
      programs.steam = {
        enable = true;
        gamescopeSession.enable = true;
        protontricks.enable = true;
        extest.enable = true;
      };

      environment.systemPackages = with pkgs; [
        mangohud
        protonup-rs
        (bottles.override { removeWarningPopup = true; })
      ];

      programs.gamescope = {
        enable = true;
        capSysNice = false;
      };
    };
}
