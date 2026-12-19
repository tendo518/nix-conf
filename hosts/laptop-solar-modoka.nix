{
  hosts.darwin.laptop-solar-modoka = {
    modules = [
      "core"
      "system"
      "development"
      "agents"
      "network"
      "hosts/laptop-solar-modoka"
      "desktop"
      "apps"
    ];
    excludeModules = [
      "apps/kitty"
      "apps/mpv"
    ];
    user = {
      name = "tendo";
      email = "90099183+tendo518@users.noreply.github.com";
      trusted = true;
      sshPubKey = [
        "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIKLqKE9nQVet+MSWdtO0mlECDSwJz8md4ZIZgv9y09KR"
      ];
      homeStateVersion = "25.11";
    };
    hostPlatform = "aarch64-darwin";
    stateVersion = 6;
  };
}
