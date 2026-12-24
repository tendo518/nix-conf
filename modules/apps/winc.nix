{
  flake.modules.home."apps/winc" =
    { lib, pkgs, ... }:
    {
      home.packages = [
        pkgs.winc
      ]
      # Launch the stable Home Manager copy so Dock associates the process
      # with the app bundle pinned there.
      ++ lib.optional pkgs.stdenv.hostPlatform.isDarwin (
        lib.hiPrio (
          pkgs.writeShellScriptBin "winc" ''
            exec "$HOME/Applications/Home Manager Apps/winc.app/Contents/MacOS/winc" "$@"
          ''
        )
      );

      # Winc stores user settings in ~/.config/winc/config.json.
      xdg.configFile."winc/config.json".text = builtins.toJSON {
        editor = {
          font = "\"Lilex\", \"Sarasa Mono SC\", \"Symbols Nerd Font\", \"Noto Color Emoji\", monospace";
          size = 14;
          fontLigatures = true;
          minimap = true;
          renderLineEndings = false;
          inlineDiagnostics = true;
          hoverAbove = true;
          previewImagesOnHover = true;
          bracketPairGuides = "active";
          diffInline = false;
        };
        ui = {
          size = 13;
          backgroundOpacity = 15;
        };
        update.autoCheck = false;
        terminal.enabled = true;
        git = {
          enabled = true;
          commitHistory = true;
          commitTree = true;
          combinedDiff = false;
        };
        remote = {
          enabled = true;
          serverDir = ".local/share/winc-server";
        };
        keyboard.keymap = "vscode";
        files = {
          trimTrailingWhitespace = true;
          insertFinalNewline = true;
        };
        lsp = {
          enabled = true;
          autoStart = true;
        };
        debug.enabled = true;
        plugins.enabled = true;
      };
    };
}
