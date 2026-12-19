{
  flake.modules.nixos."network/tailscale" =
    {
      config,
      lib,
      hostContext,
      ...
    }:
    {
      services.tailscale = {
        enable = true;
        openFirewall = true;
        useRoutingFeatures = lib.mkDefault "client";
        extraSetFlags = [
          "--accept-dns=false"
          "--operator=${hostContext.user.name}"
        ]
        ++ lib.optionals (config.services.tailscale.useRoutingFeatures == "client") [
          "--accept-routes"
          "--advertise-routes="
        ];
      };

      # First login creates the profile. Wait for it without holding up boot or switch.
      systemd.services.tailscaled-set = {
        script = lib.mkBefore ''
          ${lib.getExe config.services.tailscale.package} wait
        '';
        serviceConfig = {
          Type = lib.mkForce "exec";
          RemainAfterExit = true;
          Restart = "on-failure";
        };
      };
    };
  flake.modules.darwin."network/tailscale" =
    { pkgs, lib, ... }:
    {
      config = {
        environment.systemPackages = [ pkgs.tailscale-standalone ];

        # The vendor installer places the signed network extension's host in /Applications.
        system.activationScripts.postActivation.text = lib.mkBefore ''
          plist=/Applications/Tailscale.app/Contents/Info.plist
          if [[ "$(/usr/bin/plutil -extract CFBundleIdentifier raw "$plist" 2>/dev/null)" != io.tailscale.ipn.macsys ||
                "$(/usr/bin/plutil -extract CFBundleShortVersionString raw "$plist" 2>/dev/null)" != ${lib.escapeShellArg pkgs.tailscale-standalone.version} ]]; then
            /usr/sbin/installer -pkg ${pkgs.tailscale-standalone}/share/tailscale/Tailscale.pkg -target /
          fi
        '';
      };
    };

  flake.modules.home."network/tailscale" =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    {
      programs.fish.shellAbbrs.ts = "tailscale";
      programs.fish.functions.__fish_tailscale_ssh_hosts = lib.mkIf config.programs.ssh.enable ''
        command tailscale status --json 2>/dev/null | ${pkgs.jq}/bin/jq -r '.Peer[]? | select(.Online == true) | "\(.HostName).tailnet"'
      '';
      programs.fish.interactiveShellInit = lib.mkIf config.programs.ssh.enable ''
        complete -c ssh -k -f -a '(__fish_tailscale_ssh_hosts)'
      '';
    };

  flake.modules.homeNixOS."network/tailscale" =
    {
      pkgs,
      lib,
      osConfig,
      ...
    }:
    {
      systemd.user.services.tailscale-systray =
        lib.mkIf (osConfig.services.displayManager.sessionPackages != [ ])
          {
            Unit = {
              Description = "Tailscale System Tray";
              Documentation = [ "https://tailscale.com/kb/1597/linux-systray" ];
              Requires = [ "dbus.service" ];
              After = [ "dbus.service" ];
              PartOf = [ "graphical-session.target" ];
            };
            Service = {
              Restart = "on-failure";
              RestartSec = 5;
              ExecStart = "${lib.getExe pkgs.tailscale} systray";
            };
            Install = {
              WantedBy = [ "graphical-session.target" ];
            };
          };
    };
}
