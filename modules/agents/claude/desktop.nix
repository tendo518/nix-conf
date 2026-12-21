{
  flake.modules.darwin."agents/claude/desktop" =
    { pkgs, ... }:
    {
      # Claude Desktop is package-only; providers live in the shared provider files.
      environment.systemPackages = [ pkgs.llm-agents.claude-desktop ];
    };
}
