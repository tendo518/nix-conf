{
  hosts.nixos.laptop-solar-chiyoko = {
    modules = [
      "core"
      "system"
      "development"
      "virtualisation/podman"
      "agents"
      "apps"
      "network"
      "desktop"
      "hardware/firmware"
      "hardware/fwupd"
      "hosts/laptop-solar-chiyoko"
      "hardware/lenovo-x13s"
    ];
    excludeModules = [
      "development/texlive"
      "apps/deskflow"
      "apps/gaming"
      "apps/openlogi"
      "apps/sunshine"
      "apps/wireshark"
      "desktop/plasma"
      "system/disable-sleep"
      "system/fhs-compat/vscode-remote"
      # "network/mihomo" # Keep the shared network stack without Mihomo.
    ];
    user = {
      name = "tendo";
      email = "90099183+tendo518@users.noreply.github.com";
      trusted = true;
      sshPubKey = [
        "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIKLqKE9nQVet+MSWdtO0mlECDSwJz8md4ZIZgv9y09KR"
      ];
      homeStateVersion = "26.05";
      extraGroups = [ "video" ];
    };
    hostPlatform = "aarch64-linux";
    stateVersion = "26.05";
  };
}
