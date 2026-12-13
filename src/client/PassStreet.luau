--!strict
-- The Star Pass's street, as the web game's SeasonScene (scene/SeasonScene.tsx): Main Street at
-- midnight with an arch over the road for every tier, its prize on a lit sign and a star on top,
-- your race car at your tier and the season's own car parked at the finish under the last arch.
-- Drawn in a ViewportFrame inside the panel. The signs and stars are drawn over it, placed where
-- the camera sees each arch (a ViewportFrame doesn't draw lettering on parts), nearer ones in front.
-- The camera follows look(z) as PassCam does: high, behind and off to the right, looking up the
-- road, further back on narrow screens.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Game = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Game")
local Paint = require(ReplicatedStorage.Shared.Models.Paint) :: any
local Ui = require(script.Parent.Ui)
local Icons = require(script.Parent.Icons)
local DragStrip = require(script.Parent.DragStrip) :: any

local PassStreet = {}

local S = 10 -- studs per web unit
local GAP, FIRST = 6, 6 -- PASS_GAP, PASS_FIRST
local ROAD = 1.6 -- half the street (RaceVenues ROAD)
local LANE = 0.75 -- each racer's lane, either side of the middle
local FOV = 55
local NEAR, FAR = 10, 50 -- what's kept in the picture around the looked-at point, in web units

PassStreet.GAP, PassStreet.FIRST = GAP, FIRST

local BG = { got = "#45b649", ready = "#ffc533", locked = "#e3e9f1" }
local INK = { got = "#ffffff", ready = "#14213d", locked = "#4a6283" }
local STAR = { got = "#ffd54f", ready = "#ffb300", locked = "#78909c" }
local POST = { got = "#2e7d32", ready = "#ff8f00", locked = "#546e7a" }
local NAVY = Color3.fromHex("#14213d")

export type Tier = { n: number, coins: number, parts: number, gems: number, skin: string?, car: string?, state: string }
export type Street = {
	look: (z: number) -> (),
	step: (dt: number) -> (),
	setTiers: (tiers: { Tier }) -> (),
	setCars: (mine: any?, carZ: number, prize: any?) -> (),
	destroy: () -> (),
	camera: Camera,
	frame: ViewportFrame,
}

local function hex(h: string): Color3
	return Color3.fromHex(h)
end


local function part(props: { [string]: any }, parent: Instance): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Material = Enum.Material.SmoothPlastic
	for k, v in props do
		(p :: any)[k] = v
	end
	p.Parent = parent
	return p
end

-- Prize amounts on the signs: 1.5K, 2K, 750.
local function short(n: number): string
	if n >= 1000 then
		return if n % 1000 ~= 0 then string.format("%.1fK", n / 1000) else `{n // 1000}K`
	end
	return tostring(n)
end

-- A part of the street, kept in the picture only near where the camera looks.
local function chunk(into: Instance, name: string, z: number): Model
	local m = Instance.new("Model")
	m.Name = name
	m:SetAttribute("Z", z)
	m.Parent = into
	return m
end

-- The skyline's towers at night: lit windows up the side that faces the road, as Skyline.tsx
-- lights them after dark (not every one: a few hundred parts in all, for phones). Which windows
-- are lit is the same every time.
local function windows(tower: BasePart, into: Instance)
	local cf, size = tower.CFrame, tower.Size
	local side = if cf.Position.X > 0 then -1 else 1
	local seed = math.floor(math.abs(cf.Position.Z) + math.abs(cf.Position.X) * 7)
	local warm = { hex("#ffe08a"), hex("#ffd166"), hex("#fff1c1") }
	local cols = math.clamp(math.floor((size.Z - 4) / 6), 1, 4)
	local rows = math.clamp(math.floor((size.Y - 8) / 10), 1, 8)
	for i = 0, cols - 1 do
		for j = 0, rows - 1 do
			if (seed * 73856093 + i * 19349663 + j * 83492791) % 1000 < 420 then
				local z = -size.Z / 2 + 2 + (i + 0.5) * ((size.Z - 4) / cols)
				local y = -size.Y / 2 + 5 + (j + 0.5) * ((size.Y - 8) / rows)
				part({ Name = "Window", Size = Vector3.new(0.3, 3.4, 3), CFrame = cf * CFrame.new(side * (size.X / 2 + 0.1), y, z), Color = warm[(i + j) % 3 + 1], Material = Enum.Material.Neon }, into)
			end
		end
	end
end

-- Main Street itself, built from plain parts so it looks the same whether or not the game's
-- meshes have arrived (the drag race's venue mesh came in as bare white slabs on slow joins):
-- dark asphalt with a dashed centre line, raised kerbs, warm paving, a row of lit shopfronts with
-- striped awnings down both sides, lamps pooling light on the pavement, and navy towers with lit
-- windows behind. Everything is cut into chunks along the road, shown only near the view.
local SHOP_COLS = { "#ff7a59", "#4f8cff", "#ffc233", "#8e6cff", "#2ec27e", "#ff5fa2", "#26c6da" }
local function rnd(seed: number): number
	return ((seed * 1103515245 + 12345) % 2147483648) / 2147483648
end
local function buildStreet(world: Model, last: number)
	local len = last + 40
	local CH = 12 -- web units per chunk
	local ground = Instance.new("Model")
	ground.Name = "Ground"
	ground.Parent = world
	-- One long floor under everything (cheap), then the chunked dressing.
	part({ Name = "Asphalt", Size = Vector3.new(ROAD * 2, 0.2, len + 30) * S, CFrame = CFrame.new(0, -0.1 * S, (len / 2 - 5) * S), Color = hex("#2a2f45") }, ground)
	for _, sd in { -1, 1 } do
		part({ Name = "Kerb", Size = Vector3.new(0.22, 0.32, len + 30) * S, CFrame = CFrame.new(sd * (ROAD + 0.11) * S, 0.06 * S, (len / 2 - 5) * S), Color = hex("#c9d3e6") }, ground)
		part({ Name = "Pave", Size = Vector3.new(1.3, 0.3, len + 30) * S, CFrame = CFrame.new(sd * (ROAD + 0.22 + 0.65) * S, 0.05 * S, (len / 2 - 5) * S), Color = hex("#8c7f99") }, ground)
		part({ Name = "Back", Size = Vector3.new(14, 0.2, len + 30) * S, CFrame = CFrame.new(sd * (ROAD + 1.52 + 7) * S, -0.05 * S, (len / 2 - 5) * S), Color = hex("#1f2440") }, ground)
	end
	-- The start line and the finish under the last arch: chequered strips across the road.
	for _, z in { 0.6, last } do
		for i = 0, 11 do
			for j = 0, 1 do
				part({ Name = "Check", Size = Vector3.new(ROAD * 2 / 12, 0.04, 0.27) * S, CFrame = CFrame.new((-ROAD + (i + 0.5) * ROAD * 2 / 12) * S, 0.02 * S, (z + (j - 0.5) * 0.27) * S), Color = if (i + j) % 2 == 0 then hex("#f5f7fb") else hex("#1b1f2e") }, ground)
			end
		end
	end
	local z0 = -10
	local n = 0
	while z0 < len do
		n += 1
		local c = chunk(world, "Block", z0 + CH / 2)
		-- Centre dashes.
		local z = z0
		while z < z0 + CH do
			part({ Name = "Dash", Size = Vector3.new(0.08, 0.03, 0.7) * S, CFrame = CFrame.new(0, 0.015 * S, (z + 0.35) * S), Color = hex("#ffd166"), Material = Enum.Material.Neon, Transparency = 0.25 }, c)
			z += 1.6
		end
		for _, sd in { -1, 1 } do
			-- Shopfronts, 2.2 to 3 units wide, edge to edge.
			local sz = z0
			local k = 0
			while sz < z0 + CH - 1 do
				k += 1
				local seed = n * 131 + k * 17 + (if sd > 0 then 7 else 0)
				local w = 2.2 + rnd(seed) * 0.8
				w = math.min(w, z0 + CH - sz)
				-- The camera rides above the +x side, so those shops stay low and keep the road in view.
				local h = if sd > 0 then 1.25 + rnd(seed + 3) * 0.35 else 1.7 + rnd(seed + 3) * 1.3
				local col = hex(SHOP_COLS[seed % #SHOP_COLS + 1])
				local front = sd * (ROAD + 1.52)
				local mid = sz + w / 2
				local depth = 2
				local body = part({ Name = "Shop", Size = Vector3.new(depth, h, w - 0.12) * S, CFrame = CFrame.new((front + sd * depth / 2) * S, h / 2 * S, mid * S), Color = col:Lerp(hex("#1d2340"), 0.35) }, c)
				-- Roof trim and the glowing shop window with its awning.
				part({ Name = "Trim", Size = Vector3.new(depth + 0.1, 0.14, w - 0.02) * S, CFrame = CFrame.new((front + sd * depth / 2) * S, (h + 0.07) * S, mid * S), Color = col:Lerp(hex("#141a33"), 0.55) }, c)
				-- A low wall round the roof in the shop's colour, so roofs seen from above read as tops
				-- of buildings, not flat tiles.
				local rim = col:Lerp(Color3.new(1, 1, 1), 0.15)
				for _, e in { -1, 1 } do
					part({ Name = "Rim", Size = Vector3.new(0.12, 0.16, w - 0.12) * S, CFrame = CFrame.new((front + sd * depth / 2 + e * (depth / 2 - 0.06)) * S, (h + 0.22) * S, mid * S), Color = rim }, c)
					part({ Name = "Rim", Size = Vector3.new(depth, 0.16, 0.12) * S, CFrame = CFrame.new((front + sd * depth / 2) * S, (h + 0.22) * S, (mid + e * ((w - 0.12) / 2 - 0.06)) * S), Color = rim }, c)
				end
				part({ Name = "Window", Size = Vector3.new(0.05, 0.75, (w - 0.12) * 0.68) * S, CFrame = CFrame.new((front - sd * 0.02) * S, 0.55 * S, mid * S), Color = hex("#ffe7a8"), Material = Enum.Material.Neon }, c)
				part({ Name = "Door", Size = Vector3.new(0.06, 0.9, 0.36) * S, CFrame = CFrame.new((front - sd * 0.02) * S, 0.45 * S, (mid + (w - 0.12) * 0.42) * S), Color = hex("#3b2a4f") }, c)
				for st = 0, 5 do
					part({ Name = "Awning", Size = Vector3.new(0.55, 0.06, (w - 0.12) / 6) * S, CFrame = CFrame.new((front - sd * 0.26) * S, 1.16 * S, (sz + 0.06 + (st + 0.5) * (w - 0.12) / 6) * S) * CFrame.Angles(0, 0, sd * 0.35), Color = if st % 2 == 0 then col else hex("#fff6e8") }, c)
				end
				-- A neon sign strip over the awning, on some.
				if rnd(seed + 9) > 0.45 then
					part({ Name = "Neon", Size = Vector3.new(0.05, 0.16, (w - 0.12) * 0.5) * S, CFrame = CFrame.new((front - sd * 0.03) * S, (h - 0.35) * S, mid * S), Color = col:Lerp(Color3.new(1, 1, 1), 0.35), Material = Enum.Material.Neon }, c)
				end
				local _ = body
				sz += w
			end
			-- Lamps on the kerb with a pool of light.
			for lz = z0 + 1.5, z0 + CH - 1, 6 do
				local x = sd * (ROAD + 0.45)
				part({ Name = "LampPost", Size = Vector3.new(0.09, 2.2, 0.09) * S, CFrame = CFrame.new(x * S, 1.1 * S, lz * S), Color = hex("#2b3350") }, c)
				part({ Name = "LampArm", Size = Vector3.new(0.5, 0.07, 0.07) * S, CFrame = CFrame.new((x - sd * 0.22) * S, 2.18 * S, lz * S), Color = hex("#2b3350") }, c)
				part({ Name = "Bulb", Shape = Enum.PartType.Ball, Size = Vector3.new(0.24, 0.24, 0.24) * S, CFrame = CFrame.new((x - sd * 0.44) * S, 2.1 * S, lz * S), Color = hex("#ffe2a0"), Material = Enum.Material.Neon }, c)
				part({ Name = "Pool", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.02, 2.4, 2.4) * S, CFrame = CFrame.new((x - sd * 0.5) * S, 0.02 * S, lz * S) * CFrame.Angles(0, 0, math.pi / 2), Color = hex("#ffd98a"), Material = Enum.Material.Neon, Transparency = 0.82 }, c)
			end
			-- Towers behind the shops, navy with warm windows.
			local tz = z0 + 1
			local t = 0
			while tz < z0 + CH - 1 do
				t += 1
				local seed = n * 977 + t * 31 + (if sd > 0 then 3 else 0)
				local w = 3 + rnd(seed) * 2.5
				local h = 6 + rnd(seed + 1) * 9
				local x = sd * (ROAD + 1.52 + 3.2 + rnd(seed + 2) * 2.5)
				local tower = part({ Name = "Tower", Size = Vector3.new(3, h, w) * S, CFrame = CFrame.new((x + sd * 1.5) * S, h / 2 * S, (tz + w / 2) * S), Color = hex(if seed % 3 == 0 then "#2c3566" elseif seed % 3 == 1 then "#33306a" else "#253a6a") }, c)
				windows(tower, c)
				part({ Name = "Roof", Size = Vector3.new(3.1, 0.2, w + 0.1) * S, CFrame = CFrame.new((x + sd * 1.5) * S, (h + 0.1) * S, (tz + w / 2) * S), Color = hex("#4a5590") }, c)
				tz += w + 0.4
			end
		end
		z0 += CH
	end
end

-- One arch's posts and bar (Arch in SeasonScene.tsx), in its state's colour.
local function archParts(t: Tier, z: number, into: Instance)
	local big = t.car ~= nil
	local half = ROAD + (if big then 0.45 else 0.25)
	local tall = if big then 3.4 else 2.7
	local post = hex(POST[t.state])
	local thick = if big then 0.3 else 0.22
	local glow = if t.state == "locked" then nil else hex(STAR[t.state])
	for _, sd in { -1, 1 } do
		-- A chunky post on a footing, with a ball on top.
		part({ Name = "Foot", Size = Vector3.new(thick * 1.8, 0.25, thick * 1.8) * S, CFrame = CFrame.new(sd * half * S, 0.125 * S, z * S), Color = post:Lerp(Color3.new(0, 0, 0), 0.35) }, into)
		part({ Name = "Post", Size = Vector3.new(thick, tall, thick) * S, CFrame = CFrame.new(sd * half * S, tall / 2 * S, z * S), Color = post }, into)
		part({ Name = "Cap", Shape = Enum.PartType.Ball, Size = Vector3.new(thick, thick, thick) * 1.6 * S, CFrame = CFrame.new(sd * half * S, (tall + 0.05) * S, z * S), Color = glow or post, Material = if glow then Enum.Material.Neon else Enum.Material.SmoothPlastic }, into)
	end
	part({ Name = "Bar", Size = Vector3.new(half * 2, if big then 0.26 else 0.18, thick * 0.9) * S, CFrame = CFrame.new(0, (tall - 0.12) * S, z * S), Color = post }, into)
	if glow then
		-- Reached arches glow along the bar's underside.
		part({ Name = "Glow", Size = Vector3.new(half * 2 - thick, 0.05, thick * 0.5) * S, CFrame = CFrame.new(0, (tall - 0.12 - (if big then 0.15 else 0.11)) * S, z * S), Color = glow, Material = Enum.Material.Neon }, into)
	end
end

-- The lit sign as the web's signTex draws it: a navy edge, the tier's colour, the tier number big,
-- the prize under it (a skin swatch, then coins, parts or gems, or the season car's name), and a
-- tick or lock in the corner; the star above it. 128x76 at the size of a small sign.
local function signFrame(t: Tier, parent: Instance): (Frame, UIScale, number)
	local holder = Ui.new("Frame", { Name = `Sign{t.n}`, AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(128, 76), BackgroundTransparency = 1, Visible = false, Parent = parent })
	local scale = Ui.new("UIScale", { Parent = holder }) :: UIScale
	-- A raised block: a solid side in the post's colour under the face, as the menus' cards.
	local bg = hex(BG[t.state])
	Ui.new("Frame", { Name = "Side", Position = UDim2.fromOffset(0, 6), Size = UDim2.fromScale(1, 1), BackgroundColor3 = hex(POST[t.state]):Lerp(NAVY, 0.25), ZIndex = 0, Parent = holder }, { Ui.corner(12), Ui.stroke(3, NAVY) })
	local face = Ui.new("Frame", { Name = "Face", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Ui.WHITE, ZIndex = 1, Parent = holder }, {
		Ui.corner(12),
		Ui.stroke(3, NAVY),
		Ui.gradient(bg:Lerp(Color3.new(1, 1, 1), 0.25):ToHex(), bg:Lerp(Color3.new(0, 0, 0), 0.08):ToHex()),
	})
	Ui.new("Frame", { Name = "Gloss", Position = UDim2.fromOffset(10, 4), Size = UDim2.new(1, -20, 0, 4), BackgroundColor3 = Ui.WHITE, BackgroundTransparency = 0.5, BorderSizePixel = 0, ZIndex = 2, Parent = face }, { Ui.round() })
	local ink = hex(INK[t.state])
	local light = t.state == "got"
	local stroke = if light then 2.5 else nil
	local strokeColor = if light then NAVY else nil
	-- The prize, big and centred on the sign: its picture and amount (a skin's swatch first), or
	-- the season car's name. The tier's number is on the star above (as on the chips below).
	local line = Ui.new("Frame", { Name = "Prize", Position = UDim2.fromOffset(6, 0), Size = UDim2.new(1, -12, 1, 0), BackgroundTransparency = 1, ZIndex = 3, Parent = face }, {
		Ui.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center, VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 5), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	if t.car then
		Ui.text({ Text = t.car, TextSize = 20, TextWrapped = true, TextColor3 = ink, Stroke = stroke, StrokeColor = strokeColor, Size = UDim2.fromScale(1, 0.9), LayoutOrder = 1, Parent = line })
	else
		local text = if t.coins > 0 then short(t.coins) elseif t.parts > 0 then tostring(t.parts) else tostring(t.gems)
		-- As big as fits across the sign: 30 for most, smaller for a swatch and a long amount.
		local swatch = if t.skin then 24 + 5 else 0
		local size = 30
		while size > 18 and swatch + size + 5 + Ui.textWidth(text, size) > 112 do
			size -= 2
		end
		if t.skin then
			local cols = {}
			for h in string.gmatch(t.skin, "#%x%x%x%x?%x?%x?") do
				local ok, c = pcall(Color3.fromHex, h)
				if ok then
					table.insert(cols, c)
				end
			end
			local sw = Ui.new("Frame", { Size = UDim2.fromOffset(24, 24), BackgroundColor3 = cols[1] or hex("#ff4081"), LayoutOrder = 1, Parent = line }, { Ui.round(), Ui.stroke(2, NAVY) })
			if #cols > 1 then
				local keys = {}
				for i, c in cols do
					table.insert(keys, ColorSequenceKeypoint.new((i - 1) / (#cols - 1), c))
				end
				Ui.new("UIGradient", { Color = ColorSequence.new(keys), Rotation = 45, Parent = sw })
			end
		end
		if t.coins > 0 then
			local c = Icons.draw("coin", line, size)
			c.LayoutOrder = 2
		else
			Ui.text({ Text = if t.parts > 0 then "⚙️" else "💎", Body = true, TextSize = size - 4, Size = UDim2.fromOffset(size, size), LayoutOrder = 2, Parent = line })
		end
		Ui.text({ Text = text, TextSize = size, TextColor3 = ink, Stroke = stroke, StrokeColor = strokeColor, Size = UDim2.fromOffset(Ui.textWidth(text, size) + 2, size + 4), LayoutOrder = 3, Parent = line })
	end
	-- The star on top: 1.11 sign heights' worth above the middle, as the web stacks them.
	local big = t.car ~= nil
	local up = if big then 1.25 / 1.66 * 76 else 1.11 / 1.19 * 76
	local starSize = if big then 0.72 * 1.5 / 1.66 * 76 else 0.72 / 1.19 * 76
	Ui.text({ Name = "Star", ZIndex = 4, Text = "★", Body = true, Weight = "heavy", TextSize = starSize * 1.25, TextColor3 = hex(STAR[t.state]), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, -up), Size = UDim2.fromOffset(starSize * 1.3, starSize * 1.3), Parent = holder })
	-- The tier's number in the star's middle (the glyph's body sits a little below its box's).
	Ui.text({ Name = "Tier", ZIndex = 5, Text = tostring(t.n), TextSize = math.floor(starSize * 0.48), TextColor3 = Ui.WHITE, Stroke = 2.5, StrokeColor = NAVY, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, -up + starSize * 0.1), Size = UDim2.fromOffset(starSize, starSize * 0.6), Parent = holder })
	-- How far above the sign's middle its star reaches (for keeping signs apart on screen).
	return holder, scale, up + starSize * 0.6
end

-- The street in `scene` (a frame `height` tall before the HUD's scaling) for `count` tiers.
function PassStreet.new(scene: Frame, height: number, count: number): Street
	local last = FIRST + (count - 1) * GAP
	-- A night sky behind the street: deep blue up top, a violet glow at the horizon, stars.
	local sky = Ui.new("Frame", { Name = "Sky", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Ui.WHITE, BorderSizePixel = 0, ZIndex = 0, Parent = scene }, {
		Ui.gradient("#13205a", "#6a4a9e"),
	})
	for i = 1, 26 do
		local x, y = rnd(i * 7 + 1), rnd(i * 13 + 5) * 0.4
		local big = rnd(i * 3) > 0.8
		Ui.new("Frame", { Name = "StarDot", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(x, y), Size = UDim2.fromOffset(if big then 3 else 2, if big then 3 else 2), BackgroundColor3 = Ui.WHITE, BackgroundTransparency = if big then 0 else 0.35, BorderSizePixel = 0, ZIndex = 0, Parent = sky }, { Ui.round() })
	end
	Ui.new("Frame", { Name = "Moon", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.16, 0.12), Size = UDim2.fromOffset(26, 26), BackgroundColor3 = Color3.fromHex("#fff4cf"), BorderSizePixel = 0, ZIndex = 0, Parent = sky }, { Ui.round() })
	local vf = Ui.new("ViewportFrame", {
		Name = "Street",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ZIndex = 1,
		-- Evening: a soft blue light over everything, the lamps and windows glowing.
		Ambient = Color3.fromRGB(120, 126, 178),
		LightColor = Color3.fromRGB(190, 196, 240),
		LightDirection = Vector3.new(-0.5, -1, 0.7),
		Parent = scene,
	}) :: ViewportFrame
	local cam = Instance.new("Camera")
	cam.FieldOfView = FOV
	cam.Parent = vf
	vf.CurrentCamera = cam
	local world = Instance.new("Model")
	world.Name = "World"
	world.Parent = vf
	buildStreet(world, last)
	-- Pieces of the street shown only near the view, and where they go when they're not.
	local pieces: { { m: Instance, z: number } } = {}
	for _, c in world:GetChildren() do
		local z = c:GetAttribute("Z")
		if type(z) == "number" then
			table.insert(pieces, { m = c, z = z })
		end
	end
	local arches = Instance.new("Model")
	arches.Name = "Arches"
	arches.Parent = world
	local cars = Instance.new("Model")
	cars.Name = "Cars"
	cars.Parent = world
	local overlay = Ui.new("Frame", { Name = "Signs", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 2, Parent = scene })
	local probe = Ui.new("Frame", { Name = "Probe", Size = UDim2.fromOffset(1, 100), BackgroundTransparency = 1, Visible = true, Parent = overlay })
	local signs: { { f: Frame, scale: UIScale, at: Vector3, half: number, h: number, top: number, shown: boolean } } = {}

	local want, at: number? = 0, nil
	local culled = -1e9
	local street = {} :: Street
	street.camera, street.frame = cam, vf

	function street.look(z: number)
		want = z
	end

	function street.setTiers(tiers: { Tier })
		arches:ClearAllChildren()
		for _, s in signs do
			s.f:Destroy()
		end
		table.clear(signs)
		for k, t in tiers do
			local z = FIRST + (k - 1) * GAP
			archParts(t, z, arches)
			local big = t.car ~= nil
			local tall = if big then 3.4 else 2.7
			local f, scale, top = signFrame(t, overlay)
			table.insert(signs, { f = f, scale = scale, at = Vector3.new(0, tall - 0.75, z - 0.08) * S, half = (ROAD + (if big then 0.45 else 0.25)) * S, h = if big then 1.66 else 1.19, top = top, shown = false })
		end
	end

	function street.setCars(mine: any?, carZ: number, prize: any?)
		cars:ClearAllChildren()
		if mine then
			local m = DragStrip.carModel(mine.model, Paint.jobOf(mine), mine.hat, mine.mods, mine.panels, mine.trim, mine.skin, mine.modSkin)
			m.Name = "MyCar"
			m:PivotTo(CFrame.new(LANE * S, 0, carZ * S))
			m.Parent = cars
		end
		if prize then
			local m = DragStrip.carModel(prize.id, { color = prize.colors[1] }, nil, nil, nil, nil, nil, nil)
			m.Name = "SeasonCar"
			m:PivotTo(CFrame.new(-LANE * S, 0, last * S))
			m.Parent = cars
		end
	end

	-- Each frame: ease the camera to the looked-at point, keep the street near it in the
	-- picture, and set every sign where its arch is.
	function street.step(dt: number)
		local a = at or want
		a += (want - a) * math.min(1, dt * 8)
		at = a
		local size = vf.AbsoluteSize
		if size.X < 2 or size.Y < 2 then
			-- Not laid out yet: the panel's own size (its sheet less the padding).
			size = Vector2.new(428, height)
		end
		local k = math.min(1.6, math.max(1, 1.25 / (size.X / size.Y)))
		local from = Vector3.new(math.max(4.4, 3.2 * k), 5 * k, a - 4.5 * k) * S
		local cf = CFrame.lookAt(from, Vector3.new(0, 0.6, a + 6) * S)
		cam.CFrame = cf
		if math.abs(a - culled) > 2 then
			culled = a
			for _, p in pieces do
				local keep = p.z > a - NEAR and p.z < a + FAR
				p.m.Parent = if keep then world else nil
			end
		end
		-- The signs are laid out in the overlay's own units, which the HUD's and the menu's
		-- scaling (UIScales, a CanvasGroup while it moves) turn into pixels. A probe 100 units
		-- tall says exactly how many pixels a unit is now, whatever is scaling it. (Adding up the
		-- ancestors' UIScales missed some in the live game: the signs drifted down and sideways.)
		local unit = probe.AbsoluteSize.Y / 100
		local height = if vf.AbsoluteSize.Y >= 2 and unit > 0 then vf.AbsoluteSize.Y / unit else height
		local w = height * size.X / size.Y
		local t = math.tan(math.rad(FOV) / 2)
		-- Where each sign would go, nearest first. Up the road the arches close in on each other,
		-- so further signs would pile up on the nearer ones (and their stars): a sign is only
		-- shown where it's clear of every nearer one, and once it's big enough to read.
		local placed: { { s: any, x: number, y: number, scale: number, depth: number } } = {}
		for _, s in signs do
			local rel = cf:PointToObjectSpace(s.at)
			local depth = -rel.Z
			if depth < 3 or depth > (FAR + 10) * S then
				s.f.Visible = false
				s.shown = false
			else
				local px = height / 2 / (t * depth)
				-- Centred between the arch's two posts as they look on screen. The camera rides off to
				-- one side, so the near post is bigger and the bar's true middle sits nearer the far
				-- post; a flat sign there looked pushed to one side.
				local function project(v: Vector3): (number, number)
					local r = cf:PointToObjectSpace(v)
					local d = math.max(1, -r.Z)
					local k = height / 2 / (t * d)
					return w / 2 + r.X * k, height / 2 - r.Y * k
				end
				local lx, ly = project(s.at - Vector3.new(s.half, 0, 0))
				local rx, ry = project(s.at + Vector3.new(s.half, 0, 0))
				table.insert(placed, { s = s, x = (lx + rx) / 2, y = (ly + ry) / 2, scale = px * s.h * S / 76, depth = depth })
			end
		end
		table.sort(placed, function(a, b)
			return a.depth < b.depth
		end)
		local boxes: { { number } } = {}
		for _, p in placed do
			local s, x, y, scale = p.s, p.x, p.y, p.scale
			-- The sign's box with its outline and raised side, and the star above it. A sign already
			-- showing keeps its place until it truly touches another (no flicker at the edge).
			local gap = if s.shown then 0 else 6
			local box = { x - (64 + 4) * scale - gap, y - s.top * scale - gap, x + (64 + 4) * scale + gap, y + (38 + 10) * scale + gap }
			local onScreen = box[3] > 0 and box[1] < w and box[4] > 0 and box[2] < height
			local clear = scale >= 0.4
			if clear then
				for _, b in boxes do
					if box[1] < b[3] and box[3] > b[1] and box[2] < b[4] and box[4] > b[2] then
						clear = false
						break
					end
				end
			end
			local show = onScreen and clear
			s.f.Visible = show
			s.shown = show
			if show then
				table.insert(boxes, { box[1] + gap, box[2] + gap, box[3] - gap, box[4] - gap })
				s.f.Position = UDim2.fromOffset(x, y)
				s.scale.Scale = scale
				s.f.ZIndex = 10000 - math.floor(p.depth)
			end
		end
	end

	function street.destroy()
		for _, p in pieces do
			p.m:Destroy()
		end
		vf:Destroy()
		sky:Destroy()
		overlay:Destroy()
	end

	return street
end

return PassStreet
