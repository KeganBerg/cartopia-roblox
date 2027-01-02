--!nocheck
-- Tests for the crew headquarters: the fund, levels, prizes and show cars (shared/CrewHQ,
-- server/CrewHQ, server/HQDesk).

local Rules = require("../src/shared/CrewHQ")
local CrewHQ = require("../src/server/CrewHQ")
local Decor = require("../src/shared/CrewDecor")
local Desk = require("../src/server/HQDesk")
local Row = require("../src/server/CrewRow")

local function expectEq(a, b, what)
	if a ~= b then
		error(`{what}: expected {tostring(b)}, got {tostring(a)}`, 2)
	end
end

-- A store that can be told to fail: "before" (nothing written) or "after" (written, then an error).
local function fakeStore()
	local f = { data = {}, fail = nil, writes = 0 }
	local function copy(v)
		if type(v) ~= "table" then
			return v
		end
		local o = {}
		for k, x in v do
			o[k] = copy(x)
		end
		return o
	end
	f.api = {
		GetAsync = function(_, key)
			if f.readFail then
				error("down")
			end
			return copy(f.data[key])
		end,
		UpdateAsync = function(_, key, fn)
			if f.fail == "before" then
				error("down")
			end
			local v = fn(copy(f.data[key]))
			if v ~= nil then
				f.data[key] = copy(v)
				f.writes += 1
			end
			if f.fail == "after" then
				error("timed out")
			end
			return v
		end,
		RemoveAsync = function(_, key)
			f.data[key] = nil
		end,
	}
	return f
end

local function make()
	local w = { now = 1000, ids = 0, saves = 0, towns = {}, changed = 0 }
	w.store = fakeStore()
	w.hq = CrewHQ.new({
		clock = function()
			return w.now
		end,
		plain = function()
			return w.store.api
		end,
	})
	w.crew = { id = "c", members = { ["1"] = { name = "Ana" }, ["2"] = { name = "Ben" }, ["3"] = { name = "Cy" } } }
	w.roles = { [1] = "leader", [2] = "member", [3] = "co_leader" }
	w.earned = {}
	local turn
	local towns = {
		isOpen = function(_, id)
			return w.towns[id] ~= nil
		end,
		_with = function(_, id, fn)
			turn = w.towns[id]
			turn.toast = function(t)
				w.toast = t
			end
			return fn(turn)
		end,
	}
	w.desk = Desk.new({
		hq = w.hq,
		mine = function(id)
			return if w.roles[id] then { crew = w.crew, role = w.roles[id] } else nil
		end,
		towns = towns,
		store = { useGame = { setState = function(t)
			for k, v in t do
				turn[k] = v
			end
		end } },
		save = function()
			w.saves += 1
		end,
		newId = function()
			w.ids += 1
			return `id{w.ids}`
		end,
		weeks = function()
			return "w2", "w1"
		end,
		earned = function()
			return w.earned
		end,
		changed = function()
			w.changed += 1
		end,
		look = function(id, uid)
			return if uid == "mine" then { uid = uid, model = "roadster" } else nil
		end,
	})
	for id = 1, 3 do
		w.towns[id] = { coins = 5000000, bucks = 0 }
		w.desk:load(id, nil)
	end
	return w
end

return function(test)
	test("crew hq: Kegan's prices and prizes", function()
		local want = { { 50000, 6, 60, 5000, 100 }, { 250000, 10, 100, 10000, 250 }, { 1000000, 15, 160, 25000, 750 }, { 3000000, 20, 250, 50000, 2000 } }
		for i, l in Rules.LEVELS do
			for k, v in { l.cost, l.cars, l.items, l.min, l.gems } do
				expectEq(v, want[i][k], `{l.name} {k}`)
			end
		end
		expectEq(Rules.BONUS, 25000, "each goal and war")
	end)

	test("crew hq: chipping in moves coins from the town to the fund once", function()
		local w = make()
		local v = w.desk:handle(2, "hqChip", 5000)
		expectEq(v.fund, 5000, "the fund")
		expectEq(v.mine, 5000, "towards the Garage")
		expectEq(w.towns[2].coins, 4995000, "out of the town")
		expectEq(w.desk:toSave(2), nil, "nothing left owing")
		for _, bad in { 0, -5, 0.5, 0 / 0, math.huge, "100", false } do
			expectEq(w.desk:handle(2, "hqChip", bad), nil, `{tostring(bad)} isn't an amount`)
		end
		w.towns[2].coins = 10
		local r, no = w.desk:handle(2, "hqChip", 11)
		expectEq(r, nil, "can't afford it")
		expectEq(no, "coins", "why")
		expectEq(w.towns[2].coins, 10, "coins kept")
	end)

	test("crew hq: a store that fails gives the coins back, and a late success isn't counted twice", function()
		local w = make()
		w.store.fail = "before"
		local r, no = w.desk:handle(2, "hqChip", 5000)
		expectEq(r, nil, "not in")
		expectEq(no, "try again", "why")
		expectEq(w.towns[2].coins, 5000000, "handed back")
		-- Written, but the store said it wasn't: in once, and not handed back too.
		w.store.fail = "after"
		r = w.desk:handle(2, "hqChip", 5000)
		expectEq(r ~= nil, true, "in after all")
		expectEq(w.store.data["h:c"].fund, 5000, "once")
		expectEq(w.towns[2].coins, 4995000, "paid once")
	end)

	test("crew hq: the Rooftop's car waits until the game has it, then comes once", function()
		local w = make()
		w.towns[2].coins = 9000000
		for n = 1, 4 do
			w.desk:handle(2, "hqChip", Rules.LEVELS[n].cost)
			w.desk:handle(1, "hqOpen", n - 1)
		end
		expectEq(w.desk.states[2].got["4"] or #w.desk:pay(2, "c") > 0, true, "the Rooftop's prize")
		local cars, ready = {}, false
		w.desk.deps.car = function(id, model)
			if ready then
				table.insert(cars, `{id} {model}`)
			end
			return ready
		end
		w.desk:pay(2, "c")
		expectEq(w.desk:toSave(2).got.c4, nil, "not yet")
		ready = true
		w.desk:pay(2, "c")
		w.desk:load(2, w.desk:toSave(2))
		w.desk:pay(2, "c")
		expectEq(table.concat(cars, ","), "2 flagship", "once")
	end)

	test("crew hq: a server that dies mid chip-in settles it on the next one", function()
		local w = make()
		w.store.data["h:c"] = { v = 1, level = 0, fund = 700, ids = { "got" } }
		w.desk:load(1, { owed = { id = "lost", crew = "c", n = 300 } })
		w.desk:settle(1)
		expectEq(w.towns[1].coins, 5000300, "never got in: back to them")
		w.desk:load(1, { owed = { id = "got", crew = "c", n = 300 } })
		w.desk:settle(1)
		expectEq(w.towns[1].coins, 5000300, "got in: theirs no more")
		expectEq(w.desk:toSave(1), nil, "settled")
		-- While the store is down it's kept for later.
		w.desk:load(1, { owed = { id = "x", crew = "c", n = 300 } })
		w.store.readFail = true
		w.desk:settle(1)
		expectEq(w.desk:toSave(1).owed.id, "x", "still owing")
	end)

	test("crew hq: officers open levels, one at a time, out of the fund", function()
		local w = make()
		local _, no = w.desk:handle(1, "hqOpen", 0)
		expectEq(no, "hq fund", "not full yet")
		w.desk:handle(2, "hqChip", 60000)
		_, no = w.desk:handle(2, "hqOpen", 0)
		expectEq(no, "rank", "a member can't")
		local v = w.desk:handle(3, "hqOpen", 0)
		expectEq(v.level, 1, "the Garage")
		expectEq(v.fund, 10000, "the rest stays")
		expectEq(v.spaces, 6, "spaces")
		_, no = w.desk:handle(1, "hqOpen", 0)
		expectEq(no, "hq opened", "the second press opens nothing")
	end)

	test("crew hq: prizes go once ever to members who chipped in enough", function()
		local w = make()
		w.desk:handle(1, "hqChip", 4999)
		w.desk:handle(2, "hqChip", 5000)
		w.desk:handle(3, "hqChip", 50000)
		w.desk:handle(1, "hqOpen", 0)
		expectEq(w.towns[1].bucks, 0, "a coin short")
		local v = w.desk:handle(2, "hq")
		expectEq(v.paid[1], 1, "the Garage's prize")
		expectEq(w.towns[2].bucks, 100, "100 gems")
		w.desk:handle(2, "hq")
		expectEq(w.towns[2].bucks, 100, "once")
		-- Kept with the town: not again in another crew.
		w.desk:load(2, w.desk:toSave(2))
		w.desk:handle(2, "hq")
		expectEq(w.towns[2].bucks, 100, "not after a rejoin")
		expectEq(w.desk:title(2), nil, "no title yet")
		w.desk:handle(2, "hqChip", 250000)
		w.desk:handle(1, "hqOpen", 1)
		w.desk:handle(2, "hq")
		expectEq(w.towns[2].bucks, 350, "the Workshop's")
		expectEq(w.desk:title(2), "House Crew", "its title")
	end)

	test("crew hq: goals and wars add 25,000 each, once", function()
		local w = make()
		w.earned = { goal = { w2 = true, w0 = true }, war = { w1 = true } }
		expectEq(w.desk:handle(1, "hq").fund, 50000, "one goal, one war; old weeks don't count")
		expectEq(w.desk:handle(2, "hq").fund, 50000, "once")
	end)

	test("crew hq: show cars stand in order, members only, as many as fit", function()
		local w = make()
		local _, no = w.desk:handle(1, "hqCar", "mine")
		expectEq(no, "hq closed", "no Garage yet")
		w.desk:handle(1, "hqChip", 50000)
		w.desk:handle(1, "hqOpen", 0)
		_, no = w.desk:handle(1, "hqCar", "theirs")
		expectEq(no, "no car", "not their car")
		w.desk:handle(2, "hqCar", "mine")
		w.now += 5
		local v = w.desk:handle(1, "hqCar", "mine")
		expectEq(v.cars[1].name, "Ben", "first parked")
		expectEq(v.cars[2].name, "Ana", "then")
		v = w.desk:handle(2, "hqCar", false)
		expectEq(#v.cars, 1, "taken home")
		w.crew.members["1"] = nil
		w.now += 60
		expectEq(#w.desk:handle(2, "hq").cars, 0, "gone with its driver")
		-- Full.
		local hq = Rules.load({ level = 1 })
		local members = {}
		for i = 1, 8 do
			members[tostring(i)] = { name = `D{i}` }
			hq.cars[tostring(i)] = { car = {}, at = i }
		end
		expectEq(#Rules.parked(hq, members), 6, "six in a Garage")
	end)

	test("crew hq: what a newer version saved is kept", function()
		local w = make()
		w.store.data["h:c"] = { v = 9, level = 1, fund = 5, pool = { deep = true } }
		w.desk:handle(1, "hqChip", 10)
		expectEq(w.store.data["h:c"].pool.deep, true, "its new things")
		expectEq(w.store.data["h:c"].v, 9, "its version")
	end)

	test("crew hq: trophies are counted once each", function()
		local hq = Rules.load({ level = 1 })
		Rules.addBonus(hq, "goal", "w1", { "w1" })
		Rules.addBonus(hq, "goal", "w1", { "w1" })
		Rules.addBonus(hq, "war", "w1", { "w1" })
		expectEq(hq.done.goal, 1, "goals")
		expectEq(hq.done.war, 1, "wars")
	end)

	test("crew hq: hanging out pays once a day", function()
		local w = make()
		local before = w.towns[1].coins
		expectEq(w.desk:hung(1, "2027-01-02"), true, "paid")
		expectEq(w.desk:hung(1, "2027-01-02"), false, "not twice")
		expectEq(w.towns[1].coins - before, 5000, "coins")
		expectEq(w.towns[1].bucks, 25, "gems")
		local saved = w.desk:toSave(1)
		w.desk:load(1, saved)
		expectEq(w.desk:canHang(1, "2027-01-02"), false, "remembered")
		expectEq(w.desk:canHang(1, "2027-01-03"), true, "the next day")
	end)

	-- ---- Crew Row (server/CrewRow) ----
	local function row()
		local w = { now = 1000, hqs = {} }
		local function crew(id, ...)
			local members = {}
			for i, uid in { ... } do
				members[tostring(uid)] = { name = `D{uid}`, role = if i == 1 then "leader" else "member", at = i }
			end
			w.hqs[id] = Rules.load({ level = 1 })
			return { id = id, name = id, tag = id, emblem = "🐺", color = "#123456", members = members }
		end
		w.crew = crew
		w.row = Row.new({
			hq = { get = function(_, id)
				return w.hqs[id], true
			end },
			clock = function()
				return w.now
			end,
			facts = function()
				return { lift = 1, trophies = { wins = 2 } }
			end,
		})
		return w
	end

	test("crew row: a warehouse while a driver's here", function()
		local w = row()
		local a, b = w.crew("a", 1, 2), w.crew("b", 3)
		w.hqs.b.level = 0
		w.row:seen(1, a)
		w.row:seen(3, b)
		w.row:refresh({})
		expectEq(w.row:slotOf("a"), 1, "a has the first")
		expectEq(w.row:slotOf("b"), nil, "no headquarters, no warehouse")
		w.hqs.a.cars["1"] = { car = { model = "x" }, at = 1 }
		local look = w.row:look(1)
		expectEq(look.drivers[1].id, 1, "leader first")
		expectEq(look.lift.model, "x", "the top racer's car is on the lift")
		expectEq(look.trophies.wins, 2, "trophies")
		-- Gone once they leave, but not while someone's inside.
		w.row:seen(1, nil)
		w.row:refresh({ [1] = true })
		expectEq(w.row:slotOf("a"), 1, "someone's inside")
		w.row:refresh({})
		expectEq(w.row:slotOf("a"), nil, "freed")
	end)

	test("crew photo: who's in it, whose cars, who may take it", function()
		local w = row()
		local a = w.crew("a", 1, 2, 3)
		local hung = nil
		w.row.deps.hq.hang = function(_, _, photo)
			hung = photo
			return true
		end
		w.row:seen(1, a)
		w.row:seen(9, w.crew("b", 9))
		w.row:refresh({})
		for i = 1, 3 do
			w.hqs.a.cars[tostring(i)] = { car = { model = `m{i}` }, at = i }
		end
		expectEq(w.row:canSnap(1, 1), nil, "its own crew may")
		expectEq(w.row:canSnap(9, 1), "hq not yours", "others may not")
		w.row.snaps.a = w.now
		expectEq(w.row:canSnap(1, 1), "hq camera", "one at a time")
		local none, why = w.row:snap(1, { { id = 9, name = "D9", x = 0 } })
		expectEq(none, nil, "a visitor alone isn't a crew photo")
		expectEq(why, "hq nobody", "and says so")
		w.row:snap(1, { { id = 3, x = 4, a = "55", t = 1.5 }, { id = 9, x = 0 }, { id = 2, x = -4 } })
		expectEq(#hung.who, 2, "only the crew's own")
		expectEq(hung.who[1].id, 2, "as they stood")
		expectEq(hung.who[2].a, "55", "doing what they did")
		expectEq(hung.cars[1].model .. hung.cars[2].model, "m2m3", "their cars first")
		local many = {}
		for i = 1, 12 do
			many[i] = { id = i, name = "x", x = i }
		end
		expectEq(#Rules.photo(many, {}, 1).who, Rules.PHOTO.who, "no more than fit")
		expectEq(Rules.load({ photo = "junk" }).photo, nil, "junk is dropped")
	end)

	test("crew row: the seventh crew can still go in", function()
		local w = row()
		for i = 1, 7 do
			w.row:seen(i, w.crew(`c{i}`, i))
		end
		w.row:refresh({})
		expectEq(w.row:slotOf("c7"), nil, "all six taken")
		local c7 = w.row.crewOf[7]
		local busy = { [1] = true, [2] = true, [4] = true, [5] = true, [6] = true }
		expectEq(w.row:give(c7, busy, true), 3, "the empty one")
		busy[3] = true
		expectEq(w.row:give(w.row.crewOf[3], busy, true), nil, "all busy")
		-- Kept while they're on their way.
		expectEq(w.row:give(w.row.crewOf[3], {}, true), 1, "not the one just asked for")
	end)

	test("crew row: who may come in", function()
		local w = row()
		local a = w.crew("a", 1)
		w.row:seen(1, a)
		w.row:seen(2, w.crew("b", 2))
		expectEq(w.row:welcome(2, { crew = "a", door = "open" }), true, "open door")
		expectEq(w.row:welcome(2, { crew = "a", door = "crew" }), false, "crew only")
		expectEq(w.row:welcome(1, { crew = "a", door = "crew" }), true, "its own")
	end)

	test("crew row: hanging out takes three crewmates", function()
		local w = row()
		local a = w.crew("a", 1, 2, 3)
		for i = 1, 3 do
			w.row:seen(i, a)
		end
		w.row:seen(9, w.crew("b", 9))
		w.row:refresh({})
		local n = w.row:slotOf("a")
		local done = w.row:hangStep({ [1] = n, [2] = n, [9] = n }, 400)
		expectEq(#done, 0, "two and a visitor don't count")
		done = w.row:hangStep({ [1] = n, [2] = n, [3] = n }, 299)
		expectEq(#done, 0, "not yet")
		done = w.row:hangStep({ [1] = n, [2] = n, [3] = n }, 1)
		expectEq(#done, 3, "all three")
		done = w.row:hangStep({ [1] = n, [2] = n, [3] = n }, 60)
		expectEq(#done, 0, "once")
	end)

	test("crew hq: furniture is paid from the fund, and half of it comes back", function()
		local w = make()
		local function open(n)
			w.desk:handle(1, "hqChip", Rules.LEVELS[n].cost)
			w.desk:handle(1, "hqOpen", n - 1)
		end
		expectEq(select(2, w.desk:handle(1, "hqPlace", { i = "foosball", f = 1, x = 0, z = 60, r = 0 })), "hq closed", "not before the Garage")
		open(1)
		expectEq(select(2, w.desk:handle(1, "hqPlace", { i = "foosball", f = 1, x = 0, z = 60, r = 0 })), "hq broke", "an empty fund buys nothing")
		w.desk:handle(2, "hqChip", 20000)
		expectEq(select(2, w.desk:handle(2, "hqPlace", { i = "foosball", f = 1, x = 0, z = 60, r = 0 })), "rank", "a member can't")
		local d = w.desk:handle(3, "hqPlace", { i = "foosball", f = 1, x = 0, z = 60, r = 0 })
		expectEq(d.fund, 14000, "6,000 out of the fund")
		expectEq(#d.decor, 1, "it stands there")
		for what, bad in {
			["on top of it"] = { i = "foosball", f = 1, x = 2, z = 61, r = 0 },
			["in a car's space"] = { i = "jukebox", f = 1, x = 38, z = 20, r = 0 },
			["in the doorway"] = { i = "jukebox", f = 1, x = 0, z = 10, r = 0 },
			["past the boards"] = { i = "jukebox", f = 1, x = 0, z = 90, r = 0 },
			["upstairs, not open yet"] = { i = "jukebox", f = 2, x = 0, z = 130, r = 0 },
			["nowhere"] = { i = "jukebox", f = 1, x = 0 / 0, z = 30, r = 0 },
			["what there isn't"] = { i = "gold-canary", f = 1, x = 0, z = 50, r = 0 },
		} do
			expectEq(w.desk:handle(1, "hqPlace", bad), nil, what)
		end
		expectEq(w.hq:get("c").fund, 14000, "nothing spent on those")
		expectEq(w.desk:handle(1, "hqMove", { k = 1, i = "jukebox", f = 1, x = 0, z = 50, r = 1 }), nil, "another piece's number")
		d = w.desk:handle(1, "hqMove", { k = 1, i = "foosball", f = 1, x = 0, z = 50, r = 1 })
		expectEq(d.decor[1].z, 50, "moved")
		d = w.desk:handle(1, "hqStore", { k = 1, i = "foosball" })
		expectEq(#d.decor, 0, "put away")
		expectEq(d.items.foosball, 1, "still the crew's")
		d = w.desk:handle(1, "hqPlace", { i = "foosball", f = 1, x = 0, z = 60, r = 0 })
		expectEq(d.fund, 14000, "out of storage for nothing")
		d = w.desk:handle(1, "hqSell", { k = 1, i = "foosball" })
		expectEq(d.fund, 17000, "half back")
		expectEq(d.items.foosball, nil, "gone")
	end)

	test("crew hq: gem pieces are presents from a member's own gems", function()
		local w = make()
		w.desk:handle(1, "hqChip", 50000)
		w.desk:handle(1, "hqOpen", 0)
		expectEq(select(2, w.desk:handle(1, "hqPlace", { i = "neon-sign", f = 1, x = 0, z = 60, r = 0 })), "hq gift", "not out of the fund")
		w.towns[2].bucks = 100
		expectEq(w.desk:handle(2, "hqGive", "foosball"), nil, "only gem pieces")
		w.store.fail = "before"
		expectEq(w.desk:handle(2, "hqGive", "neon-sign"), nil, "the store's down")
		expectEq(w.towns[2].bucks, 100, "gems back")
		w.store.fail = nil
		w.desk:handle(2, "hqGive", "neon-sign")
		expectEq(w.towns[2].bucks, 40, "60 gems")
		expectEq(select(2, w.desk:handle(2, "hqGive", "neon-sign")), "gems", "can't afford another")
		local d = w.desk:handle(1, "hqPlace", { i = "neon-sign", f = 1, x = 0, z = 60, r = 0 })
		expectEq(#d.decor, 1, "on show")
		expectEq(select(2, w.desk:handle(1, "hqSell", { k = 1, i = "neon-sign" })), "hq present", "never sold")
		-- Given on a server that died: settled on the next one.
		w.desk:load(2, { owed = { id = "lost", crew = "c", n = 60, item = "neon-sign" } })
		w.desk:settle(2)
		expectEq(w.towns[2].bucks, 100, "gems back, not coins")
	end)

	test("crew hq: a new level puts away what its rooms are built over", function()
		local hq = Rules.load({ level = 1, fund = 250000, items = { jukebox = 2 }, decor = { { i = "jukebox", f = 1, x = -36, z = 66, r = 0, c = 1 }, { i = "jukebox", f = 1, x = 0, z = 60, r = 0, c = 1 } } })
		for i, p in hq.decor do
			local rest = table.clone(hq.decor)
			table.remove(rest, i)
			expectEq(Decor.fits(rest, 1, p.i, p.f, p.x, p.z, p.r), true, `{i} stands there at level 1`)
		end
		Rules.open(hq)
		Decor.settle(hq)
		expectEq(#hq.decor, 1, "a car's space now")
		expectEq(Decor.spare(hq, "jukebox"), 1, "in storage, not lost")
	end)

	test("crew hq: there's room for the furniture of every level on its floors", function()
		for level, l in Rules.LEVELS do
			local hq = { level = level, fund = 1e9, items = {}, decor = {} }
			for f = 1, 3 do
				local plan = Decor.plan(f, level)
				if plan then
					for z = 2, plan.d - 2, 3 do
						for x = -48, 48, 3 do
							Decor.change(hq, "place", { i = "bar-stool", f = f, x = x, z = plan.z0 + z, r = 0 }, l.items)
						end
					end
				end
			end
			expectEq(#hq.decor, l.items, `{l.name}: {l.items} pieces`)
			local _, why = Decor.change(hq, "place", { i = "bar-stool", f = 1, x = 0, z = 60, r = 0 }, l.items)
			expectEq(why, "hq full up", "and no more")
		end
		for _, it in Decor.ITEMS do
			local out = {}
			Decor.draw(out, it.id, 0, 0, 0, 0, nil, { name = "Night Shift", emblem = "🦊", color = "#ff6d00" })
			expectEq(#out > 0, true, `{it.id} is drawn`)
		end
	end)
end
