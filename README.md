# nix-hosts

Use `nagy135/nix-hosts` on `master` for all fleet changes and deployments. It replaces the deprecated `nagy135/nix-darwin` and `nagy135/nix-server` repositories. Read the [deployment instructions](AGENTS.md) before making changes.

One flake configures two Macs and three NixOS machines. Each rebuild targets one host. All five share [flake.lock](flake.lock), so an input update can affect several machines on their next rebuild.

```mermaid
---
config:
  flowchart:
    nodeSpacing: 25
    rankSpacing: 42
    padding: 10
---
flowchart TD
    accTitle: The five nix-hosts configurations
    accDescr: The two Macs use nix-darwin. The Pi 5, Hetzner server and Pi Zero 2 W use NixOS. All except the Pi Zero share the NVF Neovim configuration.

    fleet(["<b>nix-hosts</b><br/>flake.nix + parts/"])
    fleet --> mac["<b>nix-darwin</b><br/>Apple Silicon"]
    fleet --> linux["<b>NixOS</b><br/>ARM64 + x86-64"]

    mac --> sensory["<b>sensory</b><br/>Work Mac<br/>Azure + K8s · NVF"]
    mac --> personal["<b>personal</b><br/>Personal Mac<br/>Desktop apps · NVF"]
    linux --> nixpi["<b>nixpi</b><br/>Pi 5<br/>Nextcloud · NVF"]
    linux --> hetzner["<b>hetzner</b><br/>Cloud server<br/>Web apps · NVF"]
    linux --> nixzero["<b>nixzero</b><br/>Pi Zero 2 W<br/>SD image"]

    linkStyle default stroke:#8194aa,stroke-width:1.5px
    classDef root fill:#27354c,stroke:#64748b,color:#ffffff
    classDef darwin fill:#dbeafe,stroke:#5281c1,color:#172f54
    classDef nixos fill:#d1fae5,stroke:#38967a,color:#114638
    class fleet root
    class mac,sensory,personal darwin
    class linux,nixpi,hetzner,nixzero nixos
```

## Which hosts use each module?

Follow the arrows from shared modules to hosts and their local settings. Both Macs get [NVF](modules/nvf) through `darwin.workstation`. The Pi 5 and Hetzner get it through `nixos.server`, which imports `nixos.editor`.

```mermaid
---
config:
  flowchart:
    nodeSpacing: 25
    rankSpacing: 42
    padding: 10
---
flowchart LR
    accTitle: Shared modules and host-specific configuration
    accDescr: NVF reaches both Macs through darwin.workstation and both nixpi and hetzner through nixos.editor in nixos.server. All Linux hosts import fleet-monitoring. The Zero uses a minimal profile without NVF.

    mac["<b>darwin.workstation</b><br/>Apps + defaults<br/>Home Manager"]
    editor["<b>modules/nvf</b><br/>Neovim + plugins"]
    server["<b>nixos.server</b><br/>Users + banner<br/>Home Manager"]
    fleet["<b>fleet-monitoring</b><br/>Inventory options"]

    mac --> sensory([<b>sensory</b>]) & personal([<b>personal</b>])
    editor --> mac
    editor -->|nixos.editor| server
    server --> nixpi([<b>nixpi</b>]) & hetzner([<b>hetzner</b>])
    fleet --> server
    fleet ---> nixzero([<b>nixzero</b>])

    sensory --> work["<b>darwin.work</b><br/>Azure CLI + Kubernetes"]
    personal --> base["<b>Personal settings</b><br/>User + Neru config"]
    nixpi --> pi["<b>Pi 5 services</b><br/>Nextcloud + T3 Code"]
    hetzner --> web["<b>Web apps</b><br/>DOKE + Expenses"]
    nixzero --> zero["<b>Minimal system</b><br/>SD image + boot checks"]

    linkStyle default stroke:#8194aa,stroke-width:1.5px
    classDef host fill:#27354c,stroke:#64748b,color:#ffffff
    classDef darwin fill:#dbeafe,stroke:#5281c1,color:#172f54
    classDef nixos fill:#d1fae5,stroke:#38967a,color:#114638
    classDef shared fill:#ede9fe,stroke:#9476cc,color:#422777
    class sensory,personal,nixpi,hetzner,nixzero host
    class mac,work,base darwin
    class server,fleet,pi,web,zero nixos
    class editor shared
```

<details>
<summary>Explore the module imports by host</summary>

[flake.nix](flake.nix) loads every module in [parts/](parts). The [Darwin](parts/darwin.nix) and [Linux](parts/linux.nix) modules select what each machine imports.

| Hosts | Shared configuration |
| --- | --- |
| Both Macs | [System settings and apps](darwin/configuration/default.nix), [Home Manager](darwin/home/default.nix) for Zsh, Kitty, tmux, TuiOS, Karabiner and desktop dotfiles |
| Both Macs + `nixpi` + `hetzner` | [Editor module](parts/editor.nix) and [NVF plugins](modules/nvf/default.nix). The [Markdown extension](modules/nvf/modules/markdown-darwin.nix) is Mac-only. |
| All three Linux hosts | [Fleet inventory options](modules/services/fleet-monitoring.nix) and [SSH public keys](modules/ssh-keys.nix) |
| `nixpi` + `hetzner` | `nixos.server` supplies [users](modules/users.nix), [login banners](modules/system/login-banner.nix) and [Home Manager](home.nix). Each host also imports [Sentinel](modules/services/sentinel.nix) and [dynamic DNS](modules/services/websupport-ddns.nix). |

| Host | Host-specific configuration |
| --- | --- |
| `sensory` | [Work tools](parts/work.nix) add Azure CLI, kubectl, kubelogin and Lens. [Work Neru bindings](darwin/configuration/neru/sensory/config.toml) |
| `personal` | [Personal Neru bindings](darwin/configuration/neru/config.toml) and the standard Mac package set |
| [nixpi](hosts/nixpi/default.nix) | [Pi base](modules/system/base.nix), [T3 Code](pkgs/t3code-server.nix), [Nextcloud](modules/services/nextcloud.nix), [uptime dashboard](modules/services/uptime-dashboard.nix), [Agent Office](modules/services/agent-office.nix), [Fitness AI](modules/services/fitness-ai.nix), [Wiki Around Me](modules/services/wiki-around-me.nix), [Travel Planner](modules/services/travel-planner.nix) and [Secret Share](modules/services/secret-share.nix) |
| [hetzner](hosts/hetzner/default.nix) | [Server settings](hosts/hetzner/system.nix), [WoW Browser](modules/services/wow-browser.nix), [Thinking with Rifts](modules/services/thinking-with-rifts.nix), [DOKE](modules/services/doke.nix), [Expenses](modules/services/expenses.nix) and [HTML sharing](modules/services/html-sharing.nix) |
| [nixzero](hosts/nixzero/default.nix) | Minimal SD image, [boot diagnostics](modules/nixzero-boot-diagnostics.nix) and [boot updates](modules/nixzero-updates.nix). The Zero [sends builds to the Pi 5](docs/NIXZERO_SETUP.md). |

**Imported but disabled** — [Hermes](modules/services/hermes.nix) on both servers, [system status](modules/services/system-status.nix) on the Pi 5, [OpenCode projects](modules/opencode-projects.nix) on Hetzner and [Homebrew](darwin/configuration/homebrew.nix) on both Macs.

</details>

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

### Edit shortcuts on sensory

Edit [hammerspoon-bindings.nix](darwin/home/hammerspoon-bindings.nix) to change a Hammerspoon shortcut or its picker label. For example, `(bind "alt+g" "clipboard.pasteText" "Paste typed text")` calls the `pasteText` function exported by [clipboard.lua](darwin/home/config/hammerspoon/bindings/clipboard.lua). Use `repeating` for actions that should repeat while the key is held. Both Macs use these bindings. Only sensory also lists them in keybind-launcher.

Edit [keybind-launcher.nix](darwin/home/keybind-launcher.nix) for the picker shortcut and the ordered groups in `bind`. Press **⌘,** inside the picker to toggle the overview. Move entries or entire groups to change their display order. Hammerspoon entries follow the shared bindings file. Keep the corresponding shortcuts assigned in Raycast.

Run `nh home switch -c 'Viktor@sensory' .` here to regenerate `~/.hammerspoon/shortcuts.lua` and `~/.config/keybind-launcher/config.toml`. Home Manager asks a running Hammerspoon to reload when the generated shortcuts change. Check the running agent with `keybind-launcher status`. Install or update the app separately with the [launcher installer](https://github.com/nagy135/keybind-launcher).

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

Clone the public repository once.

```sh
git clone --branch master https://github.com/nagy135/nix-hosts.git ~/Code/nix-hosts
cd ~/Code/nix-hosts
```

After applying Home Manager, open a new shell and use `cd-nix` to enter this checkout. On nixpi and Hetzner, the shortcut opens the user clone at `~/Code/nix-hosts`. Deploy from the separate root checkout at `/etc/nix-hosts`. Stage any new files with `git add` before building so Nix sees them.

Check the running revision with `darwin-version --json` and compare it with `git rev-parse HEAD`. If you need the previous system, run `sudo darwin-rebuild --list-generations` and `sudo darwin-rebuild --switch-generation NUMBER`. A standalone Home Manager generation has its own history under `home-manager generations`.

## Where to make changes

| Path | Contents |
| --- | --- |
| [parts](parts) | Automatically imported flake-parts modules, host selection, shared editor, work tools and checks |
| [darwin](darwin) | macOS settings, apps, dotfiles and Mac Home Manager modules |
| [modules/nvf](modules/nvf) | Shared Neovim configuration for the Macs, Pi 5 and Hetzner, with platform-specific settings |
| [hosts](hosts) and [modules](modules) | Linux hardware, networking and services |
| [home.nix](home.nix) and [home](home) | Linux Home Manager settings for the Pi 5 and Hetzner |

## Servers and validation

The Linux targets are `nixpi`, `nixzero` and `hetzner`. See [the deployment guide](AGENTS.md) for all five hosts and [Linux notes](docs/linux.md) for service and recovery details. The Zero needs its Pi 5 build worker.

```sh
bash scripts/check-hosts.sh
nix flake check --all-systems --no-build --no-write-lock-file
```

Both commands evaluate configurations without deploying. The script also checks the Zero SD image and the WoW proxy settings. Build Linux systems on their targets. Keep runtime credentials, Wi-Fi settings and generated images out of Git.
