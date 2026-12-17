{
  config,
  pkgs,
  inputs,
  lib,
  username,
  userHome,
  ...
}: {
  imports = [
    ./lf.nix
    ./zsh.nix
    # ./z-lua.nix # sesh (tmux) requires zoxide
    ./zoxide.nix
    ./alacritty.nix
    ./kitty.nix
    ./eza.nix
    ./tmux.nix
    ./tuios.nix
    ./sesh.nix
    ./karabiner.nix
  ];
  home.username = username;
  home.homeDirectory = userHome;

  home.file."hammerspoon" = {
    source = ./config/hammerspoon;
    target = ".hammerspoon";
    recursive = true;
  };

  # Build against the host macOS SDK. Only the helper source enters the Nix store.
  home.activation.credentialPicker = lib.hm.dag.entryAfter ["linkGeneration"] ''
    (
      set -eu
      target="$HOME/.local/libexec/credential-picker"
      sourceFile=${./config/credential-picker.swift}
      if [ -x "$target" ] && [ "$(cat "$target.version" 2>/dev/null || true)" = "$sourceFile" ]; then
        exit 0
      fi
      if [ -n "''${DRY_RUN_CMD:-}" ]; then
        echo "Would build credential-picker"
        exit 0
      fi
      mkdir -p "$(dirname "$target")"
      tmp=$(mktemp -d "$target.XXXXXXXX")
      trap 'rm -f "$tmp/credential-picker" && rmdir "$tmp"' EXIT
      /usr/bin/swiftc -module-name CredentialPicker -O "$sourceFile" -o "$tmp/credential-picker"
      /usr/bin/codesign --force --sign - --options runtime "$tmp/credential-picker"
      mv -f "$tmp/credential-picker" "$target"
      echo "$sourceFile" > "$target.version"
    )
  '';

  home.file."wezterm" = {
    source = ./config/wezterm/.wezterm.lua;
    target = ".wezterm.lua";
  };

  home.file."ghostty" = {
    source = ./config/ghostty/config;
    target = ".config/ghostty/config";
  };

  home.file."aerospace" = {
    source = ./config/aerospace;
    target = ".config/aerospace";
    recursive = true;
  };

  home.file."sketchybar" = {
    source = ./config/sketchybar;
    target = ".config/sketchybar";
    recursive = true;
    executable = true;
  };

  home.file.".npmrc".text = lib.generators.toINIWithGlobalSection {} {
    globalSection = {
      prefix = "~/.npm-packages";
      "@sensory:registry" = "https://git.sensory-minds.com/api/v4/projects/428/packages/npm/";
      "//git.sensory-minds.com/api/v4/projects/428/packages/npm/:_authToken" = "\${NPM_TOKEN_SENSORY}";
      "@hdpbe:registry" = "https://git.sensory-minds.com/api/v4/projects/426/packages/npm/";
      "//git.sensory-minds.com/api/v4/projects/426/packages/npm/:_authToken" = "\${NPM_TOKEN_HDPBE}";
    };
  };

  home.stateVersion = "23.11";
  home.enableNixpkgsReleaseCheck = false;

  programs.home-manager.enable = true;
}
