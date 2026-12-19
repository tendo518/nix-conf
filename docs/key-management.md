# Key separation and recovery plan

**Status — deferred.** No key material or recipient lists have been changed
as part of this plan. Verify the starting point again before migration.

## Current state

- The [host declarations](../hosts) use the same user public key for SSH.
  That key also has editing access to every file in
  [`secrets.nix`](../secrets/secrets.nix). The declarations only identify
  authorized public keys. They do not show where private copies exist.
- All five host keys currently receive both password files, the Nix GitHub
  token and the SSH alias file. Only Sardine and the operator receive the
  Garage credentials.
- [System accounts](../modules/core/users.nix) and
  [Nix credentials](../modules/core/nix.nix) use system agenix. The
  [SSH client](../modules/network/ssh/client.nix) decrypts aliases as the
  logged-in user through Home Manager. Keep those identities separate.
- [Sardine](topology.md#sardine-reinstallation) uses a regular administrator
  for reinstallation. Its kexec permission is equivalent to root access.

## Proposed keys

| Purpose | Private key location | Where to authorize it |
|---|---|---|
| Daily SSH | One per client device, generated on that device | Regular accounts on the machines that client uses |
| Server deployment | A separate key on the deployment machine | A dedicated deployment account on Sardine |
| Server recovery and reinstall | A separate key on encrypted removable storage | The administrator allowed to run kexec on Sardine |
| Secret editing and recovery | Dedicated SSH Ed25519 key on encrypted removable storage, with an offline backup | Every age file, never an SSH login |
| System decryption | Each host's own SSH host key | Only that host's system secrets |
| Home Manager decryption | Separate local key per user and device, set in Home Manager's `age.identityPaths` | Only that user's SSH aliases on that device |
| Git signing, if used | One signing key per development machine | Git signing keys only |

## Target recipients

Include the offline recovery key in every row. Each file below also has
the indicated recipient. Keep new private keys out of Git and the Nix store.

| Current file | Proposed files | Scope | Additional recipient per file |
|---|---|---|---|
| `tendo-password.age` | `<host>-user-password.age` | Saki, Peace and Sardine, each with its own password | Local host key |
| `root-password.age` | `<host>-root-password.age` | Four NixOS hosts, each with its own password | Local host key |
| `github-nix-token.age` | `<host>-github-nix-token.age` | One revocable token per machine that needs it | Local host key |
| `ssh-hosts.age` | `<host>-ssh-hosts.age` | Only the aliases needed on each client | Local Home Manager key |
| `garage-env.age` | `garage-env.age` | Sardine only | Sardine host key |

Use the full hostname for `<host>`. Keep the existing `passwordSecret`
option for regular users. Update the hard-coded root, token and aliases
paths in the modules linked above at the same time as their recipients.

## Migration order

1. Create and back up the recovery key. Add its public key alongside the
   current recipients, rekey with the existing identity and test recovery
   from the backup. Keep the original identity available.
2. Enroll the new login, deployment and recovery keys alongside the old
   one. Use fresh connections with `IdentitiesOnly=yes`, `ControlPath=none`
   and an explicit identity. Verify sudo and independent console access
   before removing the old authorization.
3. Provision the Home Manager keys locally before switching. Split the
   files one machine at a time and update the corresponding module paths.
   Verify system activation, user login, SSH aliases and service startup.
   Keep the old files until every consumer has migrated.
4. Remove superseded recipients, rekey remaining files and verify again.
   Rotate any values that the old recipients could read from Git history,
   then revoke obsolete tokens and SSH authorizations. Coordinate Garage
   credential rotation with its clients.

## Verification and recovery

- Run `agenix --check` from `secrets/` with the repository's agenix version
  to compare SSH recipients against the rules. Separately test decryption
  with the intended identity and discard plaintext output. A recipient
  check alone does not prove possession of a working private key.
- If activation fails, use the existing session or console to return to
  the known working generation. Keep its ciphertext, identities and
  unrevoked credentials available until the replacement is verified.
- If a device is lost, remove its login keys, revoke its tokens and change
  exposed passwords. [Rekeying](https://github.com/ryantm/agenix#rekeying)
  protects future ciphertext. Old Git revisions remain decryptable with
  old keys. For a compromised server, provision a new trusted host identity
  before activation and skip the same-machine key-copy procedure.
