--!strict
-- The Ring Gallery as a road, for the two drives in shared/MotorNight's story: the way round it (s studs
-- along, from inside the front doors, east first), then
--
--   the chase      four shutters across the drive and the plates that drop them; Pip, who keeps ahead of
--                  the fire engine, turns back at a shut one and slips by when he's cornered. There's
--                  power for two shutters at a time: he's caught between two that are next to each other.
--   Sunrise Run    a lap in the Masquerade and out of the front doors, keeping out of the sun that comes
--                  in at the windows.
--
-- Block space (shared/MotorMuseum). Plain arithmetic, for server/ and client/MotorNight and the tests.

local function shared(name: string): any
	local env = getfenv(1) :: any
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end

local M = shared("MotorMuseum")

local Ring = {}

-- ---- The way round --------------------------------------------------------------------------------

-- The middle of the drive: its straights' lines, and how round its corners are.
local E, N, S, R = 131.5, -112, 95, 22
Ring.HALF = 9 -- a car's middle can be this far either side of it, all the way round
type Leg = { len: number, a: number, l: number, da: number, dl: number, bend: boolean }
local LEGS: { Leg } = {}
local function straight(a: number, l: number, da: number, dl: number, len: number)
	table.insert(LEGS, { len = len, a = a, l = l, da = da, dl = dl, bend = false })
end
-- (A quarter turn to the right round (a, l), beginning along (da, dl).)
local function bend(a: number, l: number, da: number, dl: number)
	table.insert(LEGS, { len = R * math.pi / 2, a = a, l = l, da = da, dl = dl, bend = true })
end
straight(0, S, 1, 0, E - R)
bend(E - R, S - R, 1, 0)
straight(E, S - R, 0, -1, S - N - 2 * R)
bend(E - R, N + R, 0, -1)
straight(E - R, N, -1, 0, 2 * (E - R))
bend(R - E, N + R, -1, 0)
straight(-E, N + R, 0, 1, S - N - 2 * R)
bend(R - E, S - R, 0, 1)
straight(R - E, S, 1, 0, E - R)
Ring.LEN = 0
for _, g in LEGS do
	Ring.LEN += g.len
end
local LEN: number = Ring.LEN

-- The place s along, `off` out from the middle (towards the outer walls): a, l and the way it goes.
function Ring.at(s: number, off: number?): (number, number, number, number)
	local q = s % LEN
	local o = off or 0
	for _, g in LEGS do
		if q <= g.len then
			-- (Out is (-dl, da) from the way it goes.)
			local oa, ol = -g.dl, g.da
			if not g.bend then
				return g.a + g.da * q + oa * o, g.l + g.dl * q + ol * o, g.da, g.dl
			end
			local c, n = math.cos(q / R), math.sin(q / R)
			return g.a + (oa * c + g.da * n) * (R + o), g.l + (ol * c + g.dl * n) * (R + o), g.da * c - oa * n, g.dl * c - ol * n
		end
		q -= g.len
	end
	return Ring.at(0, o)
end
-- The nearest place on it to (a, l): how far along, and how far out from its middle.
function Ring.near(a: number, l: number): (number, number)
	local best, bs, bo = math.huge, 0, 0
	local from = 0
	for _, g in LEGS do
		local oa, ol = -g.dl, g.da
		local xa, xl = a - g.a, l - g.l
		local along, out = xa * g.da + xl * g.dl, xa * oa + xl * ol
		local s, o = 0, 0
		if g.bend then
			local th = math.clamp(math.atan2(along, out), 0, math.pi / 2)
			s, o = th * R, math.sqrt(along * along + out * out) - R
		else
			s, o = math.clamp(along, 0, g.len), out
		end
		local pa, pl = Ring.at(from + math.clamp(s, 0.001, g.len - 0.001), 0)
		local d = (a - pa) ^ 2 + (l - pl) ^ 2
		if d < best then
			best, bs, bo = d, from + s, o
		end
		from += g.len
	end
	return bs % LEN, bo
end
-- How far on from s0 s1 is, going the way round (0 to LEN); and the short way (either sign).
function Ring.ahead(s0: number, s1: number): number
	return (s1 - s0) % LEN
end
function Ring.gap(s0: number, s1: number): number
	local d = (s1 - s0) % LEN
	return if d > LEN / 2 then d - LEN else d
end

-- ---- The chase ------------------------------------------------------------------------------------

-- The shutters, clear of doors, windows' sills and what stands along the walls; each has a plate either
-- side of it, on the outer half of the drive on one side and the inner half on the other.
local function along(a: number, l: number): number
	return (Ring.near(a, l))
end
Ring.SHUTTERS = { along(76, S), along(E, -28), along(0, N), along(-E, 0) } :: { number }
Ring.PLATE = { before = 30, off = 5, w = 7.5, d = 9 }
export type Plate = { s: number, off: number, shutter: number }
Ring.PLATES = {} :: { Plate }
for i, s in Ring.SHUTTERS do
	for _, q in { -1, 1 } do
		table.insert(Ring.PLATES, { s = (s + q * Ring.PLATE.before) % LEN, off = q * Ring.PLATE.off * (if i % 2 == 0 then 1 else -1), shutter = i })
	end
end
-- The plate a car's middle at (s, off) is on.
function Ring.plateAt(s: number, off: number): Plate?
	for _, p in Ring.PLATES do
		if math.abs(Ring.gap(p.s, s)) < Ring.PLATE.d / 2 + 2 and math.abs(off - p.off) < Ring.PLATE.w / 2 + 1 then
			return p
		end
	end
	return nil
end

-- A shutter comes down a moment after its plate's crossed, and goes up again once there's no more power
-- for it: after `hold` seconds, or when a third is asked for (the oldest goes).
Ring.SHUT = { delay = 1.1, fall = 0.6, atOnce = 2 }
Ring.CATCHES = { { hold = 34, speed = 44 }, { hold = 30, speed = 47 }, { hold = 26, speed = 50 } }
-- shut: when each shutter was asked for (nil: up).
export type Shut = { [number]: number }
function Ring.press(shut: Shut, k: number, t: number): boolean
	if shut[k] then
		return false
	end
	local n, oldest = 0, nil
	for i, at in shut do
		n += 1
		if not oldest or at < shut[oldest] then
			oldest = i
		end
	end
	if n >= Ring.SHUT.atOnce and oldest then
		shut[oldest] = nil
	end
	shut[k] = t
	return true
end
-- How far down shutter k is (0 up, 1 shut).
function Ring.down(shut: Shut, k: number, t: number): number
	local at = shut[k]
	return if at then math.clamp((t - at - Ring.SHUT.delay) / Ring.SHUT.fall, 0, 1) else 0
end
function Ring.tire(shut: Shut, hold: number, t: number)
	for k, at in table.clone(shut) do
		if t - at > hold then
			shut[k] = nil
		end
	end
end

-- Pip: how far along, which way he's going (1 on, -1 back), how fast, how far out; until when he's
-- slipping past somebody.
export type Pip = { s: number, dir: number, v: number, off: number, slip: number, turned: number }
function Ring.pip(s: number): Pip
	return { s = s, dir = 1, v = 0, off = 0, slip = -1, turned = -10 }
end
-- How far it is from s, going dir, to the nearest shut shutter (math.huge: there's none).
function Ring.shutAhead(shut: Shut, s: number, dir: number, t: number): number
	local best = math.huge
	for k in shut do
		if Ring.down(shut, k, t) > 0.5 then
			local at = Ring.SHUTTERS[k]
			best = math.min(best, if dir > 0 then Ring.ahead(s, at) else Ring.ahead(at, s))
		end
	end
	return best
end
-- Shut in between two next to each other?
function Ring.boxed(shut: Shut, s: number, t: number): boolean
	local on, back = Ring.shutAhead(shut, s, 1, t), Ring.shutAhead(shut, s, -1, t)
	if on == math.huge or on + back > LEN - 1 then
		return false
	end
	for k, at in Ring.SHUTTERS do
		if Ring.down(shut, k, t) <= 0.5 and Ring.ahead(s - back, at) < on + back then
			return false
		end
	end
	return true
end
-- One step for Pip, somebody driving at (s, off): he keeps `keep` ahead of them, turns round at a shut
-- shutter, and slips by whoever's got him in a corner. Changes him; says "turn" or "slip" when he does.
Ring.PIP = { keep = 70, cautious = 26, top = 78, corner = 130, slipFor = 1.6 }
function Ring.step(p: Pip, shut: Shut, s: number, off: number, speed: number, t: number, dt: number): string?
	local C = Ring.PIP
	local said: string? = nil
	local gap = Ring.gap(p.s, s) * p.dir -- (over 0: they're ahead of him)
	local wall = Ring.shutAhead(shut, p.s, p.dir, t)
	local behind = Ring.shutAhead(shut, p.s, -p.dir, t)
	local slipping = t < p.slip
	if t - p.turned > 0.9 and not slipping then
		if wall < C.cautious then
			p.dir, p.turned, p.v = -p.dir, t, p.v * 0.35
			said = "turn"
		elseif gap > 0 and gap < 58 then
			if behind < C.corner then
				p.slip = t + C.slipFor
				said = "slip"
			else
				p.dir, p.turned, p.v = -p.dir, t, p.v * 0.35
				said = "turn"
			end
		end
	end
	slipping = t < p.slip
	-- (Quicker the nearer they are, so nobody ever simply runs him down.)
	local near = math.abs(Ring.gap(p.s, s))
	local want = if slipping then C.top elseif near < C.keep then speed + (C.top - speed) * (1 - near / C.keep) else speed * 0.8
	if wall < 60 and not slipping then
		want = math.min(want, 16 + wall * 0.6)
	end
	p.v += math.clamp(want - p.v, -70 * dt, 60 * dt)
	local go = p.v * dt
	if wall - go < 7 then
		go = math.max(0, wall - 7)
	end
	p.s = (p.s + p.dir * go) % LEN
	-- (On whichever side they aren't, slipping by; weaving a little otherwise.)
	local side = if slipping then (if off > 0 then -7.5 else 7.5) else math.sin(p.s * 0.045) * 4
	p.off += math.clamp(side - p.off, -22 * dt, 22 * dt)
	return said
end
Ring.CHASE_LEAST = 20 -- the least seconds the three catches take anyone

-- ---- The Sunrise Run ------------------------------------------------------------------------------

-- The sun comes in at the windows: patches of it across the drive, wide as the window, on the outer
-- half, the inner half or right over it. Clouds go by: each comes and goes (seconds on, seconds off).
export type Sun = { s: number, half: number, from: number, to: number, on: number, off: number, at: number }
Ring.SUNS = {} :: { Sun }
local function sun(a: number, l: number, half: number, side: number, on: number, off: number, at: number)
	local s = along(a, l)
	local from, to = -15, 15
	if side > 0 then
		from = -1.5
	elseif side < 0 then
		to = 1.5
	end
	table.insert(Ring.SUNS, { s = s, half = half, from = from, to = to, on = on, off = off, at = at })
end
-- (side: 1 the outer half, -1 the inner, 0 all of it. off 0: it never goes.)
sun(54, S, 6, 1, 1, 0, 0)
sun(80, S, 6, -1, 1, 0, 0)
sun(E, 60, 7, 1, 1, 0, 0)
sun(E, 25, 7, 0, 3.4, 3.2, 0)
sun(E, -10, 7, -1, 1, 0, 0)
sun(E, -45, 7, 0, 3.4, 3, 1.6)
sun(E, -80, 6, 1, 1, 0, 0)
sun(70, N, 7, 0, 3, 3, 0.8)
sun(28, N, 7, 1, 1, 0, 0)
sun(0, N, 7, -1, 1, 0, 0)
sun(-28, N, 7, 1, 1, 0, 0)
sun(-70, N, 7, 0, 3, 2.8, 2.4)
sun(-E, -58, 6, -1, 1, 0, 0)
sun(-E, -20, 7, 0, 3.4, 2.8, 0)
sun(-E, 20, 7, 1, 1, 0, 0)
sun(-E, 56, 7, 0, 3.4, 2.8, 3)
sun(-80, S, 6, 1, 1, 0, 0)
sun(-54, S, 6, -1, 1, 0, 0)
sun(-24, S, 6, 0, 3, 2.8, 1)
-- How bright patch i is at t (0 none, 1 full): it warms up and fades over half a second.
function Ring.sunAt(i: number, t: number): number
	local p = Ring.SUNS[i]
	if p.off <= 0 then
		return 1
	end
	local at = (t + p.at) % (p.on + p.off)
	return if at < p.on then math.clamp(math.min(at, p.on - at) / 0.5, 0, 1) else 0
end
-- The patch a car's middle at (s, off) is in.
function Ring.sunny(s: number, off: number, t: number): number?
	for i, p in Ring.SUNS do
		if math.abs(Ring.gap(p.s, s)) < p.half + 1 and off > p.from - 1 and off < p.to + 1 and Ring.sunAt(i, t) > 0.6 then
			return i
		end
	end
	return nil
end
Ring.STONE = 1 -- seconds in the sun before the car's stone
-- Where the run begins, its three checkpoints (in the shade), its end out on the carpet.
Ring.CHECKS = { 4, along(E, -62), along(-48, N), along(-E, 38) } :: { number }
Ring.REACH = 16 -- how near a checkpoint counts
Ring.OUT = { a = 0, l = 124, r = 13 }
Ring.SUNRISE_LEAST = 18

return Ring
