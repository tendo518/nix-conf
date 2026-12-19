{
  flake.modules.nixos."virtualisation/libvirt" =
    { hostContext, ... }:
    {
      virtualisation.libvirtd.enable = true;

      users.users.${hostContext.user.name}.extraGroups = [
        "libvirtd"
        "kvm"
      ];
    };

  flake.modules.nixos."virtualisation/qemu-kvm" =
    { pkgs, ... }:
    {
      virtualisation.libvirtd.qemu = {
        package = pkgs.qemu_kvm;
        swtpm.enable = true;
      };
    };
}
