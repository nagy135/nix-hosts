{
  pkgs,
  config,
  neovimPackage,
  ...
}: let
  latestMacmon = pkgs.callPackage ./macmon.nix {};
in {
  environment.systemPackages = with pkgs;
    [
      home-manager
      git-crypt
      # transmission_4
      iina
      pi-coding-agent
      nh
      qemu
      lazydocker
      lazygit
      postman
      gh
      tmux
      fx
      csvlens
      bat
      deno
      dust
      figlet
      nodejs_latest
      typescript
      bun
      pnpm
      pqiv
      portal
      yq
      alacritty
      # audacity
      go
      zig
      ripgrep
      tldr
      fastfetch
      stow
      # gimp
      jq
      htop
      fzf
      git
      spacebar
      arduino-cli
      silicon
      mpv
      ncdu
      neovimPackage
      nmap
      mods
      delta
      rustup
      typst
      wget
      yarn
      sketchybar
      yazi
      spotify-player
      zx
      keycastr
      ffmpeg
      yt-dlp
      python3
      vi-mongo
      mongodb-tools
      postgresql
      any-nix-shell
      latestMacmon
    ]
    ++ config.fleet.extraPackages;
}
