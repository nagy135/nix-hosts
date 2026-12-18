-- Runs under "rex do -s <session>". Use the same one-based window order as
-- session_tab_goto in Rex's init.lua, including after a move or close.
local previous
local function update()
	local view = assert(rex.call("session.view", { session_id = rex.session_id }))
	local position = 0
	for i, window in ipairs(view.windows or {}) do
		if window.window_id == view.active_window_id then
			position = i
			break
		end
	end
	if position ~= previous then
		print(position)
		previous = position
	end
end

rex.on("session_view_changed", update)
update()
