--!nocheck
-- Tests for the secrets' prize bundles (Kegan's OP secret prizes, 2026-12-18; shared/SideQuests
-- prize with an aura, RollOdds.SECRET_AURAS, server/SideQuests' ledger): each bundle is whole and
-- unique, its aura is never rolled, and it's paid exactly once, also to players who finished the
-- secret before the bundle was added.

local Quests = require("../src/shared/SideQuests")
local RollOdds = require("../src/shared/RollOdds")
local Server = require("../src/server/SideQuests")

-- Kegan's approved numbers (the "New quests, secrets and OP prizes" doc).
local WANT = {
	cata4 = { car = "hellhound", aura = "hellfire", coins = 750000, gems = 7500, luck = 1.9 },
	sewer = { car = "sludgecat", aura = "toxic", coins = 350000, gems = 3500, luck = 1.65 },
	icecave = { car = "glacier", aura = "permafrost", coins = 325000, gems = 3250, luck = 1.65 },
	circle = { car = "starseeker", aura = "shootingstar", coins = 200000, gems = 2000, luck = 1.55 },
	cityKey = { car = "skeletonkey", aura = "brass", coins = 175000, gems = 1750, luck = 1.5 },
	lantern = { car = "wisp", aura = "wisp", coins = 150000, gems = 1500, luck = 1.5 },
	-- The Skyframe (Kegan's "Yes, as proposed", 2026-12-18 01:59 UTC; + 2,500 coins per level as pay).
	skyframe = { car = "highrise", aura = "steelstorm", coins = 50000, gems = 1000, luck = 2 },
	skyclimb = { car = "stratos", aura = "stratosphere", coins = 1000000, gems = 10000, luck = 2 },
	funland = { car = "phantom", aura = "carnival", coins = 25000, gems = 750, luck = 2 },
	cove = { car = "tidebreaker", aura = "tidecaller", coins = 250000, gems = 2500, luck = 1.4 },
	-- The Midnight Museum (the "New quests, secrets and OP prizes" doc, approved 02:36 UTC).
	museum = { car = "nightglass", aura = "moonlight", coins = 650000, gems = 6500, luck = 1.85 },
	phantom = { car = "hwyphantom", aura = "spectre", coins = 550000, gems = 5500, luck = 1.75 },
	bunker = { car = "ironcurtain", aura = "staticfield", coins = 600000, gems = 6000, luck = 1.8 },
	-- The Keeper's Pipes (Kegan picked the full prize, 2026-12-21 16:39 UTC).
	gus = { car = "gusher", aura = "lamplight", coins = 175000, gems = 1750, luck = 1.5 },
	-- The Midnight Run (Kegan picked the small secret bundle, 2026-12-21 18:23 UTC).
	midnight = { car = "nightrunner", aura = "taillights", coins = 150000, gems = 1500, luck = 1.5 },
	-- Grimsworth Manor (Kegan's "Build it as planned", 2026-12-25 17:25 UTC).
	-- Sandglass City (Kegan's "Build it as planned", 2026-12-25 17:24 UTC).
	sandglass = { car = "dunewraith", aura = "sandveil", coins = 450000, gems = 4500, luck = 1.8 },
	-- Station 13 (Kegan's "Build it as planned", 2026-12-27 12:54 UTC; the car and aura seen 16:47).
	station13 = { car = "expresszero", aura = "nightsignal", coins = 500000, gems = 5000, luck = 1.8 },
	-- Halloran's Lab (Kegan's "Build it as planned", 2026-12-27 12:56 UTC).
	clifflab = { car = "upside", aura = "freefall", coins = 650000, gems = 6500, luck = 1.9 },
	-- Velora, 1955 (Kegan's "Build it as planned", 2026-12-27 12:56 UTC).
	past55 = if require("../src/shared/Past").OPEN then { car = "tomorrow", aura = "timeslip", coins = 650000, gems = 6500, luck = 2 } else nil,
	-- Fathom (Kegan's "Build it as planned", 2026-12-27 23:08 UTC).
	fathom = if require("../src/shared/Fathom").OPEN then { car = "maelstrom", aura = "lanterntide", coins = 700000, gems = 7000, luck = 2 } else nil,
	manor = { car = "phantasm", aura = "poltergeist", coins = 600000, gems = 6000, luck = 2 },
	-- The Temple of the Stone Serpent (Kegan's "Build it as planned", 2026-12-27 12:55 UTC).
	stoneserpent = { car = "basilisk", aura = "emeraldcoil", coins = 700000, gems = 7000, luck = 2 },
	-- The Ember Forge (Kegan's "Build it as planned", 2026-12-29 17:18 UTC).
	emberforge = if require("../src/shared/Forge").OPEN then { car = "caldera", aura = "firefall", coins = 600000, gems = 6000, luck = 1.9 } else nil,
	-- Blackgull Prison (Kegan's "Build it as planned", 2026-12-27 23:07 UTC).
	blackgull = if require("../src/shared/Blackgull").OPEN then { car = "contraband", aura = "searchlight", coins = 700000, gems = 7000, luck = 2 } else nil,
	-- Canary Deep (Kegan's "Build it as planned", 2026-12-28 02:44 UTC).
	canarydeep = if require("../src/shared/Mine").OPEN then { car = "motherlode", aura = "gemvein", coins = 600000, gems = 6000, luck = 1.9 } else nil,
	-- Night at the Museum (Kegan's "Build it as planned", 2026-12-28 03:46 UTC).
	nightmuseum = if require("../src/shared/MotorMuseum").NIGHT_OPEN then { car = "masquerade", aura = "nightparade", coins = 650000, gems = 6500, luck = 2 } else nil,
	-- The Breakaway (Kegan's "Build it as planned", 2026-12-29 17:15 UTC).
	breakaway = { car = "breakaway", aura = "flyingsparks", coins = 700000, gems = 7000, luck = 2 },
}

return function(test)
	test("secret prizes: each bundle as Kegan approved, whole and unique", function()
		local cars, auras = {}, {}
		for id, w in WANT do
			local q = Quests.byId[id]
			assert(q and q.secret, `{id}: no such secret`)
			local p = q.prize
			assert(p and p.car == w.car and p.aura == w.aura and p.coins == w.coins and p.gems == w.gems, `{id}: prize isn't as approved`)
			assert(q.title, `{id}: no title`)
			local t = RollOdds.tierOf(p.aura, "auras")
			assert(t and t.secret and t.luck == w.luck, `{id}: aura {p.aura} luck`)
			assert(RollOdds.AURA_NAMES[p.aura], `{id}: aura {p.aura} has no name`)
			assert(not cars[p.car] and not auras[p.aura], `{id}: car or aura given twice`)
			cars[p.car], auras[p.aura] = true, true
		end
		-- Every quest with an aura is a secret with the whole bundle.
		for _, q in Quests.LIST do
			-- (A story chapter's prize is its own: shared/Story.CHAPTERS, Kegan's.)
			if q.prize and q.prize.aura and not q.story then
				assert(q.secret and q.title and q.prize.car and q.prize.coins and q.prize.gems, `{q.id}: half a bundle`)
			end
		end
	end)

	test("secret prizes: the secrets' auras are never rolled and their names aren't the events'", function()
		local names = {}
		for _, id in RollOdds.EVENT_AURAS.cars do
			names[RollOdds.AURA_NAMES[id] or id] = id
		end
		for _, t in RollOdds.SECRET_AURAS do
			-- (Barn finds' Rust Dust has no luck of its own until Kegan picks one, 2026-12-24.)
			assert(#t.cars == 1 and t.x == 0 and (t.luck > 1 or t.id == "rustdust"), `{t.id}: one aura, x 0, luck`)
			assert(not names[t.name], `{t.id}: named like event aura {names[t.name]}`)
			for _, tier in RollOdds.AURA_TIERS do
				assert(not table.find(tier.cars, t.cars[1]), `{t.id}: also rollable`)
			end
			-- (A whole roll's chances leave it out.)
			for tid in RollOdds.chances(1e30, "auras") do
				assert(tid ~= t.id, `{t.id}: in the roll's chances`)
			end
		end
	end)

	test("secret prizes: paid with the quest, once; a finisher from before gets it once on their visit", function()
		local calls = {}
		local open = true
		local sq = Server.new(nil, function(_, q, bundleOnly)
			if not open then
				return false
			end
			table.insert(calls, { id = q.id, bundle = bundleOnly == true })
			return true
		end)
		-- Player 1 finishes the City Key now: paid once, its bundle with it, nothing owed after.
		sq:load(1)
		-- (Its vault's dials turned right: server/CityKey marks it.)
		sq:mark(1, "key.vault", 1)
		for _, st in Quests.byId.cityKey.steps do
			sq:touch(1, st.x, st.z, nil, Server.flags(sq.progress[1], false, false, false, false, sq.state[1]))
		end
		assert(#calls == 1 and calls[1].id == "cityKey" and not calls[1].bundle, "not paid with the quest")
		assert(sq.bundles[1].cityKey, "bundle not marked")
		assert(not sq:owed(1) and #sq:catchUp(1) == 0 and #calls == 1, "paid twice")

		-- Player 2 finished the lantern and the sewer before the bundles: owed both, paid once each.
		sq:load(2)
		sq.progress[2].lantern = Quests.DONE
		sq.progress[2].sewer = Quests.DONE
		sq.progress[2].pie = Quests.DONE
		assert(sq:owed(2), "not owed")
		open = false
		assert(#sq:catchUp(2) == 0 and sq:owed(2), "marked paid while the town was shut")
		open = true
		local got = sq:catchUp(2)
		table.sort(got)
		assert(#got == 2 and got[1] == "lantern" and got[2] == "sewer", `caught up {table.concat(got, ",")}`)
		for i = 2, #calls do
			assert(calls[i].bundle, "a catch-up paid the whole quest again")
		end
		assert(not sq:owed(2) and #sq:catchUp(2) == 0, "caught up twice")
	end)

	test("secret prizes: the ledger survives a save and a load", function()
		local saved = {}
		local store = {
			GetAsync = function(_, key)
				return saved[key]
			end,
			UpdateAsync = function(_, key, fn)
				saved[key] = fn(saved[key])
				return saved[key]
			end,
		}
		local sq = Server.new(store, function()
			return true
		end)
		sq:load(7)
		sq.progress[7].lantern = Quests.DONE
		sq:catchUp(7)
		sq:leave(7)
		local again = Server.new(store, function()
			error("paid again after a reload")
		end)
		again:load(7)
		assert(again.bundles[7].lantern and not again:owed(7), "ledger lost")
		assert(#again:catchUp(7) == 0, "caught up again")
	end)

	test("car pictures: every car's real outline is known, so it stands in the middle of a prize card", function()
		local Shape = require("../src/shared/CarShape")
		local data = require("../src/shared/Game/data")
		local function check(car)
			local s = Shape[car]
			assert(s and #s >= 3 + 3 * 8 and #s % 3 == 0, `{car}: not measured (tools/carshape/shape.mjs, run by tools/models/build.mjs)`)
			for i = 4, #s do
				assert(math.abs(s[i]) <= s[(i - 4) % 3 + 1] / 2 + 0.02, `{car}: a point outside its box`)
			end
		end
		for _, q in Quests.LIST do
			if q.prize and q.prize.car then
				check(q.prize.car)
			end
		end
		for _, c in data.CARS do
			check(c.id)
		end
	end)
end
