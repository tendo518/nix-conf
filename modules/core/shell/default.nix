{
  flake.modules.home."core/shell" =
    {
      config,
      userContext,
      ...
    }:
    {
      home.shellAliases = {
        exa = "eza";
        l = "eza --git --group --time-style=long-iso";
        ll = "l -l";
        la = "l -a";
        lla = "l -la";
        # use rm and mv with caution
        rm = "rm -iv";
        mv = "mv -iv";
        cpr = "rsync --archive -hh --partial --info=stats1,progress2 --modify-window=1";
        mvr = "rsync --archive -hh --partial --info=stats1,progress2 --modify-window=1 --remove-source-files";
      };

      programs.fish = {
        enable = true;
        interactiveShellInit = ''
          if isatty stdin
            set -gx GPG_TTY (tty)
          end
          # Suppress the default welcome banner on every interactive start.
          set -g fish_greeting
        '';
        shellAbbrs = {
          g = "git";
          v = "vim";
          s = "sudo";
          which = "command -v";
          ".." = "cd ..";
          "..." = "cd ../..";
          "...." = "cd ../../..";
          del = "trash";
        };
      };

      programs.zsh = {
        enable = userContext.shell == "zsh";
        enableCompletion = true;
        completionInit = ''
          mkdir -p "${config.xdg.cacheHome}/zsh"
          zstyle ':completion:*' cache-path "${config.xdg.cacheHome}/zsh/zcompcache"
          autoload -U compinit && compinit -d "${config.xdg.cacheHome}/zsh/zcompdump-$ZSH_VERSION"
        '';
        syntaxHighlighting.enable = true;
        autosuggestion.enable = true;
        dotDir = "${config.xdg.configHome}/zsh";
        history = {
          size = 10000;
          path = "${config.xdg.stateHome}/zsh/history";
        };
      };

      programs.eza = {
        enable = true;
        git = true;
        icons = "auto";
      };

      programs.direnv = {
        enable = true;
        nix-direnv.enable = true;
      };

      programs.zoxide.enable = true;

      programs.fzf = {
        enable = true;
        defaultOptions = [
          "--height=60%"
          "--layout=reverse"
          "--border=rounded"
          "--info=inline"
        ];
      };

      programs.starship = {
        enable = true;
        presets = [ "plain-text-symbols" ];
        settings.hostname.ssh_only = false;
      };
    };

  flake.modules.homeNixOS."core/shell" = {
    programs.fish.shellAbbrs = {
      sctl = "sudo systemctl";
      sctlu = "systemctl --user";
    };
  };
}
