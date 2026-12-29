--!nocheck
-- A full run through the Catacombs (shared/Catacombs), on each level's own solid pieces, walked the
-- way an avatar can (JumpPower 50, gravity 196.2, walk 16 studs a second): through the Bone Halls'
-- maze to the way down, across the Drowned Crypts, round the Dungeons' three levers and through the
-- portcullis, and over the Inferno Gate's lava to the Hell Gate's chest.
--
-- Every step needs ground under it, no wall in the way. Where the ground stops (a gap between hops),
-- the gap has to clear at a walk with room to spare. And the traps (swinging coffins, spikes, fire
-- grates, the guard, flame jets) run on their real clock: the run finds a way through by waiting on
-- safe ground, never standing on a cracked floor, from several start times.

local Cata = require("../src/shared/Catacombs")

local JUMP_V, GRAV, WALK = 50, 196.2, 16
local JUMP_UP = JUMP_V * JUMP_V / (2 * GRAV) - 0.4 -- how high a step you can jump onto
local STEP_UP = 1.2 -- what you walk up without jumping
local DS = 0.5 -- studs between samples along a route
local SHAKE = 1 -- client/Catacombs: a cracked floor drops this long after you step on it

return function(test)
	local O = Cata.ORIGIN
	local function W(level, lx, lz)
		return { x = O.x + lx, z = O.z + lz, level = level }
	end

	-- The solid pieces of a level, as boxes in a grid of 16-stud squares.
	local GRID = 16
	local solids, grid = {}, {}
	local function load(level, open)
		table.clear(solids)
		table.clear(grid)
		for _, p in Cata.pieces(level) do
			if p.solid and not (open and open[p.tag or ""]) then
				local b = { p = p, cx = p.x, cy = p.y, cz = p.z, r = p.r, hx = p.w / 2, hy = p.h / 2, hz = p.d / 2 }
				table.insert(solids, b)
				local reach = math.sqrt(b.hx * b.hx + b.hy * b.hy + b.hz * b.hz)
				for gx = math.floor((b.cx - reach) / GRID), math.floor((b.cx + reach) / GRID) do
					for gz = math.floor((b.cz - reach) / GRID), math.floor((b.cz + reach) / GRID) do
						local k = gx * 100000 + gz
						grid[k] = grid[k] or {}
						table.insert(grid[k], b)
					end
				end
			end
		end
	end
	local function near(x, z)
		return grid[math.floor(x / GRID) * 100000 + math.floor(z / GRID)] or {}
	end
	local function into(b, x, y, z)
		local dx, dy, dz = x - b.cx, y - b.cy, z - b.cz
		local r = b.r
		return r[1] * dx + r[4] * dy + r[7] * dz, r[2] * dx + r[5] * dy + r[8] * dz, r[3] * dx + r[6] * dy + r[9] * dz
	end
	local function inside(b, x, y, z)
		local lx, ly, lz = into(b, x, y, z)
		return math.abs(lx) < b.hx and math.abs(ly) < b.hy and math.abs(lz) < b.hz
	end
	-- The highest solid top under (x, z) between y0 and y1 (a ray straight down), and its piece.
	local function ground(x, z, y0, y1)
		local best, bp = nil, nil
		for _, b in near(x, z) do
			local ox, oy, oz = into(b, x, y0, z)
			local r = b.r
			local dx, dy, dz = -r[4], -r[5], -r[6]
			local tmin, tmax = 0, y0 - y1
			local ok = true
			for _, s in { { ox, dx, b.hx }, { oy, dy, b.hy }, { oz, dz, b.hz } } do
				local o, d, h = s[1], s[2], s[3]
				if math.abs(d) < 1e-9 then
					if math.abs(o) > h then
						ok = false
						break
					end
				else
					local t1, t2 = (-h - o) / d, (h - o) / d
					if t1 > t2 then
						t1, t2 = t2, t1
					end
					tmin, tmax = math.max(tmin, t1), math.min(tmax, t2)
					if tmin > tmax then
						ok = false
						break
					end
				end
			end
			-- (A cylinder standing up: inside its round, not just its box.)
			if ok and b.p.s == "Cylinder" and math.abs(dx) > 0.99 and math.sqrt(oy * oy + oz * oz) > math.min(b.hy, b.hz) then
				ok = false
			end
			if ok then
				local top = y0 - tmin
				if not best or top > best then
					best, bp = top, b.p
				end
			end
		end
		return best, bp
	end
	local function wall(x, feet, z)
		for _, y in { feet + 2.5, feet + 4.5 } do
			for _, b in near(x, z) do
				if inside(b, x, y, z) then
					return b.p
				end
			end
		end
		return nil
	end
	local function frameOf(level, x, z)
		return `{math.floor(x - O.x)},{math.floor(z - O.z)} (level {level})`
	end

	-- Samples a route (points { x, z }) from feet: each sample { x, z, feet, stand (may wait here),
	-- air (mid-jump) }. Fails on a wall, a hole or a jump too far.
	local function sample(name, level, feet, points, allowJumps)
		local out = {}
		local lastGround = { x = points[1].x, z = points[1].z, feet = feet }
		local airFrom = nil
		local jumps = 0
		local far = {}
		for i = 2, #points do
			local a, b = points[i - 1], points[i]
			local dx, dz = b.x - a.x, b.z - a.z
			local n = math.max(1, math.ceil(math.sqrt(dx * dx + dz * dz) / DS))
			for k = (if i == 2 then 0 else 1), n do
				local x, z = a.x + dx * k / n, a.z + dz * k / n
				local g, gp = ground(x, z, feet + JUMP_UP, feet - 3)
				if not g then
					-- In the air: between two hops. (Its edge found to a hundredth of a stud.)
					if not airFrom then
						local lo, hi = 0, 1
						local from = out[#out] or lastGround
						for _ = 1, 14 do
							local mid = (lo + hi) / 2
							local mx, mz = from.x + (x - from.x) * mid, from.z + (z - from.z) * mid
							if ground(mx, mz, feet + JUMP_UP, feet - 3) then
								lo = mid
							else
								hi = mid
							end
						end
						airFrom = { x = from.x + (x - from.x) * lo, z = from.z + (z - from.z) * lo, feet = lastGround.feet }
					end
					table.insert(out, { x = x, z = z, feet = feet, air = true })
					continue
				end
				if airFrom then
					-- Landed: was it a jump an avatar makes at a walk? (The landing edge, finely.)
					local prev = out[#out]
					local lo, hi = 0, 1
					for _ = 1, 14 do
						local mid = (lo + hi) / 2
						if ground(prev.x + (x - prev.x) * mid, prev.z + (z - prev.z) * mid, feet + JUMP_UP, feet - 3) then
							hi = mid
						else
							lo = mid
						end
					end
					x, z = prev.x + (x - prev.x) * hi, prev.z + (z - prev.z) * hi
					assert(allowJumps, `{name}: a hole at {frameOf(level, airFrom.x, airFrom.z)}`)
					local rise = g - airFrom.feet
					assert(rise <= JUMP_UP, `{name}: a {rise} stud jump up at {frameOf(level, x, z)}`)
					local t = (JUMP_V + math.sqrt(JUMP_V * JUMP_V - 2 * GRAV * math.max(0, rise))) / GRAV
					local gap = math.sqrt((x - airFrom.x) ^ 2 + (z - airFrom.z) ^ 2)
					if gap + 2.5 > WALK * t - 0.5 then
						table.insert(far, `{name}: a {math.floor(gap * 100) / 100} stud gap at {frameOf(level, airFrom.x, airFrom.z)}, a walk carries {math.floor(WALK * t * 100) / 100}`)
					end
					airFrom = nil
				elseif g - feet > STEP_UP then
					jumps += 1
					assert(allowJumps, `{name}: needs a jump at {frameOf(level, x, z)}, up {g - feet}`)
				end
				local w = wall(x, g, z)
				if w then
					error(`{name}: {w.n} in the way at {frameOf(level, x, z)}`, 0)
				end
				feet = g
				lastGround = { x = x, z = z, feet = g }
				local cracked = gp and gp.tag and string.sub(gp.tag, 1, 8) == "crumble:"
				table.insert(out, { x = x, z = z, feet = g, stand = not cracked, cracked = cracked })
			end
		end
		assert(not airFrom, `{name}: ends in the air`)
		assert(#far == 0, table.concat(far, "\n       "))
		return out, feet
	end

	-- Plays a sampled route against the traps' clock from t0: may wait (only where it can stand) or
	-- step back; returns the time it arrives, or fails. Time steps a sample's walk.
	local function play(name, samples, t0)
		local dt = DS / WALK
		local n = #samples
		local function safe(i, t)
			local s = samples[i]
			return Cata.caught(s.x, s.feet, s.z, t) == nil
		end
		assert(safe(1, t0), `{name}: caught where it starts`)
		local now = { [1] = true }
		local onCrack = {} -- index -> ticks spent on cracked floor in a row (worst case kept)
		local t = t0
		for tick = 1, math.floor(180 / dt) do
			t = t0 + tick * dt
			local nextSet = {}
			local any = false
			for i in now do
				for _, j in { i + 1, i, i - 1 } do
					if j >= 1 and j <= n and not nextSet[j] then
						local s = samples[j]
						-- (Waiting needs ground you can stand on; in the air you keep going forwards.)
						local ok = (j ~= i or s.stand) and not (samples[i].air and j < i)
						if ok and safe(j, t) then
							nextSet[j] = true
							any = true
						end
					end
				end
			end
			assert(any, `{name}: no way through from t {t0} (stuck by {t})`)
			if nextSet[n] then
				return t
			end
			now = nextSet
		end
		error(`{name}: still not through after three minutes from t {t0}`, 0)
	end
	-- Each cracked stretch must be crossed inside the shake time.
	local function crackTimes(name, samples)
		local run = 0
		for _, s in samples do
			if s.cracked then
				run += DS
				assert(run / WALK < SHAKE * 0.8, `{name}: {run} studs of cracked floor in a row`)
			else
				run = 0
			end
		end
	end
	local function go(name, level, feet, points, jumps, open)
		load(level, open)
		local samples, last = sample(name, level, feet, points, jumps)
		crackTimes(name, samples)
		for _, t0 in { 0, 1.37, 2.9, 5.55 } do
			play(name, samples, t0)
		end
		return last
	end
	local function feetAt(s)
		return s.y - 3
	end
	local function pt(s)
		return { x = s.x, z = s.z }
	end

	test("catacombs run: the Bone Halls' maze, arrival to the way down, no jumps", function()
		local m = Cata.maze()
		local points = { pt(Cata.L1_ARRIVE) }
		for _, c in m.path do
			local x, _, z = Cata.W(1, c[1] * Cata.CELL1, 0, c[2] * Cata.CELL1)
			table.insert(points, { x = x, z = z })
		end
		table.insert(points, pt(Cata.L1_DOWN))
		local feet = go("bone halls", 1, feetAt(Cata.L1_ARRIVE), points, false)
		assert(math.abs(feet - feetAt(Cata.L1_DOWN)) < 1, "the way down isn't at floor level")
		-- The route crossed the cracked floors along the way.
		local crossed = 0
		for _, c in m.path do
			if m.cracks[`{c[1]},{c[2]}`] then
				crossed += 1
			end
		end
		assert(crossed >= 3, `only {crossed} cracked floors on the way`)
		-- And back out from the way down to the stair.
		local back = table.clone(points)
		for k = 1, #back // 2 do
			back[k], back[#back - k + 1] = back[#back - k + 1], back[k]
		end
		go("bone halls back", 1, feet, back, false)
	end)

	test("catacombs run: the Drowned Crypts, stones, sinking slabs and swinging coffins", function()
		local points = Cata.shaftWalk(2)
		table.insert(points, pt(Cata.L2_ARRIVE))
		table.insert(points, W(2, 60, 150))
		for _, h in Cata.HOPS[2] do
			if h.id == "hc-1" then
				-- (Between Hall B and Hall C: the walkway under the coffins.)
				table.insert(points, W(2, 222, 150))
				table.insert(points, W(2, 298, 150))
			end
			table.insert(points, { x = h.x, z = h.z })
		end
		table.insert(points, pt(Cata.L2_DOWN))
		local feet = go("drowned crypts", 2, feetAt(Cata.SHAFTS[2].top), points, true)
		assert(math.abs(feet - feetAt(Cata.L2_DOWN)) < 1.5, `the way down: feet {feet}, spot {feetAt(Cata.L2_DOWN)}`)
	end)

	test("catacombs run: the Dungeons, three levers past the guard, spikes and fire, then the portcullis", function()
		local A, B = pt(Cata.L3_ARRIVE), W(3, 64, 150)
		local hall = W(3, 104, 136)
		local north = { W(3, 120, 200), W(3, 120, 218), W(3, 170, 218), W(3, 170, 236) }
		local south = { W(3, 120, 100), W(3, 120, 88), W(3, 120, 32), W(3, 120, 14) }
		local lev = {}
		for _, l in Cata.LEVERS do
			lev[l.id] = { x = l.x, z = l.z }
		end
		local function rev(list)
			local r = {}
			for k = #list, 1, -1 do
				table.insert(r, list[k])
			end
			return r
		end
		local feet = feetAt(Cata.SHAFTS[3].top)
		-- Down the long stair, to the north lever (in the far cell) and back to the hall.
		local route = Cata.shaftWalk(3)
		for _, p in { A, B, hall } do
			table.insert(route, p)
		end
		for _, p in north do
			table.insert(route, p)
		end
		table.insert(route, lev.north)
		feet = go("dungeons: to the north lever", 3, feet, route, false)
		local r2 = { lev.north }
		for _, p in rev(north) do
			table.insert(r2, p)
		end
		table.insert(r2, hall)
		feet = go("dungeons: back from the north lever", 3, feet, r2, false)
		-- South, over the spikes, to the torture room's lever.
		local r3 = { hall }
		for _, p in south do
			table.insert(r3, p)
		end
		table.insert(r3, lev.south)
		feet = go("dungeons: over the spikes to the south lever", 3, feet, r3, false)
		-- Back up the spikes to the side door, along the fire grates to the east lever.
		feet = go("dungeons: through the fire to the east lever", 3, feet, { lev.south, W(3, 120, 14), W(3, 120, 60), W(3, 132, 60), W(3, 238, 60), lev.east }, false)
		feet = go("dungeons: back through the fire", 3, feet, { lev.east, W(3, 238, 60), W(3, 132, 60), W(3, 120, 60), W(3, 120, 100), hall }, false)
		-- The portcullis: shut, it blocks the way down; up (all three levers), through to the pit.
		local toPit = { hall, W(3, 110, 160), W(3, 170, 160), W(3, 175, 150), W(3, 196, 150), pt(Cata.L3_DOWN) }
		local ok = pcall(go, "portcullis shut", 3, feet, toPit, false)
		assert(not ok, "the portcullis doesn't block the way down")
		feet = go("dungeons: through the portcullis to the pit", 3, feet, toPit, false, { ["gate:portcullis"] = true })
		assert(math.abs(feet - feetAt(Cata.L3_DOWN)) < 1.5)
		-- Each lever stands where you can reach its handle: the stand spot is clear floor.
		load(3)
		for id, l in lev do
			local g = ground(l.x, l.z, Cata.LEVELS[3].y + 4, Cata.LEVELS[3].y - 4)
			assert(g and not wall(l.x, g, l.z), `lever {id}: nowhere to stand`)
		end
	end)

	test("catacombs run: the Inferno Gate, over the lava, across the bridge into the vault", function()
		local points = Cata.shaftWalk(4)
		table.insert(points, pt(Cata.L4_ARRIVE))
		for _, h in Cata.HOPS[4] do
			table.insert(points, { x = h.x, z = h.z })
		end
		-- Through the gate's mouth to the chest.
		table.insert(points, W(4, 322, 150))
		table.insert(points, W(4, 333, 145))
		local chest = Cata.HELL_CHEST
		table.insert(points, { x = chest.x, z = chest.z + 2.6 })
		local feet = go("inferno gate", 4, feetAt(Cata.SHAFTS[4].top), points, true)
		assert(math.abs(feet - chest.y) < 2, `the chest: feet {feet}, chest {chest.y}`)
		-- The chain back up by the gate stands on the shore.
		load(4)
		local b = Cata.L4_BACK
		local g = ground(b.x, b.z, b.y + 2, b.y - 8)
		assert(g and b.y - g < 4, "the chain back up has no floor")
	end)

	test("catacombs: each level's long stair walks down and back up with no jumps, the whole height", function()
		for level = 2, 4 do
			local sh = Cata.SHAFTS[level]
			assert(math.abs(sh.h - (Cata.LEVELS[level - 1].y - Cata.LEVELS[level].y)) < 0.01, `level {level}: the stair doesn't reach the level above`)
			assert(sh.rise <= 1, `level {level}: steps {sh.rise} high`)
			load(level)
			local down = Cata.shaftWalk(level)
			local _, feet = sample(`level {level} stair down`, level, feetAt(sh.top), down, false)
			assert(math.abs(feet - Cata.LEVELS[level].y) < 0.6, `level {level}: the stair ends at {feet}`)
			local up = {}
			for k = #down, 1, -1 do
				table.insert(up, down[k])
			end
			local _, topFeet = sample(`level {level} stair up`, level, feet, up, false)
			assert(math.abs(topFeet - (feetAt(sh.top))) < 0.6, `level {level}: the stair's top at {topFeet}`)
			-- The whole stair counts as the level (lighting, sounds, traps).
			for k, p in down do
				assert(Cata.levelAt(p.x, Cata.LEVELS[level].y + sh.h * (1 - k / #down) + 2, p.z) == level, `level {level}: the stair at step {k} isn't in the level`)
			end
		end
	end)

	test("catacombs: every checkpoint has floor, and nothing there can catch you", function()
		for level = 1, 4 do
			load(level)
			for k, s in Cata.checks(level) do
				local g = ground(s.x, s.z, s.y + 2, s.y - 8)
				assert(g and s.y - g < 4, `level {level} checkpoint {k}: no floor`)
				for t = 0, 60, 0.1 do
					local why = Cata.caught(s.x, g, s.z, t)
					assert(why == nil, `level {level} checkpoint {k}: {why} at t {t}`)
				end
			end
		end
	end)

	test("catacombs: anywhere you can stand or jump counts as that level (none overlaps another)", function()
		-- (Kegan, 2026-12-18: a jump on the Drowned Crypts' stones counted as the Bone Halls above,
		-- which took the Crypts away and dropped him at a Bone Halls checkpoint.)
		for level = 1, 4 do
			local L = Cata.LEVELS[level]
			local bad = 0
			local first = nil
			for _, p in Cata.pieces(level) do
				-- A flat top you could stand on, in the level (not a pit's bottom: falling there catches you).
				if p.solid and math.abs(p.r[5]) > 0.999 and p.w >= 1.5 and p.d >= 1.5 then
					local top = p.y + p.h / 2
					local name = p.n or ""
					if top - L.y > -3 and top - L.y < L.top - 3 and not (string.find(name, "Ceiling") or string.find(name, "Roof") or string.find(name, "Cap")) then
						for _, up in { 0.5, 3, 6, 9 } do
							local got = Cata.levelAt(p.x, top + up, p.z)
							if got ~= level and top + up < L.y + L.top then
								bad += 1
								first = first or `{p.n} at ({math.floor(p.x)}, {math.floor(top + up)}, {math.floor(p.z)}) counts as {got}`
							end
						end
					end
				end
			end
			assert(bad == 0, `level {level}: {bad} spots count as another level, e.g. {first}`)
		end
	end)

	test("catacombs: each level's prize chest stands within reach of its last step, which pays it", function()
		local Quests = require("../src/shared/SideQuests")
		for level = 1, 3 do
			local chest = Cata[`L{level}_CHEST`]
			assert(chest, `level {level} has no prize chest`)
			local q = Quests.byId[`cata{level}`]
			local last = q.steps[#q.steps]
			local d = math.sqrt((chest.x - last.x) ^ 2 + (chest.z - last.z) ^ 2)
			assert(d < Quests.REACH - 2, `level {level}: the chest is {d} studs from the last step`)
			assert(chest.y >= last.band[1] and chest.y <= last.band[2], `level {level}: the chest is outside the step's band`)
		end
	end)
	test("catacombs: a level let go is made again the same, its lists not added to twice", function()
		-- (Its pieces are dropped when nobody's down there: shared/Catacombs.release.)
		local function snap(v: any, seen: { [any]: boolean }?): any
			if type(v) == "function" then
				return "fn"
			end
			if type(v) ~= "table" then
				return v
			end
			local s = seen or {}
			if s[v] then
				return "seen"
			end
			s[v] = true
			local out = {}
			for k, x in v do
				out[k] = snap(x, s)
			end
			s[v] = nil
			return out
		end
		local function same(a: any, b: any, path: string)
			if type(a) ~= "table" or type(b) ~= "table" then
				assert(a == b, `{path}: {tostring(a)} vs {tostring(b)}`)
				return
			end
			for k, x in a do
				same(x, b[k], `{path}.{tostring(k)}`)
			end
			for k in b do
				assert(a[k] ~= nil, `{path}.{tostring(k)} appeared`)
			end
		end
		-- Walked down level by level (each let go on leaving), twice: every rebuild makes what the
		-- first build at load made, and the lists stay as they were.
		local module = snap(Cata)
		for _ = 1, 2 do
			for level = 1, 4 do
				local again = Cata.pieces(level)
				assert(Cata.print(again) == Cata.PRINTS[level], `level {level} made different pieces the second time`)
				local twice = snap(again)
				Cata.release(level)
				same(twice, snap(Cata.pieces(level)), `level {level} pieces`)
				same(module, snap(Cata), `level {level} module`)
				Cata.release(level)
			end
		end
	end)
	test("catacombs: skulls, bones, bone ends and skeletons are modelled meshes, and the Bone Halls stay light", function()
		-- (Kegan, 2026-12-21: "They need to be 3-D". Each skull was nine eggs and blocks, each
		-- bone three; the Bone Halls held 36,067 pieces.)
		local BoneShapes = require("../src/shared/BoneShapes")
		for level = 1, 4 do
			local n, old = 0, 0
			for _, p in Cata.pieces(level) do
				n += 1
				if p.s == "Mesh" then
					local sh = BoneShapes.SHAPES[p.mesh or ""]
					assert(sh, `level {level}: {p.n} names no bone model ({p.mesh})`)
					assert(p.w > 0 and p.h > 0 and p.d > 0, `level {level}: {p.n} has no size`)
				end
				if p.n == "SkullFace" or p.n == "Cheek" or p.n == "Teeth" or p.n == "Knob" or p.n == "Vertebra" then
					old += 1
				end
			end
			assert(old == 0, `level {level}: {old} pieces of the old part-built skulls and bones`)
			if level == 1 then
				assert(n < 20000, `the Bone Halls hold {n} pieces (keep them under 20,000)`)
			end
			Cata.release(level)
		end
	end)

	test("catacombs: the lantern track runs from the road to the shack's doors, drivable and clear", function()
		local Landscape = require("../src/shared/Landscape")
		local pts = Landscape.SHACK_TRACK
		assert((Landscape.road(pts[1][1], pts[1][2])) < Landscape.SHOULDER, "it starts off the road")
		local door, last = Cata.SHACK_DOOR, pts[#pts]
		assert((last[1] - door.x) ^ 2 + (last[2] - door.z) ^ 2 < 25, "it stops short of the doors")
		for k = 2, #pts do
			local a, b = pts[k - 1], pts[k]
			local n = math.ceil(math.sqrt((b[1] - a[1]) ^ 2 + (b[2] - a[2]) ^ 2) / 8)
			for i = 1, n do
				local function at(t)
					return a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t
				end
				local x0, z0 = at((i - 1) / n)
				local x1, z1 = at(i / n)
				local run = math.sqrt((x1 - x0) ^ 2 + (z1 - z0) ^ 2)
				local rise = math.abs(Landscape.sample(x1, z1).h - Landscape.sample(x0, z0).h)
				assert(rise / run < 0.4, `a slope of {rise / run} at {x1}, {z1}`)
			end
		end
		local lamps = 0
		for _, p in Cata.trailPieces() do
			if p.n == "TrailPost" or p.n == "GatePost" then
				assert(Landscape.shackTrack(p.x, p.z) > Landscape.SHACK_TRACK_HALF + 1, "a post stands in the track")
				assert(p.y - p.w / 2 < Landscape.sample(p.x, p.z).h, "a post floats")
			elseif p.n == "LampGlass" then
				lamps += 1
			end
		end
		assert(lamps >= 12, `{lamps} lanterns`)
		for _, t in Landscape.trees() do
			assert(Landscape.shackTrack(t[1], t[2]) > 10, "a tree on the track")
		end
		for _, t in Cata.shackTrees() do
			assert(Landscape.shackTrack(t[1], t[2]) > 10, "a pine of the shack's on the track")
		end
	end)

	test("catacombs: nothing stands between the shack's doors and the chest", function()
		local s, c = Cata.SHACK, Cata.CHEST
		local cy, sy = math.cos(s.yaw), math.sin(s.yaw)
		for _, p in Cata.shackPieces() do
			local dx, dz = p.x - s.x, p.z - s.z
			local a, l = dx * cy - dz * sy, dx * sy + dz * cy
			local low, high = p.y - s.y - p.h / 2, p.y - s.y + p.h / 2
			if p.solid and l > -8 and l < 5 and high > 1 and low < 6 then
				assert(math.abs(a) - math.max(p.w, p.d) / 2 > 1.5, `{p.n} stands in the way`)
			end
		end
		assert(c)
	end)
end
