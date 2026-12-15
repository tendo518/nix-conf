{
  flake.modules.home."agents/claude-code" =
    {
      pkgs,
      lib,
      ...
    }:
    let
      settings = pkgs.writeText "claude-settings.json" (
        builtins.toJSON {
          statusLine = {
            type = "command";
            command = "${pkgs.lib.getExe pkgs.llm-agents.ccstatusline}";
            padding = 0;
          };
          skipWebFetchPreflight = true;
          theme = "auto";
        }
      );
    in
    {
      home.packages = [
        pkgs.llm-agents.claude-code
      ];

      home.activation.setupClaudeSettings = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
        run ${import ./_merge-settings.nix pkgs} "$HOME/.claude/settings.json" ${settings}
      '';
    };
}
