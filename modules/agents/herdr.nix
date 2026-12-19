{
  flake.modules.home."agents/herdr" =
    { pkgs, ... }:
    {
      home.packages = with pkgs.llm-agents; [
        herdr # terminal workspace manager (TUI)
        herdr-core # headless terminal runtime (hc)
      ];
    };
}
