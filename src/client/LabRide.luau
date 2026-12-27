--!strict
-- Drives the player's own car through the cliff lab's experiments (shared/LabDrive has the rules):
-- while it's on, it carries the car through CarDrive's hooks, so the car can stand on a wall or a
-- ceiling, and the camera turns with it. The rooms are real parts under one folder: a part with the
-- attribute Steel holds magnet wheels, and one with Phase = "red" lets a red car through.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local LabDrive = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("LabDrive")) :: any
local CarDrive = require(script.Parent:WaitForChild("CarDrive")) :: any
local Motion = require(script.Parent:WaitForChild("Motion")) :: any

local LabRide = {}

-- The word on a phone's DRIFT button in each experiment (client/GetIn reads the LabAction
-- attribute): "" hides it where there's nothing to press.
LabRide.ACTIONS = { road = "", feather = "GLIDE", magnet = "LET GO", bounce = "BOUNCE", phase = "", flip = "FLIP" } :: { [string]: string }

local player = Players.LocalPlayer

local state: any = nil
local previous: any = nil
local onEvent: ((name: string, s: any) -> ())? = nil
local camUp, camFwd = vector.create(0, 1, 0), vector.create(0, 0, -1)
local watch: RBXScriptConnection? = nil
local lead: ((any) -> any)? = nil -- which way the lane runs (shared/LabDrive's lead)
local braked = false
local jumped = false -- just put somewhere: the camera goes straight there

local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Include
params.RespectCanCollide = true

local function v3(v: any): Vector3
	return Vector3.new(v.X, v.Y, v.Z)
end

local function vec(v: Vector3): any
	return vector.create(v.X, v.Y, v.Z)
end

local function cast(from: any, way: any, colour: string?): any
	local at, left = v3(from), v3(way)
	-- (Walls of the car's own colour are looked straight through, a few at most.)
	for _ = 1, 6 do
		local hit = workspace:Raycast(at, left, params)
		if not hit then
			return nil
		end
		if colour == nil or hit.Instance:GetAttribute("Phase") ~= colour then
			return { pos = vec(hit.Position), normal = vec(hit.Normal), steel = hit.Instance:GetAttribute("Steel") == true }
		end
		local on = hit.Position + left.Unit * 0.05
		left -= on - at
		at = on
		if left.Magnitude < 0.05 then
			return nil
		end
	end
	return nil
end

-- Where the root goes: the car stands on its wheels under it.
local function stand(root: BasePart, humanoid: Humanoid): CFrame
	local up, fwd = v3(state.up), v3(state.fwd)
	local at = v3(state.pos) + up * (state.lift + root.Size.Y / 2 + humanoid.HipHeight)
	return CFrame.lookAt(at, at + fwd, up)
end

local function put(root: BasePart, humanoid: Humanoid)
	root.CFrame = stand(root, humanoid)
	root.AssemblyLinearVelocity = v3(LabDrive.velocity(state))
	root.AssemblyAngularVelocity = Vector3.zero
end

local function ride(dt: number, root: BasePart, humanoid: Humanoid, throttle: number, steer: number): boolean
	local s = state
	if not s then
		return false
	end
	humanoid.PlatformStand = true
	if braked then
		-- (The core's theirs: it rolls to a stop by itself.)
		throttle, steer = 0, 0
		s.feel.speed *= math.exp(-7 * dt)
	end
	LabDrive.step(s, dt, { throttle = throttle, steer = steer, action = CarDrive.action() and not braked }, cast)
	put(root, humanoid)
	CarDrive.carriedAt(s.feel, v3(s.fwd))
	if onEvent then
		for _, name in s.events do
			onEvent(name, s)
			if state ~= s then
				break -- (it ended the ride, or put the car somewhere else)
			end
		end
	end
	return true
end

local function view(dt: number): CFrame?
	local s = state
	if not s then
		return nil
	end
	camUp, camFwd = LabDrive.follow(camUp, camFwd, s, dt, jumped or Motion.reduced())
	jumped = false
	local at = v3(s.pos)
	return CFrame.lookAt(at, at + v3(camFwd), v3(camUp))
end

local function still(): number
	return 0
end

-- The Bounce Shaft's ledges: the camera looks through one that's in the way, faded with its spring
-- and rim, instead of jumping in under it.
local faded: { [BasePart]: number } = {}
local groups: { [Instance]: { BasePart } } = setmetatable({}, { __mode = "k" }) :: any
local function through(hit: BasePart): boolean
	if hit.Name ~= "Ledge" then
		return false
	end
	local group = groups[hit]
	if not group then
		group = {}
		for _, p in (hit.Parent :: Instance):GetChildren() do
			if p:IsA("BasePart") and string.sub(p.Name, 1, 5) == "Ledge" and (p.Position - hit.Position).Magnitude < 14 then
				table.insert(group, p)
			end
		end
		groups[hit] = group
	end
	for _, p in group do
		faded[p] = os.clock()
	end
	return true
end
RunService.RenderStepped:Connect(function(dt: number)
	for p, at in faded do
		local want = if os.clock() - at < 0.15 then 0.8 else 0
		local now = p.LocalTransparencyModifier + (want - p.LocalTransparencyModifier) * (1 - math.exp(-12 * dt))
		if want == 0 and now < 0.02 then
			now = 0
			faded[p] = nil
		end
		p.LocalTransparencyModifier = now
	end
end)

local hooks = {
	through = through,
	ride = ride,
	air = still,
	ground = still,
	pose = function(): CFrame?
		return nil
	end,
	view = view,
	seat = function(dist: number, high: number): (number, number)
		if state and state.mode == "phase" then
			return 21, 20
		end
		return dist, high
	end,
	at = function(root: BasePart): CFrame?
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		return if state and humanoid then stand(root, humanoid) else nil
	end,
}

local function sayAction(mode: string?)
	player:SetAttribute("LabAction", if mode then LabRide.ACTIONS[mode] else nil)
end

-- Starts carrying the car: `rooms` is what it drives on and into. at: under its wheels, facing the
-- way it looks. event(name, state): lands, bounces, flips, drops and bumps, for sounds and effects;
-- way: which way the lane runs where the car is (shared/LabDrive).
-- "out" when the player gets out of the car (or loses it) part way, once the ride has ended.
function LabRide.start(rooms: { Instance }, at: CFrame, mode: string, event: ((string, any) -> ())?, way: ((any) -> any)?)
	lead, braked = way, false
	params.FilterDescendantsInstances = rooms
	if CarDrive.hooks ~= hooks then
		previous = CarDrive.hooks
	end
	local speed = if CarDrive.isActive() then CarDrive.speed() else 0
	state = LabDrive.new(mode, vec(at.Position), vec(at.LookVector))
	state.feel.speed = speed
	state.lead = lead
	camUp, camFwd = state.up, state.fwd
	onEvent = event
	CarDrive.hooks = hooks
	sayAction(mode)
	if not watch then
		watch = RunService.Heartbeat:Connect(function()
			if state and (player:GetAttribute("Driving") ~= true or CarDrive.hooks ~= hooks) then
				local s, tell = state, onEvent
				LabRide.stop()
				if tell then
					tell("out", s)
				end
			end
		end)
	end
end

function LabRide.state(): any
	return state
end

function LabRide.setMode(mode: string)
	if state then
		LabDrive.setMode(state, mode)
		sayAction(mode)
	end
end

-- Rolls to a stop with nobody at the wheel, until the ride ends or starts again.
function LabRide.brake()
	braked = state ~= nil
end

-- Back to a checkpoint, stopped, in the same experiment.
function LabRide.place(at: CFrame)
	if state then
		local mode, top = state.mode, state.top
		state = LabDrive.new(mode, vec(at.Position), vec(at.LookVector))
		state.top = top
		state.lead = lead
		state.held = true -- (a button still down from the fall doesn't count as a press)
		jumped = true
		braked = false
	end
end

-- The car's the player's own again, on its wheels where it is.
function LabRide.stop()
	local s = state
	if not s then
		return
	end
	state, onEvent = nil, nil
	if watch then
		watch:Disconnect()
		watch = nil
	end
	sayAction(nil)
	if CarDrive.hooks == hooks then
		CarDrive.hooks = previous
	end
	previous = nil
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if humanoid then
		humanoid.PlatformStand = false
		if root then
			local flat = v3(s.fwd) * Vector3.new(1, 0, 1)
			local nose = if flat.Magnitude > 0.1 then flat.Unit else v3(s.head)
			local over = root.Size.Y / 2 + humanoid.HipHeight
			-- (Off a wall or a ceiling: into the room, clear of it, and down from there.)
			local at = if s.up.Y > 0.6 then v3(s.pos) + Vector3.new(0, over, 0) else v3(s.pos) + v3(s.up) * (over + 2)
			root.CFrame = CFrame.lookAt(at, at + nose)
		end
	end
end

return LabRide
