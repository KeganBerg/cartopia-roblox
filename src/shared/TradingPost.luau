--!strict
-- The Trading Post in the hub (Roblox only; trades are server/Trades, the menu
-- client/Panels/Trade): a walk-up booth where players swap cars. Two teal trade kiosks face each
-- other across a marble stage, two big neon arrows swap between them under a "TRADING POST" arch,
-- and a pedestal in the middle holds a spinning-looking shiny gem over a green button. The button
-- carries a ProximityPrompt (attribute TradingPost) that opens the trade menu.
--
-- It stands in the hub's old Turbo Parts stall slot on the -X side (shared/HubPlaza), facing the
-- fountain, away from the stunt park, Car Soccer, Motor Row, the Meet Lot and the Lucky Roll
-- machine. Built from plain parts, like shared/RollMachine.

local TradingPost = {}

-- Where it stands (world X/Z; the paving's top is passed in).
TradingPost.AT = Vector3.new(-124, 0, -54)

local M = Enum.Material
local TEAL = Color3.fromHex("#16a3a0")
local TEAL_DARK = Color3.fromHex("#0d5f63")
local GOLD = Color3.fromHex("#ffc531")
local GOLD_DARK = Color3.fromHex("#d8901c")
local CREAM = Color3.fromHex("#f6ecd6")
local STONE = Color3.fromHex("#d9ccb2")
local NIGHT = Color3.fromHex("#141b3a")
local WHITE = Color3.new(1, 1, 1)
local ORANGE = Color3.fromHex("#ff8a1f")
local LIME = Color3.fromHex("#5be35b")
local CYAN = Color3.fromHex("#3ee0ff")
local PINK = Color3.fromHex("#ff4fa3")
local INK = Color3.fromHex("#1b2a4a")

local function part(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, opts: { [string]: any }?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanTouch = false
	p.CastShadow = false
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = M.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if opts then
		for k, v in opts do
			(p :: any)[k] = v
		end
	end
	p.Parent = parent
	return p
end

local function cyl(parent: Instance, name: string, d: number, len: number, cf: CFrame, color: Color3, opts: { [string]: any }?): Part
	local p = part(parent, name, Vector3.new(len, d, d), cf, color, opts)
	p.Shape = Enum.PartType.Cylinder
	return p
end

local function ball(parent: Instance, name: string, d: number, cf: CFrame, color: Color3, opts: { [string]: any }?): Part
	local p = part(parent, name, Vector3.new(d, d, d), cf, color, opts)
	p.Shape = Enum.PartType.Ball
	return p
end

local UP = CFrame.Angles(0, 0, math.pi / 2) -- a cylinder standing up

-- Words on a board's SurfaceGui. The board is turned round so its Back face (+Z) shows them.
local function sign(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, canvas: Vector2, lines: { { text: string, y: number, h: number, color: Color3 } })
	local board = part(parent, name, size, cf * CFrame.Angles(0, math.pi, 0), color)
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Back
	gui.CanvasSize = canvas
	gui.LightInfluence = 0
	gui.Parent = board
	for _, l in lines do
		local t = Instance.new("TextLabel")
		t.Size = UDim2.fromScale(0.94, l.h)
		t.Position = UDim2.fromScale(0.03, l.y)
		t.BackgroundTransparency = 1
		t.Text = l.text
		t.TextScaled = true
		t.Font = Enum.Font.LuckiestGuy
		t.TextColor3 = l.color
		t.TextStrokeColor3 = INK
		t.TextStrokeTransparency = 0
		local SignText = require(script.Parent:WaitForChild("SignText")) :: any
		SignText.mark(t, "LuckiestGuy")
		t.Parent = gui
	end
	return board
end

-- A trade kiosk: a teal counter with a gold top and a screen showing a car card. `cf` is its foot, its front (-Z) toward the stage's middle line.
local function kiosk(m: Instance, cf: CFrame, accent: Color3, label: string)
	part(m, "Kiosk", Vector3.new(7, 4.6, 4), cf * CFrame.new(0, 2.3, 0), TEAL, { CastShadow = true })
	part(m, "KioskTop", Vector3.new(7.6, 0.5, 4.6), cf * CFrame.new(0, 4.85, 0), GOLD, { Material = M.Metal })
	part(m, "KioskBand", Vector3.new(7.1, 0.8, 4.1), cf * CFrame.new(0, 0.6, 0), TEAL_DARK)
	part(m, "KioskStripe", Vector3.new(7.1, 0.35, 0.2), cf * CFrame.new(0, 3.4, -2.05), accent, { Material = M.Neon, CanCollide = false })
	-- The screen on a post at the back, angled toward the trader.
	part(m, "ScreenPost", Vector3.new(0.7, 4, 0.7), cf * CFrame.new(0, 7, 1.4), GOLD_DARK, { Material = M.Metal })
	local screenCf = cf * CFrame.new(0, 10, 1.2) * CFrame.Angles(math.rad(-12), 0, 0)
	part(m, "ScreenFrame", Vector3.new(7, 4.6, 0.5), screenCf * CFrame.new(0, 0, 0.3), GOLD, { Material = M.Metal })
	sign(m, "Screen", Vector3.new(6.4, 4, 0.3), screenCf, NIGHT, Vector2.new(160, 100), {
		{ text = "🏎️", y = 0.04, h = 0.56, color = accent },
		{ text = label, y = 0.62, h = 0.32, color = WHITE },
	})
	-- A stool in front for the trader.
	cyl(m, "Stool", 2.4, 0.5, cf * CFrame.new(0, 2.6, -3.8) * UP, accent)
	cyl(m, "StoolLeg", 0.5, 2.4, cf * CFrame.new(0, 1.2, -3.8) * UP, GOLD_DARK, { Material = M.Metal })
end

-- A big flat neon arrow lying in an arc from one kiosk to the other: a row of short bars bending
-- over the stage, with a wedge head. `side` 1 runs right over the front, -1 left over the back.
local function arrow(m: Instance, cf: CFrame, side: number, color: Color3)
	local n = 7
	local last: Vector3? = nil
	local lastDir: Vector3? = nil
	for i = 0, n do
		local t = i / n
		local x = (-6 + 12 * t) * side
		local y = 16 + math.sin(t * math.pi) * 2.6
		local z = -side * (1.2 + math.sin(t * math.pi) * 1.6)
		local at = (cf * CFrame.new(x, y, z)).Position
		if last then
			local mid = (last + at) / 2
			part(m, "Arrow", Vector3.new(0.9, 0.9, (at - last).Magnitude + 0.4), CFrame.lookAt(mid, at), color, { Material = M.Neon, CanCollide = false, CanQuery = false })
			lastDir = (at - last).Unit
		end
		last = at
	end
	if last and lastDir then
		local head = part(m, "ArrowHead", Vector3.new(0.9, 2.6, 2.6), CFrame.lookAt(last, last + lastDir) * CFrame.Angles(0, math.pi / 2, 0) * CFrame.Angles(math.rad(45), 0, 0), color, { Material = M.Neon, CanCollide = false, CanQuery = false })
		head.Shape = Enum.PartType.Wedge
		head.Size = Vector3.new(0.9, 2.6, 2.6)
	end
end

-- Builds the booth in `parent`, standing on `top` (the paving's top).
function TradingPost.build(parent: Instance, top: number): Model
	local m = Instance.new("Model")
	m.Name = "TradingPost"
	m.Parent = parent
	local at = Vector3.new(TradingPost.AT.X, top, TradingPost.AT.Z)
	-- Facing the fountain at the middle of the hub: local -Z is the front.
	local cf = CFrame.lookAt(at, Vector3.new(0, top, 0))

	-- The stage: stone with a gold edge, a marble top and a teal walkway down the middle.
	part(m, "Stage", Vector3.new(32, 0.8, 22), cf * CFrame.new(0, 0.4, 0), STONE, { Material = M.Pavement })
	part(m, "StageTrim", Vector3.new(32.6, 0.5, 22.6), cf * CFrame.new(0, 0.25, 0), GOLD_DARK, { Material = M.Metal })
	part(m, "Stage2", Vector3.new(28, 0.4, 18), cf * CFrame.new(0, 1, 0), CREAM, { Material = M.Marble })
	part(m, "Walk", Vector3.new(6, 0.2, 18), cf * CFrame.new(0, 1.3, 0), TEAL, { Material = M.SmoothPlastic })
	-- Steps up from the hub's side.
	part(m, "Step", Vector3.new(10, 0.5, 2), cf * CFrame.new(0, 0.25, -12), STONE, { Material = M.Pavement })

	-- The two kiosks, facing each other across the walkway.
	local foot = 1.2
	kiosk(m, cf * CFrame.new(-10, foot, 1) * CFrame.Angles(0, math.rad(-90), 0), ORANGE, "YOUR CAR")
	kiosk(m, cf * CFrame.new(10, foot, 1) * CFrame.Angles(0, math.rad(90), 0), CYAN, "THEIR CAR")

	-- The swap arrows over the middle.
	local mid = cf * CFrame.new(0, foot, 1)
	arrow(m, mid, 1, LIME)
	arrow(m, mid, -1, ORANGE)

	-- The arch at the back with the big sign, ringed with bulbs.
	for _, x in { -13, 13 } do
		part(m, "Pillar", Vector3.new(2.2, 26, 2.2), cf * CFrame.new(x, foot + 13, 8), TEAL_DARK, { Material = M.SmoothPlastic, CastShadow = true })
		part(m, "PillarCap", Vector3.new(3, 1, 3), cf * CFrame.new(x, foot + 26.4, 8), GOLD, { Material = M.Metal })
		part(m, "PillarFoot", Vector3.new(3, 1.6, 3), cf * CFrame.new(x, foot + 0.8, 8), GOLD_DARK, { Material = M.Metal })
		ball(m, "PillarBall", 2.4, cf * CFrame.new(x, foot + 28, 8), GOLD, { Material = M.Metal })
	end
	local signAt = cf * CFrame.new(0, foot + 23.5, 8)
	part(m, "SignFrame", Vector3.new(25, 7.4, 0.6), signAt * CFrame.new(0, 0, 0.5), GOLD, { Material = M.Metal, CastShadow = true })
	sign(m, "Sign", Vector3.new(24, 6.4, 0.6), signAt, TEAL_DARK, Vector2.new(480, 128), {
		{ text = "🤝 TRADING POST 🤝", y = 0.06, h = 0.6, color = GOLD },
		{ text = "Swap cars with players here!", y = 0.66, h = 0.3, color = WHITE },
	})
	for i = 0, 17 do
		local x = -11.8 + i * (23.6 / 17)
		for _, y in { -3.5, 3.5 } do
			ball(m, "Bulb", 0.7, signAt * CFrame.new(x, y, -0.4), if (i + (if y > 0 then 1 else 0)) % 2 == 0 then Color3.fromHex("#ffd98a") else CYAN, { Material = M.Neon, CanCollide = false, CanQuery = false })
		end
	end
	-- A back wall under the sign, with a board of the rules.
	part(m, "Wall", Vector3.new(24, 14, 1), cf * CFrame.new(0, foot + 7, 8.6), TEAL, { Material = M.SmoothPlastic, CastShadow = true })
	part(m, "WallTrim", Vector3.new(24.4, 0.8, 1.4), cf * CFrame.new(0, foot + 14.2, 8.6), GOLD, { Material = M.Metal })
	sign(m, "Rules", Vector3.new(11, 8, 0.3), cf * CFrame.new(0, foot + 9.4, 8), NIGHT, Vector2.new(240, 176), {
		{ text = "HOW TO TRADE", y = 0.04, h = 0.18, color = GOLD },
		{ text = "1. Pick a player", y = 0.28, h = 0.14, color = WHITE },
		{ text = "2. Both add cars", y = 0.46, h = 0.14, color = WHITE },
		{ text = "3. Ready, then Confirm", y = 0.64, h = 0.14, color = WHITE },
		{ text = "Shinies welcome! ✨", y = 0.82, h = 0.14, color = CYAN },
	})

	-- The back looks out along the road into the square: the booth's name on the wall and on the
	-- big sign's outer face, so it isn't a bare wall to anyone walking or driving in.
	-- (sign() turns its board round, so turning cf round first shows the words outward.)
	local OUT = CFrame.Angles(0, math.pi, 0)
	part(m, "BackFrame", Vector3.new(17, 9, 0.3), cf * CFrame.new(0, foot + 7, 9.25), GOLD, { Material = M.Metal })
	sign(m, "BackBoard", Vector3.new(16, 8, 0.3), cf * CFrame.new(0, foot + 7, 9.45) * OUT, TEAL_DARK, Vector2.new(320, 160), {
		{ text = "🤝 TRADING POST", y = 0.14, h = 0.4, color = GOLD },
		{ text = "Swap cars with players", y = 0.6, h = 0.24, color = WHITE },
	})
	sign(m, "BackSign", Vector3.new(24, 6.4, 0.3), signAt * CFrame.new(0, 0, 0.95) * OUT, TEAL_DARK, Vector2.new(480, 128), {
		{ text = "🤝 TRADING POST 🤝", y = 0.14, h = 0.72, color = GOLD },
	})

	-- The pedestal in the middle with the green button (it carries the prompt) and a shiny gem.
	local ped = cf * CFrame.new(0, foot, -6.5)
	cyl(m, "Pedestal", 4.4, 3.6, ped * CFrame.new(0, 1.8, 0) * UP, TEAL_DARK, { CastShadow = true })
	cyl(m, "PedestalRim", 5, 0.5, ped * CFrame.new(0, 3.7, 0) * UP, GOLD, { Material = M.Metal })
	cyl(m, "ButtonRing", 3.4, 0.4, ped * CFrame.new(0, 4.1, 0) * UP, GOLD_DARK, { Material = M.Metal })
	local button = cyl(m, "TradeButton", 2.6, 0.8, ped * CFrame.new(0, 4.5, 0) * UP, LIME, { Material = M.Neon })
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "TradingPostPrompt"
	prompt.ActionText = "Trade cars"
	prompt.ObjectText = "Trading Post"
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 18
	prompt.RequiresLineOfSight = false
	prompt:SetAttribute("TradingPost", true)
	prompt.Parent = button
	local gem = part(m, "Gem", Vector3.new(2.4, 2.4, 2.4), ped * CFrame.new(0, 6.6, 0) * CFrame.Angles(math.rad(45), math.rad(45), 0), CYAN, { Material = M.Neon, CanCollide = false, CanQuery = false })
	local _ = gem
	part(m, "GemShine", Vector3.new(1.2, 1.2, 1.2), ped * CFrame.new(0, 6.6, 0) * CFrame.Angles(0, math.rad(45), math.rad(45)), WHITE, { Material = M.Neon, CanCollide = false, CanQuery = false, Transparency = 0.3 })

	-- Little stacks of car crates by the front corners, in rarity colours.
	for _, c in { { -13, -8, PINK }, { 13, -8, GOLD } } do
		local base = cf * CFrame.new(c[1] :: number, foot, c[2] :: number)
		part(m, "Crate", Vector3.new(3, 3, 3), base * CFrame.new(0, 1.5, 0) * CFrame.Angles(0, math.rad(20), 0), c[3] :: Color3, { CastShadow = true })
		part(m, "CrateBand", Vector3.new(3.1, 0.5, 3.1), base * CFrame.new(0, 1.5, 0) * CFrame.Angles(0, math.rad(20), 0), WHITE)
		part(m, "Crate", Vector3.new(2.2, 2.2, 2.2), base * CFrame.new(0.3, 4.1, 0.2) * CFrame.Angles(0, math.rad(-15), 0), TEAL, { CastShadow = true })
	end
	return m
end

return TradingPost
