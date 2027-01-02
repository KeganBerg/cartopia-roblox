--!strict
-- The street grids of Velora City (shared/Metro) and Downtown Highvale (shared/Downtown), as the
-- life on them sees them: the road traffic (client/WorldLife) drives their streets and the city's
-- highway, and the people (client/CityLife) walk their sidewalks and cross at the zebras.
--
-- Each city is a District: its streets' middle lines in its own frame (x across, z along; turned
-- `yaw` about the vertical into the world), the streets' and sidewalks' tops, which blocks are
-- parks, and the traffic lights at its inner crossings (the two corner poles each city's crossing
-- draws). The lights run one cycle for everyone (server time), each crossing a little out of step
-- with the next:
--   x green, x yellow, all red, z green, z yellow, all red.
-- People cross with the traffic going their way, starting only as its green begins; cars turning
-- across a zebra wait for them (client/WorldLife).
--
-- Plain arithmetic, so the tests can use it.

local env = (getfenv(1) :: any)
local function shared(name: string): any
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end
local Landscape = shared("Landscape")
local Metro = shared("Metro")

local CityStreets = {}

export type District = {
	name: string,
	yaw: number,
	xs: { number }, -- streets running along z, at these x (ascending)
	zs: { number }, -- streets running along x, at these z (ascending)
	y: number, -- the streets' top
	walk: number, -- the sidewalks' top, over y
	kerb: number, -- a street's middle to its kerb
	ring: number, -- a block's middle to where people walk round it, less this (studs short of half the block)
	lens: number, -- the lights' lamps stand this high over the world's y = 0 plus their height
	slot0: number, -- the first street lamp along a block's side, from its middle (see parking)
	slotStep: number, -- and from one lamp to the next
	parks: { [string]: boolean }, -- "i,j" for the block between xs[i], xs[i+1] and zs[j], zs[j+1]
	-- The highway out of it (Velora only): along z on x = 0, from this z up to its first street.
	highway: number?,
	-- Blocks nobody walks round ("i,j"): Velora's raceway arena (shared/Raceway).
	closedBlocks: { [string]: boolean },
	-- Whether a street is closed at s along it (along "x" on z = line, or "z" on x = line), or nil.
	closed: ((along: string, line: number, s: number) -> boolean)?,
	-- A street's middle to its kerb where it's wider than `kerb` (Velora's race boulevard,
	-- shared/Metro.RACE), or nil; and how much further back than usual block (i, j)'s side stands
	-- (1 -z, 2 +z, 3 -x, 4 +x).
	half: ((along: string, line: number, s: number) -> number)?,
	inset: ((i: number, j: number, side: number) -> number)?,
}

local KERB = 14
-- People walk round a block this far in from the crossings' middles (between the lots' fronts and
-- the lamps, trees and benches along the kerb).
local RING = 23.5

-- The lights' lamps (over the crossing's frame), as both cities draw them.
CityStreets.LAMPS = { red = 16.9, yellow = 15.5, green = 14.1 }
-- The light poles' corners, from the crossing's middle: (-1, -1) and (1, 1) times this.
CityStreets.POLE = KERB + 3
CityStreets.BOX = 0.8 -- half the lamp box's width
CityStreets.KERB = KERB
CityStreets.RING = RING

local function ascending(list: { number }): { number }
	local out = table.clone(list)
	table.sort(out)
	return out
end

local MERIDIAN: District = (function()
	local parks = {}
	for _, p in Metro.parks() do
		parks[`{p[1]},{p[2]}`] = true
	end
	local closedBlocks = {}
	for i = 1, #Metro.U_LINES - 1 do
		for j = 1, #Metro.V_LINES - 1 do
			if Metro.inArenaBlock(i, j) then
				closedBlocks[`{i},{j}`] = true
			end
		end
	end
	return {
		name = "meridian",
		yaw = Metro.YAW,
		xs = ascending(Metro.U_LINES),
		zs = ascending(Metro.V_LINES),
		y = Metro.Y,
		walk = 0.4,
		kerb = KERB,
		ring = RING,
		lens = Metro.Y,
		slot0 = 14,
		slotStep = 28 * 3,
		parks = parks,
		highway = Metro.HIGHWAY_FROM,
		closedBlocks = closedBlocks,
		closed = Metro.closed,
		half = function(along: string, line: number, s: number): number
			return Metro.streetHalf(along == "x", line, s)
		end,
		inset = Metro.inset,
	}
end)()

local HIGHVALE: District = (function()
	local lines = ascending(Landscape.CITY_LINES)
	-- Highvale Square is the block by the avenues: the inner corner, the largest lines.
	return {
		name = "highvale",
		yaw = 0,
		xs = lines,
		zs = lines,
		y = Landscape.CITY_Y,
		walk = 0.14, -- (shared/Downtown.WALK)
		kerb = KERB,
		ring = RING,
		lens = Landscape.CITY_Y - 0.6,
		slot0 = 12,
		slotStep = 22 * 2,
		parks = { [`{#lines - 1},{#lines - 1}`] = true },
		highway = nil,
		closedBlocks = {},
		closed = nil,
		half = nil,
		inset = nil,
	}
end)()

CityStreets.MERIDIAN = MERIDIAN
CityStreets.HIGHVALE = HIGHVALE
CityStreets.ALL = { MERIDIAN, HIGHVALE }

-- World (x, z) from a district's own (x, z), and back.
function CityStreets.toWorld(d: District, x: number, z: number): (number, number)
	local c, s = math.cos(d.yaw), math.sin(d.yaw)
	return x * c + z * s, -x * s + z * c
end
function CityStreets.toLocal(d: District, x: number, z: number): (number, number)
	local c, s = math.cos(d.yaw), math.sin(d.yaw)
	return x * c - z * s, x * s + z * c
end

-- The district round world (x, z), with `margin` studs to spare past its outer streets.
function CityStreets.at(x: number, z: number, margin: number?): District?
	local m = margin or 0
	for _, d in CityStreets.ALL do
		local lx, lz = CityStreets.toLocal(d, x, z)
		if lx >= d.xs[1] - m and lx <= d.xs[#d.xs] + m and lz >= d.zs[1] - m and lz <= d.zs[#d.zs] + m then
			return d
		end
	end
	return nil
end

-- How far world (x, z) is from a district's streets (0 inside them).
function CityStreets.distance(d: District, x: number, z: number): number
	local lx, lz = CityStreets.toLocal(d, x, z)
	local dx = math.max(0, d.xs[1] - lx, lx - d.xs[#d.xs])
	local dz = math.max(0, d.zs[1] - lz, lz - d.zs[#d.zs])
	return math.sqrt(dx * dx + dz * dz)
end

---------------------------------------------------------------------------------------------------
-- Traffic lights.

-- Lights stand at the crossings with a street on every side and a block in every corner: not on
-- the outer streets.
function CityStreets.lit(d: District, i: number, j: number): boolean
	return i > 1 and j > 1 and i < #d.xs and j < #d.zs
end

local function index(list: { number }, v: number): number?
	for k, l in list do
		if math.abs(l - v) < 0.5 then
			return k
		end
	end
	return nil
end
CityStreets.index = index

-- The crossing at (x, z) (its street lines), if it has lights.
function CityStreets.litAt(d: District, x: number, z: number): boolean
	local i, j = index(d.xs, x), index(d.zs, z)
	return i ~= nil and j ~= nil and CityStreets.lit(d, i, j)
end

-- The cycle, in seconds: when each part of it ends.
local X_GREEN, X_YELLOW, X_RED = 9, 11.5, 12.5
local Z_GREEN, Z_YELLOW = 21.5, 24
CityStreets.CYCLE = 25
CityStreets.WALK_START = 2 -- people only step out onto a zebra this soon after their green begins

local function hash(a: number, b: number): number
	local n = bit32.bxor(math.floor(a) * 73856093 % 4294967296, math.floor(b) * 19349663 % 4294967296)
	n = bit32.bxor(n, bit32.rshift(n, 13))
	n = (n * 1103515) % 4294967296
	n = bit32.bxor(n, bit32.rshift(n, 16))
	return n / 4294967296
end

-- Where in the cycle the crossing at (x, z) is at time `now` (seconds).
function CityStreets.phase(x: number, z: number, now: number): number
	return (now + hash(x, z) * CityStreets.CYCLE) % CityStreets.CYCLE
end

export type Light = "green" | "yellow" | "red"

-- The light shown to traffic driving along `axis` at that point of the cycle.
function CityStreets.light(axis: "x" | "z", t: number): Light
	if axis == "x" then
		return if t < X_GREEN then "green" elseif t < X_YELLOW then "yellow" else "red"
	end
	return if t >= X_RED and t < Z_GREEN then "green" elseif t >= Z_GREEN and t < Z_YELLOW then "yellow" else "red"
end

-- Seconds left before the light shown to traffic along `axis` changes, at that point of the cycle.
function CityStreets.left(axis: "x" | "z", t: number): number
	local ends = if axis == "x" then { X_GREEN, X_YELLOW, CityStreets.CYCLE } else { X_RED, Z_GREEN, Z_YELLOW, CityStreets.CYCLE + X_RED }
	for _, e in ends do
		if t < e then
			return e - t
		end
	end
	return 0
end

-- The crossings on the race this player's in (client/WorldLife.clearCourse), by district and by
-- "<x>,<z>": the ways the racer comes into each. Set on this device alone: everyone else's lights
-- carry on as ever.
CityStreets.course = {} :: { [string]: { [string]: { x: boolean, z: boolean } } }

function CityStreets.held(d: District, x: number, z: number): { x: boolean, z: boolean }?
	local c = CityStreets.course[d.name]
	return c and c[`{x},{z}`]
end

-- The lights at the crossing on (x, z) (its street lines, the district's own) now: for traffic along
-- x and along z. On a race's course: green the way the racer comes, red across, till it's over.
function CityStreets.show(d: District, x: number, z: number, now: number): (Light, Light)
	local h = CityStreets.held(d, x, z)
	if h then
		return if h.x then "green" else "red", if h.z then "green" else "red"
	end
	local t = CityStreets.phase(x, z, now)
	return CityStreets.light("x", t), CityStreets.light("z", t)
end

-- Seconds since the green began for walking along `axis` (with the traffic going the same way:
-- the people crossing the streets across it), or nil while that traffic has amber or red.
function CityStreets.walking(axis: "x" | "z", t: number): number?
	if axis == "x" then
		return if t < X_GREEN then t else nil
	end
	return if t >= X_RED and t < Z_GREEN then t - X_RED else nil
end

---------------------------------------------------------------------------------------------------
-- Blocks and sidewalks.

-- Block (i, j): between streets xs[i], xs[i+1] and zs[j], zs[j+1]. Its middle, and half its span
-- each way.
-- A street's middle to its kerb at s along it (along "x" on z = line, or "z" on x = line).
function CityStreets.halfAt(d: District, along: string, line: number, s: number): number
	local f = d.half
	return if f then f(along, line, s) else d.kerb
end

-- How much further back than usual block (i, j)'s side stands (1 -z, 2 +z, 3 -x, 4 +x).
function CityStreets.insetOf(d: District, i: number, j: number, side: number): number
	local f = d.inset
	return if f then f(i, j, side) else 0
end

-- A crossing's light pole at corner (cx, cz) (each -1 or 1), from the crossing's middle (X, Z):
-- POLE out each way, further from a wide street along x.
function CityStreets.pole(d: District, X: number, Z: number, cx: number, cz: number): (number, number)
	local h = CityStreets.halfAt(d, "x", Z, X + cx * CityStreets.POLE)
	return cx * CityStreets.POLE, cz * (CityStreets.POLE + h - d.kerb)
end

function CityStreets.block(d: District, i: number, j: number): (number, number, number, number)
	local x0, x1, z0, z1 = d.xs[i], d.xs[i + 1], d.zs[j], d.zs[j + 1]
	return (x0 + x1) / 2, (z0 + z1) / 2, (x1 - x0) / 2, (z1 - z0) / 2
end

-- The block a local point is on (or nearest), clamped to the district.
function CityStreets.blockAt(d: District, x: number, z: number): (number, number)
	local function find(list: { number }, v: number): number
		for k = 1, #list - 1 do
			if v < list[k + 1] then
				return k
			end
		end
		return #list - 1
	end
	return find(d.xs, x), find(d.zs, z)
end

-- Whether people walk round block (i, j): all but Highvale Square, whose sign stands out over
-- its corner where the walking line would pass.
-- Nor the Cartopia Raceway's arena in Velora, walled off with its streets closed.
function CityStreets.walkable(d: District, i: number, j: number): boolean
	return not (d == HIGHVALE and d.parks[`{i},{j}`]) and not d.closedBlocks[`{i},{j}`]
end

-- A parking spot by the kerb of the street nearest local (x, z) (in Velora, an empty bay space if
-- its block has one): in the parking lane, by a street
-- lamp (the cities only park their own cars between lamps, so a lamp's stretch of kerb is free).
-- Returns its local (x, z) and the way it faces (+1 / -1 along the street's axis, "x" or "z").
function CityStreets.parking(d: District, x: number, z: number): (number, number, "x" | "z", number)
	-- Velora parks in its sidewalk bays (Metro.bays): the nearest space the city left empty.
	if d == MERIDIAN then
		local bu, bv, turn = Metro.emptyBay(x, z)
		if bu and bv and turn then
			if math.abs(math.sin(turn)) > 0.5 then
				return bu, bv, "x", if math.sin(turn) > 0 then 1 else -1
			end
			return bu, bv, "z", if math.cos(turn) > 0 then 1 else -1
		end
	end
	local i, j = CityStreets.blockAt(d, x, z)
	local cx, cz, hx, hz = CityStreets.block(d, i, j)
	-- The side of the block nearest the point.
	local dx, dz = x - cx, z - cz
	local out = 11 -- a street's middle to a parked car's
	if math.abs(dx) / hx > math.abs(dz) / hz then
		local sx = if dx >= 0 then 1 else -1
		out += CityStreets.insetOf(d, i, j, if sx > 0 then 4 else 3)
		local edge = hz - 20
		local along = math.clamp(dz, -edge, edge)
		-- The lamp slots along this side: slot0 in from the corner, then every slotStep.
		local first = -edge + d.slot0
		local k = math.max(0, math.floor((along - first) / d.slotStep + 0.5))
		local s = math.min(first + k * d.slotStep, edge - 10)
		-- Right-hand traffic, the kerb on its right: on a street's -x half (the street past this
		-- block's +x side) that's facing +z.
		return cx + sx * (hx - out), cz + s, "z", sx
	end
	local sz = if dz >= 0 then 1 else -1
	out += CityStreets.insetOf(d, i, j, if sz > 0 then 2 else 1)
	local edge = hx - 20
	local along = math.clamp(dx, -edge, edge)
	local first = -edge + d.slot0
	local k = math.max(0, math.floor((along - first) / d.slotStep + 0.5))
	local s = math.min(first + k * d.slotStep, edge - 10)
	-- (On a street's -z half, the kerb on its right, a car faces -x.)
	return cx + s, cz + sz * (hz - out), "x", -sz
end

return CityStreets
