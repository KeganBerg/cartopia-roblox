--!strict
-- Skiing and snowboarding in Snowcrest Peaks, free: take skis or a board from any rack (or START at
-- a run's gate, client/SkiRuns) and they're on until you take them off.
--
--   A / D or the stick   turn             W              push off, then tuck to go faster
--   S                    snowplough       SPACE          hop
--   SHIFT                tuck too         (phones: TUCK where SPRINT is, and Roblox's jump button)
--
-- shared/SkiFeel works out the ride over the real snow (rays down onto the ground and the
-- kickers); your root part is moved along with it, so everybody sees you go. client/SkiGear draws
-- the skis and the body's pose. client/SnowLifts holds this off while you ride a lift with them on.
-- Also the Magic Carpet's moving belt, on skis or in boots.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Feel = require(Shared:WaitForChild("SkiFeel")) :: any
local Runs = require(Shared:WaitForChild("SnowRuns")) :: any
local Snow = require(Shared:WaitForChild("Snowcrest")) :: any
local Slopes = require(Shared:WaitForChild("SnowSlopes")) :: any
local TownCamera = require(script.Parent.TownCamera) :: any
local FootExit = require(script.Parent.FootExit)
local SkiGear = require(script.Parent.SkiGear) :: any
local Motion = require(script.Parent.Motion) :: any
local Mixer = require(script.Parent.Sounds.Mixer) :: any
local Sfx = require(script.Parent.Sounds.Sfx) :: any

local Skiing = {}

-- Held off (client/SnowLifts, a fade): the skis stay on, nothing moves you.
Skiing.held = false
-- On the start line: skis on, not moving till GO (client/SkiRuns).
Skiing.wait = false
-- A run has been asked for (client/SkiRuns): its own card says the controls, not the hint pill.
Skiing.starting = false

local player = Players.LocalPlayer
local remote: RemoteEvent? = nil
local tucking: () -> boolean = function()
	return false
end

local CRASH = 24 -- hitting something faster than this is a fall
local DOWN = 1.5 -- seconds in the snow after one
local STEP = 1 / 60

local active = false
local state: any = nil
local want = CFrame.identity -- where the last step put the root
local crouch, tuckNow = 0.3, 0
local pitch, roll = 0, 0
local fallenAt: number? = nil
local jumpAt = -1
local camYaw, camY, fov = 0, nil :: number?, 64
local orbit, orbitHeld, orbitTouch, orbitAt = 0, false, nil :: InputObject?, -10
local rush: Sound? = nil
local hinted = false

local function parts(): (Model?, Humanoid?, BasePart?)
	local character = player.Character
	if not character then
		return nil, nil, nil
	end
	return character, character:FindFirstChildOfClass("Humanoid"), character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

function Skiing.gear(): string?
	local g = player:GetAttribute("Ski")
	return if g == "ski" or g == "board" then g else nil
end

function Skiing.isActive(): boolean
	return active
end

function Skiing.speed(): number
	return if active and state then state.speed else 0
end

-- Puts skis ("ski") or a board ("board") on, or takes them off (nil).
function Skiing.wear(gear: string?)
	if remote then
		remote:FireServer("gear", gear)
	end
end

-- ---- The ground ----------------------------------------------------------------------------------

local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude
params.RespectCanCollide = true

local function skip()
	local list: { Instance } = {}
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(list, p.Character)
		end
	end
	params.FilterDescendantsInstances = list
end

local function ground(x: number, z: number): number
	local y = state.y
	local hit = workspace:Raycast(Vector3.new(x, y + 5, z), Vector3.new(0, -60, 0), params)
	if hit then
		return hit.Position.Y
	end
	local u, v = Snow.frame(x, z)
	return Snow.sample(x, z).h + Runs.kicker(u, v)
end

-- ---- On and off ----------------------------------------------------------------------------------

local function should(): boolean
	if not Skiing.gear() or Skiing.held or not TownCamera.isWalking() or TownCamera.isPaused() then
		return false
	end
	local _, hum, root = parts()
	return hum ~= nil and root ~= nil and hum.Health > 0 and not hum.Sit and not root.Anchored and player:GetAttribute("Driving") ~= true
end

local function yawOf(cf: CFrame): number
	local l = cf.LookVector
	return math.atan2(-l.X, -l.Z)
end

local function sync(root: BasePart, hum: Humanoid)
	local p = root.Position
	state = Feel.new(p.X, p.Y - hum.HipHeight - root.Size.Y / 2, p.Z, yawOf(root.CFrame))
	local g = ground(p.X, p.Z)
	-- (High up, off a chair half way: they come down from there.)
	if state.y > g + 3 then
		state.air = true
	else
		state.y = g
	end
	want = root.CFrame
	pitch, roll = 0, 0
	camYaw, camY = state.yaw, nil
end

local quieted: any = nil
local quietedMove: any = nil
-- (Roblox's controls still read the keys and the stick, but don't walk the avatar: client/CarDrive.)
local function quiet(controls: any)
	if controls == quieted then
		return
	end
	if quieted then
		quieted.moveFunction = quietedMove
	end
	quieted, quietedMove = nil, nil
	if controls and controls.moveFunction then
		quieted, quietedMove = controls, controls.moveFunction
		controls.moveFunction = function() end
	end
end

local function begin()
	local _, hum, root = parts()
	if not (hum and root) then
		return
	end
	active = true
	skip()
	sync(root, hum)
	crouch, tuckNow, fallenAt = 0.3, 0, nil
	orbit, fov = 0, workspace.CurrentCamera.FieldOfView
	hum.AutoRotate = false
	hum.PlatformStand = true
	-- SKIS OFF, where EXIT sits.
	FootExit.set("ski", {
		leave = function()
			Skiing.wear(nil)
		end,
		title = "",
		body = "",
		icon = "",
		text = if Skiing.gear() == "board" then "BOARD OFF" else "SKIS OFF",
		quick = true,
	})
	if not Skiing.starting then
		local text = Skiing.firstHint()
		if text then
			local GetIn = require(script.Parent.GetIn) :: any
			GetIn.hint(text, 6)
		end
	end
end

-- The controls in a line, the first time only (then nil).
function Skiing.firstHint(): string?
	if hinted then
		return nil
	end
	hinted = true
	return if UserInputService.TouchEnabled then "⛷ Steer with the stick. Hold TUCK to go faster!" else "⛷ A D turn, W tuck, S brake, SPACE jump"
end

local function finish()
	active = false
	SkiGear.mine = nil
	quiet(nil)
	FootExit.set("ski", nil)
	orbitTouch, orbitHeld = nil, false
	if UserInputService.MouseBehavior == Enum.MouseBehavior.LockCurrentPosition then
		UserInputService.MouseBehavior = Enum.MouseBehavior.Default
	end
	local _, hum, root = parts()
	if hum and root then
		hum.AutoRotate = true
		if not Skiing.held then
			-- Standing up straight again, feet on the snow.
			root.CFrame = CFrame.new(state.x, state.y + hum.HipHeight + root.Size.Y / 2 + 0.1, state.z) * CFrame.Angles(0, state.yaw, 0)
			root.AssemblyLinearVelocity = Vector3.zero
		end
		root.AssemblyAngularVelocity = Vector3.zero
		hum.PlatformStand = false
		hum:ChangeState(Enum.HumanoidStateType.GettingUp)
	end
	TownCamera.follow()
end

-- Stands you at cf (the feet), stopped, facing its look.
function Skiing.place(cf: CFrame)
	local _, hum, root = parts()
	if not (hum and root) then
		return
	end
	local at = cf.Position + Vector3.new(0, hum.HipHeight + root.Size.Y / 2, 0)
	root.CFrame = CFrame.new(at) * CFrame.Angles(0, yawOf(cf), 0)
	root.AssemblyLinearVelocity = Vector3.zero
	if active then
		sync(root, hum)
	end
end

local function fall()
	if fallenAt then
		return
	end
	fallenAt = os.clock()
	state.speed *= 0.25
	SkiGear.puff(34)
	pcall(Sfx.play, "arcade-land", { volume = 0.35, speed = 0.7 })
end

-- ---- The Magic Carpet ----------------------------------------------------------------------------

-- How far the belt moves someone standing at p this step, in the world (nil: not on it).
local function carpet(p: Vector3, feet: number, dt: number): Vector3?
	local C = Slopes.CARPET
	local f = C.frame
	local dx, dz = p.X - f.x, p.Z - f.z
	local c, s = math.cos(f.yaw), math.sin(f.yaw)
	local x, z = dx * c - dz * s, dx * s + dz * c
	if math.abs(x) > Runs.CARPET.half or z < 0.5 or z > C.len - 1 then
		return nil
	end
	if math.abs(feet - (f.y + Slopes.carpetY(z))) > 1.6 then
		return nil
	end
	local d = Runs.CARPET.speed * dt
	return Vector3.new(s * d, Slopes.carpetY(z + d) - Slopes.carpetY(z), c * d)
end

-- ---- Each step -----------------------------------------------------------------------------------

local function read(): (number, number)
	local controls = TownCamera.controls()
	quiet(controls)
	local move: Vector3 = if controls then controls:GetMoveVector() else Vector3.zero
	if UserInputService:GetFocusedTextBox() then
		move = Vector3.zero
	end
	return move.X, -move.Z
end

local function physicsStep(dt: number)
	local on = should()
	if on ~= active then
		if on then
			begin()
		else
			finish()
		end
	end
	local character, hum, root = parts()
	if not (character and hum and root) then
		return
	end
	if not active then
		-- In boots on the Magic Carpet.
		if player:GetAttribute("InSnowcrest") == true and not hum.Sit and not root.Anchored and player:GetAttribute("Driving") ~= true then
			local move = carpet(root.Position, root.Position.Y - hum.HipHeight - root.Size.Y / 2, dt)
			if move then
				root.CFrame += move
			end
		end
		return
	end
	dt = math.min(dt, 0.1)
	-- Something else has moved them (a warp, a checkpoint): carry on from there.
	if (root.Position - want.Position).Magnitude > 14 then
		sync(root, hum)
	end
	hum.PlatformStand = true
	local x, y = read()
	local down = fallenAt ~= nil
	if fallenAt and os.clock() - fallenAt > DOWN then
		fallenAt, down = nil, false
	end
	local hold = Skiing.wait or down
	local touch = UserInputService:GetLastInputType() == Enum.UserInputType.Touch
	-- (A phone's stick only pushes off: TUCK is a button there, so steering can't tuck by itself.)
	local input = {
		steer = if hold then 0 else x,
		tuck = not hold and ((y > 0.5 and not touch) or tucking()),
		push = not hold and y > 0.25,
		brake = y < -0.45,
		jump = not hold and os.clock() - jumpAt < 0.15,
	}
	if input.jump then
		jumpAt = -1
	end
	local belt = if state.speed < 6 and not state.air then carpet(Vector3.new(state.x, state.y, state.z), state.y, dt) else nil
	if belt then
		state.x += belt.X
		state.z += belt.Z
	end
	local u, v = Snow.frame(state.x, state.z)
	local off = Runs.near(u, v) or 40
	local px, pz = state.x, state.z
	local wasAir = state.air
	local board = Skiing.gear() == "board"
	-- (In steps no longer than a sixtieth, so a slow phone skis the same run.)
	local n = math.clamp(math.ceil(dt / STEP - 0.01), 1, 6)
	local hard = 0
	for i = 1, n do
		if Skiing.wait then
			state.speed = 0
			state.vy = 0
			state.y = ground(state.x, state.z)
			break
		end
		if down then
			state.speed = math.max(0, state.speed - 14 * dt / n)
		end
		Feel.step(state, input, dt / n, ground, off, board)
		input.jump = false
		hard = math.max(hard, state.landed)
	end
	-- What's in the way: a tree, a wall, a post.
	local go = Vector3.new(state.x - px, 0, state.z - pz)
	if go.Magnitude > 0.001 then
		local from = Vector3.new(px, state.y + 2.4, pz)
		local dir = go.Unit
		local hit = workspace:Raycast(from, dir * (go.Magnitude + 1.3), params)
		if hit and hit.Normal.Y < 0.5 then
			local flat = Vector3.new(hit.Normal.X, 0, hit.Normal.Z)
			flat = if flat.Magnitude > 0.01 then flat.Unit else -dir
			local into = -dir:Dot(flat)
			local speed = state.speed
			state.x, state.z = px + flat.X * 0.15, pz + flat.Z * 0.15
			if speed * into > CRASH then
				fall()
				state.speed = 0
				state.x += flat.X
				state.z += flat.Z
			else
				-- Along it, slower.
				local side = dir + flat * into
				state.speed = speed * math.max(0, 1 - into * 0.9)
				if side.Magnitude > 0.05 and speed > 2 then
					state.yaw = math.atan2(-side.X, -side.Z)
				end
			end
		end
	end
	if hard > Feel.SLAM then
		fall()
	elseif hard > 16 and wasAir and not state.air then
		SkiGear.puff(math.floor(hard / 3))
		pcall(Sfx.play, "arcade-land", { volume = math.clamp(hard / 200, 0.06, 0.22), speed = 0.8 })
	end

	-- The body: bent for the speed, deeper in a tuck, taking up a landing.
	local e = 1 - math.exp(-8 * dt)
	local tuck = if input.tuck and state.speed > 10 and not state.air then 1 else 0
	tuckNow += (tuck - tuckNow) * e
	local deep = 0.28 + 0.2 * math.clamp(state.speed / 55, 0, 1) + 0.26 * tuckNow + (if state.air then -0.1 else 0) + (if input.brake then 0.12 else 0)
	if hard > 12 then
		crouch = math.min(0.85, crouch + hard / 90)
	end
	crouch += (deep - crouch) * e
	local fallen = 0
	if fallenAt then
		local t = os.clock() - fallenAt
		fallen = math.clamp(t / 0.25, 0, 1) * math.clamp((DOWN - t) / 0.4, 0, 1)
	end
	SkiGear.mine = { crouch = crouch, tuck = tuckNow, air = state.air, fallen = fallen }

	-- Tilted with the slope (across it too) and into the turn.
	local fx, fz = -math.sin(state.yaw), -math.cos(state.yaw)
	local slopeP, slopeR = 0, 0
	if state.air then
		slopeP = math.clamp(math.atan2(state.vy, math.max(state.speed, 12)), -0.5, 0.35)
	else
		slopeP = math.atan(state.grade)
		local l, r = ground(state.x + fz * 1.2, state.z - fx * 1.2), ground(state.x - fz * 1.2, state.z + fx * 1.2)
		slopeR = math.clamp(math.atan((r - l) / 2.4), -0.45, 0.45) * 0.6
	end
	pitch += (slopeP - pitch) * (1 - math.exp(-(if state.air then 3 else 14) * dt))
	local lean = -state.steer * math.clamp(state.speed / 45, 0, 1) * 0.62
	roll += (lean + slopeR - roll) * (1 - math.exp(-9 * dt))
	local tall = SkiGear.height(player, crouch) or (hum.HipHeight + root.Size.Y / 2)
	local feet = CFrame.new(state.x, state.y, state.z) * CFrame.Angles(0, state.yaw, 0) * CFrame.Angles(pitch, 0, 0) * CFrame.Angles(0, 0, roll)
	-- (Over backwards in a fall, lying on the snow.)
	if fallen > 0 then
		feet = feet * CFrame.new(0, 0.7 * fallen, 0) * CFrame.Angles(1.35 * fallen, 0, 0)
	end
	want = feet * CFrame.new(0, tall, 0)
	root.CFrame = want
	root.AssemblyLinearVelocity = Vector3.new(fx * state.speed, if state.air then state.vy else state.grade * state.speed, fz * state.speed)
	root.AssemblyAngularVelocity = Vector3.zero
end

-- ---- The camera ----------------------------------------------------------------------------------

local function wrap(a: number): number
	return (a + math.pi) % (2 * math.pi) - math.pi
end

local function sound(dt: number)
	local speed = if active and state and not state.air and not fallenAt then state.speed else 0
	if speed > 1 and not rush then
		local s = Mixer.sound(9114057104, Mixer.effects, "SkiRush")
		if s then
			s.Looped = true
			local eq = Instance.new("EqualizerSoundEffect")
			eq.HighGain, eq.MidGain, eq.LowGain = -14, -2, -4
			eq.Parent = s
			s:Play()
			rush = s
		end
	end
	local s = rush
	if s then
		-- (Soft: the hiss of the snow, a little more of it through a turn.)
		local edge = math.abs(if state then state.steer else 0)
		Mixer.ease(s, math.clamp(speed / 60, 0, 1) * (0.1 + 0.1 * edge), 0.18, dt)
		s.PlaybackSpeed = 0.9 + 0.35 * math.clamp(speed / 60, 0, 1) + 0.12 * edge
		if not active and s.Volume < 0.003 then
			s:Destroy()
			rush = nil
		end
	end
end

local camNear = 1

-- How much of the way back to the camera is clear (0..1). Thin things you pass, a gate, a tree's trunk, a
-- lift's pylon, a sign, are let by: pulling in for each of them made the view jump down a run.
local function clearTo(from: Vector3, eye: Vector3): number
	local way = eye - from
	local at = from
	for _ = 1, 4 do
		local hit = workspace:Raycast(at, eye - at, params)
		if not hit then
			return 1
		end
		local s = hit.Instance.Size
		local big = hit.Instance:IsA("Terrain") or math.max(s.X, s.Y, s.Z) > 6 and (s.X + s.Y + s.Z - math.max(s.X, s.Y, s.Z) - math.min(s.X, s.Y, s.Z)) > 5
		if big then
			return math.clamp((hit.Position - from).Magnitude / way.Magnitude - 0.05, 0.15, 1)
		end
		at = hit.Position + way.Unit * 0.6
		if (at - from).Magnitude >= way.Magnitude then
			return 1
		end
	end
	return 1
end

local function renderStep(dt: number)
	sound(dt)
	if not active or not state then
		return
	end
	local character, _, root = parts()
	if not (character and root) or TownCamera.isPaused() then
		return
	end
	if not orbitHeld and orbitTouch == nil and os.clock() - orbitAt > 1.2 then
		orbit *= math.exp(-3 * dt)
	end
	local fast = math.clamp(state.speed / 60, 0, 1.3)
	camYaw = wrap(camYaw + wrap(state.yaw + orbit - camYaw) * (1 - math.exp(-(3 + 2.5 * fast) * dt)))
	-- (From the root's drawn place, so the view is as smooth as the skier.)
	local here = root.CFrame.Position
	camY = if camY and math.abs(here.Y - camY) < 30 then camY + (here.Y - camY) * (1 - math.exp(-(if state.air then 6 else 12) * dt)) else here.Y
	local centre = Vector3.new(here.X, camY :: number, here.Z)
	local ahead = Vector3.new(-math.sin(camYaw), 0, -math.cos(camYaw))
	-- Looking down the hill, not into it.
	local tilt = math.clamp(-state.grade, -0.4, 0.9)
	local dist = 13 + 5 * fast
	local eye = centre - ahead * dist + Vector3.new(0, 5.2 + tilt * dist * 0.72, 0)
	local look = centre + ahead * 9 + Vector3.new(0, 1.6 - tilt * 5, 0)
	local from = centre + Vector3.new(0, 1.5, 0)
	local clear = clearTo(from, eye)
	camNear = if clear < camNear then camNear + (clear - camNear) * (1 - math.exp(-16 * dt)) else camNear + (clear - camNear) * (1 - math.exp(-2.5 * dt))
	eye = from:Lerp(eye, camNear)
	-- (Never in the snow itself, however quick the hill comes up behind you.)
	local u, v = Snow.frame(eye.X, eye.Z)
	local low = Snow.sample(eye.X, eye.Z).h + Runs.kicker(u, v) + 1.2
	if eye.Y < low then
		eye = Vector3.new(eye.X, low, eye.Z)
	end
	local cam = workspace.CurrentCamera
	cam.CameraType = Enum.CameraType.Scriptable
	local wantFov = 64 + (if Motion.reduced() then 0 else 12 * math.min(fast, 1) + 4 * tuckNow)
	fov += (wantFov - fov) * (1 - math.exp(-4 * dt))
	cam.FieldOfView = fov
	cam.CFrame = CFrame.lookAt(eye, look)
	cam.Focus = CFrame.new(centre)
end

-- ---- The racks -----------------------------------------------------------------------------------

local function rackPrompts(folder: Instance)
	for _, r in Slopes.racks do
		local f = r[2]
		local cf = CFrame.new(f.x, f.y, f.z) * CFrame.Angles(0, f.yaw, 0)
		for _, g in { { "ski", Slopes.RACK.ski, "Skis" } :: { any }, { "board", Slopes.RACK.board, "Snowboard" } } do
			local p = Instance.new("Part")
			p.Name = "RackPrompt"
			p.Anchored = true
			p.CanCollide = false
			p.CanQuery = false
			p.CanTouch = false
			p.Transparency = 1
			p.Size = Vector3.new(1, 1, 1)
			p.CFrame = cf * CFrame.new(g[2], 3.4, -1.4)
			p.Parent = folder
			local prompt = Instance.new("ProximityPrompt")
			prompt.KeyboardKeyCode = Enum.KeyCode.E
			prompt.GamepadKeyCode = Enum.KeyCode.ButtonX
			prompt.HoldDuration = 0
			prompt.MaxActivationDistance = 9
			prompt.RequiresLineOfSight = false
			prompt.Parent = p
			local function paint()
				local on = Skiing.gear() == g[1]
				prompt.ActionText = if on then "Take off" else "Put on"
				prompt.ObjectText = g[3] :: string
				prompt.Enabled = player:GetAttribute("Driving") ~= true and not Skiing.wait
			end
			prompt.Triggered:Connect(function()
				Skiing.wear(if Skiing.gear() == g[1] then nil else g[1] :: string)
				pcall(Sfx.equip)
			end)
			player:GetAttributeChangedSignal("Ski"):Connect(paint)
			player:GetAttributeChangedSignal("Driving"):Connect(paint)
			paint()
		end
	end
end

-- ---- Start ---------------------------------------------------------------------------------------

-- isTucking: SHIFT, or the phone's TUCK button (client/GetIn's boost).
function Skiing.start(isTucking: () -> boolean)
	tucking = isTucking
	SkiGear.start()
	RunService.PreSimulation:Connect(physicsStep)
	RunService:BindToRenderStep("Skiing", Enum.RenderPriority.Camera.Value + 1, renderStep)
	UserInputService.JumpRequest:Connect(function()
		if active then
			jumpAt = os.clock()
		end
	end)
	-- (Who's a character to look past changes as people come and go.)
	task.spawn(function()
		while true do
			task.wait(2)
			if active then
				skip()
			end
		end
	end)
	-- Looking round: right-drag with a mouse, a drag on the right of a phone screen.
	UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
		if not active or processed then
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseButton2 then
			orbitHeld = true
			UserInputService.MouseBehavior = Enum.MouseBehavior.LockCurrentPosition
		elseif input.UserInputType == Enum.UserInputType.Touch and orbitTouch == nil and input.Position.X > workspace.CurrentCamera.ViewportSize.X * 0.45 then
			orbitTouch = input
		end
	end)
	UserInputService.InputChanged:Connect(function(input: InputObject)
		if not active then
			return
		end
		if (orbitHeld and input.UserInputType == Enum.UserInputType.MouseMovement) or input == orbitTouch then
			orbit = math.clamp(orbit - input.Delta.X * 0.006, -math.pi, math.pi)
			orbitAt = os.clock()
		end
	end)
	UserInputService.InputEnded:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.MouseButton2 and orbitHeld then
			orbitHeld = false
			UserInputService.MouseBehavior = Enum.MouseBehavior.Default
		elseif input == orbitTouch then
			orbitTouch = nil
		end
	end)
	task.spawn(function()
		-- Only in the shared world (server/World sets its Reach).
		local world = workspace:WaitForChild("World", math.huge)
		while type(world:GetAttribute("Reach")) ~= "number" do
			task.wait(1)
		end
		remote = ReplicatedStorage:WaitForChild("Cartopia"):WaitForChild("SkiRun", 60) :: RemoteEvent?
		local folder = Instance.new("Folder")
		folder.Name = "SkiRacks"
		folder.Parent = workspace
		rackPrompts(folder)
	end)
end

return Skiing
