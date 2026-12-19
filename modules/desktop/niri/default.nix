{
  flake.modules.nixos."desktop/niri" =
    {
      config,
      pkgs,
      lib,
      ...
    }:
    {
      programs.niri = {
        enable = true;
        useNautilus = false;
      };

      # Noctalia Greeter (greetd) — https://docs.noctalia.dev/greeter/
      services.displayManager.noctalia-greeter = {
        enable = true;
        settings.keyboard.layout = config.services.xserver.xkb.layout;
      };

      # Keep the NixOS Niri defaults except for the GTK-only file chooser.
      xdg.portal = {
        config.niri."org.freedesktop.impl.portal.FileChooser" = lib.mkForce [
          "luciole"
          "gtk"
        ];
        extraPortals = [ pkgs.luciole ];
      };

      services.gvfs.enable = true;

      environment.systemPackages = with pkgs; [
        noctalia
        brightnessctl
        playerctl

        # niri Important Software recommendations
        xwayland-satellite # X11 app support
        adwaita-icon-theme # base icon theme for GTK apps
        swayimg # image viewer
      ];

      # Niri-specific MIME types
      xdg.mime.defaultApplications = {
        "application/pdf" = "org.pwmt.zathura.desktop";
        "application/x-pdf" = "org.pwmt.zathura.desktop";
        "inode/directory" = "dev.noctalia.luciole.desktop";
        "image/png" = "swayimg.desktop";
        "image/jpeg" = "swayimg.desktop";
        "image/webp" = "swayimg.desktop";
        "image/gif" = "swayimg.desktop";
        "image/svg+xml" = "swayimg.desktop";
        "image/bmp" = "swayimg.desktop";
        "image/tiff" = "swayimg.desktop";
      };
    };

  flake.modules.homeNixOS."desktop/niri" = {
    dconf.settings."org/gnome/desktop/interface".icon-theme = "Papirus-Dark";
    xdg.configFile."niri/config.kdl".source = ./config.kdl;

    # Noctalia's polkit agent replaces polkit_gnome.
    xdg.configFile."noctalia/polkit.toml".text = ''
      [shell]
      polkit_agent = true
    '';

    # niri sessions are systemd-managed, so the fcitx5 package's XDG
    # autostart entry becomes app-org.fcitx.Fcitx5@autostart.service in
    # addition to home-manager's fcitx5-daemon.service and the two race for
    # the DBus name ("Is there another fcitx already running?"). A
    # user-level autostart entry with the same name and Hidden=true
    # shadows the packaged one, leaving a single starter.
    xdg.configFile."autostart/org.fcitx.Fcitx5.desktop".text = ''
      [Desktop Entry]
      Type=Application
      Name=Fcitx 5
      Hidden=true
    '';
  };
}
