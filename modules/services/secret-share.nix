{pkgs, ...}: let
  domain = "secret.infiniter.tech";
  publicPort = "13090";
  apiPort = "13091";
  # Agents create shares over Tailscale only; the public site has no API.
  tailnetApiPort = 8447;
  node = "${pkgs.nodejs_24}/bin/node";
  app = pkgs.stdenvNoCC.mkDerivation {
    pname = "secret-share";
    version = "2026-12-08";
    src = pkgs.fetchzip {
      url = "https://codeload.github.com/nagy135/secret-share/tar.gz/fb2e0e84e81ebc8c1a48a7c72f62ef0ad8a7cc4f";
      extension = "tar.gz";
      hash = "sha256-4GrpLrN7RekFcBPU1brPPKEZcwpy3j/0acWES/fbZ+s=";
    };
    dontBuild = true;
    installPhase = ''
      runHook preInstall
      mkdir -p "$out/lib/secret-share"
      cp -r package.json src public "$out/lib/secret-share/"
      runHook postInstall
    '';
  };
in {
  users.groups.secret-share = {};
  users.users.secret-share = {
    isSystemUser = true;
    group = "secret-share";
  };

  # DASHBOARD_USERNAME, DASHBOARD_PASSWORD_HASH and API_TOKEN_HASH live in a
  # root-only .env outside the Nix store; it holds only hashes of credentials.
  systemd.tmpfiles.rules = [
    "d /var/lib/secret-share-auth 0700 root root -"
  ];

  systemd.services.secret-share = {
    description = "Encrypted expiring share links";
    wantedBy = ["multi-user.target"];
    after = ["network.target"];
    unitConfig.ConditionPathExists = "/var/lib/secret-share-auth/.env";
    environment = {
      HOST = "127.0.0.1";
      PUBLIC_PORT = publicPort;
      API_PORT = apiPort;
      PUBLIC_URL = "https://${domain}";
      DATA_DIR = "/var/lib/secret-share";
      NODE_ENV = "production";
    };
    serviceConfig = {
      User = "secret-share";
      Group = "secret-share";
      StateDirectory = "secret-share";
      StateDirectoryMode = "0700";
      EnvironmentFile = "/var/lib/secret-share-auth/.env";
      WorkingDirectory = "${app}/lib/secret-share";
      ExecStart = "${node} ${app}/lib/secret-share/src/server.mjs";
      Restart = "on-failure";
      RestartSec = 5;
      UMask = "0077";
      NoNewPrivileges = true;
      PrivateTmp = true;
      PrivateDevices = true;
      ProtectHome = true;
      ProtectSystem = "strict";
      ProtectKernelTunables = true;
      ProtectKernelModules = true;
      ProtectControlGroups = true;
      RestrictAddressFamilies = ["AF_INET" "AF_INET6" "AF_UNIX"];
      RestrictNamespaces = true;
      LockPersonality = true;
    };
  };

  services.nginx.virtualHosts.${domain} = {
    enableACME = true;
    forceSSL = true;
    locations."/" = {
      proxyPass = "http://127.0.0.1:${publicPort}";
      extraConfig = ''
        proxy_set_header Authorization "";
        client_max_body_size 16k;
      '';
    };
  };

  services.nginx.virtualHosts."secret-share-tailnet-api" = {
    serverName = "nixpi.tail6650cb.ts.net";
    listen = [
      {
        addr = "0.0.0.0";
        port = tailnetApiPort;
      }
      {
        addr = "[::]";
        port = tailnetApiPort;
      }
    ];
    locations."/".return = "404";
    locations."/api/" = {
      proxyPass = "http://127.0.0.1:${apiPort}";
      extraConfig = ''
        allow 100.64.0.0/10;
        allow fd7a:115c:a1e0::/48;
        deny all;
        # Encrypted shares are capped at 10 MB, sent as base64url JSON.
        client_max_body_size 15m;
      '';
    };
  };

  networking.firewall.interfaces.tailscale0.allowedTCPPorts = [tailnetApiPort];

  services.infiniter.websupportDDNS.records = ["secret"];
  services.infiniter.fleet.apps = {
    ${domain} = {
      name = "Secret Share";
      healthPath = "/healthz";
      unit = "secret-share";
    };
    "secret-share-tailnet-api".hidden = true;
  };
}
