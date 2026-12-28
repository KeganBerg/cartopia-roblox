--!strict
-- How grass, flowers, ferns and shrubs lean: aside from whoever walks or drives through them, a
-- little in the breeze, and back up with a soft wobble once they're let go. client/PlantSway moves
-- the plants with it. Plain arithmetic, so the tests and the preview tools can use it.
--
-- A lean is two numbers: how far the plant tips along x and along z, in radians.

local PlantLean = {}

-- A plant's give: 1 for grass, less for what's wide or woody (shared/Nature sets each one's).
PlantLean.WALK = 0.95 -- how far grass leans off someone on foot (radians)
PlantLean.DRIVE = 1.3 -- and under a car: nearly flat
local WALK_R = 2.4 -- studs round a walker that lean
local SIDE = 1.6 -- studs past a car's sides that do
local STIFF, DAMP = 190, 11 -- the spring back up: about two small wobbles
local HELD = 34 -- damping while it's pushed: it goes over at once and stays

export type Pusher = {
	x: number,
	y: number, -- the ground at their feet or wheels
	z: number,
	fx: number, -- which way they face, flat, one long
	fz: number,
	long: number?, -- a car's half length and half width; none: someone on foot
	wide: number?,
}

local function smooth(k: number): number
	k = math.clamp(k, 0, 1)
	return k * k * (3 - 2 * k)
end

-- How a plant at (x, y, z) leans off `p`, for one with a give of 1; 0, 0 out of its reach. `r`: how
-- far it stands out from its middle (a shrub's felt at its leaves, not only at its stem).
function PlantLean.push(x: number, y: number, z: number, p: Pusher, r: number?): (number, number)
	local dx, dz = x - p.x, z - p.z
	local up = p.y - y
	if up > 3.5 or up < -4 then
		return 0, 0 -- (jumped over it, or on another level)
	end
	local high = 1 - smooth((up - 1) / 2.5)
	local long, wide = p.long, p.wide
	if long and wide then
		local a, b = dx * p.fx + dz * p.fz, dx * -p.fz + dz * p.fx
		local out = math.max(math.abs(a) - long, math.abs(b) - wide) - (r or 0)
		if out >= SIDE then
			return 0, 0
		end
		-- (Under it, laid along its way and out to the nearer side.)
		local side = math.clamp(b / wide, -1, 1)
		local lx, lz = p.fx * 0.8 - p.fz * side, p.fz * 0.8 + p.fx * side
		local k = smooth(1 - out / SIDE) * high * PlantLean.DRIVE / math.sqrt(lx * lx + lz * lz)
		return lx * k, lz * k
	end
	local d = math.sqrt(dx * dx + dz * dz)
	local off = math.max(d - (r or 0), 0)
	if off >= WALK_R then
		return 0, 0
	end
	-- (Right underfoot it goes the way they're facing.)
	local near = smooth(1 - d / 0.6)
	local lx = if d > 1e-3 then dx / d else 0
	local lz = if d > 1e-3 then dz / d else 0
	lx, lz = lx * (1 - near) + p.fx * near, lz * (1 - near) + p.fz * near
	local k = smooth((1 - off / WALK_R) * 1.5) * high * PlantLean.WALK
	return lx * k, lz * k
end

-- The breeze's lean at (x, z), `t` seconds in, `gust` its strength (shared/WildAirLook): slow waves
-- running over the grass, each plant a little out of step (`own`, 0 to 1).
function PlantLean.breeze(x: number, z: number, t: number, gust: number, own: number): (number, number)
	local wave = t * 1.5 - (x + z * 0.4) * 0.09
	local lean = 0.045 * gust * (0.7 + math.sin(wave + own * 0.9) * 0.6 + math.sin(t * 3.1 + own * 6.28) * 0.18)
	local across = 0.012 * gust * math.sin(t * 2.3 + own * 12.6)
	return lean - across * 0.4, lean * 0.4 + across
end

-- One number of a lean `dt` seconds on: where it is and how fast it's going, towards `to`.
function PlantLean.spring(at: number, speed: number, to: number, held: boolean, dt: number): (number, number)
	local steps = math.max(1, math.ceil(dt / 0.0125))
	local h = dt / steps
	local damp = if held then HELD else DAMP
	for _ = 1, steps do
		speed = (speed + (to - at) * STIFF * h) / (1 + damp * h)
		at += speed * h
	end
	return at, speed
end

return PlantLean
