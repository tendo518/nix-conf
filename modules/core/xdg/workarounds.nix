{
  flake.modules.home."core/xdg/workarounds" =
    { lib, config, ... }:
    let
      inherit (config) xdg;
    in
    {
      # XDG Base Directory environment variables for applications that don't natively support it
      # Based on Arch Wiki: https://wiki.archlinux.org/title/XDG_Base_Directory
      home.sessionVariables = {
        ACKRC = "${xdg.configHome}/ack/ackrc";
        AWS_CONFIG_FILE = "${xdg.configHome}/aws/config";
        AWS_SHARED_CREDENTIALS_FILE = "${xdg.configHome}/aws/credentials";
        AZURE_CONFIG_DIR = "${xdg.dataHome}/azure";
        BASH_COMPLETION_USER_FILE = "${xdg.configHome}/bash-completion/bash_completion";
        BOGOFILTER_DIR = "${xdg.dataHome}/bogofilter";
        BUNDLE_USER_CACHE = "${xdg.cacheHome}/bundle";
        BUNDLE_USER_CONFIG = "${xdg.configHome}/bundle/config";
        BUNDLE_USER_PLUGIN = "${xdg.dataHome}/bundle";
        C3270PRO = "${xdg.configHome}/c3270/config";
        CALCHISTFILE = "${xdg.cacheHome}/calc_history";
        CD_BOOKMARK_FILE = "${xdg.configHome}/cd-bookmark/bookmarks";
        CGDB_DIR = "${xdg.configHome}/cgdb";
        CONAN_USER_HOME = "${xdg.configHome}";
        CRAWL_DIR = "${xdg.dataHome}/crawl/";
        CUDA_CACHE_PATH = "${xdg.cacheHome}/nv";
        DOCKER_CONFIG = "${xdg.configHome}/docker";
        DOT_SAGE = "${xdg.configHome}/sage";
        DVDCSS_CACHE = "${xdg.dataHome}/dvdcss";
        ELECTRUMDIR = "${xdg.dataHome}/electrum";
        ELINKS_CONFDIR = "${xdg.configHome}/elinks";
        ELM_HOME = "${xdg.configHome}/elm";
        EM_CACHE = "${xdg.cacheHome}/emscripten/cache";
        EM_CONFIG = "${xdg.configHome}/emscripten/config";
        EM_PORTS = "${xdg.dataHome}/emscripten/cache";
        FFMPEG_DATADIR = "${xdg.configHome}/ffmpeg";
        GHCUP_USE_XDG_DIRS = "true";
        GNUPGHOME = "${xdg.dataHome}/gnupg";
        GOMODCACHE = "${xdg.cacheHome}/go/mod";
        GOPATH = "${xdg.dataHome}/go";
        GRADLE_USER_HOME = "${xdg.dataHome}/gradle";
        GRC_PREFS_PATH = "${xdg.configHome}/gnuradio/grc.conf";
        GR_PREFS_PATH = "${xdg.configHome}/gnuradio";
        GTK2_RC_FILES = "${xdg.configHome}/gtk-2.0/gtkrc:${xdg.configHome}/gtk-2.0/gtkrc.mine";
        GTK_RC_FILES = "${xdg.configHome}/gtk-1.0/gtkrc";
        ICEAUTHORITY = "${xdg.cacheHome}/ICEauthority";
        IMAPFILTER_HOME = "${xdg.configHome}/imapfilter";
        INPUTRC = "${xdg.configHome}/readline/inputrc";
        IPFS_PATH = "${xdg.dataHome}/ipfs";
        IRBRC = "${xdg.configHome}/irb/irbrc";
        JULIAUP_DEPOT_PATH = "${xdg.dataHome}/julia";
        JULIA_DEPOT_PATH = "${xdg.dataHome}/julia:$JULIA_DEPOT_PATH";
        K9SCONFIG = "${xdg.configHome}/k9s";
        KDEHOME = "${xdg.configHome}/kde";
        KSCRIPT_CACHE_DIR = "${xdg.cacheHome}/kscript";
        KUBECACHEDIR = "${xdg.cacheHome}/kube";
        KUBECONFIG = "${xdg.configHome}/kube/config";
        LEDGER_FILE = "${xdg.dataHome}/hledger.journal";
        LEIN_HOME = "${xdg.dataHome}/lein";
        LYNX_CFG = "${xdg.configHome}/lynx.cfg";
        MACHINE_STORAGE_PATH = "${xdg.dataHome}/docker-machine";
        MAILCAPS = "${xdg.configHome}/mailcap";
        MAVEN_OPTS = "-Dmaven.repo.local=${xdg.dataHome}/maven/repository";
        MAXIMA_USERDIR = "${xdg.configHome}/maxima";
        MC_CONFIG_DIR = "${xdg.configHome}/minio-client";
        MEDNAFEN_HOME = "${xdg.configHome}/mednafen";
        MINIKUBE_HOME = "${xdg.dataHome}/minikube";
        MIX_XDG = "true";
        MOST_INITFILE = "${xdg.configHome}/mostrc";
        MPLAYER_HOME = "${xdg.configHome}/mplayer";
        MYSQL_HISTFILE = "${xdg.dataHome}/mysql_history";
        NUGET_PACKAGES = "${xdg.cacheHome}/NuGetPackages";
        OCTAVE_HISTFILE = "${xdg.cacheHome}/octave-hsts";
        OCTAVE_SITE_INITFILE = "${xdg.configHome}/octave/octaverc";
        OLLAMA_MODELS = "${xdg.dataHome}/ollama/models";
        OMNISHARPHOME = "${xdg.configHome}/omnisharp";
        OPAMROOT = "${xdg.dataHome}/opam";
        PARALLEL_HOME = "${xdg.configHome}/parallel";
        PASSWORD_STORE_DIR = "${xdg.dataHome}/pass";
        PGPASSFILE = "${xdg.configHome}/pg/pgpass";
        PGSERVICEFILE = "${xdg.configHome}/pg/pg_service.conf";
        PHIVE_HOME = "${xdg.dataHome}/phive";
        PHP_HISTFILE = "${xdg.stateHome}/php/history";
        PLATFORMIO_CORE_DIR = "${xdg.dataHome}/platformio";
        PLTUSERHOME = "${xdg.dataHome}/racket";
        PSQLRC = "${xdg.configHome}/pg/psqlrc";
        PSQL_HISTORY = "${xdg.stateHome}/psql_history";
        RBENV_ROOT = "${xdg.dataHome}/rbenv";
        RECOLL_CONFDIR = "${xdg.configHome}/recoll";
        REDISCLI_HISTFILE = "${xdg.dataHome}/redis/rediscli_history";
        REDISCLI_RCFILE = "${xdg.configHome}/redis/redisclirc";
        RENPY_MULTIPERSISTENT = "${xdg.dataHome}/renpy_shared";
        RENPY_PATH_TO_SAVES = "${xdg.dataHome}/renpy";
        RLWRAP_HOME = "${xdg.dataHome}/rlwrap";
        SCREENRC = "${xdg.configHome}/screen/screenrc";
        SDKMAN_DIR = "${xdg.dataHome}/sdkman";
        SINGULARITY_CACHEDIR = "${xdg.cacheHome}/singularity";
        SINGULARITY_CONFIGDIR = "${xdg.configHome}/singularity";
        SOLARGRAPH_CACHE = "${xdg.cacheHome}/solargraph";
        SPACEMACSDIR = "${xdg.configHome}/spacemacs";
        SQLITE_HISTORY = "${xdg.stateHome}/sqlite_history";
        STARSHIP_CACHE = "${xdg.cacheHome}/starship";
        STARSHIP_CONFIG = "${xdg.configHome}/starship.toml";
        TASKDATA = "${xdg.dataHome}/task";
        TASKRC = "${xdg.configHome}/task/taskrc";
        TEXMACS_HOME_PATH = "${xdg.stateHome}/texmacs";
        TRAVIS_CONFIG_PATH = "${xdg.configHome}/travis";
        TS3_CONFIG_DIR = "${xdg.configHome}/ts3client";
        TUF_ROOT = "${xdg.dataHome}/sigstore/root";
        UNCRUSTIFY_CONFIG = "${xdg.configHome}/uncrustify/uncrustify.cfg";
        UNISON = "${xdg.dataHome}/unison";
        VAGRANT_ALIAS_FILE = "${xdg.dataHome}/vagrant/aliases";
        VAGRANT_HOME = "${xdg.dataHome}/vagrant";
        W3M_DIR = "${xdg.stateHome}/w3m";
        WAKATIME_HOME = "${xdg.configHome}/wakatime";
        WGETRC = "${xdg.configHome}/wgetrc";
        WINEPREFIX = "${xdg.dataHome}/wineprefixes/default";
        WOLFRAM_USERBASE = "${xdg.configHome}/Wolfram";
        X3270PRO = "${xdg.configHome}/x3270/config";
        XINITRC = "${xdg.configHome}/X11/xinitrc";
        XSERVERRC = "${xdg.configHome}/X11/xserverrc";
        ZDOTDIR = "${xdg.configHome}/zsh";
        _JAVA_OPTIONS = "-Djava.util.prefs.userRoot=${xdg.configHome}/java";
        _Z_DATA = "${xdg.dataHome}/z";
      };

      # Maven fails even for unrelated projects if --settings names a missing file.
      home.sessionVariablesExtra = ''
        if [ -r "${xdg.configHome}/maven/settings.xml" ]; then
          export MAVEN_ARGS="--settings ${xdg.configHome}/maven/settings.xml"
        fi
      '';

      xdg.configFile."wgetrc".text = ''
        hsts-file = ${xdg.stateHome}/wget-hsts
      '';

      home.activation.createXdgDirs = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
        run mkdir -p -m 0700 "${xdg.dataHome}/gnupg"
        run mkdir -p \
          "${xdg.configHome}"/{aws,docker,kube,pg,readline,zsh} \
          "${xdg.dataHome}"/{go,julia,wineprefixes} \
          "${xdg.cacheHome}"/{go,zsh} \
          "${xdg.stateHome}/zsh"
      '';
    };
}
