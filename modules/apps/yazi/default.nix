{
  flake.modules.home."apps/yazi" =
    {
      pkgs,
      ...
    }:
    let
      plyPython = pkgs.python3.withPackages (ps: [
        ps.numpy
        ps.pillow
      ]);
      plyRenderer = pkgs.writeShellScriptBin "yazi-ply-render" ''
        exec ${plyPython}/bin/python3 ${./plugins/ply-preview/render.py} "$@"
      '';
    in
    {
      home.packages = [ plyRenderer ];

      home.shellAliases.y = "yazi";
      programs.yazi = {
        enable = true;
        enableFishIntegration = true;
        shellWrapperName = "ycd";
        settings = {
          mgr = {
            # Hide parent directory pane (leftmost panel)
            ratio = [
              0
              3
              4
            ];
            # Show symlink targets after filenames
            show_symlink = true;
            # Show hidden files by default
            show_hidden = true;
            # Keep 5 files of context above/below cursor when scrolling
            scrolloff = 5;
            # Show file sizes in the file list
            linemode = "size";
            # Directories first, alphabetical, case-insensitive
            sort_by = "alphabetical";
            sort_dir_first = true;
            sort_sensitive = false;
          };
          preview = {
            # 2-space tab width in code preview
            tab_size = 2;
            # No line wrapping in code preview
            wrap = "no";
            # Image render cap. image-fill resizes to actual pane pixels via
            # cell_size; this only caps ya.image_show, so set high to let
            # maximized panes fill. Fallback (no cell_size) also uses this.
            max_width = 9999;
            max_height = 9999;
          };
          plugin = {
            # Upscale small images to fill the preview pane
            # (the built-in image previewer only downscales)
            prepend_previewers = [
              {
                url = "*.ply";
                run = "ply-preview";
              }
              {
                mime = "image/*";
                run = "image-fill";
              }
            ];
          };
        };

        keymap = {
          # Using `manager.prepend_keymap` is silently ignored.
          mgr.prepend_keymap = [
            {
              # T: maximize/restore preview pane
              run = "plugin toggle-pane -- max-preview";
              on = [ "T" ];
              desc = "Maximize or restore the preview pane";
            }
            {
              # <C-t>: hide/show preview pane (t is a prefix key for tabs in default keymap)
              run = "plugin toggle-pane -- min-preview";
              on = [ "<C-t>" ];
              desc = "Show or hide the preview pane";
            }
          ];
        };

        plugins."toggle-pane" = ./plugins/toggle-pane;
        plugins."image-fill" = ./plugins/image-fill;
        plugins."ply-preview" = ./plugins/ply-preview;
      };
    };
}
