--!nocheck
-- Mango Key, the tropical island (shared/Island, IslandTown, IslandCoast, IslandKit, IslandFar,
-- Sunbird, Ferry; the Seaport's ferry terminal in shared/Harbour). Kegan, 2026-12-23: "Write test to
-- make sure everything works properly and assets are detailed to expectations."
return function(test)
	local Island = require("../src/shared/Island")
	local Town = require("../src/shared/IslandTown")
	local Coast = require("../src/shared/IslandCoast")
	local Kit = require("../src/shared/IslandKit")
	local Far = require("../src/shared/IslandFar")
	local Sunbird = require("../src/shared/Sunbird")
	local Ferry = require("../src/shared/Ferry")
	local Harbour = require("../src/shared/Harbour")
	local Interiors = require("../src/shared/Interiors")
	local Places = require("../src/shared/Places")
	local Metro = require("../src/shared/Metro")
	local CityRoute = require("../src/shared/CityRoute")
	local Spots = require("../src/shared/IslandSpots")
	local Book = require("../src/shared/ExplorerBook")
	local Ember = require("../src/shared/IslandEmber")
	local Jungle = require("../src/shared/IslandJungle")
	local Cover = require("../src/shared/IslandCover")
	local Sites = require("../src/shared/IslandSites")
	local Traffic = require("../src/shared/IslandTraffic")
	local Folk = require("../src/shared/IslandFolk")
	local Sea = require("../src/shared/IslandSea")
	local Animals = require("../src/shared/Animals")
	local NatureShapes = require("../src/shared/NatureShapes")
	local Letters = require("../src/shared/Letters")

	local LODS = { near = true, mid = true, both = true, fine = true }
	local SHAPES = { Block = true, Wedge = true, Cylinder = true, Ball = true, Egg = true, Truss = true, Mesh = true, Car = true }
	-- Every piece is a real part: a shape, a size, a colour, a level of detail; a sign's words fit.
	local function sane(where: string, pieces: { any })
		for _, p in pieces do
			if p.who then
				continue
			end
			assert(SHAPES[p.s], `{where}: {p.n} is a {tostring(p.s)}`)
			assert(p.s ~= "Car" or type(p.car) == "string", `{where}: {p.n} names no car`)
			local kit, role = string.match(p.mesh or "", "^nature:(%w+):(%w+)$")
			local font, code = string.match(p.mesh or "", "^letters:(%w+):(%w+)$")
			assert(p.s ~= "Mesh" or (font and Letters[font] and Letters[font][if font == "icon" or font == "board" then code else string.char(tonumber(code) :: number)]) or (kit and NatureShapes[kit] and NatureShapes[kit][role]) or Animals.SHAPES[string.match(p.mesh, "^%w+")], `{where}: {p.n} is no animal of shared/Animals, nor one of shared/Nature's shapes`)
			assert(p.w > 0 and p.h > 0 and p.d > 0, `{where}: {p.n} has no size`)
			assert(p.w < 2048 and p.h < 2048 and p.d < 2048, `{where}: {p.n} is too big for a part`)
			assert(type(p.c) == "string" and string.match(p.c, "^#%x%x%x%x%x%x$"), `{where}: {p.n} colour {tostring(p.c)}`)
			assert(LODS[p.lod], `{where}: {p.n} lod {tostring(p.lod)}`)
			for _, k in { "u", "y", "v" } do
				assert(p[k] == p[k] and math.abs(p[k]) < 1e5, `{where}: {p.n} {k} is {p[k]}`)
			end
			if p.text then
				assert(#p.text > 0 and p.w >= 1 and p.h >= 0.5, `{where}: {p.n}'s sign is too small for "{p.text}"`)
			end
		end
	end
	local function count(pieces: { any }, lods: { string }?): number
		local n = 0
		for _, p in pieces do
			if not p.who and (not lods or table.find(lods, p.lod)) then
				n += 1
			end
		end
		return n
	end

	test("the sea's sheet never lies in the sandy sea floor, and the open sea reaches the horizon", function()
		local E = Island.terrainEdge()
		local wet, close = 0, 0
		for x = E.x0, E.x1, 16 do
			for z = E.z0, E.z1, 16 do
				local h = Island.sample(x, z).h
				if h < Island.WATER then
					wet += 1
					if math.abs(h - Island.SEA_BED) < 1 then
						close += 1
					end
				end
			end
		end
		assert(close / wet < 0.01, `{close} of {wet} columns of sea floor lie in the sheet`)
		-- Every spot from the island out to the horizon has a sheet over it: the low one inside the
		-- Terrain, the open sea outside; no two sheets lie together there.
		local sheets = Island.seaSheets()
		for k = 0, 71 do
			local th = k / 72 * 2 * math.pi + 0.013
			local r = 10
			while r < Island.SEA_FAR - 10 do
				local x, z = Island.X + math.cos(th) * r, Island.Z + math.sin(th) * r
				local tops = {}
				for _, s in sheets do
					if s.fade then
						continue
					end
					assert(s.far or (s.w <= 2048 and s.d <= 2048), "a plain sheet is too wide for a part")
					if math.abs(x - s.x) <= s.w / 2 and math.abs(z - s.z) <= s.d / 2 then
						for _, t in tops do
							assert(math.abs(t - s.top) > 1, `two sheets lie together at {x}, {z}`)
						end
						table.insert(tops, s.top)
					end
				end
				local inside = x > E.x0 and x < E.x1 and z > E.z0 and z < E.z1
				assert(#tops > 0, `no sea at {x}, {z}`)
				assert(math.max(table.unpack(tops)) == (if inside then Island.SEA_BED elseif r < Island.SEA_NEAR then Island.SEA_TOP else math.max(table.unpack(tops))), `the wrong sea at {x}, {z}`)
				r *= 1.07
			end
		end
		-- The strips that fade it in: over the Terrain's outer water alone, clear of every beach, each
		-- a little more solid toward the edge, and only one over any spot.
		local last = 0
		for _, s in sheets do
			if s.fade then
				assert(s.fade > 0 and s.fade < 1 and s.fade >= last, "a strip fades the wrong way")
				last = s.fade
				assert(s.w <= 2048 and s.d <= 2048, "a strip is too wide for a part")
				assert(s.x - s.w / 2 >= E.x0 and s.x + s.w / 2 <= E.x1 and s.z - s.d / 2 >= E.z0 and s.z + s.d / 2 <= E.z1, "a strip runs past the Terrain")
				for _, t in sheets do
					assert(t == s or t.top ~= s.top or math.abs(s.x - t.x) >= (s.w + t.w) / 2 - 0.01 or math.abs(s.z - t.z) >= (s.d + t.d) / 2 - 0.01, "two strips lie together")
				end
				for x = s.x - s.w / 2, s.x + s.w / 2, 32 do
					for z = s.z - s.d / 2, s.z + s.d / 2, 32 do
						assert(Island.sample(x, z).h < -5, `a strip lies over the shallows at {x}, {z}`)
					end
				end
			end
		end
		assert(last > 0.9, "the strips end with a line")
	end)

	test("island: the ground rises from a deep sea to beaches, lowland and Mount Ember", function()
		local B = Island.BOX
		for _, c in { { B.x0 + 20, B.z0 + 20 }, { B.x1 - 20, B.z0 + 20 }, { B.x0 + 20, B.z1 - 20 }, { B.x1 - 20, B.z1 - 20 } } do
			local s = Island.sample(c[1], c[2])
			assert(s.h < Island.WATER - 20, `the box's corner {c[1]},{c[2]} is only {s.h} deep`)
		end
		local V = Island.VOLCANO
		local top = -math.huge
		for r = V.crater, V.crater + 60, 10 do
			top = math.max(top, Island.sample(V.x + r, V.z).h)
		end
		assert(top > 150, `Mount Ember's rim is only {top} high`)
		-- Round the shore: sand at the water's edge, then up onto land.
		local beaches = 0
		for k = 0, 71 do
			local th = k / 72 * math.pi * 2
			local r = Island.shore(th)
			local inside = Island.sample(Island.X + math.cos(th) * (r - 30), Island.Z + math.sin(th) * (r - 30))
			local outside = Island.sample(Island.X + math.cos(th) * (r + 60), Island.Z + math.sin(th) * (r + 60))
			-- (Buggy Dunes is built out over the shallows, past the natural shore.)
			local ox, oz = Island.X + math.cos(th) * (r + 60), Island.Z + math.sin(th) * (r + 60)
			assert(outside.h < Island.WATER or Island.inDunes(ox, oz, 30), `out past the shore at {k} is dry ({outside.h})`)
			-- (The mangroves' flats lie under shallow water.)
			local ix, iz = Island.X + math.cos(th) * (r - 30), Island.Z + math.sin(th) * (r - 30)
			assert(inside.h > Island.WATER - 1 or Island.inMangroves(ix, iz, 10), `just inside the shore at {k} is under water ({inside.h})`)
			if inside.mat == "Sand" then
				beaches += 1
			end
		end
		assert(beaches > 50, `only {beaches} of 72 shore spots are beach`)
		-- The whole island is inside the box its Terrain is written in, with sea round it.
		for k = 0, 71 do
			local th = k / 72 * math.pi * 2
			local r = Island.shore(th) + 200
			assert(Island.inBox(Island.X + math.cos(th) * r, Island.Z + math.sin(th) * r), `the shore at {k} runs out of the box`)
		end
	end)

	test("island: the Coast Road is one smooth closed loop, gentle, on dry land", function()
		local R = Island.ROAD
		assert(#R > 200, `only {#R} road points`)
		for i, p in R do
			local q = R[i % #R + 1]
			local d = math.sqrt((q.x - p.x) ^ 2 + (q.z - p.z) ^ 2)
			assert(d > 0.5 and d < Island.ROAD_STEP * 1.6, `road gap {d} after point {i}`)
			assert(math.abs(q.y - p.y) / d < 0.12, `road grade {math.abs(q.y - p.y) / d} after point {i}`)
			-- (No kinks: its way turns a little from one point to the next.)
			local dot = p.tx * q.tx + p.tz * q.tz
			assert(dot > 0.97, `the road kinks at point {i} ({dot})`)
			-- On land, above the sea, the ground under its slab right under it.
			assert(p.y > Island.WATER + 1.5, `the road at point {i} is {p.y} over the sea`)
			local s = Island.sample(p.x, p.z)
			assert(s.h > Island.WATER, `the road at point {i} runs over water`)
			-- (Well under the slab's middle, so the ground's bumps never show through the asphalt.)
			assert(math.abs(s.h - (p.y - Island.SLAB - 0.4)) < 0.6, `the ground under the road at point {i}: {s.h} vs {p.y}`)
			assert(s.mat == "Asphalt" or s.mat == "Sand" or s.town > 0, `the ground under the road at point {i} is {s.mat}`)
		end
		-- Point 1 is Port Sol's middle, at the town's level.
		assert(math.abs(R[1].y - Island.TOWN.y) < 0.05, "the road through Port Sol is level")
	end)

	test("island: Port Sol's shops: each its own, side by side, none on the road, every one furnished", function()
		local names = {}
		for i, a in Town.SHOPS do
			assert(not names[a.name], `two shops called {a.name}`)
			names[a.name] = true
			assert(Interiors.KINDS[a.kind], `{a.name}: no shop kind {a.kind}`)
			assert(table.find(Interiors.ALL, a.kind), `{a.name}: {a.kind} isn't furnished (Interiors.ALL)`)
			assert(#a.name <= 26, `{a.name} is too long for its sign`)
			for j, b in Town.SHOPS do
				if i < j and a.side == b.side then
					assert(math.abs(a.s - b.s) >= (a.w + b.w) / 2 - 0.01, `{a.name} and {b.name} overlap`)
				end
			end
			-- Off the road and its sidewalk, and the sea side's clear of the square.
			if a.side == 1 then
				assert(math.abs(a.s) - a.w / 2 >= 48, `{a.name} stands in the square`)
			end
		end
		local units = Town.units()
		assert(#units == #Town.SHOPS, "one shop inside per shop")
		for _, u in units do
			assert(math.abs(u.y - Town.FLOOR) < 1e-6, `{u.name}'s floor isn't the sidewalk's`)
			local d = Island.road(u.x, u.z)
			assert(d and d >= Island.ROAD_HALF + 10, `{u.name}'s glass is {d} from the road's middle`)
			local pieces = Interiors.unit(u.kind, u.w, u.seed, u.sign)
			assert(#pieces > 40, `{u.name}: only {#pieces} pieces inside`)
		end
	end)

	test("island: Port Sol is detailed: shops, square, promenade and pier", function()
		local kinds = {}
		local total = 0
		for _, sp in Town.spots() do
			local pieces = sp.make()
			sane(`Port Sol {sp.kind}`, pieces)
			kinds[sp.kind] = (kinds[sp.kind] or 0) + 1
			total += count(pieces)
			if sp.kind == "shop" then
				assert(count(pieces) >= 100, `a shop has only {count(pieces)} pieces`)
				assert(count(pieces, { "mid", "both" }) >= 8, "a shop's far shape is too plain")
			elseif sp.kind == "square" then
				assert(count(pieces) >= 250, `the square has only {count(pieces)} pieces`)
			elseif sp.kind == "pier" then
				assert(count(pieces) >= 200, `the pier has only {count(pieces)} pieces`)
			end
		end
		assert(kinds.shop == #Town.SHOPS, `{kinds.shop} shop spots for {#Town.SHOPS} shops`)
		assert(kinds.square == 1 and kinds.pier == 1, "the square and the pier")
		assert(total > 5000, `Port Sol has only {total} pieces`)
	end)

	test("island: the pier: you come off on it facing the town, the Sunbird's berth is deep, its ramp lands under the arch", function()
		local a = Town.arrival()
		assert(Town.onPier(a.x, a.z), "the way off is on the pier")
		assert(math.abs(a.dx * a.dx + a.dz * a.dz - 1) < 1e-6, "a unit way")
		-- Facing the town: 100 studs on is nearer the road's middle.
		local mid = Island.ROAD[1]
		local d0 = math.sqrt((a.x - mid.x) ^ 2 + (a.z - mid.z) ^ 2)
		local d1 = math.sqrt((a.x + a.dx * 100 - mid.x) ^ 2 + (a.z + a.dz * 100 - mid.z) ^ 2)
		assert(d1 < d0 - 90, "facing the town")
		assert(Island.PIER_HEAD == Town.PIER_LEN + Town.HEAD_D, "the dredged lane starts at the T-head's front")
		-- A car's length of clear deck either way along it.
		for _, k in { -20, 20 } do
			assert(Town.onPier(a.x + a.dx * k, a.z + a.dz * k), "room on the pier")
		end
		for _, w in { Town.TICKET, Town.GANGWAY } do
			local x, z = Town.pierWorld(w.u, w.v)
			assert(Town.onPier(x, z), "the booth and the gangway are on the T-head")
		end
		assert(Town.RAMP == -Sunbird.RAMP_Z, "the berth lines the ramp up with the gangway")
		local b = Town.berth()
		local ship = { x = b.x, z = b.z, yaw = b.yaw }
		local function world(u: number, v: number): (number, number)
			local c, s = math.cos(ship.yaw), math.sin(ship.yaw)
			return ship.x + u * c + v * s, ship.z - u * s + v * c
		end
		-- Deep water under the whole hull (its keel is 3.5 under the water).
		for _, q in { { -11, -50 }, { 11, -50 }, { -11, 50 }, { 11, 50 }, { 0, 0 } } do
			local x, z = world(q[1], q[2])
			assert(not Town.onPier(x, z), "the hull clear of the T-head")
			assert(Island.sample(x, z).h < -6, `only {Island.sample(x, z).h} deep under the hull at {q[1]},{q[2]}`)
		end
		-- The ramp lies out over the T-head between the gangway's posts, on its top. (shared/Sunbird:
		-- 8 studs long from its hinge at the deck's edge, its end `drop` under the deck.)
		local drop = -(Town.FLOOR - Island.WATER - Sunbird.DECK) - 0.45
		local hasRamp = false
		for _, p in Sunbird.pieces("down", 6, drop) do
			hasRamp = hasRamp or p.n == "Ramp"
		end
		assert(hasRamp, "the ship has a ramp")
		local reach = Sunbird.BEAM / 2 - 0.2 + math.sqrt(math.max(1, 64 - drop * drop))
		local endY = Sunbird.DECK + 0.1 - drop
		local ex, ez = world(reach, Sunbird.RAMP_Z)
		assert(Town.onPier(ex, ez), "the ramp's end is on the T-head")
		local px, pz, pyaw = Town.pierFrame()
		local across = (ex - px) * math.cos(pyaw) - (ez - pz) * math.sin(pyaw)
		assert(math.abs(across - Town.GANGWAY.u) < 8 - Sunbird.RAMP_W / 2, `the ramp lands {across} across, outside the gangway's arch`)
		assert(endY - (Town.FLOOR - Island.WATER) > 0 and endY - (Town.FLOOR - Island.WATER) < 1, `the ramp's end is at {endY}, the T-head's top at {Town.FLOOR}`)
	end)

	test("island: the Sunbird sails in and out through deep water, to and from its berth", function()
		local b = Town.berth()
		for _, dir in { "in", "out" } do
			for k = 0, 40 do
				local f = k / 40
				local at = Ferry.shipAt(dir, f)
				assert(at.x == at.x and at.yaw == at.yaw, "a real spot")
				local c, s = math.cos(at.yaw), math.sin(at.yaw)
				for _, q in { { -11, -50 }, { 11, -50 }, { 0, 50 } } do
					local x, z = at.x + q[1] * c + q[2] * s, at.z - q[1] * s + q[2] * c
					local h = Island.sample(x, z).h
					assert(h < -4, `the Sunbird ({dir} at {f}) runs aground: {h} under its hull`)
					assert(not Town.onPier(x, z), `the Sunbird ({dir} at {f}) sails through the pier`)
				end
			end
		end
		local i1, o0 = Ferry.shipAt("in", 1), Ferry.shipAt("out", 0)
		assert(math.abs(i1.x - b.x) < 0.01 and math.abs(i1.z - b.z) < 0.01, "the way in ends at the berth")
		assert(math.abs(o0.x - b.x) < 0.01 and math.abs(o0.z - b.z) < 0.01, "the way out starts there")
		local function same(a: number, c: number): boolean
			return math.abs(math.atan2(math.sin(a - c), math.cos(a - c))) < 0.05
		end
		assert(same(i1.yaw, b.yaw) and same(o0.yaw, b.yaw), "lying along the T-head at the berth")
	end)

	test("island: the ferry's windows: E at each, the way off at each end, nowhere else", function()
		local m = Ferry.meridianTicket()
		local p = Ferry.portTicket()
		assert(Ferry.near("sail", m.x, m.z) and not Ferry.near("home", m.x, m.z), "the Seaport's window sails out")
		assert(Ferry.near("home", p.x, p.z) and not Ferry.near("sail", p.x, p.z), "Port Sol's sails home")
		local g = Ferry.portGangway()
		assert(Ferry.near("home", g.x, g.z), "the T-head's car prompt sails home too")
		assert(not Ferry.near("sail", 0, 0) and not Ferry.near("home", 0, 0) and not Ferry.near("swim", m.x, m.z), "nowhere else")
		-- The Seaport's way off is on the street outside the terminal, in the Seaport.
		local a = Ferry.meridianArrive()
		assert(math.abs(a.dx * a.dx + a.dz * a.dz - 1) < 1e-6, "a unit way")
		local u, v = Metro.toCity(a.x, a.z)
		local snap = CityRoute.snap(u, v)
		assert(snap and snap.d < 12, `the way off is {snap and snap.d} off the street`)
		local here = Places.at(a.x, a.z)
		assert(here and (here.id == "seaport" or here.id == "meridian"), `the way off is in {here and here.id or "nowhere"}`)
		assert(a.y == Metro.Y, "on the street's top")
		assert(Ferry.near("sail", a.x, a.z), "the car prompt by the window reaches the street")
		-- The window is on the terminal's front, by the street.
		local T = Harbour.TERMINAL
		local tx, _, tz = Ferry.harbourWorld(T.u, T.v)
		assert(math.sqrt((m.x - tx) ^ 2 + (m.z - tz) ^ 2) < T.w + 2, "the window is the terminal's")
		-- The wait under Port Sol is out of sight, under the sea floor.
		local h = Ferry.hold()
		assert(h.y < Island.sample(h.x, h.z).h - 60, "the wait is well under the ground")
		assert(Ferry.RIDE >= 15 and Ferry.RIDE <= 30 and Ferry.LEAVE >= 8, "about twenty seconds")
	end)

	test("island: Mango Key's banner, its Warp row and its map pin at the ferry", function()
		local p = Places.get("mangokey")
		assert(p and p.warp and p.pin, "a Warp row and a map pin")
		assert(Places.FINDABLE.mangokey, "found by going there")
		local at = Places.at(p.x, p.z)
		assert(at and at.id == "mangokey", "Port Sol is Mango Key")
		local a = Town.arrival()
		local off = Places.at(a.x, a.z)
		assert(off and off.id == "mangokey", "coming off the ferry on the pier is arriving")
		assert(Places.at(Island.BOX.x0 + 10, Island.BOX.z0 + 10) == nil, "the open sea isn't the island")
		local s = Places.spot("mangokey")
		assert(s and math.abs(s.x - a.x) < 1e-6 and math.abs(s.z - a.z) < 1e-6, "Warp puts you where the ferry does")
		-- Its pin stands at the Seaport's ferry terminal (the map doesn't reach the island).
		local T = Harbour.TERMINAL
		local tx, _, tz = Ferry.harbourWorld(T.u, T.v)
		assert(math.abs(p.pinX - tx) < 1 and math.abs(p.pinZ - tz) < 1, "the pin is on the terminal")
		local f = CityRoute.get("ferry")
		assert(f and f.icon ~= "" and f.name == "Ferry to Mango Key", "the city map's ferry pin")
		for _, q in CityRoute.places() do
			if q.id ~= "ferry" then
				assert(math.sqrt((q.x - f.x) ^ 2 + (q.z - f.z) ^ 2) > 80, `the ferry's pin sits on {q.id}'s`)
			end
		end
	end)

	test("island: the coast: palms off the road and the town, on dry ground; walls, signs and the lookout detailed", function()
		local palms = Coast.palms()
		assert(#palms > 150, `only {#palms} palms`)
		for _, t in palms do
			local d = Island.road(t.x, t.z, 60)
			assert(not d or d > Island.ROAD_HALF + 6, `a palm on the road at {t.x},{t.z}`)
			assert(Island.sample(t.x, t.z).h > Island.WATER - 0.5, `a palm in the sea at {t.x},{t.z}`)
			assert(not Town.onPier(t.x, t.z), "a palm on the pier")
		end
		local one = {}
		Kit.palm(one, 0, 0, 0, 1234)
		sane("palm", one)
		assert(count(one) >= 45, `a palm has only {count(one)} pieces`)
		local kinds = {}
		for _, sp in Coast.spots() do
			local pieces = if sp.make then sp.make() else sp.pieces
			sane(`coast {sp.kind}`, pieces)
			kinds[sp.kind] = true
			if sp.kind == "lookout" then
				assert(count(pieces) >= 55, `the lookout has only {count(pieces)} pieces`)
			end
		end
		assert(kinds.lookout, "the Sunset Lookout")
		for _, sp in Island.roadSpots() do
			sane("road", sp.pieces)
		end
	end)

	test("island: the Sunbird and the Seaport terminal are detailed ships and buildings", function()
		local ship = Sunbird.pieces("down", 6, -0.45)
		sane("Sunbird", ship)
		assert(count(ship) >= 250, `the Sunbird has only {count(ship)} pieces`)
		assert(count(ship, { "mid", "both" }) >= 15, "its far shape is too plain")
		local names = {}
		for _, p in ship do
			names[p.n] = true
		end
		for _, n in { "Hull", "Ramp", "FunnelMouth", "BowName", "Lifeboat" } do
			local found = names[n]
			if not found then
				for k in names do
					if string.find(k, n, 1, true) then
						found = true
					end
				end
			end
			assert(found, `the Sunbird has no {n}`)
		end
		local closed = Sunbird.pieces("up", 6)
		assert(math.abs(count(closed) - count(ship)) < 20, "closed up it's the same ship")
		-- The moored copy at the Seaport and the terminal are in the harbour block (tools/check/
		-- cityfit checks they stand on the quay and don't run into anything).
		local out = {}
		Harbour.build(out, function() end, false)
		local ferry, terminal = 0, 0
		for _, p in out do
			if string.sub(p.n, 1, 5) == "Ferry" then
				ferry += 1
			elseif string.sub(p.n, 1, 8) == "Terminal" then
				terminal += 1
			end
		end
		assert(ferry >= 250, `the Seaport's Sunbird has only {ferry} pieces`)
		assert(terminal >= 120, `the ferry terminal has only {terminal} pieces`)
	end)

	test("island: the far copy: whole triangles, only over the island, under its ground", function()
		local function close(p, q)
			return math.abs(p[1] - q[1]) + math.abs(p[2] - q[2]) + math.abs(p[3] - q[3]) < 1e-6
		end
		for k = 1, 50 do
			local a = { k * 3.1, (k % 7) * 4, k * 1.7 }
			local b = { k * 3.1 + 80, (k % 5) * 6, k * 1.7 + 9 }
			local c = { k * 3.1 + 20, (k % 3) * 9, k * 1.7 + 80 }
			local w1, w2 = Far.triangle(a, b, c, "#ffffff")
			local pts = {}
			for _, w in { w1, w2 } do
				for _, q in Far.corners(w) do
					table.insert(pts, q)
				end
			end
			for _, v in { a, b, c } do
				local hit = false
				for _, q in pts do
					hit = hit or close(q, v)
				end
				assert(hit, "a wedge pair misses its triangle's corner")
			end
		end
		local n = 0
		for _, tile in Far.tiles() do
			for _, w in tile.wedges do
				n += 1
				local s = Island.sample(w.at[1], w.at[3])
				assert(w.at[2] < math.max(s.h, Island.WATER) + 6, "the far copy stands over the real ground")
				assert(Island.inBox(w.at[1], w.at[3]), "the far copy off the island")
			end
		end
		assert(n > 500 and n < 4000, `{n} wedges in the far copy`)
	end)

	-- ---- Step 1b: the coast spots (shared/IslandSpots) ----------------------------------------

	test("island: seven coast spots round the road, apart from each other, Port Sol and the lookout", function()
		assert(#Spots.LIST == 7, `{#Spots.LIST} coast spots`)
		local L = Island.ROAD_LENGTH
		local function along(f: number): number
			local s = (f % 1) * L
			return math.min(s, L - s)
		end
		for i, a in Spots.LIST do
			-- Clear of Port Sol's pad and the Sunset Lookout.
			local sa = (a.f % 1) * L
			assert(along(a.f) - a.half > Island.TOWN.half + 30, `{a.id} runs into Port Sol`)
			local look = Island.ROAD[Coast.LOOKOUT_I].s
			assert(math.abs(sa - look) > a.half + 40, `{a.id} is on the Sunset Lookout`)
			for j, b in Spots.LIST do
				if j > i then
					local sb = (b.f % 1) * L
					local gap = math.abs(sa - sb)
					gap = math.min(gap, L - gap)
					assert(gap > a.half + b.half + 40, `{a.id} and {b.id} overlap`)
				end
			end
		end
	end)

	test("island: each coast spot is detailed: its own things, a name arch and a boardwalk from the road", function()
		local MIN = { palmbeach = 600, turtlebeach = 450, seastacks = 350, lighthousepoint = 450, snapperbay = 900, coralsands = 900, surfpoint = 450 }
		for _, d in Spots.LIST do
			local pieces = Spots.pieces(d.id)
			sane(d.id, pieces)
			local n = count(pieces)
			assert(n >= MIN[d.id], `{d.id} has only {n} pieces`)
			local arch, walk, named = false, false, false
			for _, p in pieces do
				if p.n == "ArchSign" and p.text == d.arch then
					arch = true
				end
				if (p.n == "Boardwalk" or p.n == "Drive") and p.v - p.d / 2 < Island.ROAD_HALF + 8 then
					walk = true
				end
				named = named or (p.text ~= nil)
			end
			assert(arch or d.id == "coralsands", `{d.id} has no name arch`)
			assert(walk, `{d.id}: no way in from the road's edge`)
			assert(named, `{d.id} has no sign at all`)
		end
	end)

	test("island: the coast spots stand on the ground: solid pieces reach it, nothing sunk out of sight", function()
		for _, d in Spots.LIST do
			local F = Spots.frame(d.id)
			for _, p in Spots.pieces(d.id) do
				local g = Spots.ground(F, p.u, p.v)
				-- Nothing wholly buried (its top under the ground, or under the sea floor).
				local half = math.max(p.w, p.h, p.d) / 2
				assert(p.y + half > g - 0.6 or p.n == "DeckPile" or p.n == "Rock" or string.find(p.n, "Rock") or p.n == "Headland" or p.n == "Plinth", `{d.id}: {p.n} is buried at {p.u}, {p.v}`)
				-- Nothing hanging in the sky: everything is under 130 studs.
				assert(p.y < 130, `{d.id}: {p.n} floats at {p.y}`)
			end
		end
	end)

	test("island: the coast spots' floors: decks, jetties and boardwalks are walkable and over the water", function()
		local F = Spots.frame("snapperbay")
		for _, p in Spots.pieces("snapperbay") do
			if p.n == "Deck" or p.n == "Boardwalk" then
				assert(p.solid, `{p.n} isn't solid`)
				assert(p.y > Island.WATER + 0.8, `{p.n} at {p.u}, {p.v} is under the water's top`)
			end
		end
		-- The jetty reaches out over the water to the fish market.
		local far = 0
		for _, p in Spots.pieces("snapperbay") do
			if p.n == "Boardwalk" and Spots.ground(F, p.u, p.v) < Island.WATER - 1 then
				far = math.max(far, p.v)
			end
		end
		assert(far > 240, `the jetty only reaches {far} out`)
		-- Lighthouse Point: steps up to its top, the light tall over the sea.
		local top = 0
		for _, p in Spots.pieces("lighthousepoint") do
			if p.n == "LightDome" then
				top = math.max(top, p.y)
			end
		end
		assert(top > 80, `Lighthouse Point's light is only {top} tall`)
	end)

	test("island: a banner and an Explorer's Book page for each coast spot; the coast dressing keeps off them", function()
		local pages = {}
		for _, p in Book.PAGES do
			pages[p.id] = p
		end
		for _, d in Spots.LIST do
			local F = Spots.frame(d.id)
			local x, z = Spots.toWorld(F, 0, 100)
			local p = Places.at(x, z)
			assert(p and p.id == d.id, `the banner at {d.id} says {p and p.id or "nothing"}`)
			assert(not Places.inside(d.id, F.x, F.z), `{d.id}'s banner comes up on the road`)
			local page = pages["place:" .. d.id]
			assert(page and page.how.key == d.id, `no Explorer's Book page for {d.id}`)
		end
		-- Off the spots, it's Mango Key.
		local x, z = Island.alongRoad(0.2 * Island.ROAD_LENGTH, 100)
		local p = Places.at(x, z)
		assert(p and p.id == "mangokey", "between the spots isn't Mango Key")
		for _, palm in Coast.palms() do
			assert(not Spots.covers(palm.x, palm.z, 4), "a stray palm on a coast spot")
		end
		for _, s in Coast.spots() do
			if s.kind == "roadside" then
				for _, p in s.make() do
					if p.n == "StoneWall" then
						local wx, wz = s.x + p.u, s.z + p.v
						assert(not Spots.covers(wx, wz, 2), "a wall across a coast spot's way in")
					end
				end
			end
		end
	end)
	-- ---- Mount Ember (step 2a) ----

	test("island: Mount Ember's road leaves the Coast Road and climbs at an even grade, legs apart, no kinks", function()
		local pts = Island.EMBER_ROAD
		local half = Island.EMBER.half
		assert(#pts > 300, `the road up Mount Ember is only {#pts} points`)
		-- It starts at the Coast Road's inside edge, level with it.
		local d, _, _, ry = Island.road(pts[1].x, pts[1].z, 40)
		assert(d and math.abs(d - Island.ROAD_HALF) < 2, `the volcano road starts {d} from the Coast Road's middle`)
		assert(math.abs(ry - pts[1].y) < 0.6, "the volcano road's start isn't level with the Coast Road")
		local hairpins = 0
		for k = 2, #pts do
			local a, b = pts[k - 1], pts[k]
			local run = math.sqrt((b.x - a.x) ^ 2 + (b.z - a.z) ^ 2)
			assert(run > 4 and run < 8, `uneven road points at {k}: {run}`)
			local g = (b.y - a.y) / run
			assert(g >= 0 and g < 0.1, `the volcano road's grade at {k} is {g}`)
			if k > 2 then
				local o = pts[k - 2]
				local t1 = math.atan2(a.x - o.x, a.z - o.z)
				local t2 = math.atan2(b.x - a.x, b.z - a.z)
				local turn = math.abs((t2 - t1 + math.pi) % (2 * math.pi) - math.pi)
				assert(turn < run / 14, `a kink in the volcano road at {k}: {turn} rad in {run} studs`)
			end
			if b.leg % 1 ~= 0 and a.leg ~= b.leg then
				hairpins += 1
			end
		end
		assert(hairpins == 6, `{hairpins} hairpins, not 6`)
		-- Far-apart stretches never overlap (the legs keep a verge between them).
		for i = 1, #pts, 3 do
			for j = i + 1, #pts, 3 do
				local p, q = pts[i], pts[j]
				if q.s - p.s > 120 then
					local dd = math.sqrt((p.x - q.x) ^ 2 + (p.z - q.z) ^ 2)
					assert(dd > 2 * half + 6, `the volcano road's stretches at {i} and {j} are only {dd} apart`)
				end
			end
		end
		-- It ends at the car park, near the top.
		local P = Island.EMBER_PARK
		assert(P.y > 190, `the car park is only {P.y} up`)
		local last = pts[#pts]
		local u, v = Island.parkLocal(last.x, last.z)
		assert(math.abs(u) < 2 and math.abs(v + P.len / 2) < 2, "the road doesn't run into the car park")
	end)

	test("island: the ground is cut and filled to Mount Ember's road and the car park; the rim notched to the lava", function()
		local pts = Island.EMBER_ROAD
		for k = 2, #pts, 2 do
			local p = pts[k]
			for _, o in { -9, 0, 9 } do
				local s = Island.sample(p.x + p.nx * o, p.z + p.nz * o)
				assert(s.h <= p.y and s.h > p.y - Island.SLAB - 1.0, `the ground at volcano road point {k} ({o}) is at {s.h}, the road at {p.y}`)
				assert(s.shore > 50, "the volcano road runs off the island")
			end
		end
		local P = Island.EMBER_PARK
		local c, sn = math.cos(P.yaw), math.sin(P.yaw)
		for _, uv in { { 0, 0 }, { -18, -30 }, { 18, 30 }, { -18, 30 }, { 18, -30 } } do
			local x, z = P.x + uv[1] * c + uv[2] * sn, P.z - uv[1] * sn + uv[2] * c
			local h = Island.sample(x, z).h
			assert(math.abs(h - (P.y - Island.SLAB + 0.3)) < 0.05, `the car park's ground isn't flat at {uv[1]}, {uv[2]}`)
		end
		-- From the viewing platform (eye height) the lava lake is in sight: no ground in the way.
		local V = Island.VOLCANO
		local eu = P.wide / 2 + 10
		local ex, ez, ey = P.x + eu * c, P.z - eu * sn, P.y + 6
		local ly = Island.natural(V.x + V.crater * 0.5, V.z) + 0.4
		for t = 0.05, 0.95, 0.02 do
			local x, z, y = ex + (V.x - ex) * t, ez + (V.z - ez) * t, ey + (ly - ey) * t
			assert(Island.sample(x, z).h < y, `the rim hides the lava from the platform ({t})`)
		end
	end)

	test("island: no ground pokes up through Mount Ember's road where Roblox draws it between samples", function()
		-- As server/Island: samples every 8 studs, 4-stud columns filled in between them and kept
		-- under the road (Island.underEmber); Roblox draws the surface between column middles.
		local half = Island.EMBER.half
		local cache: { [string]: number } = {}
		local function S(ix: number, iz: number): number
			local key = `{ix},{iz}`
			local v = cache[key]
			if not v then
				v = Island.sample(ix * 8, iz * 8).h
				cache[key] = v
			end
			return v
		end
		local function column(i: number, j: number): number
			local x, z = i * 4 + 2, j * 4 + 2
			local fx, fz = x / 8, z / 8
			local ix, iz = math.floor(fx), math.floor(fz)
			local tx, tz = fx - ix, fz - iz
			local a, b, c, d = S(ix, iz), S(ix + 1, iz), S(ix, iz + 1), S(ix + 1, iz + 1)
			local h = a + (b - a) * tx + ((c + (d - c) * tx) - (a + (b - a) * tx)) * tz
			return Island.underEmber(x, z, h)
		end
		local function surface(x: number, z: number): number
			local fx, fz = (x - 2) / 4, (z - 2) / 4
			local ix, iz = math.floor(fx), math.floor(fz)
			local tx, tz = fx - ix, fz - iz
			local a, b, c, d = column(ix, iz), column(ix + 1, iz), column(ix, iz + 1), column(ix + 1, iz + 1)
			return a + (b - a) * tx + ((c + (d - c) * tx) - (a + (b - a) * tx)) * tz
		end
		for k, p in Island.EMBER_ROAD do
			for s = -half + 0.5, half - 0.5, 1 do
				local x, z = p.x + p.nx * s, p.z + p.nz * s
				local em = Island.ember(x, z, 40)
				if #em > 0 and em[1].d < half then
					local over = surface(x, z) - em[1].y
					assert(over < -0.1, `ground {over} over Mount Ember's road at point {k} ({x}, {z})`)
				end
			end
		end
	end)

	test("island: Mount Ember's road is one skin: no gaps, no steps, its lines on it", function()
		-- Every road piece's top face, as the triangle it is; then points all over the road looked up in them.
		local grid = {}
		local function axes(p): (any, any, any)
			local cy, sy, cz, sz, cx, sx = math.cos(p.ry), math.sin(p.ry), math.cos(p.rz or 0), math.sin(p.rz or 0), math.cos(p.rx), math.sin(p.rx)
			local X = { cy * cz, sz, -sy * cz }
			local Y = { -cy * sz * cx + sy * sx, cz * cx, sy * sz * cx + cy * sx }
			return X, Y, { X[2] * Y[3] - X[3] * Y[2], X[3] * Y[1] - X[1] * Y[3], X[1] * Y[2] - X[2] * Y[1] }
		end
		for _, s in Ember.spots() do
			for _, p in s.pieces or s.make() do
				if p.n == "Asphalt" and p.lod ~= "mid" then
					assert(p.s == "Wedge", "a flat slab in the road")
					local X, Y, Z = axes(p)
					local e = (if X[2] > 0 then 1 else -1) * p.w / 2
					local function v(b, c)
						return { p.u + s.x + X[1] * e + Y[1] * b + Z[1] * c, p.y + s.y - 0.6 + X[2] * e + Y[2] * b + Z[2] * c, p.v + s.z + X[3] * e + Y[3] * b + Z[3] * c }
					end
					local t = { v(-p.h / 2, -p.d / 2), v(-p.h / 2, p.d / 2), v(p.h / 2, p.d / 2) }
					for gx = math.min(t[1][1], t[2][1], t[3][1]) // 16, math.max(t[1][1], t[2][1], t[3][1]) // 16 do
						for gz = math.min(t[1][3], t[2][3], t[3][3]) // 16, math.max(t[1][3], t[2][3], t[3][3]) // 16 do
							local k = gx * 100000 + gz
							grid[k] = grid[k] or {}
							table.insert(grid[k], t)
						end
					end
				end
			end
		end
		local pts, half = Island.EMBER_ROAD, Island.EMBER.half
		for k = 3, #pts - 2 do
			local a, b = pts[k], pts[k + 1]
			for i = 0, 5 do
				for o = -half + 0.7, half - 0.7, 0.8 do
					local f = i / 6
					local x = a.x + (b.x - a.x) * f + (a.tz + (b.tz - a.tz) * f) * o
					local z = a.z + (b.z - a.z) * f - (a.tx + (b.tx - a.tx) * f) * o
					local lo, hi = math.huge, -math.huge
					for _, t in grid[x // 16 * 100000 + z // 16] or {} do
						local A, B, C = t[1], t[2], t[3]
						local D = (B[3] - C[3]) * (A[1] - C[1]) + (C[1] - B[1]) * (A[3] - C[3])
						local p = ((B[3] - C[3]) * (x - C[1]) + (C[1] - B[1]) * (z - C[3])) / D
						local q = ((C[3] - A[3]) * (x - C[1]) + (A[1] - C[1]) * (z - C[3])) / D
						if p >= 0 and q >= 0 and p + q <= 1 then
							local y = p * A[2] + q * B[2] + (1 - p - q) * C[2]
							lo, hi = math.min(lo, y), math.max(hi, y)
						end
					end
					assert(hi > -math.huge, `a hole in the road at point {k}, {o} off its middle`)
					assert(hi - lo < 0.01, `a step of {hi - lo} in the road at point {k}`)
					assert(math.abs(hi - a.y - (b.y - a.y) * f) < 0.12, `the road's {hi - a.y - (b.y - a.y) * f} off its own height at point {k}`)
				end
			end
		end
	end)

	test("island: Mount Ember is detailed: barriers, chevrons, the sign, car park, platform, observatory, lava, tubes", function()
		local count: { [string]: number } = {}
		local kinds: { [string]: number } = {}
		for _, s in Ember.spots() do
			local pieces = s.pieces or s.make()
			sane(s.kind, pieces)
			kinds[s.kind] = (kinds[s.kind] or 0) + 1
			for _, p in pieces do
				count[p.n] = (count[p.n] or 0) + 1
				if p.text then
					assert(p.text ~= "", "an empty sign")
				end
			end
		end
		for name, n in { Asphalt = 1000, EdgeLine = 650, BarrierRail = 300, BarrierPost = 90, ChevronBoard = 18, EmberSign = 1, ParkAsphalt = 1, BayLine = 6, PlatformDeck = 1, RailPost = 8, ScopeBody = 2, RimSign = 1, LabDome = 1, Dish = 1, WindCup = 4, SolarPanel = 2, Seismometer = 1, LavaLake = 1, LavaCrust = 10, TubeMouth = 3, TubeRock = 27, CairnStone = 6 } do
			assert((count[name] or 0) >= n, `Mount Ember has {count[name] or 0} {name}, wants {n}`)
		end
		assert(kinds.emberpark == 1 and kinds.emberlava == 1 and kinds.embertube == 3, "Mount Ember is missing a spot")
		-- The car park's pieces stand on the pad (nothing floats over it or sinks into it).
		local P = Island.EMBER_PARK
		local park
		for _, s in Ember.spots() do
			if s.kind == "emberpark" then
				park = s.make()
			end
		end
		local n = 0
		for _, p in park do
			n += 1
			if p.n == "LabFloor" or p.n == "Bin" or p.n == "BenchSeat" then
				assert(p.y > P.y - 1 and p.y < P.y + 4, `{p.n} isn't on the car park ({p.y} vs {P.y})`)
			end
		end
		assert(n > 150, `the car park has only {n} pieces`)
		-- The lava tubes sit against the slope above the road, off it.
		for _, t in Ember.tubes() do
			assert(not Ember.onRoad(t.x, t.z, 2), "a lava tube on the road")
			assert(math.abs(Island.sample(t.x, t.z).h - t.y) < 0.01, "a lava tube off the ground")
		end
	end)

	test("island: Mount Ember and the Crater Rim have banners and Explorer's Book pages; palms keep off its road", function()
		local pages = {}
		for _, p in Book.PAGES do
			pages[p.id] = p
		end
		local pts = Island.EMBER_ROAD
		local mid = pts[math.floor(#pts / 2)]
		local p = Places.at(mid.x, mid.z)
		assert(p and p.id == "mountember", `the volcano road's banner says {p and p.id or "nothing"}`)
		local P = Island.EMBER_PARK
		p = Places.at(P.x, P.z)
		assert(p and p.id == "craterrim", `the car park's banner says {p and p.id or "nothing"}`)
		for _, id in { "mountember", "craterrim" } do
			assert(pages["place:" .. id], `no Explorer's Book page for {id}`)
		end
		-- Port Sol and the coast spots keep their own banners.
		local x, z = Island.alongRoad(0, -40)
		p = Places.at(x, z)
		assert(p and p.id == "mangokey", `Port Sol's banner says {p and p.id or "nothing"}`)
		for _, palm in Coast.palms() do
			assert(not Ember.onRoad(palm.x, palm.z, 3), "a palm on Mount Ember's road")
		end
	end)

	test("island: the jungle trail is a gentle dirt track from the Coast Road and back, past the falls", function()
		local pts = Island.TRAIL
		assert(#pts > 120, `the trail has only {#pts} points`)
		for k = 2, #pts do
			local a, b = pts[k - 1], pts[k]
			local run = math.sqrt((b.x - a.x) ^ 2 + (b.z - a.z) ^ 2)
			assert(math.abs(b.y - a.y) / run < 0.12, `the trail is too steep at point {k}`)
			-- (No sharp kinks: a buggy can follow it.)
			if k < #pts then
				local c = pts[k + 1]
				local turn = math.abs(math.atan2(a.tx * c.tz - a.tz * c.tx, a.tx * c.tx + a.tz * c.tz))
				assert(turn < 0.35, `the trail kinks at point {k}`)
			end
		end
		-- Both ends meet the Coast Road, at its level.
		for _, e in { pts[1], pts[#pts] } do
			local d, _, _, ry = Island.road(e.x, e.z, 30)
			assert(d and d < Island.ROAD_HALF + 2, "a trail end doesn't reach the Coast Road")
			assert(math.abs(e.y - ry) < 0.6, "a trail end isn't level with the Coast Road")
		end
		-- The ground under it is its dirt, pressed to its top (except over the rope bridges).
		for k = 3, #pts - 3, 5 do
			local p = pts[k]
			local onBridge = false
			for _, g in Island.GULLIES do
				if math.abs(k - g.k) < 6 then
					onBridge = true
				end
			end
			if not onBridge then
				local s = Island.sample(p.x, p.z)
				assert(s.mat == "Ground" or s.road, `the trail at {k} is {s.mat}`)
				assert(math.abs(s.h - p.y) < 0.8, `the ground at trail point {k} is {s.h} vs {p.y}`)
			end
		end
		-- It passes in front of Emerald Falls' bowl.
		local W = Island.FALLS
		local best = math.huge
		for _, p in pts do
			local a, b = Island.fallsLocal(p.x, p.z)
			best = math.min(best, math.sqrt(a * a + b * b))
		end
		assert(best > W.R + 8 and best < W.R + 60, `the trail passes {best} from the falls' middle`)
	end)

	test("island: Emerald Falls drops from a lip into a real pool; the ravines stay above the sea", function()
		local W = Island.FALLS
		assert(W.lip - W.water > 25, `the falls drop only {W.lip - W.water}`)
		-- The pool: water over its middle, deep enough to swim, the bowl's floor round it dry.
		local px, pz = Island.fallsWorld(0, W.poolB)
		local s = Island.sample(px, pz)
		assert(s.water and s.water > s.h + 3, "the pool has no water")
		local fx, fz = Island.fallsWorld(0, W.R - 10)
		local f = Island.sample(fx, fz)
		assert(not f.water and math.abs(f.h - W.land) < 2, `the bowl's floor is {f.h}`)
		-- The back wall stands tall behind the pool; the stream's bed reaches the lip.
		local bx, bz = Island.fallsWorld(0, -W.R - 4)
		assert(Island.sample(bx, bz).h > W.lip - 1, "no wall behind the falls")
		local sx, sz = Island.fallsWorld(0, -W.R - 40)
		local bed = Island.sample(sx, sz)
		assert(bed.h >= W.lip - 0.01 and bed.h < Island.natural(sx, sz), "the stream has no bed")
		for _, g in Island.GULLIES do
			local h = Island.sample(g.x, g.z).h
			assert(h > Island.WATER + 1, `a ravine floor is at {h}`)
			assert(g.y - h > 4, `a ravine under the trail is only {g.y - h} deep`)
		end
		-- The falls' pieces: the water reaches from the lip to the pool, with spray.
		local falls
		for _, sp in Jungle.spots() do
			if sp.kind == "falls" then
				falls = sp.make()
			end
		end
		sane("falls", falls)
		local top, bottom, spray = -math.huge, math.huge, 0
		for _, p in falls do
			if p.n == "FallsWater" then
				local half = math.abs(math.sin(p.rx or 0)) * p.d / 2
				top, bottom = math.max(top, p.y + half), math.min(bottom, p.y - half)
			end
			if p.spray then
				spray += 1
			end
		end
		assert(top > W.lip - 0.5 and bottom < W.water + 0.5, `the falling water runs {bottom} to {top}`)
		assert(spray >= 3, "the falls have no spray")
	end)

	test("island: the jungle is thick with detailed plants, off the trail, roads and landmarks", function()
		local plants = Jungle.plants()
		local kinds = {}
		for _, p in plants do
			kinds[p.kind] = (kinds[p.kind] or 0) + 1
			assert(not Jungle.onTrail(p.x, p.z, 0.5), `a {p.kind} on the trail`)
			local rd = Island.road(p.x, p.z, 20)
			assert(not rd or rd > Island.ROAD_HALF + 3, `a {p.kind} on the Coast Road`)
			assert(not Ember.onRoad(p.x, p.z, 2), `a {p.kind} on Mount Ember's road`)
			assert(math.abs(p.y - Island.sample(p.x, p.z).h) < 0.01, `a {p.kind} off the ground`)
		end
		assert(#plants > 400, `the jungle has only {#plants} plants`)
		for _, k in { "palm", "banana", "fern", "tree", "flowers", "bamboo", "log" } do
			assert((kinds[k] or 0) >= 15, `the jungle has only {kinds[k] or 0} {k}`)
		end
		-- Each kind is a proper model up close, with a simpler shape far off.
		local per = {}
		local near, mid = 0, 0
		for _, sp in Jungle.spots() do
			if sp.kind == "jungle" then
				local pieces = sp.make()
				sane("jungle", pieces)
				near += count(pieces, { "near", "both", "fine" })
				mid += count(pieces, { "mid", "both" })
				for _, p in pieces do
					per[p.n] = (per[p.n] or 0) + 1
				end
			end
		end
		assert(near / #plants > 14, `jungle plants average only {near / #plants} parts`)
		assert(mid < near / 4, "the jungle's far shapes are too heavy")
		for _, n in { "TreeButtress", "Vine", "VineLeaf", "BananaLeaf", "BananaHand", "FernFrond", "Bloom", "BambooNode", "LogMoss", "MushroomCap" } do
			assert((per[n] or 0) > 10, `the jungle has only {per[n] or 0} {n}`)
		end
		-- The countryside's palms keep out of it.
		for _, palm in Coast.palms() do
			assert(Island.jungleWeight(palm.x, palm.z) <= 0.45, "a countryside palm in the jungle")
		end
	end)

	-- The project's signage rule (Kegan, 2026-12-24: "Audit text and signage... I can still see
	-- default signage"): every island sign's words are outlined, its board framed.
	test("island: no plain default-looking signs: outlined words, framed boards", function()
		local lists = { Town.spots("summer"), Coast.spots(), Spots.spots(), Ember.spots(), Jungle.spots() }
		local signs, framed = 0, 0
		for _, list in lists do
			for _, sp in list do
				local pieces = sp.pieces or sp.make()
				local frames = 0
				for _, p in pieces do
					if p.n == "SignFrame" then
						frames += 1
					end
				end
				for _, p in pieces do
					if p.text and not string.match(p.text, "^[<>%s]+$") then
						signs += 1
						assert(p.font == "LuckiestGuy", `{p.n} "{p.text}" is in {tostring(p.font)}`)
						if string.match(p.text, "%a") then
							assert(p.ts and p.ts ~= "none" and (p.tw or 2) >= 3, `{p.n} "{p.text}" has no outline round its words`)
						end
						if p.t ~= 1 and p.s == "Block" and p.d <= 1.5 then
							assert(frames >= 2, `{p.n} "{p.text}" has no frame`)
							framed += 1
						end
					end
				end
			end
		end
		assert(signs > 40 and framed > 30, `{signs} signs, {framed} framed`)
	end)

	-- Kegan, 2026-12-24: "Update ground assets I hate how ugly and barren looking at the ground is".
	test("island: the open grass comes in patches and is dotted with detailed plants", function()
		local B = Island.BOX
		local mats = {}
		for x = B.x0, B.x1, 16 do
			for z = B.z0, B.z1, 16 do
				local s = Island.sample(x, z)
				if s.h > Island.WATER + 0.5 then
					mats[s.mat] = (mats[s.mat] or 0) + 1
				end
			end
		end
		local green = (mats.Grass or 0) + (mats.LeafyGrass or 0)
		assert((mats.LeafyGrass or 0) > green * 0.2 and (mats.LeafyGrass or 0) < green * 0.7, `lush patches are {mats.LeafyGrass or 0} of {green} grass samples`)
		assert((mats.Ground or 0) > 100, "no bare earth patches")
		-- The plants: every kind, off the roads, the trail, Port Sol, the landmarks and the palms' trunks.
		local plants = Cover.plants()
		local kinds = {}
		for _, p in plants do
			kinds[p.kind] = (kinds[p.kind] or 0) + 1
			assert(not Jungle.onTrail(p.x, p.z, 0.5), `a {p.kind} on the trail`)
			local rd = Island.road(p.x, p.z, 20)
			assert(not rd or rd > Island.ROAD_HALF + 3, `a {p.kind} on the Coast Road`)
			assert(not Ember.onRoad(p.x, p.z, 2), `a {p.kind} on Mount Ember's road`)
			assert(Island.townWeight(p.x, p.z) < 0.05, `a {p.kind} in Port Sol`)
			assert(not Spots.covers(p.x, p.z, 0), `a {p.kind} in a coast spot`)
			assert(math.abs(p.y - Island.sample(p.x, p.z).h) < 0.01, `a {p.kind} off the ground`)
			for _, palm in Coast.palms() do
				assert((palm.x - p.x) ^ 2 + (palm.z - p.z) ^ 2 > 25, `a {p.kind} in a palm's trunk`)
			end
		end
		assert(#plants > 500, `the open land has only {#plants} plants`)
		for _, k in { "flowers", "fern", "agave", "palm", "banana", "boulder", "grass", "drygrass", "seagrape", "glory" } do
			assert((kinds[k] or 0) >= 15, `the open land has only {kinds[k] or 0} {k}`)
		end
		local per, near, mid = {}, 0, 0
		for _, sp in Cover.spots() do
			local pieces = sp.make()
			sane("cover", pieces)
			near += count(pieces, { "near", "both", "fine" })
			mid += count(pieces, { "mid", "both" })
			for _, p in pieces do
				per[p.n] = (per[p.n] or 0) + 1
			end
		end
		assert(near / #plants > 12, `open-land plants average only {near / #plants} parts`)
		assert(mid < near / 4, "the plants' far shapes are too heavy")
		for _, n in { "Bloom", "FernFrond", "AgaveLeaf", "AgaveTip", "PalmFrond", "BananaLeaf", "BoulderMoss", "BoulderStone", "GrapeLeaf", "GloryFlower", "Blade" } do
			assert((per[n] or 0) > 10, `the open land has only {per[n] or 0} {n}`)
		end
	end)

	test("island: close-up ground cover all round the player, light enough to draw", function()
		local V = Island.VOLCANO
		local per, land, total, most = {}, 0, 0, 0
		local function check(where: string, pieces: { any }, x0: number, z0: number, size: number)
			sane(where, pieces)
			for _, p in pieces do
				assert(p.lod == "near" and not p.solid, `{where}: {p.n} should be near and not solid`)
				assert(p.u > x0 - 8 and p.u < x0 + size + 8 and p.v > z0 - 8 and p.v < z0 + size + 8, `{where}: {p.n} strays out of its square`)
				local g = Island.sample(p.u, p.v)
				assert(math.abs(p.y - g.h) < 6, `{where}: {p.n} at {p.y} over ground at {g.h}`)
				assert(g.mat ~= "Asphalt" and g.town < 0.05, `{where}: {p.n} on a road or in Port Sol`)
				local rd = Island.road(p.u, p.v, 10)
				assert(not rd or rd > Island.ROAD_HALF + 1, `{where}: {p.n} on the Coast Road`)
				assert(not Jungle.onTrail(p.u, p.v, -1), `{where}: {p.n} on the jungle trail`)
				per[p.n] = (per[p.n] or 0) + 1
			end
		end
		local C = Cover.CELL
		for ix = math.floor((V.x - 1000) / C), math.floor((V.x + 1000) / C), 2 do
			for iz = math.floor((V.z - 1000) / C), math.floor((V.z + 1000) / C), 2 do
				local pieces = Cover.cell(ix, iz)
				check("cover cell", pieces, ix * C, iz * C, C)
				most = math.max(most, #pieces)
				-- (A square of open grass, clear of roads and the town, is well covered.)
				local ok = true
				for _, o in { { 0.2, 0.2 }, { 0.8, 0.2 }, { 0.2, 0.8 }, { 0.8, 0.8 }, { 0.5, 0.5 } } do
					local x, z = (ix + o[1]) * C, (iz + o[2]) * C
					local g = Island.sample(x, z)
					if (g.mat ~= "Grass" and g.mat ~= "LeafyGrass") or not Jungle.clear(x, z, 4) or g.town > 0 or Spots.covers(x, z, 10) or Coast.onLookout(x, z, 10) then
						ok = false
					end
				end
				if ok then
					land += 1
					total += #pieces
					assert(#pieces >= 80, `open grass at cell {ix},{iz} has only {#pieces} cover pieces`)
				end
			end
		end
		assert(land > 25, `only {land} open-grass cells checked`)
		assert(most <= 450, `a cover cell has {most} pieces`)
		local D = Cover.DENSE
		local dmost, dsum, dn = 0, 0, 0
		for ix = math.floor((V.x - 700) / D), math.floor((V.x + 700) / D), 5 do
			for iz = math.floor((V.z - 700) / D), math.floor((V.z + 700) / D), 5 do
				local pieces = Cover.dense(ix, iz)
				check("dense cell", pieces, ix * D, iz * D, D)
				dmost = math.max(dmost, #pieces)
				if #pieces > 0 then
					dsum += #pieces
					dn += 1
				end
			end
		end
		assert(dmost <= 180, `a dense cell has {dmost} pieces`)
		-- Round a player (client/Farmland draws cover cells 120 studs out, dense ones 56): what
		-- that comes to over open grass stays within a phone-friendly budget.
		local around = (total / land) * math.pi * (120 + C / 2) ^ 2 / (C * C) + (dsum / dn) * math.pi * (56 + D / 2) ^ 2 / (D * D)
		assert(around < 9000, `about {math.floor(around)} cover parts round the player`)
		for _, n in { "Blade", "Bloom", "BloomHeart", "HeliBract", "RosetteLeaf", "Stone", "FrondLeaf", "Coconut", "Shell", "StarArm", "Driftwood", "Seaweed", "LeafLitter", "MushCap" } do
			assert((per[n] or 0) > 3, `the ground cover has only {per[n] or 0} {n}`)
		end
	end)

	test("island: the trail's arches, posts and rope bridges, the ruins and the treehouse are detailed", function()
		local by = {}
		for _, sp in Jungle.spots() do
			if sp.kind ~= "jungle" then
				local pieces = sp.make()
				sane(sp.kind, pieces)
				by[sp.kind] = by[sp.kind] or {}
				for _, p in pieces do
					table.insert(by[sp.kind], p)
				end
			end
		end
		local function has(kind: string, n: string, want: number)
			local c = 0
			for _, p in by[kind] do
				if p.n == n then
					c += 1
				end
			end
			assert(c >= want, `{kind} has only {c} {n} (wants {want})`)
		end
		has("jungletrail", "TrailSign", 2)
		has("jungletrail", "TrailPost", 8)
		has("jungletrail", "BridgePlank", 30)
		has("jungletrail", "BridgeRope", 20)
		has("jungletrail", "BridgeWalk", 16)
		has("jungleruins", "RuinWall", 40)
		has("jungleruins", "RuinStep", 6)
		has("jungleruins", "PillarShaft", 4)
		has("jungleruins", "StoneHead", 1)
		has("jungleruins", "StoneHeadEye", 2)
		has("treehouse", "HutWall", 8)
		has("treehouse", "HutThatch", 4)
		has("treehouse", "LadderTruss", 2)
		has("treehouse", "LadderRung", 20)
		has("treehouse", "ZipBeam", 1)
		has("zipline", "ZipCable", 4)
		has("zipline", "LandingDeck", 1)
		-- Signs say what they are.
		local words = {}
		for _, list in by do
			for _, p in list do
				if p.text then
					words[p.text] = true
				end
			end
		end
		for _, w in { "JUNGLE TRAIL", "EMERALD FALLS", "ZIPLINE", "ZIPLINE ^" } do
			assert(words[w], `no "{w}" sign`)
		end
		-- The bridges' walkways are solid and span each ravine.
		for _, g in Island.GULLIES do
			local hit = 0
			for _, p in by.jungletrail do
				if p.n == "BridgeWalk" and p.solid and math.abs(p.y - g.y) < 2 then
					hit += 1
				end
			end
			assert(hit >= 8, "a rope bridge has no solid walkway")
		end
	end)

	test("island: the zipline runs from the treehouse deck over the Coast Road down to the beach", function()
		local Z = Jungle.ZIP
		local T = Jungle.TREE
		assert(math.abs(Z.launch.y - T.deck) < 0.01, "the zipline doesn't start at the deck")
		local run = math.sqrt((Z.b.x - Z.a.x) ^ 2 + (Z.b.z - Z.a.z) ^ 2)
		local drop = Z.a.y - Z.b.y
		assert(run > 120 and drop > 15, `the zipline is only {run} long and drops {drop}`)
		assert(drop / run < 0.3, "the zipline is too steep")
		-- Clear of the ground (with room for a hanging rider) all the way down, over the road.
		local overRoad = false
		for i = 1, 49 do
			local t = i / 50
			local x = Z.a.x + (Z.b.x - Z.a.x) * t
			local z = Z.a.z + (Z.b.z - Z.a.z) * t
			local y = Z.a.y + (Z.b.y - Z.a.y) * t - 2.2 * 4 * t * (1 - t)
			local s = Island.sample(x, z)
			assert(y - s.h > 7, `the zipline is only {y - s.h} over the ground at {t}`)
			if s.road then
				overRoad = true
				assert(y - s.h > 13, "the zipline hangs low over the Coast Road")
			end
		end
		assert(overRoad, "the zipline doesn't cross the Coast Road")
		-- The landing is on the beach's sand, above the water.
		local L = Z.land
		local s = Island.sample(L.x, L.z)
		assert(s.mat == "Sand" and s.h > Island.WATER + 0.5, `the landing stands on {s.mat} at {s.h}`)
	end)

	test("island: the jungle's places have banners and Explorer's Book pages", function()
		local pages = {}
		for _, p in Book.PAGES do
			pages[p.id] = p
		end
		local W = Island.FALLS
		local fx, fz = Island.fallsWorld(0, W.poolB)
		local checks = {
			{ "emeraldfalls", fx, fz },
			{ "jungleruins", Jungle.RUINS.x, Jungle.RUINS.z },
			{ "treehouse", Jungle.TREE.x, Jungle.TREE.z },
			{ "jungletrail", Island.TRAIL[20].x, Island.TRAIL[20].z },
		}
		for _, c in checks do
			local p = Places.at(c[2], c[3])
			assert(p and p.id == c[1], `{c[1]}'s banner says {p and p.id or "nothing"}`)
			assert(pages["place:" .. c[1]], `no Explorer's Book page for {c[1]}`)
		end
		-- Mount Ember's road and its car park keep theirs.
		local pts = Island.EMBER_ROAD
		local mid = pts[math.floor(#pts / 2)]
		local p = Places.at(mid.x, mid.z)
		assert(p and p.id == "mountember", `the volcano road's banner says {p and p.id or "nothing"}`)
	end)

	test("island: the airfield has a flat clear runway, a hangar, a plane, a windsock and a seaplane at its jetty", function()
		local A, F = Island.AIRSTRIP, Island.AIRSTRIP_FRAME
		-- The runway is flat mown grass, clear of jungle, palms and cover, and well off the road.
		local stripes = {}
		for u = -A.len / 2 + 4, A.len / 2 - 4, 8 do
			for _, v in { A.v - A.wide / 2 + 2, A.v, A.v + A.wide / 2 - 2 } do
				local x, z = Island.frameWorld(F, u, v)
				local s = Island.sample(x, z)
				assert(math.abs(s.h - A.y) < 0.01, `the runway at {u},{v} is at {s.h}, not {A.y}`)
				assert(s.mat == "Grass" or s.mat == "LeafyGrass", `the runway at {u},{v} is {s.mat}`)
				stripes[s.mat] = true
				assert(not Jungle.clear(x, z, 0), `jungle or cover may grow on the runway at {u},{v}`)
				assert(Island.road(x, z, Island.ROAD_HALF + 20) == nil, `the runway at {u},{v} is by the road`)
			end
		end
		assert(stripes.Grass and stripes.LeafyGrass, "the runway isn't mown in stripes")
		for _, p in Coast.palms() do
			assert(Island.airstrip(p.x, p.z) > 10, `a palm stands on the airfield at {p.x},{p.z}`)
		end
		-- The pieces: everything sane, the hangar with its sign, the bush plane, the windsock, the
		-- tower, the seaplane at the jetty's end, and signs that face the way players come.
		local seen: { [string]: number } = {}
		local strip, jetty
		for _, sp in Sites.spots() do
			local pieces = sp.make()
			sane(sp.kind, pieces)
			for _, p in pieces do
				seen[p.n] = (seen[p.n] or 0) + 1
			end
			if sp.kind == "airstrip" then
				strip = { sp, pieces }
			elseif sp.kind == "seaplane" then
				jetty = { sp, pieces }
			end
		end
		assert(strip and jetty, "the airfield or the seaplane jetty is missing")
		for _, n in { "HangarRoof", "HangarSign", "HangarDoor", "PlaneWing", "PlaneProp", "PlaneWheel", "Sock", "SockPole", "TowerGlass", "RadioMast", "EdgeMarker", "RunwayBar", "FieldSign", "JettyPlank", "JettyPost", "PlaneFloat", "LifeRing", "SeaHutSign" } do
			assert(seen[n], `the airfield has no {n}`)
		end
		assert(seen.HangarRoof >= 10 and seen.EdgeMarker >= 20, "the hangar's roof or the runway's edge markers are too sparse")
		assert(count(strip[2]) >= 250 and count(jetty[2]) >= 120, `the airfield has only {count(strip[2])} and {count(jetty[2])} pieces`)
		-- A sign faces the road (or the jetty's walk) when its front points from the board toward it.
		local function front(sp: any, p: any): (number, number, number, number)
			local c, s = math.cos(sp.yaw), math.sin(sp.yaw)
			local wx, wz = sp.x + p.u * c + p.v * s, sp.z - p.u * s + p.v * c
			local ry = sp.yaw + (p.ry or 0)
			return wx, wz, -math.sin(ry), -math.cos(ry)
		end
		local RF = Island.roadFrame(A.f)
		for _, pair in { strip, jetty } do
			for _, p in pair[2] do
				if p.n == "FieldSign" or p.n == "HangarSign" or p.n == "SeaHutSign" then
					local wx, wz, nx, nz = front(pair[1], p)
					local _, v = Island.frameLocal(RF, wx, wz)
					local _, v2 = Island.frameLocal(RF, wx + nx, wz + nz)
					if p.n == "SeaHutSign" then
						assert(v2 < v, "the seaplane hut's sign faces the sea, not the road")
					else
						assert(v2 > v, `{p.n} faces away from the road`)
					end
				end
			end
		end
		-- The jetty runs from the sand out into water deep enough to float the seaplane.
		local J = Sites.JETTY
		local x0, z0 = Island.frameWorld(F, J.u, J.v0)
		local x1, z1 = Island.frameWorld(F, J.u, J.v1)
		assert(Island.sample(x0, z0).h > Island.WATER, "the jetty doesn't start on land")
		assert(Island.sample(x1, z1).h < Island.WATER - 2, `the jetty's end stands in only {Island.WATER - Island.sample(x1, z1).h} of water`)
		-- A banner and an Explorer's Book page, on the runway and at the jetty.
		local pages = {}
		for _, p in Book.PAGES do
			pages[p.id] = p
		end
		assert(pages["place:airstrip"], "no Explorer's Book page for the airfield")
		local mx, mz = Island.frameWorld(F, 40, A.v)
		for _, c in { { mx, mz }, { Island.frameWorld(F, J.u, (J.v0 + J.v1) / 2) } } do
			local p = Places.at(c[1], c[2])
			assert(p and p.id == "airstrip", `the airfield's banner says {p and p.id or "nothing"}`)
		end
	end)

	test("island: the coconut plantation has neat rows of palms, a farmhouse, a drying shed and a loaded pickup", function()
		local P, F = Island.PLANTATION, Island.PLANTATION_FRAME
		-- Flat ground, a strip of earth under each row, clear of jungle, cover and coast palms.
		for u = -P.field.w / 2 + 5, P.field.w / 2 - 5, 15 do
			for v = P.field.v - P.field.d / 2 + 3, P.field.v + P.field.d / 2 - 3, 7 do
				local x, z = Island.frameWorld(F, u, v)
				local s = Island.sample(x, z)
				assert(math.abs(s.h - P.y) < 0.01, `the field at {u},{v} is at {s.h}`)
				assert(not Jungle.clear(x, z, 0), `jungle or cover may grow in the plantation at {u},{v}`)
				assert(Island.road(x, z, Island.ROAD_HALF + 20) == nil, `the plantation at {u},{v} is by the road`)
			end
		end
		for _, rv in P.rows do
			local x, z = Island.frameWorld(F, 0, rv)
			assert(Island.sample(x, z).mat == "Ground", `no earth under the row at {rv}`)
		end
		for _, p in Coast.palms() do
			assert(Island.plantation(p.x, p.z) > 10, `a coast palm stands in the plantation at {p.x},{p.z}`)
		end
		local seen: { [string]: number } = {}
		local rows = 0
		for _, sp in Sites.spots() do
			if sp.kind == "plantation" or sp.kind == "palmrow" then
				local pieces = sp.make()
				sane(sp.kind, pieces)
				for _, p in pieces do
					seen[p.n] = (seen[p.n] or 0) + 1
				end
				if sp.kind == "palmrow" then
					rows += 1
				end
			end
		end
		assert(rows == #P.rows, `{rows} rows of palms`)
		assert((seen.PalmHeart or 0) >= 40, `only {seen.PalmHeart or 0} palms in the plantation`)
		for _, n in { "HouseWalls", "HouseRoofSlope", "VerandaRail", "HouseDoor", "RainTank", "ShedRoofTin", "RackTray", "CopraHalf", "CopraSack", "TruckCab", "TruckTyre", "TruckCoconut", "CoconutPile", "BarrowTray", "FenceRail", "FarmSign", "LadderRung" } do
			assert(seen[n], `the plantation has no {n}`)
		end
		assert(seen.TruckCoconut >= 15, "the pickup isn't full of coconuts")
		local pages = {}
		for _, p in Book.PAGES do
			pages[p.id] = p
		end
		assert(pages["place:plantation"], "no Explorer's Book page for the plantation")
		for _, c in { { 0, P.field.v }, { 40, P.yard.v } } do
			local x, z = Island.frameWorld(F, c[1], c[2])
			local p = Places.at(x, z)
			assert(p and p.id == "plantation", `the plantation's banner says {p and p.id or "nothing"}`)
		end
	end)

	test("island: Buggy Dunes has big dunes, a smooth flagged loop with jumps, tyre walls, a gate and a grandstand", function()
		local D, F = Island.DUNES, Island.DUNES_FRAME
		local L = D.loop
		-- The dunes rise well over the sand plateau somewhere, and it's all sand, above the sea.
		local tallest = -math.huge
		for u = D.u0 + 10, D.u1 - 10, 6 do
			for v = D.v0 + 10, D.v1 - 25, 6 do
				local x, z = Island.frameWorld(F, u, v)
				local s = Island.sample(x, z)
				assert(s.mat == "Sand", `the dunes at {u},{v} are {s.mat}`)
				assert(s.h > Island.WATER + 1, `the dunes at {u},{v} are under water`)
				assert(not Jungle.clear(x, z, 0), `plants may grow in the dunes at {u},{v}`)
				tallest = math.max(tallest, s.h)
			end
		end
		assert(tallest > D.y + 10, `the tallest dune is only {tallest - D.y} over the plateau`)
		-- The loop is smooth enough to drive: no steep step between points 3 studs apart, except
		-- off the kickers' lips.
		local a = -math.pi / 2
		local last
		while a < 3 * math.pi / 2 do
			local u, v, tu, tv = Island.duneLoopAt(a)
			local x, z = Island.frameWorld(F, u, v)
			local h = Island.sample(x, z).h
			local nearJump = false
			for _, ja in D.jumps do
				local ju, jv = Island.duneLoopAt(ja)
				if math.sqrt((u - ju) ^ 2 + (v - jv) ^ 2) < D.jump.len + 8 then
					nearJump = true
				end
			end
			if last and not nearJump then
				assert(math.abs(h - last) < 2.2, `the loop jumps {h - last} at angle {a}`)
			end
			last = h
			local speed = math.sqrt((L.ru * math.sin(a)) ^ 2 + (L.rv * math.cos(a)) ^ 2)
			a += 3 / speed
		end
		-- Each kicker stands up off the loop.
		for _, ja in D.jumps do
			local u, v, tu, tv = Island.duneLoopAt(ja)
			local x, z = Island.frameWorld(F, u - tu * 1, v - tv * 1)
			local x2, z2 = Island.frameWorld(F, u - tu * (D.jump.len + 6), v - tv * (D.jump.len + 6))
			assert(Island.sample(x, z).h - Island.sample(x2, z2).h > D.jump.h * 0.6, `the kicker at {ja} is flat`)
		end
		-- The way in: no sea wall across the gate.
		for _, sp in Coast.spots() do
			if sp.kind ~= "roadside" then
				continue
			end
			local c, s = math.cos(sp.yaw), math.sin(sp.yaw)
			for _, p in sp.make() do
				if p.n == "StoneWall" then
					local wx, wz = sp.x + p.u * c + p.v * s, sp.z - p.u * s + p.v * c
					assert(not Island.duneGate(wx, wz), "a sea wall stands across Buggy Dunes' gate")
				end
			end
		end
		local seen: { [string]: number } = {}
		for _, sp in Sites.spots() do
			if sp.kind == "dunes" or sp.kind == "duneloop" or sp.kind == "dunegrass" then
				local pieces = sp.make()
				sane(sp.kind, pieces)
				for _, p in pieces do
					seen[p.n] = (seen[p.n] or 0) + 1
				end
			end
		end
		for _, n in { "GateSign", "GateTyre", "StandRiser", "StandBench", "StandCanopy", "StandSign", "Flag", "FlagPole", "Tyre", "JumpCone", "JumpSign", "DuneGrass" } do
			assert(seen[n], `Buggy Dunes has no {n}`)
		end
		assert(seen.Flag >= 30 and seen.Tyre >= 60, `only {seen.Flag} flags and {seen.Tyre} tyres`)
		assert(seen.JumpSign == #D.jumps, "a jump has no sign")
		local pages = {}
		for _, p in Book.PAGES do
			pages[p.id] = p
		end
		assert(pages["place:buggydunes"], "no Explorer's Book page for Buggy Dunes")
		local x, z = Island.frameWorld(F, 0, L.v)
		local p = Places.at(x, z)
		assert(p and p.id == "buggydunes", `the dunes' banner says {p and p.id or "nothing"}`)
	end)

	test("island: the mangroves stand on their roots in shallow water, a railed boardwalk winding through", function()
		local M, F = Island.MANGROVE, Island.MANGROVE_FRAME
		-- Mud flats under shallow water, a few banks breaking the surface.
		local wet, banks = 0, 0
		for u = M.u0 + 10, M.u1 - 10, 8 do
			for v = M.v0 + 12, M.v1 - 20, 8 do
				local x, z = Island.frameWorld(F, u, v)
				local s = Island.sample(x, z)
				assert(s.h > Island.WATER - 3.5, `the mangroves at {u},{v} are {Island.WATER - s.h} deep`)
				assert(not Jungle.clear(x, z, 0), `other plants may grow in the mangroves at {u},{v}`)
				if s.h < Island.WATER then
					wet += 1
					assert(s.mat == "Mud", `the flats at {u},{v} are {s.mat}`)
				else
					banks += 1
				end
			end
		end
		assert(wet > banks * 3 and banks > 0, `{wet} wet and {banks} dry points in the mangroves`)
		local trees, roots, crowns = 0, 0, 0
		local seen: { [string]: number } = {}
		for _, sp in Sites.spots() do
			if sp.kind == "mangroves" or sp.kind == "mangrovewalk" then
				local pieces = sp.make()
				sane(sp.kind, pieces)
				for _, p in pieces do
					seen[p.n] = (seen[p.n] or 0) + 1
				end
			end
		end
		trees = (seen.MangroveTrunk or 0) / 2
		roots, crowns = seen.MangroveRoot or 0, seen.MangroveLeaves or 0
		assert(trees >= 25, `only {trees} mangroves`)
		assert(roots >= trees * 12 and crowns >= trees * 4, "the mangroves are missing roots or leaves")
		for _, n in { "WalkPlank", "WalkPost", "WalkRail", "WalkPlatform", "WalkSign", "InfoBoard", "CanoeHull", "HeronBody" } do
			assert(seen[n], `the mangroves have no {n}`)
		end
		-- No tree stands on the boardwalk; the boardwalk's deck stays above the water all the way.
		for k = 0, 40 do
			local i = 1 + math.floor(k / 41 * (#M.walk - 1))
			local a, b = M.walk[i], M.walk[i + 1]
			local t = (k / 41 * (#M.walk - 1)) % 1
			local u, v = a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t
			local x, z = Island.frameWorld(F, u, v)
			assert(Island.sample(x, z).h < M.deck - 0.05, `the ground at the boardwalk's {k} pokes through its deck`)
		end
		local pages = {}
		for _, p in Book.PAGES do
			pages[p.id] = p
		end
		assert(pages["place:mangroves"], "no Explorer's Book page for the mangroves")
		local x, z = Island.frameWorld(F, M.walk[3][1], M.walk[3][2])
		local p = Places.at(x, z)
		assert(p and p.id == "mangroves", `the mangroves' banner says {p and p.id or "nothing"}`)
	end)

	test("island: the coral reef lies under clear water, the old wreck aground on it with her bow out", function()
		local R, F = Island.REEF, Island.REEF_FRAME
		-- The reef's floor stays under water deep enough for its corals; there are knolls of rock.
		local rock = 0
		for u = R.u0 + 10, R.u1 - 10, 8 do
			for v = R.v0 + 8, R.v1 - 8, 8 do
				local x, z = Island.frameWorld(F, u, v)
				local s = Island.sample(x, z)
				assert(s.h <= Island.WATER - 3.5 and s.h > Island.WATER - 8, `the reef at {u},{v} is at {s.h}`)
				if s.mat == "Rock" then
					rock += 1
				end
			end
		end
		assert(rock > 10, `only {rock} knolls of reef rock`)
		local seen: { [string]: number } = {}
		local wreckTop, wreckLow = -math.huge, math.huge
		for _, sp in Sites.spots() do
			if sp.kind == "reef" or sp.kind == "wreck" or sp.kind == "buoys" then
				local pieces = sp.make()
				sane(sp.kind, pieces)
				for _, p in pieces do
					seen[p.n] = (seen[p.n] or 0) + 1
					-- Every coral is under the water.
					if sp.kind == "reef" then
						assert(p.y + p.h / 2 < Island.WATER, `a {p.n} pokes out of the water at {p.y}`)
					end
					if p.n == "HullPlank" or p.n == "Gunwale" then
						wreckTop, wreckLow = math.max(wreckTop, p.y), math.min(wreckLow, p.y)
					end
				end
			end
		end
		assert((seen.CoralRock or 0) >= 40, `only {seen.CoralRock or 0} coral clusters`)
		for _, n in { "Staghorn", "BrainCoral", "TableCoral", "SeaFan", "Anemone", "HullPlank", "HullRib", "Keel", "Gunwale", "DeckPlanks", "Mast", "MastBroken", "Bowsprit", "Sail", "WreckName", "AnchorShank", "Buoy", "BuoyRope" } do
			assert(seen[n], `the reef has no {n}`)
		end
		-- The bow stands out of the water, the stern down in it.
		assert(wreckTop > Island.WATER + 2 and wreckLow < Island.WATER - 4, `the wreck runs from {wreckLow} to {wreckTop}`)
		-- The buoys float at the surface.
		local pages = {}
		for _, p in Book.PAGES do
			pages[p.id] = p
		end
		assert(pages["place:coralreef"], "no Explorer's Book page for the reef")
		local x, z = Island.frameWorld(F, R.wreck.u, R.wreck.v)
		local p = Places.at(x, z)
		assert(p and p.id == "coralreef", `the reef's banner says {p and p.id or "nothing"}`)
	end)

	test("island: Port Sol's lighthouse stands tall over the harbour, its door and windows at player size", function()
		local lantern, base, door, window
		for _, sp in Town.spots("summer") do
			local pieces = sp.pieces or (sp.make and sp.make()) or {}
			for _, p in pieces do
				if p.n == "Lantern" and p.lamp then
					lantern = p
				elseif p.n == "LighthouseBase" then
					base = p
				elseif p.n == "LighthouseDoor" then
					door = p
				elseif p.n == "LighthouseWindow" then
					window = p
				end
			end
		end
		assert(lantern and base and door and window, "Port Sol's lighthouse is missing")
		local foot = base.y - base.w / 2 -- (the base is a standing cylinder: its height is w)
		assert(lantern.y - foot > 85, `Port Sol's light is only {lantern.y - foot} studs up`)
		assert(math.abs(door.h - 8) < 0.01 and window.h < 3, "the lighthouse's door and windows aren't player size")
	end)

	test("island: the Coast Road's traffic keeps its lanes, its gaps and moving, for a quarter of an hour", function()
		local L = Traffic.LENGTH
		for _, phone in { false, true } do
			local cars = Traffic.fleet(phone, 5)
			assert(#cars >= (if phone then 8 else 14), `only {#cars} vehicles`)
			local kinds = {}
			for _, c in cars do
				kinds[c.kind.kind] = true
			end
			for _, k in { "car", "tuktuk", "bus", "scooter" } do
				assert(kinds[k], `no {k} in the {if phone then "phone" else "full"} fleet`)
			end
			local dt = 1 / 30
			local went = {}
			local passes = 0
			local passing = {}
			local blocks = {}
			for step = 1, 30 * 900 do
				-- Now and then a player stands on the road in front of someone (where it's clear).
				if step % (30 * 40) == 0 then
					local c = cars[(step // (30 * 40)) % #cars + 1]
					local bs = (c.s + c.dir * 200) % L
					local free = true
					for _, o in cars do
						local d = Traffic.ahead(o.s, bs, o.dir)
						if (d < 90 and math.abs(o.lat - c.lat) < 8) or math.min(d, L - d) < 20 then
							free = false
						end
					end
					blocks = if free then { { s = bs, lat = c.lat, half = 4 } } else {}
				elseif step % (30 * 40) == 30 * 25 then
					blocks = {}
				end
				local before = {}
				for i, c in cars do
					before[i] = c.s
				end
				Traffic.step(cars, blocks, dt)
				for i, a in cars do
					went[i] = (went[i] or 0) + math.min(Traffic.ahead(before[i], a.s, a.dir), 50)
					if a.pass and not passing[i] then
						passes += 1
					end
					passing[i] = a.pass ~= nil
					assert(math.abs(a.lat) <= Island.ROAD_HALF - 2.5, `a {a.kind.kind} is off the asphalt ({a.lat})`)
					assert(a.v >= 0 and a.v <= a.cruise + 7, `a {a.kind.kind} is doing {a.v}`)
					for j, b in cars do
						if i < j and math.abs(a.lat - b.lat) < 3 then
							local d = Traffic.ahead(a.s, b.s, 1)
							d = math.min(d, L - d)
							assert(d - a.half - b.half > 0, `a {a.kind.kind} and a {b.kind.kind} ran into each other after {step // 30} s`)
						end
					end
					for _, b in blocks do
						if math.abs(a.lat - b.lat) < 3.5 then
							local d = Traffic.ahead(a.s, b.s, 1)
							assert(math.min(d, L - d) - a.half - b.half > 0, `a {a.kind.kind} drove into a player on the road`)
						end
					end
				end
			end
			for i, c in cars do
				assert(went[i] > L / 2, `a {c.kind.kind} only went {math.floor(went[i])} studs in 15 minutes`)
			end
			assert(passes > 5, `only {passes} passes in 15 minutes`)
		end
	end)

	test("island: the traffic stops for a player on the road, then swings round them", function()
		local cars = Traffic.fleet(true, 3)
		local c = cars[1]
		-- (Just this one, at its cruise, a player 120 studs ahead in its lane.)
		local solo = { c }
		c.v = c.cruise
		local b = { s = (c.s + c.dir * 120) % Traffic.LENGTH, lat = c.lat, half = 2.5 }
		local stopped, round = false, false
		for _ = 1, 30 * 20 do
			Traffic.step(solo, { b }, 1 / 30)
			local gap = Traffic.ahead(c.s, b.s, c.dir)
			if gap < Traffic.LENGTH / 2 and math.abs(c.lat - b.lat) < 3.5 then
				assert(gap - c.half - b.half > 1, "it drove into the player")
			end
			if c.v < 0.5 and not c.round then
				stopped = true
			end
			if c.round then
				round = true
			end
		end
		assert(stopped and round, `stopped {stopped}, went round {round}`)
		assert(Traffic.ahead(b.s, c.s, c.dir) < Traffic.LENGTH / 2, "it never got past the player")
		assert(math.abs(c.lat - Traffic.laneOf(c.dir)) < 0.01, "it didn't pull back into its own lane")
	end)

	test("island: the tuk-tuks and the Port Sol bus are detailed, whole vehicles with wheels on the road", function()
		for _, k in Traffic.FLEET do
			local pieces = Traffic.pieces(k, k.colors[1])
			if not pieces then
				continue
			end
			sane(k.kind, pieces)
			local n = count(pieces)
			assert(n >= (if k.kind == "bus" then 70 else 50), `the {k.kind} has only {n} pieces`)
			-- Its tyres touch the road (y = 0) and nothing is under it.
			local tyres = 0
			for _, p in pieces do
				local r = math.max(p.h, p.d) / 2
				local lo = p.y - (if p.s == "Cylinder" and not p.rz and not p.ry then r else p.h / 2)
				assert(lo > -0.05, `the {k.kind}'s {p.n} is under the road`)
				if string.match(p.n, "Tyre$") and not string.match(p.n, "Spare") then
					tyres += 1
					assert(math.abs(p.y - r) < 0.01, `the {k.kind}'s {p.n} isn't on the road`)
				end
			end
			assert(tyres == (if k.kind == "tuktuk" then 3 else 4), `the {k.kind} has {tyres} wheels`)
			-- One whole vehicle: every piece touches the rest (boxes about each, a little slack).
			local function boxOf(p)
				local r = math.sqrt(p.w * p.w + p.h * p.h + p.d * p.d) / 2
				local turned = (p.ry and p.ry ~= 0) or (p.rx and p.rx ~= 0) or (p.rz and p.rz ~= 0)
				local hw, hh, hd = p.w / 2, p.h / 2, p.d / 2
				if turned then
					hw, hh, hd = r, r, r
				end
				return { p.u - hw, p.y - hh, p.v - hd, p.u + hw, p.y + hh, p.v + hd }
			end
			local boxes = {}
			for _, p in pieces do
				table.insert(boxes, boxOf(p))
			end
			local seen, stack = { [1] = true }, { 1 }
			while #stack > 0 do
				local a = boxes[table.remove(stack)]
				for j, b in boxes do
					if not seen[j] and a[1] <= b[4] + 0.06 and b[1] <= a[4] + 0.06 and a[2] <= b[5] + 0.06 and b[2] <= a[5] + 0.06 and a[3] <= b[6] + 0.06 and b[3] <= a[6] + 0.06 then
						seen[j] = true
						table.insert(stack, j)
					end
				end
			end
			for j, p in pieces do
				assert(seen[j], `the {k.kind}'s {p.n} is floating loose`)
			end
			assert(Traffic.SEATS[k.kind], `the {k.kind} has no driver's seat`)
		end
	end)
	-- The island's people and animals (shared/IslandFolk, drawn by client/IslandLife).
	test("island: people are where they belong (beaches, sidewalks, the pier, the sea) and clear of things", function()
		local people = Folk.people()
		local kinds = {}
		for _, o in people do
			kinds[o.kind] = (kinds[o.kind] or 0) + 1
		end
		assert(#people >= 50, `only {#people} people on the island`)
		for _, k in { "walk", "stand", "towel", "swim", "surf" } do
			assert((kinds[k] or 0) >= 4, `only {kinds[k] or 0} {k} people`)
		end
		local W = Island.WATER
		for i, o in people do
			if o.kind == "towel" then
				local g = Island.sample(o.x, o.z).h
				assert(g > W + 0.3, `sunbather {i} lies in the sea`)
				assert(math.abs(o.y - g) < 0.6, `sunbather {i}'s towel is {o.y - g} studs off the sand`)
				assert(Folk.clear(o.x, o.z, o.y, 2.5), `sunbather {i}'s towel is in something`)
			elseif o.kind == "stand" then
				assert(Folk.clear(o.x, o.z, o.y, 0.8), `angler {i} stands in something`)
			elseif o.kind == "walk" then
				for j, q in o.path :: any do
					assert(Folk.clear(q[1], q[3], q[2], 0.8), `walker {i}'s way goes through something at point {j}`)
				end
			elseif o.kind == "swim" or o.kind == "surf" then
				for j, q in o.path :: any do
					local g = Island.sample(q[1], q[3]).h
					-- (A surfer rides in as far as knee deep.)
					assert(g < W - (if o.kind == "surf" then 0.8 else 1.2), `{o.kind} {i} has only {W - g} studs of water at point {j}`)
				end
			end
		end
		-- Walking, every step of the way stays on something to stand on (at its height).
		for i, o in people do
			if o.kind == "walk" then
				for t = 0, 120, 3 do
					local x, y, z = Folk.at(o, t)
					assert(y > W, `walker {i} is under the sea`)
					assert(x == x and z == z, `walker {i} has no position`)
				end
			end
		end
	end)

	test("island: animals are where they live: birds in the air, fish under the sea, crabs on the sand", function()
		local W = Island.WATER
		local animals = Folk.animals()
		local looks = {}
		for _, a in animals do
			looks[a.look] = (looks[a.look] or 0) + 1
		end
		for _, l in { "gull", "pelican", "parrot", "toucan", "crab", "turtle", "dolphin", "whale" } do
			assert((looks[l] or 0) >= 1, `no {l}s on the island`)
		end
		assert((looks.crab or 0) >= 10, "too few crabs")
		assert((looks.turtle or 0) >= 3, "fewer than 3 turtles at Turtle Beach")
		for i, a in animals do
			for t = 0, 60, 1.5 do
				local x, y, z, _, _, _, _, under = Folk.pose(a, t, 1)
				local g = Island.sample(x, z).h
				if a.kind == "bird" then
					assert(y > math.max(g, W) + 10, `{a.look} {i} flies {y - math.max(g, W)} studs over the ground`)
				elseif a.kind == "fish" then
					assert(y < W - 0.8 and y > g + 0.5, `{a.look} {i} is out of the water (or in the sea floor)`)
				elseif a.kind == "crab" or a.kind == "turtle" then
					assert(g > W - 0.6, `{a.look} {i} walks into the sea`)
					assert(math.abs(y - g) < 0.8, `{a.look} {i} is {y - g} studs off the sand`)
				elseif (a.kind == "dolphin" or a.kind == "whale") and not under then
					assert(g < W - 4, `{a.look} {i} leaps in water only {W - g} deep`)
				end
			end
		end
	end)

	test("island: the animals, towels, boards and rods are detailed and in one piece", function()
		local MIN = { gull = 9, pelican = 10, parrot = 10, toucan = 9, crab = 8, turtle = 12, dolphin = 5, whale = 3, fishblue = 5, fishyellow = 5, fishstripe = 5 }
		local function whole(name, pieces)
			local boxes = {}
			for _, p in pieces do
				local r = math.sqrt(p.w * p.w + p.h * p.h + p.d * p.d) / 2
				local turned = (p.ry and p.ry ~= 0) or (p.rx and p.rx ~= 0) or (p.rz and p.rz ~= 0) or p.s == "Truss"
				local hw, hh, hd = p.w / 2, p.h / 2, p.d / 2
				if turned or p.len then
					hw, hh, hd = r, r, r
				end
				table.insert(boxes, { p.u - hw, p.y - hh, p.v - hd, p.u + hw, p.y + hh, p.v + hd })
			end
			local seen, stack = { [1] = true }, { 1 }
			while #stack > 0 do
				local a = boxes[table.remove(stack)]
				for j, b in boxes do
					if not seen[j] and a[1] <= b[4] + 0.08 and b[1] <= a[4] + 0.08 and a[2] <= b[5] + 0.08 and b[2] <= a[5] + 0.08 and a[3] <= b[6] + 0.08 and b[3] <= a[6] + 0.08 then
						seen[j] = true
						table.insert(stack, j)
					end
				end
			end
			for j, p in pieces do
				assert(seen[j], `the {name}'s {p.n} is floating loose`)
			end
		end
		for look, min in MIN do
			local pieces = Folk.pieces(look)
			sane(look, pieces)
			assert(#pieces >= min, `the {look} has only {#pieces} pieces`)
			whole(look, pieces)
			local flaps = 0
			for _, p in pieces do
				if p.bone ~= "body" then
					flaps += 1
				end
			end
			if look ~= "whale" and not string.match(look, "^fish") then
				assert(flaps >= 1, `the {look} has nothing that moves`)
			end
		end
		for _, set in { { "towel", Folk.towel("#ef5350") }, { "surfboard", Folk.board(1) }, { "fishing rod", Folk.rod(9) } } do
			sane(set[1], set[2])
			whole(set[1], set[2])
		end
	end)
	test("island: foam runs up every sandy beach on the sand, the lighthouses' beams turn in their lanterns, smoke rises from the crater", function()
		local W = Island.WATER
		local patches = Sea.patches()
		assert(#patches >= 150, `only {#patches} foam patches`)
		local beaches = {}
		for _, p in patches do
			beaches[p.beach] = true
		end
		for _, b in { "palmbeach", "turtlebeach", "coralsands", "surfpoint" } do
			assert(beaches[b], `no foam on {b}`)
		end
		for i, p in patches do
			-- At the water's edge: sea out from it, sand in from it.
			local wet = Island.sample(p.x + p.sx * 6, p.z + p.sz * 6).h
			local dry = Island.sample(p.x - p.sx * 4, p.z - p.sz * 4).h
			assert(wet < W + 0.05, `foam patch {i} isn't at the sea`)
			assert(dry > W - 0.3, `foam patch {i} isn't against the beach`)
			-- Over the sand (never under it) and close over it, all the way up its run and back.
			for t = 0, Sea.PERIOD, 0.25 do
				local up, clear, out, outClear = Sea.foam(p, t)
				assert(clear >= 0 and clear <= 1 and outClear >= 0 and outClear <= 1, "foam see-through-ness out of range")
				assert(up <= Sea.RUN and out > 0, "foam runs too far")
				local x, z = p.x - p.sx * up, p.z - p.sz * up
				local g = math.max(W, Island.sample(x, z).h)
				local y = Sea.foamY(p, up)
				assert(y > g - 0.1, `foam patch {i} sinks {g - y} studs into the sand {up} studs up`)
				assert(y < g + 0.9, `foam patch {i} floats {y - g} studs over the sand {up} studs up`)
			end
		end
		local lanterns = Sea.lanterns()
		assert(#lanterns == 2, `{#lanterns} lighthouse lanterns (Port Sol's and Lighthouse Point's)`)
		for _, l in lanterns do
			assert(l[2] > 60, "a lighthouse beam turns from too low")
		end
		local x, y, z = Sea.plume()
		local V = Island.VOLCANO
		assert(math.abs(x - V.x) < 1 and math.abs(z - V.z) < 1, "the smoke isn't over the crater")
		assert(y < V.h - 10 and y > Island.sample(V.x, V.z).h, "the smoke doesn't rise out of the crater's floor")
		local lip = Sea.lip()
		sane("wave", lip)
		assert(#lip >= 12, "the surfers' wave is too plain")
		for _, p in lip do
			assert(p.s ~= "Block" and p.s ~= "Wedge", `the wave's {p.n} has hard edges`)
		end
		end)

	test("island rentals: the stand on Port Sol's sidewalk, three rides, the tuk-tuk drivable", function()
		local Rentals = require("../src/shared/IslandRentals")
		assert(#Rentals.RIDES == 3, "three rides")
		for _, r in Rentals.RIDES do
			assert(Rentals.get(r.id) == r, `ride {r.id} not found by its id`)
			assert(string.match(r.color, "^#%x%x%x%x%x%x$"), `ride {r.id} colour`)
		end
		local x, y, z = Rentals.stand()
		assert(Rentals.near(x, z), "the stand isn't near itself")
		assert(Rentals.onIsland(x, z), "the stand isn't on the island")
		-- On the sidewalk, clear of the road.
		assert(Rentals.STAND_N - 4 > Island.ROAD_HALF and Rentals.STAND_N + 4 < 25.5, "the stand isn't on the sidewalk")
		assert(math.abs(y - Island.sample(x, z).h) < 3, "the stand floats or sinks")
		local sx, _, sz = Rentals.spawn()
		assert(Rentals.near(sx, sz) or (sx - x) ^ 2 + (sz - z) ^ 2 < 60 ^ 2, "rides appear far from the stand")
		local tuk = Rentals.tuktukPieces("#ff5c8a")
		assert(#tuk >= 40, `the tuk-tuk is too plain ({#tuk} pieces)`)
		for _, p in tuk do
			assert(SHAPES[p.s] and p.w > 0 and p.h > 0 and p.d > 0, `tuk-tuk piece {p.n}`)
		end
		local tyres = 0
		for _, p in tuk do
			if p.n == "1" or p.n == "2" or p.n == "3" then
				tyres += 1
			end
		end
		assert(tyres == 3, `the tuk-tuk has {tyres} named wheels`)
		local Cat = { WHEELS = {}, CABINS = {} }
		Rentals.register(Cat)
		-- (Its seat needs Roblox's Vector3: only its wheels here.)
		assert(Cat.WHEELS.tuktuk and #Cat.WHEELS.tuktuk == 3, "the tuk-tuk's wheels aren't registered")
		assert(Rentals.TUK_CABIN.hip and Rentals.TUK_CABIN.wheel, "the tuk-tuk has no seat")
		local stand = Rentals.standPieces()
		sane("rental stand", stand)
		assert(#stand >= 30, `the rental stand is too plain ({#stand} pieces)`)
		local signed = false
		for _, p in stand do
			if p.text then
				signed = true
				assert(p.font, "a stand sign in the default font")
			end
		end
		assert(signed, "the stand has no sign")
	end)

	test("island races: routes, checkpoints, medal times, prizes and the server's clock", function()
		local Races = require("../src/shared/IslandRaces")
		local Server = require("../src/server/IslandRaces")
		assert(#Races.LIST == 3, "three races")
		assert(Races.FIRST_GOLD == 10000, "first Gold pays Kegan's 10,000")
		assert(Races.ALL_GOLD.coins == 50000 and Races.ALL_GOLD.car == "dunerunner" and Races.ALL_GOLD.title == "Island Racer", "all-Gold prize isn't Kegan's")
		for _, race in Races.LIST do
			local t = race.times
			assert(t.gold < t.silver and t.silver < t.bronze, `{race.id}: medal times out of order`)
			assert(Races.medal(race, t.gold - 0.01) == "gold" and Races.medal(race, t.silver) == "silver" and Races.medal(race, t.bronze + 0.01) == nil, `{race.id}: medal()`)
			local path = Races.path(race)
			assert(#path > 20, `{race.id}: path too short`)
			local cps = Races.checkpoints(race)
			assert(#cps >= 8, `{race.id}: only {#cps} checkpoints`)
			-- No checkpoint further than STEP from the last along the route (none can be skipped
			-- by a long cut), and none closer together than a car length.
			local prev = path[1]
			for i, c in cps do
				local d = math.sqrt((c[1] - prev[1]) ^ 2 + (c[3] - prev[3]) ^ 2)
				assert(d < Races.STEP + 20, `{race.id}: checkpoint {i} {d} studs from the last`)
				assert(d > 10, `{race.id}: checkpoint {i} on top of the last`)
				prev = c
			end
			-- The route is real ground: every point over the island's ground (no sea, no air).
			for i = 1, #path, 7 do
				local p = path[i]
				assert(math.abs(p[2] - Island.sample(p[1], p[3]).h) < 6 or race.id == "dunes", `{race.id}: point {i} off the ground`)
			end
			-- The car starts behind the line, facing along it.
			local sx, _, sz, dx, dz = Races.startSpot(race)
			local ax, _, az = Races.arch(race)
			local ahead = (ax - sx) * dx + (az - sz) * dz
			assert(ahead > 8 and ahead < 30, `{race.id}: car starts {ahead} studs behind the line`)
			-- Gold can be had: no faster than the route at the fastest any car goes.
			assert(Races.length(race) / t.gold < Server.FASTEST * 0.6, `{race.id}: Gold is out of reach`)
		end

		-- A whole run on the server's clock: drive the route at 60 studs a second, a look every 0.1 s.
		local race = Races.get("coast")
		local self = Server.new()
		local sx, _, sz = Races.startSpot(race)
		local e = self:begin(7, "coast", 0, sx, sz)
		assert(e.op == "count" and e.goAt == Races.COUNT, "countdown")
		assert(self:racing(7), "not racing after begin")
		-- Creeping off the line before GO is a false start.
		local early = Server.new()
		early:begin(8, "coast", 0, sx, sz)
		local out = early:step({ [8] = { x = sx + 20, z = sz, driving = true } }, 1)
		assert(out[8] and out[8][1].why == "false", "no false start")
		local path = Races.path(race)
		local now = Races.COUNT
		local cpSeen, done = 0, nil
		local speed = 60
		local i, carry = 1, 0
		local x, z = sx, sz
		while not done and now < 400 do
			now += 0.1
			-- Move speed * 0.1 along the path.
			local left = speed * 0.1 + carry
			while i < #path do
				local a, b = path[i], path[i + 1]
				local seg = math.sqrt((b[1] - a[1]) ^ 2 + (b[3] - a[3]) ^ 2)
				if left < seg then
					x, z = a[1] + (b[1] - a[1]) * left / seg, a[3] + (b[3] - a[3]) * left / seg
					break
				end
				left -= seg
				i += 1
				x, z = path[i][1], path[i][3]
			end
			carry = left
			if i >= #path then
				x, z = path[#path][1] + path[#path][4] * 10, path[#path][3] + path[#path][5] * 10
			end
			local evs, fin = self:step({ [7] = { x = x, z = z, driving = true } }, now)
			for _, ev in evs[7] or {} do
				assert(ev.op == "cp", `run ended early: {ev.op} {tostring(ev.why)}`)
				cpSeen += 1
			end
			if #fin > 0 then
				done = fin[1]
			end
		end
		assert(done, "never finished")
		assert(cpSeen == #Races.checkpoints(race) - 1, `{cpSeen} checkpoints passed of {#Races.checkpoints(race) - 1}`)
		local secs = done[3] / 1000
		local want = Races.length(race) / speed
		assert(math.abs(secs - want) < 1.5, `finish time {secs} s, the drive took {want} s`)
		assert(not self:racing(7), "still racing after the finish")
		-- Wandering off: called off once no checkpoint comes for LOST seconds.
		local lost = Server.new()
		lost:begin(9, "coast", 0, sx, sz)
		local gone = nil
		for k = 1, (Races.LOST + 5) * 10 do
			local ev = lost:step({ [9] = { x = sx - 0.5 * k / 10, z = sz, driving = true } }, Races.COUNT + k / 10)
			if ev[9] then
				gone = ev[9][1].why
				break
			end
		end
		assert(gone == "lost", `wandering off: {tostring(gone)}`)
		-- Getting out of the car ends it.
		local out2 = Server.new()
		out2:begin(10, "coast", 0, sx, sz)
		local ev2 = out2:step({ [10] = { x = sx, z = sz, driving = false } }, 4)
		assert(ev2[10] and ev2[10][1].why == "car", "leaving the car didn't end the run")

		-- The prizes: first Gold once, all three Gold once, best times only get better.
		local st = {}
		local function apply(marks)
			for _, m in marks do
				st[m[1]] = math.max(st[m[1]] or -math.huge, m[2])
			end
		end
		local r1, m1 = Server.result(st, "coast", 45000)
		assert(r1.medal == "silver" and r1.first and not r1.firstGold, "a silver first run")
		apply(m1)
		local r2, m2 = Server.result(st, "coast", 37000)
		assert(r2.medal == "gold" and r2.firstGold and r2.pb and not r2.allGold, "first gold")
		apply(m2)
		local r3, m3 = Server.result(st, "coast", 36000)
		assert(r3.firstGold == false and r3.pb, "gold twice paid twice")
		apply(m3)
		local r4, m4 = Server.result(st, "coast", 50000)
		assert(not r4.pb and r4.best == 36000, "a slower run spoiled the best")
		apply(m4)
		apply(select(2, Server.result(st, "ember", 46000)))
		local r5, m5 = Server.result(st, "dunes", 22000)
		assert(r5.allGold and r5.firstGold, "gold on all three not given")
		apply(m5)
		local r6 = Server.result(st, "dunes", 21000)
		assert(not r6.allGold and not r6.firstGold, "all-gold prize given twice")
		-- Every key survives server/SideQuests' save (it keeps "name.part" keys only).
		for k in st do
			assert(string.match(k, "^[%w_]+%.[%w_]+$") and #k <= 40, `save key {k} would be dropped`)
		end
		assert(string.match(Races.CAR_KEY, "^[%w_]+%.[%w_]+$"), "car key would be dropped")
		-- What the screen reads back.
		local medals = Races.decode(Server.medals(st))
		assert(medals.coast.rank == 3 and medals.coast.best == 36000 and medals.dunes.best == 22000, "IslandMedals round trip")
		assert(Races.decode(nil).ember.rank == 0, "no medals decode")
		assert(Races.clock(38210) == "0:38.21" and Races.clock(61000) == "1:01.00", "clock format")

		-- The arches and boards are detailed, signed in the game's font and stand on the ground.
		local spots = Races.spots()
		local arches, boards = 0, 0
		for _, sp in spots do
			local pieces = sp.make()
			sane(sp.kind, pieces)
			if sp.kind == "racearch" then
				arches += 1
				assert(#pieces >= 40, `a start arch is too plain ({#pieces} pieces)`)
			else
				boards += 1
				assert(#pieces >= 12, `a board is too plain ({#pieces} pieces)`)
			end
			for _, p in pieces do
				if p.text then
					assert(p.font, `{sp.kind}: a sign in the default font`)
				end
			end
		end
		assert(arches == 4 and boards == 3, `{arches} arches and {boards} boards`)
	end)

	test("island quests: Coconut Run, Lost Board and Turtle Night, givers in Port Sol, spots on the island, the usual pay", function()
		local Quests = require("../src/shared/SideQuests")
		local QServer = require("../src/server/SideQuests")
		local IQ = require("../src/shared/IslandQuests")
		local QuestProps = require("../src/shared/QuestProps")
		local groups = QuestProps.build("summer")
		local function onIsland(id, x, y, z, deck)
			assert(Island.inBox(x, z), `{id}: off the island at {x}, {z}`)
			assert(QServer.watched(x, z), `{id}: the server doesn't watch {x}, {z}`)
			local g = Island.sample(x, z).h
			if not deck then
				assert(math.abs(g - y) < 1.2, `{id}: {y} isn't on the ground ({g})`)
			end
			-- (Nowhere deeper than wading: Turtle Night's shallows are ankle deep.)
			assert(g > Island.WATER - 1.6, `{id}: under water ({g})`)
		end
		for _, id in { "coconuts", "surfboard", "turtles" } do
			local q = Quests.byId[id]
			assert(q and not q.secret and not q.pay and not q.prize, `{id}: an everyday quest on the usual pay`)
			local g = q.giver
			assert(g and g.island and g.thanks and #g.say < 160, `{id}: giver`)
			-- On Port Sol's sidewalk, in front of its shops, clear of lamps, benches and planters.
			assert(math.abs(g.y - Town.FLOOR) < 0.01, `{id}: the giver's not on the sidewalk`)
			assert(Folk.clear(g.x, g.z, g.y, 1.5), `{id}: the giver stands in something`)
			local d = Island.road(g.x, g.z, 40)
			d = d and math.abs(d)
			assert(d and d > Island.ROAD_HALF + 1 and d < Island.ROAD_HALF + 10, `{id}: not on the sidewalk ({d})`)
			assert(Quests.LOOKS[id] and Quests.LOOKS[id].shorts, `{id}: no summer look`)
			for k, st in q.steps do
				onIsland(`{id} {k}`, st.x, st.y, st.z, id == "surfboard" and k == 2)
				assert(#st.text > 20 and #st.text < 170, `{id} {k}: its words`)
				assert(not string.find(st.text, "·"), `{id} {k}: a dot`)
			end
			local drawn = false
			for _, gr in groups do
				if gr.id == `giver:{id}` then
					drawn = gr.folk ~= nil
				end
			end
			assert(drawn, `{id}: the giver isn't drawn`)
		end
		-- Coconut Run: the crate in the plantation's yard, then a timed run back to the bar.
		local c = Quests.byId.coconuts
		assert(Island.plantation(c.steps[1].x, c.steps[1].z) < -3, "the pick-up isn't in the plantation's yard")
		local t = c.steps[2].timed
		assert(t and t >= 25 and t <= 60 and c.steps[2].needs == "Leg:coconuts" and c.stay, `the run's {t} s`)
		local gx, gz = c.giver.x - c.steps[2].x, c.giver.z - c.steps[2].z
		assert(math.sqrt(gx * gx + gz * gz) < 14, "the bar's drop isn't by Mama Mango")
		-- Lost Board: each clue's person stands clear where the step is; the board on open sand.
		local B = IQ.board()
		for _, w in { { "lani", B.lani }, { "bo", B.bo }, { "iris", B.iris } } do
			assert(Folk.clear(w[2].x, w[2].z, w[2].y, 1.2), `{w[1]} stands in something`)
			local found = false
			for _, gr in groups do
				if gr.id == `islandFolk:{w[1]}` then
					found = gr.folk ~= nil and gr.name ~= nil
				end
			end
			assert(found, `{w[1]} isn't drawn`)
		end
		do
			-- (On the boards, clear of the mooring posts: play-test, he stood on one.)
			local bu, bv = Spots.toLocal(Spots.frame("snapperbay"), B.bo.x, B.bo.z)
			assert(math.abs(bu) < 2.2, `Bo's at u {bu}, off the jetty's boards`)
			for _, post in { { 3.6, 158 }, { 3.6, 165 }, { -3.6, 168 } } do
				assert((bu - post[1]) ^ 2 + (bv - post[2]) ^ 2 > 2.5 ^ 2, "Bo's on a mooring post")
			end
		end
		assert(Spots.inside("snapperbay", B.bo.x, B.bo.z) and math.abs(B.bo.y - (Island.WATER + 3.3)) < 0.01, "Bo's not on the jetty")
		local bd = Quests.byId.surfboard.steps[4]
		assert(bd.hidden and Island.sample(bd.x, bd.z).h > Island.WATER + 0.3 and Folk.clear(bd.x, bd.z, bd.y, 2), "the board's not on open sand")
		-- Turtle Night: after dark and on foot only; nest, shallows, three times, then back to Tali.
		local q = Quests.byId.turtles
		local p = {}
		local function at(st, flags)
			for _, ch in Quests.move(p, st.x, st.z, st.y, flags) do
				p[ch.id] = ch.step
			end
		end
		at(q.giver, {})
		assert(p.turtles == 1, "Tali didn't start it")
		at(q.steps[1], { Night = true, Driving = true })
		assert(p.turtles == 1, "moved on in a car")
		at(q.steps[1], { NightWalk = false })
		assert(p.turtles == 1, "moved on by day")
		for k = 1, 6 do
			at(q.steps[k], { NightWalk = true })
			assert(p.turtles == k + 1, `step {k}`)
			if k % 2 == 0 then
				-- (The shallows below the nest, seaward of it.)
				local n = q.steps[k - 1]
				assert(Island.sample(q.steps[k].x, q.steps[k].z).h < Island.WATER - 0.6, `shallows {k}: not in the water`)
				local d = math.sqrt((n.x - q.steps[k].x) ^ 2 + (n.z - q.steps[k].z) ^ 2)
				assert(d > 15 and d < 70, `shallows {k}: {d} from its nest`)
			end
		end
		at(q.giver, {})
		assert(p.turtles == Quests.DONE, "Tali didn't finish it")
		-- The props: detailed, small.
		for _, gr in groups do
			if gr.quest == "coconuts" or gr.quest == "surfboard" or gr.quest == "turtles" then
				if not gr.folk then
					assert(#gr.pieces >= 6 and #gr.pieces <= 60, `{gr.id}: {#gr.pieces} pieces`)
				end
			end
		end
	end)

	test("island seashells: 30 shells on surfaces you can stand on, hints, the counter, the prize once", function()
		local Shells = require("../src/shared/IslandShells")
		local Server = require("../src/server/IslandShells")
		local Quests = require("../src/server/SideQuests")
		assert(Shells.TOTAL == 30, `{Shells.TOTAL} shells`)
		-- Kegan's prize (2026-12-23).
		local P = Shells.PRIZE
		assert(P.coins == 75000 and P.gems == 750 and P.title == "Beachcomber" and P.skin == "coralreef", "the prize changed")
		local data = require("../src/shared/Game/data")
		local def = data.skinDef(P.skin)
		assert(def and def.unlock and def.unlock.event == "shells" and def.name == P.skinName, "the Coral Reef paint isn't in the game's paints")
		-- Every saved key is one server/SideQuests keeps.
		for _, k in { Shells.key("castle"), Shells.PRIZE_KEY, Shells.PAINT_KEY } do
			assert(string.match(k, "^[%w_]+%.[%w_]+$"), `{k}: not a side-quest state key`)
		end
		-- The standing surfaces: every island piece that's solid underfoot (as tools/check/assetfit).
		local CELL = 16
		local grid = {}
		local function key(i, j)
			return i * 100000 + j
		end
		for _, mod in { Town, Spots, Sites, Jungle, Ember, Coast } do
			local list = if mod == Town then mod.spots("summer") else mod.spots()
			for _, sp in list do
				local c, sn = math.cos(sp.yaw or 0), math.sin(sp.yaw or 0)
				for _, p in (sp.pieces or (sp.make and sp.make()) or {}) do
					if p.lod ~= "mid" and (p.t or 0) <= 0.9 and math.abs(p.rx or 0) <= 0.6 and (p.s == "Cylinder" or math.abs(p.rz or 0) <= 0.6) then
						local w, h, d = p.w or 1, p.h or 1, p.d or 1
						local circle = nil
						if p.s == "Cylinder" and math.abs(math.abs(p.rz or 0) - math.pi / 2) < 0.15 then
							h, circle = w, d / 2
						elseif p.s == "Ball" then
							circle = math.max(w, d) / 2
						end
						local x, z = sp.x + p.u * c + p.v * sn, sp.z - p.u * sn + p.v * c
						local y = sp.y - 0.6 + p.y
						local yaw = (sp.yaw or 0) + (p.ry or 0)
						local b = { x = x, z = z, lo = y - h / 2, hi = y + h / 2, c = math.cos(yaw), s = math.sin(yaw), hw = w / 2, hd = d / 2, circle = circle, n = p.n }
						local r = circle or math.sqrt(w * w + d * d) / 2
						for i = math.floor((x - r) / CELL), math.floor((x + r) / CELL) do
							for j = math.floor((z - r) / CELL), math.floor((z + r) / CELL) do
								grid[key(i, j)] = grid[key(i, j)] or {}
								table.insert(grid[key(i, j)], b)
							end
						end
					end
				end
			end
		end
		local function inside(b, x, z, pad)
			if b.circle then
				return (x - b.x) ^ 2 + (z - b.z) ^ 2 <= (b.circle + pad) ^ 2
			end
			local dx, dz = x - b.x, z - b.z
			return math.abs(dx * b.c - dz * b.s) <= b.hw + pad and math.abs(dx * b.s + dz * b.c) <= b.hd + pad
		end
		local seen, perArea = {}, {}
		for _, sh in Shells.LIST do
			assert(not seen[sh.id], `{sh.id}: twice`)
			seen[sh.id] = true
			assert(table.find(Shells.AREAS, sh.area), `{sh.id}: no area {sh.area}`)
			perArea[sh.area] = (perArea[sh.area] or 0) + 1
			assert(sh.kind == "scallop" or sh.kind == "conch", `{sh.id}: kind {sh.kind}`)
			assert(Island.inBox(sh.x, sh.z), `{sh.id}: off the island`)
			assert(Quests.watched(sh.x, sh.z), `{sh.id}: outside the side quests' watched land`)
			-- Short, plain hints (no "·"; one line on a phone's tracker).
			assert(not string.find(sh.hint, "·") and #sh.hint <= 44 and #sh.hint >= 12, `{sh.id}: hint "{sh.hint}"`)
			-- Resting on something: the highest surface under it sits 1.2-2 under its middle.
			local top, who = Island.sample(sh.x, sh.z).h, "ground"
			-- (Mount Ember's road is laid in three-cornered pieces on their sides: its own height, not their boxes.)
			for _, e in Island.ember(sh.x, sh.z) do
				if e.d <= Island.EMBER.half and e.y <= sh.y and e.y > top then
					top, who = e.y, "Mount Ember's road"
				end
			end
			for _, b in grid[key(math.floor(sh.x / CELL), math.floor(sh.z / CELL))] or {} do
				if inside(b, sh.x, sh.z, 0) and b.hi <= sh.y and b.hi > top then
					top, who = b.hi, b.n
				end
			end
			assert(top > Island.WATER - 0.2, `{sh.id}: under water ({top})`)
			local gap = sh.y - top
			assert(gap >= 1.2 and gap <= 2.0, `{sh.id}: {gap} over {who}`)
			-- Nothing solid in its space.
			for _, b in grid[key(math.floor(sh.x / CELL), math.floor(sh.z / CELL))] or {} do
				assert(not (b.hi > sh.y - 0.9 and b.lo < sh.y + 1.2 and inside(b, sh.x, sh.z, 0.8)), `{sh.id}: inside {b.n}`)
			end
			-- Not on top of another shell.
			for _, o in Shells.LIST do
				if o ~= sh then
					assert(math.sqrt((o.x - sh.x) ^ 2 + (o.z - sh.z) ^ 2) > 25, `{sh.id}: right by {o.id}`)
				end
			end
		end
		for _, a in Shells.AREAS do
			assert((perArea[a] or 0) >= 5, `{a}: only {perArea[a]} shells`)
		end
		-- encode/decode/near.
		local some = { castle = true, pier = true, bogus = true }
		assert(Shells.encode(some) == "castle,pier", Shells.encode(some))
		assert(Shells.count(Shells.decode("pier,castle,nope")) == 2, "decode")
		local c = Shells.byId.castle
		assert(#Shells.near(c.x, c.y + 1.4, c.z, {}) == 1 and #Shells.near(c.x, c.y, c.z, { castle = true }) == 0, "near")
		assert(#Shells.near(c.x + Shells.REACH + 1, c.y, c.z, {}) == 0, "reached from too far")

		-- The server: a player walks to every shell; the prize is paid once, the paint tried again.
		local sq = { state = { [7] = {} }, loaded = {}, marks = 0 }
		function sq:mark(uid, k, v)
			local st = self.state[uid]
			if not self.loaded[uid] or (st[k] or -math.huge) >= v then
				return false
			end
			st[k] = v
			self.marks += 1
			return true
		end
		local paid, titles, skins, skinReady = 0, 0, 0, false
		local server = Server.new({
			sideQuests = sq,
			pay = function(_uid, coins, gems)
				assert(coins == 75000 and gems == 750)
				paid += 1
				return true
			end,
			giveTitle = function(_uid, t)
				assert(t == "Beachcomber")
				titles += 1
				return true
			end,
			grantSkin = function(_uid, skin)
				assert(skin == "coralreef")
				if skinReady then
					skins += 1
				end
				return skinReady
			end,
		})
		assert(#server:touch(7, c.x, c.y, c.z) == 0, "counted before the side quests loaded")
		sq.loaded[7] = true
		assert(#server:touch(7, c.x + 40, c.y, c.z) == 0, "counted from 40 studs away")
		assert(#server:touch(7, 0, 0, 0) == 0, "counted on the mainland")
		local prizes = 0
		for i, sh in Shells.LIST do
			local ev = server:touch(7, sh.x, sh.y + 1.4, sh.z)
			assert(ev[1] and ev[1].op == "got" and ev[1].id == sh.id and ev[1].n == i, `{sh.id}: not found`)
			for _, e in ev do
				if e.op == "prize" then
					prizes += 1
				end
			end
			assert(#server:touch(7, sh.x, sh.y, sh.z) == 0, `{sh.id}: found twice`)
		end
		assert(prizes == 1 and paid == 1 and titles == 1 and skins == 0, `prize {prizes} paid {paid} titles {titles}`)
		assert(sq.state[7][Shells.PRIZE_KEY] == 1 and not sq.state[7][Shells.PAINT_KEY], "prize keys")
		skinReady = true
		assert(#server:settle(7) == 0 and skins == 1 and paid == 1, "the paint wasn't given later")
		server:settle(7)
		assert(skins == 1, "the paint given twice")
		assert(Shells.count(server:found(7)) == 30, "not all saved")
	end)
end
