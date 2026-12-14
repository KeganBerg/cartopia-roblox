-- shared/GroundCover: grass, flowers, stones and the rest round the player out in the land.
return function(test)
	local GroundCover = require("../src/shared/GroundCover")
	local Landscape = require("../src/shared/Landscape")
	local RoadClear = require("../src/shared/RoadClear")
	local function each(fn: (number, number) -> ())
		for ix = -63, 62, 5 do
			for iz = -63, 62, 5 do
				local m = math.max(math.abs((ix + 0.5) * 100), math.abs((iz + 0.5) * 100))
				if m > Landscape.INNER - 100 and m < Landscape.REACH + 100 then
					fn(ix, iz)
				end
			end
		end
	end
	test("ground cover: off every road, yard and downtown, inside the land, only drawn close", function()
		each(function(ix, iz)
			for _, p in GroundCover.cell(ix, iz, "summer") do
				assert(p.lod == "near", `{p.n} not near-only`)
				assert(not RoadClear.blocked(p.u, p.v, 0), `{p.n} on a road at {p.u},{p.v}`)
				assert(Landscape.cityDistance(p.u, p.v) > 10, `{p.n} downtown`)
				local m = math.max(math.abs(p.u), math.abs(p.v))
				assert(m > Landscape.INNER and m < Landscape.REACH, `{p.n} outside the land at {p.u},{p.v}`)
				if p.n ~= "Reed" and p.n ~= "Cattail" then
					local s = Landscape.sample(p.u, p.v)
					assert(math.abs(p.y - s.h) < 12, `{p.n} floating at {p.u},{p.v}: {p.y} over {s.h}`)
				end
			end
		end)
	end)
	test("ground cover: few parts a cell, and winter has no flowers", function()
		local total, cells, most = 0, 0, 0
		local sunflowers, reeds = 0, 0
		each(function(ix, iz)
			local pieces = GroundCover.cell(ix, iz, "summer")
			total += #pieces
			cells += 1
			most = math.max(most, #pieces)
			for _, p in pieces do
				if p.n == "Petals" then
					sunflowers += 1
				elseif p.n == "Reed" then
					reeds += 1
				end
			end
			for _, p in GroundCover.cell(ix, iz, "winter") do
				assert(p.n ~= "Flower" and p.n ~= "Petals" and p.n ~= "Cap" and p.n ~= "Reed", `{p.n} in winter`)
			end
		end)
		assert(total / cells < 60, `{total / cells} pieces a cell`)
		assert(most < 130, `{most} pieces in one cell`)
		assert(sunflowers > 0, "no sunflowers anywhere")
		assert(reeds > 0, "no reeds by the lake")
	end)
end
