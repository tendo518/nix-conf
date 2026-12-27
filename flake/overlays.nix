{ inputs, ... }:
let
  local = import ../packages;
  # These named overlays also expose the upstream package outside Darwin.
  withUpstream =
    name: final: prev:
    { ${name} = prev.${name}; } // local.${name} final prev;
in
{
  flake.overlays = local // {
    ticktick = withUpstream "ticktick";
    zotero = withUpstream "zotero";

    llm-agents = final: _prev: {
      llm-agents = inputs.llm-agents.packages.${final.stdenv.hostPlatform.system};
    };

    # pr-tracker: nixpkgs#607145 target=nixos-unstable package=qq
    qq = final: prev: prev.lib.optionalAttrs prev.stdenv.hostPlatform.isLinux {
      qq = prev.qq.overrideAttrs (old: {
        buildInputs = (old.buildInputs or [ ]) ++ [ final.nettle_3 ];
      });
    };
  };
}
