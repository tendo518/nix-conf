let
  antigravityDesktop =
    { pkgs, ... }:
    {
      environment.systemPackages = [ pkgs.llm-agents.antigravity-hub ];
    };
in
{
  flake.modules.nixos."agents/antigravity/desktop" = antigravityDesktop;

  flake.modules.darwin."agents/antigravity/desktop" = antigravityDesktop;
}
