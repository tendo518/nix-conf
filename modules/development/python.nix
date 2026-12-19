{
  flake.modules.home."development/python" =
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
        python3
        ruff
        pixi
      ];
      programs.uv.enable = true;

      home.sessionVariables = {
        MYPY_CACHE_DIR = "${xdg.cacheHome}/mypy";
        PYENV_ROOT = "${xdg.dataHome}/pyenv";
        PYTHON_HISTORY = "${xdg.stateHome}/python_history";
        PYTHONPYCACHEPREFIX = "${xdg.cacheHome}/python";
        PYTHONUSERBASE = "${xdg.dataHome}/python";
        EASYOCR_MODULE_PATH = "${xdg.configHome}/EasyOCR";
        GRIPHOME = "${xdg.configHome}/grip";
        KIVY_HOME = "${xdg.dataHome}/kivy";
        PYTHON_EGG_CACHE = "${xdg.cacheHome}/python-eggs";
        RUFF_CACHE_DIR = "${xdg.cacheHome}/ruff";
        WORKON_HOME = "${xdg.dataHome}/virtualenvs";
      };

      home.activation.createPythonDirs = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
        run mkdir -p "${xdg.cacheHome}/python" "${xdg.stateHome}/python"
      '';
    };
}
