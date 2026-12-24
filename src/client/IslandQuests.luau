--!strict
-- Mango Key's Turtle Night (shared/IslandQuests, shared/SideQuests "turtles"): once you reach a
-- hatching nest after dark, its babies scramble out and follow you down the sand, single file in
-- your footsteps; when you wade in they swim off into the shallows. Drawn on your own screen only.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")

local IslandQuests = {}

local BABIES = 5
local GAP = 1.5 -- studs between babies in the line
local BEHIND = 3 -- the first one's distance behind you
local SPEED = 12 -- how fast a baby scurries (studs a second; quicker to catch up)
local NEAR = 260 -- drawn only this close to the nest

function IslandQuests.start()
	local player = Players.LocalPlayer
	local Quests = require(Shared:WaitForChild("SideQuests")) :: any
	local QuestProps = require(Shared:WaitForChild("QuestProps")) :: any
	local IQ = require(Shared:WaitForChild("IslandQuests")) :: any
	local Farmland = require(script.Parent.Farmland) :: any
	local T = IQ.turtles()

	type Baby = { model: Model, pos: Vector3, yaw: number, phase: number }
	local babies: { Baby } = {}
	local swimming: { { b: Baby, t: number, dir: Vector3 } } = {}
	local trail: { Vector3 } = {}
	local nest = 0 -- the nest whose babies follow you now (0: none)
	local folder = Instance.new("Folder")
	folder.Name = "Hatchlings"
	folder.Parent = workspace
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude

	local function ground(x: number, z: number, y: number): number
		params.FilterDescendantsInstances = { folder, player.Character :: any }
		local hit = workspace:Raycast(Vector3.new(x, y + 6, z), Vector3.new(0, -14, 0), params)
		return if hit then hit.Position.Y else y
	end

	local function make(i: number, at: Vector3): Baby
		local pieces = {}
		QuestProps.hatchling(pieces, 0, 0, 0, 0)
		local m = Instance.new("Model")
		m.Name = `Hatchling{i}`
		for _, p in pieces do
			local part = Farmland.make(p, CFrame.identity) :: BasePart
			part.CanCollide = false
			part.CanQuery = false
			part.CanTouch = false
			part.CastShadow = false
			part.Parent = m
		end
		m.WorldPivot = CFrame.identity
		m.Parent = folder
		return { model = m, pos = at, yaw = 0, phase = i * 1.3 }
	end

	local function clear()
		for _, b in babies do
			b.model:Destroy()
		end
		babies = {}
		trail = {}
	end

	-- Off they go: each heads out to sea from where it is, sinking as it swims.
	local function swimOff()
		local F = (require(Shared:WaitForChild("IslandSpots")) :: any).frame("turtlebeach")
		local dir = Vector3.new(F.s, 0, F.c)
		for _, b in babies do
			table.insert(swimming, { b = b, t = 0, dir = dir })
		end
		babies = {}
		trail = {}
	end

	local function progressStep(): number
		local p = Quests.decode(player:GetAttribute("SideQuests") :: any)
		return p.turtles or 0
	end

	local function refresh()
		local step = progressStep()
		-- Steps 2, 4 and 6: walking nest 1, 2 or 3's babies to the sea.
		local want = if step == 2 or step == 4 or step == 6 then step // 2 else 0
		if want == nest then
			return
		end
		if nest > 0 and #babies > 0 and (want == 0 or want > nest) then
			swimOff()
		else
			clear()
		end
		nest = want
	end
	player:GetAttributeChangedSignal("SideQuests"):Connect(refresh)
	refresh()

	RunService.Heartbeat:Connect(function(dt: number)
		-- The ones swimming away.
		for k = #swimming, 1, -1 do
			local s = swimming[k]
			s.t += dt
			local b = s.b
			b.pos += s.dir * dt * 4
			local y = b.pos.Y - dt * 0.25
			b.pos = Vector3.new(b.pos.X, y, b.pos.Z)
			b.model:PivotTo(CFrame.new(b.pos) * CFrame.Angles(0, b.yaw + math.sin(s.t * 6 + b.phase) * 0.25, 0))
			if s.t > 5 then
				b.model:Destroy()
				table.remove(swimming, k)
			end
		end
		if nest == 0 then
			return
		end
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local n = T.nests[nest]
		if not root or (root.Position - Vector3.new(n.x, n.y, n.z)).Magnitude > NEAR then
			if #babies > 0 then
				clear()
			end
			return
		end
		if #babies == 0 then
			for i = 1, BABIES do
				table.insert(babies, make(i, Vector3.new(n.x + (i - 3) * 0.6, n.y, n.z)))
			end
		end
		-- Your footsteps: a point each time you've gone a stud.
		local feet = root.Position - Vector3.new(0, 2.6, 0)
		if #trail == 0 or (trail[#trail] - feet).Magnitude > 1 then
			table.insert(trail, feet)
			if #trail > 80 then
				table.remove(trail, 1)
			end
		end
		-- Each one heads for the spot in your footsteps its place in the line back.
		for i, b in babies do
			local want = BEHIND + (i - 1) * GAP
			local target = trail[1]
			local acc = 0
			for k = #trail, 2, -1 do
				local d = (trail[k] - trail[k - 1]).Magnitude
				if acc + d >= want then
					target = trail[k - 1]:Lerp(trail[k], 1 - (want - acc) / d)
					break
				end
				acc += d
			end
			local flat = Vector3.new(target.X - b.pos.X, 0, target.Z - b.pos.Z)
			local dist = flat.Magnitude
			b.phase += dt * (if dist > 0.3 then 14 else 3)
			if dist > 0.3 then
				local step = math.min(dist, dt * (SPEED + math.max(0, dist - 4) * 2))
				local dir = flat.Unit
				local x, z = b.pos.X + dir.X * step, b.pos.Z + dir.Z * step
				b.pos = Vector3.new(x, ground(x, z, b.pos.Y), z)
				b.yaw = math.atan2(dir.X, dir.Z)
			end
			-- (A waddle: a little side to side as the flippers go.)
			b.model:PivotTo(CFrame.new(b.pos) * CFrame.Angles(0, b.yaw + math.sin(b.phase) * 0.18, math.sin(b.phase) * 0.06))
		end
	end)
end

return IslandQuests
