{
  flake.modules.nixos."system/fhs-compat/appimage" = {
    programs.appimage = {
      enable = true;
      binfmt = true;
    };
  };
}
