--!nocheck
-- Hollow Pines Funland played through on the park's own solid pieces (shared/ThemePark), the way
-- an avatar can: in through the fence's gap, every Golden Ticket (the Thunder Pine's catwalk and
-- pilings, the funhouse's mirror maze, the crates and the carousel's roof), to Madame Zara, then
-- (with the power on, the cage open) up the Big Wheel to the chest. Every step needs ground no more
-- than a jump's height up (JumpPower 50, gravity 196.2), no wall at body height, and every gap must
-- clear at a walk (16 studs a second) with room to spare (the ice cave's rule: take off a stud in,
-- land a stud and a half in). Then an audit of every piece: nothing floating, nothing buried inside
-- another, nothing in rock or on a road.

local Park = require("../src/shared/ThemePark")
local Landscape = require("../src/shared/Landscape")
local Quests = require("../src/shared/SideQuests")
local Places = require("../src/shared/Places")

local JUMP_V, GRAV, WALK = 50, 196.2, 16
local JUMP_UP = JUMP_V * JUMP_V / (2 * GRAV) - 0.4 -- how high a step you can jump onto
local STEP_UP = 1.2 -- what you walk up without jumping
local STEP_DOWN = 2 -- what you walk down without it counting as a gap

return function(test)
	local C = Park.CENTRE
	local function P(u, v)
		return { x = C.x + u, z = C.z + v }
	end
	local pieces = Park.pieces()

	-- The solid pieces, as boxes (yaw-turned wedges exactly; balls and cylinders boxed).
	local solids = {}
	local grid = {}
	local CELL = 12
	local function key(ix, iz)
		return ix * 100000 + iz
	end
	local function load(power)
		table.clear(solids)
		table.clear(grid)
		for _, p in pieces do
			if not p.solid then
				continue
			end
			-- (With the power on the wheel turns: the gangway's end is drawn back, and the gold car's
			-- shutter is up whenever it's at the top, where these runs meet it.)
			if (power and (p.tag == "gate" or p.tag == "gangFar" or p.tag == "vipDoor")) or (not power and (p.tag == "gateOpen" or p.tag == "gangShort")) then
				continue
			end
			local r = p.r
			local b = { p = p, cx = p.x, cy = p.y, cz = p.z, r = r, hx = p.w / 2, hy = p.h / 2, hz = p.d / 2, wedge = p.s == "Wedge" and math.abs(r[5] - 1) < 1e-6 }
			-- (Its reach in plan, for the grid.)
			local rx = math.abs(r[1]) * b.hx + math.abs(r[2]) * b.hy + math.abs(r[3]) * b.hz
			local rz = math.abs(r[7]) * b.hx + math.abs(r[8]) * b.hy + math.abs(r[9]) * b.hz
			for ix = math.floor((p.x - rx) / CELL), math.floor((p.x + rx) / CELL) do
				for iz = math.floor((p.z - rz) / CELL), math.floor((p.z + rz) / CELL) do
					local k = key(ix, iz)
					grid[k] = grid[k] or {}
					table.insert(grid[k], b)
				end
			end
			table.insert(solids, b)
		end
	end
	local function near(x, z)
		return grid[key(math.floor(x / CELL), math.floor(z / CELL))] or {}
	end
	local function into(b, x, y, z)
		local dx, dy, dz = x - b.cx, y - b.cy, z - b.cz
		local r = b.r
		return r[1] * dx + r[4] * dy + r[7] * dz, r[2] * dx + r[5] * dy + r[8] * dz, r[3] * dx + r[6] * dy + r[9] * dz
	end
	-- A wedge's top at its own z (tall at +z, down to nothing at -z).
	local function wedgeTop(b, lz)
		return -b.hy + 2 * b.hy * (lz + b.hz) / (2 * b.hz)
	end
	local function inside(b, x, y, z)
		local lx, ly, lz = into(b, x, y, z)
		if math.abs(lx) >= b.hx or math.abs(ly) >= b.hy or math.abs(lz) >= b.hz then
			return false
		end
		return not b.wedge or ly < wedgeTop(b, lz)
	end
	-- The highest solid top under (x, z) between y0 (above) and y1 (below).
	local function ground(x, z, y0, y1)
		local best = nil
		for _, b in near(x, z) do
			local top
			if b.wedge or (math.abs(b.r[5] - 1) < 1e-6) then
				-- Upright: its top straight from its frame.
				local lx, _, lz = into(b, x, b.cy, z)
				if math.abs(lx) < b.hx and math.abs(lz) < b.hz then
					top = b.cy + (if b.wedge then wedgeTop(b, lz) else b.hy)
				end
			else
				-- Tilted: a ray straight down, slab test in its frame.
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
				if ok then
					top = y0 - tmin
				end
			end
			if top and top <= y0 and top >= y1 and (not best or top > best) then
				best = top
			end
		end
		-- The park's ground itself.
		local land = Landscape.sample(x, z).h
		if land <= y0 and land >= y1 and (not best or land > best) then
			best = land
		end
		return best
	end
	-- Something solid where the avatar's body would be (feet + 1.5 .. + 4.8, a stud either side)?
	-- (A stud either side only counts what's too tall to jump onto: a step you're about to jump
	-- onto is beside you for a moment.)
	local function wall(x, feet, z)
		for _, y in { feet + 1.6, feet + 3.2, feet + 4.8 } do
			for k, o in { { 0, 0 }, { 0.8, 0 }, { -0.8, 0 }, { 0, 0.8 }, { 0, -0.8 } } do
				for _, b in near(x + o[1], z + o[2]) do
					if b.p.s ~= "Truss" and inside(b, x + o[1], y, z + o[2]) then
						if k == 1 then
							return b.p
						end
						local top = ground(x + o[1], z + o[2], feet + 60, feet - 1)
						if not top or top > feet + JUMP_UP then
							return b.p
						end
					end
				end
			end
		end
		return nil
	end
	local function where(x, z)
		return `{math.floor(x - C.x + 0.5)},{math.floor(z - C.z + 0.5)}`
	end

	-- Goes from a to b ({ x, z }) with feet at `feet`: walks, steps, jumps up to a top, or jumps a
	-- gap (checked against a walk's carry). Returns the feet's height at b.
	local function go(name, a, feet, b)
		local dx, dz = b.x - a.x, b.z - a.z
		local len = math.sqrt(dx * dx + dz * dz)
		local n = math.max(1, math.ceil(len / 0.25))
		local holeFrom: number? = nil
		local holeFeet = feet
		for i = 1, n do
			local t = i / n
			local x, z = a.x + dx * t, a.z + dz * t
			local g = ground(x, z, feet + JUMP_UP, feet - 80)
			local supported = g ~= nil and g >= feet - STEP_DOWN
			if not supported then
				holeFrom = holeFrom or (t * len - 0.25)
				holeFeet = feet
				continue
			end
			if holeFrom then
				-- Landed across a gap.
				local gap = t * len - holeFrom
				local rise = g - holeFeet
				local tt = (JUMP_V + math.sqrt(math.max(0, JUMP_V * JUMP_V - 2 * GRAV * math.max(0, rise)))) / GRAV
				local carry = WALK * tt
				assert(gap + 2.5 <= carry - 0.5, `{name}: a {string.format("%.2f", gap)} gap at {where(x, z)}, {string.format("%.1f", rise)} up; a walk carries {string.format("%.2f", carry)}`)
				holeFrom = nil
			end
			assert(g - feet <= JUMP_UP, `{name}: {string.format("%.1f", g - feet)} up at {where(x, z)}, more than a jump`)
			local w = wall(x, g, z)
			if w then
				error(`{name}: {w.n} in the way at {where(x, z)}, feet {string.format("%.1f", g - C.y)}`, 0)
			end
			feet = g
		end
		assert(not holeFrom, `{name}: ends over a hole at {where(b.x, b.z)}`)
		return feet
	end
	local function route(name, feet, points)
		for i = 2, #points do
			feet = go(`{name} leg {i - 1}`, points[i - 1], feet, points[i])
		end
		return feet
	end
	-- A climb up a truss at (u, v) from y0 to y1 (park heights): it's there, and solid.
	local function truss(name, l)
		local x, z = C.x + l.u, C.z + l.v
		local found = false
		for _, b in near(x, z) do
			if b.p.s == "Truss" and math.abs(b.cx - x) < 0.2 and math.abs(b.cz - z) < 0.2 then
				found = math.abs((b.cy - b.hy) - (C.y + l.y0)) < 1 and math.abs((b.cy + b.hy) - (C.y + l.y1)) < 0.6
			end
		end
		assert(found, `{name}: no truss from {l.y0} to {l.y1} at {l.u},{l.v}`)
		return C.y + l.y1
	end
	-- BFS on a stud grid (feet height fixed: one floor) from a to b, through walls' gaps.
	local function maze(name, a, b, feet, box)
		local function ok(u, v)
			local x, z = C.x + u, C.z + v
			local g = ground(x, z, feet + STEP_UP, feet - STEP_DOWN)
			return g ~= nil and wall(x, g, z) == nil
		end
		local su, sv = math.floor(a[1] + 0.5), math.floor(a[2] + 0.5)
		local eu, ev = math.floor(b[1] + 0.5), math.floor(b[2] + 0.5)
		assert(ok(su, sv), `{name}: can't stand at the start`)
		local seen = { [su * 1000 + sv] = true }
		local q, head = { { su, sv } }, 1
		while head <= #q do
			local c = q[head]
			head += 1
			if math.abs(c[1] - eu) <= 1 and math.abs(c[2] - ev) <= 1 then
				return head, c
			end
			for _, d in { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } do
				local nu, nv = c[1] + d[1], c[2] + d[2]
				local k = nu * 1000 + nv
				if not seen[k] and nu >= box[1] and nu <= box[2] and nv >= box[3] and nv <= box[4] then
					seen[k] = true
					if ok(nu, nv) then
						table.insert(q, { nu, nv })
					end
				end
			end
		end
		-- (Why: what stops it round the edge of where it got to.)
		local why = {}
		for _, c in q do
			for _, d in { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } do
				local x, z = C.x + c[1] + d[1], C.z + c[2] + d[2]
				local g = ground(x, z, feet + STEP_UP, feet - STEP_DOWN)
				local w = if g then wall(x, g, z) else nil
				local k = if not g then "no floor" else (if w then w.n else nil)
				if k then
					why[k] = (why[k] or 0) + 1
				end
			end
		end
		local list = {}
		for k, n in why do
			table.insert(list, `{k} x{n}`)
		end
		error(`{name}: no way through ({#q} studs reached; stopped by {table.concat(list, ", ")})`, 0)
	end

	test("theme park run: in through the fence's gap, the gate stays chained", function()
		load(false)
		local s = Park.GATE_SPOT
		local g = ground(s.x, s.z, s.y + 3, s.y - 3)
		assert(g and math.abs(g - s.y) < 0.6, "the Warp spot by the gate isn't on the ground")
		-- Straight through the gate: chained.
		local ok = pcall(go, "gate", { x = s.x, z = s.z }, s.y, P(0, -150))
		assert(not ok, "walked straight through the chained gate")
		-- West along the outside of the fence, through the fallen panels, to the midway.
		-- (Somewhere in the three sections west of the gate: two lie flat, one leans in.)
		local R = Park.FENCE_R
		local through = nil
		for off = 18, 50, 2 do
			local gapA = -math.pi / 2 - off / R
			local o, i = P(math.cos(gapA) * (R + 8), math.sin(gapA) * (R + 8)), P(math.cos(gapA) * (R - 14), math.sin(gapA) * (R - 14))
			if pcall(go, "gap", o, Landscape.sample(o.x, o.z).h, i) then
				through = { o, i }
				break
			end
		end
		assert(through, "no way in through the fence's gap")
		local feet = route("to the gap", s.y, { { x = s.x, z = s.z }, P(-34, -184), through[1], through[2], P(0, -150), P(0, -100), P(Park.ZARA_AT.x - C.x, Park.ZARA_AT.z - C.z) })
		assert(math.abs(feet - Park.ZARA_AT.y) < 2, "Zara's machine isn't at the midway's level")
	end)

	local st = Park.fresh()
	test("theme park run: the Thunder Pine's catwalk, pilings and gaps to the summit ticket", function()
		load(false)
		local a = Park.COASTER_START
		local W = Park.WALK
		local u = Park.WALK[1] and (Park.COASTER_CHECK.x - C.x)
		local pts = { { x = a.x, z = a.z }, P(u, 46), P(u, W[1][2] + 0.5) }
		for _, p in Park.PILINGS do
			table.insert(pts, P(p[1], p[2]))
		end
		for k = 2, #W do
			table.insert(pts, P(u, W[k][1] - 0.5))
			table.insert(pts, P(u, W[k][2] + 0.5))
		end
		local t = Park.TICKETS.c
		table.insert(pts, P(t.x - C.x + 0.2, t.z - C.z + 2.2))
		local feet = route("coaster", a.y, pts)
		assert(Park.take(st, "c", t.x - 0.2 + 0.2, feet, t.z + 2.2) == "took", "can't take the summit's ticket from beside it")
		-- The checkpoint on the catwalk is counted where the run passes, and is solid.
		local c = Park.COASTER_CHECK
		assert(Park.checkpoint("coaster", c.x, c.y, c.z) == 1, "the coaster's checkpoint spot isn't a checkpoint")
		local g = ground(c.x, c.z, c.y + 2, c.y - 4)
		assert(g and math.abs(g - c.y) < 1, "the coaster's checkpoint has no floor")
		assert(Park.climbAt(c.x, c.z) == "coaster" and Park.climbAt(t.x, t.z) == "coaster", "the summit isn't on the coaster's climb")
	end)

	test("theme park run: Laughing Jack's mirror maze to its ticket, the stairs up and the slide out", function()
		load(false)
		local fh = Park.FUNHOUSE
		local floor = C.y + 0.5
		-- In by the clown's mouth.
		local feet = route("funhouse door", C.y, { P(fh.u0 - 10, 0), P(fh.u0 + 6, 0) })
		assert(math.abs(feet - floor) < 1.3, `the funhouse floor is at {feet - C.y}`)
		local t = Park.TICKETS.f
		local m = Park.MAZE
		local steps, at = maze("maze to the ticket", { fh.u0 + 6, 0 }, { t.x - C.x + 1.6, t.z - C.z }, floor, { fh.u0 + 1, fh.u1 - 1, fh.v0 + 1, fh.v1 - 1 })
		assert(steps > 40, "the maze is no maze")
		assert(Park.take(st, "f", C.x + at[1], floor, C.z + at[2]) == "took", "can't take the maze's ticket")
		-- From the ticket on to the stairs' foot, up them, across the upper floor to the slide.
		local S = Park.STAIRS
		local su = (S.u0 + S.u1) / 2
		maze("ticket to the stairs", at, { su, S.v0 - 1 }, floor, { fh.u0 + 1, fh.u1 - 1, fh.v0 + 1, fh.v1 - 1 })
		feet = route("stairs", floor, { P(su, S.v0 - 1), P(su, S.v1 - 0.5) })
		assert(feet - C.y > 13, `the stairs end at {feet - C.y}`)
		local sl = Park.SLIDE
		maze("upstairs to the slide", { su, S.v1 - 1 }, { sl.u, sl.v0 + 2 }, feet, { fh.u0 + 1, fh.u1 - 1, fh.v0 + 1, fh.v1 - 1 })
		-- Down the slide (a ramp: walked down, never a wall) to the grass outside.
		local down = route("slide", feet, { P(sl.u, sl.v0 + 2), P(sl.u, sl.v1 - 2) })
		assert(down - C.y < 3, `the slide ends {down - C.y} up`)
	end)

	test("theme park maze: 10 by 10, its turning mirrors keep every cell reachable both ways", function()
		local m = Park.MAZE
		assert(m.n == 10, "the maze isn't 10 by 10")
		assert(#Park.MAZE_ROTORS >= 8, `only {#Park.MAZE_ROTORS} turning mirrors`)
		local function cells(o)
			local seen = { [Park.MAZE_IN[1] * 100 + Park.MAZE_IN[2]] = true }
			local q, head = { Park.MAZE_IN }, 1
			while head <= #q do
				local i, j = q[head][1], q[head][2]
				head += 1
				for _, d in { { 1, 0, i <= m.n - 1 and o[i][j].e }, { -1, 0, i > 1 and o[i - 1][j].e }, { 0, 1, j <= m.n - 1 and o[i][j].s }, { 0, -1, j > 1 and o[i][j - 1].s } } do
					local k = (i + d[1]) * 100 + j + d[2]
					if d[3] and not seen[k] then
						seen[k] = true
						table.insert(q, { i + d[1], j + d[2] })
					end
				end
			end
			return #q
		end
		assert(cells(Park.mazeOpenAt(0)) == 100 and cells(Park.mazeOpenAt(1)) == 100, "a phase cuts cells off")
		-- The turn changes the way: some side open in one phase is shut in the other, on the way.
		local o0, o1 = Park.mazeOpenAt(0), Park.mazeOpenAt(1)
		local changed = 0
		for i = 1, m.n do
			for j = 1, m.n do
				for _, side in { "e", "s" } do
					if (o0[i][j][side] == true) ~= (o1[i][j][side] == true) then
						changed += 1
					end
				end
			end
		end
		assert(changed == 2 * #Park.MAZE_ROTORS, "the rotors don't each swap a side")
		-- Each swing turns its mirror from side a onto side b (quarter turn about its post).
		for k, r in Park.MAZE_ROTORS do
			local px, pz, phi = Park.rotorSwing(k)
			local function mid(e)
				local u = if e[1] == "e" then m.u0 + e[2] * m.cell else m.u0 + (e[2] - 0.5) * m.cell
				local v = if e[1] == "e" then m.v0 + (e[3] - 0.5) * m.cell else m.v0 + e[3] * m.cell
				return C.x + u, C.z + v
			end
			local ax, az = mid(r.a)
			local bx, bz = mid(r.b)
			local dx, dz = ax - px, az - pz
			local tx, tz = px + dx * math.cos(phi) + dz * math.sin(phi), pz - dx * math.sin(phi) + dz * math.cos(phi)
			assert(math.abs(tx - bx) < 0.01 and math.abs(tz - bz) < 0.01, `rotor {k} swings the wrong way`)
		end
		-- Phases flip every 30 s.
		assert(Park.mazePhase(10) == 0 and Park.mazePhase(40) == 1 and Park.mazePhase(70) == 0, "phases")
		-- A rotor never swings through the ticket's cell.
		for _, r in Park.MAZE_ROTORS do
			assert(not (r.cell[1] == Park.MAZE_TICKET[1] and r.cell[2] == Park.MAZE_TICKET[2]), "a mirror swings through the ticket")
		end
	end)

	test("theme park run: crates, the organ wagon's roof and the carousel's canopy to its top", function()
		load(false)
		local cs = Park.CRATES
		assert(#cs == 3, "three crates")
		local cr = Park.CAROUSEL
		-- (From the grass beyond the first crate, away from the carousel.)
		local c1 = cs[1]
		local du, dv = c1.u - cr.u, c1.v - cr.v
		local l = math.sqrt(du * du + dv * dv)
		local pts = { P(c1.u + du / l * 6, c1.v + dv / l * 6) }
		for _, c in cs do
			table.insert(pts, P(c.u, c.v))
		end
		-- Onto the wagon roof (next to the top crate, toward the carousel), then the canopy, the cap.
		local c3 = cs[3]
		local tu, tv = cr.u - c3.u, cr.v - c3.v
		local tl = math.sqrt(tu * tu + tv * tv)
		table.insert(pts, P(c3.u + tu / tl * 4.5, c3.v + tv / tl * 4.5))
		table.insert(pts, P(cr.u + (c3.u - cr.u) / tl * (cr.eave - 2), cr.v + (c3.v - cr.v) / tl * (cr.eave - 2)))
		table.insert(pts, P(cr.u + 0.6, cr.v))
		local feet = route("carousel", C.y, pts)
		local t = Park.TICKETS.r
		assert(math.abs(feet - t.y) < 1.5, `the carousel's top is at {feet - C.y}, the ticket at {t.y - C.y}`)
		assert(Park.take(st, "r", C.x + cr.u + 0.6, feet, C.z + cr.v) == "took", "can't take the carousel's ticket")
	end)

	test("theme park run: Madame Zara takes the three tickets and the power comes back", function()
		local z = Park.ZARA_AT
		local s = Park.fresh()
		assert(Park.feed(s, z.x, z.y, z.z) == "need", "Zara wakes without tickets")
		assert(Park.count(st) == 3, `only {Park.count(st)} tickets taken on the run`)
		assert(Park.feed(st, z.x + 30, z.y, z.z) == "far", "fed from afar")
		assert(Park.feed(st, z.x, z.y, z.z) == "power", "Zara didn't wake")
		local text = Park.encode(st)
		assert(Park.clean(text) == text and Park.decode(text).power, `{text} doesn't keep`)
		-- Zara's front is clear to stand at.
		load(true)
		local g = ground(z.x, z.z, z.y + 2, z.y - 2)
		assert(g and not wall(z.x, g, z.z), "nowhere to stand at Zara's machine")
	end)

	test("theme park run: with the power on, up the Big Wheel to the top gondola's chest", function()
		-- Locked before the power.
		load(false)
		local s = Park.WHEEL_START
		local K = Park.WHEEL_CLIMB
		local L = K.LADDERS
		local ok = pcall(go, "cage", { x = s.x, z = s.z }, s.y, P(L[1].u - 1.5, L[1].v))
		assert(not ok, "walked into the cage without the power")
		load(true)
		route("into the cage", s.y, { { x = s.x, z = s.z }, P(L[1].u + 1.5, L[1].v) })
		local feet = truss("ladder 1", L[1])
		feet = route("platform 1, the girder and its gap, platform 2", feet, { P(L[1].u, L[1].v), P(K.P1.u1 - 1, L[1].v), P(K.GIRDER.pieces[1][1] + 0.5, K.GIRDER.v), P(K.GIRDER.pieces[2][2] - 0.5, K.GIRDER.v), P(L[2].u, L[2].v + 1.5) })
		assert(Park.checkpoint("wheel", C.x + (K.P1.u0 + K.P1.u1) / 2, C.y + K.P1.top, C.z + (K.P1.v0 + K.P1.v1) / 2) == 1, "platform 1 isn't a checkpoint")
		assert(math.abs(feet - (C.y + K.P2.top)) < 1, "platform 2 isn't at the ladder's foot")
		feet = truss("ladder 2", L[2])
		feet = route("onto the hub deck", feet, { P(L[2].u, L[2].v), P(L[3].u, L[3].v + 1.5) })
		assert(Park.checkpoint("wheel", C.x + L[3].u, feet, C.z + L[3].v + 1.5) == 2, "the hub deck isn't a checkpoint")
		feet = truss("ladder 3", L[3])
		local G = K.GANG
		local c = Park.CHEST
		feet = route("the gangway and its gap into the gondola", feet, { P(L[3].u, L[3].v), P(G.u, G.pieces[1][1] + 0.5), P(G.u, G.pieces[2][2] - 0.5), P(c.x - C.x, c.z - C.z - 1.6) })
		-- The quest's last spot: reached here, with the power on.
		local q = Quests.byId.funland
		local last = q.steps[#q.steps]
		assert(feet >= last.band[1] and feet <= last.band[2], `feet {feet} outside the chest's band`)
		-- The chest rides the gold car: opening it (server/ParkChest) marks park.chest, which the
		-- last step needs; standing at it counts only while the car is really there.
		assert(last.needs == "park.chest", "the chest's step doesn't need the chest opened")
		local fx, fz = c.x, c.z - 1.6
		assert(Quests.at(last, fx, fz, feet + 3, { ["park.chest"] = true }), "the chest's step isn't reached in the car")
		assert(not Quests.at(last, fx, fz, feet + 3, { ParkPower = true }), "the chest's step is reached without opening it")
		local turn = 2 * math.pi / Park.WHEEL_SPEED
		assert(Park.atChest(fx, feet, fz, turn * 7), `at the chest with the car at the top, it does not count (feet {feet}, chest {c.y})`)
		assert(not Park.atChest(fx, feet, fz, turn * 7 + turn / 4), "a quarter turn on, the empty gangway still counts as at the chest")
		local bx, by, bz = Park.chestAt(math.pi)
		assert(Park.atChest(bx, by, bz - 1.6, turn * 7 + turn / 2), "the chest isn't where the car's gone")
		-- The car's shutter: up at the top (by the gangway) only.
		assert(Park.doorOpen(0) and Park.doorOpen(2 * math.pi - 0.05), "the shutter's down at the top")
		assert(not Park.doorOpen(0.4) and not Park.doorOpen(math.pi), "the shutter's up away from the top")
		-- Every place a fall puts you back is solid to stand on.
		for _, w in { Park.WHEEL_START, Park.WHEEL_CHECKS[1], Park.WHEEL_CHECKS[2], Park.COASTER_START, Park.COASTER_CHECK } do
			local g = ground(w.x, w.z, w.y + 2, w.y - 4)
			assert(g and math.abs(g - w.y) < 1 and not wall(w.x, g, w.z), `nowhere to stand at a come-back spot {where(w.x, w.z)}`)
		end
	end)

	test("theme park: the secret's quest, prize, rumour and Warp row", function()
		local q = Quests.byId.funland
		assert(q and q.secret and q.title == "Last Rider", "the quest")
		-- Kegan's: 25,000 + 2,500 a level, 750 gems, the Midway Phantom, Carnival Lights.
		local pay = Quests.reward(q, 10)
		assert(pay.coins + q.prize.coins == 25000 + 2500 * 10 and (pay.bucks or 0) + q.prize.gems == 750, "Kegan's pay")
		assert(q.prize.car == "phantom" and q.prize.aura == "carnival", "Kegan's prize")
		local rumour = false
		for _, r in Places.RUMOURS do
			rumour = rumour or r.id == "funland"
		end
		assert(rumour and Places.FINDABLE.funland, "no rumour or not findable")
		assert(Places.entered("funland", C.x, C.y, C.z) and not Places.entered("funland", C.x + 300, C.y, C.z), "entered")
		assert(Places.secretSpot("funland"), "no Warp spot")
		local RollOdds = require("../src/shared/RollOdds")
		local tier = RollOdds.tierOf("carnival", "auras")
		assert(tier and tier.luck == 2 and RollOdds.AURA_NAMES.carnival == "Carnival Lights", "the aura's luck")
		for _, t in RollOdds.AURA_TIERS do
			assert(not table.find(t.cars, "carnival"), "the aura can be rolled")
		end
	end)

	test("theme park audit: nothing floating, buried, in rock or on a road", function()
		-- World boxes of every piece.
		local boxes = {}
		local g2 = {}
		for i, p in pieces do
			local r = p.r
			local hx, hy, hz = p.w / 2, p.h / 2, p.d / 2
			local ex = math.abs(r[1]) * hx + math.abs(r[2]) * hy + math.abs(r[3]) * hz
			local ey = math.abs(r[4]) * hx + math.abs(r[5]) * hy + math.abs(r[6]) * hz
			local ez = math.abs(r[7]) * hx + math.abs(r[8]) * hy + math.abs(r[9]) * hz
			local b = { i = i, p = p, x0 = p.x - ex, x1 = p.x + ex, y0 = p.y - ey, y1 = p.y + ey, z0 = p.z - ez, z1 = p.z + ez }
			boxes[i] = b
			for ix = math.floor(b.x0 / 8), math.floor(b.x1 / 8) do
				for iz = math.floor(b.z0 / 8), math.floor(b.z1 / 8) do
					local k = ix * 100000 + iz
					g2[k] = g2[k] or {}
					table.insert(g2[k], b)
				end
			end
		end
		local floating, buried, rock = {}, {}, {}
		local TOUCH = 0.35
		for _, b in boxes do
			local p = b.p
			if Landscape.inRock(p.x, p.z, 0) then
				table.insert(rock, `{p.n} {where(p.x, p.z)}`)
			end
			-- On the ground (or in it)?
			local land = Landscape.sample(p.x, p.z).h
			local grounded = b.y0 <= land + TOUCH
			if not grounded then
				-- Touching another piece?
				local seen = {}
				for ix = math.floor(b.x0 / 8), math.floor(b.x1 / 8) do
					for iz = math.floor(b.z0 / 8), math.floor(b.z1 / 8) do
						for _, o in g2[ix * 100000 + iz] or {} do
							if o ~= b and not seen[o] then
								seen[o] = true
								if o.x0 - TOUCH < b.x1 and b.x0 - TOUCH < o.x1 and o.y0 - TOUCH < b.y1 and b.y0 - TOUCH < o.y1 and o.z0 - TOUCH < b.z1 and b.z0 - TOUCH < o.z1 then
									grounded = true
									break
								end
							end
						end
						if grounded then
							break
						end
					end
					if grounded then
						break
					end
				end
			end
			if not grounded and not p.far then
				table.insert(floating, `{p.n} {where(p.x, p.z)} y{string.format("%.1f", p.y - C.y)}`)
			end
			-- Wholly under the ground (the land's own height at its corners)?
			local top = b.y1
			local under = true
			for _, c in { { b.x0, b.z0 }, { b.x1, b.z0 }, { b.x0, b.z1 }, { b.x1, b.z1 } } do
				if top > Landscape.sample(c[1], c[2]).h - 0.05 then
					under = false
				end
			end
			if under then
				table.insert(buried, `{p.n} {where(p.x, p.z)}`)
			end
		end
		assert(#rock == 0, `in rock: {table.concat(rock, ", ", 1, math.min(#rock, 8))}`)
		assert(#floating == 0, `{#floating} floating: {table.concat(floating, "; ", 1, #floating)}`)
		assert(#buried == 0, `{#buried} under the ground: {table.concat(buried, ", ", 1, math.min(#buried, 8))}`)
		-- Off every road: the park and its track are a clearing (RoadClear keeps scatter out), and
		-- no piece stands on a road.
		for _, p in pieces do
			assert(Landscape.road(p.x, p.z) > 8, `{p.n} on a road at {where(p.x, p.z)}`)
		end
	end)

	test("theme park rides: a seat on every standing horse (behind its pole) and in every gondola", function()
		local function dist2(a, b)
			return math.sqrt((a.x - b.x) ^ 2 + (a.z - b.z) ^ 2)
		end
		local function nearest(name, at, filter)
			local best, bd = nil, math.huge
			for _, q in pieces do
				if q.n == name and (not filter or filter(q)) then
					local d = math.sqrt((q.x - at.x) ^ 2 + (q.y - at.y) ^ 2 + (q.z - at.z) ^ 2)
					if d < bd then
						best, bd = q, d
					end
				end
			end
			return best, bd
		end
		local horses, gondolas, ks = 0, 0, {}
		for _, p in pieces do
			if p.seat == "horse" then
				horses += 1
				assert(p.tag == "spin" and p.t == 1 and not p.solid, `horse seat at {where(p.x, p.z)} spins, unseen, not solid`)
				local saddle, d = nearest("HorseSaddle", p)
				assert(saddle and d < 1.2, `horse seat at {where(p.x, p.z)} has no saddle under it`)
				-- (In the saddle's dip, between its front and back.)
				local dip = (saddle.y + saddle.h / 2) - (p.y - p.h / 2)
				assert(dip > 0 and dip < 0.35, `horse seat at {where(p.x, p.z)} sits in its saddle ({dip})`)
				local pole = nearest("HorsePole", p)
				assert(pole and dist2(p, pole) > 0.6 and dist2(p, pole) < 1.2, `horse seat at {where(p.x, p.z)} sits just behind its pole ({pole and dist2(p, pole)})`)
				-- (Its rider faces the seat's -Z: the way the horse's head is.)
				local body = nearest("HorseCoat", p)
				local head = nearest("HorseNose", body, function(q)
					return q.r[1] == body.r[1] and q.r[3] == body.r[3] -- (its own, not the next horse's)
				end)
				local hx, hz = head.x - body.x, head.z - body.z
				local hl = math.sqrt(hx * hx + hz * hz)
				local dot = (-p.r[3] * hx - p.r[9] * hz) / hl
				assert(dot > 0.95, `horse seat at {where(p.x, p.z)} faces its horse's head ({dot})`)
			elseif p.seat == "wheel" then
				gondolas += 1
				assert(p.ride ~= nil and not ks[p.ride], `gondola seat with a gondola of its own`)
				ks[p.ride] = true
				local bench = nearest("CabinBench", p, function(q)
					return q.ride == p.ride
				end)
				assert(bench and math.abs((p.y - p.h / 2) - (bench.y + bench.h / 2)) < 0.05, `gondola {p.ride}'s seat sits on its bench`)
			end
		end
		assert(horses == 11, `{horses} horse seats (fourteen horses, three fallen)`)
		assert(gondolas == 13, `{gondolas} gondola seats (sixteen pivots, three cabins gone)`)
	end)

	test("theme park rides: the Big Wheel turns clear of everything that stays put, gondolas upright", function()
		local A = Park.WHEEL_AXLE
		local function box(p)
			local r = p.r
			return { p = p, cx = p.x, cy = p.y, cz = p.z, r = r, hx = p.w / 2, hy = p.h / 2, hz = p.d / 2 }
		end
		-- The box moved: the wheel's parts turned theta about its axle (+z), a gondola's shifted.
		local function moved(p, theta)
			local b = box(p)
			if p.turn == "wheel" then
				local c, s = math.cos(theta), math.sin(theta)
				local dx, dy = p.x - A.x, p.y - A.y
				b.cx, b.cy = A.x + c * dx - s * dy, A.y + s * dx + c * dy
				local r = p.r
				b.r = {
					c * r[1] - s * r[4], c * r[2] - s * r[5], c * r[3] - s * r[6],
					s * r[1] + c * r[4], s * r[2] + c * r[5], s * r[3] + c * r[6],
					r[7], r[8], r[9],
				}
			else
				local sx, sy = Park.gondolaShift(p.ride, theta)
				b.cx, b.cy = p.x + sx, p.y + sy
			end
			return b
		end
		local function into(b, x, y, z)
			local dx, dy, dz = x - b.cx, y - b.cy, z - b.cz
			local r = b.r
			return r[1] * dx + r[4] * dy + r[7] * dz, r[2] * dx + r[5] * dy + r[8] * dz, r[3] * dx + r[6] * dy + r[9] * dz
		end
		local TOL = 0.05
		local function inBox(b, x, y, z)
			local lx, ly, lz = into(b, x, y, z)
			return math.abs(lx) < b.hx - TOL and math.abs(ly) < b.hy - TOL and math.abs(lz) < b.hz - TOL
		end
		-- Points over a box (corners, edges and faces every stud or so, and its middle).
		local function points(b)
			local out = {}
			local nx, ny, nz = math.max(1, math.ceil(b.hx)), math.max(1, math.ceil(b.hy)), math.max(1, math.ceil(b.hz))
			local r = b.r
			for i = -nx, nx do
				for j = -ny, ny do
					for k = -nz, nz do
						if math.abs(i) == nx or math.abs(j) == ny or math.abs(k) == nz or (i == 0 and j == 0 and k == 0) then
							local lx, ly, lz = b.hx * i / nx, b.hy * j / ny, b.hz * k / nz
							table.insert(out, { b.cx + r[1] * lx + r[2] * ly + r[3] * lz, b.cy + r[4] * lx + r[5] * ly + r[6] * lz, b.cz + r[7] * lx + r[8] * ly + r[9] * lz })
						end
					end
				end
			end
			return out
		end
		local function reach(b)
			return math.sqrt(b.hx * b.hx + b.hy * b.hy + b.hz * b.hz)
		end
		local function touches(a, b)
			local d = math.sqrt((a.cx - b.cx) ^ 2 + (a.cy - b.cy) ^ 2 + (a.cz - b.cz) ^ 2)
			if d > reach(a) + reach(b) then
				return false
			end
			for _, q in points(a) do
				if inBox(b, q[1], q[2], q[3]) then
					return true
				end
			end
			for _, q in points(b) do
				if inBox(a, q[1], q[2], q[3]) then
					return true
				end
			end
			return false
		end
		-- What turns, and what stays (near the wheel, as shown once it turns: the short gangway).
		local wheelParts, cabins, still = {}, {}, {}
		for _, p in pieces do
			if p.turn == "wheel" then
				table.insert(wheelParts, p)
			elseif p.ride ~= nil then
				table.insert(cabins, p)
			elseif p.tag ~= "gangFar" and math.abs(p.x - A.x) < 62 and math.abs(p.z - A.z) < 16 and p.y > C.y - 1 then
				table.insert(still, box(p))
			end
		end
		assert(#wheelParts > 200 and #cabins > 150, `{#wheelParts} wheel parts, {#cabins} gondola parts`)
		local STEPS = 96
		for step = 1, STEPS do
			local theta = step / STEPS * math.pi * 2
			local turned, hung = {}, {}
			for _, p in wheelParts do
				table.insert(turned, moved(p, theta))
			end
			for _, p in cabins do
				table.insert(hung, moved(p, theta))
			end
			for _, m in turned do
				for _, b in still do
					-- (The hub drums and the axle it turns on are its own.)
					if b.p.n ~= "HubDrum" and b.p.n ~= "Axle" and touches(m, b) then
						error(`turned {math.floor(math.deg(theta))} deg, the wheel's {m.p.n} hits the {b.p.n} at {where(b.cx, b.cz)} y {math.floor(b.cy - C.y)}`)
					end
				end
			end
			for _, m in hung do
				for _, b in still do
					if touches(m, b) then
						error(`turned {math.floor(math.deg(theta))} deg, gondola {m.p.ride}'s {m.p.n} hits the {b.p.n} at {where(b.cx, b.cz)} y {math.floor(b.cy - C.y)}`)
					end
				end
				for _, w in turned do
					-- (Its hanger meets its own pivot: that's what it hangs from.)
					local own = (m.p.n == "Hanger" or m.p.n == "CabinRoofCap") and w.p.n == "Pivot"
					if not own and touches(m, w) then
						error(`turned {math.floor(math.deg(theta))} deg, gondola {m.p.ride}'s {m.p.n} hits the wheel's {w.p.n}`)
					end
				end
			end
		end
	end)
	test("theme park climbs: a fall puts you back standing on the start or the checkpoint", function()
		-- (client/ThemePark puts the root 3 over the spot: feet on a solid top, no wall in the body,
		-- still on the climb, and counting as the same checkpoint so the next fall comes back too.)
		load(true)
		local spots = {
			{ "coaster", 0, Park.COASTER_START },
			{ "coaster", 1, Park.COASTER_CHECK },
			{ "wheel", 0, Park.WHEEL_START },
			{ "wheel", 1, Park.WHEEL_CHECKS[1] },
			{ "wheel", 2, Park.WHEEL_CHECKS[2] },
		}
		for _, sp in spots do
			local which, k, to = sp[1], sp[2], sp[3]
			local back = Park.backTo(which, k)
			assert(back == to, `{which} {k}: backTo`)
			local g = ground(to.x, to.z, to.y + 1, to.y - 3)
			assert(g and math.abs(g - to.y) < 0.6, `{which} {k}: no floor under the way back (ground {g}, feet {to.y})`)
			local w = wall(to.x, g, to.z)
			assert(not w, `{which} {k}: comes back inside {w and w.name}`)
			if k > 0 then
				assert(Park.climbAt(to.x, to.z) == which, `{which} {k}: the way back isn't on the climb`)
				assert(Park.checkpoint(which, to.x, g, to.z) == k, `{which} {k}: standing there counts as checkpoint {Park.checkpoint(which, to.x, g, to.z)}`)
			end
		end
	end)
end
