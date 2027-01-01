{
  lib,
  pkgs,
  ...
}: let
  SSL = {
    enableACME = true;
    forceSSL = true;
  };

  proxyHost = host: port:
    SSL
    // {
      locations."/".proxyPass = "http://127.0.0.1:${toString port}";
      serverAliases = ["www.${host}"];
    };

  staticHost = root: aliases:
    SSL
    // {
      inherit root;
      locations."/" = {tryFiles = "$uri /index.html";};
      serverAliases = aliases;
    };

  websocketExtraConfig = ''
    proxy_http_version 1.1;

    proxy_set_header Upgrade $http_upgrade;
    proxy_set_header Connection "upgrade";

    proxy_set_header Host $host;
    proxy_set_header X-Forwarded-Proto $scheme;
    proxy_set_header X-Forwarded-For $remote_addr;
  '';
  compose = name: container: {
    inherit name container;
    runtimeLabel = "Docker Compose";
  };
  # Keep the full definitions so these projects can be re-enabled later.
  disabledHosts = [
    "drive.infiniter.tech"
    "fit-api.infiniter.tech"
    "fit.infiniter.tech"
    "mongo.addyart.eu"
    "n8n.infiniter.tech"
    "netflix.infiniter.tech"
    "ntfy.infiniter.tech"
    "paste.infiniter.tech"
    "photo.infiniter.tech"
  ];
  virtualHosts = {
    "photo.infiniter.tech" = proxyHost "photo.infiniter.tech" 2283;
    "paste.infiniter.tech" = proxyHost "paste.infiniter.tech" 2284;

    "drive.infiniter.tech" =
      proxyHost "drive.infiniter.tech" 13001
      // {
        extraConfig = ''
          client_max_body_size 1024M;
          client_body_timeout 60s;
          proxy_read_timeout 600s;
          proxy_connect_timeout 60s;
          proxy_send_timeout 600s;
          send_timeout 600s;
        '';
      };

    "netflix.infiniter.tech" = proxyHost "netflix.infiniter.tech" 8096;

    "fit.infiniter.tech" = proxyHost "fit.infiniter.tech" 3000;
    "fit-api.infiniter.tech" = proxyHost "fit-api.infiniter.tech" 8080;
    "shift.infiniter.tech" = proxyHost "shift.infiniter.tech" 3069;

    "portfolio.infiniter.tech" = staticHost "/var/www/portfolio/" [
      "www.portfolio.infiniter.tech"
      "infiniter.tech"
      "www.infiniter.tech"
    ];

    "gol.infiniter.tech" = staticHost "/var/www/gol/" [
      "www.gol.infiniter.tech"
      "gol.infiniter.tech"
    ];

    "car.infiniter.tech" = staticHost "/var/www/car/" [
      "www.car.infiniter.tech"
      "car.infiniter.tech"
    ];

    "chat.infiniter.tech" = proxyHost "chat.infiniter.tech" 13013;
    "uptime.infiniter.tech" = proxyHost "uptime.infiniter.tech" 13331;
    "ntfy.infiniter.tech" = proxyHost "ntfy.infiniter.tech" 13888;
    "addyart.eu" = proxyHost "addyart.eu" 13777;

    "mongo.addyart.eu" =
      SSL
      // {
        locations."/".proxyPass = "http://127.0.0.1:9000";
        serverAliases = [
          "www.mongo.eu"
        ];
      };

    "version2.addyart.eu" =
      SSL
      // {
        serverAliases = ["www.version2.addyart.eu"];
        locations."/" = {
          proxyPass = "http://127.0.0.1:13005";
          proxyWebsockets = true;
          extraConfig = ''
            proxy_set_header Host $host;
            proxy_set_header X-Forwarded-Host $host;
            proxy_set_header X-Forwarded-Proto $scheme;
          '';
        };
        extraConfig = ''
          client_max_body_size 50M;
        '';
      };

    "car-socket.infiniter.tech" =
      SSL
      // {
        locations."/" = {
          proxyPass = "http://127.0.0.1:13331";
          proxyWebsockets = true;
        };
      };

    "db-gol.infiniter.tech" =
      SSL
      // {
        locations."/" = {
          proxyPass = "http://127.0.0.1:3210";
          extraConfig = websocketExtraConfig;
        };

        serverAliases = [
          "www.db-gol.infiniter.tech"
        ];
      };

    "edit.infiniter.tech" = staticHost "/var/www/edit/" [
      "www.edit.infiniter.tech"
      "edit.infiniter.tech"
    ];

    "convex-edit.infiniter.tech" =
      SSL
      // {
        locations."/" = {
          proxyPass = "http://127.0.0.1:3212";
          extraConfig = websocketExtraConfig;
        };

        serverAliases = [
          "www.convex-edit.infiniter.tech"
        ];
      };

    "convex-site-edit.infiniter.tech" =
      SSL
      // {
        locations."/" = {
          proxyPass = "http://127.0.0.1:3213";
          extraConfig = websocketExtraConfig;
        };

        serverAliases = [
          "www.convex-site-edit.infiniter.tech"
        ];
      };

    "dashboard-edit.infiniter.tech" =
      SSL
      // {
        locations."/" = {
          proxyPass = "http://127.0.0.1:6792";
          extraConfig = websocketExtraConfig;
        };

        serverAliases = [
          "www.dashboard-edit.infiniter.tech"
        ];
      };

    "n8n.infiniter.tech" =
      SSL
      // {
        locations."/" = {
          proxyPass = "http://127.0.0.1:5678";
          extraConfig = ''
            proxy_http_version 1.1;

            proxy_set_header Upgrade $http_upgrade;
            proxy_set_header Connection "upgrade";

            proxy_set_header Host $host;
            proxy_set_header X-Forwarded-Host $host;
            proxy_set_header X-Forwarded-Proto $scheme;

            proxy_set_header X-Real-IP $remote_addr;
            proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
          '';
        };

        serverAliases = [
          "www.n8n.infiniter.tech"
        ];
      };

    "share.infiniter.tech" =
      SSL
      // {
        root = "/var/www/share";
        locations."/" = {
          extraConfig = ''
            autoindex on;
            autoindex_exact_size off;
            autoindex_localtime on;
            try_files $uri $uri/ =404;
          '';
        };
        serverAliases = [
          "www.share.infiniter.tech"
        ];
        extraConfig = ''
          client_max_body_size 2048M;
        '';
      };
  };
in {
  services.nginx.enable = true;
  services.nginx.virtualHosts = lib.filterAttrs (name: _: !(builtins.elem name disabledHosts)) virtualHosts;
  services.infiniter.fleet.disabledVirtualHosts = lib.filterAttrs (name: _: builtins.elem name disabledHosts) virtualHosts;

  services.infiniter.fleet.setupUnits = ["fleet-retired-containers"];
  # Containers are started with Docker Compose in ~/services.
  services.infiniter.fleet.apps = {
    "addyart.eu" = compose "Addy Art" "addy-art";
    "version2.addyart.eu" = compose "Addy Art CMS" "addy-art-payload-app-1";
    "mongo.addyart.eu" = compose "Mongo Express" "addy-art-payload-mongo-express-1" // {protected = true;};
    "shift.infiniter.tech" = compose "Shift distributor" "shift-distributor";
    "chat.infiniter.tech" = compose "Portfolio chat" "portfolio-chat" // {healthPath = "/socket.io/?EIO=4&transport=polling";};
    "car-socket.infiniter.tech" = compose "Browser car socket" "browser-car-server-1" // {healthPath = "/health";};
    # An older name for the Browser car server, not the fleet dashboard.
    "uptime.infiniter.tech" = compose "Existing uptime route" "browser-car-server-1" // {healthPath = "/health";};
    "db-gol.infiniter.tech" = compose "Game of Life backend" "docker-backend-1" // {runtimeLabel = "Convex";};
    "convex-edit.infiniter.tech" = compose "Image editor backend" "ai_image_edit-backend-1" // {runtimeLabel = "Convex";};
    "convex-site-edit.infiniter.tech" =
      compose "Image editor actions" "ai_image_edit-backend-1"
      // {
        runtimeLabel = "Convex";
        # There are no HTTP actions, so / returns 404.
        healthPath = "/version";
        acceptedCodes = [200];
      };
    "dashboard-edit.infiniter.tech" = compose "Image editor dashboard" "ai_image_edit-dashboard-1";
    "car.infiniter.tech".name = "Browser car";
    "edit.infiniter.tech".name = "Image editor";
    "gol.infiniter.tech".name = "Game of Life";
    "portfolio.infiniter.tech".name = "Portfolio";
    "share.infiniter.tech".name = "Shared files";
    "drive.infiniter.tech".name = "Drive";
    "fit-api.infiniter.tech".name = "Fitness API";
    "fit.infiniter.tech".name = "Fitness tracker";
    "n8n.infiniter.tech".name = "n8n";
    "netflix.infiniter.tech".name = "Media server";
    "ntfy.infiniter.tech".name = "Notifications";
    "paste.infiniter.tech".name = "Paste";
    "photo.infiniter.tech".name = "Photos";
  };

  # Mongo Express is an existing Compose container. Keep its definition and data,
  # but stop it and prevent Docker from restarting it on subsequent boots.
  systemd.services.fleet-retired-containers = {
    description = "Keep retired fleet containers disabled";
    wantedBy = ["multi-user.target"];
    requires = ["docker.service"];
    after = ["docker.service"];
    path = [pkgs.docker];
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
    };
    script = ''
      if docker container inspect addy-art-payload-mongo-express-1 >/dev/null 2>&1; then
        docker update --restart=no addy-art-payload-mongo-express-1
        docker stop addy-art-payload-mongo-express-1
      fi
    '';
  };

  fileSystems."/var/www/portfolio" = {
    device = "/home/infiniter/services/vite-portfolio/dist";
    fsType = "none";
    options = ["bind" "ro"];
  };
  fileSystems."/var/www/gol" = {
    device = "/home/infiniter/services/convex_game_of_life/apps/web/dist";
    fsType = "none";
    options = ["bind" "ro"];
  };
  fileSystems."/var/www/car" = {
    device = "/home/infiniter/services/browser-car/dist";
    fsType = "none";
    options = ["bind" "ro"];
  };
  fileSystems."/var/www/edit" = {
    device = "/home/infiniter/services/ai_image_edit/apps/web/dist";
    fsType = "none";
    options = ["bind" "ro"];
  };

  systemd.tmpfiles.rules = [
    "d /var/www 0755 root root -"
    "d /var/www/portfolio 0755 nginx nginx -"
    "d /var/www/gol 0755 nginx nginx -"
    "d /var/www/car 0755 nginx nginx -"
    "d /var/www/edit 0755 nginx nginx -"
  ];
}
