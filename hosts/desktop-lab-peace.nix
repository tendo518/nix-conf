{
  hosts.nixos.desktop-lab-peace = {
    modules = [
      "core"
      "system"
      "development"
      "virtualisation"
      "agents"
      "apps"
      "network"
      "desktop"
      "hardware/firmware"
      "hardware/fwupd"
      "hardware/intel"
      "hardware/nvidia"
      "hosts/desktop-lab-peace"
    ];
    excludeModules = [
      "apps/gaming"
      "desktop/niri"
      # "network/mihomo" # Keep the shared network stack without Mihomo.
    ];
    user = {
      name = "pengwy";
      email = "90099183+tendo518@users.noreply.github.com";
      trusted = true;
      sshPubKey = [
        "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIKLqKE9nQVet+MSWdtO0mlECDSwJz8md4ZIZgv9y09KR"
      ];
      homeStateVersion = "26.05";
      passwordSecret = "tendo-password.age";
    };
    hostPlatform = "x86_64-linux";
    stateVersion = "26.05";
  };
}
