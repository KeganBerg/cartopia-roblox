--!nocheck
-- Sparkplug Customs, build your own car (shared/Workshop, shared/Sparkplug, shared/CustomCars,
-- server/Workshop): Kegan's approved parts and prices (2026-12-25, audit 2), where the shop
-- stands, how a build becomes its own car, and the server's whole sale with the tricks a cheating
-- screen could try.

local W = require("../src/shared/Workshop")
local Sparkplug = require("../src/shared/Sparkplug")
local CustomCars = require("../src/shared/CustomCars")
local Server = require("../src/server/Workshop")
local World = require("../src/server/World")
local TownSquare = require("../src/shared/TownSquare")
local HubEvents = require("../src/shared/HubEvents")
local HubCircuit = require("../src/shared/HubCircuit")
local RoadClear = require("../src/shared/RoadClear")
local Places = require("../src/shared/Places")
local BV = require("../src/shared/BuildVotes")
local Votes = require("../src/server/BuildVotes")

local function expect(cond, what)
	if not cond then
		error(what, 2)
	end
end
local function expectEq(a, b, what)
	if a ~= b then
		error(`{what}: expected {tostring(b)}, got {tostring(a)}`, 2)
	end
end

local function build(over)
	local b = W.starter()
	b.name = "Little Red"
	for k, v in over or {} do
		b[k] = v
	end
	return b
end

-- A server with a clock and stores in memory; at the shop, level 50, rich.
local function make(opts)
	opts = opts or {}
	local t = { now = 1000, store = {}, serial = 0, coins = opts.coins or 1e9, gems = opts.gems or 1e6, level = opts.level or 50, near = true, ready = true, cars = {}, shared = {}, spent = 0, refunds = 0, failStore = false, filter = opts.filter }
	t.server = Server.new({
		now = function()
			return t.now
		end,
		read = function(key)
			if t.failStore then
				return false
			end
			return t.store[key]
		end,
		update = function(key, fn)
			if t.failStore then
				return false
			end
			local v = fn(t.store[key])
			if v ~= nil then
				t.store[key] = v
			end
			return true
		end,
		serial = function()
			t.serial += 1
			return t.serial
		end,
		ready = function()
			return t.ready
		end,
		level = function()
			return t.level
		end,
		spend = function(_, coins)
			if t.coins < coins then
				return false
			end
			t.coins -= coins
			t.spent += coins
			return true
		end,
		spendGems = function(_, gems)
			if t.gems < gems then
				return false
			end
			t.gems -= gems
			return true
		end,
		refund = function(_, coins, gems)
			t.coins += coins
			t.gems += gems
			t.refunds += 1
		end,
		addCar = function(_, model, color, b)
			local uid = `u{#t.cars + 1}`
			table.insert(t.cars, { uid = uid, model = model, color = color, build = b })
			return uid
		end,
		setBuild = function(_, uid, b)
			for _, c in t.cars do
				if c.uid == uid then
					c.build = b
					return true
				end
			end
			return false
		end,
		dropCar = function(_, uid)
			for i, c in t.cars do
				if c.uid == uid then
					table.remove(t.cars, i)
					return true
				end
			end
			return false
		end,
		cars = function()
			return t.cars
		end,
		near = function()
			return t.near
		end,
		filter = t.filter,
		share = function(b)
			table.insert(t.shared, b)
		end,
	})
	return t
end

return function(test)
	test("workshop: the parts and prices are Kegan's (audit 2)", function()
		local bodies = { { "hatch", 5, 5000 }, { "pickup", 5, 5000 }, { "van", 6, 7000 }, { "coupe", 8, 9000 }, { "roadster", 8, 9000 }, { "muscle", 10, 12000 }, { "offroad", 12, 15000 }, { "rally", 14, 18000 }, { "hotrod", 17, 24000 }, { "wedge", 20, 30000 }, { "super", 28, 45000 } }
		expectEq(#W.BODIES, 11, "eleven bodies")
		for i, w in bodies do
			local b = W.BODIES[i]
			expect(b.id == w[1] and b.level == w[2] and b.price == w[3], `{w[1]} is level {w[2]} for {w[3]}`)
			expectEq(#b.roofs, 3, `{w[1]} has three roofs`)
			expectEq(b.fronts[1], "stock", `{w[1]}'s own front comes first`)
			expect(W.hood(b.hood), `{w[1]} comes with one of the hoods`)
			for _, r in b.roofs do
				expect(W.ROOFS[b.id][r], `{w[1]}'s roof {r} has a name`)
			end
		end
		local engines = { { "four", 1, 0 }, { "turbo4", 6, 6000 }, { "v6", 10, 14000 }, { "v8", 16, 32000 }, { "electric", 20, 55000 }, { "ttv8", 26, 70000 }, { "v12", 32, 120000 } }
		for i, w in engines do
			local e = W.ENGINES[i]
			expect(e.id == w[1] and e.level == w[2] and e.price == w[3], `engine {w[1]}`)
		end
		local tyres = { { "street", 1, 0 }, { "sport", 8, 4000 }, { "race", 16, 15000 }, { "slicks", 28, 35000 } }
		for i, w in tyres do
			local p = W.TYRES[i]
			expect(p.id == w[1] and p.level == w[2] and p.price == w[3], `tyres {w[1]}`)
		end
		local panels = { { "steel", 1, 0 }, { "alloy", 12, 8000 }, { "carbon", 24, 30000 } }
		for i, w in panels do
			local p = W.PANELS[i]
			expect(p.id == w[1] and p.level == w[2] and p.price == w[3], `panels {w[1]}`)
		end
		expect(W.RENAME == 2500 and W.SLOT_COINS == 25000 and W.SLOT_GEMS == 100 and W.SLOTS_MAX == 3, "rename 2,500, slots 25,000 coins then 100 gems, 3 at most")
		expectEq(W.NAME_LEN, 18, "names up to 18 letters")
		expectEq(#W.STEPS, 10, "ten steps")
		for id, price in { own = 0, flat = 0, scoop = 1500, vents = 1500, engine = 4000 } do
			expectEq(W.part(`hood:{id}`), price, `hood {id}`)
		end
		for id, price in { none = 0, roof = 2000, stripes = 2000, split = 2000, hood = 2000 } do
			expectEq(W.part(`tone:{id}`), price, `two-tone {id}`)
		end
	end)

	test("workshop: the best build stays under the showroom's best (PI 85, below 91)", function()
		local best = 0
		for _, b in W.BODIES do
			for _, e in W.ENGINES do
				for _, t in W.TYRES do
					for _, p in W.PANELS do
						best = math.max(best, W.pi(build({ body = b.id, engine = e.id, tyres = t.id, panels = p.id })))
					end
				end
			end
		end
		expectEq(best, 85, "top build PI")
		local top = build({ body = "super", engine = "v12", tyres = "slicks", panels = "carbon" })
		expectEq(W.level(top), 32, "the top build races from level 32")
		expectEq(W.value(top), 45000 + 120000 + 35000 + 30000, "its value is its parts")
	end)

	test("workshop: builds are checked, cleaned and priced against the shelf", function()
		expectEq(W.check(build()), nil, "the starter is whole")
		expectEq(W.check(build({ body = "tank" })), "body", "no such body")
		expectEq(W.check(build({ body = "pickup", front = "round" })), "front", "the pickup has no round eyes")
		expectEq(W.check(build({ roof = "x" })), "roof", "no such roof")
		expectEq(W.check(build({ engine = "rocket" })), "engine", "no such engine")
		expectEq(W.check("hi"), "build", "not a table")
		local c = W.clean(build({ color = "red", extra = true }))
		expect(c and c.color == W.COLORS[1] and c.extra == nil, "bad colours and extra fields go")
		expectEq(W.cost(build()), 5000, "the starter costs its body")
		expectEq(W.cost(build(), { ["body:hatch"] = true }), 0, "a body on the shelf is free")
		local b = build({ front = "round", back = "wing", roof = "f", engine = "turbo4" })
		expectEq(W.cost(b), 5000 + 1500 + 2000 + 2000 + 6000, "looks pieces and the engine add up")
		expectEq(W.cleanName("  Big   Red!  "), "Big Red!", "names are trimmed")
		expectEq(W.cleanName(string.rep("a", 19)), nil, "19 letters is too long")
		expectEq(W.cleanName("<>"), nil, "nothing left is no name")
		local key, lv = W.reach(build({ engine = "v12" }), 20)
		expect(key == "engine:v12" and lv == 32, "the V12 waits for level 32")
		expectEq(W.number(42), "No. 0042", "car numbers")
		expect(W.isCustom("cw:7") and not W.isCustom("cw_hatch_n") and not W.isCustom("gt"), "custom ids")
	end)

	test("workshop: hoods and two-tones, and builds from before them", function()
		local old = build({ body = "muscle" })
		old.hood, old.tone, old.color2 = nil, nil, nil
		expectEq(W.check(old), nil, "an older build is whole")
		expectEq(W.cost(old), 12000, "and costs what it did")
		local c = W.clean(old)
		expect(c.hood == "scoop" and c.tone == "none" and c.color2 == W.COLOR2, "it wears its body's own hood, in one color")
		expectEq(W.cost(c), 12000, "a body's own hood is free")
		expectEq(W.cost(build({ body = "muscle", hood = "vents", tone = "split" })), 12000 + 1500 + 2000, "a new hood and a two-tone add up")
		expectEq(W.cost(build({ hood = "scoop" })), 5000 + 1500, "a scoop costs on a body that comes without")
		expectEq(W.cost(build({ body = "hotrod" })), 24000, "the hot rod's engine is its own")
		expectEq(W.check(build({ hood = "jet" })), "hood", "no such hood")
		expectEq(W.check(build({ tone = "dots" })), "tone", "no such two-tone")
		expectEq(W.clean(build({ tone = "roof", color2 = "#123456" })).color2, W.COLOR2, "only the shop's paints for the second color")
		expectEq(W.clean(build({ tone = "roof", color2 = "#212121" })).color2, "#212121", "a paint of the shop's stays")
		expect(W.hooded({ "cowl" }) and not W.hooded({ "gtwing" }) and not W.hooded(nil), "hood mods")
	end)

	test("workshop: every body, front, back and roof has a drawing in the car tools", function()
		-- tools/workshop/cars.mjs makes "cw_<body>_<roof>" for each, with these fronts and backs.
		local f = io and io.open and io.open("tools/workshop/cars.mjs")
		if not f then
			return
		end
		local src = f:read("*a")
		f:close()
		for _, b in W.BODIES do
			expect(string.find(src, `{b.id}:`, 1, true) or string.find(src, `'{b.id}'`, 1, true), `{b.id} is drawn`)
		end
		for id in W.FRONTS do
			expect(string.find(src, id, 1, true), `front {id} is drawn`)
		end
		for _, b in W.BACKS do
			expect(string.find(src, b.id, 1, true), `back {b.id} is drawn`)
		end
		for _, h in W.HOODS do
			expect(string.find(src, `bonnet: '{h.id}'`, 1, true), `hood {h.id} is drawn`)
		end
		for _, t in W.TONES do
			expect(t.id == "none" or string.find(src, `tone: '{t.id}'`, 1, true), `two-tone {t.id} is drawn`)
		end
		for _, b in W.BODIES do
			expect(string.find(src, `key: '{b.id}', body: '{b.body}', bonnet: '{b.hood}'`, 1, true), `{b.id} is drawn with its own hood`)
		end
	end)

	test("workshop: the shop sits in its spare cell, clear of the roads, the meet lot and the circuit", function()
		expectEq(TownSquare.spare(1, 1), true, "cell (1, 1) is spare")
		local half = World.PITCH / 2
		local cx, cz = World.PITCH, World.PITCH
		for _, h in Sparkplug.holes() do
			expect(h[1] >= cx - half + 25 and h[2] <= cx + half - 25 and h[3] >= cz - half + 25 and h[4] <= cz + half, "a hole leaves the cell or sits on a road")
		end
		expectEq(Sparkplug.ROAD_LINE, cz - half, "its road is the cell's -z ring road")
		expectEq(Sparkplug.ROAD_LINE, HubCircuit.ROAD_LINE, "the same ring road as the circuit's gaps")
		for _, g in Sparkplug.kerbGaps() do
			expectEq(g[1], 1, "the opening is on the road's +z kerb")
			expect(g[2] > cx - half + 25 and g[3] < cx + half - 25, "the opening is between the crossroads")
			for _, hg in HubCircuit.kerbGaps() do
				expect(g[3] < hg[2] or g[2] > hg[3], "the circuit's opening is elsewhere")
			end
		end
		for x = cx - half, cx + half, 20 do
			for z = cz - half, cz + half, 20 do
				if Sparkplug.covers(x, z, 0) then
					expect(not HubEvents.onLot(x, z, 0), "on the meet lot")
					expect(not HubCircuit.covers(x, z, 0), "on the circuit")
				end
			end
		end
		expect(RoadClear.blocked(Sparkplug.CX, Sparkplug.CZ, 0), "trees keep off the shop")
	end)

	test("workshop: the lifts, the warp spot and the Warp menu's place", function()
		local lifts = Sparkplug.lifts()
		expectEq(#lifts, 3, "three lifts")
		for i, l in lifts do
			expectEq(Sparkplug.onLift(l[1], l[2]), i, `lift {i}'s middle is on it`)
		end
		local w = Sparkplug.warpSpot()
		expectEq(Sparkplug.onLift(w.x, w.z), nil, "the warp spot is off the lifts")
		expect(Sparkplug.covers(w.x, w.z, 0), "the warp spot is on the apron")
		expect(w.z < Sparkplug.CZ + Sparkplug.FRONT and w.z > Sparkplug.ROAD_KERB, "the warp spot is out front")
		expect(Sparkplug.near(w.x, w.z), "the warp spot counts as at the shop")
		expect(not Sparkplug.near(Sparkplug.CX, Sparkplug.CZ - 400), "far away isn't")
		local found = false
		for _, p in Places.LIST do
			if p.id == "sparkplug" then
				found = p.warp == true
			end
		end
		expect(found, "Sparkplug Customs is a Warp place")
		local s = Places.spot("sparkplug")
		expect(s and s.x == w.x and s.z == w.z, "Warp lands on the apron")
	end)

	test("workshop: a build becomes its own car (data and drawing)", function()
		local base = { cw_hatch_f = { 1, 2, 3 }, ["kit:cw_hatch_f:front:round"] = { 4 }, ["kit:cw_hatch_f:back:wing"] = { 5, 6 }, ["mod:cw_hatch_f:spoiler"] = { 7 }, ["mod:cw_hatch_f:cowl"] = { 7 }, ["kit:cw_hatch_f:hood:vents"] = { 8 }, ["kit:cw_hatch_f:tone:split"] = { { "m", [12] = 1 } } }
		local Catalog = { MODELS = base, LOOKS = { { color = "#0000fe" } }, MOD_DROPS = { cw_hatch_f = { cowl = { 1 } }, ["kit:cw_hatch_f:back:wing"] = { spoiler = { 2 } } }, WHEELS = { cw_hatch_f = "w" }, TRIM = { cw_hatch_f = { tint = { 2 } }, ["kit:cw_hatch_f:front:round"] = { lights = { 1 } } } }
		local data = { carDef = function(id)
			return { id = id, name = "plain" }
		end, MODS = { { id = "cowl", slot = "hood" }, { id = "spoiler", slot = "spoiler" } } }
		CustomCars.install(data, Catalog)
		local b = build({ roof = "f", front = "round", back = "wing", serial = 42, name = "" })
		local model = CustomCars.register(b)
		expectEq(model, "cw:42", "its id")
		local d = data.carDef("cw:42")
		expect(d.custom and d.pack and d.roll, "never sold, rolled or listed")
		expectEq(d.name, "Hatch No. 0042", "an unnamed build goes by its body and number")
		expectEq(d.unlockLevel, 5, "licensed from its highest part")
		expectEq(data.carDef("gt").name, "plain", "other cars are untouched")
		local parts = Catalog.MODELS["cw:42"]
		expectEq(#parts, 6, "core, front and back")
		expectEq(parts[4], 4, "the front after the core")
		expectEq(Catalog.WHEELS["cw:42"], "w", "the base's wheels")
		expectEq(Catalog.TRIM["cw:42"].lights[1], 4, "the front's trim moved past the core")
		expectEq(Catalog.MODELS["mod:cw:42:spoiler"][1], 7, "the base's mods fit")
		expectEq(CustomCars.register(build({ serial = 0 })), nil, "no number, no car")
		-- A hood and a two-tone on it: the hood after the back, then the second color's pieces.
		CustomCars.register(build({ roof = "f", front = "round", back = "wing", hood = "vents", tone = "split", color2 = "#212121", serial = 43 }))
		local two = Catalog.MODELS["cw:43"]
		expectEq(#two, 8, "core, front, back, hood and two-tone")
		expectEq(two[7], 8, "the hood after the back")
		expectEq(Catalog.HOOD_PARTS["cw:43"][1], 7, "and known as the hood's, for custom panel paint")
		expectEq(Catalog.LOOKS[two[8][12]].tone, "#212121", "the two-tone in the second color")
		expectEq(base["kit:cw_hatch_f:tone:split"][1][12], 1, "the shop's own piece is left alone")
		expectEq(table.concat(Catalog.MOD_DROPS["cw:43"].cowl, ","), "1,7", "a hood mod takes the hood's place")
		expectEq(table.concat(Catalog.MOD_DROPS["cw:43"].spoiler, ","), "6", "a garage wing takes the back's own wing away")
		expectEq(table.concat(Catalog.MOD_DROPS.cw_hatch_f.cowl, ","), "1", "on that build alone")
	end)

	test("workshop: a new build is paid for, numbered, kept and shared", function()
		local t = make()
		local r, why = t.server:build(1, build({ front = "round" }))
		expect(r, `built ({why})`)
		expectEq(r.model, "cw:1", "the first car number")
		expectEq(r.spent, 6500, "body and front")
		expectEq(#t.cars, 1, "in the garage")
		expectEq(t.cars[1].build.serial, 1, "the car carries its build")
		expectEq(#t.shared, 1, "shared for every screen")
		local rec = t.store.u_1
		expect(rec.shelf["body:hatch"] and rec.shelf["front:round"] and not rec.shelf["engine:four"], "bought parts on the shelf, free ones not")
		expect(rec.built.hatch, "the hatch counts as built")
		expect(rec.cars["1"], "the record keeps a copy")
		-- One slot: a second new build waits for another.
		t.now += 1
		local _, w2 = t.server:build(1, build())
		expectEq(w2, "slots", "one slot to start")
	end)

	test("workshop: refits pay only for new parts and renames", function()
		local t = make({ filter = function(_, s)
			return s
		end })
		local r = t.server:build(1, build())
		t.now += 1
		local spent = t.spent
		local r2 = t.server:build(1, build({ engine = "turbo4" }), r.uid)
		expect(r2 and r2.uid == r.uid and r2.model == r.model, "the same car")
		expectEq(t.spent - spent, 6000, "just the engine")
		t.now += 1
		local paid = t.spent
		local none, early = t.server:build(1, build({ name = "Big Red" }), r.uid)
		expect(none == nil, "not a second name yet")
		expectEq(early, "name wait 58", "one new name a minute")
		expectEq(t.spent, paid, "and nothing paid")
		t.now += 60
		local r3 = t.server:build(1, build({ name = "Big Red" }), r.uid)
		expectEq(r3.spent, 2500, "a rename costs 2,500")
		t.now += 1
		local r4 = t.server:build(1, build({ name = "Big Red", engine = "four" }), r.uid)
		expectEq(r4.spent, 0, "back to a part on the shelf: free")
		expectEq(t.cars[1].build.name, "Big Red", "renamed")
		expectEq(#t.cars, 1, "still one car")
	end)

	test("workshop: the server says no to what a screen shouldn't do", function()
		local t = make({ level = 10 })
		local _, why = t.server:build(1, build({ engine = "v12" }))
		expectEq(why, "level", "level 10 can't fit a V12")
		t.now += 1
		t.near = false
		_, why = t.server:build(1, build())
		expectEq(why, "far", "only at the shop")
		t.near = true
		t.now += 1
		_, why = t.server:build(1, build({ name = "" }))
		expectEq(why, "name", "a name is needed")
		t.now += 1
		_, why = t.server:build(1, build({ body = "pickup", front = "round" }))
		expectEq(why, "build", "pieces from another body")
		t.now += 0.1
		_, why = t.server:build(1, build())
		expectEq(why, "slow down", "not twice at once")
		t.now += 1
		_, why = t.server:build(1, build(), "someone-elses")
		expectEq(why, "none", "only your own cars")
		local poor = make({ coins = 100 })
		_, why = poor.server:build(1, build())
		expectEq(why, "coins", "not enough coins")
		expectEq(#poor.cars, 0, "nothing built")
		local rude = make({ filter = function()
			return "####"
		end })
		_, why = rude.server:build(1, build())
		expectEq(why, "filter", "filtered names")
		expectEq(rude.spent, 0, "nothing paid for a filtered name")
		-- The store failing after paying gives it all back.
		local shaky = make()
		shaky.server:load(1)
		shaky.failStore = true
		_, why = shaky.server:build(1, build())
		expectEq(why, "busy", "the store failed")
		expectEq(shaky.coins, 1e9, "refunded")
		expectEq(#shaky.cars, 0, "no car")
	end)

	test("workshop: a garage spoiler and a back piece don't go together", function()
		local t = make()
		local r = t.server:build(1, build())
		t.cars[1].mods = { "gtwing" }
		t.now += 1
		local _, why = t.server:build(1, build({ back = "wing" }), r.uid)
		expectEq(why, "spoiler", "take the spoiler off first")
		t.now += 1
		expect(t.server:build(1, build({ engine = "turbo4" }), r.uid), "other refits are fine")
		expect(W.spoilered({ "gtwing" }) and not W.spoilered({ "chrome" }) and not W.spoilered(nil), "spoiler mods")
	end)

	test("workshop: a garage hood mod and a new hood don't go together", function()
		local t = make()
		local r = t.server:build(1, build())
		t.cars[1].mods = { "cowl" }
		t.now += 1
		local _, why = t.server:build(1, build({ hood = "engine" }), r.uid)
		expectEq(why, "hood", "take the hood mod off first")
		t.now += 1
		expect(t.server:build(1, build({ tone = "roof" }), r.uid), "other refits are fine")
	end)

	test("workshop: scrapping keeps the parts; slots cost coins then gems", function()
		local t = make()
		local r = t.server:build(1, build({ engine = "turbo4" }))
		t.now += 1
		expect(t.server:scrap(1, r.uid), "scrapped")
		expectEq(#t.cars, 0, "out of the garage")
		expect(t.store.u_1.shelf["engine:turbo4"], "the engine stays on the shelf")
		expectEq(t.store.u_1.cars["1"], nil, "the record forgets the build")
		t.now += 1
		local r2 = t.server:build(1, build({ engine = "turbo4" }))
		expectEq(r2.spent, 0, "building it again is free")
		expectEq(r2.model, "cw:2", "with a new number")
		t.now += 1
		local coins, gems = t.coins, t.gems
		expectEq(t.server:slot(1), 2, "second slot")
		expectEq(coins - t.coins, 25000, "for 25,000 coins")
		t.now += 1
		expectEq(t.server:slot(1), 3, "third slot")
		expectEq(gems - t.gems, 100, "for 100 gems")
		t.now += 1
		local _, why = t.server:slot(1)
		expectEq(why, "slots", "three at most")
		t.now += 1
		expect(t.server:build(1, build()), "a second car in the new slot")
		local v = t.server:view(1)
		expectEq(#v.cars, 2, "view lists both")
		expectEq(v.slots, 3, "and the slots")
	end)
	test("workshop: the server counts votes only for builds, onto this server's wall", function()
		local a = CustomCars.register({ body = "coupe", roof = "n", front = "stock", back = "clean", engine = "four", tyres = "street", panels = "steel", name = "Vote One", serial = 9801 })
		local b = CustomCars.register({ body = "hatch", roof = "f", front = "round", back = "wing", engine = "four", tyres = "street", panels = "steel", name = "Vote Two", serial = 9802 })
		assert(a and b, "both builds register")
		Votes.add("kaze", 9, 11, "Shop") -- a showroom car: no wall place
		Votes.add(a :: string, 2, 11, "Ana")
		Votes.add(b :: string, 1, 12, "Ben")
		Votes.add(b :: string, 3, 12, "Ben") -- the Car Meet's ❤ then Car of the Night's 🔥
		Votes.add(a :: string, -4, 11, "Ana") -- nonsense is ignored
		local wall = Votes.wall()
		expectEq(#wall, 2, "two builds on the wall")
		expectEq(wall[1].model, b, "most votes first")
		expectEq(wall[1].n, 4, "votes add up")
		expectEq(wall[1].by, "Ben", "with who built it")
		expectEq(wall[2].model, a, "then the next")
		assert(wall[1].build and wall[1].build.name == "Vote Two", "the build comes along (its name for the card)")
	end)

	test("workshop: build votes make the Build Wall and Build of the Week", function()
		-- Weeks start Monday 00:00 UTC (5 Jan 1970 was a Monday).
		local monday = 4 * 86400
		expectEq(BV.week(monday), 0, "a Monday starts week 0")
		expectEq(BV.week(monday - 1), -1, "the Sunday before is the week before")
		expectEq(BV.week(monday + 7 * 86400 - 1), 0, "the next Sunday night is still week 0")
		expectEq(BV.weekEnds(0), monday + 7 * 86400, "week 0 ends a week on")
		local rec = BV.add(nil, "cw:7", 3, 11, "Ana", { serial = 7, name = "Red" })
		rec = BV.add(rec, "cw:3", 3, 12, "Bo", { serial = 3, name = "Blue" })
		rec = BV.add(rec, "cw:9", 1, 13, "Cy", nil)
		rec = BV.add(rec, "cw:7", 1, 11, "Ana", nil)
		local rows = BV.rank(rec.cars)
		expectEq(rows[1].model, "cw:7", "most votes first")
		expectEq(rows[1].n, 4, "votes add up")
		expectEq(rows[1].build.name, "Red", "a vote with no build keeps the one it had")
		expectEq(rows[2].model, "cw:3", "then the next")
		expect(BV.winner(rec) == nil, "under 5 votes: no Build of the Week")
		rec = BV.add(rec, "cw:3", 2, 12, "Bo", nil)
		expectEq(BV.winner(rec).model, "cw:3", "a tie goes to the lower number")
		for k = 1, BV.KEEP + 20 do
			rec = BV.add(rec, `cw:{1000 + k}`, 1, 99, "X", nil)
		end
		local n = 0
		for _ in rec.cars do
			n += 1
		end
		expectEq(n, BV.KEEP, "only the most voted are kept")
		expect(rec.cars["cw:3"] and rec.cars["cw:7"], "the leaders stay")
		-- The wall and podium stand on the apron, clear of the bay lanes and the walk-in parking.
		local Wl = Sparkplug.WALL
		expect(Wl.x0 > Sparkplug.BAYS[#Sparkplug.BAYS] + Sparkplug.BAY_W / 2 + 4, "the wall is clear of bay 3's lane")
		expect(Wl.z1 < Sparkplug.FRONT, "the wall stands out front")
		local P = Sparkplug.PODIUM
		expect(P.x + P.d / 2 < Sparkplug.BAYS[1] - Sparkplug.BAY_W / 2, "the podium is clear of bay 1's lane")
		expectEq(#Wl.slots, BV.WALL, "a turntable for each wall car")
		expect(Sparkplug.covers(Sparkplug.toWorld(P.x, P.z)), "the podium is in the shop's ground")
	end)
end
