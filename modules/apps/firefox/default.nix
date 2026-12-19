{
  flake.modules.home."apps/firefox" =
    {
      lib,
      pkgs,
      ...
    }:
    let
      # macOS 27+ only lets Mozilla-signed Firefox builds use the traditional
      # data directory.
      # Upstream: nixpkgs#559515, nixpkgs#556611, home-manager#9852.
      isDarwin = pkgs.stdenv.hostPlatform.isDarwin;
      darwinDataDir = "Library/Application Support/Firefox";
      firefoxApp = "Applications/Home Manager Apps/Firefox.app";
    in
    {
      programs.firefox = {
        enable = true;
        # wrapFirefox execs ".firefox-old", which LaunchServices does not
        # identify as the bundle executable. On macOS every external URL then
        # starts another wrapper instead of reaching the running instance.
        # Use Mozilla's signed bundle unwrapped and set its data directory
        # at Firefox's traditional location instead.
        package = lib.mkIf isDarwin null;
        configPath = lib.mkIf isDarwin darwinDataDir;

        profiles.default = {
          id = 0;
          name = "default";
          path = "default";
          isDefault = true;

          settings = {
            # UI & Display
            "ui.key.menuAccessKeyFocuses" = false;
            "browser.aboutConfig.showWarning" = false;
            "browser.display.auto_quality_min_font_size" = 0;
            "browser.quitShortcut.disabled" = true;
            "general.autoScroll" = true;
            "sidebar.verticalTabs" = true;
            "toolkit.tabbox.switchByScrolling" = true;
            "toolkit.legacyUserProfileCustomizations.stylesheets" = true;

            # Browser Behavior
            "browser.tabs.insertAfterCurrent" = true;
            "browser.sessionstore.restore_pinned_tabs_on_demand" = true;
            "browser.urlbar.decodeURLsOnCopy" = true;
            "findbar.highlightAll" = true;

            # URL Bar Suggestions
            "browser.search.suggest.enabled" = false;
            "browser.urlbar.quicksuggest.enabled" = false;
            "browser.urlbar.suggest.quickactions" = false;
            "browser.urlbar.suggest.addons" = false;
            "browser.urlbar.suggest.clipboard" = false;
            "browser.urlbar.suggest.engines" = false;
            "browser.urlbar.suggest.remotetab" = false;
            "browser.urlbar.suggest.weather" = false;
            "browser.urlbar.suggest.yelp" = false;
            "browser.urlbar.suggest.topsites" = false;
            "browser.urlbar.suggest.trending" = false;
            "browser.urlbar.resultMenu.keyboardAccessible" = false;
            "browser.urlbar.autoFill.adaptiveHistory.enabled" = true;

            # Privacy & Security
            "browser.contentblocking.category" = "strict";
            "privacy.userContext.enabled" = true;
            "privacy.userContext.ui.enabled" = true;
            "privacy.spoof_english" = 2;
            "privacy.donottrackheader.enabled" = false;
            "privacy.trackingprotection.enabled" = true;
            "security.ssl.require_safe_negotiation" = true;
            "security.ssl.treat_unsafe_negotiation_as_broken" = true;
            "security.mixed_content.block_active_content" = true;
            "security.mixed_content.block_display_content" = true;
            "dom.security.https_only_mode_send_http_background_request" = false;

            # Accessibility
            "accessibility.typeaheadfind" = false;

            # Performance & Caching
            "browser.cache.disk.enable" = false;
            "browser.cache.memory.enable" = true;

            # Media
            "media.autoplay.default" = 5;
            "media.autoplay.blocking_policy" = 2;
            "media.peerconnection.enabled" = false;
            "media.webspeech.recognition.enable" = false;
            "media.webspeech.synth.enabled" = false;

            # Network
            "network.IDN_show_punycode" = true;
            "network.http.referer.XOriginTrimmingPolicy" = 2;
            "network.http.referer.trimmingPolicy" = 1;

            # DOM & Features
            "dom.netinfo.enabled" = false;
            "dom.battery.enabled" = false;
            "dom.vr.enabled" = false;
            "dom.webshare.enabled" = false;

            # Location & Sensors
            "geo.enabled" = false;

            # PDF Viewer
            "pdfjs.enableScripting" = false;

            # Beacon API
            "beacon.enabled" = false;

            # Telemetry & Studies
            "app.normandy.enabled" = false;
            "app.normandy.api_url" = "";
            "app.normandy.user_id" = "";
            "app.shield.optoutstudies.enabled" = false;
            "toolkit.telemetry.enabled" = false;

            # Extensions
            "extensions.getAddons.showPane" = false;

            # Discovery & UI Tours
            "browser.discovery.enabled" = false;
            "browser.uitour.enabled" = false;
          }
          // lib.optionalAttrs pkgs.stdenv.hostPlatform.isLinux {
            "widget.use-xdg-desktop-portal.file-picker" = 1;
          };

          userChrome = ''
            @import url("chrome/userChrome.css");

            #sidebar-main[sidebar-launcher-expanded],
            #sidebar-container[sidebar-launcher-expanded] {
              width: 210px !important;
              min-width: 210px !important;
              max-width: 210px !important;
            }

            #sidebar-launcher-splitter {
              display: none !important;
            }
          '';
          userContent = ''
            @import url("chrome/userContent.css");
          '';
        };
      };

      home.packages = lib.optionals isDarwin [ pkgs.firefox-bin-unwrapped ];

      home.activation.configureFirefoxMacOS = lib.mkIf isDarwin (
        lib.hm.dag.entryAfter [ "copyApps" ] ''
          run /bin/launchctl setenv MOZ_LEGACY_PROFILES 1

          # macOS 26+ requires user confirmation for default-app changes.
          # Register the bundle here; choose the browser in System Settings
          # (or through Firefox's own default-browser prompt).
          lsregister=/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister
          run "$lsregister" -f "$HOME/${firefoxApp}"
        ''
      );
    };
}
