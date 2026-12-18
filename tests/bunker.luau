--!nocheck
-- Tests for Bunker 9 (shared/Bunker, shared/SideQuests "bunker", server/Bunker): the chain's ten
-- steps and its prize, the masts' hours and spots, Gull Island out in the lake, the bunker's levels
-- under it, the wiring board (starts broken, can be fixed), the server's rules for every action,
-- and the chain played through.

local Quests = require("../src/shared/SideQuests")
local Bunker = require("../src/shared/Bunker")
local Landscape = require("../src/shared/Landscape")
local RollOdds = require("../src/shared/RollOdds")
local Places = require("../src/shared/Places")
local Server = require("../src/server/SideQuests")
local Act = require("../src/server/Bunker")

local q = Quests.byId.bunker

local function memoryStore()
	local saved = {}
	return {
		GetAsync = function(_, key)
			return saved[key]
		end,
		UpdateAsync = function(_, key, fn)
			saved[key] = fn(saved[key])
			return saved[key]
		end,
	}
end

-- A point (as a Vector3 would be) where a player stands at bunker spot u, v on a floor y.
local function at(u, v, y)
	local x, z = Bunker.toWorld(u, v)
	return { X = x, Y = y + 2.5, Z = z }
end

-- The wiring board's fix: the turns that join the power to the lamp.
local function solution()
	local W = Bunker.WIRE
	local want = {
		[2] = { [1] = 2 + 8, [2] = 8 + 1 },
		[1] = { [2] = 4 + 2, [3] = 8 + 2, [4] = 8 + 4 },
		[2.5] = {},
	}
	local path = { { 2, 1, 2 + 8 }, { 2, 2, 8 + 1 }, { 1, 2, 4 + 2 }, { 1, 3, 8 + 2 }, { 1, 4, 8 + 4 }, { 2, 4, 1 + 4 }, { 3, 4, 1 + 2 }, { 3, 5, 8 + 2 } }
	local turns = {}
	for r = 1, W.rows do
		turns[r] = table.clone(W.start[r])
	end
	for _, p in path do
		local r, c, ends = p[1], p[2], p[3]
		local found = nil
		for t = 0, 3 do
			if bit32.band(Bunker.ends(W.tiles[r][c], t), ends) == ends then
				found = t
				break
			end
		end
		assert(found, `tile {r},{c} can't make the path`)
		turns[r][c] = found
	end
	local _ = want
	return turns
end

return function(test)
	test("bunker: ten steps, the masts' codes, the hatch, three levels and the silo; its OP prize", function()
		assert(q and q.secret and #q.steps == 10, "the quest")
		for k = 1, 3 do
			assert(q.steps[k + 1].needs == Bunker.HEARD[k], `mast {k}'s step`)
		end
		assert(q.steps[5].needs == Bunker.HATCH_KEY and q.steps[6].needs == Bunker.POWER_KEY and q.steps[7].needs == Bunker.WIRED_KEY, "hatch, generator, wiring")
		assert(q.steps[8].needs == Bunker.CMD_KEY and q.steps[9].needs == Bunker.SILO_KEY and q.steps[10].needs == Bunker.SILO_KEY, "command door, keys, car")
		assert(Act.HATCH_STEP == 5 and Act.POWER_STEP == 6 and Act.WIRED_STEP == 7 and Act.CMD_STEP == 8 and Act.SILO_STEP == 9, "the server's steps")
		assert(q.title == "Code Breaker", "the title")
		local p = q.prize
		assert(p.car == "ironcurtain" and p.aura == "staticfield" and p.coins == 600000 and p.gems == 6000, "the prize")
		local aura
		for _, a in RollOdds.SECRET_AURAS do
			if a.id == "staticfield" then
				aura = a
			end
		end
		assert(aura and aura.luck == 1.8 and aura.name == "Static", "the Static aura")
		-- (Each step's words say where next; none is blank.)
		for i, s in q.steps do
			assert(type(s.text) == "string" and #s.text > 20, `step {i}'s words`)
		end
	end)

	test("bunker: each mast broadcasts at its own hour, on the ground of its hill, clear of the cliffs", function()
		local hours = {}
		for k, m in Bunker.MASTS do
			assert(#Bunker.codeText(k) == 3, `{m.name}'s code`)
			assert(not hours[m.hour], "two masts at one hour")
			hours[m.hour] = true
			-- (On the air only in its window, and the wait counts down to it.)
			local mid = (m.from + m.to) / 2
			assert(Bunker.onAir(k, mid) and not Bunker.onAir(k, mid + 0.5), `{m.name}'s window`)
			assert(Bunker.minutesUntil(k, mid) == 0, "on now")
			local wait = Bunker.minutesUntil(k, m.from - 0.05)
			assert(math.abs(wait - 1) < 1e-6, `{m.name}'s wait: {wait}`)
			-- (Its spot: on the ground, not in rock, in from the world's edge.)
			local s = Bunker.mastSpots()[k]
			assert(math.abs(Landscape.sample(s.x, s.z).h - s.y) < 1.5, `{m.name}'s spot is on the ground`)
			assert(not Landscape.inRock(s.x, s.z, 4), `{m.name}'s spot is in rock`)
			assert(math.max(math.abs(s.x), math.abs(s.z)) < Landscape.REACH - 40, `{m.name}'s spot at the edge`)
			assert(q.steps[k + 1].x == s.x and q.steps[k + 1].z == s.z, `{m.name}'s step`)
			-- (Its spoken words say its code.)
			local said = string.gsub(m.words, "[^%u]+", " ")
			local names = { "ZERO", "ONE", "TWO", "THREE", "FOUR", "FIVE", "SIX", "SEVEN", "EIGHT", "NINE" }
			local spoken = {}
			for d in string.gmatch(Bunker.codeText(k), "%d") do
				table.insert(spoken, names[tonumber(d) + 1])
			end
			assert(string.find(said, table.concat(spoken, " "), 1, true), `{m.name} says its code`)
		end
	end)

	test("bunker: Gull Island stands out of the lake with water all round; the boathouse on it", function()
		local I = Bunker.ISLAND
		local top = Landscape.sample(I.x, I.z).h
		assert(top > Landscape.WATER + 1.5, `island top {top}`)
		for a = 0, 7 do
			local ang = a * math.pi / 4
			local h = Landscape.sample(I.x + math.cos(ang) * (I.out + 8), I.z + math.sin(ang) * (I.out + 8)).h
			assert(h < Landscape.WATER - 1, `water off the island at {a}: {h}`)
		end
		-- (The boathouse's hatch is on the island, the step's spot by it, the warp spot on dry land.)
		local hx, hz = Bunker.toWorld(Bunker.HATCH.u, Bunker.HATCH.v)
		assert((hx - I.x) ^ 2 + (hz - I.z) ^ 2 < (I.out) ^ 2, "the hatch is on the island")
		local s = q.steps[1]
		assert((s.x - hx) ^ 2 + (s.z - hz) ^ 2 < 1, "the hatch step")
		local w = Bunker.warpSpot()
		assert(w, "a warp spot")
		assert(Places.SECRETS and Places.FINDABLE.bunker, "a findable secret")
	end)

	test("bunker: the levels are under the island, inside it, the silo below Level 3", function()
		for f = 1, 3 do
			local y = Bunker.floorY(f)
			assert(y < Landscape.WATER - 60, `level {f} is deep`)
		end
		for _, r in Bunker.ROOMS do
			local u, v = (r.u0 + r.u1) / 2, (r.v0 + r.v1) / 2
			local x, z = Bunker.toWorld(u, v)
			local y = Bunker.floorY(r.f) + 2
			assert(Bunker.inside(x, y, z), `{r.id} isn't inside`)
			assert(Bunker.levelAt(x, y, z) == r.f, `{r.id}'s level`)
		end
		local S = Bunker.SILO
		local x, z = Bunker.toWorld(S.u, S.v)
		assert(Bunker.levelAt(x, S.floor + 2, z) == 4, "the silo's floor")
		-- (The spiral stair down the silo: steady, small rises, from Level 3 to the floor.)
		local _, y0 = Bunker.stairStep(1)
		local _, _, yn = Bunker.stairStep(Bunker.STAIR.n)
		local prev = nil
		for k = 1, Bunker.STAIR.n do
			local _, _, y = Bunker.stairStep(k)
			if prev then
				assert(math.abs(prev - y) <= 1.2, `stair step {k} rises {prev - y}`)
			end
			prev = y
		end
		local _ = y0
		assert(yn and yn < S.floor + 3, `the stair reaches the floor ({yn})`)
		-- (Outside on the island isn't inside.)
		local I = Bunker.ISLAND
		assert(not Bunker.inside(I.x, 4, I.z), "the island's top")
	end)

	test("bunker: the wiring board starts broken and can be fixed; the server checks it", function()
		local _, out = Bunker.powered(Bunker.WIRE.start)
		assert(not out, "it starts fixed")
		local turns = solution()
		local _, fixed = Bunker.powered(turns)
		assert(fixed, "the fix doesn't work")
		-- (A quarter turn four times is no turn.)
		for _, row in Bunker.WIRE.tiles do
			for _, m in row do
				assert(Bunker.ends(m, 4) == m and Bunker.ends(m, 0) == m, "turns")
			end
		end
		local pos = at(Bunker.WIRE_AT.u + 2, Bunker.WIRE_AT.v, Bunker.Y2)
		local marks, ok = Act.act(7, {}, pos, "wire", Bunker.WIRE.start, 0, {})
		assert(not ok and #marks == 0, "a broken board passes")
		marks, ok = Act.act(7, {}, pos, "wire", turns, 0, {})
		assert(ok and marks[1] == Bunker.WIRED_KEY, "the fix fails")
		marks, ok = Act.act(6, {}, pos, "wire", turns, 0, {})
		assert(not ok, "wired before the step")
		marks, ok = Act.act(7, {}, at(0, 0, Bunker.Y2), "wire", turns, 0, {})
		assert(not ok, "wired from afar")
	end)

	test("bunker: the server's rules: codes, fuel, the generator, the door's code, two keys in time", function()
		local hatch = at(Bunker.HATCH.u, Bunker.HATCH.v, Bunker.BOAT.y)
		local codes = { Bunker.codeText(1), Bunker.codeText(2), Bunker.codeText(3) }
		local marks, ok, extra = Act.act(5, {}, hatch, "hatch", { "000", codes[2], codes[3] }, 0, {})
		assert(not ok and extra == "wrong", "a wrong code")
		marks, ok = Act.act(4, {}, hatch, "hatch", codes, 0, {})
		assert(not ok, "before all three are heard")
		marks, ok = Act.act(5, {}, at(40, 40, Bunker.BOAT.y), "hatch", codes, 0, {})
		assert(not ok, "from afar")
		local digits = {}
		for k = 1, 3 do
			local c = Bunker.MASTS[k].code
			digits[k] = { c[1], c[2], c[3] }
		end
		-- (The card sends three dials of three figures each.)
		marks, ok = Act.act(5, {}, hatch, "hatch", { tonumber(codes[1]), tonumber(codes[2]), tonumber(codes[3]) }, 0, {})
		assert(ok and marks[1] == Bunker.HATCH_KEY, "the codes as numbers")
		marks, ok = Act.act(5, {}, hatch, "hatch", digits, 0, {})
		assert(ok and marks[1] == Bunker.HATCH_KEY, "the codes as dials")
		-- Fuel: two cans, then pour, then the starter.
		local state = {}
		local gen = at(Bunker.GEN.u, Bunker.GEN.v - 2, Bunker.Y1)
		marks, ok, extra = Act.act(6, state, gen, "start", nil, 0, {})
		assert(not ok and extra == "fuel", "started dry")
		marks, ok, extra = Act.act(6, state, gen, "pour", nil, 0, {})
		assert(not ok and extra == "cans", "poured nothing")
		for k, c in Bunker.CANS do
			marks, ok = Act.act(6, state, at(c.u, c.v, c.y), "take", k, 0, {})
			assert(ok and marks[1] == Bunker.CAN_KEYS[k], `can {k}`)
			state[marks[1]] = 1
			marks, ok = Act.act(6, state, at(c.u, c.v, c.y), "take", k, 0, {})
			assert(not ok, `can {k} twice`)
		end
		marks, ok = Act.act(6, state, at(Bunker.CANS[1].u, Bunker.CANS[1].v, Bunker.Y1), "pour", nil, 0, {})
		assert(not ok, "poured from afar")
		marks, ok = Act.act(6, state, gen, "pour", nil, 0, {})
		assert(ok and marks[1] == Bunker.FUEL_KEY, "pour")
		state[Bunker.FUEL_KEY] = 1
		marks, ok = Act.act(6, state, gen, "start", nil, 0, {})
		assert(ok and marks[1] == Bunker.POWER_KEY, "start")
		-- The command door.
		local kp = at(Bunker.KEYPAD.u, Bunker.KEYPAD.v, Bunker.Y3)
		marks, ok, extra = Act.act(8, {}, kp, "cmd", { 1, 2, 3, 4 }, 0, {})
		assert(not ok and extra == "wrong", "a wrong door code")
		marks, ok = Act.act(8, {}, kp, "cmd", { 1, 9, 6 }, 0, {})
		assert(not ok, "three figures")
		marks, ok = Act.act(8, {}, kp, "cmd", Bunker.CMD_CODE, 0, {})
		assert(ok and marks[1] == Bunker.CMD_KEY, "the door code")
		-- (The officers' notes give the door's code, one figure each.)
		assert(#Bunker.NOTES == 4, "four notes")
		-- Two keys: within the window, or one springs back.
		local keyAt = {}
		local k1 = at(Bunker.KEYS[1].u, Bunker.KEYS[1].v - 0.4, Bunker.Y3)
		local k2 = at(Bunker.KEYS[2].u, Bunker.KEYS[2].v - 0.4, Bunker.Y3)
		marks, ok, extra = Act.act(9, {}, k1, "key", 1, 100, keyAt)
		assert(ok and extra == "one" and #marks == 0, "key one")
		marks, ok, extra = Act.act(9, {}, k2, "key", 2, 100 + Bunker.KEY_WINDOW + 1, keyAt)
		assert(ok and extra == "one", "too slow")
		marks, ok, extra = Act.act(9, {}, k1, "key", 1, 100 + Bunker.KEY_WINDOW + 3, keyAt)
		assert(ok and extra == "both" and marks[1] == Bunker.SILO_KEY, "both keys")
		marks, ok = Act.act(9, {}, k1, "key", 2, 0, {})
		assert(not ok, "key two from key one's desk")
		-- (The two desks are too far apart for one stand to reach both.)
		local dx = Bunker.KEYS[1].u - Bunker.KEYS[2].u
		assert(math.abs(dx) > 14, "one stand reaches both keys")
	end)

	test("bunker: played through on the server's rules", function()
		local sq = Server.new(memoryStore(), function()
			return true
		end)
		sq:load(1)
		local p = sq.progress[1]
		local function go(k)
			local s = q.steps[k]
			local y = if s.band then s.band[1] + 2 else s.y + 3
			return sq:touch(1, s.x, s.z, y, Server.flags(sq.progress[1], false, false, false, false, sq.state[1], { on = false, id = 1, mid = false }))
		end
		go(1)
		assert(p.bunker == 2, `the hatch found: {p.bunker}`)
		go(2)
		assert(p.bunker == 2, "a mast without hearing it")
		for k = 1, 3 do
			sq:mark(1, Bunker.HEARD[k], 1)
			go(k + 1)
		end
		assert(p.bunker == 5, `the masts: on {p.bunker}`)
		go(5)
		assert(p.bunker == 5, "the hatch without the codes")
		for k, key in { [5] = Bunker.HATCH_KEY, [6] = Bunker.POWER_KEY, [7] = Bunker.WIRED_KEY, [8] = Bunker.CMD_KEY, [9] = Bunker.SILO_KEY } do
			local _ = k
			sq:mark(1, key, 1)
		end
		for k = 5, 9 do
			go(k)
		end
		assert(p.bunker == 10, `the levels: on {p.bunker}`)
		go(10)
		assert(p.bunker == Quests.DONE, `finished on {p.bunker}`)
	end)

	test("bunker and museum: every sign's words face open air, not a wall", function()
		-- Rotation of a piece (as Farmland.make: Ry * Rz * Rx), as rows.
		local function rot(p)
			local function mul(a, b)
				local o = {}
				for i = 0, 2 do
					for j = 0, 2 do
						o[i * 3 + j + 1] = a[i * 3 + 1] * b[j + 1] + a[i * 3 + 2] * b[j + 4] + a[i * 3 + 3] * b[j + 7]
					end
				end
				return o
			end
			local cy, sy = math.cos(p.ry or 0), math.sin(p.ry or 0)
			local cz, sz = math.cos(p.rz or 0), math.sin(p.rz or 0)
			local cx, sx = math.cos(p.rx or 0), math.sin(p.rx or 0)
			return mul(mul({ cy, 0, sy, 0, 1, 0, -sy, 0, cy }, { cz, -sz, 0, sz, cz, 0, 0, 0, 1 }), { 1, 0, 0, 0, cx, -sx, 0, sx, cx })
		end
		local bad = {}
		local function check(list, where)
			local solids = {}
			for _, q in list do
				if q.s == "Block" and q.w and (q.t or 0) < 0.5 and math.min(q.w, q.h, q.d) > 0.08 then
					table.insert(solids, { q = q, r = rot(q) })
				end
			end
			for _, p in list do
				if p.text then
					local r = rot(p)
					-- (The Front face's middle, and a point 0.3 out from it.)
					local d = p.d / 2 + 0.3
					local x, y, z = p.u - r[3] * d, p.y - r[6] * d, p.v - r[9] * d
					for _, s in solids do
						local q = s.q
						if q ~= p then
							local dx, dy, dz = x - q.u, y - q.y, z - q.v
							local R = s.r
							local lx = R[1] * dx + R[4] * dy + R[7] * dz
							local ly = R[2] * dx + R[5] * dy + R[8] * dz
							local lz = R[3] * dx + R[6] * dy + R[9] * dz
							if math.abs(lx) < q.w / 2 and math.abs(ly) < q.h / 2 and math.abs(lz) < q.d / 2 then
								table.insert(bad, `{where}: "{string.gsub(p.text, "\n", " ")}" ({p.n} at {p.u},{p.v}) faces into {q.n}`)
								break
							end
						end
					end
				end
			end
		end
		check(Bunker.pieces(), "bunker")
		check(Bunker.islandPieces(), "island")
		check(Bunker.mastPieces(1), "mast")
		check(require("../src/shared/Museum").pieces(), "museum")
		assert(#bad == 0, table.concat(bad, "; "))
	end)

	test("bunker: the ladders between the levels are open all the way, walled round", function()
		for k, sh in Bunker.SHAFTS do
			local top, bottom = Bunker.floorY(sh.from) + 3, Bunker.floorY(sh.from + 1)
			local h = sh.w / 2 - 0.6
			local walls = 0
			for _, p in Bunker.pieces() do
				local solid = p.solid and (p.t or 0) < 1 and p.s ~= "Truss" and p.tag ~= "hatch:3"
				local ry = (p.ry or 0) % math.pi
				if solid and p.s == "Block" and (ry < 0.01 or ry > math.pi - 0.01) and not p.rx and not p.rz then
					-- (A box overlapping the column the climber goes up: inside the hole, between the floors.)
					local hits = math.abs(p.u - sh.u) < p.w / 2 + h and math.abs(p.v - sh.v) < p.d / 2 + h and p.y - p.h / 2 < top and p.y + p.h / 2 > bottom + 0.1
					assert(not hits, `shaft {k} blocked by {p.n} at {p.u},{p.y},{p.v}`)
				end
				if p.n == "ShaftWall" and math.abs(p.u - sh.u) < sh.w and math.abs(p.v - sh.v) < sh.w then
					walls += 1
				end
			end
			assert(walls == 4, `shaft {k} has {walls} walls`)
		end
	end)
end
