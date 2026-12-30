{config, ...}: {
  assertions = [
    {
      assertion = config.networking.hostName == "hetzner";
      message = "Thinking with Rifts and its DNS record belong on Hetzner.";
    }
  ];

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

  services.infiniter.websupportDDNS.records = ["portal"];
  systemd.tmpfiles.rules = [
    "d /var/www/portal 0755 infiniter users -"
    "d /var/www/portal/releases 0755 infiniter users -"
  ];
}
