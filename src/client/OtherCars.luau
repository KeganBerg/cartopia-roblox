--!strict
-- Other players' cars as they drive past: their wheels roll with their speed and the front pair
-- steer (shared/Models/Wheels, as traffic and our own car do), and a drift leaves tyre smoke and
-- skid marks on the road (client/DriftFx), the same as on the driver's own screen.
--
-- A driver's car is welded to their hidden avatar (server/Drive), so on other screens it simply
-- rides along with the avatar and its wheels never turned. Here, on this screen only, each wheel
-- piece (and the rim and hubcap inside it) is let go of its weld and anchored, and placed every
-- frame from the avatar's root: rolled round its axle and, at the front, swung to the steer.
--
-- How far a car is sliding isn't sent over the network: it's read from how the root moves. While
-- driving the root always faces the car's nose (client/CarDrive), and in a drift the car travels
-- along the slide, so the angle between the two is the slip.
--
-- Close by, the whole car is let go of and its body rides on its springs too (shared/Suspension):
-- it lies along the hills, rolls in the bends and dips on the brakes, as our own does.
--
-- Getting in and out of it, its door swings and they climb in (client/OtherBoarding).
--
-- Kept light for phones: only cars near enough to see get their wheels turned (the rest keep them
-- straight, still on the car), and fewer drifting cars draw smoke and marks on low settings.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Models = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Models")
local Wheels = require(Models:WaitForChild("Wheels"))
local CarSignals = require(script.Parent:WaitForChild("CarSignals"))
local Suspension = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Suspension"))
local DriftFx = require(script.Parent:WaitForChild("DriftFx")) :: any
local DustFx = require(script.Parent:WaitForChild("DustFx")) :: any
local SpeedWake = require(script.Parent:WaitForChild("SpeedWake")) :: any
local SnowTracks = require(script.Parent:WaitForChild("SnowTracks")) :: any
local WetRoads = require(script.Parent:WaitForChild("WetRoads")) :: any
local FogWake = require(script.Parent:WaitForChild("FogWake")) :: any
local RainGlass = require(script.Parent:WaitForChild("RainGlass")) :: any
local Detail = require(script.Parent:WaitForChild("Detail")) :: any
local OtherBoarding = require(script.Parent:WaitForChild("OtherBoarding")) :: any

local OtherCars = {}

local FLIP = CFrame.Angles(0, math.pi, 0) -- car models face +Z, avatars -Z

-- Studs from the camera within which another player's wheels turn (low settings: NEAR_LOW), with
-- a gap before they stop so they don't flick at the edge.
local NEAR, NEAR_LOW = 380, 180
local FAR_EXTRA = 40
-- Its body on its springs: this near (with a gap of the same share), and at most this many at once.
local BODY_NEAR, BODY_NEAR_LOW = 170, 80
local BODY_MAX, BODY_MAX_LOW = 5, 2
local MAX_PARTS = 600
-- Drift smoke and marks: this near, and at most this many other cars at once.
local DRIFT_NEAR, DRIFT_NEAR_LOW = 340, 140
local DRIFT_MAX, DRIFT_MAX_LOW = 4, 2
-- Slip (degrees) a car must pass to count as drifting, and drop under to stop (a gap, so a car
-- right at the edge doesn't flicker marks on and off), and the speed it must be going.
local SLIP_ON, SLIP_OFF = 12, 8
local MIN_SPEED = 20

type Car = {
	model: Model,
	root: BasePart,
	rig: Wheels.Rig?,
	wheels: Loose, -- the wheel pieces, let go of while they turn
	vel: Vector3, -- smoothed flat velocity, studs/s
	lastPos: Vector3?,
	sliding: boolean,
	-- Its body, let go of the same way while it's close by, and its springs.
	shell: Loose,
	sway: Suspension.State,
	ray: RaycastParams,
	under: { number? },
	speed: number, -- along its nose last frame, and the pull ahead and to the side, smoothed
	ahead: number,
	foot: CarSignals.Feel, -- their foot on the brake
	side: number,
	look: Vector3?,
	-- Where it's drawn while the avatar it goes by isn't there yet, or has gone from it already (see `place`).
	pin: CFrame?,
	from: Vector3, -- where the avatar was as the car came
	age: number,
	last: CFrame?,
	out: boolean, -- they're getting out of it
	stale: boolean, -- more of the car has arrived (its driver) since it was measured
	added: RBXScriptConnection,
}

-- Pieces welded to the avatar that can be let go of and put back.
type Loose = { parts: { BasePart }, rest: { CFrame }, welds: { WeldConstraint }, on: boolean }

local cars: { [Player]: Car } = {}

-- Welds pieces back where they belong, wheels straight, so the car looks as the server built it.
local function hold(l: Loose, root: BasePart, here: CFrame)
	if not l.on then
		return
	end
	l.on = false
	if root.Parent then
		local list: { BasePart } = {}
		local cfs: { CFrame } = {}
		for i, rel in l.rest do
			if l.parts[i].Parent then
				table.insert(list, l.parts[i])
				table.insert(cfs, here * rel)
			end
		end
		workspace:BulkMoveTo(list, cfs, Enum.BulkMoveMode.FireCFrameChanged)
	end
	-- (A car that's gone needs nothing put back.)
	for _, p in l.parts do
		if p.Parent then
			p.Anchored = false
		end
	end
	for _, w in l.welds do
		if w.Parent then
			w.Enabled = true
		end
	end
end

-- Lets pieces go so they can be moved.
local function free(l: Loose)
	if l.on then
		return
	end
	l.on = true
	for _, w in l.welds do
		w.Enabled = false
	end
	for _, p in l.parts do
		p.Anchored = true
	end
end

local function settle(c: Car)
	-- (Got out of: it stands where the server left it, not round the avatar any more. server/LeftCars)
	if c.model.Parent ~= c.root.Parent then
		c.wheels.on, c.shell.on = false, false
		return
	end
	local here = c.pin or c.root.CFrame
	hold(c.shell, c.root, here)
	if c.wheels.on then
		hold(c.wheels, c.root, here)
		if c.rig then
			c.rig.last = nil
		end
	end
end

-- Where the avatar stands for a car whose pieces are where they are: their own place can get here well after the
-- car does, and measured from there it was drawn beside itself. (server/GetIn says how its first piece is held.)
local function carried(model: Model, root: BasePart): CFrame
	local held, first = model:GetAttribute("Held"), model:FindFirstChild("1")
	if typeof(held) == "CFrame" and first and first:IsA("BasePart") then
		return first.CFrame * (held :: CFrame):Inverse()
	end
	return root.CFrame
end

local function setUp(model: Model, root: BasePart): Car
	local id = model:GetAttribute("Model")
	local here = carried(model, root)
	local frame = here * FLIP
	local rig = if type(id) == "string" then Wheels.rig(model, id, frame) else nil
	local all: { BasePart } = {}
	if rig then
		all = rig.parts
	else
		for _, d in model:GetDescendants() do
			if d:IsA("BasePart") then
				table.insert(all, d)
			end
		end
	end
	-- The pieces the rig turns (the wheels and whatever sits inside them), and all the rest.
	local turns: { [number]: boolean } = {}
	if rig then
		for _, corner in rig.corners do
			for _, i in (corner :: any).index do
				turns[i] = true
			end
		end
	end
	local driver = model:FindFirstChild("Driver")
	local wheels: Loose = { parts = {}, rest = {}, welds = {}, on = false }
	local shell: Loose = { parts = {}, rest = {}, welds = {}, on = false }
	for i, p in all do
		local l = if turns[i] then wheels else shell
		local welded = false
		for _, w in p:GetChildren() do
			if w:IsA("WeldConstraint") then
				table.insert(l.welds, w)
				welded = true
			end
		end
		-- (Something that moves on its own, not welded on, is left alone.)
		if welded or l == wheels then
			table.insert(l.parts, p)
			local rel = here:ToObjectSpace(p.CFrame)
			if driver and p:IsDescendantOf(driver) then
				-- (The driver comes later, and is still held by the avatar, wherever that is.)
				local held = root.CFrame:ToObjectSpace(p.CFrame)
				rel = if held.Position.Magnitude < rel.Position.Magnitude then held else rel
			end
			table.insert(l.rest, rel)
		end
	end
	local ray = RaycastParams.new()
	ray.FilterType = Enum.RaycastFilterType.Exclude
	ray.RespectCanCollide = true
	ray.FilterDescendantsInstances = { model.Parent :: any }
	local c: Car
	c = {
		model = model,
		root = root,
		rig = if #wheels.parts > 0 then rig else nil,
		wheels = wheels,
		vel = Vector3.zero,
		lastPos = nil,
		sliding = false,
		shell = shell,
		sway = Suspension.new(if rig then Wheels.spots(rig) else nil),
		ray = ray,
		under = {},
		speed = 0,
		ahead = 0,
		side = 0,
		pin = nil,
		from = root.CFrame.Position,
		age = 0,
		last = nil,
		out = false,
		foot = { on = false, still = 0, t = 0 },
		stale = false,
		added = model.DescendantAdded:Connect(function(d: Instance)
			if d:IsA("WeldConstraint") or d:IsA("BasePart") then
				c.stale = true
			end
		end),
	}
	return c
end

local function forget(player: Player)
	local c = cars[player]
	if c then
		settle(c)
		c.added:Disconnect()
		cars[player] = nil
	end
	DriftFx.drop(tostring(player.UserId))
	DustFx.drop(tostring(player.UserId))
	SpeedWake.drop(tostring(player.UserId))
	SnowTracks.drop(tostring(player.UserId))
	WetRoads.drop(tostring(player.UserId))
	FogWake.drop(tostring(player.UserId))
	RainGlass.drop(tostring(player.UserId))
end

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

-- Puts a car's body on its springs for this frame. Returns where its wheels' ground is, from the
-- root's place.
local function ride(c: Car, root: BasePart, here: CFrame, dt: number): CFrame
	local humanoid = (c.model.Parent :: Instance):FindFirstChildOfClass("Humanoid")
	local foot = CFrame.new(0, -(root.Size.Y / 2 + (if humanoid then humanoid.HipHeight else 2)), 0)
	local at = here * foot
	-- How hard it's pulling, ahead and round the bend, from how it's moving.
	local speed = c.vel:Dot(flat(here.LookVector))
	local ease = 1 - math.exp(-9 * dt)
	c.ahead += (math.clamp((speed - c.speed) / dt, -90, 90) - c.ahead) * ease
	c.speed = speed
	CarSignals.brake(c.model, CarSignals.feel(c.foot, speed, c.ahead, dt))
	local was = c.look
	local now = here.LookVector
	c.look = now
	local turn = if was then (now.X * was.Z - now.Z * was.X) / dt else 0
	c.side += (math.clamp(-speed * turn, -120, 120) - c.side) * ease
	local reach = Suspension.REACH
	for i, w in c.sway.wheels do
		local hit = workspace:Raycast(at * Vector3.new(w.x, reach, w.z), Vector3.new(0, -2 * reach, 0), c.ray)
		c.under[i] = if hit and hit.Normal.Y > 0.6 then hit.Position.Y - at.Y else nil
	end
	Suspension.step(c.sway, dt, { ahead = c.ahead, side = c.side, y = at.Y, speed = speed }, c.under)
	local plane = at * Suspension.ground(c.sway)
	local base = plane * Suspension.body(c.sway) * foot:Inverse()
	local cfs = table.create(#c.shell.rest)
	for i, r in c.shell.rest do
		cfs[i] = base * r
	end
	workspace:BulkMoveTo(c.shell.parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
	return plane * foot:Inverse()
end

-- Where the avatar is, for the car round it. The server's move of somebody and the car they're given or got out
-- of don't get here together: the car stood where they'd been standing for half a second as they got in, and went
-- with them out onto the pavement as they got out (Studio, 2027-01-02). Till both are here the car stays put.
local LATE = 1.5
local LEAP = 3 -- studs off, and they're somewhere else
local GOING = 3 -- seconds getting out takes, at the very longest
local STOOD = 2 -- studs a second: standing still
local function place(c: Car, root: BasePart, dt: number): CFrame
	local here = root.CFrame
	c.age += dt
	local out = c.model:GetAttribute("Door") == "out"
	if out and not c.out then
		-- (They're getting out. It waits for that from here on, even if they never got here at all.)
		c.age = 0
	end
	c.out = out
	if c.pin then
		local off = (here.Position - c.pin.Position).Magnitude
		if out then
			if c.age > GOING then
				c.pin = nil
			end
		else
			local gone = (here.Position - c.from).Magnitude
			-- (Or it has moved off from where it was: they drove away meanwhile.)
			if off < LEAP or gone > LEAP * 4 or (c.age > LATE and gone > 1) then
				c.pin = nil
			end
		end
	elseif out and c.last and c.age < GOING then
		-- It stays where it's stopped: they're moved a bit at a time on some screens, and in one go on others.
		-- (Still rolling, it's let roll, as far as it would at that speed.)
		local far = (here.Position - c.last.Position).Magnitude
		local speed = c.vel.Magnitude
		if speed < STOOD or far > LEAP + speed * dt * 2 then
			c.pin, c.from = c.last, c.last.Position
		end
	end
	here = c.pin or here
	c.last = here
	return here
end

local function step(dt: number)
	if dt <= 0 then
		return
	end
	dt = math.min(dt, 0.1)
	local cam = workspace.CurrentCamera
	local eye = if cam then cam.CFrame.Position else Vector3.zero
	local low = Detail.low()
	local near = if low then NEAR_LOW else NEAR
	local driftNear = if low then DRIFT_NEAR_LOW else DRIFT_NEAR
	local driftMax = if low then DRIFT_MAX_LOW else DRIFT_MAX
	local drifting = 0
	local bodies = 0
	local me = Players.LocalPlayer
	for _, player in Players:GetPlayers() do
		if player == me then
			continue
		end
		local character = player.Character
		local model = character and character:FindFirstChild("Car") :: Model?
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local c = cars[player]
		local known: Model? = nil -- (the same car, measured again)
		local pin, from, age, last, out = nil, nil, 0, nil, false
		if c and (c.model ~= model or c.root ~= root or not c.model.Parent or c.stale) then
			if c.model ~= model then
				OtherBoarding.left(player, c.model)
			end
			known = if c.model == model then model else nil
			if known then
				pin, from, age, last, out = c.pin, c.from, c.age, c.last, c.out
			end
			forget(player)
			c = nil
		end
		if not (model and root) then
			if root then
				OtherBoarding.foot(player, root, dt)
			end
			continue
		end
		if not c then
			if known ~= model then
				local at = model:GetAttribute("At")
				pin = if typeof(at) == "CFrame" and model:GetAttribute("Door") == "in" and ((at :: CFrame).Position - root.CFrame.Position).Magnitude < 30 then at :: CFrame else nil
				OtherBoarding.arrive(player, character :: Model, root, model, (root.CFrame.Position - eye).Magnitude, pin or root.CFrame)
			end
			-- Measured once, as the server welded it (straight wheels).
			local made = setUp(model, root)
			made.pin, made.from, made.age, made.last, made.out = pin, from or made.from, age, last, out
			cars[player] = made
			c = made
		end
		local car = c :: Car
		local here = place(car, root, dt)
		local d = (here.Position - eye).Magnitude

		-- How it's moving: smoothed so a jittery network update doesn't read as a slide.
		local pos = here.Position
		local prev = car.lastPos
		car.lastPos = pos
		if prev and (pos - prev).Magnitude < 60 then
			local v = flat(pos - prev) / dt
			car.vel = car.vel:Lerp(v, math.min(1, dt * 12))
		else
			car.vel = Vector3.zero
		end

		-- Its body on its springs, close by.
		local bodyNear = if low then BODY_NEAR_LOW else BODY_NEAR
		-- (Not welded to them, either, while it isn't where they are.)
		local sprung = (bodies < (if low then BODY_MAX_LOW else BODY_MAX) and d < (if car.shell.on then bodyNear * 1.2 else bodyNear) and #car.shell.parts <= MAX_PARTS) or car.pin ~= nil or OtherBoarding.coming(player)
		local stand = here
		if sprung then
			bodies += 1
			free(car.shell)
			stand = ride(car, root, here, dt)
		elseif car.shell.on then
			hold(car.shell, root, here)
			car.speed, car.ahead, car.side = 0, 0, 0
			car.sway = Suspension.new(car.sway.wheels)
		end

		-- Wheels.
		if car.rig then
			if d < near then
				free(car.wheels)
				car.rig.last = car.rig.last or stand * FLIP -- (put there from the first frame on)
				Wheels.follow(car.rig, car.model, stand * FLIP, dt, if sprung then car.sway.lift else nil)
			elseif d > near + FAR_EXTRA then
				if car.wheels.on then
					settle(car)
				end
			elseif car.wheels.on then
				Wheels.follow(car.rig, car.model, stand * FLIP, dt, if sprung then car.sway.lift else nil)
			end
		end

		OtherBoarding.step(player, model, root, dt, d, car.vel.Magnitude, car.shell.on, here)

		-- Drift: the angle between the nose and the way it's going.
		local key = tostring(player.UserId)
		local speed = car.vel.Magnitude
		local nose = flat(here.LookVector)
		local slip = 0
		if speed > MIN_SPEED and nose.Magnitude > 0.1 then
			local n = nose.Unit
			local dir = car.vel / speed
			if n:Dot(dir) > 0 then
				-- (+: going left of its nose, as shared/Drift has it.)
				slip = math.acos(math.clamp(n:Dot(dir), -1, 1)) * (if n:Cross(dir).Y < 0 then -1 else 1)
			end
		end
		local limit = if car.sliding then SLIP_OFF else SLIP_ON
		car.sliding = math.abs(slip) > math.rad(limit)
		if car.rig then
			car.rig.slip = if car.sliding then slip else 0
		end
		if car.sliding and d < driftNear and drifting < driftMax then
			drifting += 1
			DriftFx.other(key, root, slip, car.rig)
		else
			DriftFx.other(key, root, 0, car.rig)
		end
		DustFx.other(key, here, speed, d, car.rig)
		SpeedWake.other(key, here, car.vel, d, dt, root.Parent)
		SnowTracks.car(key, car.rig, here, d)
		WetRoads.car(key, car.rig, here, speed, d)
		FogWake.car(key, car.rig, here, speed, d, dt)
		RainGlass.car(key, car.model, speed, d)
	end
	for player in cars do
		if player.Parent ~= Players then
			OtherBoarding.forget(player)
			forget(player)
		end
	end
end

-- One frame (tools/emulate/othercars.luau steps it by hand).
OtherCars.step = step
-- (More of somebody's car has come: tools/emulate/boarding.luau, where no event fires.)
function OtherCars._again(player: Player)
	local c = cars[player]
	if c then
		c.stale = true
	end
end

function OtherCars.start()
	RunService.Heartbeat:Connect(step)
	Players.PlayerRemoving:Connect(function(player)
		OtherBoarding.forget(player)
		forget(player)
	end)
	OtherBoarding.start()
end

return OtherCars
