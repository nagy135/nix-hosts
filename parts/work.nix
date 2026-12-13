{
  inputs,
  lib,
  ...
}: {
  # Keep the optional tools next to the shared packages in the Darwin profile.
  flake.modules.darwin = {
    workstation.options.fleet.extraPackages = lib.mkOption {
      type = lib.types.listOf lib.types.package;
      default = [];
      description = "Additional workstation packages for this host.";
    };
    work = {pkgs, ...}: {
      fleet.extraPackages = with pkgs; [
        inputs.nixpkgs-azure.legacyPackages.${pkgs.stdenv.hostPlatform.system}.azure-cli
        kubectl
        kubelogin
        lens
      ];
    };
  };
}
