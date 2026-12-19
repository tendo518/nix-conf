{
  flake.modules.nixos."network/discovery" = {
    services.avahi = {
      enable = true;
      openFirewall = true;
      nssmdns4 = true;
      settings.publish = {
        "disable-publishing" = false;
        "publish-domain" = true;
        "disable-user-service-publishing" = false;
        "publish-addresses" = true;
      };
    };

    # DNS configuration - this works fine with avahi
    services.resolved = {
      enable = true;
      settings = {
        Resolve = {
          MulticastDNS = true;
          LLMNR = "true";
        };
      };
    };
  };
}
