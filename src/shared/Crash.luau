--!strict
-- Car-to-car crashes, as flat 2D maths on the ground (x, z) so it runs anywhere, the tests too.
-- client/Crashes uses it for the player's car against the traffic, against other players' cars,
-- and for knocked traffic cars hitting the cars round them.
--
-- A car is a box: its middle, the way its nose points and half its length and width. Two boxes
-- that overlap push apart along the side they overlap least on (the separating axis test), and
-- trade speed there like two bodies bumping: the heavier car (the bigger footprint: a truck, say)
-- shoves the lighter one further. A hit off the middle spins the car that's hit.

local Crash = {}

-- How bouncy a car-to-car hit is (0: they stick together, 1: they bounce off with all their speed).
Crash.BOUNCE = 0.3

export type Box = {
	x: number,
	z: number,
	fx: number, -- the nose's way (unit)
	fz: number,
	hl: number, -- half its length (along the nose)
	hw: number, -- half its width
}

export type Body = {
	vx: number,
	vz: number,
	w: number, -- spin round the up axis (radians a second, + turns the nose from +x towards -z)
	m: number, -- mass (math.huge: it pushes but isn't pushed)
	i: number, -- spin inertia (math.huge: it isn't spun)
}

export type Hit = {
	nx: number, -- the push's way, from a towards b (unit)
	nz: number,
	depth: number, -- how far they overlap along it
	px: number, -- where they touch
	pz: number,
}

function Crash.box(x: number, z: number, fx: number, fz: number, hl: number, hw: number): Box
	local len = math.sqrt(fx * fx + fz * fz)
	if len < 1e-6 then
		fx, fz, len = 0, 1, 1
	end
	return { x = x, z = z, fx = fx / len, fz = fz / len, hl = hl, hw = hw }
end

-- A car's weight from its footprint (a long truck is several small cars), and how hard it is to
-- spin (a solid slab's).
function Crash.mass(hl: number, hw: number): (number, number)
	local m = 4 * hl * hw
	return m, m * ((2 * hl) ^ 2 + (2 * hw) ^ 2) / 12
end

-- The box's four corners.
local function corners(b: Box): { number }
	-- Right of the nose (fx, fz) is (fz, -fx).
	local ax, az = b.fx * b.hl, b.fz * b.hl
	local rx, rz = b.fz * b.hw, -b.fx * b.hw
	return {
		b.x + ax + rx,
		b.z + az + rz,
		b.x + ax - rx,
		b.z + az - rz,
		b.x - ax - rx,
		b.z - az - rz,
		b.x - ax + rx,
		b.z - az + rz,
	}
end

-- Whether point (x, z) is inside the box, and how deep (the least distance out of it).
local function inside(b: Box, x: number, z: number): number
	local dx, dz = x - b.x, z - b.z
	local along = math.abs(dx * b.fx + dz * b.fz)
	local across = math.abs(dx * b.fz - dz * b.fx)
	return math.min(b.hl - along, b.hw - across)
end

-- How far the box reaches along a unit axis, either way from its middle.
local function reach(b: Box, ax: number, az: number): number
	return b.hl * math.abs(b.fx * ax + b.fz * az) + b.hw * math.abs(b.fz * ax - b.fx * az)
end

-- Whether boxes a and b overlap, and if so how to push them apart (the way from a to b).
function Crash.hit(a: Box, b: Box): Hit?
	local axes = { a.fx, a.fz, a.fz, -a.fx, b.fx, b.fz, b.fz, -b.fx }
	local dx, dz = b.x - a.x, b.z - a.z
	local best, bx, bz = math.huge, 0, 0
	for k = 1, 7, 2 do
		local ax, az = axes[k], axes[k + 1]
		local d = dx * ax + dz * az
		local over = reach(a, ax, az) + reach(b, ax, az) - math.abs(d)
		if over <= 0 then
			return nil
		end
		if over < best then
			best = over
			local s = if d < 0 then -1 else 1
			bx, bz = ax * s, az * s
		end
	end
	-- Where they touch: the corners of each inside the other (or half way between their middles).
	local sx, sz, n = 0, 0, 0
	local ca, cb = corners(a), corners(b)
	for k = 1, 7, 2 do
		if inside(b, ca[k], ca[k + 1]) >= 0 then
			sx += ca[k]
			sz += ca[k + 1]
			n += 1
		end
		if inside(a, cb[k], cb[k + 1]) >= 0 then
			sx += cb[k]
			sz += cb[k + 1]
			n += 1
		end
	end
	local px, pz
	if n > 0 then
		px, pz = sx / n, sz / n
	else
		px, pz = (a.x + b.x) / 2, (a.z + b.z) / 2
	end
	return { nx = bx, nz = bz, depth = best, px = px, pz = pz }
end

-- How hard tyres and panels grip as two cars scrape past each other (of the push between them):
-- a side swipe drags the other car along the way you're going and turns it.
Crash.GRIP = 1.0
-- Overlapping cars push apart at least this fast for each stud they overlap, so two cars side by
-- side (no closing speed) still lean on each other.
Crash.PRESS = 6
-- And cars scraping past each other shove apart a little with the speed of the scrape (bent panels
-- and wheels catching), which is what lets the grip drag the other car along.
Crash.SCRAPE = 0.8

-- The bump: changes the bodies' speeds and spins (in place) for boxes a and b touching as `hit`
-- says. Returns how hard they hit (the closing speed along the push, studs a second) and how fast
-- they were scraping past each other; nothing changes when they're already parting fast enough.
function Crash.bump(a: Box, ba: Body, b: Box, bb: Body, hit: Hit, bounce: number?): (number, number)
	local e = bounce or Crash.BOUNCE
	local nx, nz = hit.nx, hit.nz
	local tx, tz = -nz, nx
	local rax, raz = hit.px - a.x, hit.pz - a.z
	local rbx, rbz = hit.px - b.x, hit.pz - b.z
	-- Each body's speed at the touching point (spin w round +y moves a point at r by (w*rz, -w*rx)).
	local vax, vaz = ba.vx + ba.w * raz, ba.vz - ba.w * rax
	local vbx, vbz = bb.vx + bb.w * rbz, bb.vz - bb.w * rbx
	local rx, rz = vax - vbx, vaz - vbz
	local closing = rx * nx + rz * nz
	local slide = rx * tx + rz * tz
	-- How fast they should be parting after: bounced off, easing out of the overlap, or shoved
	-- apart by the scrape.
	local want = math.max(if closing > 0 then e * closing else 0, hit.depth * Crash.PRESS, math.abs(slide) * Crash.SCRAPE)
	local need = want + closing
	if need <= 0 then
		return 0, 0
	end
	-- How much a push at the touching point turns each body, along the push and along the scrape.
	local ta = raz * nx - rax * nz
	local tb = rbz * nx - rbx * nz
	local inv = 1 / ba.m + 1 / bb.m + ta * ta / ba.i + tb * tb / bb.i
	if inv <= 0 then
		return 0, 0
	end
	local j = need / inv
	-- The scrape: grip pulls their touching points towards the same speed, no harder than the push
	-- between them allows.
	local sa = raz * tx - rax * tz
	local sb = rbz * tx - rbx * tz
	local invT = 1 / ba.m + 1 / bb.m + sa * sa / ba.i + sb * sb / bb.i
	local f = if invT > 0 then math.clamp(slide / invT, -Crash.GRIP * j, Crash.GRIP * j) else 0
	-- The push on b (and the opposite on a): j along n, f along t.
	local px, pz = nx * j + tx * f, nz * j + tz * f
	ba.vx -= px / ba.m
	ba.vz -= pz / ba.m
	ba.w -= (raz * px - rax * pz) / ba.i
	bb.vx += px / bb.m
	bb.vz += pz / bb.m
	bb.w += (rbz * px - rbx * pz) / bb.i
	return math.max(closing, 0), math.abs(slide)
end

-- How far to move each of a and b (along the push: a back, b on) so they no longer overlap: the
-- lighter one moves more, one that isn't pushed (mass math.huge) not at all.
function Crash.apart(ma: number, mb: number, depth: number): (number, number)
	local ia = if ma == math.huge then 0 else 1 / ma
	local ib = if mb == math.huge then 0 else 1 / mb
	if ia + ib <= 0 then
		return 0, 0
	end
	return depth * ia / (ia + ib), depth * ib / (ia + ib)
end

return Crash
