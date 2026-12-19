# Garage v2: lightweight S3-compatible object storage.
#   S3 API:    :3900
#   Web host:  :3902
#   Admin API: :3903 (LAN and tailnet)
_: {
  flake.modules.nixos."hosts/server-lab-sardine/selfhost/garage" =
    { config, pkgs, ... }:
    {
      age.secrets.garage-env = {
        file = ../../../../secrets/garage-env.age;
        owner = "root";
        mode = "0400";
      };

      # The decrypted environment file keeps the same path when its contents change.
      systemd.services.garage.restartTriggers = [ config.age.secrets.garage-env.file ];

      services.garage = {
        enable = true;
        package = pkgs.garage_2;
        environmentFile = config.age.secrets.garage-env.path;
        settings = {
          metadata_dir = "/var/lib/garage/meta";
          data_dir = "/var/lib/garage/data";
          replication_factor = 1;
          consistency_mode = "consistent";

          # Only the LAN/tailnet firewall openings expose these service ports.
          rpc_bind_addr = "127.0.0.1:3901";
          rpc_public_addr = "127.0.0.1:3901";

          s3_api = {
            s3_region = "us-east-1";
            api_bind_addr = "0.0.0.0:3900";
            root_domain = ".s3.lan";
          };

          s3_web = {
            bind_addr = "0.0.0.0:3902";
            root_domain = ".web.lan";
          };

          admin = {
            api_bind_addr = "0.0.0.0:3903";
          };
        };
      };

      networking.firewall.interfaces.lan0.allowedTCPPorts = [
        3900
        3902
        3903
      ];
      networking.firewall.interfaces.tailscale0.allowedTCPPorts = [
        3900
        3902
        3903
      ];
    };
}
