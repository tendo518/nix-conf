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
        tools = {
          approvalMode = "yolo";
          approvalKeys = "default";
        };
        bash.gitGuard = false;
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
        edit.mode = "sloppy";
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
          screen = "fullscreen";
          textSizing = true;
          codeFrame = true;
          tight = false;
          motion = "full";
        };
        terminal.showProgress = true;
        composer = {
          tokenRate = true;
          providerIcon = false;
          shape = "claude";
          bar = [
            "mode"
            "path"
            "git"
            "stream"
            "cost"
            "token_total"
          ];
        };
        display = {
          cacheMissMarker = true;
          subagentLivePreview = true;
          usage.items = [
            "turn.time"
            "turn.tokens"
            "turn.cost"
            "request.stamp"
            "request.input"
            "request.output"
            "request.cache"
            "request.ttft"
            "request.rate"
            "request.delta"
          ];
        };
        error.notify = "on";
        symbolPreset = "nerd";
        statusLine = {
          preset = "default";
          transparent = true;
          separator = "powerline-thin";
          compactThinkingLevel = true;
          showHookStatus = true;
        };
        theme.dark = "dark";
        images.blockImages = true;
        secrets.enabled = true;
        toolInterceptor.enabled = false;
        astGrep.enabled = true;
        todo.reminders = false;
        colorBlindMode = false;
        steeringTarget = "steer";
        interruptMode = "wait";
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
