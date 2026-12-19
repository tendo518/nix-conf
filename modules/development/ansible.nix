{
  flake.modules.home."development/ansible" =
    { config, pkgs, ... }:
    let
      inherit (config) xdg;
    in
    {
      home.packages = with pkgs; [
        ansible
        ansible-lint
      ];

      home.sessionVariables = {
        ANSIBLE_HOME = "${xdg.configHome}/ansible";
        ANSIBLE_CONFIG = "${xdg.configHome}/ansible/ansible.cfg";
        ANSIBLE_GALAXY_CACHE_DIR = "${xdg.cacheHome}/ansible/galaxy_cache";
        ANSIBLE_LOCAL_TEMP = "${xdg.cacheHome}/ansible/tmp";
        ANSIBLE_SSH_CONTROL_PATH_DIR = "${xdg.cacheHome}/ansible/cp";
        ANSIBLE_ASYNC_DIR = "${xdg.cacheHome}/ansible_async";
      };
    };
}
