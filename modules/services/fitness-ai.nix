{pkgs, ...}: let
  apiDomain = "fitness-ai.infiniter.tech";
  authDomain = "fitness-ai-auth.infiniter.tech";
  dashboardDomain = "fitness-ai-dashboard.infiniter.tech";
  stateDir = "/var/lib/fitness-ai";
  # ARM64 image pinned for reproducible nixpi deployments.
  backendImage = "ghcr.io/get-convex/convex-backend@sha256:ca2c9a62465f259ff55448ef246fa30bd9148fbce76c545131dbb44a943f5356";
  tailscaleAddress = "100.86.114.37";
in {
  # Generate the instance secret on the server, outside Git and the Nix store.
  systemd.services.fitness-ai-secrets = {
    description = "Initialize Fitness AI Convex instance credentials";
    before = ["docker-fitness-ai-convex.service"];
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
      StateDirectory = "fitness-ai";
      StateDirectoryMode = "0700";
      UMask = "0077";
    };
    script = ''
      if [ ! -f ${stateDir}/backend.env ]; then
        printf 'INSTANCE_NAME=fitness-ai\nINSTANCE_SECRET=%s\n' \
          "$(${pkgs.openssl}/bin/openssl rand -hex 32)" > ${stateDir}/backend.env.tmp
        mv ${stateDir}/backend.env.tmp ${stateDir}/backend.env
      fi
    '';
  };

  virtualisation.oci-containers = {
    backend = "docker";
    containers.fitness-ai-dashboard = {
      # Known-working ARM64 release; newer images fail with missing Radix modules.
      image = "ghcr.io/get-convex/convex-dashboard@sha256:c8d5220d9b86da5bc77033f33da2875578ad583b9c1e7ee0eaaa57e23b9d2361";
      ports = ["127.0.0.1:16791:6791"];
      environment.NEXT_PUBLIC_DEPLOYMENT_URL = "https://${apiDomain}";
      extraOptions = ["--stop-signal=SIGINT" "--stop-timeout=10"];
    };
    containers.fitness-ai-convex = {
      image = backendImage;
      ports = ["127.0.0.1:13210:3210" "127.0.0.1:13211:3211"];
      volumes = ["fitness-ai-convex-data:/convex/data"];
      environmentFiles = ["${stateDir}/backend.env"];
      environment = {
        CONVEX_CLOUD_ORIGIN = "https://${apiDomain}";
        CONVEX_SITE_ORIGIN = "https://${authDomain}";
        DISABLE_METRICS_ENDPOINT = "true";
        APPLICATION_MAX_CONCURRENT_MUTATIONS = "16";
        APPLICATION_MAX_CONCURRENT_NODE_ACTIONS = "16";
        APPLICATION_MAX_CONCURRENT_QUERIES = "16";
        APPLICATION_MAX_CONCURRENT_V8_ACTIONS = "16";
        RUST_LOG = "info";
      };
      extraOptions = [
        "--stop-signal=SIGINT"
        "--stop-timeout=10"
        "--health-cmd=curl -fsS http://localhost:3210/version || exit 1"
        "--health-interval=30s"
        "--health-timeout=5s"
        "--health-start-period=30s"
        "--health-retries=5"
      ];
    };
    # Tailnet-only test backend. Its volume holds the data and credentials.
    containers.fitness-ai-experiment = {
      image = backendImage;
      ports = ["${tailscaleAddress}:43210:3210" "${tailscaleAddress}:43211:3211"];
      volumes = ["fitness-ai-experiment-data:/convex/data"];
      environment = {
        CONVEX_CLOUD_ORIGIN = "http://${tailscaleAddress}:43210";
        CONVEX_SITE_ORIGIN = "http://${tailscaleAddress}:43211";
        DISABLE_METRICS_ENDPOINT = "true";
      };
      extraOptions = ["--stop-signal=SIGINT" "--stop-timeout=10"];
    };
  };

  systemd.services.docker-fitness-ai-convex = {
    requires = ["fitness-ai-secrets.service"];
    after = ["fitness-ai-secrets.service"];
  };

  # Docker cannot publish the ports until Tailscale has its address, so keep retrying.
  systemd.services.docker-fitness-ai-experiment = {
    wants = ["tailscaled.service"];
    after = ["tailscaled.service"];
    startLimitIntervalSec = 0;
    serviceConfig.RestartSec = 5;
  };

  services.nginx.virtualHosts = {
    ${dashboardDomain} = {
      enableACME = true;
      forceSSL = true;
      locations."/" = {
        proxyPass = "http://127.0.0.1:16791";
        proxyWebsockets = true;
      };
    };
    ${apiDomain} = {
      enableACME = true;
      forceSSL = true;
      locations."/" = {
        proxyPass = "http://127.0.0.1:13210";
        proxyWebsockets = true;
        extraConfig = ''
          proxy_read_timeout 3600s;
          proxy_send_timeout 3600s;
          client_max_body_size 128m;
        '';
      };
    };
    ${authDomain} = {
      enableACME = true;
      forceSSL = true;
      locations."/" = {
        proxyPass = "http://127.0.0.1:13211";
        extraConfig = "proxy_read_timeout 120s;";
      };
    };
  };

  services.infiniter.fleet.setupUnits = ["fitness-ai-secrets"];
  services.infiniter.fleet.apps = {
    ${apiDomain} = {
      name = "Fitness AI";
      container = "fitness-ai-convex";
      runtimeLabel = "Convex";
    };
    ${authDomain} = {
      name = "Fitness AI actions";
      healthPath = "/api/auth/ok";
      acceptedCodes = [200];
      container = "fitness-ai-convex";
      runtimeLabel = "Convex";
    };
    ${dashboardDomain} = {
      name = "Fitness AI dashboard";
      container = "fitness-ai-dashboard";
    };
    # Opted in, although only the tailnet can reach it.
    "container/fitness-ai-experiment" = {
      name = "Fitness AI experiment";
      access = "tailscale";
      accessUrl = "http://nixpi.tail6650cb.ts.net:43210/";
    };
  };

  services.infiniter.websupportDDNS.records = ["fitness-ai" "fitness-ai-auth" "fitness-ai-dashboard"];
}
