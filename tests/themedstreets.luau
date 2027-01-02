--!nocheck
-- Tests for Themed Streets (shared/ThemedStreets, Kegan 2027-01-02): his numbers, which shops make a
-- street, the extra pay through every way of collecting, and where the arches stand.

local Towns = require("../src/server/Towns")
local Js = require("../src/shared/Game/__js")
local Themed = require("../src/shared/ThemedStreets")

return function(test)
	local now = 1766491200000
	Js.setClock(function()
		return now
	end)
	local data = require("../src/shared/Game/data")
	local store = require("../src/shared/Game/store")
	local merge = require("../src/shared/Game/merge")
	local MODS = { data = data, merge = merge, placement = require("../src/shared/Game/placement"), store = store, lualib = require("../src/shared/Game/lualib_bundle") }

	-- A road along x at z = 10 (or along z), from a to b.
	local function road(a: number, b: number, line: number?, along: string?): { string }
		local out = {}
		for i = a, b do
			table.insert(out, if along == "z" then `{line or 10},{i}` else `{i},{line or 10}`)
		end
		return out
	end
	local function join(...): { string }
		local out = {}
		for _, l in { ... } do
			for _, k in l do
				table.insert(out, k)
			end
		end
		return out
	end
	local n = 0
	local function shop(def: string, x: number, z: number, more: any?): any
		n += 1
		local b = { uid = `b{n}`, def = def, x = x, z = z, level = 1 }
		for k, v in more or {} do
			b[k] = v
		end
		return b
	end
	-- Shops side by side on the road's north side (their fronts facing it).
	local function row(defs: { string }, from: number?): { any }
		local out, x = {}, from or 2
		for _, id in defs do
			local d = data.buildingDef(id)
			table.insert(out, shop(id, x, 10 - d.h))
			x += d.w
		end
		return out
	end
	local function with(fn: () -> ())
		Themed.apply(MODS)
		local ok, err = pcall(fn)
		Themed._undo()
		if not ok then
			error(err, 0)
		end
	end
	local function only(buildings, roads)
		local f = Themed.find(buildings, roads)
		assert(#f.streets == 1, `one street, got {#f.streets}`)
		return f.streets[1]
	end

	test("themedstreets: Kegan's numbers, and every shop has one theme", function()
		assert(Themed.pay(2) == 0 and Themed.pay(3) == 0.1 and Themed.pay(4) == 0.1 and Themed.pay(5) == 0.2 and Themed.pay(9) == 0.2, "3 for +10%, 5 for +20%")
		assert(Themed.payText(0.1) == "+10%" and Themed.payText(0.2) == "+20%", "words")
		local seen = {}
		for _, t in Themed.THEMES do
			assert(#t.shops >= 5, t.name)
			for _, id in t.shops do
				assert(data.buildingDef(id) and data.buildingDef(id).id == id, `{id} is a building`)
				assert(not seen[id], `{id} is in one theme`)
				seen[id] = true
			end
		end
		for _, d in data.BUILDINGS do
			if d.jobSeconds and (d.kind == "business" or d.kind == "parts") and not d.event and d.id ~= "haunted" then
				assert(seen[d.id], `{d.id} has no theme`)
			end
		end
	end)

	test("themedstreets: three different shops near each other on one road", function()
		with(function()
			local r = road(0, 20)
			local st = only(row({ "pizza", "donut", "burger" }), r)
			assert(st.pay == 0.1 and #st.defs == 3 and st.theme.id == "tasty", "a Tasty Street")
			assert(only(row({ "pizza", "donut", "burger", "coffee", "diner" }), r).pay == 0.2, "five is +20%")
			assert(only(row({ "pizza", "pizza", "donut" }), r).pay == 0, "the same shop twice counts once")
			assert(only(row({ "pizza", "donut" }), r).pay == 0, "two aren't enough")
			-- Across the road, and with other things between.
			local both = { shop("pizza", 2, 9), shop("donut", 3, 11), shop("burger", 2, 11), shop("tires", 3, 9) }
			local f = Themed.find(both, r)
			assert(f.of[both[1].uid].pay == 0.1 and f.of[both[3].uid] == f.of[both[2].uid], "both sides of the road")
			assert(f.of[both[4].uid].theme.id == "motor" and f.of[both[4].uid].pay == 0, "the tire shop is no food shop")
			-- Too far apart; off the road; on another road; the road broken between.
			local far = { shop("pizza", 2, 9), shop("donut", 3, 9), shop("burger", 4 + Themed.GAP, 9) }
			assert(only(far, r).pay == 0.1, "the most tiles between")
			far[3].x += 1
			far = table.clone(far)
			assert(#Themed.find(far, r).streets == 2, "one more is another street")
			assert(only({ shop("pizza", 2, 9), shop("donut", 3, 9), shop("burger", 4, 5) }, r).pay == 0, "off the road")
			assert(#Themed.find({ shop("pizza", 2, 9), shop("donut", 3, 9), shop("burger", 5, 9) }, join(road(0, 3), road(5, 9))).streets == 2, "a gap in the road")
		end)
	end)

	test("themedstreets: avenues, roads the other way, turned and merged shops", function()
		with(function()
			local avenue = join(road(0, 20, 10), road(0, 20, 11))
			local st = only({ shop("pizza", 2, 9), shop("donut", 3, 9), shop("burger", 3, 12) }, avenue)
			assert(st.pay == 0.1 and st.lanes == 2 and st.line == 10, "an avenue's two sides are one street")
			local down = road(0, 20, 10, "z")
			st = only({ shop("pizza", 9, 2), shop("donut", 9, 3), shop("burger", 11, 4) }, down)
			assert(st.axis == "z" and st.pay == 0.1, "a road along z")
			-- Turned away from the road on purpose: it isn't on it.
			assert(only({ shop("pizza", 2, 9), shop("donut", 3, 9), shop("burger", 4, 9, { rot = 2 }) }, road(0, 20)).pay == 0, "its back to the road")
			-- Four pizza places in one block count as one shop, and all four earn.
			local four = { shop("pizza", 2, 8, { merge = 2 }), shop("pizza", 3, 8), shop("pizza", 2, 9), shop("pizza", 3, 9), shop("donut", 4, 9), shop("burger", 5, 9) }
			st = only(four, road(0, 20))
			assert(st.pay == 0.1 and #st.uids == 6 and #st.defs == 3, `{#st.uids} earn, {#st.defs} kinds`)
			store.useGame.setState({ roads = road(0, 20) })
			assert(math.abs(merge.mergeBoosts(four):get(four[1].uid) - (data.mergeBonus(4) + 0.1)) < 1e-9, "on top of the merge bonus")
		end)
	end)

	test("themedstreets: every way of collecting pays it, and nobody else's shops do", function()
		with(function()
			local towns = Towns.new(store, function()
				return now
			end)
			local function opened(id: number, defs: { string })
				towns:open(id, nil)
				towns:_with(id, function(s)
					local list = row(defs)
					for _, b in list do
						b.jobEndsAt = now - 1000
						b.jobLevel = 1
					end
					store.useGame.setState({ tutorial = 99, level = 20, fuel = 50, coins = 0, parts = 0, buildings = list, roads = road(0, 20), cars = {} })
				end)
				return towns.states[id]
			end
			local function base(id: string): number
				return data.upgradePayout(data.buildingDef(id), 1)
			end
			local s = opened(1, { "pizza", "donut", "burger" })
			towns:run(1, "tapBuilding", s.buildings[2].uid)
			assert(towns.states[1].coins == math.floor(base("donut") * 1.1 + 0.5), `one tap: {towns.states[1].coins}`)
			towns:run(1, "collectAll")
			local all = math.floor(base("donut") * 1.1 + 0.5) + math.floor(base("pizza") * 1.1 + 0.5) + math.floor(base("burger") * 1.1 + 0.5)
			assert(towns.states[1].coins == all, `collect all: {towns.states[1].coins}, want {all}`)
			local two = opened(2, { "pizza", "donut", "tires" })
			towns:run(2, "tapBuilding", two.buildings[1].uid)
			assert(towns.states[2].coins == base("pizza"), "a town with no street is paid as before")
			-- A car shop's parts too, rounded.
			local three = opened(3, { "tires", "lube", "muffler", "parts", "brakes" })
			local want = math.floor(data.upgradePartsPayout(data.buildingDef("parts"), 1) * 1.2 + 0.5)
			towns:run(3, "tapBuilding", three.buildings[4].uid)
			assert(towns.states[3].parts == want, `parts: {towns.states[3].parts}, want {want}`)
			assert(data.driverPayout(data.buildingDef("pizza"), 1) == base("pizza"), "nothing left over after a tap")
		end)
	end)

	test("themedstreets: the preview says what a shop would join", function()
		with(function()
			local s = { buildings = row({ "pizza", "donut" }), roads = road(0, 20) }
			local st = Themed.preview(s, "burger", 4, 9)
			assert(st and st.pay == 0.1 and #st.defs == 3, "it would make the street")
			assert(Themed.preview(s, "burger", 4, 4) == nil, "not away from the road")
			assert(Themed.preview(s, "house", 4, 9) == nil, "a house has no theme")
			assert(#s.buildings == 2, "and the town is left alone")
			local moved = Themed.preview(s, "donut", 12, 9, nil, s.buildings[2].uid)
			assert(moved and #moved.defs == 1, "moved away it's on its own")
		end)
	end)

	test("themedstreets: arches stand clear of crossroads, doors and each other", function()
		with(function()
			local r = join(road(0, 20), road(4, 16, 6, "z"))
			local list = row({ "pizza", "donut", "burger", "coffee" })
			for _, b in row({ "icecream", "tacos", "diner" }, 7) do
				table.insert(list, b)
			end
			for _, b in { shop("tires", 2, 11), shop("lube", 3, 11), shop("carwash", 7, 11), shop("muffler", 9, 11) } do
				table.insert(list, b)
			end
			local stands = Themed.stands(list, r)
			local arches = 0
			local has = {}
			for _, k in r do
				has[k] = true
			end
			for i, a in stands do
				arches += if a.kind == "arch" then 1 else 0
				assert(a.axis == "x" and a.z == 10 and a.x % 1 == 0.5, "between two tiles, mid road")
				for _, t in { a.x - 0.5, a.x + 0.5 } do
					assert(has[`{t},10`] and not has[`{t},9`] and not has[`{t},11`], `{a.kind} at {a.x} is on a crossroads`)
				end
				for j = 1, i - 1 do
					assert(math.abs(stands[j].x - a.x) >= 1, "two in one place")
				end
			end
			assert(arches >= 3, `both streets have arches, got {arches}`)
			assert(#Themed.stands(row({ "pizza", "donut" }), road(0, 20)) == 0, "no street, no arch")
			local back = Themed.read(Themed.publish(list, r))
			assert(#back == #stands and back[1].x == stands[1].x and back[1].theme == stands[1].theme and back[1].lanes == stands[1].lanes, "there and back")
			assert(#Themed.read("") == 0 and #Themed.read(nil) == 0, "nothing to read")
		end)
	end)

	test("themedstreets: every line is in Spanish and Portuguese", function()
		local Extra = require("../src/shared/I18nExtra")
		for _, l in { "es", "pt" } do
			for _, t in Themed.THEMES do
				assert(Extra[l][`Add different {t.kind} to this street`], `{l}: {t.kind}`)
			end
			for _, s in Themed.STEPS do
				assert(Extra[l][`Every shop on it earns {Themed.payText(s.pay)} coins`], `{l}: {s.pay}`)
			end
			assert(Extra[l]["Move it next to a road"], l)
		end
	end)

	test("themedstreets: what the shop marks", function()
		with(function()
			local s = { buildings = row({ "pizza", "donut" }), roads = road(0, 20) }
			local w = Themed.wanted(s)
			assert(w.burger and w.burger.id == "tasty" and not w.pizza and not w.tires, "the food shops that would make it")
			assert(next(Themed.wanted({ buildings = row({ "pizza" }), roads = road(0, 20) })) == nil, "not with one shop")
			assert(next(Themed.wanted({ buildings = row({ "pizza", "donut", "burger", "coffee", "tacos" }), roads = road(0, 20) })) == nil, "nor once it's full")
		end)
	end)
end
