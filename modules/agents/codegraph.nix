{
  flake.modules.home."agents/codegraph" =
    { pkgs, ... }:
    {
      home.packages = [ pkgs.llm-agents.codegraph ];
    };
}
