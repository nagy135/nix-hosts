{
  pkgs,
  codex,
  claude-code,
  ...
}: let
  # Pin the standalone server release to match the desktop client.
  t3code = pkgs.callPackage ../../pkgs/t3code-server.nix {};
in {

  system.stateVersion = "25.11";
  time.timeZone = "Europe/Berlin";

  nix.gc = {
    automatic = true;
    dates = "weekly";
    options = "--delete-older-than 30d";
  };
  services.journald.extraConfig = "SystemMaxUse=512M";

  imports = [
    ./hardware.nix
    ./networking.nix
    ./nginx.nix
    ../../modules/system/base.nix
    ../../modules/services/nextcloud.nix
    ../../modules/services/uptime-dashboard.nix
    ../../modules/services/sentinel.nix
    ../../modules/services/agent-office.nix
    ../../modules/services/system-status.nix
    ../../modules/services/websupport-ddns.nix
    ../../modules/services/fitness-ai.nix
    ../../modules/services/wiki-around-me.nix
    ../../modules/services/travel-planner.nix
    ../../modules/services/secret-share.nix
    ../../modules/services/quick-translator.nix
    ../../modules/services/single-site-creator.nix
  ];

  # Dedicated Zero build key: Nix store protocol only, without shell access.
  users.users.root.openssh.authorizedKeys.keys = [
    ''restrict,command="/run/current-system/sw/bin/nix-daemon --stdio" ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAILjIxy5FM6spzJ3engHa6k6KwVRlM5p0hJAmONtdJEi+ nixzero Nix build worker''
  ];

  # Use the existing OpenSSH service over Tailscale; enroll interactively once
  # with `sudo tailscale up --netfilter-mode=off`. No auth keys belong here.
  services.tailscale = {
    enable = true;
    openFirewall = false;
    useRoutingFeatures = "none";
    # Keep NixOS in charge of filtering; SSH is already allowed. Tailscale's
    # default netfilter mode otherwise accepts all traffic on tailscale0.
    extraSetFlags = ["--netfilter-mode=off" "--ssh=false" "--accept-routes=false"];
  };

  # Retire the manually deployed Compose stack on the next nixpi switch.
  # Keep the SQLite volume and checkout for recovery. Never run user-owned
  # Compose files as root or reset unrelated Tailscale Serve endpoints.
  systemd.services.retire-audio-notifications = {
    description = "Retire the old nixpi Audio Notifications deployment";
    wantedBy = ["multi-user.target"];
    requires = ["docker.service" "tailscaled.service"];
    after = ["docker.service" "tailscaled.service"];
    path = [pkgs.docker pkgs.tailscale pkgs.jq];
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
    };
    script = ''
      config=$(tailscale serve status --json)
      if jq -e 'any(.Web["nixpi.tail6650cb.ts.net:8444"].Handlers["/"]; .Proxy == "http://127.0.0.1:8787")' <<< "$config" >/dev/null; then
        tailscale serve --https=8444 off
      fi
      for service in server kokoro; do
        ids=$(docker ps -aq \
          --filter label=com.docker.compose.project.working_dir=/home/infiniter/services/audio-notifications \
          --filter label=com.docker.compose.service="$service")
        for id in $ids; do
          docker update --restart=no "$id"
          docker stop "$id"
        done
      done
    '';
  };

  # T3 Connect uses cloudflared from PATH; keep its tunnel client managed by Nix.
  # Kitty's terminal definition lets SSH shells redraw input correctly.
  environment.systemPackages = [t3code codex claude-code pkgs.cloudflared pkgs.stow pkgs.delta pkgs.glab pkgs.kitty.terminfo];

  # Desktop SSH connections download a standalone t3 helper into ~/.t3.
  # It needs the standard Linux loader even when the service is Nix-packaged.
  programs.nix-ld.enable = true;

  systemd.services.t3code = {
    description = "T3 Code server";
    wantedBy = ["multi-user.target"];
    wants = ["network-online.target"];
    after = ["network-online.target"];
    environment.HOME = "/home/infiniter";
    path = [pkgs.openssh "/run/current-system/sw" "/etc/profiles/per-user/infiniter"];
    serviceConfig = {
      User = "infiniter";
      WorkingDirectory = "/home/infiniter";
      # The Mac connects through an SSH forward over Tailscale.
      ExecStart = "${t3code}/bin/t3 serve --host 127.0.0.1 --port 3773";
      Restart = "on-failure";
      RestartSec = 5;
      UMask = "0077";
    };
  };

  # The dashboard moved here from status.infiniter.tech, which is Sentinel now.
  services.infiniter.fleet.apps."status.infiniter.tech".id = "nixpi/sentinel";
  services.infiniter.fleet.apps."service/t3code" = {
    name = "T3 Code";
    access = "tailscale";
    accessUrl = "https://nixpi.tail6650cb.ts.net:8443/";
    localUrl = "http://127.0.0.1:3773/";
    unit = "t3code";
  };
  services.infiniter.fleet.setupUnits = ["retire-audio-notifications"];

  boot.initrd.systemd.tpm2.enable = false;

  services.infiniter.systemStatus.enable = false;

  services.infiniter.websupportDDNS = {
    enable = true;
    zone = "infiniter.tech";
    records = [
      "bread"
      "fit"
      "fit-api"
      "speech"
      "conversation"
      "relay"
      "fish"
      "docsheet"
      "omw"
      "spore"
      "recipes"
      "guitar"
      "timer"
      "autoblog"
    ];
  };

  hardware.deviceTree.overlays = [
    {
      name = "nixpi-active-cooler";
      filter = "rpi-5-b.dtb";
      dtsText = ''
        /dts-v1/;
        /plugin/;

        / {
          compatible = "raspberrypi,5-model-b";

          fragment@0 {
            target = <&fan>;
            __overlay__ {
              status = "okay";
            };
          };

          fragment@1 {
            target = <&rp1_pwm1>;
            __overlay__ {
              status = "okay";
            };
          };
        };
      '';
    }
  ];
}
