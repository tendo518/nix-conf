# System settings recovered from server-lab-sardine.
{ lib, ... }:
{
  flake.modules.nixos."hosts/server-lab-sardine/system" = _: {
    # Recovered network state: predictable names, firewall enabled with
    # ping allowed. Per-interface DHCP is configured in router.nix.
    networking.useDHCP = false;
    networking.usePredictableInterfaceNames = true;
    networking.firewall.enable = true;
    networking.firewall.allowPing = true;

    # Allow root SSH key login on this host so nix-anywhere can target
    # root@server-lab-sardine directly on future deployments. Password auth
    # remains disabled by system/security.
    services.openssh.settings.PermitRootLogin = lib.mkForce "yes";
    users.users.root.openssh.authorizedKeys.keys = [
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIKLqKE9nQVet+MSWdtO0mlECDSwJz8md4ZIZgv9y09KR"
    ];

    users.mutableUsers = false;
    users.users.tendo = {
      uid = 1001;
      group = "users";
    };
  };
}
