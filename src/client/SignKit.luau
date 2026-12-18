--!strict
-- Custom signs, built the way real ones are: a steel cabinet with a lit face in the business's own
-- colour, bold outlined letters in its own font, drawn icons standing proud of the face (no emoji),
-- an LED lip under it; extruded channel letters for big building names; menu boards with a header.
--
-- Every builder takes `cf`: the middle of the sign's face, its LookVector pointing out at the
-- people reading it. Parts are built behind that plane (the cabinet) and in front (icons).

local SignText = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("SignText")) :: any

local SignKit = {}

local HALF_PI = math.pi / 2

SignKit.FONTS = {
	lucky = Font.new("rbxasset://fonts/families/LuckiestGuy.json"),
	bangers = Font.new("rbxasset://fonts/families/Bangers.json"),
	denk = Font.new("rbxasset://fonts/families/DenkOne.json"),
	fredoka = Font.new("rbxasset://fonts/families/FredokaOne.json"),
	marker = Font.new("rbxasset://fonts/families/PermanentMarker.json"),
	gotham = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.Heavy),
	michroma = Font.new("rbxasset://fonts/families/Michroma.json"),
	oswald = Font.new("rbxasset://fonts/families/Oswald.json", Enum.FontWeight.Bold),
	body = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Bold),
}

local function C(hex: string): Color3
	return Color3.fromHex(hex)
end

local function part(parent: Instance, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if shape then
		p.Shape = shape
	end
	p.Size = Vector3.new(math.max(0.05, size.X), math.max(0.05, size.Y), math.max(0.05, size.Z))
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.Parent = parent
	return p
end
SignKit.part = part

-- A wedge whose triangle lies flat in the sign's plane (x across, y up), `t` thick: its square
-- corner at the given corner ("tl", "tr", "bl", "br" of its w x h box).
local function tri(parent: Instance, cf: CFrame, w: number, h: number, t: number, corner: string, color: Color3, material: Enum.Material?): WedgePart
	local p = Instance.new("WedgePart")
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	-- A wedge's square corner is at its bottom back (+Z, -Y); its triangle is in Y-Z. Turned about
	-- Y the triangle's Z runs across the sign; flipped about Z its square corner goes to the top.
	local top = corner == "tl" or corner == "tr"
	local right = corner == "tr" or corner == "br"
	local turn = CFrame.Angles(0, if right then HALF_PI else -HALF_PI, 0)
	p.Size = Vector3.new(math.max(0.05, t), math.max(0.05, h), math.max(0.05, w))
	p.CFrame = cf * (if top then CFrame.Angles(0, 0, math.pi) * CFrame.Angles(0, if right then -HALF_PI else HALF_PI, 0) else turn)
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.Parent = parent
	return p
end
SignKit.tri = tri

-- A bar between two points in the sign's frame (x, y), `w` wide, `t` thick, at depth z.
local function strip(parent: Instance, cf: CFrame, x0: number, y0: number, x1: number, y1: number, w: number, t: number, z: number, color: Color3, material: Enum.Material?): Part
	local dx, dy = x1 - x0, y1 - y0
	local L = math.sqrt(dx * dx + dy * dy)
	return part(parent, Vector3.new(L, w, t), cf * CFrame.new((x0 + x1) / 2, (y0 + y1) / 2, z) * CFrame.Angles(0, 0, math.atan2(dy, dx)), color, material)
end
SignKit.strip = strip

-- A disc facing the reader, `d` across, `t` thick, at (x, y, z).
local function disc(parent: Instance, cf: CFrame, x: number, y: number, z: number, d: number, t: number, color: Color3, material: Enum.Material?): Part
	return part(parent, Vector3.new(t, d, d), cf * CFrame.new(x, y, z) * CFrame.Angles(0, HALF_PI, 0), color, material, Enum.PartType.Cylinder)
end
SignKit.disc = disc

-- A rod along x (a hot dog, a bun): a cylinder with round ends, `d` thick, `L` long overall.
local function capsule(parent: Instance, cf: CFrame, x: number, y: number, z: number, L: number, d: number, color: Color3, rot: number?)
	local f = cf * CFrame.new(x, y, z) * CFrame.Angles(0, 0, rot or 0)
	part(parent, Vector3.new(math.max(0.05, L - d), d, d), f, color, Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
	for _, e in { -1, 1 } do
		part(parent, Vector3.one * d, f * CFrame.new(e * (L - d) / 2, 0, 0), color, Enum.Material.SmoothPlastic, Enum.PartType.Ball)
	end
end

-- ---- Icons: drawn from parts, `s` tall, centred on (0, 0) of `cf`, standing out toward the reader.

local ICONS: { [string]: (Instance, CFrame, number) -> () } = {}

-- A basketball: an orange disc, its black seams.
ICONS.ball = function(m, cf, s)
	local BLACK = C("#1b1b1b")
	disc(m, cf, 0, 0, -0.06, s, 0.12, C("#ee6a1c"))
	local z = -0.14
	strip(m, cf, 0, -s * 0.47, 0, s * 0.47, s * 0.05, 0.03, z, BLACK)
	strip(m, cf, -s * 0.47, 0, s * 0.47, 0, s * 0.05, 0.03, z, BLACK)
	for _, e in { -1, 1 } do
		local r = s * 0.36
		local cx = e * s * 0.62
		local last: { number }? = nil
		for q = 0, 4 do
			local a = -0.95 + q * 0.475
			local pt = { cx - e * math.cos(a) * r, math.sin(a) * r }
			if last then
				strip(m, cf, last[1], last[2], pt[1], pt[2], s * 0.05, 0.03, z, BLACK)
			end
			last = pt
		end
	end
end

-- A hot dog: the sausage with mustard in a soft bun.
ICONS.dog = function(m, cf, s)
	capsule(m, cf, 0, -s * 0.08, -0.12, s * 1.05, s * 0.4, C("#e3a857"))
	capsule(m, cf, 0, s * 0.06, -0.3, s * 1.25, s * 0.24, C("#b6442a"))
	for q = 0, 5 do
		local x0 = -s * 0.42 + q * s * 0.15
		strip(m, cf, x0, s * 0.1, x0 + s * 0.15, s * (if q % 2 == 0 then 0.0 else 0.12), s * 0.06, 0.04, -0.44, C("#ffd21f"))
	end
end

-- A pizza slice: cheese with its crust along the top, pepperoni on it.
ICONS.pizza = function(m, cf, s)
	local w, h = s * 0.95, s * 0.95
	for _, c in { "tl", "tr" } do
		tri(m, cf * CFrame.new((if c == "tl" then 1 else -1) * w / 4, -s * 0.04, -0.06), w / 2, h, 0.1, c, C("#f7c548"))
	end
	capsule(m, cf, 0, h / 2 - s * 0.02, -0.14, w * 1.04, s * 0.17, C("#c8802e"))
	for _, p in { { -0.16, 0.18 }, { 0.17, 0.2 }, { 0, -0.1 } } do
		disc(m, cf, s * p[1], s * p[2], -0.15, s * 0.17, 0.05, C("#b7281f"))
	end
end

-- Fries: a red carton with golden fries standing out of it.
ICONS.fries = function(m, cf, s)
	for q = 0, 6 do
		local x = -s * 0.27 + q * s * 0.09
		local tall = s * (0.32 + ((q * 37) % 5) * 0.035)
		strip(m, cf, x, -s * 0.05, x + (q - 3) * s * 0.02, tall, s * 0.07, 0.08, -0.04, C("#ffc93c"))
	end
	part(m, Vector3.new(s * 0.72, s * 0.55, 0.12), cf * CFrame.new(0, -s * 0.2, -0.14), C("#d62828"))
	part(m, Vector3.new(s * 0.72, s * 0.08, 0.04), cf * CFrame.new(0, -s * 0.02, -0.22), C("#ffd166"))
	tri(m, cf * CFrame.new(-s * 0.39, -s * 0.2, -0.14), s * 0.06, s * 0.55, 0.12, "tr", C("#d62828"))
	tri(m, cf * CFrame.new(s * 0.39, -s * 0.2, -0.14), s * 0.06, s * 0.55, 0.12, "tl", C("#d62828"))
end

-- Popcorn: a striped bucket heaped with kernels (they sit on its rim, touching).
ICONS.popcorn = function(m, cf, s)
	local top = s * 0.12
	part(m, Vector3.new(s * 0.66, s * 0.62, 0.12), cf * CFrame.new(0, top - s * 0.31, -0.1), C("#c1121f"))
	for _, x in { -0.18, 0.06 } do
		part(m, Vector3.new(s * 0.12, s * 0.62, 0.04), cf * CFrame.new(s * x + s * 0.06, top - s * 0.31, -0.18), C("#fdf0d5"))
	end
	for _, b in { { -0.24, 0.04 }, { -0.08, 0.1 }, { 0.08, 0.08 }, { 0.24, 0.03 }, { -0.16, 0.2 }, { 0.02, 0.24 }, { 0.17, 0.19 } } do
		part(m, Vector3.one * s * 0.2, cf * CFrame.new(s * b[1], top + s * b[2], -0.12), C("#fff3c4"), Enum.Material.SmoothPlastic, Enum.PartType.Ball)
	end
end

-- Nachos: chips fanned on a tray with a blob of cheese.
ICONS.nachos = function(m, cf, s)
	local chip = C("#f4b942")
	-- Chips: triangles standing point up, fanned behind the tray's lip.
	for q, c in { { -0.26, 0.5, -0.06 }, { 0, 0.62, -0.1 }, { 0.26, 0.5, -0.06 } } do
		local h = s * c[2]
		local w = s * 0.36
		local f = cf * CFrame.new(s * c[1], -s * 0.18 + h / 2, c[3] - q * 0.015)
		for _, k in { "br", "bl" } do
			tri(m, f * CFrame.new((if k == "br" then -1 else 1) * w / 4, 0, 0), w / 2, h, 0.06, k, chip)
		end
	end
	-- The tray: a red and white paper boat.
	part(m, Vector3.new(s * 0.92, s * 0.24, 0.12), cf * CFrame.new(0, -s * 0.3, -0.2), C("#d62828"))
	part(m, Vector3.new(s * 0.92, s * 0.06, 0.04), cf * CFrame.new(0, -s * 0.22, -0.28), Color3.new(1, 1, 1))
	-- Cheese over the chips, dripping over the lip.
	part(m, Vector3.new(s * 0.56, s * 0.2, 0.12), cf * CFrame.new(0, -s * 0.12, -0.2), C("#ffd21f"), Enum.Material.SmoothPlastic, Enum.PartType.Ball)
	for _, x in { -0.16, 0.12 } do
		part(m, Vector3.new(s * 0.08, s * 0.16, 0.06), cf * CFrame.new(s * x, -s * 0.24, -0.3), C("#ffd21f"), Enum.Material.SmoothPlastic, Enum.PartType.Ball)
	end
end

-- An ice cream cone: two scoops and a cherry, each resting on the one below.
ICONS.cone = function(m, cf, s)
	local w, h = s * 0.42, s * 0.56
	for _, c in { "tl", "tr" } do
		tri(m, cf * CFrame.new((if c == "tl" then 1 else -1) * w / 4, -s * 0.5 + h / 2, -0.08), w / 2, h, 0.1, c, C("#d9a05b"))
	end
	part(m, Vector3.new(s * 0.44, s * 0.38, 0.14), cf * CFrame.new(0, -s * 0.5 + h + s * 0.08, -0.14), C("#ff8fab"), Enum.Material.SmoothPlastic, Enum.PartType.Ball)
	part(m, Vector3.new(s * 0.38, s * 0.32, 0.14), cf * CFrame.new(0, -s * 0.5 + h + s * 0.34, -0.16), C("#fff6e5"), Enum.Material.SmoothPlastic, Enum.PartType.Ball)
	part(m, Vector3.one * s * 0.12, cf * CFrame.new(s * 0.02, -s * 0.5 + h + s * 0.54, -0.2), C("#d00000"), Enum.Material.SmoothPlastic, Enum.PartType.Ball)
end

-- A soda cup: lid, straw, a stripe round it.
ICONS.cup = function(m, cf, s)
	local h = s * 0.72
	local b = -s * 0.45
	part(m, Vector3.new(s * 0.46, h, 0.12), cf * CFrame.new(0, b + h / 2, -0.08), C("#1e88e5"))
	for _, e in { -1, 1 } do
		tri(m, cf * CFrame.new(e * s * 0.26, b + h / 2, -0.08), s * 0.06, h, 0.12, if e < 0 then "tr" else "tl", C("#1e88e5"))
	end
	part(m, Vector3.new(s * 0.5, s * 0.12, 0.04), cf * CFrame.new(0, b + h * 0.55, -0.16), Color3.new(1, 1, 1))
	part(m, Vector3.new(s * 0.62, s * 0.08, 0.16), cf * CFrame.new(0, b + h + s * 0.04, -0.08), Color3.new(1, 1, 1))
	strip(m, cf, s * 0.04, b + h + s * 0.06, s * 0.2, b + h + s * 0.42, s * 0.07, 0.06, -0.1, C("#e53935"))
end

-- A jersey: body, sleeves, the V of its neck and a number.
ICONS.jersey = function(m, cf, s)
	local col, trim = C("#14213d"), C("#ff7a00")
	part(m, Vector3.new(s * 0.56, s * 0.76, 0.1), cf * CFrame.new(0, -s * 0.06, -0.08), col)
	for _, e in { -1, 1 } do
		strip(m, cf, e * s * 0.26, s * 0.26, e * s * 0.46, s * 0.02, s * 0.2, 0.1, -0.08, col)
		strip(m, cf, e * s * 0.2, -s * 0.44, e * s * 0.2, s * 0.3, s * 0.05, 0.04, -0.15, trim)
	end
	tri(m, cf * CFrame.new(-s * 0.06, s * 0.25, -0.15), s * 0.12, s * 0.14, 0.04, "tr", trim)
	tri(m, cf * CFrame.new(s * 0.06, s * 0.25, -0.15), s * 0.12, s * 0.14, 0.04, "tl", trim)
	local n = part(m, Vector3.new(s * 0.32, s * 0.36, 0.04), cf * CFrame.new(0, -s * 0.1, -0.14), col)
	n.Transparency = 1
	SignKit.label(n, "7", trim, SignKit.FONTS.lucky, Color3.new(1, 1, 1), Enum.NormalId.Front)
end

-- A ticket: orange stub with a torn perforation and a star.
ICONS.ticket = function(m, cf, s)
	local w, h = s * 1.1, s * 0.56
	local face = C("#ff9f1c")
	part(m, Vector3.new(w - h * 0.3, h, 0.1), cf * CFrame.new(0, 0, -0.08), face)
	for _, e in { -1, 1 } do
		disc(m, cf, e * (w / 2 - h * 0.18), 0, -0.08, h * 0.62, 0.1, face)
	end
	for q = 0, 4 do
		part(m, Vector3.new(s * 0.04, h * 0.12, 0.04), cf * CFrame.new(w * 0.22, -h * 0.4 + q * h * 0.2, -0.15), Color3.new(1, 1, 1))
	end
	local t = part(m, Vector3.new(w * 0.5, h * 0.8, 0.04), cf * CFrame.new(-w * 0.08, 0, -0.15), face)
	t.Transparency = 1
	SignKit.label(t, "★", Color3.new(1, 1, 1), SignKit.FONTS.lucky, C("#8a3b00"), Enum.NormalId.Front)
end

-- A person (restrooms): head, body, legs; `dress` for the women's sign.
local function person(m: Instance, cf: CFrame, s: number, dress: boolean)
	local W = Color3.new(1, 1, 1)
	part(m, Vector3.new(0.08, s * 0.2, s * 0.2), cf * CFrame.new(0, s * 0.38, -0.08) * CFrame.Angles(0, HALF_PI, 0), W, Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
	if dress then
		part(m, Vector3.new(s * 0.2, s * 0.2, 0.08), cf * CFrame.new(0, s * 0.14, -0.08), W)
		for _, c in { "br", "bl" } do
			tri(m, cf * CFrame.new((if c == "br" then -1 else 1) * s * 0.13, -s * 0.06, -0.08), s * 0.07, s * 0.22, 0.08, if c == "br" then "tr" else "tl", W)
		end
		part(m, Vector3.new(s * 0.2, s * 0.22, 0.08), cf * CFrame.new(0, -s * 0.06, -0.08), W)
	else
		part(m, Vector3.new(s * 0.28, s * 0.36, 0.08), cf * CFrame.new(0, s * 0.06, -0.08), W)
	end
	for _, e in { -1, 1 } do
		part(m, Vector3.new(s * 0.08, s * 0.3, 0.08), cf * CFrame.new(e * s * 0.07, -s * 0.31, -0.08), W)
		part(m, Vector3.new(s * 0.07, s * 0.3, 0.08), cf * CFrame.new(e * s * (if dress then 0.14 else 0.18), s * 0.06, -0.08), W)
	end
end
ICONS.man = function(m, cf, s)
	person(m, cf, s, false)
end
ICONS.woman = function(m, cf, s)
	person(m, cf, s, true)
end
ICONS.both = function(m, cf, s)
	person(m, cf * CFrame.new(-s * 0.24, 0, 0), s, false)
	part(m, Vector3.new(s * 0.04, s * 0.9, 0.06), cf * CFrame.new(0, 0, -0.08), Color3.new(1, 1, 1))
	person(m, cf * CFrame.new(s * 0.24, 0, 0), s, true)
end

-- An arrow pointing along +x (turn the cf for others).
ICONS.arrow = function(m, cf, s)
	local W = Color3.new(1, 1, 1)
	part(m, Vector3.new(s * 0.6, s * 0.18, 0.08), cf * CFrame.new(-s * 0.12, 0, -0.08), W)
	strip(m, cf, s * 0.04, s * 0.26, s * 0.34, 0, s * 0.17, 0.08, -0.08, W)
	strip(m, cf, s * 0.04, -s * 0.26, s * 0.34, 0, s * 0.17, 0.08, -0.08, W)
end

-- Arrows as the reader sees them (a face's +x is the reader's left).
ICONS.left = ICONS.arrow
ICONS.right = function(m, cf, s)
	ICONS.arrow(m, cf * CFrame.Angles(0, 0, math.pi), s)
end
ICONS.up = function(m, cf, s)
	ICONS.arrow(m, cf * CFrame.Angles(0, 0, HALF_PI), s)
end

-- A sign's frame at `pos` facing `look` (flat), built without CFrame.lookAt.
function SignKit.facing(pos: Vector3, look: Vector3): CFrame
	local L = Vector3.new(look.X, 0, look.Z).Unit
	local up = Vector3.new(0, 1, 0)
	return CFrame.fromMatrix(pos, up:Cross(-L), up)
end

function SignKit.icon(m: Instance, cf: CFrame, s: number, kind: string)
	local f = ICONS[kind]
	if f then
		f(m, cf, s)
	end
end

-- ---- Words -------------------------------------------------------------------------------------

-- A label filling a face of `p`: scaled to fit, outlined when `stroke` is given.
function SignKit.label(p: BasePart, text: string, color: Color3, font: Font?, stroke: Color3?, face: Enum.NormalId?, ppu: number?): TextLabel
	local g = Instance.new("SurfaceGui")
	g.Face = face or Enum.NormalId.Front
	g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	local h = if face == Enum.NormalId.Top or face == Enum.NormalId.Bottom then p.Size.Z else p.Size.Y
	g.PixelsPerStud = ppu or math.clamp(110 / math.max(h, 0.1), 10, 60)
	g.LightInfluence = 0
	g.MaxDistance = 900
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.BorderSizePixel = 0
	l.Size = UDim2.fromScale(1, 1)
	l.Text = text
	l.TextScaled = true
	l.TextColor3 = color
	l.FontFace = font or SignKit.FONTS.lucky
	local outline = 0
	if stroke then
		local st = Instance.new("UIStroke")
		outline = math.max(2, h * g.PixelsPerStud * 0.045)
		st.Thickness = outline
		st.Color = stroke
		st.LineJoinMode = Enum.LineJoinMode.Round
		st.Parent = l
	end
	-- A clear margin round the words and their outline, the capitals in the middle (shared/SignText).
	local w = if face == Enum.NormalId.Left or face == Enum.NormalId.Right then p.Size.Z else p.Size.X
	local px, py = SignText.inset(w * g.PixelsPerStud, h * g.PixelsPerStud, 0.1, outline)
	local pad = Instance.new("UIPadding")
	pad.PaddingTop, pad.PaddingBottom = UDim.new(0, py), UDim.new(0, py)
	pad.PaddingLeft, pad.PaddingRight = UDim.new(0, px), UDim.new(0, px)
	pad.Parent = l
	SignText.centre(l)
	l.Parent = g
	g.Parent = p
	return l
end

-- ---- Cabinets ----------------------------------------------------------------------------------

export type Cabinet = {
	text: string,
	font: Font?,
	tc: Color3?, -- letters
	ts: Color3?, -- their outline
	face: Color3, -- the lit face
	can: Color3?, -- the cabinet and its rim
	sub: string?, -- a smaller line under the name
	subc: Color3?,
	icon: string?, -- drawn at both ends (iconL / iconR to differ)
	iconL: string?,
	iconR: string?,
	round: boolean?, -- capsule ends
	glow: Color3?, -- an LED lip under the cabinet
	both: boolean?, -- lettered on the back too (a blade sign)
	depth: number?,
}

-- One side's face: the lit panel, its soft shading, the words; icons stand in front of it.
local function side(m: Instance, cf: CFrame, w: number, h: number, o: Cabinet, rim: number)
	local fw, fh = w - rim * 2, h - rim * 2
	local face = part(m, Vector3.new(fw - (if o.round then 0 else 0), fh, 0.08), cf * CFrame.new(0, 0, -0.02), o.face)
	if o.round then
		for _, e in { -1, 1 } do
			disc(m, cf, e * (fw / 2), 0, -0.02, fh, 0.08, o.face)
		end
	end
	-- Soft light across the face: a gradient from bright at the top to the colour at the bottom.
	local g = Instance.new("SurfaceGui")
	g.Face = Enum.NormalId.Front
	g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	g.PixelsPerStud = math.clamp(120 / fh, 10, 60)
	g.LightInfluence = 0
	g.MaxDistance = 900
	local back = Instance.new("Frame")
	back.BorderSizePixel = 0
	back.Size = UDim2.fromScale(1, 1)
	back.BackgroundColor3 = o.face
	local grad = Instance.new("UIGradient")
	grad.Rotation = 90
	local hh, ss, vv = o.face:ToHSV()
	grad.Color = ColorSequence.new(Color3.fromHSV(hh, ss * 0.85, math.min(1, vv * 1.18)), Color3.fromHSV(hh, ss, vv * 0.86))
	grad.Parent = back
	back.Parent = g
	g.Parent = face
	-- The words on their own clear panel between the icons (and the smaller line under them).
	local il = if o.iconL or o.icon then fh * 1.02 else 0
	local ir = if o.iconR or o.icon then fh * 1.02 else 0
	local tw = fw - il - ir
	local subH = if o.sub then fh * 0.3 else 0
	-- (A face's +x is the reader's left: SurfaceGui words run from +x to -x seen from in front.)
	local words = part(m, Vector3.new(tw, fh - subH, 0.05), cf * CFrame.new((ir - il) / 2, subH / 2, -0.07), o.face)
	words.Transparency = 1
	words.Name = "SignWords"
	local l = SignKit.label(words, o.text, o.tc or Color3.new(1, 1, 1), o.font or SignKit.FONTS.lucky, o.ts, Enum.NormalId.Front)
	local _ = l
	if o.sub then
		local sp = part(m, Vector3.new(tw, subH, 0.05), cf * CFrame.new((ir - il) / 2, -fh / 2 + subH / 2, -0.07), o.face)
		sp.Transparency = 1
		sp.Name = "SignSub"
		SignKit.label(sp, o.sub, o.subc or Color3.new(1, 1, 1), SignKit.FONTS.body, nil, Enum.NormalId.Front)
	end
	face:SetAttribute("Sign", o.text)
	local s = fh * 0.82
	local L, R = o.iconL or o.icon, o.iconR or o.icon
	if L then
		SignKit.icon(m, cf * CFrame.new(fw / 2 - il / 2 - fh * 0.04, 0, -0.04), s, L)
	end
	if R then
		SignKit.icon(m, cf * CFrame.new(-fw / 2 + ir / 2 + fh * 0.04, 0, -0.04), s, R)
	end
	return face
end

-- A cabinet sign `w` x `h`: returns its front face part.
function SignKit.cabinet(m: Instance, cf: CFrame, w: number, h: number, o: Cabinet): Part
	local d = o.depth or math.clamp(h * 0.22, 0.4, 1.2)
	local can = o.can or C("#1b1f27")
	local rim = math.clamp(h * 0.07, 0.12, 0.45)
	local mid = cf * CFrame.new(0, 0, d / 2)
	if o.round then
		part(m, Vector3.new(w - h, h, d), mid, can, Enum.Material.Metal)
		for _, e in { -1, 1 } do
			disc(m, mid, e * (w - h) / 2, 0, 0, h, d, can, Enum.Material.Metal)
		end
	else
		part(m, Vector3.new(w, h, d), mid, can, Enum.Material.Metal)
	end
	local inner = if o.round then w - h + (h - rim * 2) else w
	local front = side(m, cf, if o.round then w - h + rim * 2 else w, h, o, rim)
	local _ = inner
	if o.both then
		side(m, cf * CFrame.new(0, 0, d) * CFrame.Angles(0, math.pi, 0), if o.round then w - h + rim * 2 else w, h, o, rim)
	end
	if o.glow then
		local lip = part(m, Vector3.new((if o.round then w - h else w) * 0.86, 0.1, 0.1), cf * CFrame.new(0, -h / 2 - 0.02, d * 0.25), o.glow, Enum.Material.Neon)
		lip.Name = "SignLip"
	end
	return front
end

-- Rods from a sign's top up to height `top` (its own frame: y up), hanging it from a ceiling.
function SignKit.hang(m: Instance, cf: CFrame, w: number, h: number, top: number, color: Color3?)
	local col = color or C("#2b2f36")
	for _, e in { -1, 1 } do
		local x = e * w * 0.32
		local y0 = h / 2
		part(m, Vector3.new(top - y0, 0.1, 0.1), cf * CFrame.new(x, (y0 + top) / 2, 0.2) * CFrame.Angles(0, 0, HALF_PI), col, Enum.Material.Metal, Enum.PartType.Cylinder)
		part(m, Vector3.new(0.3, 0.1, 0.3), cf * CFrame.new(x, top - 0.05, 0.2), col, Enum.Material.Metal)
	end
end

-- A blade sign out from a wall: a lettered both-sides cabinet on a bracket arm. `cf`: the sign's
-- middle, its LookVector along the wall; the wall at +x of it by `reach`.
function SignKit.blade(m: Instance, cf: CFrame, w: number, h: number, reach: number, o: Cabinet)
	local d = o.depth or 0.5
	o.both = true
	o.depth = d
	SignKit.cabinet(m, cf * CFrame.new(0, 0, -d / 2), w, h, o)
	local col = o.can or C("#1b1f27")
	local y = h / 2 + 0.25
	part(m, Vector3.new(w / 2 + reach, 0.22, 0.22), cf * CFrame.new(reach / 2 + w / 4, y, 0), col, Enum.Material.Metal)
	part(m, Vector3.new(0.2, 1.4, 1.1), cf * CFrame.new(w / 2 + reach, y - 0.3, 0), col, Enum.Material.Metal)
	for _, e in { -0.3, 0.3 } do
		part(m, Vector3.new(0.06, 0.4, 0.06), cf * CFrame.new(e * w, h / 2 + 0.1, 0), col, Enum.Material.Metal)
	end
	strip(m, cf, w / 2 + reach - 0.1, -h / 2 + 0.3, w * 0.1, y - 0.05, 0.14, 0.14, 0, col, Enum.Material.Metal)
end

-- ---- Channel letters ---------------------------------------------------------------------------

export type Letters = {
	font: Font?,
	tc: Color3, -- the letters' faces
	ts: Color3?, -- an outline round the faces
	side: Color3, -- their returns (sides), darker
	layers: number?,
	step: number?, -- depth of each layer
	raceway: Color3?, -- a bar behind the letters they're mounted on
}

-- A word in raised channel letters, `w` x `h`: stacked copies of it, the back ones in the side
-- colour, read as solid letters with depth from any angle in front.
function SignKit.letters(m: Instance, cf: CFrame, w: number, h: number, text: string, o: Letters)
	local n = o.layers or 6
	local step = o.step or math.clamp(h * 0.025, 0.04, 0.12)
	for k = n - 1, 0, -1 do
		local p = part(m, Vector3.new(w, h, 0.05), cf * CFrame.new(0, 0, k * step), o.side)
		p.Transparency = 1
		local l = SignKit.label(p, text, if k == 0 then o.tc else o.side, o.font, if k == 0 then (o.ts or o.side) else o.side, Enum.NormalId.Front)
		l.LineHeight = 0.9
		if k == 0 then
			p.Name = "SignFace"
		end
	end
	if o.raceway then
		part(m, Vector3.new(w * 0.94, h * 0.16, 0.35), cf * CFrame.new(0, 0, n * step + 0.2), o.raceway, Enum.Material.Metal)
	end
end

-- ---- Menu boards -------------------------------------------------------------------------------

-- A lit menu board: a framed dark panel, the stand's name on a header band in its colour, the
-- menu in two columns with a round coloured tag by each line.
function SignKit.menu(m: Instance, cf: CFrame, w: number, h: number, title: string, items: { string }, o: { band: Color3, tag: Color3, font: Font?, frame: Color3? })
	local frame = o.frame or C("#2b2f36")
	part(m, Vector3.new(w, h, 0.25), cf * CFrame.new(0, 0, 0.125), frame, Enum.Material.Metal)
	local fw, fh = w - 0.3, h - 0.3
	part(m, Vector3.new(fw, fh, 0.06), cf * CFrame.new(0, 0, -0.02), C("#15171c"))
	local bandH = fh * 0.26
	local band = part(m, Vector3.new(fw - 0.02, bandH - 0.02, 0.06), cf * CFrame.new(0, fh / 2 - bandH / 2, -0.06), o.band)
	local tl = SignKit.label(band, title, Color3.new(1, 1, 1), o.font or SignKit.FONTS.lucky, C("#14171a"), Enum.NormalId.Front)
	local _ = tl
	local rows = math.ceil(#items / 2)
	local rowH = (fh - bandH) * 0.86 / rows
	local top = fh / 2 - bandH - (fh - bandH) * 0.07
	for i, item in items do
		local col = (i - 1) % 2
		local row = (i - 1) // 2
		-- (Reader's left is the face's +x.)
		local x0 = fw / 2 - fw * 0.05 - col * fw * 0.48
		local y = top - (row + 0.5) * rowH
		disc(m, cf, x0 - rowH * 0.2, y, -0.06, rowH * 0.36, 0.05, o.tag, Enum.Material.Neon)
		local cw = fw * 0.4
		local cell = part(m, Vector3.new(cw, rowH * 0.8, 0.05), cf * CFrame.new(x0 - rowH * 0.45 - cw / 2, y, -0.07), C("#15171c"))
		cell.Transparency = 1
		local l = SignKit.label(cell, item, C("#fff1cf"), SignKit.FONTS.body, nil, Enum.NormalId.Front)
		l.TextXAlignment = Enum.TextXAlignment.Left -- signtext: a menu's list reads from its tags
		-- Every line the same size: the longest one's fit, not each scaled on its own.
		l.TextScaled = false
		l.TextSize = math.floor(rowH * 0.8 * 0.62 * (cell:FindFirstChildOfClass("SurfaceGui") :: SurfaceGui).PixelsPerStud)
	end
end

return SignKit
