# nix-hosts

One private flake configures two Macs and three NixOS machines. Each command targets one host. The five hosts share a lock file, so an input update can affect more than one machine on its next rebuild.

## Update my Mac with nh

Run these commands as your normal user. On the work Mac, apply the latest committed setup with

```sh
cd ~/Code/nix-hosts
git pull --ff-only origin master
nh darwin switch -H sensory .
```

On the personal Mac use `nh darwin switch -H personal .` instead. The dot means the current checkout. Always pass the host name because the flake names can differ from the macOS computer names. Allow sudo when prompted.

| Goal | Work Mac | Personal Mac |
| --- | --- | --- |
| Build and inspect without activating | `nh darwin build -H sensory .` | `nh darwin build -H personal .` |
| Apply local edits or pulled changes | `nh darwin switch -H sensory .` | `nh darwin switch -H personal .` |
| Refresh only the Mac package set and switch with confirmation | `nh darwin switch -a -H sensory -U nixpkgs-darwin .` | `nh darwin switch -a -H personal -U nixpkgs-darwin .` |
| Apply only user settings | `nh home switch -c 'Viktor@sensory' .` | `nh home switch -c 'viktornagy@personal' .` |

A Darwin switch includes Home Manager. Use the last row for a standalone Home Manager update. If you maintain a standalone profile as well, run its command last. Reopen your shell to pick up shell changes.

### Update several Mac dependencies together

To refresh the Mac package set, nix-darwin, Home Manager and Neovim while leaving the Linux pins alone, run the following from the repository. Substitute `personal` on that Mac.

```sh
nix flake update nixpkgs-darwin nix-darwin home-manager-darwin nvf-darwin
git diff -- flake.lock
nh darwin build -H sensory .
bash scripts/check-hosts.sh
git add flake.lock
git commit -m "chore: update Mac flake inputs"
git push origin master
nh darwin switch -H sensory .
```

The one-input shortcut with `-U` also edits the lock file. Review and commit that change so the other Mac can reproduce it. Lowercase `-u` updates **every** input, including Linux. Use it only for an intentional fleet-wide update. Azure CLI and Atuin have explicit revision pins in [flake.nix](flake.nix).

### First checkout and recovery

Clone once with a GitHub identity that has access to the private repository.

```sh
git clone --branch master git@github.com:nagy135/nix-hosts.git ~/Code/nix-hosts
cd ~/Code/nix-hosts
```

After applying Home Manager, open a new shell and use `cd-nix` to enter this checkout. On nixpi and Hetzner, the shortcut opens the user clone at `~/Code/nix-hosts`. Deploy from the separate root checkout at `/etc/nix-hosts`. Stage any new files with `git add` before building so Nix sees them.

Check the running revision with `darwin-version --json` and compare it with `git rev-parse HEAD`. If you need the previous system, run `sudo darwin-rebuild --list-generations` and `sudo darwin-rebuild --switch-generation NUMBER`. A standalone Home Manager generation has its own history under `home-manager generations`.

## Where to make changes

| Path | Contents |
| --- | --- |
| [parts](parts) | Automatically imported flake-parts modules, host selection, shared editor, work tools and checks |
| [darwin](darwin) | macOS settings, apps, dotfiles and Mac Home Manager modules |
| [modules/nvf](modules/nvf) | Shared Neovim configuration for the Macs and Pi 5, with platform-specific settings |
| [hosts](hosts) and [modules](modules) | Linux hardware, networking and services |
| [home.nix](home.nix) and [home](home) | Linux Home Manager settings for the Pi 5 and Hetzner |

## Servers and validation

The Linux targets are `nixpi`, `nixzero` and `hetzner`. See [the deployment guide](AGENTS.md) for all five hosts and [Linux notes](docs/linux.md) for service and recovery details. The Zero needs its Pi 5 build worker.

```sh
bash scripts/check-hosts.sh
nix flake check --all-systems --no-build --no-write-lock-file
```

Both commands evaluate configurations without deploying. The script also checks the Zero SD image and the WoW proxy settings. Build Linux systems on their targets. Keep runtime credentials, Wi-Fi settings and generated images out of Git.
