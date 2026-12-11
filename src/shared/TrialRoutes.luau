--!strict
-- Time trials on the shared world's roads (server/Trials, client/Trials): the routes, and the
-- checkpoints along them.
--
-- A route is a line of corners on the world's road grid (server/World): the roads run along the
-- gaps between plots, at x or z = (k - 0.5) * PITCH, plus the four spokes out of the hub along
-- x = 0 and z = 0. Corners are given in half-pitch steps (1 = 700 studs when PITCH is 1400), so a
-- route follows the roads wherever World puts them. Heights aren't stored: the server drops each
-- checkpoint onto whatever ground is there (hills included) when it starts.
--
-- The start gate stands at the first corner, facing the second. A loop ends back at its start gate;
-- a dash ends at its last corner. Checkpoints sit at every corner and at most STEP studs apart
-- along the straights, and must be driven through in order.
--
-- Pure Luau (no Roblox types), so the tests can load it.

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
	corners: { { number } }, -- { x, z } in half-pitch steps
}

export type Point = { x: number, z: number, dx: number, dz: number, corner: boolean }

-- Invented names. Keep ids stable: the boards are saved under them.
TrialRoutes.LIST = {
	{
		id = "halo",
		name = "Halo Ring",
		blurb = "One lap of the ring road round the Hub.",
		loop = true,
		color = "#ffd23f",
		corners = { { 1, 0.5 }, { 1, 1 }, { -1, 1 }, { -1, -1 }, { 1, -1 }, { 1, 0.5 } }, -- (started at -0.5 until 2026-12-11: right beside Car Soccer)
	},
	{
		id = "comet",
		name = "Comet Dash",
		blurb = "Out of the Hub and flat out to the far side.",
		loop = false,
		color = "#4fc3f7",
		corners = { { 0.45, 0 }, { 1, 0 }, { 1, -3 }, { 3, -3 }, { 3, 3 }, { 2, 3 } },
	},
	{
		id = "switchback",
		name = "Switchback Run",
		blurb = "Zig-zag through the towns. Brake for the bends!",
		loop = false,
		color = "#ff6b9a",
		corners = { { -2.9, 3 }, { -1, 3 }, { -1, 1 }, { -3, 1 }, { -3, -1 }, { -1, -1 }, { -1, -3 }, { -3, -3 } },
	},
} :: { Route }

function TrialRoutes.get(id: string): Route?
	for _, r in TrialRoutes.LIST do
		if r.id == id then
			return r
		end
	end
	return nil
end

-- The route's corners in studs.
function TrialRoutes.corners(route: Route, pitch: number): { { number } }
	local out = {}
	for _, c in route.corners do
		table.insert(out, { c[1] * pitch / 2, c[2] * pitch / 2 })
	end
	return out
end

-- How long the route is, in studs (along its roads).
function TrialRoutes.length(route: Route, pitch: number): number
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
function TrialRoutes.start(route: Route, pitch: number): Point
	local cs = TrialRoutes.corners(route, pitch)
	local dx, dz = unit(cs[2][1] - cs[1][1], cs[2][2] - cs[1][2])
	return { x = cs[1][1], z = cs[1][2], dx = dx, dz = dz, corner = true }
end

-- The checkpoints after the start, in order; the last one is the finish. Each faces the way the
-- car is going through it (a corner's faces halfway between the roads in and out).
function TrialRoutes.checkpoints(route: Route, pitch: number): { Point }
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
