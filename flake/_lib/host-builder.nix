{ lib }:
let
  matches = name: key: name == key || lib.hasPrefix "${name}/" key;

  validateModuleNames =
    label: registries: names:
    let
      allKeys = builtins.concatLists (map builtins.attrNames registries);
      unknown = builtins.filter (name: !(builtins.any (matches name) allKeys)) names;
    in
    lib.assertMsg (unknown == [ ]) "${label}: unknown module(s): ${lib.concatStringsSep ", " unknown}";

  resolveModuleList =
    registry: names: excludeModules:
    let
      keys = builtins.attrNames registry;
      expand = builtins.concatMap (name: builtins.filter (matches name) keys);
      selected = lib.subtractLists (expand excludeModules) (lib.unique (expand names));
    in
    map (key: registry.${key}) selected;

  withClass =
    class: modules:
    map (
      m:
      if builtins.isFunction m then
        args: (m args) // { _class = class; }
      else if builtins.isAttrs m then
        m // { _class = class; }
      else
        m
    ) modules;

  mkHostConfigurations =
    { moduleRegistries, inputs }:
    {
      builder,
      agenixModule,
      hmModule,
      homeBase,
      backupFileExtension,
    }:
    cfg: target:
    let
      systemModules = moduleRegistries.${target} or { };
      platformHome = if target == "nixos" then "homeNixOS" else "homeDarwin";
      homeModules = [
        (moduleRegistries.home or { })
        (moduleRegistries.${platformHome} or { })
      ];
    in
    builtins.mapAttrs (
      name: hostCfg:
      let
        hostContext = {
          hostname = name;
          inherit (hostCfg) user;
        };
        validate = validateModuleNames "host ${name}";
        resolve = registry: resolveModuleList registry hostCfg.modules hostCfg.excludeModules;
      in
      # Exclusions may refer to any platform. Includes must resolve on this host.
      assert validate ([ systemModules ] ++ homeModules) hostCfg.modules;
      assert validate (builtins.attrValues moduleRegistries) hostCfg.excludeModules;
      builder {
        modules = [
          {
            imports = resolve systemModules ++ [
              hmModule
              agenixModule
            ];

            home-manager = {
              useUserPackages = true;
              useGlobalPkgs = true;
              inherit backupFileExtension;
              extraSpecialArgs = {
                inherit inputs hostContext;
                userContext = hostContext.user;
              };
              users.${hostCfg.user.name}.imports = [
                {
                  home = {
                    stateVersion = hostCfg.user.homeStateVersion;
                    username = hostCfg.user.name;
                    homeDirectory = "${homeBase}/${hostCfg.user.name}";
                  };
                }
                inputs.agenix.homeManagerModules.default
              ]
              ++ withClass "homeManager" (builtins.concatMap resolve homeModules);
            };

            networking.hostName = lib.mkDefault name;
            nixpkgs.hostPlatform = hostCfg.hostPlatform;
            system.stateVersion = hostCfg.stateVersion;
            programs.${hostCfg.user.shell}.enable = true;
          }
          (
            { config, options, ... }:
            let
              hostNixpkgs = inputs.${hostCfg.nixpkgsInput};
            in
            {
              nixpkgs = {
                # `nixpkgs.config` is ignored when `nixpkgs.pkgs` is set.
                # Pass config into the import instead, otherwise NixOS
                # rejects setting both options.
                pkgs = import hostNixpkgs {
                  config = {
                    allowUnfree = true;
                  };
                  system = config.nixpkgs.hostPlatform.system;
                };
              }
              // lib.optionalAttrs (options ? nixpkgs && options.nixpkgs ? source) {
                source = hostNixpkgs.outPath;
              };
            }
          )
        ];
        specialArgs = {
          inherit inputs hostContext;
        };
      }
    ) cfg;
in
{
  inherit mkHostConfigurations;
}
