{
  flake.modules.home."apps/firefox/gwfox" =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    let
      isDarwin = pkgs.stdenv.hostPlatform.isDarwin;
      themeDir = if isDarwin then "gwfox-t" else "gwfox";
      styles = "${pkgs.${themeDir}}/share/${themeDir}";
      profileChrome = "${config.programs.firefox.profilesPath}/${config.programs.firefox.profiles.default.path}/chrome";
    in
    {
      home.file = {
        "${profileChrome}/gwfox/userChrome.css".source = "${styles}/userChrome.css";
        "${profileChrome}/gwfox/userContent.css".source = "${styles}/userContent.css";
      };

      programs.firefox.profiles.default = {
        userChrome = lib.mkBefore ''
          @import url("gwfox/userChrome.css");
        '';
        userContent = lib.mkBefore ''
          @import url("gwfox/userContent.css");
        '';

        settings = {
          "svg.context-properties.content.enabled" = true;
          "browser.newtabpage.activity-stream.nova.enabled" = true;
          "browser.nova.enabled" = true;
        }
        // lib.optionalAttrs isDarwin {
          "widget.macos.native-context-menus" = false;
          # Keep the sidebar visible while it is collapsed.
          "gwt.sidebar" = true;
        }
        // lib.optionalAttrs (!isDarwin) {
          "widget.gtk.rounded-bottom-corners.enabled" = true;
          "gwfox.icons" = true;
        };
      };
    };
}
