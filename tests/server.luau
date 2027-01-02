--!nocheck
-- Tests for the server modules: session-locked saves (Saves) and running towns (Towns), with an
-- in-memory DataStore and the transpiled store.

local Saves = require("../src/server/Saves")
local Towns = require("../src/server/Towns")
local Js = require("../src/shared/Game/__js")

-- A DataStore stand-in: UpdateAsync with Roblox's rules (returning nil leaves the value alone).
-- Values are copied in and out, as a real DataStore serialises them.
local function copy(v)
	if type(v) ~= "table" then
		return v
	end
	local out = {}
	for k, x in v do
		out[k] = copy(x)
	end
	return out
end
local function fakeStore()
	local data, fail, calls = {}, 0, 0
	local store = { data = data, message = "DataStore request was rejected" }
	function store:UpdateAsync(key, fn)
		calls += 1
		if fail > 0 then
			fail -= 1
			error(store.message)
		end
		local new = fn(copy(data[key]))
		if new ~= nil then
			data[key] = copy(new)
		end
		return new
	end
	function store.failNext(n)
		fail = n
	end
	function store.calls()
		return calls
	end
	return store
end

local function expectEq(a, b, what)
	if a ~= b then
		error(`{what}: expected {tostring(b)}, got {tostring(a)}`, 2)
	end
end

return function(test)
	local clock = 1000
	local function saves(store, job)
		return Saves.new({ store = store, job = job, now = function() return clock end, wait = function() end })
	end

	test("saves: a new player gets nil, then their save back", function()
		local store = fakeStore()
		local a = saves(store, "A")
		expectEq(a:load(1), nil, "first load")
		expectEq(a:write(1, { coins = 5 }, true), true, "write")
		expectEq(a:load(1).coins, 5, "second load")
	end)

	test("saves: remembers when the save was last written, for the welcome back", function()
		local store = fakeStore()
		local a = saves(store, "A")
		a:load(1)
		expectEq(a:lastSeen(1), nil, "a new player")
		clock = 5000
		a:write(1, { coins = 1 }, true)
		clock = 9000
		local b = saves(store, "B")
		b:load(1)
		expectEq(b:lastSeen(1), 5000, "last written")
		clock = 1000
	end)

	test("saves: another server can't load or write a locked town", function()
		local store = fakeStore()
		local a, b = saves(store, "A"), saves(store, "B")
		a:load(1)
		local ok, err = pcall(b.load, b, 1)
		expectEq(ok, false, "B loads while A holds the lock")
		expectEq(err.reason, "locked", "why")
		expectEq(b:write(1, { coins = 999 }), false, "B writes without the lock")
		a:write(1, { coins = 7 }, true)
		expectEq(b:load(1).coins, 7, "B loads after A releases")
	end)

	test("saves: a stale lock from a crashed server is taken over", function()
		local store = fakeStore()
		local a, b = saves(store, "A"), saves(store, "B")
		a:load(1)
		a:write(1, { coins = 3 })
		clock += Saves.LOCK_TTL + 1
		expectEq(b:load(1).coins, 3, "B takes over")
		expectEq(a:write(1, { coins = 0 }), false, "A's late write is refused")
		expectEq(store.data.town_1.save.coins, 3, "stored coins")
	end)

	test("saves: a Studio play test's lock never keeps the owner out of the live game", function()
		local store = fakeStore()
		local studio, live = saves(store, Saves.STUDIO_JOB), saves(store, "A")
		studio:load(1)
		studio:write(1, { coins = 4 }) -- Studio closed without letting the lock go
		expectEq(live:load(1).coins, 4, "the live server takes over at once")
		expectEq(studio:write(1, { coins = 0 }), false, "the Studio test can't write over it")
		local ok, err = pcall(studio.load, studio, 1)
		expectEq(ok, false, "a Studio test can't take a live server's lock")
		expectEq(err.reason, "locked", "why")
	end)

	test("saves: retries through DataStore errors", function()
		local store = fakeStore()
		local a = saves(store, "A")
		store.failNext(Saves.RETRIES - 1)
		expectEq(a:load(1), nil, "load after errors")
		expectEq(a:holds(1), true, "holds the lock")
	end)

	test("saves: a leaving write retries through DataStore errors, so the lock is let go", function()
		local store = fakeStore()
		local a, b = saves(store, "A"), saves(store, "B")
		a:load(1)
		store.failNext(Saves.WRITE_TRIES - 1)
		expectEq(a:write(1, { coins = 4 }, true), true, "write after errors")
		expectEq(store.data.town_1.lock, nil, "lock let go")
		expectEq(b:load(1).coins, 4, "another server loads it")
	end)

	test("saves: a write that keeps failing gives up and keeps the lock held", function()
		local store = fakeStore()
		local a = saves(store, "A")
		a:load(1)
		store.failNext(Saves.WRITE_TRIES)
		expectEq(a:write(1, { coins = 4 }), false, "write")
		expectEq(a:holds(1), true, "still holds it")
		expectEq(a:write(1, { coins = 5 }), true, "next write")
	end)

	test("saves: a retry gives way to a newer write", function()
		local store = fakeStore()
		local a
		a = Saves.new({ store = store, job = "A", now = function() return clock end, wait = function()
			-- While the old write waits to retry, a newer one (a purchase) lands.
			a.wait = function() end
			expectEq(a:write(1, { coins = 50 }), true, "newer write")
		end })
		a:load(1)
		store.failNext(1)
		expectEq(a:write(1, { coins = 10 }), false, "old write gives way")
		expectEq(store.data.town_1.save.coins, 50, "the newer town stays")
	end)

	test("saves: a DataStore that keeps failing is a failure, not a lock", function()
		local store = fakeStore()
		local a = saves(store, "A")
		store.failNext(Saves.RETRIES)
		local ok, err = pcall(a.load, a, 1)
		expectEq(ok, false, "load")
		expectEq(err.reason, "failed", "why")
	end)

	-- A server whose waits move the clock, so a wait on a lock takes the time it would.
	local function waiting(store, job, onWait)
		return Saves.new({ store = store, job = job, now = function() return clock end, wait = function(s)
			clock += s
			if onWait then
				onWait()
			end
		end })
	end

	test("saves: a crashed server's lock is taken over within a minute, not after half an hour", function()
		local store = fakeStore()
		local a, b = saves(store, "A"), waiting(store, "B")
		a:load(1)
		a:write(1, { coins = 3 })
		local from = clock
		expectEq(b:load(1).coins, 3, "B takes over")
		expectEq(clock - from >= Saves.TAKE_AFTER and clock - from < 60, true, `after {clock - from}s`)
		expectEq(a:write(1, { coins = 99 }), false, "A, alive after all, can't write")
		expectEq(a:holds(1), false, "A knows")
		expectEq(store.data.town_1.save.coins, 3, "B's copy stays")
	end)

	test("saves: a lock its server is still writing under isn't taken", function()
		local store = fakeStore()
		local a, n = saves(store, "A"), 0
		local b = waiting(store, "B", function()
			n += 1
			if n % 10 == 0 then
				a:write(1, { coins = n })
			end
		end)
		a:load(1)
		local ok, err = pcall(b.load, b, 1)
		expectEq(ok, false, "B loads")
		expectEq(err.reason, "locked", "why")
		expectEq(a:holds(1), true, "A keeps it")
	end)

	test("saves: a Studio test never takes the live game's lock", function()
		local store = fakeStore()
		local live, studio = saves(store, "A"), waiting(store, Saves.STUDIO_JOB)
		live:load(1)
		expectEq(pcall(studio.load, studio, 1), false, "Studio loads")
		expectEq(live:write(1, { coins = 5 }), true, "the live game still saves")
	end)

	test("saves: the last write is tried through an outage", function()
		local store = fakeStore()
		local a = waiting(store, "A")
		a:load(1)
		store.failNext(7)
		expectEq(a:write(1, { coins = 8 }, true), true, "last write")
		expectEq(store.data.town_1.save.coins, 8, "saved")
		expectEq(store.data.town_1.lock, nil, "lock let go")
		-- But not for ever.
		a:load(1)
		store.failNext(1000)
		local from = clock
		expectEq(a:write(1, { coins = 9 }, true), false, "a store that never answers")
		expectEq(clock - from < Saves.RELEASE_FOR + Saves.RELEASE_WAIT_MAX + 1, true, `gave up after {clock - from}s`)
	end)

	test("saves: back on the same server, the last visit's write lands before the town opens", function()
		local store = fakeStore()
		local a, back
		a = waiting(store, "A", function()
			if not back then
				-- They rejoin while the last write waits to be tried again.
				back = coroutine.create(function()
					return a:load(1)
				end)
				a.wait = function()
					coroutine.yield()
				end
				local _, save = coroutine.resume(back)
				expectEq(save, nil, "not open yet")
				a.wait = function() end
			end
		end)
		a:load(1)
		store.failNext(1)
		expectEq(a:write(1, { coins = 12 }, true), true, "last write")
		local _, save = coroutine.resume(back)
		expectEq(save.coins, 12, "opens with the last visit's town")
		expectEq(a:holds(1), true, "and holds it")
	end)

	test("saves: a write made during the last one still lets the lock go", function()
		local store = fakeStore()
		local a
		a = Saves.new({ store = store, job = "A", now = function() return clock end, wait = function()
			a.wait = function() end
			expectEq(a:write(1, { coins = 50 }), true, "newer write")
		end })
		a:load(1)
		store.failNext(1)
		a:write(1, { coins = 10 }, true)
		expectEq(store.data.town_1.save.coins, 50, "the newer town")
		expectEq(store.data.town_1.lock, nil, "lock let go")
	end)

	test("saves: Studio without API access gives up at once", function()
		local store = fakeStore()
		store.message = "StudioAccessToApisNotAllowed: You must publish this place to the web to access DataStore. 403"
		local a = saves(store, "studio")
		store.failNext(Saves.RETRIES)
		local ok, err = pcall(a.load, a, 1)
		expectEq(ok, false, "load")
		expectEq(err.reason, "off", "why")
		expectEq(store.calls(), 1, "tries")
		expectEq(a:holds(1), false, "holds the lock")
	end)

	test("saves: a Studio session takes back its own lock from an earlier one", function()
		local store = fakeStore()
		saves(store, "studio"):load(1) -- an earlier Play that stopped without saving
		expectEq(saves(store, "studio"):load(1), nil, "next Play loads")
	end)

	test("saves: what a newer version saved is kept, what this one cleared stays cleared", function()
		local store = fakeStore()
		local a = Saves.new({ store = store, job = "A", now = function() return clock end, wait = function() end, knows = {
			save = { coins = true, recap = true },
			boosts = { coins = true, home = { tier = true, items = function(id) return id == "sofa" end } },
		} })
		store.data.town_1 = {
			save = { coins = 5, recap = { n = 1 }, submarine = { depth = 9 } },
			boosts = { coins = 3, luck = 4, home = { tier = "loft", pool = 1, items = { sofa = 2, robot = 1 } } },
			version = 1,
		}
		a:load(1)
		local town, boosts = { coins = 6 }, { coins = 2, home = { tier = "flat", items = {} } }
		expectEq(a:write(1, town, false, nil, boosts), true, "write")
		expectEq(a:write(1, town, false), true, "a write with no boosts")
		expectEq(a:write(1, town, true, nil, boosts), true, "last write")
		local r = store.data.town_1
		expectEq(r.save.coins, 6, "coins")
		expectEq(r.save.submarine.depth, 9, "a part this version doesn't know")
		expectEq(r.save.recap, nil, "a part it knows and cleared")
		expectEq(r.boosts.coins, 2, "boost seconds")
		expectEq(r.boosts.luck, 4, "a boost it doesn't know")
		expectEq(r.boosts.home.tier, "flat", "home")
		expectEq(r.boosts.home.pool, 1, "a part of the home it doesn't know")
		expectEq(r.boosts.home.items.robot, 1, "furniture it doesn't know")
		expectEq(r.boosts.home.items.sofa, nil, "furniture that was sold")
		expectEq(town.submarine, nil, "the open town is left alone")
	end)

	local now = Js.JsDate.UTC(2026, 9, 17, 12)
	Js.setClock(function()
		return now
	end)
	local store = require("../src/shared/Game/store")
	local towns = Towns.new(store, function()
		return now
	end)

	test("towns: checks client requests", function()
		expectEq(Towns.check("buyCar", { "pip", "#c62828" }, 2), true, "buyCar")
		expectEq(Towns.check("loadSave", { {} }, 1), false, "loadSave")
		expectEq(Towns.check("finishRace", { true, 1e9 }, 2), false, "finishRace")
		expectEq(Towns.check("buyCar", { "pip" }, 1), false, "missing argument")
		expectEq(Towns.check("buyCar", { "pip", "#fff", 1 }, 3), false, "extra argument")
		expectEq(Towns.check("bulldoze", { 0 / 0, 1 }, 2), false, "NaN")
		expectEq(Towns.check("upgradeCar", { "c1", "rocket" }, 2), false, "unknown slot")
		expectEq(Towns.check("assignCar", { "b1", nil }, 2), true, "optional nil")
	end)

	test("towns: each player's town is separate, and survives a save round trip", function()
		towns:open(1, nil)
		towns:open(2, nil)
		local coins = towns:save(2).coins
		expectEq(towns:run(1, "buyCar", "pip", "#c62828"), false, "no car before Rusty's Rescue")
		expectEq(towns:snapshot(1).toasts[1], "Build Rusty's Rescue first. Rusty finds you new cars!", "toast")
		expectEq(towns:run(1, "placeBuilding", "rescue", 12, 12), true, "player 1 builds Rusty's")
		expectEq(towns:run(1, "buyCar", "pip", "#c62828"), true, "player 1 buys a car")
		expectEq(#towns:save(1).cars, #towns:save(2).cars + 1, "only player 1 has the car")
		expectEq(towns:save(2).coins, coins, "player 2's coins")
		local saved = copy(towns:save(1))
		towns:close(1)
		towns:open(1, saved)
		expectEq(#towns:save(1).cars, #saved.cars, "cars after reload")
		expectEq(towns:save(1).coins, saved.coins, "coins after reload")
	end)

	test("towns: knows every part of its own saves, and a newer version's part outlives a visit", function()
		local knows = towns:knows()
		towns:open(3, nil)
		for key in towns:save(3) do
			expectEq(knows[key], true, `knows {key}`)
		end
		-- Parts that are often empty.
		for _, key in { "recap", "restoring2", "callCard", "showcase", "endless", "presets" } do
			expectEq(knows[key], true, `knows {key}`)
		end
		expectEq(knows.submarine, nil, "a part no version has")
		expectEq(knows.toasts, nil, "a part that isn't saved")
		local saved = copy(towns:save(3))
		towns:close(3)
		saved.submarine = { depth = 9 }
		saved.recap = { n = 1 }
		local fake = fakeStore()
		fake.data.town_3 = { save = saved, version = 1 }
		local a = Saves.new({ store = fake, job = "A", now = function() return clock end, wait = function() end, knows = { save = knows } })
		towns:open(3, (a:load(3)))
		towns:run(3, "closeRecap")
		a:write(3, towns:save(3), true)
		expectEq(fake.data.town_3.save.submarine.depth, 9, "kept")
		expectEq(fake.data.town_3.save.recap, nil, "closed for good")
		expectEq(fake.data.town_3.save.coins, saved.coins, "coins")
		towns:close(3)
	end)

	test("towns: the Flair and Trophy Road pages' actions", function()
		expectEq(Towns.check("seeFlair", {}, 0), true, "seeFlair")
		expectEq(Towns.check("seeFlair", { 9 }, 1), false, "seeFlair takes nothing")
		expectEq(Towns.check("pickFlair", { "trail", "frost" }, 2), true, "pickFlair")
		expectEq(Towns.check("pickFlair", { "hat", "frost" }, 2), false, "pickFlair kind")
		expectEq(Towns.check("claimRoad", { 5 }, 1), false, "claimRoad takes nothing")
		towns:open(4, nil)
		towns:run(4, "seeFlair")
		expectEq(towns:save(4).flairSeen, 2, "the two starters seen")
		towns:run(4, "pickFlair", "trail", "frost")
		expectEq(towns:save(4).trail, nil, "a locked trail can't be picked")
		towns:_with(4, function()
			store.useGame.setState({ trophies = 120 })
		end)
		towns:run(4, "pickFlair", "trail", "frost")
		expectEq(towns:save(4).trail, "frost", "an open trail is picked")
		local coins = towns:save(4).coins
		towns:run(4, "claimRoad")
		expectEq(towns:save(4).road, 4, "four stops claimed")
		assert(towns:save(4).coins > coins, "the stops pay coins")
	end)

	test("towns: jobs pay out on the server clock", function()
		towns:open(3, nil)
		local pizza
		for _, b in towns:save(3).buildings do
			if b.def == "pizza" then
				pizza = b.uid
				break
			end
		end
		assert(pizza, "starter town has a pizza place")
		towns:run(3, "tapBuilding", pizza)
		local coins = towns:save(3).coins
		now += 60 * 60 * 1000
		towns:run(3, "tapBuilding", pizza)
		assert(towns:save(3).coins > coins, "collecting the job pays coins")
		local snap = towns:snapshot(3)
		assert(#snap.toasts >= 0 and snap.save.coins == towns:save(3).coins, "snapshot")
		expectEq(#towns:snapshot(3).toasts, 0, "toasts are only sent once")
	end)

	test("towns: an action's short delayed toasts reach its own player (Rusty's open, flat tires)", function()
		towns:open(5, nil)
		towns:open(6, nil)
		towns:snapshot(5)
		towns:snapshot(6)
		local x, z
		for zz = 0, 23 do
			for xx = 0, 23 do
				if not x and store.canPlace(towns.states[5], "rescue", xx, zz) then
					x, z = xx, zz
				end
			end
		end
		expectEq(towns:run(5, "placeBuilding", "rescue", x, z), true, "builds Rusty's")
		local said = table.concat(towns:snapshot(5).toasts, " | ")
		assert(string.find(said, "Rusty's is open!", 1, true), "Rusty's open toast, got: " .. said)
		expectEq(#towns:snapshot(6).toasts, 0, "the other player hears nothing")
		-- A job that gives one of the cars a flat says so.
		local Jsr = require("../src/shared/Game/__js")
		towns:_with(5, function()
			store.useGame.setState({ tutorial = 99, fuel = 20 })
		end)
		local pizza
		for _, b in towns:save(5).buildings do
			if b.def == "pizza" then
				pizza = b.uid
				break
			end
		end
		towns:run(5, "tapBuilding", pizza)
		now += 60 * 60 * 1000
		Jsr.setRandom(function()
			return 0
		end)
		towns:run(5, "tapBuilding", pizza)
		Jsr.setRandom(math.random)
		said = table.concat(towns:snapshot(5).toasts, " | ")
		assert(string.find(said, "got a flat tire", 1, true), "flat tire toast, got: " .. said)
		expectEq(Jsr.timers.later, nil, "no timer hook left behind after the turn")
	end)

	test("towns: Collect All says how many shops wait for fuel, and opens the fuel sheet when it can't do anything", function()
		towns:open(7, nil)
		towns:_with(7, function()
			store.useGame.setState({ tutorial = 99, fuel = 0, fuelUpdatedAt = now })
		end)
		towns:snapshot(7)
		towns:run(7, "collectAll", true)
		local snap = towns:snapshot(7)
		expectEq(snap.need and snap.need.res, "fuel", "the fuel sheet opens")
		local said = table.concat(snap.toasts, " | ")
		assert(string.find(said, "shops are waiting for fuel", 1, true), "waiting toast, got: " .. said)
		-- With a little fuel, it starts what it can and says how many are left waiting.
		towns:_with(7, function()
			store.useGame.setState({ fuel = 1 })
		end)
		towns:run(7, "collectAll", true)
		snap = towns:snapshot(7)
		expectEq(snap.need, nil, "no sheet when something was started")
		said = table.concat(snap.toasts, " | ")
		assert(string.find(said, "1 started", 1, true) and string.find(said, "waiting for fuel", 1, true), "started + waiting, got: " .. said)
	end)

	test("towns: the tutorial moves on one step at a time, and only once each step is done", function()
		towns:open(5, nil)
		expectEq(towns:save(5).tutorial, 0, "a new town starts the tutorial")
		local function refused(name, ...)
			local ok = pcall(towns.run, towns, 5, name, ...)
			return not ok
		end
		expectEq(refused("setTutorial", 2), true, "two steps at once")
		expectEq(refused("setTutorial", 99), true, "straight to done")
		expectEq(refused("setTutorial", 0.5), true, "half a step")
		expectEq(refused("setTutorial", 1), false, "Next on the welcome step")
		expectEq(towns:save(5).tutorial, 1, "on the pizza step")
		expectEq(refused("setTutorial", 2), true, "the pizza step before a job")
		expectEq(refused("setTutorial", 0), true, "a step back")
		local pizza
		for _, b in towns:save(5).buildings do
			if b.def == "pizza" then
				pizza = b.uid
				break
			end
		end
		towns:run(5, "tapBuilding", pizza)
		expectEq(refused("setTutorial", 2), false, "a job started")
		expectEq(refused("setTutorial", 3), true, "the collect step before collecting")
		now += 60 * 60 * 1000
		towns:run(5, "tapBuilding", pizza)
		expectEq(refused("setTutorial", 3), false, "collected")
		expectEq(refused("setTutorial", 4), true, "Rusty's not built yet")
		expectEq(refused("tutorialStyle", "x", "#e53935", "#e53935"), true, "the free paint before its step")
		expectEq(refused("skipTutorial", 50), true, "a skip naming a later paint step")
		expectEq(refused("skipTutorial", 6), false, "Skip")
		expectEq(towns:save(5).tutorial, 99, "skipped")
		expectEq(towns:save(5).freePaint, true, "skipped before the paint pick: the free paint waits")
		expectEq(refused("skipTutorial", 6), true, "skipping twice")
		expectEq(refused("setTutorial", 99), true, "done is done")
	end)

	test("towns: the goal screen finishes the tutorial; old towns skip it, new ones don't", function()
		towns:open(6, nil)
		towns:_with(6, function()
			store.useGame.setState({ tutorial = 9 })
		end)
		towns:run(6, "setTutorial", 99)
		expectEq(towns:save(6).tutorial, 99, "Let's go! on the goal screen")
		-- A town saved before the port had a tutorial: still step 0, but played.
		towns:open(7, nil)
		local fresh = copy(towns:save(7))
		local played = copy(fresh)
		played.level = 4
		towns:close(7)
		towns:open(7, played)
		expectEq(towns:save(7).tutorial, 99, "a played town at step 0 skips the tutorial")
		towns:close(7)
		towns:open(7, fresh)
		expectEq(towns:save(7).tutorial, 0, "a fresh town at step 0 keeps it")
		local mid = copy(fresh)
		mid.tutorial, mid.level = 5, 2
		towns:close(7)
		towns:open(7, mid)
		expectEq(towns:save(7).tutorial, 5, "a town part way through carries on")
	end)
	test("towns: a new season leaves the last one's recap until its card is closed", function()
		local day = 86400000
		local was = now
		-- Ten days into the first season.
		local start = require("../src/shared/Game/data").SEASON_START + 10 * day
		now = start
		towns:open(8, nil)
		local first = towns:save(8)
		expectEq(first.seasonBase ~= nil, true, "a fresh town takes a snapshot")
		expectEq(first.recap, nil, "and has nothing to look back on")
		local n = first.seasonBase.n
		-- Play a little this season: two races, one won.
		towns:_with(8, function(s)
			local stats = table.clone(s.stats)
			stats.races = (stats.races or 0) + 2
			stats.racesWon = (stats.racesWon or 0) + 1
			store.useGame.setState({ stats = stats })
		end)
		towns:tick(8)
		expectEq(towns:save(8).recap, nil, "no recap while the season runs")
		-- The next season starts.
		now = start + 43 * day
		towns:tick(8)
		local after = towns:save(8)
		expectEq(after.seasonBase.n, n + 1, "the snapshot moves to the new season")
		expectEq(after.recap ~= nil, true, "the recap waits on the town")
		expectEq(after.recap.n, n, "of the season that ended")
		expectEq(after.recap.races, 2, "its races")
		expectEq(after.recap.wins, 1, "its wins")
		-- Survives a reload, then the card's button clears it.
		local saved = copy(after)
		towns:close(8)
		towns:open(8, saved)
		expectEq(towns:save(8).recap ~= nil, true, "kept through a reload")
		expectEq(Towns.check("closeRecap", {}, 0), true, "closeRecap is allowed")
		towns:run(8, "closeRecap")
		expectEq(towns:save(8).recap, nil, "closed")
		-- A season with nothing played leaves no recap.
		now = start + 85 * day
		towns:tick(8)
		expectEq(towns:save(8).recap, nil, "nothing played, nothing to show")
		expectEq(towns:save(8).seasonBase.n, n + 2, "but the snapshot still moves on")
		now = was
	end)

	test("prefs: settings are cleaned, and sound and settings changes keep each other", function()
		local Prefs = require("../src/server/Prefs")
		local p = Prefs.clean(nil)
		expectEq(p.ui.graphics, "auto", "graphics default")
		expectEq(p.ui.askSell, true, "asks by default")
		expectEq(p.ui.reduceMotion, nil, "follows the device")
		local bad = Prefs.cleanUi({ graphics = "ultra", fps = "yes", askLeave = false, calmFlash = true, tips = { "gems", "gems", 5, string.rep("x", 40) } })
		expectEq(bad.graphics, "auto", "unknown graphics")
		expectEq(bad.fps, false, "fps must be true")
		expectEq(bad.askLeave, false, "turned off")
		expectEq(bad.calmFlash, true, "calm flashing")
		expectEq(#bad.tips, 1, "tips deduped and checked")
		local many = {}
		for i = 1, 50 do
			many[i] = `t{i}`
		end
		expectEq(#Prefs.cleanUi({ tips = many }).tips, Prefs.MAX_TIPS, "tips capped")
		expectEq(Prefs.clean(nil).ui.title, "all", "titles show by default")
		expectEq(Prefs.clean(nil).ui.auraFx, true, "aura effect on by default")
		expectEq(Prefs.cleanUi({ auraFx = false }).auraFx, false, "aura effect can be turned off")
		expectEq(Prefs.cleanUi({}).raceAsks, true, "race requests on by default")
		expectEq(Prefs.cleanUi({ raceAsks = false }).raceAsks, false, "race requests can be turned off")
		expectEq(Prefs.cleanUi({ otherAuras = false }).otherAuras, false, "others' auras can be hidden")
		expectEq(Prefs.cleanUi({ title = "none" }).title, "none", "titles can be hidden")
		expectEq(Prefs.cleanUi({ title = "SideQuestTitle" }).title, "SideQuestTitle", "one title can be picked")
		expectEq(Prefs.cleanUi({ title = "Hacker" }).title, "all", "unknown title is all")
		for _, n in require("../src/shared/HeadTitles").ORDER do
			-- (The crew's tag is no title: it shows with whichever one is picked, so it's never a pick.)
			expectEq(Prefs.cleanTitle(n), if n == "CrewTag" then "all" else n, "every head title can be picked: " .. n)
		end
		expectEq(Prefs.merge(Prefs.clean(nil), { ui = { title = "none" } }).ui.title, "none", "a pick from the client is kept")
		local a = Prefs.merge(p, { ui = { graphics = "saver", tips = { "gems" } } })
		expectEq(a.ui.graphics, "saver", "settings change")
		expectEq(a.music.volume, 0.5, "sound kept")
		local b = Prefs.merge(a, { music = { on = false, volume = 0.2 }, town = { on = true, volume = 1 }, effects = 0.3 })
		expectEq(b.music.on, false, "sound change")
		expectEq(b.ui.graphics, "saver", "settings kept through a sound change")
		expectEq(b.ui.tips[1], "gems", "tips kept")
		-- The Sound switch and the Effects button are kept too, each volume with them.
		expectEq(p.on, true, "sound on by default")
		expectEq(p.effectsOn, true, "effects on by default")
		local muted = Prefs.clean(Prefs.merge(a, { on = false, effectsOn = false, music = { on = true, volume = 0.2 }, effects = 0.6 }))
		expectEq(muted.on, false, "muted, and still muted after a rejoin")
		expectEq(muted.effectsOn, false, "effects off kept")
		expectEq(muted.effects, 0.6, "with their volume")
		expectEq(Prefs.merge(muted, { ui = { graphics = "high" } }).on, false, "muted through a settings change")
		-- The day the daily pop-ups last opened by themselves (once a day, not every rejoin).
		expectEq(Prefs.cleanUi({ autoDay = "2026-12-18" }).autoDay, "2026-12-18", "pop-up day kept")
		expectEq(Prefs.cleanUi({ autoDay = "tomorrow" }).autoDay, nil, "only a date")
		expectEq(Prefs.merge(Prefs.merge(p, { ui = { autoDay = "2026-12-18" } }), { music = { on = true, volume = 0.4 } }).ui.autoDay, "2026-12-18", "kept through a sound change")
	end)
	test("towns: track skins go on a tank by level, and only on a tank", function()
		expectEq(Towns.check("skinTracks", { "c1", "magma" }, 2), true, "skinTracks")
		expectEq(Towns.check("skinTracks", { "c1", nil }, 2), true, "skinTracks off")
		towns:open(8, nil)
		towns:_with(8, function()
			local s = store.useGame.getState()
			local cars = table.clone(s.cars)
			local base = cars[1] or { upgrades = {}, mods = {} }
			local tank = table.clone(base)
			tank.uid, tank.model, tank.color = "tank1", "tomahawk", "#556b2f"
			local pip = table.clone(base)
			pip.uid, pip.model = "pip1", "pip"
			table.insert(cars, tank)
			table.insert(cars, pip)
			store.useGame.setState({ cars = cars, level = 40 })
		end)
		local function tracks(uid: string): any
			for _, c in towns:save(8).cars do
				if c.uid == uid then
					return c.modSkin and c.modSkin.tracks
				end
			end
			return nil
		end
		expectEq(towns:run(8, "skinTracks", "tank1", "magma"), false, "Magma opens at level 44")
		expectEq(towns:run(8, "skinTracks", "tank1", "hazard"), true, "Hazard is open at level 40")
		expectEq(tracks("tank1"), "hazard", "the tank wears Hazard")
		expectEq(towns:run(8, "skinTracks", "pip1", "hazard"), false, "a car with wheels takes none")
		expectEq(towns:run(8, "skinTracks", "tank1", nil), true, "taken off")
		expectEq(tracks("tank1"), nil, "plain tracks again")
	end)

	test("towns: any colour paints once Custom Colour is won", function()
		towns:open(9, nil)
		towns:_with(9, function()
			local s = store.useGame.getState()
			local cars = table.clone(s.cars)
			local base = cars[1] or { upgrades = {}, mods = {} }
			local car = table.clone(base)
			car.uid, car.model, car.color = "pip9", "pip", "#c62828"
			table.insert(cars, car)
			store.useGame.setState({ cars = cars, coins = 1e6 })
		end)
		local job = { color = "#12ab34", finish = "gloss", stripe = false }
		expectEq(towns:run(9, "paintCar", "pip9", job), false, "off the chart before it's won")
		towns:_with(9, function()
			local s = store.useGame.getState()
			local skins = table.clone(s.skins or {})
			table.insert(skins, "custompaint")
			store.useGame.setState({ skins = skins })
		end)
		expectEq(towns:run(9, "paintCar", "pip9", job), true, "any colour once won")
		local color
		for _, c in towns:save(9).cars do
			if c.uid == "pip9" then
				color = c.color
			end
		end
		expectEq(color, "#12ab34", "the car wears it")
	end)
	test("towns: a turn that yields never keeps another player's town; Towns.outside lets it wait", function()
		local tw = Towns.new(store, function()
			return now
		end)
		tw:open(101, nil)
		tw:open(102, nil)
		tw:_with(101, function()
			store.useGame.setState({ townName = "Uno", coins = 1 })
		end)
		tw:_with(102, function()
			store.useGame.setState({ townName = "Dos", coins = 2 })
		end)
		local function run(fn)
			local co = coroutine.create(fn)
			local ok, err = coroutine.resume(co)
			assert(ok, err)
			-- While it waits, player 102 collects a coin.
			tw:_with(102, function(s)
				store.useGame.setState({ coins = s.coins + 1 })
			end)
			return coroutine.resume(co)
		end
		-- A bare yield: the turn fails, and both towns stay their own.
		local ok, err = run(function()
			tw:_with(101, function()
				store.useGame.setState({ coins = 50 })
				coroutine.yield()
				store.useGame.setState({ coins = store.useGame.getState().coins + 5 })
			end)
		end)
		expectEq(ok, false, "an interrupted turn fails")
		assert(string.find(tostring(err), "interrupted"), tostring(err))
		expectEq(tw:save(101).townName, "Uno", "101 keeps its town")
		expectEq(tw:save(102).townName, "Dos", "102 keeps its town")
		expectEq(tw:save(102).coins, 3, "102's coin")
		-- Through Towns.outside: the wait is safe and the turn goes on with its own town.
		ok, err = run(function()
			tw:_with(101, function()
				store.useGame.setState({ coins = 60 })
				tw:outside(coroutine.yield)
				store.useGame.setState({ coins = store.useGame.getState().coins + 5 })
			end)
		end)
		expectEq(ok, true, tostring(err))
		expectEq(tw:save(101).townName, "Uno", "101 still its town")
		expectEq(tw:save(101).coins, 65, "101's turn finished")
		expectEq(tw:save(102).coins, 4, "102's coin")
		-- A town closed while its turn waits stays closed.
		ok = run(function()
			tw:_with(101, function()
				tw:outside(function()
					coroutine.yield()
					tw:close(101)
				end)
			end)
		end)
		expectEq(ok, false, "closed mid-turn")
		expectEq(tw:isOpen(101), false, "stays closed")
		expectEq(tw:save(102).townName, "Dos", "102 untouched")
		tw:close(102)
	end)
end
