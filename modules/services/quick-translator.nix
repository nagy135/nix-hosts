{pkgs, claude-code, ...}: {
  # The root-owned server binary and token are provisioned outside the Nix store.
  # Use the same non-root Claude Code login as interactive sessions on nixpi.
  systemd.services.quick-translator = {
    description = "Quick Translator Android backend";
    wantedBy = ["multi-user.target"];
    wants = ["network-online.target"];
    after = ["network-online.target"];
    environment = {
      HOME = "/home/infiniter";
      TRANSLATOR_ADDR = "127.0.0.1:18786";
    };
    path = [claude-code];
    serviceConfig = {
      User = "infiniter";
      EnvironmentFile = "/var/lib/quick-translator/server.env";
      ExecStart = "/var/lib/quick-translator/server";
      Restart = "on-failure";
      RestartSec = 5;
      PrivateTmp = true;
      NoNewPrivileges = true;
      ProtectSystem = "full";
      UMask = "0077";
    };
  };

  # Tailnet-only backend of the Android app. Not opted in to the public dashboard.
  services.infiniter.fleet.apps."service/quick-translator" = {
    name = "Quick Translator";
    unit = "quick-translator";
    coveredUnits = ["quick-translator-https"];
    hidden = true;
  };

  systemd.services.quick-translator-https = {
    description = "Quick Translator private HTTPS and WebSocket endpoint";
    wantedBy = ["multi-user.target"];
    wants = ["tailscaled.service" "quick-translator.service"];
    after = ["tailscaled.service" "quick-translator.service"];
    serviceConfig = {
      ExecStart = "${pkgs.tailscale}/bin/tailscale serve --yes --https=8446 http://127.0.0.1:18786";
      Restart = "always";
      RestartSec = 5;
    };
  };
}
