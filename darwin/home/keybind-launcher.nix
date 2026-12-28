{
  lib,
  pkgs,
  ...
}: let
  toml = pkgs.formats.toml {};
  external = key: description: lua: {
    inherit key description;
    register = false;
    script = "/Applications/Hammerspoon.app/Contents/Frameworks/hs/hs";
    args = ["-c" lua];
  };

  # Raycast still registers these. Derive the keystroke from the displayed shortcut.
  raycast = key: title: let
    parts = lib.splitString "+" key;
    mods = lib.concatMapStringsSep "," builtins.toJSON (lib.init parts);
    letter = builtins.toJSON (lib.last parts);
  in
    external key title ''
      if hs.application.get("com.raycast.macos") then
        hs.eventtap.keyStroke({${mods}}, ${letter}, 0)
      else
        hs.alert.show("Raycast is not running")
      end
    '';

  hammerspoon = binding:
    external binding.shortcut
    (binding.description + lib.optionalString (binding.rexOnly or false) " (Rex only)")
    ''require("utils.hotkeys").run(${builtins.toJSON binding.action})'';

  group = name: map (binding: binding // {group = name;});
  app = key: app: {inherit key app;};
in {
  home.sessionPath = ["$HOME/.local/bin"];

  home.file.".config/keybind-launcher/config.toml".source = toml.generate "keybind-launcher.toml" {
    settings = {
      picker = "alt+shift+k";
      overview = "alt+shift+/";
    };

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
        (app "alt+shift+s" "Keyfold")
        (app "ctrl+alt+cmd+p" "Pipelines")
        (app "alt+t" "Quick Translator")
        (app "alt+m" "Spotify")
        (app "alt+a" "T3 Code (Beta)")
        (app "alt+shift+7" "Toggl Tracker")
      ]
      ++ group "Utilities" [
        (app "alt+shift+cmd+a" "Audio Notifications")
        (app "alt+shift+cmd+c" "Caffeinate")
        (app "alt+shift+cmd+r" "Mac Screen Recorder")
        (app "alt+p" "Progress Notifier")
        (app "alt+shift+cmd+u" "Usage Notifier")
        (app "alt+shift+cmd+v" "Video Editor")
        (app "alt+shift+cmd+l" "Video Size Limiter")
      ]
      ++ group "Hammerspoon" (map hammerspoon (import ./hammerspoon-bindings.nix))
      ++ group "Window Management" [
        (raycast "alt+f" "Maximize")
        (raycast "alt+d" "Switch Windows")
        (raycast "alt+h" "Left Half")
        (raycast "alt+l" "Right Half")
        (raycast "alt+k" "Top Half")
        (raycast "alt+j" "Bottom Half")
        (raycast "alt+shift+," "Top Left Sixth")
        (raycast "alt+shift+." "Top Right Sixth")
        (raycast "alt+," "Bottom Left Sixth")
        (raycast "alt+." "Bottom Right Sixth")
        (raycast "alt+n" "Move to Next Display")
        (raycast "alt+shift+n" "Move to Previous Display")
      ]
      ++ group "Raycast" [
        (raycast "alt+c" "Clipboard History")
        (raycast "alt+shift+c" "Search Screenshots")
        (raycast "alt+shift+e" "Search Emoji & Symbols")
        (raycast "alt+shift+cmd+p" "Pick Color")
        (raycast "alt+cmd+m" "Toggle Play/Pause")
        (raycast "alt+shift+d" "Toggle System Appearance")
        (raycast "alt+b" "Manage Bluetooth Connections")
        (raycast "alt+shift+cmd+b" "Bluetooth")
        (raycast "alt+x" "Kill Process")
        (raycast "alt+shift+x" "Restart Frontmost App")
        (raycast "alt+cmd+c" "Confetti")
      ];
  };
}
