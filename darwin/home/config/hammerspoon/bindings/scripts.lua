local hs = hs

local function resizeClipboardImage()
	local output = hs.execute("~/.scripts/macos_clipboard_image_smaller.sh")
	hs.alert.show(output)
end

local function runTabberGrab()
	hs.execute("~/.scripts/tabber")
end

local function runTabberProcess()
	hs.execute("~/.scripts/tabber process")
end

return {
	resizeClipboardImage = resizeClipboardImage,
	tabberGrab = runTabberGrab,
	tabberProcess = runTabberProcess,
}
