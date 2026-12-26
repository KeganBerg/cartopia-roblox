-- shared/RoadPaint: the countryside roads' white edge lines and yellow dashes.
return function(test)
	local Landscape = require("../src/shared/Landscape")
	local RoadPaint = require("../src/shared/RoadPaint")
	local spots = RoadPaint.spots()

	test("roadpaint: lines lie on the asphalt, level with it, and leave junctions open", function()
		assert(#spots > 600, `only {#spots} stretches`)
		local edges, dashes = 0, 0
		for i = 1, #spots, 5 do
			local s = spots[i]
			local cy, sy = math.cos(s.yaw), math.sin(s.yaw)
			local pieces = s.make()
			assert(#pieces <= 40, `{#pieces} pieces in one stretch`)
			for _, q in pieces do
				local x, z = s.x + q.u * cy + q.v * sy, s.z - q.u * sy + q.v * cy
				local d = Landscape.road(x, z)
				local y = s.y - 0.6 + q.y + q.h / 2
				if q.n == "RoadCentreLine" then
					dashes += 1
					assert(d < 1.5, `a dash {d} off the middle at {x}, {z}`)
				else
					edges += 1
					assert(d > Landscape.ROAD_HALF - 3 and d < Landscape.ROAD_HALF, `an edge line {d} off the middle at {x}, {z}`)
				end
				local over = y - Landscape.sample(x, z).h
				if not Landscape.underBridge(x, z) then
					assert(over > 0.1 and over < 1.4, `paint {over} over the ground at {x}, {z}`)
				end
				assert(q.d > 0.3 and q.d < 16, `a line {q.d} long`)
			end
		end
		assert(edges > 1500 and dashes > 400, `{edges} edge lines, {dashes} dashes`)
	end)
end
