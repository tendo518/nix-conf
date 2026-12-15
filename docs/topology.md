# Network and service topology

This describes the repository configuration. Deployment status, route
approvals, DNS and access policies must be checked on the relevant systems.

## Machines and SSH

The five [host declarations](../hosts) select their operating system, user
and modules. [SSH client settings](../modules/network/ssh-client.nix) include
the agenix-managed `~/.ssh/ssh-hosts.conf`. Edit `secrets/ssh-hosts.age` to
change aliases. Fish suggests `<host>.tailnet` from the live Tailscale peer
list. A completion alone does not guarantee that an SSH entry exists.

| Host | System | Configured user |
|---|---|---|
| desktop-home-saki | NixOS | tendo |
| desktop-lab-peace | NixOS | pengwy |
| laptop-solar-chiyoko | NixOS | tendo |
| laptop-solar-modoka | macOS | tendo |
| server-lab-sardine | NixOS | tendo |

## Enrollment and deployment

Check `tailscale status` first. Keep `/var/lib/tailscale` persistent on NixOS
so the device identity survives rebuilds and reboots.

- On a fresh NixOS installation, run `sudo tailscale up` and open the login
  URL. [tailscaled-set](../modules/network/tailscale.nix) applies the operator,
  DNS and route settings after login. Check `journalctl -u tailscaled-set -b`.
- On macOS, sign in from the menu bar app. For a new profile, run
  `tailscale set --accept-routes --accept-dns=false` to use the lab routes
  and retain local DNS.
- Enroll the subnet router from the LAN or console. Verify route approvals,
  tailnet access rules and node key expiry before relying on remote access.

Use `just remote-switch-nixos <host>` or `just remote-boot-nixos <host>` to
update a running machine. The install recipes wipe disks. The installer loses
the tailnet connection after kexec, so reinstallation needs independent access.

## Lab routing

[server-lab-sardine](../modules/hosts/server-lab-sardine/router.nix) is the
lab router and service host. systemd-networkd assigns interface names by MAC.
The lab uplink `wan0` uses DHCP. The downstream `lan0` provides DHCP and DNS
on `192.168.11.1`. The router uses IPv4 NAT and advertises
`fd00:11:22:33::/64` on the LAN with NAT66 to the campus IPv6 address.

Sardine advertises four Tailscale routes and disables route acceptance.
The other hosts are clients.

| Prefix | Destination |
|---|---|
| `192.168.11.0/24` | Downstream LAN |
| `10.16.0.0/17` | Main lab network |
| `172.18.36.0/23` | Lab NAS subnet |
| `172.18.34.0/23` | Other lab subnet |

[desktop-lab-peace](../modules/hosts/desktop-lab-peace/default.nix) sends
traffic for the last three prefixes through the main routing table at priority
2500. This keeps directly reachable lab traffic off the Tailscale detour.

## Server services

[Caddy](../modules/hosts/server-lab-sardine/selfhost/caddy.nix) forwards HTTP
on port 80 to the Homepage dashboard at `127.0.0.1:8082`. The dashboard links
to service ports directly. The following table lists the server's configured
firewall openings. Reachability also depends on routing and access policies.

| Service | TCP | UDP | Interfaces |
|---|---|---|---|
| SSH | 22 | | All |
| Tailscale | | 41641 | All |
| DNS and DHCP | 53 | 53, 67 | lan0 |
| Caddy / Homepage | 80 | | lan0, tailscale0 |
| Gitea | 3000 | | lan0, tailscale0 |
| Garage S3, web, admin | 3900, 3902, 3903 | | lan0, tailscale0 |
| Cockpit | 9090 | | lan0, tailscale0 |
| Netdata | 19999 | | lan0, tailscale0 |
| Magpie gateway and console | 3425, 3430 | | wan0, lan0, tailscale0 |

[Garage](../modules/hosts/server-lab-sardine/selfhost/garage.nix) keeps RPC
on loopback port 3901. The service and the NixOS CLI wrapper read
`GARAGE_RPC_SECRET` and `GARAGE_ADMIN_TOKEN` from the root-only
`/run/agenix/garage-env`. Use `sudo garage status` on the host. Use
`just edit-secret secrets/garage-env.age` to edit the two environment
assignments for the operator and Sardine. Plan token rotation with API clients.

[Magpie](../modules/hosts/server-lab-sardine/selfhost/magpie.nix) stores
gateway state in `/var/lib/magpie`. Its optional root-only `web-key.env` sets
`MAGPIE_WEB_KEY` for the console. Without it the console key changes on restart.
