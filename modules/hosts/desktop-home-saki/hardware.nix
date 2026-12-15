# Hardware: kernel, CPU, filesystems, LUKS, secure boot
{ inputs, lib, ... }:
{
  flake.modules.nixos."hosts/desktop-home-saki/hardware" =
    { config, ... }:
    {
      imports = [
        inputs.nixpkgs.nixosModules.notDetected
        inputs.lanzaboote.nixosModules.lanzaboote
      ];

      # Kernel and hardware detection
      boot = {
        kernelParams = [ "pcie_aspm=off" ];
        tmp.cleanOnBoot = true;

        initrd = {
          availableKernelModules = [
            "vmd"
            "xhci_pci"
            "ahci"
            "nvme"
            "usbhid"
            "usb_storage"
            "sd_mod"
          ];
          kernelModules = [
            "dm-snapshot"
            "cryptd"
          ];
        };

        kernelModules = [ "kvm-intel" ];
        extraModulePackages = [ ];
      };

      # LUKS encryption
      boot.initrd.luks.devices."cryptroot".device = "/dev/disk/by-label/NIXLUKS";
      # Filesystems
      fileSystems."/" = {
        device = "/dev/disk/by-label/NIXROOT";
        fsType = "btrfs";
        options = [ "compress=zstd" ];
      };

      fileSystems."/boot" = {
        device = "/dev/disk/by-label/NIXBOOT";
        fsType = "vfat";
        options = [
          "fmask=0077"
          "dmask=0077"
        ];
      };

      services.btrfs.autoScrub.enable = true;

      swapDevices = [ ];

      # Secure boot with lanzaboote
      boot.loader.systemd-boot.enable = lib.mkForce false;
      boot.lanzaboote = {
        enable = true;
        pkiBundle = "/var/lib/sbctl";
      };

      # PCIe power management causes instability with riser cable
      hardware.nvidia.powerManagement.enable = false;

      # Platform and firmware
      nixpkgs.hostPlatform = lib.mkDefault "x86_64-linux";
      hardware.enableAllFirmware = true;
      hardware.cpu.intel.updateMicrocode = lib.mkDefault config.hardware.enableRedistributableFirmware;
    };
}
