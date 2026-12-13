{
  lib,
  neovimPackage,
  pkgs,
  ...
}: {
  nix.settings.experimental-features = ["nix-command" "flakes"];
  nixpkgs.config.allowUnfreePredicate = package:
    builtins.elem (lib.getName package) [
      "nvim-dap-vscode-js"
      "vscode-js-debug"
    ];

  programs.zsh = {
    enable = true;
    syntaxHighlighting.enable = true;
    enableCompletion = true;
  };

  boot.tmp.cleanOnBoot = true;
  zramSwap.enable = true;
  virtualisation.docker.enable = true;
  services.openssh = {
    enable = true;
    settings = {
      PasswordAuthentication = false;
      PermitRootLogin = "prohibit-password";
    };
  };

  environment.systemPackages = with pkgs; [
    lsd
    ripgrep
    git
    btop
    htop
    dust
    ncdu
    jq
    lazygit
    nh
    nodejs
    neovimPackage
  ];

  security.acme = {
    acceptTerms = true;
    defaults.email = "viktor.nagy1995@gmail.com";
  };
}
