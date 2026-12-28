--!strict
-- Where players find homes (shared/HomeTowers): over the street door of every home tower's lobby a
-- floating "🏠 HOMES" sign, and inside, the lobby's front desk is the HOMES desk: a lit sign over
-- it and E (or tap) there opens the HOMES menu (Panels/Homes) to rent or buy a flat upstairs.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local SignText = require(Shared:WaitForChild("SignText")) :: any
local HomeView = require(script.Parent.HomeView)

local HomeDesk = {}

local function open(key: number?)
	local Hud = require(script.Parent:WaitForChild("Hud")) :: any
	if Hud.open then
		-- (This tower's flats and prices: Panels/Homes arg { tower }.)
		Hud.open("homes", if key then { tower = key } else nil)
	end
end

-- The sign over a home tower's street door, seen from down the street.
local function streetSign(parent: Instance, t: any)
	local u = t.tower.unit
	local frame = CFrame.new(u.x, u.y, u.z) * CFrame.Angles(0, u.yaw, 0)
	local anchor = Instance.new("Part")
	anchor.Name = "HomesSign"
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor.Transparency = 1
	anchor.Size = Vector3.new(1, 1, 1)
	anchor.CFrame = frame * CFrame.new(0, 17, -3)
	anchor.Parent = parent
	local gui = Instance.new("BillboardGui")
	gui.Name = "HomesSign"
	gui.Size = UDim2.fromScale(12, 3.2)
	gui.LightInfluence = 0
	gui.MaxDistance = 220
	gui.Parent = anchor
	local label = Instance.new("TextLabel") -- signtext: floats (no board to sit in)
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Font = Enum.Font.LuckiestGuy
	label.TextScaled = true
	label.Text = "🏠 HOMES"
	label.TextColor3 = Color3.fromHex("#80deea")
	label.TextStrokeColor3 = Color3.fromHex("#0d1b2a")
	label.TextStrokeTransparency = 0
	label.Parent = gui
end

-- The desk in a home tower's lobby: its sign and prompt.
local function desk(m: Instance)
	if m.Name ~= "lobby" or m:GetAttribute("HomesDesk") then
		return
	end
	local seed = m:GetAttribute("Seed")
	if type(seed) ~= "number" or not HomeView.tower(seed) then
		return
	end
	local d: BasePart? = nil
	for _, part in m:GetChildren() do
		if part.Name == "Desk" and part:IsA("BasePart") then
			d = part
			break
		end
	end
	if not d then
		return
	end
	local deskPart = d :: BasePart
	m:SetAttribute("HomesDesk", true)
	-- A sign over the desk, facing the door.
	local sign = Instance.new("Part")
	sign.Name = "HomesDeskSign"
	sign.Anchored = true
	sign.CanCollide = false
	sign.CanQuery = false
	sign.Size = Vector3.new(6.4, 1.6, 0.2)
	sign.Color = Color3.fromHex("#1f3358")
	sign.Material = Enum.Material.SmoothPlastic
	sign.CFrame = deskPart.CFrame * CFrame.new(0, deskPart.Size.Y / 2 + 4.2, 0.4)
	sign.Parent = m
	for _, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
		local g = Instance.new("SurfaceGui")
		g.Face = face
		g.LightInfluence = 0
		g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		g.PixelsPerStud = 40
		local l = Instance.new("TextLabel")
		l.BackgroundTransparency = 1
		l.Size = UDim2.fromScale(1, 1)
		l.Font = Enum.Font.LuckiestGuy
		l.TextScaled = true
		l.Text = "🏠 HOMES"
		l.TextColor3 = Color3.fromHex("#80deea")
		SignText.sides(l)
		SignText.mark(l, "LuckiestGuy")
		l.Parent = g
		g.Parent = sign
	end
	local edge = Instance.new("Part")
	edge.Name = "HomesDeskGlow"
	edge.Anchored = true
	edge.CanCollide = false
	edge.CanQuery = false
	edge.Size = Vector3.new(6.8, 0.15, 0.3)
	edge.Color = Color3.fromHex("#80deea")
	edge.Material = Enum.Material.Neon
	edge.CFrame = sign.CFrame * CFrame.new(0, -0.9, 0)
	edge.Parent = m
	local p = Instance.new("ProximityPrompt")
	p.ActionText = "Rent or buy a home"
	p.ObjectText = "HOMES desk"
	p.KeyboardKeyCode = Enum.KeyCode.E
	p.HoldDuration = 0
	p.MaxActivationDistance = 10
	p.RequiresLineOfSight = false
	p.Triggered:Connect(function()
		open(seed)
	end)
	p.Parent = deskPart
end

function HomeDesk.start()
	task.spawn(function()
		local world = workspace:WaitForChild("World", math.huge)
		while type(world:GetAttribute("Reach")) ~= "number" do
			task.wait(1)
		end
		-- (HomeView lists the towers once the world's up.)
		while #HomeView.towers() == 0 do
			task.wait(1)
		end
		local signs = Instance.new("Folder")
		signs.Name = "HomesSigns"
		signs.Parent = workspace
		for _, t in HomeView.towers() do
			streetSign(signs, t)
		end
		local shops = workspace:WaitForChild("ShopInsides", math.huge)
		shops.ChildAdded:Connect(function(m)
			task.defer(desk, m)
		end)
		for _, m in shops:GetChildren() do
			desk(m)
		end
	end)
end

local _ = Shared
return HomeDesk
