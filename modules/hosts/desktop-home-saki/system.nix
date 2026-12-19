# System packages and services
{ lib, ... }:
{
  flake.modules.nixos."hosts/desktop-home-saki/system" =
    { pkgs, ... }:
    let
      autoMountedShares =
        map
          (share: {
            type = "nfs";
            mountConfig.Options = "noatime,nfsvers=4.1";
            what = "nas-home-coin.local:/${share}";
            where = "/mnt/NAS/${share}/";
          })
          [
            "Public"
            "Photography"
          ];

      luksCryptenroller = pkgs.writeTextFile {
        name = "luksCryptenroller";
        destination = "/bin/luksCryptenroller";
        executable = true;
        text =
          let
            luksDevice01 = "NIXLUKS";
          in
          ''
            sudo systemd-cryptenroll --wipe-slot=tpm2 --tpm2-device=auto --tpm2-pcrs=0+7 /dev/disk/by-label/${luksDevice01}
          '';
      };
    in
    {
      environment.systemPackages = with pkgs; [
        luksCryptenroller
        sbctl
        tpm2-tss

        obs-studio
        blender
        realesrgan-ncnn-vulkan
        qbittorrent
        libimobiledevice

        imagemagick
        moonlight-qt
        obsidian
        qq
        wechat
        chromium
        darktable
        telegram-desktop
        zathura
      ];

      services.usbmuxd.enable = true;
      users.mutableUsers = false;
      services.userborn.enable = true;

      system = {
        etc.overlay = {
          enable = true;
          mutable = true;
        };
        nixos-init.enable = true;
        tools = {
          nixos-version.enable = false;
          nixos-generate-config.enable = false;
        };
      };

      # The store shares space with /home on this 1 TB filesystem.
      nix.settings = {
        min-free = lib.mkForce (15 * 1024 * 1024 * 1024);
        max-free = lib.mkForce (35 * 1024 * 1024 * 1024);
      };

      boot.supportedFilesystems = [ "nfs" ];
      systemd.mounts = autoMountedShares;
      systemd.automounts = map (share: {
        inherit (share) where;
        wantedBy = [ "multi-user.target" ];
        automountConfig.TimeoutIdleSec = "600";
      }) autoMountedShares;
    };

  flake.modules.home."hosts/desktop-home-saki/system" =
    { pkgs, ... }:
    {
      home.packages = [ pkgs.winc ];
    };
}
