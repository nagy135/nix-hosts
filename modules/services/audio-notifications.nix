{pkgs, ...}: {
  # Root-owned checkout and mode 0600 .env provisioned outside the Nix store.
  # Build the images in this directory before first activation and on updates.
  systemd.services.audio-notifications = {
    description = "Audio Notifications and Kokoro";
    wantedBy = ["multi-user.target"];
    requires = ["docker.service"];
    after = ["docker.service"];
    partOf = ["docker.service"];
    environment.AUDIO_HOST_PORT = "18787";
    path = [pkgs.docker pkgs.docker-compose];
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
      WorkingDirectory = "/var/lib/audio-notifications";
      ExecStart = "${pkgs.docker-compose}/bin/docker-compose up -d --no-build --wait --wait-timeout 150";
      ExecStop = "${pkgs.docker-compose}/bin/docker-compose stop";
      TimeoutStartSec = 180;
    };
  };

  # Opted in: both are only reachable over Tailscale or on the host.
  services.infiniter.fleet.apps = {
    "service/audio-notifications" = {
      name = "Audio notifications";
      access = "tailscale";
      accessUrl = "https://hetzner.tail6650cb.ts.net:8444/";
      localUrl = "http://127.0.0.1:18787/health";
      acceptedCodes = [200];
      container = "audio-notifications-server-1";
      coveredUnits = ["audio-notifications" "audio-notifications-https"];
    };
    "service/audio-notifications-kokoro" = {
      name = "Kokoro speech engine";
      container = "audio-notifications-kokoro-1";
    };
  };

  # Foreground Serve removes just this listener when the unit stops.
  systemd.services.audio-notifications-https = {
    description = "Private HTTPS and WebSocket endpoint for Audio Notifications";
    wantedBy = ["multi-user.target"];
    wants = ["tailscaled.service" "audio-notifications.service"];
    after = ["tailscaled.service" "audio-notifications.service"];
    serviceConfig = {
      ExecStart = "${pkgs.tailscale}/bin/tailscale serve --yes --https=8444 http://127.0.0.1:18787";
      Restart = "always";
      RestartSec = 5;
    };
  };
}
