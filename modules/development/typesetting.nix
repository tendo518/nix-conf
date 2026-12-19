{
  flake.modules.home."development/typesetting" =
    { config, pkgs, ... }:
    let
      inherit (config) xdg;
    in
    {
      home.packages = with pkgs; [
        tectonic
        typst
        tinymist
        typstyle
        pandoc
        glow
      ];

      home.sessionVariables = {
        TEXMFHOME = "${xdg.dataHome}/texmf";
        TEXMFVAR = "${xdg.cacheHome}/texlive/texmf-var";
        TEXMFCONFIG = "${xdg.configHome}/texlive/texmf-config";
      };
    };
}
