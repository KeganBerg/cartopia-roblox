--!strict
--!native
-- The Sundown Badlands (2026-12-25, Kegan: a desert "beyond the farms opposite to meridian"): a
-- desert past the world's +x/+z corner, reached by the Sundown Gap road (shared/Landscape.SUNDOWN_ROAD)
-- from the Farm Loop's corner through a canyon in the rim. Meridian City lies past the opposite
-- corner.
--
-- Its frame: u across the diagonal (toward +x/-z), v out along it from the world's middle, so the
-- world's corner is at (0, CORNER_V) and the world's two edges there run off at 45 degrees:
--   u = (x - z) / sqrt 2,  v = (x + z) / sqrt 2.
-- The open desert is a rounded oblong (|u| < U_HALF, V_TOP < v < V_END) walled all round by sheer red
-- cliffs; behind them high ground (a plateau of crags), falling away at its far sides (OUT past the
-- cliffs) to where the far land carries on, pressed down under it all (tools/models). Toward the
-- world's corner the high ground runs on up to the world's edge and meets the rim there, so the rim
-- and the desert's cliffs read as one range, cut only by the Sundown Gap's canyon. An invisible wall
-- stands at the cliffs' foot and along the canyon's sides (Desert.walls).
--
-- Plain arithmetic, so the tests and preview tools can use it:
--   Desert.inside(x, z)      the Terrain's ground here is this module's (server/Landscape)
--   Desert.sample(x, z)      the ground's height (and facts for its material)
--   Desert.material(...)     what the ground's top is made of
--   Desert.reachable(x, z)   where players can be (the canyon past the world's edge, the open desert)
--   Desert.fallen(x, y, z)   for client/LandCatch: well under the desert's ground
--   Desert.walls()           the invisible walls, as segments (server/Landscape builds them)

local function shared(name: string): any
	local env = (getfenv(1) :: any)
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end

local Landscape = shared("Landscape")

local Desert = {}

local R2 = math.sqrt(0.5)
Desert.CORNER_V = Landscape.REACH / R2 -- the world's corner, out along the diagonal
Desert.U_HALF = 1900 -- the open desert reaches this far each side of the diagonal
Desert.V_TOP = 9060 -- ... from here (its near cliffs, the Sundown Gap's canyon mouth)
Desert.V_END = 12600 -- ... to here
Desert.ROUND = 700 -- its corners are rounded this much
Desert.OUT = 340 -- the high ground reaches this far past the cliffs before falling to the far land
Desert.FLOOR_Y = 4 -- the desert floor's level
Desert.RIM_Y = -22 -- the ground at the high ground's far side, just over the far land pressed under it
Desert.CLIFF_RUN = 46 -- the cliffs' run, top to foot (in from the outline)
Desert.APRON = 90 -- their scree reaches this far out in front of their foot
Desert.WALL_IN = Desert.CLIFF_RUN - 3 -- the invisible wall stands this far in from the outline
-- Cactus Junction: the town where the Sundown Gap road comes in (step 1b dresses it), on a level
-- pad either side of the road.
Desert.JUNCTION = { u = 0, v = 9640, hu = 300, hv = 270, y = 5, ease = 70 }
-- Its Terrain colours (global: these materials are only used here and on the rim by the +x/+z
-- corner; server/Landscape sets them).
Desert.COLOURS = { Sandstone = "#b25d3a", Limestone = "#d6a874", Salt = "#efe9dc" }
-- The box the Terrain is written over: past the world's edge only (Desert.inside).
Desert.BOX = {
	u0 = -Desert.U_HALF - Desert.OUT,
	u1 = Desert.U_HALF + Desert.OUT,
	v0 = Desert.CORNER_V - Desert.U_HALF - Desert.OUT,
	v1 = Desert.V_END + Desert.OUT,
}

local BED = 20 -- the land this close to a road lies at its level (shared/Landscape's)
local hash = Landscape.hash

local function smooth(e0: number, e1: number, x: number): number
	local t = math.clamp((x - e0) / (e1 - e0), 0, 1)
	return t * t * (3 - 2 * t)
end

local function lerp(a: number, b: number, t: number): number
	return a + (b - a) * t
end

local function vnoise(x: number, z: number, seed: number): number
	local ix, iz = math.floor(x), math.floor(z)
	local fx, fz = x - ix, z - iz
	local ux, uz = fx * fx * (3 - 2 * fx), fz * fz * (3 - 2 * fz)
	local a, b = hash(ix, iz, seed), hash(ix + 1, iz, seed)
	local c, d = hash(ix, iz + 1, seed), hash(ix + 1, iz + 1, seed)
	return lerp(lerp(a, b, ux), lerp(c, d, ux), uz)
end

local function fbm(x: number, z: number, seed: number, octaves: number): number
	local sum, amp, norm = 0, 0.5, 0
	for o = 1, octaves do
		sum += vnoise(x, z, seed + o * 17) * amp
		norm += amp
		amp *= 0.5
		x, z = x * 2.03 + 11.7, z * 2.03 - 5.3
	end
	return sum / norm
end

-- Sharp ridges (craggy tops), 0..1.
local function ridge(x: number, z: number, seed: number, octaves: number): number
	local sum, amp, norm, weight = 0, 0.5, 0, 1
	for o = 1, octaves do
		local n = 1 - math.abs(vnoise(x, z, seed + o * 31) * 2 - 1)
		n = n * n * weight
		weight = math.clamp(n * 1.6, 0, 1)
		sum += n * amp
		norm += amp
		amp *= 0.5
		x, z = x * 2.11 - 7.1, z * 2.11 + 3.9
	end
	return sum / norm
end

-- (u, v) of (x, z), and back.
function Desert.frame(x: number, z: number): (number, number)
	return (x - z) * R2, (x + z) * R2
end
function Desert.toWorld(u: number, v: number): (number, number)
	return (v + u) * R2, (v - u) * R2
end

-- How far (u, v) is inside a rounded oblong (negative outside).
local function oblong(u: number, v: number, v0: number, v1: number): number
	local R = Desert.ROUND
	local qu = math.abs(u) - (Desert.U_HALF - R)
	local qv = math.abs(v - (v0 + v1) / 2) - ((v1 - v0) / 2 - R)
	local ou, ov = math.max(qu, 0), math.max(qv, 0)
	return -(math.sqrt(ou * ou + ov * ov) + math.min(math.max(qu, qv), 0) - R)
end

-- How the cliffs' line wanders in and out (buttresses and bays), studs.
local function wander(x: number, z: number): number
	return 70 * (fbm(x / 520, z / 520, 501, 3) - 0.5) + 26 * (fbm(x / 130, z / 130, 502, 2) - 0.5)
end

-- How far (x, z) is inside the open desert's outline (negative outside: in the high ground).
function Desert.inward(x: number, z: number): number
	local u, v = Desert.frame(x, z)
	return oblong(u, v, Desert.V_TOP, Desert.V_END) + wander(x, z)
end

-- How far (x, z) is inside the high ground's far sides (the outline, OUT further out, and carried
-- on toward the world, so beside the world's edge it never falls away).
local function backward(u: number, v: number): number
	return oblong(u, v, Desert.CORNER_V - 3000, Desert.V_END) + Desert.OUT
end

-- Whether (x, z) is past the world's edge by its +x/+z corner.
local function past(x: number, z: number): number
	return math.max(x, z) - Landscape.REACH
end

function Desert.inside(x: number, z: number): boolean
	if past(x, z) <= 0 then
		return false
	end
	local u, v = Desert.frame(x, z)
	local B = Desert.BOX
	return u > B.u0 and u < B.u1 and v < B.v1 and v > B.v0
end

-- Within margin of the desert's box, past the world's edge (server/Landscape's sampling reaches a
-- little over).
function Desert.near(x: number, z: number, margin: number?): boolean
	local m = margin or 0
	if past(x, z) <= -m then
		return false
	end
	local u, v = Desert.frame(x, z)
	local B = Desert.BOX
	return u > B.u0 - m and u < B.u1 + m and v < B.v1 + m and v > B.v0 - m
end

-- How far (x, z) is outside Cactus Junction's pad (0 inside).
function Desert.junction(x: number, z: number): number
	local u, v = Desert.frame(x, z)
	local J = Desert.JUNCTION
	local du = math.max(0, math.abs(u - J.u) - J.hu)
	local dv = math.max(0, math.abs(v - J.v) - J.hv)
	return math.sqrt(du * du + dv * dv)
end

-- The ground's height at (x, z) (Landscape.Sample's shape: road is how far the nearest road's
-- middle is; lake and yard don't apply).
function Desert.sample(x: number, z: number): { h: number, road: number, lake: number, yard: number? }
	local u, v = Desert.frame(x, z)
	-- The floor: a gentle roll.
	local floor = Desert.FLOOR_Y + 6 * (fbm(x / 260, z / 260, 503, 3) - 0.5) + 2 * (fbm(x / 60, z / 60, 504, 2) - 0.5)
	-- Cactus Junction's pad, easing into it.
	local jd = Desert.junction(x, z)
	local J = Desert.JUNCTION
	if jd < J.ease then
		floor = lerp(J.y, floor, smooth(0, J.ease, jd))
	end
	-- The roads, levelled into it.
	local d, top, kind = Landscape.road(x, z)
	if top then
		local diff = math.abs(floor - top)
		floor = lerp(top, floor, smooth(BED, BED + math.min(40 + diff * 1.3, 260), d))
	end
	-- The cliffs round it, and the high ground behind them.
	local din = Desert.inward(x, z)
	local foot = Desert.CLIFF_RUN
	local lift = 0
	if din < foot + Desert.APRON then
		-- The scree: a bumpy apron rising to the cliff's foot.
		local scree = 24 * (1 - smooth(foot, foot + Desert.APRON, din)) * (0.6 + 0.8 * fbm(x / 70, z / 70, 505, 2))
		-- The cliff: sheer, with ledges (strata) in its face, its top a plateau of crags.
		local k = smooth(foot, 0, din) ^ 0.6
		k = 0.8 * k + 0.2 * math.floor(k * 5 + 0.5) / 5
		local cliff = (150 + 110 * fbm(x / 520, z / 520, 506, 3)) * k
		local crags = 150 * ridge(x / 430, z / 430, 507, 5) ^ 1.3 * smooth(-10, -260, din)
		lift = scree + cliff + crags
		-- Down at the high ground's far sides, to just over the far land.
		local back = backward(u, v)
		if back < 320 then
			local f = smooth(0, 300, back)
			lift = lerp(Desert.RIM_Y - floor, lift, f)
		end
	end
	-- (The Sundown Gap's canyon runs on through the high ground to the desert.)
	if kind == Landscape.SUNDOWN and lift > 0 then
		lift *= smooth(Landscape.SUNDOWN_CANYON - 12, Landscape.SUNDOWN_CANYON + 110, d)
	end
	local h = floor + lift
	-- At the world's edge, its ground there (the rim's, the canyon's): the two run on into each other.
	local p = past(x, z)
	if p < 200 then
		local R = Landscape.REACH
		h = lerp(Landscape.sample(math.min(x, R), math.min(z, R)).h, h, smooth(0, 200, p))
	end
	return { h = h, road = d, lake = 9, yard = nil }
end

-- What the ground's top at (x, z) is made of (s from Desert.sample, slope rise over run): the roads'
-- asphalt and verges, sand with patches of pale hardpan on the floor, red rock in the cliffs.
function Desert.material(x: number, z: number, s: { h: number, road: number }, slope: number, season: string?): string
	if s.road < Landscape.ROAD_HALF then
		return "Asphalt"
	end
	if s.road < Landscape.SHOULDER then
		-- (A pale gravel verge: the farms' Pavement drew as herringbone brick out here, Studio.)
		return "Limestone"
	end
	if slope > 0.4 or s.h > Desert.FLOOR_Y + 30 then
		return Landscape.redRock(x, s.h, z, slope)
	end
	-- (Hardpan: cracked pale earth in broad patches, never right by the road.)
	if fbm(x / 180, z / 180, 508, 3) > 0.6 and s.road > Landscape.SHOULDER + 12 then
		return "Limestone"
	end
	return "Sand"
end

-- Where players can be: in the canyon past the world's edge, or in the open desert (inside the
-- cliffs' wall).
function Desert.reachable(x: number, z: number): boolean
	if past(x, z) <= 0 or not Desert.inside(x, z) then
		return false
	end
	local d, _, kind = Landscape.road(x, z)
	if kind == Landscape.SUNDOWN and d < Landscape.SUNDOWN_CANYON then
		return true
	end
	return Desert.inward(x, z) > Desert.WALL_IN
end

-- Well under the desert's ground (fell through, or the Terrain hasn't streamed in yet): true, with
-- where to stand (the ground's height, here).
function Desert.fallen(x: number, y: number, z: number): (boolean, number?)
	if y < -400 or not Desert.reachable(x, z) then
		return false, nil
	end
	local g = Desert.sample(x, z).h
	if y < g - 8 then
		return true, g
	end
	return false, nil
end

-- The invisible walls, as segments { x0, z0, x1, z1 }: round the open desert at the cliffs' foot
-- (open where the canyon comes in), and along the canyon's sides back to the rim's own wall
-- (shared/Landscape.sundownWalls).
function Desert.walls(): { { number } }
	local out: { { number } } = {}
	local L = Desert.WALL_IN
	local R = Desert.ROUND
	local vc = (Desert.V_TOP + Desert.V_END) / 2
	local hu, hv = Desert.U_HALF - R, (Desert.V_END - Desert.V_TOP) / 2 - R
	-- Round the oblong's outline (straights and quarter rounds), stepping in to the wall's line.
	local pts: { { number } } = {}
	local SEG = 30
	local function at(u: number, v: number, nu: number, nv: number)
		-- (nu, nv: outward.) The point inward from it where Desert.inward is L.
		local x, z = Desert.toWorld(u, v)
		local inset = L
		for _ = 1, 3 do
			local wx, wz = Desert.toWorld(u - nu * inset, v - nv * inset)
			inset = L - wander(wx, wz)
			x, z = wx, wz
		end
		table.insert(pts, { x, z })
	end
	local corners = { { hu, hv }, { -hu, hv }, { -hu, -hv }, { hu, -hv } }
	for side = 0, 3 do
		local ang = side * math.pi / 2
		local nu, nv = math.cos(ang), math.sin(ang)
		local tu, tv = -nv, nu
		local span = if side % 2 == 0 then hv else hu
		local t = -span
		local cu = if side % 2 == 0 then (hu + R) * nu else 0
		local cv = if side % 2 == 1 then (hv + R) * nv else 0
		while t < span do
			at(cu + tu * t, vc + cv + tv * t, nu, nv)
			t += SEG
		end
		local c = corners[side + 1]
		local steps = math.ceil(R * math.pi / 2 / SEG)
		for q = 0, steps - 1 do
			local a = ang + (math.pi / 2) * q / steps
			local ou, ov = math.cos(a), math.sin(a)
			at(c[1] + ou * R, vc + c[2] + ov * R, ou, ov)
		end
	end
	table.insert(pts, pts[1])
	-- (Open across the canyon's floor, where it comes in: its own walls carry on from there.)
	local function open(x: number, z: number): boolean
		local d, _, kind = Landscape.road(x, z)
		return kind == Landscape.SUNDOWN and d < Landscape.SUNDOWN_CANYON
	end
	for k = 1, #pts - 1 do
		local a, b = pts[k], pts[k + 1]
		local near, _, kind = Landscape.road(a[1], a[2])
		if kind ~= Landscape.SUNDOWN or near > SEG * 3 then
			table.insert(out, { a[1], a[2], b[1], b[2] })
			continue
		end
		-- Near it: in short steps, leaving out those over the canyon's floor.
		local dx, dz = b[1] - a[1], b[2] - a[2]
		local steps = math.ceil(math.sqrt(dx * dx + dz * dz) / 2)
		local from: number? = nil
		for q = 0, steps do
			local t0, t1 = q / steps, math.min(1, (q + 1) / steps)
			local shut = q < steps and not open(a[1] + dx * (t0 + t1) / 2, a[2] + dz * (t0 + t1) / 2)
			if shut and not from then
				from = t0
			elseif not shut and from then
				table.insert(out, { a[1] + dx * from, a[2] + dz * from, a[1] + dx * t0, a[2] + dz * t0 })
				from = nil
			end
		end
	end
	-- The canyon's sides, from the rim's wall to the desert's.
	for _, w in Landscape.sundownWalls(Desert.V_TOP + L + 40) do
		table.insert(out, w)
	end
	return out
end

return Desert
