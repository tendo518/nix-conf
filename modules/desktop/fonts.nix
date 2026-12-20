let
  sharedPackages =
    pkgs: with pkgs; [
      # icon fonts
      material-design-icons
      noto-fonts
      noto-fonts-color-emoji
      # Keep static CJK fonts because some desktop apps treat variable-font Thin as Regular.
      # Typst < 0.15 also ignored weight changes in variable fonts (typst/typst#185).
      noto-fonts-cjk-sans-static
      noto-fonts-cjk-serif-static
      font-awesome
      sarasa-gothic
      lxgw-wenkai
      lxgw-neoxihei
      inriafonts
      newcomputermodern

      # Install on both platforms; only NixOS sets default sans/serif below.
      (ibm-plex.override {
        families = [
          "mono"
          "sans"
          "sans-sc"
          "serif"
        ];
      })

      # monospace fonts; Sarasa and Nerd Fonts provide Chinese and symbols
      lilex
      victor-mono
      fira-code
      jetbrains-mono
      hack-font
      nerd-fonts.symbols-only
    ];
in
{
  flake.modules.nixos."desktop/fonts" =
    { lib, pkgs, ... }:
    let
      cjkVariants = {
        "zh-HK" = "HK";
        "zh-TW" = "TC";
        ja = "JP";
        ko = "KR";
      };
      cjkRules =
        language: variant:
        lib.concatMapStrings
          (family: ''
            <match target="pattern">
              <test name="lang"><string>${language}</string></test>
              <test name="family" qual="any"><string>Noto ${family} CJK SC</string></test>
              <edit name="family" mode="assign" binding="same">
                <string>Noto ${family} CJK ${variant}</string>
              </edit>
            </match>
          '')
          [
            "Sans"
            "Serif"
            "Sans Mono"
          ];
    in
    {
      fonts.packages = sharedPackages pkgs;

      fonts.fontconfig = {
        enable = true;
        defaultFonts = {
          serif = [
            "IBM Plex Serif"
            "Noto Serif CJK SC"
            "Noto Color Emoji"
          ];
          sansSerif = [
            "IBM Plex Sans"
            "IBM Plex Sans SC"
            "Noto Sans CJK SC"
            "Noto Color Emoji"
          ];
          monospace = [
            "Lilex"
            "Symbols Nerd Font"
            "Sarasa Mono SC"
            "Noto Color Emoji"
          ];
          emoji = [ "Noto Color Emoji" ];
        };
        localConf = ''
          <?xml version='1.0'?>
          <!DOCTYPE fontconfig SYSTEM 'fonts.dtd'>
            <fontconfig>
              <!-- 默认 emoji 字体。 -->
              <match target="pattern">
                  <test name="family" qual="any">
                      <string>emoji</string>
                  </test>
                  <edit name="family" mode="prepend" binding="same">
                      <string>Noto Color Emoji</string>
                  </edit>
              </match>
              <!-- 替换 Apple Color Emoji 字体。 -->
              <match target="pattern">
                  <test name="family" qual="any">
                      <string>Apple Color Emoji</string>
                  </test>
                  <edit name="family" mode="assign" binding="same">
                      <string>Noto Color Emoji</string>
                  </edit>
              </match>
              ${lib.concatStrings (lib.mapAttrsToList cjkRules cjkVariants)}

              <!-- Web Fonts -->
              <match target="pattern">
                  <test qual="any" name="family">
                      <string>ui-monospace</string>
                  </test>
                  <edit name="family" mode="assign" binding="same">
                      <string>monospace</string>
                  </edit>
              </match>

              <match target="pattern">
                  <test qual="any" name="family">
                      <string>ui-sans-serif</string>
                  </test>
                  <edit name="family" mode="assign" binding="same">
                      <string>sans-serif</string>
                  </edit>
              </match>

              <match target="pattern">
                  <test qual="any" name="family">
                      <string>ui-serif</string>
                  </test>
                  <edit name="family" mode="assign" binding="same">
                      <string>serif</string>
                  </edit>
              </match>

              <match target="pattern">
                  <test qual="any" name="family">
                      <string>-apple-system</string>
                  </test>
                  <edit name="family" mode="assign" binding="same">
                      <string>sans-serif</string>
                  </edit>
              </match>
          </fontconfig>
        '';
        hinting.enable = false;
        antialias = true;
        subpixel = {
          rgba = "rgb"; # IPS 屏幕使用 rgb 排列
        };
      };
    };
  flake.modules.darwin."desktop/fonts" =
    { pkgs, ... }:
    {
      fonts.packages = sharedPackages pkgs;
    };
}
