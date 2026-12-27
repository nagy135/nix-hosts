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

  # Run the existing callback without replaying the global shortcut.
  hammerspoon = key: module: title:
    external key "${title} (Hammerspoon)" ''
      for _, binding in ipairs(package.loaded[${builtins.toJSON "bindings.${module}"}] or {}) do
        if binding.description == ${builtins.toJSON title} then
          binding.fn()
          return
        end
      end
      hs.alert.show("Hammerspoon binding unavailable")
    '';
in {
  home.sessionPath = ["$HOME/.local/bin"];

  home.file.".config/keybind-launcher/config.toml".source = toml.generate "keybind-launcher.toml" {
    settings.picker = "alt+shift+k";
    apps = {
      "ctrl+alt+cmd+c" = "Calculator";
      "ctrl+alt+cmd+f" = "Finder";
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
      "alt+2" = "Rex";
      "alt+m" = "Spotify";
      "alt+a" = "T3 Code (Beta)";
      "alt+shift+7" = "Toggl Tracker";
      "alt+shift+cmd+u" = "Usage Notifier";
      "alt+shift+cmd+v" = "Video Editor";
      "alt+shift+cmd+l" = "Video Size Limiter";
    };

    bind = [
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

      (hammerspoon "cmd+alt+ctrl+w" "navigation" "Show Hello World alert")
      (hammerspoon "cmd+alt+h" "navigation" "Send left arrow")
      (hammerspoon "cmd+alt+j" "navigation" "Send down arrow")
      (hammerspoon "cmd+alt+k" "navigation" "Send up arrow")
      (hammerspoon "cmd+alt+l" "navigation" "Send right arrow")
      (hammerspoon "ctrl+space" "layout" "Open keyboard layout picker")
      (hammerspoon "alt+shift+i" "scripts" "Resize clipboard image")
      (hammerspoon "alt+shift+g" "scripts" "Run tabber grab")
      (hammerspoon "alt+shift+p" "scripts" "Run tabber process")
      (hammerspoon "alt+g" "clipboard" "Paste typed text")
      (hammerspoon "alt+ctrl+d" "clipboard" "Open kitty dnd with clipboard")
      (hammerspoon "alt+shift+t" "language" "Translate German to English")
      (hammerspoon "alt+ctrl+t" "language" "Translate English to German")
      (hammerspoon "alt+shift+ctrl+t" "language" "Find German article")
      (hammerspoon "alt+t" "language" "Open German conjugation lookup")
      (hammerspoon "cmd+alt+t" "language" "Correct German sentence with pi")

      (external "ctrl+alt+cmd+b" "Toggle Rex badge (Hammerspoon, Rex only)" ''
        local r = package.loaded.rex_badge
        if r and r.toggle and r.toggle.enabled and hs.application.frontmostApplication():bundleID() == "com.superlogical.rex" then
          hs.eventtap.keyStroke({"ctrl","alt","cmd"}, "b", 0)
        else
          hs.alert.show("Focus Rex to toggle the badge")
        end
      '')
    ];
  };
}
