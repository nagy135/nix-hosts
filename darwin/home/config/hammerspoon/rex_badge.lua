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

local rex = "/Applications/Rex.app/Contents/Helpers/Rex Server.rex/Contents/MacOS/rex"

local function stopPosition()
	local task = badge.task
	badge.task = nil
	badge.session = nil
	badge.position = nil
	if task and task:isRunning() then
		task:terminate()
	end
end

-- Keep one subscription to the visible session. A late reply from the last
-- session must never put its number next to the new label.
local function watchPosition(label, redraw)
	if badge.session == label then
		return
	end
	stopPosition()
	badge.session = label
	local task
	local pending = ""
	local function finished()
		if badge.task == task then
			badge.task = nil
			badge.position = nil
			redraw()
			-- Retry on the next focus or title event, never in an exit loop.
			if not badge.task then
				badge.session = nil
			end
		end
	end
	local function receive(_, output)
		if badge.task ~= task then
			return false
		end
		pending = pending .. output
		local lines, rest = pending:match("^(.*\n)(.*)$")
		if lines then
			pending = rest
			local position = tonumber(lines:match("(%d+)\n$"))
			badge.position = position and position > 0 and position or nil
			redraw()
		end
		return true
	end
	task = hs.task.new(rex, finished, receive, {
		"--autostart=false", "do", "--session", label, hs.configdir .. "/rex_position.lua",
	})
	badge.task = task and task:start()
end

local function styled(value, color)
	return hs.styledtext.new(value, {
		font = { name = "Menlo-Bold", size = 13 },
		color = { hex = color },
		paragraphStyle = { alignment = "center", lineBreak = "truncateMiddle" },
	})
end

local function draw(label, frame)
	local canvas = badge.canvas
	local position = badge.position
	local numberWidth = position and math.max(28, 12 + 8 * #tostring(position)) or 0
	local offset = position and numberWidth + 6 or 0
	if label ~= badge.label then
		badge.text = styled(label, "#101522")
		badge.width = math.ceil(canvas:minimumTextSize(badge.text).w) + 24
	end

	-- Reserve the rightmost 148 points for Rex's pane buttons.
	local width = math.min(badge.width, 360, frame.w - 280 - offset)
	local target = hs.geometry.rect(frame.x + frame.w - 148 - width - offset, frame.y + 13, width + offset, 24)
	if canvas:frame() ~= target then
		canvas:frame(target)
	end
	if label ~= badge.label or position ~= badge.drawnPosition or width ~= badge.drawnWidth then
		local color = colorFor(label)
		local elements = {
			{
				type = "rectangle", action = "fill", fillColor = { hex = color },
				frame = { x = offset, y = 0, w = width, h = 24 },
				roundedRectRadii = { xRadius = 7, yRadius = 7 },
			},
			{
				type = "text", text = badge.text,
				frame = { x = offset + 5, y = 4, w = width - 10, h = 18 },
			},
		}
		if position then
			table.insert(elements, {
				type = "rectangle", action = "strokeAndFill", fillColor = { hex = "#101522" },
				strokeColor = { hex = color }, strokeWidth = 1.5,
				frame = { x = 1, y = 1, w = numberWidth - 2, h = 22 },
				roundedRectRadii = { xRadius = 6, yRadius = 6 },
			})
			table.insert(elements, {
				type = "text", text = styled(tostring(position), color),
				frame = { x = 0, y = 4, w = numberWidth, h = 18 },
			})
		end
		canvas:replaceElements(elements)
		badge.label, badge.drawnPosition, badge.drawnWidth = label, position, width
	end
	if not canvas:isShowing() then
		canvas:show()
	end
end

local function detach()
	stopPosition()
	badge.refresh = nil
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

function badge.toggleBadge()
	local app = hs.application.frontmostApplication()
	if not badge.refresh or not app or app:bundleID() ~= "com.superlogical.rex" then
		hs.alert.show("Focus Rex to toggle the badge")
		return
	end
	badge.hidden = not badge.hidden
	badge.refresh()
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
		local window = ax.AXFocusedWindow
		-- Rex names the macOS window "<tab title> - <session>".
		local title = window and window.AXTitle
		local label = title and title:match("^.* %- (.+)$")
		local frame = label and window.AXFrame
		if badge.hidden or not frame or window.AXMinimized or frame.w < 360 then
			stopPosition()
			badge.canvas:hide()
			return
		end
		watchPosition(label, refresh)
		draw(label, frame)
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
	badge.refresh = refresh
	if badge.shortcut then
		badge.toggle = hs.hotkey.bind(badge.shortcut.mods, badge.shortcut.key, badge.shortcut.fn)
	end
	refresh()
end

function badge.start(shortcut)
	badge.shortcut = shortcut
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
