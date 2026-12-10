# Darwin host modules
_: {
  # Darwin system configuration
  flake.modules.darwin."hosts/laptop-solar-modoka" =
    { lib, pkgs, ... }:
    {
      networking.hostName = "laptop-solar-modoka";
      networking.computerName = "laptop-solar-modoka";
      system.defaults.smb.NetBIOSName = "laptop-solar-modoka";

      environment.systemPackages = with pkgs; [
        iina
        google-chrome
        obsidian
        coteditor
        deskflow
        llm-agents.herdr-app # desktop GUI, backed by herdr-core
        llm-agents.chatgpt
        llm-agents.claude-desktop
        llm-agents.zcode
        deepseek-harness
        # spotify  # 这玩意发布不带版本的，上游只能 web.archive.org 打包
        ticktick

        wechat
        qq
        tencent-meeting

        # stats
        drawio
        moonlight-qt
        openlogi
        flclash
        keepingyouawake
        zotero
        imagemagick

      ];

      # nix-darwin removes write bits during application sync. Recheck these paths
      # if an update moves the helper to @oai/sky/bin/mac/normal or relocates openai-bundled.
      system.activationScripts.applications.text = lib.mkAfter ''
        chatgpt_resources="/Applications/Nix Apps/ChatGPT.app/Contents/Resources"

        # ChatGPT preserves the helper's mode when staging it for a cross-directory rename.
        chatgpt_helper="$chatgpt_resources/cua_node/lib/node_modules/@oai/sky/Codex Computer Use.app"
        if [[ -d "$chatgpt_helper" && "$(cd "$chatgpt_helper" && pwd -P)" == "$chatgpt_helper" ]]; then
          /bin/chmod u+w "$chatgpt_helper"
        fi

        # ChatGPT rewrites plugin manifests and prunes skills in its staging copy.
        chatgpt_marketplace="$chatgpt_resources/plugins/openai-bundled"
        if [[ -d "$chatgpt_marketplace" && "$(cd "$chatgpt_marketplace" && pwd -P)" == "$chatgpt_marketplace" ]]; then
          /bin/chmod -RP u+w "$chatgpt_marketplace"
        fi
      '';
    };

  flake.modules.home."hosts/laptop-solar-modoka" =
    {
      config,
      pkgs,
      ...
    }:
    {
      imports = [ ];

      # Texlive for Chinese/English writing with IEEE templates
      home.packages = [
        pkgs.texliveFull
        pkgs.pdf2svg
        pkgs.ghostscript
      ];

      xdg = {
        enable = true;
        cacheHome = "${config.home.homeDirectory}/.cache";
        configHome = "${config.home.homeDirectory}/.config";
        dataHome = "${config.home.homeDirectory}/.local/share";
        stateHome = "${config.home.homeDirectory}/.local/state";
      };
    };
}
