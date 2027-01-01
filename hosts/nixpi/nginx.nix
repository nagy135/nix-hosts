{...}: let
  compose = name: container: {
    inherit name container;
    runtimeLabel = "Docker Compose";
  };
in {
  # Containers are started with Docker Compose in ~/services.
  services.infiniter.fleet.apps = {
    "autoblog.infiniter.tech".name = "Auto blog";
    "docsheet.infiniter.tech".name = "Docsheet";
    "fish.infiniter.tech".name = "Little Depths";
    "guitar.infiniter.tech".name = "Guitar scales";
    "recipes.infiniter.tech".name = "Recipes";
    "spore.infiniter.tech".name = "Spore";
    "timer.infiniter.tech".name = "Calendar Timer";
    "bread.infiniter.tech" = compose "Bread comparison" "bread-comparison-app-1";
    "conversation.infiniter.tech" = compose "Conversation" "conversation-app-1";
    "speech.infiniter.tech" = compose "Agentic speech" "agentic_speech_demo-app-1";
    "fit.infiniter.tech" = compose "Fitness tracker" "fitness-tracker-frontend";
    "fit-api.infiniter.tech" = compose "Fitness API" "fitness-tracker" // {healthPath = "/health";};
    "omw.infiniter.tech" =
      compose "On My Way" "onmyway-app-1"
      // {
        healthPath = "/api/health";
        acceptedCodes = [200];
      };
    # The public site has no start page and answers / with 404.
    "relay.infiniter.tech" = compose "File relay" "file-relay-relay-1" // {healthPath = "/favicon.ico";};
    # Reached through Tailscale Serve only.
    "file-relay-private".hidden = true;
  };

  services.nginx = {
    enable = true;
    recommendedGzipSettings = true;
    recommendedOptimisation = true;
    recommendedProxySettings = true;
    recommendedTlsSettings = true;

    # Days ahead countdowns; static builds are published atomically.
    virtualHosts."timer.infiniter.tech" = {
      enableACME = true;
      forceSSL = true;
      root = "/var/www/timer/current";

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

    # Auto blog; prerendered TanStack Start releases, published from the Mac.
    virtualHosts."autoblog.infiniter.tech" = {
      enableACME = true;
      forceSSL = true;
      root = "/var/www/auto-blog/current";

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

    # Guitar scales; React/Vite builds are published as atomic static releases.
    virtualHosts."guitar.infiniter.tech" = {
      enableACME = true;
      forceSSL = true;
      root = "/var/www/guitar/current";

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

    # On My Way live meeting maps, started with Compose in ~/services/onmyway.
    virtualHosts."omw.infiniter.tech" = {
      enableACME = true;
      forceSSL = true;

      locations."/" = {
        proxyPass = "http://127.0.0.1:13007";
        extraConfig = ''
          # SSE snapshots must reach participants without buffering.
          proxy_buffering off;
          proxy_read_timeout 90s;
          gzip off;
        '';
      };
    };

    # Docsheet medical calculators; static releases switch atomically.
    virtualHosts."docsheet.infiniter.tech" = {
      enableACME = true;
      forceSSL = true;
      root = "/var/www/docsheet/current";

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

    # Browser-only Verdant evolution game; releases switch atomically.
    virtualHosts."spore.infiniter.tech" = {
      enableACME = true;
      forceSSL = true;
      root = "/var/www/spore/current";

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

    # Static Little Depths game; deployments atomically replace current.
    virtualHosts."fish.infiniter.tech" = {
      enableACME = true;
      forceSSL = true;
      root = "/var/www/fish/current";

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

    # Photo recipe cards; static releases switch atomically.
    virtualHosts."recipes.infiniter.tech" = {
      enableACME = true;
      forceSSL = true;
      root = "/var/www/recipes/current";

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

    # Native uploads omit Origin. Only the private web UI may submit browser forms.
    appendHttpConfig = ''
      map $http_origin $relay_origin_allowed {
        default 0;
        "" 1;
        "https://nixpi.tail6650cb.ts.net:8445" 1;
      }
    '';

    # Started manually with Docker Compose in ~/services/file-relay.
    virtualHosts."relay.infiniter.tech" = {
      enableACME = true;
      forceSSL = true;

      # Only downloads, video playback and their static dependencies are public.
      locations."/".return = "404";
      locations."~ ^/(?:[0-9a-f-]+|download/[0-9a-f-]+/[^/]+|favicon[.]ico|styles[.]css|assets/(?:styles/[a-z-]+[.]css|video[.]js|shared/countdown[.]js))$" = {
        proxyPass = "http://127.0.0.1:13006";
        extraConfig = ''
          if ($request_method !~ ^(GET|HEAD)$) { return 404; }
          proxy_set_header Authorization "";
        '';
      };
    };

    # Tailscale Serve supplies the verified identity on this loopback listener.
    virtualHosts."file-relay-private" = {
      listen = [{addr = "127.0.0.1"; port = 13096;}];
      locations."/" = {
        proxyPass = "http://127.0.0.1:13006";
        extraConfig = ''
          if ($http_tailscale_user_login != "viktor.nagy1995@gmail.com") { return 403; }
          if ($relay_origin_allowed = 0) { return 403; }
          # The app enforces 200 MB per file; allow multipart overhead here.
          client_max_body_size 201m;
          client_body_timeout 1800s;
          proxy_request_buffering off;
          proxy_read_timeout 1800s;
          proxy_send_timeout 1800s;
        '';
      };
    };

    virtualHosts."conversation.infiniter.tech" = {
      enableACME = true;
      forceSSL = true;

      locations."/" = {
        proxyPass = "http://127.0.0.1:13005";
      };
    };

    virtualHosts."speech.infiniter.tech" = {
      enableACME = true;
      forceSSL = true;

      locations."/" = {
        proxyPass = "http://127.0.0.1:13004";
      };
    };

    virtualHosts."bread.infiniter.tech" = {
      enableACME = true;
      forceSSL = true;

      locations."/" = {
        proxyPass = "http://127.0.0.1:16001";
        proxyWebsockets = true;
      };
    };

    virtualHosts."fit.infiniter.tech" = {
      enableACME = true;
      forceSSL = true;

      locations."/" = {
        proxyPass = "http://127.0.0.1:13003";
        proxyWebsockets = true;
      };

      locations."/api/" = {
        proxyPass = "http://127.0.0.1:18080/";
      };
    };

    virtualHosts."fit-api.infiniter.tech" = {
      enableACME = true;
      forceSSL = true;

      locations."/" = {
        proxyPass = "http://127.0.0.1:18080";
      };
    };

    # virtualHosts."drive.infiniter.tech" = {
    #   enableACME = true;
    #   forceSSL = true;
    # };
  };

  systemd.tmpfiles.rules = [
    "d /var/www 0755 root root -"
    "d /var/www/timer 0755 infiniter users -"
    "d /var/www/timer/releases 0755 infiniter users -"
    "d /var/www/auto-blog 0755 infiniter users -"
    "d /var/www/auto-blog/releases 0755 infiniter users -"
    "d /var/www/guitar 0755 infiniter users -"
    "d /var/www/guitar/releases 0755 infiniter users -"
    "d /var/www/docsheet 0755 infiniter users -"
    "d /var/www/docsheet/releases 0755 infiniter users -"
    "d /var/www/fish 0755 infiniter users -"
    "d /var/www/fish/releases 0755 infiniter users -"
    "d /var/www/spore 0755 infiniter users -"
    "d /var/www/spore/releases 0755 infiniter users -"
    "d /var/www/recipes 0755 infiniter users -"
    "d /var/www/recipes/releases 0755 infiniter users -"
  ];
}
