{
  flake.modules.nixos."network/ssh/server" =
    { lib, ... }:
    {
      services.openssh = {
        enable = true;
        ports = [ 22 ];
        openFirewall = true;
        settings = {
          PermitRootLogin = lib.mkDefault "no";
          PasswordAuthentication = lib.mkDefault false;
          KbdInteractiveAuthentication = false;
          PubkeyAuthentication = true;
        };
      };

      services.fail2ban.enable = true;
    };
}
