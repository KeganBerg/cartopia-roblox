--!strict
-- The old toolbox marked 313 in Mango Key Airfield's hangar (shared/PrisonClue): it opens, and the map
-- in it shows the way to Blackgull Prison. The server keeps that it's been opened (server/Prison "tip"),
-- which puts the old tunnel's circle on the world map. Built only while the player's near the hangar.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Gull = require(Shared:WaitForChild("Blackgull")) :: any
local Island = require(Shared:WaitForChild("Island")) :: any
local Prison = require(Shared:WaitForChild("Prison")) :: any
local PrisonCards = require(script.Parent.Popups.PrisonCards) :: any
local SandKit = require(script.Parent.SandKit) :: any

local Client = {}
local player = Players.LocalPlayer
local NEAR = 260

type Now = { model: Model, lid: { any }, hinge: CFrame, glow: PointLight, want: number, open: number }
local now: Now? = nil

local function lidAt(n: Now, by: number): CFrame
	local Clue = require(Shared:WaitForChild("PrisonClue")) :: any
	return n.hinge * CFrame.Angles(by * Clue.OPEN_BY, 0, 0)
end

-- The map's card: with the way to the world map's own circle until the tunnel's gate is open.
local function showMap()
	local s = Prison.decode(player:GetAttribute("Blackgull") :: string?)
	PrisonCards.map(if s.gate then nil else function()
		-- (The circle comes with the server's word that the box is open.)
		local till = os.clock() + 1.5
		while os.clock() < till and not Prison.decode(player:GetAttribute("Blackgull") :: string?).tip do
			task.wait(0.05)
		end
		local Warp = require(script.Parent.Popups.Warp) :: any
		Warp.map({ region = "main", pick = Prison.QUEST })
	end)
end

function Client.build(parent: Instance)
	local Clue = require(Shared:WaitForChild("PrisonClue")) :: any
	local at = Clue.where()
	local frame = CFrame.new(at.x, at.y, at.z) * CFrame.Angles(0, at.yaw, 0)
	local m = Instance.new("Model")
	m.Name = "OldToolbox"
	m.Parent = parent
	SandKit.parts(Clue.stand(), frame, m)
	SandKit.parts(Clue.box(), frame, m)
	local H = Clue.HINGE
	local hinge = frame * CFrame.new(H.x, H.y, H.z)
	local lid = SandKit.parts(Clue.lid(), hinge, m)
	local mid = frame * CFrame.new(0, Clue.MIDDLE, 0)
	local spot = SandKit.anchor(m, "ToolboxSpot", mid.X, mid.Y, mid.Z)
	local glow = SandKit.glow(spot, "#ffd98a", 9, 0.7)
	SandKit.sparkle(spot, "#ffd98a", 3)
	local n: Now = { model = m, lid = lid, hinge = hinge, glow = glow, want = 0, open = 0 }
	now = n
	local prompt = SandKit.prompt(spot, "Open", "Old Toolbox", 12)
	prompt.Triggered:Connect(function()
		if not SandKit.afoot() then
			return
		end
		if n.want == 0 then
			n.want = 1
			SandKit.sfx("unlock")
		end
		if not Prison.decode(player:GetAttribute("Blackgull") :: string?).tip then
			local folder = ReplicatedStorage:FindFirstChild("Cartopia")
			local remote = folder and folder:FindFirstChild("Prison")
			if remote then
				(remote :: RemoteEvent):FireServer("tip", "")
			end
		end
		prompt.Enabled = false
		task.delay(0.7, function()
			showMap()
			prompt.ActionText = "Read the map"
			prompt.Enabled = true
		end)
	end)
end

function Client.step(dt: number)
	local n = now
	if n and n.open ~= n.want then
		n.open = math.min(n.want, n.open + dt / 0.6)
		-- (Quick, then easing to a stop.)
		SandKit.shift(n.lid, lidAt(n, 1 - (1 - n.open) ^ 3))
	end
end

function Client.start()
	if not Gull.OPEN then
		return
	end
	local A = Island.AIRSTRIP
	local ax, az = Island.frameWorld(Island.AIRSTRIP_FRAME, A.apron.u, A.apron.v)
	local last = -math.huge
	RunService.Heartbeat:Connect(function(dt)
		local t = os.clock()
		if t - last >= 0.5 then
			last = t
			local _, root = SandKit.body()
			local close = root ~= nil and player:GetAttribute("Blackgull") ~= nil and (Vector3.new(root.Position.X - ax, 0, root.Position.Z - az)).Magnitude < NEAR
			if close and not now then
				Client.build(workspace)
			elseif root and not close and now then
				now.model:Destroy()
				now = nil
			end
		end
		Client.step(dt)
	end)
end

return Client
