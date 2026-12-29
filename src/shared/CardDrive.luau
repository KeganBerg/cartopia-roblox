--!strict
-- The driving on the secrets' prize cards (client/CardFilm): a car really driven down a road, along
-- a railway or through the air by forces, and the cameras that film it. shared/CardFilms has each
-- secret's road, its speeds and its shots; this works out where the car, its wheels and the camera
-- are at every sixtieth of a second, once, a slice of a frame at a time (CardDrive.shoot), and the
-- card then plays that back (CardDrive.at). The same film every time.
--
-- The car is a rigid body on four springs. Each tyre pushes the way a tyre does: harder the more it
-- slips, up to what the weight on it can hold, so the car leans and squats, slides when it's asked
-- for too much, leaves the ground over a crest and sinks on its springs as it lands. On rails the
-- wheels' flanges hold it to the track instead, and in the air the wings do: it banks to turn, and
-- the bank is what turns it.
--
-- Distances in studs (a car is about 17 long, so 3.6 to a metre: GRAVITY suits that, not Roblox's
-- own 196, which would make a car fall like a toy). Cars face +Z, as their models do; +X is the
-- car's left. Plain arithmetic, so the tests and preview tools can use it.

local CardDrive = {}

local GRAVITY = 40
CardDrive.GRAVITY = GRAVITY
CardDrive.FPS = 60
local SUB = 4 -- physics steps to a frame of film
local UP = vector.create(0, 1, 0)

local function unit(v: vector): vector
	local m = vector.magnitude(v)
	return if m > 1e-9 then v / m else vector.create(0, 0, 1)
end
-- `v` turned by `a` radians about the unit axis `k`.
local function spun(v: vector, k: vector, a: number): vector
	local c, s = math.cos(a), math.sin(a)
	return v * c + vector.cross(k, v) * s + k * (vector.dot(k, v) * (1 - c))
end
CardDrive.spun = spun
local function smooth(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * x * (x * (x * 6 - 15) + 10)
end
CardDrive.smooth = smooth

-- ---- Roads ---------------------------------------------------------------------------------------

export type Path = {
	len: number,
	step: number,
	p: { vector }, -- the middle of the road every `step` studs
	t: { vector }, -- which way it runs there
	k: { number }, -- how sharply it bends (1 / radius), left positive
}

local STEP = 2

-- A road through `points` ({ x, y, z } each), smooth all along.
function CardDrive.path(points: { { number } }): Path
	local q: { vector } = {}
	for i, a in points do
		q[i] = vector.create(a[1], a[2], a[3])
	end
	-- Catmull-Rom (centripetal: no loops or cusps however the points are spaced), finely, then
	-- walked at even steps.
	local fine: { vector } = {}
	local n = #q
	for i = 1, n - 1 do
		local p1, p2 = q[i], q[i + 1]
		local p0 = q[i - 1] or p1 * 2 - p2
		local p3 = q[i + 2] or p2 * 2 - p1
		local t1 = vector.magnitude(p1 - p0) ^ 0.5
		local t2 = t1 + vector.magnitude(p2 - p1) ^ 0.5
		local t3 = t2 + vector.magnitude(p3 - p2) ^ 0.5
		local count = math.max(4, math.ceil(vector.magnitude(p2 - p1)))
		for j = 0, count - 1 do
			local t = t1 + (t2 - t1) * j / count
			local a1 = p0 * ((t1 - t) / t1) + p1 * (t / t1)
			local a2 = p1 * ((t2 - t) / (t2 - t1)) + p2 * ((t - t1) / (t2 - t1))
			local a3 = p2 * ((t3 - t) / (t3 - t2)) + p3 * ((t - t2) / (t3 - t2))
			local b1 = a1 * ((t2 - t) / t2) + a2 * (t / t2)
			local b2 = a2 * ((t3 - t) / (t3 - t1)) + a3 * ((t - t1) / (t3 - t1))
			table.insert(fine, b1 * ((t2 - t) / (t2 - t1)) + b2 * ((t - t1) / (t2 - t1)))
		end
	end
	table.insert(fine, q[n])
	local p: { vector } = { fine[1] }
	local left = STEP
	for i = 2, #fine do
		local a, b = fine[i - 1], fine[i]
		local d = vector.magnitude(b - a)
		while d >= left do
			a += (b - a) * (left / d)
			d -= left
			left = STEP
			table.insert(p, a)
		end
		left -= d
	end
	local t: { vector }, k: { number } = {}, {}
	for i in p do
		t[i] = unit((p[i + 1] or p[i]) - (p[i - 1] or p[i]))
	end
	for i in p do
		local a, b = t[math.max(1, i - 2)], t[math.min(#t, i + 2)]
		-- (Which way round it bends, seen from above.)
		k[i] = (a.z * b.x - a.x * b.z) / (STEP * (math.min(#t, i + 2) - math.max(1, i - 2)))
	end
	return { len = (#p - 1) * STEP, step = STEP, p = p, t = t, k = k }
end

local function spot(w: Path, s: number): (number, number)
	local x = math.clamp(s / w.step, 0, #w.p - 1.001)
	local i = math.floor(x)
	return i + 1, x - i
end
-- Where the road is `s` studs along it, which way it runs and how it bends.
function CardDrive.on(w: Path, s: number): (vector, vector, number)
	local i, f = spot(w, s)
	local over = s - math.clamp(s, 0, w.len) -- (straight on past its ends)
	local t = unit(w.t[i] * (1 - f) + w.t[i + 1] * f)
	return w.p[i] * (1 - f) + w.p[i + 1] * f + t * over, t, w.k[i] * (1 - f) + w.k[i + 1] * f
end
local on = CardDrive.on
-- How far along the road passes nearest (x, z).
function CardDrive.near(w: Path, x: number, z: number): number
	local best, s = math.huge, 0
	for i, p in w.p do
		local d = (p.x - x) ^ 2 + (p.z - z) ^ 2
		if d < best then
			best, s = d, (i - 1) * w.step
		end
	end
	return s
end
-- The way across the road to its left, level.
function CardDrive.left(t: vector): vector
	return unit(vector.create(t.z, 0, -t.x))
end
local leftOf = CardDrive.left

-- How far along the road the point `at` is, looking near `s`.
local function along(w: Path, at: vector, s: number): number
	for _ = 1, 3 do
		local p, t = on(w, s)
		local off = at - p
		s += (off.x * t.x + off.z * t.z) / math.max(t.x * t.x + t.z * t.z, 0.2)
	end
	return s
end

-- A list of { where, value } read at x, eased from one to the next.
export type Keys = { { number } }
function CardDrive.read(list: Keys, x: number): number
	local a = list[1]
	if x <= a[1] then
		return a[2]
	end
	for i = 2, #list do
		local b = list[i]
		if x < b[1] then
			local f = (x - a[1]) / (b[1] - a[1])
			return a[2] + (b[2] - a[2]) * (f * f * (3 - 2 * f))
		end
		a = b
	end
	return a[2]
end
local read = CardDrive.read

-- How fast a good driver takes a road, as a drive's speeds: up to `top`, slowing in time for each
-- bend to what its tyres can hold there (`grip` as in Drive; `brake` how hard he brakes), and pulling up
-- `stop` studs along, if it does.
function CardDrive.pace(w: Path, top: number, grip: number, brake: number?, stop: number?): Keys
	local out: { { number } } = {}
	local gap = 16
	for s = 0, w.len, gap do
		local bend = 0
		for q = s - gap, s + gap, 4 do
			local _, _, k = CardDrive.on(w, q)
			bend = math.max(bend, math.abs(k))
		end
		table.insert(out, { s, if stop and s >= stop then 0 else math.min(top, math.sqrt(grip * GRAVITY * 0.8 / math.max(bend, 1e-4))) })
	end
	local slow = (brake or 40) * 0.6
	for i = #out - 1, 1, -1 do
		out[i][2] = math.min(out[i][2], math.sqrt(out[i + 1][2] ^ 2 + 2 * slow * gap))
	end
	return out
end

-- How far sideways to throw it all along a road, as a drive's `drift`: up to `most` radians in its
-- tight bends, the nose coming round before the bend does, none on the straights nor past `stop`.
function CardDrive.drifts(w: Path, most: number, stop: number?): Keys
	local out: { { number } } = {}
	for s = 0, w.len, 14 do
		local bend = 0
		for q = s - 6, s + 38, 4 do
			local _, _, k = CardDrive.on(w, q)
			bend += k / 12
		end
		local f = math.clamp((math.abs(bend) - 0.002) / 0.012, 0, 1)
		table.insert(out, { s, if stop and s > stop then 0 else math.sign(bend) * most * f * f * (3 - 2 * f) })
	end
	return out
end

-- ---- Cars ----------------------------------------------------------------------------------------

export type Car = {
	r: number, -- its wheels' radius
	front: number, -- the front axle, ahead of its middle
	back: number, -- the back one (a minus number)
	half: number, -- half its track
	width: number,
	length: number,
}

export type Drive = {
	kind: string, -- "road" | "rail" | "air" | "cling"
	path: Path,
	speed: Keys, -- how fast to go, by how far along
	from: number?, -- where it starts
	time: number, -- seconds of film
	power: number?, -- the hardest it pulls away, studs a second a second
	brake: number?,
	grip: number?, -- how much of its weight its tyres can push sideways
	drift: Keys?, -- driven sideways all the way: how far its nose points off the road (radians, left
	-- positive), by how far along. Its tyres scrub it round the line and its weight swings the nose.
	level: number?, -- how firmly it's kept level off a ramp (it can go over backwards without)
	slow: Keys?, -- how fast time runs (1 = as it is), by how far along
	slide: { { number } }?, -- { from, to, angle (radians) }: where it's thrown sideways, and how far
	line: Keys?, -- how far left of the middle it drives, by how far along
	bank: Keys?, -- the road's or rails' tilt (radians, its left side up), by how far along
	bumps: number?, -- how rough it is underfoot
	joints: number?, -- the length of a rail: a knock at every joint
	roll: Keys?, -- extra roll in the air (radians), by how far along
	stiff: number?, -- how stiffly it's sprung (1 = a fast road car)
	side: vector?, -- cling: which way its left points
}

export type Frame = {
	p: vector, -- the model's own origin: the middle of the car, on the ground
	x: vector, -- its left, up and nose
	y: vector,
	z: vector,
	v: vector,
	s: number,
	speed: number,
	turn: number, -- how far its wheels have rolled
	spin: number?, -- how far its back ones have, when they spin faster
	rate: number?, -- how fast time ran (1 unless slowed)
	steer: number, -- radians, left positive
	drop: { number }, -- how far each wheel hangs under where it's drawn: front left, front right, back left, back right
	slip: number, -- how fast the back tyres scrub, studs a second
	air: boolean, -- all four wheels off the ground
	hit: number, -- how hard it has just landed
	push: number, -- its throttle (minus: its brakes)
	g: vector, -- what its springs feel
}

local function noise(x: number, seed: number): number
	return math.sin(x * 1.0 + seed * 1.7) * 0.5 + math.sin(x * 2.3 + seed * 3.1) * 0.3 + math.sin(x * 4.1 + seed * 0.7) * 0.2
end
CardDrive.noise = noise

local HIGH = 2.5 -- its weight, over the road
local UPWARD, DROOP = 0.3, 0.5 -- how far a wheel can go up into its arch and hang down out of it

-- The ground's height beside the road: `ds` further along and `out` to its left.
local function ground(d: Drive, s: number, out: number): number
	local p = on(d.path, s)
	local y = p.y
	if d.bank then
		y += math.tan(read(d.bank, s)) * out
	end
	if d.bumps then
		y += (noise(s * 0.23, if out > 0 then 1 else 5) + 0.5 * noise(s * 0.9, if out > 0 then 2 else 7)) * d.bumps
	end
	if d.joints then
		-- (The rail dips a hair where one length meets the next, the two sides out of step.)
		local x = (s + (if out > 0 then 0 else d.joints * 0.5)) % d.joints
		local off = math.min(x, d.joints - x)
		y -= 0.05 * math.exp(-off * off * 0.8)
	end
	return y
end

local function drive(car: Car, d: Drive, out: { Frame }, rest: () -> ())
	local w = d.path
	local rail = d.kind == "rail"
	local rate = 1
	local dt = 1 / (CardDrive.FPS * SUB)
	local spin2 = 0
	local grip, power, brake = d.grip or 1.15, d.power or 34, d.brake or 44
	local stiff = (d.stiff or 1) * 125 -- a spring's rate over the weight on it: just under 2 swings a second
	local damp = 2 * 0.42 * math.sqrt(stiff)
	local sag = GRAVITY / stiff
	local mid = (car.front + car.back) / 2
	local hub: { vector } = {
		vector.create(car.half, car.r - HIGH, car.front - mid),
		vector.create(-car.half, car.r - HIGH, car.front - mid),
		vector.create(car.half, car.r - HIGH, car.back - mid),
		vector.create(-car.half, car.r - HIGH, car.back - mid),
	}
	-- How hard it is to pitch, turn and roll (a box its size, its weight low).
	local W, L, H = car.width, car.length, 4
	local Ix, Iy, Iz = (L * L + H * H) / 12, (W * W + L * L) / 12, (W * W + H * H) / 12
	local base = car.front - car.back
	local slides: { { number } } = d.slide or {}

	local s = d.from or 0
	local p0, t0 = on(w, s)
	local n0 = leftOf(t0)
	local lane = if d.line then read(d.line, s) else 0
	local z = t0
	local x = n0
	local y = vector.cross(z, x)
	local v0 = read(d.speed, s)
	local P = vector.create(p0.x, ground(d, s, 0), p0.z) + n0 * lane + y * HIGH
	local V, O = z * v0, vector.zero
	local was = { 0, 0, 0, 0 }
	local steer, roll, hit = 0, 0, 0
	local greed = 1 -- how much of the gas the driver dares
	local settled = false
	local frames = math.ceil(d.time * CardDrive.FPS) + 2
	-- (Half a second of driving before the film starts, so it opens settled on its springs.)
	for frame = -29, frames do
		local slip, push, air, hang = 0, 0, true, { 0, 0, 0, 0 }
		local felt = vector.zero
		rate = if d.slow then read(d.slow, s) else 1
		dt = rate / (CardDrive.FPS * SUB)
		if frame == 1 and not settled then
			settled = true
		end
		for _ = 1, SUB do
			s = along(w, P, s)
			local mp, mt = on(w, s)
			local speed = vector.dot(V, z)
			-- The driver: a point up the road to aim for, the wheels turned toward it.
			local ahead = math.max(14, math.abs(speed) * 0.32)
			local aim, bent = 0, 0
			if d.drift then
				local _, _, k = on(w, s + 3)
				local rate2 = vector.magnitude(V) * k
				local l = leftOf(mt)
				local gone = math.atan2(vector.dot(V, x), math.max(math.abs(speed), 6))
				steer += math.clamp(math.clamp(gone * 0.9, -0.62, 0.62) - steer, -7 * dt, 7 * dt)
				local now = math.atan2(vector.dot(z, l), vector.dot(z, mt))
				-- (The short way round, so a drift can go right on through a full turn.)
				aim = ((read(d.drift, s) - now + math.pi) % (math.pi * 2) - math.pi) * 13 - (O.y - rate2) * 3.7
				bent = k
			elseif not rail then
				local ap, at = on(w, s + ahead)
				local _, _, bend = on(w, s + 4)
				local turning = bend * math.abs(speed) -- (how fast it should be coming round)
				if d.line then
					ap += leftOf(at) * read(d.line, s + ahead)
				end
				local to = ap - P
				-- (Sideways, the front wheels follow where the car's going, not where it points: the
				-- opposite lock that holds a slide.)
				local b = math.atan2(vector.dot(V, x), math.max(speed, 8))
				local a = math.atan2(vector.dot(to, x), vector.dot(to, z)) - b
				local want = math.atan2(2 * base * math.sin(a), ahead) + b - (O.y - turning) * 0.22
				-- (Never more lock than the front tyres can use, and easy on the gas until they've done it.)
				local tip = math.atan2(vector.dot(V, x) + O.y * (car.front - mid), math.max(speed, 8))
				local used = math.clamp(want, tip - 0.2, tip + 0.2)
				greed = 1 - math.clamp((math.abs(want - used) - 0.05) * 5, 0, 1)
				want = math.clamp(used, -0.62, 0.62)
				steer += math.clamp(want - steer, -5 * dt, 5 * dt)
			else
				local _, a1 = on(w, s + car.front)
				local _, a2 = on(w, s + car.back)
				steer = math.clamp((a2.z * a1.x - a2.x * a1.z) * 0.5, -0.2, 0.2)
			end
			local pull = math.clamp((read(d.speed, s) - speed) * 5, -brake, power)
			-- (Off the gas as it slides, or the tyres have nothing left to hold it with.)
			local crab = math.abs(math.atan2(vector.dot(V, x), math.max(speed, 1)))
			pull = math.min(pull, power * (1 - math.clamp((crab - 0.1) * 1.6, 0, 0.75)) * (0.15 + 0.85 * greed))
			push = pull
			local loose = 1.14
			for _, q in slides do
				if s > q[1] and s < q[2] then
					-- (The back let go with the throttle, then held at the angle he wants, as a driver does.)
					loose = math.clamp(0.5 + (crab - q[3] + 0.16) * 4.2, 0.5, 1.3)
				end
			end
			local slope = unit(vector.cross(mt, leftOf(mt)))
			if d.bank then
				slope = unit(spun(slope, mt, -read(d.bank, s)))
			end
			local F, M = vector.create(0, -GRAVITY, 0), vector.zero
			F -= V * (0.0004 * vector.magnitude(V))
			air = true
			slip = 0
			local held = 0 -- how many of its wheels are on the ground
			for i = 1, 4 do
				local arm = x * hub[i].x + y * hub[i].y + z * hub[i].z
				local at = P + arm
				local off = at - mp
				local side = vector.dot(off, leftOf(mt))
				local floor = ground(d, s + off.x * mt.x + off.z * mt.z, side)
				local c = floor + car.r - at.y
				if frame == -29 and was[i] == 0 then
					was[i] = c
				end
				local sink = math.clamp((c - was[i]) / dt, -60, 60)
				was[i] = c
				hang[i] = math.clamp(-c, -0.4, DROOP)
				local N = 0
				if c > -DROOP then
					-- The spring, its damper (softer squeezing than letting go) and the stop at its end.
					N = stiff / 4 * (sag + c) + damp / 4 * sink * (if sink > 0 then 0.8 else 1.5)
					if c > UPWARD * 0.75 then
						-- (Rubber: it gives back a quarter of what it takes.)
						N += stiff * 2.4 * (c - UPWARD * 0.75) * (if sink > 0 then 1 else 0.25)
					end
					N = math.max(0, N)
				end
				if N <= 0 then
					continue
				end
				air = false
				held += 1
				felt += slope * N
				local foot = at - y * car.r
				local r = foot - P
				local vel = V + vector.cross(O, r)
				local force = slope * N
				local front = i <= 2
				local nose = unit(z - slope * vector.dot(z, slope))
				if front and not rail then
					nose = spun(nose, slope, steer)
				end
				local over = vector.cross(slope, nose)
				local vf, vs = vector.dot(vel, nose), vector.dot(vel, over)
				-- Driven by the back wheels, braked by all four (the front ones harder).
				local fore = if pull > 0 then (if front then 0 else pull / 2) else pull * (if front then 0.31 else 0.19)
				if d.drift then
					-- (All four scrubbing: together they push it round the line, at the speed he holds.)
					local l = leftOf(mt)
					local v = vector.dot(V, mt)
					local lane2 = if d.line then read(d.line, s) else 0
					local ahead2 = math.clamp((read(d.speed, s) - v) * 4, -brake, power)
					local across = v * v * bent - (vector.dot(P - mp, l) - lane2) * 7 - vector.dot(V, l) * 5
					local want = mt * ahead2 + l * across
					local size = vector.magnitude(want)
					local most = grip * GRAVITY
					force += want * (math.min(1, most / math.max(size, 1e-6)) * N / GRAVITY)
					push = ahead2
					if not front then
						slip = math.max(slip, math.abs(vs))
					end
				elseif rail then
					fore = pull / 4
					local gp, gt = on(w, s + off.x * mt.x + off.z * mt.z)
					local gl = leftOf(gt)
					local gap = vector.dot(at - gp, gl) - (if hub[i].x > 0 then car.half else -car.half)
					local sway = vector.dot(vel, gl)
					force += gl * (-gap * 420 - sway * 34) / 4 + nose * fore
				else
					local most = grip * N * (if front then 0.97 else loose)
					fore = math.clamp(fore, -most * 0.94, most * 0.94)
					local a = math.atan2(vs, math.abs(vf) + 3)
					local hold = math.sin(1.45 * math.atan((if front then 9 else 11) * a))
					local room = math.sqrt(math.max(0, 1 - (fore / math.max(most, 1e-6)) ^ 2))
					force += nose * fore - over * (most * hold * room)
					if not front then
						slip = math.max(slip, math.abs(vs))
					end
				end
				F += force
				-- (The arms holding the wheels take a third of the sideways push; the springs the rest.)
				M += vector.cross(r, force) + vector.cross(y * 0.85, force - slope * vector.dot(force, slope) - nose * vector.dot(force, nose))
			end
			if d.drift and not air then
				M += y * (aim * Iy)
			end
			if air then
				-- (Nose down a little in the air, as a real one goes, never tumbling.)
				M += x * (-vector.dot(O, x) * 3 * Ix * 0.4)
			end
			if held < 4 then
				if d.level then
					-- (Off a ramp: its nose follows the way it's going, down to meet the road, wings level.)
					local nose = z.y - V.y / math.max(vector.magnitude(V), 1) * 0.8
					M += (x * (nose * 30 - vector.dot(O, x) * 9) * Ix + z * (-x.y * 14 - vector.dot(O, z) * 5) * Iz) * d.level
				end
			end
			V += F * dt
			P += V * dt
			local mx, my, mz = vector.dot(M, x) / Ix, vector.dot(M, y) / Iy, vector.dot(M, z) / Iz
			O += (x * mx + y * my + z * mz) * dt
			O *= 1 - 0.25 * dt
			local spin = vector.magnitude(O)
			if spin > 1e-6 then
				local axis = O / spin
				z = spun(z, axis, spin * dt)
				x = spun(x, axis, spin * dt)
			end
			z = unit(z)
			x = unit(x - z * vector.dot(x, z))
			y = vector.cross(z, x)
			roll += vector.dot(V, z) * dt / car.r
			spin2 += (vector.dot(V, z) + math.min(slip, 40) * 0.9) * dt / car.r
		end
		felt = felt / 1
		if frame < 1 then
			roll, spin2 = 0, 0
			continue
		end
		local last = out[#out]
		hit = if last and last.air and not air then math.clamp(-last.v.y / 30, 0, 1) else hit * 0.93
		local base0 = y * -HIGH - z * mid
		table.insert(out, { p = P + base0, x = x, y = y, z = z, v = V, s = s, speed = vector.magnitude(V), turn = roll, steer = steer, drop = hang, slip = slip, air = air, hit = hit, push = push, g = felt, spin = spin2, rate = rate })
		rest()
	end
end

-- ---- Wings ---------------------------------------------------------------------------------------

local function fly(car: Car, d: Drive, out: { Frame }, rest: () -> ())
	local w = d.path
	local dt = 1 / (CardDrive.FPS * SUB)
	local s = d.from or 0
	local P, t0 = on(w, s)
	local V = t0 * read(d.speed, s)
	local up, upV = UP, 0 -- which way the wings lift, and how fast it's rolling
	local nose = t0
	local frames = math.ceil(d.time * CardDrive.FPS) + 2
	local clock = 0
	for frame = -59, frames do
		local g = vector.zero
		local rate = if d.slow then read(d.slow, s) else 1
		dt = rate / (CardDrive.FPS * SUB)
		for _ = 1, SUB do
			clock += dt
			s = along(w, P, s)
			local speed = vector.magnitude(V)
			local ahead = speed * 0.9
			local dir = V / speed
			local ap = on(w, s + ahead)
			local to = ap - P
			-- What it takes to come round onto the point ahead, and to stay up.
			local across = unit(to) - dir * vector.dot(unit(to), dir)
			local turn = across * (2 * speed * speed / math.max(vector.magnitude(to), 1))
			local need = turn + UP * GRAVITY
			need -= dir * vector.dot(need, dir)
			-- The wings lift one way only, out of their tops: roll that way first.
			local want = unit(need + UP * 6)
			local have = unit(up - dir * vector.dot(up, dir))
			local off = math.atan2(vector.dot(vector.cross(have, want), dir), vector.dot(have, want))
			upV += (off * 42 - upV * 11.5) * dt
			upV = math.clamp(upV, -3.2, 3.2)
			up = unit(spun(have, dir, upV * dt))
			local lift = math.clamp(vector.dot(need, up), 0, GRAVITY * 4.5)
			local gust = vector.create(noise(clock * 1.3, 3), noise(clock * 1.7, 8), noise(clock * 1.1, 12)) * 2.4
			local thrust = math.clamp((read(d.speed, s) - speed) * 1.6, -26, d.power or 40)
			V += (up * lift + dir * thrust - UP * GRAVITY + UP * vector.dot(UP, dir) * 0 + gust) * dt
			-- (Its engines carry its weight along the way it's going, so a climb doesn't stall it.)
			V += dir * (GRAVITY * dir.y) * dt
			P += V * dt
			g = up * lift
			-- The nose rides a little high, higher the harder it turns, and catches up with a lag.
			local ride = unit(unit(V) + up * (0.03 + 0.0011 * lift))
			nose = unit(nose + (ride - nose) * math.min(1, 7 * dt))
		end
		if frame < 1 then
			continue
		end
		local spin = (if d.roll then read(d.roll, s) else 0) + noise(clock * 1.9, 21) * 0.02
		local z = nose
		local x = unit(vector.cross(up, z))
		if spin ~= 0 then
			x = spun(x, z, spin)
		end
		local y = vector.cross(z, x)
		table.insert(out, { p = P - y * 2.4, x = x, y = y, z = z, v = V, s = s, speed = vector.magnitude(V), turn = clock * 3, steer = 0, drop = { DROOP, DROOP, DROOP, DROOP }, slip = 0, air = true, hit = 0, push = 1, g = g, rate = rate })
		rest()
	end
end

-- ---- Magnets -------------------------------------------------------------------------------------

-- A car held to a steel road that runs up a wall and over the ceiling: `side` is the way its left
-- points all along. Its weight pulls it back up the wall and on down it, its engine drives it, and
-- its springs take the bends.
local function cling(car: Car, d: Drive, out: { Frame }, rest: () -> ())
	local w = d.path
	local dt = 1 / (CardDrive.FPS * SUB)
	local side = unit(d.side or vector.create(1, 0, 0))
	local stiff = (d.stiff or 1) * 125
	local damp = 2 * 0.36 * math.sqrt(stiff)
	local s = d.from or 0
	local v = read(d.speed, s)
	local sink, sinkV, nod, nodV = 0, 0, 0, 0
	local roll = 0
	local before = on(w, s)
	local frames = math.ceil(d.time * CardDrive.FPS) + 2
	for frame = -29, frames do
		local g, push = vector.zero, 0
		for _ = 1, SUB do
			local _, t = on(w, s)
			local _, t0 = on(w, s - 3)
			local _, t1 = on(w, s + 3)
			local up = vector.cross(t, side)
			local bend = vector.dot(t1 - t0, up) / 6 -- (the road curling up in front: pressed into it)
			push = math.clamp((read(d.speed, s) - v) * 5, -(d.brake or 44), d.power or 60)
			v += (push - GRAVITY * t.y * 0.45) * dt
			if frame > 0 then
				s += v * dt
				roll += v * dt / car.r
			end
			local weigh = v * v * bend + GRAVITY * (up.y - 1)
			sinkV += (weigh * 0.32 - sink * stiff - sinkV * damp) * dt
			sink = math.clamp(sink + sinkV * dt, -0.4, 0.55)
			nodV += (-push * 0.05 - v * v * vector.dot(t1 - 2 * t + t0, up) * 0.02 - nod * stiff * 0.8 - nodV * damp * 0.8) * dt
			nod = math.clamp(nod + nodV * dt, -0.05, 0.05)
			g = up
		end
		if frame < 1 then
			before = on(w, s)
			continue
		end
		-- (It stands on its two axles, not on the point between them.)
		local a, b = on(w, s + car.front), on(w, s + car.back)
		local z = spun(unit(a - b), side, nod)
		local y = vector.cross(z, side)
		local p = (a + b) / 2 - z * ((car.front + car.back) / 2)
		local jig = noise(s * 0.23, 3) * (d.bumps or 0)
		p -= y * (sink - jig)
		local hang = { -sink, -sink, -sink, -sink }
		for k, h in hang do
			hang[k] = math.clamp(h, -0.4, DROOP)
		end
		table.insert(out, { p = p, x = side, y = y, z = z, v = (on(w, s) - before) * CardDrive.FPS, s = s, speed = v, turn = roll, steer = 0, drop = hang, slip = 0, air = false, hit = 0, push = push, g = g })
		before = on(w, s)
		rest()
	end
end

-- ---- Cameras -------------------------------------------------------------------------------------
-- Each shot is one camera, for `time` seconds:
--   "arm"    on a car running alongside: `at` (left, up, ahead of the car, along the road) gliding to
--            `to` over the shot, a beat behind everything the car does.
--   "stand"  on the ground at `at` (left, up, along: of the road, `s` studs along it), the operator
--            swinging it round to follow the car, a little late.
--   "orbit"  round the moving car, `from` to `till` degrees, `at` { how far off, how high } to `to`.
--   "mount"  bolted to the car: `at` in the car's own frame.
-- `look` is what it aims at, in the car's own frame (its middle, waist high, unless given), `lead`
-- how many seconds ahead of the car it aims, `fov` (gliding to `fov2`) how much it takes in from top
-- to bottom of the card's picture, `shake` how much its hands shake (1 = held on a moving car).

export type Shot = {
	kind: string,
	time: number,
	at: { number },
	to: { number }?,
	s: number?,
	look: { number }?,
	look2: { number }?,
	lead: number?,
	fov: number,
	fov2: number?,
	hold: number?, -- its zoom follows the car, so the picture stays this many studs tall round it
	shake: number?,
	tilt: number?,
	tilt2: number?,
	from: number?, -- orbit: where round the car it starts and ends (degrees; `at` = { how far, how high })
	till: number?,
	whip: number?, -- degrees it swings in from, and off to
	off: number?,
	lag: number?,
	heel: number?, -- how much of a flying car's bank it takes on
}

export type View = { p: vector, a: vector, fov: number, tilt: number }

export type Film = { car: { Frame }, view: { View }, shot: { number }, time: number, cuts: { number } }

local function ease(from: vector, to: vector, rate: number): vector
	return from + (to - from) * (1 - math.exp(-rate / CardDrive.FPS))
end

local function film(d: Drive, shots: { Shot }, frames: { Frame }, views: { View }, which: { number }, cuts: { number }, rest: () -> ())
	local w = d.path
	local n0 = 1
	local clock = 0
	for i, q in shots do
		table.insert(cuts, clock)
		local count = math.floor(q.time * CardDrive.FPS + 0.5)
		local lag = q.lag or 1
		local look, look2 = q.look or { 0, 2.2, 0 }, q.look2 or q.look or { 0, 2.2, 0 }
		local pos, aim = vector.zero, vector.zero
		local dir, high, heel = vector.zero, 0, 0
		for k = 0, count - 1 do
			local n = math.min(n0 + k, #frames)
			local f = frames[n]
			local u = k / math.max(1, count - 1)
			local e = smooth(u)
			local function target(j: number): vector
				local c = frames[math.clamp(j, 1, #frames)]
				local lx, ly, lz = look[1] + (look2[1] - look[1]) * e, look[2] + (look2[2] - look[2]) * e, look[3] + (look2[3] - look[3]) * e
				return c.p + c.x * lx + c.y * ly + c.z * lz
			end
			local fresh = k == 0
			local pace = (f.rate or 1) / CardDrive.FPS
			local want: vector
			local at, to = q.at, q.to or q.at
			local o1, o2, o3 = at[1] + (to[1] - at[1]) * e, at[2] + (to[2] - at[2]) * e, at[3] + (to[3] - at[3]) * e
			local tt = n / CardDrive.FPS
			local lean = 0
			local over: vector? = nil
			if d.kind == "air" and q.kind == "arm" and f.g then
				-- (Flying alongside, the camera banks into the turns too, about half as far.)
				lean = math.atan2(vector.dot(f.g, leftOf(unit(f.v))), math.max(f.g.y, 1))
				heel = if fresh then lean else heel + (lean - heel) * 0.06
				lean = heel * (q.heel or 0.5)
			end
			local sh = (q.shake or 0.5) * (0.5 + f.speed / 160)
			if q.kind == "mount" then
				pos = f.p + f.x * o1 + f.y * o2 + f.z * o3
				-- (Bolted on: it buzzes with the car instead of swaying.)
				pos += vector.create(noise(tt * 41, 1), noise(tt * 47, 2), noise(tt * 37, 3)) * (0.018 * sh)
				want = target(n + math.floor((q.lead or 0) * CardDrive.FPS))
				aim = if fresh then want else ease(aim, want, 60)
			elseif q.kind == "orbit" then
				-- (Round the car: `from` to `to` degrees off the way it's going, left positive.)
				local flat = unit(vector.create(f.v.x, 0, f.v.z) + f.z * 4)
				dir = if fresh then flat else unit(ease(dir, flat, 4 * lag))
				local an = math.rad((q.from or 0) + ((q.till or q.from or 0) - (q.from or 0)) * e)
				local out2 = o1
				high = if fresh then f.p.y else high + (f.p.y - high) * 0.1
				local spotAt = vector.create(f.p.x, high, f.p.z) + (dir * math.cos(an) + leftOf(dir) * math.sin(an)) * out2 + UP * o2
				pos = if fresh then spotAt else ease(pos + f.v * pace, spotAt, 9 * lag)
				want = target(n + math.floor((q.lead or 0) * CardDrive.FPS))
				aim = if fresh then want else ease(aim + f.v * pace, want, 10 * lag)
			elseif q.kind == "stand" then
				local p, t = on(w, (q.s or 0) + o3)
				pos = p + leftOf(t) * o1 + UP * o2 -- (sliding from `at` to `to`)
				want = target(n + math.floor(((q.lead or 0) - 0.05) * CardDrive.FPS))
				aim = if fresh then want else ease(aim, want, 16 * lag)
			elseif d.kind == "cling" then
				-- (Beside it, wherever the road takes it, half turning over with it.)
				local spotAt = f.p + f.x * o1 + f.y * o2 + f.z * o3
				pos = if fresh then spotAt else ease(pos + f.v * pace, spotAt, 7 * lag)
				want = target(n + math.floor((q.lead or 0) * CardDrive.FPS))
				aim = if fresh then want else ease(aim + f.v * pace, want, 9 * lag)
				over = f.y
			else
				-- (The camera car keeps to the road's own line, so every slide and lean of the car
				-- shows against it.)
				local _, t = on(w, f.s + 6)
				local flat = if d.kind == "air" then unit(vector.create(f.v.x, f.v.y * 0.6, f.v.z)) else t
				dir = if fresh then flat else unit(ease(dir, flat, 5 * lag))
				local l = leftOf(dir)
				local c = f.p
				local y = if d.kind == "air" then c.y else math.max(on(w, f.s).y, on(w, f.s + o3).y, c.y - 2.5)
				high = if fresh then y else high + (y - high) * (1 - math.exp(-(if d.kind == "air" then 5 else 3.5) * lag / CardDrive.FPS))
				local spotAt = vector.create(c.x, high, c.z) + l * o1 + UP * o2 + dir * o3
				if fresh then
					pos = spotAt
				else
					-- (Carried along with the car, so only what changes lags.)
					pos = ease(pos + f.v * pace, spotAt, 7 * lag)
				end
				want = target(n + math.floor((q.lead or 0) * CardDrive.FPS))
				aim = if fresh then want else ease(aim + f.v * pace, want, 9 * lag)
			end
			local reach = vector.magnitude(aim - pos)
			if over then
				local fwd = unit(aim - pos)
				local right = unit(vector.cross(fwd, UP))
				local full = math.atan2(-vector.dot(over, right), vector.dot(over, vector.cross(right, fwd)))
				-- (The long way round is never taken: from one frame to the next it turns a little.)
				if not fresh then
					full = heel + (full - heel + math.pi) % (math.pi * 2) - math.pi
				end
				heel = full
				lean = full * (q.heel or 0.5)
			end
			local hand = if q.kind == "mount" then 0 else sh * reach * 0.0045
			local aim2: vector? = nil
			local jolt = f.hit * 0.16 * (if q.kind == "stand" then 0.25 else 1) * math.sin(tt * 52)
			local wob = vector.create(noise(tt * 3.1, 4), noise(tt * 3.7, 9) + 0.4 * noise(tt * 11, 6), noise(tt * 2.9, 14)) * hand + UP * jolt
			-- A whip pan: in from one side as the shot starts, off to the other as it ends.
			local swing = 0
			if q.whip then
				swing += math.rad(q.whip) * math.max(0, 1 - k / (CardDrive.FPS * 0.26)) ^ 3
			end
			if q.off then
				swing += math.rad(q.off) * math.max(0, 1 - (count - 1 - k) / (CardDrive.FPS * 0.16)) ^ 2
			end
			if swing ~= 0 then
				aim2 = pos + spun(aim - pos, UP, swing)
			end
			local fov = q.fov + ((q.fov2 or q.fov) - q.fov) * e
			if q.hold then
				-- (Never wider than `fov`, nor longer than a lens anyone could hold still.)
				local size = q.hold / math.max(1, vector.magnitude(f.p - pos))
				fov = math.clamp(math.deg(math.atan(size / 2)) * 2, 3.5, fov)
			end
			table.insert(views, { p = pos, a = (aim2 or aim) + wob, fov = fov, tilt = (q.tilt or 0) + ((q.tilt2 or q.tilt or 0) - (q.tilt or 0)) * e + lean + noise(tt * 2.1, 17) * 0.006 * sh })
			table.insert(which, i)
			if k % 8 == 0 then
				rest()
			end
		end
		n0 += count
		clock += count / CardDrive.FPS
	end
end

-- Drives the car and films it. `rest` is called often: somewhere to wait for the next frame.
function CardDrive.shoot(car: Car, d: Drive, shots: { Shot }, rest: (() -> ())?): Film
	local out: Film = { car = {}, view = {}, shot = {}, time = 0, cuts = {} }
	local pause = rest or function() end
	if d.kind == "air" then
		fly(car, d, out.car, pause)
	elseif d.kind == "cling" then
		cling(car, d, out.car, pause)
	else
		drive(car, d, out.car, pause)
	end
	film(d, shots, out.car, out.view, out.shot, out.cuts, pause)
	out.time = #out.view / CardDrive.FPS
	return out
end

-- A film of several drives, one after another, as one: `legs` are { drive, shots } each, in the same
-- set. (A leg's cars match its views one for one, and a cut always falls between two.)
export type Leg = { drive: Drive, shots: { Shot } }
function CardDrive.film(car: Car, legs: { Leg }, rest: (() -> ())?): Film
	local all: Film = { car = {}, view = {}, shot = {}, time = 0, cuts = {} }
	for _, q in legs do
		local one = CardDrive.shoot(car, q.drive, q.shots, rest)
		local shots = #all.cuts
		for i, v in one.view do
			table.insert(all.car, one.car[math.min(i, #one.car)])
			table.insert(all.view, v)
			table.insert(all.shot, shots + one.shot[i])
		end
		for _, c in one.cuts do
			table.insert(all.cuts, all.time + c)
		end
		all.time += one.time
	end
	return all
end

-- The film's two frames either side of `t` seconds in (it goes round), and how far between them it
-- is: never across a cut.
function CardDrive.at(m: Film, t: number): (number, number, number)
	local x = (t % m.time) * CardDrive.FPS
	local i = math.clamp(math.floor(x) + 1, 1, #m.view)
	local j = math.min(i + 1, #m.view)
	if m.shot[j] ~= m.shot[i] then
		j = i
	end
	return i, j, x - (i - 1)
end

-- The moments of a film to draw once before it rolls: each shot's start and middle, and the first
-- time the car slides and is off the ground (its smoke, its trail).
function CardDrive.looks(film: Film): { number }
	local out: { number } = {}
	local slid, flew = false, false
	local first = 1
	for i in film.view do
		local f = film.car[i]
		local last = film.shot[i + 1] ~= film.shot[i]
		if last then
			table.insert(out, first)
			table.insert(out, (first + i) // 2)
			first = i + 1
		end
		if not slid and not f.air and f.slip > 9 then
			slid = true
			table.insert(out, i)
		end
		if not flew and f.air then
			flew = true
			table.insert(out, i)
		end
	end
	return out
end

return CardDrive
