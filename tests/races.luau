--!nocheck
-- Tests for the server's races (Races): rivals, starting a race, and paying it from the client's
-- presses, on a starter town run by Towns with the transpiled store.

local Races = require("../src/server/Races")
local Towns = require("../src/server/Towns")
local DragRace = require("../src/shared/DragRace")
local race = require("../src/shared/Game/race")
local Js = require("../src/shared/Game/__js")

local NOW = 1760000000000
Js.setClock(function()
	return NOW
end)

-- Plain Luau has no Random: a seeded stand-in with the two calls Races uses.
local function rng(seed)
	local x = seed
	local function nextNumber()
		x = (x * 1103515245 + 12345) % 2147483648
		return x / 2147483648
	end
	return {
		NextNumber = function(_)
			return nextNumber()
		end,
		NextInteger = function(_, lo, hi)
			return lo + math.floor(nextNumber() * (hi - lo + 1))
		end,
	}
end

local G = "../src/shared/Game/"
-- Races here always run under a clear sky: with no seed, weather.ts raceWeather rolls the venue's
-- sky from Math.random (or the town's weather at the real clock), and a wet strip turned the
-- boss and challenger races into coin flips (the publish went red, 2026-12-21).
local clearSkies = setmetatable({
	raceWeather = function(at, seed, force)
		return require(G .. "weather").raceWeather(at, seed, force or "clear")
	end,
}, { __index = require(G .. "weather") })
local function setup(backend)
	local store = require(G .. "store")
	local towns = Towns.new(store, function()
		return NOW
	end)
	towns:open(1, nil)
	towns:open(2, nil)
	local t = 0
	local ghosts = require("../src/server/Ghosts").new(nil, function()
		return 1700000000 + t
	end)
	local races = Races.new(towns, {
		store = store,
		data = require(G .. "data"),
		raceCar = require(G .. "raceCar"),
		fairRace = require(G .. "fairRace"),
		fairPi = require(G .. "fairPi"),
		grip = require(G .. "grip"),
		weather = clearSkies,
		venues = require(G .. "scene_venues"),
		paintRivals = require(G .. "paintRivals"),
		rivals = require(G .. "rivals"),
		distance = require(G .. "distance"),
		DragRace = DragRace,
		tourRivals = require("../src/shared/TourRivals"),
		random = rng(7),
		clock = function()
			return t
		end,
		modes = {
			world = require("../src/server/Modes/World"),
			cup = require("../src/server/Modes/Cup"),
			tuner = require("../src/server/Modes/Tuner"),
			daily = require("../src/server/Modes/Daily"),
			trial = require("../src/server/Modes/Trial"),
			ghost = require("../src/server/Modes/Ghost"),
			tour = require("../src/server/Modes/Tour"),
			event = require("../src/server/Modes/Event"),
			boss = require("../src/server/Modes/Boss"),
		},
		bosses = require("../src/shared/Bosses"),
		bossClaims = require("../src/server/BossClaims").new(nil, function()
			return 1700000000 + t
		end),
		ghosts = ghosts,
		people = function(userId)
			local out = {}
			for _, id in { 1, 2 } do
				if id ~= userId then
					table.insert(out, { userId = id, name = `Player{id}`, here = true })
				end
			end
			return out
		end,
		boards = {
			trial = require("../src/server/Boards").new("Trial", backend, function()
				return t
			end),
			boss = require("../src/server/Boards").new("Boss", backend, function()
				return t
			end),
		},
		game = function(name)
			return require(G .. name)
		end,
	})
	return races, towns, function(dt)
		t += dt
	end
end

-- Drives a race the way a good player does, as the client would, and returns the presses.
local function drive(spec)
	local r = DragRace.new(spec)
	local holdTick = math.round(1.7 / DragRace.DT)
	local released = false
	while not r.done do
		if r.tick == holdTick then
			DragRace.input(r, "down")
		end
		if r.me.launched and not released then
			DragRace.input(r, "up")
			released = true
		end
		if r.me.launched and r.me.finished == nil and r.me.gear < race.TOP_GEAR and r.me.rpm >= 0.9 then
			DragRace.input(r, "down")
		end
		if r.me.gear >= 3 and not r.me.boostUsed then
			DragRace.input(r, "boost")
		end
		DragRace.step(r)
	end
	return r
end

-- DataStores that yield on every call, as Roblox's do, kept in memory. Each call yields once
-- (coroutine.yield), so a test can run another player's turn while a board read is in flight.
local function yieldingBackend()
	local stores = {}
	local function storeOf(name)
		local st = stores[name] or {}
		stores[name] = st
		return st
	end
	local function plain(name)
		local st = storeOf(name)
		return {
			GetAsync = function(_, key)
				coroutine.yield()
				return st[key]
			end,
			SetAsync = function(_, key, v)
				coroutine.yield()
				st[key] = v
			end,
			UpdateAsync = function(_, key, fn)
				coroutine.yield()
				local v = fn(st[key])
				if v ~= nil then
					st[key] = v
				end
				return st[key]
			end,
			GetSortedAsync = function(_, ascending, size, lo, hi)
				coroutine.yield()
				local rows = {}
				for k, v in st do
					if (lo == nil or v >= lo) and (hi == nil or v <= hi) then
						table.insert(rows, { key = k, value = v })
					end
				end
				table.sort(rows, function(a, b)
					return if ascending then a.value < b.value else a.value > b.value
				end)
				return {
					IsFinished = true,
					GetCurrentPage = function()
						return rows
					end,
					AdvanceToNextPageAsync = function() end,
				}
			end,
		}
	end
	return { ordered = plain, plain = plain }
end

-- Runs fn in a coroutine, and every time it yields (a DataStore call) runs between() first.
local function interleaved(fn, between)
	local co = coroutine.create(fn)
	local out = table.pack(coroutine.resume(co))
	local yields = 0
	while coroutine.status(co) == "suspended" do
		yields += 1
		between()
		out = table.pack(coroutine.resume(co))
	end
	assert(out[1], out[2])
	return yields, table.unpack(out, 2, out.n)
end

return function(test)
	test("races: three quick rivals that stay until one is raced", function()
		local races = setup()
		local a = races:quickRivals(1)
		assert(#a == 3, `{#a} rivals`)
		assert(races:quickRivals(1) == a, "same rivals")
		for _, r in a do
			assert(type(r.pi) == "number" and r.prize > 0 and r.carName, "rival card")
		end
	end)

	test("races: a quick race starts, spends fuel and pays a win", function()
		local races, towns, wait = setup()
		local fuel = towns:snapshot(1).save.fuel
		local coins = towns:snapshot(1).save.coins
		local started, why = races:start(1, "quick", 1)
		assert(started, `start: {why}`)
		assert(started.venue and started.venue.name, "venue")
		assert(started.spec.grip and started.spec.theirGrip, "grip")
		assert(towns:snapshot(1).save.fuel < fuel, "fuel spent")
		local run = drive(started.spec)
		local mine, theirs = DragRace.times(run)
		wait(DragRace.GO_TICK * DragRace.DT + mine + 1)
		local result, err = races:finish(1, run.events)
		assert(result, `finish: {err}`)
		assert(result.won == (mine < theirs), "same winner as the client saw")
		if result.won then
			assert(towns:snapshot(1).save.coins > coins, "paid")
		end
	end)

	test("races: a race finished too soon is refused", function()
		local races, _, wait = setup()
		local started = assert(races:start(1, "quick", 2))
		local run = drive(started.spec)
		wait(1)
		local result, why = races:finish(1, run.events)
		assert(result == nil and why == "too quick", tostring(why))
	end)

	test("races: the campaign lists its chapters and starts the first race", function()
		local races, _, wait = setup()
		local chapters = races:campaign(1)
		assert(#chapters > 0 and chapters[1].open and chapters[1].races[1].open, "first race open")
		local started, why = races:start(1, "campaign", { chapter = 0, race = 0 })
		assert(started, `start: {why}`)
		local run = drive(started.spec)
		wait(60)
		local result = assert(races:finish(1, run.events))
		assert(type(result.stars) == "number", "stars")
	end)

	test("races: campaign and town rivals match a lucky car, but pay as before", function()
		local races, towns = setup()
		local store = require(G .. "store")
		local data = require(G .. "data")
		local TourRivals = require("../src/shared/TourRivals")
		local before = races:campaign(1)[1].races[1].rival
		local stockPi = towns:_with(1, function(s)
			local _, pi = races:_car(s)
			return pi
		end)
		-- The starter car sits under Chapter 1's ladder: no change.
		assert(before.pi <= data.campaignRivalPi(data.CAMPAIGN[1], 0), `starter rival {before.pi}`)
		-- Swap the race car for a Mythic (PI 90), at a level that may race it (shared/Licence).
		towns:_with(1, function()
			local s = store.useGame.getState()
			local cars = table.clone(s.cars)
			local car = table.clone(cars[1])
			car.model = "raiden"
			car.upgrades = { engine = 0, turbo = 0, tires = 0, weight = 0 }
			car.mods = {}
			cars[1] = car
			store.useGame.setState({ cars = cars, raceCar = car.uid, level = math.max(s.level or 1, data.carDef("raiden").unlockLevel) })
		end)
		local myPi = towns:_with(1, function(s)
			local _, pi = races:_car(s)
			return pi
		end)
		assert(myPi > stockPi and myPi >= 80, `mythic pi {myPi}`)
		local after = races:campaign(1)[1].races[1].rival
		local want = TourRivals.scaled(data.campaignRivalPi(data.CAMPAIGN[1], 0), myPi)
		assert(want == myPi - 10, `scaled {want}`)
		assert(after.pi >= want - 20 and after.pi > before.pi + 20, `rival {before.pi} -> {after.pi}`)
		assert(after.model ~= before.model, "a matching car")
		assert(after.prize == before.prize, `prize {before.prize} -> {after.prize}`)
		-- The boss of the last chapter stays at its ladder.
		local last = data.CAMPAIGN[#data.CAMPAIGN]
		assert(TourRivals.scaled(data.campaignRivalPi(last, 4), myPi) == data.campaignRivalPi(last, 4), "last boss")
		-- The race starts at the raised PI.
		local started, why = races:start(1, "campaign", { chapter = 0, race = 0 })
		assert(started, `start: {why}`)
		assert(started.spec.rival.pi > before.pi + 20, `race pi {started.spec.rival.pi}`)
	end)

	test("races: a lucky car above the player's level doesn't race (shared/Licence)", function()
		local races, towns = setup()
		local store = require(G .. "store")
		local stock = towns:_with(1, function(s)
			local car = races:_car(s)
			return car.uid
		end)
		towns:_with(1, function()
			local s = store.useGame.getState()
			local cars = table.clone(s.cars)
			table.insert(cars, { uid = "lucky", model = "raiden", color = "#ff0000", upgrades = { engine = 0, turbo = 0, tires = 0, weight = 0 }, mods = {} })
			store.useGame.setState({ cars = cars, raceCar = "lucky", level = 3 })
		end)
		local raced, saved = towns:_with(1, function(s)
			local car = races:_car(s)
			return car.uid, store.useGame.getState().raceCar
		end)
		assert(raced == stock, `raced {raced}`)
		assert(saved == stock, `save points at {saved}`)
	end)

	test("races: paint rivals race at their venue over their distance, and a first win opens the colour", function()
		local races, towns, wait = setup()
		local list = races:rows(1)
		assert(#list == 16 and list[1].prize > 0 and list[1].wins == 0, "roster")
		-- Marina races over a half mile at the beach.
		local started, why = races:start(1, "row", "marina")
		assert(started, `start: {why}`)
		assert(started.spec.track == 800 and started.spec.build ~= nil, "half mile with the build")
		assert(started.venue.id == "beach", started.venue.id)
		local run = drive(started.spec)
		local mine, theirs = DragRace.times(run)
		wait(60)
		local result = assert(races:finish(1, run.events))
		assert(result.won == (mine < theirs), "same winner")
		local row = towns:snapshot(1).save.rivalRow or {}
		if result.won then
			assert(result.paint == "#00acc1" and row.marina == 1, "colour won")
			assert(races:rows(1)[6].wins == 1, "counted")
		else
			assert(result.paint == nil and (row.marina or 0) == 0, "no colour")
		end
		assert(races:start(1, "row", "nobody") == nil, "unknown rival")
	end)

	test("races: the rival in town, with no double or nothing", function()
		local races, towns, wait = setup()
		local rivals = require(G .. "rivals")
		local store = require(G .. "store")
		local started, why = races:start(1, "rival")
		assert(started == nil and why:find("level"), tostring(why))
		towns:_with(1, function()
			store.useGame.setState({ level = rivals.RIVAL_LEVEL, xp = 0 })
		end)
		started, why = races:start(1, "rival")
		assert(started, `start: {why}`)
		assert(started.rival.id == "rival-" .. rivals.RIVALS[1].id and started.rival.visit == 0, started.rival.id)
		local run = drive(started.spec)
		local mine, theirs = DragRace.times(run)
		wait(60)
		local result = assert(races:finish(1, run.events))
		assert(result.won == (mine < theirs), "same winner")
		-- No betting on Roblox: a win pays the prize and offers no double or nothing.
		assert(result.bet == nil, "no double or nothing")
		assert(races:start(1, "bet") == nil, "no bet mode")
	end)

	test("races: the World Tour opens at Street Racer and pays through worldTourResult", function()
		local races, towns, wait = setup()
		local store = require(G .. "store")
		local wt = require(G .. "worldTour")
		local started, why = races:start(1, "world", 0)
		assert(started == nil and why:find("World Tour"), tostring(why))
		towns:_with(1, function()
			store.useGame.setState({ trophies = 400 })
		end)
		assert(races:start(1, "world", 1) == nil, "only the next country")
		started, why = races:start(1, "world", 0)
		assert(started, `start: {why}`)
		assert(started.venue.id == "giza" and started.rival.id == "world-0", started.venue.id)
		assert(started.rival.prize == wt.worldPrize(0, true), "first-win prize")
		local run = drive(started.spec)
		local mine, theirs = DragRace.times(run)
		wait(60)
		local result = assert(races:finish(1, run.events))
		assert(result.won == (mine < theirs), "same winner")
		assert((towns:snapshot(1).save.worldTour or 0) == (if result.won then 1 else 0), "progress")
	end)

	test("races: the Pro Tour opens after Back Streets and pays the leg bonus for the boss", function()
		local races, towns, wait = setup()
		local store = require(G .. "store")
		local data = require(G .. "data")
		local tour = require(G .. "tour")
		local distance = require(G .. "distance")
		local fairRace = require(G .. "fairRace")
		local started, why = races:start(1, "tour", nil)
		assert(started == nil and why:find("Pro Tour"), tostring(why))
		local ch = data.CAMPAIGN[1]
		local done = {}
		for i = 0, data.CAMPAIGN_RACES - 1 do
			done[data.campaignRaceId(ch, i)] = 1
		end
		-- The leg's boss is next.
		towns:_with(1, function()
			store.useGame.setState({ campaign = done, tour = tour.TOUR_RACES - 1, fuel = 500 })
		end)
		local won = false
		for _ = 1, 8 do
			local coins = towns:snapshot(1).save.coins
			started, why = races:start(1, "tour", nil)
			assert(started, `start: {why}`)
			local race = tour.TOUR_RACES - 1
			assert(started.rival.id == `tour-{race}` and started.rival.boss and started.rival.name == tour.tourRivalName(race), started.rival.id)
			assert(started.venue.id == tour.tourLeg(0).venue and started.venue.dist == distance.tourDist(race), "the leg's venue and distance")
			towns:_with(1, function()
				assert(started.rival.prize == fairRace.tourPayNow(race), "pays what the web's button says")
			end)
			local run = drive(started.spec)
			local mine, theirs = DragRace.times(run)
			wait(60)
			local result = assert(races:finish(1, run.events))
			assert(result.won == (mine < theirs), "same winner")
			local snap = towns:snapshot(1)
			local save = snap.save
			if result.won then
				assert(save.tour == tour.TOUR_RACES and result.tour == tour.TOUR_RACES, "next leg")
				assert(result.legBonus == tour.tourLegBonus(0), "boss bonus")
				assert(save.coins - coins >= tour.tourLegBonus(0) + started.rival.prize, `paid {save.coins - coins}`)
				local popup = snap.popups.tourPrize
				assert(popup and popup.leg == 0 and popup.coins == tour.tourLegBonus(0), "prize card")
				won = true
				break
			end
			assert(save.tour == tour.TOUR_RACES - 1 and result.legBonus == nil, "a loss stays put")
		end
		assert(won, "beat the boss in eight goes")
		-- The next leg starts at its first race.
		started = assert(races:start(1, "tour", nil))
		assert(started.rival.id == `tour-{tour.TOUR_RACES}` and started.venue.id == tour.tourLeg(1).venue, "leg 2")
	end)

	test("races: the weekly event locks in your PI, climbs to the boss and wins its skin", function()
		local races, towns, wait = setup()
		local store = require(G .. "store")
		local events = require(G .. "events")
		local raceCar = require(G .. "raceCar")
		local e = events.eventFor()
		towns:_with(1, function()
			store.useGame.setState({ fuel = 1000 })
		end)
		local base = raceCar.carPi(raceCar.bestCar(towns:snapshot(1).save.cars))
		local wins = 0
		for _ = 1, 30 do
			if wins >= events.EVENT_RACES then
				break
			end
			local started, why = races:start(1, "event", nil)
			assert(started, `start: {why}`)
			assert(started.rival.id == `event-{e.id}-{wins}` and started.rival.name == e.rivals[wins + 1], started.rival.id)
			assert(started.rival.prize == events.eventPrize(base, wins) and started.venue.id == e.venue, "prize and venue")
			local ev = towns:snapshot(1).save.event
			assert(ev and ev.pi == base and ev.won == wins, "entered at your best car's PI")
			local run = drive(started.spec)
			local mine, theirs = DragRace.times(run)
			wait(60)
			local result = assert(races:finish(1, run.events))
			assert(result.won == (mine < theirs), "same winner")
			if result.won then
				wins += 1
			end
			assert(towns:snapshot(1).save.event.won == wins, "progress")
			if wins == events.EVENT_RACES then
				local save = towns:snapshot(1).save
				assert(table.find(save.skins or {}, e.skin), "the event's skin")
				assert(result.eventPrize and result.eventPrize.skin == e.skin and result.eventPrize.coins == events.eventBonus(base), "boss bonus")
			else
				assert(result.eventPrize == nil, "no prize card yet")
			end
		end
		assert(wins == events.EVENT_RACES, `won {wins}`)
		local again, why = races:start(1, "event", nil)
		assert(again == nil and why:find("next week"), tostring(why))
	end)

	test("races: the weekly boss is a best-of-three at the perfect-run edge, paid once a week", function()
		require("../src/server/Modes/Boss").reset()
		local races, towns, wait = setup()
		local store = require(G .. "store")
		local trial = require(G .. "trial")
		local events = require(G .. "events")
		local raceCar = require(G .. "raceCar")
		local fairPi = require(G .. "fairPi")
		local Bosses = require("../src/shared/Bosses")
		local week = trial.trialWeek()
		local b = Bosses.forWeek(week)
		towns:_with(1, function()
			store.useGame.setState({ fuel = 1000 })
		end)
		local before = towns:snapshot(1).save
		local base = raceCar.carPi(raceCar.bestCar(before.cars))
		local page = races:list(1, "boss", nil)
		assert(page and page.boss == b.id and page.wins == 0 and page.losses == 0 and not page.slain, "page")
		assert(page.prize.coins == events.eventBonus(base) * Bosses.PRIZE.coinsX, "prize")

		-- Two losses (never launching) lose the series.
		for i = 1, 2 do
			local started = assert(races:start(1, "boss", nil))
			assert(started.rival.id == `boss-{b.id}-{i - 1}` and started.venue.id == b.venue, started.rival.id)
			assert(started.rival.shift == 1 and started.rival.skill ~= nil, "perfect shifts and a skill")
			wait(60)
			local result = assert(races:finish(1, {}))
			assert(not result.won and result.boss.losses == i, "a loss")
			assert(result.boss.state == (if i == 2 then "lost" else "on"), result.boss.state)
		end
		assert(races:list(1, "boss", nil).losses == 0, "a new series after a lost one")

		-- Good driving wins a series (two wins before two losses) and the prize, once.
		local function series(): any
			local last
			for _ = 1, 3 do
				local started = assert(races:start(1, "boss", nil))
				local myPi = started.spec.myPi
				assert(started.rival.pi <= myPi, `boss PI {started.rival.pi} at or under the car's {myPi}`)
				if b.dist == "quarter" then
					assert(started.rival.pi == fairPi.fairRivalPi(250, myPi, 1, started.rival.skill), "the perfect-run edge")
				end
				local run = drive(started.spec)
				wait(60)
				last = assert(races:finish(1, run.events))
				if last.boss.state ~= "on" then
					break
				end
			end
			return last
		end
		local coins, bucks = towns:snapshot(1).save.coins, towns:snapshot(1).save.bucks
		local crates = #(towns:snapshot(1).save.freeCrates or {})
		local won = series()
		assert(won.boss.state == "won", `series {won.boss.state} {won.boss.wins}-{won.boss.losses}`)
		assert(won.boss.prize and won.boss.place == 1, "prize and board")
		local save = towns:snapshot(1).save
		assert(save.coins >= coins + won.boss.prize.coins and save.bucks == bucks + Bosses.PRIZE.bucks, "paid coins and gems")
		assert(#(save.freeCrates or {}) == crates + Bosses.PRIZE.crates, "gold crate")
		assert(races:list(1, "boss", nil).slain, "slain this week")
		local again = series()
		assert(again.boss.state == "won" and again.boss.prize == nil, "no second prize this week")
	end)

	test("races: the Daily Run races the day's loaner against par and pays the first run", function()
		local races, towns, wait = setup()
		local daily = require(G .. "daily")
		local trial = require(G .. "trial")
		local run = daily.dailyRun()
		local save = towns:snapshot(1).save
		local fuel, coins = save.fuel, save.coins
		local started, why = races:start(1, "daily", nil)
		assert(started, `start: {why}`)
		assert(started.rival.id == "trial" and started.spec.ghost == run.par, "par ghost")
		assert(started.car and started.car.model == run.car.id and started.car.color == run.color, "loaner")
		assert(started.spec.myPi == run.pi, `stock loaner PI {started.spec.myPi} vs {run.pi}`)
		assert(started.venue.id == run.venue.id, "the day's venue")
		assert(towns:snapshot(1).save.fuel == fuel - trial.TRIAL_FUEL, "a trial's fuel")
		local r = drive(started.spec)
		local mine = DragRace.times(r)
		wait(60)
		local result = assert(races:finish(1, r.events))
		assert(result.paidNow and result.par == run.par and result.best == mine, "first run")
		local pay = daily.DAILY_PAY[math.min(daily.dailyMedal(run, mine), #daily.DAILY_MEDALS - 1) + 1]
		assert(result.coins > 0 and towns:snapshot(1).save.coins > coins, `paid {result.coins} (base {pay})`)
		local d = towns:snapshot(1).save.daily
		assert(d and d.day == run.day and d.paid and d.best == mine, "kept in the save")
		local m = towns:snapshot(1).save.mastery or {}
		assert(next(m) == nil or not m[run.car.id], "no mastery for a ghost run")
		-- Again: no pay the second time.
		started = assert(races:start(1, "daily", nil))
		r = drive(started.spec)
		wait(60)
		local c2 = towns:snapshot(1).save.coins
		result = assert(races:finish(1, r.events))
		assert(not result.paidNow and towns:snapshot(1).save.coins == c2, "only the first run pays")
	end)

	test("races: a ghost run finishes at the ghost's time", function()
		local spec = { myPi = 40, rival = { pi = 0, shift = 1 }, seed = 3, track = 400, ghost = 13.5 }
		local run = drive(spec)
		local _, theirs = DragRace.times(run)
		assert(theirs == 13.5, tostring(theirs))
	end)

	test("races: a time trial chases par, goes on the board, then chases your best", function()
		local races, towns, wait = setup()
		local Js = require(G .. "__js")
		local trial = require(G .. "trial")
		local page = races:list(1, "trial")
		assert(page.ghost == "Par" and page.board.total == 0 and #page.prizes == 0, "fresh board")
		local started, why = races:start(1, "trial")
		assert(started, `start: {why}`)
		assert(started.spec.ghost == page.target and started.rival.id == "trial", "chases par")
		assert(started.venue.id == trial.trialVenue(trial.trialWeek()).id, "this week's venue")
		local run = drive(started.spec)
		local mine = DragRace.times(run)
		wait(60)
		local result = assert(races:finish(1, run.events))
		assert(result.trial, "no trial result"); assert(result.trial.kept == math.round(mine * 1000) / 1000 and result.trial.place == 1, `posted {result.trial.kept} {mine} {result.trial.place}`)
		page = races:list(1, "trial")
		assert(page.ghost == "Your best" and page.target == result.trial.kept and page.board.me.place == 1, "your best")
		assert(page.board.top[1].town and page.board.top[1].look.model, "row details")
		-- Next week, last week's place pays once.
		NOW += 7 * 86400000
		page = races:list(1, "trial")
		assert(#page.prizes == 1 and page.prizes[1].place == 1, "prize waiting")
		local bucks = towns:snapshot(1).save.bucks
		local got = assert(races:act(1, "trial", { claim = page.prizes[1].week }))
		assert(got.bucks == trial.TRIAL_PRIZES[1].bucks and towns:snapshot(1).save.bucks == bucks + got.bucks, "paid")
		assert(races:act(1, "trial", { claim = page.prizes[1].week }) == nil, "only once")
		assert(#races:list(1, "trial").prizes == 0, "claimed")
		NOW -= 7 * 86400000
		local _ = Js
	end)

	test("races: ghost races chase a par until there's a time, keep your best and send taunts", function()
		local races, towns, wait = setup()
		-- Player 2 has never opened the page: nothing to race yet.
		assert(#races:list(1, "ghost").people == 0, "no ghosts yet")
		assert(races:start(1, "ghost", { vs = 2 }) == nil, "can't race an unknown ghost")
		assert(races:start(1, "ghost", { vs = 1 }) == nil, "can't race yourself")
		-- Once they have (or save), their best car races as a par.
		races:list(2, "ghost")
		local page = races:list(1, "ghost")
		local g = page.people[1]
		assert(#page.people == 1 and g.owner == 2 and g.par and g.t == math.round(race.raceFloor(g.pi) * 1.3 * 100) / 100, "par ghost")
		local fuel = towns:snapshot(1).save.fuel
		local started, why = races:start(1, "ghost", { vs = 2 })
		assert(started, `start: {why}`)
		assert(started.spec.ghost == g.t and started.rival.id == "ghost", "chases their par")
		assert(towns:snapshot(1).save.fuel == fuel - require(G .. "data").RACE_FUEL, "fuel")
		local coins = towns:snapshot(1).save.coins
		local run = drive(started.spec)
		local mine = DragRace.times(run)
		wait(60)
		local result = assert(races:finish(1, run.events))
		local r = result.ghost
		assert(r and r.kept == math.round(math.max(mine, race.raceFloor(started.spec.myPi)) * 1000) / 1000, "kept time")
		assert(r.won == (r.kept < g.t) and result.won == r.won and r.best == r.kept, "won and best")
		assert(towns:snapshot(1).save.coins == coins and result.xp == 0, "no prizes")
		-- Brag taunts only after a win.
		for _, t in r.taunts do
			assert(r.won or t.id >= 10, "brag taunt offered after a loss")
		end
		assert(races:act(1, "ghost", { taunt = 0 }) == (if r.won then "sent" else "no"), "brag taunt")
		if not r.won then
			assert(races:act(1, "ghost", { taunt = 10 }) == "sent", "taunt sent")
		end
		assert(races:act(1, "ghost", { taunt = 11 }) == "no", "one taunt a run")
		local inbox = races:list(2, "ghost").inbox
		assert(#inbox == 1 and inbox[1].from == 1 and inbox[1].t == r.kept and inbox[1].text, "inbox")
		-- Player 1 now races as their best for player 2.
		local theirs = races:list(2, "ghost").people[1]
		assert(theirs.owner == 1 and not theirs.par and theirs.t == r.kept, "best is the ghost")
		-- Three taunts a day to the same player.
		for i = 2, 4 do
			local again = assert(races:start(1, "ghost", { vs = 2 }))
			local rr = drive(again.spec)
			wait(60)
			assert(races:finish(1, rr.events))
			assert(races:act(1, "ghost", { taunt = 12 }) == (if i <= 3 then "sent" else "limit"), `taunt {i}`)
		end
		inbox = races:list(2, "ghost").inbox
		assert(#inbox == 3, `{#inbox} taunts`)
		assert(races:act(2, "ghost", { seen = { inbox[1].id, inbox[2].id } }))
		assert(#races:list(2, "ghost").inbox == 1, "seen ones cleared")
	end)

	test("races: a Time Trial time becomes your ghost", function()
		local races, _, wait = setup()
		local started = assert(races:start(1, "trial"))
		local run = drive(started.spec)
		wait(60)
		local result = assert(races:finish(1, run.events))
		local g = races:list(2, "ghost").people[1]
		assert(g and g.owner == 1 and not g.par and g.t == result.trial.kept, `trial time is the ghost {g and g.t} {g and g.par} {result.trial.kept} {result.trial.t}`)
	end)

	test("races: a Tuner Trial needs its build, races the built host and pays through tunerResult", function()
		local races, towns, wait = setup()
		local store = require(G .. "store")
		local data = require(G .. "data")
		local tuner = require(G .. "tuner")
		local t = tuner.tunerTrial("downforce")
		local started, why = races:start(1, "tuner", "downforce")
		assert(started == nil and why:find("Fit"), tostring(why))
		assert(races:start(1, "tuner", "nope") == nil, "not a trial")
		-- Build the race car for it: a spoiler, snow studs and the tuning it asks for (and more).
		towns:_with(1, function()
			local s = store.useGame.getState()
			local cars = table.clone(s.cars)
			local car = table.clone(cars[1])
			local body = data.carDef(car.model).body
			local spoiler
			for _, m in data.MODS do
				if m.slot == "spoiler" and data.modFits(m, body) and not spoiler then
					spoiler = m.id
				end
			end
			car.mods = { spoiler, "snowstuds" }
			car.upgrades = { engine = 5, turbo = 5, tires = 5, weight = 5 }
			cars[1] = car
			store.useGame.setState({ cars = cars, raceCar = car.uid })
		end)
		started, why = races:start(1, "tuner", "downforce")
		assert(started, `start: {why}`)
		assert(started.rival.id == "tuner-downforce" and started.venue.id == "snow", started.rival.id)
		assert(started.rival.prize == tuner.tunerPrize(t, true), "first-win prize")
		assert(#started.rival.mods == #tuner.hostMods(t) and #started.rival.mods == 2, "the host's build")
		local run = drive(started.spec)
		local mine, theirs = DragRace.times(run)
		wait(60)
		local result = assert(races:finish(1, run.events))
		assert(result.won == (mine < theirs), "same winner")
		local tw = (towns:snapshot(1).save.tuner or {}).downforce or 0
		assert(tw == (if result.won then 1 else 0), "progress")
		assert(result.pattern == (if result.won then "hex" else nil), "the pattern on a first win")
	end)

	test("races: Class Cups take a car of the class, pay through cupResult and show mastery", function()
		local races, towns, wait = setup()
		local store = require(G .. "store")
		local cups = require(G .. "cups")
		local classes = require(G .. "classes")
		local save0 = towns:snapshot(1).save
		local model = require(G .. "raceCar").raceCarOf(save0.cars, save0.raceCar).model
		local mine = classes.classOf(model).id
		local other
		for _, r in cups.CUP_RACES do
			if not cups.cupFits(r, model) then
				other = r
				break
			end
		end
		local started, why = races:start(1, "cup", other.id)
		assert(started == nil and why == `Race with a {classes.carClass(other.cls).name} car for this cup`, tostring(why))
		local r = cups.cupRacesOf(mine)[1]
		-- Nine races in: the next one reaches Bronze.
		towns:_with(1, function()
			store.useGame.setState({ mastery = { [model] = { races = 9, wins = 0, modes = {}, upsets = 0, tier = 0 } } })
		end)
		local result
		for i = 1, 6 do
			towns:_with(1, function()
				store.useGame.setState({ fuel = 100 })
			end)
			started, why = races:start(1, "cup", r.id)
			assert(started, `start: {why}`)
			assert(started.rival.id == `cup-{r.id}` and started.venue.id == r.venue, started.rival.id)
			assert(started.rival.prize == cups.cupPrize(r, true), "first-win prize")
			local run = drive(started.spec)
			local a, b = DragRace.times(run)
			wait(60)
			result = assert(races:finish(1, run.events))
			assert(result.won == (a < b), "same winner")
			if i == 1 then
				assert(result.mastery and result.mastery.tier == 1 and result.mastery.model == model, "Bronze shown")
			end
			if result.won then
				break
			end
			assert(not result.cupCrate, "no crate for a loss")
		end
		assert(result.won, "won in six tries")
		local save = towns:snapshot(1).save
		assert(save.cups[r.id] == 1 and result.cupWins == 1, "counted")
		assert(result.cupCrate == cups.CUP_CRATE, "the crate shown")
		assert(table.find(save.freeCrates, cups.cupCrateSource(r.id)), "the crate given")
		towns:_with(1, function()
			local now = store.useGame.getState()
			assert(now.cupPrize == nil and now.masteryPrize == nil, "popups cleared")
		end)
		-- A rematch pays the usual prize and gives no crate.
		towns:_with(1, function()
			store.useGame.setState({ fuel = 100 })
		end)
		started = assert(races:start(1, "cup", r.id))
		assert(started.rival.prize == cups.cupPrize(r, false), "rematch prize")
		-- Races a started race to the end: driven well, or (lazy) never touching the pedal.
	local function finishOf(races, wait, started, lazy)
		local run = if lazy then DragRace.replay(started.spec, {}) else drive(started.spec)
		local mine = DragRace.times(run)
		wait(DragRace.GO_TICK * DragRace.DT + math.min(mine, DragRace.MAX_SECONDS) + 1)
		return assert(races:finish(1, run.events))
	end

	test("races: a quick race won brings a faster challenger, a loss the rematch", function()
		local races, towns, wait = setup()
		local store = require(G .. "store")
		local challenger = require(G .. "challenger")
		towns:_with(1, function()
			store.useGame.setState({ fuel = 100 })
		end)
		assert(races:start(1, "next", nil) == nil, "nothing on offer before a race")
		local started = assert(races:start(1, "quick", 1))
		local res = finishOf(races, wait, started)
		assert(res.won, "a clean run beats the slowest rival")
		assert(res.next and res.next.challenger, "a challenger is offered")
		local chal = assert(races:start(1, "next", nil))
		assert(chal.rival.id == "chal-0" and chal.rival.name == res.next.name, chal.rival.id)
		assert(chal.rival.pi >= started.rival.pi, "faster than the car beaten")
		assert(chal.rival.prize == math.floor((150 + chal.spec.rival.pi * 6) * challenger.CHALLENGER_BONUS + 0.5), "half as much again")
		local lost = finishOf(races, wait, chal, true)
		assert(not lost.won and lost.next and not lost.next.challenger, "a loss offers the rematch")
		local again = assert(races:start(1, "next", nil))
		assert(again.rival.id == "chal-0" and again.rival.name == chal.rival.name, "the same challenger")
	end)

	test("races: a campaign win offers the chapter's next race, a loss the retry", function()
		local races, towns, wait = setup()
		local store = require(G .. "store")
		towns:_with(1, function()
			store.useGame.setState({ fuel = 100 })
		end)
		local lost = finishOf(races, wait, assert(races:start(1, "campaign", { chapter = 0, race = 0 })), true)
		assert(not lost.won and lost.next and lost.next.retry and lost.next.race == 0, "retry")
		local won = finishOf(races, wait, assert(races:start(1, "campaign", { chapter = 0, race = 0 })))
		assert(won.won and won.stars > 0, "won with stars")
		assert(won.next and not won.next.retry and won.next.chapter == 0 and won.next.race == 1 and won.next.prize > 0, "next race")
		assert(races:start(1, "campaign", { chapter = won.next.chapter, race = won.next.race }), "the next race starts")
	end)
end)
	test("races: a board's DataStore calls never run inside a town's turn (another player's turn can't swap towns)", function()
		require("../src/server/Modes/Boss").reset()
		local races, towns, wait = setup(yieldingBackend())
		local store = require(G .. "store")
		towns:_with(1, function()
			store.useGame.setState({ fuel = 1000, coins = 11111, townName = "Oneville" })
		end)
		towns:_with(2, function()
			store.useGame.setState({ coins = 22222, townName = "Twoburg" })
		end)
		-- While player 1's call waits on a DataStore, player 2 does something in their town.
		local n = 0
		local function other()
			n += 1
			towns:_with(2, function(s)
				store.useGame.setState({ coins = s.coins + 1 })
			end)
		end
		local function check(what)
			local one, two = towns:snapshot(1).save, towns:snapshot(2).save
			assert(one.townName == "Oneville", `{what}: player 1's town became {one.townName}`)
			assert(two.townName == "Twoburg" and two.coins == 22222 + n, `{what}: player 2's town {two.townName} {two.coins}`)
		end
		local yields = interleaved(function()
			return races:list(1, "trial")
		end, other)
		assert(yields > 0, "the backend yields")
		check("trial page")
		local started = select(2, interleaved(function()
			return races:start(1, "trial")
		end, other))
		assert(started, "trial start")
		check("trial start")
		local run = drive(started.spec)
		wait(60)
		local result = select(2, interleaved(function()
			return races:finish(1, run.events)
		end, other))
		assert(result and result.trial and result.trial.place == 1, "trial posted")
		check("trial finish")
		NOW += 7 * 86400000
		local page = select(2, interleaved(function()
			return races:list(1, "trial")
		end, other))
		assert(#page.prizes == 1, "prize waiting")
		local bucks = towns:snapshot(1).save.bucks
		local got = select(2, interleaved(function()
			return races:act(1, "trial", { claim = page.prizes[1].week })
		end, other))
		NOW -= 7 * 86400000
		assert(got and towns:snapshot(1).save.bucks == bucks + got.bucks, "trial prize paid")
		check("trial prize")
		-- The boss: its page, and a won series paying the prize.
		select(2, interleaved(function()
			return races:list(1, "boss", nil)
		end, other))
		check("boss page")
		local coins = towns:snapshot(1).save.coins
		local last
		for _ = 1, 3 do
			local st = select(2, interleaved(function()
				return races:start(1, "boss", nil)
			end, other))
			local r = drive(st.spec)
			wait(60)
			last = select(2, interleaved(function()
				return races:finish(1, r.events)
			end, other))
			check("boss race")
			if last.boss.state ~= "on" then
				break
			end
		end
		assert(last.boss.state == "won" and last.boss.prize, `series {last.boss.state}`)
		assert(towns:snapshot(1).save.coins >= coins + last.boss.prize.coins, "boss prize paid")
	end)

	-- ── Lap races against AI drivers (shared/LapRace, server/LapRaces) ──
	local LapRace = require("../src/shared/LapRace")

	test("lap races: an AI driver's race is worked out the same every time", function()
		local car = { pi = 40, pace = 1.3, slot = 2 }
		-- (And a player's shared track, on its stage: shared/TrackKit's sample oval.)
		local TK = require("../src/shared/TrackKit")
		LapRace.custom(LapRace.CUSTOM .. "BCDFG", { p = TK.encode(TK.sample()), stage = 2, name = "Test Oval" })
		assert(LapRace.isCustom("u:BCDFG") and not LapRace.isCustom("hub"), "custom ids")
		for _, id in { "hub", "raceway", "u:BCDFG" } do
			local a = LapRace.plan(id, 2, car, 1234)
			local b = LapRace.plan(id, 2, car, 1234)
			assert(a.finish == b.finish and #a.t == #b.t, `{id}: same plan`)
			for i = 2, #a.t do
				assert(a.t[i] > a.t[i - 1], `{id}: time goes on`)
			end
			-- Half way round, and back.
			local d = a.dist / 2
			local t = LapRace.timeAt(a, d)
			assert(math.abs(LapRace.distAt(a, t) - d) < 0.5, `{id}: distAt(timeAt)`)
			assert(LapRace.distAt(a, -1) == 0 and LapRace.distAt(a, a.finish + 5) == a.dist, `{id}: ends`)
			-- A real lap: no quicker than the track allows, no slower than a crawl.
			local track = LapRace.track(id)
			local lap = (a.finish - LapRace.timeAt(a, a.back)) / 2
			assert(lap > track.minLap and lap < track.minLap * 4, `{id}: lap {lap}`)
			-- A quicker car is quicker.
			local fast = LapRace.plan(id, 2, { pi = 80, pace = 1.3, slot = 2 }, 1234)
			assert(fast.finish < a.finish, `{id}: PI counts`)
			-- Every grid slot is behind the line, the player's at the back.
			for slot = 1, LapRace.FIELD do
				assert(LapRace.back(track, slot) > 0 and LapRace.back(track, slot) < 80, `{id}: slot {slot}`)
			end
			assert(LapRace.back(track, LapRace.ME) >= LapRace.back(track, 1), `{id}: player at the back`)
			-- Where a point is round the track, and back again.
			local x, z = track.at(track.length / 3)
			local away, s = track.nearest(x, z)
			assert(away < 1 and s and math.abs(s - track.length / 3) < 2, `{id}: nearest(at) {away} {s}`)
			assert(#track.checkpoints(2) > 2, `{id}: checkpoints`)
		end
		local mine = LapRace.track("u:BCDFG")
		assert(mine.custom and mine.name == "Test Oval", "a player's track")
		local sx, sz = TK.stage(2)
		local gx = mine.grid[1]
		assert(TK.stageAt(gx.x, gx.z) == 2, "grid on its stage")
		assert(sx and sz, "stage corner")
		if mine.pose and Vector3 then
			local feet, fwd = mine.pose(10, 0)
			assert(math.abs(fwd.Magnitude - 1) < 1e-3 and feet.Y > mine.y - 5, "pose")
		end
		assert(LapRace.lapsFor("quick") == 1 and LapRace.lapsFor("campaign", 0, 5) == 2 and LapRace.lapsFor("campaign", 4, 5) == 3 and LapRace.lapsFor("rival") == 2, "laps")
		assert(LapRace.clock(62.35) == "1:02.35" and LapRace.clock(42.1) == "42.10", "clock")
		assert(LapRace.ordinal(1) == "1st" and LapRace.ordinal(2) == "2nd" and LapRace.ordinal(3) == "3rd" and LapRace.ordinal(6) == "6th", "ordinal")
	end)

	test("rivals' clock: an uneven server clock never makes a rival twitch, and it stays true", function()
		local RD = require("../src/shared/RivalDriver")
		local flow = RD.clock()
		local real, last = -3, nil :: number?
		for i = 1, 60 * 60 do
			-- (Frames of 8 to 40 ms, a hitch now and then, read up to 12 ms late.)
			local dt = if i % 400 == 0 then 0.18 else 0.008 + (i * 7919 % 33) / 1000
			real += dt
			local t = flow(real + (i * 104729 % 13) / 1000, dt)
			if last then
				local rate = (t - last) / dt
				assert(rate > 0.79 and rate < 1.21, `the rivals ran at {rate} times their speed for a frame`)
			end
			assert(math.abs(t - real) < 0.03, "the clock wandered off")
			last = t
		end
		assert(flow(real + 5, 0.016) == real + 5, "a clock that far out goes straight to the time")
	end)

	test("lap races: rivals drive like people, and take the time their pace says", function()
		local RD = require("../src/shared/RivalDriver")
		local CF = require("../src/shared/CarFeel")
		for _, id in { "hub", "raceway" } do
			local track = LapRace.track(id)
			-- The racing line stays on the road, and is quicker than its middle.
			local line = LapRace.line(track)
			local used = 0
			for _, l in line.lane do
				assert(math.abs(l) <= track.half - LapRace.KEEP_IN + 1e-6, `{id}: line off the road`)
				used = math.max(used, math.abs(l))
			end
			assert(used > 10, `{id}: the line uses the road`)
			for _, name in { "a", "b", "c", "d" } do
				for _, c in { { 29, 1.7 }, { 60, 1.25 }, { 100, 1.08 } } do
					local plan = LapRace.plan(id, 2, { pi = c[1], pace = c[2], slot = 2, name = name }, 77)
					local ideal = LapRace.ideal(track, 2, plan.back, c[1])
					assert(math.abs(plan.finish / ideal / c[2] - 1) < 0.02, `{id}: pace {plan.finish / ideal} not {c[2]}`)
					-- Never quicker than the car, never a jump in speed, and it does slow for bends.
					local top = CF.tune(c[1]).top * CF.BOOST
					local slow, fast, was = math.huge, 0, nil
					for t = 0, plan.finish, 1 / 30 do
						local _, v = LapRace.stateAt(plan, t)
						assert(v <= top * 1.02, `{id}: {v} past the car's top {top}`)
						assert(was == nil or math.abs(v - was) < 5, `{id}: speed jumps {was} to {v}`)
						was = v
						if t > 10 then
							slow, fast = math.min(slow, v), math.max(fast, v)
						end
					end
					assert(c[2] > 1.4 or fast > slow * 1.2, `{id}: one speed all the way ({slow} to {fast})`)
				end
			end
		end
		-- The same name always drives the same way.
		assert(RD.styleOf("Big Mike") == RD.styleOf("Big Mike"), "style")
		-- Every slower chapter is easier, a new player's first race easiest of all.
		local last = LapRace.rivalPace("campaign", { chapter = 0, race = 0, first = true })
		for ch = 0, 6 do
			for r = 0, 4 do
				local pace = LapRace.rivalPace("campaign", { chapter = ch, race = r, races = 5 })
				assert(pace <= last, `chapter {ch} race {r}: {pace} after {last}`)
				last = pace
			end
		end
		assert(last >= LapRace.FAIR, "the last race can be won")
		assert(LapRace.rivalPace("next", { id = "chal-3" }) < LapRace.rivalPace("next", { id = "chal-0" }), "challengers get quicker")
		assert(LapRace.rivalPace("quick", { id = "ai-2" }) < LapRace.rivalPace("quick", { id = "ai-0" }), "quick rivals easy to hard")
	end)

	test("lap races: the field races round each other and the player, never through", function()
		for _, id in { "hub", "raceway" } do
			local track = LapRace.track(id)
			local field = {}
			for i, pace in { 1.2, 1.32, 1.23, 1.38, 1.27 } do
				field[i] = LapRace.racer(track, LapRace.plan(id, 2, { pi = 60, pace = pace, slot = i, name = LapRace.DRIVERS[i] }, 5), 11, 4.2)
			end
			local my = LapRace.plan(id, 2, { pi = 60, pace = 1.1, slot = LapRace.ME }, 9)
			local dt, through = 1 / 30, 0
			for t = dt, my.finish, dt do
				local d, v = LapRace.stateAt(my, t)
				local was = {}
				for i, a in field do
					was[i] = a.lane
				end
				LapRace.move(track, field, { prog = d - my.back, lane = 5, speed = v, hl = 11, hw = 4.2 }, t, dt)
				for i, a in field do
					assert(math.abs(a.lane) <= track.half, `{id}: car {i} off the road`)
					assert(math.abs(a.lane - was[i]) < 60 * dt, `{id}: car {i} jumps across the road`)
					if t > 4 then
						for j = i + 1, #field do
							local b = field[j]
							if math.abs(a.prog - a.hold - b.prog + b.hold) < 21 and math.abs(a.lane - b.lane) < 8 then
								through += 1
							end
						end
						if math.abs(a.prog - a.hold - (d - my.back)) < 21 and math.abs(a.lane - 5) < 8 then
							through += 1
						end
					end
				end
			end
			assert(through < 30, `{id}: cars through each other for {through} frames`)
		end
	end)

	test("lap races: a quick race starts on a track with five AI drivers and pays 1st as a win", function()
		local races, towns = setup()
		races.mods.lap = true
		local fuel = towns:snapshot(1).save.fuel
		local coins = towns:snapshot(1).save.coins
		local started, why = races:start(1, "quick", 1)
		assert(started, `start: {why}`)
		local spec = assert(started.lap, "a lap race")
		assert(spec.track == "hub" or spec.track == "raceway", spec.track)
		assert(spec.laps == 1 and #spec.field == LapRace.FIELD - 1 and spec.me == LapRace.ME, "field")
		assert(spec.field[1].rival and spec.field[1].name == started.rival.name, "the rival on pole")
		assert(spec.prize == started.rival.prize, "prize for 1st")
		assert(towns:snapshot(1).save.fuel < fuel, "fuel spent")
		local result, err = races:finishLap(1, 1)
		assert(result, `finish: {err}`)
		assert(result.won and result.place == 1 and #result.places == LapRace.FIELD, "1st")
		for i = 2, #result.places do
			assert(result.places[i].time >= result.places[i - 1].time, "in order")
		end
		assert(towns:snapshot(1).save.coins > coins, "paid")
		assert(result.next and result.next.challenger, "a challenger next")
		assert(races:finishLap(1, 1) == nil, "paid once")
	end)

	test("lap races: last place pays a loss, a left race pays nothing, a race that never started gives its fuel back", function()
		local races, towns = setup()
		races.mods.lap = true
		local started = assert(races:start(1, "quick", 1))
		local coins = towns:snapshot(1).save.coins
		local result = assert(races:finishLap(1, 1e6))
		assert(not result.won and result.place == LapRace.FIELD, `place {result.place}`)
		assert(towns:snapshot(1).save.coins - coins < started.rival.prize, "no win paid")
		assert(result.next and not result.next.challenger, "the rematch next")
		-- Left mid-race: nothing paid, the rematch still on offer.
		started = assert(races:start(1, "next"))
		local fuel = towns:snapshot(1).save.fuel
		races:dropLap(1)
		assert(races:finishLap(1, 1) == nil, "dropped")
		assert(towns:snapshot(1).save.fuel == fuel, "fuel stays spent")
		-- Never got to the grid: the fuel comes back.
		started = assert(races:start(1, "next"))
		local _ = started
		races:dropLap(1, true)
		assert(towns:snapshot(1).save.fuel == fuel, "fuel back")
	end)

	test("lap races: the campaign races laps on its chapter's track and gives stars", function()
		local races = setup()
		races.mods.lap = true
		local started, why = races:start(1, "campaign", { chapter = 0, race = 0 })
		assert(started, `start: {why}`)
		assert(started.lap and started.lap.track == "hub" and started.lap.laps == 2, "chapter 1: two laps of the Hub Circuit")
		local result = assert(races:finishLap(1, 1))
		assert(result.won and type(result.stars) == "number" and result.stars >= 1, "stars")
		-- The drag-strip races stay as they were.
		local row = races:start(1, "row", "ace")
		assert(row == nil or row.lap == nil, "paint rivals stay drag races")
	end)
end
