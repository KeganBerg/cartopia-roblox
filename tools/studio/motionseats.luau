--!nocheck
-- Five cars' driver's seats for the Studio check (tools/models/build.mjs wrote them), put in where this
-- build's catalogue has none: they come with a publish's model build.
local V3 = Vector3.new
local SEATS = {
	["civic"] = { hip = V3(1.254, 2.85, -0.306), back = 0.18, wheel = V3(1.254, 4.163, 0.469), tilt = -0.5, rim = 0.38, pedals = V3(1.254, 2.75, 1.469), roof = 2.526 },
	["miata"] = { hip = V3(-1.32, 3.21, -0.75), back = 0.18, wheel = V3(-1.32, 3.9, -0.024), tilt = -0.9, rim = 0.55, pedals = V3(-1.32, 2.992, 0.976), roof = 6 },
	["lambo"] = { hip = V3(1.482, 1.455, 0.003), back = 0.18, wheel = V3(1.482, 2.85, -0.285), tilt = -0.5, rim = 0.38, pedals = V3(1.482, 1, 0.715), roof = 1.621 },
	["kingsway"] = { hip = V3(1.3, 1.979, -2.183), back = 0.18, wheel = V3(1.3, 2.43, -2.158), tilt = -0.5, rim = 0.38, pedals = V3(1.3, 1.069, -1.158), roof = 0.621 },
	["cw_van_n"] = { hip = V3(1.3, 3.95, 1.429), back = 0.18, wheel = V3(1.3, 4.822, 2.013), tilt = -0.5, rim = 0.38, pedals = V3(1.3, 3.85, 3.013), roof = 2.434 },
}
return function(cabins)
	for id, seat in SEATS do
		cabins[id] = cabins[id] or seat
	end
end
