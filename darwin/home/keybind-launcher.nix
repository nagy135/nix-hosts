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
    external key "${title} (Raycast)" ''
      if hs.application.get("com.raycast.macos") then
        hs.eventtap.keyStroke({${mods}}, ${letter}, 0)
      else
        hs.alert.show("Raycast is not running")
      end
    '';

  hammerspoon = binding: let
    source =
      if binding.rexOnly or false
      then "Hammerspoon, Rex only"
      else "Hammerspoon";
  in
    external binding.shortcut "${binding.description} (${source})"
    ''require("utils.hotkeys").run(${builtins.toJSON binding.action})'';
in {
  home.sessionPath = ["$HOME/.local/bin"];

  home.file.".config/keybind-launcher/config.toml".source = toml.generate "keybind-launcher.toml" {
    settings.picker = "alt+shift+k";
    apps = {
      "ctrl+alt+cmd+c" = "Calculator";
      "alt+1" = "Ardia";
      "alt+shift+cmd+a" = "Audio Notifications";
      "alt+shift+b" = "BambuStudio";
      "alt+s" = "~/Applications/Chrome Apps.localized/Bitwarden.app";
      "alt+shift+cmd+c" = "Caffeinate";
      "alt+shift+a" = "ChatGPT";
      "alt+cmd+1" = "Dia";
      "alt+6" = "Finder";
      "alt+4" = "~/Applications/Chrome Apps.localized/Google Chat.app";
      "alt+3" = "Google Chrome";
      "alt+shift+1" = "Helium";
      "alt+i" = "/Applications/Nix Apps/IINA.app";
      "alt+shift+s" = "Keyfold";
      "alt+shift+cmd+r" = "Mac Screen Recorder";
      "alt+5" = "Mail";
      "ctrl+alt+cmd+p" = "Pipelines";
      "alt+p" = "Progress Notifier";
      "alt+t" = "Quick Translator";
      "alt+2" = "Rex";
      "alt+m" = "Spotify";
      "alt+a" = "T3 Code (Beta)";
      "alt+shift+7" = "Toggl Tracker";
      "alt+shift+cmd+u" = "Usage Notifier";
      "alt+shift+cmd+v" = "Video Editor";
      "alt+shift+cmd+l" = "Video Size Limiter";
    };

    bind =
      [
        {
          key = "alt+7";
          description = "Google Calendar";
          app = "~/Applications/Chrome Apps.localized/Calendar.app";
        }

        (raycast "alt+f" "Maximize")
        (raycast "alt+c" "Clipboard History")
        (raycast "alt+shift+cmd+p" "Pick Color")
        (raycast "alt+shift+e" "Search Emoji & Symbols")
        (raycast "alt+x" "Kill Process")
        (raycast "alt+d" "Switch Windows")
        (raycast "alt+cmd+c" "Confetti")
        (raycast "alt+shift+c" "Search Screenshots")
        (raycast "alt+cmd+m" "Toggle Play/Pause")
        (raycast "alt+b" "Manage Bluetooth Connections")
        (raycast "alt+j" "Bottom Half")
        (raycast "alt+," "Bottom Left Sixth")
        (raycast "alt+." "Bottom Right Sixth")
        (raycast "alt+h" "Left Half")
        (raycast "alt+n" "Move to Next Display")
        (raycast "alt+shift+n" "Move to Previous Display")
        (raycast "alt+l" "Right Half")
        (raycast "alt+k" "Top Half")
        (raycast "alt+shift+," "Top Left Sixth")
        (raycast "alt+shift+." "Top Right Sixth")
        (raycast "alt+shift+x" "Restart Frontmost App")
        (raycast "alt+shift+d" "Toggle System Appearance")
        (raycast "alt+shift+cmd+b" "Bluetooth")
      ]
      ++ map hammerspoon (import ./hammerspoon-bindings.nix);
  };
}
