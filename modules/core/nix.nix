let
  # Common nix settings shared between NixOS and Darwin
  commonSettings = {
    use-xdg-base-directories = true;

    # --- Network & Fetching ---
    connect-timeout = 5;
    fallback = true;
    builders-use-substitutes = true;

    # --- Disk Space Management ---
    min-free = 5 * 1024 * 1024 * 1024; # 5GB
    max-free = 25 * 1024 * 1024 * 1024; # 25GB
    substituters = [
      "https://mirrors.ustc.edu.cn/nix-channels/store"
      "https://mirrors.tuna.tsinghua.edu.cn/nix-channels/store"
      "https://mirror.nju.edu.cn/nix-channels/store"
      "https://cache.nixos.org"
      "https://nix-community.cachix.org"
      "https://cache.numtide.com"
    ];
    extra-trusted-public-keys = [
      "nix-community.cachix.org-1:mB9FSh9qf2dCimDSUo8Zy7bkq5CX+/rkCWyvRCYg3Fs="
      "niks3.numtide.com-1:DTx8wZduET09hRmMtKdQDxNNthLQETkc/yaX7M4qK0g="
    ];
  };

  trustedUsers =
    lib: user: adminGroup:
    lib.optional user.trusted user.name ++ [ "root" ] ++ [ adminGroup ];

  # Common module settings
  commonModule = { hostContext, ... }: {
    # Disable legacy channels, force Flakes
    nix.channel.enable = false;

    # Auto optimize Store
    nix.optimise.automatic = true;

    # The encrypted payload is a nix.conf fragment, included only at runtime.
    age.secrets.github-nix-token = {
      file = ../../secrets/github-nix-token.age;
      owner = hostContext.user.name;
      mode = "0400";
    };
  };
in
{
  flake.modules.nixos."core/nix" =
    {
      config,
      hostContext,
      lib,
      pkgs,
      ...
    }:
    {
      imports = [ commonModule ];

      nix.settings = commonSettings // {
        # --- Experimental Features ---
        experimental-features = [
          "nix-command"
          "flakes"
          "auto-allocate-uids"
          "cgroups"
        ];
        auto-allocate-uids = true;
        use-cgroups = true;
        # --- Trusted Users ---
        trusted-users = trustedUsers lib hostContext.user "@wheel";
      };

      systemd.services.nh-clean = {
        description = "Clean Nix generations while retaining the booted system";
        startAt = "weekly";
        path = [
          pkgs.nh
          config.nix.package
        ];
        serviceConfig.Type = "oneshot";
        script = ''
          set -euo pipefail

          keep=3
          # A long-running system can outlive both the age and generation limits.
          if [[ -e /run/booted-system ]]; then
              rank=0
              while read -r generation; do
                  rank=$((rank + 1))
                  if [[ "$generation" -ef /run/booted-system ]]; then
                      if ((rank > keep)); then keep=$rank; fi
                      break
                  fi
              done < <(printf '%s\n' /nix/var/nix/profiles/system-*-link | sort -Vr)
          fi

          exec nh clean all --keep "$keep" --keep-since 14d --no-gcroots --no-direnv
        '';
      };
      systemd.timers.nh-clean.timerConfig.Persistent = true;

      systemd.slices."nix-daemon".sliceConfig = {
        ManagedOOMMemoryPressure = "kill";
        ManagedOOMMemoryPressureLimit = "80%";
      };

      systemd.services."nix-daemon" = {
        serviceConfig = {
          Slice = "nix-daemon.slice";
          Delegate = "yes";
          OOMScoreAdjust = 1000;
        };
      };

    };

  flake.modules.darwin."core/nix" =
    { hostContext, lib, ... }:
    {
      imports = [ commonModule ];

      nix.settings = commonSettings // {
        # --- Experimental Features ---
        experimental-features = [
          "nix-command"
          "flakes"
        ];
        # --- Trusted Users ---
        trusted-users = trustedUsers lib hostContext.user "@admin";
      };

    };

  flake.modules.home."core/nix" =
    { osConfig, ... }:
    {
      nix.extraOptions = ''
        !include ${osConfig.age.secrets.github-nix-token.path}
      '';
    };
}
