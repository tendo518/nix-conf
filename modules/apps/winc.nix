{
  flake.modules.home."apps/winc" =
    { pkgs, ... }:
    {
      home.packages = [ pkgs.winc ];
    };
}
