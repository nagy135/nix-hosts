{inputs, ...}: let
  editor = nvf: {pkgs, ...}: {
    _module.args.neovimPackage = (import ../modules/nvf {inherit pkgs nvf;}).neovim;
  };
in {
  flake.modules = {
    darwin.workstation = editor inputs.nvf-darwin;
    nixos.editor = {lib, ...}: {
      imports = [(editor inputs.nvf)];
      nixpkgs.config.allowUnfreePredicate = package:
        builtins.elem (lib.getName package) [
          "nvim-dap-vscode-js"
          "vscode-js-debug"
        ];
    };
  };
}
