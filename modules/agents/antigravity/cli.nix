{
  flake.modules.home."agents/antigravity/cli" =
    { pkgs, ... }:
    {
      home.packages = [ pkgs.llm-agents.antigravity-cli ];
    };
}
