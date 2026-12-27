"""Ask Magpie for agent configs and merge only the router-owned settings."""

from __future__ import annotations

import json
import os
import shlex
import stat
import subprocess
import sys
import tempfile
import tomllib
import urllib.parse
import urllib.request
from dataclasses import dataclass
from functools import cached_property
from http.client import HTTPException
from io import StringIO
from pathlib import Path

import tomlkit
from ruamel.yaml import YAML

TIMEOUT = 30
MAX_BODY = 64 << 20


@dataclass
class Magpie:
    """One router snapshot and one disposable CLI installation per sync."""

    config: dict
    token: str
    home: Path

    def _request(self, url, payload=None):
        request = urllib.request.Request(
            url,
            headers={
                "Accept": "application/json",
                "Authorization": "Bearer " + self.token,
                "User-Agent": "llm-router-models",
            },
        )
        if payload is not None:
            request.add_header("Content-Type", "application/json")
            request.data = json.dumps(payload).encode()
        with urllib.request.urlopen(request, timeout=TIMEOUT) as response:
            body = response.read(MAX_BODY + 1)
        if len(body) > MAX_BODY:
            raise RuntimeError("Magpie response is larger than 64 MiB")
        return json.loads(body)

    def _model_page(self, **params):
        url = self.config["modelsUrl"]
        if params:
            parts = urllib.parse.urlsplit(url)
            query = urllib.parse.parse_qsl(parts.query, keep_blank_values=True)
            query.extend(params.items())
            url = parts._replace(query=urllib.parse.urlencode(query)).geturl()
        return self._request(url)

    @cached_property
    def models(self):
        ids = {}
        after = None
        for _ in range(20):
            page = self._model_page(after_id=after) if after else self._model_page()
            data = page.get("data") if isinstance(page, dict) else None
            if not isinstance(data, list):
                raise TypeError("the router's model list has no data array")
            for entry in data:
                model = entry.get("id") if isinstance(entry, dict) else None
                if isinstance(model, str) and model.strip():
                    ids[model.strip()] = None
            if not page.get("has_more"):
                return list(ids)
            last = page.get("last_id")
            if not last and data and isinstance(data[-1], dict):
                last = data[-1].get("id")
            if not last or last == after:
                raise RuntimeError("the router listed more models without a next page")
            after = last
        raise RuntimeError("the router's model list did not end after 20 pages")

    def model_entries(self, format_name):
        """Fetch the same model records Magpie's generated plugin would load."""
        allowed = set(self.models)
        return {
            row["id"]: row["entry"]
            for row in self._model_page(format=format_name)["models"]
            if row["id"] in allowed
        }

    def remote_file(self, agent, filename, *, model=None, key_env=None):
        """Read a generated file by name. Never write to a server-supplied path."""
        root = self.config["root"]
        payload = {"agent": agent, "gateway": root, "models": self.models}
        if model:
            payload["model"] = model
        if key_env:
            payload["key_env"] = key_env
        else:
            payload["key"] = self.token
        version = self.config.get("agentVersions", {}).get(agent)
        if version:
            payload["version"] = version
        answer = self._request(root.rstrip("/") + "/v1/magpie/agent-config", payload)
        for item in answer.get("files", []):
            if Path(item["path"]).name == filename:
                return item["content"]
        raise RuntimeError(f"Magpie returned no {filename} for {agent}")

    def _run(self, env, *args, stdin=None):
        result = subprocess.run(
            [self.config["magpie"], *args],
            check=False,
            env=env,
            input=stdin,
            text=True,
            capture_output=True,
            timeout=TIMEOUT,
        )
        if result.returncode:
            lines = (result.stderr or result.stdout).strip().splitlines()
            detail = lines[-1] if lines else f"exit {result.returncode}"
            raise RuntimeError(f"local Magpie {args[0]}: {detail}")

    @cached_property
    def _cli_env(self):
        home = self.home
        env = {
            **os.environ,
            "HOME": str(home),
            "XDG_CONFIG_HOME": str(home / ".config"),
            "XDG_CACHE_HOME": str(home / ".cache"),
            "XDG_DATA_HOME": str(home / ".local/share"),
            "XDG_STATE_HOME": str(home / ".local/state"),
            "CODEX_HOME": str(home / ".codex"),
            "DSH_HOME": str(home / ".dsh"),
            "CLAUDE_CONFIG_DIR": str(home / ".claude"),
            "MAGPIE_ADDR": urllib.parse.urlsplit(self.config["root"]).netloc,
            "MAGPIE_NO_ACCOUNTS": "1",
            "MAGPIE_NO_KEYCHAIN": "1",
        }
        self._run(
            env,
            "provider",
            "add",
            "remote-magpie",
            "-",
            "url=" + self.config["root"],
            "id=" + self.config["provider"],
            stdin=self.token + "\n",
        )
        return env

    def local(self, agent, model):
        """Let the CLI edit its own HOME and return that directory."""
        self._run(self._cli_env, agent, self.config["provider"] + "/" + model)
        return self.home

    def router_models(self, entries, field="id", *, allow_bare=False):
        """Undo the temporary remote provider prefix, retaining Magpie's metadata."""
        prefix = self.config["provider"] + "/"
        wanted = set(self.models)
        result = []
        for entry in entries:
            value = entry.get(field) if isinstance(entry, dict) else None
            if not isinstance(value, str) or not (
                allow_bare or value.startswith(prefix)
            ):
                continue
            model = value.removeprefix(prefix)
            if model in wanted:
                result.append({**entry, field: model})
        if not result:
            raise RuntimeError("local Magpie returned no models for the router")
        return result


def read_text(path):
    return path.read_text(encoding="utf-8") if path.exists() else ""


def write_text(path, text):
    """Replace a file atomically, keeping its mode and skipping unchanged files."""
    if path.exists() and read_text(path) == text:
        return
    path.parent.mkdir(parents=True, exist_ok=True)
    mode = stat.S_IMODE(path.stat().st_mode) if path.exists() else 0o600
    with tempfile.TemporaryDirectory(dir=path.parent) as directory:
        tmp = Path(directory) / path.name
        tmp.write_text(text, encoding="utf-8")
        tmp.chmod(mode)
        tmp.replace(path)


def read_json(path):
    text = read_text(path)
    return json.loads(text) if text.strip() else {}


def write_json(path, value):
    write_text(path, json.dumps(value, ensure_ascii=False, indent=2) + "\n")


def read_yaml(path):
    yaml = YAML()
    yaml.preserve_quotes = True
    text = read_text(path)
    return yaml.load(text) if text.strip() else {}


def yaml_text(data):
    output = StringIO()
    YAML().dump(data, output)
    return output.getvalue()


def mapping(data, key):
    if not isinstance(data.get(key), dict):
        data[key] = {}
    return data[key]


def legacy_provider(provider):
    return isinstance(provider, str) and "magpie" in provider.lower()


@dataclass
class SyncContext:
    """Local routing policy shared by the agent merges."""

    config: dict
    magpie: Magpie

    @property
    def provider(self):
        return self.config["provider"]

    def path(self, name):
        return Path(self.config["paths"][name])

    def pick(self, current=None):
        models = self.magpie.models
        if current in models:
            return current
        preferred = self.config.get("preferredModel")
        return preferred if preferred in models else models[0]

    def owns(self, provider):
        return provider == self.provider or legacy_provider(provider)

    def install_provider(self, data, block):
        providers = mapping(data, "providers")
        for name in list(providers):
            if legacy_provider(name):
                del providers[name]
        providers[self.provider] = block


SYNCERS = {}


def agent_sync(name):
    def register(function):
        SYNCERS[name] = function
        return function

    return register


def local_provider(ctx, block):
    """Pi and OMP use the same provider format, apart from authentication."""
    config = ctx.config
    result = dict(block)
    result["models"] = ctx.magpie.router_models(block["models"])
    result["baseUrl"] = config["v1"]
    result["apiKey"] = "!" + shlex.join([config["cat"], config["secretPath"]])
    if "name" in result:
        result["name"] = ctx.provider
    return result


@agent_sync("pi")
def sync_pi(ctx):
    path, settings_path = ctx.path("piModels"), ctx.path("piSettings")
    data, settings = read_json(path), read_json(settings_path)
    default = ctx.pick(settings.get("defaultModel"))
    home = ctx.magpie.local("pi", default)
    generated = read_json(home / ".pi/agent/models.json")
    ctx.install_provider(data, local_provider(ctx, generated["providers"]["magpie"]))
    write_json(path, data)

    provider = settings.get("defaultProvider")
    if provider is None or ctx.owns(provider):
        settings.update(defaultProvider=ctx.provider, defaultModel=default)
        write_json(settings_path, settings)


@agent_sync("omp")
def sync_omp(ctx):
    path, settings_path = ctx.path("ompModels"), ctx.path("ompConfig")
    data, settings = read_yaml(path), read_yaml(settings_path)
    roles = mapping(settings, "modelRoles")
    default = ctx.pick()
    if roles.get("default") is None:
        roles["default"] = ctx.provider + "/" + default
    for role, value in roles.items():
        if not isinstance(value, str):
            continue
        provider, sep, model = value.partition("/")
        if not sep or not ctx.owns(provider):
            continue
        if role != "default" and provider == ctx.provider:
            continue
        chosen = ctx.pick(model.partition(":")[0])
        roles[role] = ctx.provider + "/" + chosen
        if role == "default":
            default = chosen

    home = ctx.magpie.local("omp", default)
    generated = read_yaml(home / ".omp/agent/models.yml")
    block = local_provider(ctx, generated["providers"]["magpie"])
    block["auth"] = "apiKey"  # The CLI assumes an unauthenticated local gateway.
    ctx.install_provider(data, block)
    write_text(path, yaml_text(data))
    write_text(settings_path, yaml_text(settings))


@agent_sync("opencode")
def sync_opencode(ctx):
    path = ctx.path("opencodeSettings")
    settings = read_json(path)
    current = settings.get("model")
    if isinstance(current, dict):
        provider, model = current.get("providerID"), current.get("model")
    else:
        provider, _, choice = (current or "").partition("/")
        model = choice.partition("#")[0]
    default = ctx.pick(model if ctx.owns(provider) else None)
    generated = json.loads(
        ctx.magpie.remote_file("opencode", "opencode.json", model=default)
    )
    block = generated["providers"]["magpie"]
    block["name"] = ctx.config["name"]
    block["settings"]["apiKey"] = "{file:" + ctx.config["secretPath"] + "}"
    # OpenCode 2 can receive the catalog inline or via Magpie's JS plugin.
    # Keep the data in the config without installing remote executable code.
    if "models" not in block:
        block["models"] = ctx.magpie.model_entries("opencode2")
    if default not in block["models"]:
        raise RuntimeError("Magpie's OpenCode catalog is missing the selected model")
    ctx.install_provider(settings, block)
    if not current or (ctx.owns(provider) and model != default):
        settings["model"] = ctx.provider + "/" + default
    elif legacy_provider(provider):
        if isinstance(current, dict):
            current["providerID"] = ctx.provider
        else:
            settings["model"] = ctx.provider + "/" + choice
    write_json(path, settings)


# Retire keys written by earlier syncs when Magpie stops emitting them.
# New keys from the generated env pass through without changing this list.
CLAUDE_ENV_KEYS = (
    "ANTHROPIC_BASE_URL",
    "ANTHROPIC_AUTH_TOKEN",
    "ANTHROPIC_MODEL",
    "ANTHROPIC_DEFAULT_OPUS_MODEL",
    "ANTHROPIC_DEFAULT_SONNET_MODEL",
    "ANTHROPIC_DEFAULT_HAIKU_MODEL",
    "ANTHROPIC_SMALL_FAST_MODEL",
    "CLAUDE_CODE_MODEL_CAPABILITIES",
    "CLAUDE_CODE_MAX_CONTEXT_TOKENS",
    "CLAUDE_CODE_AUTO_COMPACT_WINDOW",
    "CLAUDE_CODE_MAX_OUTPUT_TOKENS",
    "ENABLE_TOOL_SEARCH",
    "CLAUDE_CODE_AUTO_MODE_SERVER",
)


@agent_sync("claude")
def sync_claude(ctx):
    path = ctx.path("claudeSettings")
    settings = read_json(path)
    current = settings.get("model")
    if isinstance(current, str) and current not in ctx.magpie.models:
        current = current.partition("[")[0]  # Claude adds context suffixes like [1m].
    default = ctx.pick(current)
    generated = json.loads(
        ctx.magpie.remote_file("claude", "settings.json", model=default)
    )

    env = mapping(settings, "env")
    generated_env = generated["env"]
    for key in CLAUDE_ENV_KEYS:
        if key not in generated_env:
            env.pop(key, None)
    env.update(generated_env)
    settings["model"] = generated.get("model", default)
    if "modelSettings" in generated:
        mapping(settings, "modelSettings").update(generated["modelSettings"])

    picker = mapping(settings, "modelPicker")
    kept = [
        row
        for row in picker.get("options", [])
        if not isinstance(row, dict)
        or not str(row.get("description", "")).endswith(
            ("via llm-router", "via magpie")
        )
    ]
    picker["options"] = kept + generated.get("modelPicker", {}).get("options", [])
    write_json(path, settings)


def codex_seed(profile_path):
    """Seed Magpie with the profile and the base config's new-session effort."""
    profile = tomllib.loads(read_text(profile_path))
    profile["service_tier"] = "default"
    mapping(profile, "features")["apps"] = False
    try:
        base = tomllib.loads(read_text(profile_path.with_name("config.toml")))
    except (OSError, ValueError):
        base = {}
    effort = base.get("model_reasoning_effort")
    if isinstance(effort, str) and effort:
        profile["model_reasoning_effort"] = effort
    else:
        profile.pop("model_reasoning_effort", None)
    return profile


@agent_sync("codex")
def sync_codex(ctx):
    profile_path, catalog_path = ctx.path("codexProfile"), ctx.path("codexCatalog")
    seed = codex_seed(profile_path)
    default = ctx.pick(seed.get("model"))
    # The endpoint cannot take an existing profile or resolve its chosen effort.
    temp = ctx.magpie.home / ".codex/config.toml"
    write_text(temp, tomlkit.dumps(seed))
    ctx.magpie.local("codex", default)
    profile = tomllib.loads(read_text(temp))
    catalog = read_json(temp.with_name(Path(profile["model_catalog_json"]).name))
    catalog["models"] = ctx.magpie.router_models(
        catalog["models"], "slug", allow_bare=True
    )

    providers = profile["model_providers"]
    provider = providers.pop("magpie")
    provider.update(name=ctx.config["name"], base_url=ctx.config["v1"])
    if "experimental_bearer_token" in provider:
        provider["experimental_bearer_token"] = ctx.magpie.token
    providers[ctx.provider] = provider
    profile.update(
        model_provider=ctx.provider, model=default, model_catalog_json=catalog_path.name
    )
    if "openai_base_url" in profile:
        profile["openai_base_url"] = (
            ctx.config["root"].rstrip("/") + "/backend-api/codex"
        )
    text = tomlkit.dumps(profile)
    write_json(catalog_path, catalog)
    write_text(profile_path, text)


DSH_KEY_ENV = "LLM_ROUTER_GATEWAY_KEY"
DSH_OLD_KEY_ENVS = ("MAGPIE_GATEWAY_KEY", "MAGPIE_API_KEY")


def dsh_credentials(root, token):
    env_path = root / ".env"
    lines = [
        line
        for line in read_text(env_path).splitlines()
        if line.partition("=")[0].strip() not in (DSH_KEY_ENV, *DSH_OLD_KEY_ENVS)
    ]
    lines.append(DSH_KEY_ENV + "=" + token)
    write_text(env_path, "\n".join(lines) + "\n")

    path = root / ".credentials.yaml"
    if path.exists():
        credentials = read_yaml(path)
        refs = mapping(credentials, "refs")
        for name in DSH_OLD_KEY_ENVS:
            refs.pop(name, None)
        refs[DSH_KEY_ENV] = token
        write_text(path, yaml_text(credentials))


def dsh_profile(ctx, path, templates, route, efforts):
    items = read_yaml(path)
    if not isinstance(items, list):
        return
    found = set()
    for item in items:
        if not isinstance(item, dict):
            continue
        ident = item.get("id")
        found.add(ident)
        if ident == "llm-pi-ai":
            ctx.install_provider(mapping(item, "config"), route)
        elif ident == "agent-default-model":
            cfg = mapping(item, "config")
            if ctx.owns(cfg.get("provider")):
                cfg.update(provider=ctx.provider, model=ctx.pick(cfg.get("model")))
                if cfg.get("reasoningEffort") not in efforts.get(cfg["model"], {}):
                    cfg.pop("reasoningEffort", None)

    for ident in ("llm-pi-ai", "agent-default-model"):
        if ident not in found:
            items.append(templates[ident])
    # Only the old route entries had these Magpie ownership markers.
    text = yaml_text(items)
    for ident in ("llm-pi-ai", "agent-default-model"):
        text = text.replace(f"- id: {ident} # magpie", f"- id: {ident}")
    write_text(path, text)


@agent_sync("dsh")
def sync_dsh(ctx):
    root = Path(ctx.config["dshDir"])
    if not root.is_dir():
        return
    text = ctx.magpie.remote_file(
        "dsh", "cordis.patch.yml", model=ctx.pick(), key_env=DSH_KEY_ENV
    )
    templates = {
        item["id"]: item
        for item in YAML(typ="safe").load(text)
        if isinstance(item, dict) and "id" in item
    }
    default = templates["agent-default-model"]["config"]
    providers = templates["llm-pi-ai"]["config"]["providers"]
    route = providers.pop(default["provider"])
    route.update(displayName=ctx.config["name"], apiKeyEnv=DSH_KEY_ENV)
    providers[ctx.provider] = route
    default["provider"] = ctx.provider
    efforts = {
        entry["id"]: entry.get("reasoningEfforts") or {} for entry in route["models"]
    }

    for path in sorted((root / "profiles").glob("*/cordis.patch.yml")):
        dsh_profile(ctx, path, templates, route, efforts)
    dsh_credentials(root, ctx.magpie.token)


def sync_agents(ctx):
    failures = 0
    for name, sync in SYNCERS.items():
        try:
            sync(ctx)
        except Exception as error:  # noqa: BLE001 - keep independent agents running
            failures += 1
            detail = str(error).replace(ctx.magpie.token, "***")
            print(f"llm-router-models: {name}: {detail}", file=sys.stderr)
    return failures


def main(argv):
    if len(argv) != 2:
        print("usage: llm-router-models <config.json>", file=sys.stderr)
        return 2
    config = json.loads(Path(argv[1]).read_text(encoding="utf-8"))
    # Agenix can still be starting at login. The next timer run will retry.
    try:
        token = Path(config["secretPath"]).read_text(encoding="utf-8").strip()
        if not token:
            raise RuntimeError("the gateway key secret is empty")
    except (OSError, ValueError, RuntimeError) as error:
        print(
            f"llm-router-models: cannot read the gateway key yet: {error}",
            file=sys.stderr,
        )
        return 1
    with tempfile.TemporaryDirectory(prefix="llm-router-magpie-") as directory:
        magpie = Magpie(config, token, Path(directory))
        try:
            models = magpie.models
        except (OSError, HTTPException, RuntimeError, TypeError, ValueError) as error:
            print(
                f"llm-router-models: cannot fetch the model list: {error}",
                file=sys.stderr,
            )
            return 1
        if not models:
            print(
                "llm-router-models: the router listed no models; nothing changed",
                file=sys.stderr,
            )
            return 1
        if sync_agents(SyncContext(config, magpie)):
            return 1
    print(f"llm-router-models: {len(models)} models applied")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
