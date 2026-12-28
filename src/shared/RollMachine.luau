--!strict
-- The Lucky Roll machine in the hub (Roblox only; the rolls are server/Rolls, the menu
-- client/Panels/Roll): a big walk-up slot machine on a stage, with a "LUCKY ROLL" sign, three
-- reels, a lever, giant dice and luck potion bottles. Its big red button carries a
-- ProximityPrompt (attribute LuckyRoll) that opens the roll menu.
--
-- It stands in the hub's old Sweet Treats stall slot by the +Z road in, facing the fountain
-- (agreed with the hub's thread). Built from plain parts, like shared/HubPlaza.

local RollMachine = {}

-- Where it stands (world X/Z; the paving's top is passed in) and what it faces.
RollMachine.AT = Vector3.new(-54, 0, 124)

local M = Enum.Material
local PURPLE = Color3.fromHex("#9b4dff")
local PURPLE_DARK = Color3.fromHex("#5a22c8")
local GOLD = Color3.fromHex("#ffc531")
local GOLD_DARK = Color3.fromHex("#d8901c")
local NIGHT = Color3.fromHex("#141b3a")
local CREAM = Color3.fromHex("#f6ecd6")
local STONE = Color3.fromHex("#d9ccb2")
local WHITE = Color3.new(1, 1, 1)
local RED = Color3.fromHex("#e8323c")
local PINK = Color3.fromHex("#ff4fa3")
local CYAN = Color3.fromHex("#3ee0ff")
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

local function ball(parent: Instance, name: string, d: number, cf: CFrame, color: Color3, opts: { [string]: any }?): Part
	local p = part(parent, name, Vector3.new(d, d, d), cf, color, opts)
	p.Shape = Enum.PartType.Ball
	return p
end

-- A cylinder whose round faces point along the local X axis of cf.
local function cyl(parent: Instance, name: string, d: number, len: number, cf: CFrame, color: Color3, opts: { [string]: any }?): Part
	local p = part(parent, name, Vector3.new(len, d, d), cf, color, opts)
	p.Shape = Enum.PartType.Cylinder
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

-- A giant die with its pips, sitting tipped on the ground.
local function die(m: Instance, cf: CFrame, s: number)
	local d = part(m, "Die", Vector3.new(s, s, s), cf, WHITE, { Material = M.SmoothPlastic, CastShadow = true })
	local pip = s * 0.18
	local o = s / 2
	local k = s * 0.27
	-- Faces: +Y five, -Z (front) three, +X two, -X four, +Z six.
	local faces = {
		{ CFrame.new(0, o, 0) * CFrame.Angles(0, 0, 0), { { 0, 0 }, { -k, -k }, { k, k }, { -k, k }, { k, -k } } },
		{ CFrame.new(0, 0, -o) * CFrame.Angles(math.pi / 2, 0, 0), { { 0, 0 }, { -k, -k }, { k, k } } },
		{ CFrame.new(o, 0, 0) * CFrame.Angles(0, 0, -math.pi / 2), { { -k, -k }, { k, k } } },
		{ CFrame.new(-o, 0, 0) * CFrame.Angles(0, 0, math.pi / 2), { { -k, -k }, { k, k }, { -k, k }, { k, -k } } },
	}
	for _, f in faces do
		for _, at in f[2] do
			local pcf = cf * f[1] * CFrame.new(at[1], 0, at[2])
			part(m, "Pip", Vector3.new(pip, 0.2, pip), pcf, INK, { CanCollide = false })
		end
	end
	return d
end

-- A luck potion bottle: a glass body with glowing liquid, a neck and a cork.
local function bottle(m: Instance, at: CFrame, color: Color3, h: number)
	cyl(m, "Bottle", h * 0.62, h * 0.7, at * CFrame.new(0, h * 0.35, 0) * UP, color:Lerp(WHITE, 0.25), { Material = M.Glass, Transparency = 0.35, CanCollide = false })
	cyl(m, "Potion", h * 0.5, h * 0.5, at * CFrame.new(0, h * 0.28, 0) * UP, color, { Material = M.Neon, CanCollide = false })
	cyl(m, "Neck", h * 0.24, h * 0.3, at * CFrame.new(0, h * 0.82, 0) * UP, color:Lerp(WHITE, 0.4), { Material = M.Glass, Transparency = 0.3, CanCollide = false })
	cyl(m, "Cork", h * 0.26, h * 0.12, at * CFrame.new(0, h * 1.02, 0) * UP, Color3.fromHex("#a8743f"), { Material = M.Wood, CanCollide = false })
end

-- Builds the machine in `parent`, standing on `top` (the paving's top).
function RollMachine.build(parent: Instance, top: number): Model
	local m = Instance.new("Model")
	m.Name = "LuckyRoll"
	m.Parent = parent
	local at = Vector3.new(RollMachine.AT.X, top, RollMachine.AT.Z)
	-- Facing the fountain at the middle of the hub: local -Z is the front.
	local cf = CFrame.lookAt(at, Vector3.new(0, top, 0))

	-- The stage: two steps of stone with a gold edge.
	part(m, "Stage", Vector3.new(28, 0.8, 20), cf * CFrame.new(0, 0.4, 0), STONE, { Material = M.Pavement })
	part(m, "StageTrim", Vector3.new(28.6, 0.5, 20.6), cf * CFrame.new(0, 0.25, 0), GOLD_DARK, { Material = M.Metal })
	part(m, "Stage2", Vector3.new(20, 0.8, 12), cf * CFrame.new(0, 1.2, 2.5), CREAM, { Material = M.Marble })

	-- The cabinet.
	local base = cf * CFrame.new(0, 1.6, 3)
	part(m, "Cabinet", Vector3.new(14, 17, 8), base * CFrame.new(0, 8.5, 0), PURPLE, { Material = M.SmoothPlastic, CastShadow = true })
	-- Its rounded top (a half drum along X) and a gold rim.
	cyl(m, "CabinetTop", 14, 8, base * CFrame.new(0, 17, 0) * CFrame.Angles(0, math.pi / 2, 0), PURPLE, { CastShadow = true })
	cyl(m, "CabinetRim", 14.6, 0.6, base * CFrame.new(0, 17, -3.5) * CFrame.Angles(0, math.pi / 2, 0), GOLD, { Material = M.Metal })
	-- Gold edges up the sides and along the foot.
	for _, x in { -7.2, 7.2 } do
		part(m, "Edge", Vector3.new(0.8, 17.4, 8.6), base * CFrame.new(x, 8.6, 0), GOLD, { Material = M.Metal })
		part(m, "Light", Vector3.new(0.4, 15, 0.4), base * CFrame.new(x, 8.6, -4.4), if x < 0 then PINK else CYAN, { Material = M.Neon, CanCollide = false })
	end
	part(m, "Foot", Vector3.new(15, 1.2, 9), base * CFrame.new(0, 0.6, 0), PURPLE_DARK, { Material = M.SmoothPlastic })

	-- The reel window: a dark panel with three white reels showing a car, a star and a 7.
	part(m, "ReelPanel", Vector3.new(12, 6.4, 0.6), base * CFrame.new(0, 11.4, -4.1), GOLD, { Material = M.Metal })
	part(m, "ReelBack", Vector3.new(11, 5.4, 0.6), base * CFrame.new(0, 11.4, -4.3), NIGHT)
	local symbols = { "🏎️", "⭐", "7" }
	local symColors = { RED, GOLD, PINK }
	for i = 1, 3 do
		local x = (i - 2) * 3.6
		sign(m, "ReelFace", Vector3.new(3, 4.4, 0.2), base * CFrame.new(x, 11.4, -4.72), WHITE, Vector2.new(60, 88), {
			{ text = symbols[i], y = if i == 3 then 0.15 else 0.22, h = if i == 3 then 0.7 else 0.56, color = symColors[i] },
		})
	end
	-- The screen under the reels: what it is.
	sign(m, "Screen", Vector3.new(11, 3.2, 0.3), base * CFrame.new(0, 7, -4.2), NIGHT, Vector2.new(330, 96), {
		{ text = "FREE CAR ROLLS", y = 0.06, h = 0.5, color = GOLD },
		{ text = "Up to 1 in 25,000,000!", y = 0.56, h = 0.38, color = WHITE },
	})
	-- The counter with the big red button (it carries the prompt that opens the roll menu).
	part(m, "Counter", Vector3.new(14, 1.4, 3.4), base * CFrame.new(0, 4, -5.2), PURPLE_DARK, { CastShadow = true })
	part(m, "CounterTop", Vector3.new(14.4, 0.4, 3.8), base * CFrame.new(0, 4.9, -5.2), GOLD, { Material = M.Metal })
	cyl(m, "ButtonRing", 3.6, 0.5, base * CFrame.new(0, 5.25, -5.4) * UP, GOLD_DARK, { Material = M.Metal })
	local button = cyl(m, "RollButton", 2.8, 0.9, base * CFrame.new(0, 5.6, -5.4) * UP, RED, { Material = M.Neon })
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "LuckyRollPrompt"
	prompt.ActionText = "Roll for cars"
	prompt.ObjectText = "Lucky Roll"
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 16
	prompt.RequiresLineOfSight = false
	prompt:SetAttribute("LuckyRoll", true)
	prompt.Parent = button
	-- The prize tray at the foot.
	part(m, "Tray", Vector3.new(8, 1.6, 2.4), base * CFrame.new(0, 2, -4.9), GOLD, { Material = M.Metal })
	part(m, "TrayIn", Vector3.new(7, 1, 1.8), base * CFrame.new(0, 2.4, -5), NIGHT)

	-- The lever on the right side, its handle a red ball.
	local pivot = base * CFrame.new(7.8, 10, -1)
	cyl(m, "LeverHub", 2.4, 1.2, pivot, GOLD, { Material = M.Metal })
	local tip = (pivot * CFrame.new(1.4, 5.5, -1.5)).Position
	local from = (pivot * CFrame.new(0.8, 0, 0)).Position
	part(m, "Lever", Vector3.new(0.6, 0.6, (tip - from).Magnitude), CFrame.lookAt((from + tip) / 2, tip), Color3.fromHex("#c0c8d4"), { Material = M.Metal })
	ball(m, "LeverKnob", 2.4, CFrame.new(tip), RED, { Material = M.SmoothPlastic, Reflectance = 0.1 })

	-- The big sign on top, ringed with bulbs.
	local signAt = base * CFrame.new(0, 27.6, -1)
	part(m, "SignFrame", Vector3.new(19, 6.6, 0.6), signAt * CFrame.new(0, 0, 0.5), GOLD, { Material = M.Metal, CastShadow = true })
	sign(m, "Sign", Vector3.new(18, 5.6, 0.6), signAt, PURPLE_DARK, Vector2.new(360, 112), {
		{ text = "🎲 LUCKY ROLL 🎲", y = 0.08, h = 0.62, color = GOLD },
		{ text = "Luck potions inside!", y = 0.68, h = 0.28, color = WHITE },
	})
	for i = 0, 13 do
		local x = -8.8 + i * (17.6 / 13)
		for _, y in { -3.1, 3.1 } do
			ball(m, "Bulb", 0.7, signAt * CFrame.new(x, y, -0.4), if (i + (if y > 0 then 1 else 0)) % 2 == 0 then Color3.fromHex("#ffd98a") else PINK, { Material = M.Neon, CanCollide = false, CanQuery = false })
		end
	end
	-- Posts holding the sign up from the cabinet's top.
	for _, x in { -6, 6 } do
		part(m, "SignPost", Vector3.new(0.8, 6, 0.8), base * CFrame.new(x, 22, -0.5), GOLD_DARK, { Material = M.Metal })
	end

	-- The back looks out along the road into the square: the machine's name on the cabinet's back
	-- and on the big sign's outer face, so it isn't a bare purple slab to anyone walking in.
	-- (sign() turns its board round, so turning the frame round first shows the words outward.)
	local OUT = CFrame.Angles(0, math.pi, 0)
	part(m, "BackFrame", Vector3.new(12, 9, 0.3), base * CFrame.new(0, 9.5, 4.15), GOLD, { Material = M.Metal })
	sign(m, "BackBoard", Vector3.new(11, 8, 0.3), base * CFrame.new(0, 9.5, 4.35) * OUT, PURPLE_DARK, Vector2.new(220, 160), {
		{ text = "🎲 LUCKY ROLL", y = 0.14, h = 0.4, color = GOLD },
		{ text = "FREE CAR ROLLS", y = 0.6, h = 0.24, color = WHITE },
	})
	sign(m, "BackSign", Vector3.new(18, 5.6, 0.3), signAt * CFrame.new(0, 0, 0.95) * OUT, PURPLE_DARK, Vector2.new(360, 112), {
		{ text = "🎲 LUCKY ROLL 🎲", y = 0.14, h = 0.72, color = GOLD },
	})

	-- Giant dice at the stage's front corners and a row of luck potions on a shelf.
	die(m, cf * CFrame.new(-11, 3.6, -6.5) * CFrame.Angles(0, math.rad(25), 0), 5.6)
	die(m, cf * CFrame.new(11.2, 3.1, -6) * CFrame.Angles(0, math.rad(-35), 0) * CFrame.Angles(0, 0, math.rad(90)), 4.6)
	local shelf = cf * CFrame.new(-11, 1.6, 4.5)
	part(m, "Shelf", Vector3.new(5, 4, 5), shelf * CFrame.new(0, 2, 0), PURPLE_DARK, { CastShadow = true })
	part(m, "ShelfTop", Vector3.new(5.4, 0.4, 5.4), shelf * CFrame.new(0, 4.2, 0), GOLD, { Material = M.Metal })
	bottle(m, shelf * CFrame.new(-1.4, 4.4, -1), Color3.fromHex("#3cc85a"), 3)
	bottle(m, shelf * CFrame.new(1.4, 4.4, -1), Color3.fromHex("#2f8bff"), 3)
	bottle(m, shelf * CFrame.new(0, 4.4, 1.2), Color3.fromHex("#ffb300"), 3.6)
	local shelf2 = cf * CFrame.new(11, 1.6, 4.5)
	part(m, "Shelf", Vector3.new(5, 4, 5), shelf2 * CFrame.new(0, 2, 0), PURPLE_DARK, { CastShadow = true })
	part(m, "ShelfTop", Vector3.new(5.4, 0.4, 5.4), shelf2 * CFrame.new(0, 4.2, 0), GOLD, { Material = M.Metal })
	bottle(m, shelf2 * CFrame.new(0, 4.4, 0), Color3.fromHex("#ffb300"), 4.2)

	return m
end

return RollMachine
