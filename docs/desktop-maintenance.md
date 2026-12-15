# Desktop maintenance

## Versioned Documents backups

Saki, Peace and Chiyoko have a daily Home Manager timer. It skips the job
until both files below are nonempty. Only the XDG Documents directory is
included. The job never initializes a repository or prunes snapshots.

Choose a private repository on another device, outside Documents. For a
mounted NAS, verify the mount before initialization. Use a separate repository
per machine. Keep an independent copy of the password in a password manager.
Losing the only password can make every snapshot unrecoverable.

Run these commands in Bash as the desktop user after activating Home Manager.
Use your actual repository location. For an existing repository use its
password and skip `init`.

```bash
umask 077
dir="${XDG_CONFIG_HOME:-$HOME/.config}/restic/documents"
mkdir -p "$dir"
# Write the repository path or SFTP URL on one line, then the password in a separate file.
"$EDITOR" "$dir/repository"
"$EDITOR" "$dir/password"
chmod 600 "$dir/repository" "$dir/password"
restic-documents init
systemctl --user start restic-backups-documents.service
restic-documents snapshots
```

Verify a restore into a new temporary directory before relying on the backup.

```bash
target=$(mktemp -d)
restic-documents restore "latest:$(xdg-user-dir DOCUMENTS)" --target "$target"
printf '%s\n' "$target"
```

Inspect failures with `journalctl --user -u restic-backups-documents`. To pause
future backups, move the repository file aside. Preserve the password.
Monitor repository usage because snapshots are retained indefinitely.

## System generations and disk checks

Weekly NixOS cleanup and `just clean` retain at least three generations and
all generations from the last 14 days. On NixOS the count expands to include
the booted generation if still present. The boot menu has its own limit of
10 entries. Preview without deleting anything using
`bash scripts/clean.sh --dry --no-gc`.
Check that the last known working generation is still listed before cleanup,
especially after many switches without rebooting.

Monthly Btrfs scrubs cover the root filesystem on all three desktops and the
separate data disk on Peace. Inspect results with `sudo btrfs scrub status /`
or `sudo btrfs scrub status /mnt/data` on Peace. Desktop notifications for
failed checks require a running user session.
