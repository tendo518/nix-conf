"""Update Nix-owned preferences without discarding Magpie's configuration."""

import json
import sys
from collections.abc import MutableMapping
from io import StringIO
from pathlib import Path
from tempfile import TemporaryDirectory


def merge(current, declared):
    if not isinstance(current, MutableMapping):
        raise ValueError("Settings must be a mapping")
    for key, value in declared.items():
        old = current.get(key)
        if isinstance(value, dict) and isinstance(old, MutableMapping):
            merge(old, value)
        else:
            current[key] = value


def render(path, text, defaults):
    if path.suffix == ".toml":
        import tomlkit
        settings = tomlkit.loads(text)
        merge(settings, json.loads(defaults))
        return tomlkit.dumps(settings)
    if path.suffix == ".yml":
        from ruamel.yaml import YAML
        yaml = YAML()
        # Keep "on" and "off" as strings for YAML 1.1 readers too.
        yaml.preserve_quotes = True
        settings = yaml.load(text) if text.strip() else {}
        merge(settings, yaml.load(defaults))
        output = StringIO()
        yaml.dump(settings, output)
        return output.getvalue()

    settings = json.loads(text) if text.strip() else {}
    merge(settings, json.loads(defaults))
    return json.dumps(settings, ensure_ascii=False, indent=2) + "\n"


path, source = map(Path, sys.argv[1:])
original = path.read_text() if path.exists() else ""
defaults = source.read_text()
try:
    updated = render(path, original, defaults)
except Exception as error:
    # Parser diagnostics may include credentials from the user's file.
    sys.exit(f"Cannot merge settings in {path} ({type(error).__name__})")

if original == updated and not path.is_symlink():
    path.chmod(0o600)
else:
    path.parent.mkdir(parents=True, exist_ok=True)
    with TemporaryDirectory(dir=path.parent) as directory:
        tmp = Path(directory) / path.name
        tmp.write_text(updated)
        tmp.chmod(0o600)
        tmp.replace(path)
