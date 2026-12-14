--!nocheck
-- Guiding players to the new places: shared/Places (where each one is, the Warp menu's spots) and
-- shared/Signposts (the road signs pointing the way).
return function(test)
	local Places = require("../src/shared/Places")
	local Signposts = require("../src/shared/Signposts")
	local Landscape = require("../src/shared/Landscape")
	local Metro = require("../src/shared/Metro")
	local Downtown = require("../src/shared/Downtown")
	local Raceway = require("../src/shared/Raceway")

	test("places: each place's own spot is inside it, and nothing is a place in the towns", function()
		for _, p in Places.LIST do
			if p.pin then
				local at = Places.at(p.x, p.z)
				assert(at and at.id == p.id, `{p.id}'s pin is in {at and at.id or "nowhere"}`)
			end
		end
		for _, q in { { 0, 0 }, { 1400, 0 }, { -2800, 1400 }, { 3500, 3500 }, { 4000, -4000 } } do
			assert(Places.at(q[1], q[2]) == nil, `{q[1]},{q[2]} counts as a place`)
		end
	end)

	test("places: the Warp menu's spots are on the road, in the place, facing in", function()
		for _, id in { "meridian", "highvale" } do
			local s = Places.spot(id)
			assert(s, `no spot for {id}`)
			assert(math.abs(s.dx * s.dx + s.dz * s.dz - 1) < 1e-3, "a unit way")
			-- Driving 150 studs on gets you into the place itself.
			local ahead = Places.at(s.x + s.dx * 150, s.z + s.dz * 150)
			assert(ahead and ahead.id == id, `{id}: 150 on is {ahead and ahead.id or "nowhere"}`)
		end
		local m = Places.spot("meridian")
		local u = Metro.toCity(m.x, m.z)
		assert(math.abs(u) < Metro.HIGHWAY_HALF - 4, "on the highway's deck")
		local h = Places.spot("highvale")
		local _, road = Landscape.road(h.x, h.z)
		assert(road ~= nil, "on a Highvale road")
	end)

	test("places: rumours are hints, never pins or rows", function()
		for _, r in Places.RUMOURS do
			assert(Places.get(r.id) == nil, `{r.id} is listed as a place`)
			assert(#r.text > 20 and #r.text < 90, `{r.id}'s hint length`)
		end
	end)

	test("signposts: every sign stands by a road, its rows fit, and the arrows are sign arrows", function()
		local signs = Signposts.all()
		assert(#signs >= 16, `only {#signs} signs`)
		for i, s in signs do
			assert(#s.rows >= 1 and #s.rows <= 4, `sign {i} has {#s.rows} rows`)
			for _, r in s.rows do
				assert(table.find({ -90, -45, 0, 45, 90 }, r.arrow), `sign {i} arrow {r.arrow}`)
				assert(#r.text <= 20, `"{r.text}" is too long for the panel`)
			end
			assert(math.abs(s.dx * s.dx + s.dz * s.dz - 1) < 1e-3, `sign {i}'s way isn't unit`)
			-- The post stands just past the road's edge, not on the asphalt.
			local px, pz = Signposts.frame(s)
			local d = math.sqrt((px - s.x) ^ 2 + (pz - s.z) ^ 2)
			assert(d > s.half and d < s.half + 10, `sign {i}'s post {d} from the middle`)
		end
	end)

	test("signposts: from a gorge's end the arrows take the shorter way round to Highvale", function()
		-- The gorge out along x = 2100 (the -z side) meets the Farm Loop on its -z side; Highvale
		-- is round the -x/-z corner, so drivers turn towards -x.
		local found = false
		for _, s in Signposts.all() do
			if math.abs(s.x - 2100) < 160 and s.z < -Landscape.COUNTRY and math.abs(s.dz) > 0.9 then
				for _, r in s.rows do
					if r.text == "Downtown Highvale" then
						found = true
						-- Heading -z, -x is on the left.
						assert(r.arrow == -90, `arrow {r.arrow}`)
					end
				end
			end
		end
		assert(found, "no sign at the -z gorge's end")
	end)

	test("signposts: Highvale's streets lead to the highway", function()
		local n = 0
		for _, s in Signposts.all() do
			if Downtown.inside(Landscape, s.x, s.z, 80) then
				n += 1
				assert(s.rows[1].text == "Meridian City", "Highvale's signs point to Meridian")
			end
		end
		assert(n >= 6, `{n} signs in Highvale`)
	end)

	test("places: the Raceway's route follows wherever it stands", function()
		local found
		for _, r in Places.routes() do
			if r.id == "raceway" then
				found = r
			end
		end
		assert(found, "the raceway has a route")
		local rx, rz = Raceway.START.x, Raceway.START.z
		if Raceway.WORLD_START then
			rx, rz = Raceway.WORLD_START.x or Raceway.WORLD_START[1], Raceway.WORLD_START.z or Raceway.WORLD_START[2]
		end
		local _, v = Metro.toCity(rx, rz)
		if v > Metro.V0 - 400 then
			assert(found.via == "highvale", "downtown: via Highvale and the highway")
		else
			assert(found.via == nil, "in the farmland: its own road off the Farm Loop")
		end
	end)
end
