--!strict
-- Sparkplug Customs, the build-your-own car workshop (shared/Workshop has its rules and Kegan's
-- prices): a red brick garage with three open bays in the spare field off the hub's +x, +z corner
-- (grid cell 1, 1: shared/TownSquare.SPARE), just past the Car Meet lot. Drive in off the ring
-- road (z = 700), onto one of the three lifts, and press G: client/Workshop opens the builder.
--
-- The shop faces the road (its own -z, the world's -z): a paved apron from the road's kerb up to
-- its three bay doors, a glass parts counter at its +x end, the name in big letters along its
-- front, a giant spark plug on its roof and a pylon sign at the way in. Plain chunky parts in the
-- hub's style (shared/MotorRow): big readable shapes, layered trims, saturated colours, Roblox
-- materials, no meshes, shadows only on the big pieces.
--
-- The layout is plain numbers (in the shop's own frame: x across, the world's x less CX; z from
-- the shop's middle, the world's z less CZ) so plain Luau (tests) can read it; parts are made only
-- in build (server/World).

-- (Roblox's `game`, looked up so plain Luau (the tests) can load this too.)
local FlatPaint = (function(): any
	local env = (getfenv(1) :: any)
	return if env.game
		then require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("FlatPaint")) :: any
		else (require :: any)("./FlatPaint")
end)()

local Sparkplug = {}

Sparkplug.NAME = "Sparkplug Customs"
Sparkplug.CX = 1000
Sparkplug.CZ = 870
Sparkplug.TOP = -0.5 -- the apron and the shop floor: the world roads' top (server/World RoadTop)
Sparkplug.ROAD_LINE = 700 -- the ring road it comes off (along x, its +z kerb)
Sparkplug.ROAD_KERB = 725 -- that road's +z kerb (road middle 700, half 22, kerb 3)
-- The shop: its front (the bay doors) at z FRONT, its back wall at BACK, its sides at ±HALF.
Sparkplug.FRONT = -34
Sparkplug.BACK = 34
Sparkplug.HALF = 76
Sparkplug.HEIGHT = 28
Sparkplug.DOOR_H = 18 -- the bay doors' opening
-- The three bays (their middles along x), each BAY_W wide; the lifts stand LIFT_Z in.
Sparkplug.BAYS = { -50, -22, 6 }
Sparkplug.BAY_W = 24
Sparkplug.LIFT_Z = -4
Sparkplug.LIFT = { w = 13, d = 24 } -- the lift's pad (a car stops on it)
-- The parts counter at the shop's +x end.
Sparkplug.OFFICE = { x0 = 22, x1 = 74 }
-- The apron in front: from the road's kerb to the shop's front, this wide each way.
Sparkplug.APRON = 104
Sparkplug.DRIVE = 70 -- half the opening in the road's kerb
-- The pylon sign at the way in (frame x, z).
Sparkplug.PYLON = { x = -124, z = -122 }

-- The Build Wall (the server's three most voted builds this week, on lit turntables) on a stage
-- in front of the parts counter, and the Build of the Week podium on the apron's other side
-- (server/BuildVotes puts the cars on them). Frame x, z.
Sparkplug.WALL = { x0 = 36, x1 = 90, z0 = -70, z1 = -46, h = 1.6, slots = { 81, 63, 45 }, z = -58, d = 15 }
Sparkplug.PODIUM = { x = -78, z = -58, d = 18, h = 2.2 }

-- Where each Build Wall car and the Build of the Week stand: world CFrame on the turntable or
-- podium top, nose to the road (-z).
function Sparkplug.wallSpots(): { CFrame }
	local out = {}
	local W = Sparkplug.WALL
	for _, x in W.slots do
		local wx, wz = Sparkplug.toWorld(x, W.z)
		table.insert(out, CFrame.new(wx, Sparkplug.TOP + W.h + 0.5, wz) * CFrame.Angles(0, math.pi, 0))
	end
	return out
end
function Sparkplug.podiumSpot(): CFrame
	local P = Sparkplug.PODIUM
	local wx, wz = Sparkplug.toWorld(P.x, P.z)
	return CFrame.new(wx, Sparkplug.TOP + P.h, wz) * CFrame.Angles(0, math.pi, 0)
end

-- Frame (x, z) -> world (x, z).
function Sparkplug.toWorld(x: number, z: number): (number, number)
	return Sparkplug.CX + x, Sparkplug.CZ + z
end
function Sparkplug.toLocal(x: number, z: number): (number, number)
	return x - Sparkplug.CX, z - Sparkplug.CZ
end

-- Each lift's middle, world (x, z), by bay.
function Sparkplug.lifts(): { { number } }
	local out = {}
	for _, bx in Sparkplug.BAYS do
		local x, z = Sparkplug.toWorld(bx, Sparkplug.LIFT_Z)
		table.insert(out, { x, z })
	end
	return out
end

-- Which lift (1-3) a car at world (x, z) stands on, or nil.
function Sparkplug.onLift(x: number, z: number): number?
	local lx, lz = Sparkplug.toLocal(x, z)
	for i, bx in Sparkplug.BAYS do
		if math.abs(lx - bx) <= Sparkplug.LIFT.w / 2 + 2 and math.abs(lz - Sparkplug.LIFT_Z) <= Sparkplug.LIFT.d / 2 + 2 then
			return i
		end
	end
	return nil
end

-- The rectangles (frame x0, x1, z0, z1) it paves or builds on: the apron and the shop.
local function rects(): { { number } }
	local S = Sparkplug
	local kerbZ = S.ROAD_KERB - S.CZ
	return {
		{ -S.APRON, S.APRON, kerbZ, S.FRONT },
		{ -S.HALF - 14, S.HALF + 14, S.FRONT, S.BACK + 12 },
	}
end

local holeCache: { { number } }? = nil
-- The same in world x0, x1, z0, z1 (the meadow's holes, server/World).
function Sparkplug.holes(): { { number } }
	if holeCache then
		return holeCache
	end
	local out = {}
	for _, r in rects() do
		local x0, z0 = Sparkplug.toWorld(r[1], r[3])
		local x1, z1 = Sparkplug.toWorld(r[2], r[4])
		table.insert(out, { x0, x1, z0, z1 })
	end
	holeCache = out
	return out
end

-- Whether world (x, z) is anywhere it uses, or within margin studs of it (trees, lamps and signs
-- keep off: shared/RoadClear, client/WorldLife).
function Sparkplug.covers(x: number, z: number, margin: number?): boolean
	local m = margin or 0
	for _, h in Sparkplug.holes() do
		if x >= h[1] - m and x <= h[2] + m and z >= h[3] - m and z <= h[4] + m then
			return true
		end
	end
	-- (The pylon at the way in.)
	local px, pz = Sparkplug.toWorld(Sparkplug.PYLON.x, Sparkplug.PYLON.z)
	return math.abs(x - px) <= 15 + m and math.abs(z - pz) <= 5 + m
end

-- The opening in the ring road's +z kerb: { side, x0, x1 } (server/World road()).
function Sparkplug.kerbGaps(): { { number } }
	local x0 = Sparkplug.toWorld(-Sparkplug.DRIVE, 0)
	local x1 = Sparkplug.toWorld(Sparkplug.DRIVE, 0)
	return { { 1, x0, x1 } }
end

-- Where the Warp menu's Go! puts you: on the apron, facing the middle bay.
function Sparkplug.warpSpot(): { x: number, y: number, z: number, dx: number, dz: number }
	local x, z = Sparkplug.toWorld(Sparkplug.BAYS[2], Sparkplug.FRONT - 58)
	return { x = x, y = Sparkplug.TOP, z = z, dx = 0, dz = 1 }
end

-- Whether a player at world (x, z) is at the shop (the builder's server check, server/Workshop).
function Sparkplug.near(x: number, z: number): boolean
	return Sparkplug.covers(x, z, 30)
end

function Sparkplug.frame(): CFrame
	return CFrame.new(Sparkplug.CX, 0, Sparkplug.CZ)
end

function Sparkplug.build(parent: Instance): Model
	local S = Sparkplug
	local M = Enum.Material
	local F = S.frame()
	local T = S.TOP

	local BRICK = Color3.fromHex("#c8452c")
	local BRICK_DARK = Color3.fromHex("#8e2c1c")
	local CREAM = Color3.fromHex("#f6ecd6")
	local NAVY = Color3.fromHex("#16233f")
	local NAVY_LIGHT = Color3.fromHex("#2a3d66")
	local GOLD = Color3.fromHex("#ffc531")
	local ORANGE = Color3.fromHex("#ff7a1a")
	local WHITE = Color3.fromHex("#f7f3ea")
	local CERAMIC = Color3.fromHex("#f2efe6")
	local STEEL = Color3.fromHex("#aab4c0")
	local STEEL_DARK = Color3.fromHex("#5d6670")
	local IRON = Color3.fromHex("#2b3238")
	local ASPHALT = Color3.fromHex("#3f434b")
	local CONCRETE = Color3.fromHex("#c9c6bd")
	local LINE = Color3.fromHex("#f4f4ef")
	local YELLOW = Color3.fromHex("#f2c94c")
	local RED = Color3.fromHex("#e53935")
	local GLASS = Color3.fromHex("#9fd8ff")
	local CYAN = Color3.fromHex("#3fe0ff")
	local TYRE = Color3.fromHex("#1d1f22")
	local LEAF = Color3.fromHex("#3f6f4a")
	local SOIL = Color3.fromHex("#5a3a28")
	local CHEST = { RED, Color3.fromHex("#2f6fe4"), ORANGE }
	local LUCKIEST = Font.new("rbxasset://fonts/families/LuckiestGuy.json")
	local SignText = require(script.Parent:WaitForChild("SignText")) :: any

	local m = Instance.new("Model")
	m.Name = "SparkplugCustoms"
	m.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	m.Parent = parent
	local detail = Instance.new("Model")
	detail.Name = "SparkplugDetail"
	detail.Parent = parent

	local function box(p: Instance, name: string, size: Vector3, x: number, y: number, z: number, color: Color3, opts: { [string]: any }?, turn: CFrame?): Part
		local b = Instance.new("Part")
		b.Name = name
		b.Anchored = true
		b.CanTouch = false
		b.CastShadow = false
		b.Size = size
		b.CFrame = F * CFrame.new(x, y, z) * (turn or CFrame.identity)
		b.Color = color
		b.Material = M.SmoothPlastic
		b.TopSurface = Enum.SurfaceType.Smooth
		b.BottomSurface = Enum.SurfaceType.Smooth
		if opts then
			for k, v in opts do
				(b :: any)[k] = v
			end
		end
		b.Parent = p
		return b
	end
	local UP = CFrame.Angles(0, 0, math.pi / 2)
	local ALONG_Z = CFrame.Angles(0, math.pi / 2, 0)
	local function drum(p: Instance, name: string, d: number, h: number, x: number, y: number, z: number, color: Color3, opts: { [string]: any }?): Part
		local b = box(p, name, Vector3.new(h, d, d), x, y + h / 2, z, color, opts, UP)
		b.Shape = Enum.PartType.Cylinder
		return b
	end
	local function bar(p: Instance, name: string, d: number, len: number, x: number, y: number, z: number, color: Color3, alongZ: boolean, opts: { [string]: any }?): Part
		local b = box(p, name, Vector3.new(len, d, d), x, y, z, color, opts, if alongZ then ALONG_Z else nil)
		b.Shape = Enum.PartType.Cylinder
		return b
	end
	local function ball(p: Instance, name: string, d: number, x: number, y: number, z: number, color: Color3, opts: { [string]: any }?): Part
		local b = box(p, name, Vector3.new(d, d, d), x, y, z, color, opts)
		b.Shape = Enum.PartType.Ball
		return b
	end
	local function light(b: BasePart, range: number, color: Color3?, brightness: number?)
		local l = Instance.new("PointLight")
		l.Color = color or Color3.fromHex("#ffe2a8")
		l.Range = range
		l.Brightness = brightness or 1.2
		l.Shadows = false
		l.Parent = b
	end
	-- Words on a board's face (toward the road, the frame's -z: its Front face), centred, in the
	-- sign font with an outline.
	local function words(b: BasePart, text: string, color: Color3, stroke: Color3, font: Font?, face: Enum.NormalId?, scale: number?)
		local gui = Instance.new("SurfaceGui")
		gui.Face = face or Enum.NormalId.Front
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = 24
		gui.LightInfluence = 0
		gui.MaxDistance = 900
		gui.Parent = b
		local t = Instance.new("TextLabel")
		t.Name = "Text"
		t.Size = UDim2.fromScale(1, 1)
		t.BackgroundTransparency = 1
		t.Text = text
		t.TextScaled = true
		t.FontFace = font or LUCKIEST
		t.TextColor3 = color
		t.Parent = gui
		local w, h = SignText.face(b.Size.X, b.Size.Y, b.Size.Z, (face or Enum.NormalId.Front).Name)
		local pw, ph = w * 24, h * 24
		SignText.pad(t, pw, ph, scale)
		local s = Instance.new("UIStroke")
		s.Color = stroke
		s.Thickness = SignText.outline(ph, 6)
		s.LineJoinMode = Enum.LineJoinMode.Round
		s.Parent = t
		if (font or LUCKIEST) == LUCKIEST then
			SignText.mark(t, "LuckiestGuy")
		end
	end
	local function hazard(p: Instance, len: number, x: number, y: number, z: number, alongZ: boolean)
		-- Yellow and black stripes along an edge.
		local n = math.max(2, math.floor(len / 2))
		for k = 0, n - 1 do
			local at = -len / 2 + (k + 0.5) * len / n
			local c = if k % 2 == 0 then YELLOW else IRON
			if alongZ then
				box(p, "Hazard", Vector3.new(0.8, 0.12, len / n), x, y, z + at, c, { CanCollide = false })
			else
				box(p, "Hazard", Vector3.new(len / n, 0.12, 0.8), x + at, y, z, c, { CanCollide = false })
			end
		end
	end

	-- ── The apron ───────────────────────────────────────────────────────────────────────
	local kerbZ = S.ROAD_KERB - S.CZ
	local apron = Instance.new("Model")
	apron.Name = "Apron"
	apron.Parent = m
	local depth = S.FRONT - kerbZ
	box(apron, "Apron", Vector3.new(2 * S.APRON, 2, depth), 0, T - 1, kerbZ + depth / 2, ASPHALT, { Material = M.Asphalt })
	-- The shop floor (and the strip round it), smooth concrete.
	box(apron, "ShopFloor", Vector3.new(2 * S.HALF + 28, 2, S.BACK + 12 - S.FRONT), 0, T - 1, (S.FRONT + S.BACK + 12) / 2, CONCRETE, { Material = M.Concrete })
	-- A lane up to each bay: dashed guide lines either side and a big arrow.
	for i, bx in S.BAYS do
		for _, side in { -1, 1 } do
			for k = 0, 4 do
				FlatPaint.mark(box(apron, "LaneLine", Vector3.new(0.8, 0.1, 6), bx + side * (S.BAY_W / 2 - 1), T + 0.05, S.FRONT - 8 - k * 11, LINE, { CanCollide = false }), 0.1, 0.03)
			end
		end
		-- An arrow pointing in: shaft and head.
		-- (The head's two bars meet at its tip, toward the shop.)
		FlatPaint.mark(box(apron, "Arrow", Vector3.new(2.4, 0.1, 12), bx, T + 0.05, S.FRONT - 29, LINE, { CanCollide = false }), 0.1, 0.03)
		local tipZ, lean = S.FRONT - 19.5, math.rad(42)
		for _, side in { -1, 1 } do
			local half = 3.6
			FlatPaint.mark(box(apron, "ArrowHead", Vector3.new(2.2, 0.1, 2 * half), bx + side * half * math.sin(lean), T + 0.05, tipZ - half * math.cos(lean), LINE, { CanCollide = false }, CFrame.Angles(0, -side * lean, 0)), 0.1, 0.03)
		end
		-- The bay's number on the asphalt.
		local num = box(apron, "BayNumber", Vector3.new(9, 0.1, 9), bx, T + 0.06, S.FRONT - 46, ASPHALT, { CanCollide = false, Material = M.Asphalt })
		words(num, tostring(i), YELLOW, IRON, LUCKIEST, Enum.NormalId.Top)
	end
	-- Parking bays along the apron's sides (for people walking in).
	for _, side in { -1, 1 } do
		for k = 0, 3 do
			FlatPaint.mark(box(apron, "BayLine", Vector3.new(16, 0.1, 0.6), side * (S.APRON - 9), T + 0.05, kerbZ + 30 + k * 14, LINE, { CanCollide = false }), 0.1, 0.03)
		end
	end
	-- Planters along the apron's edges (no hard edge where the paving meets the meadow).
	for _, side in { -1, 1 } do
		box(detail, "Planter", Vector3.new(4, 2.2, depth - 40), side * (S.APRON + 2), T + 1.1, kerbZ + 20 + (depth - 40) / 2, BRICK_DARK, { Material = M.Brick })
		box(detail, "PlanterSoil", Vector3.new(3.2, 0.3, depth - 42), side * (S.APRON + 2), T + 2.25, kerbZ + 20 + (depth - 40) / 2, SOIL, { Material = M.Ground })
		for k = 0, 4 do
			ball(detail, "Shrub", 4.2, side * (S.APRON + 2), T + 3.6, kerbZ + 28 + k * ((depth - 56) / 4), LEAF, { Material = M.Grass, CanCollide = false })
		end
	end

	-- ── The shop ────────────────────────────────────────────────────────────────────────
	local shop = Instance.new("Model")
	shop.Name = "Shop"
	shop.Parent = m
	local H, FZ, BZ, HT = S.HALF, S.FRONT, S.BACK, S.HEIGHT
	local DH = S.DOOR_H
	-- Back and side walls (brick, a darker plinth).
	box(shop, "BackWall", Vector3.new(2 * H, HT, 2), 0, T + HT / 2, BZ - 1, BRICK, { Material = M.Brick, CastShadow = true })
	for _, side in { -1, 1 } do
		box(shop, "SideWall", Vector3.new(2, HT, BZ - FZ), side * (H - 1), T + HT / 2, (FZ + BZ) / 2, BRICK, { Material = M.Brick, CastShadow = true })
		box(shop, "Plinth", Vector3.new(2.4, 2.4, BZ - FZ + 0.4), side * (H - 1), T + 1.2, (FZ + BZ) / 2, BRICK_DARK, { Material = M.Brick })
		-- Corner piers, cream, up past the roof line.
		box(shop, "Pier", Vector3.new(4, HT + 3, 4), side * (H - 1), T + (HT + 3) / 2, FZ + 1, CREAM, { Material = M.Concrete, CastShadow = true })
		box(shop, "Pier", Vector3.new(4, HT + 3, 4), side * (H - 1), T + (HT + 3) / 2, BZ - 1, CREAM, { Material = M.Concrete, CastShadow = true })
		box(shop, "PierCap", Vector3.new(5, 1, 5), side * (H - 1), T + HT + 3.5, FZ + 1, GOLD, { Material = M.Metal })
	end
	box(shop, "BackPlinth", Vector3.new(2 * H, 2.4, 2.4), 0, T + 1.2, BZ - 1, BRICK_DARK, { Material = M.Brick })
	-- A light ceiling under the roof (the bay lights hang from it).
	box(shop, "Ceiling", Vector3.new(2 * H - 4, 0.2, BZ - FZ - 4), 0, T + HT - 0.1, (FZ + BZ) / 2 + 1, Color3.fromHex("#e9e4d8"), { Material = M.SmoothPlastic })
	-- High windows along each side wall, in cream frames with sills.
	for _, side in { -1, 1 } do
		for k = -1, 1 do
			local wz = (FZ + BZ) / 2 + k * 18
			box(shop, "SideWindowFrame", Vector3.new(2.6, 7.4, 12.4), side * (H - 1), T + 17, wz, CREAM, { Material = M.Concrete })
			box(shop, "SideWindow", Vector3.new(2.8, 6, 11), side * (H - 1), T + 17, wz, GLASS, { Material = M.Glass, Transparency = 0.35 })
			box(shop, "SideWindowBar", Vector3.new(2.9, 6, 0.5), side * (H - 1), T + 17, wz, CREAM, { Material = M.Concrete })
			box(shop, "SideWindowSill", Vector3.new(3.4, 0.6, 13.2), side * (H - 1), T + 13.1, wz, CREAM, { Material = M.Concrete })
		end
	end
	-- The roof: a slab with a cream parapet and a navy cornice along the front.
	box(shop, "Roof", Vector3.new(2 * H, 1.4, BZ - FZ), 0, T + HT + 0.7, (FZ + BZ) / 2, STEEL_DARK, { Material = M.Metal, CastShadow = true })
	box(shop, "Parapet", Vector3.new(2 * H + 2, 2.4, 1.6), 0, T + HT + 2.6, BZ - 0.8, CREAM, { Material = M.Concrete })
	for _, side in { -1, 1 } do
		box(shop, "Parapet", Vector3.new(1.6, 2.4, BZ - FZ), side * (H - 0.8), T + HT + 2.6, (FZ + BZ) / 2, CREAM, { Material = M.Concrete })
	end
	-- The front: pillars between the bays, the header over the doors, the name band above it.
	local pillars = { -H + 2, -36, -8, 20 }
	for _, px in pillars do
		box(shop, "FrontPillar", Vector3.new(4, DH, 2.4), px, T + DH / 2, FZ + 1.2, BRICK, { Material = M.Brick, CastShadow = true })
		box(shop, "PillarGuard", Vector3.new(4.4, 3, 2.8), px, T + 1.5, FZ + 1.2, YELLOW, { Material = M.SmoothPlastic })
		box(shop, "PillarGuardStripe", Vector3.new(4.5, 0.6, 2.9), px, T + 2, FZ + 1.2, IRON)
	end
	box(shop, "Header", Vector3.new(2 * H, HT - DH, 2.4), 0, T + DH + (HT - DH) / 2, FZ + 1.2, BRICK, { Material = M.Brick, CastShadow = true })
	box(shop, "Lintel", Vector3.new(2 * H, 1.2, 3.0), 0, T + DH + 0.5, FZ + 1.2, CREAM, { Material = M.Concrete })
	box(shop, "Cornice", Vector3.new(2 * H + 4, 1.6, 4.4), 0, T + HT + 0.4, FZ + 0.9, NAVY, { Material = M.Metal })
	-- The name, big along the front: a navy board with a gold frame.
	local nameW, nameH = 96, 7.4
	box(shop, "NameFrame", Vector3.new(nameW + 1.6, nameH + 1.6, 0.6), -14, T + DH + 4.8, FZ - 0.1, GOLD, { Material = M.Metal })
	local nameBoard = box(shop, "NameBoard", Vector3.new(nameW, nameH, 0.6), -14, T + DH + 4.8, FZ - 0.5, NAVY)
	words(nameBoard, "SPARKPLUG CUSTOMS", WHITE, IRON)
	-- Bulb lights round the name (warm, steady: a small soft glow each).
	for k = 0, 23 do
		local bx = -14 - nameW / 2 + (k + 0.5) * nameW / 24
		ball(shop, "Bulb", 0.7, bx, T + DH + 4.8 + nameH / 2 + 1.2, FZ - 0.6, Color3.fromHex("#ffe9b0"), { Material = M.Neon, CanCollide = false })
		ball(shop, "Bulb", 0.7, bx, T + DH + 4.8 - nameH / 2 - 1.2, FZ - 0.6, Color3.fromHex("#ffe9b0"), { Material = M.Neon, CanCollide = false })
	end
	-- Each bay: its rolled-up door, its number, a lift, a light strip and the tools along its walls.
	for i, bx in S.BAYS do
		local half = S.BAY_W / 2
		-- The door, rolled up in its drum under the lintel, and its side tracks.
		bar(shop, "DoorRoll", 2.6, S.BAY_W, bx, T + DH - 1.4, FZ + 2.6, STEEL, false, { Material = M.DiamondPlate })
		for _, side in { -1, 1 } do
			box(shop, "DoorTrack", Vector3.new(0.6, DH - 2, 0.8), bx + side * (half - 0.4), T + (DH - 2) / 2, FZ + 2.6, STEEL_DARK, { Material = M.Metal })
		end
		-- The lift: a steel pad with hazard edges, two red posts and their arms.
		local lz = S.LIFT_Z
		local L = S.LIFT
		box(shop, "LiftPad", Vector3.new(L.w, 0.2, L.d), bx, T + 0.1, lz, STEEL_DARK, { Material = M.DiamondPlate, CanCollide = false })
		hazard(shop, L.d, bx - L.w / 2 - 0.4, T + 0.06, lz, true)
		hazard(shop, L.d, bx + L.w / 2 + 0.4, T + 0.06, lz, true)
		local glow = box(shop, "LiftGlow", Vector3.new(L.w - 2, 0.08, L.d - 2), bx, T + 0.22, lz, CYAN, { Material = M.Neon, Transparency = 0.82, CanCollide = false })
		glow:SetAttribute("Lift", i)
		for _, side in { -1, 1 } do
			local px = bx + side * (L.w / 2 + 2.2)
			box(shop, "LiftPost", Vector3.new(2.2, 16, 2.2), px, T + 8, lz, RED, { Material = M.Metal, CastShadow = true })
			box(shop, "LiftPostCap", Vector3.new(2.8, 0.8, 2.8), px, T + 16.4, lz, IRON, { Material = M.Metal })
			box(shop, "LiftFoot", Vector3.new(3.4, 0.6, 3.4), px, T + 0.3, lz, IRON, { Material = M.Metal })
			box(shop, "LiftCarriage", Vector3.new(2.8, 2.4, 2.8), px, T + 3.2, lz, YELLOW, { Material = M.Metal })
			for _, end_ in { -1, 1 } do
				box(shop, "LiftArm", Vector3.new(4.4, 0.6, 1), px - side * 2.4, T + 2.4, lz + end_ * 2.2, YELLOW, { Material = M.Metal, CanCollide = false }, CFrame.Angles(0, end_ * side * math.rad(18), 0))
			end
		end
		-- The light strip overhead (soft and steady).
		local strip = box(shop, "BayLight", Vector3.new(1.2, 0.4, BZ - FZ - 10), bx, T + HT - 1.2, (FZ + BZ) / 2, Color3.fromHex("#f4f8ff"), { Material = M.Neon, CanCollide = false })
		light(strip, 30, Color3.fromHex("#f4f8ff"), 0.9)
		-- Along the back wall: a tool chest in a bright colour with drawer lines, a pegboard of tools.
		local cx = bx - 6
		local c = CHEST[(i - 1) % #CHEST + 1]
		box(detail, "ToolChest", Vector3.new(7, 6, 3), cx, T + 3, BZ - 3.6, c, { Material = M.Metal })
		for k = 1, 4 do
			box(detail, "Drawer", Vector3.new(6.4, 0.18, 0.1), cx, T + 1 + k * 1.1, BZ - 5.15, IRON)
		end
		box(detail, "ChestTop", Vector3.new(7.4, 0.4, 3.4), cx, T + 6.2, BZ - 3.6, IRON, { Material = M.Metal })
		box(detail, "Pegboard", Vector3.new(10, 6, 0.3), bx + 4, T + 9, BZ - 2.2, Color3.fromHex("#d9b98a"), { Material = M.Wood })
		for k = 0, 5 do
			box(detail, "Spanner", Vector3.new(0.4, 2.6 + (k % 3) * 0.5, 0.2), bx + 0.4 + k * 1.4, T + 9, BZ - 2.45, STEEL, { Material = M.Metal })
		end
		-- A tyre stack by the side wall or pillar.
		for k = 0, 2 do
			local t = drum(detail, "Tyre", 4.6, 1.6, bx + half - 3.4, T + k * 1.6, BZ - 7, TYRE, { Material = M.Rubber })
			t.CFrame = F * CFrame.new(bx + half - 3.4, T + 0.8 + k * 1.6, BZ - 7) * UP
		end
	end
	-- The inside walls painted cream above a navy dado; a checkered floor strip at the back.
	box(shop, "InnerBack", Vector3.new(2 * H - 4, HT - 4, 0.3), 0, T + 4 + (HT - 4) / 2, BZ - 2.15, CREAM, { Material = M.SmoothPlastic })
	box(shop, "Dado", Vector3.new(2 * H - 4, 4, 0.3), 0, T + 2, BZ - 2.15, NAVY_LIGHT, { Material = M.SmoothPlastic })
	-- Walls between the bays and the counter (half height, glass above) and between bays.
	for _, px in { -36, -8 } do
		box(shop, "BayDivide", Vector3.new(0.6, 3, BZ - FZ - 16), px, T + 1.5, (FZ + BZ) / 2 + 4, YELLOW)
	end
	-- ── The parts counter (the +x end) ──
	local O = S.OFFICE
	local ox = (O.x0 + O.x1) / 2
	local ow = O.x1 - O.x0
	box(shop, "CounterWall", Vector3.new(0.8, HT, BZ - FZ - 2), O.x0 - 1, T + HT / 2, (FZ + BZ) / 2, BRICK, { Material = M.Brick })
	-- Its glass front: tall panes in navy frames, a door in the middle.
	box(shop, "Shopfront", Vector3.new(ow, DH - 2, 0.4), ox, T + 2 + (DH - 2) / 2, FZ + 1.4, GLASS, { Material = M.Glass, Transparency = 0.55 })
	box(shop, "ShopfrontSill", Vector3.new(ow, 2, 2), ox, T + 1, FZ + 1.4, NAVY, { Material = M.Metal })
	-- (The last one would sit inside the corner pier.)
	for k = 0, 3 do
		box(shop, "Mullion", Vector3.new(0.8, DH - 2, 0.8), O.x0 + k * ow / 4, T + 2 + (DH - 2) / 2, FZ + 1.4, NAVY, { Material = M.Metal })
	end
	-- A striped awning over it.
	for k = 0, 7 do
		local c = if k % 2 == 0 then RED else WHITE
		box(shop, "Awning", Vector3.new(ow / 8, 0.4, 7), O.x0 + (k + 0.5) * ow / 8, T + DH + 0.9, FZ - 3, c, { Material = M.Fabric, CanCollide = false }, CFrame.Angles(math.rad(-16), 0, 0))
	end
	local partsSign = box(shop, "PartsSign", Vector3.new(ow - 10, 3.2, 0.4), ox, T + DH + 4.8, FZ - 0.5, ORANGE)
	words(partsSign, "PARTS AND PAINT", WHITE, IRON)
	-- Inside: a counter, a till, a wall of tyres and engines on stands.
	box(detail, "Counter", Vector3.new(24, 4, 4), ox, T + 2, 4, NAVY, { Material = M.Wood })
	box(detail, "CounterTop", Vector3.new(25, 0.5, 4.6), ox, T + 4.25, 4, GOLD, { Material = M.Metal })
	box(detail, "Till", Vector3.new(2.4, 1.6, 1.8), ox + 6, T + 5.3, 4, IRON, { Material = M.Metal })
	for row = 0, 2 do
		for k = 0, 5 do
			local t = drum(detail, "WallTyre", 3.6, 1.2, O.x0 + 6 + k * 4.4, T + 6 + row * 4, BZ - 3.4, TYRE, { Material = M.Rubber })
			-- (Facing out of the wall: the cylinder's axis along z.)
			t.CFrame = F * CFrame.new(O.x0 + 6 + k * 4.4, T + 6 + row * 4, BZ - 3.4) * CFrame.Angles(0, math.pi / 2, 0)
			drum(detail, "WallRim", 2, 1.3, O.x0 + 6 + k * 4.4, T + 6 + row * 4, BZ - 3.4, STEEL, { Material = M.Metal }).CFrame = t.CFrame
		end
	end
	-- An engine on a stand: a block, its heads and a red rocker cover each side.
	for k, ex in { O.x0 + 8, O.x1 - 8 } do
		box(detail, "EngineStand", Vector3.new(1, 3.4, 1), ex, T + 1.7, -14, IRON, { Material = M.Metal })
		box(detail, "EngineStandFoot", Vector3.new(4, 0.4, 3), ex, T + 0.2, -14, IRON, { Material = M.Metal })
		box(detail, "EngineBlock", Vector3.new(4, 3, 3.4), ex, T + 4.6, -14, STEEL_DARK, { Material = M.Metal })
		for _, side in { -1, 1 } do
			box(detail, "RockerCover", Vector3.new(0.9, 1, 3.6), ex + side * 1.9, T + 6.4, -14, if k == 1 then RED else ORANGE, { Material = M.Metal }, CFrame.Angles(0, 0, side * math.rad(-30)))
		end
		drum(detail, "AirFilter", 2.4, 0.8, ex, T + 6.2, -14, STEEL, { Material = M.Metal })
	end
	-- The giant spark plug on the roof (lying back a little): its white insulator, hex nut, threads
	-- and electrode, on a steel cradle, with a gold spark at its tip.
	do
		local px, pz = 42, 8
		local base = T + HT + 1.4
		local plug = Instance.new("Model")
		plug.Name = "GiantSparkplug"
		plug.Parent = shop
		box(plug, "Cradle", Vector3.new(12, 1.2, 6), px, base + 0.6, pz, IRON, { Material = M.Metal })
		for _, side in { -1, 1 } do
			box(plug, "CradleArm", Vector3.new(1, 5, 1), px + side * 5, base + 3.2, pz, IRON, { Material = M.Metal })
		end
		local tilt = CFrame.Angles(0, 0, math.rad(-12))
		local function seg(name: string, d: number, h: number, y: number, color: Color3, mat: Enum.Material, shape: Enum.PartType?)
			local b = box(plug, name, Vector3.new(h, d, d), px, base, pz, color, { Material = mat, CastShadow = true })
			b.Shape = shape or Enum.PartType.Cylinder
			b.CFrame = F * CFrame.new(px, base + 4, pz) * tilt * CFrame.new(0, y, 0) * UP
			return b
		end
		seg("Terminal", 1.4, 2.4, 25.5, STEEL, M.Metal)
		seg("TerminalCap", 2.2, 0.8, 24.2, STEEL, M.Metal)
		for k = 0, 4 do
			seg("Rib", 4.4, 0.6, 15 + k * 1.8, CERAMIC, M.SmoothPlastic)
		end
		seg("Insulator", 3.6, 12, 18, CERAMIC, M.SmoothPlastic)
		local nut = box(plug, "HexNut", Vector3.new(6.4, 3.4, 6.4), px, base, pz, STEEL, { Material = M.Metal, CastShadow = true })
		nut.CFrame = F * CFrame.new(px, base + 4, pz) * tilt * CFrame.new(0, 10.4, 0)
		local nut2 = box(plug, "HexNut", Vector3.new(6.4, 3.4, 6.4), px, base, pz, STEEL, { Material = M.Metal })
		nut2.CFrame = nut.CFrame * CFrame.Angles(0, math.rad(45), 0)
		seg("Gasket", 4.8, 0.6, 8.4, GOLD, M.Metal)
		seg("Thread", 3.2, 6, 5, STEEL_DARK, M.Metal)
		for k = 0, 4 do
			seg("ThreadRing", 3.5, 0.3, 2.6 + k * 1.2, STEEL, M.Metal)
		end
		seg("Electrode", 0.8, 2, 1.2, STEEL, M.Metal)
		local spark = ball(plug, "Spark", 2.2, px, base, pz, GOLD, { Material = M.Neon, CanCollide = false })
		spark.CFrame = F * CFrame.new(px, base + 4, pz) * tilt * CFrame.new(0, -0.6, 0)
		light(spark, 18, Color3.fromHex("#ffd36b"), 1)
		-- A ring of small cyan neon round its base: the shop's glow at night.
		bar(plug, "CradleNeon", 0.4, 12, px, base + 1.3, pz - 3.1, CYAN, false, { Material = M.Neon, CanCollide = false })
	end
	-- On the roof: two humming boxes with fan grilles, vent pipes and a low service ladder rail.
	for k, ux in { -54, -10 } do
		local uz = 12 + k * 2
		box(shop, "RoofUnit", Vector3.new(10, 4.6, 7), ux, T + HT + 1.4 + 2.3, uz, Color3.fromHex("#c3c9cf"), { Material = M.Metal, CastShadow = true })
		box(shop, "RoofUnitBase", Vector3.new(11, 0.6, 8), ux, T + HT + 1.7, uz, IRON, { Material = M.Metal })
		local fan = drum(shop, "RoofFan", 5, 0.4, ux, T + HT + 6, uz, STEEL_DARK, { Material = M.Metal })
		local _ = fan
		box(shop, "RoofGrille", Vector3.new(9.6, 3, 0.2), ux, T + HT + 3.6, uz - 3.55, STEEL_DARK, { Material = M.DiamondPlate })
	end
	for _, vx in { -30, 18 } do
		drum(shop, "VentPipe", 1.4, 4, vx, T + HT + 1.4, 22, STEEL, { Material = M.Metal })
		drum(shop, "VentCap", 2.2, 0.6, vx, T + HT + 5.4, 22, STEEL_DARK, { Material = M.Metal })
	end
	-- Floodlights over the apron from the front pillars (soft, steady).
	for _, px in { -H + 2, 20 } do
		local f = box(shop, "Floodlight", Vector3.new(3, 1.4, 2), px, T + HT - 1, FZ - 2, IRON, { Material = M.Metal })
		local lens = box(shop, "FloodLens", Vector3.new(2.4, 0.2, 1.4), px, T + HT - 1.75, FZ - 2, Color3.fromHex("#fff4d6"), { Material = M.Neon, CanCollide = false })
		light(lens, 46, Color3.fromHex("#fff0c8"), 0.9)
		local _ = f
	end

	-- ── Out front ──
	-- Oil drums, a tyre stack and a sandwich board by the counter's door.
	for k, c in { RED, Color3.fromHex("#2f6fe4"), ORANGE } do
		local d = drum(detail, "OilDrum", 3, 4.4, S.HALF - 4 - k * 3.4, T, FZ - 6, c, { Material = M.Metal })
		drum(detail, "DrumRim", 3.1, 0.3, S.HALF - 4 - k * 3.4, T + 1.4, FZ - 6, IRON, { Material = M.Metal })
		drum(detail, "DrumRim", 3.1, 0.3, S.HALF - 4 - k * 3.4, T + 3, FZ - 6, IRON, { Material = M.Metal })
		local _ = d
	end
	do
		local board = box(detail, "SandwichBoard", Vector3.new(6, 5.4, 0.4), 30, T + 2.7, FZ - 10, NAVY, { Material = M.Wood }, CFrame.Angles(math.rad(-10), 0, 0))
		words(board, "BUILD\nYOUR OWN\nCAR", GOLD, IRON)
		box(detail, "SandwichFrame", Vector3.new(6.4, 5.8, 0.3), 30, T + 2.7, FZ - 9.75, GOLD, { Material = M.Wood }, CFrame.Angles(math.rad(-10), 0, 0))
		box(detail, "SandwichBack", Vector3.new(6, 5.4, 0.4), 30, T + 2.7, FZ - 8.6, NAVY, { Material = M.Wood }, CFrame.Angles(math.rad(10), 0, 0))
	end

	-- ── The Build Wall: a stage with three lit turntables, its name board up on posts behind ──
	do
		local Wl = S.WALL
		local cx, cz = (Wl.x0 + Wl.x1) / 2, (Wl.z0 + Wl.z1) / 2
		local w, d = Wl.x1 - Wl.x0, Wl.z1 - Wl.z0
		local wall = Instance.new("Model")
		wall.Name = "BuildWall"
		wall.Parent = m
		box(wall, "Stage", Vector3.new(w, Wl.h, d), cx, T + Wl.h / 2, cz, NAVY, { Material = M.SmoothPlastic })
		box(wall, "StageTop", Vector3.new(w - 1, 0.1, d - 1), cx, T + Wl.h + 0.05, cz, NAVY_LIGHT, { Material = M.SmoothPlastic, CanCollide = false })
		box(wall, "StageTrim", Vector3.new(w + 0.4, 0.3, d + 0.4), cx, T + Wl.h - 0.3, cz, GOLD, { Material = M.Metal })
		-- A step up at the front, and the rank under each turntable, stood on the step.
		box(wall, "StageStep", Vector3.new(w - 6, Wl.h / 2, 2), cx, T + Wl.h / 4, Wl.z0 - 1, NAVY_LIGHT, { Material = M.SmoothPlastic })
		for i, x in Wl.slots do
			-- The turntable: a dark disc with a soft cyan ring of light round its edge.
			drum(wall, "Turntable", Wl.d, 0.4, x, T + Wl.h, Wl.z, IRON, { Material = M.DiamondPlate })
			drum(wall, "TurntableRing", Wl.d + 0.6, 0.2, x, T + Wl.h, Wl.z, CYAN, { Material = M.Neon, Transparency = 0.35, CanCollide = false })
			drum(wall, "TurntableHub", Wl.d - 3, 0.42, x, T + Wl.h, Wl.z, STEEL_DARK, { Material = M.Metal })
			local plate = box(wall, "Rank", Vector3.new(4.4, 1.3, 0.3), x, T + Wl.h / 2 + 0.65, Wl.z0 - 0.4, GOLD, { Material = M.Metal })
			words(plate, tostring(i), IRON, GOLD)
			-- A spotlight up on the name board's frame, soft and steady, on each car.
			local spot = box(wall, "WallSpot", Vector3.new(1.4, 1.4, 1.4), x, T + 13.8, Wl.z1 - 1.6, IRON, { Material = M.Metal }, CFrame.Angles(math.rad(-45), 0, 0))
			local beam = Instance.new("SpotLight")
			beam.Face = Enum.NormalId.Front
			beam.Angle = 70
			beam.Range = 20
			beam.Brightness = 1.1
			beam.Color = Color3.fromHex("#fff4dc")
			beam.Shadows = false
			beam.Parent = spot
		end
		-- The name board, high enough to leave the counter's window and the cars' cards clear below it.
		for _, side in { -1, 1 } do
			local px = cx + side * (w / 2 - 1)
			box(wall, "WallPost", Vector3.new(1.4, 18.4, 1.4), px, T + 9.2, Wl.z1 - 0.6, NAVY, { Material = M.Metal, CastShadow = true })
			box(wall, "WallPostCap", Vector3.new(2, 0.6, 2), px, T + 18.7, Wl.z1 - 0.6, GOLD, { Material = M.Metal })
		end
		box(wall, "WallBoardFrame", Vector3.new(w - 6.6, 4, 0.6), cx, T + 16.8, Wl.z1 - 0.4, GOLD, { Material = M.Metal })
		local board = box(wall, "WallBoard", Vector3.new(w - 8, 3.2, 0.6), cx, T + 16.8, Wl.z1 - 0.8, NAVY)
		words(board, "BUILD WALL", WHITE, IRON)
		box(wall, "WallBar", Vector3.new(w - 2, 0.8, 0.9), cx, T + 14.8, Wl.z1 - 0.7, NAVY, { Material = M.Metal })
	end

	-- ── The Build of the Week podium ──
	do
		local P = S.PODIUM
		local pod = Instance.new("Model")
		pod.Name = "BuildPodium"
		pod.Parent = m
		drum(pod, "Podium", P.d, P.h - 1, P.x, T, P.z, NAVY, { Material = M.SmoothPlastic })
		drum(pod, "PodiumTrim", P.d + 0.4, 0.3, P.x, T + P.h - 1.3, P.z, GOLD, { Material = M.Metal })
		drum(pod, "PodiumTop", P.d - 3, 1, P.x, T + P.h - 1, P.z, IRON, { Material = M.DiamondPlate })
		drum(pod, "PodiumRing", P.d - 2.4, 0.2, P.x, T + P.h - 1, P.z, GOLD, { Material = M.Neon, Transparency = 0.3, CanCollide = false })
		-- Its sign behind, on two posts: a gold star and the words.
		local sz = P.z + P.d / 2 + 2
		for _, side in { -1, 1 } do
			box(pod, "PodiumPost", Vector3.new(1.2, 22.4, 1.2), P.x + side * 9, T + 11.2, sz, NAVY, { Material = M.Metal, CastShadow = true })
			box(pod, "PodiumPostCap", Vector3.new(1.8, 0.6, 1.8), P.x + side * 9, T + 22.7, sz, GOLD, { Material = M.Metal })
		end
		box(pod, "PodiumBoardFrame", Vector3.new(18.4, 5.6, 0.6), P.x, T + 19.4, sz + 0.2, GOLD, { Material = M.Metal })
		local board = box(pod, "PodiumBoard", Vector3.new(17, 4.4, 0.6), P.x, T + 19.4, sz - 0.2, NAVY)
		words(board, "BUILD OF\nTHE WEEK", GOLD, IRON)
		for _, side in { -1, 1 } do
			local lamp = box(pod, "PodiumSpot", Vector3.new(1.2, 1.2, 1.2), P.x + side * 7, T + 16.6, sz - 0.6, IRON, { Material = M.Metal }, CFrame.Angles(math.rad(-35), 0, 0))
			local beam = Instance.new("SpotLight")
			beam.Face = Enum.NormalId.Front
			beam.Angle = 60
			beam.Range = 19
			beam.Brightness = 1
			beam.Color = Color3.fromHex("#fff0c8")
			beam.Shadows = false
			beam.Parent = lamp
		end
	end

	-- ── The pylon sign at the way in ──
	do
		local P = S.PYLON
		local base = T
		-- Two posts either side of the boards, on a brick footing with a planter.
		box(m, "PylonFoot", Vector3.new(26, 2, 6), P.x, base + 1, P.z, BRICK_DARK, { Material = M.Brick })
		box(m, "PylonSoil", Vector3.new(25, 0.3, 5), P.x, base + 2.15, P.z, SOIL, { Material = M.Ground })
		for k = -2, 2 do
			if k ~= 0 then
				ball(detail, "PylonShrub", 3.4, P.x + k * 5, base + 3.2, P.z, LEAF, { Material = M.Grass, CanCollide = false })
			end
		end
		for _, side in { -1, 1 } do
			box(m, "PylonPost", Vector3.new(1.8, 30, 1.8), P.x + side * 12.6, base + 17, P.z, NAVY, { Material = M.Metal, CastShadow = true })
			box(m, "PylonPostCap", Vector3.new(2.4, 0.8, 2.4), P.x + side * 12.6, base + 32.4, P.z, GOLD, { Material = M.Metal })
		end
		box(m, "PylonTopBar", Vector3.new(27, 1.2, 1.4), P.x, base + 31.4, P.z, NAVY, { Material = M.Metal })
		-- The board: a plug-shaped top (white with a gold band) over the name board.
		local board = box(m, "PylonBoard", Vector3.new(22, 9, 1.4), P.x, base + 26, P.z, NAVY, { Material = M.Metal, CastShadow = true })
		words(board, "SPARKPLUG CUSTOMS", WHITE, IRON)
		local back = box(m, "PylonBoardBack", Vector3.new(22, 9, 0.2), P.x, base + 26, P.z + 0.8, NAVY, { Transparency = 1, CanCollide = false })
		words(back, "SPARKPLUG CUSTOMS", WHITE, IRON, LUCKIEST, Enum.NormalId.Back)
		box(m, "PylonFrame", Vector3.new(23.4, 10.4, 1), P.x, base + 26, P.z + 0.3, GOLD, { Material = M.Metal })
		box(m, "PylonSubBar", Vector3.new(27, 0.8, 1), P.x, base + 21.6, P.z, NAVY, { Material = M.Metal })
		local sub = box(m, "PylonSub", Vector3.new(18, 3.4, 1.2), P.x, base + 19.6, P.z, ORANGE, { Material = M.Metal })
		words(sub, "BUILD YOUR OWN CAR", WHITE, IRON)
		local subBack = box(m, "PylonSubBack", Vector3.new(18, 3.4, 0.2), P.x, base + 19.6, P.z + 0.7, ORANGE, { Transparency = 1, CanCollide = false })
		words(subBack, "BUILD YOUR OWN CAR", WHITE, IRON, LUCKIEST, Enum.NormalId.Back)
		-- The plug on top: insulator, nut and a glowing spark.
		box(m, "PylonNut", Vector3.new(4.4, 1.6, 4.4), P.x, base + 32.8, P.z, STEEL, { Material = M.Metal })
		drum(m, "PylonInsulator", 3, 5, P.x, base + 33.6, P.z, CERAMIC, { Material = M.SmoothPlastic })
		drum(m, "PylonTerminal", 1.2, 1.6, P.x, base + 38.6, P.z, STEEL, { Material = M.Metal })
		local spark = ball(m, "PylonSpark", 1.8, P.x, base + 40.8, P.z, GOLD, { Material = M.Neon, CanCollide = false })
		light(spark, 16, Color3.fromHex("#ffd36b"), 0.8)
	end
	-- (Lamps on the apron's front corners, so the way in reads at night.)
	for _, side in { -1, 1 } do
		-- (The -x one further in, clear of the pylon at the way in.)
		local lx, lz = side * (S.APRON - 4), kerbZ + (if side < 0 then 64 else 8)
		box(detail, "LampFoot", Vector3.new(3, 1.2, 3), lx, T + 0.6, lz, NAVY, { Material = M.Metal })
		bar(detail, "LampPost", 1, 16, lx, T + 8, lz, NAVY, false, { Material = M.Metal }).CFrame = F * CFrame.new(lx, T + 8, lz) * UP
		local lantern = box(detail, "Lantern", Vector3.new(2.4, 2.6, 2.4), lx, T + 16.6, lz, Color3.fromHex("#ffd98a"), { Material = M.Neon, CanCollide = false })
		box(detail, "LampCap", Vector3.new(3.2, 0.6, 3.2), lx, T + 18.2, lz, NAVY, { Material = M.Metal })
		light(lantern, 30)
	end
	return m
end

return Sparkplug
