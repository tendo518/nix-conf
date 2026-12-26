#!/usr/bin/env python3
"""Keep the agents pointed at one upstream LLM router, model list included.

The file this program is given describes the router and the files to merge
into.  Every file keeps its other keys: the routers entries are merged in the
way the upstream router merges its own provider (provider blocks in Pi's models.json and
OMP's models.yml, the env/model/modelPicker keys in Claude Code's settings,
and Codex's own profile and model catalog).
"""

from __future__ import annotations

import json
import os
import shlex
import stat
import sys
import tempfile
import urllib.parse
import urllib.request
from pathlib import Path

PI_LEVELS = ("off", "minimal", "low", "medium", "high", "xhigh", "max")
EFFORTS = ("minimal", "low", "medium", "high", "xhigh", "max")
CLAUDE_EFFORTS = ("low", "medium", "high", "xhigh", "max")
DSH_KEY_ENV = "LLM_ROUTER_GATEWAY_KEY"
DSH_OLD_KEY_ENVS = ("MAGPIE_GATEWAY_KEY", "MAGPIE_API_KEY")
DSH_DEFAULT_OUTPUT = 32768
DSH_STREAM_IDLE_MS = 600000
OLD_PICKER_SUFFIX = "via magpie"  # the previous, local gateway's rows


def is_legacy_magpie_provider(provider):
    return isinstance(provider, str) and "magpie" in provider.lower()
TIMEOUT = 30
MAX_BODY = 64 << 20


def _int(value):
    try:
        return int(value)
    except (TypeError, ValueError):
        return 0


def _price(value):
    """A per-token price as USD per million tokens, 0 when absent."""
    try:
        return float(value) * 1_000_000
    except (TypeError, ValueError):
        return 0


def _output_within(context, output):
    """Clamp a reply limit to the context window, as Magpie does."""
    if context > 0 and output > context:
        return context
    return output


def normalize(model):
    """The fields the agents need, from one upstream router /v1/models entry."""
    if not isinstance(model, dict):
        return None
    model_id = str(model.get("id") or "").strip()
    if not model_id:
        return None
    levels = []
    raw_levels = model.get("reasoning_levels")
    if isinstance(raw_levels, list):
        levels = [str(level) for level in raw_levels]
    if not levels:
        for item in model.get("supported_reasoning_levels") or []:
            if isinstance(item, dict) and item.get("effort"):
                levels.append(str(item["effort"]))
            elif isinstance(item, str):
                levels.append(item)
    levels = [level for level in PI_LEVELS if level in set(levels)]
    context = _int(model.get("context_window")) or _int(model.get("context_length")) or _int(model.get("max_input_tokens"))
    output = _int(model.get("max_output_tokens")) or _int(model.get("max_tokens"))
    inputs = []
    modalities = model.get("modalities")
    if isinstance(modalities, dict):
        raw_inputs = modalities.get("input") or modalities.get("input_modalities") or []
        if isinstance(raw_inputs, list):
            inputs = [item for item in raw_inputs if item in ("text", "image")]
    if not inputs:
        inputs = ["text"]
    price = None
    pricing = model.get("pricing")
    if isinstance(pricing, dict):
        price = {
            "input": _price(pricing.get("prompt")),
            "output": _price(pricing.get("completion")),
            "cacheRead": _price(pricing.get("input_cache_read")),
            "cacheWrite": _price(pricing.get("input_cache_write")),
        }
    name = model.get("display_name") or model.get("name") or model_id
    return {
        "id": model_id,
        "name": str(name),
        "context": context,
        "output": output,
        "input": inputs,
        "efforts": levels,
        "reasoning": bool(model.get("reasoning")) or bool(levels),
        "price": price,
    }


def fetch_models(config, token):
    """GET the router's model list, following its after_id pages."""
    url = config["modelsUrl"]
    after = ""
    out = []
    for _ in range(20):
        at = url
        if after:
            parts = urllib.parse.urlsplit(at)
            query = urllib.parse.parse_qsl(parts.query, keep_blank_values=True)
            query.append(("after_id", after))
            at = urllib.parse.urlunsplit(parts._replace(query=urllib.parse.urlencode(query)))
        request = urllib.request.Request(
            at,
            headers={
                "Accept": "application/json",
                "Authorization": "Bearer " + token,
                "User-Agent": "llm-router-models",
            },
        )
        with urllib.request.urlopen(request, timeout=TIMEOUT) as response:
            body = response.read(MAX_BODY)
            if len(body) == MAX_BODY:
                raise RuntimeError("model list is larger than 64 MiB")
        page = json.loads(body)
        data = page.get("data") if isinstance(page, dict) else None
        if not isinstance(data, list):
            raise RuntimeError("the router's model list has no data array")
        out.extend(data)
        if not page.get("has_more"):
            break
        last = page.get("last_id") or (data[-1].get("id") if data else "")
        if not last or last == after:
            raise RuntimeError("the router's model list has has_more without a next page")
        after = str(last)
    else:
        raise RuntimeError("the router's model list did not end after 20 pages")

    models, seen = [], set()
    for model in out:
        normalized = normalize(model)
        if normalized is not None and normalized["id"] not in seen:
            seen.add(normalized["id"])
            models.append(normalized)
    return models


def read_json(path):
    path = Path(path)
    if not path.exists():
        return {}
    text = path.read_text(encoding="utf-8")
    return json.loads(text) if text.strip() else {}


def write_text(path, text):
    """Replace path atomically, keeping an existing file's mode."""
    path = Path(path)
    path.parent.mkdir(parents=True, exist_ok=True)
    mode = stat.S_IMODE(path.stat().st_mode) if path.exists() else 0o600
    handle, temp = tempfile.mkstemp(prefix="." + path.name + "-", dir=str(path.parent))
    try:
        with os.fdopen(handle, "w", encoding="utf-8") as stream:
            stream.write(text)
        os.chmod(temp, mode)
        os.replace(temp, path)
    except BaseException:
        try:
            os.unlink(temp)
        except FileNotFoundError:
            pass
        raise


def write_json(path, value):
    write_text(path, json.dumps(value, ensure_ascii=False, indent=2) + "\n")


def pick_default(models, preferred, current=None):
    ids = [model["id"] for model in models]
    if current in ids:
        return current
    if preferred and preferred in ids:
        return preferred
    return ids[0]


def pi_levels(efforts):
    if not efforts:
        return None
    levels = {}
    for level in PI_LEVELS:
        wanted = "none" if level == "off" else level
        levels[level] = wanted if wanted in efforts else None
    return levels


def secret_command(config):
    # The agents run their !command in a shell; quote a path with spaces.
    return "!" + shlex.quote(config["cat"]) + " " + shlex.quote(config["secretPath"])


def pi_provider(config, models):
    block_models = []
    for model in models:
        entry = {
            "id": model["id"],
            "name": model["name"],
            "reasoning": model["reasoning"],
        }
        if model["context"]:
            entry["contextWindow"] = model["context"]
        if model["output"]:
            entry["maxTokens"] = _output_within(model["context"], model["output"])
        entry["input"] = model["input"]
        levels = pi_levels(model["efforts"])
        if levels is not None:
            entry["thinkingLevelMap"] = levels
        if model["price"] is not None:
            entry["cost"] = dict(model["price"])
        block_models.append(entry)
    return {
        "name": config["provider"],
        "baseUrl": config["v1"],
        "api": "openai-completions",
        "apiKey": secret_command(config),
        "compat": {"sendSessionAffinityHeaders": True},
        "models": block_models,
    }


def sync_pi(config, models, preferred):
    path = Path(config["paths"]["piModels"])
    data = read_json(path)
    providers = data.get("providers")
    if not isinstance(providers, dict):
        providers = {}
        data["providers"] = providers
    for key in list(providers):
        if is_legacy_magpie_provider(key):
            del providers[key]
    providers[config["provider"]] = pi_provider(config, models)
    write_json(path, data)

    settings_path = Path(config["paths"]["piSettings"])
    settings = read_json(settings_path)
    current_provider = settings.get("defaultProvider")
    current_model = settings.get("defaultModel")
    if (
        current_provider in (None, config["provider"])
        or is_legacy_magpie_provider(current_provider)
    ):
        settings["defaultProvider"] = config["provider"]
        settings["defaultModel"] = pick_default(models, preferred, current_model)
        write_json(settings_path, settings)


def omp_provider(config, models):
    entries = []
    for model in models:
        entry = {
            "id": model["id"],
            "name": model["name"],
            "input": model["input"],
            "reasoning": model["reasoning"],
        }
        # OMP rejects non-positive limits, while the router reports unknown
        # context/output sizes as zero. Omit the limit so OMP's default applies.
        if model["context"]:
            entry["contextWindow"] = model["context"]
        if model["output"]:
            entry["maxTokens"] = _output_within(model["context"], model["output"])
        if model["efforts"]:
            efforts = [level for level in EFFORTS if level in model["efforts"]]
            entry["thinking"] = {"mode": "effort", "efforts": efforts}
        if model["price"] is not None:
            entry["cost"] = dict(model["price"])
        entries.append(entry)
    return {
        "baseUrl": config["v1"],
        "api": "openai-completions",
        "auth": "apiKey",
        "apiKey": secret_command(config),
        "compat": {"promptCacheSessionHeader": "x-session-affinity"},
        "models": entries,
    }


def load_yaml(path):
    from ruamel.yaml import YAML

    yaml = YAML()
    yaml.preserve_quotes = True
    text = Path(path).read_text(encoding="utf-8") if Path(path).exists() else ""
    return yaml, yaml.load(text) if text.strip() else {}


def dump_yaml(path, yaml, data):
    from io import StringIO

    output = StringIO()
    yaml.dump(data, output)
    write_text(path, output.getvalue())


def sync_omp(config, models, preferred):
    models_path = Path(config["paths"]["ompModels"])
    yaml, data = load_yaml(models_path)
    if not isinstance(data, dict):
        data = {}
    providers = data.get("providers")
    if not isinstance(providers, dict):
        providers = {}
        data["providers"] = providers
    for key in list(providers):
        if is_legacy_magpie_provider(key):
            del providers[key]
    providers[config["provider"]] = omp_provider(config, models)
    dump_yaml(models_path, yaml, data)

    config_path = Path(config["paths"]["ompConfig"])
    yaml, settings = load_yaml(config_path)
    if not isinstance(settings, dict):
        settings = {}
    roles = settings.get("modelRoles")
    if not isinstance(roles, dict):
        roles = {}
        settings["modelRoles"] = roles
    prefix = config["provider"] + "/"
    current = roles.get("default")
    legacy_default = (
        isinstance(current, str)
        and "/" in current
        and is_legacy_magpie_provider(current.split("/", 1)[0])
    )
    if current is None or legacy_default or (isinstance(current, str) and current.startswith(prefix)):
        if legacy_default:
            candidate = current.split("/", 1)[1].split(":", 1)[0]
        elif isinstance(current, str) and current.startswith(prefix):
            candidate = current[len(prefix) :].split(":", 1)[0]
        else:
            candidate = None
        roles["default"] = prefix + pick_default(models, preferred, candidate)
    for role, value in list(roles.items()):
        if role == "default" or not isinstance(value, str) or "/" not in value:
            continue
        if is_legacy_magpie_provider(value.split("/", 1)[0]):
            roles[role] = prefix + pick_default(models, preferred, value.split("/", 1)[1].split(":", 1)[0])
    dump_yaml(config_path, yaml, settings)


def claude_caps(levels):
    if not any(level in CLAUDE_EFFORTS for level in levels):
        return ""
    caps = ["effort"]
    if "xhigh" in levels or "max" in levels:
        # xhigh runs at max on a gateway for a model without xhigh of its
        # own (the gateway fits it that way), and Claude Code's Ultracode needs
        # xhigh_effort.
        caps.append("xhigh_effort")
    if "max" in levels:
        caps.append("max_effort")
    return ",".join(caps)


def claude_capabilities(models):
    parts = []
    for model in models:
        caps = claude_caps(model["efforts"])
        if caps and ";" not in model["id"] and "=" not in model["id"]:
            parts.append(model["id"].lower() + "=" + caps)
    value = ";".join(parts)
    return value[:8000]


def sync_claude(config, models, token, preferred):
    path = Path(config["paths"]["claudeSettings"])
    settings = read_json(path)
    current = settings.get("model")
    default = pick_default(models, preferred, current)
    model = next(model for model in models if model["id"] == default)

    settings["model"] = default
    env = settings.get("env")
    if not isinstance(env, dict):
        env = {}
        settings["env"] = env
    env["ANTHROPIC_BASE_URL"] = config["root"]
    env["ANTHROPIC_AUTH_TOKEN"] = token
    for tier in ("OPUS", "SONNET", "HAIKU"):
        env["ANTHROPIC_DEFAULT_" + tier + "_MODEL"] = default
    env["ANTHROPIC_SMALL_FAST_MODEL"] = default
    env.pop("ANTHROPIC_MODEL", None)
    env["CLAUDE_CODE_MODEL_CAPABILITIES"] = claude_capabilities(models)
    if model["context"]:
        env["CLAUDE_CODE_MAX_CONTEXT_TOKENS"] = str(model["context"])
        env["CLAUDE_CODE_AUTO_COMPACT_WINDOW"] = str(min(model["context"], 272000))
    if model["output"]:
        env["CLAUDE_CODE_MAX_OUTPUT_TOKENS"] = str(model["output"])

    picker = settings.get("modelPicker")
    if not isinstance(picker, dict):
        picker = {}
    old = picker.get("options")
    kept = []
    if isinstance(old, list):
        for option in old:
            if isinstance(option, dict):
                description = str(option.get("description", ""))
                if description.endswith("via llm-router") or description.endswith(OLD_PICKER_SUFFIX):
                    continue
            kept.append(option)
    rows = [{"model": item["id"], "label": item["name"], "description": "via llm-router"} for item in models]
    picker["options"] = kept + rows
    settings["modelPicker"] = picker
    write_json(path, settings)


EFFORT_ORDER = ("minimal", "low", "medium", "high", "xhigh", "max")


def codex_efforts(model):
    """Magpie's Codex catalog levels: the model's own, then Ultra and Persistent."""
    levels = [level for level in EFFORT_ORDER if level in model["efforts"]]
    if levels:
        slug = model["id"].rsplit("/", 1)[-1].lower()
        not_openai = "gpt-" not in slug and "codex" not in slug
        if not_openai:
            levels.append("ultra")
            if model["context"] >= 128_000:
                levels.append("persistent")
    return levels


def codex_default_effort(efforts):
    if "high" in efforts:
        return "high"
    usable = [level for level in EFFORT_ORDER if level in efforts]
    return usable[-1] if usable else None


def codex_model(model, instructions):
    efforts = codex_efforts(model)
    return {
        "slug": model["id"],
        "display_name": model["name"],
        "description": model["name"] + " via llm-router",
        "base_instructions": instructions,
        "default_reasoning_level": codex_default_effort(model["efforts"]),
        "supported_reasoning_levels": [{"effort": level, "description": ""} for level in efforts],
        "shell_type": "shell_command",
        "visibility": "list",
        "supported_in_api": True,
        "priority": 1,
        "support_verbosity": True,
        "default_verbosity": "low",
        "apply_patch_tool_type": "freeform",
        "truncation_policy": {"mode": "tokens", "limit": 10000},
        "experimental_supported_tools": [],
        "input_modalities": model["input"],
        "context_window": model["context"],
        "effective_context_window_percent": 95,
        "auto_compact_token_limit": min(model["context"], 272000) if model["context"] else 0,
        "service_tiers": [],
        "supports_search_tool": True,
        "supports_parallel_tool_calls": True,
        "supports_reasoning_summaries": True,
        "multi_agent_version": "v2",
        "default_reasoning_summary": "none",
    }


def toml_string(value):
    return json.dumps(value, ensure_ascii=False)


def codex_profile(config, default_model, token):
    effort = codex_default_effort(default_model["efforts"])
    lines = [
        "# Written by llm-router-models; this file is replaced on every sync.",
        'model_provider = ' + toml_string(config["provider"]),
        "model = " + toml_string(default_model["id"]),
        'model_catalog_json = "llm-router-models.json"',
        # The upstream router does not advertise service tiers; override a
        # top-level fast/priority setting so Codex does not warn for each model.
        'service_tier = "default"',
        # codex_apps is a host-owned MCP server with a fixed 30 second startup
        # timeout. It is rejected if overridden in mcp_servers, so disable the
        # ChatGPT Apps feature for this profile instead of waiting for it.
        "features.apps = false",
    ]
    if effort:
        # Not in Magpie's put(): the base config has its own effort
        # (persistent), so the profile names one this catalog offers.
        lines.append("model_reasoning_effort = " + toml_string(effort))
    lines += [
        "",
        "[model_providers." + config["provider"] + "]",
        "name = " + toml_string(config["name"]),
        "base_url = " + toml_string(config["v1"]),
        'wire_api = "responses"',
        "experimental_bearer_token = " + toml_string(token),
        "",
    ]
    return "\n".join(lines)


def sync_codex(config, models, token, preferred):
    profile_path = Path(config["paths"]["codexProfile"])
    catalog_path = Path(config["paths"]["codexCatalog"])
    current = None
    if profile_path.exists():
        for line in profile_path.read_text(encoding="utf-8").splitlines():
            if line.startswith("model = "):
                try:
                    current = json.loads(line.split("=", 1)[1].strip())
                except json.JSONDecodeError:
                    pass
                break
    default = pick_default(models, preferred, current)
    default_model = next(model for model in models if model["id"] == default)
    instructions = Path(config["codexInstructions"]).read_text(encoding="utf-8")
    write_text(
        catalog_path,
        json.dumps({"models": [codex_model(model, instructions) for model in models]}, ensure_ascii=False, indent=2) + "\n",
    )
    write_text(profile_path, codex_profile(config, default_model, token))


def dsh_route_max_tokens(model):
    """Magpie's dshRouteMaxTokens: omit a vendor limit DSH does not need."""
    out, context = model["output"], model["context"]
    if out <= 0 or out >= DSH_DEFAULT_OUTPUT:
        return 0
    if context <= 0:
        return out
    own = min(context * 8 // 10, context - 65536)
    if context - out - 65536 >= own // 2:
        return out
    return 0


def dsh_reasoning_efforts(efforts):
    out = {}
    for level in ("off", "minimal", "low", "medium", "high", "xhigh", "max"):
        if level in efforts:
            out[level] = "none" if level == "off" else level
    if not out or (len(out) == 1 and "off" in out):
        return None
    return out


def dsh_model(model):
    entry = {"id": model["id"], "name": model["name"]}
    if model["context"]:
        entry["contextWindow"] = model["context"]
    max_tokens = dsh_route_max_tokens(model)
    if max_tokens:
        entry["maxTokens"] = max_tokens
    if "image" in model["input"]:
        entry["input"] = ["text", "image"]
    efforts = dsh_reasoning_efforts(model["efforts"])
    if efforts:
        entry["reasoningEfforts"] = efforts
    return entry


def dsh_provider(config, models):
    return {
        "displayName": config["name"],
        "apiKeyEnv": DSH_KEY_ENV,
        "api": "openai-completions",
        "baseURL": config["v1"],
        "models": [dsh_model(model) for model in models],
        "streamIdleTimeoutMs": DSH_STREAM_IDLE_MS,
        "defaultMaxTokens": DSH_DEFAULT_OUTPUT,
    }


def dsh_own_provider(provider, own):
    return isinstance(provider, str) and ("magpie" in provider.lower() or provider == own)


def sync_dsh(config, models, token, preferred):
    """Merge the route into every DSH profile's llm-pi-ai patch entry."""
    root = Path(config["dshDir"])
    if not root.is_dir():
        return
    profiles = sorted((root / "profiles").glob("*/cordis.patch.yml"))
    for path in profiles:
        yaml, data = load_yaml(path)
        if not isinstance(data, list):
            continue
        changed = False
        has_default = False
        for item in data:
            if not isinstance(item, dict):
                continue
            ident = item.get("id")
            if ident == "llm-pi-ai":
                cfg = item.get("config")
                if not isinstance(cfg, dict):
                    cfg = {}
                    item["config"] = cfg
                providers = cfg.get("providers")
                if not isinstance(providers, dict):
                    providers = {}
                    cfg["providers"] = providers
                for key in list(providers):
                    if "magpie" in str(key).lower():
                        del providers[key]
                providers[config["provider"]] = dsh_provider(config, models)
                changed = True
            elif ident == "agent-default-model":
                has_default = True
                cfg = item.get("config")
                if not isinstance(cfg, dict):
                    cfg = {}
                    item["config"] = cfg
                if dsh_own_provider(cfg.get("provider"), config["provider"]):
                    cfg["provider"] = config["provider"]
                    cfg["model"] = pick_default(models, preferred, cfg.get("model"))
                    chosen = next(model for model in models if model["id"] == cfg["model"])
                    offered = dsh_reasoning_efforts(chosen["efforts"]) or {}
                    if "reasoningEffort" in cfg and cfg["reasoningEffort"] not in offered:
                        del cfg["reasoningEffort"]
                    changed = True
        if not has_default:
            data.append(
                {
                    "id": "agent-default-model",
                    "config": {
                        "provider": config["provider"],
                        "model": pick_default(models, preferred),
                    },
                }
            )
            changed = True
        if changed:
            dump_yaml(path, yaml, data)
            # The old Magpie entries carried an inline "# magpie" comment.
            text = path.read_text(encoding="utf-8")
            if " # magpie" in text:
                write_text(path, text.replace(" # magpie", ""))

    env_path = root / ".env"
    lines = env_path.read_text(encoding="utf-8").splitlines() if env_path.exists() else []
    kept = []
    for line in lines:
        name = line.partition("=")[0].strip()
        if name == DSH_KEY_ENV or name in DSH_OLD_KEY_ENVS:
            continue
        kept.append(line)
    kept.append(DSH_KEY_ENV + "=" + token)
    write_text(env_path, "\n".join(kept) + "\n")

    credentials_path = root / ".credentials.yaml"
    if credentials_path.exists():
        yaml, credentials = load_yaml(credentials_path)
        if isinstance(credentials, dict):
            refs = credentials.get("refs")
            if not isinstance(refs, dict):
                refs = {}
                credentials["refs"] = refs
            for name in DSH_OLD_KEY_ENVS:
                refs.pop(name, None)
            refs[DSH_KEY_ENV] = token
            dump_yaml(credentials_path, yaml, credentials)


def main(argv):
    if len(argv) != 2:
        print("usage: llm-router-models <config.json>", file=sys.stderr)
        return 2
    config = json.loads(Path(argv[1]).read_text(encoding="utf-8"))
    secret = Path(config["secretPath"])
    # agenix installs its secrets from a separate login service, so on a
    # first switch the file can still be absent here. Do not block the
    # switch waiting for it: the timer or launchd agent runs again after the
    # secret is in place.
    try:
        token = secret.read_text(encoding="utf-8").strip()
        if not token:
            raise RuntimeError("the gateway key secret is empty")
    except Exception as error:
        print(f"llm-router-models: cannot read the gateway key yet: {error}", file=sys.stderr)
        return 1
    try:
        models = fetch_models(config, token)
    except Exception as error:
        print(f"llm-router-models: cannot fetch the model list: {error}", file=sys.stderr)
        return 1
    if not models:
        print("llm-router-models: the router listed no models; nothing changed", file=sys.stderr)
        return 1

    preferred = config.get("preferredModel") or None
    failures = 0
    for name, action in (
        ("pi", lambda: sync_pi(config, models, preferred)),
        ("omp", lambda: sync_omp(config, models, preferred)),
        ("claude", lambda: sync_claude(config, models, token, preferred)),
        ("codex", lambda: sync_codex(config, models, token, preferred)),
        ("dsh", lambda: sync_dsh(config, models, token, preferred)),
    ):
        try:
            action()
        except Exception as error:
            failures += 1
            print(f"llm-router-models: {name}: {error}", file=sys.stderr)
    if failures:
        return 1
    print(f"llm-router-models: {len(models)} models applied")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
