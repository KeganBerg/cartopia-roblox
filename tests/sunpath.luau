--!nocheck
-- The sun's path (shared/SunPath): low in the morning and the evening, never jumping, and the
-- settings that stand Roblox's sun there really give that direction back.
local SunPath = require("../src/shared/SunPath")
local clock = require("../src/shared/Game/clock")

local function height(phase)
	local x, y, z = SunPath.towards(phase, clock.nightAmount(phase))
	local _, up = SunPath.drawn(SunPath.settings(x, y, z))
	return math.deg(math.asin(up))
end

return function(test)
	test("the sun is low at sunset and at sunrise, and high at noon", function()
		for _, phase in { 0.22, 0.25, 0.28, 0.72, 0.75, 0.78 } do
			local h = height(phase)
			assert(h > 25 and h < 55, `phase {phase}: {h} degrees up`)
		end
		assert(height(0.25) < 35 and height(0.75) < 40)
		assert(height(0) > 60)
	end)
	test("the settings give the light's own direction back, all day", function()
		for i = 0, 999 do
			local p = i / 1000
			local x, y, z = SunPath.towards(p, clock.nightAmount(p))
			local t, lat = SunPath.settings(x, y, z)
			-- (Past 90 degrees of latitude, or a clock at night, Roblox would do something else.)
			assert(t > 6.7 and t < 17.3, `phase {p}: clock {t}`)
			assert(lat > -90 and lat < 90, `phase {p}: latitude {lat}`)
			local a, b, c = SunPath.drawn(t, lat)
			assert(math.abs(a - x) + math.abs(b - y) + math.abs(c - z) < 1e-6, `phase {p}`)
		end
	end)
	test("a raised sun keeps its bearing, and one already high enough stays put", function()
		for i = 0, 99 do
			local x, y, z = SunPath.towards(i / 100, clock.nightAmount(i / 100))
			local a, b, c = SunPath.raised(x, y, z, 45, 1)
			assert(b >= math.sin(math.rad(45)) - 1e-6 and b >= y - 1e-9)
			assert(math.abs(a * a + b * b + c * c - 1) < 1e-6)
			assert(math.abs(x * c - z * a) < 1e-6 and x * a + z * c > 0, "it turned")
			local d, e, f = SunPath.raised(x, y, z, 45, 0)
			assert(d == x and e == y and f == z)
		end
	end)
	test("the sun glides: never a jump from one second to the next", function()
		local px, py, pz
		for i = 0, 1200 do
			local p = (i / 1200) % 1
			local x, y, z = SunPath.towards(p, clock.nightAmount(p))
			if px then
				local moved = math.deg(math.acos(math.min(1, x * px + y * py + z * pz)))
				assert(moved < 1.5, `phase {p}: {moved} degrees in a second`)
			end
			px, py, pz = x, y, z
		end
	end)
end
