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
  };
}
