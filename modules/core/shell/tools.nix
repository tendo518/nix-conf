{
  flake.modules.home."core/shell/tools" =
    { lib, pkgs, ... }:
    {
      home.packages =
        with pkgs;
        [
          # --- Core Utilities ---
          gnused # GNU sed (stream editor)
          gnugrep # GNU grep (text search)
          gawk # GNU awk (pattern scanning and processing language)
          which # Locate a command
          file # Determine file type
          just
          trash-cli
          fastfetch
          unrar
          lsof

          # --- File & Directory Management ---
          tree # Display directory structure as a tree
          gdu # Disk usage analyzer with console interface
          fd # A simple, fast and user-friendly alternative to 'find'

          # --- Archiving & Compression ---
          zip # Pack and unpack zip files
          unzip # Extract zip files
          xz # Compress or decompress .xz and .lzma files
          p7zip # 7-Zip file archiver
          gnutar # GNU tar for creating and extracting archives
          zstd # Zstandard compression

          # --- Searching & Filtering ---
          ripgrep # A line-oriented search tool that recursively searches for a regex pattern
          jq # Command-line JSON processor
          yq-go # Command-line YAML, JSON and XML processor

          # --- Networking ---
          aria2 # Lightweight multi-protocol & multi-source command-line download utility
          socat # Multipurpose relay (SOcket CAT)
          nmap # Network discovery and security auditing tool
          caddy # Web server with automatic HTTPS
          gnupg # GNU Privacy Guard for encryption and signing
          rsync # A fast, versatile, remote (and local) file-copying tool
          curlFull # Transfer data with URLs
          httpie # Command-line HTTP client

          # --- System Monitoring ---
          htop # Interactive process viewer

          # --- Development & Code ---
          tokei # Displays statistics about your code
          bat # A cat(1) clone with wings

          tealdeer # A very fast implementation of tldr in Rust

          # --- Miscellaneous ---
          tmux # Terminal multiplexer
          zellij # Another terminal workspace with batteries included
          nb # in terminal note taking

          dysk
          rlwrap
          # easy to use tui calculator
          libqalculate
        ]
        # Linux ships the GNU userland already; only macOS keeps the uutils replacements.
        ++ lib.optionals stdenv.hostPlatform.isDarwin [
          uutils-coreutils-noprefix
          uutils-findutils
          uutils-diffutils
        ];
    };
}
