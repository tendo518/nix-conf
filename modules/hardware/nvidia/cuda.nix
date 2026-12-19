{
  flake.modules.nixos."hardware/nvidia/cuda" =
    { config, pkgs, ... }:
    {
      # Make NVIDIA driver + CUDA libraries available to precompiled binaries via nix-ld
      programs.nix-ld.libraries = [
        config.hardware.nvidia.package
        pkgs.cudaPackages.cudatoolkit
      ];

      environment.systemPackages = [ pkgs.cudaPackages.cudatoolkit ];

      environment.sessionVariables = {
        CUDA_HOME = pkgs.cudaPackages.cudatoolkit;
        CUDA_PATH = pkgs.cudaPackages.cudatoolkit;
        # Triton bypasses ld.so and calls /sbin/ldconfig directly; tell it where libcuda.so lives
        TRITON_LIBCUDA_PATH = "/run/opengl-driver/lib";
      };
    };
}
