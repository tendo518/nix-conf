let
  common = pkgs: [
    pkgs.llm-agents.herdr-app # desktop GUI, backed by herdr-core
    pkgs.llm-agents.chatgpt
  ];
in
{
  flake.modules.nixos."agents/desktop" =
    { lib, pkgs, ... }:
    {
      environment.systemPackages =
        common pkgs
        ++ lib.optionals pkgs.stdenv.hostPlatform.isx86_64 [
          pkgs.deepseek-harness
        ];
    };

  flake.modules.darwin."agents/desktop" =
    { lib, pkgs, ... }:
    {
      environment.systemPackages = common pkgs ++ [
        pkgs.llm-agents.zcode
        pkgs.deepseek-harness
      ];

      # nix-darwin removes write bits during application sync. Recheck these paths
      # if an update moves the helper to @oai/sky/bin/mac/normal or relocates
      # openai-bundled or Skydive.app.
      system.activationScripts.applications.text = lib.mkAfter ''
        chatgpt_resources="/Applications/Nix Apps/ChatGPT.app/Contents/Resources"

        # ChatGPT preserves the helper's mode when staging it for a cross-directory rename.
        chatgpt_helper="$chatgpt_resources/cua_node/lib/node_modules/@oai/sky/Codex Computer Use.app"
        if [[ -d "$chatgpt_helper" && "$(cd "$chatgpt_helper" && pwd -P)" == "$chatgpt_helper" ]]; then
          /bin/chmod u+w "$chatgpt_helper"
        fi

        # ChatGPT stages Skydive.app for ~/.codex/skydive the same way. The moved
        # directory itself needs write permission for the cross-directory rename.
        chatgpt_skydive="$chatgpt_resources/Skydive.app"
        if [[ -d "$chatgpt_skydive" && "$(cd "$chatgpt_skydive" && pwd -P)" == "$chatgpt_skydive" ]]; then
          /bin/chmod u+w "$chatgpt_skydive"
        fi

        # ChatGPT rewrites plugin manifests and prunes skills in its staging copy.
        chatgpt_marketplace="$chatgpt_resources/plugins/openai-bundled"
        if [[ -d "$chatgpt_marketplace" && "$(cd "$chatgpt_marketplace" && pwd -P)" == "$chatgpt_marketplace" ]]; then
          /bin/chmod -RP u+w "$chatgpt_marketplace"
        fi
      '';
    };
}
