{
  flake.modules.nixos."system/fhs-compat/bin-symlinks" =
    { lib, pkgs, ... }:
    {
      # NixOS expects only sh when replacing the old /bin directory with a symlink.
      # Remove only links created by our previous tmpfiles rules.
      system.activationScripts.binsh.text = lib.mkBefore ''
        if [[ -d /bin && ! -L /bin ]]; then
          for name in bash env node python python3; do
            target="$name"
            if [[ "$name" == python ]]; then target=python3; fi
            if [[ -L /bin/$name && "$(readlink "/bin/$name")" == "/run/current-system/sw/bin/$target" ]]; then
              unlink "/bin/$name"
            fi
          done
        fi
      '';

      # NixOS provides /usr/bin/sh and /usr/bin/env.
      systemd.tmpfiles.rules = [
        "L+ /usr/bin/bash - - - - ${pkgs.bashInteractive}/bin/bash"
        "L+ /usr/bin/python - - - - ${pkgs.python3}/bin/python3"
        "L+ /usr/bin/python3 - - - - ${pkgs.python3}/bin/python3"
        "L+ /usr/bin/node - - - - ${pkgs.nodejs}/bin/node"
      ];
    };
}
