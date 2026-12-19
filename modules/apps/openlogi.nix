{
  flake.modules.nixos."apps/openlogi" =
    { lib, pkgs, ... }:
    {
      # OpenLogi's Linux bundle ships udev rules for /dev/hidraw*,
      # /dev/uinput, and the mouse's /dev/input/event* node. nixpkgs'
      # programs.openlogi adds the package and installs those rules.
      programs.openlogi.enable = true;

      # nixpkgs' module stops at package + udev; upstream's module also starts
      # the agent at graphical-session.target, so keep that half locally.
      systemd.user.services.openlogi-agent = {
        description = "OpenLogi background agent";
        wantedBy = [ "graphical-session.target" ];
        after = [ "graphical-session.target" ];
        partOf = [ "graphical-session.target" ];

        serviceConfig = {
          ExecStart = lib.getExe' pkgs.openlogi "openlogi-agent";
          Restart = "on-failure";
          RestartSec = 5;
        };
      };
    };

  flake.modules.darwin."apps/openlogi" =
    { pkgs, ... }:
    {
      environment.systemPackages = [ pkgs.openlogi ];
    };
}
