# Deploying nix-hosts

Use `nagy135/nix-hosts`, branch `master`, for all five targets. The repositories `nagy135/nix-darwin` and `nagy135/nix-server` are deprecated. Make all configuration changes and deployments here. The `nix-darwin` flake input still provides the macOS framework. Use the [README](README.md) for the short nh workflow. Home Assistant OS is outside this flake.

## Before deployment

1. Confirm the machine, path, branch, remote, HEAD and working tree with `hostname`, `pwd`, `git status -sb`, `git remote -v` and `git rev-parse HEAD`. Preserve local edits and runtime files. Record `readlink -f /run/current-system` and the current profile before changing anything.
2. Stage new files. Run `bash scripts/check-hosts.sh` and `nix flake check --all-systems --no-build --no-write-lock-file`. Before changing Hetzner networking also run `bash scripts/check-hetzner-network.sh` as root on NixOS. Keep state versions, input pins and platform differences unless changing those is the task.
3. Commit and push the intended changes to `master`. On each affected host, pull with `git pull --ff-only origin master` and confirm HEAD matches the published commit. Build on that host. Never update inputs as a side effect of deployment.

## Macs

Run as the named user in `~/Code/nix-hosts`. Clone using the README on a new machine. Use the matching row only.

| Target | User | Build | Activate | Standalone home |
| --- | --- | --- | --- | --- |
| sensory | Viktor | `nh darwin build -H sensory .` | `nh darwin switch -H sensory .` | `nh home switch -c 'Viktor@sensory' .` |
| personal | viktornagy | `nh darwin build -H personal .` | `nh darwin switch -H personal .` | `nh home switch -c 'viktornagy@personal' .` |

Check the build diff before activation. Darwin includes Home Manager. If a standalone home was active, preserve that workflow by applying it last. Verify `darwin-version --json`, the system profile and the affected user files. Compare the selected `darwinConfigurations.<host>.system` output with `/run/current-system`. Roll back using the generation recorded before deployment.

### Updating and verifying sensory

Work locally as `Viktor` in `/Users/Viktor/Code/nix-hosts`. The Mac pushes `master` directly to `origin` (`git@github.com:nagy135/nix-hosts.git`). For a requested Mac dependency refresh, run `nix flake update nixpkgs-darwin nix-darwin home-manager-darwin nvf-darwin` and review `git diff -- flake.lock` before the checks above. Both Macs share those pins. Activate only the requested target.

After step 3 above, build and review the diff, switch Darwin, then apply the standalone home profile as shown in the `sensory` row. Verify both profiles against the published commit. If a later commit only changes documentation, pull it without reactivating and set `deployed` below to the last deployed commit's full SHA.

```sh
(
  set -eu
  deployed=$(git rev-parse HEAD)
  test "$(darwin-version --json | jq -er .configurationRevision)" = "$deployed"
  ref="git+file://$PWD?rev=$deployed"
  system=$(nix eval --raw --no-write-lock-file "$ref#darwinConfigurations.sensory.system.outPath")
  home=$(nix eval --raw --no-write-lock-file "$ref"'#homeConfigurations."Viktor@sensory".activationPackage.outPath')
  test "$system" = "$(readlink -f /run/current-system)"
  test "$system" = "$(readlink -f /nix/var/nix/profiles/system)"
  test "$home" = "$(readlink -f ~/.local/state/nix/profiles/home-manager)"
  test "$(readlink -f ~/.zshrc)" = "$(readlink -f "$home/home-files/.zshrc")"
  nix store info
)
```

### Hammerspoon shortcuts on sensory

For changes confined to [the shared bindings](darwin/home/hammerspoon-bindings.nix), use the [standalone Home Manager workflow](README.md#edit-shortcuts-on-sensory). Both Macs use these bindings. On sensory they also populate Keybind Launcher. Run locally as `Viktor` in `/Users/Viktor/Code/nix-hosts` after the checks, direct push to `origin/master` and fast-forward pull above.

Run `nh home build -c 'Viktor@sensory' .`, review the diff, then run `nh home switch -c 'Viktor@sensory' .`. Home Manager asks Hammerspoon to reload when the generated shortcuts change. Verify the standalone profile and both apps after the reload. A home-only switch leaves the Darwin system revision unchanged.

```sh
(
  set -eu
  deployed=$(git rev-parse HEAD)
  ref="git+file://$PWD?rev=$deployed"
  home=$(nix eval --raw --no-write-lock-file "$ref"'#homeConfigurations."Viktor@sensory".activationPackage.outPath')
  test "$home" = "$(readlink -f ~/.local/state/nix/profiles/home-manager)"
  for file in .hammerspoon/shortcuts.lua .config/keybind-launcher/config.toml; do
    cmp "$home/home-files/$file" "$HOME/$file"
  done
  ~/.local/bin/keybind-launcher validate
  ~/.local/bin/keybind-launcher reload
  ~/.local/bin/keybind-launcher status
  ~/.local/bin/keybind-launcher list
  hs -c 'for _,k in ipairs(hs.hotkey.getHotkeys()) do print(k.idx) end'
)
```

Check that the launcher reports a valid configuration and the expected actions. Compare the affected keys in Hammerspoon with the launcher entries. A disabled binding should disappear from both lists. Rex-only shortcuts are active only in Rex.

## NixOS

Use the root-owned checkout at `/etc/nix-hosts`. Leave `/etc/nixos` in place for recovery and runtime files, including `/etc/nixos/secrets/`. Always pass a flake target explicitly. A bare rebuild can select the old checkout.

| Host | SSH from the Mac | Target | Notes |
| --- | --- | --- | --- |
| nixpi | `ssh root@nixpi.tail6650cb.ts.net` | `nixpi` | Pi 5. Git uses a repository-specific read-only deploy key. |
| hetzner | `ssh root@91.99.204.136` | `hetzner` | Check networking and public services after the switch. |
| nixzero | `ssh infiniter@nixzero.tail6650cb.ts.net` then `sudo -i` | `nixzero` | Start the build on the Zero with nixpi reachable. Keep its remote builder and boot files. |

For a first deployment, configure read access to the private repository. Clone with `git clone --branch master git@github.com:nagy135/nix-hosts.git /etc/nix-hosts`. For a dedicated key use `git clone -c core.sshCommand="ssh -i /root/.ssh/nix-hosts -o IdentitiesOnly=yes" --branch master git@github.com:nagy135/nix-hosts.git /etc/nix-hosts` after registering that machine's public key as a read-only deploy key. Never reuse the Zero's builder key for Git.

In a root shell, set `host` to the exact target in the table. Check the hostname before continuing.

```sh
cd /etc/nix-hosts
host=$(hostname -s)
case "$host" in nixpi|hetzner|nixzero) ;; *) echo "Unexpected host $host"; exit 1 ;; esac
git status -sb
git pull --ff-only origin master
git rev-parse HEAD
before=$(readlink -f /run/current-system)
systemctl --failed --no-legend
candidate=$(nix build --no-link --print-out-paths --no-write-lock-file ".#nixosConfigurations.$host.config.system.build.toplevel") || exit 1
nix store diff-closures "$before" "$candidate"
```

If the candidate equals both the running system and the system profile, the checkout migration is complete. Skip reactivation. For a no-change migration, investigate any mismatch before switching. For an intended change, review the closure and dry activation, then apply it on the target.

```sh
nixos-rebuild dry-activate --flake ".#$host" --no-write-lock-file
nixos-rebuild switch --flake ".#$host" --no-write-lock-file
test "$(readlink -f /run/current-system)" = "$candidate"
test "$(readlink -f /nix/var/nix/profiles/system)" = "$candidate"
systemctl --failed --no-legend
```

Verify SSH and the affected services from a second connection before closing the original session. If a new generation fails, use `nixos-rebuild switch --rollback` and check the recorded store path. Report unreachable hosts separately. Evaluation alone does not establish a successful deployment.

## Layout and secrets

Only `parts/` is automatically imported. Keep lower-level NixOS, nix-darwin, Home Manager, NVF and package expressions outside it. The two nixpkgs branches, Home Manager versions and NVF versions can move independently. Keep the Zero minimal. Never copy old secrets, Wi-Fi credentials, build artifacts or unreviewed Git histories into this repo. The disabled Hermes dashboard needs a fresh runtime credential before it can be enabled.

## Fleet dashboard list

[uptime.infiniter.tech](https://uptime.infiniter.tech) shows what `services.infiniter.fleet.apps` contains, and nothing else defines that list. nginx sites, retained disabled sites, containers and common system services are added [automatically](modules/services/fleet-monitoring.nix). Set the name, health path, and unit or container beside the service. The page is public, so tailnet-only services stay off it unless they are added explicitly; use `hidden = true` for the rest. `scripts/check-hosts.sh` fails for a long-running unit that is neither listed nor hidden. Switching a host updates the dashboard. Keep the `id` of an entry when its hostname changes, because its history and screenshot use it.

## Fleet service map

When Viktor asks to update the fleet service map, refresh [docs/fleet-services.html](docs/fleet-services.html). It is the source for the public page at [html.infiniter.tech/fleet-services](https://html.infiniter.tech/fleet-services).

1. Use the fleet-work skill to identify the devices and reach them. Take a read-only inventory of running services and containers, served static sites, and Home Assistant apps. Use the host configurations to identify services on devices you cannot reach. Follow reverse proxies to the host running the workload.
2. Update the service and device entries in the HTML, including the snapshot date and any offline-device notes. Mark config-only placements as unverified. Keep the map self-contained and use public-safe service and device labels.
3. Open the map and check that searching finds the right devices, including a service deployed on more than one device. Commit and push the update to `master`. Use the html-share skill to replace the public `fleet-services` page with the committed HTML and verify the link.
