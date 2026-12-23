# Darwin host modules
_: {
  # Darwin system configuration
  flake.modules.darwin."hosts/laptop-solar-modoka" =
    { hostContext, pkgs, ... }:
    {
      networking.computerName = hostContext.hostname;
      system.defaults.smb.NetBIOSName = hostContext.hostname;

      environment.systemPackages = with pkgs; [
        iina
        google-chrome
        coteditor
        # spotify  # 这玩意发布不带版本的，上游只能 web.archive.org 打包
        ticktick

        tencent-meeting

        # stats
        drawio
        flclash
        keepingyouawake
        zotero

        imagemagick
        moonlight-qt
        obsidian
        qq
        wechat
      ];
    };

  flake.modules.home."hosts/laptop-solar-modoka" =
    { lib, pkgs, ... }:
    {
      home.packages = [
        pkgs.winc
        # Launch the stable Home Manager copy so Dock associates the process
        # with the app bundle pinned there.
        (lib.hiPrio (
          pkgs.writeShellScriptBin "winc" ''
            exec "$HOME/Applications/Home Manager Apps/winc.app/Contents/MacOS/winc" "$@"
          ''
        ))
      ];
    };
}
