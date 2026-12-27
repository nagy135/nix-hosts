require("hs.ipc")

local hotkeyUtils = require("utils.hotkeys")
local hotkeys = require("shortcuts")

-- keybind-launcher now owns Option+Shift+K.
-- table.insert(hotkeys, hotkeyUtils.createPickerBinding(hotkeys))
hotkeyUtils.bindAll(hotkeys)
