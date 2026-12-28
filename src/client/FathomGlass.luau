--!strict
-- The Glass Roads on this player's client (shared/FathomGlass has the rules): the current through the
-- crack and the bubbles that show it, the brass fish that swing round with it, carrying a car over
-- the gaps or not, the lift back when it drops, the levers home, and the brass gear at the end.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AuraTextures = require(Shared:WaitForChild("AuraTextures")) :: any
local Fathom = require(Shared:WaitForChild("Fathom")) :: any
local Glass = require(Shared:WaitForChild("FathomGlass")) :: any
local CarDrive = require(script.Parent:WaitForChild("CarDrive")) :: any
local Detail = require(script.Parent:WaitForChild("Detail")) :: any
local FathomClient = require(script.Parent:WaitForChild("Fathom")) :: any
local FathomGears = require(script.Parent:WaitForChild("FathomGears")) :: any
local SandKit = require(script.Parent:WaitForChild("SandKit")) :: any

local FathomGlass = {}
local player = Players.LocalPlayer
local NEAR = 330

type Set = {
	folder: Folder,
	vanes: { { parts: { any }, at: Vector3, turn: number } },
	streams: { ParticleEmitter },
	way: number, -- which way the streams' boxes face
	shown: number, -- how hard they were last set to run
	gear: any,
}
local set: Set? = nil
local missed = 0

local function town(a: number, y: number, b: number): Vector3
	local x, z = Fathom.toWorld(a, b)
	return Vector3.new(x, Fathom.Y + y, z)
end

local function build(): Set
	local f = Instance.new("Folder")
	f.Name = "FathomGlass"
	f.Parent = workspace
	local s: Set = { folder = f, vanes = {}, streams = {}, way = 0, shown = -1, gear = nil }
	for k, q in Glass.CROSS do
		local a, b = Glass.vaneAt(k)
		local at = town(a, Glass.VANE_Y, b)
		table.insert(s.vanes, { parts = SandKit.parts(Glass.vane(), CFrame.new(at), f), at = at, turn = 0 })
		-- (A sheet of bubbles across the crack at each gap, running with the current.)
		local mid = town(Glass.MID, 6, q.b)
		local box = SandKit.anchor(f, "Current", mid.X, mid.Y, mid.Z)
		box.Size = Vector3.new(4, 26, 34)
		local e = Instance.new("ParticleEmitter")
		e.Name = "CurrentBubbles"
		e.Texture = `rbxassetid://{AuraTextures.bubble.id}`
		e.Color = ColorSequence.new(Color3.fromHex("#dff8ff"))
		e.LightEmission = 0.4
		e.LightInfluence = 0.3
		e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(0.2, 1), NumberSequenceKeypoint.new(1, 1.3) })
		e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.15, 0.2), NumberSequenceKeypoint.new(0.8, 0.3), NumberSequenceKeypoint.new(1, 1) })
		e.EmissionDirection = Enum.NormalId.Right
		e.SpreadAngle = Vector2.new(5, 5)
		e.Lifetime = NumberRange.new(1.6, 2.4)
		e.Rate = if Detail.low() then 26 else 60
		e.Parent = box
		table.insert(s.streams, e)
	end
	for k = 2, #Glass.COURTS - 1 do
		local a, b = Glass.lever(k)
		local at = town(a, 4, b)
		SandKit.prompt(SandKit.anchor(f, "LeverSpot", at.X, at.Y, at.Z), "Pull", "Back to the road", 13, 0.4).Triggered:Connect(function()
			FathomClient.lift(Glass.HOME)
		end)
	end
	s.gear = FathomGears.stand(f, "glass", town(Glass.GEAR.a, Glass.GEAR.y, Glass.GEAR.b), Glass.HOME)
	return s
end

local function step(dt: number)
	local s = set
	local c = player.Character
	local root = c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not s or not root then
		return
	end
	local a, b = Fathom.toTown(root.Position.X, root.Position.Z)
	local y = root.Position.Y - Fathom.Y
	if math.abs(a - Glass.MID) > NEAR or b > NEAR or b < -470 - 60 then
		for _, e in s.streams do
			e.Enabled = false
		end
		s.shown = -1
		return
	end
	local t = workspace:GetServerTimeNow()
	local flow = Glass.flow(t)
	-- The bubbles: which way, and how hard, they run.
	local way = if flow >= 0 then 1 else -1
	local hard = math.floor(math.abs(flow) * 10 + 0.5) / 10
	if way ~= s.way then
		s.way = way
		for _, e in s.streams do
			local p = e.Parent :: BasePart
			-- (From the edge it comes from.)
			p.CFrame = CFrame.new(Fathom.X + Glass.MID - way * (Glass.GAP / 2 + 6), p.Position.Y, p.Position.Z) * CFrame.Angles(0, if way > 0 then 0 else math.pi, 0)
		end
	end
	if hard ~= s.shown then
		s.shown = hard
		for _, e in s.streams do
			e.Enabled = hard > 0.05
			e.Speed = NumberRange.new(3 + 23 * hard, 5 + 27 * hard)
		end
	end
	-- The brass fish: nose to where it's going, idling round as it dies away.
	for i, v in s.vanes do
		local want = (if way > 0 then 0 else math.pi) + math.sin(t * 2.1 + i) * (0.06 + 0.5 * (1 - math.abs(flow)))
		v.turn += (want - v.turn) * (1 - math.exp(-3.2 * dt))
		SandKit.shift(v.parts, CFrame.new(v.at) * CFrame.Angles(0, v.turn, 0))
	end
	FathomGears.step(s.gear, t)
	if FathomClient.busy() then
		return
	end
	-- Over a gap: carried, held up, or neither.
	local push, held = Glass.push(a, b, t)
	if push ~= 0 and y > -7 then
		if player:GetAttribute("Driving") == true then
			CarDrive.nudge(push * dt, 0)
		else
			root.CFrame += Vector3.new(push * dt, 0, 0)
		end
		if held then
			local v = root.AssemblyLinearVelocity
			if v.Y < -Glass.SINK then
				root.AssemblyLinearVelocity = Vector3.new(v.X, -Glass.SINK, v.Z)
			end
		end
	end
	local k = Glass.fell(a, y, b)
	if k then
		missed += 1
		SandKit.play("arcade-splash", 0.7, 0.3)
		-- (Told once in a while what they're after, not every time.)
		FathomClient.lift(Glass.back(k), if missed % 3 == 1 then "Wait for the bubbles to run your way, then go" else nil, true)
	end
end

function FathomGlass.start()
	if not Fathom.OPEN then
		return
	end
	local function moved()
		local now = player:GetAttribute("InFathom") == true
		if now and not set then
			set = build()
		elseif not now and set then
			set.folder:Destroy()
			set = nil
		end
	end
	player:GetAttributeChangedSignal("InFathom"):Connect(moved)
	moved()
	RunService.Heartbeat:Connect(step)
end

return FathomGlass
