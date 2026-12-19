{
  flake.modules.nixos."desktop/default-apps" = {
    # Common MIME type associations
    xdg.mime.defaultApplications = {
      # Browser
      "text/html" = "firefox.desktop";
      "application/xhtml+xml" = "firefox.desktop";
      "application/xml" = "firefox.desktop";
      "application/rdf+xml" = "firefox.desktop";
      "application/rss+xml" = "firefox.desktop";
      "text/xml" = "firefox.desktop";
      "x-scheme-handler/http" = "firefox.desktop";
      "x-scheme-handler/https" = "firefox.desktop";
      "x-scheme-handler/ftp" = "firefox.desktop";
      "x-scheme-handler/about" = "firefox.desktop";

      # Text / code editor
      "text/plain" = "code.desktop";
      "text/css" = "code.desktop";
      "application/json" = "code.desktop";
      "application/x-shellscript" = "code.desktop";
      "text/x-python" = "code.desktop";
      "text/x-nix" = "code.desktop";
      "text/markdown" = "code.desktop";

      # Media player
      "audio/*" = "mpv.desktop";
      "video/*" = "mpv.desktop";
      "audio/mp3" = "mpv.desktop";
      "audio/mp4" = "mpv.desktop";
      "video/mp4" = "mpv.desktop";
      "video/x-matroska" = "mpv.desktop";

      # Terminal
      "application/x-terminal-emulator" = "com.mitchellh.ghostty.desktop";
    };

    xdg.mime.removedAssociations = {
      "application/pdf" = "firefox.desktop";
    };
  };

  flake.modules.homeNixOS."desktop/default-apps" = {
    # Default terminal emulator
    xdg.terminal-exec = {
      enable = true;
      settings = {
        default = [ "com.mitchellh.ghostty.desktop" ];
      };
    };
  };

  # Configure default applications for document types using duti
  flake.modules.darwin."desktop/default-apps" =
    {
      config,
      pkgs,
      lib,
      ...
    }:
    let
      primaryUser = lib.escapeShellArg config.system.primaryUser;
      typeBundle = "Nix Development File Types.app";
      typeNamespace = "local.nix-conf.development-file-types";
      undeclaredExtensions = [
        "nix"
        "vim"
        "tsx"
        "jsx"
        "scss"
        "sass"
        "less"
        "config"
        "env"
        "dockerfile"
        "dockerignore"
        "gitignore"
        "gitattributes"
      ];
      developmentTypes = pkgs.writeTextDir "Applications/${typeBundle}/Contents/Info.plist" (
        lib.generators.toPlist { escape = true; } {
          CFBundleIdentifier = typeNamespace;
          CFBundleName = "Nix Development File Types";
          CFBundlePackageType = "APPL";
          CFBundleVersion = "1";
          LSBackgroundOnly = true;
          # Imported types serve as a fallback when no installed app exports a type.
          UTImportedTypeDeclarations = map (extension: {
            UTTypeIdentifier = "${typeNamespace}.${extension}";
            UTTypeConformsTo = [ "public.plain-text" ];
            UTTypeTagSpecification."public.filename-extension" = [ extension ];
          }) undeclaredExtensions;
        }
      );
    in
    {
      environment.systemPackages = [
        pkgs.duti
        developmentTypes
      ];

      system.activationScripts.postActivation.text = lib.mkAfter ''
        echo "Setting default applications..."

        # Activation scripts run as root, but LaunchServices associations are
        # per-user. Run duti in the primary user's GUI session.
        run_as_user() {
          /bin/launchctl asuser "$(/usr/bin/id -u -- ${primaryUser})" \
            /usr/bin/sudo --user=${primaryUser} -- "$@"
        }

        # duti needs a declared UTI to set a default for an extension.
        lsregister=/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister
        if ! run_as_user "$lsregister" -f ${lib.escapeShellArg "/Applications/Nix Apps/${typeBundle}"}; then
          echo "warning: failed to register development file types" >&2
        fi

        # Set default app by UTI
        set_default() {
          local bundle_id="$1"
          local uti="$2"
          if ! run_as_user ${lib.getExe pkgs.duti} -s "$bundle_id" "$uti" all; then
            echo "warning: failed to set $uti handler to $bundle_id" >&2
          fi
        }

        # Resolve the preferred UTI for a filename extension.
        set_ext() {
          local bundle_id="$1"
          local ext="$2"
          if ! run_as_user ${lib.getExe pkgs.duti} -s "$bundle_id" ".$ext" all; then
            echo "warning: failed to set .$ext handler to $bundle_id" >&2
          fi
        }

        # ============================================================
        # CotEditor - Plain-text files
        # ============================================================
        COTEDITOR="com.coteditor.CotEditor"
        set_default "$COTEDITOR" "public.plain-text"   # .txt
        set_ext "$COTEDITOR" "txt"

        # ============================================================
        # VSCode - Source code files
        # ============================================================
        VSCODE="com.microsoft.VSCode"

        set_default "$VSCODE" "public.source-code"     # generic source code
        set_default "$VSCODE" "public.script"          # generic scripts
        set_default "$VSCODE" "public.shell-script"    # .sh, .bash, .zsh
        set_default "$VSCODE" "public.python-script"   # .py
        set_default "$VSCODE" "public.json"            # .json
        set_default "$VSCODE" "public.yaml"            # .yaml, .yml
        set_default "$VSCODE" "public.xml"             # .xml
        set_default "$VSCODE" "net.daringfireball.markdown"  # .md

        # Programming languages by extension
        for extension in ${lib.escapeShellArgs undeclaredExtensions} rs go lua toml ts js css conf ini; do
          set_ext "$VSCODE" "$extension"
        done

        # ============================================================
        # Firefox - PDF viewer
        # ============================================================
        FIREFOX="org.mozilla.firefox"
        set_default "$FIREFOX" "com.adobe.pdf"

        # ============================================================
        # IINA - Video player
        # ============================================================
        IINA="com.colliderli.iina"

        # Video formats
        for extension in mp4 mkv webm avi mov wmv flv m4v mpeg mpg 3gp; do
          set_ext "$IINA" "$extension"
        done
        # Note: .ts excluded (conflicts with TypeScript)

        # Audio formats
        for extension in mp3 flac wav aac ogg m4a wma opus; do
          set_ext "$IINA" "$extension"
        done

        echo "Default applications configured."
      '';
    };
}
