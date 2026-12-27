{
  config,
  inputs,
  lib,
  ...
}: let
  inherit (config.flake.modules) darwin;
  hm = inputs.home-manager-darwin;
  platform = "aarch64-darwin";
  hosts = {
    sensory = {
      username = "Viktor";
      modules = [darwin.work];
      homeModules = [../darwin/home/keybind-launcher.nix];
      neruConfig = ../darwin/configuration/neru/sensory/config.toml;
    };
    personal = {
      username = "viktornagy";
      modules = [];
      neruConfig = ../darwin/configuration/neru/config.toml;
    };
  };
  homeArgs = host: {
    inherit inputs;
    inherit (host) username;
    userHome = "/Users/${host.username}";
  };
  homeModules = host: [../darwin/home] ++ (host.homeModules or []);
  mkMac = _: host: let
    args = homeArgs host;
  in
    inputs.nix-darwin.lib.darwinSystem {
      specialArgs = {
        inherit (inputs) self;
        inherit (args) username userHome;
        inherit (host) neruConfig;
      };
      modules =
        [
          inputs.neru.darwinModules.default
          {nixpkgs.overlays = [inputs.neru.overlays.default];}
          ../darwin/configuration
          darwin.workstation
          hm.darwinModules.home-manager
          {
            nixpkgs.hostPlatform = platform;
            users.users.${args.username}.home = args.userHome;
            home-manager = {
              backupFileExtension = "save";
              extraSpecialArgs = args;
              users.${args.username}.imports = homeModules host;
            };
          }
        ]
        ++ host.modules;
    };
  mkHome = name: host:
    lib.nameValuePair "${host.username}@${name}" (hm.lib.homeManagerConfiguration {
      pkgs = inputs.nixpkgs-darwin.legacyPackages.${platform};
      extraSpecialArgs = homeArgs host;
      modules = homeModules host;
    });
in {
  flake = {
    darwinConfigurations = lib.mapAttrs mkMac hosts;
    homeConfigurations = lib.mapAttrs' mkHome hosts;
    darwinPackages = config.flake.darwinConfigurations.sensory.pkgs;
  };
}
