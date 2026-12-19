{
  # Desktop policy. Sardine has separate per-interface rules.
  flake.modules.nixos."network/firewall" =
    let
      highPorts = [
        {
          from = 1024;
          to = 65535;
        }
      ];
    in
    {
      networking.firewall = {
        enable = true;
        allowPing = true;
        allowedTCPPortRanges = highPorts;
        allowedUDPPortRanges = highPorts;
      };
    };
}
