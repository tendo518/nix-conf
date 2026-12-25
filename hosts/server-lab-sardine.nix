{
  hosts.nixos.server-lab-sardine = {
    modules = [
      "core/nix"
      "core/nixpkgs"
      "core/packages"
      "core/users"
      "core/shell"
      "core/editors"
      "core/xdg/base"
      "network/bbr"
      "network/ssh"

      "system/base"
      "system/boot"
      "system/fhs-compat/nix-ld"
      "system/oomd"
      "system/smartd"
      "hardware/firmware"
      "hardware/intel"
      "virtualisation/libvirt"
      "virtualisation/podman"

      "apps/helix"
      "apps/neovim"
      "apps/yazi"

      "network/tailscale"
      "network/mihomo"

      "hosts/server-lab-sardine"
    ];
    user = {
      name = "tendo";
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
