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
    libraries = with pkgs.python3Packages; [ ruamel-yaml ];
    doCheck = false;
  } (builtins.readFile ./_llm_router_models.py);

  # Codex's own system prompt, from the catalog bundled with the installed
  # Codex. The custom catalog entries need the same field; OpenAI's tool
  # modes and capabilities stay out of it.
  codexInstructions =
    pkgs.runCommand "llm-router-codex-instructions"
      {
        nativeBuildInputs = [ pkgs.jq ];
      }
      ''
        export CODEX_HOME="$TMPDIR/codex"
        mkdir -p "$CODEX_HOME"
        ${lib.getExe pkgs.llm-agents.codex} debug models --bundled \
          | jq -er '.models[0].base_instructions | select(length > 0)' > "$out"
      '';

  settings = {
    provider = "llm-router";
    name = "LLM Router";
    root = "http://100.81.243.74:3425";
    v1 = "http://100.81.243.74:3425/v1";
    modelsUrl = "http://100.81.243.74:3425/v1/models";
    secretPath = config.age.secrets.llm-router-api-key.path;
    cat = "${pkgs.coreutils}/bin/cat";
    codexInstructions = toString codexInstructions;
    preferredModel = "";
    dshDir = "${homeDir}/.dsh";
    paths = {
      piModels = "${homeDir}/.pi/agent/models.json";
      piSettings = "${homeDir}/.pi/agent/settings.json";
      ompModels = "${homeDir}/.omp/agent/models.yml";
      ompConfig = "${homeDir}/.omp/agent/config.yml";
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
