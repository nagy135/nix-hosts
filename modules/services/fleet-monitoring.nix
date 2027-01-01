# The only list of what the fleet dashboard (uptime.infiniter.tech) shows for this host.
# Websites, containers and common system services are added automatically. Each service
# module sets the details it knows better, such as its name, unit and health path.
# The dashboard is public: a listed entry shows its name, domain and access link.
{
  config,
  lib,
  options,
  pkgs,
  ...
}: let
  inherit (lib) mkDefault mkOption types;
  cfg = config.services.infiniter.fleet;
  host = config.networking.hostName;
  docker = config.virtualisation.docker.enable;

  appModule = {
    name,
    config,
    ...
  }: {
    options = {
      id = mkOption {
        type = types.strMatching "[a-zA-Z0-9_.:@/-]+";
        default = "${host}/${name}";
        description = "Monitor ID. History and screenshots belong to it, so keep it when a hostname changes.";
      };
      name = mkOption {
        type = types.str;
        default = name;
        description = "Name on the dashboard.";
      };
      hidden = mkOption {
        type = types.bool;
        default = false;
        description = "Keep this entry off the dashboard and out of the checks.";
      };
      disabled = mkOption {
        type = types.bool;
        default = false;
        description = "List the entry as intentionally disabled, without checks.";
      };
      kind = mkOption {
        type = types.enum ["application" "static" "service"];
        default = "service";
        description = "application and static have a website, service has none.";
      };
      access = mkOption {
        type = types.enum ["public" "tailscale" "internal"];
        default =
          if config.domain == null
          then "internal"
          else "public";
        defaultText = "public with a domain, otherwise internal";
        description = "Who can open it.";
      };
      domain = mkOption {
        type = types.nullOr types.str;
        default = null;
        description = "Public hostname. nginx on this host and the public address are both checked.";
      };
      https = mkOption {
        type = types.bool;
        default = true;
        description = "Whether the website uses HTTPS.";
      };
      healthPath = mkOption {
        type = types.strMatching "/.*";
        default = "/";
        description = "Path to check on the website.";
      };
      acceptedCodes = mkOption {
        type = types.nullOr (types.listOf (types.ints.between 100 599));
        default = null;
        description = "HTTP codes that count as healthy. Null accepts 200 to 399.";
      };
      protected = mkOption {
        type = types.bool;
        default = false;
        description = "Treat 401 and 403 as a working login instead of a failure.";
      };
      accessUrl = mkOption {
        type = types.nullOr types.str;
        default = null;
        description = "Private link shown on the dashboard, such as a Tailscale address.";
      };
      localUrl = mkOption {
        type = types.nullOr (types.strMatching "http://(127\\.0\\.0\\.1|localhost)(:[0-9]+)?/.*");
        default = null;
        description = "Loopback health address for an entry without a website. Never shown publicly.";
      };
      unit = mkOption {
        type = types.nullOr types.str;
        default = null;
        description = "systemd service to check, without the .service suffix.";
      };
      container = mkOption {
        type = types.nullOr types.str;
        default = null;
        description = "Docker container to check instead of a unit.";
      };
      runtimeLabel = mkOption {
        type = types.str;
        default =
          if config.container != null
          then "Docker"
          else "systemd";
        defaultText = "Docker or systemd";
        description = "Label for the unit or container check.";
      };
      coveredUnits = mkOption {
        type = types.listOf types.str;
        default = [];
        description = "Further units that belong to this entry.";
      };
    };
  };

  website = vhost: {
    domain = mkDefault vhost.domain;
    https = mkDefault vhost.https;
    kind = mkDefault vhost.kind;
  };
  # A site served from files is static unless a unit or container stands behind it.
  siteKind = name: root:
    if root != null && cfg.apps.${name}.unit == null && cfg.apps.${name}.container == null
    then "static"
    else "application";
  usesHttps = vhost: lib.any (key: vhost.${key} or false) ["forceSSL" "addSSL" "onlySSL" "enableACME"];

  activeSites =
    lib.mapAttrs (name: vhost:
      website {
        domain =
          if vhost.serverName != null
          then vhost.serverName
          else name;
        https = usesHttps vhost;
        kind = siteKind name vhost.root;
      })
    (lib.optionalAttrs config.services.nginx.enable config.services.nginx.virtualHosts);
  disabledSites =
    lib.mapAttrs (name: vhost:
      website {
        domain = name;
        https = usesHttps vhost;
        kind = siteKind name (vhost.root or null);
      }
      // {disabled = mkDefault true;})
    cfg.disabledVirtualHosts;

  containers =
    lib.mapAttrs' (name: _:
      lib.nameValuePair "container/${name}" {container = mkDefault name;})
    (lib.optionalAttrs (config.virtualisation.oci-containers.backend == "docker") config.virtualisation.oci-containers.containers);

  # Services from stock NixOS options. The unlisted-unit check cannot see these.
  stock = {
    sshd = ["SSH" config.services.openssh.enable];
    tailscaled = ["Tailscale" config.services.tailscale.enable];
    nginx = ["Nginx" config.services.nginx.enable];
    docker = ["Docker" docker];
    postgresql = ["PostgreSQL" config.services.postgresql.enable];
    avahi-daemon = ["Avahi" config.services.avahi.enable];
    prometheus = ["Prometheus" config.services.prometheus.enable];
    prometheus-node-exporter = ["Prometheus node exporter" config.services.prometheus.exporters.node.enable];
  };
  stockServices =
    lib.mapAttrs' (unit: entry:
      lib.nameValuePair "service/${unit}" {
        name = mkDefault (builtins.elemAt entry 0);
        unit = mkDefault unit;
      })
    (lib.filterAttrs (_: entry: builtins.elemAt entry 1) stock);

  # A container behind a listed website is part of that entry.
  claimed = lib.concatMap (app:
    lib.optionals (app.domain != null) (lib.filter (x: x != null) [app.container app.unit]))
  (lib.attrValues cfg.apps);
  listed = lib.sort (a: b: a.id < b.id) (lib.attrValues (lib.filterAttrs (name: app:
    !app.hidden
    && !(lib.hasPrefix "container/" name
      && (builtins.elem app.container claimed || builtins.elem "docker-${app.container}" claimed)))
  cfg.apps));

  url = app: "${
    if app.https
    then "https"
    else "http"
  }://${app.domain}/";
  publish = app:
    {
      inherit (app) id name kind access protected;
      publicCheck = app.domain != null && app.access == "public";
    }
    // lib.optionalAttrs app.disabled {disabled = true;}
    // lib.optionalAttrs (app.domain != null) {
      inherit (app) domain;
      url = url app;
    }
    // lib.optionalAttrs (app.domain != null && app.healthPath != "/") {inherit (app) healthPath;}
    // lib.filterAttrs (_: value: value != null) {inherit (app) acceptedCodes accessUrl localUrl;}
    // lib.optionalAttrs (app.unit != null || app.container != null) {
      runtime =
        {label = app.runtimeLabel;}
        // (
          if app.container != null
          then {
            type = "docker";
            name = app.container;
          }
          else {
            type = "systemd";
            name = "${app.unit}.service";
          }
        );
    };

  quote = lib.escapeShellArg;
  # Every probe prints one complete line: index, kind, result.
  probes = lib.concatLists (lib.imap0 (index: app: let
    port =
      if app.https
      then "443"
      else "80";
    target =
      if app.localUrl != null
      then quote app.localUrl
      else "--resolve ${quote "${app.domain}:${port}:127.0.0.1"} ${quote (lib.removeSuffix "/" (url app) + app.healthPath)}";
  in
    lib.optionals (!app.disabled) (
      lib.optional (app.localUrl != null || app.domain != null) "http ${toString index} ${target} &"
      ++ (
        if app.container != null
        then ["container ${toString index} ${quote app.container} &"]
        else lib.optional (app.unit != null) "unit ${toString index} ${quote "${app.unit}.service"} &"
      )
    ))
  listed);
  observer = pkgs.writeShellScriptBin "fleet-observer" ''
    # Generated from services.infiniter.fleet.apps. Read-only; ignores arguments and stdin.
    set -u
    export PATH=${lib.makeBinPath ([pkgs.coreutils pkgs.curl config.systemd.package] ++ lib.optional docker config.virtualisation.docker.package)}
    http() {
      local index=$1 result
      shift
      result=$(curl --silent --output /dev/null --connect-timeout 3 --max-time 7 --noproxy '*' --write-out '%{http_code}\t%{time_total}' "$@" 2>/dev/null)
      printf '%s\thttp\t%s\n' "$index" "$result"
    }
    unit() {
      local result
      result=$(systemctl show --property=ActiveState --value -- "$2" 2>/dev/null) || result=unknown
      printf '%s\truntime\t%s\n' "$1" "$result"
    }
    container() {
      local result
      result=$(docker inspect --format '{{.State.Status}}|{{if .State.Health}}{{.State.Health.Status}}{{else}}none{{end}}' -- "$2" 2>/dev/null) || result=unknown
      printf '%s\truntime\t%s\n' "$1" "$result"
    }
    echo 'fleet-observer 1'
    cat ${pkgs.writeText "fleet-apps.json" (builtins.toJSON (map publish listed) + "\n")}
    ${lib.concatStringsSep "\n" probes}
    wait
  '';

  # Long-running units with a definition in this repository must be listed or hidden on purpose.
  covered = lib.concatMap (app:
    app.coveredUnits
    ++ lib.optional (app.unit != null) app.unit
    ++ lib.optional (app.container != null) "docker-${app.container}")
  (lib.attrValues cfg.apps);
  definedHere = lib.unique (lib.concatMap (definition:
    lib.optionals (lib.hasPrefix (toString ../..) (toString definition.file))
    (lib.attrNames definition.value))
  options.systemd.services.definitionsWithLocations);
  longRunning = name: let
    unit = config.systemd.services.${name};
    oneshot = (unit.serviceConfig.Type or "simple") == "oneshot";
  in
    unit.enable && (!oneshot || (unit.serviceConfig.RemainAfterExit or false));
in {
  options.services.infiniter.fleet = {
    disabledVirtualHosts = mkOption {
      type = types.attrsOf (types.attrsOf types.anything);
      default = {};
      description = ''
        Retained nginx virtual host definitions for intentionally disabled applications.
        These are listed as Disabled by the fleet dashboard and are not installed in nginx.
      '';
    };
    apps = mkOption {
      type = types.attrsOf (types.submodule appModule);
      default = {};
      description = ''
        What the public fleet dashboard shows and checks on this host. Websites use their nginx
        virtual host name as the key, other entries use service/<unit> or container/<name>.
      '';
    };
    setupUnits = mkOption {
      type = types.listOf types.str;
      default = [];
      description = "Units that only prepare the host and need no dashboard entry.";
    };
    unlistedUnits = mkOption {
      type = types.listOf types.str;
      internal = true;
      readOnly = true;
      description = "Long-running units of this repository that are neither listed nor hidden.";
    };
    published = mkOption {
      type = types.listOf types.attrs;
      internal = true;
      readOnly = true;
      description = "Entries as the dashboard receives them.";
    };
  };

  config = {
    services.infiniter.fleet = {
      apps = lib.mkMerge [activeSites disabledSites containers stockServices];
      published = map publish listed;
      unlistedUnits = lib.sort (a: b: a < b) (lib.filter (name:
        config.systemd.services ? ${name}
        && longRunning name
        && !(builtins.elem name covered)
        && !(builtins.elem name cfg.setupUnits))
      definedHere);
    };
    assertions = [
      {
        assertion = lib.allUnique (map (app: app.id) listed);
        message = "services.infiniter.fleet.apps: monitor IDs must be unique.";
      }
      {
        assertion = lib.all (app: lib.hasPrefix "${host}/" app.id) listed;
        message = "services.infiniter.fleet.apps: monitor IDs must start with ${host}/.";
      }
    ];

    environment.systemPackages = [observer];
    # The dashboard on nixpi may only run the observer with this key.
    users.users.root.openssh.authorizedKeys.keys = [
      ''restrict,command="${observer}/bin/fleet-observer" ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIO1w+eUKLUsEDBOLM6apmKL8TrMLjqXhSuROo76uruhw fleet-status-observer''
    ];
  };
}
