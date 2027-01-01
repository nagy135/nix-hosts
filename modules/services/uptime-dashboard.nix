{pkgs, ...}: let
  # Only the hosts are configured here. Each reports its own apps, see fleet-monitoring.nix.
  devices = pkgs.writeText "fleet-devices.json" (builtins.toJSON {
    devices = [
      {
        id = "hetzner";
        name = "Hetzner";
        subtitle = "Cloud server · Germany";
        ssh = "root@91.99.204.136";
      }
      {
        id = "nixpi";
        name = "nixpi";
        subtitle = "Raspberry Pi 5 · Home";
        ssh = "root@nixpi.tail6650cb.ts.net";
      }
      {
        id = "nixzero";
        name = "nixzero";
        subtitle = "Raspberry Pi Zero 2 W · Home";
        ssh = "root@nixzero.tail6650cb.ts.net";
      }
    ];
  });
in {
  # Build the image on nixpi from the committed uptime_dashboard checkout first.
  virtualisation.oci-containers.containers.uptime-dashboard = {
    image = "uptime-dashboard:local";
    pull = "never";
    ports = ["127.0.0.1:13332:13332"];
    volumes = [
      "/var/lib/uptime-dashboard/data:/app/data"
      "/var/lib/uptime-dashboard/ssh:/app/ssh:ro"
      "${devices}:/app/config/devices.json:ro"
    ];
    environment = {
      SSH_IDENTITY_FILE = "/app/ssh/id_ed25519";
      SSH_KNOWN_HOSTS_FILE = "/app/ssh/known_hosts";
    };
    extraOptions = ["--cap-drop=ALL" "--security-opt=no-new-privileges" "--read-only" "--tmpfs=/tmp:rw,noexec,nosuid,size=16m"];
  };
  services.nginx.virtualHosts."uptime.infiniter.tech" = {
    enableACME = true;
    forceSSL = true;
    locations."/".proxyPass = "http://127.0.0.1:13332";
  };
  services.infiniter.websupportDDNS.records = ["uptime"];
  services.infiniter.fleet.apps."uptime.infiniter.tech" = {
    # The dashboard started at status.infiniter.tech. Its history still uses that ID.
    id = "nixpi/status.infiniter.tech";
    name = "Fleet status";
    healthPath = "/api/health";
    unit = "docker-uptime-dashboard";
    runtimeLabel = "NixOS container";
  };
  systemd.services.uptime-dashboard-backup = {
    description = "Back up the fleet status SQLite database";
    serviceConfig = {
      Type = "oneshot";
      UMask = "0077";
      # Allow for copying, checking and compressing a multi-GB database on SD.
      TimeoutStartSec = "30min";
    };
    path = [pkgs.sqlite pkgs.coreutils pkgs.findutils pkgs.gzip];
    script = ''
      set -eu
      mkdir -p /var/lib/uptime-dashboard/backups
      if [ -f /var/lib/uptime-dashboard/data/fleet.sqlite ]; then
        backup_dir=/var/lib/uptime-dashboard/backups
        backup="$backup_dir/fleet-$(date -u +%F).sqlite.gz"
        temporary=$(mktemp "$backup_dir/.fleet-XXXXXXXX.sqlite")
        trap 'rm -f "$temporary" "$temporary-journal" "$temporary-wal" "$temporary-shm" "$temporary.gz"' EXIT
        # Pin one WAL snapshot so incoming checks cannot restart the backup.
        sqlite3 -bail -readonly /var/lib/uptime-dashboard/data/fleet.sqlite \
          ".timeout 10000" "BEGIN" "SELECT count(*) FROM sqlite_schema" \
          ".backup '$temporary'" "COMMIT" >/dev/null
        test "$(sqlite3 -bail "$temporary" 'PRAGMA quick_check')" = ok
        gzip -1 "$temporary"
        gzip -t "$temporary.gz"
        mv -f "$temporary.gz" "$backup"
        find "$backup_dir" -type f \( -name 'fleet-*.sqlite' -o -name 'fleet-*.sqlite.gz' \) -mtime +7 -delete
      fi
    '';
  };
  systemd.timers.uptime-dashboard-backup = {
    wantedBy = ["timers.target"];
    timerConfig = { OnCalendar = "daily"; Persistent = true; };
  };
}
