{
  pkgs,
  lib,
  ...
}: {
  imports = [
    ./hardware.nix
    ./networking.nix
    ./system.nix
    ./nginx.nix
    ../../modules/services/audio-notifications.nix
    ../../modules/services/wow-browser.nix
    ../../modules/services/thinking-with-rifts.nix
    ../../modules/services/doke.nix
    ../../modules/services/expenses.nix
    ../../modules/services/sentinel.nix
    ../../modules/services/websupport-ddns.nix
    ../../modules/services/html-sharing.nix
    (import ../../modules/opencode-projects.nix {
      enable = false;
      projectPaths = [
        "/home/infiniter/services/vite-portfolio"
        "/home/infiniter/services/shift-distributor"
      ];
      projectNames = {
        vite-portfolio = "Portfolio development";
        shift-distributor = "Shift development";
      };
      opencodePkg = pkgs.opencode;
      createUser = false;
      user = "infiniter";
      group = null;
      home = "/home/infiniter";
      gitUserName = "Viktor Nagy (opencode)";
      gitUserEmail = "viktor.nagy1995@gmail.com";
    })
  ];

  # Enroll once with `sudo tailscale up --netfilter-mode=off --ssh=false --accept-routes=false`.
  # Keep NixOS in charge of filtering and use the existing OpenSSH service.
  services.tailscale = {
    enable = true;
    openFirewall = false;
    useRoutingFeatures = "none";
    extraSetFlags = ["--netfilter-mode=off" "--ssh=false" "--accept-routes=false"];
  };

  services.infiniter.sentinel.domain = "hetzner-status.infiniter.tech";
  services.infiniter.htmlSharing = {
    enable = true;
    directory = "/var/www/html-sharing";
  };

  services.infiniter.websupportDDNS = {
    enable = true;
    zone = "infiniter.tech";
    records = ["html"];
  };

  # Allow the nixpi user and the t3os laptop to connect directly to this host.
  users.users.infiniter.openssh.authorizedKeys.keys = [
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIMcxBodMurVsakhLxTMpSqnxrSXOI3Wmo++9MoQpNr42 infiniter@nixpi"
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIIiPrjLZuth4JExb3aK8+41DRb773SIRBahBh9X0lPKU viktor@t3os-1"
  ];

  # Keep the installed host's compatibility version when updating Nixpkgs.
  system.stateVersion = "24.11";
  services.hermes-agent.settings = {
    model.default = lib.mkForce "gpt-5.5";
  };
}
