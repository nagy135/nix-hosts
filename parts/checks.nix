{
  config,
  inputs,
  lib,
  ...
}: let
  inherit (config.flake) darwinConfigurations homeConfigurations nixosConfigurations;
in {
  perSystem = {system, ...}: let
    pkgs =
      (
        if system == "aarch64-darwin"
        then inputs.nixpkgs-darwin
        else inputs.nixpkgs
      ).legacyPackages.${
        system
      };
  in {
    formatter = pkgs.writeShellApplication {
      name = "nix-fmt";
      runtimeInputs = [pkgs.alejandra];
      text = "exec alejandra .";
    };
    checks =
      if system == "aarch64-darwin"
      then
        lib.mapAttrs (_: c: c.system) darwinConfigurations
        // lib.mapAttrs' (name: c: lib.nameValuePair ("home-" + builtins.replaceStrings ["@"] ["-"] name) c.activationPackage) homeConfigurations
      else
        lib.mapAttrs (_: c: c.config.system.build.toplevel)
        (lib.filterAttrs (_: c: c.pkgs.stdenv.hostPlatform.system == system) nixosConfigurations)
        // lib.optionalAttrs (system == "aarch64-linux") {
          nixzero-image = nixosConfigurations.nixzero.config.system.build.sdImage;
        };
  };
}
