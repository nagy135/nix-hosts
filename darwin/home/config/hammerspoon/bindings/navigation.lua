local hs = hs

local function keyStroke(key)
	return function()
		hs.eventtap.keyStroke(nil, key, 0)
	end
end

local function helloWorld()
	hs.alert.show("Hello World!")
end

return {
	helloWorld = helloWorld,
	left = keyStroke("left"),
	down = keyStroke("down"),
	up = keyStroke("up"),
	right = keyStroke("right"),
}
