--!nocheck
-- A full climb of the Skyframe (shared/Skyframe) on its own solid pieces, the way an avatar can:
-- in through the loose panel, the site office (the key), up the roof ladder and over the board
-- bridge, up the scaffold, the eight floors inside, the hoist, the steel, the crane to the cab.
-- Every walked step needs ground under it no more than a step up (a jump's height where it says
-- jump: about 6.4 studs, JumpPower 50, gravity 196.2), nothing solid in the way of your body,
-- every gap jumped must clear at a walk (16 studs a second) with room to spare, every ladder must
-- have room to climb and somewhere to step off at the top, and every ride must start and end on
-- something solid.

local Sky = require("../src/shared/Skyframe")

local JUMP_V, GRAV, WALK = 50, 196.2, 16
local JUMP_UP = JUMP_V * JUMP_V / (2 * GRAV) - 0.4 -- how high a step you can jump onto (~5.97)
local STEP_UP = 1.2 -- what you walk up without jumping
local DROP_OK = 3.6 -- what you step down without it being a fall

return function(test)
	local solids = {}
	local function add(p)
		local r = p.r
		table.insert(solids, { p = p, cx = p.x, cy = p.y, cz = p.z, r = r, hx = p.w / 2, hy = p.h / 2, hz = p.d / 2, truss = p.s == "Truss" })
	end
	-- t: the moment the movers are drawn at (their pieces moved like the client does).
	local function load(t)
		table.clear(solids)
		for _, p in Sky.pieces() do
			if p.solid then
				add(p)
			end
		end
		for _, m in Sky.MOVERS do
			local a, y, l = Sky.moverAt(m, t[m.id] or 0)
			local dx, dz = Sky.toWorld(a, l)
			local sx, sz = Sky.toWorld(m.a0, m.l0)
			for _, p in Sky.moverPieces(m) do
				if p.solid and p.tag ~= "gate:hoist" then
					local q = table.clone(p)
					q.x, q.y, q.z = p.x + dx - sx, p.y + y - m.y0, p.z + dz - sz
					add(q)
				end
			end
		end
	end
	local function into(b, x, y, z)
		local dx, dy, dz = x - b.cx, y - b.cy, z - b.cz
		local r = b.r
		return r[1] * dx + r[4] * dy + r[7] * dz, r[2] * dx + r[5] * dy + r[8] * dz, r[3] * dx + r[6] * dy + r[9] * dz
	end
	local function inside(b, x, y, z, pad)
		local lx, ly, lz = into(b, x, y, z)
		local p = pad or 0
		return math.abs(lx) < b.hx + p and math.abs(ly) < b.hy and math.abs(lz) < b.hz + p
	end
	-- The highest solid top under (x, z) between y0 (above) and y1 (below): a ray straight down.
	local function ground(x, z, y0, y1)
		local best = nil
		for _, b in solids do
			if b.truss then
				continue
			end
			local reach = math.max(b.hx, b.hy, b.hz) * 1.8
			if math.abs(x - b.cx) > reach or math.abs(z - b.cz) > reach then
				continue
			end
			local ox, oy, oz = into(b, x, y0, z)
			local r = b.r
			local dx, dy, dz = -r[4], -r[5], -r[6]
			local tmin, tmax = 0, y0 - y1
			local ok = true
			-- (A little grace at the edges: a seam or a 0.1 slot round a lift is no hole to a pair of feet.)
			for _, s in { { ox, dx, b.hx + 0.06 }, { oy, dy, b.hy }, { oz, dz, b.hz + 0.06 } } do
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
	-- Something solid where your body would be at (x, feet, z)? (Your middle and a body's width.)
	local function wall(x, feet, z)
		for _, y in { feet + 1.6, feet + 3.2, feet + 4.6 } do
			for _, b in solids do
				if math.abs(x - b.cx) < b.hx + b.hz + 60 and math.abs(z - b.cz) < b.hx + b.hz + 60 and inside(b, x, y, z, 0.6) then
					return b.p
				end
			end
		end
		return nil
	end
	local function W(a, l)
		local x, z = Sky.toWorld(a, l)
		return { x = x, z = z, a = a, l = l }
	end

	local jumps = 0
	local where = W(0, 0)
	local feet = Sky.G
	-- Walk in a straight line to (a, l). jump: steps up to a jump's height are allowed (counted).
	local function walk(name, a, l, jumpOK)
		local b = W(a, l)
		local dx, dz = b.x - where.x, b.z - where.z
		local n = math.max(1, math.ceil(math.sqrt(dx * dx + dz * dz) * 2))
		for i = 1, n do
			local x, z = where.x + dx * i / n, where.z + dz * i / n
			local g = ground(x, z, feet + (if jumpOK then JUMP_UP else STEP_UP), feet - 40)
			local sa, sl = Sky.toSite(x, z)
			local at = `({math.floor(sa * 10) / 10}, {math.floor(sl * 10) / 10}) feet {math.floor(feet * 10) / 10}`
			if not g then
				error(`{name}: a hole at {at}`, 0)
			end
			if feet - g > DROP_OK then
				error(`{name}: falls {feet - g} at {at}`, 0)
			end
			if g - feet > STEP_UP then
				jumps += 1
			end
			local w = wall(x, g, z)
			if w then
				error(`{name}: {w.n} in the way at {at}`, 0)
			end
			feet = g
		end
		where = b
	end
	-- Jump from where you stand to (a, l): the gap must clear at a walk; you land on what's there.
	local function hop(name, a, l)
		local b = W(a, l)
		local g = ground(b.x, b.z, feet + JUMP_UP, feet - 20)
		assert(g, `{name}: nothing to land on at ({a}, {l})`)
		local rise = g - feet
		assert(rise <= JUMP_UP, `{name}: {rise} up`)
		-- The flat gap: from the last ground under you (walking toward b) to the first ground there.
		local dx, dz = b.x - where.x, b.z - where.z
		local len = math.sqrt(dx * dx + dz * dz)
		local n = math.max(1, math.ceil(len * 4))
		local gapStart, gapEnd = nil, nil
		for i = 1, n do
			local x, z = where.x + dx * i / n, where.z + dz * i / n
			local q = ground(x, z, math.max(feet, g) + 0.2, math.min(feet, g) - 1.5)
			local s = len * i / n
			if not q then
				gapStart = gapStart or s
				gapEnd = nil
			elseif gapStart and not gapEnd then
				gapEnd = s
			end
		end
		local gap = if gapStart then (gapEnd or len) - gapStart else 0
		local t = (JUMP_V + math.sqrt(math.max(0, JUMP_V * JUMP_V - 2 * GRAV * math.max(0, rise)))) / GRAV
		local carry = WALK * t
		assert(gap + 2.5 <= carry - 0.5, `{name}: a {gap} gap {rise} up; a walk carries {carry}`)
		jumps += 1
		where, feet = b, g
		local w = wall(b.x, g, b.z)
		assert(not w, `{name}: {w and w.n} where you land`)
	end
	-- Climb a ladder: the one whose truss is nearest; you stand on its face side, step off behind.
	local function climb(name)
		local best, bd = nil, math.huge
		for _, L in Sky.LADDERS do
			local p = W(L.a + L.fa * 2, L.l + L.fl * 2)
			local d = (p.x - where.x) ^ 2 + (p.z - where.z) ^ 2
			if d < bd and math.abs(L.y0 - feet) < 2 then
				best, bd = L, d
			end
		end
		assert(best and bd < 3 * 3, `{name}: no ladder's foot here`)
		local L = best
		-- On the way up, the body (in front of the truss) never meets anything solid.
		local front = W(L.a + L.fa * 2, L.l + L.fl * 2)
		local y = L.y0
		while y < L.y1 - 5 do
			local w = wall(front.x, y, front.z)
			assert(not w, `{name}: {w and w.n} in the way {y - L.y0} up the ladder`)
			y += 1
		end
		-- At the top: ground to step onto behind the truss, level with its top.
		local back = if L.exit then W(L.exit[1], L.exit[2]) else W(L.a - L.fa * 2.2, L.l - L.fl * 2.2)
		local g = ground(back.x, back.z, L.y1 + 1.5, L.y1 - 1.5)
		assert(g, `{name}: nothing to step off onto at the top`)
		where, feet = back, g
		assert(not wall(back.x, g, back.z), `{name}: no room at the top`)
	end
	-- Ride a mover: you're on its deck at the start; you're carried to the end.
	local function ride(name, id, t0, t1)
		local m = Sky.mover(id)
		local a0, y0, l0 = Sky.moverAt(m, t0)
		local a1, y1, l1 = Sky.moverAt(m, t1)
		load({ [id] = t0 })
		local g = ground(where.x, where.z, feet + 1.5, feet - 1.5)
		assert(g and math.abs(g - y0) < 0.6, `{name}: not on its deck (feet {feet}, deck {y0})`)
		local sa, sl = Sky.toSite(where.x, where.z)
		load({ [id] = t1 })
		where = W(sa + a1 - a0, sl + l1 - l0)
		feet = y1
		local g2 = ground(where.x, where.z, feet + 1.5, feet - 1.5)
		assert(g2 and math.abs(g2 - y1) < 0.6, `{name}: not on its deck at the end`)
		assert(not wall(where.x, feet, where.z), `{name}: something solid where you ride`)
	end
	local function at(k)
		local c = Sky.CHECKS[k]
		local d = math.sqrt((where.x - c.x) ^ 2 + (where.z - c.z) ^ 2)
		assert(d < Sky.REACH and math.abs(feet + 3.2 - c.y) < 3, `not at checkpoint {k} ({c.name}): {d} away, feet {feet}, it {c.y - 3.2}`)
	end

	-- The movers' times: m.wait + m.travel is the far end (it's waiting there).
	local function endT(id)
		local m = Sky.mover(id)
		return m.wait + m.travel + 0.1
	end
	local function startT()
		return 0.1
	end

	test("skyframe run: in through the hoarding, the office, the scaffold, floors 4 to 12", function()
		load({})
		jumps = 0
		-- In through the loose panel (from the sidewalk side) to the yard's checkpoint.
		where, feet = W(-Sky.FENCE + 1.5, Sky.GAP.l), Sky.G
		walk("through the gap", Sky.GAP.a + 6, Sky.GAP.l)
		walk("to the checkpoint", Sky.CHECKS[1].a, Sky.CHECKS[1].l)
		at(1)
		-- The office: round to the stair's foot, up, through the door to the desk.
		local C = Sky.CAB
		walk("yard round the cabins", -100, -40)
		walk("past the cabins' end", -90, -80)
		walk("behind the cabins", -40, -80)
		walk("into the alley", -40, C.l1 + 2.5)
		walk("to the stair's foot", C.a1 + 1, C.l1 + 2)
		walk("up the stair", C.a0 + 17.5, C.l1 + 2)
		walk("to the landing", C.a0 + 5.75, C.l1 + 2)
		walk("in the door", C.a0 + 5.75, C.l1 - 2)
		walk("to the desk", Sky.DESK.a, Sky.DESK.l + 2.6)
		local d = Sky.DESK
		assert(math.sqrt((where.a - d.a) ^ 2 + (where.l - d.l) ^ 2) < Sky.REACH)
		-- Back out and down, round to the roof ladder.
		walk("to the door", C.a0 + 5.75, Sky.DESK.l + 2.6)
		walk("out the door", C.a0 + 5.75, C.l1 + 2)
		walk("down the stair", C.a1 - 1, C.l1 + 2)
		walk("to the ground", C.a1 + 5, C.l1 + 2)
		walk("to the roof ladder", C.a1 + 5, C.l0 + 3)
		walk("at the roof ladder", C.a1 + 3, C.l0 + 3)
		climb("the roof ladder")
		-- Over the roof to the bridge, down onto lift 2.
		walk("across the roof", -54, C.l1 - 1)
		walk("down the bridge", -54, Sky.SCAF.l0 + 3)
		walk("onto lift 2", -54, Sky.SCAF.l1 - 1.5)
		-- Lift 2 -> 3: the ladder at +52.
		walk("along lift 2", 52, -52)
		climb("lift 2 ladder")
		-- Lift 3 -> 4: the brick stack at the -a end, then up onto lift 4.
		walk("off the hatch", 46, -56.5)
		walk("along lift 3", -45, -53.5)
		hop("onto the bricks", -53, -53.5)
		hop("up to lift 4", -46.5, -53.5)
		-- Lift 4 -> 5: the ladder at +52.
		walk("along lift 4", 52, -52)
		climb("lift 4 ladder")
		-- Lift 5: the missing board (a -5..0), then the ladder at -52.
		walk("off the hatch", 46, -56.5)
		walk("along lift 5", 1, -53.5)
		hop("over the missing board", -6.5, -53.5)
		walk("on along lift 5", -52, -52)
		climb("lift 5 ladder")
		-- Lift 6: the missing board (18..22.5), the cement bags at the +a end, up to lift 7.
		walk("off the hatch", -46, -56.5)
		walk("along lift 6", 16.5, -53.5)
		hop("over the gap", 24, -53.5)
		walk("on along lift 6", 47, -53.5)
		hop("onto the bags", 52, -53.5)
		hop("up to lift 7", 47.5, -53.5)
		-- Lift 7 -> 8: the ladder at -52.
		walk("along lift 7", -52, -52)
		climb("lift 7 ladder")
		-- Lift 8: along to the board into Floor 4.
		walk("off the hatch", -46, -56.5)
		walk("along lift 8", -40, -53.5)
		walk("onto Floor 4", -40, -46)
		walk("to the checkpoint", Sky.CHECKS[2].a, Sky.CHECKS[2].l)
		at(2)
		-- F4: east along the planks over the unpoured bay to the ladder at (40, -36).
		walk("F4 to the planks", -9, -40)
		walk("F4 over the planks", 21, -40)
		walk("F4 to the ladder", 37.6, -36)
		climb("F4 -> F5 ladder")
		-- F5: north to the scissor lift at (36, 36) (over the plank on its unpoured bay).
		walk("F5 off the ladder", 44, -30)
		walk("F5 to the plank", 36, -13)
		walk("F5 over the plank", 36, 13)
		walk("F5 to the lift", 36, 32)
		load({ scissor5 = startT() })
		walk("F5 onto the lift", 36, 36, true)
		ride("F5 -> F6 scissor", "scissor5", startT(), endT("scissor5"))
		load({ scissor5 = endT("scissor5") })
		-- F6: west to the stair at a -42..-36, l 10..30 (its foot at l 10).
		walk("F6 off the lift", 36, 42)
		walk("F6 west", -24, 42)
		walk("F6 west of the column", -30, 40)
		walk("F6 to the stair's foot", -30, 7)
		walk("F6 by the stair", -39, 7)
		walk("F6 up the stair", -39, 31)
		-- F7: (arrived at the stair's head) out of the hole, south past the unpoured bay to the
		-- ladder at (-40, -38) (climbed from its +l side).
		walk("F7 off the stair", -39, 34)
		walk("F7 round the hole", -30, 34)
		walk("F7 south", -30, 10)
		walk("F7 to the plank", -40, 8)
		walk("F7 over the plank", -40, -10)
		walk("F7 to the ladder", -40, -36)
		climb("F7 -> F8 ladder")
		-- F8: east to the stacks of blocks; up them through the hole in F9.
		walk("F8 off the ladder", -40, -44)
		walk("F8 east", 20, -44)
		walk("F8 to the stacks", 20, -40)
		hop("F8 onto stack 1", 26, -40)
		hop("F8 onto stack 2", 31, -40)
		hop("F8 onto stack 3", 36, -40)
		hop("F8 up into F9", 42, -40)
		-- F9: west over the plank to the scissor lift at (-36, -40).
		walk("F9 round the hole", 42, -34)
		walk("F9 along the hole", 10, -34)
		walk("F9 to the plank", 10, -38)
		walk("F9 over the plank", -10, -38)
		walk("F9 to the lift", -30, -40)
		load({ scissor9 = startT() })
		walk("F9 onto the lift", -36, -40, true)
		ride("F9 -> F10 scissor", "scissor9", startT(), endT("scissor9"))
		load({ scissor9 = endT("scissor9") })
		-- F10: north to the ladder at (-40, 36) (climbed from its -l side).
		walk("F10 off the lift", -36, -30)
		walk("F10 north", -40, 34)
		climb("F10 -> F11 ladder")
		-- F11: east round the unpoured bay, to the stair at a 36..42, l -10..10.
		walk("F11 off the ladder", -40, 42)
		walk("F11 east", -21.5, 30)
		walk("F11 past the column", -21.5, 22)
		walk("F11 to the plank", -12, 22)
		walk("F11 south", 0, 20)
		walk("F11 to the stair side", 30, 16)
		walk("F11 round", 30, -14)
		walk("F11 to the stair's foot", 39, -14)
		walk("F11 up the stair", 39, 11)
		-- F12: out of the hole, to the hoist's landing.
		walk("F12 off the stair", 39, 15)
		walk("F12 past the column", 30, 31)
		walk("F12 to the landing", 0, 40)
		walk("F12 checkpoint", Sky.CHECKS[3].a, Sky.CHECKS[3].l)
		at(3)
		local sw = Sky.SWITCH
		assert(math.sqrt((where.a - sw.a) ^ 2 + (where.l - sw.l) ^ 2) < Sky.REACH, "the key switch isn't by the landing")
	end)

	test("skyframe run: the hoist, the steel, the crane, the cab", function()
		jumps = 0
		-- Into the hoist at F12, up to F24.
		load({ hoist = startT() })
		where, feet = W(0, 44), Sky.floorY(12)
		walk("to the cage", 0, 56)
		ride("the hoist", "hoist", startT(), endT("hoist"))
		load({ hoist = endT("hoist") })
		walk("out of the cage", 0, 44)
		at(4)
		-- S1: F24 across to the corner ladder at (-44.5, 44.5), climbed from +a.
		walk("F24 to the ladder", -42.5, 44.5)
		climb("F24 -> F27 ladder")
		-- S2: F27, along a = -48 to l = 0; onto the beam bundle; carried to the core's deck.
		walk("F27 on the decking", -48, 44)
		walk("F27 along a = -48", -48, 26.3)
		walk("F27 round the column", -45.8, 26)
		walk("F27 past the column", -45.8, 22)
		walk("F27 back on the beam", -48, 21.7)
		walk("F27 on to l = 0", -48, 1.5)
		load({ bundle = startT() })
		hop("F27 onto the bundle", -43, 0)
		ride("the bundle", "bundle", startT(), endT("bundle"))
		load({ bundle = endT("bundle") })
		walk("off onto the core deck", -14, 0)
		-- S3: the core's rungs (at l 6, climbed from -a), F27 -> F30.
		walk("F27 to the rungs", -15, 6)
		climb("the core's rungs")
		-- S4: F30, round the core's deck to a = 0, along the stubs.
		walk("F30 past the hatch", -13.1, 8.5)
		walk("F30 beside the hatch", -13.1, 3.5)
		walk("F30 round the deck", -14.5, -14.5)
		walk("F30 to a = 0", 0, -14.5)
		walk("F30 on the first stub", 0, -20)
		hop("F30 stub 2", 0, -30)
		hop("F30 stub 3", 0, -38)
		hop("F30 stub 4", 0, -45.5)
		walk("F30 onto the edge", 0, -48)
		walk("F30 to the ladder", 19.5, -48)
		walk("F30 by the ladder", 19.5, -44.5)
		climb("F30 -> F32 ladder")
		-- CP 5 on the decking.
		walk("F32 on the decking", 18, -42)
		at(5)
		-- S6: east and north to the goods hoist (on its deck at l 30, a 50..60).
		walk("F32 to the corner", 46, -42)
		walk("F32 onto a = 48", 48, -40)
		walk("F32 to the column", 48, -26.3)
		walk("F32 round the column", 45.8, -26)
		walk("F32 past it", 45.8, -22)
		walk("F32 back on", 48, -21.7)
		walk("F32 along a = 48", 48, 21.7)
		walk("F32 round the next", 45.8, 22)
		walk("F32 past that", 45.8, 26)
		walk("F32 back on again", 48, 26.3)
		walk("F32 to the hoist", 48, 30)
		load({ goods = startT() })
		walk("F32 onto the goods hoist", 53, 30)
		ride("the goods hoist", "goods", startT(), endT("goods"))
		load({ goods = endT("goods") })
		-- S7: F36, off onto a = 48, along the loose planks to the corner.
		walk("F36 off the hoist onto the planks", 48, 30)
		walk("F36 along the planks", 48, 41)
		walk("F36 onto the decking", 44.5, 41)
		walk("F36 to the ladder", 44.5, 42.5)
		climb("F36 -> F38 ladder")
		-- S9: F38, the stubs along l = 48.
		walk("F38 on the decking", 44, 47)
		walk("F38 to its end", 44, 48)
		hop("F38 onto stub 1", 40, 48)
		walk("F38 along stub 1", 31.5, 48)
		hop("F38 to the column plate", 25.5, 46)
		hop("F38 onto stub 2", 15.5, 48)
		walk("F38 along stub 2", 7, 48)
		hop("F38 onto stub 3", 0, 48)
		walk("F38 along stub 3", -16.5, 48)
		walk("F38 onto the decking", -17, 45)
		walk("F38 by the ladder", -19, 44.5)
		climb("F38 -> F40 ladder")
		-- CP 6: the topping-out deck.
		walk("F40 on the deck", -14, 40)
		at(6)
		-- S11: to the +a edge at l = 0, across the tie, into the mast, up the ladder.
		walk("F40 east on the deck", -2, 44)
		walk("F40 to the edge beam", -2, 48)
		walk("F40 along l = 48", 21.7, 48)
		walk("F40 round the column", 22, 45.8)
		walk("F40 past it", 26, 45.8)
		walk("F40 back on", 26.3, 48)
		walk("F40 on along l = 48", 45.4, 48)
		walk("F40 round the corner", 45.8, 45.8)
		walk("F40 down a = 48", 48, 45.4)
		walk("F40 to the column", 48, 26.3)
		walk("F40 round it", 45.8, 26)
		walk("F40 past it", 45.8, 22)
		walk("F40 back on", 48, 21.7)
		walk("F40 to the tie", 48, 0)
		walk("F40 across the tie", 66, 0)
		walk("into the mast", 68.3, 0)
		walk("beside the ladder", 68.3, 2.8)
		walk("round the ladder", 72.5, 2.8)
		walk("to the mast ladder", 72.5, 0)
		climb("the mast ladder")
		-- The slewing deck: checkpoint 7, round to the cab's door, in to the chest.
		walk("on the slewing deck", Sky.CHECKS[7].a, Sky.CHECKS[7].l)
		at(7)
		local C = Sky.CABIN
		walk("past the hatch", 68.8, 3)
		walk("to the cab's side", 68.8, C.l0 + 3.4)
		walk("in the cab door", C.a1 - 1, C.l0 + 3.4)
		walk("to the chest", Sky.CHEST.a + 2.2, C.l0 + 3.4)
		local ch = Sky.CHEST
		assert(math.sqrt((where.a - ch.a) ^ 2 + (where.l - ch.l) ^ 2) < Sky.REACH, "not at the chest")
		-- And the jib walk, out to the tip for the view.
		walk("back out", 68.8, C.l0 + 3.4)
		walk("round to the jib steps", 68.8, 3)
		walk("by the hatch", 64, 0)
		walk("to the jib steps", 62.5, 0)
		walk("up the jib steps", 54, 0)
		walk("out along the jib", -120, 0)
	end)

	test("skyframe: checkpoints stand on something, and a fall below one is caught", function()
		load({ hoist = startT() })
		for k, c in Sky.CHECKS do
			local g = ground(c.x, c.z, c.y, c.y - 8)
			assert(g and math.abs(g + 3.2 - c.y) < 1, `checkpoint {k} ({c.name}) has no floor (ground {g})`)
			assert(not Sky.fell(c.x, c.y - 3.2, c.z, k), `checkpoint {k} catches you standing on it`)
			if k > 1 then
				assert(Sky.fell(c.x, c.y - 30, c.z, k), `a fall below checkpoint {k} isn't caught`)
			end
		end
	end)
end
