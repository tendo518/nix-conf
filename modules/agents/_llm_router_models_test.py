#!/usr/bin/env python3
"""Unit tests for _llm_router_models.py (no network, no real configs)."""

import importlib.util
import json
import sys
import tempfile
import unittest
from pathlib import Path

MODULE = sys.argv.pop(1)
SPEC = importlib.util.spec_from_file_location("llm_router_models", MODULE)
models = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(models)

RAW = {
    "id": "qwen-token-plan/deepseek-v4.1-flash-1214",
    "display_name": "DeepSeek V4.1 Flash 1214",
    "context_window": 1000000,
    "max_output_tokens": 384000,
    "modalities": {"input": ["text", "image"], "output": ["text"]},
    "reasoning": True,
    "reasoning_levels": ["low", "high", "max"],
    "pricing": {
        "prompt": "0.0000003",
        "completion": "0.0000012",
        "input_cache_read": "0.000000006",
    },
}


class NormalizeTests(unittest.TestCase):
    def test_normalizes_llm_model(self):
        got = models.normalize(RAW)
        self.assertEqual(got["id"], RAW["id"])
        self.assertEqual(got["name"], "DeepSeek V4.1 Flash 1214")
        self.assertEqual(got["context"], 1000000)
        self.assertEqual(got["output"], 384000)
        self.assertEqual(got["input"], ["text", "image"])
        self.assertEqual(got["efforts"], ["low", "high", "max"])
        self.assertTrue(got["reasoning"])
        self.assertAlmostEqual(got["price"]["input"], 0.3)
        self.assertAlmostEqual(got["price"]["output"], 1.2)
        self.assertAlmostEqual(got["price"]["cacheRead"], 0.006)

    def test_missing_optional_fields(self):
        got = models.normalize({"id": "bare-model"})
        self.assertEqual(got["name"], "bare-model")
        self.assertEqual(got["context"], 0)
        self.assertEqual(got["input"], ["text"])
        self.assertEqual(got["efforts"], [])
        self.assertFalse(got["reasoning"])
        self.assertIsNone(got["price"])

    def test_pi_levels_hidden_are_null(self):
        self.assertEqual(
            models.pi_levels(["low", "high", "max"]),
            {
                "off": None,
                "minimal": None,
                "low": "low",
                "medium": None,
                "high": "high",
                "xhigh": None,
                "max": "max",
            },
        )

    def test_claude_caps_offer_xhigh_for_a_max_model(self):
        self.assertEqual(models.claude_caps(["low", "high", "max"]), "effort,xhigh_effort,max_effort")
        self.assertEqual(models.claude_caps(["high"]), "effort")


class MergeTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        root = Path(self.temp.name)
        self.root = root
        (root / "codex-instructions").write_text("You are Codex.\n", encoding="utf-8")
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
                            {"model": "old/removed", "label": "old", "description": "via llm-router"},
                            {"model": "old2/removed", "label": "old2", "description": "via magpie"},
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
            "codexInstructions": str(root / "codex-instructions"),
            "preferredModel": "",
            "paths": {
                "piModels": str(root / "pi-models.json"),
                "piSettings": str(root / "pi-settings.json"),
                "ompModels": str(root / "omp-models.yml"),
                "ompConfig": str(root / "omp-config.yml"),
                "claudeSettings": str(root / "claude-settings.json"),
                "codexProfile": str(root / "codex" / "llm-router.config.toml"),
                "codexCatalog": str(root / "codex" / "llm-router-models.json"),
            },
        }
        self.models = [models.normalize(RAW)]
        self.token = "gateway-key"

    def sync_all(self):
        models.sync_pi(self.config, self.models, None)
        models.sync_omp(self.config, self.models, None)
        models.sync_claude(self.config, self.models, self.token, None)
        models.sync_codex(self.config, self.models, self.token, None)
        models.sync_dsh(self.config, self.models, self.token, None)

    def test_only_owned_parts_are_changed(self):
        self.sync_all()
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
        self.assertNotIn("ANTHROPIC_MODEL", claude["env"])
        self.assertEqual(claude["env"]["ANTHROPIC_BASE_URL"], self.config["root"])
        self.assertEqual(claude["model"], RAW["id"])
        self.assertEqual(
            [o["model"] for o in claude["modelPicker"]["options"]],
            ["mine", RAW["id"]],
        )

        self.assertTrue((self.root / "codex" / "llm-router.config.toml").exists())
        catalog = json.loads((self.root / "codex" / "llm-router-models.json").read_text())
        self.assertEqual(catalog["models"][0]["slug"], RAW["id"])
        self.assertEqual(catalog["models"][0]["base_instructions"], "You are Codex.\n")
        import tomllib

        profile = tomllib.loads((self.root / "codex" / "llm-router.config.toml").read_text())
        self.assertEqual(profile["service_tier"], "default")
        self.assertFalse(profile["features"]["apps"])
        # config.toml is never touched: only the profile files are written.
        self.assertFalse((self.root / "codex" / "config.toml").exists())

    def test_dsh_profile_points_at_router(self):
        self.sync_all()
        from ruamel.yaml import YAML

        path = self.root / "dsh" / "profiles" / "desktop" / "cordis.patch.yml"
        parsed = YAML().load(path.read_text())
        pi = next(item for item in parsed if item.get("id") == "llm-pi-ai")
        self.assertEqual(list(pi["config"]["providers"]), ["llm-router"])
        route = pi["config"]["providers"]["llm-router"]
        self.assertEqual(route["apiKeyEnv"], "LLM_ROUTER_GATEWAY_KEY")
        self.assertEqual(route["baseURL"], self.config["v1"])
        self.assertEqual(route["streamIdleTimeoutMs"], 600000)
        self.assertEqual(route["defaultMaxTokens"], 32768)
        self.assertEqual(route["models"][0]["id"], RAW["id"])
        self.assertEqual(route["models"][0]["contextWindow"], RAW["context_window"])
        self.assertEqual(route["models"][0]["input"], ["text", "image"])
        self.assertEqual(
            route["models"][0]["reasoningEfforts"],
            {"low": "low", "high": "high", "max": "max"},
        )
        default = next(item for item in parsed if item.get("id") == "agent-default-model")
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
        self.models = [models.normalize({**RAW, "reasoning_levels": []})]
        models.sync_dsh(self.config, self.models, self.token, None)
        from ruamel.yaml import YAML

        parsed = YAML().load(
            (self.root / "dsh" / "profiles" / "desktop" / "cordis.patch.yml").read_text()
        )
        default = next(item for item in parsed if item.get("id") == "agent-default-model")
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

        models.sync_pi(self.config, self.models, None)

        pi = json.loads((self.root / "pi-models.json").read_text())
        self.assertNotIn("magpie", pi["providers"])
        settings = json.loads((self.root / "pi-settings.json").read_text())
        self.assertEqual(
            (settings["defaultProvider"], settings["defaultModel"]),
            ("llm-router", RAW["id"]),
        )

    def test_omp_retires_legacy_magpie_provider_and_roles(self):
        from ruamel.yaml import YAML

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

        models.sync_omp(self.config, self.models, None)

        parsed = yaml.load(models_path.read_text())
        self.assertNotIn("magpie", parsed["providers"])
        parsed = yaml.load(config_path.read_text())
        self.assertEqual(parsed["modelRoles"]["default"], "llm-router/" + RAW["id"])
        self.assertEqual(parsed["modelRoles"]["fast"], "llm-router/" + RAW["id"])

    def test_omp_keeps_other_providers_and_roles(self):
        self.sync_all()
        from ruamel.yaml import YAML

        yaml = YAML()
        parsed = yaml.load((self.root / "omp-models.yml").read_text())
        self.assertIn("other", parsed["providers"])
        self.assertEqual(parsed["providers"]["llm-router"]["models"][0]["id"], RAW["id"])
        settings = yaml.load((self.root / "omp-config.yml").read_text())
        self.assertEqual(settings["theme"], "dark")
        self.assertEqual(settings["modelRoles"]["default"], "llm-router/" + RAW["id"])
        self.assertEqual(settings["modelRoles"]["fast"], "other/m")

    def test_omp_omits_unknown_model_limits(self):
        self.models = [
            models.normalize({"id": "auto"}),
            models.normalize({"id": "decision", "context_window": 268288}),
        ]
        models.sync_omp(self.config, self.models, None)
        from ruamel.yaml import YAML

        parsed = YAML().load((self.root / "omp-models.yml").read_text())
        entries = parsed["providers"]["llm-router"]["models"]
        self.assertNotIn("contextWindow", entries[0])
        self.assertNotIn("maxTokens", entries[0])
        self.assertEqual(entries[1]["contextWindow"], 268288)
        self.assertNotIn("maxTokens", entries[1])

    def test_model_output_is_clamped_to_context_window(self):
        self.models = [
            models.normalize(
                {"id": "wide-output", "context_window": 64000, "max_output_tokens": 128000}
            )
        ]
        models.sync_pi(self.config, self.models, None)
        models.sync_omp(self.config, self.models, None)
        from ruamel.yaml import YAML

        pi = json.loads((self.root / "pi-models.json").read_text())
        pi_entry = pi["providers"]["llm-router"]["models"][0]
        self.assertEqual(pi_entry["contextWindow"], 64000)
        self.assertEqual(pi_entry["maxTokens"], 64000)
        omp = YAML().load((self.root / "omp-models.yml").read_text())
        omp_entry = omp["providers"]["llm-router"]["models"][0]
        self.assertEqual(omp_entry["contextWindow"], 64000)
        self.assertEqual(omp_entry["maxTokens"], 64000)

    def test_second_sync_is_idempotent(self):
        self.sync_all()
        before = {
            p: p.read_bytes()
            for p in self.root.rglob("*")
            if p.is_file() and p.name not in ("secret", "codex-instructions")
        }
        self.sync_all()
        for path in before:
            self.assertEqual(path.read_bytes(), before[path], str(path))

    def test_another_default_provider_is_left_alone(self):
        settings = json.loads((self.root / "pi-settings.json").read_text())
        settings["defaultProvider"] = "other"
        settings["defaultModel"] = "m"
        (self.root / "pi-settings.json").write_text(json.dumps(settings))
        models.sync_pi(self.config, self.models, None)
        again = json.loads((self.root / "pi-settings.json").read_text())
        self.assertEqual((again["defaultProvider"], again["defaultModel"]), ("other", "m"))


if __name__ == "__main__":
    unittest.main()
