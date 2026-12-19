{
  flake.modules.nixos."system/smartd" = {
    services.smartd.enable = true;
  };
}
