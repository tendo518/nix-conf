"""Unit tests for _llm_router_models.py (no network, no real configs)."""

import importlib.util
import json
import subprocess
import sys
import tempfile
import tomllib
import unittest
from contextlib import redirect_stderr
from io import BytesIO, StringIO
from pathlib import Path
from unittest.mock import patch

import tomlkit
from ruamel.yaml import YAML

MODULE = sys.argv.pop(1)
SPEC = importlib.util.spec_from_file_location("llm_router_models", MODULE)
models = importlib.util.module_from_spec(SPEC)
sys.modules[SPEC.name] = models
SPEC.loader.exec_module(models)

RAW = {
    "id": "qwen-token-plan/deepseek-v4.1-flash-1214",
    "context_window": 1000000,
    "reasoning_levels": ["low", "high", "max"],
}


def response(data):
    return BytesIO(json.dumps(data).encode())


class MagpieTests(unittest.TestCase):
    def test_pagination_keeps_query_and_deduplicates_in_router_order(self):
        url = "http://router.example/v1/models?limit=2"
        magpie = models.Magpie({"modelsUrl": url}, "key", Path("."))
        pages = [
            response({"data": [{"id": "a"}, {"id": "b/c"}], "has_more": True}),
            response({"data": [{"id": "a"}, {"id": "d"}]}),
        ]
        with patch("urllib.request.urlopen", side_effect=pages) as http:
            self.assertEqual(magpie.models, ["a", "b/c", "d"])
            self.assertEqual(magpie.models, ["a", "b/c", "d"])
            urls = [call.args[0].full_url for call in http.call_args_list]
            self.assertEqual(urls, [url, url + "&after_id=b%2Fc"])

    def test_rejects_local_models_and_empty_router_catalog(self):
        magpie = models.Magpie({"provider": "llm-router"}, "key", Path("."))
        magpie.models = ["a/b"]
        with self.assertRaisesRegex(RuntimeError, "no models"):
            magpie.router_models([{"id": "a/b"}, {"id": "llm-router/unlisted"}])
        entries = [{"slug": "a/b", "metadata": 1}, {"slug": "other"}]
        self.assertEqual(
            magpie.router_models(entries, "slug", allow_bare=True), entries[:1]
        )


class MergeTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        root = Path(self.temp.name)
        self.root = root
        (root / "pi-models.json").write_text(
            json.dumps({"providers": {"other": {"api": "x", "models": [{"id": "m"}]}}}),
            encoding="utf-8",
        )
        (root / "pi-settings.json").write_text(
            json.dumps(
                {
                    "theme": "dark",
                    "defaultProvider": "llm-router",
                    "defaultModel": "old/removed",
                }
            ),
            encoding="utf-8",
        )
        (root / "omp-models.yml").write_text(
            "providers:\n  other:\n    api: x\n    models:\n      - id: m\n",
            encoding="utf-8",
        )
        (root / "omp-config.yml").write_text(
            "theme: dark\nmodelRoles:\n  default: llm-router/old/removed\n  fast: other/m\n",
            encoding="utf-8",
        )
        (root / "claude-settings.json").write_text(
            json.dumps(
                {
                    "theme": "dark",
                    "model": "old/removed",
                    "env": {"KEEP_ME": "1", "ANTHROPIC_MODEL": "old/removed"},
                    "modelPicker": {
                        "options": [
                            {
                                "model": "old/removed",
                                "label": "old",
                                "description": "via llm-router",
                            },
                            {
                                "model": "old2/removed",
                                "label": "old2",
                                "description": "via magpie",
                            },
                            {"model": "mine", "label": "mine", "description": "mine"},
                        ]
                    },
                }
            ),
            encoding="utf-8",
        )
        (root / "dsh" / "profiles" / "desktop").mkdir(parents=True)
        (root / "dsh" / "profiles" / "desktop" / "cordis.patch.yml").write_text(
            "- id: llm-pi-ai # magpie\n"
            '  name: "@deepseek-ai/dsh-llm-pi-ai"\n'
            "  config:\n"
            "    providers:\n"
            "      magpie:\n"
            "        displayName: Magpie\n"
            "        apiKeyEnv: MAGPIE_GATEWAY_KEY\n"
            "        api: openai-completions\n"
            "        baseURL: http://127.0.0.1:3425/v1\n"
            "        models:\n"
            "          - id: old/removed\n"
            "            name: old\n"
            "- id: agent-default-model # magpie\n"
            "  config:\n"
            "    provider: magpie\n"
            "    model: old/removed\n"
            "    reasoningEffort: max\n",
            encoding="utf-8",
        )
        (root / "dsh" / ".env").write_text(
            "OTHER=1\nMAGPIE_GATEWAY_KEY=magpie\n", encoding="utf-8"
        )
        (root / "dsh" / ".credentials.yaml").write_text(
            "version: 1\nrefs:\n  MAGPIE_GATEWAY_KEY: magpie\n  DEEPSEEK_API_KEY: keep\n",
            encoding="utf-8",
        )
        self.config = {
            "provider": "llm-router",
            "name": "LLM Router",
            "root": "http://router.example:3425",
            "v1": "http://router.example:3425/v1",
            "modelsUrl": "http://router.example:3425/v1/models",
            "secretPath": str(root / "secret"),
            "dshDir": str(root / "dsh"),
            "cat": "/bin/cat",
            "magpie": "/nonexistent/magpie",
            "preferredModel": "",
            "paths": {
                "piModels": str(root / "pi-models.json"),
                "piSettings": str(root / "pi-settings.json"),
                "ompModels": str(root / "omp-models.yml"),
                "ompConfig": str(root / "omp-config.yml"),
                "opencodeSettings": str(root / "opencode.json"),
                "claudeSettings": str(root / "claude-settings.json"),
                "codexProfile": str(root / "codex" / "llm-router.config.toml"),
                "codexCatalog": str(root / "codex" / "llm-router-models.json"),
            },
        }
        self.token = "gateway-key"
        self.config["agentVersions"] = {
            "claude": "1.2.3",
            "dsh": "4.5.6",
            "opencode": "2.6.7",
        }
        self.models = [RAW["id"]]
        self.dsh_efforts = RAW["reasoning_levels"]
        self.codex_default_level = "high"
        self.cli = self.enterContext(patch("subprocess.run", side_effect=self.fake_cli))
        self.http = self.enterContext(
            patch("urllib.request.urlopen", side_effect=self.fake_http)
        )

    def context(self):
        home = self.enterContext(tempfile.TemporaryDirectory())
        magpie = models.Magpie(self.config, self.token, Path(home))
        return models.SyncContext(self.config, magpie)

    def sync_all(self):
        self.assertEqual(models.sync_agents(self.context()), 0)

    def fake_http(self, request, timeout):
        self.assertEqual(request.get_header("Authorization"), "Bearer " + self.token)
        if request.get_method() == "GET":
            if request.full_url == self.config["modelsUrl"] + "?format=opencode2":
                return response(
                    {
                        "models": [
                            {
                                "id": model,
                                "entry": {"name": model, "variants": [{"id": "high"}]},
                            }
                            for model in self.models
                        ]
                    }
                )
            self.assertEqual(request.full_url, self.config["modelsUrl"])
            return response({"data": [{"id": model} for model in self.models]})

        self.assertEqual(request.get_method(), "POST")
        self.assertEqual(
            request.full_url, self.config["root"] + "/v1/magpie/agent-config"
        )
        payload = json.loads(request.data)
        agent = payload["agent"]
        self.assertEqual(payload["gateway"], self.config["root"])
        self.assertEqual(payload["models"], self.models)
        self.assertEqual(payload["version"], self.config["agentVersions"][agent])
        model = payload["model"]
        if agent == "claude":
            self.assertEqual(payload["key"], self.token)
            self.assertNotIn("key_env", payload)
            path = ".claude/settings.json"
            content = {
                "model": model + "[1m]",
                "env": {
                    "ANTHROPIC_BASE_URL": payload["gateway"],
                    "ANTHROPIC_AUTH_TOKEN": payload["key"],
                    "NEW_MAGPIE_OPTION": "on",
                },
                "modelPicker": {
                    "options": [{"model": model + "[1m]", "description": "via magpie"}]
                },
                "modelSettings": {model: {"autoCompactWindow": 272000}},
            }
        elif agent == "opencode":
            path = ".config/opencode/opencode.json"
            content = {
                "model": "magpie/" + model,
                "providers": {
                    "magpie": {
                        "name": "magpie",
                        "package": "aisdk:@ai-sdk/openai-compatible",
                        "settings": {
                            "apiKey": payload["key"],
                            "baseURL": self.config["v1"],
                        },
                        "compatibility": {"supportsPromptCacheKey": True},
                    }
                },
            }
        elif agent == "dsh":
            self.assertEqual(payload["key_env"], "LLM_ROUTER_GATEWAY_KEY")
            self.assertNotIn("key", payload)
            path = ".dsh/profiles/web/cordis.patch.yml"
            route = {
                "displayName": "Magpie",
                "apiKeyEnv": payload["key_env"],
                "baseURL": self.config["v1"],
                "models": [
                    {
                        "id": model,
                        "contextWindow": RAW["context_window"],
                        "input": ["text", "image"],
                        "reasoningEfforts": {
                            level: level for level in self.dsh_efforts
                        },
                    }
                ],
                "streamIdleTimeoutMs": 600000,
                "defaultMaxTokens": 1048576,
            }
            content = [
                {
                    "id": "llm-pi-ai",
                    "name": "@deepseek-ai/dsh-llm-pi-ai",
                    "config": {"providers": {"magpie": route}},
                },
                {
                    "id": "agent-default-model",
                    "config": {"provider": "magpie", "model": model},
                },
                {"id": "web-search-deepseek", "config": {}},
            ]
        else:
            self.fail(agent)
        return response({"files": [{"path": path, "content": json.dumps(content)}]})

    def fake_cli(self, args, *, env, input, **kwargs):
        command, agent, *params = args
        self.assertEqual(command, self.config["magpie"])
        self.assertNotIn(self.token, args)
        home = Path(env["HOME"])
        self.assertEqual(env["CODEX_HOME"], str(home / ".codex"))
        self.assertEqual(env["MAGPIE_NO_ACCOUNTS"], "1")
        self.assertEqual(env["MAGPIE_NO_KEYCHAIN"], "1")
        if agent == "provider":
            self.assertEqual(
                params,
                [
                    "add",
                    "remote-magpie",
                    "-",
                    "url=" + self.config["root"],
                    "id=llm-router",
                ],
            )
            self.assertEqual(input.strip(), self.token)
        elif agent == "codex":
            path = home / ".codex/config.toml"
            profile = tomllib.loads(path.read_text())
            self.codex_seed = profile.copy()
            catalog = home / ".codex/magpie-models.json"
            profile.update(
                model_provider="magpie",
                model=params[0],
                model_catalog_json=str(catalog),
                openai_base_url="http://127.0.0.1:3425/backend-api/codex",
            )
            profile.setdefault("model_providers", {})["magpie"] = {
                "name": "Magpie",
                "base_url": "http://127.0.0.1:3425/v1",
                "wire_api": "responses",
                "experimental_bearer_token": "magpie",
                "http_headers": {"x-openai-actor-authorization": "magpie"},
            }
            if "model_reasoning_effort" in profile:
                profile["model_reasoning_effort"] = self.codex_default_level
            path.write_text(tomlkit.dumps(profile))
            catalog.write_text(
                json.dumps(
                    {
                        "models": [
                            {
                                "slug": params[0],
                                "base_instructions": "Magpie instructions",
                                "default_reasoning_level": self.codex_default_level,
                            },
                            {"slug": "other/local"},
                        ]
                    }
                )
            )
        elif agent in ("pi", "omp"):
            path = home / (
                ".pi/agent/models.json" if agent == "pi" else ".omp/agent/models.yml"
            )
            path.parent.mkdir(parents=True)
            block = {
                "api": "openai-completions",
                "baseUrl": "http://127.0.0.1:3425/v1",
                "compat": {"newUpstreamOption": True},
                "models": [
                    {"id": params[0], "name": "DeepSeek"},
                    {"id": "llm-router/other/model"},
                    {"id": "codex/gpt-6.3-astra"},
                ],
            }
            if agent == "pi":
                block.update(name="magpie", apiKey="magpie")
            else:
                block["auth"] = "none"
            path.write_text(json.dumps({"providers": {"magpie": block}}))
        else:
            self.fail(agent)
        return subprocess.CompletedProcess(args, 0)

    def test_only_owned_parts_are_changed(self):
        self.sync_all()
        commands = [call.args[0][1] for call in self.cli.call_args_list]
        self.assertEqual(commands.count("provider"), 1)
        self.assertEqual(
            len({call.kwargs["env"]["HOME"] for call in self.cli.call_args_list}), 1
        )
        urls = [call.args[0].full_url for call in self.http.call_args_list]
        self.assertEqual(urls.count(self.config["modelsUrl"]), 1)
        pi = json.loads((self.root / "pi-models.json").read_text())
        self.assertIn("other", pi["providers"])
        self.assertEqual(pi["providers"]["llm-router"]["baseUrl"], self.config["v1"])
        self.assertEqual(pi["providers"]["llm-router"]["models"][0]["id"], RAW["id"])
        pi_settings = json.loads((self.root / "pi-settings.json").read_text())
        self.assertEqual(pi_settings["theme"], "dark")
        self.assertEqual(pi_settings["defaultProvider"], "llm-router")
        self.assertEqual(pi_settings["defaultModel"], RAW["id"])

        claude = json.loads((self.root / "claude-settings.json").read_text())
        self.assertEqual(claude["theme"], "dark")
        self.assertEqual(claude["env"]["KEEP_ME"], "1")
        self.assertEqual(claude["env"]["NEW_MAGPIE_OPTION"], "on")
        self.assertNotIn("ANTHROPIC_MODEL", claude["env"])
        self.assertEqual(claude["env"]["ANTHROPIC_BASE_URL"], self.config["root"])
        self.assertEqual(claude["model"], RAW["id"] + "[1m]")
        self.assertEqual(
            [o["model"] for o in claude["modelPicker"]["options"]],
            ["mine", RAW["id"] + "[1m]"],
        )
        self.assertEqual(
            claude["modelSettings"][RAW["id"]]["autoCompactWindow"], 272000
        )

        self.assertTrue((self.root / "codex" / "llm-router.config.toml").exists())
        catalog = json.loads(
            (self.root / "codex" / "llm-router-models.json").read_text()
        )
        self.assertEqual([entry["slug"] for entry in catalog["models"]], [RAW["id"]])
        self.assertEqual(
            catalog["models"][0]["base_instructions"], "Magpie instructions"
        )
        self.assertEqual(catalog["models"][0]["default_reasoning_level"], "high")

        profile = tomllib.loads(
            (self.root / "codex" / "llm-router.config.toml").read_text()
        )
        self.assertEqual(profile["model_provider"], "llm-router")
        self.assertEqual(profile["model"], RAW["id"])
        self.assertEqual(profile["model_catalog_json"], "llm-router-models.json")
        self.assertEqual(
            profile["model_providers"]["llm-router"]["base_url"], self.config["v1"]
        )
        self.assertEqual(
            profile["model_providers"]["llm-router"]["experimental_bearer_token"],
            self.token,
        )
        self.assertNotIn("magpie", profile["model_providers"])
        self.assertEqual(profile["service_tier"], "default")
        self.assertFalse(profile["features"]["apps"])
        # config.toml is never touched: only the profile files are written.
        self.assertFalse((self.root / "codex" / "config.toml").exists())

    def test_generated_providers_keep_metadata_and_use_the_secret_command(self):
        self.config["secretPath"] = "/tmp/gateway key"
        self.sync_all()
        pi = json.loads((self.root / "pi-models.json").read_text())["providers"][
            "llm-router"
        ]
        omp = YAML().load((self.root / "omp-models.yml").read_text())["providers"][
            "llm-router"
        ]
        for block in (pi, omp):
            self.assertEqual(block["baseUrl"], self.config["v1"])
            self.assertEqual(block["apiKey"], "!/bin/cat '/tmp/gateway key'")
            self.assertEqual(block["models"], [{"id": RAW["id"], "name": "DeepSeek"}])
            self.assertTrue(block["compat"]["newUpstreamOption"])
        self.assertEqual(pi["name"], "llm-router")
        self.assertEqual(omp["auth"], "apiKey")

    def test_current_model_beats_preference_and_preference_beats_first(self):
        self.models.extend(["other/preferred", "other/chosen"])
        self.config["preferredModel"] = "other/preferred"
        path = self.root / "claude-settings.json"
        settings = json.loads(path.read_text())
        settings["model"] = "other/chosen[1m]"
        path.write_text(json.dumps(settings))
        self.sync_all()
        self.assertEqual(json.loads(path.read_text())["model"], "other/chosen[1m]")
        pi = json.loads((self.root / "pi-settings.json").read_text())
        self.assertEqual(pi["defaultModel"], "other/preferred")

    def test_unavailable_models_skip_all_writes(self):
        config = self.root / "config.json"
        config.write_text(json.dumps(self.config))
        (self.root / "secret").write_text(self.token)
        before = {p: p.read_bytes() for p in self.root.rglob("*") if p.is_file()}
        for failure in (response({"data": []}), OSError("offline")):
            self.http.side_effect = [failure]
            with redirect_stderr(StringIO()):
                self.assertEqual(models.main(["llm-router-models", str(config)]), 1)
            self.assertEqual(
                before, {p: p.read_bytes() for p in self.root.rglob("*") if p.is_file()}
            )
        self.cli.assert_not_called()

    def test_missing_generated_file_only_fails_its_agent(self):
        def missing_claude_file(request, timeout):
            if request.data and json.loads(request.data)["agent"] == "claude":
                return response({"files": [{"path": ".claude.json", "content": "{}"}]})
            return self.fake_http(request, timeout)

        self.http.side_effect = missing_claude_file
        path = self.root / "claude-settings.json"
        before = path.read_bytes()
        with redirect_stderr(StringIO()) as stderr:
            self.assertEqual(models.sync_agents(self.context()), 1)
        self.assertIn("claude", stderr.getvalue())
        self.assertEqual(path.read_bytes(), before)
        self.assertTrue((self.root / "codex/llm-router.config.toml").is_file())
        self.assertIn(self.token, (self.root / "dsh/.env").read_text())

    def test_opencode_uses_magpie_provider_and_model_entries(self):
        self.sync_all()
        path = self.root / "opencode.json"
        settings = json.loads(path.read_text())
        self.assertEqual(settings["model"], "llm-router/" + RAW["id"])
        self.assertEqual(list(settings["providers"]), ["llm-router"])
        provider = settings["providers"]["llm-router"]
        self.assertEqual(provider["name"], "LLM Router")
        self.assertTrue(provider["compatibility"]["supportsPromptCacheKey"])
        self.assertEqual(provider["package"], "aisdk:@ai-sdk/openai-compatible")
        self.assertEqual(provider["settings"]["baseURL"], self.config["v1"])
        self.assertEqual(
            provider["settings"]["apiKey"], "{file:" + self.config["secretPath"] + "}"
        )
        self.assertNotIn(self.token, path.read_text())
        self.assertEqual(provider["models"][RAW["id"]]["variants"], [{"id": "high"}])

    def test_opencode_preserves_user_settings_and_model_choices(self):
        self.models.append("other/nested/model")
        path = self.root / "opencode.json"
        for old, expected in (
            ("other/user", "other/user"),
            (
                "llm-router/other/nested/model#high",
                "llm-router/other/nested/model#high",
            ),
            ("magpie/other/nested/model", "llm-router/other/nested/model"),
            (
                {"providerID": "magpie", "model": RAW["id"], "variant": "high"},
                {"providerID": "llm-router", "model": RAW["id"], "variant": "high"},
            ),
            ("llm-router/removed", "llm-router/" + RAW["id"]),
        ):
            with self.subTest(model=old):
                path.write_text(
                    json.dumps(
                        {
                            "model": old,
                            "plugins": ["mine"],
                            "providers": {"other": {"name": "Other"}, "magpie": {}},
                        }
                    )
                )
                models.sync_opencode(self.context())
                settings = json.loads(path.read_text())
                self.assertEqual(settings["model"], expected)
                self.assertEqual(settings["plugins"], ["mine"])
                self.assertEqual(settings["providers"]["other"], {"name": "Other"})
                self.assertNotIn("magpie", settings["providers"])

    def test_opencode_missing_catalog_leaves_config_untouched(self):
        path = self.root / "opencode.json"
        path.write_text('{"model": "other/user"}')
        ctx = self.context()
        with (
            patch.object(ctx.magpie, "model_entries", return_value={}),
            self.assertRaises(RuntimeError),
        ):
            models.sync_opencode(ctx)
        self.assertEqual(path.read_text(), '{"model": "other/user"}')

    def test_dsh_profile_points_at_router(self):
        self.sync_all()

        path = self.root / "dsh" / "profiles" / "desktop" / "cordis.patch.yml"
        parsed = YAML().load(path.read_text())
        pi = next(item for item in parsed if item.get("id") == "llm-pi-ai")
        self.assertEqual(list(pi["config"]["providers"]), ["llm-router"])
        route = pi["config"]["providers"]["llm-router"]
        self.assertEqual(route["apiKeyEnv"], "LLM_ROUTER_GATEWAY_KEY")
        self.assertEqual(route["baseURL"], self.config["v1"])
        self.assertEqual(route["streamIdleTimeoutMs"], 600000)
        self.assertEqual(route["defaultMaxTokens"], 1048576)
        self.assertEqual(route["models"][0]["id"], RAW["id"])
        self.assertEqual(route["models"][0]["contextWindow"], RAW["context_window"])
        self.assertEqual(route["models"][0]["input"], ["text", "image"])
        self.assertEqual(
            route["models"][0]["reasoningEfforts"],
            {"low": "low", "high": "high", "max": "max"},
        )
        default = next(
            item for item in parsed if item.get("id") == "agent-default-model"
        )
        self.assertEqual(default["config"]["provider"], "llm-router")
        self.assertEqual(default["config"]["model"], RAW["id"])
        self.assertEqual(default["config"]["reasoningEffort"], "max")
        self.assertNotIn("magpie", path.read_text().lower())

        env = (self.root / "dsh" / ".env").read_text()
        self.assertIn("LLM_ROUTER_GATEWAY_KEY=gateway-key", env)
        self.assertIn("OTHER=1", env)
        self.assertNotIn("MAGPIE", env.upper())
        credentials = YAML().load((self.root / "dsh" / ".credentials.yaml").read_text())
        self.assertEqual(credentials["refs"]["LLM_ROUTER_GATEWAY_KEY"], "gateway-key")
        self.assertEqual(credentials["refs"]["DEEPSEEK_API_KEY"], "keep")
        self.assertNotIn("MAGPIE_GATEWAY_KEY", credentials["refs"])

    def test_dsh_drops_effort_the_new_model_does_not_offer(self):
        self.dsh_efforts = []
        models.sync_dsh(self.context())

        parsed = YAML().load(
            (
                self.root / "dsh" / "profiles" / "desktop" / "cordis.patch.yml"
            ).read_text()
        )
        default = next(
            item for item in parsed if item.get("id") == "agent-default-model"
        )
        self.assertEqual(default["config"]["model"], RAW["id"])
        self.assertNotIn("reasoningEffort", default["config"])

    def test_pi_retires_legacy_magpie_provider_and_default(self):
        pi = json.loads((self.root / "pi-models.json").read_text())
        pi["providers"]["magpie"] = {"api": "x", "models": [{"id": "old"}]}
        (self.root / "pi-models.json").write_text(json.dumps(pi))
        settings = json.loads((self.root / "pi-settings.json").read_text())
        settings["defaultProvider"] = "magpie"
        settings["defaultModel"] = "old/removed"
        (self.root / "pi-settings.json").write_text(json.dumps(settings))

        models.sync_pi(self.context())

        pi = json.loads((self.root / "pi-models.json").read_text())
        self.assertNotIn("magpie", pi["providers"])
        settings = json.loads((self.root / "pi-settings.json").read_text())
        self.assertEqual(
            (settings["defaultProvider"], settings["defaultModel"]),
            ("llm-router", RAW["id"]),
        )

    def test_omp_retires_legacy_magpie_provider_and_roles(self):
        yaml = YAML()
        models_path = self.root / "omp-models.yml"
        parsed = yaml.load(models_path.read_text())
        parsed["providers"]["magpie"] = {"api": "x", "models": [{"id": "old"}]}
        with models_path.open("w") as output:
            yaml.dump(parsed, output)
        config_path = self.root / "omp-config.yml"
        parsed = yaml.load(config_path.read_text())
        parsed["modelRoles"]["default"] = "magpie/codex/gpt-6.2-sol"
        parsed["modelRoles"]["fast"] = "magpie/deepseek/deepseek-flash"
        with config_path.open("w") as output:
            yaml.dump(parsed, output)

        models.sync_omp(self.context())

        parsed = yaml.load(models_path.read_text())
        self.assertNotIn("magpie", parsed["providers"])
        parsed = yaml.load(config_path.read_text())
        self.assertEqual(parsed["modelRoles"]["default"], "llm-router/" + RAW["id"])
        self.assertEqual(parsed["modelRoles"]["fast"], "llm-router/" + RAW["id"])

    def test_omp_keeps_other_providers_and_roles(self):
        self.sync_all()

        yaml = YAML()
        parsed = yaml.load((self.root / "omp-models.yml").read_text())
        self.assertIn("other", parsed["providers"])
        self.assertEqual(
            parsed["providers"]["llm-router"]["models"][0]["id"], RAW["id"]
        )
        settings = yaml.load((self.root / "omp-config.yml").read_text())
        self.assertEqual(settings["theme"], "dark")
        self.assertEqual(settings["modelRoles"]["default"], "llm-router/" + RAW["id"])
        self.assertEqual(settings["modelRoles"]["fast"], "other/m")

    def test_omp_generation_failure_leaves_both_files_intact(self):
        paths = [self.root / name for name in ("omp-config.yml", "omp-models.yml")]
        before = [path.read_bytes() for path in paths]
        self.cli.side_effect = [
            subprocess.CompletedProcess([], 0),
            subprocess.CompletedProcess([], 1, stderr="generation failed"),
        ]
        with self.assertRaisesRegex(RuntimeError, "generation failed"):
            models.sync_omp(self.context())
        self.assertEqual([path.read_bytes() for path in paths], before)

    def test_dsh_installs_generated_route_in_profile_without_one(self):
        path = self.root / "dsh" / "profiles" / "desktop" / "cordis.patch.yml"
        path.write_text("- id: mine\n  config: {enabled: true}\n")
        models.sync_dsh(self.context())
        items = {item["id"]: item for item in YAML().load(path.read_text())}
        self.assertTrue(items["mine"]["config"]["enabled"])
        self.assertEqual(items["llm-pi-ai"]["name"], "@deepseek-ai/dsh-llm-pi-ai")
        self.assertIn("llm-router", items["llm-pi-ai"]["config"]["providers"])
        self.assertEqual(
            items["agent-default-model"]["config"]["provider"], "llm-router"
        )
        self.assertNotIn("web-search-deepseek", items)

    def test_external_omp_and_dsh_defaults_survive(self):
        omp = self.root / "omp-config.yml"
        omp.write_text("modelRoles:\n  default: other/m:high\n  fast: other/n\n")
        dsh = self.root / "dsh/profiles/web/cordis.patch.yml"
        dsh.parent.mkdir()
        dsh.write_text(
            "- id: agent-default-model\n  config: {provider: other, model: custom}\n"
        )
        self.sync_all()
        self.assertEqual(
            YAML().load(omp.read_text())["modelRoles"],
            {"default": "other/m:high", "fast": "other/n"},
        )
        default, route = YAML().load(dsh.read_text())
        self.assertEqual(default["config"], {"provider": "other", "model": "custom"})
        self.assertIn("llm-router", route["config"]["providers"])

    def test_codex_hands_chosen_effort_to_magpie(self):
        (self.root / "codex").mkdir(parents=True, exist_ok=True)
        (self.root / "codex" / "config.toml").write_text(
            'model_reasoning_effort = "xhigh"\n', encoding="utf-8"
        )
        self.codex_default_level = "medium"
        models.sync_codex(self.context())

        catalog = json.loads(
            (self.root / "codex" / "llm-router-models.json").read_text()
        )
        self.assertEqual(catalog["models"][0]["default_reasoning_level"], "medium")
        profile = tomllib.loads(
            (self.root / "codex" / "llm-router.config.toml").read_text()
        )
        self.assertEqual(profile["model_reasoning_effort"], "medium")
        seed = self.codex_seed
        self.assertEqual(seed["model_reasoning_effort"], "xhigh")

    def test_codex_clears_chosen_effort_when_base_has_none(self):
        (self.root / "codex").mkdir(parents=True, exist_ok=True)
        (self.root / "codex" / "llm-router.config.toml").write_text(
            'model = "old/removed"\nmodel_reasoning_effort = "max"\n',
            encoding="utf-8",
        )
        models.sync_codex(self.context())

        seed = self.codex_seed
        self.assertNotIn("model_reasoning_effort", seed)
        profile = tomllib.loads(
            (self.root / "codex" / "llm-router.config.toml").read_text()
        )
        self.assertNotIn("model_reasoning_effort", profile)

    def test_second_sync_is_idempotent(self):
        self.sync_all()
        before = {
            p: p.read_bytes()
            for p in self.root.rglob("*")
            if p.is_file() and p.name != "secret"
        }
        self.sync_all()
        for path, content in before.items():
            self.assertEqual(path.read_bytes(), content, str(path))

    def test_another_default_provider_is_left_alone(self):
        settings = json.loads((self.root / "pi-settings.json").read_text())
        settings["defaultProvider"] = "other"
        settings["defaultModel"] = "m"
        (self.root / "pi-settings.json").write_text(json.dumps(settings))
        models.sync_pi(self.context())
        again = json.loads((self.root / "pi-settings.json").read_text())
        self.assertEqual(
            (again["defaultProvider"], again["defaultModel"]), ("other", "m")
        )


if __name__ == "__main__":
    unittest.main()
