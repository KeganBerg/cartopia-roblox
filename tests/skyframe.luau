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
			local flags = if s.needs then { [s.needs] = true } else nil
			local got = Quests.move(p, x, z, mid, flags)
			assert(#got == 1, `step {i}: not reached standing on it`)
			if s.needs then
				assert(#Quests.move(p, x, z, mid) == 0, `step {i}: reached without {s.needs}`)
			end
			local low = Quests.move(p, x, z, s.band[1] - 20)
			assert(#low == 0, `step {i}: reached from 20 below`)
		end
		-- The strongbox: from inside the cab, not from the deck outside it.
		local ch = q.steps[7]
		local deck = Sky.CHECKS[7]
		assert(#Quests.move({ skyframe = 7 }, deck.x, deck.z, ch.band[1] + 3) == 0, "strongbox reached from the slewing deck")
	end)

	test("skyframe: Sal's safe (code on Floors 4, 8, 12) opens the switch's step; wrong codes don't", function()
		local q = Quests.byId.skyframe
		assert(q.steps[3].needs == Sky.SAFE_KEY, "the switch's step doesn't need the safe")
		assert(q.steps[2].text:find("BOXED"), "the desk's step doesn't point at the boxed numbers")
		assert(Sky.opens({ 7, 2, 9 }) and not Sky.opens({ 7, 2, 8 }) and not Sky.opens({ 7, 2 }), "code check")
		-- One boxed number on each of Floors 4, 8, 12, in the code's order; the others aren't boxed.
		local boxed = {}
		for _, m in Sky.MARKS do
			if m.boxed then
				table.insert(boxed, m)
			end
		end
		assert(#boxed == 3, `boxed {#boxed}`)
		table.sort(boxed, function(x, y)
			return x.k < y.k
		end)
		for i, m in boxed do
			assert(m.k == ({ 4, 8, 12 })[i] and tonumber(m.text) == Sky.CODE[i], `boxed mark {i}`)
		end
		-- The safe's prompt is far enough from the switch that turning the dials doesn't flip it.
		local S, sw = Sky.SAFE, Sky.SWITCH
		local d = math.sqrt((S.a - sw.a) ^ 2 + (S.l + S.d / 2 - sw.l) ^ 2)
		assert(d > q.steps[3].reach + 8, `safe {d} from the switch`)
		-- The safe and every painted number are built (and the old desk key isn't).
		local found = { SafeDoor = 0, HoistKey = 0, Painted = 0, PaintBox = 0, Pennant = 0 }
		for _, p in Sky.pieces() do
			if found[p.n] then
				found[p.n] += 1
			end
			if p.n == "HoistKey" then
				assert(math.abs(p.a - S.a) < 2 and math.abs(p.l - S.l) < 2, "a hoist key outside the safe")
			end
		end
		assert(found.SafeDoor == 1 and found.HoistKey == 1, "safe / key")
		assert(found.Painted == #Sky.MARKS and found.PaintBox == 12, `painted {found.Painted} boxes {found.PaintBox}`)
		assert(found.Pennant == #Sky.FLAGS * #Sky.FLAG_SEGS and #Sky.FLAGS >= 16, "flags")
	end)

	test("skyframe: gusts warn, blow one of four ways, and only on the bare steel away from shelter", function()
		local seen = { calm = 0, warn = 0, blow = 0 }
		local dirs = {}
		local g = Sky.GUST
		for i = 0, 6000 do
			local t = i * 0.1
			local st, da, dl, k = Sky.gust(t)
			seen[st] += 1
			dirs[`{da},{dl}`] = true
			assert(k >= 0 and k <= 1, "strength")
			-- A blow always comes after its warning, the same way.
			if st == "blow" then
				local st2, da2, dl2 = Sky.gust(t - (t % g.period - (g.period - g.blow)) - 0.5)
				assert(st2 == "warn" and da2 == da and dl2 == dl, "a gust without its warning")
			end
		end
		assert(seen.warn > 0 and seen.blow > 0 and seen.calm > seen.blow, "states")
		local n = 0
		for _ in dirs do
			n += 1
		end
		assert(n == 4, `directions {n}`)
		assert(Sky.windy(30, Sky.floorY(32), 48) and not Sky.windy(30, Sky.floorY(20), 48), "floors")
		assert(not Sky.windy(0, Sky.floorY(24), 56), "the hoist's cage is out of it")
		assert(Sky.sheltered(24, 48) and Sky.sheltered(-14, 0) and not Sky.sheltered(0, 48), "shelter")
		-- Anywhere along a beam line, shelter is within one gust's warning at a run (16 studs/s).
		for _, line in Sky.LINES do
			for s0 = -48, 48 do
				local best = math.huge
				for s1 = -48, 48 do
					if Sky.sheltered(line, s1) then
						best = math.min(best, math.abs(s1 - s0))
					end
				end
				assert(best / 16 < g.warn * 0.6, `no shelter near {line}, {s0}`)
			end
		end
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
