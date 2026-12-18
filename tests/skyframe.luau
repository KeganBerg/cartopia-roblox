--!nocheck
-- The Skyframe (shared/Skyframe): its block, the quest, the secret's place in the Warp menu, the
-- prize's aura. The full climb is tests/skyframerun.luau.
local Sky = require("../src/shared/Skyframe")
local Metro = require("../src/shared/Metro")
local Quests = require("../src/shared/SideQuests")
local Places = require("../src/shared/Places")
local RollOdds = require("../src/shared/RollOdds")

return function(test)
	test("skyframe: its block is a landmark (no lots or towers), by the Seaport", function()
		assert(Metro.LANDMARKS[Sky.KEY] == "skyframe", "not in Metro.LANDMARKS")
		assert(Metro.U_LINES[Sky.I] == 1520, `block i {Sky.I} is u {Metro.U_LINES[Sky.I]}`)
		local u = (Metro.U_LINES[Sky.I] + Metro.U_LINES[Sky.I + 1]) / 2
		local v = (Metro.V_LINES[Sky.J] + Metro.V_LINES[Sky.J + 1]) / 2
		assert(u == Sky.BU and v == Sky.BV, `block middle {u},{v} vs {Sky.BU},{Sky.BV}`)
		-- The fence stays inside the block's own ground (not out over the streets).
		assert(Sky.FENCE < Metro.STEP / 2 - 10, "the hoarding reaches the street")
	end)

	test("skyframe: the quest walks the climb in order and pays Kegan's prize", function()
		local q = Quests.byId.skyframe
		assert(q and q.secret and not q.giver, "no secret quest")
		assert(#q.steps == 7, `steps {#q.steps}`)
		assert(q.title == "Skywalker", "title")
		assert(q.prize.car == "highrise" and q.prize.aura == "steelstorm", "prize")
		-- In all, at level 10: 50,000 + 2,500 x 10 coins and 1,000 gems (pay + the prize bundle).
		local r = Quests.reward(q, 10)
		assert(r.coins + q.prize.coins == 75000 and (r.bucks or 0) + q.prize.gems == 1000, `reward at 10: {r.coins}`)
		-- Each step only counts on its own floor: standing in the yard under the desk, or on the
		-- floor below a checkpoint, doesn't reach it.
		for i, s in q.steps do
			local x, z = s.x, s.z
			assert(s.band, `step {i} has no band`)
			local mid = (s.band[1] + s.band[2]) / 2
			local p = { skyframe = i }
			if i == 1 then
				p = {}
			end
			local got = Quests.move(p, x, z, mid)
			assert(#got == 1, `step {i}: not reached standing on it`)
			local low = Quests.move(p, x, z, s.band[1] - 20)
			assert(#low == 0, `step {i}: reached from 20 below`)
		end
		-- The strongbox: from inside the cab, not from the deck outside it.
		local ch = q.steps[7]
		local deck = Sky.CHECKS[7]
		assert(#Quests.move({ skyframe = 7 }, deck.x, deck.z, ch.band[1] + 3) == 0, "strongbox reached from the slewing deck")
	end)

	test("skyframe: a rumour, a Warp row once found, a way back in", function()
		local rumour = false
		for _, r in Places.RUMOURS do
			rumour = rumour or r.id == "skyframe"
		end
		assert(rumour, "no rumour")
		assert(Places.FINDABLE.skyframe, "not findable")
		local s = Places.secretSpot("skyframe")
		assert(s and not Places.entered("skyframe", s.x, s.y + 3, s.z), "the Warp spot is inside the site")
		-- (Nine steps from the loose panel, which is inside a step past it.)
		local ia, il = Sky.toSite(s.lx, s.lz)
		local ix, iz = Sky.toWorld(ia + 6, il)
		assert(Places.entered("skyframe", ix, Sky.G + 3, iz), "through the panel isn't inside")
		local outX, outZ = Sky.toWorld(-Sky.FENCE - 20, 0)
		assert(not Places.entered("skyframe", outX, Sky.G + 3, outZ), "the street outside counts as inside")
	end)

	test("skyframe: Steelstorm is a secret aura with x2 luck, never rolled", function()
		local t = RollOdds.tierOf("steelstorm", "auras")
		assert(t and t.luck == 2, "no tier / luck")
		for _, tier in RollOdds.tiersOf("auras") do
			assert(not table.find(tier.cars, "steelstorm"), "steelstorm is in a rolled tier")
		end
		local l = RollOdds.luck(1, {}, false, false, { aura = "steelstorm" })
		local found = false
		for _, b in l.bits do
			found = found or (b.id == "aura" and b.luck == 2)
		end
		assert(found, "wearing it doesn't add x2")
		assert(RollOdds.AURA_NAMES.steelstorm == "Steelstorm", "name")
	end)

	test("skyframe: movers stay inside their runs, the hoist waits at both landings", function()
		for _, m in Sky.MOVERS do
			for t = 0, 120, 0.25 do
				local k = Sky.moverK(m, t)
				assert(k >= 0 and k <= 1, `{m.id} k {k}`)
			end
		end
		local h = Sky.mover("hoist")
		assert(h and h.key, "no hoist / not keyed")
		assert(Sky.gateOpen(0.1 - h.phase), "gate shut at its first stop")
	end)
end
