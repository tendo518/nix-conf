{
  perSystem =
    { pkgs, lib, ... }:
    let
      mergeSettings = import ../modules/agents/_merge-settings.nix pkgs;
      python = pkgs.python3.withPackages (p: [
        p.rich
        p.typer
        p.pyqt6
      ]);
    in
    {
      checks = {
        agent-settings = pkgs.runCommand "check-agent-settings" { nativeBuildInputs = [ pkgs.yq-go ]; } ''
          echo '{"sandbox":{"mode":"enforce"},"enabled":true,"notify":"off","tools":[]}' > defaults
          for format in json toml yml; do
            file="settings.$format"
            yq -n -o "$format" '.model = "mock" | .sandbox.mode = "old" | .sandbox.extra = true | .tools = ["old"]' > "$file"
            ${mergeSettings} "$file" defaults
            yq -e -o json -p "$format" '
              .model == "mock" and .sandbox.mode == "enforce" and .sandbox.extra and
              (.tools | kind) == "seq" and (.tools | length) == 0
            ' "$file"
            grep -Fq '"off"' "$file"
            test "$(stat -c %a "$file")" = 600
            cp "$file" first
            ${mergeSettings} "$file" defaults
            cmp "$file" first

            echo '[' > "$file"
            if ${mergeSettings} "$file" defaults 2>/dev/null; then exit 1; fi
            grep -Fxq '[' "$file"
          done
          echo 'providers = [{name = "one"}, {name = "two"}]' > settings.toml
          ${mergeSettings} settings.toml defaults
          yq -e -p toml -o json '.enabled and .providers[1].name == "two"' settings.toml
          printf 'model: one\n---\nmodel: two\n' > settings.yml
          if ${mergeSettings} settings.yml defaults 2>/dev/null; then exit 1; fi
          grep -Fxq 'model: one' settings.yml
          touch "$out"
        '';

        agent-llm-router-models =
          pkgs.runCommand "check-agent-llm-router-models"
            {
              nativeBuildInputs = [
                (pkgs.python3.withPackages (p: [
                  p.ruamel-yaml
                  p.tomlkit
                ]))
              ];
            }
            ''
              python3 ${../modules/agents/_llm_router_models_test.py} ${../modules/agents/_llm_router_models.py}
              touch "$out"
            '';
      }
      // lib.optionalAttrs pkgs.stdenv.hostPlatform.isLinux {
        mihomo-ctl = pkgs.runCommand "check-mihomo-ctl" { } ''
          export HOME="$TMPDIR"
          export FONTCONFIG_FILE=${pkgs.fontconfig.out}/etc/fonts/fonts.conf
          ${python}/bin/python -B ${../modules/network/mihomo}/test_mihomo_ctl.py
          touch "$out"
        '';
      };
    };
}
