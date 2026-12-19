{
  flake.modules.nixos."system/fhs-compat/vscode-remote" =
    { lib, pkgs, ... }:
    {
      systemd.tmpfiles.settings."10-vscode-remote-ssh-workaround" = {
        "/usr/lib64/".d = { };
        "/usr/lib64/libstdc++.so.6"."L+" = {
          argument = "${lib.getLib pkgs.stdenv.cc.cc}/lib/libstdc++.so.6";
        };
      };
    };
}
