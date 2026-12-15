# System packages and services
{ lib, ... }:
{
  flake.modules.nixos."hosts/desktop-home-saki/system" =
    { pkgs, ... }:
    let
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

        # Office & Productivity
        obsidian
        llm-agents.herdr-app # desktop GUI, backed by herdr-core
        llm-agents.chatgpt
        dsh-desktop # DSH NEXT desktop client, shares ~/.dsh with the CLI
        yt-dlp # upstream deno build fail
        qq
        obs-studio
        # calibre
        zathura
        moonlight-qt
        blender

        # Development & Browsing
        telegram-desktop
        chromium

        darktable
        imagemagick
        gcc
        realesrgan-ncnn-vulkan
        qbittorrent
        libimobiledevice
      ];

      services.usbmuxd.enable = true;

      # VSCode remote SSH workaround
      systemd.tmpfiles.settings."10-vscode-remote-ssh-workaround" = {
        "/usr/lib64/".d = { };
        "/usr/lib64/libstdc++.so.6"."L+" = {
          argument = "${lib.getLib pkgs.stdenv.cc.cc}/lib/libstdc++.so.6";
        };
      };

      # User management
      users.mutableUsers = false;
      services.userborn.enable = true;

      system = {
        etc.overlay = {
          enable = true;
          mutable = true;
        };
        nixos-init.enable = true;
        tools = {
          nixos-option.enable = true;
          nixos-version.enable = false;
          nixos-generate-config.enable = false;
        };
      };

      # The store shares space with /home on this 1 TB filesystem.
      nix.settings = {
        min-free = lib.mkForce (15 * 1024 * 1024 * 1024);
        max-free = lib.mkForce (35 * 1024 * 1024 * 1024);
      };

      # NFS mounts for NAS
      boot.supportedFilesystems = [ "nfs" ];
      services.rpcbind.enable = true;

      systemd.mounts = [
        {
          type = "nfs";
          mountConfig.Options = "noatime,nfsvers=4.1";
          what = "nas-home-coin.local:/Public";
          where = "/mnt/NAS/Public/";
        }
        {
          type = "nfs";
          mountConfig.Options = "noatime,nfsvers=4.1";
          what = "nas-home-coin.local:/Photography";
          where = "/mnt/NAS/Photography/";
        }
      ];

      systemd.automounts = [
        {
          wantedBy = [ "multi-user.target" ];
          automountConfig.TimeoutIdleSec = "600";
          where = "/mnt/NAS/Public/";
        }
        {
          wantedBy = [ "multi-user.target" ];
          automountConfig.TimeoutIdleSec = "600";
          where = "/mnt/NAS/Photography/";
        }
      ];
    };
}
