--!strict
-- The officers who get out of the police cars in a chase (client/Police runs it; shared/Chase has
-- the rules). When the player stops, or gets out and runs, a police car pulls up short and its
-- officer jumps out and runs to them. Only an officer standing right by the player fills the bust
-- bar, so there's always a moment to drive off or run. When the player gets away the officer runs
-- back to the car and the chase goes on.
--
--   Officers.out(car)              one gets out of `car` (a pose: x, z, heading, half its width)
--                                  through its door, with the car's model to hand: client/CarDoor)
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
local PeopleMotion = require(script.Parent:WaitForChild("PeopleMotion")) :: any
local CarDoor = require(script.Parent:WaitForChild("CarDoor")) :: any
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
	-- Their car's door, and how they're getting through it (`car`: nil where there's none to open).
	car: { model: Model, x: number, z: number, a: number, hw: number }?,
	doorSide: number, -- 1 its left, -1 its right
	door: any,
	out: number?, -- 0 in the seat .. 1 stood beside it
	into: number?, -- and the other way round
	waited: number,
	fromX: number, fromZ: number, fromA: number, -- where they stood as they went to get in
}

-- Getting in and out, by their car's own middle (studs, its nose +Z): the seat, and the two spots beside it.
local SEAT_X, SEAT_Z, SEAT_Y = 1.04, -0.2, 1.95
local STEP_OUT, STEP_IN, BESIDE_Z = 2.9, 2.2, -0.7
local DUCK = 0.5 -- radians over from the waist, under its roof
local SIZE = 1.04
local OUT, IN = 0.75, 0.6 -- seconds
local WIDE = 0.55 -- how far open it is before they go through
local LONGEST = 1.1 -- and how long they wait for that
local LEFT, RIGHT = "svc:police", "svc:police-r"
local DOOR_FAR = 110 -- studs from the camera: nobody sees it open from further off

local function doorOf(model: Model, side: number, unseen: boolean): any
	local cam = workspace.CurrentCamera
	local d = if cam then (model:GetPivot().Position - cam.CFrame.Position).Magnitude else 0
	if d > DOOR_FAR then
		return nil
	end
	return CarDoor.other(model, if side > 0 then LEFT else RIGHT, math.clamp(1 - d / 70, 0, 1) * 0.6, unseen)
end

-- A chase is on: the doors' shapes are fetched.
function Officers.fetch()
	CarDoor.fetch(LEFT)
	CarDoor.fetch(RIGHT)
end

local function sideOf(x: number, z: number, a: number, toX: number, toZ: number): number
	return if (toX - x) * math.cos(a) - (toZ - z) * math.sin(a) >= 0 then 1 else -1
end

-- A car pulling up by the player: the door its officer will use goes up, unseen, so it's drawn as it opens.
local coming: { [Model]: { door: any, side: number } } = {}
function Officers.coming(model: Model, x: number, z: number, a: number, toX: number, toZ: number)
	local c = coming[model]
	if c and not CarDoor.isUp(c.door) then
		coming[model], c = nil, nil
	end
	if not c then
		local side = sideOf(x, z, a, toX, toZ)
		local door = doorOf(model, side, true)
		if door then
			coming[model] = { door = door, side = side }
		end
	end
end
-- (It drove on.)
function Officers.gone(model: Model)
	local c = coming[model]
	if c then
		coming[model] = nil
		CarDoor.shutOther(c.door, 0)
	end
end

local function shut(o: Officer, wait: number)
	if o.door then
		CarDoor.shutOther(o.door, wait)
		o.door = nil
	end
end

local spare: { Officer } = {}
local made = 0

-- One out of the door of the car at (x, z) heading a, hw half its width, on ground height y.
function Officers.out(parent: Instance, x: number, y: number, z: number, a: number, hw: number, toX: number, toZ: number, model: Model?): Officer
	-- (From the door on the player's side.)
	local rx, rz = math.cos(a), -math.sin(a)
	local up = if model then coming[model] else nil
	local side = if up then up.side else sideOf(x, z, a, toX, toZ)
	local door = up and up.door
	if model then
		coming[model] = nil
		if door and CarDoor.isUp(door) then
			CarDoor.openOther(door)
		else
			door = doorOf(model, side, false)
		end
	end
	local px, pz = x + rx * side * (hw + 1.4), z + rz * side * (hw + 1.4)
	local o = table.remove(spare)
	if not o then
		made += 1
		o = {
			fig = PastWear.figure("cop", 7 + made * 13, parent, SIZE),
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
			car = nil,
			doorSide = 1,
			door = nil,
			out = nil,
			into = nil,
			waited = 0,
			fromX = 0, fromZ = 0, fromA = 0,
		}
	end
	local n = o :: Officer
	n.x, n.y, n.z = px, y, pz
	n.a = math.atan2(toX - px, toZ - pz)
	n.stride, n.run, n.hand, n.stuck, n.age = 0, 0, 0, 0, 0
	n.back = false
	n.car = if model then { model = model, x = x, z = z, a = a, hw = hw } else nil
	n.doorSide, n.door, n.into, n.waited = side, door, nil, 0
	n.out = if door then 0 else nil
	if door then
		n.x, n.z = x + rx * side * SEAT_X + math.sin(a) * SEAT_Z, z + rz * side * SEAT_X + math.cos(a) * SEAT_Z
		n.a = a
	end
	n.side = if made % 2 == 0 then 1 else -1
	return n
end

function Officers.away(o: Officer)
	shut(o, 0)
	o.car, o.out, o.into = nil, nil, nil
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

local function smooth(u: number): number
	u = math.clamp(u, 0, 1)
	return u * u * (3 - 2 * u)
end

-- Through the car's door, `u` of the way from its seat to (x, z) beside it, facing `a` there.
local function through(o: Officer, u: number, x: number, z: number, a: number)
	local c = o.car :: any
	local sx, sz = math.sin(c.a), math.cos(c.a)
	local seatX, seatZ = c.x + sz * o.doorSide * SEAT_X + sx * SEAT_Z, c.z - sx * o.doorSide * SEAT_X + sz * SEAT_Z
	-- (Their legs round first, then out.)
	local e = smooth((u - 0.15) / 0.85)
	o.x, o.z = seatX + (x - seatX) * e, seatZ + (z - seatZ) * e
	o.a = wrap(c.a + wrap(a - c.a) * smooth(u / 0.55))
	o.run, o.hand = 0, 0
end

-- Beside their car's door, `off` studs out from its side.
local function beside(o: Officer, off: number): (number, number)
	local c = o.car :: any
	local sx, sz = math.sin(c.a), math.cos(c.a)
	return c.x + sz * o.doorSide * (c.hw + off) + sx * BESIDE_Z, c.z - sx * o.doorSide * (c.hw + off) + sz * BESIDE_Z
end

-- Getting out of it. Whether they still are.
local function getOut(o: Officer, dt: number): boolean
	local u = o.out
	if not u or not o.car then
		return false
	end
	o.waited += dt
	local up = o.door ~= nil and CarDoor.isUp(o.door)
	if u == 0 and up and o.door.swing.at < WIDE and o.waited < LONGEST then
		return true
	end
	u = math.min(1, u + dt / OUT)
	local x, z = beside(o, STEP_OUT)
	through(o, u, x, z, o.car.a + o.doorSide * math.pi / 2)
	o.out = u
	if u >= 1 then
		o.out = nil
		shut(o, 0.25)
	end
	return true
end

-- Back to it and in. Whether they're at the wheel again.
local function getIn(o: Officer, speed: number, params: RaycastParams, dt: number): boolean
	local c = o.car :: any
	local u = o.into
	if u then
		u = math.min(1, u + dt / IN)
		through(o, 1 - u, o.fromX, o.fromZ, c.a + o.doorSide * math.pi / 2)
		-- (From how they stood, round to sit.)
		o.a = wrap(o.fromA + wrap(o.a - o.fromA) * smooth(u / 0.3))
		o.into = u
		if u >= 1 then
			shut(o, 0.05)
			return true
		end
		return false
	end
	local far = math.sqrt((o.x - c.x) ^ 2 + (o.z - c.z) ^ 2)
	if far > 16 or not o.door then
		o.doorSide = sideOf(c.x, c.z, c.a, o.x, o.z)
	end
	if far < 20 and not o.door then
		o.door, o.waited = doorOf(c.model, o.doorSide, true), 0
	end
	if o.door and far < 11 then
		CarDoor.openOther(o.door)
	end
	local x, z = beside(o, STEP_IN)
	local there = runTo(o, x, z, 0.5, speed * (if far < 9 then 0.7 else 1.15), params, dt) or o.stuck > 1.5
	if there then
		o.run = math.max(0, o.run - dt * 8) -- (stood by it while it opens)
		o.waited += dt
		if not o.door or not CarDoor.isUp(o.door) then
			return true
		end
		if o.door.swing.at >= WIDE or o.waited > LONGEST then
			o.into, o.fromX, o.fromZ, o.fromA = 0, o.x, o.z, o.a
		end
	end
	return false
end

-- One officer's frame. `p` the player's middle, `vel` their velocity, `foot` whether they're on
-- foot; car: where the officer's own car is (its x, z, half its width). Returns whether they're
-- close enough to the player to arrest them, and whether they've got back to their car.
function Officers.step(o: Officer, p: Vector3, vel: Vector3, foot: boolean, stars: number, carX: number, carZ: number, params: RaycastParams, dt: number): (boolean, boolean)
	o.age += dt
	if getOut(o, dt) then
		return false, false
	end
	if o.into or (o.back and o.car) then
		local home = getIn(o, Chase.officerSpeed(stars), params, dt)
		o.hand = math.max(0, o.hand - dt * 5)
		if not o.into then
			o.stride += PeopleMotion.steps(o.fig, "jog", o.run * math.min(Chase.officerSpeed(stars), 13) * dt)
			local hit = workspace:Raycast(Vector3.new(o.x, o.y + 4, o.z), Vector3.new(0, -12, 0), params)
			if hit then
				o.y += (hit.Position.Y - o.y) * math.min(1, dt * 14)
			end
		end
		return false, home
	end
	-- (Not going back after all.)
	shut(o, 0)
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
	-- (Flat out they take longer strides, not faster ones.)
	o.stride += PeopleMotion.steps(o.fig, "jog", o.run * math.min(speed, 13) * dt)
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
		local h = o.hand
		-- (In the car behind its shut door there's nobody to be seen yet.)
		if o.out == 0 and o.door and o.door.swing.at < 0.04 then
			continue
		end
		local seated = (o.out ~= nil and o.out < 0.2) or (o.into ~= nil and o.into > 0.25)
		local pose = PeopleMotion.pose(o.fig, if seated then "sit" elseif r > 0.4 then "jog" else "stand", os.clock(), o.stride, if seated then SEAT_Y / SIZE / TownLife.UNIT else nil)
		-- (Head down till it's clear of the roof.)
		local inside = if o.out then 1 - o.out elseif o.into then o.into else 0
		local duck = smooth((inside - 0.25) / 0.35)
		if duck > 0 then
			pose = table.clone(pose)
			pose.lean += DUCK * duck
			pose.nod -= DUCK * 0.4 * duck
		end
		if h > 0 then
			-- (The right hand comes up in front of them, palm out: stop!)
			pose.arms[2] = pose.arms[2]:Lerp(arm(1, 1.45, 0), h)
			pose.elbows[2] *= 1 - h
		end
		TownLife.pose(o.fig, CFrame.new(o.x, o.y, o.z) * CFrame.Angles(0, o.a, 0), pose, eye, parts, cfs)
	end
	if #parts > 0 then
		workspace:BulkMoveTo(parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

return Officers
