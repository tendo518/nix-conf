{
  flake.modules.homeNixOS."desktop/backup" =
    { config, pkgs, ... }:
    let
      dir = "${config.xdg.configHome}/restic/documents";
      repositoryFile = "${dir}/repository";
      passwordFile = "${dir}/password";
    in
    {
      services.restic.enable = true;
      services.restic.backups.documents = {
        inherit repositoryFile passwordFile;
        paths = [ config.xdg.userDirs.documents ];
      };

      systemd.user.services.restic-backups-documents.Unit = {
        ConditionFileNotEmpty = [
          repositoryFile
          passwordFile
        ];
        OnFailure = "documents-backup-failed.service";
      };

      systemd.user.services.documents-backup-failed = {
        Unit.Description = "Report a failed Documents backup";
        Service = {
          Type = "oneshot";
          ExecStart = ''${pkgs.libnotify}/bin/notify-send -u critical "Documents backup failed" "Check journalctl --user -u restic-backups-documents"'';
        };
      };
    };
}
