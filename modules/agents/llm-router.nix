{
  # The upstream LLM router is the one provider these agents use directly.
  # Its model list is fetched again at activation and hourly, and merged into
  # each agent's own config without replacing the rest of the file.
  flake.modules.home."agents/llm-router" =
    {
      config,
      pkgs,
      lib,
      ...
    }:
    let
      values = import ./_llm_router.nix { inherit config pkgs lib; };
    in
    {
      home.packages = [
        values.command
        (pkgs.writeShellScriptBin "codex-llm" ''
          export CODEX_HOME="${config.xdg.configHome}/codex"
          # Codex reads the macOS HTTP proxy but not its bypass list; keep the
          # Tailscale router out of the system proxy.
          export NO_PROXY="''${NO_PROXY:+$NO_PROXY,}100.64.0.0/10,100.81.243.74,100.100.100.100,localhost,127.0.0.1"
          export no_proxy="''${no_proxy:+$no_proxy,}100.64.0.0/10,100.81.243.74,100.100.100.100,localhost,127.0.0.1"
          exec ${lib.getExe pkgs.llm-agents.codex} --no-daemon --profile llm-router "$@"
        '')
      ];

      age.secrets.llm-router-api-key = {
        file = ../../secrets/llm-router-api-key.age;
        # A literal path rather than agenix's Darwin default (a shell
        # expression), so the sync program can read the file itself.
        path = "${config.home.homeDirectory}/.local/share/agenix/llm-router-api-key";
        mode = "0400";
      };
    };

  flake.modules.homeNixOS."agents/llm-router" =
    {
      config,
      pkgs,
      lib,
      ...
    }:
    let
      values = import ./_llm_router.nix { inherit config pkgs lib; };
    in
    {
      systemd.user.services.llm-router-models = {
        Unit = {
          Description = "Refresh the upstream LLM router's model list";
          After = [ "agenix.service" ];
          Wants = [ "agenix.service" ];
        };
        Service = {
          Type = "oneshot";
          ExecStart = "${values.command}/bin/llm-router-models";
        };
      };
      systemd.user.timers.llm-router-models = {
        Unit.Description = "Refresh the upstream LLM router's model list";
        Timer = {
          OnBootSec = "2min";
          OnUnitActiveSec = "1h";
          Persistent = true;
        };
        Install.WantedBy = [ "timers.target" ];
      };
    };

  flake.modules.homeDarwin."agents/llm-router" =
    {
      config,
      pkgs,
      lib,
      ...
    }:
    let
      values = import ./_llm_router.nix { inherit config pkgs lib; };
    in
    {
      launchd.agents.llm-router-models = {
        enable = true;
        config = {
          ProgramArguments = [ "${values.command}/bin/llm-router-models" ];
          RunAtLoad = true;
          StartInterval = 3600;
          StandardOutPath = "${config.home.homeDirectory}/Library/Logs/llm-router-models.log";
          StandardErrorPath = "${config.home.homeDirectory}/Library/Logs/llm-router-models.log";
        };
      };
    };
}
