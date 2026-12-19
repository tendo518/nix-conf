# Network and service topology

This describes the repository configuration. Deployment status, route
approvals, DNS and access policies must be checked on the relevant systems.

## Machines and SSH

The five [host declarations](../hosts) select their operating system, user
and modules. [SSH client settings](../modules/network/ssh/client.nix) include
the agenix-managed `~/.ssh/ssh-hosts.conf`. Edit `secrets/ssh-hosts.age` to
change aliases. Fish suggests `<host>.tailnet` from the live Tailscale peer
list. A completion alone does not guarantee that an SSH entry exists.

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
update a running machine. Reinstallation is a separate manual operation.

## Sardine reinstallation

For the first switch, keep a working administrator session open. Check a
fresh `tendo` login and normal sudo access before deploying the new SSH
policy. Use the regular switch recipe for this change. Verify a second
connection after activation with SSH multiplexing disabled.

```bash
ssh -o ControlPath=none -t tendo@server-lab-sardine.tailnet 'sudo -l'
```

Look for the passwordless `setsid` rule from the [server module](../modules/hosts/server-lab-sardine/system.nix).
The installed OS denies root SSH. The rule matches the kexec command in
nixos-anywhere 1.14.0. The script is writable by the administrator, so
protect this login as a root credential. Other sudo commands keep their
normal password policy.

**Reinstallation wipes the configured disks.** Verify the target machine,
disk layout and backups first. The installer loses Tailscale after kexec.
Use a LAN address that stays reachable and have independent console access.

For the same trusted Sardine machine, use `nixos-anywhere` manually from
the dev shell with `--flake .#server-lab-sardine` and
`--target-host tendo@<lan-address>`. It connects as root to the temporary
installer after kexec. Verify the host key against the recipient in
[secrets.nix](../secrets/secrets.nix) before using
[`--copy-host-keys`](https://nix-community.github.io/nixos-anywhere/reference.html)
to preserve the host identity needed by agenix.

For a fresh live installer with root SSH, use `--target-host root@<ip>`.
Provision the intended host identity separately when
replacing hardware or recovering from compromise. See the
[key migration plan](key-management.md).

## Lab routing

The [router module](../modules/hosts/server-lab-sardine/router.nix) defines
the LAN, NAT, DHCP, DNS and advertised Tailscale routes. Compare its
`--advertise-routes` with the approved routes in Tailscale. The other hosts
accept routes as clients.

[Peace](../modules/hosts/desktop-lab-peace/default.nix) gives the main routing
table priority for directly reachable lab networks. Check `ip rule` and
`ip route get <destination>` when troubleshooting overlapping routes.

## Server services

[Caddy](../modules/hosts/server-lab-sardine/selfhost/caddy.nix) fronts the
dashboard. Its links connect directly to the individual services. Check the
[service modules](../modules/hosts/server-lab-sardine/selfhost) for listening
ports and per-interface firewall rules. Reachability also depends on routing
and access policies.

[Garage](../modules/hosts/server-lab-sardine/selfhost/garage.nix) keeps RPC
on loopback. The service and the NixOS CLI wrapper read
`GARAGE_RPC_SECRET` and `GARAGE_ADMIN_TOKEN` from the root-only
`/run/agenix/garage-env`. Use `sudo garage status` on the host. Use
`just edit-secret secrets/garage-env.age` to edit the two environment
assignments for the operator and Sardine. Plan token rotation with API clients.

[Magpie](../modules/hosts/server-lab-sardine/selfhost/magpie.nix) stores
gateway state in `/var/lib/magpie`. Its optional root-only `web-key.env` sets
`MAGPIE_WEB_KEY` for the console. Without it the console key changes on restart.
