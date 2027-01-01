--!nocheck
-- Tests for Side Quests (shared/SideQuests, server/SideQuests): every spot is out in the farmland or
-- downtown and reachable, quests move on in order, each pays once and only when the pay goes in.

local Quests = require("../src/shared/SideQuests")
local Server = require("../src/server/SideQuests")
local Landscape = require("../src/shared/Landscape")
local Downtown = require("../src/shared/Downtown")

return function(test)
	test("side quests: twenty-seven with givers, twenty-seven secret (the Breakaway, four the Catacombs' levels, the Rooftop Run, the Sky Climb, the Skyframe, Hollow Pines Funland, Shipwreck Cove, the Midnight Museum, the Phantom of the Highway, Bunker 9, the Keeper's Pipes, the Midnight Run, the Temple of the Sun, Sandglass City, Grimsworth Manor, the Comet Vault, the Stone Serpent, Halloran's Lab and Station 13), each with a title or prize", function()
		local side, secret, ids = 0, 0, {}
		for _, q in Quests.LIST do
			assert(not ids[q.id], `two quests called {q.id}`)
			ids[q.id] = true
			if q.secret then
				secret += 1
				-- (The Catacombs' first level starts at Old Silas and ends in the dark: a giver, staying.)
				assert(q.title or q.prize, `{q.id}: a secret quest needs a title or a prize`)
				assert(not q.giver or q.stay, `{q.id}: a secret quest with a giver must end at its last spot`)
			elseif q.story then
				-- (The story's missions: tests/story.)
				continue
			else
				side += 1
				assert(q.giver, `{q.id}: no giver`)
			end
			-- (The Rooftop Run's and the Sky Climb's steps are their checkpoints: tests/skyrun.)
			local most = if q.id == "sewer" then 7 elseif q.id == "cove" then 5 elseif q.id == "circle" then 10 elseif q.id == "cityKey" then 11 elseif q.id == "lantern" then 9 elseif q.id == "rooftop" or q.id == "skyclimb" then 40 elseif q.id == "skyframe" then 7 elseif q.id == "icecave" then 6 elseif q.id == "fares" then 5 elseif q.id == "crates" then 10 elseif q.id == "hikers" then 5 elseif q.id == "museum" then 13 elseif q.id == "phantom" then 9 elseif q.id == "bunker" then 10 elseif q.id == "gus" then 5 elseif q.id == "midnight" then 8 elseif q.id == "turtles" then 6 elseif q.id == "temple" or q.id == "emberforge" then 5 elseif q.id == "manor" then 15 elseif q.id == "sandglass" then 8 elseif q.id == "cometvault" then 7 elseif q.id == "stoneserpent" then 9 elseif q.id == "clifflab" then 6 elseif q.id == "breakaway" then 7 elseif q.id == "station13" then 6 elseif q.id == "blackgull" or q.id == "canarydeep" then 9 else 4
			assert(#q.steps >= 1 and #q.steps <= most, `{q.id}: {#q.steps} steps`)
		end
		local open = (if require("../src/shared/Past").OPEN then 1 else 0) + (if require("../src/shared/Fathom").OPEN then 1 else 0) + (if require("../src/shared/Blackgull").OPEN then 1 else 0) + (if require("../src/shared/Mine").OPEN then 1 else 0) + (if require("../src/shared/MotorMuseum").NIGHT_OPEN then 1 else 0) + (if require("../src/shared/Forge").OPEN then 1 else 0)
		assert(side == 27 and secret == 27 + open, `{side} side, {secret} secret`)
	end)

	test("side quests: every spot is past the mountains, inside the world, not in a building", function()
		local towers = {}
		for _, s in Downtown.spots(Landscape, "winter") do
			for _, p in s.pieces do
				if p.n == "Shopfloor" then
					table.insert(towers, { s.x + p.u, s.z + p.v, p.w / 2 + 3, p.d / 2 + 3 })
				end
			end
		end
		local function check(id, x, y, z)
			local m = math.max(math.abs(x), math.abs(z))
			assert(m > Landscape.COUNTRY + 100 and m < Landscape.REACH - 40, `{id}: spot at {x},{z} ({m})`)
			assert(math.abs(Landscape.sample(x, z).h - y) < 1, `{id}: spot at {x},{z} isn't on the ground`)
			for _, t in towers do
				assert(not (math.abs(x - t[1]) < t[3] and math.abs(z - t[2]) < t[4]), `{id}: spot at {x},{z} inside a building`)
			end
		end
		for _, q in Quests.LIST do
			-- (The sewer's spots are under Velora and Frostfall Cavern's in the mountain pass:
			-- tests/sewer.luau and tests/icecave.luau check those.)
			-- (The Catacombs': tests/catacombs.luau.)
			-- (The Rooftop Run's and the Sky Climb's: up Velora's towers and over them, tests/skyrun. The Skyframe's: tests/skyframe and tests/skyframerun. Hollow Pines Funland's: tests/themepark. Shipwreck Cove's: tests/cove. The Midnight Museum's, in Velora: tests/museum. The Phantom's, on the highway and in Highvale: tests/phantom. Bunker 9's, under Gull Island and on the masts' hills: tests/bunker. The Keeper's Pipes', off the sewer maze: tests/guspipes. The Midnight Run's, along the Old Road and in its tunnel: tests/midnightrun. The Temple of the Sun's, on Mango Key: tests/temple. The Comet Vault's, at and under Snowcrest Peaks: tests/valeserver. The Stone Serpent's, in the Lost Valley: tests/serpent. The Ember Forge's, on Mango Key: tests/forge. Halloran's Lab's, inside the south cliffs: tests/clifflab. Velora 1955's, in Old Town and on Route 55: tests/past. Fathom's, at the Seaport and on Mango Key: tests/fathomend. Station 13's, west of the world, far under it: tests/stationthirteen. The Breakaway's, wherever it is: tests/breakaway.)
			-- (Velora City's everyday quests: tests/cityquests. The cliff camps': tests/campquests.
			-- Mango Key's: tests/island. The Sundown Badlands': tests/desertquests. Snowcrest Peaks': tests/snowquests.)
			if (q.giver and (q.giver.camp or q.giver.island or q.giver.desert or q.giver.snow)) or q.id == "sewer" or q.id == "icecave" or q.id == "funland" or q.id == "cove" or string.sub(q.id, 1, 4) == "cata" or q.id == "rooftop" or q.id == "skyclimb" or q.id == "skyframe" or q.id == "museum" or q.id == "phantom" or q.id == "bunker" or q.id == "gus" or q.id == "midnight" or q.id == "temple" or q.id == "manor" or q.id == "sandglass" or q.id == "cometvault" or q.id == "stoneserpent" or q.id == "station13" or q.id == "clifflab" or q.id == "past55" or q.id == "fathom" or q.id == "blackgull" or q.id == "canarydeep" or q.id == "nightmuseum" or q.id == "emberforge" or q.id == "breakaway" or (q.giver and q.giver.city) then
				continue
			end
			if q.giver then
				check(q.id .. " giver", q.giver.x, q.giver.y, q.giver.z)
			end
			for i, s in q.steps do
				-- (The Star Circle's falling star lands in the south woods' hills: tests/starcircle.)
				if q.id == "circle" and i == #q.steps then
					continue
				end
				-- (The City Key's bus stop, drain cover and jeweller are in Velora City: tests/citykey.)
				if q.id == "cityKey" and i >= 6 and i <= 8 then
					continue
				end
				check(`{q.id} {i}`, s.x, s.y, s.z)
			end
		end
	end)

	test("side quests: start at the giver, spots in order, back to the giver", function()
		local q = Quests.byId.cows
		local p = {}
		local function at(x, z)
			for _, c in Quests.move(p, x, z) do
				p[c.id] = c.step
			end
		end
		-- Spots out of order do nothing.
		at(q.steps[2].x, q.steps[2].z)
		assert((p.cows or 0) == 0, "moved on before starting")
		at(q.giver.x, q.giver.z)
		assert(p.cows == 1, "giver didn't start it")
		at(q.steps[2].x, q.steps[2].z)
		assert(p.cows == 1, "skipped a spot")
		for i = 1, #q.steps do
			at(q.steps[i].x, q.steps[i].z)
		end
		assert(p.cows == #q.steps + 1, `after the spots: {p.cows}`)
		assert(Quests.hint(q, p.cows) == "Head back to Farmer Mabel.")
		at(q.giver.x, q.giver.z)
		assert(p.cows == Quests.DONE, "giver didn't finish it")
		-- A secret one starts at its first clue.
		local s = Quests.byId.circle
		at(s.steps[1].x, s.steps[1].z)
		assert(p.circle == 2, `secret after its clue: {p.circle}`)
		assert(Quests.hint(s, 2) == s.steps[1].text)
		assert(Quests.decode(Quests.encode(p)).circle == 2)
	end)

	test("side quests: rewards as Kegan picked, paid once, and only when the pay goes in", function()
		local r = Quests.reward(Quests.byId.pie, 5)
		assert(r.coins == 600 + 200 * 5 and r.bucks == nil, "side reward")
		local s = Quests.reward(Quests.byId.lantern, 1)
		assert(s.coins == 800 and s.bucks == 15, "secret reward")
		local paid, open = 0, false
		local sq = Server.new(nil, function(_, q)
			if not open then
				return false
			end
			paid += 1
			return true
		end)
		sq:load(1)
		local q = Quests.byId.pie
		sq:touch(1, q.giver.x, q.giver.z)
		sq:touch(1, q.steps[1].x, q.steps[1].z)
		-- Back at the giver with the town not open: not finished, not paid.
		sq:touch(1, q.giver.x, q.giver.z)
		assert(paid == 0 and sq.progress[1].pie == 2, `finished without pay: {sq.progress[1].pie}`)
		open = true
		sq:touch(1, q.giver.x, q.giver.z)
		assert(paid == 1 and sq.progress[1].pie == Quests.DONE, "not finished once the pay went in")
		sq:touch(1, q.giver.x, q.giver.z)
		sq:touch(1, q.steps[1].x, q.steps[1].z)
		assert(paid == 1, "paid twice")
		-- A secret one gives its title.
		-- (Its vault's dials turned right: server/CityKey marks it.)
		sq:mark(1, "key.vault", 1)
		for _, st in Quests.byId.cityKey.steps do
			sq:touch(1, st.x, st.z, nil, Server.flags(sq.progress[1], false, false, false, false, sq.state[1]))
		end
		assert(sq:title(1) == "City Sleuth", `title {sq:title(1)}`)
	end)
end
