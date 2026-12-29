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
		for _, id in { "meridian", "highvale", "chinatown", "financial", "seaport" } do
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

	test("places: the goals' Go spots (stunt park, Car Soccer, time trial) face where they lead", function()
		local StuntPark = require("../src/shared/StuntPark")
		local SoccerField = require("../src/shared/SoccerField")
		local TrialRoutes = require("../src/shared/TrialRoutes")
		local s = Places.spot("stuntpark")
		assert(s and StuntPark.inside(s.x, s.z), "the stunt spot is on the pad")
		-- Straight on, under the Kicker's arch (x -292) and up to its lip (x -336), still on the pad.
		assert(StuntPark.inside(s.x + s.dx * 130, s.z + s.dz * 130), "the Kicker's run-up stays on the pad")
		assert(not StuntPark.inside(s.x - s.dx * 30, s.z - s.dz * 30), "it starts at the pad's hub edge")
		local f = Places.spot("soccer")
		local d = SoccerField.DRIVE
		assert(f and math.abs(f.x - d.x) <= d.half and f.z >= d.z0 and f.z <= d.z1, "the soccer spot is on the drive in")
		local P = SoccerField.PARK
		local ax, az = f.x + f.dx * 60, f.z + f.dz * 60
		assert(ax >= P.x0 and ax <= P.x1 and az >= P.z0 and az <= P.z1, "the drive leads into the car park")
		local t = Places.spot("trial")
		local route = TrialRoutes.LIST[1]
		local g = TrialRoutes.start(route)
		local gap = math.sqrt((g.x - t.x) ^ 2 + (g.z - t.z) ^ 2)
		-- Just short of the street race's start box, on the boulevard, driving on into it.
		assert(t and gap > TrialRoutes.BOX_BACK and gap < TrialRoutes.BOX_BACK + 60, `the trial spot is {gap} studs from its arch`)
		assert(not TrialRoutes.inBox(route, t.x, t.z) and TrialRoutes.inBox(route, t.x + t.dx * 40, t.z + t.dz * 40), "drives on into the box")
		assert(Places.at(t.x, t.z) and (Places.at(t.x, t.z) :: any).id == "streetrace", "in the street race's place")
		assert(t.y == route.y, "on the street's top")
		assert(t.dx * g.dx + t.dz * g.dz > 0.99, "facing the gate's way")
	end)

	test("places: every map pin warps somewhere (the cliff camps too)", function()
		for _, p in Places.LIST do
			-- (The Raceway's pin uses its own travel remote: server/Raceway.)
			if p.pin and p.id ~= "raceway" then
				local s = Places.spot(p.id)
				assert(s, `{p.id}'s pin has no Warp spot`)
				assert(math.abs(s.dx * s.dx + s.dz * s.dz - 1) < 1e-3, `{p.id}: a unit way`)
			end
		end
		for _, c in Landscape.CAMPS do
			local s = Places.spot(`camp_{c.kind}`)
			assert(s, `no spot for camp {c.kind}`)
			-- On its track, not yet on the pad, and driving on reaches the camp.
			assert(Landscape.campTrack(s.x, s.z) < Landscape.TRACK_HALF, `{c.kind}: off its track`)
			assert(not Places.inside(`camp_{c.kind}`, s.x, s.z), `{c.kind}: starts on the pad`)
			assert(Places.inside(`camp_{c.kind}`, s.x + s.dx * 45, s.z + s.dz * 45), `{c.kind}: driving on doesn't reach it`)
			assert(math.abs(s.y - Landscape.sample(s.x, s.z).h) < 1e-6, `{c.kind}: not on the ground`)
		end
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

	test("signposts: the blue signs lead from the highway through Velora City to the Mango Key ferry", function()
		local Metro = require("../src/shared/Metro")
		local Route = require("../src/shared/CityRoute")
		local F = Signposts.FERRY
		local signs = Signposts.ferry()
		-- Drive it: from the highway's end the way the signs say, meeting them in order.
		local at, way, i = { 0, Metro.V0 }, { 0, 1 }, 1
		for k, turn in F.turns do
			local len = (turn[1] - at[1]) * way[1] + (turn[2] - at[2]) * way[2]
			assert(len > 0 and math.abs((turn[1] - at[1]) * way[2]) + math.abs((turn[2] - at[2]) * way[1]) < 1e-6, `turn {k} isn't straight on from the last`)
			local last, seen = 0, nil
			while F.at[i] do
				local a = F.at[i]
				local d = (a[1] - at[1]) * way[1] + (a[2] - at[2]) * way[2]
				if a[3] ~= way[1] or a[4] ~= way[2] or d > len then
					break
				end
				assert(d - last < 1300, `{d - last} studs with no sign before sign {i}`)
				last, seen = d, a
				i += 1
			end
			assert(seen and seen[5] ~= 0 and len - last > 80 and len - last < 160, `no sign says turn before turn {k}`)
			local nextTurn = F.turns[k + 1]
			if nextTurn then
				local nx, nz = nextTurn[1] - turn[1], nextTurn[2] - turn[2]
				local l = math.sqrt(nx * nx + nz * nz)
				local w2 = { nx / l, nz / l }
				-- (Seen from above the city's frame turns the other way to the world's: +u is the left
				-- hand of +v.)
				assert(seen[5] == if way[1] * w2[2] - way[2] * w2[1] > 0 then 90 else -90, `turn {k} points the wrong way`)
				at, way = turn, w2
			else
				local ferry = Route.get("ferry")
				assert(math.abs(ferry.u - turn[1]) < 1 and math.abs(ferry.v - turn[2]) < 1, "the signs don't end at the ferry")
			end
		end
		assert(i == #F.at + 1 and #signs == #F.at, "a sign off the way")
		for k, s in signs do
			local u, v = Metro.toCity(s.x, s.z)
			assert(math.abs(u - F.at[k][1]) < 1e-3 and math.abs(v - F.at[k][2]) < 1e-3, `sign {k} is out of place`)
			local du, dv = Metro.toCity(s.dx, s.dz)
			assert(math.abs(du - F.at[k][3]) < 1e-6 and math.abs(dv - F.at[k][4]) < 1e-6, `sign {k} faces the wrong way`)
			assert(#s.rows[1].text <= 20, "too long for the panel")
		end
	end)

	test("signposts: the crossroads signs between the towns lead every driver to the Hub", function()
		local RoadClear = require("../src/shared/RoadClear")
		local grid = Signposts.grid()
		assert(#grid >= 100, `only {#grid} crossroads signs`)
		local at = {}
		for i, s in grid do
			assert(s.small and #s.rows == 1 and s.rows[1].text == "Cartopia Hub", `sign {i}'s rows`)
			assert(table.find({ -90, 0, 90 }, s.rows[1].arrow), `sign {i} arrow {s.rows[1].arrow}`)
			-- Its post and its whole panel stand off every road, beside the one it's on.
			local px, pz = Signposts.smallFrame(s)
			for t = 0, Signposts.SMALL_WIDTH, 2 do
				local x, z = px + -s.dz * t, pz + s.dx * t
				assert(not RoadClear.onGrid(x, z, -0.5), `sign {i}'s panel over a road at {x},{z}`)
			end
			at[`{s.x + s.dx * Signposts.SMALL_BACK},{s.z + s.dz * Signposts.SMALL_BACK},{s.dx},{s.dz}`] = s
		end
		-- Follow the arrows from every sign: each turn at most 1,400 studs on to the next
		-- crossroads, and the Hub's spoke within 12 crossroads.
		local inner = RoadClear.PITCH / 2
		for i, s in grid do
			local x, z, dx, dz = s.x + s.dx * Signposts.SMALL_BACK, s.z + s.dz * Signposts.SMALL_BACK, s.dx, s.dz
			local sign = s
			local home = false
			for _ = 1, 12 do
				local a = sign.rows[1].arrow
				-- Turn: right of (dx, dz) is (-dz, dx).
				if a == 90 then
					dx, dz = -dz, dx
				elseif a == -90 then
					dx, dz = dz, -dx
				end
				if math.abs(x) + math.abs(z) == inner and (x * dx + z * dz) < 0 then
					home = true
					break
				end
				-- On to the next crossroads that way.
				local nx, nz
				for step = 1, 2 do
					local tx, tz = x + dx * step * inner, z + dz * step * inner
					if at[`{tx},{tz},{dx},{dz}`] then
						nx, nz = tx, tz
						break
					end
				end
				if not nx then
					break -- (no sign there: a spot kept clear for something else)
				end
				x, z, sign = nx, nz, at[`{nx},{nz},{dx},{dz}`]
			end
			if not home then
				-- Only a missing sign may stop the walk short of the Hub.
				local missing = true
				for step = 1, 2 do
					if at[`{x + dx * step * inner},{z + dz * step * inner},{dx},{dz}`] then
						missing = false
					end
				end
				assert(missing, `from sign {i} the arrows go round and round`)
			end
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
				assert(s.rows[1].text == "Velora City", "Highvale's signs point to Velora")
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
		local _, v = Metro.toCity(Raceway.WORLD_START.x, Raceway.WORLD_START.z)
		if v > Metro.V0 - 400 then
			assert(found.via == "highvale", "downtown: via Highvale and the highway")
		else
			assert(found.via == nil, "in the farmland: its own road off the Farm Loop")
		end
	end)
	test("places: every secret in the Warp menu is findable (its row waits until it's found)", function()
		-- (client/Popups/Warp shows a row only for a findable place on the player's FoundPlaces
		-- list; the server refuses a warp to a findable place that isn't, so the two must agree.)
		for _, sec in Places.SECRETS do
			assert(Places.FINDABLE[sec.id], `{sec.id} isn't in Places.FINDABLE`)
		end
		local src = io and io.open and io.open("src/server/Prefs.luau") or nil
		if src then
			local text = src:read("*a")
			src:close()
			for id in Places.FINDABLE do
				assert(string.find(text, `{id} = true`, 1, true), `server/Prefs.FINDABLE lacks {id}`)
			end
		end
	end)
	test("places: no city banner underground (sewer, Catacombs, caves, tunnel), always one on the streets", function()
		local Sewer = require("../src/shared/Sewer")
		local Catacombs = require("../src/shared/Catacombs")
		local IceCave = require("../src/shared/IceCave")
		local O = Catacombs.ORIGIN
		local down = {}
		for i = 0, 10, 2 do
			local x, z = Sewer.cellWorld(i, 10 - i)
			table.insert(down, { x, Sewer.FLOOR + 2, z, `sewer cell {i}` })
		end
		for _, L in Catacombs.LEVELS do
			local x, z = O.x + (L.x0 + L.x1) / 2, O.z + (L.z0 + L.z1) / 2
			if Catacombs.levelAt(x, L.y + 2, z) then
				table.insert(down, { x, L.y + 2, z, `catacombs {L.id}` })
			end
		end
		local B = IceCave.BOX
		table.insert(down, { (B.x0 + B.x1) / 2, (B.y0 + B.y1) / 2, (B.z0 + B.z1) / 2, "ice cave" })
		local T = Landscape.TUNNEL
		local tx, tz = Landscape.tunnelPoint(T.len / 2, 0)
		table.insert(down, { tx, Landscape.tunnelTop(T.len / 2) + 3, tz, "tunnel" })
		assert(#down == 12, `every spot found ({#down})`)
		for _, d in down do
			assert(Places.underground(d[1], d[2], d[3]), `{d[4]} isn't underground`)
		end
		-- On every city's own streets (its Warp spot, 150 on), the banner can still come up.
		for _, id in { "meridian", "highvale", "chinatown", "financial", "seaport" } do
			local s = Places.spot(id)
			local x, z = s.x + s.dx * 150, s.z + s.dz * 150
			assert(not Places.underground(x, s.y + 3, z), `{id}'s streets count as underground`)
		end
		local mx, mz = Metro.toWorld(0, 0)
		assert(not Places.underground(mx, Metro.Y + 3, mz), "Velora's middle on foot")
	end)
end
