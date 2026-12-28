--!strict
-- The time trial: a half-mile street race down Park Street in downtown Velora, past the city's
-- tallest towers (server/Trials runs it, server/TrialGates builds its arches, client/Trials draws
-- the countdown, rings, timer and result card).
--
-- Kegan, 2026-12-15: the time trial moved off the world's roads (Halo Ring, Comet Dash and
-- Switchback Run are gone) onto a widened stretch of Park Street (shared/Metro.RACE), arch, title
-- and all, and the countdown begins once two drivers are in the start box. Since 2026-12-27 a driver
-- alone in it for `solo` seconds races the clock instead: the Daily, Weekly and event goals ask for
-- time trials, and nobody alone in a server could finish them. The race is half a mile: 2,000 studs, the game's own 4,000 studs to the mile (the "Drive # miles" goals count so).
--
-- A route is a line of corners in world studs, the start gate at the first facing the second, the
-- finish at the last. Checkpoints sit at every corner and at most STEP studs apart along the
-- straights, and must be driven through in order. The road's top is route.y.
--
-- Pure Luau (no Roblox types), so the tests can load it.

local env = (getfenv(1) :: any)
local Metro = (if env.game
	then require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Metro"))
	else (require :: any)("./Metro")) :: any

local TrialRoutes = {}

TrialRoutes.STEP = 500 -- the longest gap between two checkpoints, in studs
TrialRoutes.RADIUS = 34 -- how close (across the ground) the car must pass a checkpoint's middle
TrialRoutes.START_RADIUS = 34 -- the start gate's zone, where a stopped car starts the countdown

export type Route = {
	id: string,
	name: string,
	blurb: string,
	loop: boolean,
	color: string, -- the gate's and rings' colour
	corners: { { number } }, -- { x, z } in world studs
	y: number, -- the road's top
	race: boolean, -- drivers race each other (places by who finishes first)
	need: number, -- drivers in the start box before the countdown begins
	solo: number, -- seconds a driver alone in the box waits before racing the clock instead
	most: number, -- the most drivers in one race
	miles: number, -- its length as the signs give it
}

export type Point = { x: number, z: number, dx: number, dz: number, corner: boolean, y: number? }

local R = Metro.RACE
local function city(u: number): { number }
	local x, z = Metro.toWorld(u, R.v)
	return { x, z }
end

-- Invented names. Keep the id stable: the best-times board is saved under it.
TrialRoutes.LIST = {
	{
		id = "downtown",
		name = "Downtown Half Mile",
		blurb = "Race a friend down Park Street, past the city's tallest towers.",
		loop = false,
		color = "#ff4f7b",
		corners = { city(R.from), city(R.to) },
		y = Metro.Y,
		race = true,
		need = 2,
		solo = 15,
		most = 4,
		miles = 0.5,
	},
} :: { Route }

-- The three solo trials that ran on the world's roads until 2026-12-15 (Halo Ring, Comet Dash,
-- Switchback Run): where their start gates and boards stood ({ gate x, z, board x, z }), so the
-- crossroads signs placed round them (shared/Signposts) keep their spots.
TrialRoutes.OLD_GATES = { { 700, 350, 642, 326 }, { 315, 0, 291, 58 }, { -2030, 2100, -2054, 2158 } }

-- The start box behind the start arch, in the race street's own frame: `back` studs back from the
-- arch, the road's width across (kerb to kerb, less a little).
TrialRoutes.BOX_BACK = 72

-- Whether world (x, z) is in a route's start box.
function TrialRoutes.inBox(route: Route, x: number, z: number): boolean
	local a, b = route.corners[1], route.corners[2]
	local len = math.sqrt((b[1] - a[1]) ^ 2 + (b[2] - a[2]) ^ 2)
	local dx, dz = (b[1] - a[1]) / len, (b[2] - a[2]) / len
	local rx, rz = x - a[1], z - a[2]
	local along = rx * dx + rz * dz
	local across = math.abs(-rx * dz + rz * dx)
	return along <= 4 and along >= -TrialRoutes.BOX_BACK and across <= R.half - 2
end

function TrialRoutes.get(id: string): Route?
	for _, r in TrialRoutes.LIST do
		if r.id == id then
			return r
		end
	end
	return nil
end

-- The route's corners in studs. (pitch: unused since the routes left the world's road grid.)
function TrialRoutes.corners(route: Route, _pitch: number?): { { number } }
	local out = {}
	for _, c in route.corners do
		table.insert(out, { c[1], c[2] })
	end
	return out
end

-- How long the route is, in studs (along its roads).
function TrialRoutes.length(route: Route, pitch: number?): number
	local cs = TrialRoutes.corners(route, pitch)
	local n = 0
	for i = 2, #cs do
		n += math.sqrt((cs[i][1] - cs[i - 1][1]) ^ 2 + (cs[i][2] - cs[i - 1][2]) ^ 2)
	end
	return n
end

local function unit(x: number, z: number): (number, number)
	local m = math.sqrt(x * x + z * z)
	if m < 1e-6 then
		return 0, 1
	end
	return x / m, z / m
end

-- The start gate: where it stands and the way a car leaves it ({ x, z, dx, dz }).
function TrialRoutes.start(route: Route, pitch: number?): Point
	local cs = TrialRoutes.corners(route, pitch)
	local dx, dz = unit(cs[2][1] - cs[1][1], cs[2][2] - cs[1][2])
	return { x = cs[1][1], z = cs[1][2], dx = dx, dz = dz, corner = true }
end

-- The checkpoints after the start, in order; the last one is the finish. Each faces the way the
-- car is going through it (a corner's faces halfway between the roads in and out).
function TrialRoutes.checkpoints(route: Route, pitch: number?): { Point }
	local cs = TrialRoutes.corners(route, pitch)
	local out: { Point } = {}
	for i = 2, #cs do
		local ax, az, bx, bz = cs[i - 1][1], cs[i - 1][2], cs[i][1], cs[i][2]
		local len = math.sqrt((bx - ax) ^ 2 + (bz - az) ^ 2)
		local dx, dz = unit(bx - ax, bz - az)
		local pieces = math.max(1, math.ceil(len / TrialRoutes.STEP))
		for q = 1, pieces - 1 do
			local f = q / pieces
			table.insert(out, { x = ax + (bx - ax) * f, z = az + (bz - az) * f, dx = dx, dz = dz, corner = false })
		end
		local ox, oz = dx, dz
		if i < #cs then
			ox, oz = unit(cs[i + 1][1] - bx + dx * 1e-3, cs[i + 1][2] - bz + dz * 1e-3)
		end
		local fx, fz = unit(dx + ox, dz + oz)
		table.insert(out, { x = bx, z = bz, dx = fx, dz = fz, corner = true })
	end
	return out
end

-- Whether a car that moved from (ax, az) to (bx, bz) in one step passed within r of (px, pz).
function TrialRoutes.passed(ax: number, az: number, bx: number, bz: number, px: number, pz: number, r: number): boolean
	local vx, vz = bx - ax, bz - az
	local len2 = vx * vx + vz * vz
	local t = if len2 > 1e-9 then math.clamp(((px - ax) * vx + (pz - az) * vz) / len2, 0, 1) else 0
	local cx, cz = ax + vx * t - px, az + vz * t - pz
	return cx * cx + cz * cz <= r * r
end

-- A time in milliseconds as "1:02.35" (or "42.10" under a minute).
function TrialRoutes.format(ms: number): string
	ms = math.max(0, math.floor(ms + 0.5))
	local cs = math.floor(ms / 10) % 100
	local s = math.floor(ms / 1000) % 60
	local m = math.floor(ms / 60000)
	if m > 0 then
		return string.format("%d:%02d.%02d", m, s, cs)
	end
	return string.format("%d.%02d", s, cs)
end

return TrialRoutes
