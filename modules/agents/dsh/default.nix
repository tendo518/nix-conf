{
  flake.modules.home."agents/dsh" =
    {
      pkgs,
      lib,
      ...
    }:
    let
      # DSH's minimal preset drives an interactive PTY whose stock interpreter is
      # /bin/bash (Apple bash 3.2, C locale). Non-ASCII input corrupts or stalls
      # until the 300 s timeout (deepseek-harness #3391 / #3522, node-pty#833).
      #
      # Fix at the spawn seam instead of restating the preset: a small plugin
      # (private asset dsh-pty-bash-fix/) shadows ctx.subprocess.spawnTerminal
      # and, only for spawns still naming /bin/bash, swaps in Nix bash, adds
      # --noediting, and injects a UTF-8 child locale. It never restates upstream
      # composition, so preset changes flow through untouched; a spawn that
      # already uses another shell passes through. The plugin source is copied
      # into the store as an ESM package and loaded by an absolute path row.
      #
      # Installed as ~/.dsh/cordis.patch.yml, the home-level user layer: it
      # applies to every profile, outranks the profile patch, and DSH never
      # writes it. This activation owns that whole file (rm + install). Plugins
      # installed through the DSH plugin manager live in the PROFILE layer
      # (profiles/<name>/cordis.patch.yml + package.json), not here, and are
      # untouched. Keep any other home-layer rows in this module as well;
      # hand-edits to the file are overwritten on every switch.
      dshPtyBashFix = pkgs.runCommand "dsh-pty-bash-fix" { } ''
        mkdir -p $out
        cp ${./dsh-pty-bash-fix/package.json} $out/package.json
        cp ${./dsh-pty-bash-fix/index.js} $out/index.js
      '';

      dshHomePatch = pkgs.writeText "dsh-cordis.patch.yml" ''
        - insert:
            - id: pty-bash-fix
              name: ${dshPtyBashFix}/index.js
              config:
                bashPath: ${lib.getExe pkgs.bashInteractive}
      '';
    in
    {
      home.packages = [
        pkgs.llm-agents.dsh
        pkgs.pnpm # needed for dsh plugin
      ];

      # Darwin only: the bug is Apple's /bin/bash 3.2. On Linux /bin/bash is
      # either a modern bash or absent (a separate NixOS startup issue), so the
      # substitution does not belong there.
      home.activation.setupDshHomePatch = lib.mkIf pkgs.stdenv.hostPlatform.isDarwin (
        lib.hm.dag.entryAfter [ "writeBoundary" ] ''
          mkdir -p "$HOME/.dsh"
          rm -f "$HOME/.dsh/cordis.patch.yml"
          install -m 0644 ${dshHomePatch} "$HOME/.dsh/cordis.patch.yml"
        ''
      );
    };
}