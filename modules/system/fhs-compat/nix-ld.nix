{
  flake.modules.nixos."system/fhs-compat/nix-ld" =
    { pkgs, ... }:
    {
      # Keep the shared fallback deliberately small. Hardware and desktop
      # modules append graphics, CUDA, and Wayland libraries as needed.
      programs.nix-ld = {
        enable = true;
        libraries = with pkgs; [
          glib
          libxcb
        ];
      };
    };
}
