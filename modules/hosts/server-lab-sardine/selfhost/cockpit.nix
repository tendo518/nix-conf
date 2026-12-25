# Cockpit web console + KVM/libvirt management, similar to a lightweight PVE.
_: {
  flake.modules.nixos."hosts/server-lab-sardine/selfhost/cockpit" =
    {
      pkgs,
      lib,
      ...
    }:
    {
      services.cockpit = {
        enable = true;
        # Only the LAN/tailnet firewall openings expose Cockpit.
        openFirewall = false;
        showBanner = false;
        plugins = with pkgs; [
          cockpit-machines
          cockpit-podman
          cockpit-files
        ];
        # Any origin works so the console keeps working if we migrate to a
        # different tailnet IP / hostname (or reach it via the Caddy proxy).
        allowed-origins = [ "*" ];
        settings.WebService.LoginTo = false;
      };

      # Cockpit uses systemd socket activation. Reset the upstream listen
      # stream, then bind all interfaces; access is restricted by the firewall.
      systemd.sockets.cockpit.listenStreams = lib.mkForce [
        "" # reset the upstream unit's ListenStream=9090 before adding ours
        # 9090 belongs to Mihomo's external controller.
        "0.0.0.0:9091"
      ];
      networking.firewall.interfaces.lan0.allowedTCPPorts = [ 9091 ];
      networking.firewall.interfaces.tailscale0.allowedTCPPorts = [ 9091 ];
    };
}
