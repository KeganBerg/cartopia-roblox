-- shared/DesertCover: the desert's open ground is grown over everywhere, and nothing stands on a
-- road, the rally's track, the railway or a place's pad.
return function(test)
	local Desert = require("../src/shared/Desert")
	local Landscape = require("../src/shared/Landscape")
	local Sites = require("../src/shared/DesertSites")
	local Cover = require("../src/shared/DesertCover")

	local C = Cover.CELL
	test("desertcover: nothing on the roads, the track, the rails, the salt or the pads", function()
		local n = 0
		for i = -22, 22, 2 do
			for j = 96, 128, 2 do
				for _, t in Cover.plan(i, j) do
					n += 1
					local u, v = t[2], t[3]
					local x, z = Desert.toWorld(u, v)
					assert(Landscape.road(x, z) > Landscape.SHOULDER + 3, `on a road at {u}, {v}`)
					assert(Desert.track(u, v) > Desert.TRACK_HALF + 5, `on the track at {u}, {v}`)
					assert(Desert.salt(x, z, u, v) < 0, `on the salt at {u}, {v}`)
					for name, pad in Desert.PADS do
						assert((u - pad.u) ^ 2 + (v - pad.v) ^ 2 > pad.r ^ 2, `on {name}'s pad`)
					end
					for _, p in Sites.RAIL do
						assert(math.max(math.abs(p[1] - x), math.abs(p[2] - z)) > 9, "on the rails")
					end
				end
			end
		end
		assert(n > 500, `only {n} things`)
	end)

	test("desertcover: open floor is never bare, and a cell stays light", function()
		for _, at in { { -300, 10000 }, { 420, 10250 }, { -700, 11000 }, { 330, 11250 }, { 950, 9760 } } do
			local i, j = math.floor(at[1] / C), math.floor(at[2] / C)
			local n = 0
			for a = -1, 1 do
				for b = -1, 1 do
					n += #Cover.plan(i + a, j + b)
				end
			end
			assert(n >= 25, `{at[1]}, {at[2]}: only {n} things round it`)
		end
		local worst = 0
		for k, s in Cover.spots() do
			if k % 9 == 0 then
				worst = math.max(worst, #s.make())
			end
		end
		assert(worst < 420, `a cell of {worst} pieces`)
	end)

	test("desertcover: the hill closes over the mine's tunnel", function()
		local cut = Desert.mineCut()
		local u, v = cut[1] + cut[3] * 14, cut[2] + cut[4] * 14
		local x, z = Desert.toWorld(u, v)
		assert(Desert.sample(x, z).h <= Desert.PAD_Y, "the tunnel's floor")
		assert(Desert.sample(x, z, true).h > Desert.PAD_Y + Desert.MINE_ROOF, "the hill over it")
	end)
end
