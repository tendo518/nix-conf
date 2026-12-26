# Agent configuration

Nix installs the agents and sets their base preferences. The
`agents/llm-router` module points them at the upstream LLM router and
refreshes the model list from that router; no locally running gateway is
required.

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
Fix the file and rerun activation. Model choices and routing come from the
upstream LLM router; see below.

Nix owns the whole Pi `open-tui.json` and the macOS DeepSeek Harness home
`~/.dsh/cordis.patch.yml` for the PTY workaround. DeepSeek Harness profile
provider settings are merged by the LLM router sync below. Claude Desktop is
package-only. See above for the Pi and OMP models files and the Codex profile
files that the LLM router module merges.

## Upstream LLM router

`modules/agents/llm-router.nix` configures the LLM router at
`http://100.81.243.74:3425` (the Tailscale address of server-lab-sardine) as
the agents' provider. Its gateway key is the
`llm-router-api-key` agenix secret. The router's own model list is the
source of truth for the model IDs and their limits, inputs and reasoning
levels.

`llm-router-models` fetches that list hourly (a systemd user timer on NixOS,
a launchd agent on macOS). A switch only installs the command and the timer;
it does not run the update. It merges only the
parts it owns into the existing files, in the same fields the old Magpie
integration used for its own provider:

- Pi: `providers.llm-router` in `~/.pi/agent/models.json`, plus
  `defaultProvider`/`defaultModel` in `settings.json` while the default is
  its own (a valid picked model is kept). The old `magpie` provider is removed
  and a default still pointing at it is moved to `llm-router`.
- OMP: `providers.llm-router` in `~/.omp/agent/models.yml`, plus
  `modelRoles.default` while the default is its own (a valid picked model is
  kept). The old `magpie` provider and roles naming it are removed/moved.
  Models with no known context window or output limit omit those fields,
  because OMP rejects non-positive values. A reply limit greater than the
  context window is clamped to the window, as Magpie does.
- Claude Code: `env`, `model` and `modelPicker` in `~/.claude/settings.json`.
  Rows of its model picker end in "via llm-router"; other rows are kept.
- Codex: its own profile files `~/.config/codex/llm-router.config.toml` and
  `llm-router-models.json`, chosen with `codex -p llm-router` or the `codex-llm` wrapper. `config.toml` is not
  modified. The profile's provider and model catalog are rewritten as the
  router's list changes. The profile sets `service_tier = "default"` so a
  top-level `fast` setting is not warned about for router models, which do
  not advertise that tier. It also disables ChatGPT Apps (`features.apps =
  false`) so `codex-llm` does not stall on the host-owned `codex_apps` MCP
  server, which has a fixed 30 second startup timeout and rejects a
  transport-less `[mcp_servers.codex_apps]` override.
- DeepSeek Harness: `llm-pi-ai`'s `providers.llm-router` and the `agent-default-model`
  entry in every `~/.dsh/profiles/<name>/cordis.patch.yml`. The key is written as
  `LLM_ROUTER_GATEWAY_KEY` in `~/.dsh/.env` and `~/.dsh/.credentials.yaml`;
  the old `magpie` provider and key entries are removed.

Run `llm-router-models` by hand to refresh immediately. The default model
is the first model the router returns unless the current default is still in
the list. A temporary fetch failure leaves the last saved model list and all
configs as they are.
