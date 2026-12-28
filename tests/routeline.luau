--!nocheck
-- The guide line on the maps (shared/RouteLine): few pieces, made once.
return function(test)
	local RouteLine = require("../src/shared/RouteLine")
	local CityMap = require("../src/shared/CityMap")
	local Route = require("../src/shared/WorldRoute")
	local Metro = require("../src/shared/Metro")

	local function off(p, a, b)
		local dx, dy = b[1] - a[1], b[2] - a[2]
		local l = dx * dx + dy * dy
		local f = if l > 0 then math.clamp(((p[1] - a[1]) * dx + (p[2] - a[2]) * dy) / l, 0, 1) else 0
		return math.sqrt((p[1] - a[1] - dx * f) ^ 2 + (p[2] - a[2] - dy * f) ^ 2)
	end

	test("routeline: a drive across Velora and out to the hub is a few pieces, all of it within half a pixel", function()
		local x, z = Metro.toWorld(1520, 11140)
		local way = Route.find(x, z, { x = 0, z = 300 })
		local pts = {}
		for k, p in way do
			local mx, my = CityMap.fromWorld(p[1], p[3])
			pts[k] = { mx * 0.15, my * 0.15 }
		end
		local kept = RouteLine.thin(pts, 0.4)
		assert(kept[1] == 1 and kept[#kept] == #pts, "an end is missing")
		assert(#pts > 100 and #kept < #pts / 3, `{#kept} of {#pts} kept`)
		for j = 1, #kept - 1 do
			assert(kept[j] < kept[j + 1])
			for k = kept[j], kept[j + 1] do
				assert(off(pts[k], pts[kept[j]], pts[kept[j + 1]]) <= 0.4001, `point {k} is off the line`)
			end
		end
	end)

	test("routeline: the piece you're on", function()
		local kept = { 1, 4, 5, 9 }
		for leg, want in { 1, 1, 1, 2, 3, 3, 3, 3 } do
			assert(RouteLine.piece(kept, leg) == want, `leg {leg}`)
		end
		assert(RouteLine.piece({ 1, 2 }, 1) == 1)
		assert(#RouteLine.thin({}, 1) == 0 and #RouteLine.thin({ { 0, 0 } }, 1) == 1)
	end)

	test("routeline: only the pieces on the map", function()
		assert(RouteLine.on({ -50, 5 }, { 50, 5 }, 20, 20, 0), "right across it")
		assert(not RouteLine.on({ -50, 5 }, { -5, 5 }, 20, 20, 4), "short of it")
		assert(RouteLine.on({ -50, 5 }, { -5, 5 }, 20, 20, 6), "its edge shows")
	end)
end
