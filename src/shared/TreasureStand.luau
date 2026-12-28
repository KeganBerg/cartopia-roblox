--!strict
-- The Daily Treasure Hunt's pieces (shared/TreasureHunt), built from plain parts in the style of
-- the Hub's dressing (shared/HubPlaza): chunky silhouettes layered with trims, bands, rivets and
-- props, Roblox's own materials, no uploaded meshes.
--
--   TreasureStand.chest(tier, cf, parent, scale) the chests (wooden, silver, gold, diamond): planked
--       body, metal bands and corner caps with rivets, a lock plate with a keyhole and hasp, a
--       barrel lid of slats on a hinge, treasure heaped inside. Returns the model and setLid(0..1).
--   TreasureStand.build(parent, top)  Captain Ivy's stand in the Hub's meadow, by the east road:
--       a plank deck, the map table (parchment map, compass, spyglass, lantern, ink and quill,
--       rolled maps), the TREASURE HUNT sign, the Today's Fastest Finders board (client/
--       TreasureHunt fills it from workspace attribute "HuntBoard"), an open gold chest spilling
--       coins, a shovel in a dug mound, barrels, crates and lanterns on posts. Built on the server
--       (server/World). Captain Ivy herself is drawn on each screen (client/TreasureHunt, a
--       client/QuestFolk figure). Preview: tools/emulate/treasure.luau.

local TreasureStand = {}

local M = Enum.Material
local UP = CFrame.Angles(0, 0, math.pi / 2) -- a cylinder standing up
local HALF_PI = math.pi / 2

-- Where the stand is (shared/TreasureHunt.STAND: its middle, the way its front, -Z, is turned).
TreasureStand.STAND = (require(script.Parent:WaitForChild("TreasureHunt")) :: any).STAND
-- The prompt on the map table ("Read today's map"), and the board's part names.
TreasureStand.PROMPT = "HuntMapPrompt"
TreasureStand.BOARD = "HuntBoard"
TreasureStand.PPS = 40 -- the signs' SurfaceGui pixels a stud
TreasureStand.IVY = { u = -5.5, v = -1.2 } -- where Captain Ivy stands on the deck (its frame)

local function hex(s: string): Color3
	return Color3.fromHex(s)
end

local function part(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, opts: { [string]: any }?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanTouch = false
	p.CanQuery = false
	p.CanCollide = false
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

-- A squashed ball (a sphere mesh on a block): a heap, a dome.
local function egg(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, opts: { [string]: any }?): Part
	local p = part(parent, name, size, cf, color, opts)
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = p
	return p
end

local function wedge(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, opts: { [string]: any }?): WedgePart
	local p = Instance.new("WedgePart")
	p.Name = name
	p.Anchored = true
	p.CanTouch = false
	p.CanQuery = false
	p.CanCollide = false
	p.CastShadow = false
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = M.SmoothPlastic
	if opts then
		for k, v in opts do
			(p :: any)[k] = v
		end
	end
	p.Parent = parent
	return p
end

-- ---- Chests -------------------------------------------------------------------------------------

-- Each tier's look: body wood, plank lines, bands and fittings, what's heaped inside, its glow.
local LOOKS = {
	wooden = { wood = "#9a6533", line = "#5e3a1a", band = "#3d4249", bandM = M.Metal, rivet = "#7d848c", lock = "#4a5058", inside = "#ffcf4a", glow = "#ffd98a", gems = { "#ffcf4a" } },
	silver = { wood = "#5e3b22", line = "#3a2412", band = "#d6dee8", bandM = M.Foil, rivet = "#f4f8fc", lock = "#e9eef4", inside = "#ffcf4a", glow = "#e8f2ff", gems = { "#9fd3ff", "#ffffff" } },
	gold = { wood = "#6e2418", line = "#41120a", band = "#ffc531", bandM = M.Foil, rivet = "#fff0a8", lock = "#ffd54a", inside = "#ffd54a", glow = "#ffd060", gems = { "#ff4d6d", "#4dff88", "#ffd54a" } },
	diamond = { wood = "#20325e", line = "#101a36", band = "#9ff6ff", bandM = M.Foil, rivet = "#ffffff", lock = "#c9fbff", inside = "#9ff6ff", glow = "#8ff3ff", gems = { "#8ff3ff", "#c9a6ff", "#ffffff" }, crystals = true },
}
TreasureStand.LOOKS = LOOKS

-- A chest of `tier`, its bottom middle at cf (its front: cf's -Z), `scale` times the usual size
-- (3.6 wide, 2.4 deep, 3 tall to the lid's top). Returns the model and setLid(a): 0 shut, 1 open.
function TreasureStand.chest(tier: string, cf: CFrame, parent: Instance, scale: number?): (Model, (a: number) -> ())
	local look = LOOKS[tier] or LOOKS.wooden
	local k = scale or 1
	local W, D, H = 3.6 * k, 2.4 * k, 1.8 * k
	local m = Instance.new("Model")
	m.Name = `Chest_{tier}`
	m.Parent = parent
	local wood, line, band = hex(look.wood), hex(look.line), hex(look.band)
	local bandM = look.bandM
	local function at(x: number, y: number, z: number): CFrame
		return cf * CFrame.new(x * k, y * k, z * k)
	end
	-- The body: planks (a dark line between each), a plinth and a rim, metal at every edge.
	part(m, "Body", Vector3.new(W, H, D), cf * CFrame.new(0, H / 2, 0), wood, { Material = M.WoodPlanks, CastShadow = true })
	for _, y in { 0.62, 1.2 } do
		part(m, "PlankLine", Vector3.new(W + 0.02 * k, 0.05 * k, D + 0.02 * k), at(0, y, 0), line, { Material = M.Wood })
	end
	part(m, "Plinth", Vector3.new(W + 0.16 * k, 0.22 * k, D + 0.16 * k), at(0, 0.11, 0), band, { Material = bandM })
	-- The rim: a metal frame round the top edge (the heap shows inside it).
	for _, sz in { -1, 1 } do
		part(m, "Rim", Vector3.new(W + 0.1 * k, 0.18 * k, 0.16 * k), at(0, 1.83, sz * (1.2 - 0.03)), band, { Material = bandM })
	end
	for _, sx in { -1, 1 } do
		part(m, "Rim", Vector3.new(0.16 * k, 0.18 * k, D - 0.06 * k), at(sx * (1.8 - 0.03), 1.83, 0), band, { Material = bandM })
	end
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			part(m, "Corner", Vector3.new(0.34 * k, H + 0.04 * k, 0.34 * k), at(sx * 1.72, 0.9, sz * 1.12), band, { Material = bandM })
			ball(m, "Rivet", 0.13 * k, at(sx * 1.72, 1.4, sz * 1.3), hex(look.rivet), { Material = bandM })
			ball(m, "Rivet", 0.13 * k, at(sx * 1.72, 0.45, sz * 1.3), hex(look.rivet), { Material = bandM })
		end
		-- Two straps round the body, rivets down the front and back.
		part(m, "Strap", Vector3.new(0.3 * k, H + 0.02 * k, D + 0.08 * k), at(sx * 1.05, 0.9, 0), band, { Material = bandM })
		for _, y in { 0.45, 0.95, 1.45 } do
			for _, sz in { -1, 1 } do
				ball(m, "Rivet", 0.12 * k, at(sx * 1.05, y, sz * 1.25), hex(look.rivet), { Material = bandM })
			end
		end
		-- Iron handles on the ends.
		part(m, "HandlePlate", Vector3.new(0.08 * k, 0.4 * k, 0.7 * k), at(sx * 1.83, 1.15, 0), band, { Material = bandM })
		part(m, "Handle", Vector3.new(0.1 * k, 0.1 * k, 0.6 * k), at(sx * 1.93, 0.95, 0), hex(look.lock), { Material = bandM })
	end
	-- The lock: a plate with a keyhole on the front.
	part(m, "LockPlate", Vector3.new(0.7 * k, 0.8 * k, 0.1 * k), at(0, 1.25, -1.24), hex(look.lock), { Material = bandM })
	ball(m, "Keyhole", 0.16 * k, at(0, 1.33, -1.3), hex("#120c06"))
	part(m, "KeySlot", Vector3.new(0.07 * k, 0.2 * k, 0.04 * k), at(0, 1.2, -1.3), hex("#120c06"))
	-- What's heaped inside (under the lid when it's shut): coins, gems, a glow.
	local inside = hex(look.inside)
	part(m, "Glow", Vector3.new(W - 0.3 * k, 0.06 * k, D - 0.3 * k), at(0, 1.82, 0), hex(look.glow), { Material = M.Neon })
	-- A heap of coins in a dome over the rim, more coins scattered on it.
	egg(m, "Heap", Vector3.new(W - 0.5 * k, 0.75 * k, D - 0.5 * k), at(0, 1.84, 0), inside, { Material = M.Foil })
	for i = 0, 21 do
		local a = i * 2.39996
		local r = 0.15 + (i % 6) * 0.19
		local x, z = math.cos(a) * r * 1.2, math.sin(a) * r * 0.68
		-- (On the dome: higher in the middle.)
		local u = math.clamp(1 - (x / 1.55) ^ 2 - (z / 0.95) ^ 2, 0, 1)
		cyl(m, "Coin", 0.42 * k, 0.07 * k, at(x, 1.9 + 0.36 * math.sqrt(u) + (i % 3) * 0.03, z) * CFrame.Angles(0, a, 0) * UP * CFrame.Angles(0.25 * math.sin(a * 3), 0, 0), inside, { Material = M.Foil })
	end
	for i, g in look.gems do
		ball(m, "Gem", 0.4 * k, at(-0.75 + i * 0.5, 2.18, 0.18 * (i % 2 == 0 and 1 or -1)), hex(g), { Material = M.Glass, Reflectance = 0.2 })
	end
	local light = Instance.new("PointLight")
	light.Color = hex(look.glow)
	light.Range = 10 * k
	light.Brightness = 0
	light.Shadows = false
	light.Parent = m:FindFirstChild("Glow")

	-- The lid: a barrel of slats from the front edge round to the back, hinged at the back. Built
	-- shut in its own model, turned about the hinge by setLid.
	local lid = Instance.new("Model")
	lid.Name = "Lid"
	lid.Parent = m
	local R = D / 2
	local N = 7
	local hingeLocal = CFrame.new(0, H, D / 2)
	local pieces: { { part: BasePart, off: CFrame } } = {}
	local function lidPart(p: BasePart)
		table.insert(pieces, { part = p, off = hingeLocal:Inverse() * cf:Inverse() * p.CFrame })
	end
	for i = 0, N - 1 do
		local a = -HALF_PI + (i + 0.5) / N * math.pi
		-- (Round the hinge line's axis X: the arc's middle over the body's middle at y H.)
		local c = cf * CFrame.new(0, H, 0) * CFrame.Angles(a, 0, 0) * CFrame.new(0, R - 0.09 * k, 0)
		-- (Planks in two tones, so each one reads.)
		lidPart(part(lid, "Slat", Vector3.new(W, 0.18 * k, math.pi * R / N + 0.04 * k), c, if i % 2 == 0 then wood else wood:Lerp(line, 0.25), { Material = M.WoodPlanks, CastShadow = i == 3 }))
		for _, sx in { -1, 1 } do
			lidPart(part(lid, "LidBand", Vector3.new(0.32 * k, 0.24 * k, math.pi * R / N + 0.06 * k), c * CFrame.new(sx * 1.05 * k, 0.04 * k, 0), band, { Material = bandM }))
			lidPart(part(lid, "LidEdge", Vector3.new(0.18 * k, 0.24 * k, math.pi * R / N + 0.06 * k), c * CFrame.new(sx * (W / 2 - 0.02 * k), 0.04 * k, 0), band, { Material = bandM }))
			if i % 2 == 1 then
				lidPart(ball(lid, "Rivet", 0.12 * k, c * CFrame.new(sx * 1.05 * k, 0.17 * k, 0), hex(look.rivet), { Material = bandM }))
			end
		end
	end
	-- The lid's ends: a half disc of strips, stepped to the curve.
	for _, sx in { -1, 1 } do
		for s = 0, 4 do
			local y0 = s / 5 * R
			local y1 = (s + 1) / 5 * R
			local mid = (y0 + y1) / 2
			local half = math.sqrt(math.max(0, R * R - mid * mid))
			lidPart(part(lid, "LidEnd", Vector3.new(0.12 * k, y1 - y0 + 0.01, half * 2 - 0.1 * k), cf * CFrame.new(sx * (W / 2 - 0.05 * k), H + mid, 0), wood, { Material = M.WoodPlanks }))
		end
	end
	-- The hasp hanging down over the lock, and a crest on top.
	lidPart(part(lid, "Hasp", Vector3.new(0.34 * k, 0.6 * k, 0.08 * k), at(0, 1.62, -1.29), hex(look.lock), { Material = bandM }))
	lidPart(ball(lid, "HaspRing", 0.2 * k, at(0, 1.36, -1.33), hex(look.lock), { Material = bandM }))
	if look.crystals then
		-- The diamond chest: crystals on the lid's corners and a big one on top, glowing.
		for _, sx in { -1, 1 } do
			lidPart(part(lid, "Crystal", Vector3.new(0.32 * k, 0.6 * k, 0.32 * k), at(sx * 1.6, 2.2, 0) * CFrame.Angles(0, math.pi / 4, 0.3 * sx), hex("#bff9ff"), { Material = M.Neon, Transparency = 0.15 }))
		end
		lidPart(part(lid, "Crystal", Vector3.new(0.55 * k, 0.55 * k, 0.55 * k), at(0, 3.05, 0) * CFrame.Angles(math.pi / 4, 0, math.pi / 4), hex("#dffcff"), { Material = M.Neon, Transparency = 0.1 }))
	else
		lidPart(part(lid, "Crest", Vector3.new(0.6 * k, 0.12 * k, 0.6 * k), at(0, 3.0, 0) * CFrame.Angles(0, math.pi / 4, 0), band, { Material = bandM }))
	end

	local function setLid(a: number)
		local open = math.clamp(a, 0, 1)
		local hinge = cf * hingeLocal * CFrame.Angles(open * math.rad(112), 0, 0)
		for _, p in pieces do
			p.part.CFrame = hinge * p.off
		end
		light.Brightness = open * 2.2
	end
	setLid(0)
	return m, setLid
end

-- ---- Captain Ivy's stand ------------------------------------------------------------------------

local WOOD = hex("#8a5a32")
local WOOD_DARK = hex("#5a3a1e")
local WOOD_LIGHT = hex("#b47c48")
local PARCHMENT = hex("#f0dba8")
local INK = hex("#5a3416")
local RED = hex("#c62828")
local BRASS = hex("#d4a338")
local IRON = hex("#2b3238")
local ROPE = hex("#c9a46a")

-- A sign board with words on its front (the -Z face), in a frame with a dark trim.
local function signBoard(parent: Instance, name: string, cf: CFrame, w: number, h: number, text: string, colors: { Color3 }, font: Enum.Font?): Part
	-- (TreasureStand.PPS pixels a stud: the client draws the board's rows at that scale.)
	part(parent, name .. "Frame", Vector3.new(w + 0.8, h + 0.8, 0.5), cf * CFrame.new(0, 0, 0.15), WOOD_DARK, { Material = M.Wood, CastShadow = true })
	local board = part(parent, name, Vector3.new(w, h, 0.4), cf, colors[1], { Material = M.WoodPlanks })
	local gui = Instance.new("SurfaceGui")
	gui.Name = "Words"
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = TreasureStand.PPS
	gui.LightInfluence = 0.4
	gui.Parent = board
	local label = Instance.new("TextLabel")
	label.Name = "Text"
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Text = text
	label.Font = font or Enum.Font.LuckiestGuy
	label.TextScaled = true
	label.TextColor3 = colors[2]
	label.TextStrokeColor3 = colors[3] or Color3.new(0, 0, 0)
	label.TextStrokeTransparency = 0
	local SignText = require(script.Parent:WaitForChild("SignText")) :: any
	SignText.mark(label, (font or Enum.Font.LuckiestGuy).Name)
	label.Parent = gui
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0.06, 0)
	pad.PaddingRight = UDim.new(0.06, 0)
	pad.PaddingTop = UDim.new(0.1, 0)
	pad.PaddingBottom = UDim.new(0.1, 0)
	pad.Parent = label
	return board
end

-- A lantern on a post, its glass lit.
local function lanternPost(parent: Instance, base: CFrame, h: number)
	cyl(parent, "LanternPost", 0.5, h, base * CFrame.new(0, h / 2, 0) * UP, WOOD_DARK, { Material = M.Wood, CastShadow = true })
	part(parent, "LanternArm", Vector3.new(1.6, 0.25, 0.25), base * CFrame.new(0.7, h - 0.4, 0), IRON, { Material = M.Metal })
	local at = base * CFrame.new(1.35, h - 1.3, 0)
	part(parent, "LanternCap", Vector3.new(0.9, 0.2, 0.9), at * CFrame.new(0, 0.6, 0), IRON, { Material = M.Metal })
	local glass = part(parent, "LanternGlass", Vector3.new(0.7, 0.9, 0.7), at, hex("#ffd98a"), { Material = M.Neon, Transparency = 0.15 })
	part(parent, "LanternBase", Vector3.new(0.8, 0.15, 0.8), at * CFrame.new(0, -0.5, 0), IRON, { Material = M.Metal })
	local light = Instance.new("PointLight")
	light.Color = hex("#ffcf80")
	light.Range = 14
	light.Brightness = 1.2
	light.Shadows = false
	light.Parent = glass
end

-- A barrel standing at base.
local function barrel(parent: Instance, base: CFrame, h: number)
	cyl(parent, "Barrel", 2, h, base * CFrame.new(0, h / 2, 0) * UP, WOOD, { Material = M.WoodPlanks, CastShadow = true })
	cyl(parent, "BarrelBelly", 2.2, h * 0.5, base * CFrame.new(0, h / 2, 0) * UP, WOOD_LIGHT, { Material = M.WoodPlanks })
	for _, y in { 0.18, 0.5, 0.82 } do
		cyl(parent, "Hoop", if y == 0.5 then 2.28 else 2.08, 0.16, base * CFrame.new(0, h * y, 0) * UP, IRON, { Material = M.Metal })
	end
	cyl(parent, "BarrelLid", 1.85, 0.06, base * CFrame.new(0, h + 0.02, 0) * UP, WOOD_DARK, { Material = M.Wood })
end

-- A wooden crate standing at base, s across.
local function crate(parent: Instance, base: CFrame, s: number)
	part(parent, "Crate", Vector3.new(s, s, s), base * CFrame.new(0, s / 2, 0), WOOD_LIGHT, { Material = M.WoodPlanks, CastShadow = true })
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			part(parent, "CrateEdge", Vector3.new(0.22, s + 0.02, 0.22), base * CFrame.new(sx * (s / 2 - 0.08), s / 2, sz * (s / 2 - 0.08)), WOOD_DARK, { Material = M.Wood })
		end
	end
	for _, f in { -1, 1 } do
		part(parent, "CrateBrace", Vector3.new(0.18, s * 1.3, 0.06), base * CFrame.new(0, s / 2, f * (s / 2 + 0.02)) * CFrame.Angles(0, 0, math.pi / 4), WOOD_DARK, { Material = M.Wood })
	end
end

-- The map on the table: parchment with a coast, hills, a lake, trees, a dotted red trail to a big
-- red X, a compass rose; on it a brass compass, a spyglass, an ink pot and quill, a candle lantern.
local function mapTable(parent: Instance, base: CFrame)
	local top = 3
	part(parent, "TableTop", Vector3.new(8, 0.4, 5), base * CFrame.new(0, top - 0.2, 0), WOOD, { Material = M.WoodPlanks, CastShadow = true })
	part(parent, "TableEdge", Vector3.new(8.3, 0.18, 5.3), base * CFrame.new(0, top - 0.42, 0), WOOD_DARK, { Material = M.Wood })
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			local leg = base * CFrame.new(sx * 3.5, 0, sz * 2.05)
			cyl(parent, "TableLeg", 0.45, top - 0.5, leg * CFrame.new(0, (top - 0.5) / 2, 0) * UP, WOOD_DARK, { Material = M.Wood })
			ball(parent, "LegKnob", 0.62, leg * CFrame.new(0, 1.2, 0), WOOD_DARK, { Material = M.Wood })
			cyl(parent, "LegFoot", 0.62, 0.2, leg * CFrame.new(0, 0.1, 0) * UP, WOOD_DARK, { Material = M.Wood })
		end
		part(parent, "Apron", Vector3.new(0.18, 0.5, 4), base * CFrame.new(sx * 3.5, top - 0.7, 0), WOOD_DARK, { Material = M.Wood })
	end
	for _, sz in { -1, 1 } do
		part(parent, "Apron", Vector3.new(7, 0.5, 0.18), base * CFrame.new(0, top - 0.7, sz * 2.05), WOOD_DARK, { Material = M.Wood })
	end
	for _, sx in { -1, 1 } do
		part(parent, "Stretcher", Vector3.new(0.25, 0.25, 4.1), base * CFrame.new(sx * 3.5, 0.7, 0), WOOD_DARK, { Material = M.Wood })
	end
	part(parent, "Stretcher", Vector3.new(7, 0.25, 0.25), base * CFrame.new(0, 0.7, 0), WOOD_DARK, { Material = M.Wood })

	-- The parchment, its corners curling up a touch.
	local m = base * CFrame.new(0, top + 0.03, 0)
	part(parent, "Map", Vector3.new(6.6, 0.06, 4.0), m, PARCHMENT, { Material = M.Fabric })
	for _, sx in { -1, 1 } do
		cyl(parent, "MapCurl", 0.28, 4.0, m * CFrame.new(sx * 3.3, 0.1, 0) * CFrame.Angles(0, HALF_PI, 0), hex("#e6cd92"), { Material = M.Fabric })
	end
	local on = function(x: number, z: number, y: number?): CFrame
		return m * CFrame.new(x, 0.04 + (y or 0), z)
	end
	-- Coast and sea along the far edge, a lake, hills, trees.
	part(parent, "MapSea", Vector3.new(6.0, 0.012, 0.7), on(0, 1.5), hex("#7fb8c9"), { Material = M.SmoothPlastic })
	part(parent, "MapCoast", Vector3.new(6.0, 0.014, 0.08), on(0, 1.13), INK)
	cyl(parent, "MapLake", 0.9, 0.014, on(-1.9, -0.6) * UP, hex("#7fb8c9"))
	cyl(parent, "MapLakeRim", 1.0, 0.012, on(-1.9, -0.6, -0.003) * UP, INK)
	for i, h in { { -0.4, 0.4 }, { 0.15, 0.55 }, { 0.6, 0.35 } } do
		wedge(parent, "MapHill", Vector3.new(0.05, 0.5, 0.5), on(h[1], h[2] - 0.1, 0.0) * CFrame.Angles(-HALF_PI, 0, 0), hex("#9a7a4a"))
		local _ = i
	end
	for _, t in { { 1.5, -1.2 }, { 1.8, -0.9 }, { 2.1, -1.3 }, { 1.2, -0.7 } } do
		cyl(parent, "MapTree", 0.28, 0.02, on(t[1], t[2]) * UP, hex("#5f7d3a"))
	end
	-- The trail: red dashes from the lake to the X.
	local trail = { { -1.3, -0.4 }, { -0.9, -0.2 }, { -0.5, -0.35 }, { -0.1, -0.6 }, { 0.3, -0.8 }, { 0.7, -0.7 }, { 1.05, -0.45 } }
	for i = 1, #trail - 1 do
		local a, b = trail[i], trail[i + 1]
		local mx, mz = (a[1] + b[1]) / 2, (a[2] + b[2]) / 2
		local yaw = math.atan2(b[1] - a[1], b[2] - a[2])
		part(parent, "MapTrail", Vector3.new(0.06, 0.016, 0.22), on(mx, mz) * CFrame.Angles(0, yaw, 0), RED)
	end
	for _, s in { 1, -1 } do
		part(parent, "MapX", Vector3.new(0.12, 0.02, 0.7), on(1.4, -0.3) * CFrame.Angles(0, s * math.pi / 4, 0), RED)
	end
	-- A compass rose in the corner.
	cyl(parent, "MapRose", 0.8, 0.014, on(-2.6, 1.0, 0.004) * UP, hex("#e9d29c"))
	for i = 0, 3 do
		wedge(parent, "MapRosePoint", Vector3.new(0.02, 0.12, 0.36), on(-2.6, 1.0, 0.01) * CFrame.Angles(0, i * HALF_PI, 0) * CFrame.new(0, 0, 0.18) * CFrame.Angles(-HALF_PI, 0, 0), if i == 0 then RED else INK)
	end
	-- On top of it: a brass compass, a spyglass, an ink pot with a quill, a candle lantern.
	cyl(parent, "Compass", 0.9, 0.2, on(-0.4, 1.2, 0.1) * UP, BRASS, { Material = M.Foil })
	cyl(parent, "CompassFace", 0.72, 0.03, on(-0.4, 1.2, 0.21) * UP, hex("#fffaf0"))
	part(parent, "CompassNeedle", Vector3.new(0.06, 0.03, 0.6), on(-0.4, 1.2, 0.24) * CFrame.Angles(0, 0.5, 0), RED)
	local spy = on(1.3, 1.1, 0.25) * CFrame.Angles(0, 0.35, 0)
	cyl(parent, "Spyglass", 0.36, 1.3, spy, BRASS, { Material = M.Foil })
	cyl(parent, "Spyglass", 0.28, 0.8, spy * CFrame.new(-1.0, 0, 0), BRASS, { Material = M.Foil })
	cyl(parent, "SpyglassBand", 0.42, 0.12, spy * CFrame.new(0.55, 0, 0), WOOD_DARK, { Material = M.Leather })
	cyl(parent, "InkPot", 0.42, 0.4, on(2.6, 1.2, 0.2) * UP, hex("#1d2740"), { Material = M.Glass })
	wedge(parent, "Quill", Vector3.new(0.05, 1.1, 0.25), on(2.65, 1.2, 0.85) * CFrame.Angles(0.35, 0, 0.25), hex("#fbfbf6"))
	local lamp = base * CFrame.new(-3.3, top, -1.7)
	cyl(parent, "CandleDish", 0.7, 0.1, lamp * CFrame.new(0, 0.05, 0) * UP, BRASS, { Material = M.Foil })
	cyl(parent, "Candle", 0.24, 0.6, lamp * CFrame.new(0, 0.4, 0) * UP, hex("#fff3d6"))
	local flame = ball(parent, "Flame", 0.18, lamp * CFrame.new(0, 0.8, 0), hex("#ffb84a"), { Material = M.Neon })
	local light = Instance.new("PointLight")
	light.Color = hex("#ffb84a")
	light.Range = 9
	light.Brightness = 0.8
	light.Shadows = false
	light.Parent = flame
	-- Rolled maps in a basket at the table's end.
	local basket = base * CFrame.new(4.9, 0, 1.4)
	cyl(parent, "Basket", 1.5, 1.5, basket * CFrame.new(0, 0.75, 0) * UP, hex("#b8894a"), { Material = M.Fabric, CastShadow = true })
	cyl(parent, "BasketRim", 1.62, 0.16, basket * CFrame.new(0, 1.5, 0) * UP, hex("#8a6232"), { Material = M.Fabric })
	for i, r in { { 0.25, 0.2, 0.15 }, { -0.3, 0.1, -0.12 }, { 0.05, -0.32, 0.2 } } do
		cyl(parent, "Scroll", 0.32, 2.2, basket * CFrame.new(r[1], 1.6, r[2]) * CFrame.Angles(0, 0, HALF_PI - r[3]), if i == 2 then hex("#e8d3a0") else PARCHMENT, { Material = M.Fabric })
		cyl(parent, "ScrollTie", 0.36, 0.1, basket * CFrame.new(r[1], 1.6, r[2]) * CFrame.Angles(0, 0, HALF_PI - r[3]) * CFrame.new(0.3, 0, 0), RED, { Material = M.Fabric })
	end
end

-- Captain Ivy's stand, built on the meadow at STAND (its deck's top at top + 0.5).
function TreasureStand.build(parent: Instance, top: number): Model
	local s = TreasureStand.STAND
	local m = Instance.new("Model")
	m.Name = "TreasureStand"
	m.Parent = parent
	local base = CFrame.new(s.x, top, s.z) * CFrame.Angles(0, s.yaw, 0)
	TreasureStand.frame = base

	-- The deck: planks on joists, a step up at the front, a rope rail on posts round the back.
	local deckY = 0.5
	part(m, "Deck", Vector3.new(20, deckY, 13), base * CFrame.new(0, deckY / 2, 0), WOOD_LIGHT, { Material = M.WoodPlanks, CanCollide = true, CanQuery = true })
	for i = -9, 9, 2 do
		part(m, "DeckLine", Vector3.new(0.06, deckY + 0.01, 13.02), base * CFrame.new(i, deckY / 2, 0), WOOD_DARK, { Material = M.Wood })
	end
	part(m, "DeckEdge", Vector3.new(20.3, 0.3, 13.3), base * CFrame.new(0, 0.15, 0), WOOD_DARK, { Material = M.Wood })
	part(m, "Step", Vector3.new(6, 0.25, 1.4), base * CFrame.new(0, 0.125, -7.2), WOOD_LIGHT, { Material = M.WoodPlanks, CanCollide = true, CanQuery = true })
	local posts = { { -9.6, 6.1 }, { -3.2, 6.1 }, { 3.2, 6.1 }, { 9.6, 6.1 }, { -9.6, 0 }, { 9.6, 0 }, { -9.6, -6.1 }, { 9.6, -6.1 } }
	for _, p in posts do
		local at = base * CFrame.new(p[1], deckY, p[2])
		cyl(m, "RailPost", 0.45, 3.2, at * CFrame.new(0, 1.6, 0) * UP, WOOD_DARK, { Material = M.Wood, CastShadow = true, CanCollide = true })
		ball(m, "RailKnob", 0.6, at * CFrame.new(0, 3.3, 0), WOOD_DARK, { Material = M.Wood })
	end
	local function rope(a: { number }, b: { number })
		local pa = (base * CFrame.new(a[1], deckY + 2.6, a[2])).Position
		local pb = (base * CFrame.new(b[1], deckY + 2.6, b[2])).Position
		local mid = (pa + pb) / 2 - Vector3.new(0, 0.35, 0)
		for _, seg in { { pa, mid }, { mid, pb } } do
			local len = (seg[2] - seg[1]).Magnitude
			part(m, "Rope", Vector3.new(0.14, 0.14, len), CFrame.lookAt((seg[1] + seg[2]) / 2, seg[2]), ROPE, { Material = M.Fabric })
		end
	end
	for i = 1, 3 do
		rope(posts[i], posts[i + 1])
	end
	rope(posts[1], posts[5])
	rope(posts[5], posts[7])
	rope(posts[4], posts[6])
	rope(posts[6], posts[8])

	local deck = base * CFrame.new(0, deckY, 0)
	-- The map table in the middle, its prompt on the map.
	mapTable(m, deck * CFrame.new(0, 0, -0.5))
	local map = m:FindFirstChild("Map") :: BasePart
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = TreasureStand.PROMPT
	prompt.ActionText = "Read today's map"
	prompt.ObjectText = "Treasure Hunt"
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 12
	prompt.RequiresLineOfSight = false
	prompt.Parent = map

	-- Behind it, the TREASURE HUNT sign over the Fastest Finders board, on two tall posts.
	for _, sx in { -1, 1 } do
		cyl(m, "SignPost", 0.8, 14.6, deck * CFrame.new(sx * 6.2, 7.3, 5.2) * UP, WOOD_DARK, { Material = M.Wood, CastShadow = true, CanCollide = true })
		ball(m, "SignPostKnob", 1.1, deck * CFrame.new(sx * 6.2, 14.8, 5.2), BRASS, { Material = M.Foil })
	end
	signBoard(m, "HuntSign", deck * CFrame.new(0, 12.6, 5.2), 11, 2.8, "TREASURE HUNT", { hex("#2b1a0e"), hex("#ffd54a"), hex("#3a1a00") })
	local board = signBoard(m, TreasureStand.BOARD, deck * CFrame.new(0, 6.6, 5.2), 10.6, 7.5, "TODAY'S FASTEST FINDERS", { hex("#1f3a2a"), Color3.new(1, 1, 1), hex("#0b1a10") })
	board:SetAttribute("Board", true)
	-- Beside the table: an open gold chest spilling coins, a shovel in a dug mound, barrels and
	-- crates, lanterns on posts at the front corners.
	local chestAt = deck * CFrame.new(6.6, 0, -2.6) * CFrame.Angles(0, -0.5, 0)
	local _, setLid = TreasureStand.chest("gold", chestAt, m, 1.1)
	setLid(0.85)
	for i = 0, 7 do
		local a = i * 0.8
		cyl(m, "SpiltCoin", 0.46, 0.08, chestAt * CFrame.new(-0.9 + i * 0.32, 0.05 + (i % 2) * 0.05, -2.2 - math.sin(a) * 0.4) * UP * CFrame.Angles(0.2 * math.cos(a), 0, 0), hex("#ffd54a"), { Material = M.Foil })
	end
	local mound = deck * CFrame.new(-7.4, 0, -3.4)
	cyl(m, "Mound", 3.2, 0.5, mound * CFrame.new(0, 0.25, 0) * UP, hex("#6b4a2e"), { Material = M.Ground })
	ball(m, "MoundTop", 2.2, mound * CFrame.new(0.2, 0.25, 0.1), hex("#7a5636"), { Material = M.Ground })
	for i = 0, 4 do
		local a = i * 1.3
		ball(m, "Clod", 0.5, mound * CFrame.new(math.cos(a) * 1.6, 0.25, math.sin(a) * 1.6), hex("#5a3d24"), { Material = M.Ground })
	end
	local shovel = mound * CFrame.new(0.3, 2.2, 0) * CFrame.Angles(0, 0.4, 0.22)
	cyl(m, "ShovelShaft", 0.22, 3.6, shovel * UP, WOOD_LIGHT, { Material = M.Wood })
	part(m, "ShovelGrip", Vector3.new(0.9, 0.18, 0.18), shovel * CFrame.new(0, 1.9, 0), WOOD_DARK, { Material = M.Wood })
	part(m, "ShovelBlade", Vector3.new(0.9, 1.1, 0.12), shovel * CFrame.new(0, -2.1, 0), IRON, { Material = M.Metal })
	wedge(m, "ShovelTip", Vector3.new(0.12, 0.4, 0.9), shovel * CFrame.new(0, -2.85, 0) * CFrame.Angles(math.pi, HALF_PI, 0), IRON, { Material = M.Metal })
	barrel(m, deck * CFrame.new(-8.2, 0, 4.4), 2.8)
	barrel(m, deck * CFrame.new(-8.6, 0, 1.9), 2.4)
	crate(m, deck * CFrame.new(8.2, 0, 4.2) * CFrame.Angles(0, 0.2, 0), 2.2)
	crate(m, deck * CFrame.new(8.1, 2.2, 4.1) * CFrame.Angles(0, -0.15, 0), 1.6)
	lanternPost(m, deck * CFrame.new(-9.6, 0, -6.1), 7)
	lanternPost(m, deck * CFrame.new(9.6, 0, -6.1) * CFrame.Angles(0, math.pi, 0), 7)
	return m
end

return TreasureStand
