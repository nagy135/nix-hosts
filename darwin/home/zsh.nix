{
  inputs,
  pkgs,
  lib,
  ...
}: let
  atuinPackage = inputs.nixpkgs-atuin.legacyPackages.${pkgs.stdenv.hostPlatform.system}.atuin;
  # Clang 23 rejects the git_config_entries ** passed to a void ** store.
  # Use the value form until gitstatus's libgit2 fork fixes the call.
  gitstatusLib = pkgs.gitstatus.romkatv_libgit2.overrideAttrs (old: {
    postPatch =
      (old.postPatch or "")
      + ''
        substituteInPlace src/config_file.c \
          --replace-fail '__atomic_store(&entry->payload, &entries,' '__atomic_store_n(&entry->payload, entries,'
      '';
  });
  powerlevel10k = pkgs.zsh-powerlevel10k.override {
    gitstatus = pkgs.gitstatus.overrideAttrs (old: {
      buildInputs =
        map (dep:
          if dep == pkgs.gitstatus.romkatv_libgit2
          then gitstatusLib
          else dep)
        old.buildInputs;
    });
  };
  functionsScripts = pkgs.writeShellScript "zshfunctions" ''
    fzfvim(){
    # find file in $1, open it with vim and put it into clipboard
    	file=$(find -L $1 | fzf)
    		if [[ ! -z $file ]]; then
    			vim $file
    				fi
    				echo $file
    				echo -n "$file" | pbcopy
    }
    cf(){
    	fzfvim "$HOME/.config"
    }
    cdot(){
    	fzfvim "$HOME/.dots"
    }
    sc(){
    	fzfvim "$HOME/.scripts"
    }
    co(){
    	fzfvim "$HOME/Code"
    }
    c() {
    # change directory and list its files
    	cd "$@" && ls;
    }
    p(){
        pi --thinking "low" -p "$@"
    }

    pbpath(){
    	if [[ -z "$1" ]]; then
    		echo "usage: pbpath <path>" >&2
    		return 1
    	fi

    	print -rn -- "''${1:A}" | pbcopy
    }

    gop() { # go project
    	choice=$(find ~ -maxdepth 6 -type d -o -type l | fzf)
    		[[ ! -z $choice ]] \
    		&& cd $choice \
    			&& ls -l
    }

    zat() {
    # open zathura in background
    	zathura $1 & exit;
    }

    copy_chmod_chown(){
    	sudo chmod --reference=$1 $2
    	sudo chown --reference=$1 $2
    }

    f(){
    	q=$(echo "$@" | sed 's/\s\+/%20/g')
    	open "https://google.com/search?q=$q";
    }

    git-last-commits(){
    	NL=$'\n'

    	branches=$(git branch -r | awk '{print $1}')
    	results="";

    	while read branch_name; do
    		result=$(git show \
    				--color=always \
    				--pretty=format:"%Cgreen%ci %Cblue%cr %Cred%cn %Creset" $branch_name \
    				| head -n 1)
    					 results="$results''${NL}$result#$branch_name"
    					 done <<< "$branches"
    					 echo "$results" | sort -r | column -t -s'#' | tr '#' ' '
    }

    video_to_facebook(){
    	filename=$(basename $1 .mp4)
    	ffmpeg -i $1 -c:v libx264 -preset slow -crf 20 -c:a aac -b:a 160k -vf format=yuv420p -movflags +faststart "$filename"_h264.mp4
    }

    proj(){
    	folder=~/Apps
    	choice=$(ls $folder | fzf)
    	[[ ! -z $choice ]] && cd "$folder/$choice" && ls -la
    }

    lfcd () {
    	tmp="$(mktemp)"
    	lf -last-dir-path="$tmp" "$@"
    	if [ -f "$tmp" ]; then
    		dir="$(cat "$tmp")"
    		rm -f "$tmp"
    		[ -d "$dir" ] && [ "$dir" != "$(pwd)" ] && cd "$dir"
    	fi
    }

    run-k9s() {
      if [[ -z "$1" || -z "$2" ]]; then
        echo "usage: run-k9s <context> <namespace>" >&2
        return 1
      fi

      GODEBUG=netdns=go k9s --context "$1" -n "$2"
    }

    prod-hdplus-k9s() {
    	run-k9s aks-green-engine-prod-weu hdplus
    }

    dev-hdplus-k9s() {
    	run-k9s aks-green-engine-dev-weu hdplus
    }
  '';
in {
  home.packages = [
    powerlevel10k
    atuinPackage
  ];

  programs.atuin = {
    enable = true;
    package = atuinPackage;
    enableZshIntegration = true;
    flags = [
      "--disable-up-arrow"
    ];
  };

  programs.zsh = {
    enable = true;
    syntaxHighlighting.enable = true;
    enableCompletion = true;
    # Only run the full audit+dump once a day; otherwise reuse the cached
    # dump with `compinit -C` (skips the security audit and re-dump).
    # Cuts shell startup ~0.85s -> ~0.12s.
    #
    # The dump self-refreshes when it's >24h old. To pick up newly-installed
    # completions sooner, force a rebuild: `rm ~/.zcompdump` then open a shell.
    #
    # extendedglob is needed for the (#q...) age qualifier; enable it
    # locally so the option doesn't leak into the interactive shell.
    completionInit = ''
      autoload -Uz compinit
      () {
        setopt localoptions extendedglob
        if [[ -n $HOME/.zcompdump(#qN.mh+24) ]]; then
          compinit
        else
          compinit -C
        fi
      }
    '';
    autosuggestion.enable = true;
    defaultKeymap = "viins";
    shellAliases = {
      lg = "lazygit --ucf ~/.config/lazygit/config.yml";
      lgs = "lazygit --ucf ~/.config/lazygit/config_side-by-side.yml";
      lzd = "lazydocker";
      nix-shell = "nix-shell --run \"$SHELL\"";

      claude = "claude --permission-mode auto";

      cdc = "cd ~/Code";
      cdd = "cd ~/.dots";

      mv = "mv -v";
      cp = "cp -v";
      rm = "rm -v";

      q = "exit";
      ":q" = "exit";

      vim = "nvim";
      cd-nix = "cd ~/Code/nix-hosts";
    };

    plugins = [
      {
        name = "powerlevel10k";
        src = powerlevel10k;
        file = "share/zsh-powerlevel10k/powerlevel10k.zsh-theme";
      }
      {
        name = "powerlevel10k-config";
        src = lib.cleanSource ./config;
        file = "p10k.zsh";
      }
    ];
    envExtra = ''
      export EDITOR=nvim
      export HISTFILE=$HOME/.zsh_history
      if [[ -x /opt/homebrew/bin/brew ]]; then
        export HOMEBREW_PREFIX=/opt/homebrew
        export HOMEBREW_CELLAR=/opt/homebrew/Cellar
        export HOMEBREW_REPOSITORY=/opt/homebrew
        export PATH=/opt/homebrew/bin:/opt/homebrew/sbin:$HOME/Code/glab-pipelines/bin:$PATH
        export MANPATH=/opt/homebrew/share/man:''${MANPATH:-}
        export INFOPATH=/opt/homebrew/share/info:''${INFOPATH:-}
      fi
      export PATH=$PATH:$HOME/.scripts
      export JAVA_HOME=/Library/Java/JavaVirtualMachines/zulu-17.jdk/Contents/Home
    '';
    initContent = ''
      source ${functionsScripts}

      # Record selected SSH connections in shell history when the wrapper is available.
      if [[ -f "$HOME/.scripts/resources/ssh-fzf.zsh" && -r "$HOME/.scripts/resources/ssh-fzf.zsh" ]]; then
        source "$HOME/.scripts/resources/ssh-fzf.zsh"
      fi

      any-nix-shell zsh --info-right | source /dev/stdin

      [ -f ~/.zshenv_secret ] && source ~/.zshenv_secret

      export PATH=~/.npm-packages/bin:$PATH
      export NODE_PATH=~/.npm-packages/lib/node_modules

      bindkey '^R' history-incremental-search-backward

      bindkey '^P' history-search-backward
      bindkey '^N' history-search-forward

      setopt noincappendhistory
      setopt nosharehistory
      setopt appendhistory

      zstyle ':completion:*' matcher-list 'm:{a-z}={A-Za-z}'
      zstyle ':completion:*' list-colors "$${(s.:.)LS_COLORS}"

      autoload -z edit-command-line
      zle -N edit-command-line
      bindkey "^G" edit-command-line

      # Expands history expressions like !! or !$ when you press space
      bindkey ' ' magic-space

      # -------------------------------------------
      # 9. Custom Widgets
      # -------------------------------------------
      # Clear screen but keep current command buffer
      function clear-screen-and-scrollback() {
        echoti civis >"$TTY"
        printf '%b' '\e[H\e[2J\e[3J' >"$TTY"
        echoti cnorm >"$TTY"
        zle redisplay
      }
      zle -N clear-screen-and-scrollback
      bindkey '^X^L' clear-screen-and-scrollback

      # Copy current command buffer to clipboard (macOS)
      function copy-buffer-to-clipboard() {
        echo -n "$BUFFER" | pbcopy
        zle -M "Copied to clipboard"
      }
      zle -N copy-buffer-to-clipboard
      bindkey '^X^Y' copy-buffer-to-clipboard

      # export NVM_DIR="$HOME/.nvm"
      # [ -s "$HOMEBREW_PREFIX/opt/nvm/nvm.sh" ] && \. "$HOMEBREW_PREFIX/opt/nvm/nvm.sh" # This loads nvm

      source ${pkgs.zsh-fzf-tab}/share/fzf-tab/fzf-tab.plugin.zsh
    '';
  };
}
