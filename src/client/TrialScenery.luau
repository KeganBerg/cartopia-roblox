--!strict
-- (Since 2026-12-15 the only time trial is the street race through Velora, which this doesn't
-- dress, and client/init no longer starts it: its pieces are the Cartopia Raceway's kit.)
-- The time trial routes dressed as race tracks (shared/TrialRoutes), so driving one feels like a
-- level rather than an empty road through a field: red and white barriers along both kerbs, a
-- thick wall of trees behind them, sponsor boards (invented brands) and a grandstand full of
-- fans on the outside of every bend and beside every start gate.
--
-- All drawn here on the client, in chunks along each route, only near the camera (like the
-- verges in client/WorldLife), and only at driving or walking height. Nothing goes on a town
-- square, a town's road out (shared/TownLink) or the hub's attractions. Plain parts, nothing flat
-- laid on the ground (no z-fighting).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local SignText = require(Shared:WaitForChild("SignText")) :: any
local TrialRoutes = require(Shared:WaitForChild("TrialRoutes")) :: any
local Catalog = require(Shared:WaitForChild("Models"):WaitForChild("Catalog")) :: any
local TownSquare = require(Shared:WaitForChild("TownSquare")) :: any
local TownLink = require(Shared:WaitForChild("TownLink")) :: any
local StuntPark = require(Shared:WaitForChild("StuntPark")) :: any
local Dragway = require(Shared:WaitForChild("Dragway")) :: any
local Derby = require(Shared:WaitForChild("Derby")) :: any
local Sparkplug = require(Shared:WaitForChild("Sparkplug")) :: any
local HubCircuit = require(Shared:WaitForChild("HubCircuit")) :: any
local SoccerField = require(Shared:WaitForChild("SoccerField")) :: any
local MotorRow = require(Shared:WaitForChild("MotorRow")) :: any
local HubEvents = require(Shared:WaitForChild("HubEvents")) :: any
local RoadClear = require(Shared:WaitForChild("RoadClear")) :: any

local TrialScenery = {}

local CHUNK = 350 -- studs of route per chunk
local NEAR, FAR = 700, 1000 -- chunks within NEAR of the camera are built, past FAR cleared
local NEAR_PHONE = 650
local TOP_Y = 500 -- above this (the town or claim view), none is drawn
local KERB = 3
local TREE_GAP, TREE_GAP_PHONE = 34, 50

local LEAVES: { [string]: { string } } = {
	fall = { "#d84315", "#ef6c00", "#f9a825", "#c62828", "#2e7d32" },
	winter = { "#eceff1", "#cfd8dc", "#2e5d3a" },
	spring = { "#7cb342", "#9ccc65", "#f8bbd0", "#558b2f" },
	summer = { "#558b2f", "#689f38", "#33691e", "#7cb342" },
}
-- The sponsors (invented brands), each with its own logo: colours (top and bottom of the board),
-- letters, an accent, a font, a badge and a slogan.
type Sponsor = { name: string, slogan: string, top: string, bottom: string, ink: string, accent: string, font: Font, icon: string, size: number, outline: string? }
local function family(name: string, weight: Enum.FontWeight?, italic: boolean?): Font
	return Font.new(`rbxasset://fonts/families/{name}.json`, weight or Enum.FontWeight.Regular, if italic then Enum.FontStyle.Italic else Enum.FontStyle.Normal)
end
local SPONSORS: { Sponsor } = {
	{ name = "ZOOMBERRY", slogan = "FUEL FOR FAST", top = "#ff4d8d", bottom = "#c2185b", ink = "#ffffff", accent = "#ffe14d", font = family("Bangers"), icon = "🍓", size = 130 },
	{ name = "TURBO TOAST", slogan = "BREAKFAST AT FULL THROTTLE", top = "#ffc233", bottom = "#f57c00", ink = "#4e2a12", accent = "#fff3c4", font = family("LuckiestGuy"), icon = "🍞", size = 84, outline = "#ffffff" },
	{ name = "GEARHEAD GUM", slogan = "CHEW  •  SHIFT  •  WIN", top = "#1fd4ea", bottom = "#00838f", ink = "#ffffff", accent = "#b2ff59", font = family("Michroma", Enum.FontWeight.Regular), icon = "⚙️", size = 50 },
	{ name = "NITRO NOODLES", slogan = "SLURP THE SPEED", top = "#fff06a", bottom = "#fbc02d", ink = "#c62828", accent = "#c62828", font = family("Bangers"), icon = "🍜", size = 108, outline = "#ffffff" },
	{ name = "PISTON PIZZA", slogan = "HOT IN 60 SECONDS", top = "#4fd06f", bottom = "#2e7d32", ink = "#ffffff", accent = "#ff5252", font = family("LuckiestGuy"), icon = "🍕", size = 82 },
	{ name = "SKIDDY SODA", slogan = "POP THE CLUTCH", top = "#536dfe", bottom = "#283593", ink = "#ffeb3b", accent = "#ff4081", font = family("Sarpanch", Enum.FontWeight.Heavy, true), icon = "🥤", size = 80 },
}
TrialScenery.SPONSORS = SPONSORS
local FANS = { "#e53935", "#1e88e5", "#fdd835", "#43a047", "#8e24aa", "#fb8c00", "#ffffff", "#00acc1", "#f06292" }
local RED, WHITE = Color3.fromHex("#e53935"), Color3.fromHex("#f5f5f5")
local INK = Color3.fromHex("#263238")

type Leg = { route: any, ax: number, az: number, dx: number, dz: number, len: number, from: number, to: number, legIndex: number }
type Chunk = { key: string, leg: Leg, s0: number, s1: number, mx: number, mz: number }

local function phone(): boolean
	local v = workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize or Vector2.new(1280, 800)
	return math.min(v.X, v.Y) < 700
end

-- Whether something `pad` across at (x, z) would sit on a town square, a town's road out or the
-- hub's attractions.
local function blocked(x: number, z: number, pad: number): boolean
	return TownSquare.covers(x, z, pad)
		or TownLink.covers(x, z, pad)
		or StuntPark.inside(x, z, pad)
		or Dragway.covers(x, z, pad)
		or Derby.covers(x, z, pad)
		or Sparkplug.covers(x, z, pad)
		or HubCircuit.covers(x, z, pad)
		or SoccerField.covers(x, z, pad)
		or MotorRow.inside(x, z, pad)
		or HubEvents.onLot(x, z, pad)
		or HubEvents.nearArch(x, z)
		or (math.abs(x) < 230 and math.abs(z) < 230) -- the hub's square
end

local function part(parent: Instance, size: Vector3, cf: CFrame, color: Color3, collide: boolean?, shape: Enum.PartType?, material: Enum.Material?): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = collide == true
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if shape then
		p.Shape = shape
	end
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.Parent = parent
	return p
end

local Builder = require(Shared.Models:WaitForChild("Builder")) :: any
local Nature = require(Shared:WaitForChild("Nature")) :: any
local PlantedTrees = require(Shared:WaitForChild("PlantedTrees")) :: any

local METAL = Color3.fromHex("#dfe6ec")
local POST = Color3.fromHex("#5f6b76")
local CONCRETE = Color3.fromHex("#d7d3cc")
local SKIN = { "#f1c27d", "#e0ac69", "#c68642", "#8d5524", "#ffdbac" }

-- One of the game's own models (the towns' trees, bushes, rocks), in this season: parts the
-- season leaves out dropped and what it adds put on (as server/Landscape does). Nil while its
-- meshes haven't reached this screen (never stand-in boxes).
local function plant(parent: Instance, name: string, at: Vector3, turn: number, scale: number): Model?
	local season = Catalog.SEASON
	-- (Trees: shared/Nature's own, as client/TownTrees'; rows of hundreds, so always the lighter ones.)
	local kind, salt = PlantedTrees.KIND[name], Nature.sizeSalt(scale)
	local wild = kind ~= nil and PlantedTrees.has(kind, salt, season, true)
	local m = if wild then PlantedTrees.build(kind, salt, season, true) else Builder.build(name)
	if not m then
		return nil
	end
	if Builder.boxed(m) then
		m:Destroy()
		return nil
	end
	if season and not wild then
		for _, d in m:GetDescendants() do
			local hide = d:GetAttribute("Hide")
			if typeof(hide) == "string" and string.find(hide, season, 1, true) then
				d:Destroy()
			end
		end
		local extra = Builder.build(`season:{name}:{season}`)
		if extra then
			for _, d in extra:GetChildren() do
				d.Parent = m
			end
			extra:Destroy()
		end
	end
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanTouch = false
			d.CanQuery = false
			d.CanCollide = false
			d.CastShadow = false
		end
	end
	m:ScaleTo(scale)
	m:PivotTo(CFrame.new(at) * CFrame.Angles(0, turn, 0))
	m.Parent = parent
	return m
end

-- A crash barrier along the kerb: a steel rail on posts, from a to b (on the ground).
local function rail(parent: Instance, a: Vector3, b: Vector3)
	local len = (b - a).Magnitude
	if len < 4 then
		return
	end
	local mid = (a + b) / 2
	local cf = CFrame.lookAt(mid, mid + (b - a))
	part(parent, Vector3.new(0.4, 1.3, len), cf * CFrame.new(0, 2.3, 0), METAL, true)
	part(parent, Vector3.new(0.45, 0.3, len), cf * CFrame.new(0, 1.5, 0), METAL)
	local posts = math.max(1, math.floor(len / 28))
	for i = 0, posts do
		local f = i / posts
		part(parent, Vector3.new(0.6, 2.6, 0.6), CFrame.new(a:Lerp(b, f) + Vector3.new(0, 1.3, 0)) * cf.Rotation * CFrame.new(0.45, 0, 0), POST, false, nil, Enum.Material.Metal)
	end
end

-- A stack of three tyres, the top one painted, where a barrier ends at a crossroads.
local function tyres(parent: Instance, at: Vector3, top: Color3)
	for i = 0, 2 do
		part(parent, Vector3.new(1.4, 3.4, 3.4), CFrame.new(at + Vector3.new(0, 0.7 + i * 1.4, 0)) * CFrame.Angles(0, 0, math.pi / 2), if i == 2 then top else Color3.fromHex("#1c1c1c"), true, Enum.PartType.Cylinder)
	end
end

-- A sponsor's logo, laid out on a board's SurfaceGui (960 x 280 px): a gradient in its colours
-- with speed stripes, a round badge with its icon, its name in its own font with an outline and a
-- drop shadow, its slogan underneath and an accent band along the bottom.
function TrialScenery.logo(g: SurfaceGui, s: Sponsor)
	local INK_DARK = Color3.fromHex("#14213d")
	local bg = Instance.new("Frame")
	bg.Name = "Logo"
	bg.Size = UDim2.fromScale(1, 1)
	bg.BackgroundColor3 = Color3.new(1, 1, 1)
	bg.BorderSizePixel = 0
	bg.ClipsDescendants = true
	local grad = Instance.new("UIGradient")
	grad.Rotation = 90
	grad.Color = ColorSequence.new(Color3.fromHex(s.top), Color3.fromHex(s.bottom))
	grad.Parent = bg
	for i, x in { 0.74, 0.83, 0.92 } do
		local stripe = Instance.new("Frame")
		stripe.AnchorPoint = Vector2.new(0.5, 0.5)
		stripe.Position = UDim2.fromScale(x, 0.5)
		stripe.Size = UDim2.new(0, 34 - i * 6, 1.6, 0)
		stripe.Rotation = 24
		stripe.BackgroundColor3 = Color3.new(1, 1, 1)
		stripe.BackgroundTransparency = 0.82
		stripe.BorderSizePixel = 0
		stripe.Parent = bg
	end
	local band = Instance.new("Frame")
	band.Position = UDim2.new(0, 0, 1, -22)
	band.Size = UDim2.new(1, 0, 0, 22)
	band.BackgroundColor3 = Color3.fromHex(s.accent)
	band.BorderSizePixel = 0
	band.Parent = bg
	-- The badge.
	local badge = Instance.new("Frame")
	badge.Position = UDim2.fromOffset(26, 24)
	badge.Size = UDim2.fromOffset(212, 212)
	badge.BackgroundColor3 = Color3.fromHex(s.accent)
	badge.BorderSizePixel = 0
	local round = Instance.new("UICorner")
	round.CornerRadius = UDim.new(1, 0)
	round.Parent = badge
	local ring = Instance.new("UIStroke")
	ring.Thickness = 10
	ring.Color = Color3.new(1, 1, 1)
	ring.Parent = badge
	local icon = Instance.new("TextLabel")
	icon.BackgroundTransparency = 1
	icon.Size = UDim2.fromScale(1, 1)
	icon.Text = s.icon
	icon.TextSize = 130
	icon.FontFace = Font.fromEnum(Enum.Font.GothamBlack)
	icon.Parent = badge
	badge.Parent = bg
	-- The name: a shadow copy, then the letters with an outline.
	-- (Scaled to fit in Roblox; textSize is about what that comes to, for previews.)
	local outline = if s.outline then Color3.fromHex(s.outline) else INK_DARK
	local function words(text: string, font: Font, color: Color3, pos: UDim2, size: UDim2, textSize: number, yAlign: Enum.TextYAlignment, stroke: number?): TextLabel
		local l = Instance.new("TextLabel") -- signtext: stands on its line (a billboard's name over its slogan)
		l.BackgroundTransparency = 1
		l.Position = pos
		l.Size = size
		l.Text = text
		l.TextSize = textSize
		l.TextScaled = true
		l.TextXAlignment = Enum.TextXAlignment.Left
		l.TextYAlignment = yAlign
		l.FontFace = font
		l.TextColor3 = color
		if stroke then
			local st = Instance.new("UIStroke")
			st.Thickness = stroke
			st.Color = outline
			st.LineJoinMode = Enum.LineJoinMode.Round
			st.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
			st.Parent = l
		end
		l.Parent = bg
		return l
	end
	local bottom = Enum.TextYAlignment.Bottom
	local shadow = words(s.name, s.font, INK_DARK, UDim2.fromOffset(278, 32), UDim2.fromOffset(650, 140), s.size, bottom)
	shadow.TextTransparency = 0.45
	words(s.name, s.font, Color3.fromHex(s.ink), UDim2.fromOffset(270, 24), UDim2.fromOffset(650, 140), s.size, bottom, 6)
	words(s.slogan, family("Oswald", Enum.FontWeight.Bold), Color3.fromHex(s.ink), UDim2.fromOffset(274, 176), UDim2.fromOffset(600, 54), 46, Enum.TextYAlignment.Top, 3)
	bg.Parent = g
end

-- A sponsor board on legs, turned toward the cars coming (`face`: from the board to where it
-- should be read from), in a white frame.
local function board(parent: Instance, at: Vector3, face: Vector3, rng: Random)
	local s = SPONSORS[rng:NextInteger(1, #SPONSORS)]
	local cf = CFrame.lookAt(at, at + face)
	for _, side in { -1, 1 } do
		part(parent, Vector3.new(0.8, 9, 0.8), cf * CFrame.new(side * 10, 4.5, 0.6), POST, false, nil, Enum.Material.Metal)
	end
	part(parent, Vector3.new(25.4, 8.4, 0.6), cf * CFrame.new(0, 12.5, 0.4), WHITE)
	local b = part(parent, Vector3.new(24, 7, 0.6), cf * CFrame.new(0, 12.5, 0), Color3.fromHex(s.bottom))
	local g = Instance.new("SurfaceGui")
	g.Face = Enum.NormalId.Front
	g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	g.PixelsPerStud = 40 -- 960 x 280: crisp letters up close
	g.LightInfluence = 0
	g.MaxDistance = 500
	TrialScenery.logo(g, s)
	g.Parent = b
end

-- A grandstand: a concrete base, three tiers of blue seats full of fans, side walls, a striped
-- canopy on steel legs with the route's name along its front and flags on top. `at` is the middle
-- of its front edge; `inward` points to the road.
local function stand(parent: Instance, at: Vector3, inward: Vector3, color: Color3, name: string, rng: Random)
	local cf = CFrame.lookAt(at, at + inward)
	local W, D, H = 46, 6, 3.2
	part(parent, Vector3.new(W + 2, 1.6, 3), cf * CFrame.new(0, 0.8, -1.5), CONCRETE, true)
	for i = 0, 2 do
		local h = 1.6 + (i + 1) * H
		local z = i * D + D / 2
		part(parent, Vector3.new(W, h, D), cf * CFrame.new(0, h / 2, z), CONCRETE, true, nil, Enum.Material.Concrete)
		part(parent, Vector3.new(W - 1, 0.9, 2.2), cf * CFrame.new(0, h + 0.45, z + 1.2), Color3.fromHex("#1e63c6"))
		local x = -W / 2 + 2
		while x < W / 2 - 1.5 do
			if rng:NextNumber() < 0.85 then
				local up = rng:NextNumber() < 0.3
				local bh = if up then 2.6 else 1.8
				local base = cf * CFrame.new(x + rng:NextNumber(-0.3, 0.3), h + 0.9, z + 0.6)
				part(parent, Vector3.new(1.5, bh, 1.1), base * CFrame.new(0, bh / 2, 0), Color3.fromHex(FANS[rng:NextInteger(1, #FANS)]))
				part(parent, Vector3.new(1.15, 1.15, 1.15), base * CFrame.new(0, bh + 0.55, 0), Color3.fromHex(SKIN[rng:NextInteger(1, #SKIN)]), false, Enum.PartType.Ball)
			end
			x += rng:NextNumber(2.4, 3.2)
		end
	end
	local back = 3 * D
	local wallH = 1.6 + 3 * H + 6
	part(parent, Vector3.new(W, wallH, 1), cf * CFrame.new(0, wallH / 2, back + 0.5), color:Lerp(Color3.new(0, 0, 0), 0.25), true)
	for _, side in { -1, 1 } do
		part(parent, Vector3.new(1, wallH, back + 1), cf * CFrame.new(side * (W / 2 + 0.5), wallH / 2, back / 2), color:Lerp(Color3.new(0, 0, 0), 0.25), true)
		part(parent, Vector3.new(0.8, 22, 0.8), cf * CFrame.new(side * (W / 2 - 1), 11, -0.8), POST, false, nil, Enum.Material.Metal)
	end
	-- The canopy, in stripes of the route's colour and white, tipped toward the road.
	local stripes = 6
	for i = 0, stripes - 1 do
		local x = -W / 2 - 2 + (W + 4) * (i + 0.5) / stripes
		part(parent, Vector3.new((W + 4) / stripes, 0.8, back + 5), cf * CFrame.new(x, 22.5, back / 2 - 1) * CFrame.Angles(math.rad(-8), 0, 0), if i % 2 == 0 then color else WHITE)
	end
	local fascia = part(parent, Vector3.new(W + 4, 3, 0.6), cf * CFrame.new(0, 21.2, -3.6), Color3.fromHex("#14213d"))
	local g = Instance.new("SurfaceGui")
	g.Face = Enum.NormalId.Front
	g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	g.PixelsPerStud = 30
	g.LightInfluence = 0
	g.MaxDistance = 600
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Size = UDim2.fromScale(1, 1)
	l.Text = `🏁  {string.upper(name)}  🏁`
	l.TextScaled = true
	l.FontFace = family("Bangers")
	l.TextColor3 = color
	local st = Instance.new("UIStroke")
	st.Thickness = 3
	st.Color = Color3.new(1, 1, 1)
	st.Parent = l
	local pad = Instance.new("UIPadding")
	pad.PaddingTop, pad.PaddingBottom = UDim.new(0.1, 0), UDim.new(0.1, 0)
	pad.Parent = l
	SignText.mark(l)
	l.Parent = g
	g.Parent = fascia
	for _, x in { -W / 2, 0, W / 2 } do
		part(parent, Vector3.new(0.4, 8, 0.4), cf * CFrame.new(x, 27, back - 2), POST, false, nil, Enum.Material.Metal)
		part(parent, Vector3.new(0.2, 2.4, 4), cf * CFrame.new(x, 29.6, back - 4), if x == 0 then WHITE else color)
	end
end

-- The pieces, for the Cartopia Raceway's own dressing (client/Raceway).
TrialScenery.kit = { part = part, rail = rail, tyres = tyres, board = board, stand = stand, plant = plant }

-- Every route leg, in route order.
local function legs(pitch: number): { Leg }
	local out: { Leg } = {}
	for _, r in TrialRoutes.LIST do
		if r.race then
			continue -- (the street race runs through Velora: the city is its dressing)
		end
		local cs = TrialRoutes.corners(r, pitch)
		for i = 2, #cs do
			local ax, az = cs[i - 1][1], cs[i - 1][2]
			local bx, bz = cs[i][1], cs[i][2]
			local len = math.sqrt((bx - ax) ^ 2 + (bz - az) ^ 2)
			if len > 1 then
				table.insert(out, { route = r, ax = ax, az = az, dx = (bx - ax) / len, dz = (bz - az) / len, len = len, from = 0, to = len, legIndex = i })
			end
		end
	end
	return out
end

-- Whether a spot at v along a road (x or z) is within `half` of a road crossing it, or of a hub
-- spoke (nothing is put across a road that crosses this one).
local function crossing(v: number, pitch: number, half: number): boolean
	local k = v / pitch + 0.5
	local nearest = (math.floor(k + 0.5) - 0.5) * pitch
	return math.abs(v - nearest) < half + KERB + 6 or math.abs(v) < half + KERB + 6
end

local function buildChunk(c: Chunk, top: number, half: number, pitch: number, folder: Instance): Model
	local m = Instance.new("Model")
	m.Name = c.key
	local leg = c.leg
	local rng = Random.new(#c.key * 7919 + math.floor(c.s0) * 31 + leg.legIndex)
	local ground = top - 0.4
	local rx, rz = -leg.dz, leg.dx -- right of the way the route goes
	local function at(s: number, side: number, out: number): Vector3
		return Vector3.new(leg.ax + leg.dx * s + rx * side * (half + out), ground, leg.az + leg.dz * s + rz * side * (half + out))
	end
	local alongX = math.abs(leg.dx) > 0.5
	for _, side in { -1, 1 } do
		-- A crash barrier just past the kerb, in runs between the gaps (crossroads, town roads
		-- out, the hub's attractions), with tyre stacks at each end.
		local runFrom: number? = nil
		local s = c.s0
		-- Tyres only where a run really starts or stops (not where a long one is split).
		local function close(to: number, ends: boolean, starts: boolean)
			if runFrom and to - runFrom > 6 then
				rail(m, at(runFrom, side, KERB + 1), at(to, side, KERB + 1))
				if starts and runFrom > c.s0 + 2 then
					tyres(m, at(runFrom - 2, side, KERB + 2.2), if side > 0 then RED else WHITE)
				end
				if ends then
					tyres(m, at(to + 2, side, KERB + 2.2), if side > 0 then RED else WHITE)
				end
			end
			runFrom = nil
		end
		local fresh = false
		while s <= c.s1 do
			local p = at(s, side, KERB + 1)
			local v = if alongX then p.X else p.Z
			local open = not crossing(v, pitch, half) and not blocked(p.X, p.Z, 6)
			if open and not runFrom then
				runFrom = s
				fresh = true
			elseif not open and runFrom then
				close(s - 4, true, fresh)
			elseif runFrom and s - runFrom >= 56 then
				-- (Rails at most 56 long, so a long straight isn't one huge part.)
				close(s, false, fresh)
				runFrom = s
				fresh = false
			end
			s += 4
		end
		close(math.min(s, c.s1), false, fresh)
		-- Sponsor boards every so often, turned toward the cars coming.
		local b = c.s0 + rng:NextNumber(40, 140)
		while b < c.s1 - 20 do
			local p = at(b, side, 13)
			local v = if alongX then p.X else p.Z
			if not crossing(v, pitch, half + 14) and not blocked(p.X, p.Z, 14) then
				local inward = Vector3.new(-rx * side, 0, -rz * side)
				board(m, p, (inward - Vector3.new(leg.dx, 0, leg.dz) * 0.7).Unit, rng)
			end
			b += rng:NextNumber(160, 240)
		end
		-- Bushes, rocks and grass between the barrier and the trees.
		local u = c.s0 + rng:NextNumber(0, 20)
		while u < c.s1 do
			local p = at(u, side, rng:NextNumber(7, 20))
			local v = if alongX then p.X else p.Z
			if not crossing(v, pitch, half + 30) and not blocked(p.X, p.Z, 10) then
				local r = rng:NextNumber()
				local name, scale
				if r < 0.55 then
					name, scale = "bush", rng:NextNumber(2, 3.2)
				elseif r < 0.8 then
					name, scale = `tuft:{rng:NextInteger(1, 5)}`, 3
				else
					name, scale = `rock:{rng:NextInteger(1, 3)}`, rng:NextNumber(1, 1.8)
				end
				local turn = rng:NextNumber(0, 6.28)
				-- Its whole spread kept off this road's kerb and every other road, lane and car
				-- park in the world (shared/RoadClear).
				if not RoadClear.blocked(p.X, p.Z, RoadClear.spread(name, scale) + 1) then
					plant(m, name, p, turn, scale)
				end
			end
			u += rng:NextNumber(22, 38)
		end
		-- A wall of the towns' own oaks and pines behind, in two staggered rows.
		local gap = if phone() then TREE_GAP_PHONE else TREE_GAP
		for row = 0, 1 do
			local t = c.s0 + rng:NextNumber(0, gap) + row * gap / 2
			while t < c.s1 do
				local out = (if row == 0 then 30 else 56) + rng:NextNumber(0, 16)
				local p = at(t + rng:NextNumber(-6, 6), side, out)
				local v = if alongX then p.X else p.Z
				if not crossing(v, pitch, half + out + 10) and not blocked(p.X, p.Z, 14) then
					-- (More evergreens in winter, when the oaks are bare.)
					local pine = rng:NextNumber() < (if Catalog.SEASON == "winter" then (if row == 1 then 0.6 else 0.3) else (if row == 1 then 0.3 else 0))
					local turn = rng:NextNumber(0, 6.28)
					local scale = if pine then rng:NextNumber(2.4, 3.4) else rng:NextNumber(1.6, 2.4)
					-- Its whole crown (about 6.6 studs round at scale 1) off every road.
					if not RoadClear.blocked(p.X, p.Z, RoadClear.spread(if pine then "pine@1" else "tree@1", scale) + 2) then
						plant(m, if pine then "pine@1" else "tree@1", p - Vector3.new(0, 0.5, 0), turn, scale)
					end
				end
				t += gap
			end
		end
	end
	-- A grandstand on the outside of the bend at this leg's end, and beside the start gate.
	if c.s1 >= leg.len - 1e-3 then
		local nextLeg = (TrialScenery :: any)._next[leg]
		if nextLeg then
			local ox, oz = leg.dx - nextLeg.dx, leg.dz - nextLeg.dz
			local om = math.sqrt(ox * ox + oz * oz)
			if om > 0.5 then
				ox, oz = ox / om, oz / om
				local cx, cz = leg.ax + leg.dx * leg.len, leg.az + leg.dz * leg.len
				-- Outside the corner, diagonally out from the crossroads, its front corners clear
				-- of both roads' kerbs.
				local r = (half + KERB + 4) * math.sqrt(2) + 23
				local p = Vector3.new(cx + ox * r, ground, cz + oz * r)
				if not blocked(p.X, p.Z, 30) then
					stand(m, p, Vector3.new(-ox, 0, -oz), Color3.fromHex(leg.route.color), leg.route.name, rng)
				end
			end
		end
	end
	if c.s0 < 1e-3 and leg.legIndex == 2 then
		-- Beside the start gate, across the road from its board.
		local p = at(30, -1, 34)
		if not blocked(p.X, p.Z, 30) then
			stand(m, p, Vector3.new(rx, 0, rz), Color3.fromHex(leg.route.color), leg.route.name, rng)
		end
	end
	m.Parent = folder
	return m
end

-- Starts drawing near the camera. Returns the step (for tools/emulate/trials.luau): (eye) -> ().
function TrialScenery.attach(world: Instance): (eye: Vector3) -> ()
	local pitch = (world:GetAttribute("Pitch") :: number?) or 1400
	local half = ((world:GetAttribute("RoadWidth") :: number?) or 44) / 2
	local top = (world:GetAttribute("RoadTop") :: number?) or -0.5
	local all = legs(pitch)
	local nextOf: { [Leg]: Leg } = {}
	for i = 1, #all - 1 do
		if all[i].route == all[i + 1].route then
			nextOf[all[i]] = all[i + 1]
		end
	end
	;(TrialScenery :: any)._next = nextOf
	local chunks: { Chunk } = {}
	-- Where routes share a road, only the first one dresses it.
	local function shared(li: number, x: number, z: number): boolean
		for j = 1, li - 1 do
			local o = all[j]
			local t = (x - o.ax) * o.dx + (z - o.az) * o.dz
			local off = math.abs((x - o.ax) * -o.dz + (z - o.az) * o.dx)
			if off < 1 and t > -1 and t < o.len + 1 then
				return true
			end
		end
		return false
	end
	for li, leg in all do
		local pieces = math.max(1, math.ceil(leg.len / CHUNK))
		for q = 0, pieces - 1 do
			local s0, s1 = leg.len * q / pieces, leg.len * (q + 1) / pieces
			local mid = (s0 + s1) / 2
			if shared(li, leg.ax + leg.dx * mid, leg.az + leg.dz * mid) then
				continue
			end
			table.insert(chunks, { key = `{leg.route.id}:{li}:{q}`, leg = leg, s0 = s0, s1 = s1, mx = leg.ax + leg.dx * mid, mz = leg.az + leg.dz * mid })
		end
	end
	local folder = Instance.new("Folder")
	folder.Name = "TrialScenery"
	folder.Parent = workspace
	local built: { [string]: Model } = {}
	-- Built once the trees' and bushes' meshes are here, so they never come out as boxes.
	local function ready(): boolean
		return Builder.complete("tree@1") and Builder.complete("pine@1") and Builder.complete("bush") and PlantedTrees.ready(Catalog.SEASON)
	end
	return function(eye: Vector3)
		local near = if eye.Y > TOP_Y then -1 else (if phone() then NEAR_PHONE else NEAR)
		for _, c in chunks do
			local d = math.sqrt((c.mx - eye.X) ^ 2 + (c.mz - eye.Z) ^ 2)
			if built[c.key] then
				if d > FAR or near < 0 then
					built[c.key]:Destroy()
					built[c.key] = nil
				end
			elseif d < near and ready() then
				built[c.key] = buildChunk(c, top, half, pitch, folder)
			end
		end
	end
end

function TrialScenery.start()
	task.spawn(function()
		local world = workspace:WaitForChild("World", 120)
		if not world then
			return
		end
		local step = TrialScenery.attach(world)
		local wait = 0
		RunService.Heartbeat:Connect(function(dt: number)
			wait -= dt
			if wait > 0 then
				return
			end
			wait = 0.5
			local cam = workspace.CurrentCamera
			if cam then
				step(cam.CFrame.Position)
			end
		end)
	end)
end

return TrialScenery
