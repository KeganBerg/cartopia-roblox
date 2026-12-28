--!strict
-- The globe on the Globe Tower's crown (the landmark a merged block of level 10 houses becomes:
-- "landmark:globe", the web game's scene/GlobeTower.tsx), drawn again for Roblox.
--
-- On the web it's a desk globe held at a tilt in a gold meridian: deep blue seas and gold land
-- (a canvas picture), ringed by a lit band reading DAILY GLOBE ★ all the way round, turning
-- slowly. The model build keeps its shapes but not its pictures: the globe came out a plain dark
-- ball, and the band's lettering, put on one face of the band's bounding box, hung over the globe
-- as a flat strip (Kegan, 2026-12-18: "What the heck is this").
--
-- Builder calls GlobeCrown.dress on the model once it's built (every copy is cloned from it):
--   the globe ball gets the web's sea blue, with the web map's continents laid on it as gold
--   lenses that hug its curve (GlobeCrown.lands);
--   the band becomes a ring of GlobeCrown.SEGMENTS lit panels, the lettering running round them
--   as one strip (each panel shows its slice of it);
--   the globe, its land, the band and its spokes turn together about the globe's tilted axis
--   (client/GlobeSpin), as the web's do.
--
-- Plain arithmetic in GlobeCrown.lands / GlobeCrown.band, so tests and the preview can use them.
-- Frames: the globe's own (its middle at the origin, y up its tilted axis), in studs.

local GlobeCrown = {}

GlobeCrown.R = 12 -- the globe's radius (the web's R = 1.2 at 10 studs a unit)
GlobeCrown.BAND = 15 -- the lit band's radius
GlobeCrown.BAND_H = 2.6 -- its height (between its two gold trims)
GlobeCrown.SEGMENTS = 32 -- panels round the band
GlobeCrown.REPEAT = 4 -- times the lettering runs round it, as the web's ring
GlobeCrown.TEXT = "DAILY GLOBE  ★"
GlobeCrown.RELIEF = 0.22 -- how far the land stands proud of the sea
GlobeCrown.SEA = "#1d4f8f"
GlobeCrown.LAND = "#e8b84a"
GlobeCrown.NAVY = "#14243b"
GlobeCrown.LETTERS = "#ffd66b"
-- How far the globe (with its meridian and pins) is lifted on a taller bronze stem. The web's sits
-- about 2 studs over the crown's piers, fine from its overhead camera, but from the street the
-- crown's near edge hid its lower third and it looked sunk into the tower (Kegan, 2026-12-18).
GlobeCrown.LIFT = 7
GlobeCrown.BRONZE = "#8a6a2a"
GlobeCrown.GOLD = "#d9a83a"

-- The web's map: blobs (x, y, rx, ry) on a 512 x 256 picture wrapped round the sphere.
GlobeCrown.MAP = {
	{ 95, 70, 46, 30 }, { 120, 95, 30, 26 }, { 75, 55, 30, 16 }, { 140, 135, 14, 12 }, -- north America
	{ 165, 175, 22, 36 }, { 155, 150, 18, 16 }, -- south America
	{ 265, 70, 26, 18 }, { 290, 60, 24, 14 }, -- Europe
	{ 275, 140, 30, 44 }, { 295, 115, 22, 20 }, -- Africa
	{ 355, 65, 60, 28 }, { 400, 90, 36, 24 }, { 370, 110, 18, 16 }, -- Asia
	{ 430, 175, 26, 18 }, -- Australia
} :: { { number } }
-- (The web's last blob, the ice in the south, spans the whole picture: a cap round the pole.)
GlobeCrown.ICE = 0.3 -- its angular radius from the south pole, radians

export type Lens = {
	at: { number }, -- its middle
	east: { number }, -- its axes: across (east), up (north), out (the globe's normal)
	north: { number },
	out: { number },
	size: { number }, -- across, up, through (the lens's full extents)
}

local function v(x: number, y: number, z: number): { number }
	return { x, y, z }
end

-- How much of a lens with half-width a and depth t, its outer face meeting the sphere's curve at
-- its middle and RELIEF proud of it, shows above the sea: the fraction of a at which the two
-- surfaces cross. (Ellipse drop t(1 - sqrt(1 - u²)) less the sphere's R - sqrt(R² - a²u²).)
local function shows(a: number, t: number): number
	local R, e = GlobeCrown.R, GlobeCrown.RELIEF
	local lo, hi = 0, 1
	for _ = 1, 30 do
		local u = (lo + hi) / 2
		local drop = t * (1 - math.sqrt(1 - u * u)) - (R - math.sqrt(R * R - a * a * u * u))
		if drop < e then
			lo = u
		else
			hi = u
		end
	end
	return lo
end

-- One lens of land: half-extents across (ew) and up (ns) on the sphere, at (lat, lon). Its depth
-- makes its outer face as curved as the globe at its middle (t = a² / R), and it's grown until the
-- part showing over the sea is the size asked for.
local function lens(lat: number, lon: number, ew: number, ns: number): Lens
	local R = GlobeCrown.R
	local cl, sl, co, so = math.cos(lat), math.sin(lat), math.cos(lon), math.sin(lon)
	local out = v(cl * co, sl, cl * so)
	local east = v(-so, 0, co)
	local north = v(-sl * co, cl, -sl * so)
	local k = 1
	local a, b, t = ew, ns, 0
	for _ = 1, 12 do
		a, b = ew * k, ns * k
		t = math.min(a * b / R, R * 0.9)
		local u = shows(math.sqrt(a * b), t)
		k = 1 / math.max(u, 0.3)
	end
	local d = R + GlobeCrown.RELIEF - t
	return { at = v(out[1] * d, out[2] * d, out[3] * d), east = east, north = north, out = out, size = { a * 2, b * 2, t * 2 } }
end

-- The land as lenses, in the globe's frame (+x faces lon 0; the web's map starts at lon -180).
function GlobeCrown.lands(): { Lens }
	local R = GlobeCrown.R
	local out = {}
	for _, m in GlobeCrown.MAP do
		local x, y, rx, ry = m[1], m[2], m[3], m[4]
		local lat = (0.5 - y / 256) * math.pi
		local lon = (x / 512) * 2 * math.pi - math.pi
		-- The picture's half-widths as arcs on the sphere (east-west shrinks towards the poles).
		local ew = R * math.cos(lat) * (rx / 512) * 2 * math.pi
		local ns = R * (ry / 256) * math.pi
		table.insert(out, lens(lat, lon, ew, ns))
	end
	local ice = R * math.sin(GlobeCrown.ICE)
	table.insert(out, lens(-math.pi / 2 + 1e-3, 0, ice, ice))
	return out
end

-- The band's panels: { middle, outward, its width }, a regular polygon whose flats sit on the
-- band's radius, in the globe's frame.
function GlobeCrown.band(): { { at: { number }, out: { number }, w: number } }
	local n = GlobeCrown.SEGMENTS
	local r = GlobeCrown.BAND
	local w = 2 * r * math.tan(math.pi / n) + 0.04 -- (a hair over, so the corners meet)
	local out = {}
	for k = 0, n - 1 do
		-- Going round the way the lettering reads from outside (east to west seen from above).
		local a = -k * 2 * math.pi / n
		local o = v(math.cos(a), 0, math.sin(a))
		table.insert(out, { at = v(o[1] * r, 0, o[3] * r), out = o, w = w })
	end
	return out
end

-- ---- Roblox ---------------------------------------------------------------------------------------

local function near(a: Vector3, b: Vector3): boolean
	return (a - b).Magnitude < 0.05
end

local function newPart(parent: Instance, name: string, size: Vector3, cf: CFrame, hex: string, material: Enum.Material): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = Color3.fromHex(hex)
	p.Material = material
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local function vec(t: { number }): Vector3
	return Vector3.new(t[1], t[2], t[3])
end

-- Redraws the crown's globe in a freshly built "landmark:globe" model (Builder). Safe to call on
-- a model without it (does nothing).
function GlobeCrown.dress(model: Model)
	local R = GlobeCrown.R
	local ball: BasePart? = nil
	for _, d in model:GetChildren() do
		if d:IsA("Part") and d.Shape == Enum.PartType.Ball and near(d.Size, Vector3.one * R * 2) then
			ball = d
		end
	end
	if not ball then
		return
	end
	-- Up onto a taller stem: everything over the stem's top round the globe (the globe, its band
	-- and trims, the meridian, its pins and beacon), and a bronze column with gold collars under it.
	local lift = GlobeCrown.LIFT
	local middle = ball.CFrame.Position
	local foot = middle.Y - R - 1.5 -- (under the lower pin's foot, over the old stem's top)
	for _, d in model:GetChildren() do
		if d:IsA("BasePart") then
			local at = d.CFrame.Position
			if at.Y > foot and Vector2.new(at.X - middle.X, at.Z - middle.Z).Magnitude < GlobeCrown.BAND + 4 then
				d.CFrame = d.CFrame + Vector3.new(0, lift, 0)
			end
		end
	end
	-- The stem's top, where the meridian's foot sits: the web's ARC (13.8 studs) down its tilt
	-- (0.36 rad) from the globe's middle.
	local stemTop = middle.Y - 13.8 * math.cos(0.36)
	local base = Vector3.new(middle.X + 13.8 * math.sin(0.36), stemTop, middle.Z)
	local function drum(name: string, dia: number, y0: number, y1: number, hex: string)
		local p = newPart(model, name, Vector3.new(y1 - y0, dia, dia), CFrame.new(base.X, (y0 + y1) / 2, base.Z) * CFrame.Angles(0, 0, math.pi / 2), hex, Enum.Material.Metal)
		p.Shape = Enum.PartType.Cylinder
		p.CastShadow = true
	end
	drum("Stem", 3, stemTop - 1, stemTop + lift + 0.2, GlobeCrown.BRONZE)
	drum("StemCollar", 4.4, stemTop - 0.6, stemTop + 0.6, GlobeCrown.GOLD)
	drum("StemCollar", 3.6, stemTop + lift * 0.5 - 0.35, stemTop + lift * 0.5 + 0.35, GlobeCrown.GOLD)
	drum("StemCollar", 3.8, stemTop + lift - 0.5, stemTop + lift + 0.3, GlobeCrown.GOLD)
	local frame = ball.CFrame -- the globe's own frame: its middle, y up the tilted axis
	local globe = Instance.new("Model")
	globe.Name = "Globe"
	globe:AddTag("GlobeSpin")
	globe.Parent = model
	-- The axis it turns about, which doesn't turn (client/GlobeSpin reads it).
	local axis = newPart(globe, "GlobeAxis", Vector3.one * 0.2, frame, GlobeCrown.NAVY, Enum.Material.SmoothPlastic)
	axis.Transparency = 1
	local function spins(p: BasePart)
		p:SetAttribute("GlobeAt", frame:ToObjectSpace(p.CFrame))
		p.Parent = globe
	end
	-- The old pieces: the band's lettered outside and its inside go (the panels replace them);
	-- the trims and spokes turn with the globe.
	for _, d in model:GetChildren() do
		if not d:IsA("BasePart") or d == ball then
			continue
		end
		local local_ = frame:PointToObjectSpace(d.CFrame.Position)
		local s = d.Size
		local flat = Vector2.new(local_.X, local_.Z).Magnitude
		if math.abs(local_.Y) < 0.1 and flat < 0.1 and math.abs(s.Y - GlobeCrown.BAND_H) < 0.05 and math.abs(s.X - s.Z) < 0.05 and s.X > R * 2 then
			d:Destroy() -- the band (its lettering hung on one face of its box) and its inside
		elseif math.abs(local_.Y) < 2 and flat < 0.1 and s.X > R * 2.4 and s.Z < 1 then
			spins(d) -- a gold trim round the band
		elseif math.abs(local_.Y) < 0.1 and flat > R and flat < GlobeCrown.BAND and math.max(s.X, s.Y, s.Z) < 4.5 then
			-- A spoke from the globe to the band: its outer end stopped at the band's inside (the
			-- web's poke a little through it, a gold dot on the lettering).
			local out = (frame:VectorToWorldSpace(Vector3.new(local_.X, 0, local_.Z))).Unit
			local along = d.CFrame:VectorToObjectSpace(out)
			local long = math.max(s.X, s.Y, s.Z)
			local over = flat + long / 2 - (GlobeCrown.BAND - 0.1)
			if over > 0 and math.abs(along.Z) > 0.99 and s.Z == long then
				d.Size = Vector3.new(s.X, s.Y, long - over)
				d.CFrame = d.CFrame + out * (-over / 2)
			end
			spins(d)
		end
	end
	-- The sea.
	ball.Color = Color3.fromHex(GlobeCrown.SEA)
	ball.Material = Enum.Material.SmoothPlastic
	ball.Reflectance = 0.12
	spins(ball)
	-- The land.
	for _, l in GlobeCrown.lands() do
		local cf = frame * CFrame.fromMatrix(vec(l.at), vec(l.east), vec(l.north), vec(l.out))
		local p = newPart(globe, "Land", Vector3.new(l.size[1], l.size[2], l.size[3]), cf, GlobeCrown.LAND, Enum.Material.SmoothPlastic)
		p.Reflectance = 0.08
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Parent = p
		spins(p)
	end
	-- The band: lit panels, the lettering running round them as one strip.
	local panels = GlobeCrown.band()
	local per = #panels / GlobeCrown.REPEAT -- panels per run of the words
	for k, b in panels do
		local at = vec(b.at)
		local cf = frame * CFrame.lookAt(at, at + vec(b.out))
		local p = newPart(globe, "Band", Vector3.new(b.w, GlobeCrown.BAND_H, 0.12), cf, GlobeCrown.NAVY, Enum.Material.SmoothPlastic)
		local gui = Instance.new("SurfaceGui")
		gui.Face = Enum.NormalId.Front
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = 40
		gui.LightInfluence = 0
		gui.ClipsDescendants = true
		gui:SetAttribute("Strip", true) -- (a slice of a longer strip: tools/emulate/render.mjs draws it so)
		local label = Instance.new("TextLabel")
		label.BackgroundColor3 = Color3.fromHex(GlobeCrown.NAVY)
		label.BorderSizePixel = 0
		label.TextColor3 = Color3.fromHex(GlobeCrown.LETTERS)
		label.Text = GlobeCrown.TEXT
		label.Font = Enum.Font.LuckiestGuy
		label.TextScaled = true
		-- One run of the words spans `per` panels; this panel shows its slice.
		label.Size = UDim2.fromScale(per, 1)
		label.Position = UDim2.fromScale(-((k - 1) % per), 0)
		local pad = Instance.new("UIPadding")
		pad.PaddingTop = UDim.new(0.12, 0)
		pad.PaddingBottom = UDim.new(0.12, 0)
		pad.Parent = label
		local SignText = require(script.Parent.Parent:WaitForChild("SignText")) :: any
		SignText.mark(label, "LuckiestGuy")
		label.Parent = gui
		gui.Parent = p
		spins(p)
	end
end

return GlobeCrown
