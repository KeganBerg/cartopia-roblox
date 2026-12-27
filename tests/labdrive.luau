--!nocheck
-- Tests for shared/LabDrive: the cliff lab's five experiments, driven through rooms of plain boxes.

local LabDrive = require("../src/shared/LabDrive")

local V = vector.create
local UP = V(0, 1, 0)
local DT = 1 / 60

-- A box: middle, half sizes, and (turned round Z by `a`) its own axes.
local function box(c, half, a, more)
	a = a or 0
	local b = { c = c, h = half, x = V(math.cos(a), math.sin(a), 0), y = V(-math.sin(a), math.cos(a), 0), z = V(0, 0, 1) }
	for k, v in more or {} do
		b[k] = v
	end
	return b
end

local function room(boxes)
	return function(from, way, colour)
		local best, at, normal, hit = 1, nil, nil, nil
		for _, b in boxes do
			if b.colour == nil or b.colour ~= colour then
				local rel = from - b.c
				local lo, hi, n = -math.huge, math.huge, nil
				for _, e in { { b.x, b.h.x }, { b.y, b.h.y }, { b.z, b.h.z } } do
					local o, d = vector.dot(rel, e[1]), vector.dot(way, e[1])
					if math.abs(d) < 1e-9 then
						if math.abs(o) > e[2] then
							lo = math.huge
						end
					else
						local t1, t2 = (-e[2] - o) / d, (e[2] - o) / d
						local s = -1
						if t1 > t2 then
							t1, t2, s = t2, t1, 1
						end
						if t1 > lo then
							lo, n = t1, e[1] * s
						end
						hi = math.min(hi, t2)
					end
				end
				-- (Like Roblox's rays, one that starts inside a box doesn't hit it.)
				if lo <= hi and lo >= 0 and lo < best then
					best, at, normal, hit = lo, from + way * lo, n, b
				end
			end
		end
		return if hit then { pos = at, normal = normal, steel = hit.steel } else nil
	end
end

local FLOOR = box(V(0, -5, 0), V(2000, 5, 200))

local function go(s, cast, seconds, input, each)
	for i = 1, math.floor(seconds / DT + 0.5) do
		local inp = if type(input) == "function" then input(s, i * DT) else input
		LabDrive.step(s, DT, { throttle = inp.throttle or 0, steer = inp.steer or 0, action = inp.action or false }, cast)
		assert(math.abs(vector.dot(s.up, s.fwd)) < 0.01, "nose and up stay square")
		assert(math.abs(vector.magnitude(s.up) - 1) < 1e-3 and math.abs(vector.magnitude(s.fwd) - 1) < 1e-3, "unit axes")
		if each and each(s, i * DT) then
			return i * DT
		end
	end
	return seconds
end

local function start(mode, pos, speed, fwd)
	local s = LabDrive.new(mode, pos or V(0, 0, 0), fwd or V(1, 0, 0))
	s.feel.speed = speed or 0
	return s
end

-- A ring road of steel in the x-y plane: floor, wall, ceiling and wall, with round corners.
local function steelRing(w, h, r)
	local out = {}
	local half = 12
	local function flat(cx, cy, len, a)
		table.insert(out, box(V(cx, cy, 0), V(len, 1, half), a, { steel = true }))
	end
	flat(0, -1, w - r + 0.2, 0)
	flat(0, h + 1, w - r + 0.2, 0)
	flat(w + 1, h / 2, h / 2 - r + 0.2, math.pi / 2)
	flat(-w - 1, h / 2, h / 2 - r + 0.2, math.pi / 2)
	local N = 12
	for _, q in { { 1, 1, 0 }, { -1, 1, math.pi / 2 }, { -1, -1, math.pi }, { 1, -1, 3 * math.pi / 2 } } do
		for i = 0, N - 1 do
			local a = q[3] + (i + 0.5) / N * math.pi / 2
			local cx, cy = q[1] * (w - r), h / 2 + q[2] * (h / 2 - r)
			local len = r * math.tan(math.pi / 4 / N) + 0.15
			flat(cx + math.cos(a) * (r + 1), cy + math.sin(a) * (r + 1), len, a + math.pi / 2)
		end
	end
	return room(out)
end

return function(test)
	test("on the road it drives and stops like a normal car", function()
		local cast = room({ FLOOR })
		local s = start("road")
		go(s, cast, 5, { throttle = 1 })
		assert(s.grounded and math.abs(s.pos.y) < 0.01, `on the floor, {s.pos.y}`)
		assert(s.feel.speed > 55 and s.feel.speed <= 60, `speed {s.feel.speed}`)
		go(s, cast, 2, { throttle = -1 })
		assert(s.feel.speed < 1, "brakes to a stop")
	end)

	test("steering right turns right", function()
		local s = start("road", nil, 40)
		go(s, room({ FLOOR }), 0.5, { throttle = 1, steer = 1 })
		assert(s.fwd.z > 0.2, `facing +x, right is +z: {s.fwd.z}`)
	end)

	test("it backs up, and backs into a wall no further than its bumper", function()
		local cast = room({ FLOOR, box(V(-40, 6, 0), V(1, 6, 30)) })
		local s = start("road")
		go(s, cast, 5, { throttle = -1 })
		assert(s.pos.x < -28 and s.pos.x > -34, `{s.pos.x}`)
	end)

	test("Feather Field: a jump at speed lasts seconds and crosses the pit", function()
		local a = math.rad(35)
		local ramp = box(V(0, 0, 0) - V(-math.sin(a), math.cos(a), 0) * 1, V(30, 1, 20), a)
		local lip = V(math.cos(a), math.sin(a), 0) * 30
		local far = box(V(lip.x + 170 + 500, lip.y - 5, 0), V(500, 5, 60))
		local function jump(speed, input)
			local s = start("feather", V(-math.cos(a), -math.sin(a), 0) * 5, speed)
			s.up, s.fwd = V(-math.sin(a), math.cos(a), 0), V(math.cos(a), math.sin(a), 0)
			local top, left = 0, nil
			local t = go(s, room({ ramp, far }), 8, input, function(c, now)
				if not c.grounded and not left then
					left = now
				end
				top = math.max(top, c.pos.y)
				return (left and c.grounded) or c.pos.y < -80
			end)
			return s, t - (left or 0), top - lip.y
		end
		local s, secs, top = jump(90, { throttle = 0 })
		assert(s.grounded and s.pos.x > lip.x + 165, `lands across: {s.pos.x - lip.x}`)
		assert(secs > 2.2 and secs < 3.2, `{secs} s in the air`)
		assert(top > 25 and top < 45, `{top} studs up`)
		local slow = jump(70, { throttle = 0 })
		assert(not slow.grounded, "too slow falls in the pit")
		local glide = jump(87, { action = true })
		local plain = jump(87, {})
		assert(glide.grounded and not plain.grounded, "holding glide carries it further")
	end)

	test("Magnet Mile: floor, wall, ceiling and back, wheels always on the steel", function()
		local cast = steelRing(83, 100, 22)
		local s = start("magnet", V(0, 0, 0), 60)
		local ceiling, wall, round = false, false, 0
		go(s, cast, 14, { throttle = 1 }, function(c)
			assert(c.grounded, `fell off at {c.pos}`)
			for _, q in { 5.5, -5.5 } do
				-- Each pair of wheels stands on the steel: not in it, not over it.
				local at = c.pos + c.up * (c.lift + 3) + c.fwd * q
				local hit = cast(at, c.up * -6)
				local gap = if hit then vector.magnitude(hit.pos - at) - 3 else 9
				assert(math.abs(gap) < 0.45, `wheels {gap} off the steel at {c.pos}`)
			end
			ceiling = ceiling or (c.up.y < -0.98 and c.pos.y > 99)
			wall = wall or (math.abs(c.up.x) > 0.98 and c.pos.x > 82)
			if ceiling and c.up.y > 0.98 and c.pos.y < 0.5 then
				round += 1
			end
			assert(c.pos.y > -0.3 and c.pos.y < 100.3 and math.abs(c.pos.x) < 83.3, `through the steel at {c.pos}`)
			return round > 0 and math.abs(c.pos.x) < 2
		end)
		assert(wall and ceiling and round > 0, "all the way round")
	end)

	test("Magnet Mile: steers freely on the wall and falls off the edge", function()
		local cast = steelRing(83, 100, 22)
		local s = start("magnet", V(83, 40, 0), 30, V(1, 0, 0))
		s.up, s.fwd = V(-1, 0, 0), V(0, 1, 0)
		local fell = false
		go(s, cast, 3, { throttle = 0.5, steer = 1 }, function(c)
			fell = fell or not c.grounded
			return fell
		end)
		assert(fell and math.abs(s.pos.z) > 11, `off the side at {s.pos}`)
		assert(table.find(s.events, "drop"), "says so")
	end)

	test("Magnet Mile: letting go on the ceiling lands it on its wheels", function()
		local cast = steelRing(83, 100, 22)
		local s = start("magnet", V(0, 100, 0), 30)
		s.up = V(0, -1, 0)
		go(s, cast, 0.2, {})
		assert(s.grounded and s.up.y < -0.99, "holds on")
		LabDrive.step(s, DT, { throttle = 0, steer = 0, action = true }, cast)
		assert(not s.grounded, "lets go")
		go(s, cast, 3, {}, function(c)
			return c.grounded
		end)
		assert(s.grounded and s.up.y > 0.98 and s.pos.y < 0.1 and s.fwd.x > 0.95, `{s.up} {s.pos}`)
	end)

	test("plain steel floors don't hold a car that isn't magnetic", function()
		local cast = steelRing(83, 100, 22)
		local s = start("road", V(0, 0, 0), 60)
		go(s, cast, 4, { throttle = 1 })
		assert(s.pos.y < 40, `no climbing the wall: {s.pos.y}`)
	end)

	test("Bounce Shaft: 10 studs a bounce, 20 with the button held", function()
		local cast = room({ FLOOR })
		local function height(action)
			local s = start("bounce")
			local top = 0
			go(s, cast, 3, { action = action }, function(c, t)
				if t > 1 then
					top = math.max(top, c.pos.y)
				end
			end)
			return top
		end
		local a, b = height(false), height(true)
		assert(a > 9 and a < 11, `plain {a}`)
		assert(b > 18.5 and b < 21, `held {b}`)
	end)

	test("Bounce Shaft: a held bounce reaches the next ledge, a plain one doesn't", function()
		local ledge = box(V(38, 12 - 1, 0), V(12, 1, 12))
		local cast = room({ FLOOR, ledge })
		local function climb(action)
			local s = start("bounce", V(-25, 0, 0))
			local on = false
			go(s, cast, 12, function(c)
				return { action = action, throttle = if c.pos.x > 33 then -0.6 elseif c.feel.speed < 14 then 0.6 else 0 }
			end, function(c)
				on = table.find(c.events, "bounce") ~= nil and c.pos.y > 11.5 or table.find(c.events, "bigbounce") ~= nil and c.pos.y > 11.5
				return on
			end)
			return on
		end
		assert(climb(true), "held gets up")
		assert(not climb(false), "plain doesn't")
	end)

	test("Phase Maze: walls of its own colour let it through, others stop it", function()
		local wall = box(V(60, 6, 0), V(1, 6, 30), 0, { colour = "red" })
		local cast = room({ FLOOR, wall })
		local s = start("phase")
		s.colour = "red"
		go(s, cast, 4, { throttle = 1 })
		assert(s.pos.x > 80, `through: {s.pos.x}`)
		local t = start("phase")
		t.colour = "blue"
		go(t, cast, 4, { throttle = 1 })
		assert(t.pos.x < 59 - 5 and t.pos.x > 48, `stopped at its bumper: {t.pos.x}`)
	end)

	test("it slides along a wall it meets at an angle, and its doors stay out", function()
		local wall = box(V(0, 6, 20), V(500, 6, 1))
		local cast = room({ FLOOR, wall })
		local s = start("phase", nil, 40, V(1, 0, 0.5))
		go(s, cast, 4, { throttle = 1 })
		assert(s.pos.x > 40, `keeps moving: {s.pos.x}`)
		assert(s.pos.z < 19 - 3, `out of the wall: {s.pos.z}`)
	end)

	test("Flip Tunnel: the button swaps floor and ceiling, nose still leading", function()
		local top = box(V(0, 51, 0), V(2000, 5, 200))
		local cast = room({ FLOOR, top })
		local s = start("flip", nil, 70)
		LabDrive.step(s, DT, { throttle = 1, steer = 0, action = true }, cast)
		local t = go(s, cast, 2, { throttle = 1, action = true }, function(c)
			assert(c.pos.y > -0.1 and c.pos.y < 46.1, `inside the tunnel: {c.pos.y}`)
			local middle = c.pos + c.up * 2.5
			assert(middle.y > 2.2 and middle.y < 43.8, `its middle too: {middle.y}`)
			return c.grounded
		end)
		assert(s.grounded and s.up.y < -0.98 and math.abs(s.pos.y - 46) < 0.1, `on the ceiling {s.pos}`)
		assert(t > 0.4 and t < 0.9, `{t} s`)
		assert(s.fwd.x > 0.98, "nose still leading")
		-- Held isn't pressed: it stays until the button's let go and pressed again.
		go(s, cast, 0.5, { throttle = 1, action = true })
		assert(s.sky == -1, "holding doesn't flip back")
		go(s, cast, 0.1, { throttle = 1 })
		go(s, cast, 1.5, { throttle = 1, action = true })
		assert(s.sky == 1 and s.up.y > 0.98 and s.pos.y < 0.1, "and back down")
	end)

	test("the camera comes round with the car, smoothly, and ends up behind it", function()
		local cast = steelRing(83, 100, 22)
		local s = start("magnet", V(0, 0, 0), 60)
		local up, fwd = s.up, s.fwd
		go(s, cast, 6, { throttle = 1 }, function(c)
			local u, f = LabDrive.follow(up, fwd, c, DT)
			assert(math.acos(math.clamp(vector.dot(u, up), -1, 1)) < 0.12, "no jump in the camera's up")
			assert(math.acos(math.clamp(vector.dot(f, fwd), -1, 1)) < 0.15, "or its look")
			up, fwd = u, f
			assert(math.abs(vector.dot(up, fwd)) < 0.01 and vector.dot(up, c.up) > 0.5, "square, and near the car's")
		end)
		-- A flip: the car's up jumps right over.
		local f = start("flip")
		f.up = V(0, -1, 0)
		up, fwd = UP, f.fwd
		for _ = 1, 90 do
			up, fwd = LabDrive.follow(up, fwd, f, DT)
		end
		assert(up.y < -0.99 and fwd.x > 0.99, `{up} {fwd}`)
	end)

	test("leaving a chamber on the ceiling brings it down on its wheels", function()
		local top = box(V(0, 51, 0), V(2000, 5, 200))
		local cast = room({ FLOOR, top })
		local s = start("flip", V(0, 46, 0), 40)
		s.up, s.sky = V(0, -1, 0), -1
		LabDrive.setMode(s, "road")
		go(s, cast, 2, {})
		assert(s.grounded and s.up.y > 0.98 and s.pos.y < 0.1, `{s.pos} {s.up}`)
	end)

	test("a stuttering phone never drops through a floor", function()
		local cast = room({ FLOOR })
		local s = start("road", V(0, 90, 0))
		s.grounded = false
		for _ = 1, 20 do
			LabDrive.step(s, 0.2, { throttle = 1, steer = 0.3, action = false }, cast)
		end
		assert(s.grounded and math.abs(s.pos.y) < 0.01, `{s.pos.y}`)
	end)
end
