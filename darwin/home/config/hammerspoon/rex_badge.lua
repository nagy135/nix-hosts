local hs = hs
local badge = {}
local colors = { "#79DBFF", "#B6A1FF", "#FFC96B", "#76E5B5", "#FF9CAB", "#EDAAF9", "#BAE879" }

local function colorFor(label)
	local hash = 0
	for i = 1, #label do
		hash = (hash * 31 + label:byte(i)) % 65521
	end
	return colors[hash % #colors + 1]
end

-- Rex names the macOS window "<tab title> - <session>". Tab titles can
-- contain the same separator, so take the final suffix.
local function render(window)
	local title = window and window.AXTitle
	local label = title and title:match("^.* %- (.+)$")
	local frame = label and window.AXFrame
	local canvas = badge.canvas
	if badge.hidden or not frame or window.AXMinimized or frame.w < 360 then
		canvas:hide()
		return
	end

	if label ~= badge.label then
		local text = hs.styledtext.new(label, {
			font = { name = "Menlo-Bold", size = 13 },
			color = { hex = "#101522" },
			paragraphStyle = { alignment = "center", lineBreak = "truncateMiddle" },
		})
		local size = canvas:minimumTextSize(text)
		badge.width = math.ceil(size.w) + 24
		canvas:replaceElements({
			{
				type = "rectangle", action = "fill", fillColor = { hex = colorFor(label) },
				roundedRectRadii = { xRadius = 7, yRadius = 7 },
			},
			{
				type = "text", text = text,
				frame = { x = "2%", y = 4, w = "96%", h = 18 },
			},
		})
		badge.label = label
	end

	-- Reserve the rightmost 148 points for Rex's pane buttons.
	local width = math.min(badge.width, 360, frame.w - 280)
	local target = hs.geometry.rect(frame.x + frame.w - 148 - width, frame.y + 13, width, 24)
	if canvas:frame() ~= target then
		canvas:frame(target)
	end
	if not canvas:isShowing() then
		canvas:show()
	end
end

local function detach()
	if badge.toggle then
		badge.toggle:delete()
		badge.toggle = nil
	end
	if badge.observer then
		badge.observer:stop()
		badge.observer = nil
	end
	badge.canvas:hide()
end

local function attach(app)
	if badge.observer then
		detach()
	end
	if not app or app:bundleID() ~= "com.superlogical.rex" then
		return
	end

	local ax = hs.axuielement.applicationElement(app)
	local function refresh()
		render(ax.AXFocusedWindow)
	end
	local observer = hs.axuielement.observer.new(app:pid()):callback(refresh)
	for _, event in ipairs({
		"AXFocusedWindowChanged", "AXFocusedUIElementChanged", "AXTitleChanged",
		"AXWindowMoved", "AXWindowResized",
		"AXWindowMiniaturized", "AXWindowDeminiaturized",
	}) do
		observer:addWatcher(ax, event)
	end
	badge.observer = observer:start()
	badge.toggle = hs.hotkey.bind({ "ctrl", "alt", "cmd" }, "b", function()
		badge.hidden = not badge.hidden
		refresh()
	end)
	refresh()
end

function badge.start()
	-- Without a mouse callback the canvas passes clicks through to Rex.
	badge.canvas = hs.canvas.new({ x = 0, y = 0, w = 100, h = 24 })
		:level(hs.canvas.windowLevels.floating)
		:behavior({ "canJoinAllSpaces", "fullScreenAuxiliary", "ignoresCycle" })
	-- macOS can report the previous app's deactivation after Rex activates.
	-- Resolve each burst of notifications once, using the final focus owner.
	badge.focusTimer = hs.timer.delayed.new(0.04, function()
		attach(hs.application.frontmostApplication())
	end)
	badge.watcher = hs.application.watcher.new(function(_, event)
		if event == hs.application.watcher.activated or event == hs.application.watcher.deactivated then
			badge.focusTimer:start()
		end
	end):start()
	attach(hs.application.frontmostApplication())
end

return badge
