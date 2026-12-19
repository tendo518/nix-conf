{
  flake.modules.darwin."agents/claude/desktop" =
    { pkgs, ... }:
    {
      # Provider and gateway configuration is injected by Magpie.
      environment.systemPackages = [ pkgs.llm-agents.claude-desktop ];
    };
}
