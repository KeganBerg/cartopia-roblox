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
-- Kept light for phones: only cars near enough to see get their wheels turned (the rest keep them
-- straight, still on the car), and fewer drifting cars draw smoke and marks on low settings.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Models = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Models")
local Wheels = require(Models:WaitForChild("Wheels"))
local DriftFx = require(script.Parent:WaitForChild("DriftFx")) :: any
local DustFx = require(script.Parent:WaitForChild("DustFx")) :: any
local SnowTracks = require(script.Parent:WaitForChild("SnowTracks")) :: any
local Detail = require(script.Parent:WaitForChild("Detail")) :: any

local OtherCars = {}

local FLIP = CFrame.Angles(0, math.pi, 0) -- car models face +Z, avatars -Z

-- Studs from the camera within which another player's wheels turn (low settings: NEAR_LOW), with
-- a gap before they stop so they don't flick at the edge.
local NEAR, NEAR_LOW = 380, 180
local FAR_EXTRA = 40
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
	welds: { WeldConstraint },
	loose: { BasePart }, -- the wheel pieces we let go of
	rest: { CFrame }, -- each loose piece relative to the root, wheels straight (to weld back)
	on: boolean, -- wheels turning (loose) right now
	vel: Vector3, -- smoothed flat velocity, studs/s
	lastPos: Vector3?,
	sliding: boolean,
}

local cars: { [Player]: Car } = {}

-- Welds the wheel pieces back where they belong, straight, so the car looks as the server built it.
local function settle(c: Car)
	if not c.on then
		return
	end
	c.on = false
	if c.root.Parent then
		local list: { BasePart } = {}
		local cfs: { CFrame } = {}
		for i, rel in c.rest do
			if c.loose[i].Parent then
				table.insert(list, c.loose[i])
				table.insert(cfs, c.root.CFrame * rel)
			end
		end
		workspace:BulkMoveTo(list, cfs, Enum.BulkMoveMode.FireCFrameChanged)
	end
	-- (A car that's gone needs nothing put back.)
	for _, p in c.loose do
		if p.Parent then
			p.Anchored = false
		end
	end
	for _, w in c.welds do
		if w.Parent then
			w.Enabled = true
		end
	end
	if c.rig then
		c.rig.last = nil
	end
end

-- Lets the wheel pieces go so they can turn.
local function loosen(c: Car)
	if c.on or not c.rig then
		return
	end
	c.on = true
	for _, w in c.welds do
		w.Enabled = false
	end
	for _, p in c.loose do
		p.Anchored = true
	end
end

local function setUp(model: Model, root: BasePart): Car
	local id = model:GetAttribute("Model")
	local frame = root.CFrame * FLIP
	local rig = if type(id) == "string" then Wheels.rig(model, id, frame) else nil
	local c: Car = {
		model = model,
		root = root,
		rig = rig,
		welds = {},
		loose = {},
		rest = {},
		on = false,
		vel = Vector3.zero,
		lastPos = nil,
		sliding = false,
	}
	if rig then
		-- Only the pieces the rig turns: the wheels and whatever sits inside them.
		for _, corner in rig.corners do
			for _, i in (corner :: any).index do
				local p = rig.parts[i]
				table.insert(c.loose, p)
				table.insert(c.rest, root.CFrame:ToObjectSpace(p.CFrame))
				for _, w in p:GetChildren() do
					if w:IsA("WeldConstraint") then
						table.insert(c.welds, w)
					end
				end
			end
		end
		if #c.loose == 0 then
			c.rig = nil
		end
	end
	return c
end

local function forget(player: Player)
	local c = cars[player]
	if c then
		settle(c)
		cars[player] = nil
	end
	DriftFx.drop(tostring(player.UserId))
	DustFx.drop(tostring(player.UserId))
	SnowTracks.drop(tostring(player.UserId))
end

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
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
	local me = Players.LocalPlayer
	for _, player in Players:GetPlayers() do
		if player == me then
			continue
		end
		local character = player.Character
		local model = character and character:FindFirstChild("Car") :: Model?
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local c = cars[player]
		if c and (c.model ~= model or c.root ~= root or not c.model.Parent) then
			forget(player)
			c = nil
		end
		if not (model and root) then
			continue
		end
		if not c then
			-- Measured once, as the server welded it (straight wheels).
			local made = setUp(model, root)
			cars[player] = made
			c = made
		end
		local car = c :: Car
		local d = (root.CFrame.Position - eye).Magnitude

		-- How it's moving: smoothed so a jittery network update doesn't read as a slide.
		local pos = root.CFrame.Position
		local prev = car.lastPos
		car.lastPos = pos
		if prev and (pos - prev).Magnitude < 60 then
			local v = flat(pos - prev) / dt
			car.vel = car.vel:Lerp(v, math.min(1, dt * 12))
		else
			car.vel = Vector3.zero
		end

		-- Wheels.
		if car.rig then
			if d < near then
				loosen(car)
				Wheels.follow(car.rig, car.model, root.CFrame * FLIP, dt)
			elseif d > near + FAR_EXTRA then
				settle(car)
			elseif car.on then
				Wheels.follow(car.rig, car.model, root.CFrame * FLIP, dt)
			end
		end

		-- Drift: the angle between the nose and the way it's going.
		local key = tostring(player.UserId)
		local speed = car.vel.Magnitude
		local nose = flat(root.CFrame.LookVector)
		local slip = 0
		if speed > MIN_SPEED and nose.Magnitude > 0.1 then
			local n = nose.Unit
			local dir = car.vel / speed
			if n:Dot(dir) > 0 then
				slip = math.acos(math.clamp(n:Dot(dir), -1, 1))
			end
		end
		local limit = if car.sliding then SLIP_OFF else SLIP_ON
		car.sliding = slip > math.rad(limit)
		if car.sliding and d < driftNear and drifting < driftMax then
			drifting += 1
			DriftFx.other(key, root, slip)
		else
			DriftFx.other(key, root, 0)
		end
		DustFx.other(key, root.CFrame, speed, d)
		SnowTracks.car(key, car.rig, root.CFrame, d)
	end
	for player in cars do
		if player.Parent ~= Players then
			forget(player)
		end
	end
end

-- One frame (tools/emulate/othercars.luau steps it by hand).
OtherCars.step = step

function OtherCars.start()
	RunService.Heartbeat:Connect(step)
	Players.PlayerRemoving:Connect(forget)
end

return OtherCars
