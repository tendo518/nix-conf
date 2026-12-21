{
  flake.modules.home."agents/omp" =
    {
      pkgs,
      lib,
      ...
    }:
    let
      configJson = builtins.toJSON {
        setupVersion = 1;
        startup = {
          checkUpdate = false;
          setupWizard = false;
          quiet = true;
        };
        marketplace.autoUpdate = "off";
        model.loopGuard.enabled = true;
        retry.maxRetries = 5;
        # OMP defaults to auto-approving every tool when this is unset.
        tools.approvalMode = "always-ask";
        bash.gitGuard = true;
        providers = {
          streamFirstEventTimeoutSeconds = 120;
          streamIdleTimeoutSeconds = 300;
        };
        compaction = {
          enabled = true;
          thresholdPercent = 80;
          midTurnEnabled = true;
          asyncEnabled = true;
          dropUseless = true;
          supersedeReads = true;
        };
        lsp = {
          diagnosticsOnEdit = true;
          requestTimeout = 20;
        };
        edit.autoRepair.enabled = true;
        task = {
          enableLsp = true;
          maxConcurrency = 8;
          isolation = {
            enabled = true;
            apply = true;
            merge = "patch";
          };
          maxRecursionDepth = 2;
          showResolvedModelBadge = true;
        };
        web_search.enabled = true;
        github.enabled = true;
        fetch.enabled = true;
        skills = {
          enableClaudeUser = true;
          enablePiUser = true;
        };
        commands.enableClaudeUser = true;
        memory.backend = "off";
        tui = {
          imeSafeCursor = true;
          screen = "inline";
          textSizing = true;
          codeFrame = true;
          tight = true;
          motion = "full";
        };
        terminal.showProgress = true;
        composer = {
          tokenRate = true;
          providerIcon = false;
          shape = "pi";
        };
        display = {
          showTokenUsage = true;
          showTurnTime = true;
          cacheMissMarker = true;
          subagentLivePreview = true;
        };
        error.notify = "on";
        symbolPreset = "ascii";
        statusLine = {
          preset = "default";
          transparent = true;
          separator = "slash";
        };
        theme.dark = "dark-github";
        images.blockImages = true;
        secrets.enabled = true;
      };

      configDefaults = pkgs.writeText "omp-settings.json" configJson;
    in
    {
      home.packages = [ pkgs.llm-agents.omp ];

      # models.yml and modelRoles are managed by the llm-router sync.
      home.activation.setupOmpConfig = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
        run ${import ./_merge-settings.nix pkgs} "$HOME/.omp/agent/config.yml" ${configDefaults}
      '';
    };
}
