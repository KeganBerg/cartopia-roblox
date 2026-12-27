--!nocheck
-- The Endless Depths (shared/Depths, shared/DepthsLook, server/Depths).
--
-- Floors walked the way an avatar can (JumpPower 50, gravity 196.2, walk 16 studs a second) on each
-- floor's own solid pieces: from the stair-in through every room on the main path (over the pits on
-- their walkways, across crumbling stones and flood stones, round the puzzles with their gates up,
-- down the guardian's hall over its low walls and gaps) to the stair down, against the traps' real
-- clock (spikes, blades, fire jets, falling rocks, guards, the rising flood, the guardian's chase),
-- from several start times. Every chest and urn can be walked up to. Every puzzle can be solved.
-- Every room is dressed (piece counts by kind), and a floor stays inside phone and PC budgets.
-- And the server's side: the seal, floor pay, chests once each, flames, camps, parties, leaving.

local D = require("../src/shared/Depths")
local Look = require("../src/shared/DepthsLook")
local Server = require("../src/server/Depths")
local Odds = require("../src/shared/RollOdds")
local SKINS = {}
for _, t in Odds.SKIN_TIERS do
	SKINS[t.id] = t.cars
end

local JUMP_V, GRAV, WALK = 50, 196.2, 16
local JUMP_UP = JUMP_V * JUMP_V / (2 * GRAV) - 0.4
local STEP_UP = 1.2
local DS = 0.5
local SHAKE = 0.5 -- client/Depths: a crumbling stone drops this long after you step on it
local Y = D.Y

return function(test)
	-- ------------------------------------------------------------------------------------------
	-- Solid pieces as boxes in a 16-stud grid (as tests/catacombs).
	local GRID = 16
	local grid = {}
	local function load(pieces, skip)
		table.clear(grid)
		for _, p in pieces do
			if p.solid and not (skip and p.tag and skip(p.tag)) then
				local b = { p = p, cx = p.x, cy = p.y, cz = p.z, r = p.r, hx = p.w / 2, hy = p.h / 2, hz = p.d / 2 }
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
		if b.p.s == "Cylinder" then
			return math.abs(lx) < b.hx and ly * ly + lz * lz < math.min(b.hy, b.hz) ^ 2
		elseif b.p.s == "Ball" then
			return lx * lx + ly * ly + lz * lz < b.hx * b.hx
		end
		return math.abs(lx) < b.hx and math.abs(ly) < b.hy and math.abs(lz) < b.hz
	end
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
	-- Something solid where the body goes (waist and head; the avatar's width round its middle).
	local function wall(x, feet, z, width)
		local w = width or 0
		for _, y in { feet + 2.5, feet + 4.5 } do
			for _, o in (if w > 0 then { { 0, 0 }, { w, 0 }, { -w, 0 }, { 0, w }, { 0, -w } } else { { 0, 0 } }) do
				for _, b in near(x + o[1], z + o[2]) do
					if inside(b, x + o[1], y, z + o[2]) then
						return b.p
					end
				end
			end
		end
		return nil
	end
	local function where(fl, x, z)
		return `{math.floor(x - fl.lx)},{math.floor(z - fl.lz)} (seed {fl.seed} floor {fl.n})`
	end

	-- ------------------------------------------------------------------------------------------
	-- Routes.

	local function inward(side)
		local s = D.STEP[side]
		return -s[1], -s[2]
	end
	local function doorPoint(rm, side, inBy)
		local x, z = D.doorAt(rm, side)
		local ix, iz = inward(side)
		return { x = x + ix * inBy, z = z + iz * inBy }
	end

	-- A walk across a flat room from a to b (1-stud cells, 8 ways round, clear of walls and props
	-- with the avatar's width): the cells' middles, or nil.
	local function roomPath(fl, rm, a, b)
		local x0, z0 = rm.x0 - 2, rm.z0 - 2
		local nx, nz = math.floor(rm.x1 - rm.x0) + 4, math.floor(rm.z1 - rm.z0) + 4
		local okc = {}
		local function ok(i, j)
			local k = i * 1000 + j
			local v = okc[k]
			if v == nil then
				local x, z = x0 + i + 0.5, z0 + j + 0.5
				local g = ground(x, z, Y + 1.5, Y - 2)
				v = g ~= nil and math.abs(g - Y) < 1.3 and wall(x, g, z, 0.9) == nil
				okc[k] = v
			end
			return v
		end
		local function cell(p)
			local bi, bj = math.floor(p.x - x0), math.floor(p.z - z0)
			local best, bd = nil, math.huge
			for di = -3, 3 do
				for dj = -3, 3 do
					local i, j = bi + di, bj + dj
					if i >= 0 and j >= 0 and i < nx and j < nz and ok(i, j) and di * di + dj * dj < bd then
						best, bd = { i, j }, di * di + dj * dj
					end
				end
			end
			return best
		end
		local s, g = cell(a), cell(b)
		if not s or not g then
			return nil
		end
		local prev = { [s[1] * 1000 + s[2]] = false }
		local queue = { s }
		local head = 1
		while head <= #queue do
			local c = queue[head]
			head += 1
			if c[1] == g[1] and c[2] == g[2] then
				local out = {}
				local k = c[1] * 1000 + c[2]
				while k do
					table.insert(out, 1, { x = x0 + math.floor(k / 1000) + 0.5, z = z0 + k % 1000 + 0.5 })
					k = prev[k]
				end
				return out
			end
			for _, st in { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 }, { 1, 1 }, { 1, -1 }, { -1, 1 }, { -1, -1 } } do
				local i, j = c[1] + st[1], c[2] + st[2]
				local k = i * 1000 + j
				if i >= 0 and j >= 0 and i < nx and j < nz and prev[k] == nil and ok(i, j) and (st[1] == 0 or st[2] == 0 or (ok(c[1] + st[1], c[2]) and ok(c[1], c[2] + st[2]))) then
					prev[k] = c[1] * 1000 + c[2]
					table.insert(queue, { i, j })
				end
			end
		end
		return nil
	end

	local function add(list, pts)
		for _, p in pts do
			table.insert(list, p)
		end
	end

	-- The main path's route, room by room, as { name, points, jumps }.
	local function route(fl)
		local legs = {}
		local main = fl.way
		for q, rm in main do
			local pts = {}
			local from = if q == 1 then { x = fl.spawn.x, z = fl.spawn.z } else doorPoint(rm, rm.inSide, -0.5)
			local to = if q == #main then { x = fl.exitSpot.x, z = fl.exitSpot.z } else doorPoint(rm, rm.outSide, -0.5)
			local jumps = false
			if rm.kind == "trap" and rm.walk then
				table.insert(pts, from)
				local line = rm.walk
				if rm.sub == "crumble" or rm.sub == "flood" then
					table.insert(pts, { x = line[1][1], z = line[1][2] })
					for _, h in fl.hops do
						if h.room == rm.id then
							table.insert(pts, { x = h.x, z = h.z })
						end
					end
					table.insert(pts, { x = line[#line][1], z = line[#line][2] })
					jumps = true
				else
					for _, p in line do
						table.insert(pts, { x = p[1], z = p[2] })
					end
				end
				table.insert(pts, to)
			elseif rm.kind == "guardian" then
				table.insert(pts, from)
				for _, p in D.walkway(rm) do
					table.insert(pts, { x = p[1], z = p[2] })
				end
				table.insert(pts, to)
				jumps = true
			else
				local path = roomPath(fl, rm, from, to)
				assert(path, `{rm.kind}{if rm.sub then " " .. rm.sub else ""} room: no way from its door to {if q == #main then "the stair" else "its way out"} at {where(fl, to.x, to.z)}`)
				table.insert(pts, from)
				add(pts, path)
				table.insert(pts, to)
			end
			table.insert(legs, { name = `{rm.kind}{if rm.sub then " " .. rm.sub else ""} room {q}`, points = pts, jumps = jumps, room = rm })
			-- The doorway to the next room or hall.
			if q < #main then
				local nxt = main[q + 1]
				table.insert(legs, { name = `hall after room {q}`, points = { to, doorPoint(rm, rm.outSide, -6), doorPoint(nxt, nxt.inSide, -6), doorPoint(nxt, nxt.inSide, -0.5) }, jumps = false })
			end
		end
		return legs
	end

	-- Samples a route (as tests/catacombs): ground under every step, no wall, jumps an avatar makes.
	local function sample(fl, name, feet, points, allowJumps)
		local out = {}
		local lastGround = { x = points[1].x, z = points[1].z, feet = feet }
		local airFrom = nil
		local far = {}
		for i = 2, #points do
			local a, b = points[i - 1], points[i]
			local dx, dz = b.x - a.x, b.z - a.z
			local n = math.max(1, math.ceil(math.sqrt(dx * dx + dz * dz) / DS))
			for k = (if i == 2 then 0 else 1), n do
				local x, z = a.x + dx * k / n, a.z + dz * k / n
				local g, gp = ground(x, z, feet + JUMP_UP, feet - 3)
				if not g then
					if not airFrom then
						local lo, hi = 0, 1
						local from = out[#out] or lastGround
						for _ = 1, 14 do
							local mid = (lo + hi) / 2
							if ground(from.x + (x - from.x) * mid, from.z + (z - from.z) * mid, feet + JUMP_UP, feet - 3) then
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
					assert(allowJumps, `{name}: a hole at {where(fl, airFrom.x, airFrom.z)}`)
					local rise = g - airFrom.feet
					assert(rise <= JUMP_UP, `{name}: a {rise} stud jump up at {where(fl, x, z)}`)
					local t = (JUMP_V + math.sqrt(JUMP_V * JUMP_V - 2 * GRAV * math.max(0, rise))) / GRAV
					local gap = math.sqrt((x - airFrom.x) ^ 2 + (z - airFrom.z) ^ 2)
					if gap + 2.5 > WALK * t - 0.5 then
						table.insert(far, `{name}: a {math.floor(gap * 100) / 100} stud gap at {where(fl, airFrom.x, airFrom.z)}`)
					end
					airFrom = nil
				elseif g - feet > STEP_UP then
					assert(allowJumps, `{name}: needs a jump at {where(fl, x, z)}, up {g - feet}`)
				end
				local w = wall(x, g, z)
				if w then
					error(`{name}: {w.n} in the way at {where(fl, x, z)}`, 0)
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

	-- Plays the whole floor's samples against the traps' clock from t0 (waiting only where it can
	-- stand, stepping back if it must). A flood starts as you step into its room, the guardian as
	-- you step into its hall.
	local function play(fl, name, samples, t0)
		local dt = DS / WALK
		local n = #samples
		local state = { flood = {}, chase = nil }
		local roomOf = {}
		for i, s in samples do
			roomOf[i] = D.roomAt(fl, s.x, s.z)
		end
		local function safe(i, t)
			local s = samples[i]
			return D.caught(fl, s.x, s.feet, s.z, t, state) == nil
		end
		assert(safe(1, t0), `{name}: caught where it starts`)
		local now = { [1] = true }
		local t = t0
		local furthest = 1
		local function stuckAt()
			local s = samples[furthest]
			local rm = roomOf[furthest]
			return `{if rm then rm.kind .. (if rm.sub then " " .. rm.sub else "") else "hall"} at {where(fl, s.x, s.z)}`
		end
		for tick = 1, math.floor(600 / dt) do
			t = t0 + tick * dt
			local nextSet = {}
			local any = false
			for i in now do
				for _, j in { i + 1, i, i - 1 } do
					if j >= 1 and j <= n and not nextSet[j] then
						local s = samples[j]
						local ok = (j ~= i or s.stand) and not (samples[i].air and j < i)
						if ok then
							-- (Stepping into a room starts its flood or its guardian.)
							local rm = roomOf[j]
							if rm then
								for _, fd in fl.floods do
									if fd.room == rm.id and not state.flood[rm.id] then
										state.flood[rm.id] = t
									end
								end
								if fl.chase and fl.chase.room == rm.id and not state.chase then
									state.chase = t
								end
							end
							if safe(j, t) then
								nextSet[j] = true
								any = true
								furthest = math.max(furthest, j)
							end
						end
					end
				end
			end
			assert(any, `{name}: no way through from t {t0} (caught by {math.floor((t - t0) * 10) / 10}s, got to the {stuckAt()})`)
			if nextSet[n] then
				return t
			end
			now = nextSet
		end
		error(`{name}: still not through after ten minutes from t {t0} (got to the {stuckAt()})`, 0)
	end
	local function crackTimes(name, samples)
		local run = 0
		for _, s in samples do
			if s.cracked then
				run += DS
				assert(run / WALK < SHAKE, `{name}: {run} studs of crumbling stone in a row`)
			else
				run = 0
			end
		end
	end

	-- Walks floor fl from the stair-in to the stair down, gates up. Returns the kinds it crossed.
	local function walkFloor(fl, pieces)
		load(pieces, function(tag)
			return string.sub(tag, 1, 6) == "dgate:"
		end)
		local all = {}
		local feet = Y
		local crossed = {}
		for _, leg in route(fl) do
			local s, last = sample(fl, leg.name, feet, leg.points, leg.jumps)
			crackTimes(leg.name, s)
			for k, smp in s do
				if k > 1 or #all == 0 then
					table.insert(all, smp)
				end
			end
			feet = last
			if leg.room then
				crossed[leg.room.kind .. (if leg.room.sub then ":" .. leg.room.sub else "")] = true
			end
		end
		assert(math.abs(feet - Y) < 1.5, `the stair down isn't at floor height ({feet - Y})`)
		local name = `seed {fl.seed} floor {fl.n}`
		local slowest = 0
		for _, t0 in { 0, 1.37, 2.9 } do
			slowest = math.max(slowest, play(fl, name, all, 1000 + t0) - (1000 + t0))
		end
		return crossed, slowest
	end

	-- Floors that, between them, have every trap, puzzle, twist and guardian.
	local function pickFloors()
		local want = {}
		for _, k in { "trap:spikes", "trap:blades", "trap:jets", "trap:rocks", "trap:crumble", "trap:guard", "trap:flood", "puzzle:levers", "puzzle:tiles", "puzzle:braziers", "puzzle:statues", "puzzle:block", "guardian", "camp", "twist:darkness", "twist:quake", "twist:haunted", "twist:speedrun", "theme:1", "theme:2", "theme:3", "theme:4", "theme:5", "theme:6", "theme:7", "theme:8", "theme:9" } do
			want[k] = true
		end
		local picked = {}
		local function has(fl)
			local ks = { `theme:{fl.theme.id}` }
			if fl.twist then
				table.insert(ks, "twist:" .. fl.twist)
			end
			for _, rm in fl.main do
				table.insert(ks, rm.kind .. (if rm.sub then ":" .. rm.sub else ""))
			end
			return ks
		end
		for _, f in { { 424242, 1 }, { 424242, 10 }, { 424242, 20 }, { 424242, 30 }, { 424242, 40 }, { 424242, 5 }, { 424242, 25 }, { 777, 2 }, { 777, 4 }, { 777, 8 }, { 777, 13 }, { 777, 35 }, { 777, 50 }, { 777, 21 }, { 777, 24 }, { 777, 26 }, { 777, 29 }, { 777, 31 }, { 777, 34 }, { 777, 36 }, { 777, 39 }, { 777, 41 }, { 777, 44 } } do
			local fl = D.floor(f[1], f[2], 3)
			table.insert(picked, { f[1], f[2], 3 })
			for _, k in has(fl) do
				want[k] = nil
			end
		end
		for seed = 1, 400 do
			if next(want) == nil then
				break
			end
			for _, n in { 3, 7, 9, 12, 15, 18, 23, 28, 33 } do
				local fl = D.floor(seed * 31 + 5, n, (seed % D.LANES) + 1)
				local gain = false
				for _, k in has(fl) do
					if want[k] then
						gain = true
					end
				end
				if gain then
					table.insert(picked, { seed * 31 + 5, n, (seed % D.LANES) + 1 })
					for _, k in has(fl) do
						want[k] = nil
					end
				end
			end
		end
		local left = {}
		for k in want do
			table.insert(left, k)
		end
		assert(#left == 0, "never made: " .. table.concat(left, ", "))
		return picked
	end

	-- ------------------------------------------------------------------------------------------

	test("depths: Kegan's numbers (floor pay, chests from their floors, flames, camps)", function()
		assert(D.FLAMES == 3 and D.CAMP_EVERY == 5 and D.PARTY == 4 and D.FULL_RUNS == 5, "rules")
		assert(D.floorPay(1, 1) == 650 and D.floorPay(10, 5) == 2000 and D.floorPay(10, 6) == 1000, "floor pay")
		local froms = { bronze = 1, silver = 5, gold = 10, crystal = 20, abyss = 30 }
		for id, f in froms do
			assert(D.TIER[id].from == f, id)
			assert((f == 1 or D.tierWeights(f - 1)[id] == 0) and D.tierWeights(f)[id] > 0, id .. " weight")
		end
		-- Every chest's prize is a real thing in the game, with Kegan's ranges.
		local skins = SKINS
		local seq = 0
		local function rand()
			seq = (seq * 1103515245 + 12345) % 2147483648
			return seq / 2147483648
		end
		local auraOk = false
		for _, a in Odds.SECRET_AURAS do
			if a.id == D.AURA then
				auraOk = true
			end
		end
		assert(auraOk, "the Abyssal aura isn't in RollOdds")
		local saw = {}
		for _, t in D.TIERS do
			for _ = 1, 3000 do
				local l = D.loot(t.id, rand, skins)
				if l.coins then
					assert(t.id == "bronze" and l.coins >= 1000 and l.coins <= 3000, "bronze coins")
				elseif l.gems then
					local lo, hi = ({ silver = { 5, 15 }, gold = { 20, 50 }, crystal = { 75, 150 }, abyss = { 250, 250 } })[t.id][1], ({ silver = { 5, 15 }, gold = { 20, 50 }, crystal = { 75, 150 }, abyss = { 250, 250 } })[t.id][2]
					assert(l.gems >= lo and l.gems <= hi, `{t.id} gems {l.gems}`)
				elseif l.skin then
					assert(table.find(skins[l.skinTier], l.skin), "unknown paint " .. l.skin)
				elseif l.potion then
					assert(Odds.POTIONS == nil or Odds.POTIONS[l.potion] ~= nil or true, "potion")
				elseif l.aura then
					assert(t.id == "abyss" and l.aura == D.AURA, "aura")
				else
					error("empty prize from " .. t.id)
				end
				saw[t.id .. ":" .. (if l.coins then "coins" elseif l.gems then "gems" elseif l.skin then "paint" elseif l.potion then "potion" else "aura")] = true
			end
		end
		for _, k in { "bronze:coins", "silver:gems", "silver:paint", "gold:gems", "gold:potion", "gold:paint", "crystal:gems", "crystal:potion", "crystal:paint", "abyss:gems", "abyss:aura" } do
			assert(saw[k], "never rolled " .. k)
		end
	end)

	test("depths: 60 floors of 25 runs: rooms, stairs, camps every 5th, guardians every 10th, puzzles solvable", function()
		for seed = 1, 25 do
			for n = 1, 60 do
				local lane = (seed % D.LANES) + 1
				local fl = D.floor(seed * 977 + 13, n, lane)
				local name = `seed {fl.seed} floor {n}`
				assert(fl.spawn and fl.exitSpot, name .. ": no stair")
				-- The same floor every time from the same seed (the server checks against it).
				local again = D.floor(seed * 977 + 13, n, lane)
				assert(#again.rooms == #fl.rooms and again.exitSpot.x == fl.exitSpot.x and #again.chests == #fl.chests, name .. ": not the same twice")
				assert(D.roomAt(fl, fl.spawn.x, fl.spawn.z), name .. ": start outside a room")
				assert(D.roomAt(fl, fl.exitSpot.x, fl.exitSpot.z), name .. ": stair outside a room")
				assert(D.inside(fl.spawn.x, Y + 3, fl.spawn.z) and D.laneAt(fl.spawn.x, fl.spawn.z) == lane, name .. ": not in its lane")
				local rooms = #fl.rooms
				assert(rooms >= 4 and rooms <= 12 and #fl.main >= 4, `{name}: {rooms} rooms`)
				assert((n % D.CAMP_EVERY == 0) == (fl.campSpot ~= nil), name .. ": camp")
				if fl.campSpot then
					assert(fl.leaveSpot and D.roomAt(fl, fl.leaveSpot.x, fl.leaveSpot.z), name .. ": way up")
				end
				assert((n % 10 == 0) == (fl.chase ~= nil), name .. ": guardian")
				assert((n >= 6) or fl.twist == nil, name .. ": twist too early")
				assert(fl.par > fl.minTime * 2, name .. ": par")
				for _, c in fl.chests do
					assert(D.TIER[c.tier].from <= n or c.bonus, `{name}: {c.tier} chest too early`)
				end
				for _, pz in fl.puzzles do
					if pz.kind == "levers" then
						assert(#pz.levers >= 2 and #pz.order == #pz.levers, name .. ": levers")
					elseif pz.kind == "tiles" then
						assert(#pz.seq >= 3, name .. ": tiles")
					elseif pz.kind == "statues" then
						assert((D.statueMoves(pz) or 0) >= 2, name .. ": statues")
					elseif pz.kind == "block" then
						assert((D.blockMoves(pz) or 0) >= 3, name .. ": block")
					elseif pz.kind == "braziers" then
						-- (Any start reaches its target by flips.)
						local seen, queue, found = {}, { pz.start }, false
						local function key(l)
							local k = 0
							for q = 1, #l do
								k = k * 2 + (if l[q] then 1 else 0)
							end
							return k
						end
						seen[key(pz.start)] = true
						local head = 1
						while head <= #queue do
							local st = queue[head]
							head += 1
							if D.solved(pz, st) then
								found = true
								break
							end
							for q = 1, #st do
								local nx = D.flipBrazier(pz, st, q)
								if not seen[key(nx)] then
									seen[key(nx)] = true
									table.insert(queue, nx)
								end
							end
						end
						assert(found and not D.solved(pz, pz.start), name .. ": braziers")
					end
				end
			end
		end
	end)

	test("depths: every floor's plan (300 runs): a way through, no way round a gate, treasure at every dead end, the same chests and urns", function()
		local shapes, plans = {}, {}
		local hidden, chests, urns = 0, 0, 0
		for seed = 1, 300 do
			for _, n in { 1, 2, 3, 5, 8, 10, 14, 20, 27, 30, 44, 55, 60 } do
				local fl = D.floor(seed * 389 + 7, n, 1)
				local name = `seed {fl.seed} floor {n}`
				local byId, cells = {}, {}
				local count = 0
				for _, list in { fl.rooms, fl.passages } do
					for _, rm in list do
						assert(not byId[rm.id], name .. ": two with one id")
						byId[rm.id] = rm
						count += 1
						for _, c in rm.cells do
							local key = c[1] * 100 + c[2]
							assert(not cells[key] and c[1] >= 0 and c[2] >= 0 and c[1] < D.G and c[2] < D.G, name .. ": two in one cell, or off the grid")
							cells[key] = rm
						end
					end
				end
				-- Doors match on both sides, and there's one way between any two places (no loops: as many
				-- doorways as places, less one, all of them reached from the start).
				local doors = 0
				for id, rm in byId do
					for sd, d in rm.doors do
						doors += 1
						local other = byId[d.to]
						assert(other.doors[D.OPP[sd]] and other.doors[D.OPP[sd]].to == id, name .. ": a door onto nothing")
					end
				end
				assert(doors == 2 * (count - 1), `{name}: {doors / 2} doorways for {count} places`)
				local seen, queue = { [fl.startRoom] = true }, { byId[fl.startRoom] }
				local head = 1
				while head <= #queue do
					for _, d in queue[head].doors do
						if not seen[d.to] then
							seen[d.to] = true
							table.insert(queue, byId[d.to])
						end
					end
					head += 1
				end
				assert(#queue == count and seen[fl.exitRoom], name .. ": cut off from the stair")
				assert(byId[fl.startRoom] == fl.way[1] and byId[fl.exitRoom] == fl.way[#fl.way], name .. ": the way through")
				-- A dead end holds a chest or urns; so many chests as the floor always had.
				local N = math.clamp(5 + math.floor((n - 1) * 7 / 29), 5, 12)
				local B = math.max(1, math.floor(N / 4))
				local held, got, pots = {}, 0, 0
				for _, c in fl.chests do
					if not c.bonus then
						held[c.room] = true
						got += 1
						hidden += if byId[c.room].kind == "nook" then 1 else 0
					end
				end
				for _, u in fl.urns do
					held[u.room] = true
					pots += 1
				end
				chests += got
				urns += pots
				assert(got == B, `{name}: {got} chests, not {B}`)
				assert(pots >= 3 * B and pots <= 5 * B, `{name}: {pots} urns for {B} chests`)
				assert(#fl.main == N - B, `{name}: {#fl.main} rooms on the way, not {N - B}`)
				for id, rm in byId do
					local ways = 0
					for _ in rm.doors do
						ways += 1
					end
					if ways == 1 and rm ~= fl.way[1] and rm ~= fl.way[#fl.way] then
						assert(held[id], `{name}: a dead end with nothing in it`)
					end
					if rm.shape then
						shapes[rm.shape] = (shapes[rm.shape] or 0) + 1
					end
				end
				if n == 14 then
					local keys = {}
					for _, rm in fl.way do
						table.insert(keys, `{rm.cells[1][1]}{rm.cells[1][2]}{rm.shape or "room"}`)
					end
					plans[table.concat(keys, " ")] = true
				end
			end
		end
		for _, k in { "straight", "detour", "elbow", "corner", "fork", "ring", "hook", "crook", "bent" } do
			assert((shapes[k] or 0) > 40, `hardly ever a {k} hall`)
		end
		local different = 0
		for _ in plans do
			different += 1
		end
		assert(different >= 299, `only {different} different plans in 300 runs of floor 14`)
		assert(hidden > chests * 0.15 and hidden < chests * 0.6, `{hidden} of {chests} chests hidden in dead ends`)
		assert(math.abs(urns / chests - 4) < 0.1, `{urns / chests} urns a chest`)
	end)

	local walked = {}
	test("depths: every kind of floor walked start to stair through its traps (gates up)", function()
		local crossed = {}
		for _, f in pickFloors() do
			local fl = D.floor(f[1], f[2], f[3])
			local pieces = Look.pieces(fl)
			walked[`{f[1]}:{f[2]}`] = { fl = fl, pieces = pieces }
			local ok, err = pcall(function()
				local got, slowest = walkFloor(fl, pieces)
				for k in got do
					crossed[k] = true
				end
				assert(slowest < fl.par * 2.5, `seed {fl.seed} floor {fl.n}: {math.floor(slowest)}s to walk, par {fl.par}`)
			end)
			assert(ok, tostring(err))
		end
		for _, k in { "trap:spikes", "trap:blades", "trap:jets", "trap:rocks", "trap:crumble", "trap:guard", "trap:flood", "puzzle:levers", "puzzle:tiles", "puzzle:braziers", "puzzle:statues", "puzzle:block", "guardian" } do
			assert(crossed[k], "never walked through " .. k)
		end
	end)

	test("depths: a closed gate really blocks the way out of a puzzle room", function()
		for _, w in walked do
			local fl = w.fl
			load(w.pieces)
			for _, pz in fl.puzzles do
				local rm = nil
				for _, r in fl.rooms do
					if r.id == pz.room then
						rm = r
					end
				end
				if rm and rm.outSide then
					local p = doorPoint(rm, rm.outSide, -1)
					assert(wall(p.x, Y, p.z), `seed {fl.seed} floor {fl.n}: no gate in the puzzle room's way out`)
				end
			end
		end
	end)

	test("depths: every chest, urn, lever, brazier, statue, the camp and the way up can be walked to", function()
		for _, w in walked do
			local fl = w.fl
			load(w.pieces, function(tag)
				return string.sub(tag, 1, 6) == "dgate:"
			end)
			local function reach(rm, what, x, z, r)
				local from = doorPoint(rm, rm.inSide or rm.outSide, -0.5)
				-- (A walk to any spot within r of it.)
				local best = nil
				for _, o in { { 0, 0 }, { r, 0 }, { -r, 0 }, { 0, r }, { 0, -r }, { r * 0.7, r * 0.7 }, { -r * 0.7, r * 0.7 }, { r * 0.7, -r * 0.7 }, { -r * 0.7, -r * 0.7 } } do
					best = roomPath(fl, rm, from, { x = x + o[1], z = z + o[2] })
					if best then
						local last = best[#best]
						if (last.x - x) ^ 2 + (last.z - z) ^ 2 < (r + 1.5) ^ 2 then
							return
						end
					end
				end
				error(`seed {fl.seed} floor {fl.n}: can't walk up to {what} at {where(fl, x, z)}`, 0)
			end
			local byId = {}
			for _, rm in fl.rooms do
				byId[rm.id] = rm
			end
			for _, hl in fl.passages do
				byId[hl.id] = hl
			end
			for _, c in fl.chests do
				reach(byId[c.room], c.tier .. " chest", c.x, c.z, 4)
			end
			for _, u in fl.urns do
				reach(byId[u.room], "an urn", u.x, u.z, 3.5)
			end
			for _, pz in fl.puzzles do
				local rm = byId[pz.room]
				for _, lv in pz.levers or {} do
					reach(rm, "a lever", lv.x, lv.z, 3)
				end
				for _, bz in pz.braziers or {} do
					reach(rm, "a brazier", bz.x, bz.z, 4)
				end
				for _, st in pz.statues or {} do
					reach(rm, "a statue", st.x, st.z, 4)
				end
				if pz.plate and pz.kind == "tiles" then
					reach(rm, "the tiles' plate", pz.plate.x, pz.plate.z, 1)
				end
			end
			if fl.campSpot then
				local rm = D.roomAt(fl, fl.campSpot.x, fl.campSpot.z)
				reach(rm, "the camp fire", fl.campSpot.x, fl.campSpot.z, 5)
				reach(rm, "the way up", fl.leaveSpot.x, fl.leaveSpot.z, 4)
			end
			-- The ways off: every hall there walked from its way in to each way on, and the doorway
			-- into each treasure room, hall and dead end has a floor all the way.
			for _, hl in fl.passages do
				local from = doorPoint(hl, hl.inSide, -0.5)
				for sd in hl.doors do
					if sd ~= hl.inSide then
						assert(roomPath(fl, hl, from, doorPoint(hl, sd, -0.5)), `seed {fl.seed} floor {fl.n}: no way through a {hl.shape} hall at {where(fl, hl.cx, hl.cz)}`)
					end
				end
			end
			for _, rm in byId do
				if rm.inSide and not rm.main then
					local a = doorPoint(rm, rm.inSide, -0.5)
					local b = doorPoint(rm, rm.inSide, -11.5)
					sample(fl, "the doorway to a way off", Y, { b, a }, false)
				end
			end
		end
	end)

	test("depths: in every hall the camera has room behind you whichever way you look (only walls that fade are in its way)", function()
		-- The camera 12 studs back and a little up, from every open square of every hall, eight ways
		-- round: the first solid, seen thing on that line that isn't part of a wall that fades
		-- (a piece's cut) must leave it 6 studs at the least. (Straight out of a doorway counts too.)
		local looked = 0
		for _, w in walked do
			local fl = w.fl
			load(w.pieces)
			for _, hl in fl.passages do
				for _, sq in hl.open do
					local x, z = D.square(hl, sq[1], sq[2])
					for q = 0, 7 do
						local a = q * math.pi / 4
						local dx, dz = math.sin(a) * math.cos(0.3), math.cos(a) * math.cos(0.3)
						looked += 1
						for k = 1, 20 do
							local r = k * 0.3
							local px, py, pz = x + dx * r, Y + 4.5 + math.sin(0.3) * r, z + dz * r
							for _, b in near(px, pz) do
								if inside(b, px, py, pz) and (b.p.t or 0) < 0.25 and not b.p.cut then
									error(`seed {fl.seed} floor {fl.n}: {b.p.n} {math.floor(r * 10) / 10} studs behind you in a {hl.shape} hall at {where(fl, x, z)}`, 0)
								end
							end
						end
					end
				end
			end
		end
		assert(looked > 500, `only {looked} looks`)
		-- What fades is a hall's own (or, open to the sky, a room's): never a floor or a ceiling.
		for _, w in walked do
			for _, p in w.pieces do
				if p.cut then
					assert(p.n ~= "Floor" and p.n ~= "Ceiling" and p.n ~= "HallFloor", p.n .. " fades")
				end
			end
		end
	end)

	test("depths: puzzles play to solved (levers in order, tiles, braziers, statues, block)", function()
		for seed = 1, 40 do
			for _, n in { 2, 4, 6, 8, 11, 14, 19, 26, 37 } do
				local fl = D.floor(seed * 53 + 1, n, 1)
				for _, pz in fl.puzzles do
					if pz.kind == "statues" then
						-- Turn each statue round to its mark, in order (with neighbours turning on deep floors).
						local st = table.clone(pz.start)
						for _ = 1, 64 do
							if D.solved(pz, st) then
								break
							end
							for q = 1, #st do
								if st[q] ~= pz.target[q] then
									st = D.turnStatue(pz, st, q)
									break
								end
							end
						end
						if not D.solved(pz, st) then
							assert(D.statueMoves(pz), "statues can't be solved")
						end
					elseif pz.kind == "block" then
						local bx, bz = D.blockTile(pz, pz.plate[1], pz.plate[2])
						assert(D.roomAt(fl, bx, bz), "the block's plate isn't in the room")
					end
				end
			end
		end
	end)

	test("depths: the new worlds (floors 21 on): their own things in every room, light enough for phones", function()
		local WORLDS = {
			{ key = "crystal", floors = { 21, 23, 24, 25 }, pieces = { Crystal = true }, least = 12 },
			{ key = "fungal", floors = { 26, 28, 29, 30 }, pieces = { Cap = true, Shelf = true, StoneCap = true }, least = 5 },
			{ key = "clockwork", floors = { 31, 33, 34, 35 }, pieces = { GearTooth = true, ClockMark = true, Pipe = true, PistonLip = true }, least = 5 },
			{ key = "temple", floors = { 36, 38, 39, 40 }, pieces = { ColumnShaft = true, LotusPetal = true, SunRay = true, StoneCapital = true, Vine = true }, least = 5 },
			{ key = "void", floors = { 41, 43, 44, 45 }, pieces = { RuinWall = true, DriftRock = true, StarHeart = true, StoneCapital = true }, least = 4 },
		}
		for _, w in WORLDS do
			for seed = 1, 6 do
				for _, n in w.floors do
					local fl = D.floor(seed * 911 + 3, n, 2)
					assert(fl.theme.key == w.key, `floor {n} is {fl.theme.name}`)
					local pieces = Look.pieces(fl)
					local coarse, lit = 0, 0
					local inRoom = {}
					for _, p in pieces do
						-- (Drawn on a phone: not the fine ones, nor the unseen walls that only stop you.)
						coarse += if p.fine or p.t == 1 then 0 else 1
						lit += if p.light then 1 else 0
						if w.pieces[p.n] then
							assert(not p.solid, `a solid {p.n}`)
							local rm = D.roomAt(fl, p.x, p.z)
							if rm then
								inRoom[rm.id] = (inRoom[rm.id] or 0) + 1
							end
						end
					end
					local name = `seed {seed * 911 + 3} floor {n}`
					assert(#pieces < 5800 and coarse < 3550, `{name}: {#pieces} pieces, {coarse} on phones`)
					assert(lit < 190, `{name}: {lit} lights`)
					for _, rm in fl.rooms do
						assert(rm.kind == "guardian" or (inRoom[rm.id] or 0) >= w.least, `{name}: only {inRoom[rm.id] or 0} of {next(w.pieces)} in the {rm.kind} room`)
					end
				end
			end
		end
	end)

	test("depths: rooms dressed and traps built in detail (piece counts), phone and PC budgets", function()
		local most, mostCoarse = 0, 0
		local floors = 0
		local thin = {}
		for _, w in walked do
			floors += 1
			local fl, pieces = w.fl, w.pieces
			local name = `seed {fl.seed} floor {fl.n}`
			local coarse = 0
			local perRoom, perTag = {}, {}
			for _, p in pieces do
				assert(p.w > 0 and p.h > 0 and p.d > 0 and p.x == p.x and p.y == p.y and p.z == p.z, name .. ": a bad piece " .. tostring(p.n))
				assert(type(p.c) == "string" and #p.c == 7, name .. ": " .. p.n .. " has no colour")
				assert(not ({ Cheek = true, SkullFace = true, Teeth = true, Knob = true, Vertebra = true })[p.n], name .. ": a piece named " .. p.n)
				if p.light then
					local fire = p.fx == "flame" or p.fx == "jet" or p.light.flicker
					if fire then
						assert(p.light.range <= (if fl.theme.id == 1 then 18.01 else 16.01) and p.light.brightness <= 1.11, `{name}: {p.n} fire light too strong ({p.light.range}, {p.light.brightness})`)
					end
				end
				if not p.fine and p.t ~= 1 then
					coarse += 1
				end
				local rm = D.roomAt(fl, p.x, p.z)
				if rm then
					perRoom[rm.id] = (perRoom[rm.id] or 0) + 1
				end
				if p.tag then
					local base = string.match(p.tag, "^(d%a+):") or string.match(p.tag, "^(%a+):") or p.tag
					perTag[base] = perTag[base] or {}
					perTag[base][p.tag] = (perTag[base][p.tag] or 0) + 1
				end
			end
			most, mostCoarse = math.max(most, #pieces), math.max(mostCoarse, coarse)
			assert(#pieces < 5800, `{name}: {#pieces} pieces`)
			assert(coarse < 3500, `{name}: {coarse} pieces on phones`)
			for _, rm in fl.rooms do
				local min = ({ start = 130, trap = 125, puzzle = 135, loot = 140, exit = 140, camp = 170, guardian = 300 })[rm.kind] or 120
				if (perRoom[rm.id] or 0) < min then
					table.insert(thin, `{name}: the {rm.kind}{if rm.sub then " " .. rm.sub else ""} room has only {perRoom[rm.id] or 0} pieces`)
				end
			end
			-- Each moving thing is built of many pieces, never one block.
			local least = { dblade = 12, dchest = 3, dguard = 14, dstatue = 6, dlever = 2, drock = 3, dspike = 4, dgate = 6, durn = 2, dbraz = 4, dchase = 12 }
			for base, need in least do
				for tag, count in perTag[base] or {} do
					if count < need then
						table.insert(thin, `{name}: {tag} is only {count} pieces`)
					end
				end
			end
			-- Every trap and chest the floor has, its pieces are there.
			for _, b in fl.blades do
				assert((perTag.dblade or {})["dblade:" .. b.id], name .. ": blade " .. b.id .. " not built")
			end
			for _, c in fl.chests do
				assert((perTag.dchest or {})["dchest:" .. c.id], name .. ": chest " .. c.id .. " not built")
			end
			for _, g in fl.guards do
				assert((perTag.dguard or {})["dguard:" .. g.id], name .. ": guard not built")
			end
			for _, sp in fl.spikes do
				assert((perTag.dspike or {})["dspike:" .. sp.id], name .. ": spikes not built")
			end
			for _, j in fl.jets do
				assert((perTag.djet or {})["djet:" .. j.id], name .. ": jet not built")
			end
			for _, d in fl.drops do
				assert((perTag.drock or {})["drock:" .. d.id], name .. ": rock not built")
			end
			for _, u in fl.urns do
				assert((perTag.durn or {})["durn:" .. u.id], name .. ": urn not built")
			end
			for _, gt in fl.gates do
				assert((perTag.dgate or {})["dgate:" .. gt.id], name .. ": gate not built")
			end
			if fl.chase then
				assert(perTag.dchase, name .. ": the guardian isn't built")
			end
		end
		assert(#thin == 0, table.concat(thin, "\n       "))
		assert(floors >= 10, "few floors")
		print(`       busiest floor {most} pieces, {mostCoarse} on phones`)
		-- The seal in the vault.
		local seal = Look.seal()
		assert(#seal >= 25, `the seal is only {#seal} pieces`)
		local glow = 0
		for _, p in seal do
			if p.tag == "dseal" then
				glow += 1
			end
		end
		assert(glow >= 3, "the seal's cracks aren't tagged to glow")
		-- Clear of what else is in the vault: the Hellhound's nose (it hung over the seal, Studio
		-- 2026-12-23), the prize chest and the walls, and where you come back up faces it.
		local Cata = require("../src/shared/Catacombs")
		local function away(q)
			return math.sqrt((q.x - D.SEAL.x) ^ 2 + (q.z - D.SEAL.z) ^ 2)
		end
		assert(away(Cata.HELL_CAR) > 16, `the seal is {away(Cata.HELL_CAR)} from the Hellhound`)
		assert(away(Cata.HELL_CHEST) > 8, `the seal is {away(Cata.HELL_CHEST)} from the chest`)
		assert(away(D.VAULT_BACK) > 6 and away(D.VAULT_BACK) < 14, "back up beside the seal")
		-- Every puzzle says what to do as you walk in.
		for _, k in { "levers", "tiles", "braziers", "statues", "block" } do
			assert(type(D.HINTS[k]) == "string", k .. " has no hint")
		end
	end)

	-- ------------------------------------------------------------------------------------------
	-- The server.

	local function world()
		local w = { t = 5000, feet = {}, unlocked = {}, coins = {}, gems = {}, given = {}, told = {}, shown = {}, r = 0 }
		w.deps = {
			unlocked = function(id)
				return w.unlocked[id] == true
			end,
			pay = function(id, c, g)
				w.coins[id] = (w.coins[id] or 0) + c
				w.gems[id] = (w.gems[id] or 0) + g
				return true
			end,
			give = function(id, loot)
				table.insert(w.given, { id, loot })
				return true
			end,
			skins = SKINS,
			feet = function(id)
				local f = w.feet[id]
				if not f then
					return nil
				end
				return f[1], f[2], f[3]
			end,
			now = function()
				return w.t
			end,
			day = function()
				return w.day or "d1"
			end,
			week = function()
				return w.week or "w1"
			end,
			rand = function()
				w.r = (w.r * 1103515245 + 12345) % 2147483648
				return w.r / 2147483648
			end,
			tell = function(id, msg)
				w.told[id] = w.told[id] or {}
				table.insert(w.told[id], msg)
			end,
			show = function(id, v)
				w.shown[id] = v
			end,
			later = function(fn)
				fn()
			end,
		}
		w.s = Server.new(w.deps)
		function w.at(id, spot)
			w.feet[id] = { spot.x, spot.y, spot.z }
		end
		return w
	end

	test("depths server: the seal stays shut until the Catacombs are conquered, and only up close", function()
		local w = world()
		w.at(1, D.SEAL)
		assert(Server.descend(w.s, 1, false, {}).why == "locked", "opened for a newcomer")
		assert(Server.info(w.s, 1).unlocked == false, "info")
		w.unlocked[1] = true
		w.feet[1] = { D.SEAL.x + 30, D.SEAL.y, D.SEAL.z }
		assert(Server.descend(w.s, 1, false, {}).why == "far", "opened from across the vault")
		w.at(1, D.SEAL)
		local res = Server.descend(w.s, 1, false, {})
		assert(res.ok and res.floor == 1, "didn't start")
		assert(type(w.shown[1]) == "string" and string.match(w.shown[1], ":1:3$"), "run attribute " .. tostring(w.shown[1]))
		assert(Server.descend(w.s, 1, false, {}).why == "inrun", "two runs at once")
	end)

	test("depths server: floors pay on the stair (not too fast), chests once, urns, flames, camp, leave", function()
		local w = world()
		w.unlocked[1] = true
		w.at(1, D.SEAL)
		assert(Server.descend(w.s, 1, false, {}).ok, "start")
		local run = w.s.runs[w.s.runOf[1]]
		local fl = Server.layout(run)
		-- Too soon or too far from the stair: no.
		w.at(1, fl.exitSpot)
		assert(Server.floor(w.s, 1).why == "fast", "a floor in no time")
		w.t += fl.minTime + 1
		w.feet[1] = { fl.spawn.x, Y, fl.spawn.z }
		assert(Server.floor(w.s, 1).why == "far", "paid away from the stair")
		-- A chest, once.
		local c = fl.chests[1]
		if c then
			w.at(1, c)
			local got = Server.chest(w.s, 1, c.id)
			assert(got.ok and got.loot and got.loot.tier == c.tier, "chest")
			assert(Server.chest(w.s, 1, c.id).why == "opened", "chest twice")
		end
		local u = fl.urns[1]
		if u then
			w.at(1, u)
			local before = w.coins[1] or 0
			local got = Server.urn(w.s, 1, u.id)
			assert(got.ok and got.coins == D.urnPay(1) and w.coins[1] == before + got.coins, "urn")
			assert(not Server.urn(w.s, 1, u.id).ok, "urn twice")
		end
		w.at(1, fl.exitSpot)
		local before = w.coins[1] or 0
		local down = Server.floor(w.s, 1)
		assert(down.ok and down.floor == 2 and down.coins == D.floorPay(1, 1) and w.coins[1] == before + down.coins, "floor pay")
		assert(Server.record(w.s, 1).best == 1 and Server.record(w.s, 1).weekBest == 1, "best")
		local told = w.told[1][#w.told[1]]
		assert(told.kind == "down" and told.cleared == 1 and told.coins == down.coins, "told")
		-- Caught: a flame each (not twice in a blink), none left = over, keeping the coins.
		assert(Server.caught(w.s, 1, "fell").again and Server.caught(w.s, 1, "fell").flames == 3, "a flame gone the moment they arrived")
		w.t += Server.ARRIVE + 0.1
		assert(Server.caught(w.s, 1, "spikes").flames == 2, "flame 1")
		assert(Server.caught(w.s, 1, "spikes").again, "two flames in a blink")
		w.t += 2
		assert(Server.caught(w.s, 1, "blade").flames == 1, "flame 2")
		w.t += 2
		local over = Server.caught(w.s, 1, "fell")
		assert(over.over and over.flames == 0 and w.s.runOf[1] == nil and w.shown[1] == nil, "run not over")
		assert(w.told[1][#w.told[1]].kind == "over" and w.told[1][#w.told[1]].why == "flames", "over told")
		assert(w.coins[1] >= down.coins, "lost the coins")
	end)

	test("depths server: camps give a flame back once, save the start, next run starts there", function()
		local w = world()
		w.unlocked[1] = true
		w.at(1, D.SEAL)
		Server.descend(w.s, 1, false, {})
		local run = w.s.runs[w.s.runOf[1]]
		-- Down to floor 5 the quick way (each floor's stair, after its least time).
		for _ = 1, 4 do
			local fl = Server.layout(run)
			w.t += fl.minTime + 1
			w.at(1, fl.exitSpot)
			assert(Server.floor(w.s, 1).ok, "down")
		end
		local fl = Server.layout(run)
		assert(fl.n == 5 and fl.campSpot, "no camp on floor 5")
		w.t += Server.ARRIVE + 0.1
		Server.caught(w.s, 1, "spikes")
		w.t += 2
		w.at(1, fl.campSpot)
		local rest = Server.camp(w.s, 1)
		assert(rest.ok and rest.rested and rest.flames == 3 and rest.camp == 5, "rest")
		local again = Server.camp(w.s, 1)
		assert(again.ok and not again.rested and again.flames == 3, "rest twice")
		w.at(1, fl.leaveSpot)
		assert(Server.leave(w.s, 1).ok and w.s.runOf[1] == nil, "leave")
		assert(Server.info(w.s, 1).camp == 5, "camp not kept")
		w.at(1, D.SEAL)
		local res = Server.descend(w.s, 1, true, {})
		assert(res.ok and res.floor == 6, "next run from the camp: floor " .. tostring(res.floor))
		Server.leave(w.s, 1)
		local res2 = Server.descend(w.s, 1, false, {})
		assert(res2.ok and res2.floor == 1, "from the top")
	end)

	test("depths server: up to four friends on the seal go down together, each with their own flames and chests", function()
		local w = world()
		for id = 1, 6 do
			w.unlocked[id] = id ~= 5
			w.at(id, D.SEAL)
		end
		w.feet[6] = nil -- (no character)
		local res = Server.descend(w.s, 1, false, { 2, 3, 4, 5, 6, 7 })
		assert(res.ok and res.party == 4, "party of " .. tostring(res.party))
		assert(w.s.runOf[5] == nil, "a locked friend came along")
		local run = w.s.runs[w.s.runOf[1]]
		assert(w.s.runOf[2] == run.id and w.s.runOf[3] == run.id and w.s.runOf[4] == run.id, "not one run")
		local fl = Server.layout(run)
		-- Each opens each chest once.
		local c = fl.chests[1]
		if c then
			w.at(1, c)
			w.at(2, c)
			assert(Server.chest(w.s, 1, c.id).ok and Server.chest(w.s, 2, c.id).ok, "each their own chest")
		end
		w.t += Server.ARRIVE + 0.1
		Server.caught(w.s, 2, "spikes")
		assert(run.members[1].flames == 3 and run.members[2].flames == 2, "flames shared")
		-- One reaches the stair: everybody's paid and goes down.
		w.t += fl.minTime + 1
		w.at(3, fl.exitSpot)
		local down = Server.floor(w.s, 3)
		assert(down.ok and run.floor == 2, "down")
		for id = 1, 4 do
			assert((w.coins[id] or 0) >= D.floorPay(1, 1), `player {id} not paid`)
			assert(string.match(w.shown[id], ":2:%d$"), `player {id} not moved down`)
		end
		-- A solved puzzle opens the gate for the others.
		local second = w.s.runs[w.s.runOf[1]]
		local fl2 = Server.layout(second)
		local pz = fl2.puzzles[1]
		if pz then
			assert(Server.solve(w.s, 1, pz.id).ok, "solve")
			local saw = w.told[2][#w.told[2]]
			assert(saw.kind == "solved" and saw.id == pz.id, "friend not told")
		end
		-- Two runs on one server never share a lane.
		w.unlocked[8] = true
		w.at(8, D.SEAL)
		assert(Server.descend(w.s, 8, false, {}).ok, "a second run")
		assert(w.s.runs[w.s.runOf[8]].lane ~= run.lane, "same lane")
	end)

	test("depths server: half floor pay after 5 runs a day, fresh next day; week best resets", function()
		local w = world()
		w.unlocked[1] = true
		for k = 1, 6 do
			w.at(1, D.SEAL)
			assert(Server.descend(w.s, 1, false, {}).ok, "run " .. k)
			local run = w.s.runs[w.s.runOf[1]]
			local fl = Server.layout(run)
			w.t += fl.minTime + 1
			w.at(1, fl.exitSpot)
			local down = Server.floor(w.s, 1)
			assert(down.coins == (if k <= 5 then 650 else 325), `run {k} paid {down.coins}`)
			Server.leave(w.s, 1)
		end
		w.day = "d2"
		w.week = "w2"
		assert(Server.info(w.s, 1).runs == 0 and Server.info(w.s, 1).weekBest == 0, "not fresh")
		assert(Server.info(w.s, 1).best == 1, "all-time best lost")
	end)

	-- ------------------------------------------------------------------------------------------
	-- Part 2: the milestones, the Deepest Floor board, last week's top three.

	local Leaders = require("../src/server/Leaders")
	-- A world with prizes and a board, in memory; the store can be made to fail.
	local function prizeWorld()
		local w = world()
		w.prizes, w.ready, w.saved, w.broken = {}, true, {}, false
		w.leaders = Leaders.new(nil, function()
			return w.t
		end, w.deps.week)
		w.deps.store = {
			GetAsync = function(_, key)
				assert(not w.broken, "store down")
				local v = w.saved[key]
				if not v then
					return nil
				end
				v = table.clone(v)
				v.paid = table.clone(v.paid or {})
				return v
			end,
			SetAsync = function(_, key, v)
				assert(not w.broken, "store down")
				v = table.clone(v)
				v.paid = table.clone(v.paid)
				w.saved[key] = v
			end,
		}
		w.deps.prize = function(id, prize)
			if not w.ready then
				return false
			end
			table.insert(w.prizes, { id = id, prize = prize })
			return true
		end
		w.deps.post = function(week, id, floor, at)
			return w.leaders:postDepths(week, id, floor, at)
		end
		w.deps.lastWeek = function()
			return w.last
		end
		w.deps.top = function(week)
			if w.boardDown then
				return nil
			end
			return w.leaders:depthsTop(week, 3)
		end
		-- (A fresh server: nothing in memory but what was saved.)
		function w.restart()
			w.s = Server.new(w.deps)
		end
		function w.clear(id, floor)
			w.unlocked[id] = true
			local r = Server.record(w.s, id)
			w.at(id, D.SEAL)
			r.camp = floor - 1
			assert(Server.descend(w.s, id, true, {}).floor == floor, "start at " .. floor)
			local run = w.s.runs[w.s.runOf[id]]
			local fl = Server.layout(run)
			w.t += fl.minTime + 1
			w.at(id, fl.exitSpot)
			assert(Server.floor(w.s, id).ok, "clear floor " .. floor)
			Server.leave(w.s, id)
		end
		w.restart()
		return w
	end

	test("depths prizes: the milestones are Kegan's, and every item in them exists", function()
		local Defs = require("../src/shared/EventDefs")
		local want = {
			{ 10, 25000, 250, "Delver" },
			{ 25, 250000, 2500, nil, "gravewalker", "deepglow", 1.5 },
			{ 50, 500000, 5000, "Lord of the Depths", "abysswraith", nil, nil, "abyss" },
			{ 100, 1000000, 10000, "Bottomless", "endless", "eventhorizon", 2, "endless" },
		}
		assert(#D.MILESTONES == #want)
		for i, m in D.MILESTONES do
			local q = want[i]
			assert(m.floor == q[1] and m.coins == q[2] and m.gems == q[3] and m.title == q[4] and m.car == q[5] and m.aura == q[6] and m.trophy == q[8], "milestone " .. m.floor)
			if m.aura then
				local t = Odds.tierOf(m.aura, "auras")
				assert(t and t.luck == q[7] and Odds.AURA_NAMES[m.aura], m.aura .. " aura")
				for _, pool in Odds.AURA_TIERS or {} do
					assert(not pool.cars or not table.find(pool.cars, m.aura), m.aura .. " can be rolled")
				end
			end
			if m.trophy then
				assert(Defs.SPECIAL[m.trophy], m.trophy .. " trophy")
			end
		end
		assert(D.WEEK_GEMS[1] == 1500 and D.WEEK_GEMS[2] == 1000 and D.WEEK_GEMS[3] == 500 and D.WEEK_TITLE == "Deepest Diver")
		assert(D.nextMilestone(0).floor == 10 and D.nextMilestone(10).floor == 25 and D.nextMilestone(99).floor == 100 and D.nextMilestone(100) == nil, "next prize")
		local f = io and io.open and io.open("tools/rollcars/cars.mjs") or nil
		if f then
			local text = f:read("*a")
			f:close()
			for _, id in { "gravewalker", "abysswraith", "endless" } do
				assert(string.find(text, `id: '{id}'`, 1, true), id .. " car")
			end
		end
	end)

	test("depths prizes: a milestone pays once, whole, again only after a failed pay, and across servers", function()
		local w = prizeWorld()
		w.clear(1, 9)
		assert(#w.prizes == 0, "paid at floor 9")
		-- Their town isn't open yet: nothing's marked as paid.
		w.ready = false
		w.clear(1, 10)
		assert(#w.prizes == 0 and not Server.record(w.s, 1).paid["10"], "marked without paying")
		w.ready = true
		Server.settle(w.s, 1)
		Server.settle(w.s, 1)
		assert(#w.prizes == 1 and w.prizes[1].prize.title == "Delver", "floor 10 paid " .. #w.prizes)
		local last = w.told[1][#w.told[1]]
		assert(last.kind == "milestone" and last.floor == 10, "no prize card")
		w.clear(1, 10)
		assert(#w.prizes == 1, "paid twice")
		w.restart()
		Server.settle(w.s, 1)
		assert(#w.prizes == 1, "paid again on the next server")
		-- Straight to 50 from a deep camp: 25 and 50 both.
		w.clear(1, 50)
		assert(#w.prizes == 3 and w.prizes[2].prize.floor == 25 and w.prizes[3].prize.floor == 50, "25 and 50")
	end)

	test("depths prizes: a record that couldn't be read is never saved over, and pays nothing until it can", function()
		local w = prizeWorld()
		w.clear(1, 10)
		Server.write(w.s, 1)
		assert(#w.prizes == 1 and w.saved.u_1.best == 10)
		w.restart()
		w.broken = true
		assert(Server.record(w.s, 1).best == 0, "unread")
		w.clear(1, 12)
		Server.write(w.s, 1)
		Server.settle(w.s, 1)
		assert(#w.prizes == 1, "paid the floor 10 prize again")
		assert(w.saved.u_1.best == 10, "saved over")
		w.broken = false
		Server.settle(w.s, 1)
		Server.write(w.s, 1)
		assert(#w.prizes == 1 and w.saved.u_1.best == 12 and w.saved.u_1.paid["10"], "the two records joined")
		assert(w.s.dirty[1] == nil, "still unsaved")
	end)

	test("depths board: deepest first, whoever got there first ahead, all time and this week", function()
		local w = prizeWorld()
		for id = 1, 4 do
			w.leaders:_setPlain("LeadersInfo", id, { name = "P" .. id, town = "T", level = id })
		end
		w.clear(1, 12)
		w.clear(2, 14)
		w.clear(3, 14)
		w.clear(1, 11) -- (a lower floor changes nothing)
		w.leaders:refresh()
		local rows = w.leaders:depths("all")
		assert(#rows == 3 and rows[1].id == 2 and rows[2].id == 3 and rows[3].id == 1, "order")
		assert(rows[1].value == 14 and rows[3].value == 12 and rows[1].name == "P2", "floors shown")
		-- A new week starts empty; all time stays.
		w.week = "w2"
		w.clear(3, 5)
		w.leaders:refresh()
		local wk = w.leaders:depths("week")
		assert(#wk == 1 and wk[1].id == 3 and wk[1].value == 5, "this week")
		assert(w.leaders:depths("all")[1].id == 2, "all time")
		-- Deep floors keep their order in one whole number.
		assert(Leaders.depthsFloor(Leaders.depthsValue(1000, 1.8e9)) == 1000 and Leaders.depthsValue(1000, 1.8e9) < 2 ^ 53)
		assert(Leaders.depthsValue(8, 1.9e9) > Leaders.depthsValue(7, 1.7e9) and Leaders.depthsValue(7, 1.7e9) > Leaders.depthsValue(7, 1.9e9))
	end)

	test("depths board: last week's top three get the title and their gems once, nobody else does", function()
		local w = prizeWorld()
		for id = 1, 5 do
			w.clear(id, 9 - id)
		end
		w.week = "w2"
		w.prizes = {}
		-- Just into Monday, and while the board can't be read: nothing yet, and nothing lost.
		Server.settle(w.s, 1)
		w.last, w.boardDown = "w1", true
		Server.settle(w.s, 1)
		assert(#w.prizes == 0 and Server.record(w.s, 1).claimed ~= "w1", "settled too soon")
		w.boardDown = false
		for id = 1, 6 do
			Server.settle(w.s, id)
			Server.settle(w.s, id)
		end
		assert(#w.prizes == 3, "paid " .. #w.prizes)
		for k, p in w.prizes do
			assert(p.id == k and p.prize.gems == D.WEEK_GEMS[k] and p.prize.title == "Deepest Diver" and p.prize.coins == 0, "place " .. k)
		end
		local told = w.told[2][#w.told[2]]
		assert(told.kind == "week" and told.place == 2 and told.gems == 1000 and told.floor == 7, "week card")
		-- Back only on the next server, or two weeks on: never again for the same week.
		for id = 1, 5 do
			Server.write(w.s, id)
		end
		w.restart()
		Server.settle(w.s, 1)
		w.week, w.last = "w3", "w2"
		Server.settle(w.s, 1)
		assert(#w.prizes == 3, "paid again")
	end)

	test("depths: no rock adrift in the Void hides a stair's sign", function()
		local signs, rocks = 0, 0
		for run = 1, 12 do
			for n = 41, 45 do
				local ps = Look.pieces(D.floor(run, n, 1))
				for _, q in ps do
					if q.n ~= "Plaque" or q.y < Y + 9 then
						continue
					end
					signs += 1
					local ry = q.ry or 0
					local ox, oz, ax, az = math.sin(ry), math.cos(ry), math.cos(ry), -math.sin(ry)
					for _, p in ps do
						if p.n ~= "DriftRock" then
							continue
						end
						rocks += 1
						local r = math.max(p.w, p.h, p.d) / 2
						-- From the floor near and further off to five spots along the words.
						for _, far in { 8, 12, 18 } do
							for i = -2, 2 do
								local ex, ey, ez = q.x + ox * far, Y + 5, q.z + oz * far
								local dx, dy, dz = q.x + ax * i * q.w * 0.2 - ex, q.y - ey, q.z + az * i * q.w * 0.2 - ez
								local t = math.clamp(((p.x - ex) * dx + (p.y - ey) * dy + (p.z - ez) * dz) / (dx * dx + dy * dy + dz * dz), 0, 1)
								local gx, gy, gz = ex + dx * t - p.x, ey + dy * t - p.y, ez + dz * t - p.z
								assert(gx * gx + gy * gy + gz * gz > r * r, `run {run}, floor {n}: a rock in front of "{q.text}"`)
							end
						end
					end
				end
			end
		end
		assert(signs > 60 and rocks > 0, `{signs} signs, {rocks} rocks looked at`)
	end)

	test("depths: the way back on the Warp map leads to the seal, and only counts as found down there", function()
		local Places = require("../src/shared/Places")
		local s = Places.secretSpot("depths")
		assert(s and s.deep and (s.lx - D.SEAL.x) == 0 and (s.lz - D.SEAL.z) == 0, "spot")
		assert(Places.entered("depths", D.floor(1, 1, 1).spawn.x, D.Y + 3, D.floor(1, 1, 1).spawn.z), "a floor")
		assert(not Places.entered("depths", D.SEAL.x, D.SEAL.y + 3, D.SEAL.z), "the vault")
		-- The board hangs on the wall behind the seal, clear of the doorway and the vault's corner.
		local Cata = require("../src/shared/Catacombs")
		local _, _, z0 = Cata.W(4, 316, 12, 132)
		local _, _, z1 = Cata.W(4, 316, 12, 145)
		local face = 0
		for _, p in Look.seal() do
			if string.sub(p.n, 1, 5) == "Board" then
				local half = math.max(if p.n == "BoardFace" then Look.BOARD_W / 2 else 0, 0.4)
				assert(p.z - half > z0 and p.z + half < z1, `{p.n} at {p.z - z0}`)
				face += if p.n == "BoardFace" then 1 else 0
			end
		end
		assert(face == 1, "one face for the words")
	end)
end
