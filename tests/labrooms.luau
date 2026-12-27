--!nocheck
-- Tests for shared/LabRooms: the cliff lab's five experiments and its last run, each really driven
-- from its start to its core by a simple driver, on the rooms' own pieces.

local LabDrive = require("../src/shared/LabDrive")
local Rooms = require("../src/shared/LabRooms")
local Hall = require("../src/shared/CliffHall")

local V = vector.create
local DT = 1 / 60
local CELL = 24

-- A room's solid pieces as something to cast rays into (rays are short: only what's near is asked).
local function world(id, now)
	local cells = {}
	for _, p in Rooms.pieces(id) do
		if p.solid then
			local cy, sy = math.cos(p.ry or 0), math.sin(p.ry or 0)
			local cz, sz = math.cos(p.rz or 0), math.sin(p.rz or 0)
			local cx, sx = math.cos(p.rx or 0), math.sin(p.rx or 0)
			local function turn(x, y, z)
				y, z = y * cx - z * sx, y * sx + z * cx
				x, y = x * cz - y * sz, x * sz + y * cz
				return V(x * cy + z * sy, y, -x * sy + z * cy)
			end
			local b = { c = V(p.u, p.y, p.v), axes = { { turn(1, 0, 0), p.w / 2 }, { turn(0, 1, 0), p.h / 2 }, { turn(0, 0, 1), p.d / 2 } }, steel = p.steel, phase = p.phase, beat = p.tag and string.match(p.tag, "beat:(%a)") }
			local ru, rv = 12, 12
			for _, a in b.axes do
				ru += math.abs(a[1].X or a[1].x) * a[2]
				rv += math.abs(a[1].Z or a[1].z) * a[2]
			end
			for i = math.floor((p.u - ru) / CELL), math.floor((p.u + ru) / CELL) do
				for j = math.floor((p.v - rv) / CELL), math.floor((p.v + rv) / CELL) do
					local k = i * 1000 + j
					cells[k] = cells[k] or {}
					table.insert(cells[k], b)
				end
			end
		end
	end
	return function(from, way, colour)
		local best, normal, hit = 1, nil, nil
		for _, b in cells[math.floor(from.x / CELL) * 1000 + math.floor(from.z / CELL)] or {} do
			if b.phase == nil or b.phase ~= colour then
				local rel = from - b.c
				local lo, hi, n = -math.huge, math.huge, nil
				for _, e in b.axes do
					local o, d = vector.dot(rel, e[1]), vector.dot(way, e[1])
					if math.abs(d) < 1e-9 then
						if math.abs(o) > e[2] then
							lo = math.huge
							break
						end
					else
						local t1, t2, s = (-e[2] - o) / d, (e[2] - o) / d, -1
						if t1 > t2 then
							t1, t2, s = t2, t1, 1
						end
						if t1 > lo then
							lo, n = t1, e[1] * s
						end
						hi = math.min(hi, t2)
					end
				end
				if lo <= hi and lo >= 0 and lo < best then
					best, normal, hit = lo, n, b
				end
			end
		end
		if not hit then
			return nil
		end
		return { pos = from + way * best, normal = normal, steel = hit.steel and (hit.beat == nil or (Rooms.beat(hit.beat, now.t))) }
	end
end

local function begin(id, spot)
	local yaw = spot.yaw or 0
	return LabDrive.new(id, V(spot.u, spot.y, spot.v), V(math.sin(yaw), 0, math.cos(yaw)))
end
-- Steering toward a point: + is right.
local function toward(s, u, v, y)
	local right = vector.cross(s.grounded and s.fwd or s.head, s.up)
	local to = V(u, y or s.pos.y, v) - s.pos
	local side, ahead = vector.dot(to, right), vector.dot(to, s.grounded and s.fwd or s.head)
	return math.clamp(math.atan2(side, ahead) * 2.6 - s.feel.turn * 0.45, -1, 1)
end
local function drive(id, s, seconds, think, now)
	now = now or { t = 0 }
	local cast = world(id, now)
	for _ = 1, seconds / DT do
		now.t += DT
		local throttle, steer, action = think(s, now.t)
		if throttle == "done" then
			return now.t
		end
		LabDrive.step(s, DT, { throttle = throttle, steer = steer or 0, action = action == true }, cast)
		assert(s.pos.x == s.pos.x, "lost")
	end
	error(string.format("%s: not there after %d s: %.0f %.0f %.0f speed %.0f grounded %s", id, seconds, s.pos.x, s.pos.y, s.pos.z, s.feel.speed, tostring(s.grounded)))
end
local function hold(s, speed)
	return math.clamp((speed - s.feel.speed) / 5, -1, 1)
end
local function sayFell(id, s, check)
	if Rooms.fell(id, s.pos.x, s.pos.y, s.pos.z, check or 0) then
		error(string.format("%s: fell at %.0f %.0f %.0f", id, s.pos.x, s.pos.y, s.pos.z))
	end
end

return function(test)
	test("lab rooms: every room lies clear of the others, the hall and the world's floor, and holds its pieces", function()
		local L = require("../src/shared/Landscape").LAB
		for id, r in Rooms.ROOMS do
			assert(r.y + r.y0 - 30 > -470, id .. ": too deep")
			assert(r.y + r.y1 < L.floor - 60, id .. ": too near the ground")
			for other, q in Rooms.ROOMS do
				if other ~= id then
					local apart = r.x + r.u0 >= q.x + q.u1 or q.x + q.u0 >= r.x + r.u1 or r.y + r.y0 >= q.y + q.y1 or q.y + q.y0 >= r.y + r.y1 or r.z + r.v0 >= q.z + q.v1 or q.z + q.v0 >= r.z + r.v1
					assert(apart, id .. " runs into " .. other)
				end
			end
			for _, p in Rooms.pieces(id) do
				assert(p.w > 0 and p.h > 0 and p.d > 0 and p.u == p.u and p.y == p.y and p.v == p.v, id .. ": " .. p.n)
			end
			local s = Rooms.STARTS[id]
			assert(Rooms.where(Rooms.at(id, s.u, s.y + 3, s.v)) == id)
		end
		assert(Rooms.where(L.x, L.floor + 3, L.face + 100) == nil)
	end)

	test("lab rooms: Feather Field: all four rings in one jump, and a stop at the core", function()
		local s = begin("feather", Rooms.STARTS.feather)
		local got, was, best = {}, s.pos, 0
		local time = drive("feather", s, 20, function(s)
			sayFell("feather", s)
			local i = Rooms.ringed(was.x, was.y + 2.5, was.z, s.pos.x, s.pos.y + 2.5, s.pos.z)
			was = s.pos
			if i then
				got[i] = true
			end
			if Rooms.atCore("feather", s.pos.x, s.pos.y, s.pos.z) then
				return "done"
			end
			if s.pos.z < Rooms.PIT.to - 5 then
				-- (Lined up from the left, straight through all four.)
				return hold(s, 90), toward(s, Rooms.RINGS[1].u + (Rooms.RINGS[4].u - Rooms.RINGS[1].u) / (Rooms.RINGS[4].v - Rooms.RINGS[1].v) * (s.pos.z + 35 - Rooms.RINGS[1].v), s.pos.z + 35)
			end
			return hold(s, if s.grounded then 25 else 60), toward(s, 0, Rooms.PIT.far - 8)
		end)
		for i = 1, 4 do
			assert(got[i], "missed ring " .. i)
		end
	end)

	test("lab rooms: Feather Field: flat out, all four rings, gliding or not", function()
		for _, glide in { true, false } do
			local s = begin("feather", Rooms.STARTS.feather)
			local got, was = 0, s.pos
			drive("feather", s, 20, function(s)
				if Rooms.ringed(was.x, was.y + 2.5, was.z, s.pos.x, s.pos.y + 2.5, s.pos.z) then
					got += 1
				end
				was = s.pos
				if s.pos.z > Rooms.RINGS[4].v + 5 then
					return "done"
				end
				local at = Rooms.RINGS[1].u + (Rooms.RINGS[4].u - Rooms.RINGS[1].u) / (Rooms.RINGS[4].v - Rooms.RINGS[1].v) * (s.pos.z + 35 - Rooms.RINGS[1].v)
				return 1, toward(s, at, s.pos.z + 35), glide and s.pos.z > 25
			end)
			assert(got == 4, `{got} rings, gliding {glide}`)
		end
	end)

	test("lab rooms: Feather Field: too fast sails past the landing; the slabs are a slow way over", function()
		local s = begin("feather", Rooms.STARTS.feather)
		local ok = pcall(drive, "feather", s, 12, function(s)
			sayFell("feather", s)
			return if s.pos.z > 235 and s.grounded then "done" else 1, 0, s.pos.z > 25
		end)
		assert(not ok, "flat out with a glide should overshoot")
		s = begin("feather", { u = -44, y = 0, v = -50 })
		drive("feather", s, 30, function(s)
			sayFell("feather", s)
			return if s.pos.z > 200 and s.grounded then "done" else hold(s, 46), toward(s, -44, s.pos.z + 25)
		end)
	end)

	test("lab rooms: Magnet Mile: three laps of floor, wall and ceiling, past the plates that switch", function()
		local path = {}
		for _, p in Rooms.pieces("magnet") do
			if p.n == "SteelPlate" or p.n == "BeatPlate" then
				local a = p.rz
				table.insert(path, { at = V(p.u - math.sin(a), p.y + math.cos(a), p.v), beat = p.tag and string.sub(p.tag, 6), lane = p.n == "BeatPlate" and p.d < 20 })
				if path[#path].lane then
					path[#path].off = if p.tag and #path > 1 and path[#path - 1].off == -6 then 6 else -6
				end
			end
		end
		for try = 0, 3 do
			local s = begin("magnet", Rooms.STARTS.magnet)
			local now = { t = try * 1.17 }
			local k, long, was, from, side = 1, 0, s.pos, now.t, 0
			local off = 0
			local check = 0
			local finished = drive("magnet", s, 60, function(s, t)
				sayFell("magnet", s)
				for _, e in s.events do
					assert(e ~= "drop", string.format("let go at %.0f %.0f %.0f", s.pos.x, s.pos.y, s.pos.z))
				end
				check = Rooms.passed("magnet", s.pos.x, s.pos.y, s.pos.z, check)
				long += vector.magnitude(s.pos - was)
				was = s.pos
				while path[k + 1] and vector.magnitude(path[k].at - s.pos) < (if s.up.y < -0.95 and math.abs(s.pos.x) < 55 then 27 else 15) do
					k += 1
				end
				local go, votes, first = path[k], {}, nil
				local speed = 74
				-- Look down the road for plates that will be off as it gets there.
				for j = k, math.min(k + 9, #path) do
					local q = path[j]
					local far = vector.magnitude(q.at - s.pos)
					if q.beat and far < 90 then
						local on = Rooms.beat(q.beat, t + far / math.max(s.feel.speed, 20))
						if q.lane and first and math.abs(q.at.x - first) > 40 then
							break
						elseif q.lane then
							first = first or q.at.x
							votes[q.off] = (votes[q.off] or 0) + (if on then 1 else -6) / (far + 20)
						elseif not on or not Rooms.beat(q.beat, t + far / math.max(s.feel.speed, 20) + 0.4) or not Rooms.beat(q.beat, t + far / math.max(s.feel.speed, 20) - 0.2) or far < 34 and not (Rooms.beat(q.beat, t)) and s.feel.speed < 30 then
							speed = if far < 34 then 0 else 30
						end
					end
				end
				if votes[6] and (side == 0 or math.abs(votes[6] - (votes[-6] or 0)) > 0.002) then
					side = if votes[6] > (votes[-6] or 0) then 6 else -6
				elseif not votes[6] then
					side = 0
				end
				if first then
					speed = math.min(speed, 52)
				end
				off += math.clamp(side - off, -22 * DT, 22 * DT)
				if Rooms.atCore("magnet", s.pos.x, s.pos.y, s.pos.z) and check == 2 then
					return "done"
				end
				return hold(s, speed), toward(s, go.at.x, go.at.z + off - (go.off or 0), go.at.y)
			end, now)
			assert(long > 1300 and check == 2, `{long} studs, {check} checkpoints`)
			assert(finished - from < 40, "slow")
		end
	end)

	test("lab rooms: Magnet Mile: with nobody steering, the car follows its lane round the first lap", function()
		local s = begin("magnet", Rooms.STARTS.magnet)
		s.lead = function(q)
			return V(Rooms.lane(q.pos.x, q.pos.y, q.pos.z, q.up.x, q.up.y))
		end
		local over = false
		drive("magnet", s, 20, function()
			sayFell("magnet", s)
			for _, e in s.events do
				assert(e ~= "drop", string.format("let go at %.0f %.0f %.0f", s.pos.x, s.pos.y, s.pos.z))
			end
			over = over or s.up.y < -0.9
			return if over and s.up.y > 0.9 and s.pos.x > 0 then "done" else hold(s, 74)
		end)
	end)

	test("lab rooms: Bounce Shaft: nine ledges on held bounces, and never on plain ones", function()
		local function climb(held)
			local s = begin("bounce", Rooms.STARTS.bounce)
			local check, on = 0, 0
			local time = drive("bounce", s, 45, function(s)
				for _, e in s.events do
					if e == "bounce" or e == "bigbounce" then
						for i, l in Rooms.LEDGES do
							if math.abs(s.pos.y - l.y) < 1.5 then
								on = i
							end
						end
						check = Rooms.passed("bounce", s.pos.x, s.pos.y, s.pos.z, check)
					end
				end
				if Rooms.atCore("bounce", s.pos.x, s.pos.y, s.pos.z) then
					return "done"
				end
				local l = Rooms.LEDGES[math.min(on + 1, 9)]
				local far = math.sqrt((l.u - s.pos.x) ^ 2 + (l.v - s.pos.z) ^ 2)
				-- (Up beside it first, then over.)
				local over = s.pos.y > l.y - 4 or far > 23
				local st = toward(s, l.u, l.v)
				return if over and math.abs(st) < 0.7 then hold(s, math.min(far * 3, 40)) else hold(s, if far < 20 and not over then -16 else 0), st, held
			end)
			assert(check == 2, "both checkpoints")
			return time
		end
		climb(true)
		assert(not pcall(climb, false), "plain bounces shouldn't do it")
	end)

	test("lab rooms: Phase Maze: the shortest way is 20 rooms, all three colours, and there's no way to get stuck", function()
		local function look(c, r, dc, dr)
			local a, b, row
			if dc ~= 0 then
				a, row = math.min(c, c + dc), r
				if a < 0 or a > 4 then
					return "#"
				end
				b = string.sub(Rooms.EAST[row + 1], a + 1, a + 1)
			else
				a = math.min(r, r + dr)
				if a < 0 or a > 2 then
					return "#"
				end
				b = string.sub(Rooms.NORTH[a + 1], c + 1, c + 1)
			end
			return b
		end
		local arches = {}
		for _, a in Rooms.ARCHES do
			arches[a[1] .. "," .. a[2]] = a[3]
		end
		local function search(c0, r0, k0)
			local seen, queue = { [c0 .. "," .. r0 .. k0] = 0 }, { { c0, r0, k0 } }
			local i = 1
			while queue[i] do
				local c, r, k = queue[i][1], queue[i][2], queue[i][3]
				local n = seen[c .. "," .. r .. k]
				if c == 5 and r == 3 then
					return n, queue
				end
				for _, w in { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } do
					local e = look(c, r, w[1], w[2])
					if e == "." or e == k then
						local c2, r2 = c + w[1], r + w[2]
						-- (An arch in a room may be driven round or through.)
						for _, k2 in { k, arches[c2 .. "," .. r2] or k } do
							local key = c2 .. "," .. r2 .. k2
							if not seen[key] then
								seen[key] = n + 1
								table.insert(queue, { c2, r2, k2 })
							end
						end
					end
				end
				i += 1
			end
			return nil, queue
		end
		local n, all = search(0, 0, "-")
		assert(n == 20, "shortest way " .. tostring(n))
		for _, q in all do
			assert(search(q[1], q[2], q[3]), `stuck in room {q[1]},{q[2]} with {q[3]}`)
		end
	end)

	test("lab rooms: Phase Maze: driven through its walls and arches to the core", function()
		local way = { { 0, 0 }, { 0, 1 }, { 0, 2 }, { 0, 1 }, { 1, 1 }, { 2, 1 }, { 3, 1 }, { 3, 0 }, { 2, 0 }, { 2, 1 }, { 1, 1 }, { 1, 2 }, { 1, 3 }, { 2, 3 }, { 3, 3 }, { 4, 3 }, { 4, 2 }, { 4, 1 }, { 5, 1 }, { 5, 2 }, { 5, 3 } }
		local s = begin("phase", Rooms.STARTS.phase)
		local k, back, time0 = 1, 0, 0
		local time = drive("phase", s, 90, function(s)
			if Rooms.atCore("phase", s.pos.x, s.pos.y, s.pos.z) then
				return "done"
			end
			local u, v = (way[k][1] - 2.5) * Rooms.CELL, way[k][2] * Rooms.CELL
			for _, a in Rooms.ARCHES do
				if math.abs(s.pos.x - (a[1] - 2.5) * Rooms.CELL) < 6 and math.abs(s.pos.z - a[2] * Rooms.CELL) < 6 then
					s.colour = Rooms.PHASES[a[3]]
				end
			end
			if (u - s.pos.x) ^ 2 + (v - s.pos.z) ^ 2 < 40 and k < #way then
				k += 1
				u, v = (way[k][1] - 2.5) * Rooms.CELL, way[k][2] * Rooms.CELL
			end
			local st = toward(s, u, v)
			-- (Too tight a turn, or against a wall: back round.)
			local to = V(u - s.pos.x, 0, v - s.pos.z)
			if back > 0 then
				back -= DT
				return hold(s, -16), -math.sign(st)
			elseif vector.dot(to, s.fwd) < 0 and vector.magnitude(to) < 30 or s.feel.speed < 1.5 and time0 > 0.6 then
				back, time0 = 0.9, 0
			end
			time0 += DT
			return hold(s, if math.abs(st) > 0.9 then 12 else 32), st
		end)
	end)

	test("lab rooms: Flip Tunnel: three stretches flat out, flipping past every gap and fan", function()
		local total = 0
		for i, lane in Rooms.FLIP.lanes do
			local s = begin("flip", { u = lane.u, y = 0, v = -8 })
			s.top = lane.top
			local side = "floor"
			total += drive("flip", s, 30, function(s)
				sayFell("flip", s)
				assert(not Rooms.fanned(i, s.pos.y, s.pos.z), `lane {i}: into a fan at {s.pos.z}`)
				-- (The last lane ends at the core's stand, which stops the car.)
				if if i == 3 then Rooms.atCore("flip", s.pos.x, s.pos.y, s.pos.z) else s.pos.z > Rooms.FLIP.long - 20 then
					return "done"
				end
				local flipNow = false
				local reach = 0.75 * s.feel.speed + 24
				for _, h in lane.holes do
					if h[3] == side and h[1] - s.pos.z < reach and h[2] > s.pos.z then
						flipNow = true
					end
				end
				for _, f in lane.fans do
					if f[2] == side and f[1] - Rooms.FAN.r - s.pos.z < reach and f[1] + Rooms.FAN.r > s.pos.z then
						flipNow = true
					end
				end
				if flipNow and s.grounded then
					side = if side == "floor" then "roof" else "floor"
				else
					flipNow = false
				end
				return 1, toward(s, lane.u, s.pos.z + 30), flipNow
			end)
			local s2 = begin("flip", { u = lane.u, y = 0, v = -8 })
			assert(not pcall(drive, "flip", s2, 12, function(s)
				sayFell("flip", s)
				assert(not Rooms.fanned(i, s.pos.y, s.pos.z))
				return if s.pos.z > Rooms.FLIP.long - 20 then "done" else 1
			end), "never flipping shouldn't work")
		end
	end)

	test("lab rooms: the last run, all five in one go, well inside its time", function()
		local s = begin("flip", Rooms.STARTS.run)
		s.top = 85
		local leg, side, on = 1, "floor", 0
		local time = drive("run", s, 90, function(s)
			sayFell("run", s)
			local z = s.pos.z
			if Rooms.LEGS[leg + 1] and z > Rooms.LEGS[leg + 1].v then
				leg += 1
				LabDrive.setMode(s, Rooms.LEGS[leg].id)
			end
			local id = Rooms.LEGS[leg].id
			if id == "magnet" then
				return "done"
			elseif id == "flip" then
				local flipNow = false
				for _, h in Rooms.RUN_HOLES do
					if h[3] == side and h[1] - z < 78 and h[2] > z then
						flipNow = true
					end
				end
				if side == "roof" and z > 262 then
					flipNow = true
				end
				if flipNow and s.grounded then
					side = if side == "floor" then "roof" else "floor"
				else
					flipNow = false
				end
				return 1, toward(s, 0, z + 30), flipNow
			elseif id == "bounce" then
				local l = Rooms.RUN_LEDGES[1]
				if s.events[1] == "bigbounce" and s.pos.y < 1 then
					on = 0
				end
				for k, q in Rooms.RUN_LEDGES do
					if s.events[1] == "bigbounce" and math.abs(s.pos.y - q[2]) < 1 then
						on = k
					end
				end
				l = Rooms.RUN_LEDGES[on + 1] or { 440, Rooms.RUN_TOP }
				local goal, top = l[1], l[2]
				local over = s.pos.y > top - 1 or goal - z > 22
				return hold(s, if over then math.min((goal - z) * 3, 40) elseif goal - z < 19 then -16 else 0), toward(s, 0, z + 30), true
			elseif id == "feather" then
				return hold(s, if z > 700 and s.grounded then 46 else 86), toward(s, if z > 690 then -11.5 else 0, z + 34)
			end
			local u = 0
			for _, p in Rooms.RUN_PAIRS do
				if z < p[2] then
					u = if p[3] == p[5] then 11.5 else -11.5
					if math.abs(z - p[1]) < 3 then
						s.colour = if s.pos.x > 0 then p[3] else p[4]
					end
					break
				end
			end
			return hold(s, 34), toward(s, u, z + 18)
		end)
		assert(time < 60)
	end)

	test("lab rooms: a clock reads the right way round to its reader", function()
		-- (Facing a clock whose front looks along -v, right is -u.)
		local p = Rooms.hand("bounce", "minute", math.pi / 2)
		assert(p.u < Rooms.CLOCKS.bounce.u - 1 and math.abs(p.y - Rooms.CLOCKS.bounce.y) < 0.01, "a quarter past points right")
		local up = Rooms.hand("magnet", "minute", 0)
		assert(up.y < Rooms.CLOCKS.magnet.y - 1, "upside down, twelve points down")
		local m = Rooms.hand("phase", "minute", math.pi / 2)
		assert(m.u > Rooms.CLOCKS.phase.u + 1, "mirrored, a quarter past points left")
		local h, q = Rooms.hands(3 * 60 + 30)
		assert(math.abs(h - math.pi * 7 / 12) < 1e-6 and math.abs(q - math.pi) < 1e-6)
		assert(#Hall.GATES == 5)
	end)
end
