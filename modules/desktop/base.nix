{
  flake.modules.nixos."desktop/base" =
    {
      pkgs,
      ...
    }:
    {
      environment.systemPackages = with pkgs; [
        libinput
        wayland-utils
        wl-clipboard
        pavucontrol
        xlsclients
        libnotify # for notify-send command in path
        papirus-icon-theme

        # GPU related
        libva-utils # vainfo
        vulkan-tools # vulkaninfo
      ];

      # Let prebuilt Wayland clients resolve the common compositor/display
      # stack through nix-ld instead of requiring an FHS environment.
      programs.nix-ld.libraries = with pkgs; [
        libGL
        vulkan-loader
        wayland
        libxkbcommon
        libdrm
        mesa
        libinput
        libx11
        libxcursor
        libxi
        libxrandr
      ];

      # Enable Wayland for electron apps packaged by Nix
      environment.sessionVariables.NIXOS_OZONE_WL = "1";

      # Common desktop services and settings
      services.dbus.implementation = "broker";
      services.upower.enable = true;
      services.printing.enable = true;
      services.gnome.gnome-keyring.enable = true;
      programs.dconf.enable = true;

      # Keyboard layout
      services.xserver.xkb = {
        layout = "us";
        variant = "";
      };

      # improve desktop responsiveness when updating the system
      nix.daemonCPUSchedPolicy = "idle";

      # XDG desktop portal
      xdg.portal = {
        enable = true;
        xdgOpenUsePortal = true;
      };
    };

  flake.modules.homeNixOS."desktop/base" =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    {
      home.packages = with pkgs; [
        xdg-utils # provides cli tools such as `xdg-mime` `xdg-open`
        xdg-user-dirs
      ];

      # XDG base directory env vars are set in core/xdg
      xdg.userDirs = {
        enable = true;
        createDirectories = true;
        setSessionVariables = true;
        extraConfig = {
          SCREENSHOTS = "${config.xdg.userDirs.pictures}/Screenshots";
        };
      };

      # GTK / dconf defaults for non-GNOME/Plasma desktops
      dconf.settings = {
        "org/gnome/desktop/interface" = {
          icon-theme = lib.mkDefault "Adwaita";
        };
      };
    };
}
