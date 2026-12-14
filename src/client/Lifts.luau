--!strict
-- The lifts in the tall towers' lobbies (Meridian City and Downtown Highvale): press E at a lift's
-- call panel and pick a floor (Panels/Lift); the screen dips to black, the floor is built (shared/
-- Floors) inside the tower at its real height, and you step out of the lift there, looking out over
-- the city. The lift on every floor goes on to any other, the roof or back down to the lobby.
--
-- Only the floor you're on is ever built, on your own screen: while you're up there, the tower's own
-- body around it lets you through and casts no shadow on it (it isn't drawn from inside anyway, so
-- the floor's glass looks straight out), and anything standing on the roof where the roof terrace
-- goes is hidden. All of it comes back the moment you leave the floor, by lift or any other way.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Metro = require(Shared:WaitForChild("Metro")) :: any
local Downtown = require(Shared:WaitForChild("Downtown")) :: any
local Landscape = require(Shared:WaitForChild("Landscape")) :: any
local Floors = require(Shared:WaitForChild("Floors")) :: any
local Interiors = require(Shared:WaitForChild("Interiors")) :: any

local Lifts = {}

type Tower = { unit: any, yaw: number, base: number, top: number, segs: { { number } }, floors: { any }? }
type Here = { tower: Tower, index: number, model: Model?, frame: CFrame?, hidden: { [BasePart]: { any } } }

local me = Players.LocalPlayer
local here: Here? = nil
local busy = false

local function root(): BasePart?
	local c = me.Character
	local r = c and c:FindFirstChild("HumanoidRootPart")
	return if r and r:IsA("BasePart") then r else nil
end

local function floorsOf(t: Tower): { any }
	if not t.floors then
		t.floors = Floors.plan(t, t.unit.seed)
	end
	return t.floors :: { any }
end

-- A black screen to ride the lift behind.
local fade: Frame? = nil
local function dip(to: number, time: number)
	if not fade then
		local gui = Instance.new("ScreenGui")
		gui.Name = "LiftFade"
		gui.IgnoreGuiInset = true
		gui.ResetOnSpawn = false
		gui.DisplayOrder = 50
		local f = Instance.new("Frame")
		f.BackgroundColor3 = Color3.new(0, 0, 0)
		f.BackgroundTransparency = 1
		f.BorderSizePixel = 0
		f.Size = UDim2.fromScale(1, 1)
		f.Parent = gui
		gui.Parent = me:WaitForChild("PlayerGui")
		fade = f
	end
	local tween = TweenService:Create(fade :: Frame, TweenInfo.new(time, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), { BackgroundTransparency = to })
	tween:Play()
	tween.Completed:Wait()
end

-- Put back what this floor hid or let through, and take the floor away.
local function leave()
	local h = here
	if not h then
		return
	end
	here = nil
	for part, was in h.hidden do
		if part.Parent then
			part.CanCollide = was[1]
			part.CastShadow = was[2]
			part.LocalTransparencyModifier = was[3]
		end
	end
	if h.model then
		h.model:Destroy()
	end
end

local pick: (Tower, string) -> ()

local function prompt(part: BasePart, t: Tower, label: string)
	local p = Instance.new("ProximityPrompt")
	p.ActionText = "Ride"
	p.ObjectText = "Lift"
	p.KeyboardKeyCode = Enum.KeyCode.E
	p.HoldDuration = 0
	p.MaxActivationDistance = 9
	p.RequiresLineOfSight = false
	p.Triggered:Connect(function()
		pick(t, label)
	end)
	p.Parent = part
end

-- Ride to the tower's floor index (0: the lobby).
local function go(t: Tower, index: number)
	if busy then
		return
	end
	local r = root()
	if not r then
		return
	end
	busy = true
	pcall(function()
		local Sfx = require(script.Parent:WaitForChild("Sounds"):WaitForChild("Sfx")) :: any
		Sfx.click()
	end)
	dip(0, 0.35)
	leave()
	-- (Built in a pcall: if anything goes wrong the screen still comes back and the lift still
	-- works, rather than staying black.)
	local ok, err = pcall(function()
		local target: CFrame
		if index == 0 then
			-- Out of the lobby's lifts, facing the street door.
			local u = t.unit
			local frame = CFrame.new(u.x, u.y, u.z) * CFrame.Angles(0, u.yaw, 0)
			target = frame * CFrame.new(0, 3, Interiors.DEPTH - 5)
		else
			local f = floorsOf(t)[index]
			local frame = CFrame.new(f.x, f.y, f.z) * CFrame.Angles(0, f.yaw, 0)
			local folder = workspace:FindFirstChild("TowerFloor") or Instance.new("Folder")
			folder.Name = "TowerFloor"
			folder.Parent = workspace
			local make = (require(script.Parent:WaitForChild("Interiors")) :: any).make
			local m = Instance.new("Model")
			m.Name = `{f.kind} {f.label}`
			local calls: { BasePart } = {}
			for _, piece in Floors.room(f) do
				local part = make(piece, frame)
				if piece.n == "LiftCall" then
					table.insert(calls, part)
				end
				part.Parent = m
			end
			-- What's in the floor's way: the tower's body lets you through and casts no shadow on it;
			-- on the roof, whatever stands where the terrace goes is hidden.
			local hidden: { [BasePart]: { any } } = {}
			local params = OverlapParams.new()
			params.FilterType = Enum.RaycastFilterType.Exclude
			params.FilterDescendantsInstances = { m, me.Character :: any }
			local roof = f.kind == "roof"
			local size = if roof then Vector3.new(f.W, 13, f.D) else Vector3.new(f.W, Floors.H, f.D)
			local centre = frame * CFrame.new(0, if roof then 7 else Floors.H / 2, 0)
			for _, part in workspace:GetPartBoundsInBox(centre, size, params) do
				if part:IsA("Terrain") or not part.Anchored then
					continue
				end
				local big = math.max(part.Size.X, part.Size.Y, part.Size.Z) > 24
				if roof and part.Size.Y < 400 then
					hidden[part] = { part.CanCollide, part.CastShadow, part.LocalTransparencyModifier }
					part.CanCollide = false
					part.LocalTransparencyModifier = 1
				elseif big then
					hidden[part] = { part.CanCollide, part.CastShadow, part.LocalTransparencyModifier }
					part.CanCollide = false
					part.CastShadow = false
				end
			end
			m.Parent = folder
			here = { tower = t, index = index, model = m, frame = frame, hidden = hidden }
			for _, c in calls do
				prompt(c, t, f.label)
			end
			-- Out of the lift, facing into the floor.
			target = frame * CFrame.new(Floors.SPAWN[1], 3, Floors.SPAWN[2]) * CFrame.Angles(0, math.pi, 0)
		end
		r.AssemblyLinearVelocity = Vector3.zero
		r.CFrame = target
	end)
	if not ok then
		warn("Lifts:", err)
	end
	task.wait(0.15)
	-- The lift's ding at your floor (client/PlaceSounds), or the game's chime if that can't play.
	pcall(function()
		local PlaceSounds = require(script.Parent:WaitForChild("PlaceSounds")) :: any
		if not PlaceSounds.ding() then
			local Sfx = require(script.Parent:WaitForChild("Sounds"):WaitForChild("Sfx")) :: any
			Sfx.notify()
		end
	end)
	dip(1, 0.45)
	busy = false
end

pick = function(t: Tower, label: string)
	if busy then
		return
	end
	local Hud = require(script.Parent:WaitForChild("Hud")) :: any
	if not Hud.open then
		return
	end
	local list = {}
	for _, f in floorsOf(t) do
		table.insert(list, { label = f.label, name = f.name, kind = f.kind })
	end
	Hud.open("lift", {
		floors = list,
		here = label,
		pick = function(index: number)
			task.spawn(go, t, index)
		end,
	})
end

-- Whether you're up a tower (on a floor or the roof), not in its lobby or out in the street.
function Lifts.up(): boolean
	return here ~= nil
end

function Lifts.start()
	task.spawn(function()
		-- Only in the shared world (server/World sets its Reach).
		local world = workspace:WaitForChild("World", math.huge)
		while type(world:GetAttribute("Reach")) ~= "number" do
			task.wait(1)
		end
		local towers: { [number]: Tower } = {}
		for _, t in Metro.lobbies() do
			towers[t.unit.seed] = t
		end
		for _, t in Downtown.lobbies(Landscape) do
			towers[t.unit.seed] = t
		end
		-- The lobbies' call panels, as client/Interiors furnishes each lobby.
		local shops = workspace:WaitForChild("ShopInsides", math.huge)
		local function hook(m: Instance)
			if m.Name ~= "lobby" then
				return
			end
			local t = towers[m:GetAttribute("Seed") :: any]
			if not t then
				return
			end
			for _, part in m:GetChildren() do
				if part.Name == "CallPanel" and part:IsA("BasePart") then
					prompt(part, t, "G")
				end
			end
		end
		shops.ChildAdded:Connect(hook)
		for _, m in shops:GetChildren() do
			hook(m)
		end
		-- Off the floor some other way (respawned, teleported, fell): put the tower back.
		local wait = 0
		RunService.Heartbeat:Connect(function(dt)
			wait -= dt
			if wait > 0 or busy then
				return
			end
			wait = 0.5
			local h = here
			if not h or not h.frame then
				return
			end
			local r = root()
			local f = floorsOf(h.tower)[h.index]
			local p = if r then (h.frame :: CFrame):PointToObjectSpace(r.Position) else nil
			if not p or math.abs(p.X) > f.W / 2 + 8 or math.abs(p.Z) > f.D / 2 + 8 or p.Y < -12 or p.Y > 30 then
				leave()
			end
		end)
	end)
end

return Lifts
