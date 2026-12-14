{
  flake.modules.nixos."hosts/laptop-solar-chiyoko/system" =
    {
      config,
      pkgs,
      lib,
      ...
    }:
    {
      nix.settings = {
        cores = 4;
        max-jobs = 2;
      };

      # Noctalia Greeter (greetd) — https://docs.noctalia.dev/greeter/
      # Only one display manager can be active, so disable SDDM from desktop/base.
      services.displayManager.noctalia-greeter = {
        enable = true;
        settings.keyboard.layout = "us";
      };
      services.displayManager.sddm.enable = lib.mkForce false;

      # Synaptics Prometheus fingerprint reader (USB 06cb:00fc, supported by
      # libfprint). enablePam would add fingerprint auth to every PAM service
      # (including sudo/sshd), so keep it off and opt in per client; see
      # https://github.com/NixOS/nixpkgs/issues/442117.
      services.fprintd = {
        enable = true;
        enablePam = false;
      };
      # Opt in sudo explicitly; its prompt can be triggered by a background
      # process, which is why enablePam stays off (see above). PAM is
      # serialised, so place fprintd after pam_unix: a typed password returns
      # immediately, while an empty submit falls through to the fingerprint
      # reader. Keep fprintd off `login` too: the noctalia lock screen
      # authenticates through it and would otherwise wait for a finger.
      security.pam.services.sudo = {
        fprintAuth = true;
        rules.auth.fprintd = {
          order = config.security.pam.services.sudo.rules.auth.unix.order + 100;
          settings = {
            max-tries = 1;
            timeout = 10;
          };
        };
      };

      services.power-profiles-daemon.enable = false;
      services.tlp = {
        enable = true;
        pd.enable = true;
        settings = {
          CPU_SCALING_GOVERNOR_ON_AC = "performance";
          # very slow and save no battery time
          # CPU_SCALING_GOVERNOR_ON_BAT = "powersave";
          # PCIE_ASPM_ON_BAT = "powersupersave";
        };
      };

      environment.systemPackages = with pkgs; [
        libcamera
        zathura
        telegram-desktop
        chromium
        llm-agents.herdr-app # desktop GUI, backed by herdr-core
        llm-agents.chatgpt
        dsh-desktop # DSH NEXT desktop client, shares ~/.dsh with the CLI

        darktable
        imagemagick
        moonlight-qt
        ghostty
      ];

    };

  flake.modules.home."hosts/laptop-solar-chiyoko" =
    {
      pkgs,
      lib,
      ...
    }:
    {
      home.packages = [ pkgs.papirus-icon-theme ];

      dconf.settings."org/gnome/desktop/interface".icon-theme = lib.mkForce "Papirus-Dark";
    };
}
