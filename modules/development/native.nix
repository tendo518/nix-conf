{
  flake.modules.home."development/native" =
    { pkgs, ... }:
    {
      # Use the platform compiler for ad-hoc builds. Projects supply their own build tools.
      home.packages = with pkgs; [
        stdenv.cc
        gnumake
        clang-tools
      ];
    };
}
