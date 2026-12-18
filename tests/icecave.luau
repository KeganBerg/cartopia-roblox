--!nocheck
-- Tests for Frostfall Cavern (shared/IceCave): the falls are off the road and on the ground, the cave
-- lies wholly inside the mountain (under the Terrain's skin), the crystal puzzle, and its secret Side
-- Quest's deep, flagged chest and Kegan's smaller prize.

local Cave = require("../src/shared/IceCave")
local Quests = require("../src/shared/SideQuests")
local Server = require("../src/server/SideQuests")
local Landscape = require("../src/shared/Landscape")
local RoadClear = require("../src/shared/RoadClear")
local Prefs = require("../src/server/Prefs")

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
		assert(n > 800 and n < 4200, `{n} pieces`)
		-- What a phone builds (no fine detail) stays lighter.
		local coarse = 0
		for _, p in Cave.pieces() do
			if not p.fine then
				coarse += 1
			end
		end
		-- (2,820 since the final chapter's seal took the place of the vault wall's slabs over its way on;
		-- the chapter's own pieces are built only once a player gets that far: tested below.)
		assert(coarse < 2820, `{coarse} pieces on a phone`)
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

	test("ice cave: its secret quest starts at the falls, through the vault, the keepsakes and the Deep Freeze to Kegan's prize", function()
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
		assert(sq.progress[7].icecave == 3 and paid == 0, "the chest didn't send them after the keepsakes")
		-- The carving needs all six keepsakes (server/IceKeep marks KEEP_KEY).
		local k, s4, s5, top = q.steps[3], q.steps[4], q.steps[5], q.steps[6]
		assert(k.needs == Cave.KEEP_KEY)
		sq:touch(7, k.x, k.z, k.y + 3, Server.flags(sq.progress[7], nil, nil, nil, nil, sq.state[7]))
		assert(sq.progress[7].icecave == 3, "the carving opened without the keepsakes")
		for i = 1, #Cave.KEEPS do
			assert(sq:mark(7, `ice.k{i}`, 1))
		end
		sq:mark(7, Cave.KEEP_KEY, 1)
		sq:touch(7, k.x, k.z, k.y + 3, Server.flags(sq.progress[7], nil, nil, nil, nil, sq.state[7]))
		assert(sq.progress[7].icecave == 4, "the keepsakes didn't open the carving")
		-- The climb: the summit from the start doesn't count; the checkpoints, then the top.
		local st = Cave.FREEZE_START
		sq:touch(7, top.x, top.z, st.y)
		assert(sq.progress[7].icecave == 4)
		sq:touch(7, s4.x, s4.z, s4.y + 3)
		sq:touch(7, s5.x, s5.z, s5.y + 3)
		assert(sq.progress[7].icecave == 6 and paid == 0, "the checkpoints didn't count")
		-- (Not from the last shelf below the summit, only on it.)
		local shelf = Cave.FREEZE_HOPS[#Cave.FREEZE_HOPS - 1]
		sq:touch(7, shelf.x, shelf.z, shelf.y + 3)
		assert(sq.progress[7].icecave == 6, "the top counted from the shelf below")
		sq:touch(7, top.x, top.z, top.y + 3)
		assert(sq.progress[7].icecave == Quests.DONE and paid == 1, "the top didn't finish it")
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

	test("ice cave: the Echo slide runs down from the ledge, the Abyss is walled in, the pedestals stand on the shore", function()
		local o, e = Cave.ORIGIN, Cave.ROOMS.echo
		local top, slide
		for _, p in Cave.pieces() do
			if p.n == "Top" then
				top = p
			elseif p.n == "Slide" then
				slide = p
			end
		end
		assert(top and slide)
		-- The slide's top face at each end (its length runs along its own Z).
		local function at(sz)
			local r = slide.r
			local lx, ly, lz = 0, slide.h / 2, sz * slide.d / 2
			return slide.x + r[1] * lx + r[2] * ly + r[3] * lz, slide.y + r[4] * lx + r[5] * ly + r[6] * lz, slide.z + r[7] * lx + r[8] * ly + r[9] * lz
		end
		local _, y1, z1 = at(-1)
		local _, y2, z2 = at(1)
		local hiY, hiZ, loY = y1, z1, y2
		if y2 > y1 then
			hiY, hiZ, loY = y2, z2, y1
		end
		local ledgeTop, ledgeEdge = top.y + top.h / 2, top.z + top.d / 2
		assert(math.abs(hiZ - ledgeEdge) < 1, `the slide's high end is at {hiZ - ledgeEdge} from the ledge's edge`)
		assert(hiY >= ledgeTop and hiY < ledgeTop + 0.5, "the slide's top meets the ledge")
		assert(loY < o.y + 0.1, "the slide comes down to the floor")
		-- The Abyss has walls and a roof over the run.
		local v = Cave.ROOMS.void
		local walls, roof = 0, 0
		for _, p in Cave.pieces() do
			local u, w = (p.x - o.x - v.x) / (v.rx + 12), (p.z - o.z - v.z) / (v.rz + 12)
			if u * u + w * w < 1 then
				if p.n == "Wall" then
					walls += 1
				elseif p.n == "Roof" and p.y > o.y + v.h * 0.5 then
					roof += 1
				end
			end
		end
		assert(walls > 15 and roof > 15, `{walls} walls, {roof} roof pieces round the Abyss`)
		-- Every pedestal stands clear of the lake's ice.
		local l = Cave.ROOMS.lake
		for _, id in Cave.IDS do
			local p = Cave.PEDESTALS[id]
			local d = math.sqrt((p.x - o.x - l.x) ^ 2 + (p.z - o.z - l.z) ^ 2)
			assert(d - 4.7 > Cave.LAKE_R, `the {id} pedestal stands on the ice`)
		end
		assert(e)
	end)

	test("ice cave: the puzzle is kept with the account, only as the server encodes it", function()
		local s = Cave.fresh()
		s.have.c, s.have.p = true, true
		table.insert(s.lit, "c")
		local text = Cave.encode(s)
		assert(Prefs.cleanIce(text) == text, text)
		local kept = Prefs.clean({ ice = text })
		assert(kept.ice == text)
		assert(Prefs.cleanIce("have=c,x;lit=;open=0") == nil and Prefs.cleanIce(7) == nil)
		assert(Prefs.clean({ ice = "open=1" }).ice == nil)
		-- The client can't set it.
		assert(Prefs.merge({ ice = text }, { music = { on = false }, ice = "have=c,v,p,g;lit=c,p,v,g;open=1" }).ice == text)
		assert(Prefs.merge({ ice = text }, { ui = { fps = true } }).ice == text)
		local back = Cave.decode(kept.ice)
		assert(back.have.c and back.have.p and not back.have.v and back.lit[1] == "c" and not back.open)
	end)

	test("ice cave: the final chapter's keepsakes lie where you can reach them, each in the cave", function()
		local seen = {}
		for _, k in Cave.KEEPS do
			assert(not seen[k.id], k.id)
			seen[k.id] = true
			assert(Cave.inside(k.x, k.y + 1, k.z), `{k.id} is outside the cave`)
			assert(k.icon and k.hint and k.what and #k.text > 20, k.id)
			assert(Cave.keepIndex(k.id))
			assert(not string.find(k.text .. k.hint .. k.what, "·"), k.id)
			-- Its pieces (in the cave, or the chapter's) carry its tag.
			local n = 0
			for _, list in { Cave.pieces(), Cave.chapter() } do
				for _, p in list do
					if p.tag == `keep:{k.id}` then
						n += 1
						assert((p.x - k.x) ^ 2 + (p.z - k.z) ^ 2 < 36, `{k.id}: a piece {p.n} far from its spot`)
					end
				end
			end
			assert(n >= 2, `{k.id}: {n} pieces`)
		end
		assert(#Cave.KEEPS == 6)
	end)

	test("ice cave: the Deep Freeze lies in the mountain, its run is fair, and its pieces stay light", function()
		local n, coarse, lights = 0, 0, 0
		for _, p in Cave.chapter() do
			n += 1
			if not p.fine then
				coarse += 1
			end
			if p.light then
				lights += 1
			end
			local r = math.max(p.w, p.h, p.d) / 2
			assert(Cave.inside(p.x, p.y, p.z), `{p.n} at {p.x},{p.y},{p.z} is outside the box`)
			local g = Landscape.sample(p.x, p.z).h
			assert(p.y + math.min(r, 20) < g - 14, `{p.n} at {p.x},{p.y},{p.z} pokes up into the ground ({g})`)
		end
		assert(n < 1100 and coarse < 700 and lights <= 20, `{n} pieces, {coarse} on a phone, {lights} lights`)
		local hops = Cave.FREEZE_HOPS
		assert(hops[1].kind == "start" and hops[#hops].kind == "summit")
		local checks = 0
		for i, h in hops do
			if h.kind == "check" then
				checks += 1
			end
			assert(Cave.inFreeze(h.x, h.y + 3, h.z), `hop {i} isn't in the shaft`)
			assert(not Cave.freezeFell(h.x, h.y + 3, h.z, h.y), `hop {i} counts as a fall`)
			if i > 1 then
				assert(h.y - hops[i - 1].y <= 3.3 and h.y >= hops[i - 1].y, `step {i}: {h.y - hops[i - 1].y} up`)
			end
			-- Nothing above it within a jump and a head's height (the turn above).
			for j, o in hops do
				if j ~= i and o.y > h.y and o.y - h.y < 14 then
					local d = math.sqrt((o.x - h.x) ^ 2 + (o.z - h.z) ^ 2)
					assert(d > 4, `hop {j} hangs over hop {i}`)
				end
			end
		end
		assert(checks == #Cave.FREEZE_CHECKS and checks == 2)
		-- It's a longer climb than the Abyss, and well up.
		assert(#hops > #Cave.HOPS * 2, `{#hops} hops`)
		assert(hops[#hops].y - hops[1].y > 80)
		-- A fall below the start, or a checkpoint, counts; the vault and the tunnel don't.
		local s = Cave.FREEZE_START
		assert(Cave.freezeFell(s.x, s.y - 16, s.z, hops[1].y))
		local c = Cave.CARVING
		assert(not Cave.inFreeze(c.x, c.y + 3, c.z))
		for _, spot in { Cave.FREEZE_START, Cave.FREEZE_CHECKS[1], Cave.FREEZE_CHECKS[2], Cave.FREEZE_BACK, Cave.FREEZE_SUMMIT, Cave.FREEZE_CAR, Cave.FREEZE_CHEST, Cave.FREEZE_DOOR } do
			assert(Cave.inside(spot.x, spot.y + 1, spot.z))
		end
		-- The Abyss and the Deep Freeze don't reach each other's voids.
		for _, h in Cave.HOPS do
			assert(not Cave.inFreeze(h.x, h.y, h.z))
		end
		for _, h in hops do
			assert(not Cave.inVoid(h.x, h.y - 20, h.z))
		end
	end)
end
