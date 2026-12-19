# System settings recovered from server-lab-sardine.
{
  flake.modules.nixos."hosts/server-lab-sardine/system" =
    { config, hostContext, ... }:
    let
      username = hostContext.user.name;
      home = config.users.users.${username}.home;
    in
    {
      # Recovered network state: predictable names, firewall enabled with
      # ping allowed. Per-interface DHCP is configured in router.nix.
      networking.useDHCP = false;
      networking.usePredictableInterfaceNames = true;
      networking.firewall.enable = true;
      networking.firewall.allowPing = true;

      # nixos-anywhere 1.14 runs this command before booting the installer.
      # The admin controls the script, so this still grants root-equivalent access.
      security.sudo.extraRules = [
        {
          users = [ username ];
          runAs = "root";
          commands = [
            {
              command = "/run/current-system/sw/bin/setsid --wait ${home}/kexec/kexec/run --kexec-extra-flags*";
              options = [ "NOPASSWD" ];
            }
          ];
        }
      ];

      users.mutableUsers = false;
      users.users.${username} = {
        uid = 1001;
        group = "users";
      };
    };
}
