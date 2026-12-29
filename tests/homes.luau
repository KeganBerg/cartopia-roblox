-- Players' homes: which towers and storeys (shared/HomeBand), the flats' layout (shared/HomeTowers),
-- prices and the home state (shared/Homes), the pieces drawn (shared/HomeRooms, HomeFurniture).
return function(test)
	local Homes = require("../src/shared/Homes")
	local HomeBand = require("../src/shared/HomeBand")
	local HomeTowers = require("../src/shared/HomeTowers")
	local HomeRooms = require("../src/shared/HomeRooms")
	local HomeFurniture = require("../src/shared/HomeFurniture")
	local Metro = require("../src/shared/Metro")
	local Downtown = require("../src/shared/Downtown")
	local Landscape = require("../src/shared/Landscape")

	local towers = HomeTowers.list(Metro, Downtown, Landscape)
	local HomeStreet = require("../src/shared/HomeStreet")

	test("homes: Kegan's prices (2026-12-14)", function()
		local T = Homes.TIERS
		assert(T.loft.rent == 2000 and T.loft.buy == 25000 and T.loft.level == 1 and T.loft.items == 40, "loft")
		assert(T.apartment.rent == 10000 and T.apartment.buy == 120000 and T.apartment.level == 10 and T.apartment.items == 90, "apartment")
		assert(T.penthouse.rent == 45000 and T.penthouse.buy == 600000 and T.penthouse.gems == 2500 and T.penthouse.level == 25 and T.penthouse.items == 160, "penthouse")
		assert(Homes.RENT_DAYS == 7 and Homes.SELL_BACK == 0.5, "rent days / sell back")
		local gems, n = 0, 0
		for _, it in Homes.ITEMS do
			n += 1
			if it.gems then
				gems += 1
				assert(it.gems >= 60 and it.gems <= 300, it.id)
			elseif it.earn then
				assert(not it.coins and Homes.buyItemCost(it.id, { coins = 1e9, gems = 1e9 }) == nil, `{it.id} is for sale`)
				assert(Homes.sellValue(it.id).coins == 0, `{it.id} sells`)
			else
				assert(it.coins >= 250 and it.coins <= 12000, it.id)
			end
		end
		assert(gems == 6, `{gems} gem items`)
		assert(n >= 40, `only {n} items`)
	end)

	test("homes: home towers in both cities, every tier", function()
		assert(#towers >= 20, `only {#towers} home towers`)
		local tiers = { loft = 0, apartment = 0, penthouse = 0, villa = 0, crown = 0 }
		for _, t in towers do
			assert(t.band.first >= 2, "homes on the street floor")
			local last = t.homes[#t.homes]
			assert(Homes.TOP[last.homes], "no penthouse on top")
			for _, f in t.homes do
				tiers[f.homes] += 1
			end
		end
		for k, n in tiers do
			assert(n > 0, `no {k}`)
		end
		assert(HomeBand.tier({ first = 3, last = 10 }, 3) == "loft" and HomeBand.tier({ first = 3, last = 10 }, 5) == "apartment" and HomeBand.tier({ first = 3, last = 10 }, 10) == "penthouse", "tiers")
	end)

	test("homes: Sky Villa and Crown Suite tops, the crown's helipad", function()
		local Floors = require("../src/shared/Floors")
		local n = { penthouse = 0, villa = 0, crown = 0 }
		for _, t in towers do
			n[t.band.top] += 1
			local roof = t.floors[#t.floors]
			if t.band.top == "crown" and roof.kind == "roof" then
				assert(roof.helipad, "crown roof without a helipad")
				local pieces = Floors.room(roof)
				local pad, cells = false, 0
				for _, p in pieces do
					if p.n == "PadBase" then
						pad = true
					end
				end
				assert(pad, "no pad drawn")
				-- Nothing solid but the pad's own parts on the deck.
				local padB = roof.D / 2 - Floors.PAD_R - 2
				for _, p in pieces do
					if p.solid and not string.find(p.n, "^Pad") and p.n ~= "HeliBody" and math.abs(p.u) < Floors.PAD_R and math.abs(p.v - padB) < Floors.PAD_R then
						cells += 1
					end
				end
				assert(cells == 0, `{cells} solid pieces on the helipad`)
			end
		end
		print("home tops", n.penthouse, n.villa, n.crown)
		assert(n.crown >= 1 and n.villa >= 1 and n.penthouse >= 5, "tops")
		local T = Homes.TIERS
		assert(T.villa.rent == 70000 and T.villa.buy == 1000000 and T.villa.gems == 4000 and T.villa.level == 30 and T.villa.items == 200, "villa")
		assert(T.crown.rent == 120000 and T.crown.buy == 2000000 and T.crown.gems == 8000 and T.crown.level == 40 and T.crown.items == 250, "crown")
	end)

	test("homes: flats fit their storey, don't overlap, ids are unique and found again", function()
		local ids = {}
		for _, t in towers do
			for _, f in t.homes do
				local st = HomeTowers.storey(f)
				assert(st, "no layout")
				assert(#st.flats >= 1, "no flats")
				-- The lift hall between the corridors leaves room round the lift core.
				if not Homes.TOP[st.tier] then
					local s = HomeTowers.SHAPES[st.tier]
					assert(st.T / 2 - s.d - 1 - HomeTowers.CORRIDOR - 1 >= 8, `hall too tight ({st.T})`)
					assert(st.span <= st.L / 2 - 1 + 1e-6, "row past the tower's side")
				end
				for i, a in st.flats do
					assert(not ids[a.id], `two flats {a.id}`)
					ids[a.id] = true
					for j, b in st.flats do
						if i < j and a.side == b.side then
							assert(math.abs(a.u - b.u) >= a.w - 1e-6, "flats overlap")
						end
					end
					-- Its corners inside the storey.
					for _, c in { { -a.w / 2, 0 }, { a.w / 2, 0 }, { -a.w / 2, a.d }, { a.w / 2, a.d } } do
						local pa, pb = HomeTowers.toFloor(a, c[1], c[2])
						assert(math.abs(pa) <= f.W / 2 + 0.01 and math.abs(pb) <= f.D / 2 + 0.01, "flat outside its storey")
					end
				end
			end
		end
		local some = HomeTowers.flats(towers, "apartment")[5]
		local t, f, flat = HomeTowers.find(towers, some.flat.id)
		assert(t == some.tower and f == some.f and flat == some.flat, "find")
		assert(HomeTowers.find(towers, "nope") == nil, "find nonsense")
	end)

	test("homes: the starter set fits every flat", function()
		for _, tier in Homes.ORDER do
			for _, e in HomeTowers.flats(towers, tier) do
				local plan = HomeTowers.plan(e.flat, HomeTowers.storey(e.f))
				local set = Homes.starterFor(tier)
				local kept, away = Homes.fitAll(plan, set)
				assert(away == 0 and #kept == #set, `starter doesn't fit {e.flat.id}`)
				-- (A TV in every set, on the wall the sofa faces.)
				local tv = false
				for _, p in set do
					tv = tv or p.i == "tv-unit"
				end
				assert(tv, `{tier} starter has no TV`)
			end
		end
	end)

	test("homes: a save loads back whole (real clock times)", function()
		-- (Studio test 2026-12-14: rent ends past 1e9 seconds were dropped on load.)
		local now = 1797894864
		local s = Homes.new()
		Homes.rent(s, "loft", now)
		Homes.buy(s, "apartment")
		s.items.beanbag = 2
		table.insert(s.layouts.loft, { i = "beanbag", x = 0, z = 10, r = 1, c = 3 })
		s.pref.loft = "181115:12:A1"
		s.door = "locked"
		-- What server/Homes writes, through a JSON-shaped copy.
		local saved = { tier = s.tier, owned = s.owned, rent = s.rent, pref = s.pref, items = s.items, layouts = s.layouts, starter = s.starter, door = s.door, sized = { loft = Homes.TIERS.loft.w } }
		local back = Homes.load(saved)
		assert(back.rent and back.rent.tier == "loft" and back.rent.untilT == s.rent.untilT, "rent kept")
		assert(Homes.live(back, now + 60) ~= nil, "still home after a rejoin")
		assert(back.owned.apartment == true, "owned kept")
		assert(back.items.beanbag == 2, "items kept")
		assert(#back.layouts.loft == #s.layouts.loft, "layout kept")
		local last = back.layouts.loft[#back.layouts.loft]
		assert(last.i == "beanbag" and last.x == 0 and last.z == 10 and last.r == 1 and last.c == 3, "placed item kept")
		assert(back.pref.loft == "181115:12:A1" and back.door == "locked", "flat and door kept")
	end)

	test("homes: layouts saved for the old, smaller rooms are stretched once", function()
		-- (Lofts 28 x 18 -> 40 x 26, City Apartments 40 x 22 -> 56 x 34, 2026-12-21.)
		local old = { layouts = { apartment = { { i = "sofa", x = -10, z = 11, r = 1, c = 2 }, { i = "plant", x = 19, z = 21, r = 0, c = 1 } } }, items = { sofa = 1, plant = 1 } }
		local s = Homes.load(old)
		local a = s.layouts.apartment
		assert(a[1].x == -14 and a[1].z == 17, `stretched to the new room ({a[1].x}, {a[1].z})`)
		assert(a[2].x == 26.5 and math.abs(a[2].z - 32.5) < 0.01, "a piece by the old back corner stays by the new one")
		-- Saved again with its size: loads as it is.
		local again = Homes.load({ layouts = s.layouts, items = s.items, sized = { apartment = Homes.TIERS.apartment.w } })
		assert(again.layouts.apartment[1].x == -14 and again.layouts.apartment[1].z == 17, "not stretched twice")
		-- Without .sized but already past the old walls (an old server's save of a new layout): as it is.
		local mixed = Homes.load({ layouts = { apartment = { { i = "sofa", x = -14, z = 17, r = 1, c = 2 }, { i = "plant", x = 26.5, z = 32.5, r = 0, c = 1 } } }, items = { sofa = 1, plant = 1 } })
		assert(mixed.layouts.apartment[1].x == -14 and mixed.layouts.apartment[2].z == 32.5, "new layouts never stretched")
	end)

	test("homes: stretched layouts settle off the new rooms' walls", function()
		-- (Cafe studios 24 x 22 -> 40 x 26: a sofa by the old left wall lands in the new bedroom
		-- wall at x -9..-8 and moves clear of it; nothing is lost.)
		for tid in Homes.OLD_SIZES do
			assert(Homes.TIERS[tid] and not Homes.TOP[tid], `{tid} stretches`)
		end
		local s = Homes.load({ layouts = { cafe = { { i = "sofa", x = -5.5, z = 7, r = 1, c = 2 }, { i = "plant", x = 0, z = 3, r = 0, c = 1 } } }, items = { sofa = 1, plant = 1 } })
		assert(s.stretched and s.stretched.cafe, "marked stretched")
		local t = Homes.TIERS.cafe
		local plan = HomeTowers.plan({ tier = "cafe", w = t.w, d = t.d } :: any, nil)
		local sofa = s.layouts.cafe[1]
		assert(not Homes.fits(plan, {}, Homes.item("sofa") :: any, sofa.x, sofa.z, sofa.r), "the stretched sofa is in the wall")
		local kept, away = Homes.settle(plan, s.layouts.cafe)
		assert(away == 0 and #kept == 2, "nothing put away")
		local k1 = kept[1]
		assert(Homes.fits(plan, {}, Homes.item("sofa") :: any, k1.x, k1.z, k1.r), "settled clear of the wall")
		assert(math.abs(k1.x - sofa.x) <= 8 and math.abs(k1.z - sofa.z) <= 8, "near where it was")
		-- Shops wide enough for each bigger flat over them (shared/Metro.FLAT_WIDE).
		for tid, wide in Metro.FLAT_WIDE do
			assert(wide[1] == Homes.TIERS[tid].w + 4, `{tid}: shop width = flat + 4`)
			assert(#HomeStreet.flats(tid) >= 4, `{tid}: some flats over shops`)
		end
	end)

	-- The ride photo: there's bare wall for it in every home, furnished; it lies flat on it, faces the
	-- room, and shares it with nothing.
	test("homes: a picture hangs flat on a wall in every kind of home", function()
		local HomeWalls = require("../src/shared/HomeWalls")
		local it = Homes.item("ride-photo")
		assert(it and it.wall and it.earn, "no ride photo")
		for _, tier in Homes.ORDER do
			local flats = {}
			if Homes.TIERS[tier].street then
				for _, e in HomeStreet.flats(tier) do
					table.insert(flats, { e.flat, { f = e.f }, e.id })
				end
			end
			for _, e in HomeTowers.flats(towers, tier) do
				table.insert(flats, { e.flat, HomeTowers.storey(e.f), e.flat.id })
			end
			assert(#flats > 0, tier)
			for n = 1, #flats, math.max(1, math.floor(#flats / 4)) do
				local flat, st, id = flats[n][1], flats[n][2], flats[n][3]
				local plan = HomeWalls.on(HomeTowers.plan(flat, if flat.street then nil else st), flat, st)
				local set = Homes.starterFor(tier)
				local x, z, r = plan.nearest(set, it, 0, flat.d / 2)
				assert(x, `nowhere to hang it in {id}`)
				local off = plan.hang(set, it, x, z, r)
				assert(off and math.abs(off) <= HomeWalls.REACH, `{id}: {off}`)
				assert(Homes.fits(plan, set, it, x, z, r), `{id}: doesn't fit where it hangs`)
				-- (A second one goes beside it, never into it, however far off the wall it's asked for.)
				local two = table.clone(set)
				table.insert(two, { i = it.id, x = x, z = z, r = r, c = 1 })
				for _, k in { -1, 0, 1 } do
					assert(not Homes.fits(plan, two, it, x + (if r % 2 == 1 then k else 0), z + (if r % 2 == 1 then 0 else k), r), `{id}: two in one place`)
				end
				-- Not in the middle of the room, nor on top of another.
				local nx, nz = HomeWalls.facing(r)
				assert(not Homes.fits(plan, set, it, x + nx * 4, z + nz * 4, r), `{id}: hangs in the air`)
				local with = table.clone(set)
				table.insert(with, { i = it.id, x = x, z = z, r = r, c = 1 })
				assert(not Homes.fits(plan, with, it, x, z, r), `{id}: two in one place`)
				-- (It keeps its place when the layout is checked again.)
				local kept, away = Homes.fitAll(plan, with)
				assert(away == 0 and #kept == #with, `{id}: put away`)
			end
		end
	end)

	test("homes: renting, buying, moving, furniture", function()
		local s = Homes.new()
		local poor = { coins = 100, gems = 0, level = 30 }
		local rich = { coins = 10000000, gems = 5000, level = 30 }
		assert(Homes.rentCost(s, "loft", poor, 0) == nil, "rent without coins")
		assert(Homes.rentCost(s, "apartment", { coins = 1e6, gems = 0, level = 5 }, 0) == nil, "rent under level")
		local paid = Homes.rentCost(s, "loft", rich, 0)
		assert(paid and paid.coins == 2000, "loft rent")
		Homes.rent(s, "loft", 0)
		assert(Homes.live(s, 10) == "loft" and Homes.live(s, Homes.RENT_SECONDS + 1) == nil, "rent runs 7 days")
		assert(s.items["double-bed"] == 1 and #s.layouts.loft == #Homes.starterFor("loft"), "starter set")
		-- Rent ahead at most RENT_AHEAD weeks.
		for _ = 2, Homes.RENT_AHEAD do
			assert(Homes.rentCost(s, "loft", rich, 0), "rent ahead")
			Homes.rent(s, "loft", 0)
		end
		assert(Homes.rentCost(s, "loft", rich, 0) == nil, "rent too far ahead")
		local g = Homes.buyCost(s, "penthouse", "gems", rich)
		assert(g and g.gems == 2500 and g.coins == 0, "penthouse gems")
		Homes.buy(s, "penthouse")
		assert(Homes.live(s, 0) == "penthouse" and Homes.title(s) == "Penthouse Club", "penthouse owned")
		assert(Homes.moveTo(s, "loft", 0) and Homes.live(s, 0) == "loft", "move back to the loft")
		-- What they own stands in each home; never more than they own in one.
		assert(Homes.spare(s, "sofa", "loft") == 1 and Homes.spare(s, "sofa", "penthouse") == 1, "spare per home")
		s.items.sofa = 1
		table.insert(s.layouts.loft, { i = "sofa", x = 5, z = 5, r = 0, c = 1 })
		Homes.trim(s)
		assert(Homes.placed(s, "sofa", "loft") == 1, "trim")
		assert(Homes.sellValue("sofa").coins == 600, "sell back half")
		-- Saved and loaded the same; rubbish dropped.
		local back = Homes.load({ tier = "loft", owned = s.owned, rent = s.rent, items = s.items, layouts = s.layouts, starter = s.starter, door = "open", pref = { loft = "1:2:A1" } })
		assert(back.owned.penthouse and back.rent and back.door == "open" and back.pref.loft == "1:2:A1", "load")
		local junk = Homes.load({ owned = { castle = true }, items = { ["gold-throne"] = 3 }, layouts = { loft = { { i = "nope" } } }, door = 7 })
		assert(next(junk.owned) == nil and next(junk.items) == nil and #(junk.layouts.loft or {}) == 0 and junk.door == "friends", "junk")
	end)

	test("homes: every piece of furniture has a look, inside its footprint", function()
		for _, it in Homes.ITEMS do
			assert(HomeFurniture.has(it.id), `no look for {it.id}`)
			local list = {}
			HomeFurniture.draw(HomeRooms.kit(list, 0, 0, 0, 1), it, "#ff0000")
			assert(#list >= 3, `{it.id} is only {#list} parts`)
			for _, p in list do
				assert(p.w == p.w and p.h == p.h and p.d == p.d and p.u == p.u and p.v == p.v, `NaN in {it.id}`)
				assert(math.abs(p.u) <= it.w / 2 + 2 and math.abs(p.v) <= it.d / 2 + 2, `{it.id}'s {p.n} sticks out`)
				local tall = if p.s == "Cylinder" and p.rz then p.w else p.h
				assert(p.y - tall / 2 > -0.5 and p.y + tall / 2 < 11, `{it.id}'s {p.n} off the floor or through the ceiling`)
			end
		end
	end)

	test("homes: storey pieces, part budgets", function()
		local worstShell, worstFull, worstFlat = 0, 0, 0
		for _, t in towers do
			for _, f in t.homes do
				local st = HomeTowers.storey(f)
				local shell = HomeRooms.shell(st, "#8a9bb0")
				-- (As client/HomeView builds a storey: every flat bare but those with someone home.)
				local full = #HomeRooms.inside(st)
				for _, flat in st.flats do
					full += #HomeRooms.flat(st, flat, false)
					worstFlat = math.max(worstFlat, #HomeRooms.flat(st, flat, true))
				end
				if not Homes.TOP[st.tier] then
					-- (Two rows of flats, their corridors, and a lift hall at least 10 deep each side.)
					local d = HomeTowers.SHAPES[st.tier].d
					local hall = st.T / 2 - d - 1 - HomeTowers.corridor(st.T, d)
					assert(hall >= 10, `storey {f.label}'s lift hall is only {hall} deep`)
				end
				local dim = HomeRooms.dim(st)
				assert(#dim >= #st.flats, "dim")
				worstShell = math.max(worstShell, #shell)
				worstFull = math.max(worstFull, full)
				for _, p in shell do
					assert(math.abs(p.u) <= f.W / 2 + 9 and math.abs(p.v) <= f.D / 2 + 9, `shell piece {p.n} far off`)
				end
			end
		end
		assert(worstShell < 700, `a storey's shell is {worstShell} parts`)
		-- (The biggest top floors are furnished wall to wall: shared/HomeTowers' fill. Phones seeing
		-- one from outside leave the extra rooms out: client/HomeView.)
		assert(worstFull < 4000, `a storey's inside is {worstFull} parts`)
		-- A lived-in flat (dressed walls, kitchenette, curtains, pictures) before its furniture.
		assert(worstFlat < 260, `a lived-in flat is {worstFlat} parts`)
		print("homes budgets", worstShell, worstFull, worstFlat)
	end)

	test("homes: room looks (walls, floors) saved, gated, repainted", function()
		for _, list in { Homes.WALLS, Homes.FLOORS } do
			assert(list[1].hex == nil, "first look is as built")
			for _, l in list do
				assert(l.m ~= "Fabric" and l.m ~= "Grass", `{l.name}: no knitted looks in homes`)
				assert(l.home == nil or Homes.TIERS[l.home], `{l.name} home tier`)
			end
		end
		assert(Homes.lookNeeds(Homes.WALLS[2], "loft") == nil, "plain walls open to all")
		assert(Homes.lookNeeds(Homes.WALLS[#Homes.WALLS], "penthouse") ~= nil, "crown walls locked in a penthouse")
		assert(Homes.lookNeeds(Homes.WALLS[#Homes.WALLS], "crown") == nil, "crown walls in a crown suite")
		local s = Homes.load({ looks = { loft = { w = 3, f = 99 }, nope = { w = 2, f = 2 } } })
		assert(s.looks.loft and s.looks.loft.w == 3 and s.looks.loft.f == 1, "a bad floor falls back to as built")
		assert(s.looks.nope == nil, "unknown tier dropped")
		local list = { { n = "WallPaint", c = "#000000" }, { n = "FlatFloor", c = "#000000", m = "WoodPlanks" }, { n = "Sofa", c = "#000000" } }
		Homes.restyle(list, { w = 4, f = 9 })
		assert(list[1].c == Homes.WALLS[4].hex, "walls repainted")
		assert(list[2].c == Homes.FLOORS[9].hex and list[2].m == Homes.FLOORS[9].m, "floor relaid")
		assert(list[3].c == "#000000", "furniture left alone")
	end)

	test("homes: dearer homes take more furniture, prices by area", function()
		local open = { loft = 0, apartment = 0, penthouse = 0, villa = 0, crown = 0 }
		for _, it in Homes.ITEMS do
			for id in open do
				if Homes.itemOpen(it.id, id) then
					open[id] += 1
				end
			end
			if it.home then
				assert(Homes.TIERS[it.home], `{it.id} home tier`)
				assert(Homes.itemNeeds(it.id, nil) ~= nil, "no home takes nothing locked")
			end
		end
		assert(open.loft < open.apartment and open.apartment < open.penthouse, "each tier opens more")
		-- (Each top home has pieces of its own: the Sky Villa and the Crown Suite more again.)
		assert(open.penthouse < open.villa and open.villa < open.crown, "the top homes open more")
		assert(open.crown == #Homes.ITEMS, "a crown suite takes everything")
		for _, p in Homes.STARTER do
			assert(Homes.itemOpen(p.i, "loft"), `starter {p.i} fits a loft`)
		end
		assert(Homes.itemNeeds("piano", "loft") == "Needs a SKY PENTHOUSE")
		assert(Homes.itemNeeds("piano", "penthouse") == nil)
		-- Starter areas cost less than late-game ones.
		for _, tier in Homes.ORDER do
			local r1, b1 = Homes.priceOf(tier, "highvale")
			local r2, b2 = Homes.priceOf(tier, "financial")
			local r0, b0 = Homes.priceOf(tier, nil)
			assert(r1 < r0 and r0 < r2 and b1 < b0 and b0 < b2, tier)
			assert(r0 == Homes.TIERS[tier].rent and b0 == Homes.TIERS[tier].buy, "market = listed price")
		end
		for _, t in towers do
			assert(type(t.area) == "string" and Homes.AREAS[t.area], `tower {t.key} area {t.area}`)
		end
	end)

	test("homes: flats over shops", function()
		local count: { [string]: number } = {}
		local seen = {}
		for _, e in HomeStreet.list() do
			count[e.tier] = (count[e.tier] or 0) + 1
			assert(not seen[e.id], `two {e.id}`)
			seen[e.id] = true
			assert(HomeStreet.find(e.id) == e, "find")
			assert(Homes.AREAS[e.area], `area {e.area}`)
			-- The glass line is the building's street face, in by its wall: the ring (3 out from
			-- the face) about 4 studs out from it.
			local gx, _, gz = HomeStreet.toWorld(e, 0, 0, 0)
			local fx, _, fz = HomeStreet.toWorld(e, 0, 0, -4)
			local dist = math.sqrt((fx - e.ring.x) ^ 2 + (fz - e.ring.z) ^ 2)
			assert(dist < 1, `{e.id} ring {dist} off its window`)
			assert(math.abs(gx - e.ring.x) + math.abs(gz - e.ring.z) > 2, "glass not at the ring")
			-- The starter set fits; the drawn flat stays inside its building's room.
			local plan = HomeTowers.plan(e.flat, nil)
			local kept, away = Homes.fitAll(plan, Homes.starterFor(e.tier))
			assert(away == 0 and #kept == #Homes.starterFor(e.tier), `starter doesn't fit {e.id}`)
		end
		for _, tier in Homes.ORDER do
			if Homes.TIERS[tier].street then
				assert((count[tier] or 0) >= 4, `only {count[tier] or 0} {tier} flats`)
			end
		end
		assert((count.loft or 0) >= 10, "shop lofts")
		assert(HomeStreet.find("12:A:1") == nil and HomeStreet.find(nil) == nil, "find nonsense")
		local worst = 0
		for _, tier in { "loft", "cafe", "market", "neon", "duplex", "townhouse" } do
			local e = HomeStreet.flats(tier)[1]
			local list = HomeRooms.flat(e.f and { f = e.f } or {}, e.flat, true)
			worst = math.max(worst, #list)
			local top = 0
			for _, p in list do
				assert(math.abs(p.u) <= e.flat.w / 2 + 0.6, `{tier} {p.n} past its side wall at {p.u}`)
				assert(p.v >= -0.1 and p.v <= e.flat.d + 0.6, `{tier} {p.n} past its glass or back at {p.v}`)
				top = math.max(top, p.y + p.h / 2)
			end
			local floors = Homes.TIERS[tier].floors or 1
			assert(top <= floors * HomeTowers.STOREY + 0.5, `{tier} pieces up at {top}`)
			print("street flat", tier, #list, top, count[tier])
		end
		-- (The townhouse's three storeys, twice as wide since 2026-12-21, are the most.)
		assert(worst < 760, `a street flat is {worst} parts`)
	end)
end
