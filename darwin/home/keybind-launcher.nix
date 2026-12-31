{
  lib,
  pkgs,
  ...
}: let
  toml = pkgs.formats.toml {};
  external = key: description: symbol: lua: {
    inherit key description symbol;
    register = false;
    script = "/Applications/Hammerspoon.app/Contents/Frameworks/hs/hs";
    args = ["-c" lua];
  };

  # The owning app registers the shortcut. Derive the picker action from the same key.
  ownedShortcut = bundle: owner: key: title: symbol: let
    parts = lib.splitString "+" key;
    mods = lib.concatMapStringsSep "," builtins.toJSON (lib.init parts);
    letter = builtins.toJSON (lib.last parts);
  in
    external key title symbol ''
      if hs.application.get(${builtins.toJSON bundle}) then
        hs.eventtap.keyStroke({${mods}}, ${letter}, 0)
      else
        hs.alert.show(${builtins.toJSON (owner + " is not running")})
      end
    '';

  raycast = ownedShortcut "com.raycast.macos" "Raycast";

  # Keep launcher-specific presentation out of the shared Hammerspoon bindings.
  symbols = {
    "navigation.helloWorld" = "exclamationmark.bubble";
    "navigation.left" = "arrow.left";
    "navigation.down" = "arrow.down";
    "navigation.up" = "arrow.up";
    "navigation.right" = "arrow.right";
    "layout.switch" = "keyboard";
    "scripts.resizeClipboardImage" = "photo";
    "clipboard.pasteText" = "textformat";
    "clipboard.openKittyDnd" = "clipboard";
    "rex.toggleBadge" = "bell.badge";
  };
  hammerspoon = binding:
    external binding.shortcut
    (binding.description + lib.optionalString (binding.rexOnly or false) " (Rex only)")
    (symbols.${binding.action} or "terminal")
    ''require("utils.hotkeys").run(${builtins.toJSON binding.action})'';

  group = name: map (binding: binding // {group = name;});
  app = key: app: {inherit key app;};
in {
  home.sessionPath = ["$HOME/.local/bin"];

  home.file.".config/keybind-launcher/config.toml".source = toml.generate "keybind-launcher.toml" {
    settings.picker = "alt+shift+k";

    # The overview follows this order, both between and within groups.
    bind =
      group "Apps" [
        (app "alt+1" "Ardia")
        (app "alt+2" "Rex")
        (app "alt+3" "Google Chrome")
        (app "alt+4" "~/Applications/Chrome Apps.localized/Google Chat.app")
        (app "alt+5" "Mail")
        (app "alt+6" "Finder")
        ((app "alt+7" "~/Applications/Chrome Apps.localized/Calendar.app") // {description = "Google Calendar";})
        (app "alt+shift+b" "BambuStudio")
        (app "alt+s" "~/Applications/Chrome Apps.localized/Bitwarden.app")
        (app "ctrl+alt+cmd+c" "Calculator")
        (app "alt+shift+a" "ChatGPT")
        (app "alt+cmd+1" "Dia")
        (app "alt+shift+1" "Helium")
        (app "alt+i" "/Applications/Nix Apps/IINA.app")
        (app "ctrl+alt+cmd+i" "Image-Dreamer")
        (app "alt+shift+s" "Keyfold")
        (app "ctrl+alt+cmd+p" "Pipelines")
        (app "alt+t" "Quick Translator")
        (app "alt+m" "Spotify")
        (app "alt+a" "T3 Code (Beta)")
        (app "ctrl+alt+cmd+d" "Thread Deck")
        (app "alt+shift+7" "Toggl Tracker")
      ]
      ++ group "Utilities" [
        (app "alt+shift+cmd+o" "Application Sound Control")
        (app "alt+shift+cmd+a" "Audio Notifications")
        {
          key = "ctrl+alt+cmd+a";
          description = "Audio Notifications: Toggle History";
          symbol = "clock.arrow.circlepath";
          # The launcher rejects symlinks such as /opt/homebrew/bin/audio-notifications.
          script = "/Applications/Audio Notifications.app/Contents/MacOS/AudioNotifications";
          args = ["--cli" "edge-tab" "history"];
        }
        (app "alt+shift+cmd+c" "Caffeinate")
        (app "alt+shift+cmd+r" "Mac Screen Recorder")
        {
          key = "ctrl+alt+cmd+s";
          description = "Machine Status";
          symbol = "chart.pie";
          # The panel never takes focus, so a second press has to reach the app instead of switching away from it.
          script = "/usr/bin/open";
          args = ["-g" "-b" "io.github.nagy135.machine-status"];
        }
        (app "alt+p" "Progress Notifier")
        (ownedShortcut "com.nagy135.typealoud" "TypeAloud" "alt+cmd+s" "TypeAloud: Toggle Dictation" "mic")
        (app "alt+shift+cmd+u" "Usage Notifier")
        (app "alt+shift+cmd+v" "Video Editor")
        (app "alt+shift+cmd+l" "Video Size Limiter")
      ]
      ++ group "Hammerspoon" (map hammerspoon (import ./hammerspoon-bindings.nix))
      ++ group "Window Management" [
        (raycast "alt+f" "Maximize" "rectangle.inset.filled")
        (raycast "alt+d" "Switch Windows" "macwindow.on.rectangle")
        (raycast "alt+h" "Left Half" "rectangle.lefthalf.inset.filled")
        (raycast "alt+l" "Right Half" "rectangle.righthalf.inset.filled")
        (raycast "alt+k" "Top Half" "rectangle.tophalf.inset.filled")
        (raycast "alt+j" "Bottom Half" "rectangle.bottomhalf.inset.filled")
        (raycast "alt+shift+," "Top Left Sixth" "arrow.up.left.square")
        (raycast "alt+shift+." "Top Right Sixth" "arrow.up.right.square")
        (raycast "alt+," "Bottom Left Sixth" "arrow.down.left.square")
        (raycast "alt+." "Bottom Right Sixth" "arrow.down.right.square")
        (raycast "alt+n" "Move to Next Display" "arrow.right.to.line")
        (raycast "alt+shift+n" "Move to Previous Display" "arrow.left.to.line")
      ]
      ++ group "Raycast" [
        (raycast "alt+c" "Clipboard History" "doc.on.clipboard")
        (raycast "alt+shift+c" "Search Screenshots" "camera.viewfinder")
        (raycast "alt+shift+e" "Search Emoji & Symbols" "face.smiling")
        (raycast "alt+shift+cmd+p" "Pick Color" "eyedropper")
        (raycast "alt+cmd+m" "Toggle Play/Pause" "playpause")
        (raycast "alt+shift+d" "Toggle System Appearance" "circle.lefthalf.filled")
        (raycast "alt+b" "Manage Bluetooth Connections" "antenna.radiowaves.left.and.right")
        (raycast "alt+shift+cmd+b" "Bluetooth" "bolt.horizontal.circle")
        (raycast "alt+x" "Kill Process" "xmark.octagon")
        (raycast "alt+shift+x" "Restart Frontmost App" "restart.circle")
        (raycast "alt+cmd+c" "Confetti" "party.popper")
      ];
  };
}
