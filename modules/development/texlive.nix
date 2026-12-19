let
  # TeX Live for Chinese/English writing with IEEE templates.
  packages =
    pkgs: with pkgs; [
      texliveFull
      pdf2svg
      ghostscript
      # (pkgs.texlive.combine {
      #   inherit (pkgs.texlive)
      #     scheme-medium
      #     collection-langchinese
      #     latexmk
      #     ieeetran
      #     biblatex
      #     biber
      #     ;
      # })
    ];
in
{
  flake.modules.nixos."development/texlive" =
    { pkgs, ... }:
    {
      environment.systemPackages = packages pkgs;
    };

  flake.modules.homeDarwin."development/texlive" =
    { pkgs, ... }:
    {
      home.packages = packages pkgs;
    };
}
