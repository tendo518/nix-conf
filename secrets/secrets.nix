let
  # Host SSH public keys (from /etc/ssh/ssh_host_ed25519_key.pub)
  laptop-solar-modoka = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIHE26q8V4hSofUen59THqal9He1WSnJHIwBTIOXrdn9o";
  laptop-solar-chiyoko = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIEXEzZI2Ue7JOvI6Q/6Zmuip04kd8s+vNRiMaYLbqTGP";
  desktop-home-saki = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIOQdSaqg4cgiYXrydHmkw636cKUshB0MxcpmEUTO8wVs";
  # desktop-lab-peace = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIGvSHQz/v6pmRwkrfutwevvH5awMzB+HDqh6geOSPvSG";
  desktop-lab-peace = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIMvB13iPkUSDaGornxY05I1KsHrYgXBqf3nKAuGC0I6I";
  server-lab-sardine = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIF1JuJVebbQQWkbTKzWfwgGtWxAcUpzAy2WQldp8sYsj";
  host-ssh-pubkeys = [
    laptop-solar-modoka
    laptop-solar-chiyoko
    desktop-home-saki
    desktop-lab-peace
    server-lab-sardine
  ];
  # User SSH public keys (from ~/.ssh/id_ed25519.pub)
  tendo = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIKLqKE9nQVet+MSWdtO0mlECDSwJz8md4ZIZgv9y09KR";
in
{
  # List all public keys that should be able to decrypt each secret.
  # Include: your user key (for editing) + host keys (for decryption at boot).
  "tendo-password.age".publicKeys = [ tendo ] ++ host-ssh-pubkeys;
  "root-password.age".publicKeys = [ tendo ] ++ host-ssh-pubkeys;
  "garage-env.age".publicKeys = [
    tendo
    server-lab-sardine
  ];
  "github-nix-token.age".publicKeys = [ tendo ] ++ host-ssh-pubkeys;
  "ssh-hosts.age".publicKeys = [ tendo ] ++ host-ssh-pubkeys;
  "llm-router-api-key.age".publicKeys = [ tendo ] ++ host-ssh-pubkeys;
  # Sunshine Web-UI credentials (hashed, not plaintext): username/salt/password
  # in sunshine_state.json format. Used as Sunshine's managed credentials_file.
  "sunshine-state.age".publicKeys = [ tendo ] ++ host-ssh-pubkeys;
}
