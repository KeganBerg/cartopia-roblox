--!strict
-- Buy rings: a glowing ring on the sidewalk outside the street door of each home tower
-- (shared/HomeTowers), under a floating "FLAT ABOVE" sign with the cheapest home's price. Step into
-- it and the HOMES menu opens for the flats in THAT tower (Panels/Homes arg { tower = key }): rent or
-- buy there and your home is upstairs, right above the door you walked in at. Not every business has
-- one: only the home towers' doors. Built only near the camera (phones: nearer).
--
-- Over about one shop in six there's a flat (shared/HomeStreet): its hoop floats at the flat's
-- window over the shop, under a sign with the flat's name and price, and its pad is on the sidewalk
-- by the shop's door. Free in this server: the pad opens the menu on that very flat (arg { flat =
-- id }). Yours, or open to you: the pad takes you up into it (client/HomeStreetView). Someone
-- else's and shut: it says whose.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Homes = require(Shared:WaitForChild("Homes")) :: any
local HomeTowers = require(Shared:WaitForChild("HomeTowers")) :: any
local HomeStreet = require(Shared:WaitForChild("HomeStreet")) :: any
local HomeView = require(script.Parent.HomeView)
local Detail = require(script.Parent.Detail)
local RaceLock = require(script.Parent.RaceLock)

local HomeRings = {}


local R = HomeTowers.RING_R -- the ring's radius (where: HomeTowers.ringAt, kept clear by tools/check/cityfit)
local HOOP_Y = R + 1 -- the hoop's middle above the sidewalk
local SEGS = 28
local NEAR, NEAR_LOW = 360, 220 -- built within this of the camera
local STREET_NEAR, STREET_NEAR_LOW = 200, 130 -- (the flats over shops: many more of them)
local ENTER, LEAVE = R - 0.3, 6 -- step in (studs from the middle, flat) / walk this far off to arm it again
local GOLD = Color3.fromHex("#ffd54f")
local CYAN = Color3.fromHex("#4dd0e1")

type Ring = { key: number, area: string?, at: CFrame, model: Model?, hoop: { BasePart }, armed: boolean, grounded: boolean?, street: any?, hoopAt: CFrame?, sign: { TextLabel }?, said: string? }
local rings: { Ring } = {}
local folder: Folder? = nil

-- Coming out of a flat onto its pad: it doesn't take you straight back up.
function HomeRings.disarm(id: string)
	for _, r in rings do
		if r.street and r.street.id == id then
			r.armed = false
		end
	end
end

-- (For the tests and the emulator: where every ring is.)
function HomeRings.list(): { any }
	return rings
end

local function part(parent: Instance, name: string, size: Vector3, cf: CFrame, colour: Color3, t: number, shape: Enum.PartType?): BasePart
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = Enum.Material.Neon
	p.Color = colour
	p.Transparency = t
	p.Size = size
	if shape then
		p.Shape = shape
	end
	p.CFrame = cf
	p.Parent = parent
	return p
end

local function commas(n: number): string
	local s = tostring(math.floor(n))
	while true do
		local k
		s, k = string.gsub(s, "^(-?%d+)(%d%d%d)", "%1,%2")
		if k == 0 then
			return s
		end
	end
end

local function toast(text: string)
	local Hud = require(script.Parent:WaitForChild("Hud")) :: any
	if Hud.toast then
		Hud.toast(text)
	end
end

local function open(r: Ring)
	local Hud = require(script.Parent:WaitForChild("Hud")) :: any
	if not Hud.open or RaceLock.active() then
		return
	end
	local e = r.street
	if not e then
		Hud.open("homes", { tower = r.key })
		return
	end
	-- Over a shop: in if it's yours (or open to you), else rent or buy this very flat.
	local who = HomeView.resident(e.id)
	if who then
		local HomeStreetView = require(script.Parent:WaitForChild("HomeStreetView")) :: any
		if not HomeStreetView.enter(e) then
			toast(`🔒 {who.name}'s home is locked`)
		end
		return
	end
	Hud.open("homes", { flat = e.id })
end

-- What a street flat's sign says now: its name and price, or whose home it is.
local function streetSign(r: Ring): (string, string)
	local e = r.street
	local who = HomeView.resident(e.id)
	if who then
		if who.userId == Players.LocalPlayer.UserId then
			return "🏠 YOUR HOME", "STEP IN TO GO UP"
		end
		return `🏠 {string.upper(who.name)}`, if HomeView.mayEnter(who) then "STEP IN TO VISIT" else "🔒 LOCKED"
	end
	local rent = Homes.priceOf(e.tier, e.area)
	return `🏠 {Homes.TIERS[e.tier].name}`, `💰 {commas(rent)} / WEEK`
end

-- The pad sits on whatever's under it (a raised plaza, the sidewalk), once the street is there.
local function ground(r: Ring)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local skip: { Instance } = {}
	if folder then
		table.insert(skip, folder)
	end
	for _, pl in Players:GetPlayers() do
		if pl.Character then
			table.insert(skip, pl.Character)
		end
	end
	params.FilterDescendantsInstances = skip
	local p = r.at.Position
	local hit = workspace:Raycast(p + Vector3.new(0, 6, 0), Vector3.new(0, -12, 0), params)
	if hit then
		r.at = r.at - Vector3.new(0, p.Y - hit.Position.Y, 0)
		r.grounded = true
	end
end

local function build(r: Ring)
	if not r.grounded then
		ground(r)
	end
	local m = Instance.new("Model")
	m.Name = "HomeRing"
	local cf = r.at
	-- The pad: a soft glowing disc and a brighter rim, flush on the sidewalk.
	local flat = CFrame.Angles(0, 0, math.pi / 2)
	part(m, "PadGlow", Vector3.new(0.06, R * 2, R * 2), cf * CFrame.new(0, 0.05, 0) * flat, CYAN, 0.55, Enum.PartType.Cylinder)
	local seg = 2 * math.pi * R / SEGS + 0.12
	for i = 0, SEGS - 1 do
		local a = (i + 0.5) / SEGS * 2 * math.pi
		part(m, "PadRim", Vector3.new(seg, 0.12, 0.35), cf * CFrame.Angles(0, a, 0) * CFrame.new(0, 0.1, -R), GOLD, 0.1)
	end
	-- The hoop over it (over a shop: at the flat's window), standing up and turning slowly.
	local hoop = {}
	for i = 0, SEGS - 1 do
		local a = (i + 0.5) / SEGS * 2 * math.pi
		table.insert(hoop, part(m, "Hoop", Vector3.new(seg, 0.38, 0.38), cf, GOLD, 0.05))
		hoop[#hoop]:SetAttribute("A", a)
	end
	r.hoop = hoop
	-- The sign over it.
	local signAt = if r.hoopAt then r.hoopAt * CFrame.new(0, R + 2.4, 0) else cf * CFrame.new(0, HOOP_Y + R + 2.4, 0)
	local anchor = part(m, "SignAnchor", Vector3.new(0.2, 0.2, 0.2), signAt, GOLD, 1)
	local gui = Instance.new("BillboardGui")
	gui.Name = "FlatAbove"
	gui.Size = UDim2.fromScale(9, 3.4)
	gui.LightInfluence = 0
	gui.MaxDistance = 140
	gui.Parent = anchor
	local labels: { TextLabel } = {}
	local function line(text: string, y: number, h: number, colour: Color3, font: Enum.Font)
		local l = Instance.new("TextLabel")
		l.BackgroundTransparency = 1
		l.Position = UDim2.fromScale(0, y)
		l.Size = UDim2.fromScale(1, h)
		l.Font = font
		l.TextScaled = true
		l.Text = text
		l.TextColor3 = colour
		l.TextStrokeColor3 = Color3.fromHex("#0d1b2a")
		l.TextStrokeTransparency = 0
		l.Parent = gui
		table.insert(labels, l)
	end
	if r.street then
		gui.Size = UDim2.fromScale(12, 3.4)
		gui.MaxDistance = 180
		local a, b = streetSign(r)
		r.said = a .. b
		line(a, 0, 0.58, GOLD, Enum.Font.LuckiestGuy)
		line(b, 0.6, 0.4, Color3.new(1, 1, 1), Enum.Font.BuilderSansBold)
		r.sign = labels
	else
		local rent = Homes.priceOf(Homes.ORDER[1], r.area)
		line("🏠 FLAT ABOVE", 0, 0.58, GOLD, Enum.Font.LuckiestGuy)
		line(`💰 {commas(rent)} / WEEK`, 0.6, 0.4, Color3.new(1, 1, 1), Enum.Font.BuilderSansBold)
	end
	-- E (or a tap) works too, for anyone who stops short of stepping in.
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Flat above"
	prompt.ObjectText = if r.street then r.street.shop.name else "Rent or buy"
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 10
	prompt.RequiresLineOfSight = false
	local pad = part(m, "PromptAnchor", Vector3.new(0.2, 0.2, 0.2), cf * CFrame.new(0, 3, 0), GOLD, 1)
	prompt.Parent = pad
	prompt.Triggered:Connect(function()
		open(r)
	end)
	m.Parent = folder
	r.model = m
end

local function spin(r: Ring, t: number)
	local turn = (r.hoopAt or r.at * CFrame.new(0, HOOP_Y, 0)) * CFrame.Angles(0, t * 0.6 + r.key % 7, 0)
	for _, p in r.hoop do
		local a = p:GetAttribute("A") :: number
		p.CFrame = turn * CFrame.Angles(0, 0, a) * CFrame.new(0, R, 0)
	end
end

function HomeRings.start()
	task.spawn(function()
		while #HomeView.towers() == 0 do
			task.wait(1)
		end
		local f = Instance.new("Folder")
		f.Name = "HomeRings"
		f.Parent = workspace
		folder = f
		for _, t in HomeView.towers() do
			local x, y, z, yaw = HomeTowers.ringAt(t)
			table.insert(rings, { key = t.key, area = t.area, at = CFrame.new(x, y, z) * CFrame.Angles(0, yaw, 0), model = nil, hoop = {}, armed = true })
		end
		-- (The flats over shops: the pad by the shop's door, the hoop at the flat's window.)
		for i, e in HomeStreet.list() do
			local yaw = e.f.yaw
			table.insert(rings, {
				key = 100000 + i,
				area = e.area,
				at = CFrame.new(e.door.x, e.door.y, e.door.z) * CFrame.Angles(0, yaw, 0),
				hoopAt = CFrame.new(e.ring.x, e.ring.y, e.ring.z) * CFrame.Angles(0, yaw, 0),
				model = nil,
				hoop = {},
				armed = true,
				street = e,
			})
		end
		local me = Players.LocalPlayer
		local last = 0
		RunService.Heartbeat:Connect(function()
			local now = os.clock()
			local cam = workspace.CurrentCamera
			local eye = if cam then cam.CFrame.Position else Vector3.zero
			local low = Detail.low()
			local char = me.Character
			local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
			local hum = char and char:FindFirstChildOfClass("Humanoid")
			local onFoot = hum ~= nil and hum.SeatPart == nil
			local check = now - last > 0.5
			if check then
				last = now
			end
			for _, r in rings do
				local p = r.at.Position
				local near = if r.street then (if low then STREET_NEAR_LOW else STREET_NEAR) elseif low then NEAR_LOW else NEAR
				if check then
					local d = (p - eye).Magnitude
					if d < near and not r.model then
						build(r)
					elseif d > near + 40 and r.model then
						r.model:Destroy()
						r.model = nil
						r.hoop = {}
					end
				end
				if r.model and check and r.street and r.sign then
					-- (Someone moved in or out: the sign says so.)
					local a, b = streetSign(r)
					if a .. b ~= r.said then
						r.said = a .. b
						r.sign[1].Text = a
						r.sign[2].Text = b
					end
				end
				if r.model then
					spin(r, now)
					if root then
						local off = root.Position - p
						local flat = Vector2.new(off.X, off.Z).Magnitude
						if r.armed and onFoot and flat < ENTER and math.abs(off.Y) < 8 then
							r.armed = false
							open(r)
						elseif not r.armed and flat > LEAVE then
							r.armed = true
						end
					end
				end
			end
		end)
	end)
end

return HomeRings
