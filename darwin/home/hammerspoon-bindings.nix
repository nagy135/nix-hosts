# Each action names a Lua module and the function it exports.
let
  bind = shortcut: action: description: {inherit shortcut action description;};
  repeating = shortcut: action: description:
    (bind shortcut action description) // {repeatable = true;};
in [
  (bind "cmd+alt+ctrl+w" "navigation.helloWorld" "Show Hello World alert")
  (repeating "cmd+alt+h" "navigation.left" "Send left arrow")
  (repeating "cmd+alt+j" "navigation.down" "Send down arrow")
  (repeating "cmd+alt+k" "navigation.up" "Send up arrow")
  (repeating "cmd+alt+l" "navigation.right" "Send right arrow")
  (bind "ctrl+space" "layout.switch" "Open keyboard layout picker")

  (bind "alt+shift+i" "scripts.resizeClipboardImage" "Resize clipboard image")
  (bind "alt+shift+g" "scripts.tabberGrab" "Run tabber grab")
  (bind "alt+shift+p" "scripts.tabberProcess" "Run tabber process")
  (bind "alt+g" "clipboard.pasteText" "Paste typed text")
  (bind "alt+ctrl+d" "clipboard.openKittyDnd" "Open kitty dnd with clipboard")

  # (bind "alt+shift+t" "language.germanToEnglish" "Translate German to English")
  # (bind "alt+ctrl+t" "language.englishToGerman" "Translate English to German")
  # (bind "alt+shift+ctrl+t" "language.article" "Find German article")
  # (bind "alt+t" "language.conjugation" "Open German conjugation lookup")
  # (bind "cmd+alt+t" "language.correctGerman" "Correct German sentence with pi")

  ((bind "ctrl+alt+cmd+b" "rex.toggleBadge" "Toggle Rex badge") // {rexOnly = true;})
  # (bind "alt+shift+s" "search.bang" "Open bang search prompt")
]
