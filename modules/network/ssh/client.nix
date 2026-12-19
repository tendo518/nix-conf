{
  flake.modules.home."network/ssh/client" = { config, ... }: {
    programs.ssh = {
      enable = true;
      enableDefaultConfig = false;
      includes = [ "${config.home.homeDirectory}/.ssh/ssh-hosts.conf" ];
      settings."*" = {
        ControlMaster = "auto";
        ControlPath = "~/.ssh/.control-%C";
        ControlPersist = "10m";
        ServerAliveInterval = 10;
      };
    };

    # Host-specific SSH entries are agenix-managed so addresses never enter
    # the Nix store. programs.ssh includes this fragment from ~/.ssh/config.
    age.secrets.ssh-hosts = {
      file = ../../../secrets/ssh-hosts.age;
      path = "${config.home.homeDirectory}/.ssh/ssh-hosts.conf";
      mode = "0400";
    };
  };
}
