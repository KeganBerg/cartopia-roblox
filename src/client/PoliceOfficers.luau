--!strict
-- The officers who get out of the police cars in a chase (client/Police runs it; shared/Chase has
-- the rules). When the player stops, or gets out and runs, a police car pulls up short and its
-- officer jumps out and runs to them. Only an officer standing right by the player fills the bust
-- bar, so there's always a moment to drive off or run. When the player gets away the officer runs
-- back to the car and the chase goes on.
--
--   Officers.out(car)              one gets out of `car` (a pose: x, z, heading, half its width)
--   Officers.step(o, ...)          runs them toward the player, or back to their car
--   Officers.draw(list, ...)       poses them all (legs and arms swinging, or a hand up: "stop!")
--   Officers.away(o)               puts one away for the next car
--
-- They run round walls (short rays ahead, client/Police's sight rays), step up kerbs, and leap
-- aside from a car coming at them. Figures are the townspeople's (client/PastWear "cop").

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Chase = require(Shared:WaitForChild("Chase")) :: any
local TownLife = require(script.Parent:WaitForChild("TownLife")) :: any
local PastWear = require(script.Parent:WaitForChild("PastWear")) :: any

local Officers = {}

local LEG = TownLife.LEG :: number
local DODGE = 7.5 -- studs either side of a moving car's middle they keep clear of
local STUCK_REACH = 14 -- studs: how near counts when a wall or a step keeps them from getting closer
local TURNS = { 0, 0.6, -0.6, 1.2, -1.2, 1.9, -1.9 }

export type Officer = {
	fig: any,
	x: number,
	y: number,
	z: number,
	a: number, -- the way they face: (sin a, cos a)
	stride: number,
	run: number, -- 0 standing to 1 running
	hand: number, -- 0 down to 1 held up: "stop!"
	stuck: number, -- seconds they've got no nearer
	side: number, -- which side of the player's car they go to (-1 or 1)
	back: boolean, -- on their way back to the car
	age: number,
}

local spare: { Officer } = {}
local made = 0

-- One out of the door of the car at (x, z) heading a, hw half its width, on ground height y.
function Officers.out(parent: Instance, x: number, y: number, z: number, a: number, hw: number, toX: number, toZ: number): Officer
	-- (From the door on the player's side.)
	local rx, rz = math.cos(a), -math.sin(a)
	local side = if (toX - x) * rx + (toZ - z) * rz >= 0 then 1 else -1
	local px, pz = x + rx * side * (hw + 1.4), z + rz * side * (hw + 1.4)
	local o = table.remove(spare)
	if not o then
		made += 1
		o = {
			fig = PastWear.figure("cop", 7 + made * 13, parent, 1.04),
			x = 0,
			y = 0,
			z = 0,
			a = 0,
			stride = 0,
			run = 0,
			hand = 0,
			stuck = 0,
			side = 1,
			back = false,
			age = 0,
		}
	end
	local n = o :: Officer
	n.x, n.y, n.z = px, y, pz
	n.a = math.atan2(toX - px, toZ - pz)
	n.stride, n.run, n.hand, n.stuck, n.age = 0, 0, 0, 0, 0
	n.back = false
	n.side = if made % 2 == 0 then 1 else -1
	return n
end

function Officers.away(o: Officer)
	local parts: { BasePart }, cfs: { CFrame } = {}, {}
	TownLife.hideFigure(o.fig, parts, cfs)
	if #parts > 0 then
		workspace:BulkMoveTo(parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
	end
	table.insert(spare, o)
end

local function wrap(a: number): number
	return (a + math.pi) % (2 * math.pi) - math.pi
end

-- Runs them toward (tx, tz) at `speed`, stopping `short` of it. True once there.
local function runTo(o: Officer, tx: number, tz: number, short: number, speed: number, params: RaycastParams, dt: number): boolean
	local dx, dz = tx - o.x, tz - o.z
	local dist = math.sqrt(dx * dx + dz * dz)
	local going = dist > short
	o.run += ((if going then 1 else 0) - o.run) * math.min(1, dt * 9)
	if dist > 0.5 then
		o.a = wrap(o.a + wrap(math.atan2(dx, dz) - o.a) * math.min(1, dt * 10))
	end
	if not going then
		return true
	end
	local go = math.min(speed * dt, dist - short)
	local want = math.atan2(dx, dz)
	local from = Vector3.new(o.x, o.y + 2.6, o.z)
	for _, t in TURNS do
		local a = want + t * o.side
		local dir = Vector3.new(math.sin(a), 0, math.cos(a))
		if not workspace:Raycast(from, dir * 3, params) then
			o.x += dir.X * go
			o.z += dir.Z * go
			-- (Really nearer? Sliding along a wall isn't.)
			local nx, nz = tx - o.x, tz - o.z
			o.stuck = if dist - math.sqrt(nx * nx + nz * nz) > go * 0.3 then 0 else o.stuck + dt
			return false
		end
	end
	o.stuck += dt
	return false
end

-- Out of the way of a car at (cx, cz) moving at (vx, vz): a quick leap to the side.
local function dodge(o: Officer, cx: number, cz: number, vx: number, vz: number, dt: number)
	local v = math.sqrt(vx * vx + vz * vz)
	if v < 10 then
		return
	end
	local fx, fz = vx / v, vz / v
	local dx, dz = o.x - cx, o.z - cz
	local along, off = dx * fx + dz * fz, dx * -fz + dz * fx
	if along > -9 and along < 10 + v * 0.35 and math.abs(off) < DODGE then
		local s = if off >= 0 then 1 else -1
		local go = math.min(DODGE - math.abs(off), 38 * dt)
		o.x += -fz * s * go
		o.z += fx * s * go
	end
end

-- One officer's frame. `p` the player's middle, `vel` their velocity, `foot` whether they're on
-- foot; car: where the officer's own car is (its x, z, half its width). Returns whether they're
-- close enough to the player to arrest them, and whether they've got back to their car.
function Officers.step(o: Officer, p: Vector3, vel: Vector3, foot: boolean, stars: number, carX: number, carZ: number, params: RaycastParams, dt: number): (boolean, boolean)
	o.age += dt
	if not foot then
		dodge(o, p.X, p.Z, vel.X, vel.Z, dt)
	end
	local speed = Chase.officerSpeed(stars)
	local at, home = false, false
	if o.back then
		home = runTo(o, carX, carZ, 5.5, speed * 1.15, params, dt) or o.stuck > 1.5
		o.hand = math.max(0, o.hand - dt * 5)
	else
		local reach = if foot then Chase.GRAB else Chase.DOOR
		local there = runTo(o, p.X, p.Z, reach - 1.2, speed, params, dt)
		local dx, dz = p.X - o.x, p.Z - o.z
		local dist = math.sqrt(dx * dx + dz * dz)
		local near = dist <= reach or (o.stuck > 2.5 and dist <= STUCK_REACH)
		at = near and math.abs(p.Y - (o.y + 2.6)) < (if o.stuck > 2.5 then 12 else 7)
		if there then
			o.stuck = 0
		end
		o.hand = math.clamp(o.hand + (if at then dt else -dt) * 6, 0, 1)
	end
	-- Their feet on what's under them (a kerb, a ramp).
	local hit = workspace:Raycast(Vector3.new(o.x, o.y + 4, o.z), Vector3.new(0, -12, 0), params)
	if hit then
		o.y += (hit.Position.Y - o.y) * math.min(1, dt * 14)
	end
	o.stride += o.run * speed * dt * 0.62
	return at, home
end

local function arm(side: number, up: number, away: number): CFrame
	return CFrame.Angles(-up, 0, 0) * CFrame.Angles(0, 0, side * away)
end

-- Poses every officer in `list` (client/Police keeps them with their cars).
function Officers.draw(list: { Officer }, eye: Vector3)
	if #list == 0 then
		return
	end
	local parts: { BasePart }, cfs: { CFrame } = {}, {}
	for _, o in list do
		local r = o.run
		local swing = math.sin(o.stride) * 0.85 * r
		local lift = math.cos(o.stride) * r
		local h = o.hand
		TownLife.pose(o.fig, CFrame.new(o.x, o.y, o.z) * CFrame.Angles(0, o.a, 0), {
			hip = LEG + math.abs(lift) * 0.025,
			lean = 0.16 * r,
			twist = math.sin(o.stride) * 0.1 * r,
			nod = -0.05 * r,
			look = 0,
			legs = { { -swing, math.max(0, -lift) * 1.1 }, { swing, math.max(0, lift) * 1.1 } },
			arms = {
				arm(-1, -swing * 0.9 + 0.3 * r, 0.12),
				-- (The right hand comes up in front of them, palm out: stop!)
				arm(1, (swing * 0.9 + 0.3 * r) * (1 - h) + 1.45 * h, 0.12 * (1 - h)),
			},
		}, eye, parts, cfs)
	end
	if #parts > 0 then
		workspace:BulkMoveTo(parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

return Officers
