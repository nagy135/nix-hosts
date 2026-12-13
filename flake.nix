{
  description = "Viktor's Macs and NixOS fleet";

  inputs = {
    # Update Linux and Darwin independently.
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    nixpkgs-darwin.url = "github:NixOS/nixpkgs/nixpkgs-unstable";
    flake-parts = {
      url = "github:hercules-ci/flake-parts";
      inputs.nixpkgs-lib.follows = "nixpkgs";
    };
    import-tree.url = "github:vic/import-tree";

    # Update CLI tools independently of the base system.
    t3code-nixpkgs.url = "github:NixOS/nixpkgs/master";
    claude-nixpkgs.url = "github:NixOS/nixpkgs/master";
    codex-nixpkgs.url = "github:NixOS/nixpkgs/master";
    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    hermes-agent = {
      url = "github:NousResearch/hermes-agent";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    nixos-hardware = {
      url = "github:NixOS/nixos-hardware";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    nvf = {
      url = "github:notashelf/nvf";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # Keep Azure CLI on the cached package before the Invoke 3 incompatibility.
    nixpkgs-azure.url = "github:NixOS/nixpkgs/34ca302a9572963c02e385c056be37c85ff51b77";
    # Keep Atuin on 18.23.0 while 18.24.4's AI session tests fail on Darwin.
    nixpkgs-atuin.url = "github:NixOS/nixpkgs/5adc50831c259f87faeb09ddf930d43597197473";

    nix-darwin = {
      url = "github:LnL7/nix-darwin";
      inputs.nixpkgs.follows = "nixpkgs-darwin";
    };

    nvf-darwin = {
      url = "github:notashelf/nvf";
      inputs.nixpkgs.follows = "nixpkgs-darwin";
    };

    home-manager-darwin = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs-darwin";
    };

    neru = {
      url = "github:y3owk1n/neru";
      inputs.nixpkgs.follows = "nixpkgs-darwin";
    };
  };

  outputs = inputs:
    inputs.flake-parts.lib.mkFlake {inherit inputs;} {
      imports = [
        inputs.flake-parts.flakeModules.modules
        (inputs.import-tree ./parts)
      ];
      systems = ["aarch64-darwin" "aarch64-linux" "x86_64-linux"];
    };
}
