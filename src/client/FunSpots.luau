--!strict
-- The meadow's fun spots on this player's screen (server/FunSpots builds them; shared/MeadowLand
-- has where):
--   - the sled ride: once server/FunSpots sits you on a sled at a hill's top, this rides it down
--     the run (speed from the slope, braking in the soft snow of the run-out, steer a little left
--     and right with the move keys or stick) and hands it back at the bottom; jump to get off;
--   - the frozen pond: on its ice you slide, keeping your speed and turning slowly;
--   - each campfire's light flickers;
--   - their E prompts hide while you drive (E gets you out of the car).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local MeadowLand = require(Shared:WaitForChild("MeadowLand")) :: any
local Catalog = require(Shared:WaitForChild("Models"):WaitForChild("Catalog")) :: any

local FunSpots = {}

local player = Players.LocalPlayer
local HILL = MeadowLand.HILL
local SEASON = Catalog.SEASON

-- The ride's feel (studs, seconds): gravity along the slope, the snow's drag, the run-out's brake.
FunSpots.GRAVITY = 80
FunSpots.GLIDE = 0.025 -- friction on the packed run
FunSpots.BRAKE = 0.34 -- and in the run-out's soft snow
FunSpots.AIR = 0.004 -- drag, by speed squared
FunSpots.TOP_SPEED = 38
FunSpots.PUSH = 7 -- the push off at the top
FunSpots.STEER = 7 -- studs a second sideways, at most
FunSpots.LANE = 7 -- and at most this far off the middle

local terrainRay = RaycastParams.new()
terrainRay.FilterType = Enum.RaycastFilterType.Include
terrainRay.FilterDescendantsInstances = { workspace.Terrain }
terrainRay.IgnoreWater = true

-- The ground under (x, z) (world y): the Terrain where it's in, else MeadowLand's own shape.
local function ground(x: number, z: number): number
	local hit = workspace:Raycast(Vector3.new(x, MeadowLand.MEADOW_TOP + 40, z), Vector3.new(0, -60, 0), terrainRay)
	if hit then
		return hit.Position.Y
	end
	return MeadowLand.MEADOW_TOP + MeadowLand.groundTop(x, z, SEASON)
end

-- One ride, from the top of hill spot i on the sled whose seat is st, till the bottom.
local riding = false
local function ride(st: BasePart, i: number, humanoid: Humanoid)
	local s = MeadowLand.SPOTS[i]
	if riding or not s then
		return
	end
	riding = true
	local fx, fz = s.fx, s.fz
	local rx, rz = -fz, fx -- (b's way: the run's right as you go down it)
	local a, b, speed = -4, 0, FunSpots.PUSH
	local started = os.clock()
	local SEAT_UP = 0.8 -- the seat over the snow (server/FunSpots' sled)
	local conn: RBXScriptConnection
	local function stop()
		if not riding then
			return
		end
		riding = false
		conn:Disconnect()
		local remote = ReplicatedStorage:FindFirstChild("Cartopia")
		local done = remote and remote:FindFirstChild("SledDone")
		if done and done:IsA("RemoteEvent") then
			done:FireServer()
		end
		if humanoid.SeatPart == st then
			humanoid.Sit = false
			humanoid:ChangeState(Enum.HumanoidStateType.GettingUp)
		end
	end
	conn = RunService.Heartbeat:Connect(function(dt: number)
		dt = math.min(dt, 0.05)
		if humanoid.SeatPart ~= st or not st.Parent or humanoid.Health <= 0 then
			stop()
			return
		end
		local function at(aa: number, bb: number): (number, number)
			return s.x + fx * aa + rx * bb, s.z + fz * aa + rz * bb
		end
		local x1, z1 = at(a + 1.5, b)
		local x0, z0 = at(a - 1.5, b)
		local slope = (ground(x1, z1) - ground(x0, z0)) / 3
		local friction = if a > HILL.SLOPE + 4 then FunSpots.BRAKE else FunSpots.GLIDE
		local acc = -FunSpots.GRAVITY * slope / math.sqrt(1 + slope * slope) - friction * FunSpots.GRAVITY - FunSpots.AIR * speed * speed
		speed = math.clamp(speed + acc * dt, 0, FunSpots.TOP_SPEED)
		-- Steering: the move input's share across the run.
		local move = humanoid.MoveDirection
		local side = move.X * rx + move.Z * rz
		local vb = side * FunSpots.STEER * math.clamp(speed / 10, 0.3, 1)
		b = math.clamp(b + vb * dt, -FunSpots.LANE, FunSpots.LANE)
		a += speed * dt
		local x, z = at(a, b)
		local y = ground(x, z) + SEAT_UP
		local fwd = Vector3.new(fx, slope, fz).Unit
		local turn = CFrame.Angles(0, -vb * 0.035, 0)
		local pos = Vector3.new(x, y, z)
		st.CFrame = CFrame.lookAt(pos, pos + (turn:VectorToWorldSpace(fwd)))
		st.AssemblyLinearVelocity = fwd * speed + Vector3.new(rx, 0, rz) * vb
		st.AssemblyAngularVelocity = Vector3.zero
		local over = a > HILL.RUN - 8 or (a > HILL.SLOPE and speed < 0.6) or os.clock() - started > 30
		if over then
			stop()
		end
	end)
end

-- Sliding on a pond's ice.
local slide: Vector3? = nil
local function onIce(root: BasePart, humanoid: Humanoid): boolean
	local floor = humanoid.FloorMaterial
	if (floor ~= Enum.Material.Ice and floor ~= Enum.Material.Glacier) or humanoid.SeatPart then
		return false
	end
	local p = root.Position
	for _, s in MeadowLand.spotsNear(p.X, p.Z) do
		if s.kind == "pond" then
			local dx, dz = p.X - s.x, p.Z - s.z
			if dx * dx + dz * dz < (MeadowLand.POND_R + 1) ^ 2 then
				return true
			end
		end
	end
	return false
end

local function glide(dt: number)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not (humanoid and root) or player:GetAttribute("Driving") == true or not onIce(root, humanoid) then
		slide = nil
		return
	end
	local v = root.AssemblyLinearVelocity
	local cur = slide or Vector3.new(v.X, 0, v.Z)
	local want = humanoid.MoveDirection * humanoid.WalkSpeed * 1.15
	-- Slow to answer the keys (the ice won't grip), slower still to stop.
	local k = if want.Magnitude > 0.1 then 1.1 else 0.3
	cur += (want - cur) * math.min(1, k * dt)
	slide = cur
	root.AssemblyLinearVelocity = Vector3.new(cur.X, v.Y, cur.Z)
end

-- Campfire lights flickering (only the ones near the camera).
local fires: { BasePart } = {}
local function flicker()
	local cam = workspace.CurrentCamera
	if not cam then
		return
	end
	local t = os.clock()
	local focus = cam.Focus.Position
	for _, f in fires do
		local light = f:FindFirstChild("FireLight")
		if light and light:IsA("PointLight") and (f.Position - focus).Magnitude < 160 then
			local salt = f.Position.X * 0.13
			local n = math.noise(t * 3.1, salt) * 0.6 + math.noise(t * 7.3, salt + 9) * 0.4
			light.Brightness = 1.6 + n * 0.55
			light.Range = 20 + n * 1.5
		end
	end
end

local started = false
function FunSpots.start()
	if started then
		return
	end
	started = true
	-- The fires as they stream in and out.
	local function addFire(f: Instance)
		if f:IsA("BasePart") then
			table.insert(fires, f)
		end
	end
	for _, f in CollectionService:GetTagged("FunFire") do
		addFire(f)
	end
	CollectionService:GetInstanceAddedSignal("FunFire"):Connect(addFire)
	CollectionService:GetInstanceRemovedSignal("FunFire"):Connect(function(f)
		local k = table.find(fires, f :: any)
		if k then
			table.remove(fires, k)
		end
	end)
	-- Prompts hidden while driving.
	local function showPrompt(p: Instance)
		if p:IsA("ProximityPrompt") then
			p.Enabled = player:GetAttribute("Driving") ~= true
		end
	end
	for _, p in CollectionService:GetTagged("FunPrompt") do
		showPrompt(p)
	end
	CollectionService:GetInstanceAddedSignal("FunPrompt"):Connect(showPrompt)
	player:GetAttributeChangedSignal("Driving"):Connect(function()
		for _, p in CollectionService:GetTagged("FunPrompt") do
			showPrompt(p)
		end
	end)
	-- Rides start when the server sits us on a sled.
	local function watch(character: Model)
		local humanoid = character:WaitForChild("Humanoid", 10)
		if not (humanoid and humanoid:IsA("Humanoid")) then
			return
		end
		local h: Humanoid = humanoid
		h.Seated:Connect(function(active: boolean, seatPart: BasePart?)
			if active and seatPart then
				local i = seatPart:GetAttribute("Sled")
				if typeof(i) == "number" then
					ride(seatPart, i, h)
				end
			end
		end)
	end
	if player.Character then
		task.spawn(watch, player.Character)
	end
	player.CharacterAdded:Connect(watch)
	local acc = 0
	RunService.Heartbeat:Connect(function(dt: number)
		glide(dt)
		acc += dt
		if acc > 0.06 then
			acc = 0
			flicker()
		end
	end)
end

return FunSpots
