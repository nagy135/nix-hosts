{ config, ... }: let
  frontend = "doke.infiniter.tech";
  api = "doke-api.infiniter.tech";
  port = "13077";
  release = "/var/www/doke/current";
in {
  assertions = [
    {
      assertion = config.networking.hostName == "hetzner";
      message = "DOKE runtime and DNS belong on Hetzner.";
    }
  ];

  systemd.services.doke-api = {
    description = "DOKE shared graffiti street";
    wantedBy = ["multi-user.target"];
    after = ["network.target"];
    # The release script controls the artwork handoff and restarts the API.
    restartIfChanged = false;
    unitConfig.ConditionPathExists = "${release}/doke-api";
    environment = {
      DOKE_DATABASE = "/var/lib/doke-api/street.sqlite";
      DOKE_LISTEN = "127.0.0.1:${port}";
      DOKE_ORIGINS = "https://${frontend}";
    };
    serviceConfig = {
      ExecStart = "${release}/doke-api";
      DynamicUser = true;
      StateDirectory = "doke-api";
      StateDirectoryMode = "0700";
      Restart = "on-failure";
      RestartSec = 2;
      NoNewPrivileges = true;
      PrivateTmp = true;
      ProtectHome = true;
      ProtectSystem = "strict";
      RestrictAddressFamilies = ["AF_INET" "AF_INET6" "AF_UNIX"];
      MemoryMax = "1G";
    };
  };

  # Each WebSocket uses a client connection and one upstream connection.
  # Leave room for 300 artists, asset downloads and the other virtual hosts.
  services.nginx.eventsConfig = "worker_connections 4096;";

  services.nginx.virtualHosts = {
    ${frontend} = {
      enableACME = true;
      forceSSL = true;
      root = "${release}/public";
      locations."/" = {
        tryFiles = "$uri $uri/ =404";
        extraConfig = ''
          add_header Cache-Control "no-cache";
        '';
      };
      locations."^~ /assets/" = {
        tryFiles = "$uri =404";
        extraConfig = ''
          add_header Cache-Control "public, max-age=31536000, immutable";
        '';
      };
    };
    ${api} = {
      enableACME = true;
      forceSSL = true;
      locations."/" = {
        proxyPass = "http://127.0.0.1:${port}";
        proxyWebsockets = true;
        extraConfig = ''
          proxy_read_timeout 75s;
        '';
      };
    };
  };

  services.infiniter.websupportDDNS.records = ["doke" "doke-api"];
  services.infiniter.fleet.apps = {
    ${frontend}.name = "Doke";
    ${api} = {
      name = "Doke API";
      healthPath = "/healthz";
      unit = "doke-api";
    };
  };
  systemd.tmpfiles.rules = [
    "d /var/www/doke 0755 root root -"
    "d /var/www/doke/releases 0755 root root -"
  ];
}
