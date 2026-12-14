{
  flake.modules.nixos."desktop/niri" =
    {
      pkgs,
      hostContext,
      ...
    }:
    {
      services.displayManager.sessionPackages = [ pkgs.niri ];

      xdg.portal = {
        # Portal configuration files are replaced as a whole, so keep niri's
        # packaged defaults here and only add the Luciole FileChooser.
        config.niri = {
          default = [
            "gnome"
            "gtk"
          ];
          "org.freedesktop.impl.portal.Access" = [ "gtk" ];
          "org.freedesktop.impl.portal.FileChooser" = [
            "luciole"
            "gtk"
          ];
          "org.freedesktop.impl.portal.Notification" = [ "gtk" ];
          "org.freedesktop.impl.portal.Secret" = [ "gnome-keyring" ];
        };
        extraPortals = with pkgs; [
          luciole
          xdg-desktop-portal-gnome
          xdg-desktop-portal-gtk
        ];
      };

      security.pam.services.swaylock = { };

      services.gvfs.enable = true;

      environment.systemPackages = with pkgs; [
        niri
        noctalia
        brightnessctl
        playerctl
        ghostty
        zathura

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

      # niri is NixOS-only, set home-manager options directly instead of a homeManager module
      home-manager.users.${hostContext.user.name} = {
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
    };
}
