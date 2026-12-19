{ lib, ... }:
{
  flake.modules.home."core/editors" = {
    # core/packages supplies Vim. Neovim and Helix override these defaults.
    home.sessionVariables = {
      EDITOR = lib.mkDefault "vim";
      VISUAL = lib.mkDefault "vim";
    };
  };
}
