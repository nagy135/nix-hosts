{
  config,
  pkgs,
  ...
}: {
  assertions = [
    {
      assertion = config.networking.hostName == "hetzner";
      message = "Thinking with Rifts and its DNS record belong on Hetzner.";
    }
  ];

  # Relay for two players. It holds the rooms in memory and hands frames over, nothing is stored.
  # `npm run deploy` in the game checkout restarts it when its bundle changed.
  systemd.services.thinking-with-rifts-api = {
    description = "Thinking with Rifts co-op relay";
    wantedBy = ["multi-user.target"];
    after = ["network.target"];
    unitConfig.ConditionPathExists = "/var/www/portal/current/api/server.mjs";
    environment = {
      NODE_ENV = "production";
      HOST = "127.0.0.1";
      PORT = "8790";
      ALLOWED_ORIGINS = "https://portal.infiniter.tech";
      # The two players talk through the coturn of wow-browser.nix when they cannot connect directly.
      TURN_SECRET_FILE = "/run/credentials/thinking-with-rifts-api.service/turn-secret";
      TURN_URLS = "stun:wow-api.infiniter.tech:3478,turn:wow-api.infiniter.tech:3478?transport=udp,turn:wow-api.infiniter.tech:3478?transport=tcp";
    };
    serviceConfig = {
      User = "infiniter";
      Group = "users";
      WorkingDirectory = "/var/www/portal/current";
      ExecStart = "${pkgs.nodejs_24}/bin/node /var/www/portal/current/api/server.mjs";
      Restart = "on-failure";
      RestartSec = 3;
      # On SIGTERM it tells the players to come back and is gone within two seconds.
      TimeoutStopSec = 10;
      NoNewPrivileges = true;
      CapabilityBoundingSet = "";
      LockPersonality = true;
      PrivateDevices = true;
      PrivateTmp = true;
      ProtectControlGroups = true;
      ProtectHome = true;
      ProtectKernelModules = true;
      ProtectKernelTunables = true;
      ProtectSystem = "strict";
      RestrictAddressFamilies = ["AF_INET" "AF_INET6" "AF_UNIX"];
      RestrictNamespaces = true;
      MemoryMax = "256M";
      UMask = "0077";
      LoadCredential = "turn-secret:/var/lib/wow-voice/turn-secret";
    };
  };
  services.nginx.virtualHosts."portal-api.infiniter.tech" = {
    enableACME = true;
    forceSSL = true;
    locations."/" = {
      proxyPass = "http://127.0.0.1:8790";
      proxyWebsockets = true;
      # The relay limits sockets and guesses per address and believes only this header.
      # It pings every 20 s and drops silent lines itself.
      extraConfig = ''
        proxy_set_header X-Real-IP $remote_addr;
        proxy_read_timeout 1h;
        proxy_send_timeout 1h;
        client_max_body_size 8k;
      '';
    };
  };

  # Static Vite/Three.js game. `npm run deploy` in the game checkout switches the release.
  services.nginx.virtualHosts."portal.infiniter.tech" = {
    enableACME = true;
    forceSSL = true;
    root = "/var/www/portal/current";

    # The bundle carries the physics engine and the models are plain glTF:
    # both shrink to about a third. Baked light and voice are compressed already.
    extraConfig = ''
      gzip on;
      gzip_vary on;
      gzip_comp_level 5;
      gzip_min_length 1024;
      gzip_types application/javascript text/javascript text/css application/json image/svg+xml font/ttf model/gltf-binary;
    '';

    # The bundled relay is executed by systemd, not served as a game asset.
    locations."^~ /api/".return = "404";

    # Models, light and voice keep stable names, so they revalidate after a release switch.
    locations."/" = {
      tryFiles = "$uri $uri/ =404";
      extraConfig = ''
        add_header Cache-Control "no-cache";
      '';
    };

    # Vite fingerprints these bundles.
    locations."^~ /assets/" = {
      tryFiles = "$uri =404";
      extraConfig = ''
        add_header Cache-Control "public, max-age=31536000, immutable";
      '';
    };
  };

  services.infiniter.websupportDDNS.records = ["portal" "portal-api"];
  services.infiniter.fleet.apps = {
    "portal.infiniter.tech".name = "Thinking with Rifts";
    "portal-api.infiniter.tech" = {
      name = "Thinking with Rifts relay";
      healthPath = "/health";
      unit = "thinking-with-rifts-api";
    };
  };
  systemd.tmpfiles.rules = [
    "d /var/www/portal 0755 infiniter users -"
    "d /var/www/portal/releases 0755 infiniter users -"
  ];
}
