{
  config,
  inputs,
  ...
}: let
  inherit (inputs) nixpkgs home-manager nixos-hardware;
  inherit (config.flake.modules) nixos;
  mkServer = hostName: system: hermesDomain: modules: let
    codexPkgs = inputs.codex-nixpkgs.legacyPackages.${system};
    claudePkgs = import inputs.claude-nixpkgs {
      inherit system;
      config.allowUnfreePredicate = package: nixpkgs.lib.getName package == "claude-code";
    };
  in
    nixpkgs.lib.nixosSystem {
      inherit system;
      specialArgs = {
        inherit hermesDomain;
        inherit (inputs.t3code-nixpkgs.legacyPackages.${system}) t3code;
        codex =
          if hostName == "nixpi"
          then codexPkgs.callPackage ../pkgs/codex-bin.nix {}
          else codexPkgs.codex;
        claude-code = claudePkgs.claude-code.override {
          manifest = nixpkgs.lib.importJSON ../pkgs/claude-code-manifest.zst.json;
        };
      };
      modules = modules ++ [nixos.server {networking.hostName = hostName;}];
    };
in {
  flake.modules = {
    nixos.server = {
      imports = [
        nixos.editor
        home-manager.nixosModules.home-manager
        inputs.hermes-agent.nixosModules.default
        ../modules/users.nix
        ../modules/services/fleet-monitoring.nix
        ../modules/system/login-banner.nix
        ../modules/services/hermes.nix
      ];
      home-manager = {
        useGlobalPkgs = true;
        useUserPackages = true;
        users.infiniter = import ../home.nix;
      };
    };
  };
  flake.nixosConfigurations = {
    nixzero = nixpkgs.lib.nixosSystem {
      system = "aarch64-linux";
      modules = [../hosts/nixzero ../modules/services/fleet-monitoring.nix];
    };
    nixpi = mkServer "nixpi" "aarch64-linux" "pi.infiniter.tech" [
      nixos-hardware.nixosModules.raspberry-pi-5
      ../hosts/nixpi
    ];
    hetzner = mkServer "hetzner" "x86_64-linux" "agent.infiniter.tech" [../hosts/hetzner];
  };
}
