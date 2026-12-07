# Magpie model gateway and web console, restored from the previous server
# generation. The service keeps its existing state under /var/lib/magpie, so
# gateway keys and provider configuration survive a switch.
_: {
  flake.modules.nixos."hosts/server-lab-sardine/selfhost/magpie" =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    {
      age.secrets.magpie-web-key = {
        file = ../../../../secrets/magpie-web-key.age;
        owner = "root";
        group = "root";
        mode = "0400";
      };

      # Kept for the seat/API provisioning helpers; the daemon itself reads
      # provider configuration from its state directory.
      age.secrets.magpie-qwen-team-keys = {
        file = ../../../../secrets/magpie-qwen-team-keys.age;
        owner = "root";
        group = "root";
        mode = "0400";
      };

      users.groups.magpie.gid = 988;
      users.users.magpie = {
        isSystemUser = true;
        uid = 991;
        group = "magpie";
        home = "/var/lib/magpie";
      };

      systemd.services.magpie = {
        description = "Magpie model gateway and web console";
        wantedBy = [ "multi-user.target" ];
        wants = [ "network-online.target" ];
        after = [
          "network-online.target"
          "tailscaled.service"
        ];

        environment = {
          HOME = "/var/lib/magpie";
          XDG_CONFIG_HOME = "/var/lib/magpie/.config";
          XDG_CACHE_HOME = "/var/cache/magpie";
          XDG_DATA_HOME = "/var/lib/magpie";
          XDG_STATE_HOME = "/var/lib/magpie";
          MAGPIE_ADDR = "0.0.0.0:3425";
          MAGPIE_DRAIN = "60s";
          MAGPIE_NAME = "server-lab-sardine";
          MAGPIE_PUBLIC_URL = "http://10.16.26.24:3425";
        };

        serviceConfig = {
          Type = "simple";
          User = "magpie";
          Group = "magpie";
          StateDirectory = "magpie";
          CacheDirectory = "magpie";
          EnvironmentFile = config.age.secrets.magpie-web-key.path;
          ExecStart = "${lib.getExe pkgs.magpie-cli} serve --web=0.0.0.0:3430";
          Restart = "on-failure";
          RestartSec = 5;
          KillSignal = "SIGTERM";
          TimeoutStopSec = 90;
          UMask = "0077";

          NoNewPrivileges = true;
          PrivateDevices = true;
          PrivateTmp = true;
          ProtectControlGroups = true;
          ProtectHome = true;
          ProtectKernelModules = true;
          ProtectKernelTunables = true;
          ProtectSystem = "strict";
          RestrictAddressFamilies = [
            "AF_INET"
            "AF_INET6"
            "AF_NETLINK"
            "AF_UNIX"
          ];
          RestrictNamespaces = true;
          RestrictRealtime = true;
          LockPersonality = true;
          SystemCallArchitectures = "native";
        };
      };

      networking.firewall.interfaces.wan0.allowedTCPPorts = [
        3425
        3430
      ];
      networking.firewall.interfaces.lan0.allowedTCPPorts = [
        3425
        3430
      ];
      networking.firewall.interfaces.tailscale0.allowedTCPPorts = [
        3425
        3430
      ];
    };
}
