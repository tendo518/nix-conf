{
  flake.modules.home."development/rust" =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    let
      inherit (config) xdg;
    in
    {
      home.packages = with pkgs; [
        rustup
        cargo-binstall
      ];

      home.sessionVariables = {
        CARGO_HOME = "${xdg.dataHome}/cargo";
        RUSTUP_HOME = "${xdg.dataHome}/rustup";
        RUSTUP_DIST_SERVER = "https://rsproxy.cn";
        RUSTUP_UPDATE_ROOT = "https://rsproxy.cn/rustup";
      };
      home.sessionPath = [ "${xdg.dataHome}/cargo/bin" ];

      xdg.dataFile."cargo/config.toml".text = ''
        [source.crates-io]
        replace-with = 'rsproxy-sparse'

        [source.rsproxy-sparse]
        registry = "sparse+https://rsproxy.cn/index/"

        [registries.rsproxy]
        index = "https://rsproxy.cn/crates.io-index"

        [net]
        git-fetch-with-cli = true
      '';

      home.activation.createRustupDir = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
        run mkdir -p "${xdg.dataHome}/rustup"
      '';
    };
}
