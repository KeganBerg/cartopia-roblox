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
	-- (chapter: the final chapter's pieces too, the carving's seal open.)
	local function load(openWall, chapter)
		table.clear(solids)
		local lists = { Cave.pieces() }
		if chapter then
			table.insert(lists, Cave.chapter())
		end
		for _, list in lists do
			for _, p in list do
				if p.solid and not (openWall and p.tag == "wall") and not (chapter and p.tag == "seal") then
					local r = p.r
					table.insert(solids, { p = p, cx = p.x, cy = p.y, cz = p.z, r = r, hx = p.w / 2, hy = p.h / 2, hz = p.d / 2 })
				end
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

	test("ice cave run: every keepsake can be walked to and stood by", function()
		load(true, true)
		local h, f, e, l = R.hall, R.falls, R.echo, R.lake
		local K = {}
		for _, k in Cave.KEEPS do
			K[k.id] = k
		end
		-- Lying on a floor, nothing solid through it (Juno's axe is in the stairs' side: stood by from them).
		for _, k in Cave.KEEPS do
			if k.id ~= "juno" then
				local g = ground(k.x, k.z, k.y + 3, k.y - 3)
				assert(g and math.abs(g - k.y) < 0.8, `{k.id} lies at {k.y - O.y}, the floor at {g and g - O.y}`)
				assert(not wall(k.x, k.y, k.z), `{k.id} is inside something`)
			end
		end
		local function to(k, feet)
			near(feet, k, k.id)
		end
		local m = K.marta
		to(m, route("hall to marta", O.y, { W(h.x, h.z), Cave.CURTAIN_GAP.out, Cave.CURTAIN_GAP.inn, { x = m.x, z = m.z } }))
		local a = K.ames
		to(a, route("falls to ames", O.y, { W(f.x - 10, f.z + 10), { x = a.x, z = a.z } }))
		local backZ = f.z - f.rz + 8
		local su = K.sully
		to(su, route("up the falls stairs to sully", O.y, { W(f.x - 20, backZ + 36), W(f.x - 20, backZ + 6.6), W(f.x - 12, backZ + 3), { x = su.x, z = su.z } }))
		local ho = K.holt
		to(ho, route("lake to holt", O.y, { W(l.x, l.z), { x = ho.x, z = ho.z } }))
		-- Juno's axe: from the Echo stairs, within reach (server/IceKeep: KEEP_NEAR + 4 across, 12 up).
		local j = K.juno
		local feet = route("echo stairs to juno", O.y, { W(e.x - 16, e.z - 4), W(e.x + 0.5, e.z - 4) })
		local dx, dz = O.x + e.x + 0.5 - j.x, O.z + e.z - 4 - j.z
		assert(math.sqrt(dx * dx + dz * dz) < Cave.KEEP_NEAR and math.abs(feet + 3 - j.y) < 12, "juno's axe is out of reach")
		-- Pip's goggles: on the Abyss's finish (its jumps are checked above).
		local p, fin = K.pip, Cave.HOPS[#Cave.HOPS]
		assert(math.abs(p.y - fin.y) < 0.01 and math.abs(p.x - fin.x) < fin.w / 2 and math.abs(p.z - fin.z) < fin.d / 2)
	end)

	test("ice cave run: the carving seals the Deep Freeze until it opens; then through to its start", function()
		local v = R.vault
		local c = Cave.CARVING
		local st = Cave.FREEZE_START
		load(true, false)
		local ok = pcall(route, "seal shut", O.y, { { x = c.x, z = c.z }, W(v.x + 40, v.z) })
		assert(not ok, "the seal doesn't block the way on")
		load(true, true)
		jumps = 0
		-- (From where the tunnel from the lake comes in, round the plinth.)
		local l = R.lake
		local ang = math.atan2(v.z - l.z, v.x - l.x) + math.pi
		local door = W(v.x + (v.rx - 12) * math.cos(ang), v.z + (v.rz - 12) * math.sin(ang))
		local feet = route("vault through the tunnel to the start", O.y, { door, W(v.x - 6, v.z + 16), W(v.x + 20, v.z + 12), { x = c.x, z = c.z }, { x = st.x, z = st.z } })
		near(feet, { y = st.y - 3 }, "the deep freeze's start")
		assert(jumps == 0, `{jumps} steps on the way need a jump`)
		-- And back from the top: where the tunnel down puts you is on the vault's floor.
		local b = Cave.FREEZE_BACK
		local g = ground(b.x, b.z, b.y + 2, b.y - 8)
		assert(g and b.y - g < 4, "the way down lands on nothing")
	end)

	test("ice cave run: every jump in the Deep Freeze clears at a walk, landing on the next top, nothing in the way", function()
		load(true, true)
		local hops = Cave.FREEZE_HOPS
		local function reach(hp)
			if hp.kind == "beam" then
				return hp.d / 2
			end
			return math.min(hp.w, hp.d) / 2
		end
		for i = 2, #hops do
			local a, b = hops[i - 1], hops[i]
			local rise = b.y - a.y
			assert(rise <= JUMP_UP - 2.5, `hop {i}: {rise} up`)
			local t = (JUMP_V + math.sqrt(JUMP_V * JUMP_V - 2 * GRAV * math.max(0, rise))) / GRAV
			local carry = WALK * t
			local gap = math.sqrt((b.x - a.x) ^ 2 + (b.z - a.z) ^ 2) - reach(a) - reach(b)
			assert(gap + 2.5 <= carry - 0.5, `hop {i - 1} to {i}: a {gap} gap, a walk carries {carry}`)
			assert(gap >= 2, `hop {i - 1} to {i}: only {gap} apart`)
			-- (The summit's middle holds the Glacier in its ice: its top is checked where you land.)
			local lx, lz = b.x, b.z
			if b.kind == "summit" then
				local l = math.sqrt((a.x - b.x) ^ 2 + (a.z - b.z) ^ 2)
				lx, lz = b.x + (a.x - b.x) / l * (reach(b) - 1.5), b.z + (a.z - b.z) / l * (reach(b) - 1.5)
			end
			local g = ground(lx, lz, b.y + 3, b.y - 3)
			assert(g and math.abs(g - b.y) < 0.6, `hop {i}: its top is at {g}, not {b.y}`)
			-- Room to stand: nothing solid at head height over its middle, or on the line between.
			for k = 0, 4 do
				local x, z = a.x + (lx - a.x) * k / 4, a.z + (lz - a.z) * k / 4
				local w = wall(x, math.max(a.y, b.y) + 0.5, z)
				assert(not w, `hop {i - 1} to {i}: {w and w.n} in the way`)
			end
		end
		for _, s in { Cave.FREEZE_START, Cave.FREEZE_CHECKS[1], Cave.FREEZE_CHECKS[2] } do
			local g = ground(s.x, s.z, s.y + 2, s.y - 8)
			assert(g and s.y - g < 4, "a place you come back to has no floor")
		end
		-- On the summit: from where you land to the chest, the top's step and the way down.
		local top = hops[#hops]
		local prev = hops[#hops - 1]
		local l = math.sqrt((prev.x - top.x) ^ 2 + (prev.z - top.z) ^ 2)
		local land = { x = top.x + (prev.x - top.x) / l * 7.5, z = top.z + (prev.z - top.z) / l * 7.5 }
		jumps = 0
		local feet = route("onto the summit", top.y, { land, { x = Cave.FREEZE_SUMMIT.x, z = Cave.FREEZE_SUMMIT.z } })
		near(feet, Cave.FREEZE_SUMMIT, "the summit's step")
		-- (To a couple of studs in front of the way down: it's cut into the wall.)
		local d0 = Cave.FREEZE_DOOR
		local cx, cz = Cave.ORIGIN.x + Cave.FREEZE.x, Cave.ORIGIN.z + Cave.FREEZE.z
		local dl = math.sqrt((d0.x - cx) ^ 2 + (d0.z - cz) ^ 2)
		-- (Round the Glacier's block of ice: out past its near end.)
		local c, sn = math.cos(top.yaw), math.sin(top.yaw)
		local function at(out, along)
			return { x = top.x + c * out + sn * along, z = top.z - sn * out + c * along }
		end
		feet = route("summit to the way down", feet, { { x = Cave.FREEZE_SUMMIT.x, z = Cave.FREEZE_SUMMIT.z }, at(-6, -8), at(2, -8.5), { x = d0.x - (d0.x - cx) / dl * 2.5, z = d0.z - (d0.z - cz) / dl * 2.5 } })
		assert(jumps == 0, `{jumps} steps on the summit need a jump`)
		assert(math.abs(feet - top.y) < 0.6, "the summit isn't flat to the way down")
		local d = Cave.FREEZE_DOOR
		local dx, dz = d.x - Cave.FREEZE_SUMMIT.x, d.z - Cave.FREEZE_SUMMIT.z
		assert(math.sqrt(dx * dx + dz * dz) < 24, "the way down is far from where you stand")
	end)
end
