{
  flake.modules.home."apps/firefox/policies" = {
    programs.firefox.policies = {
      # Privacy & Security
      DisableTelemetry = true;
      DisableFirefoxStudies = true;
      DisableFeedbackCommands = true;
      EnableTrackingProtection = {
        Value = true;
        Cryptomining = true;
        Fingerprinting = true;
        EmailTracking = true;
      };
      HttpsOnlyMode = "enabled";
      Cookies = {
        Behavior = "limit-foreign";
        BehaviorPrivateBrowsing = "limit-foreign";
      };
      Permissions = {
        Camera.BlockNewRequests = true;
        Microphone.BlockNewRequests = true;
        Location.BlockNewRequests = true;
      };
      Proxy.UseProxyForDNS = false;
      PopupBlocking.Default = true;
      SanitizeOnShutdown = {
        Cache = true;
        Downloads = false;
        FormData = false;
        History = false;
      };

      # Updates & Experiments
      DisableAppUpdate = true;
      GenerativeAI = {
        Enabled = false;
      };

      # UI & Behavior
      DisplayBookmarksToolbar = false;
      DontCheckDefaultBrowser = true;
      ShowHomeButton = false;
      Homepage.StartPage = "previous-session";
      NewTabPage = false;
      NoDefaultBookmarks = true;
      UseSystemPrintDialog = true;
      NetworkPrediction = false;
      SearchSuggestEnabled = false;
      TranslateEnabled = false;

      # User Messaging (disable annoyances)
      UserMessaging = {
        WhatsNew = false;
        ExtensionRecommendations = false;
        FeatureRecommendations = false;
        UrlbarInterventions = false;
        SkipOnboarding = true;
        MoreFromMozilla = false;
        FirefoxLabs = false;
      };

      # Passwords & Logins
      OfferToSaveLogins = false;
      PasswordManagerEnabled = false;

      # Firefox Home
      FirefoxHome = {
        Locked = true;
        Search = true;
        TopSites = false;
        SponsoredTopSites = false;
        Highlights = false;
        Snippets = false;
        Stories = false;
        SponsoredStories = false;
      };

      # Firefox Suggest
      FirefoxSuggest = {
        WebSuggestions = false;
        SponsoredSuggestions = false;
        ImproveSuggest = false;
        Locked = true;
      };
    };
  };
}
