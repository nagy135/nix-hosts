{inputs, ...}: let
  editor = nvf: {pkgs, ...}: {
    _module.args.neovimPackage = (import ../modules/nvf {inherit pkgs nvf;}).neovim;
  };
in {
  flake.modules = {
    darwin.workstation = editor inputs.nvf-darwin;
    nixos.editor = editor inputs.nvf;
  };
}
