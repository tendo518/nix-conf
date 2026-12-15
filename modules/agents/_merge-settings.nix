pkgs:
pkgs.writers.writePython3 "merge-agent-settings" {
  libraries = with pkgs.python3Packages; [
    tomlkit
    ruamel-yaml
  ];
} (builtins.readFile ./_merge-settings.py)
