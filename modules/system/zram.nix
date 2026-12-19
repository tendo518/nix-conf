{
  flake.modules.nixos."system/zram" = {
    zramSwap = {
      enable = true;
      priority = 100;
    };
  };
}
