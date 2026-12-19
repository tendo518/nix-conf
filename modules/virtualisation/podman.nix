{
  flake.modules.nixos."virtualisation/podman" = {
    virtualisation.podman = {
      enable = true;
      dockerCompat = true;
      defaultNetwork.settings.dns_enabled = true;
    };
  };

  flake.modules.homeNixOS."virtualisation/podman" =
    { pkgs, ... }:
    {
      home.packages = with pkgs; [
        dive # look into docker image layers
        podman-tui # status of containers in the terminal
        docker-compose # provider for podman compose
      ];
    };
}
