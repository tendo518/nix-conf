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
a launchd agent on macOS). A switch installs the command and timer. Each run
uses one list of model IDs and asks Magpie to generate the agent files.

- Claude Code, OpenCode and DeepSeek Harness use the router's
  `/v1/magpie/agent-config` endpoint. Each request includes the installed
  agent version. Only the selected file and routing fields are merged.
- Pi, OMP and Codex share a temporary HOME for the local `pkgs.magpie-cli`.
  The CLI registers the remote router once, reading its key from stdin.
  Pi and OMP require the local commands. Codex also uses the CLI so Magpie
  can edit a copy of the profile and resolve its reasoning effort. The sync
  removes the temporary provider prefix and filters out unrelated models.

Magpie supplies the model metadata and compatibility settings. The sync
keeps the following local choices and migration rules.

- Pi uses `providers.llm-router` in `~/.pi/agent/models.json`. The sync moves
  the old `magpie` default to `llm-router` and preserves other providers'
  `defaultProvider` and `defaultModel` in `settings.json`.
- OMP uses `providers.llm-router` in `~/.omp/agent/models.yml`. The sync
  updates the router's `modelRoles.default` in `config.yml` and migrates
  roles still pointing at the old `magpie` provider.
- The `agents/opencode` module installs the OpenCode CLI. The sync merges
  `providers.llm-router` into `~/.config/opencode/opencode.json` and keeps a
  valid model selection, including its variant. It reads OpenCode 2 model
  records from Magpie's `/v1/models?format=opencode2` when the generated
  provider relies on a plugin. This keeps the catalog in the JSON file
  without installing the generated JavaScript. OpenCode reads the gateway
  key from the agenix secret via a `{file:...}` reference.
- Claude Code receives `env`, `model`, `modelPicker` and `modelSettings` in
  `~/.claude/settings.json`. Rows Magpie generates end in "via magpie" and
  are replaced each sync. Other rows are kept.
- Codex uses its own profile files `~/.config/codex/llm-router.config.toml` and
  `llm-router-models.json`, chosen with `codex -p llm-router` or the
  `codex-llm` wrapper. The sync leaves `config.toml` untouched and restores
  the router's provider name, key, base URL and catalog path in the profile.
  The profile sets `service_tier = "default"` to avoid warnings when the
  base config requests `fast` and router models lack that tier.
  It also disables ChatGPT Apps (`features.apps =
  false`) so `codex-llm` does not stall on the host-owned `codex_apps` MCP
  server, which has a fixed 30 second startup timeout and rejects a
  transport-less `[mcp_servers.codex_apps]` override. The profile's
  `model_reasoning_effort` comes from the base `config.toml` effort and
  Magpie maps it to the nearest level the router model supports. When unset,
  Codex's medium/high/first fallback applies, as in Magpie's `ModelDefault`.
- DeepSeek Harness uses `llm-pi-ai`'s `providers.llm-router` and the `agent-default-model`
  entry in each `~/.dsh/profiles/<name>/cordis.patch.yml`. The sync fills
  missing entries from Magpie's patch and leaves other plugins alone.
  It stores `LLM_ROUTER_GATEWAY_KEY` in `~/.dsh/.env` and updates
  `~/.dsh/.credentials.yaml` if present. It removes old Magpie credentials.

Run `llm-router-models` by hand to refresh immediately. The sync keeps a
valid current model, then tries `preferredModel`, then the first router
model. An empty or unavailable model list leaves all files untouched. If
one agent fails, the others still run and the command exits with an error.

### Adding another agent Magpie supports

1. Add the local destination paths to `_llm_router.nix`. For version-dependent
   endpoint output, add the installed version to `agentVersions`.
2. Register one function taking `ctx` with `@agent_sync("<agent>")` in
   `_llm_router_models.py`. Use `ctx.pick(current)` to choose a model.
   Check `magpie agent config --help` for endpoint support.
   - For an endpoint agent, read the file with
     `ctx.magpie.remote_file(agent, filename, model=chosen)`. See `sync_claude`.
   - For a local command, `ctx.magpie.local(agent, chosen)` returns the
     temporary HOME containing its output. See `sync_pi` for provider
     merging and `sync_codex` for seeding a config.
3. Merge only the routing fields into `ctx.path(...)`. Keep Magpie's model
   records intact. Add a representative response or CLI file to
   `_llm_router_models_test.py` and verify that user settings survive two
   consecutive runs. The registry runs every adapter automatically.
