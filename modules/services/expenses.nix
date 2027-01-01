{pkgs, ...}: let
  domain = "expenses.infiniter.tech";
  port = "13078";
  node = "${pkgs.nodejs_24}/bin/node";
  state = "/var/lib/expenses";
  app = pkgs.buildNpmPackage {
    pname = "expenses";
    version = "2026-12-04";
    src = pkgs.fetchzip {
      url = "https://codeload.github.com/nagy135/expenses/tar.gz/48dfbe74c5f0735baa2ce6107c1e921040cacb2e";
      extension = "tar.gz";
      hash = "sha256-ig74om5U+GgxA/RLwzdQHn21hYE7kwwVCzWUA2ZJqTE=";
    };
    nodejs = pkgs.nodejs_24;
    npmDepsHash = "sha256-aDJ/8wZ7ZBovLdk8MX3tWJFOzUClomdHDMn2V1DFSwA=";
    npmFlags = ["--ignore-scripts"];
    installPhase = ''
      runHook preInstall
      mkdir -p "$out/lib/expenses" "$out/share/expenses"
      cp -r .output/. "$out/lib/expenses/"
      cp scripts/database.mjs scripts/schema.sql "$out/share/expenses/"
      runHook postInstall
    '';
  };
in {
  users.groups.expenses = {};
  users.users.expenses = {
    isSystemUser = true;
    group = "expenses";
  };

  systemd.services.expenses = {
    description = "Private expenses dashboard";
    wantedBy = ["multi-user.target"];
    after = ["network.target"];
    environment = {
      HOST = "127.0.0.1";
      PORT = port;
      EXPENSES_DB_PATH = "${state}/expenses.sqlite";
    };
    serviceConfig = {
      User = "expenses";
      Group = "expenses";
      StateDirectory = "expenses";
      StateDirectoryMode = "0700";
      LoadCredential = ["expenses-password:/var/lib/expenses-auth/password"];
      WorkingDirectory = "${app}/lib/expenses";
      ExecStartPre = "${node} ${app}/share/expenses/database.mjs";
      ExecStart = "${node} ${app}/lib/expenses/server/index.mjs";
      Restart = "on-failure";
      UMask = "0077";
      NoNewPrivileges = true;
      PrivateTmp = true;
      ProtectHome = true;
      ProtectSystem = "strict";
      RestrictAddressFamilies = ["AF_INET" "AF_INET6" "AF_UNIX"];
    };
  };

  services.nginx.virtualHosts.${domain} = {
    enableACME = true;
    forceSSL = true;
    locations."/" = {
      proxyPass = "http://127.0.0.1:${port}";
      extraConfig = ''
        proxy_set_header X-Expenses-Client $remote_addr;
        proxy_set_header Authorization "";
        proxy_hide_header Cache-Control;
        add_header Cache-Control "private, no-store" always;
        client_max_body_size 16k;
      '';
    };
  };

  services.infiniter.websupportDDNS.records = ["expenses"];
  services.infiniter.fleet.apps.${domain} = {
    name = "Expenses";
    unit = "expenses";
  };
}
