--!nocheck
-- A full run through Frostfall Cavern, on the cave's own solid pieces (shared/IceCave), walked the
-- way an avatar can: from where you arrive, to every crystal, the pedestals, through the broken ice
-- wall to the chest, and across the Abyss's jumps. Every step needs ground under it no more than a
-- jump's height up (about 6.4 studs: JumpPower 50, gravity 196.2), no wall in the way, and every
-- gap in the Abyss must clear at a walk (16 studs a second), with room to spare.

local Cave = require("../src/shared/IceCave")

local JUMP_V, GRAV, WALK = 50, 196.2, 16
local JUMP_UP = JUMP_V * JUMP_V / (2 * GRAV) - 0.4 -- how high a step you can jump onto
local STEP_UP = 1.2 -- what you walk up without jumping

return function(test)
	local O = Cave.ORIGIN
	local R = Cave.ROOMS
	local function W(lx, lz)
		return { x = O.x + lx, z = O.z + lz }
	end
	local function edge(r, a, inset)
		return W(r.x + (r.rx - inset) * math.cos(a), r.z + (r.rz - inset) * math.sin(a))
	end
	-- The solid pieces, as boxes (balls and cylinders boxed: a little stricter than the game).
	local solids = {}
	local function load(openWall)
		table.clear(solids)
		for _, p in Cave.pieces() do
			if p.solid and not (openWall and p.tag == "wall") then
				local r = p.r
				table.insert(solids, { p = p, cx = p.x, cy = p.y, cz = p.z, r = r, hx = p.w / 2, hy = p.h / 2, hz = p.d / 2 })
			end
		end
	end
	-- Into a box's own frame (its rotation's columns are its axes).
	local function into(b, x, y, z)
		local dx, dy, dz = x - b.cx, y - b.cy, z - b.cz
		local r = b.r
		return r[1] * dx + r[4] * dy + r[7] * dz, r[2] * dx + r[5] * dy + r[8] * dz, r[3] * dx + r[6] * dy + r[9] * dz
	end
	local function inside(b, x, y, z)
		local lx, ly, lz = into(b, x, y, z)
		return math.abs(lx) < b.hx and math.abs(ly) < b.hy and math.abs(lz) < b.hz
	end
	-- The highest solid top under (x, z) between y0 (above) and y1 (below), by a ray straight down.
	local function ground(x, z, y0, y1)
		local best = nil
		for _, b in solids do
			-- (Cheap reject: far off in plan.)
			local reach = math.max(b.hx, b.hy, b.hz) * 1.8
			if math.abs(x - b.cx) > reach or math.abs(z - b.cz) > reach then
				continue
			end
			-- Ray (x, y0, z) + t * (0, -1, 0) against the box: slab test in its frame.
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
				local top = y0 - tmin
				if not best or top > best then
					best = top
				end
			end
		end
		return best
	end
	-- Stuck inside something solid at (x, feet .. feet + 5, z)?
	local function wall(x, feet, z)
		for _, y in { feet + 2.5, feet + 4.5 } do
			for _, b in solids do
				if math.abs(x - b.cx) < 60 and math.abs(z - b.cz) < 60 and inside(b, x, y, z) then
					return b.p
				end
			end
		end
		return nil
	end

	-- Walks from a to b (each { x, z }), feet at y: returns the feet's height at b, or fails saying
	-- where and why.
	local jumps = 0
	local function walk(name, a, feet, b)
		local dx, dz = b.x - a.x, b.z - a.z
		local n = math.max(1, math.ceil(math.sqrt(dx * dx + dz * dz)))
		for i = 1, n do
			local x, z = a.x + dx * i / n, a.z + dz * i / n
			local g = ground(x, z, feet + JUMP_UP, feet - 40)
			if not g then
				error(`{name}: a hole at {math.floor(x - O.x)},{math.floor(z - O.z)} (cave frame), feet {feet - O.y}`, 0)
			end
			if g - feet > STEP_UP then
				jumps += 1
				print(`  needs a jump: {name} at {math.floor(x - O.x)},{math.floor(z - O.z)}, up {g - feet}`)
			end
			local w = wall(x, g, z)
			if w then
				error(`{name}: {w.n} in the way at {math.floor(x - O.x)},{math.floor(z - O.z)} (cave frame)`, 0)
			end
			feet = g
		end
		return feet
	end
	local function route(name, feet, points)
		for i = 2, #points do
			feet = walk(`{name} leg {i - 1}`, points[i - 1], feet, points[i])
		end
		return feet
	end
	local function near(feet, spot, what)
		assert(math.abs(feet - spot.y) < 6, `{what}: feet at {feet - O.y}, the spot at {spot.y - O.y}`)
	end

	test("ice cave run: from the Hall to every crystal, the pedestals, the vault's chest", function()
		load(false)
		local h, g, f, e, l, v = R.hall, R.gallery, R.falls, R.echo, R.lake, R.vault
		local a = Cave.ARRIVE
		local start = { x = a.x, z = a.z }
		local floor = O.y
		-- 1. Cyan: behind the icicle curtain in the Hall's west alcove.
		local c = Cave.CRYSTALS.c
		local feet = route("hall to cyan", floor, { start, W(h.x, h.z), Cave.CURTAIN_GAP.out, Cave.CURTAIN_GAP.inn, { x = c.x, z = c.z } })
		near(feet, c, "cyan")
		-- 2. Through to the Gallery, over the bridge.
		local function tunnel(ra, rb)
			local ang = math.atan2(rb.z - ra.z, rb.x - ra.x)
			return edge(ra, ang, 12), edge(rb, ang + math.pi, 12)
		end
		local hg1, hg2 = tunnel(h, g)
		local bridgeN, bridgeS = W(g.x + 4, g.z - 2 + 14), W(g.x + 4, g.z - 2 - 14)
		feet = route("cyan to the gallery bridge", feet, { { x = c.x, z = c.z }, Cave.CURTAIN_GAP.inn, Cave.CURTAIN_GAP.out, W(h.x, h.z), hg1, hg2, bridgeN, bridgeS })
		-- 3. Pink: up the stairs behind the frozen falls.
		local gf1, gf2 = tunnel(g, f)
		local p = Cave.CRYSTALS.p
		local backZ = f.z - f.rz + 8
		feet = route("bridge to the falls stairs", feet, { bridgeS, gf1, gf2, W(f.x - 20, backZ + 36) })
		feet = route("up the falls stairs to pink", feet, { W(f.x - 20, backZ + 36), W(f.x - 20, backZ + 6.6), W(f.x - 12, backZ + 3), { x = p.x, z = p.z } })
		near(feet, p, "pink")
		feet = route("back down from pink", feet, { { x = p.x, z = p.z }, W(f.x - 12, backZ + 3), W(f.x - 20, backZ + 6.6), W(f.x - 20, backZ + 36), W(f.x - 10, f.z + 10) })
		-- 4. Gold: the Echo Tunnels' stairs, along the top, down the slide into the nook.
		local ge1, ge2 = tunnel(g, e)
		local gold = Cave.CRYSTALS.g
		feet = route("falls to the echo stairs", feet, { W(f.x - 10, f.z + 10), gf2, gf1, bridgeS, bridgeN, bridgeS, ge1, ge2, W(e.x - 16, e.z - 4) })
		feet = route("echo stairs, slide, gold", feet, { W(e.x - 16, e.z - 4), W(e.x + 9, e.z - 4), W(e.x + 10, e.z), W(e.x + 10, e.z + 15), { x = gold.x, z = gold.z } })
		near(feet, gold, "gold")
		-- 5. To the Abyss (its jumps are checked below), then back to the lake.
		local ev1, ev2 = tunnel(e, R.void)
		local s = Cave.VOID_START
		feet = route("gold to the abyss", feet, { { x = gold.x, z = gold.z }, ev1, ev2, { x = s.x, z = s.z } })
		near(feet, s, "the abyss's start")
		local el1, el2 = tunnel(e, l)
		feet = route("abyss to the lake", feet, { { x = s.x, z = s.z }, ev2, ev1, W(e.x + 24, e.z), el1, el2 })
		-- 6. Round the pedestals.
		for _, id in Cave.ORDER do
			local q = Cave.PEDESTALS[id]
			feet = route(`to the {id} pedestal`, feet, { el2, W(l.x, l.z), { x = q.x, z = q.z + (if q.z > O.z + l.z then -6 else 6) } })
			feet = route(`back from {id}`, feet, { { x = q.x, z = q.z + (if q.z > O.z + l.z then -6 else 6) }, W(l.x, l.z), el2 })
		end
		-- 7. The wall's up: it blocks the vault. Broken: through to the chest.
		local lv1, lv2 = tunnel(l, v)
		local chest = Cave.CHEST
		local ok = pcall(route, "wall up", feet, { W(l.x, l.z), lv1, lv2 })
		assert(not ok, "the ice wall doesn't block the vault")
		jumps = 0 -- (that try climbed at the wall: it doesn't count)
		load(true)
		feet = route("through the broken wall to the chest", feet, { W(l.x, l.z), lv1, lv2, W(v.x - 14, v.z) })
		-- (The quest counts the chest from 16 studs away across the floor.)
		assert(math.sqrt((O.x + v.x - 14 - chest.x) ^ 2 + (O.z + v.z - chest.z) ^ 2) < 14)
		near(feet, chest, "the chest")
		-- And back out to where you leave.
		load(false)
		local x = Cave.EXIT
		assert(jumps == 0, `{jumps} steps on the way need a jump`)
		route("cyan back to the way out", O.y, { { x = c.x, z = c.z }, Cave.CURTAIN_GAP.inn, Cave.CURTAIN_GAP.out, W(h.x, h.z), { x = x.x, z = x.z } })
	end)

	test("ice cave run: every jump in the Abyss clears at a walk, landing on the next hop", function()
		load(false)
		local hops = Cave.HOPS
		local function reach(hp)
			if hp.kind == "pillar" then
				return hp.w / 2
			elseif hp.kind == "beam" then
				return hp.d / 2
			end
			return math.min(hp.w, hp.d) / 2
		end
		for i = 2, #hops do
			local a, b = hops[i - 1], hops[i]
			local rise = b.y - a.y
			assert(rise <= 1.5, `hop {i}: {rise} up`)
			-- Time in the air to come down on the next top, and how far a walk carries you then.
			local t = (JUMP_V + math.sqrt(JUMP_V * JUMP_V - 2 * GRAV * math.max(0, rise))) / GRAV
			local carry = WALK * t
			local gap = math.sqrt((b.x - a.x) ^ 2 + (b.z - a.z) ^ 2) - reach(a) - reach(b)
			-- Take off a stud in from the edge, land a stud and a half in: still under a walk's carry.
			assert(gap + 2.5 <= carry - 0.5, `hop {i - 1} to {i}: a {gap} gap, a walk carries {carry}`)
			assert(gap >= 2, `hop {i - 1} to {i}: only {gap} apart`)
			-- Each hop's top really is solid where the run says.
			local g = ground(b.x, b.z, b.y + 3, b.y - 3)
			assert(g and math.abs(g - b.y) < 0.6, `hop {i}: its top is at {g}, not {b.y}`)
		end
		-- The checkpoint and the start are solid to stand on; the crystal is on the finish.
		for _, s in { Cave.VOID_START, Cave.CHECKPOINT, Cave.CHASM_BACK } do
			local g = ground(s.x, s.z, s.y + 2, s.y - 8)
			assert(g and s.y - g < 4, "a place you come back to has no floor")
		end
		local v, f = Cave.CRYSTALS.v, hops[#hops]
		assert(math.abs(v.y - f.y) < 0.01)
	end)
end
