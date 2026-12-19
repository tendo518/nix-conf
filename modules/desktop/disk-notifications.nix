{
  flake.modules.nixos."desktop/disk-notifications" =
    {
      config,
      hostContext,
      lib,
      pkgs,
      ...
    }:
    let
      onFailure = [ "disk-check-failed@%n.service" ];
    in
    {
      # SMART health warnings can occur while the daemon is still running.
      services.smartd.notifications.systembus-notify.enable = config.services.smartd.enable;

      systemd.services."btrfs-scrub@" = lib.mkIf config.services.btrfs.autoScrub.enable {
        inherit onFailure;
      };
      systemd.services.smartd = lib.mkIf config.services.smartd.enable {
        inherit onFailure;
      };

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
