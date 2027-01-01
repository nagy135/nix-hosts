{
  config,
  lib,
  pkgs,
  ...
}: let
  cfg = config.services.infiniter.htmlSharing;
  rev = "75f899bbe40a855ae627752e8bc6d739e4918864";
  source = pkgs.fetchurl {
    url = "https://raw.githubusercontent.com/nagy135/dots/${rev}/services/html-upload/upload.py";
    hash = "sha256-pI6hCJiMT3vnxbneqyEkTkWNlaUzSpk3Q0dsBPtlp1c=";
  };
  app = pkgs.runCommand "html-upload" {} ''
    mkdir "$out"
    cp ${source} "$out/upload.py"
  '';
  socket = "/run/html-upload.sock";
in {
  options.services.infiniter.htmlSharing.uploadUntil = lib.mkOption {
    type = lib.types.nullOr lib.types.str;
    default = null;
    description = "ISO 8601 deadline with timezone for guest uploads. Null disables the endpoint.";
  };

  config = lib.mkIf cfg.enable (lib.mkMerge [
    {
      # Keep existing links available when uploads close. Only serve generated filenames.
      services.nginx.virtualHosts.${cfg.domain}.locations = {
        "/guest/".return = "404";
        "~ \"^/guest/([a-f0-9]{32}[.]html)$\"" = {
          alias = "/var/lib/html-upload/$1";
          extraConfig = ''
            disable_symlinks on;
            charset utf-8;
            add_header Content-Security-Policy "sandbox allow-scripts; base-uri 'none'; form-action 'none'; object-src 'none'" always;
            add_header Referrer-Policy no-referrer always;
            add_header X-Content-Type-Options nosniff always;
            add_header X-Robots-Tag "noindex, nofollow, noarchive" always;
          '';
        };
      };
    }
    (lib.mkIf (cfg.uploadUntil != null) {
      services.nginx.appendHttpConfig = ''
        limit_req_zone $binary_remote_addr zone=html_upload:1m rate=5r/m;
      '';
      services.nginx.virtualHosts.${cfg.domain}.locations."= /api/upload" = {
        proxyPass = "http://unix:${socket}:";
        extraConfig = ''
          limit_req zone=html_upload burst=5 nodelay;
          limit_req_status 429;
          client_max_body_size 10m;
          client_body_timeout 30s;
          proxy_request_buffering on;
        '';
      };

      users.groups.html-upload = {};
      users.users.html-upload = {
        isSystemUser = true;
        group = "html-upload";
      };
      systemd.sockets.html-upload = {
        wantedBy = ["sockets.target"];
        socketConfig = {
          ListenStream = socket;
          SocketUser = config.services.nginx.user;
          SocketMode = "0600";
          RemoveOnStop = true;
        };
      };
      systemd.services.html-upload = {
        description = "Publish standalone guest HTML pages";
        requires = ["html-upload.socket"];
        after = ["html-upload.socket"];
        environment = {
          PUBLIC_BASE_URL = "https://${cfg.domain}/guest/";
          UPLOAD_UNTIL = cfg.uploadUntil;
        };
        serviceConfig = {
          User = "html-upload";
          Group = "html-upload";
          LoadCredential = "password:/etc/nixos/secrets/html-upload";
          StateDirectory = "html-upload";
          StateDirectoryMode = "0755";
          WorkingDirectory = app;
          ExecStart = "${pkgs.python3Packages.gunicorn}/bin/gunicorn --workers 1 --worker-class sync 'upload:from_systemd()'";
          Restart = "on-failure";
          ProtectSystem = "strict";
          ProtectHome = true;
          PrivateTmp = true;
          PrivateDevices = true;
          PrivateNetwork = true;
          RestrictAddressFamilies = ["AF_UNIX"];
          NoNewPrivileges = true;
          CapabilityBoundingSet = "";
          MemoryMax = "192M";
        };
      };
    })
  ]);
}
