local hs = hs
local chooser = require("utils.chooser")
local kitty = require("utils.kitty")
local prompt = require("utils.prompt")

local helper = os.getenv("HOME") .. "/.local/libexec/credential-picker"
local task, entries, pendingWindow
local busy = false

local function resetSession()
	local old = task
	task, entries, pendingWindow, busy = nil, nil, nil, false
	if old and old:isRunning() then
		old:terminate()
	end
end

local watcher = hs.caffeinate.watcher
local lockWatcher = watcher.new(function(event)
	if event == watcher.screensDidLock or event == watcher.systemWillSleep
		or event == watcher.sessionDidResignActive then
		resetSession()
	end
end)

local function buildSecretChoices(entries)
	local choices = {}

	for key, value in pairs(entries) do
		local isFolder = type(value) == "table"
		table.insert(choices, chooser.createStyledChoice(
			key,
			isFolder and "Open nested credentials" or "Copy credential to clipboard",
			{ isFolder = isFolder, value = value, key = key }
		))
	end

	table.sort(choices, function(left, right)
		return left.key:lower() < right.key:lower()
	end)

	return choices
end

local function showSecretChooser(items, title, focusedWindow, session)
	local choices = buildSecretChoices(items)
	if #choices == 0 then
		hs.alert.show("No credentials found")
		prompt.focusWindow(focusedWindow)
		return
	end

	chooser.showSearchableList({
		choices = choices,
		searchSubText = true,
		placeholder = title,
		rows = math.min(#choices, 10),
		width = 30,
		onChoose = function(choice, picker)
			if not choice or session ~= task or busy then
				prompt.focusWindow(focusedWindow)
				return
			end

			if choice.isFolder then
				picker:hide()
				hs.timer.doAfter(0.1, function()
					showSecretChooser(choice.value, title .. " / " .. choice.key, focusedWindow, session)
				end)
				return
			end

			busy, pendingWindow = true, focusedWindow
			session:setInput(tostring(choice.value) .. "\n")
		end,
	})
end

-- Only public paths cross the pipe into Lua. The helper accepts a row number.
local function indexPaths(paths)
	local root = {}
	for id, path in ipairs(paths) do
		local folder = root
		for i = 1, #path - 1 do
			local key = path[i]
			folder[key] = folder[key] or {}
			folder = folder[key]
		end
		folder[path[#path]] = id
	end
	return root
end

local function copySecretToClipboard()
	-- Keep the watcher alive for as long as this binding exists.
	lockWatcher:start()
	if busy then return end
	local window = hs.window.frontmostWindow()
	if entries then
		showSecretChooser(entries, "search credentials", window, task)
		return
	end

	local session
	local buffer = ""
	local function finished()
		if task ~= session then return end
		resetSession()
		hs.alert.show("Credential helper unavailable. Check installation and vault.")
	end
	local function receive(_, stdout)
		if task ~= session then return false end
		buffer = buffer .. (stdout or "")
		if not buffer:find("\n") then return true end
		local line = buffer:match("^[^\n]*")
		buffer = buffer:sub(#line + 2)
		busy = false
		if not entries then
			entries = indexPaths(hs.json.decode(line))
			showSecretChooser(entries, "search credentials", window, session)
		else
			prompt.focusWindow(pendingWindow)
			pendingWindow = nil
			hs.alert.show(line == "copied" and "Copied credential" or "Credential not copied")
		end
		return true
	end

	session = hs.task.new(helper, finished, receive, {})
	task, busy = session, true
	if not session or not session:setEnvironment({}) or not session:start() then
		finished()
	end
end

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
	{ mods = { "cmd", "alt" }, key = "p", description = "Copy protected credential", fn = copySecretToClipboard },
}
