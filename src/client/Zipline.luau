--!strict
-- The jungle treehouse's zipline on Mango Key (shared/IslandJungle.ZIP): a prompt on the launch
-- platform ("Ride zipline", E), and the ride itself: you hang from a trolley under the cable and run
-- down it to the landing on the beach, easing off at the end, then step onto the landing's deck.
-- The character stays unanchored (moved every frame, so other players see the ride), with
-- PlatformStand on so it doesn't fight the move. (client/PastMast rides another cable with it.)

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Jungle = require(Shared:WaitForChild("IslandJungle")) :: any

local Zipline = {}

local player = Players.LocalPlayer
local SAG = 2.2 -- the cable's sag in its middle (as shared/IslandJungle draws it)
local HANG = 3.4 -- the character's middle under the cable
local SPEED = 62 -- studs a second at full run

local riding = false

-- A point on the cable (t from 0 at the top to 1 at the bottom).
type Cable = { [string]: any } -- as Jungle.ZIP: a, b, dir, land; sag if not SAG
local function cableAt(Z: Cable, t: number): Vector3
	local a = Vector3.new(Z.a.x, Z.a.y, Z.a.z)
	local b = Vector3.new(Z.b.x, Z.b.y, Z.b.z)
	return a:Lerp(b, t) - Vector3.new(0, (Z.sag or SAG) * 4 * t * (1 - t), 0)
end

local function trolley(): Model
	local m = Instance.new("Model")
	m.Name = "ZipTrolley"
	local function part(name: string, size: Vector3, offset: CFrame, hex: string, mat: Enum.Material)
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		p.Color = Color3.fromHex(hex)
		p.Material = mat
		p.CFrame = offset
		p.Parent = m
		return p
	end
	local root = part("Body", Vector3.new(0.7, 0.9, 1.6), CFrame.new(), "#e8604c", Enum.Material.Metal)
	m.PrimaryPart = root
	part("Wheel", Vector3.new(0.3, 0.7, 0.7), CFrame.new(0, 0.35, -0.45) * CFrame.Angles(0, 0, 0), "#3a3d42", Enum.Material.Metal)
	part("Wheel", Vector3.new(0.3, 0.7, 0.7), CFrame.new(0, 0.35, 0.45), "#3a3d42", Enum.Material.Metal)
	part("Strap", Vector3.new(0.2, 1.8, 0.2), CFrame.new(0, -1.3, 0), "#2b2f33", Enum.Material.Fabric)
	part("Handle", Vector3.new(2.2, 0.25, 0.25), CFrame.new(0, -2.2, 0), "#2b2f33", Enum.Material.Metal)
	return m
end

local function ride(cable: Cable?)
	if riding or player:GetAttribute("Driving") == true then
		return
	end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not (character and root and humanoid) or humanoid.Health <= 0 then
		return
	end
	riding = true
	local Z: Cable = cable or Jungle.ZIP
	local length = (cableAt(Z, 1) - cableAt(Z, 0)).Magnitude
	local run = length / SPEED
	local ease = 1.2 -- seconds speeding up at the top and slowing at the bottom
	local total = run + ease
	local dir = Vector3.new(Z.dir[1], 0, Z.dir[2]).Unit
	local t0 = os.clock()
	local m = trolley()
	m.Parent = workspace
	humanoid.PlatformStand = true
	local conn: RBXScriptConnection
	local function finish(landed: boolean)
		conn:Disconnect()
		m:Destroy()
		if humanoid.Parent then
			humanoid.PlatformStand = false
		end
		if landed and root.Parent then
			local L = Z.land
			root.AssemblyLinearVelocity = Vector3.zero
			root.CFrame = CFrame.lookAt(Vector3.new(L.x, L.y + 3, L.z), Vector3.new(L.x, L.y + 3, L.z) + dir)
		end
		riding = false
	end
	conn = RunService.Heartbeat:Connect(function()
		if not root.Parent or humanoid.Health <= 0 then
			finish(false)
			return
		end
		local e = os.clock() - t0
		-- Distance along: speeding up over the first half of `ease`, full run, slowing over the last.
		local s
		local h = ease / 2
		if e < h then
			s = SPEED * e * e / (2 * h)
		elseif e < total - h then
			s = SPEED * h / 2 + SPEED * (e - h)
		else
			local r = math.max(0, total - e)
			s = length - SPEED * r * r / (2 * h)
		end
		local t = math.clamp(s / length, 0, 1)
		local at = cableAt(Z, t)
		local ahead = cableAt(Z, math.min(1, t + 0.01))
		local look = CFrame.lookAt(at, at + Vector3.new(ahead.X - at.X, 0, ahead.Z - at.Z))
		m:PivotTo(look)
		root.AssemblyLinearVelocity = Vector3.zero
		root.CFrame = look * CFrame.new(0, -HANG, 0)
		if e >= total then
			finish(true)
		end
	end)
end
Zipline.ride = ride

function Zipline.riding(): boolean
	return riding
end

function Zipline.start()
	task.spawn(function()
		local Z = Jungle.ZIP
		local folder = Instance.new("Folder")
		folder.Name = "Zipline"
		folder.Parent = workspace
		local a = Instance.new("Part")
		a.Name = "ZipLaunch"
		a.Anchored = true
		a.CanCollide = false
		a.CanQuery = false
		a.CanTouch = false
		a.Transparency = 1
		a.Size = Vector3.new(1, 1, 1)
		a.Position = Vector3.new(Z.launch.x, Z.launch.y + 3, Z.launch.z)
		a.Parent = folder
		local prompt = Instance.new("ProximityPrompt")
		prompt.ActionText = "Ride zipline"
		prompt.ObjectText = "Zipline to the beach"
		prompt.KeyboardKeyCode = Enum.KeyCode.E
		prompt.GamepadKeyCode = Enum.KeyCode.ButtonX
		prompt.HoldDuration = 0
		prompt.MaxActivationDistance = 9
		prompt.RequiresLineOfSight = false
		prompt.Parent = a
		prompt.Triggered:Connect(function()
			ride()
		end)
		local function fit()
			prompt.Enabled = not riding and player:GetAttribute("Driving") ~= true
		end
		player:GetAttributeChangedSignal("Driving"):Connect(fit)
		while true do
			fit()
			task.wait(0.5)
		end
	end)
end

return Zipline
