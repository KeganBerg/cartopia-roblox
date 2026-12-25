--!nocheck
-- Tests for Scrapyard Bowl: shared/Derby (its layout) and shared/DerbyRules (damage, the order at
-- the end, pay: Kegan's approved prizes, 2026-12-25).

local Derby = require("../src/shared/Derby")
local Rules = require("../src/shared/DerbyRules")
local World = require("../src/server/World")
local TownSquare = require("../src/shared/TownSquare")
local Dragway = require("../src/shared/Dragway")

local function expectEq(a, b, what)
	if a ~= b then
		error(`{what}: expected {tostring(b)}, got {tostring(a)}`, 2)
	end
end
local function expect(cond, what)
	if not cond then
		error(what, 2)
	end
end

return function(test)
	test("derby: the bowl sits inside its spare cell, clear of the roads round it", function()
		expectEq(TownSquare.spare(-1, -1), true, "cell (-1, -1) is spare")
		local half = World.PITCH / 2
		local cx, cz = World.PITCH * -1, World.PITCH * -1
		for _, h in Derby.holes() do
			expect(h[1] >= cx - half and h[2] <= cx + half and h[3] >= cz - half and h[4] <= cz + half, "a hole leaves the cell")
		end
		local C = Derby.CELL
		expect(C.x0 >= cx - half and C.x1 <= cx + half and C.z0 >= cz - half, "the derby's share leaves the cell")
		-- The ring road the drive leaves is the Dragway's too.
		expectEq(Derby.ROAD_LINE, Dragway.ROAD_LINE, "the same ring road")
	end)

	test("derby: the eight starting spots are well inside the arena and apart", function()
		local s = Derby.slots()
		expectEq(#s, Rules.CARS, "a spot for every car")
		for i, a in s do
			local u, v = Derby.toLocal(a[1], a[2])
			expect(Derby.inset(u, v) >= 16, `spot {i} is near the barrier`)
			expect(not Derby.inWallow(a[1], a[2]), `spot {i} is in the mud`)
			expect(math.abs(math.sqrt(a[3] ^ 2 + a[4] ^ 2) - 1) < 1e-6, `spot {i} faces a unit way`)
			for j, b in s do
				if i < j then
					expect(math.sqrt((a[1] - b[1]) ^ 2 + (a[2] - b[2]) ^ 2) > 34, `spots {i} and {j} overlap`)
				end
			end
		end
	end)

	test("derby: the pad, the exits and the warp spot are where they should be", function()
		local px, pz = Derby.toWorld(0, (Derby.PAD.v0 + Derby.PAD.v1) / 2)
		expect(Derby.onPad(px, pz), "the pad's middle is on the pad")
		expect(not Derby.inArena(px, pz, -4), "the pad is outside the barrier")
		for k = 1, 8 do
			local x, z = Derby.exitSpot(k)
			expect(not Derby.onPad(x, z), `exit {k} is on the pad (it'd join again)`)
			expect(not Derby.inArena(x, z, -20), `exit {k} is in the arena`)
			expect(Derby.covers(x, z, 0), `exit {k} is off the venue`)
		end
		local w = Derby.warpSpot()
		expect(Derby.covers(w.x, w.z, 0) and not Derby.onPad(w.x, w.z), "the warp spot")
		expect(Derby.inWallow(Derby.CX, Derby.CZ), "the wallow's in the middle")
	end)

	test("derby: where a car's hit", function()
		-- A car at the origin facing +z: hit at its nose, tail, and each side.
		expectEq(Rules.zone(0, 0, 0, 1, 13, 6, 0, 13), "front", "nose")
		expectEq(Rules.zone(0, 0, 0, 1, 13, 6, 0, -13), "rear", "tail")
		-- Its right (facing +z): (fz, -fx) = (1, 0)... +x.
		expectEq(Rules.zone(0, 0, 0, 1, 13, 6, 6, 0), "right", "right door")
		expectEq(Rules.zone(0, 0, 0, 1, 13, 6, -6, 0), "left", "left door")
	end)

	test("derby: damage: nudges are free, doors hurt most, one hit takes at most 40", function()
		expectEq(Rules.damage(Rules.NUDGE, "left"), 0, "a nudge")
		expect(Rules.damage(40, "left") > Rules.damage(40, "front"), "a door takes more than the front")
		expect(Rules.damage(40, "rear") > Rules.damage(40, "front"), "the back takes more than the front")
		expectEq(Rules.damage(Rules.FAST - 1, "left"), Rules.MAX_HIT, "the cap")
		expectEq(Rules.damage(Rules.FAST + 1, "left"), 0, "a speed no derby car can reach isn't believed")
		-- A head-on at full speed both ways (two cars' top speeds closing) is believed.
		expect(Rules.damage(Rules.TOP * 2, "front") > 0, "full-speed head-on")
		expectEq(Rules.stage(100), 0, "fresh")
		expectEq(Rules.stage(99), 1, "scratched")
		expectEq(Rules.stage(60), 2, "dented")
		expectEq(Rules.stage(30), 3, "crumpled")
		expectEq(Rules.stage(10), 4, "smoking")
		expectEq(Rules.stage(0), 5, "wrecked")
		expect(Rules.power(1) < Rules.power(0), "a crumpled front is slower")
		expectEq(Rules.pull(0.2, 1, 0), 0, "a little front damage doesn't pull")
		expect(Rules.pull(1, 0.8, 0) < 0 and Rules.pull(1, 0, 0.8) > 0, "the pull goes to the hurt side")
	end)

	test("derby: pay is Kegan's approved prizes", function()
		local p = Rules.payFor(true, 0, 0, false, true)
		expectEq(p.coins, 200, "finish coins")
		expectEq(p.xp, 10, "finish XP")
		p = Rules.payFor(true, 1, 2, true, true)
		expectEq(p.coins, 200 + 400 + 400 + 1600, "a win against players with three wrecks")
		expectEq(p.xp, 10 + 20 + 20 + 80, "its XP")
		expectEq(p.gems, 5, "its gems")
		p = Rules.payFor(true, 0, 3, true, false)
		expectEq(p.coins, 200 + 600 + 800, "a win against only the Scrap Crew")
		expectEq(p.gems, 0, "no gems against only the Scrap Crew")
		p = Rules.payFor(false, 1, 0, false, true)
		expectEq(p.coins, 400, "left mid-match: their wreck still pays, no finish")
	end)

	test("derby: the order at the end", function()
		local o = Rules.order({
			{ id = "a", health = 0, out = 50, lastHit = 10, wrecks = 0, dealt = 0 },
			{ id = "b", health = 40, wrecks = 0, dealt = 0 },
			{ id = "c", health = 70, wrecks = 0, dealt = 0 },
			{ id = "d", health = 0, out = 50, lastHit = 30, wrecks = 1, dealt = 0 },
			{ id = "e", health = 0, out = 20, lastHit = 0, wrecks = 0, dealt = 0 },
		})
		local ids = {}
		for _, c in o do
			table.insert(ids, c.id)
		end
		expectEq(table.concat(ids, ","), "c,b,d,a,e", "running by health, then the last out (bigger last hit first)")
	end)

	test("derby: the Scrap Crew and the picks", function()
		expectEq(#Rules.CREW, Rules.CARS, "a crew car for every spot")
		local nums, names = {}, {}
		for _, c in Rules.CREW do
			expect(not nums[c.number] and not names[c.name], "crew numbers and names are unique")
			nums[c.number], names[c.name] = true, true
			expect(Rules.validKind(c.kind), `{c.name}'s kind`)
			expect(Rules.validNumber(c.number), `{c.name}'s number`)
		end
		for _, uid in { 1, 99, 122354997, 1335440123 } do
			expect(Rules.validNumber(Rules.defaultNumber(uid)), "a default number")
			expect(Rules.validKind(Rules.defaultKind(uid)), "a default kind")
		end
		expect(not Rules.validNumber(0) and not Rules.validNumber(100) and not Rules.validNumber(2.5), "bad numbers")
		expect(not Rules.validKind("tank"), "bad kind")
	end)

	test("derby: a dent lands where the car was hit, and only bends what's near it", function()
		-- Facing +z, hit on its right (+x of the world) a little behind the middle: in the car's own
		-- frame that's its -x side (+x is the driver's left), on the outline.
		local x, z = Rules.spot(0, 0, 0, 1, 13, 6, 5, -4)
		expect(math.abs(x + 6) < 1e-6, `on the right side's outline (x {x})`)
		expect(z < 0, "behind the middle")
		local dents = {}
		Rules.addDent(dents, x, z, 20)
		expectEq(#dents, 1, "one dent")
		-- A second hit right by it deepens it; one on the far side makes another.
		Rules.addDent(dents, x, z + 1, 20)
		expectEq(#dents, 1, "the same dent, deeper")
		expect(dents[1][3] > 0.9, "deeper")
		Rules.addDent(dents, 6, 10, 10)
		expectEq(#dents, 2, "a new dent on the other side")
		-- The panel it's on is pushed in; the same panel on the other side isn't.
		local near = Rules.dentAt(dents, -6.1, -5.9, -6, 0)
		local far = Rules.dentAt(dents, 5.9, 6.1, -6, 0)
		expect(near > 0.5, `the hit door is pushed in ({near})`)
		expectEq(far, 0, "the other side's back door is untouched")
		-- The front door on the hit side, past the reach, is untouched too.
		expectEq((Rules.dentAt(dents, -6.1, -5.9, 2, 8)), 0, "the front door on the hit side")
		-- It leans in at the end nearer the hit.
		local _, lean = Rules.dentAt({ { -6, -5, 0.8 } }, -6.1, -5.9, -6, 0)
		expect(lean < 0, "deepest at the back end")
		-- To an attribute and back; never more than DENTS.
		local back = Rules.decodeDents(Rules.encodeDents(dents))
		expectEq(#back, 2, "decoded")
		expect(math.abs(back[2][1] - 6) < 0.06, "decoded x")
		for k = 1, 40 do
			Rules.addDent(dents, (k % 2) * 12 - 6, -13 + k * 0.65, 5)
		end
		expect(#dents <= Rules.DENTS, "capped")
		expectEq(#Rules.decodeDents(nil), 0, "no attribute")
	end)
	test("derby: milestones are Kegan's approved prizes, given once each", function()
		local by = {}
		for _, m in Rules.MILESTONES do
			by[m.key] = m
		end
		expectEq(by.demolisher.wrecks, 25, "Demolisher at 25 wrecks")
		expectEq(by.demolisher.gems, 50, "Demolisher 50 gems")
		expectEq(by.demolisher.title, "Demolisher", "Demolisher title")
		expectEq(by.lastone.wins, 10, "Last One Running at 10 wins")
		expectEq(by.lastone.gems, 100, "100 gems")
		expectEq(by.lastone.title, "Last One Running", "its title")
		expectEq(by.sparks.wins, 50, "Scrap Sparks at 50 wins")
		expectEq(by.sparks.gems, 250, "250 gems")
		expectEq(by.sparks.aura, "scrapsparks", "the aura")
		expectEq(by.legend.wins, 100, "Derby Legend at 100 wins")
		expectEq(by.legend.gems, 500, "500 gems")
		expectEq(by.legend.car, "ironjaw", "the Ironjaw")
		expectEq(by.legend.title, "Derby Legend", "its title")
		-- Each its own bit.
		local bits = 0
		for _, m in Rules.MILESTONES do
			expectEq(bit32.band(bits, m.bit), 0, "bits apart")
			bits = bit32.bor(bits, m.bit)
		end
		-- Due once reached, not again once marked.
		local c = Rules.career({ wins = 10, wrecks = 24, ms = 0 })
		local due = Rules.due(c)
		expectEq(#due, 1, "only Last One Running")
		expectEq(Rules.MILESTONES[due[1]].key, "lastone", "lastone due")
		c.ms = by.lastone.bit
		c.wrecks = 25
		due = Rules.due(c)
		expectEq(#due, 1, "now Demolisher")
		expectEq(Rules.MILESTONES[due[1]].key, "demolisher", "demolisher due")
		local have, need = Rules.goal(Rules.career({ wins = 120 }), by.legend)
		expectEq(have, 100, "capped at the need")
		expectEq(need, 100, "need")
		-- Junk in a save reads as nothing.
		local junk = Rules.career({ wins = -3, wrecks = "x", ms = 0 / 0 })
		expectEq(junk.wins + junk.wrecks + junk.ms, 0, "junk is zero")
	end)
	test("derby: the Scrap Sparks aura is a secret x1.3", function()
		local RollOdds = require("../src/shared/RollOdds")
		local found = nil
		for _, a in RollOdds.SECRET_AURAS do
			if a.id == "scrapsparks" then
				found = a
			end
		end
		expect(found ~= nil, "in the secret auras")
		expectEq(found.luck, 1.3, "x1.3 luck")
		expectEq(RollOdds.AURA_NAMES.scrapsparks, "Scrap Sparks", "its name")
	end)
end
