-- shared/DesertSites and DesertPlaces: the desert's landmarks stand where the roads and the railway
-- expect them, off the roads, on their pads, and lettered.
return function(test)
	local Desert = require("../src/shared/Desert")
	local Landscape = require("../src/shared/Landscape")
	local Sites = require("../src/shared/DesertSites")
	local DPlaces = require("../src/shared/DesertPlaces")

	local function spotsOf(list, kind)
		local out = {}
		for _, s in list do
			if s.kind == kind then
				table.insert(out, s)
			end
		end
		return out
	end

	test("desertsites: the railway runs into the Lucky Strike Mine's mouth, the mine faces out of its hill", function()
		local M = Sites.MINE
		local first = Sites.RAIL[1]
		local mx, mz = Desert.toWorld(M[1], M[2])
		-- (The line's first point is a few studs inside the mouth, along the way into the hill.)
		local u, v = Desert.frame(first[1], first[2])
		local along = (u - M[1]) * M[3] + (v - M[2]) * M[4]
		local across = math.abs(-(u - M[1]) * M[4] + (v - M[2]) * M[3])
		assert(along > 2 and along < 18 and across < 2, `the line ends {along} in, {across} off the mouth`)
		-- The hill climbs behind the mouth and the yard in front is level with the pad.
		-- Beside the tunnel the hill climbs over its roof; in it, the floor is open (cut) back to the
		-- mouth's dark back wall, so the frame doesn't stand against rock (Studio 2026-12-26).
		local hx, hz = Desert.toWorld(M[1] + M[3] * 14 - M[4] * 8, M[2] + M[4] * 14 + M[3] * 8)
		assert(Desert.sample(hx, hz).h > Desert.PAD_Y + 20, "the hill rises over the adit")
		for d = 0, 16, 2 do
			local tx, tz = Desert.toWorld(M[1] + M[3] * d, M[2] + M[4] * d)
			assert(Desert.sample(tx, tz).h < Desert.PAD_Y + 0.5, `the tunnel is open {d} in`)
		end
		local yx, yz = Desert.toWorld(M[1] - M[3] * 16, M[2] - M[4] * 16)
		assert(math.abs(Desert.sample(yx, yz).h - Desert.PAD_Y) < 1.5, `the yard in front is {Desert.sample(yx, yz).h - Desert.PAD_Y} off the pad`)
		assert(Desert.sample(mx, mz).h < Desert.PAD_Y + 5, "the adit starts at the hill's foot")
		local mine = spotsOf(Sites.spots(), "mine")
		assert(#mine == 1, "one mine")
		local named = false
		for _, p in mine[1].make() do
			named = named or p.text == "LUCKY STRIKE MINE"
		end
		assert(named, "its name board")
	end)

	test("desertsites: every fork signpost stands off the road, each arm lettered and pointing at its place", function()
		local posts = spotsOf(Sites.spots(), "fingerpost")
		assert(#posts == #Sites.FINGERPOSTS, "one per fork")
		for i, s in posts do
			local d = Landscape.road(s.x, s.z)
			assert(d > Landscape.ROAD_HALF + 1, `signpost {i} stands in the road ({d})`)
			local words = {}
			for _, p in s.make() do
				if p.n == "FingerBoard" then
					assert(p.text and #p.text > 2, "an arm with no words")
					words[p.text] = (words[p.text] or 0) + 1
					-- (No arm reaches out over the asphalt, at a car's windows. Yaw is 0: its frame is the world's.)
					for _, e in { -1, 1 } do
						local x = s.x + p.u + math.cos(p.ry) * p.w / 2 * e
						local z = s.z + p.v - math.sin(p.ry) * p.w / 2 * e
						assert(Landscape.road(x, z) > Landscape.ROAD_HALF, `signpost {i}'s arm to {p.text} hangs over the road`)
					end
				end
			end
			for _, arm in Sites.FINGERPOSTS[i].arms do
				assert(words[arm.name] == 2, `{arm.name}: lettered both sides`)
			end
		end
	end)

	test("desertsites: Gulch City's houses face the Gulch Road from its verges, all on the town's pad", function()
		local houses = spotsOf(DPlaces.spots(), "gulch")
		assert(#houses == #DPlaces.GULCH_HOUSES, "every house built")
		for i, s in houses do
			local d = Landscape.road(s.x, s.z)
			assert(d > Landscape.SHOULDER + 2 and d < Landscape.SHOULDER + 20, `house {i} is {d} off the road`)
			-- (Its front looks back at the road: a step out of its door is nearer the road.)
			local fx, fz = s.x - math.sin(s.yaw) * 6, s.z - math.cos(s.yaw) * 6
			assert(Landscape.road(fx, fz) < d, `house {i} turns its back on the road`)
			local u, v = Desert.frame(s.x, s.z)
			local P = Desert.PADS.gulch
			assert(math.sqrt((u - P.u) ^ 2 + (v - P.v) ^ 2) <= P.r + P.ease, `house {i} is off the town's pad`)
		end
	end)
end
