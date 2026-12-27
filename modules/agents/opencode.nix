{
  flake.modules.home."agents/opencode" =
    { pkgs, ... }:
    {
      home.packages = [ pkgs.llm-agents.opencode ];
    };
}
