# ❄️ Tendo's Nix Configuration

> A modular, multi-machine Nix Flake for NixOS and macOS.

## How modules fit together

Modules are organized by **capability**. Selecting a capability once can
enable both its system and Home Manager modules on the target platform.

### Discovery and registration

[`flake.nix`](flake.nix) uses `import-tree` to discover Nix files and
`flake-parts` to assemble the flake. Files in [`modules/`](modules/) register
implementations under `flake.modules.<namespace>.<name>`. The registered name
lets a module keep its identity even when its file moves.

The same name can appear in several namespaces. The target platform determines
which ones the [builder](flake/_lib/host-builder.nix) considers.

| Target | System | Home Manager |
| --- | --- | --- |
| NixOS | `nixos` | `home` and `homeNixOS` |
| macOS | `darwin` | `home` and `homeDarwin` |

### Selection and composition

The builder resolves the same selection in each applicable namespace.

- An entry like `group` in `modules` selects the exact name `group` and every
  name starting with `group/`. New modules such as `group/feature` join the
  selection automatically.
- `excludeModules` uses the same matching rule to remove individual modules
  or entire groups. Overlapping selections load each module only once per
  namespace.
- Included names must match on the target platform. Exclusions can match on
  any platform. Unknown names fail during evaluation.

NixOS or nix-darwin merges the selected system modules, while Home Manager
merges the shared and platform-specific user modules.
