-- shared/Metro: Velora City, the big skyline made drivable past the world's -x/-z corner.
return function(test)
	local Metro = require("../src/shared/Metro")
	local Landscape = require("../src/shared/Landscape")
	local Scenery = require("../src/shared/Models/Scenery")

	local half = Metro.STEP / 2
	-- Distance from (u, v) to the nearest street's middle line.
	local function toStreet(u: number, v: number): number
		local du = math.abs(((u - Metro.U0) % Metro.STEP + Metro.STEP) % Metro.STEP)
		du = math.min(du, Metro.STEP - du)
		local dv = math.abs(((v - Metro.V0) % Metro.STEP + Metro.STEP) % Metro.STEP)
		dv = math.min(dv, Metro.STEP - dv)
		return math.min(du, dv)
	end

	test("metro: the city lies wholly past the world's edge, off the farmland", function()
		for _, c in { { Metro.U0 - Metro.EDGE, Metro.V0 - Metro.EDGE }, { Metro.U1 + Metro.EDGE, Metro.V0 - Metro.EDGE }, { 0, Metro.V0 - Metro.EDGE } } do
			local x, z = Metro.toWorld(c[1], c[2])
			assert(math.max(math.abs(x), math.abs(z)) > Landscape.REACH + 100, `city corner {x},{z} is inside the world`)
			assert(x < 0 and z < 0, "city is off the -x/-z corner")
		end
		-- Round trip.
		local x, z = Metro.toWorld(123, 10456)
		local u, v = Metro.toCity(x, z)
		assert(math.abs(u - 123) < 1e-6 and math.abs(v - 10456) < 1e-6, "toCity undoes toWorld")
	end)

	test("metro: towers stand off the streets and sidewalks, no part over 2,048", function()
		local rows = Metro.towers()
		assert(#rows > 200, `only {#rows} tower pieces`)
		for _, r in rows do
			local u, v = Metro.toCity(r[1], r[3])
			for _, c in { { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } } do
				local cu, cv = u + c[1] * r[4] / 2, v + c[2] * r[6] / 2
				-- A corner never reaches a street's sidewalk band (and never crosses a whole street).
				-- (But a bay hung out of its front over the shops may, a little: shared/Metro's relief.)
				local hung = r[11] ~= nil and r[2] - r[5] / 2 >= Metro.Y + Metro.BASE - 0.01
				assert(toStreet(cu, cv) >= (if hung then 24 - 3.5 else 24) - 0.01, `tower corner {cu},{cv} on a sidewalk or street`)
				assert(math.floor((cu - Metro.U0) / Metro.STEP) == math.floor((u - Metro.U0) / Metro.STEP), "tower crosses a street")
				assert(math.floor((cv - Metro.V0) / Metro.STEP) == math.floor((v - Metro.V0) / Metro.STEP), "tower crosses a street")
			end
			assert(r[4] <= 2048 and r[5] <= 2048 and r[6] <= 2048, "part bigger than Roblox allows")
			assert(r[2] - r[5] / 2 >= Metro.Y - 0.01, "tower sunk under the street")
		end
	end)

	-- Kegan, 2027-01-01: "Different roof heights, outcrop widths, so the buildings don't all look flat
	-- from the road".
	test("metro: fronts stand in and out, and neighbours' roofs differ", function()
		local flush, pairs_, level, tall, bare = 0, 0, 0, 0, 0
		for _, b in Metro.blocks() do
			for _, l in b.lots do
				if l.row then
					-- (Shops side by side in a row: m[7] their side of the lot.)
					local last: any = nil
					for _, m in l.row do
						if last and last[7] == m[7] then
							pairs_ += 1
							if math.abs((last[10] or 0) - (m[10] or 0)) < 0.5 then
								flush += 1
							end
							if math.abs(last[1] + last[2] - m[1] - m[2]) < 0.5 then
								level += 1
							end
						end
						last = m
					end
				elseif not l.garage and l.seed ~= 5431 and l.h > 60 and l.w > 90 and l.d > 90 then
					-- (5431: the Rooftop Run's tower, built on by hand.)
					tall += 1
					local bays = 0
					for _, m in Metro.masses(l) do
						if m.bay then
							bays += 1
						end
					end
					if bays == 0 then
						bare += 1
					end
				end
			end
		end
		assert(pairs_ > 300 and tall > 60, `{pairs_} pairs of neighbours, {tall} towers`)
		assert(flush < pairs_ * 0.1, `{flush} of {pairs_} neighbours stand flush`)
		assert(level < pairs_ * 0.1, `{level} of {pairs_} neighbours have level roofs`)
		-- (One: a narrow end wing, already back from the street.)
		assert(bare <= 1, `{bare} of {tall} towers have a flat front`)
	end)

	test("metro: the skyline is as tall as the web's", function()
		local webTop, top = 0, 0
		for _, r in Scenery.CITY do
			webTop = math.max(webTop, r[2] + r[5] / 2)
		end
		for _, r in Metro.towers() do
			top = math.max(top, r[2] + r[5] / 2)
		end
		assert(top > webTop * 0.8 and top < webTop * 1.35, `tallest {top} vs the web's {webTop}`)
	end)

	test("metro: every shop's name reads on its front", function()
		local Storefront = require("../src/shared/Storefront") :: any
		for _, s in Metro.spots() do
			for _, p in s.pieces do
				-- (A dark outline carries pale letters on a bright board.)
				if p.n == "ShopSign" and p.t ~= 1 and p.ts == "none" then
					assert(Storefront.contrast(p.tc, p.c) >= 3, `{p.text}: {p.tc} on {p.c}`)
				end
			end
		end
	end)

	test("metro: every corner has a shop of its own, apart from the ones players can own", function()
		local Interiors = require("../src/shared/Interiors")
		local names, owned = {}, {}
		for _, u in Metro.units() do
			names[u.name], owned[u.seed] = true, true
		end
		local corners = Metro.corners()
		assert(#corners > 400, `only {#corners} corner shops`)
		for _, u in corners do
			assert(Interiors.KINDS[u.kind] and u.w >= 22, `{u.name} can't be furnished`)
			assert(not names[u.name], `two shops called {u.name}`)
			assert(not owned[u.seed], `{u.name} shares a shop's seed`)
			names[u.name], owned[u.seed] = true, true
		end
	end)

	test("metro: old ads, murals and fire escapes stand on the wall over the roof next door", function()
		local WallArt = require("../src/shared/WallArt") :: any
		local used, escapes = {}, 0
		for _, b in Metro.blocks() do
			for _, l in b.lots do
				for _, m in l.row or {} do
					for _, s in (m :: any).sides or {} do
						assert(s.top - s.foot >= 12 and not (m :: any).home, "a side wall with no room, or a home's")
						if s.art then
							assert(WallArt[s.art], `no picture {s.art}`)
							used[s.art] = true
							local blind = false
							for _, f in (m :: any).blind do
								blind = blind or f == s.f
							end
							assert(blind, "an ad painted over windows")
						else
							escapes += 1
						end
					end
				end
			end
		end
		for name in WallArt do
			-- (sky-rise is the sky in the towers' glass, client/Horizon; shop-* the shops down the street,
			-- client/StreetGlow.)
			assert(used[name] or name == "sky-rise" or string.sub(name, 1, 5) == "shop-", `{name} is on no wall`)
		end
		assert(escapes > 40, `only {escapes} fire escapes`)
	end)

	test("metro: the landmark towers' crowns fit their roofs", function()
		local Crowns = require("../src/shared/Crowns") :: any
		local found = {}
		for _, b in Metro.blocks() do
			for _, l in b.lots do
				local kind = Crowns.BY[l.seed]
				if kind then
					found[kind] = true
					assert(l.seed ~= 5961 and l.seed ~= 5431, "a crown on a Rooftop Run tower")
					local w, d = 60, 50
					for _, low in { false, true } do
						local pieces = Crowns.pieces(kind, w, d, l.hex, "Concrete", low)
						assert(#pieces > 5 and #pieces < 120, `{kind}: {#pieces} pieces`)
						for _, p in pieces do
							assert(p.w > 0 and p.h > 0 and p.d > 0, `{kind}: a piece with no size`)
						end
					end
				end
			end
		end
		for _, kind in Crowns.BY do
			assert(found[kind], `no tower for the {kind} crown`)
		end
	end)

	test("metro: detail stays near the player and within a part budget", function()
		local spots = Metro.spots("summer")
		-- The most near pieces within 450 studs of any street crossing.
		local worst = 0
		for i = 1, #Metro.U_LINES, 3 do
			for j = 1, #Metro.V_LINES, 2 do
				local x, z = Metro.toWorld(Metro.U_LINES[i], Metro.V_LINES[j])
				local n = 0
				for _, s in spots do
					if math.sqrt((s.x - x) ^ 2 + (s.z - z) ^ 2) < 450 then
						for _, p in s.pieces do
							-- (A person's spot, shared/Vendors and Roadworks, is no part.)
							if (p.lod == "near" or p.lod == "both") and not p.who then
								n += 1
							end
						end
					end
				end
				worst = math.max(worst, n)
			end
		end
		-- (2,800 since every low-street shop got its own building, 2026-12-15: those replaced the
		-- skyline's low blocks, so a street spot holds ~500 fewer parts in all on a phone.)
		-- (2,900 since fronts step in and out, 2027-01-01: each terrace over the shops is one flat part.)
		-- (3,450 since the corners became shops of their own, with fronts on both streets, and side walls
		-- got fire escapes and the roofs behind the shops their own plant, 2027-01-01.)
		assert(worst < 3450, `{worst} detail parts round one crossing`)
		for _, s in spots do
			assert(s.yaw == Metro.YAW, "spot turned the city's way")
			for _, p in s.pieces do
				assert(p.lod == "near" or p.lod == "both" or p.lod == "mid" or p.lod == "fine", `piece {p.n} has no lod`)
			end
		end
	end)

	test("metro: winter has snow on the parks, not grass", function()
		for _, s in Metro.spots("winter") do
			for _, p in s.pieces do
				assert(p.m ~= "Grass", `{p.n} is grass in winter`)
			end
		end
	end)

	test("metro: the highway runs from Highvale's corner crossing up to the city's streets", function()
		local outer = Landscape.CITY_LINES[#Landscape.CITY_LINES]
		local x, z = Metro.toWorld(0, Metro.HIGHWAY_FROM)
		assert(math.abs(x - z) < 1e-6, "on the world's diagonal")
		assert(x < outer and x > outer - 40, `starts at {x}, just past Highvale's outer crossing {outer}`)
		assert(math.abs(Metro.highwayY(Metro.HIGHWAY_FROM) - Landscape.CITY_Y) < 0.2, "starts level with Highvale's streets")
		assert(math.abs(Metro.highwayY(Metro.V0) - Metro.Y) < 0.01, "ends level with the city's streets")
		-- Gentle: never steeper than 1 in 20.
		for v = Metro.HIGHWAY_FROM, Metro.V0 - 10, 10 do
			assert(math.abs(Metro.highwayY(v + 10) - Metro.highwayY(v)) < 0.5, "highway too steep")
		end
		-- Walls either side through the world's corner: the world's walls stop clear of the deck.
		local gap = Metro.WALL_GAP - 5 -- the wall's inner corner (walls are 10 thick)
		local cu = gap * math.sqrt(0.5)
		assert(cu >= Metro.HIGHWAY_HALF, "the world's edge walls poke into the highway")
		assert(cu <= Metro.HIGHWAY_HALF + 1.5, "a car could slip between the edge walls and the highway's")
	end)

	test("metro: the highway's road runs into the city's without a step, a gap or a lap", function()
		-- (A tenth of a stud lower, the end of the city's ground showed as a dark line across the road.)
		local edge = Metro.V0 - Metro.EDGE
		local last, stop = nil, -math.huge
		for _, p in Metro.fixed("winter") do
			if p.n == "Deck" then
				local _, v = Metro.toCity(p.x, p.z)
				if v > stop then
					last, stop = p, v
				end
			end
		end
		assert(last, "no highway")
		-- (Its end's top corner: half its length along it, and half its height up from its middle.)
		local c, s = math.cos(last.rx), math.sin(last.rx)
		local v = stop + last.d / 2 * c + last.h / 2 * s
		local y = last.y - last.d / 2 * s + last.h / 2 * c
		assert(math.abs(y - Metro.Y) < 0.01, `a step of {Metro.Y - y}`)
		assert(math.abs(v - edge) < 0.02, `{edge - v} short of the city's ground`)
	end)
	test("metro: the city's ground and highway catch falls, onto a street", function()
		local x, z = Metro.toWorld(105, 10010)
		assert(not Metro.fallen(x, Metro.Y, z), "standing on the street is not a fall")
		local down, y, sx, sz = Metro.fallen(x, Metro.Y - 30, z)
		assert(down and y == Metro.Y, "under the city is caught")
		local su, sv = Metro.toCity(sx :: number, sz :: number)
		assert(toStreet(su, sv) < 0.01, "put back on a street's middle")
		local hx, hz = Metro.toWorld(0, 9100)
		assert(not Metro.fallen(hx, Metro.highwayY(9100), hz), "on the highway")
		assert(Metro.fallen(hx, Metro.highwayY(9100) - 20, hz), "under the highway")
		assert(not Metro.fallen(0, -100, 0), "home is left alone")
		assert(not Metro.fallen(-30000, -50, 0), "drag strip left alone")
		assert(not Metro.inside(-6000, -6000), "Highvale is not the city")
		assert(Metro.inside(Metro.toWorld(0, 11000)), "the city's middle is")
	end)

	test("metro: fixed ground and walls are in pieces Roblox can make", function()
		local walls, decks = 0, 0
		for _, p in Metro.fixed("summer") do
			assert(p.w <= 2048 and p.h <= 2048 and p.d <= 2048, `{p.n} too big`)
			if p.n == "Edge" then
				walls += 1
			elseif p.n == "Deck" then
				decks += 1
			end
		end
		assert(walls >= 8 and decks >= 15, `{walls} walls, {decks} deck pieces`)
	end)

	test("metro: every block between streets is filled, no empty lots", function()
		local count = 0
		for _, s in Metro.spots("summer") do
			if s.tall > 0 then
				count += 1
			end
		end
		local blocks = (#Metro.U_LINES - 1) * (#Metro.V_LINES - 1)
		assert(count >= blocks, `{count} buildings for {blocks} blocks`)
		assert(half > 24, "room for sidewalks")
	end)

	test("metro: the street's models: parked cars at the kerb, the rest on the furniture line, walkway clear", function()
		local function nearest(lines: { number }, x: number): number
			local best = math.huge
			for _, l in lines do
				best = math.min(best, math.abs(x - l))
			end
			return best
		end
		local cars, trees, lamps = 0, 0, 0
		for _, p in Metro.props() do
			local u, v = Metro.toCity(p.x, p.z)
			local du, dv = nearest(Metro.U_LINES, u), nearest(Metro.V_LINES, v)
			-- (Its distance from the middle of the street it stands by: the nearer one.)
			local d = math.min(du, dv)
			local inGarage = false
			for _, g in Metro.garages() do
				if math.abs(u - g[1]) < g[3] / 2 and math.abs(v - g[2]) < g[4] / 2 then
					inGarage = true
				end
			end
			if p.name == "car" and inGarage then
				-- (Parked on a car park's deck: shared/Garage.)
				assert(p.y >= Metro.Y + 0.5, "a car in the garage's floor")
			elseif p.name == "car" then
				cars += 1
				-- In a bay let into the sidewalk (Metro.bays): wholly off the road (its kerb 14 from the
				-- middle, a car 5 wide) and clear of the bay's back kerb.
				local off = Metro.STEP / 2 - Metro.BAY_CAR
				assert(math.abs(d - off) < 0.01, `a parked car {d} from the street's middle`)
				assert(d - 2.5 > Metro.KERB + 0.3, "a parked car sticks out into the road")
				assert(d + 2.5 < Metro.STEP / 2 - Metro.BAY_IN - Metro.BAY_KERB - 0.3, "a parked car in the bay's kerb")
				assert(math.abs(p.y - Metro.Y) < 0.01, "on the street")
			else
				if p.name == "tree@1" or p.name == "pine@1" then
					trees += 1
				elseif p.name == "prop:lamp" then
					lamps += 1
				end
				-- On the sidewalk, never in the people's walkway (21-26 from the middle).
				assert(d >= Metro.KERB + 1, `{p.name} in the street`)
				assert(d <= 20.5 or d >= 26.5, `{p.name} in the walkway, {d} from the street's middle`)
				assert(p.y > Metro.Y, `{p.name} sunk`)
			end
		end
		-- (Old Town's and Market Street's lamps are shared/StreetKit's lanterns.)
		for _, s in Metro.spots("summer") do
			for _, p in s.pieces do
				if p.n == "LanternGlass" then
					lamps += 1
				end
			end
		end
		assert(cars > 500 and trees > 1000 and lamps > 1000, `{cars} cars, {trees} trees, {lamps} lamps`)
	end)

	test("metro: no box cars, ball trees or cylinder hydrants are left in the city", function()
		for _, s in Metro.spots("summer") do
			for _, p in s.pieces do
				assert(p.n ~= "Car" and p.n ~= "Cabin" and p.n ~= "Wheels" and p.n ~= "Leaves" and p.n ~= "Trunk" and p.n ~= "Hydrant", `a stand-in {p.n}`)
			end
		end
	end)

	test("metro: Park Street's race boulevard is wide, clear of parked cars and bus stops, its lots back", function()
		local R = Metro.RACE
		local Sewer = require("../src/shared/Sewer")
		local on = function(u: number, v: number, pad: number): boolean
			return math.abs(v - R.v) < R.half + pad and u > R.u0 and u < R.u1
		end
		for _, b in Metro.blocks() do
			local along = (b.j == R.j - 1 or b.j == R.j) and b.i >= R.i0 and b.i <= R.i1
			if along then
				assert(not b.park and not b.arena, `block {b.i},{b.j} on the boulevard is built on`)
			end
			for _, l in b.lots do
				-- Every lot's edge at least a sidewalk (and its kerb) from the boulevard's middle.
				local near = math.min(math.abs(l.v - l.d / 2 - R.v), math.abs(l.v + l.d / 2 - R.v))
				if along then
					assert(near >= R.half + 10 + 3 - 1e-6, `lot on block {b.i},{b.j} only {near} from the boulevard's middle`)
				end
			end
		end
		-- No parked cars or bus stops on it; its sidewalk furniture stands with the kerb, set back.
		for _, p in Metro.props() do
			local u, v = Metro.toCity(p.x, p.z)
			if p.name == "car" then
				assert(not on(u, v, 4), `a car parked on the boulevard at {u},{v}`)
			end
			local mid = math.huge -- (the avenues' own lamps stand by the crossings)
			for _, l in Metro.U_LINES do
				mid = math.min(mid, math.abs(u - l))
			end
			if p.name == "prop:lamp" and math.abs(v - R.v) < 60 and u > R.u0 + 30 and u < R.u1 - 30 and mid > 30 then
				assert(math.abs(math.abs(v - R.v) - (R.half + 6)) < 0.5, `a lamp {math.abs(v - R.v)} from the boulevard's middle`)
				assert(math.abs(u - R.from) > 10 and math.abs(u - R.to) > 10, "lamps clear of the arches' posts")
			end
		end
		for _, s in Metro.shelters() do
			local u, v = Metro.toCity(s.x, s.z)
			assert(not on(u, v, 14), `a bus stop on the boulevard at {u}`)
		end
		for _, e in Sewer.exits() do
			local u, v = Metro.toCity(e.top.x, e.top.z)
			assert(not on(u, v, 14), "a sewer manhole on the boulevard")
		end
		-- The kerb bands stand at the boulevard's edge, not the old street's.
		local spots = Metro.spots("winter")
		local kerbs = 0
		for _, sp in spots do
			local u0, v0 = Metro.toCity(sp.x, sp.z)
			for _, p in sp.pieces do
				if p.n == "Kerb" and p.d and p.d < 2 then
					local v = v0 + p.v
					local u = u0 + p.u
					if math.abs(v - R.v) < 40 and u > R.u0 + 30 and u < R.u1 - 30 then
						kerbs += 1
						assert(math.abs(math.abs(v - R.v) - (R.half + 0.6)) < 0.01, `a kerb {math.abs(v - R.v)} from the boulevard's middle`)
					end
				end
			end
		end
		assert(kerbs == 2 * (R.i1 - R.i0 + 1), `the boulevard's kerbs ({kerbs})`)
		-- Closed to traffic along it, open across it.
		assert(Metro.closed("x", R.v, 0.5 * (R.u0 + R.u1) + 1), "closed along")
		assert(not Metro.closed("z", 0, R.v), "open across")
		assert(Metro.streetHalf(true, R.v, 0) == R.half and Metro.streetHalf(true, R.v, R.u1 + 50) == Metro.KERB, "half widths")
	end)
	test("metro: lazy spots make the same pieces as the eager ones, every time and in any order", function()
		-- (client/Farmland holds a block's pieces only while it builds it, and makes them again later.)
		local function same(a: any, b: any): boolean
			if type(a) ~= "table" or type(b) ~= "table" then
				return a == b
			end
			for k, v in a do
				if not same(v, b[k]) then
					return false
				end
			end
			for k in b do
				if a[k] == nil then
					return false
				end
			end
			return true
		end
		for _, season in { "winter", "summer" } do
			local eager = Metro.spots(season)
			local lazy = Metro.spots(season, true)
			assert(#eager == #lazy, `{#lazy} lazy spots vs {#eager}`)
			for i = #lazy, 1, -7 do
				local s, e = lazy[i], eager[i]
				assert(s.pieces == nil and s.make, "a lazy spot carries make(), not pieces")
				assert(s.x == e.x and s.z == e.z and s.tall == e.tall and s.far == e.far and s.rows == e.rows, `spot {i} moved`)
				assert(same(s.make(), e.pieces), `spot {i} ({season}) made different pieces`)
				assert(same(s.make(), e.pieces), `spot {i} ({season}) made different pieces the second time`)
			end
		end
	end)
end
