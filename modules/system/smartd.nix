{
  flake.modules.nixos."system/smartd" =
    { hostContext, pkgs, ... }:
    {
      services.smartd = {
        enable = true;
        autodetect = true;
      };

      systemd.services."btrfs-scrub@".onFailure = [ "disk-check-failed@%n.service" ];
      systemd.services.smartd.onFailure = [ "disk-check-failed@%n.service" ];

      systemd.services."disk-check-failed@" = {
        description = "Report a failed disk check";
        serviceConfig = {
          Type = "oneshot";
          User = hostContext.user.name;
        };
        scriptArgs = "%i";
        script = ''
          export XDG_RUNTIME_DIR="/run/user/$(id -u)"
          if [ -S "$XDG_RUNTIME_DIR/bus" ]; then
            exec ${pkgs.libnotify}/bin/notify-send -u critical "Disk check failed" "Check journalctl -u $1"
          fi
        '';
      };
    };
}
