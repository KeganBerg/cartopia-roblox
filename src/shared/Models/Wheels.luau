--!strict
-- Turning wheels, as the web game's CarModel turns them: each wheel rolls round its axle with the
-- car's speed, and the front pair swing to the way the car is steering.
--
-- A rig is built once per car from the parts Catalog.WHEELS names, gathered by corner (plus
-- anything sitting inside a wheel, such as a fitted rim mod). Car models face +Z, so the axle is
-- the car's X axis and the front wheels are the ones at +Z.
--
-- Two ways to drive it:
--   - Wheels.follow(rig, pivot, dt) works out the speed and steering from how the car moved since
--     the last frame (traffic, which is moved by its own sim) and puts the wheels in place;
--   - Wheels.turn(rig, dt, speed, steer) and Wheels.into(rig, base, cfs) for a car moved some
--     other way (client/CarDrive's leaning copy of the driven car), filling in its CFrame list.

local Catalog = require("./Catalog")

local Wheels = {}

local WHEELS: { [string]: { number } } = (Catalog :: any).WHEELS or {}
local BRAKES: { [string]: { number } } = (Catalog :: any).BRAKES or {}
-- The furthest the front wheels are ever drawn turned, either way. The cars' arches are drawn
-- snug round their tyres, so a wider turn swings the tyre's edges through the fender and the
-- body beside it (Kegan, 2026-12-14: the Grandview Stretch's tyres poking up through its
-- fenders at the old 38 degrees). 12 degrees was checked clean on all 76 cars, both ways, with
-- stock, lowered and lifted tyres.
Wheels.MAX_LOCK = math.rad(12)
-- (Traffic, whose steering is only guessed from how it moved, uses the same limit.)
local MAX_STEER = Wheels.MAX_LOCK

type Corner = {
	index: { number }, -- where its parts are in the rig's part list
	rel: { CFrame }, -- each part relative to the rig's frame, as built (unturned)
	centre: Vector3, -- the wheel's middle, in the rig's frame
	front: boolean,
}

export type Rig = {
	parts: { BasePart },
	corners: { Corner },
	-- The brakes behind the spokes: they stand where the wheels do. (Up and down with the body on its
	-- springs, they came out through the wheels as dark rings: Studio, 2026-12-29.)
	still: { { index: number, rel: CFrame } },
	radius: number, -- studs, at the car's size when rigged
	base: number, -- wheelbase, studs
	scale: number, -- the model's scale when rigged
	angle: number, -- how far the wheels have rolled (radians)
	steer: number, -- the front wheels' angle, radians, positive to the right
	last: CFrame?, -- where the car was last frame (follow)
	spin: number?, -- how fast the wheels are rolling, radians a second (set by turn)
	own: boolean?, -- this player's own driven car (client/MotionBlur keeps its body crisp)
	slip: number?, -- how far it's sliding (shared/Drift), for a car follow steers
}

-- Called with each rig and the CFrame its car stands at every time its wheels are put in place
-- (client/MotionBlur sets it, to blur the spinning wheels and smear fast cars). Nil elsewhere.
Wheels.placed = nil :: ((Rig, CFrame) -> ())?

-- Builds a rig for a car model. `frame` is what part positions are measured from (the model's
-- pivot by default); `list` is the parts the rig indexes into (the model's own by default, or a
-- caller's list whose CFrames it fills in). `restOf(i)`, if given, is where part i sits with the
-- wheels straight (otherwise where it is now), so a car rigged again mid-turn doesn't keep the turn.
-- Returns nil for a car with no wheels in Catalog.
function Wheels.rig(model: Model, carId: string?, frame: CFrame?, list: { BasePart }?, restOf: ((number) -> CFrame)?): Rig?
	local ids = carId and WHEELS[carId]
	if not ids then
		return nil
	end
	local f = frame or model:GetPivot()
	local parts: { BasePart } = list or {}
	if not list then
		for _, d in model:GetDescendants() do
			if d:IsA("BasePart") then
				table.insert(parts, d)
			end
		end
	end
	local function cfOf(i: number): CFrame
		return if restOf then restOf(i) else parts[i].CFrame
	end
	-- The named wheel parts, by corner.
	local byKey: { [string]: any } = {}
	local corners: { any } = {}
	-- (Looked up by position in the list, not keyed by instance, so the emulator's instances work.)
	local taken: { [number]: boolean } = {}
	local radius = 0
	for _, n in ids do
		local w = model:FindFirstChild(tostring(n))
		local i = w and w:IsA("BasePart") and table.find(parts, w)
		if not i then
			continue
		end
		local wp = w :: BasePart
		local p = f:PointToObjectSpace(cfOf(i).Position)
		local key = `{if p.X > 0 then 1 else -1},{if p.Z > 0 then 1 else -1}`
		local c = byKey[key]
		if not c then
			c = { index = {}, rel = {}, sum = Vector3.zero, n = 0, front = p.Z > 0, width = 0 }
			byKey[key] = c
			table.insert(corners, c)
		end
		table.insert(c.index, i)
		table.insert(c.rel, f:ToObjectSpace(cfOf(i)))
		c.sum += p
		c.n += 1
		taken[i] = true
		radius = math.max(radius, wp.Size.Y / 2, wp.Size.Z / 2)
	end
	if #corners < 2 then
		return nil
	end
	for _, c in corners do
		c.centre = c.sum / c.n
	end
	-- Anything else sitting inside a wheel turns with it (a rim mod, a hubcap).
	for i, p in parts do
		if taken[i] or math.max(p.Size.X, p.Size.Y, p.Size.Z) > radius * 2.1 then
			continue
		end
		local q = f:PointToObjectSpace(cfOf(i).Position)
		for _, c in corners do
			local d = q - c.centre
			if math.abs(d.X) < 1.5 and Vector2.new(d.Y, d.Z).Magnitude < radius * 0.6 then
				table.insert(c.index, i)
				table.insert(c.rel, f:ToObjectSpace(cfOf(i)))
				break
			end
		end
	end
	local still = {}
	for _, n in (carId and BRAKES[carId]) or {} do
		local b = model:FindFirstChild(tostring(n))
		local i = b and b:IsA("BasePart") and table.find(parts, b)
		if i and not taken[i] then
			table.insert(still, { index = i, rel = f:ToObjectSpace(cfOf(i)) })
		end
	end
	local front, back = 0, 0
	for _, c in corners do
		if c.front then
			front = math.max(front, c.centre.Z)
		else
			back = math.min(back, c.centre.Z)
		end
	end
	return {
		parts = parts,
		corners = corners :: any,
		still = still,
		radius = math.max(radius, 0.5),
		base = math.max(front - back, 1),
		scale = model:GetScale(),
		angle = 0,
		steer = 0,
		last = nil,
	}
end

-- Rolls the wheels on by `speed` studs a second (negative backwards) for dt seconds and sets the
-- front wheels' angle (radians, positive to the right), never past MAX_LOCK.
function Wheels.turn(r: Rig, dt: number, speed: number, steer: number)
	r.angle = (r.angle + speed * dt / r.radius) % (2 * math.pi)
	r.spin = speed / r.radius
	r.steer = math.clamp(steer, -Wheels.MAX_LOCK, Wheels.MAX_LOCK)
end

-- Each wheel part's CFrame for the car standing at `base`, written into `cfs` at the part's place
-- in the rig's list. `lift`, if given, is how far each corner rides over the base's own plane
-- (shared/Suspension).
function Wheels.into(r: Rig, base: CFrame, cfs: { CFrame }, lift: { number }?)
	-- Rolling forward (+Z) turns the top of the wheel forward: round +X. Steering right turns the
	-- nose towards -X: round -Y.
	local roll = CFrame.Angles(r.angle, 0, 0)
	local swing = CFrame.Angles(0, -r.steer, 0)
	for q, c in r.corners do
		local up = if lift then Vector3.new(0, lift[q] or 0, 0) else Vector3.zero
		local spin = CFrame.new(c.centre + up) * (if c.front then swing * roll else roll) * CFrame.new(-c.centre)
		for k, i in c.index do
			cfs[i] = base * spin * c.rel[k]
		end
	end
	for _, b in r.still do
		cfs[b.index] = base * b.rel
	end
	local hook = Wheels.placed
	if hook then
		hook(r, base)
	end
end

-- Where a rig's wheels touch the ground (and how high their hubs are), for shared/Suspension: one spot
-- a corner, in the avatar's way round (the nose towards -Z).
function Wheels.spots(r: Rig): { { x: number, y: number, z: number } }
	local list = {}
	for _, c in r.corners do
		table.insert(list, { x = -c.centre.X, y = c.centre.Y, z = -c.centre.Z })
	end
	return list
end

-- Where a rig's back wheels stand, left then right, in the avatar's way round (the nose towards -Z): where
-- anything thrown up by the tyres starts (smoke, sparks, dust, spray, skid marks):
--   (root.CFrame * CFrame.new(spot.x, 0, spot.z)).Position, then down to the ground.
-- The rearmost pair of a lorry with several axles, one spot for a motorbike, and a middling car's if there's
-- no rig yet.
export type Spot = { x: number, z: number }
Wheels.BACKS = { { x = -2.7, z = 3.9 }, { x = 2.7, z = 3.9 } } :: { Spot }
local BIKE = 0.6 -- studs off the middle line: nearer than this it's a motorbike's one back wheel
function Wheels.backs(r: Rig?): { Spot }
	if not r then
		return Wheels.BACKS
	end
	local left: Spot?, right: Spot?
	for _, c in r.corners do
		if not c.front then
			local x, z = -c.centre.X, -c.centre.Z
			if math.abs(x) < BIKE then
				return { { x = 0, z = z } }
			elseif x < 0 then
				if not left or z > left.z then
					left = { x = x, z = z }
				end
			elseif not right or z > right.z then
				right = { x = x, z = z }
			end
		end
	end
	if left and right then
		return { left, right }
	end
	return Wheels.BACKS
end

-- The front wheels' angle for a car sliding by `slip` (shared/Drift, +: going left of its nose): they come
-- round from where they're steered to point along the slide, as a driver holding a drift would have them.
local SLIDE_FROM, SLIDE_OVER = math.rad(6), math.rad(12)
function Wheels.counter(steer: number, slip: number): number
	local k = math.clamp((math.abs(slip) - SLIDE_FROM) / SLIDE_OVER, 0, 1)
	k = k * k * (3 - 2 * k)
	return steer + (math.clamp(-slip, -Wheels.MAX_LOCK, Wheels.MAX_LOCK) - steer) * k
end

local function wrap(a: number): number
	return (a + math.pi) % (2 * math.pi) - math.pi
end

-- For a car its own sim moves: from where it is now (`pivot`) and where it was last frame, its
-- speed and steering, then the wheels put in place. Call it after the car is moved each frame.
function Wheels.follow(r: Rig, model: Model, pivot: CFrame, dt: number, lift: { number }?)
	local last = r.last
	r.last = pivot
	if not last or dt <= 0 then
		return
	end
	if math.abs(model:GetScale() - r.scale) > 1e-3 then
		-- Grown or shrunk since it was rigged (fading in): too fiddly to follow, so it waits.
		return
	end
	local step = pivot.Position - last.Position
	if step.Magnitude > 60 then
		-- Jumped (respawned somewhere else): nothing to follow.
		return
	end
	local fwd = pivot:VectorToWorldSpace(Vector3.zAxis)
	local speed = step:Dot(fwd) / dt
	local lf, nf = last:VectorToWorldSpace(Vector3.zAxis), fwd
	-- Positive when turning right (the nose swinging towards the car's -X).
	local yawRate = -wrap(math.atan2(nf.X, nf.Z) - math.atan2(lf.X, lf.Z)) / dt
	local want = if math.abs(speed) > 1 then math.clamp(math.atan(yawRate * r.base / speed), -MAX_STEER, MAX_STEER) else r.steer
	want = Wheels.counter(want, r.slip or 0)
	Wheels.turn(r, dt, speed, r.steer + (want - r.steer) * math.min(1, dt * 8))
	local cfs = table.create(#r.parts)
	local moved: { BasePart } = {}
	local list: { CFrame } = {}
	Wheels.into(r, pivot, cfs, lift)
	for i, cf in cfs do
		local p = r.parts[i]
		if p.Parent then
			table.insert(moved, p)
			table.insert(list, cf)
		end
	end
	workspace:BulkMoveTo(moved, list, Enum.BulkMoveMode.FireCFrameChanged)
end

-- For a car moved from place to place by a mode of its own (a race's rival): rolls its wheels to
-- where it now stands, `at`. Call it right after moving the car. Its rig is made the first time.
-- `carId` may be nil for a model that says which car it is (attribute "WheelsOf": ArcadeKit.car,
-- KartWorld.kart). tools/check/stillwheels.mjs fails a scene that moves a car and doesn't call it.
local rolled: { [Model]: Rig | false } = setmetatable({}, { __mode = "k" }) :: any
function Wheels.roll(model: Model, carId: string?, at: CFrame, dt: number): Rig?
	local r = rolled[model]
	if r == nil then
		r = Wheels.rig(model, carId or model:GetAttribute("WheelsOf") :: string?, at) or false
		rolled[model] = r :: any
	end
	if r then
		Wheels.follow(r :: Rig, model, at, dt)
		return r :: Rig
	end
	return nil
end

-- As roll, for a car whose own movement doesn't say how fast it's going (the road slides past under
-- it, or it's tumbling through the air): its wheels turn at `speed` studs a second.
function Wheels.rollAt(model: Model, carId: string?, at: CFrame, dt: number, speed: number): Rig?
	local r = rolled[model]
	if r then
		(r :: Rig).last = at * CFrame.new(0, 0, -speed * dt)
	end
	return Wheels.roll(model, carId, at, dt)
end

return Wheels
