--!strict
-- The Track Lab: the workshop beside the Hub Circuit's pits where players build their own race
-- tracks (server/TrackLab keeps them, client/TrackLab is the builder screen). It stands in the
-- circuit's infield east of the paddock, its glass front and door facing the paddock (-x), its
-- back to the east straight with the name painted big for the drivers going by.
--
-- Inside: the blueprint table in the middle (press E: the builder), lamps over it, a tool wall
-- and workbench along the back, shelves of track pieces, a lift bay behind the roll-up door, a
-- sofa corner by the glass. Built by the server (Lab.build), so everyone sees the same room.

local env = getfenv(1) :: any
local SignText = (if env.game then require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("SignText")) else (require :: any)("./SignText")) :: any

local TrackLab = {}

TrackLab.NAME = "Track Lab"
-- The building's middle on the ground (world), and its floor's top.
TrackLab.CX, TrackLab.CZ = -957, 1070
TrackLab.FLOOR = 0
TrackLab.W, TrackLab.D, TrackLab.H = 80, 64, 24 -- across the front, front to back, wall height
-- Local frame: x across the front, y up, -z out of the front (the front faces world -x): world
-- (x, z) is local (-(z - CZ), x - CX). (CFrames only where Roblox has them: the tests load this.)
TrackLab.PROMPT = "TrackLabTable"
TrackLab.REACH = 10 -- how near the table to press E
-- The forecourt joining the paddock's paving (world x -1020) to the door.
TrackLab.FORECOURT = 31
local BASE: CFrame = nil :: any
if (env :: any).CFrame or (env :: any).game then
	BASE = CFrame.new(TrackLab.CX, TrackLab.FLOOR, TrackLab.CZ) * CFrame.Angles(0, math.pi / 2, 0)
	TrackLab.BASE = BASE
	-- The blueprint table's top middle (the prompt), and where a player is put back after a test
	-- drive (in front of the table, facing it).
	TrackLab.TABLE = BASE * CFrame.new(0, 3.7, 4)
	TrackLab.BACK = BASE * CFrame.new(0, 3.5, -6) * CFrame.Angles(0, math.pi, 0)
end

-- Whether world (x, z) is in the Lab or on its forecourt (or within m of them).
function TrackLab.inside(x: number, z: number, m: number?): boolean
	local lx, lz = -(z - TrackLab.CZ), x - TrackLab.CX
	local mm = m or 0
	return math.abs(lx) <= TrackLab.W / 2 + mm and lz >= -TrackLab.D / 2 - TrackLab.FORECOURT - mm and lz <= TrackLab.D / 2 + mm
end

-- Where the Warp menu puts you: in your car on the paddock in front of the forecourt, nose to the
-- door (world x, the paving's top, z, way).
function TrackLab.arrive(): { x: number, y: number, z: number, dx: number, dz: number }
	return { x = TrackLab.CX - TrackLab.D / 2 - TrackLab.FORECOURT - 30, y = -0.55, z = TrackLab.CZ + 10, dx = 1, dz = 0 }
end

-- ── Building it ─────────────────────────────────────────────────────────────────────────────

-- (Outside Roblox, the tests: no parts to build with.)
if not BASE then
	return TrackLab
end

local M = Enum.Material
local function hex(s: string): Color3
	return Color3.fromHex(s)
end

local STEEL = hex("#2b2f36") -- the cladding
local RIB = hex("#22262c")
local CONCRETE = hex("#b9bcc2")
local FLOORC = hex("#8f969e")
local BLUE = hex("#1f6fe0")
local BLUE_DARK = hex("#174f9e")
local PAPER = hex("#2f78e0") -- the blueprint
local WHITE = hex("#f4f6fa")
local GLASS = hex("#9cc6e8")
local FRAME = hex("#3a3f47")
local YELLOW = hex("#f2c200")
local RED = hex("#d63a2f")
local WOOD = hex("#a8784f")
local TYRE = hex("#1d1d1f")

type Opts = { [string]: any }

local function part(into: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, opts: Opts?): BasePart
	local p: BasePart = if opts and opts.shape == "wedge" then Instance.new("WedgePart") else Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = M.SmoothPlastic
	if opts then
		for k, v in opts do
			if k == "shape" then
				if v == "cyl" then
					(p :: Part).Shape = Enum.PartType.Cylinder
				elseif v == "ball" then
					(p :: Part).Shape = Enum.PartType.Ball
				end
			else
				(p :: any)[k] = v
			end
		end
	end
	p.Parent = into
	return p
end

-- A box from local corner to corner (x0..x1, y0..y1, z0..z1).
local function box(into: Instance, name: string, x0: number, x1: number, y0: number, y1: number, z0: number, z1: number, color: Color3, opts: Opts?): BasePart
	return part(into, name, Vector3.new(math.abs(x1 - x0), math.abs(y1 - y0), math.abs(z1 - z0)), BASE * CFrame.new((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2), color, opts)
end

-- A traffic cone standing on local (x, y, z): a black foot, two orange tiers, a white band.
local function cone(into: Instance, x: number, y: number, z: number, s: number)
	box(into, "ConeFoot", x - 0.7 * s, x + 0.7 * s, y, y + 0.2 * s, z - 0.7 * s, z + 0.7 * s, hex("#1d1d1f"), {})
	part(into, "Cone", Vector3.new(0.7 * s, 0.9 * s, 0.9 * s), BASE * CFrame.new(x, y + 0.55 * s, z) * CFrame.Angles(0, 0, math.pi / 2), hex("#ff7a1a"), { shape = "cyl" })
	part(into, "ConeBand", Vector3.new(0.35 * s, 0.68 * s, 0.68 * s), BASE * CFrame.new(x, y + 1.08 * s, z) * CFrame.Angles(0, 0, math.pi / 2), WHITE, { shape = "cyl" })
	part(into, "Cone", Vector3.new(0.45 * s, 0.45 * s, 0.45 * s), BASE * CFrame.new(x, y + 1.45 * s, z) * CFrame.Angles(0, 0, math.pi / 2), hex("#ff7a1a"), { shape = "cyl" })
end

local function model(name: string, into: Instance): Model
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = into
	return m
end

-- A sign's words on the `face` of a part: Luckiest Guy, centred and padded (shared/SignText).
local function words(p: BasePart, text: string, face: Enum.NormalId, colour: Color3, stroke: Color3?)
	local gui = Instance.new("SurfaceGui")
	gui.Name = "Words"
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.LightInfluence = 0
	gui.Parent = p
	local w, h = SignText.face(p.Size.X, p.Size.Y, p.Size.Z, face.Name)
	local t = Instance.new("TextLabel")
	t.Name = "Text"
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundTransparency = 1
	t.Text = text
	t.TextScaled = true
	t.Font = Enum.Font.LuckiestGuy
	t.TextColor3 = colour
	if stroke then
		t.TextStrokeColor3 = stroke
		t.TextStrokeTransparency = 0.2
	end
	SignText.pad(t, w * 40, h * 40, nil, if stroke then 2 else 0)
	SignText.mark(t, "LuckiestGuy")
	t.Parent = gui
end

local function shell(into: Instance)
	local W, D, H = TrackLab.W, TrackLab.D, TrackLab.H
	local hw, hd = W / 2, D / 2
	local T = 1.4 -- wall thickness
	local g = model("Shell", into)
	-- Plinth and floor.
	box(g, "Plinth", -hw - 2, hw + 2, -1.4, 0, -hd - 2, hd + 2, CONCRETE, { Material = M.Concrete, CanCollide = true })
	box(g, "Floor", -hw + T, hw - T, 0, 0.05, -hd + T, hd - T, FLOORC, { Material = M.SmoothPlastic, Reflectance = 0.04, CanCollide = true })
	-- Back and side walls (solid), with ribs outside.
	box(g, "Wall", -hw, hw, 0, H, hd - T, hd, STEEL, { Material = M.Metal, CanCollide = true })
	box(g, "Wall", -hw, -hw + T, 0, H, -hd, hd - T, STEEL, { Material = M.Metal, CanCollide = true })
	box(g, "Wall", hw - T, hw, 0, H, -hd, hd - T, STEEL, { Material = M.Metal, CanCollide = true })
	for x = -hw + 4, hw - 4, 4 do
		box(g, "Rib", x - 0.2, x + 0.2, 0.4, H - 3.2, hd, hd + 0.35, RIB, { Material = M.Metal })
	end
	for z = -hd + 4, hd - 4, 4 do
		box(g, "Rib", -hw - 0.35, -hw, 0.4, H - 3.2, z - 0.2, z + 0.2, RIB, { Material = M.Metal })
		box(g, "Rib", hw, hw + 0.35, 0.4, H - 3.2, z - 0.2, z + 0.2, RIB, { Material = M.Metal })
	end
	-- Inside face of the walls: pale panels so the room is bright.
	local INNER = hex("#dfe3e8")
	box(g, "Lining", -hw + T, hw - T, 0.05, H - 1, hd - T - 0.2, hd - T, INNER)
	box(g, "Lining", -hw + T, -hw + T + 0.2, 0.05, H - 1, -hd + T, hd - T - 0.2, INNER)
	box(g, "Lining", hw - T - 0.2, hw - T, 0.05, H - 1, -hd + T, hd - T - 0.2, INNER)
	-- The front (z = -hd): glass on the left, the door, the roll-up door on the right.
	local z0, z1 = -hd, -hd + T
	-- Left: a low concrete sill, glass, a solid head.
	box(g, "Sill", -hw, -16, 0, 2.5, z0, z1, CONCRETE, { Material = M.Concrete, CanCollide = true })
	box(g, "Glass", -hw + T, -16, 2.5, 18, z0 + 0.5, z0 + 0.9, GLASS, { Material = M.Glass, Transparency = 0.55, Reflectance = 0.15, CanCollide = true })
	for x = -hw + T, -16, 6 do
		box(g, "Mullion", x - 0.25, x + 0.25, 2.5, 18, z0 + 0.2, z0 + 1.2, FRAME, { Material = M.Metal })
	end
	box(g, "Mullion", -16.5, -16, 2.5, 18, z0 + 0.2, z0 + 1.2, FRAME, { Material = M.Metal })
	box(g, "Transom", -hw + T, -16, 9.8, 10.2, z0 + 0.2, z0 + 1.2, FRAME, { Material = M.Metal })
	box(g, "Head", -hw, -16, 18, H, z0, z1, STEEL, { Material = M.Metal, CanCollide = true })
	-- The door: open, 12 wide, framed, the glass doors slid aside.
	box(g, "Head", -16, -4, 13, H, z0, z1, STEEL, { Material = M.Metal, CanCollide = true })
	box(g, "DoorFrame", -16.6, -16, 0, 13, z0 - 0.2, z1 + 0.2, FRAME, { Material = M.Metal, CanCollide = true })
	box(g, "DoorFrame", -4, -3.4, 0, 13, z0 - 0.2, z1 + 0.2, FRAME, { Material = M.Metal, CanCollide = true })
	box(g, "DoorFrame", -16.6, -3.4, 12.6, 13.2, z0 - 0.2, z1 + 0.2, FRAME, { Material = M.Metal })
	for _, x in { -21, -9.5 } do
		-- (The left leaf slid behind the glass, the right one behind the wall.)
		local px = if x < -16 then x else 1.5
		box(g, "DoorLeaf", px - 2.9, px + 2.9, 0.1, 12.4, z1 + 0.1, z1 + 0.4, GLASS, { Material = M.Glass, Transparency = 0.5 })
		box(g, "DoorRail", px - 2.9, px + 2.9, 11.9, 12.4, z1 + 0.05, z1 + 0.45, FRAME, { Material = M.Metal })
	end
	box(g, "Threshold", -16, -4, 0, 0.08, z0 - 0.4, z1, FRAME, { Material = M.DiamondPlate })
	-- Right: cladding with the roll-up door (28 wide, 16 high, closed).
	box(g, "Wall", -4, 4, 0, H, z0, z1, STEEL, { Material = M.Metal, CanCollide = true })
	box(g, "Wall", 32, hw, 0, H, z0, z1, STEEL, { Material = M.Metal, CanCollide = true })
	box(g, "Head", 4, 32, 16, H, z0, z1, STEEL, { Material = M.Metal, CanCollide = true })
	box(g, "RollDoor", 4, 32, 0, 16, z0 + 0.3, z1 - 0.3, hex("#c9ced6"), { Material = M.Metal, CanCollide = true })
	for y = 1, 15, 1 do
		box(g, "Slat", 4.2, 31.8, y - 0.08, y + 0.08, z0 + 0.15, z0 + 0.3, hex("#9aa1ab"), { Material = M.Metal })
	end
	box(g, "RollBox", 3.4, 32.6, 16, 17.4, z0 - 0.9, z0, hex("#3a3f47"), { Material = M.Metal })
	for _, x in { 3.6, 32.4 } do
		box(g, "DoorGuide", x - 0.4, x + 0.4, 0, 16, z0 - 0.5, z0, YELLOW, { Material = M.Metal })
	end
	box(g, "DoorHandle", 17, 19, 0.8, 1.2, z0 - 0.1, z0 + 0.3, FRAME, { Material = M.Metal })
	for x = -hw + 4, -hw + 4 do
		box(g, "Rib", x - 0.2, x + 0.2, 0.4, H - 3.2, z0 - 0.35, z0, RIB, { Material = M.Metal })
	end
	for _, x in { -2, 2, 34, 38 } do
		box(g, "Rib", x - 0.2, x + 0.2, 0.4, H - 3.2, z0 - 0.35, z0, RIB, { Material = M.Metal })
	end
	-- Blue band round the top, then the roof and its parapet.
	box(g, "Band", -hw - 0.4, hw + 0.4, H - 3.2, H - 1.4, -hd - 0.4, hd + 0.4, BLUE, { Material = M.SmoothPlastic })
	box(g, "Roof", -hw - 0.6, hw + 0.6, H, H + 1, -hd - 0.6, hd + 0.6, hex("#596069"), { Material = M.Concrete, CanCollide = true })
	box(g, "Ceiling", -hw + T, hw - T, H - 0.4, H, -hd + T, hd - T, hex("#e8ebef"))
	for _, s in { { -hw - 0.6, hw + 0.6, -hd - 0.6, -hd + 0.4 }, { -hw - 0.6, hw + 0.6, hd - 0.4, hd + 0.6 }, { -hw - 0.6, -hw + 0.4, -hd, hd }, { hw - 0.4, hw + 0.6, -hd, hd } } do
		box(g, "Parapet", s[1], s[2], H + 1, H + 2.6, s[3], s[4], hex("#3a3f47"), { Material = M.Metal })
	end
	-- Skylights over the table and the bay (glass in a frame), and the rooftop units.
	for _, sx in { 0, 20 } do
		box(g, "SkylightCurb", sx - 7, sx + 7, H + 1, H + 1.8, -5, 13, hex("#3a3f47"), { Material = M.Metal })
		box(g, "Skylight", sx - 6.4, sx + 6.4, H + 1.8, H + 2.4, -4.4, 12.4, GLASS, { Material = M.Glass, Transparency = 0.35 })
		box(g, "SkylightBar", sx - 0.2, sx + 0.2, H + 2.4, H + 2.6, -4.4, 12.4, FRAME, { Material = M.Metal })
	end
	for i, at in { { -28, 18 }, { -16, 22 }, { 30, 20 } } do
		local ux, uz = at[1], at[2]
		box(g, "RoofUnit", ux - 4, ux + 4, H + 1, H + 5, uz - 3, uz + 3, hex("#b8bec6"), { Material = M.Metal })
		box(g, "RoofUnitTop", ux - 4.2, ux + 4.2, H + 5, H + 5.3, uz - 3.2, uz + 3.2, hex("#8f969e"), { Material = M.Metal })
		part(g, "Fan", Vector3.new(0.3, 4.4, 4.4), BASE * CFrame.new(ux, H + 5.35, uz) * CFrame.Angles(0, 0, math.pi / 2), hex("#3a3f47"), { shape = "cyl", Material = M.Metal })
		for q = -1, 1 do
			box(g, "Grille", ux - 4.05, ux - 4, H + 1.6 + (q + 1) * 1, H + 2.1 + (q + 1) * 1, uz - 2.4, uz + 2.4, hex("#6b727c"), { Material = M.Metal })
		end
		if i == 1 then
			box(g, "Duct", ux + 4, ux + 9, H + 2, H + 3.4, uz - 0.7, uz + 0.7, hex("#b8bec6"), { Material = M.Metal })
		end
	end
	-- A slanted canopy over the door on two rods, lit underneath.
	local cz = -hd - 4
	local canopy = part(g, "Canopy", Vector3.new(16, 0.6, 8.4), BASE * CFrame.new(-10, 14.6, cz) * CFrame.Angles(math.rad(-6), 0, 0), hex("#3a3f47"), { Material = M.Metal })
	part(g, "CanopyEdge", Vector3.new(16.2, 0.9, 0.4), canopy.CFrame * CFrame.new(0, 0, -4.2), BLUE, {})
	for _, x in { -17, -3 } do
		local a = BASE * CFrame.new(x, 13.9, cz - 3.8)
		local b = BASE * CFrame.new(x, 19, -hd - 0.2)
		local len = (b.Position - a.Position).Magnitude
		part(g, "CanopyRod", Vector3.new(0.25, 0.25, len), CFrame.lookAt((a.Position + b.Position) / 2, b.Position), FRAME, { Material = M.Metal })
	end
	for _, x in { -14, -10, -6 } do
		local l = part(g, "CanopyLight", Vector3.new(1.6, 0.15, 1.6), canopy.CFrame * CFrame.new(x + 10, -0.36, 0), hex("#fff4dc"), { Material = M.Neon })
		local light = Instance.new("SpotLight")
		light.Face = Enum.NormalId.Bottom
		light.Brightness = 0.8
		light.Range = 16
		light.Angle = 80
		light.Color = hex("#ffe9c4")
		light.Parent = l
	end
end

-- The name over the canopy, and painted big on the back for the drivers on the straight.
local function signs(into: Instance)
	local g = model("Signs", into)
	local hd = TrackLab.D / 2
	-- Front board: blue, a white rim, the words, a little track icon at the left.
	local board = box(g, "NameSign", -26, 6, 16.4, 21.6, -hd - 0.9, -hd - 0.2, BLUE, {})
	words(board, "TRACK LAB", Enum.NormalId.Front, WHITE, BLUE_DARK)
	box(g, "NameSignRim", -26.3, 6.3, 16.1, 16.4, -hd - 1, -hd - 0.1, WHITE, {})
	box(g, "NameSignRim", -26.3, 6.3, 21.6, 21.9, -hd - 1, -hd - 0.1, WHITE, {})
	-- The back: the name across the wall, under the band.
	local back = box(g, "BackSign", -30, 30, 9, 18.5, hd + 0.35, hd + 0.6, BLUE, {})
	words(back, "TRACK LAB", Enum.NormalId.Back, WHITE, BLUE_DARK)
	box(g, "BackSignRim", -30.3, 30.3, 8.7, 9, hd + 0.3, hd + 0.7, WHITE, {})
	box(g, "BackSignRim", -30.3, 30.3, 18.5, 18.8, hd + 0.3, hd + 0.7, WHITE, {})
	-- Chequered strip under the back sign.
	for i = 0, 29 do
		local x = -30 + i * 2
		box(g, "Chequer", x, x + 2, 7.6, 8.6, hd + 0.35, hd + 0.55, if i % 2 == 0 then WHITE else TYRE, {})
		box(g, "Chequer", x, x + 2, 6.6, 7.6, hd + 0.35, hd + 0.55, if i % 2 == 0 then TYRE else WHITE, {})
	end
end

-- A small oval track model, centred on local (x, y, z), `s` studs long (the table's model).
local function miniTrack(into: Instance, x: number, y: number, z: number, s: number)
	local g = model("MiniTrack", into)
	local r = s * 0.22
	local straight = s * 0.56
	local ASPH = hex("#3b3e44")
	box(g, "MiniBase", x - s / 2 - 0.4, x + s / 2 + 0.4, y, y + 0.25, z - r - 0.8, z + r + 0.8, hex("#6fa04f"), { Material = M.Grass })
	for _, side in { -1, 1 } do
		box(g, "MiniRoad", x - straight / 2, x + straight / 2, y + 0.25, y + 0.4, z + side * r - 0.45, z + side * r + 0.45, ASPH, {})
	end
	-- The ends: short pieces round a half circle.
	for _, endSide in { -1, 1 } do
		local ex = x + endSide * straight / 2
		for k = 1, 8 do
			local a = (k - 0.5) / 8 * math.pi
			local px, pz = ex + endSide * math.sin(a) * r, z - math.cos(a) * r
			-- (Long side along the circle: local z turned onto its tangent.)
			local yaw = math.atan2(endSide * math.cos(a), math.sin(a))
			part(g, "MiniRoad", Vector3.new(0.9, 0.15, r * math.pi / 8 + 0.15), BASE * CFrame.new(px, y + 0.325, pz) * CFrame.Angles(0, yaw, 0), ASPH, {})
			part(g, "MiniKerb", Vector3.new(0.18, 0.18, (r + 0.55) * math.pi / 8), BASE * CFrame.new(ex + endSide * math.sin(a) * (r + 0.55), y + 0.33, z - math.cos(a) * (r + 0.55)) * CFrame.Angles(0, yaw, 0), if k % 2 == 0 then RED else WHITE, {})
		end
	end
	-- A tiny gantry over the start and a stand.
	box(g, "MiniGantry", x - 0.1, x + 0.1, y + 0.4, y + 1.6, z - r - 0.6, z - r - 0.45, WHITE, {})
	box(g, "MiniGantry", x - 0.1, x + 0.1, y + 0.4, y + 1.6, z - r + 0.45, z - r + 0.6, WHITE, {})
	box(g, "MiniGantry", x - 0.15, x + 0.15, y + 1.5, y + 1.8, z - r - 0.6, z - r + 0.6, RED, {})
	box(g, "MiniStand", x - 1.6, x + 1.6, y + 0.25, y + 0.9, z + r * 0.15, z + r * 0.55, hex("#d8dde3"), {})
	box(g, "MiniStandRoof", x - 1.7, x + 1.7, y + 0.9, y + 1.0, z + r * 0.1, z + r * 0.6, BLUE, {})
end

local function inside(into: Instance)
	local W, D, H = TrackLab.W, TrackLab.D, TrackLab.H
	local hw, hd = W / 2, D / 2
	local g = model("Inside", into)
	-- The blueprint table: a steel frame, a blue top with a white grid, the track model on it.
	local tx, tz = 0, 4
	local TOP = 3.4
	local frame = hex("#3a3f47")
	for _, c in { { -10.4, -5.4 }, { 10.4, -5.4 }, { -10.4, 5.4 }, { 10.4, 5.4 } } do
		box(g, "TableLeg", tx + c[1] - 0.35, tx + c[1] + 0.35, 0.05, TOP, tz + c[2] - 0.35, tz + c[2] + 0.35, frame, { Material = M.Metal, CanCollide = true })
	end
	box(g, "TableRail", tx - 10.4, tx + 10.4, 0.8, 1.1, tz - 5.6, tz - 5.2, frame, { Material = M.Metal })
	box(g, "TableRail", tx - 10.4, tx + 10.4, 0.8, 1.1, tz + 5.2, tz + 5.6, frame, { Material = M.Metal })
	box(g, "TableShelf", tx - 10, tx + 10, 1.1, 1.3, tz - 5.2, tz + 5.2, hex("#596069"), { Material = M.Metal })
	-- (Rolled-up blueprints on the shelf.)
	for k = 0, 4 do
		part(g, "Roll", Vector3.new(7, 0.6, 0.6), BASE * CFrame.new(tx - 6 + k * 3, 1.6, tz - 2 + (k % 2) * 3) * CFrame.Angles(0, math.rad(80 + k * 7), 0), if k % 2 == 0 then hex("#cfe3ff") else WHITE, { shape = "cyl" })
	end
	box(g, "TableEdge", tx - 11, tx + 11, TOP, TOP + 0.4, tz - 6, tz + 6, frame, { Material = M.Metal, CanCollide = true })
	box(g, "Blueprint", tx - 10.6, tx + 10.6, TOP + 0.4, TOP + 0.45, tz - 5.6, tz + 5.6, PAPER, {})
	for i = -5, 5 do
		box(g, "BlueprintLine", tx + i * 2 - 0.04, tx + i * 2 + 0.04, TOP + 0.45, TOP + 0.47, tz - 5.6, tz + 5.6, hex("#9cc4ff"), { Transparency = 0.2 })
	end
	for i = -2, 2 do
		box(g, "BlueprintLine", tx - 10.6, tx + 10.6, TOP + 0.45, TOP + 0.47, tz + i * 2 - 0.04, tz + i * 2 + 0.04, hex("#9cc4ff"), { Transparency = 0.2 })
	end
	miniTrack(g, tx + 1, TOP + 0.47, tz, 14)
	-- (Pencils, a ruler, a mug at the corners.)
	box(g, "Ruler", tx - 9.8, tx - 4.8, TOP + 0.47, TOP + 0.55, tz - 4.9, tz - 4.4, YELLOW, {})
	part(g, "Pencil", Vector3.new(2, 0.14, 0.14), BASE * CFrame.new(tx + 8.4, TOP + 0.55, tz - 4.5) * CFrame.Angles(0, 0.4, 0), hex("#e0a020"), { shape = "cyl" })
	part(g, "Mug", Vector3.new(0.8, 0.9, 0.9), BASE * CFrame.new(tx + 9.2, TOP + 0.9, tz + 4.6) * CFrame.Angles(0, 0, math.pi / 2), WHITE, { shape = "cyl" })
	-- The prompt (press E at the table): an unseen part over its middle.
	local spot = part(g, TrackLab.PROMPT, Vector3.new(2, 1, 2), TrackLab.TABLE, WHITE, { Transparency = 1, CanQuery = false })
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = TrackLab.PROMPT
	prompt.ActionText = "Build a track"
	prompt.ObjectText = TrackLab.NAME
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = TrackLab.REACH
	prompt.RequiresLineOfSight = false
	prompt.Parent = spot

	-- Lamps over the table: cord, shade, a warm bulb.
	for _, lx in { -7, 0, 7 } do
		box(g, "LampCord", lx - 0.06, lx + 0.06, 11, H - 0.4, tz - 0.06, tz + 0.06, hex("#1d1d1f"), {})
		local shade = part(g, "LampShade", Vector3.new(1.6, 2.6, 2.6), BASE * CFrame.new(lx, 10.6, tz) * CFrame.Angles(0, 0, math.pi / 2), BLUE, { shape = "cyl", Material = M.Metal })
		local bulb = part(g, "LampBulb", Vector3.new(1.1, 1.1, 1.1), shade.CFrame * CFrame.new(-0.8, 0, 0), hex("#fff1d6"), { shape = "ball", Material = M.Neon })
		local light = Instance.new("PointLight")
		light.Brightness = 0.9
		light.Range = 18
		light.Color = hex("#ffe6c0")
		light.Parent = bulb
	end
	-- Strip lights along the ceiling.
	for _, sx in { -26, -13, 13, 26 } do
		box(g, "StripLight", sx - 0.5, sx + 0.5, H - 0.9, H - 0.4, -hd + 6, hd - 6, hex("#f6f8ff"), { Material = M.Neon })
		box(g, "StripHousing", sx - 0.8, sx + 0.8, H - 0.6, H - 0.4, -hd + 5.6, hd - 5.6, hex("#c9ced6"), { Material = M.Metal })
	end
	-- Blueprint grid painted on the floor round the table.
	for i = -4, 4 do
		box(g, "FloorGrid", tx + i * 4 - 0.1, tx + i * 4 + 0.1, 0.05, 0.07, tz - 12, tz + 12, hex("#6fb6ff"), { Transparency = 0.35 })
	end
	for i = -3, 3 do
		box(g, "FloorGrid", tx - 16, tx + 16, 0.05, 0.07, tz + i * 4 - 0.1, tz + i * 4 + 0.1, hex("#6fb6ff"), { Transparency = 0.35 })
	end

	-- Back wall: the tool wall over a workbench.
	local bz = hd - 1.6
	box(g, "Pegboard", -30, -6, 5, 13, bz - 0.3, bz, hex("#c89a62"), { Material = M.WoodPlanks })
	for k = 0, 11 do
		local x = -28.5 + k * 2
		local long = 1.2 + (k % 3) * 0.6
		box(g, "Tool", x - 0.12, x + 0.12, 11.6 - long * 2, 11.6, bz - 0.5, bz - 0.3, if k % 4 == 0 then RED else hex("#9aa1ab"), { Material = M.Metal })
		box(g, "ToolHead", x - 0.4, x + 0.4, 11.4, 11.9, bz - 0.5, bz - 0.3, hex("#9aa1ab"), { Material = M.Metal })
	end
	for k = 0, 5 do
		box(g, "Spanner", -28 + k * 3.6, -26.4 + k * 3.6, 7, 7.3, bz - 0.5, bz - 0.3, hex("#c0c6ce"), { Material = M.Metal })
	end
	box(g, "Bench", -31, -5, 3, 3.6, bz - 4, bz, WOOD, { Material = M.Wood, CanCollide = true })
	box(g, "BenchBody", -30.6, -5.4, 0.05, 3, bz - 3.6, bz, hex("#3a3f47"), { Material = M.Metal, CanCollide = true })
	for k = 0, 4 do
		box(g, "Drawer", -30 + k * 5, -26 + k * 5, 1.9, 2.7, bz - 3.7, bz - 3.6, hex("#596069"), { Material = M.Metal })
		box(g, "DrawerPull", -28.6 + k * 5, -27.4 + k * 5, 2.2, 2.4, bz - 3.85, bz - 3.7, hex("#c0c6ce"), { Material = M.Metal })
		box(g, "Drawer", -30 + k * 5, -26 + k * 5, 0.6, 1.6, bz - 3.7, bz - 3.6, hex("#596069"), { Material = M.Metal })
	end
	box(g, "Vice", -9, -7, 3.6, 4.6, bz - 3.6, bz - 2.2, hex("#2f6fd0"), { Material = M.Metal })
	box(g, "Laptop", -20, -17, 3.6, 3.7, bz - 3, bz - 1, hex("#2b2f36"), { Material = M.Metal })
	part(g, "LaptopScreen", Vector3.new(3, 2, 0.1), BASE * CFrame.new(-18.5, 4.6, bz - 0.9) * CFrame.Angles(math.rad(-12), 0, 0), hex("#2f78e0"), { Material = M.Neon, Transparency = 0.15 })
	-- The whiteboard: a track drawn on it in blue marker.
	local wbx = 12
	box(g, "Whiteboard", wbx - 9, wbx + 9, 5, 12, bz - 0.3, bz, WHITE, {})
	box(g, "WhiteboardFrame", wbx - 9.3, wbx + 9.3, 4.7, 5, bz - 0.5, bz, hex("#9aa1ab"), { Material = M.Metal })
	box(g, "WhiteboardFrame", wbx - 9.3, wbx + 9.3, 12, 12.3, bz - 0.5, bz, hex("#9aa1ab"), { Material = M.Metal })
	local sketch = { { -7, 6.5, 6, 6.5 }, { 6, 6.5, 7, 8 }, { 7, 8, 6, 10 }, { 6, 10, 1, 10.5 }, { 1, 10.5, -2, 8.5 }, { -2, 8.5, -5, 10.5 }, { -5, 10.5, -7, 9 }, { -7, 9, -7, 6.5 } }
	for _, l in sketch do
		local a = BASE * Vector3.new(wbx + l[1], l[2], bz - 0.32)
		local b = BASE * Vector3.new(wbx + l[3], l[4], bz - 0.32)
		local len = (b - a).Magnitude
		part(g, "Marker", Vector3.new(0.18, 0.18, len + 0.18), CFrame.lookAt((a + b) / 2, b), hex("#1e5bc6"), {})
	end
	box(g, "MarkerTray", wbx - 4, wbx + 4, 4.8, 5, bz - 0.9, bz - 0.3, hex("#9aa1ab"), { Material = M.Metal })

	-- Left wall: shelves of track pieces, cones and tyres.
	local lx = -hw + 2.2
	for k = 0, 2 do
		local y = 1.4 + k * 3.6
		box(g, "Shelf", lx - 0.8, lx + 1.6, y, y + 0.25, -14, 14, hex("#596069"), { Material = M.Metal })
		for q = 0, 6 do
			local z = -12 + q * 4
			if (q + k) % 3 == 0 then
				cone(g, lx + 0.4, y + 0.25, z, 0.9)
			elseif (q + k) % 3 == 1 then
				for s = 0, 2 do
					box(g, "KerbPiece", lx - 0.2, lx + 1.2, y + 0.25 + s * 0.4, y + 0.6 + s * 0.4, z - 1.2, z + 1.2, if s % 2 == 0 then RED else WHITE, {})
				end
			else
				box(g, "PieceBox", lx - 0.4, lx + 1.4, y + 0.25, y + 2.2, z - 1.4, z + 1.4, hex("#c9a46a"), { Material = M.Cardboard })
				box(g, "PieceLabel", lx + 1.4, lx + 1.45, y + 0.9, y + 1.6, z - 0.8, z + 0.8, BLUE, {})
			end
		end
	end
	for _, z in { -14.2, 14.2 } do
		box(g, "ShelfPost", lx - 0.8, lx + 1.6, 0.05, 11.2, z - 0.2, z + 0.2, hex("#3a3f47"), { Material = M.Metal, CanCollide = true })
	end
	for k = 0, 3 do
		part(g, "Tyre", Vector3.new(1.8, 4, 4), BASE * CFrame.new(-hw + 4, 0.95 + k * 1.8, 22) * CFrame.Angles(0, 0, math.pi / 2), TYRE, { shape = "cyl", CanCollide = true })
	end
	for k = 0, 2 do
		part(g, "Tyre", Vector3.new(1.8, 4, 4), BASE * CFrame.new(-hw + 8.4, 0.95 + k * 1.8, 25) * CFrame.Angles(0, 0, math.pi / 2), TYRE, { shape = "cyl", CanCollide = true })
	end

	-- The bay behind the roll-up door: a lift, yellow lines, a red tool chest.
	box(g, "BayLine", 4, 32, 0.05, 0.08, -hd + 2, -hd + 2.5, YELLOW, {})
	box(g, "BayLine", 4, 4.5, 0.05, 0.08, -hd + 2, 10, YELLOW, {})
	box(g, "BayLine", 31.5, 32, 0.05, 0.08, -hd + 2, 10, YELLOW, {})
	for _, x in { 8, 28 } do
		box(g, "LiftPost", x - 1, x + 1, 0.05, 14, -6, -4, YELLOW, { Material = M.Metal, CanCollide = true })
		box(g, "LiftPostCap", x - 1.2, x + 1.2, 14, 14.4, -6.2, -3.8, hex("#3a3f47"), { Material = M.Metal })
		box(g, "LiftArm", x - 0.4, x + 0.4, 1.6, 2, -5.5, 2, hex("#3a3f47"), { Material = M.Metal })
	end
	box(g, "LiftBeam", 8, 28, 13.6, 14.2, -5.5, -4.5, YELLOW, { Material = M.Metal })
	box(g, "ToolChest", hw - 6, hw - 2.2, 0.05, 5, 14, 22, RED, { Material = M.Metal, CanCollide = true })
	for k = 0, 5 do
		box(g, "ChestDrawer", hw - 6.1, hw - 6, 0.6 + k * 0.7, 1.1 + k * 0.7, 14.4, 21.6, hex("#b02e25"), { Material = M.Metal })
		box(g, "ChestPull", hw - 6.25, hw - 6.1, 0.75 + k * 0.7, 0.95 + k * 0.7, 16, 20, hex("#c0c6ce"), { Material = M.Metal })
	end
	box(g, "ChestTop", hw - 6.2, hw - 2, 5, 5.3, 13.8, 22.2, hex("#2b2f36"), { Material = M.Metal })

	-- The sofa corner by the glass: a sofa, a rug, a low table with a trophy.
	local sx, sz = -28, -hd + 10
	box(g, "Rug", sx - 8, sx + 8, 0.05, 0.1, sz - 5, sz + 6, hex("#2a4f8f"), { Material = M.Fabric })
	box(g, "RugEdge", sx - 8.3, sx + 8.3, 0.04, 0.09, sz - 5.3, sz + 6.3, hex("#f2c200"), { Material = M.Fabric })
	box(g, "SofaSeat", sx - 6, sx + 6, 0.05, 1.8, sz + 3, sz + 6, hex("#30343b"), { Material = M.Fabric, CanCollide = true })
	box(g, "SofaBack", sx - 6, sx + 6, 1.8, 4, sz + 5.2, sz + 6, hex("#30343b"), { Material = M.Fabric, CanCollide = true })
	for _, e in { -1, 1 } do
		box(g, "SofaArm", sx + e * 6 - 0.4, sx + e * 6 + 0.4, 0.05, 2.6, sz + 3, sz + 6, hex("#262a30"), { Material = M.Fabric })
	end
	for q = -1, 1 do
		box(g, "Cushion", sx + q * 3.8 - 1.7, sx + q * 3.8 + 1.7, 1.8, 2.2, sz + 3.2, sz + 5.2, hex("#3c424b"), { Material = M.Fabric })
	end
	box(g, "LowTable", sx - 3, sx + 3, 1.2, 1.5, sz - 2, sz + 1, WOOD, { Material = M.Wood, CanCollide = true })
	box(g, "LowTableLeg", sx - 2.8, sx - 2.4, 0.05, 1.2, sz - 1.8, sz - 1.4, hex("#3a3f47"), {})
	box(g, "LowTableLeg", sx + 2.4, sx + 2.8, 0.05, 1.2, sz + 0.4, sz + 0.8, hex("#3a3f47"), {})
	box(g, "LowTableLeg", sx - 2.8, sx - 2.4, 0.05, 1.2, sz + 0.4, sz + 0.8, hex("#3a3f47"), {})
	box(g, "LowTableLeg", sx + 2.4, sx + 2.8, 0.05, 1.2, sz - 1.8, sz - 1.4, hex("#3a3f47"), {})
	box(g, "TrophyBase", sx - 0.5, sx + 0.5, 1.5, 1.9, sz - 1, sz, hex("#2b2f36"), {})
	part(g, "TrophyCup", Vector3.new(1.2, 1, 1), BASE * CFrame.new(sx, 2.5, sz - 0.5) * CFrame.Angles(0, 0, math.pi / 2), hex("#f2c200"), { shape = "cyl", Material = M.Metal, Reflectance = 0.2 })
	part(g, "TrophyTop", Vector3.new(1.1, 1.1, 1.1), BASE * CFrame.new(sx, 3.2, sz - 0.5), hex("#f2c200"), { shape = "ball", Material = M.Metal, Reflectance = 0.2 })
	-- A plant by the door.
	part(g, "Planter", Vector3.new(2.6, 2.4, 2.4), BASE * CFrame.new(-19, 1.25, -hd + 3) * CFrame.Angles(0, 0, math.pi / 2), hex("#e8ebef"), { shape = "cyl" })
	for k = 0, 4 do
		local a = k / 5 * math.pi * 2
		part(g, "Leaf", Vector3.new(1.8, 1.4, 1.8), BASE * CFrame.new(-19 + math.cos(a) * 0.5, 3.1 + (k % 2) * 0.6, -hd + 3 + math.sin(a) * 0.5), hex("#3f8a3a"), { shape = "ball", Material = M.Grass })
	end
end

-- Outside the front: the forecourt to the paddock, flag banners, planters, cones.
local function outside(into: Instance)
	local g = model("Outside", into)
	local hd = TrackLab.D / 2
	local F = TrackLab.FORECOURT
	box(g, "Forecourt", -26, 26, -0.6, -0.5, -hd - F, -hd - 2, hex("#c7c9cc"), { Material = M.Concrete, CanCollide = true })
	box(g, "Step", -17, -3, -0.5, 0, -hd - 2.6, -hd - 2, CONCRETE, { Material = M.Concrete, CanCollide = true })
	-- A blue path painted to the door.
	box(g, "PathStripe", -11.5, -8.5, -0.5, -0.47, -hd - F, -hd - 2.6, BLUE, {})
	for k = 0, 5 do
		local z = -hd - F + 3 + k * 4.6
		box(g, "PathChevron", -12, -8, -0.5, -0.46, z, z + 0.6, WHITE, {})
	end
	-- Flag banners each side of the forecourt.
	for _, x in { -24, 24 } do
		local z = -hd - F + 5
		part(g, "FlagPole", Vector3.new(16, 0.5, 0.5), BASE * CFrame.new(x, 7.5, z) * CFrame.Angles(0, 0, math.pi / 2), hex("#c0c6ce"), { shape = "cyl", Material = M.Metal })
		part(g, "FlagFoot", Vector3.new(0.6, 2, 2), BASE * CFrame.new(x, -0.2, z) * CFrame.Angles(0, 0, math.pi / 2), hex("#3a3f47"), { shape = "cyl", Material = M.Metal })
		box(g, "Banner", x + 0.3, x + 0.45, 6, 15, z - 3.4, z - 0.3, BLUE, { Material = M.Fabric })
		box(g, "BannerArm", x, x + 0.45, 14.8, 15.2, z - 3.6, z, hex("#c0c6ce"), { Material = M.Metal })
		for k = 0, 2 do
			box(g, "BannerChequer", x + 0.46, x + 0.5, 6.4 + k * 0.8, 7.2 + k * 0.8, z - 3.4, z - 1.85, if k % 2 == 0 then WHITE else TYRE, {})
			box(g, "BannerChequer", x + 0.46, x + 0.5, 6.4 + k * 0.8, 7.2 + k * 0.8, z - 1.85, z - 0.3, if k % 2 == 0 then TYRE else WHITE, {})
		end
	end
	-- Planters along the glass.
	for _, x in { -36, -30, -24 } do
		box(g, "Planter", x - 2.4, x + 2.4, -0.5, 1.6, -hd - 3.6, -hd - 1.2, hex("#596069"), { Material = M.Concrete, CanCollide = true })
		for k = 0, 2 do
			part(g, "Shrub", Vector3.new(2, 1.8, 1.8), BASE * CFrame.new(x - 1.4 + k * 1.4, 2.2, -hd - 2.4), hex("#4a8f3c"):Lerp(hex("#2f6f2a"), k / 3), { shape = "ball", Material = M.Grass })
		end
	end
	-- Cones by the roll-up door.
	for k = 0, 2 do
		cone(g, 8 + k * 8, -0.5, -hd - 3, 1.4)
	end
end

-- Builds the whole Lab into `into`.
-- Track of the Week on the blueprint table (server/TrackLab part 3): a little model of the winning
-- track in its look in place of the sample oval, and a gold plaque behind it with its name.
-- champ: { p, th, a, b } (a and b name it, shared/TrackKit.name), or nil for the sample oval.
local MINI_LOOKS: { [string]: { string } } = {
	-- ground, road, kerb, kerb 2 (shared/TrackStage.LOOKS' colours)
	raceway = { "#86a660", "#43474e", "#e0262f", "#f4f4ef" },
	snow = { "#eef3f8", "#4a4f58", "#2f7fe0", "#f4f4ef" },
	desert = { "#e2c48c", "#4b4640", "#ff8a00", "#f4f4ef" },
	neon = { "#17142b", "#3a3d5c", "#ff3fd4", "#3fe0ff" }, -- (road lifted off the dark ground at this size)
}
function TrackLab.showChamp(into: Instance, champ: any): Model?
	local TrackKit = (if env.game then require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("TrackKit")) else (require :: any)("./TrackKit")) :: any
	local inside = into:FindFirstChild("Inside", true)
	if not inside then
		return nil
	end
	local old = inside:FindFirstChild("ChampTrack")
	if old then
		old:Destroy()
	end
	local sample = inside:FindFirstChild("MiniTrack") :: Model?
	local pieces = champ and type(champ.p) == "string" and TrackKit.decode(champ.p)
	local walk = pieces and TrackKit.walk(pieces)
	if not (walk and walk.closed and not walk.problem) then
		if sample then
			for _, d in sample:GetDescendants() do
				if d:IsA("BasePart") then
					d.Transparency = 0
				end
			end
		end
		return nil
	end
	-- (The sample oval steps aside: hidden, kept for a week with no winner.)
	if sample then
		for _, d in sample:GetDescendants() do
			if d:IsA("BasePart") then
				d.Transparency = 1
			end
		end
	end
	local look = MINI_LOOKS[champ.th] or MINI_LOOKS.raceway
	local g = model("ChampTrack", inside)
	local line = TrackKit.line(pieces, walk)
	local x0, x1, z0, z1 = math.huge, -math.huge, math.huge, -math.huge
	for _, pt in line.points do
		x0, x1 = math.min(x0, pt.x), math.max(x1, pt.x)
		z0, z1 = math.min(z0, pt.z), math.max(z1, pt.z)
	end
	-- Fitted into the table's middle (seen from the front, +x of the track to the left, as the
	-- builder shows it).
	local tx, tz, top = 0, 3.4, 3.4 + 0.47
	local W, D = 15, 6.6
	local edge = TrackKit.HALF * 1.4
	local k = math.min(W / (x1 - x0 + 2 * edge), D / (z1 - z0 + 2 * edge))
	local mx, mz = (x0 + x1) / 2, (z0 + z1) / 2
	local function at(x: number, y: number, z: number): Vector3
		return Vector3.new(tx + (x - mx) * k, top + 0.3 + y * k * 0.6, tz + (z - mz) * k)
	end
	-- (The ground hugs the track, a stud past its kerbs.)
	local bw, bd = (x1 - x0 + 2 * edge) * k / 2 + 0.6, (z1 - z0 + 2 * edge) * k / 2 + 0.6
	box(g, "ChampBase", tx - bw, tx + bw, top, top + 0.25, tz - bd, tz + bd, hex(look[1]), { Material = if champ.th == "snow" then M.Snow elseif champ.th == "desert" then M.Sand elseif champ.th == "neon" then M.SmoothPlastic else M.Grass })
	local roadW = math.max(TrackKit.HALF * 2 * k, 0.5)
	local step = 20
	local s, n = 0, 0
	while s < line.length do
		local ax, ay, az = TrackKit.at(line, s)
		local bx, by, bz = TrackKit.at(line, math.min(s + step, line.length))
		local a, b = at(ax, ay, az), at(bx, by, bz)
		local len = (b - a).Magnitude
		if len > 0.01 then
			local cf = BASE * CFrame.lookAt((a + b) / 2, b)
			part(g, "ChampRoad", Vector3.new(roadW, 0.12, len + roadW * 0.5), cf, hex(look[2]), {})
			-- Kerbs both sides, in the look's two colours by turns.
			for _, side in { -1, 1 } do
				part(g, "ChampKerb", Vector3.new(roadW * 0.16, 0.14, len), cf * CFrame.new(side * roadW * 0.58, 0.01, 0), hex(if n % 2 == 0 then look[3] else look[4]), { Material = if champ.th == "neon" then M.Neon else M.SmoothPlastic })
			end
		end
		s += step
		n += 1
	end
	-- Loops stand up as hoops.
	for i, q in pieces do
		if q.k == "loop" then
			local cells = TrackKit.cells(q)
			local ax, az = TrackKit.middle(cells[1][1], cells[1][2])
			local bx, bz = ax, az
			if #cells > 1 then
				bx, bz = TrackKit.middle(cells[#cells][1], cells[#cells][2])
			end
			local level = walk.levels[i] or 0
			local mid = at((ax + bx) / 2, level * TrackKit.LEVEL, (az + bz) / 2)
			local along = Vector3.new(bx - ax, 0, bz - az)
			local dir = if along.Magnitude > 0.01 then along.Unit else Vector3.new(0, 0, 1)
			local r = TrackKit.LOOP_R * k
			local segs = 14
			for j = 1, segs do
				local t0, t1 = (j - 1) / segs * 2 * math.pi, j / segs * 2 * math.pi
				local p0 = mid + dir * math.sin(t0) * r + Vector3.new(0, r - math.cos(t0) * r, 0)
				local p1 = mid + dir * math.sin(t1) * r + Vector3.new(0, r - math.cos(t1) * r, 0)
				part(g, "ChampHoop", Vector3.new(roadW * 0.8, 0.12, (p1 - p0).Magnitude + 0.05), BASE * CFrame.lookAt((p0 + p1) / 2, p1), hex(look[2]), {})
			end
		end
	end
	-- Its scenery and start gantry, small.
	for i, q in pieces do
		local cx, cz = TrackKit.middle(q.x, q.z)
		local level = walk.levels[i] or 0
		local c = at(cx, level * TrackKit.LEVEL, cz) - Vector3.new(0, 0.18, 0)
		if q.k == "trees" then
			for _, o in { { -0.25, -0.2 }, { 0.3, 0.15 }, { -0.05, 0.35 } } do
				local p = c + Vector3.new(o[1], 0, o[2]) * (TrackKit.TILE * k * 0.5)
				part(g, "ChampTrunk", Vector3.new(0.12, 0.35, 0.12), BASE * CFrame.new(p + Vector3.new(0, 0.17, 0)), hex("#6b4a2e"), {})
				part(g, "ChampLeaves", Vector3.new(0.55, 0.55, 0.55), BASE * CFrame.new(p + Vector3.new(0, 0.55, 0)), if champ.th == "snow" then hex("#3f6b4c") else hex("#3f8f3a"), { shape = "ball" })
			end
		elseif q.k == "stand" then
			local yaw = CFrame.Angles(0, -(q.r or 0) * math.pi / 2, 0)
			part(g, "ChampStand", Vector3.new(TrackKit.TILE * k * 0.8, 0.5, TrackKit.TILE * k * 0.35), BASE * CFrame.new(c + Vector3.new(0, 0.25, 0)) * yaw, hex("#d8dde3"), {})
			part(g, "ChampStandRoof", Vector3.new(TrackKit.TILE * k * 0.86, 0.08, TrackKit.TILE * k * 0.4), BASE * CFrame.new(c + Vector3.new(0, 0.62, 0)) * yaw, BLUE, {})
		elseif q.k == "start" then
			local yaw = CFrame.Angles(0, -(q.r or 0) * math.pi / 2, 0)
			local cf = BASE * CFrame.new(c) * yaw
			for _, side in { -1, 1 } do
				part(g, "ChampGantry", Vector3.new(0.12, 1, 0.12), cf * CFrame.new(side * roadW * 0.7, 0.5, 0), WHITE, {})
			end
			part(g, "ChampGantry", Vector3.new(roadW * 1.5, 0.22, 0.18), cf * CFrame.new(0, 1, 0), RED, {})
		end
	end
	-- The plaque behind it, facing the front: TRACK OF THE WEEK over the track's name.
	local py = top + 0.25
	box(g, "ChampPost", tx - 0.12, tx + 0.12, py, py + 0.6, tz + bd + 0.5, tz + bd + 0.7, hex("#3a3f47"), { Material = M.Metal })
	local head = box(g, "ChampPlaqueHead", tx - 4, tx + 4, py + 1.75, py + 2.35, tz + bd + 0.45, tz + bd + 0.65, hex("#ffc531"), { Material = M.Metal })
	words(head, "TRACK OF THE WEEK", Enum.NormalId.Front, hex("#3a2600"))
	local plaque = box(g, "ChampPlaqueName", tx - 4, tx + 4, py + 0.6, py + 1.75, tz + bd + 0.45, tz + bd + 0.65, hex("#14213d"), {})
	words(plaque, string.upper(TrackKit.name(champ.a or 1, champ.b or 1)), Enum.NormalId.Front, hex("#ffffff"), hex("#0b1530"))
	return g
end

function TrackLab.build(into: Instance)
	local root = model("Lab", into)
	shell(root)
	signs(root)
	inside(root)
	outside(root)
end

return TrackLab
