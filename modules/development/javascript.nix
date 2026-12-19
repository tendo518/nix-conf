{
  flake.modules.home."development/javascript" =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    let
      inherit (config) xdg;
    in
    {
      home.packages = [ pkgs.nodejs ];
      programs.bun = {
        enable = true;
        enableGitIntegration = false;
      };

      home.sessionVariables = {
        BUN_INSTALL = "${xdg.dataHome}/bun";
        N_PREFIX = "${xdg.dataHome}/n";
        NODE_REPL_HISTORY = "${xdg.dataHome}/node_repl_history";
        NODENV_ROOT = "${xdg.dataHome}/nodenv";
        NPM_CONFIG_USERCONFIG = "${xdg.configHome}/npm/npmrc";
        NVM_DIR = "${xdg.dataHome}/nvm";
      };
      home.sessionPath = lib.mkBefore [ "${xdg.dataHome}/npm/bin" ];

      xdg.configFile."npm/npmrc".text = ''
        prefix=${xdg.dataHome}/npm
        cache=${xdg.cacheHome}/npm
        init-module=${xdg.configHome}/npm/config/npm-init.js
        logs-dir=${xdg.stateHome}/npm/logs
        registry=https://registry.npmmirror.com
      '';

      xdg.configFile."bun/bunfig.toml".text = ''
        [install]
        registry = "https://registry.npmmirror.com"
      '';

      home.activation.createNpmDirs = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
        run mkdir -p "${xdg.dataHome}/npm" "${xdg.cacheHome}/npm"
      '';
    };
}
