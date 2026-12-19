# Agent configuration

Nix installs the agents and sets their base preferences. Magpie manages
credentials, endpoints, model catalogs and routing.

Home Manager merges the declared preferences into four writable files.

| Agent | File |
|---|---|
| Codex | `~/.config/codex/config.toml` |
| Claude Code | `~/.claude/settings.json` |
| Pi | `~/.pi/agent/settings.json` |
| OMP | `~/.omp/agent/config.yml` |

OMP uses `always-ask` so writes and command execution require approval by
default. Removing the setting would keep old values on existing machines and
allow automatic approval on new ones.

Before switching from a generation that overwrites settings, keep a private
backup of these files and `~/.config/codex/codex-*.config.toml` outside
the repository. Rolling back runs the old activation script, which can
overwrite the files and delete those profiles. Restore the backup
after rollback if needed.

Declared values win on conflicts, including lists. Other keys survive updates.
Removing a declaration leaves its last value in the file. Delete that key
locally if it should disappear. Activation creates missing files with mode
`0600`. A parse failure stops activation and leaves the affected file intact.
Fix the file and rerun activation. Use Magpie to select a provider on a new
machine or to change routing.

Nix leaves Pi `models.json`, OMP `models.yml`, Codex profiles and model catalogs,
and DeepSeek Harness profile settings to their respective tools. Nix owns the
whole Pi `open-tui.json` and the macOS DeepSeek Harness `~/.dsh/cordis.patch.yml`
for the PTY workaround. Claude Desktop is package-only.
