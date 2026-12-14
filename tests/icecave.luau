--!nocheck
-- Tests for Frostfall Cavern (shared/IceCave): the falls are off the road and on the ground, the cave
-- lies wholly inside the mountain (under the Terrain's skin), the crystal puzzle, and its secret Side
-- Quest's deep, flagged chest and Kegan's smaller prize.

local Cave = require("../src/shared/IceCave")
local Quests = require("../src/shared/SideQuests")
local Server = require("../src/server/SideQuests")
local Landscape = require("../src/shared/Landscape")
local RoadClear = require("../src/shared/RoadClear")

return function(test)
	test("ice cave: the falls and camp stay off every road, on the ground", function()
		for _, p in Cave.entrance() do
			assert(not RoadClear.blocked(p.x, p.z, 2), `{p.n} at {p.x},{p.z} is on a road`)
		end
		local e = Cave.ENTRANCE
		local _, top = Landscape.road(e.x, e.z)
		local d = Landscape.road(e.x, e.z)
		assert(d > 50, `the falls are only {d} from the road`)
		assert(top == nil or top < e.y + 10)
		local o = Cave.OUTSIDE
		assert(math.abs(o.y - 3 - Landscape.sample(o.x, o.z).h) < 0.5, "you come out on the ground")
	end)

	test("ice cave: every piece is inside its box and under the mountain's skin", function()
		local n = 0
		for _, p in Cave.pieces() do
			n += 1
			local r = math.max(p.w, p.h, p.d) / 2
			assert(Cave.inside(p.x, p.y, p.z), `{p.n} at {p.x},{p.y},{p.z} is outside the box`)
			-- server/Landscape fills Terrain about 12 under the ground's top: stay under that.
			local g = Landscape.sample(p.x, p.z).h
			assert(p.y + math.min(r, 20) < g - 14, `{p.n} at {p.x},{p.y},{p.z} pokes up into the ground ({g})`)
		end
		assert(n > 800 and n < 3400, `{n} pieces`)
		-- What a phone builds (no fine detail) stays lighter.
		local coarse = 0
		for _, p in Cave.pieces() do
			if not p.fine then
				coarse += 1
			end
		end
		assert(coarse < 2800, `{coarse} pieces on a phone`)
		assert(#Cave.entrance() < 500, `{#Cave.entrance()} entrance pieces`)
		-- Where you arrive, the crystals, pedestals and chest are all in the cave.
		for _, s in { Cave.ARRIVE, Cave.EXIT, Cave.CHEST, Cave.CAR } do
			assert(Cave.inside(s.x, s.y, s.z))
		end
		for _, id in Cave.IDS do
			local c, p = Cave.CRYSTALS[id], Cave.PEDESTALS[id]
			assert(Cave.inside(c.x, c.y + 1, c.z) and Cave.inside(p.x, p.y + 1, p.z), id)
		end
	end)

	test("ice cave: crystals, pedestals in the stars' order, wrong order puts them out", function()
		local s = Cave.fresh()
		local function at(spot)
			return spot.x, spot.y, spot.z
		end
		assert(Cave.place(s, "c", at(Cave.PEDESTALS.c)) == "need")
		assert(Cave.take(s, "c", 0, 0, 0) == "far")
		for _, id in Cave.IDS do
			assert(Cave.take(s, id, at(Cave.CRYSTALS[id])) == "took", id)
		end
		assert(Cave.take(s, "c", at(Cave.CRYSTALS.c)) == "have")
		local o = Cave.ORDER
		assert(Cave.place(s, o[1], at(Cave.PEDESTALS[o[1]])) == "lit")
		assert(Cave.place(s, o[3], at(Cave.PEDESTALS[o[3]])) == "wrong")
		assert(#s.lit == 0 and s.have[o[1]], "wrong order keeps the crystals, puts the lights out")
		for i, id in o do
			local r = Cave.place(s, id, at(Cave.PEDESTALS[id]))
			assert(r == (if i == #o then "open" else "lit"), `{id}: {r}`)
		end
		assert(s.open)
		local back = Cave.decode(Cave.encode(s))
		assert(back.open and #back.lit == 4 and back.have.g, Cave.encode(s))
		assert(Cave.place(s, "c", at(Cave.PEDESTALS.c)) == "done")
	end)

	test("ice cave: its secret quest starts at the falls, the chest needs the vault open and pays Kegan's prize", function()
		local q = Quests.byId.icecave
		assert(q and q.secret and q.title == "Ice Breaker")
		local r = Quests.reward(q, 4)
		assert(r.coins == 400 + 150 * 4 and r.bucks == 10, `prize {r.coins} {r.bucks}`)
		local paid = 0
		local sq = Server.new(nil, function()
			paid += 1
			return true
		end)
		sq:load(7)
		local e, c = q.steps[1], q.steps[2]
		sq:touch(7, e.x, e.z, e.y + 3)
		assert(sq.progress[7].icecave == 2, "the falls didn't start it")
		-- Standing on the mountain over the chest doesn't count, nor the chest with the wall up.
		sq:touch(7, c.x, c.z, Landscape.sample(c.x, c.z).h, { IceVault = true })
		sq:touch(7, c.x, c.z, c.y + 3, { IceVault = false })
		assert(sq.progress[7].icecave == 2 and paid == 0, "finished too soon")
		sq:touch(7, c.x, c.z, c.y + 3, { IceVault = true })
		assert(sq.progress[7].icecave == Quests.DONE and paid == 1, "the chest didn't finish it")
		assert(sq:title(7) == "Ice Breaker")
	end)
	test("ice cave: the Abyss's hops are jumpable, over the void, and falling in counts", function()
		local hops = Cave.HOPS
		assert(hops[1].kind == "start" and hops[#hops].kind == "finish")
		local function reach(h)
			if h.kind == "pillar" then
				return h.w / 2
			elseif h.kind == "beam" then
				return h.d / 2
			end
			return (h.w + h.d) / 4
		end
		local checks = 0
		for i, h in hops do
			if h.kind == "check" then
				checks += 1
			end
			-- Every hop stands over the pit, out of the void's reach, under the mountain's skin.
			assert(not Cave.inVoid(h.x, h.y + 3, h.z), `hop {i} kills`)
			assert(Cave.inVoid(h.x, Cave.KILL_Y - 1, h.z) or h.kind == "start", `hop {i} isn't over the void`)
			assert(h.y > Cave.KILL_Y + 8, `hop {i} too low`)
			if i > 1 then
				local a = hops[i - 1]
				local gap = math.sqrt((h.x - a.x) ^ 2 + (h.z - a.z) ^ 2) - reach(a) - reach(h)
				-- (tests/icecaverun checks each jump against the avatar's own.)
				assert(gap < 8, `gap {i - 1} to {i}: {gap}`)
				assert(h.y - a.y <= 1.6, `step {i} too high`)
			end
		end
		assert(checks == 1)
		-- The Violet crystal is on the finish ledge; you come back on the start and the checkpoint.
		local f, v = hops[#hops], Cave.CRYSTALS.v
		assert(math.abs(v.x - f.x) < f.w / 2 and math.abs(v.z - f.z) < f.d / 2 and math.abs(v.y - f.y) < 0.01)
		for _, s in { Cave.VOID_START, Cave.CHECKPOINT } do
			assert(Cave.inside(s.x, s.y, s.z) and not Cave.inVoid(s.x, s.y, s.z))
		end
		-- Falling anywhere in the pit counts; the other rooms' floors don't.
		local o = Cave.ORIGIN
		assert(Cave.inVoid(o.x + Cave.ROOMS.void.x, Cave.KILL_Y - 5, o.z + Cave.ROOMS.void.z))
		for name, r in Cave.ROOMS do
			if not r.pit then
				assert(not Cave.inVoid(o.x + r.x, o.y + 3, o.z + r.z), name)
			end
		end
	end)
end
