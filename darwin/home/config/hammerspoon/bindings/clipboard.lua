local hs = hs
local kitty = require("utils.kitty")
local prompt = require("utils.prompt")

local function copyTextToClipboard()
	prompt.copyPrompt("Clipboard", "Text to paste", "Paste", { paste = true })
end

local function openKittyDndFromClipboard()
	local contents = hs.pasteboard.getContents()
	if not contents or contents == "" then
		hs.alert.show("Clipboard is empty")
		return
	end

	kitty.openDnd(contents)
end

return {
	{ mods = { "alt" }, key = "g", description = "Paste typed text", fn = copyTextToClipboard },
	{ mods = { "alt", "ctrl" }, key = "d", description = "Open kitty dnd with clipboard", fn = openKittyDndFromClipboard },
}
