{pkgs, codex, ...}: let
  domain = "natali.infiniter.tech";
  name = "single-site-creator";
  app = "/opt/${name}";
  shared = {
    User = name;
    Group = name;
    WorkingDirectory = app;
    StateDirectory = name;
    StateDirectoryMode = "0700";
    UMask = "0077";
    ProtectHome = "tmpfs";
    BindReadOnlyPaths = ["/home/infiniter/services/${name}:${app}"];
    ProtectSystem = "strict";
    PrivateTmp = true;
    PrivateDevices = true;
    NoNewPrivileges = true;
    ProtectProc = "invisible";
    CapabilityBoundingSet = "";
    RestrictAddressFamilies = ["AF_UNIX" "AF_INET" "AF_INET6"];
  };
in {
  users.groups.${name} = {};
  users.users.${name} = {
    isSystemUser = true;
    group = name;
  };

  systemd.services.${name} = {
    description = "Natali's private website editor";
    wantedBy = ["multi-user.target"];
    environment.ORIGIN = "https://${domain}";
    serviceConfig = shared // {
      ExecStart = "${pkgs.nodejs}/bin/node server.mjs";
      LoadCredential = "login:/etc/nixos/secrets/single-site-creator";
      Restart = "on-failure";
      RestartSec = 3;
      MemoryMax = "256M";
      IPAddressDeny = "any";
      IPAddressAllow = "localhost";
    };
  };

  # Start one Codex process per edit. Only this unit receives local Codex auth.
  systemd.paths.single-site-edit = {
    wantedBy = ["multi-user.target"];
    pathConfig.PathExists = "/var/lib/${name}/pending.json";
  };
  systemd.services.single-site-edit = {
    description = "Build and publish one site revision";
    path = [codex pkgs.coreutils];
    environment = {
      HOME = "/run/single-site-edit";
      CODEX_HOME = "/run/single-site-edit/codex";
    };
    serviceConfig = shared // {
      Type = "oneshot";
      RuntimeDirectory = "single-site-edit";
      RuntimeDirectoryMode = "0700";
      LoadCredential = "auth.json:/home/infiniter/.codex/auth.json";
      ExecStart = "${pkgs.nodejs}/bin/node worker.mjs";
      TimeoutStartSec = "12min";
      MemoryMax = "1G";
      CPUQuota = "150%";
    };
  };

  services.infiniter.websupportDDNS.records = ["natali"];
  services.infiniter.fleet.apps.${domain} = {
    name = "Single Site Creator";
    unit = name;
    coveredUnits = ["single-site-edit"];
    hidden = true;
  };
  services.nginx.appendHttpConfig = ''
    limit_req_zone $binary_remote_addr zone=natali_login:1m rate=3r/m;
  '';
  services.nginx.virtualHosts.${domain} = {
    enableACME = true;
    forceSSL = true;
    extraConfig = "client_max_body_size 32k;";
    locations."/" = {proxyPass = "http://127.0.0.1:17866";};
    locations."= /api/login" = {
      proxyPass = "http://127.0.0.1:17866";
      extraConfig = ''
        limit_req zone=natali_login burst=5 nodelay;
        limit_req_status 429;
      '';
    };
  };
}
