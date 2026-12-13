#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")/.."

# One evaluation shares package sets between hosts. Require every target to
# exist even if someone accidentally drops one from the host inventory.
nix eval --no-write-lock-file --json .#checks --apply 'checks: {
  sensory = checks.aarch64-darwin.sensory.drvPath;
  personal = checks.aarch64-darwin.personal.drvPath;
  "Viktor@sensory" = checks.aarch64-darwin.home-Viktor-sensory.drvPath;
  "viktornagy@personal" = checks.aarch64-darwin.home-viktornagy-personal.drvPath;
  hetzner = checks.x86_64-linux.hetzner.drvPath;
  nixpi = checks.aarch64-linux.nixpi.drvPath;
  nixzero = checks.aarch64-linux.nixzero.drvPath;
  image = checks.aarch64-linux.nixzero-image.drvPath;
}'
printf 'Checking WoW API proxy address configuration...\n'
wow_proxy_trusted=$(nix eval --json --no-write-lock-file \
  .#nixosConfigurations.hetzner.config --apply 'config:
    let location = config.services.nginx.virtualHosts."wow-api.infiniter.tech".locations."/";
    in config.systemd.services.wow-api.environment.WOW_TRUST_LOOPBACK_PROXY == "1"
       && builtins.match ".*proxy_set_header X-Real-IP [$]remote_addr;.*" location.extraConfig != null')
if [[ "$wow_proxy_trusted" != true ]]; then
  echo 'The WoW API requires Nginx to overwrite X-Real-IP.' >&2
  exit 1
fi

echo 'All five systems, both Mac homes, the Zero image and the WoW proxy passed evaluation.'
