# System packages and services
{
  flake.modules.nixos."hosts/desktop-lab-peace/system" =
    { pkgs, hostContext, ... }:
    let
      autoMountedShares = [
        {
          what = "172.18.36.179:/volume2/public_dataset_nas2";
          where = "/mnt/hqlab_nas2";
        }
        {
          what = "172.18.36.180:/volume1/Dataset";
          where = "/mnt/hqlab_nas3";
        }
        {
          what = "172.18.36.178:/volume1/public_dataset_nas";
          where = "/mnt/hqlab_nas1";
        }
      ];
    in
    {
      environment.systemPackages = with pkgs; [
        calibre
        obs-studio
        blender
        realesrgan-ncnn-vulkan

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

      users.mutableUsers = false;
      services.userborn.enable = true;
      system.tools = {
        nixos-version.enable = false;
        nixos-generate-config.enable = false;
      };

      # SDDM autologin
      services.displayManager.autoLogin = {
        enable = true;
        user = hostContext.user.name;
      };

      # This is needed for HQLAB NAS access
      users.groups.hqlab = {
        gid = 110000;
      };
      users.users.${hostContext.user.name}.extraGroups = [ "hqlab" ];

      boot.supportedFilesystems = [ "nfs" ];
      systemd.mounts = map (share: {
        type = "nfs4";
        mountConfig.Options = "noatime";
        inherit (share) what where;
      }) autoMountedShares;
      systemd.automounts = map (share: {
        inherit (share) where;
        wantedBy = [ "multi-user.target" ];
        automountConfig.TimeoutIdleSec = "600";
      }) autoMountedShares;
    };

  flake.modules.home."hosts/desktop-lab-peace/system" =
    { pkgs, ... }:
    {
      home.packages = [ pkgs.winc ];
    };
}
