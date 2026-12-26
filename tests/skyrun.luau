--!nocheck
-- The Rooftop Run and the Sky Climb (shared/SkyRun), played the way an avatar can, over the course's
-- own solid pieces: from the dumpster under the fire escape to the crow's nest on the spire, then to
-- the Summit, through every checkpoint in order. A move is a jump (no more than SkyRun.MAX_RISE up,
-- the gap no more than a walk's jump carries less 2 studs, nothing solid in the way of the jump or
-- over your head), a walk (level within a step, touching) or a ladder (its foot by where you are, its
-- top level with where you step off). Then an audit: stands with head room, no two solids fighting
-- on the same face, nothing in the streets, and the models are the game's own.

local SkyRun = require("../src/shared/SkyRun")
local Metro = require("../src/shared/Metro")
local Catalog = require("../src/shared/Models/Catalog")

return function(test)
	-- (Laid a slice at a time, as client/SkyRun does while the game loads: the rest of these check
	-- that course.)
	test("skyrun: laid in short slices as the game loads", function()
		local slices = 0
		repeat
			slices += 1
		until SkyRun.prepare(0.004) or slices > 100000
		assert(slices < 100000, "never done")
		-- (One slice when another file's tests have already asked for the whole course.)
		assert(#SkyRun.pieces() > 10000 and SkyRun.SUMMIT.y > 4000, `{slices} slices, {#SkyRun.pieces()} pieces`)
	end)
	local stands = SkyRun.stands()
	local pieces = SkyRun.pieces()
	local ladders = SkyRun.ladders()
	local checks = SkyRun.checks()

	-- A stand's footprint corners.
	local function corners(s)
		local c, n = math.cos(s.ry), math.sin(s.ry)
		local out = {}
		for _, k in { { -1, -1 }, { 1, -1 }, { 1, 1 }, { -1, 1 } } do
			local a, o = k[1] * s.w / 2, k[2] * s.d / 2
			table.insert(out, { s.x + c * a + n * o, s.z - n * a + c * o })
		end
		return out
	end
	-- Into a box's own frame (its x along (cos, -sin), z along (sin, cos)).
	local function local2(s, x, z)
		local dx, dz = x - s.x, z - s.z
		local c, n = math.cos(s.ry), math.sin(s.ry)
		return dx * c - dz * n, dx * n + dz * c
	end
	local function insideXZ(s, x, z, grow)
		local a, o = local2(s, x, z)
		return math.abs(a) <= s.w / 2 + (grow or 0) and math.abs(o) <= s.d / 2 + (grow or 0)
	end
	local function segDist(px, pz, ax, az, bx, bz)
		local dx, dz = bx - ax, bz - az
		local l2 = dx * dx + dz * dz
		local t = if l2 > 0 then math.clamp(((px - ax) * dx + (pz - az) * dz) / l2, 0, 1) else 0
		local qx, qz = ax + dx * t, az + dz * t
		return math.sqrt((px - qx) ^ 2 + (pz - qz) ^ 2), qx, qz
	end
	-- The gap between two footprints across (0 if they touch or overlap), and the nearest points.
	local function gapOf(a, b)
		local ca, cb = corners(a), corners(b)
		for _, p in ca do
			if insideXZ(b, p[1], p[2]) then
				return 0, p[1], p[2], p[1], p[2]
			end
		end
		for _, p in cb do
			if insideXZ(a, p[1], p[2]) then
				return 0, p[1], p[2], p[1], p[2]
			end
		end
		local best, bx0, bz0, bx1, bz1 = math.huge, 0, 0, 0, 0
		for i = 1, 4 do
			local a0, a1 = ca[i], ca[i % 4 + 1]
			for _, p in cb do
				local d, qx, qz = segDist(p[1], p[2], a0[1], a0[2], a1[1], a1[2])
				if d < best then
					best, bx0, bz0, bx1, bz1 = d, qx, qz, p[1], p[2]
				end
			end
			local b0, b1 = cb[i], cb[i % 4 + 1]
			for _, p in ca do
				local d, qx, qz = segDist(p[1], p[2], b0[1], b0[2], b1[1], b1[2])
				if d < best then
					best, bx0, bz0, bx1, bz1 = d, p[1], p[2], qx, qz
				end
			end
		end
		return best, bx0, bz0, bx1, bz1
	end

	-- The solid boxes (for what's in the way): pieces marked solid, not ladders' trusses.
	local solids = {}
	for _, p in pieces do
		if p.solid and p.s ~= "Truss" then
			if p.s == "Cylinder" and p.rz and math.abs(math.abs(p.rz) - math.pi / 2) < 1e-6 and not p.rx then
				-- (An upright cylinder: boxed.)
				table.insert(solids, { n = p.n, x = p.x, y = p.y, z = p.z, w = p.h, h = p.w, d = p.d, ry = p.ry, src = p })
			else
				assert(not p.rx and not p.rz, `solid {p.n} is tilted: the check (and a player's footing) wants it level`)
				table.insert(solids, p)
			end
		end
	end
	-- The models' parts over their landing box (signs, chimneys: client/SkyRun makes those solid).
	for _, m in SkyRun.models() do
		local pr = SkyRun.profile(m.name)
		local st = stands[m.stand]
		for _, b in pr.boxes do
			if b[3] * m.scale + m.y >= st.top - 0.3 and (b[2] - b[1]) * (b[6] - b[5]) * m.scale * m.scale > 1 then
				local cx, cz = SkyRun.along(m.x, m.z, m.yaw, (b[1] + b[2]) / 2 * m.scale, (b[5] + b[6]) / 2 * m.scale)
				table.insert(solids, { n = "ModelTop:" .. m.name, x = cx, y = m.y + (b[3] + b[4]) / 2 * m.scale, z = cz, w = (b[2] - b[1]) * m.scale, h = (b[4] - b[3]) * m.scale, d = (b[6] - b[5]) * m.scale, ry = m.yaw, model = true })
			end
		end
	end
	-- The big tower's real roof (shared/Rooftops, built by client/Lifts when anyone's up there): its
	-- parapet, glass guard, unseen RoofGuard wall, the lift's hut, the water tower. In the world.
	local roof = SkyRun.realRoof()
	local roofBoxes = {}
	if roof then
		local f = roof.f
		for _, p in roof.pieces do
			local x, z = SkyRun.along(f.x, f.z, f.yaw, p.u, p.v)
			local tilted = (p.rx and p.rx ~= 0) or (p.rz and p.rz ~= 0)
			local b = { n = "Roof:" .. p.n, x = x, y = f.y + p.y, z = z, w = p.w, h = p.h, d = p.d, ry = f.yaw + (p.ry or 0), roofPiece = true }
			if tilted then
				local r = math.max(p.w, p.h, p.d)
				b.w, b.h, b.d = r, r, r
			elseif p.s == "Cylinder" then
				-- (Kit cylinders stand upright: w is their height.)
				b.w, b.h, b.d = p.d, p.h, p.d
			end
			table.insert(roofBoxes, b)
			if p.solid and not tilted then
				table.insert(solids, b)
			end
		end
	end
	-- A grid of solids by 40-stud cell, for quick lookups.
	local CELL = 40
	local grid = {}
	for i, p in solids do
		local r = math.sqrt(p.w * p.w + p.d * p.d) / 2
		for cx = math.floor((p.x - r) / CELL), math.floor((p.x + r) / CELL) do
			for cz = math.floor((p.z - r) / CELL), math.floor((p.z + r) / CELL) do
				local k = cx .. "," .. cz
				grid[k] = grid[k] or {}
				table.insert(grid[k], i)
			end
		end
	end
	local function near(x, z)
		return grid[math.floor(x / CELL) .. "," .. math.floor(z / CELL)] or {}
	end
	-- Is the avatar's body (a 2 x 5 x 2 box, feet at y) at (x, y, z) inside a solid? skipTop: a
	-- solid whose top is the stand we're on or going to (its own box) isn't in the way.
	local function blocked(x, y, z, skip, margin)
		local m = margin or 0.9
		for _, i in near(x, z) do
			local p = solids[i]
			if not skip[p] then
				local a, o = local2(p, x, z)
				if math.abs(a) < p.w / 2 + m and math.abs(o) < p.d / 2 + m then
					local bot, top = p.y - p.h / 2, p.y + p.h / 2
					if y + 4.8 > bot and y + 0.15 < top then
						return p
					end
				end
			end
		end
		return nil
	end
	-- The solid piece a stand is (or the model's Hit): matched by position.
	local standPiece = {}
	for _, p in solids do
		if not p.model then
			for i, s in stands do
				if math.abs(p.x - s.x) < 1e-6 and math.abs(p.z - s.z) < 1e-6 and math.abs(p.y + p.h / 2 - s.top) < 1e-6 then
					standPiece[i] = p
				end
			end
		end
	end

	-- Each ladder's climbing side (its own z, +1 or -1): its own, or away from where it leads.
	local climbSide = {}
	for _, D in stands do
		if D.via == "climb" and D.ladder then
			local L = ladders[D.ladder]
			climbSide[D.ladder] = L.side or (if (D.x - L.x) * math.sin(L.ry) + (D.z - L.z) * math.cos(L.ry) > 0 then -1 else 1)
		end
	end

	-- Can you jump from stand a to b (no ladders)?
	local function hop(a, b)
		local rise = b.top - a.top
		if rise > SkyRun.MAX_RISE then
			return false, "too high"
		end
		local gap, x0, z0, x1, z1 = gapOf(a, b)
		if math.abs(rise) <= SkyRun.STEP_UP and gap < 0.6 then
			return true, "walk"
		end
		local reach = SkyRun.carry(math.max(rise, 0)) - 2
		if rise < 0 then
			-- (A drop carries further: the time to fall the extra.)
			local v, g = SkyRun.JUMP_V, SkyRun.GRAVITY
			reach = SkyRun.WALK * (v + math.sqrt(v * v - 2 * g * rise)) / g - 2
		end
		if gap > reach then
			return false, `gap {gap} > {reach}`
		end
		-- Nothing in the way: along the jump (from the near edge, 1 stud back, to 1.2 in on the far
		-- one), the avatar's box at the arc's height.
		local dx, dz = x1 - x0, z1 - z0
		local l = math.sqrt(dx * dx + dz * dz)
		local ux, uz = if l > 0 then dx / l else 0, if l > 0 then dz / l else 0
		local sx, sz = x0 - ux * 1, z0 - uz * 1
		local ex, ez = x1 + ux * 1.2, z1 + uz * 1.2
		local total = l + 2.2
		local skip = {}
		for i, s in stands do
			if s == a or s == b then
				if standPiece[i] then
					skip[standPiece[i]] = true
				end
			end
		end
		for k = 1, 9 do
			local t = k / 10
			local x, z = sx + (ex - sx) * t, sz + (ez - sz) * t
			local y = a.top + math.max(SkyRun.arc(total * t), math.min(rise, 0))
			y = math.max(y, math.min(a.top, b.top))
			local p = blocked(x, y, z, skip)
			if p then
				return false, `blocked by {p.n}`
			end
			-- A ladder in the way, in mid-air, grabs you (Studio, 2026-12-21: you climb it by accident).
			-- (Once over where you land, the ladder by you is the way on.)
			-- (Played centre to centre, as a player lines a hop up; body 2 wide, a hand's reach more.)
			local cx, cz = a.x + (b.x - a.x) * t, a.z + (b.z - a.z) * t
			for _, L in (if insideXZ(b, cx, cz, 0) or insideXZ(a, cx, cz, 0) then {} else ladders) do
				local dx, dz = cx - L.x, cz - L.z
				-- (Its foot where you land and you come at it from its climbing side: grabbing it
				-- early is just taking it.)
				local li = table.find(ladders, L)
				local fromSide = if dx * math.sin(L.ry) + dz * math.cos(L.ry) > 0 then 1 else -1
				local taking = li and math.abs(L.y0 - b.top) < 0.3 and (climbSide[li] or L.side or fromSide) == fromSide
				if not taking and dx * dx + dz * dz < 4.2 * 4.2 and y + 5 > L.y0 and y < L.y1 then
					local a2, o2 = dx * math.cos(L.ry) - dz * math.sin(L.ry), dx * math.sin(L.ry) + dz * math.cos(L.ry)
					if math.abs(a2) < 1 + 1.3 and math.abs(o2) < 1 + 1.3 then
						return false, `grabs the ladder at y {math.floor(L.y0)}`
					end
				end
			end
		end
		return true, "hop"
	end

	-- Ladder links: a ladder joins every stand by its foot to every stand by its top.
	local function byLadder(a, b)
		for _, L in ladders do
			local function by(s, y)
				return math.abs(s.top - y) < 1.6 and insideXZ(s, L.x, L.z, 2.6)
			end
			if (by(a, L.y0) and by(b, L.y1)) or (by(a, L.y1) and by(b, L.y0)) then
				return true
			end
		end
		return false
	end

	-- The moves out of each stand (to any stand near enough).
	local SCELL = 30
	local sgrid = {}
	for i, s in stands do
		local r = math.sqrt(s.w * s.w + s.d * s.d) / 2
		for cx = math.floor((s.x - r) / SCELL), math.floor((s.x + r) / SCELL) do
			for cz = math.floor((s.z - r) / SCELL), math.floor((s.z + r) / SCELL) do
				local k = cx .. "," .. cz
				sgrid[k] = sgrid[k] or {}
				table.insert(sgrid[k], i)
			end
		end
	end
	local moves = {}
	local why = {}
	local function movesOf(i)
		if moves[i] then
			return moves[i]
		end
		local a = stands[i]
		local out = {}
		local r = math.sqrt(a.w * a.w + a.d * a.d) / 2 + 12
		local done = {}
		for cx = math.floor((a.x - r) / SCELL), math.floor((a.x + r) / SCELL) do
			for cz = math.floor((a.z - r) / SCELL), math.floor((a.z + r) / SCELL) do
				for _, j in sgrid[cx .. "," .. cz] or {} do
					if j ~= i and not done[j] then
						done[j] = true
						local b = stands[j]
						if b.top - a.top < 40 and a.top - b.top < 60 then
							if byLadder(a, b) then
								table.insert(out, j)
							elseif b.top - a.top <= SkyRun.MAX_RISE then
								local ok, w = hop(a, b)
								if ok then
									table.insert(out, j)
								elseif j == i + 1 then
									why[i] = w
								end
							end
						end
					end
				end
			end
		end
		moves[i] = out
		return out
	end
	-- Everywhere you can get to from stand `from`.
	local function reach(from)
		local seen = { [from] = true }
		local queue = { from }
		local h = 1
		while h <= #queue do
			local i = queue[h]
			h += 1
			for _, j in movesOf(i) do
				if not seen[j] then
					seen[j] = true
					table.insert(queue, j)
				end
			end
		end
		return seen
	end

	test("skyrun: the course is laid (fire escape to the crow's nest, the climb to the summit)", function()
		assert(#stands > 400, `only {#stands} stands`)
		assert(SkyRun.CROWS_NEST.y > 1800, "the crow's nest is on the spire's top")
		assert(SkyRun.SUMMIT.y > SkyRun.CROWS_NEST.y + 2500, `the summit is way over the city ({SkyRun.SUMMIT.y})`)
		assert(stands[1].via == "start", "it starts at the dumpster")
		assert(#checks >= 20, `checkpoints: {#checks}`)
		for i = 2, #checks do
			assert(checks[i].y >= checks[i - 1].y - 1, `checkpoint {i} is below the one before`)
			assert(checks[i].y - checks[i - 1].y < 470, `checkpoints {i - 1} -> {i}: {checks[i].y - checks[i - 1].y} studs apart`)
		end
	end)

	test("skyrun: a full run, checkpoint to checkpoint, every jump fair at a walk", function()
		-- From the dumpster to the first checkpoint, then each to the next, then to the summit.
		local route = { 1 }
		for _, c in checks do
			table.insert(route, c.stand)
		end
		-- (The last checkpoint is the Summit's plaza.)
		local last = stands[route[#route]]
		assert(math.abs(last.x - SkyRun.SUMMIT.x) < 1e-6 and math.abs(last.top - SkyRun.SUMMIT.y) < 1e-6, "the last checkpoint is the Summit")
		for k = 1, #route - 1 do
			local from, to = route[k], route[k + 1]
			local seen = reach(from)
			if not seen[to] then
				-- Where it stops: the furthest stand (in the list) reached, and why the next failed.
				local far = from
				for i in seen do
					if i > far and i < to then
						far = i
					end
				end
				local s, n = stands[far], stands[far + 1]
				error(`can't get from {from} to {to}: stuck at stand {far} ({s.via}, top {math.floor(s.top * 10) / 10}) -> {far + 1} ({n and n.via}, top {n and math.floor(n.top * 10) / 10}): {why[far] or "no move"}`)
			end
		end
	end)

	test("skyrun: every stand has head room (nothing solid just over it)", function()
		local bad = {}
		for i, s in stands do
			local skip = {}
			if standPiece[i] then
				skip[standPiece[i]] = true
			end
			-- (Over its middle, from a step's height up: the next stair up isn't in the way.)
			local p = blocked(s.x, s.top + 1.3, s.z, skip, 0.2)
			if p and p.n ~= "Post" then
				table.insert(bad, `{i} {s.via} under {p.n}`)
			end
		end
		assert(#bad == 0, table.concat(bad, "; "))
	end)

	test("skyrun: no two solids share a top face (z-fighting) and every model is the game's", function()
		for _, m in SkyRun.models() do
			assert(Catalog.MODELS[m.name], `no model {m.name}`)
		end
		local seen = {}
		for _, p in pieces do
			if p.s == "Block" and not p.t then
				local k = string.format("%.2f,%.2f,%.2f,%.2f", p.x, p.z, p.y + p.h / 2, p.ry)
				assert(not seen[k] or seen[k] == p.c, `{p.n} and another share a face at {k}`)
				seen[k] = p.c
			end
		end
	end)

	test("skyrun: nothing of the run cuts into the big tower's real roof", function()
		assert(roof and #roofBoxes > 50, "the big tower has its real roof")
		local function overlap(a, b)
			if a.y - a.h / 2 >= b.y + b.h / 2 - 0.02 or a.y + a.h / 2 <= b.y - b.h / 2 + 0.02 then
				return false
			end
			-- (Two boxes turned about y: apart along one of their four edge directions?)
			for _, ry in { a.ry or 0, b.ry or 0 } do
				for _, ax in { { math.cos(ry), -math.sin(ry) }, { math.sin(ry), math.cos(ry) } } do
					local function span(q)
						local c, sn = math.cos(q.ry or 0), math.sin(q.ry or 0)
						local m = q.x * ax[1] + q.z * ax[2]
						local r = math.abs(c * ax[1] - sn * ax[2]) * q.w / 2 + math.abs(sn * ax[1] + c * ax[2]) * q.d / 2
						return m - r, m + r
					end
					local a0, a1 = span(a)
					local b0, b1 = span(b)
					if a0 >= b1 - 0.02 or b0 >= a1 - 0.02 then
						return false
					end
				end
			end
			return true
		end
		local f = roof.f
		local bad = {}
		for _, p in pieces do
			if math.abs(p.x - f.x) < f.W and math.abs(p.z - f.z) < f.W and p.y + p.h / 2 > f.y - 1 and p.y - p.h / 2 < f.y + 30 then
				local q = { x = p.x, y = p.y, z = p.z, w = p.w, h = p.h, d = p.d, ry = p.ry }
				if p.s == "Cylinder" and p.rz and math.abs(math.abs(p.rz) - math.pi / 2) < 1e-6 then
					q.w, q.h = p.h, p.w
				elseif p.rx or p.rz then
					local r = math.max(p.w, p.h, p.d)
					q.w, q.h, q.d = r, r, r
				end
				for _, b in roofBoxes do
					if overlap(q, b) then
						table.insert(bad, `{p.n} into {b.n}`)
						break
					end
				end
			end
		end
		assert(#bad == 0, table.concat(bad, "; "))
	end)

	test("skyrun: off the streets (nothing over a street's road below the roofs)", function()
		for _, p in pieces do
			if p.y < 60 then
				local u, v = Metro.toCity(p.x, p.z)
				-- The street's middle lines nearest: keep out of the road (the kerb ~ KERB from the middle).
				local du = math.abs(((u - Metro.U0) % Metro.STEP + Metro.STEP) % Metro.STEP)
				du = math.min(du, Metro.STEP - du)
				local dv = math.abs(((v - Metro.V0) % Metro.STEP + Metro.STEP) % Metro.STEP)
				dv = math.min(dv, Metro.STEP - dv)
				assert(math.min(du, dv) > Metro.KERB + 2, `{p.n} is in the street at u {u}, v {v}`)
			end
		end
	end)

	test("skyrun: every ladder can be climbed out of (no floor over the climber)", function()
		-- You hang on a ladder's face (either side): that column, from its foot to its top, must have
		-- nothing solid in it, or your head meets a floor's underside (Kegan 2026-12-18: the fire
		-- escape's drop ladder ran up under its landing).
		local K = SkyRun.CLIMBER
		local bad = {}
		for li, L in ladders do
			local lc, ls = math.cos(L.ry), math.sin(L.ry)
			local open = false
			local lastHit = ""
			for _, side in { -1, 1 } do
				local hit = nil
				for _, p in pieces do
					if p.solid and p.s ~= "Truss" and not hit then
						local upright = p.s == "Cylinder" and p.rz ~= nil
						local half = if upright then p.w / 2 else p.h / 2
						if p.y + half > L.y0 + 1 and p.y - half < L.y1 - 0.05 then
							local pc, ps = math.cos(p.ry or 0), math.sin(p.ry or 0)
							for _, a in { -K.a + 0.05, 0, K.a - 0.05 } do
								for _, o in { K.o0 + 0.05, (K.o0 + K.o1) / 2, K.o1 - 0.05 } do
									local wx = L.x + lc * a + ls * side * o
									local wz = L.z - ls * a + lc * side * o
									local dx, dz = wx - p.x, wz - p.z
									local inside
									if upright then
										inside = dx * dx + dz * dz < (p.h / 2) ^ 2
									elseif p.s == "Block" or p.s == "Wedge" then
										inside = math.abs(dx * pc - dz * ps) < p.w / 2 and math.abs(dx * ps + dz * pc) < p.d / 2
									else
										inside = false
									end
									if inside then
										hit = p.n
									end
								end
							end
						end
					end
				end
				if not hit then
					open = true
				else
					lastHit ..= hit .. " "
				end
			end
			if not open then
				table.insert(bad, `ladder {li} at y {math.floor(L.y0)} ({lastHit})`)
			end
		end
		assert(#bad == 0, `climber blocked on both sides: {table.concat(bad, ", ")}`)
	end)

	test("skyrun: every ladder climbs straight on (from its foot, a whole avatar's width clear, onto the next)", function()
		-- Played with a real avatar in Studio (2026-12-21, Kegan: "some of the jumps or ladders were
		-- impossible"): an R15 avatar is wider than the hatch the old check allowed, a ladder off the
		-- side of its ledge leaves you hanging on its corner, and a top you have to steer onto stops
		-- you. So: standing on the stand at its foot you face it, climb straight up with nothing solid
		-- over your whole body, and at its top holding on carries you onto the next stand.
		local W, O0, O1 = 2.0, 0.9, 3.6 -- (the body's half width across, its reach out from the truss)
		local bad = {}
		local function inside(s2, x, z, grow)
			return insideXZ(s2, x, z, grow)
		end
		for di, D in stands do
			if D.via == "climb" and D.ladder then
				local L = ladders[D.ladder]
				local lc, ls = math.cos(L.ry), math.sin(L.ry)
				local function pt(a, o)
					return L.x + lc * a + ls * o, L.z - ls * a + lc * o
				end
				-- The climb side: away from where the ladder leads.
				local zx, zz = ls, lc
				local side = L.side or (if (D.x - L.x) * zx + (D.z - L.z) * zz > 0 then -1 else 1)
				local why = nil
				-- (Climbed down, D at its foot: only the body's column matters.)
				local down = math.abs(D.top - L.y0) < 0.3
				-- Its top: one stud past the truss, on the far side, is the next stand.
				local tx, tz = pt(0, -side * 1.6)
				if not down and not (inside(D, tx, tz, 0.2) and math.abs(D.top - L.y1) < 0.3) then
					why = "top doesn't step onto " .. tostring(D.n)
				end
				-- Its foot: where you stand to climb is on a stand.
				local fx, fz = pt(0, side * 1.9)
				local onFoot = false
				for _, s2 in stands do
					if s2 ~= D and math.abs(s2.top - L.y0) <= 1.6 and inside(s2, fx, fz, 0.3) then
						onFoot = true
					end
				end
				if not onFoot and not why and not down then
					why = "its foot isn't on a stand"
				end
				-- The body's column, the whole climb.
				if not why then
					for _, p in solids do
						if not why and p.y + p.h / 2 > L.y0 + 0.6 and p.y - p.h / 2 < L.y1 - 0.05 then
							for _, a in { -W, -W / 2, 0, W / 2, W } do
								for _, o in { O0, (O0 + O1) / 2, O1 } do
									local x, z = pt(a, side * o)
									local hit
									if p.src then
										-- (An upright cylinder: round.)
										hit = (x - p.x) ^ 2 + (z - p.z) ^ 2 < (p.w / 2) ^ 2
									else
										hit = insideXZ(p, x, z, 0)
									end
									if not why and hit then
										why = "under " .. tostring(p.n)
									end
								end
							end
						end
					end
				end
				if why then
					table.insert(bad, `{di} {D.n} at y {math.floor(L.y0)}: {why}`)
				end
			end
		end
		for _, b in bad do print("      " .. b) end
		assert(#bad == 0, `{#bad} ladders you can't climb straight on (listed above)`)
	end)
	test("skyrun: a fall puts you back standing on the checkpoint you last stepped on", function()
		-- (client/SkyRun puts the root at the checkpoint's y + 3.2, facing along the run, and lights
		-- the checkpoint of the stand under the feet: the spot must count as that same stand, or
		-- the checkpoint might never light.)
		for i, c in checks do
			local s = stands[c.stand]
			assert(s and math.abs(c.y - s.top) < 0.2, `checkpoint {i} ({c.label}): y {c.y} isn't its stand's top {s and s.top}`)
			assert(insideXZ(s, c.x, c.z, -0.5), `checkpoint {i} ({c.label}): the way back isn't on its stand`)
			local si = SkyRun.onRun(c.x, c.y + 3.2 - 3, c.z)
			assert(si == c.stand, `checkpoint {i} ({c.label}): standing there counts as stand {si}, not {c.stand}`)
		end
	end)
end
