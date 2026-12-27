# Shared inputs for the upstream LLM router modules. Not a flake module:
# import-tree skips files whose names start with an underscore.
{
  config,
  pkgs,
  lib,
}:
let
  homeDir = config.home.homeDirectory;
  configDir = config.xdg.configHome;

  sync = pkgs.writers.writePython3 "llm-router-models" {
    libraries = with pkgs.python3Packages; [
      ruamel-yaml
      tomlkit
    ];
    doCheck = false;
  } (builtins.readFile ./_llm_router_models.py);

  settings = {
    provider = "llm-router";
    name = "LLM Router";
    root = "http://100.81.243.74:3425";
    v1 = "http://100.81.243.74:3425/v1";
    modelsUrl = "http://100.81.243.74:3425/v1/models";
    secretPath = config.age.secrets.llm-router-api-key.path;
    cat = "${pkgs.coreutils}/bin/cat";
    magpie = "${lib.getExe pkgs.magpie-cli}";
    agentVersions = {
      claude = pkgs.llm-agents.claude-code.version;
      dsh = pkgs.llm-agents.dsh.version;
      opencode = pkgs.llm-agents.opencode.version;
    };
    preferredModel = "";
    dshDir = "${homeDir}/.dsh";
    paths = {
      piModels = "${homeDir}/.pi/agent/models.json";
      piSettings = "${homeDir}/.pi/agent/settings.json";
      ompModels = "${homeDir}/.omp/agent/models.yml";
      ompConfig = "${homeDir}/.omp/agent/config.yml";
      opencodeSettings = "${configDir}/opencode/opencode.json";
      claudeSettings = "${homeDir}/.claude/settings.json";
      codexProfile = "${configDir}/codex/llm-router.config.toml";
      codexCatalog = "${configDir}/codex/llm-router-models.json";
    };
  };

  settingsFile = pkgs.writeText "llm-router-models.json" (builtins.toJSON settings);
  command = pkgs.writeShellScriptBin "llm-router-models" ''
    exec ${sync} ${settingsFile} "$@"
  '';
in
{
  inherit command settingsFile;
}
