{
  flake.modules.home."development/nix" =
    { pkgs, ... }:
    {
      home.packages = with pkgs; [
        nixd
        nil
        nixfmt
      ];
    };
}
