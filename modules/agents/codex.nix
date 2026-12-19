{
  flake.modules.home."agents/codex" =
    {
      config,
      pkgs,
      lib,
      ...
    }:
    let
      codexHome = "${config.xdg.configHome}/codex";
      codexConfig = (pkgs.formats.json { }).generate "codex-settings.json" {
        approval_policy = "on-request";
        approvals_reviewer = "auto_review";
        sandbox_mode = "workspace-write";
        check_for_update_on_startup = false;
        analytics.enabled = false;
        features.context_management.experimental_mode = true;
        tui = {
          status_line = [
            "model-with-reasoning"
            "project-name"
            "run-state"
            "context-used"
            "weekly-limit"
          ];
          status_line_use_colors = true;
          notifications = true;
        };
        projects.${config.home.homeDirectory}.trust_level = "trusted";
      };

      codex = pkgs.writeShellScriptBin "codex" ''
        export CODEX_HOME="${codexHome}"
        exec ${lib.getExe pkgs.llm-agents.codex} "$@"
      '';
    in
    {
      home.sessionVariables.CODEX_HOME = codexHome;
      home.packages = [
        codex
      ]
      # Codex's Linux sandbox warns unless bwrap is on PATH, falling back
      # to the copy bundled in the Codex package.
      ++ lib.optionals pkgs.stdenv.hostPlatform.isLinux [ pkgs.bubblewrap ];

      home.activation.setupCodexConfig = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
        cfgDir="${codexHome}"
        run ${import ./_merge-settings.nix pkgs} "$cfgDir/config.toml" ${codexConfig}
        if [ -e "$HOME/.codex" ] && [ ! -L "$HOME/.codex" ]; then
          run mv "$HOME/.codex" "$HOME/.codex.bak.$(date +%s)"
        fi
        run ln -sfn "$cfgDir" "$HOME/.codex"
      '';
    };
}
