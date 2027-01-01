{
  flake.modules.home."network/ssh/client" = { config, lib, ... }: {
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

    # OpenSSH rejects a ~/.ssh/config that is not owned by the user or root.
    # home-manager would link it into the Nix store, whose owner can be
    # remapped (e.g. in a sandbox) and then fails that check. Install the
    # generated config as a regular, user-owned file instead.
    home.file.".ssh/config".enable = lib.mkForce false;
    home.activation.sshConfig = lib.hm.dag.entryAfter [ "linkGeneration" ] ''
      run mkdir -p "$HOME/.ssh"
      run install -m 600 ${config.home.file.".ssh/config".source} "$HOME/.ssh/.config.hm-tmp"
      run mv -f "$HOME/.ssh/.config.hm-tmp" "$HOME/.ssh/config"
    '';

    # Host-specific SSH entries are agenix-managed so addresses never enter
    # the Nix store. programs.ssh includes this fragment from ~/.ssh/config.
    age.secrets.ssh-hosts = {
      file = ../../../secrets/ssh-hosts.age;
      path = "${config.home.homeDirectory}/.ssh/ssh-hosts.conf";
      mode = "0400";
    };
  };
}
