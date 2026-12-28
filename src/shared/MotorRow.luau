--!strict
-- Motor Row: three walk-in shops on the hub's -x road, with their own car park (server/World builds
-- them; client/MotorRow adds the prompts, the show cars and the moving bits):
--   - Starline Motors, a glass car showroom with three cars turning on lit turntables and a hot
--     car on a ramp out front. Its sales desk opens the Cars menu's For Sale tab.
--   - Bubble Bay, a drive-through car wash with spinning brushes, foam and giant bubbles on the
--     roof. Its kiosk opens the garage's Trim tab (detailing) on your car.
--   - Splash Paint Co., a brick paint shop with a spray booth, a wall of swatches, shelves of
--     cans and a giant paint can on the roof. Its counter opens the garage's Paint tab.
-- All three face the road, round a paved forecourt behind a car park: drive in off the road (or
-- walk the sidewalk from the hub's square), park, and walk in through the MOTOR ROW gate. Nothing here costs or pays anything: the desks only open menus.
--
-- Plain chunky parts in the hub plaza's style (shared/HubPlaza): big readable shapes, layered
-- trims, saturated colours, Roblox materials, no meshes, shadows only on the big pieces. The
-- layout (where it is, how big) is plain numbers so plain Luau can read it (client/WorldLife keeps
-- trees and lamps off it); colours are made only in build. Preview: tools/emulate/hub.luau (the
-- motor-* cameras).

-- (Roblox's `game`, looked up so plain Luau (the tests) can load this too.)
local FlatPaint = (function(): any
	local env = (getfenv(1) :: any)
	return if env.game
		then require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("FlatPaint")) :: any
		else (require :: any)("./FlatPaint")
end)()

local MotorRow = {}

-- Where it stands: the forecourt's middle (x, z) and the way it is turned (YAW, as
-- CFrame.Angles(0, YAW, 0)): its shops face its own -z, out over its car park to the road. Half
-- the forecourt's side, and its top (1 stud over the meadow, -0.9).
--
-- Since 2026-12-14 it fronts the hub's -x spoke road (its -z kerb, z -22 to -25, server/World)
-- like Car Soccer fronts the +x one: drive in off the road, park, walk in through the gate. (It
-- sat loose in the meadow on the -x, -z diagonal before, reached only by a footpath.)
MotorRow.CX = -380
MotorRow.CZ = -192
MotorRow.YAW = math.pi -- its front faces +z, the road
MotorRow.HALF = 105
MotorRow.TOP = 0.1
-- The car park between the forecourt and the road, at the roads' top (laid in a hole in the
-- meadow, server/World), in the frame's z from the forecourt's front out: a paved walk (WALK),
-- the bay row (BAYS, cars nose in toward the shops), the aisle (AISLE), and the sidewalk along
-- the road's kerb (SIDE). Two drives in off the road cross the sidewalk at frame x DRIVES
-- (DRIVE_HALF each way); the gate's middle is left as a crossing for people on foot.
MotorRow.LOT = { walk = 8, bays = 18, aisle = 26, side = 10, top = -0.5 }
MotorRow.DRIVES = { -64, 64 }
MotorRow.DRIVE_HALF = 13
MotorRow.BAY_W = 12
MotorRow.CROSS_HALF = 10 -- half the people's crossing to the gate (no bays there)
-- The sidewalk carries on along the kerb toward the hub until it meets the hub's square: how far
-- past the car park's edge, and which way along the frame's x the hub lies.
MotorRow.WALK_ON = 115
MotorRow.WALK_DIR = -1

-- How deep the car park is, from the forecourt's front to the road's kerb.
function MotorRow.lotDepth(): number
	local L = MotorRow.LOT
	return L.walk + L.bays + L.aisle + L.side
end

-- Kept so older callers still read: the forecourt's path is the car park now.
MotorRow.PATH_W = MotorRow.CROSS_HALF * 2

-- (x, z) in the forecourt's own frame: `side` along its front (the frame's x), `back` away from
-- its front (negative toward the road).
function MotorRow.localXZ(x: number, z: number): (number, number)
	local dx, dz = x - MotorRow.CX, z - MotorRow.CZ
	local c, s = math.cos(MotorRow.YAW), math.sin(MotorRow.YAW)
	return dx * c - dz * s, dx * s + dz * c
end

-- The world (x, z) of a spot in the forecourt's frame.
function MotorRow.worldXZ(side: number, back: number): (number, number)
	local c, s = math.cos(MotorRow.YAW), math.sin(MotorRow.YAW)
	return MotorRow.CX + side * c + back * s, MotorRow.CZ - side * s + back * c
end

-- Frame rectangles (side0, side1, back0, back1): the car park, and the sidewalk on to the hub.
function MotorRow.lotRect(): (number, number, number, number)
	local H = MotorRow.HALF
	return -H, H, -H - MotorRow.lotDepth(), -H
end
function MotorRow.walkRect(): (number, number, number, number)
	local H, d = MotorRow.HALF, MotorRow.lotDepth()
	local a, b = H, H + MotorRow.WALK_ON
	if MotorRow.WALK_DIR < 0 then
		a, b = -H - MotorRow.WALK_ON, -H
	end
	return a, b, -H - d, -H - d + MotorRow.LOT.side
end

-- Whether (x, z) is on the forecourt, its car park or its sidewalk, or within margin studs of them.
function MotorRow.inside(x: number, z: number, margin: number?): boolean
	local m = margin or 0
	local side, back = MotorRow.localXZ(x, z)
	local H = MotorRow.HALF
	if math.abs(side) <= H + m and back <= H + m and back >= -H - MotorRow.lotDepth() - m then
		return true
	end
	local a, b, c, d = MotorRow.walkRect()
	return side >= a - m and side <= b + m and back >= c - m and back <= d + m
end

-- A frame rectangle as a world one (x0, x1, z0, z1): YAW is a quarter turn, so it stays square on.
local function worldRect(a: number, b: number, c: number, d: number): { number }
	local x0, z0 = MotorRow.worldXZ(a, c)
	local x1, z1 = MotorRow.worldXZ(b, d)
	return { math.min(x0, x1), math.max(x0, x1), math.min(z0, z1), math.max(z0, z1) }
end

-- The meadow cut away under the car park and the sidewalk (x0, x1, z0, z1 each): they're laid
-- beside the meadow at the roads' top, not on it (server/World).
function MotorRow.holes(): { { number } }
	local a, b, c, d = MotorRow.lotRect()
	local w0, w1, w2, w3 = MotorRow.walkRect()
	return { worldRect(a, b, c, d), worldRect(w0, w1, w2, w3) }
end

-- Where the road's kerb opens for the two drives in: which spoke ("x" runs along x, "z" along
-- z, and d its sign out of the hub), which side of it (+-1 on the other axis), and from..to along
-- it. server/World leaves those kerb stretches out.
function MotorRow.kerbGaps(): { { number } }
	local out = {}
	local d = MotorRow.lotDepth()
	for _, x in MotorRow.DRIVES do
		local r = worldRect(x - MotorRow.DRIVE_HALF, x + MotorRow.DRIVE_HALF, -MotorRow.HALF - d - 4, -MotorRow.HALF - d)
		table.insert(out, r)
	end
	return out
end

-- The shops' desks: what each opens (client/MotorRow).
MotorRow.SHOPS = { showroom = "Starline Motors", wash = "Bubble Bay", paint = "Splash Paint Co." }

-- The car wash's lane (local x, and z from its way in to its way out), for client/MotorRow's car
-- going through.
MotorRow.WASH = { x = -80, z0 = -86, z1 = 36 }

-- Everything below is Roblox only (Color3, parts).

function MotorRow.frame(): CFrame
	return CFrame.new(MotorRow.CX, 0, MotorRow.CZ) * CFrame.Angles(0, MotorRow.YAW, 0)
end

function MotorRow.build(parent: Instance, season: string?): Model
	local M = Enum.Material
	local F = MotorRow.frame()
	local T = MotorRow.TOP
	local winter = season == "winter"

	local NAVY = Color3.fromHex("#1c3f94")
	local NAVY_DARK = Color3.fromHex("#13245a")
	local BLUE = Color3.fromHex("#2f6fe4")
	local WHITE = Color3.fromHex("#f7f3ea")
	local CREAM = Color3.fromHex("#f6ecd6")
	local GOLD = Color3.fromHex("#ffc531")
	local GOLD_DARK = Color3.fromHex("#d8901c")
	local GLASS = Color3.fromHex("#9fd8ff")
	local CYAN = Color3.fromHex("#2fd4ff")
	local IRON = Color3.fromHex("#2b3238")
	local STEEL = Color3.fromHex("#aab4c0")
	local CONCRETE = Color3.fromHex("#cfd3da")
	local CONCRETE_DARK = Color3.fromHex("#8a909b")
	local TEAL = Color3.fromHex("#19b5a5")
	local TEAL_DARK = Color3.fromHex("#0d6f69")
	local PINK = Color3.fromHex("#ff6fb5")
	local LILAC = Color3.fromHex("#b06cff")
	local AQUA = Color3.fromHex("#7fe3ff")
	local BRICK = Color3.fromHex("#d9653b")
	local BRICK_DARK = Color3.fromHex("#9c3f22")
	local WOOD = Color3.fromHex("#c7773b")
	local LEAF = if winter then Color3.fromHex("#3f6f4a") else Color3.fromHex("#4f9a3a")
	local LEAF_LIGHT = if winter then Color3.fromHex("#e9f0f4") else Color3.fromHex("#6fbb45")
	local SOIL = Color3.fromHex("#5a3a28")
	local SNOW = Color3.fromHex("#f4f8fb")
	local RAINBOW = {
		Color3.fromHex("#e8323c"),
		Color3.fromHex("#ff7a1a"),
		Color3.fromHex("#ffc531"),
		Color3.fromHex("#8fd14f"),
		Color3.fromHex("#19b5a5"),
		Color3.fromHex("#2f6fe4"),
		Color3.fromHex("#b06cff"),
		Color3.fromHex("#ff6fb5"),
	}

	local m = Instance.new("Model")
	m.Name = "MotorRow"
	m.ModelStreamingMode = Enum.ModelStreamingMode.Persistent

	-- A part at the frame's (x, y, z) (its middle), turned by `turn`.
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
	-- A painted mark lying on the ground at y (flush with it up close: shared/FlatPaint).
	local function painted(p: Instance, name: string, w: number, d: number, x: number, y: number, z: number, color: Color3, turn: CFrame?)
		FlatPaint.mark(box(p, name, Vector3.new(w, 0.3, d), x, y + 0.15, z, color, { CanCollide = false, CanQuery = false }, turn), 0.3)
	end
	local UP = CFrame.Angles(0, 0, math.pi / 2)
	local ALONG_Z = CFrame.Angles(0, math.pi / 2, 0)
	-- A cylinder standing on y (its bottom), d across and h tall.
	local function drum(p: Instance, name: string, d: number, h: number, x: number, y: number, z: number, color: Color3, opts: { [string]: any }?): Part
		local b = box(p, name, Vector3.new(h, d, d), x, y + h / 2, z, color, opts, UP)
		b.Shape = Enum.PartType.Cylinder
		return b
	end
	-- A cylinder lying along the frame's x (or z), d across and len long.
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
	-- A thin rod between two frame points.
	local function rod(p: Instance, name: string, a: Vector3, b: Vector3, thick: number, color: Color3, opts: { [string]: any }?): Part
		local wa, wb = F:PointToWorldSpace(a), F:PointToWorldSpace(b)
		local r = box(p, name, Vector3.new(thick, thick, (wb - wa).Magnitude), 0, 0, 0, color, opts)
		r.CFrame = CFrame.lookAt((wa + wb) / 2, wb)
		return r
	end
	-- A sign board facing the hub (the frame's -z), its words on its Back face. lines: { text,
	-- colour, share of the height }.
	local function sign(p: Instance, name: string, w: number, h: number, x: number, y: number, z: number, bg: Color3, text: string, color: Color3, opts: { [string]: any }?): Part
		local s = box(p, name, Vector3.new(w, h, 0.6), x, y, z, bg, opts, CFrame.Angles(0, math.pi, 0))
		local gui = Instance.new("SurfaceGui")
		gui.Face = Enum.NormalId.Back
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = 24
		gui.LightInfluence = 0
		gui.MaxDistance = 700
		gui.Parent = s
		local t = Instance.new("TextLabel")
		t.Name = "Text"
		t.Size = UDim2.fromScale(0.92, 0.8)
		t.Position = UDim2.fromScale(0.04, 0.1)
		t.BackgroundTransparency = 1
		t.Text = text
		t.TextScaled = true
		t.Font = Enum.Font.LuckiestGuy
		t.TextColor3 = color
		t.TextStrokeColor3 = Color3.fromHex("#0b1430")
		t.TextStrokeTransparency = 0.2
		local SignText = require(script.Parent:WaitForChild("SignText")) :: any
		SignText.mark(t, "LuckiestGuy")
		t.Parent = gui
		return s
	end
	-- A gold-framed sign: the board with a frame behind it, a little bigger.
	local function framed(p: Instance, name: string, w: number, h: number, x: number, y: number, z: number, bg: Color3, text: string, color: Color3, rim: Color3?)
		box(p, name .. "Frame", Vector3.new(w + 1.4, h + 1.4, 0.6), x, y, z + 0.5, rim or GOLD, { Material = M.Metal })
		return sign(p, name, w, h, x, y, z, bg, text, color)
	end
	local function plant(p: Instance, x: number, z: number, y: number, s: number)
		drum(p, "Pot", 4 * s, 3 * s, x, y, z, WHITE, { Material = M.Marble })
		drum(p, "PotRim", 4.6 * s, 0.6 * s, x, y + 2.7 * s, z, GOLD, { Material = M.Metal })
		drum(p, "Soil", 3.6 * s, 0.3, x, y + 3 * s, z, SOIL)
		ball(p, "Leaves", 5 * s, x, y + 5 * s, z, LEAF, { Material = M.Grass, CanCollide = false })
		ball(p, "Leaves", 3.2 * s, x + 0.8 * s, y + 7 * s, z - 0.6 * s, LEAF_LIGHT, { Material = if winter then M.Snow else M.Grass, CanCollide = false })
	end
	local function light(b: BasePart, range: number, color: Color3?)
		local l = Instance.new("PointLight")
		l.Color = color or Color3.fromHex("#ffd98a")
		l.Range = range
		l.Brightness = 1.3
		l.Shadows = false
		l.Parent = b
	end
	-- A tall forecourt lamp: base, post, arm and a glowing box lantern.
	-- (base: the ground's top under it, the forecourt's by default.)
	local function lamp(p: Instance, x: number, z: number, lit: boolean, base: number?)
		local T = base or T
		box(p, "LampFoot", Vector3.new(4, 1.4, 4), x, T + 0.7, z, NAVY_DARK, { Material = M.Metal })
		bar(p, "LampPost", 1.4, 20, x, T + 11, z, NAVY, false, { Material = M.Metal }).CFrame = F * CFrame.new(x, T + 11, z) * UP
		drum(p, "LampBand", 2, 0.8, x, T + 5, z, GOLD, { Material = M.Metal })
		box(p, "LampCap", Vector3.new(4.4, 0.8, 4.4), x, T + 21.4, z, NAVY_DARK, { Material = M.Metal })
		local core = box(p, "Lantern", Vector3.new(3, 3.4, 3), x, T + 19.4, z, Color3.fromHex("#ffd98a"), { Material = M.Neon, CanCollide = false })
		ball(p, "LampTop", 1.6, x, T + 22.4, z, GOLD, { Material = M.Metal })
		if lit then
			light(core, 34)
		end
	end
	-- A feather flag: a pole and a tall banner on its side.
	local function flag(p: Instance, x: number, z: number, color: Color3, k: number)
		drum(p, "FlagFoot", 2.4, 0.8, x, T, z, IRON, { Material = M.Metal })
		bar(p, "FlagPole", 0.5, 22, x, T + 11, z, WHITE, false, { Material = M.Metal }).CFrame = F * CFrame.new(x, T + 11, z) * UP
		box(p, "Flag", Vector3.new(4, 15, 0.2), x + 2.2, T + 13.5, z, color, { Material = M.Fabric, CanCollide = false })
		box(p, "FlagStripe", Vector3.new(0.8, 15, 0.3), x + 3.8, T + 13.5, z, RAINBOW[k % #RAINBOW + 1], { Material = M.Fabric, CanCollide = false })
		ball(p, "FlagTop", 1, x, T + 22.4, z, GOLD, { Material = M.Metal })
	end

	-- ── The forecourt ─────────────────────────────────────────────────────────────────
	-- Concrete slabs with a darker band round them, laid side by side at one top (not stacked).
	local H, B = MotorRow.HALF, 6
	local court = Instance.new("Model")
	court.Name = "Forecourt"
	court.Parent = m
	box(court, "Forecourt", Vector3.new(2 * (H - B), 2, 2 * (H - B)), 0, T - 1, 0, CONCRETE, { Material = M.Concrete })
	for _, s in { -1, 1 } do
		box(court, "Kerb", Vector3.new(2 * H, 2, B), 0, T - 1, s * (H - B / 2), CONCRETE_DARK, { Material = M.Pavement })
		box(court, "Kerb", Vector3.new(B, 2, 2 * (H - B)), s * (H - B / 2), T - 1, 0, CONCRETE_DARK, { Material = M.Pavement })
	end
	local pw = MotorRow.PATH_W

	-- ── The car park, from the forecourt's front out to the road ──
	-- All at the roads' top, side by side (never stacked): a paved walk along the forecourt, the
	-- bay row, the aisle, and the sidewalk along the road's kerb, which the two drives cross. The
	-- gate's middle stays paving all the way out: a zebra crossing over the aisle.
	do
		local L = MotorRow.LOT
		local LT = L.top
		local ASPHALT = Color3.fromHex("#4a4f5c")
		local WALK = Color3.fromHex("#d9d2c3")
		local LINE = Color3.fromHex("#f7f7f2")
		local STOP = Color3.fromHex("#ffc531")
		local CH = MotorRow.CROSS_HALF
		local DH = MotorRow.DRIVE_HALF
		local z0 = -H -- the forecourt's front
		local zWalk = z0 - L.walk
		local zBays = zWalk - L.bays
		local zAisle = zBays - L.aisle
		local zSide = zAisle - L.side -- the road's kerb
		local lot = Instance.new("Model")
		lot.Name = "CarPark"
		lot.Parent = m
		-- A slab with its top at the car park's, over frame x0..x1, z a..b.
		local function slab(name: string, x0: number, x1: number, a: number, b: number, colour: Color3, mat: Enum.Material)
			if x1 - x0 < 0.01 or math.abs(b - a) < 0.01 then
				return
			end
			box(lot, name, Vector3.new(x1 - x0, 1, math.abs(b - a)), (x0 + x1) / 2, LT - 0.5, (a + b) / 2, colour, { Material = mat })
		end
		slab("Walk", -H, H, zWalk, z0, WALK, M.Pavement)
		slab("Bays", -H, -CH, zBays, zWalk, ASPHALT, M.Asphalt)
		slab("Bays", CH, H, zBays, zWalk, ASPHALT, M.Asphalt)
		slab("Crossing", -CH, CH, zBays, zWalk, WALK, M.Pavement)
		slab("Aisle", -H, H, zAisle, zBays, ASPHALT, M.Asphalt)
		-- The sidewalk, with the drives' asphalt where they cross it.
		local cuts = {}
		for _, x in MotorRow.DRIVES do
			table.insert(cuts, { x - DH, x + DH })
		end
		table.sort(cuts, function(p, q)
			return p[1] < q[1]
		end)
		local from = -H
		for _, c in cuts do
			slab("Sidewalk", from, c[1], zSide, zAisle, WALK, M.Pavement)
			-- (Into the road's kerb too, where server/World leaves it open: 3 studs.)
			slab("Drive", c[1], c[2], zSide - 3, zAisle, ASPHALT, M.Asphalt)
			from = c[2]
		end
		slab("Sidewalk", from, H, zSide, zAisle, WALK, M.Pavement)
		-- And on along the kerb to the hub's square.
		local w0, w1, w2, w3 = MotorRow.walkRect()
		slab("Sidewalk", w0, w1, w2, w3, WALK, M.Pavement)
		-- Raised kerbs: between the sidewalk and the aisle (open at the drives), round the car
		-- park's two ends, and along the walk's edge by the bays (open at the crossing).
		local function rim(x0: number, x1: number, a: number, b: number)
			if x1 - x0 < 0.01 or math.abs(b - a) < 0.01 then
				return
			end
			box(lot, "LotKerb", Vector3.new(x1 - x0, 1.4, math.abs(b - a)), (x0 + x1) / 2, LT + 0.2, (a + b) / 2, CONCRETE, { Material = M.Concrete })
		end
		from = -H
		for _, c in cuts do
			rim(from, c[1], zAisle, zAisle + 1.2)
			from = c[2]
		end
		rim(from, H, zAisle, zAisle + 1.2)
		for _, sx in { -1, 1 } do
			local x0 = if sx < 0 then -H else H - 1.2
			rim(x0, x0 + 1.2, zAisle + 1.2, zWalk)
		end
		-- The bays: white lines and a yellow wheel stop at each nose, from the crossing out.
		local count = math.floor((H - 2 - CH) / MotorRow.BAY_W)
		for _, sx in { -1, 1 } do
			for k = 0, count do
				local x = sx * (CH + k * MotorRow.BAY_W)
				painted(lot, "BayLine", 0.8, L.bays - 3, x, LT, (zBays + zWalk) / 2 - 1.5, LINE)
				if k < count then
					box(lot, "WheelStop", Vector3.new(MotorRow.BAY_W - 5, 0.8, 1.2), x + sx * MotorRow.BAY_W / 2, LT + 0.4, zWalk - 2, STOP, { Material = M.Concrete })
				end
			end
		end
		-- Zebra stripes across the aisle at the gate, and arrows on each drive (in on the right).
		for k = -2, 2 do
			painted(lot, "Zebra", 2.6, L.aisle - 4, k * 4, LT, (zAisle + zBays) / 2, LINE)
		end
		for i, x in MotorRow.DRIVES do
			local inward = (i == 1) == (MotorRow.WALK_DIR < 0) -- traffic keeps right: the drive nearer the hub is the way in
			local zm = (zAisle + zBays) / 2
			local dir = if inward then 1 else -1
			painted(lot, "ArrowShaft", 1.6, 9, x, LT, zm - dir * 2, LINE)
			for _, sx in { -1, 1 } do
				painted(lot, "ArrowHead", 1.6, 5.5, x + sx * 1.6, LT, zm + dir * 3.4, LINE, CFrame.Angles(0, -sx * dir * math.rad(40), 0))
			end
		end
		-- Lamps along the sidewalk (clear of the drives and the crossing), and on to the hub.
		for _, x in { -34, 34, -MotorRow.WALK_DIR * 98 } do
			lamp(lot, x, zSide + 2.5, x == -34 or x == 34, LT)
		end
		do
			local a, b = MotorRow.walkRect()
			local n = math.floor((b - a) / 40)
			for k = 1, n do
				local x = if MotorRow.WALK_DIR < 0 then -H - k * 40 + 8 else H + k * 40 - 8
				lamp(lot, x, zSide + 2.5, false, LT)
			end
		end
		-- A tall roadside sign by the drive in, reading to drivers both ways along the road.
		do
			local x = MotorRow.DRIVES[if MotorRow.WALK_DIR < 0 then 1 else 2] + MotorRow.WALK_DIR * (DH + 12)
			local z = zAisle - L.side / 2 - 1
			box(lot, "PylonFoot", Vector3.new(10, 2, 4), x, LT + 1, z, NAVY_DARK, { Material = M.Slate, CastShadow = true })
			for _, sx in { -1, 1 } do
				box(lot, "PylonLeg", Vector3.new(1.6, 30, 1.6), x + sx * 3.4, LT + 15, z, STEEL, { Material = M.Metal, CastShadow = true })
			end
			box(lot, "PylonBox", Vector3.new(22, 9, 2.4), x, LT + 30, z, NAVY, { CastShadow = true })
			box(lot, "PylonTrim", Vector3.new(23, 0.8, 2.8), x, LT + 34.8, z, GOLD, { Material = M.Metal })
			box(lot, "PylonTrim", Vector3.new(23, 0.8, 2.8), x, LT + 25.2, z, GOLD, { Material = M.Metal })
			box(lot, "PylonGlow", Vector3.new(22, 0.5, 2.9), x, LT + 24.4, z, CYAN, { Material = M.Neon, CanCollide = false })
			for _, back in { false, true } do
				local s = sign(lot, "PylonSign", 20.6, 7.4, x, LT + 30, z + (if back then 1.25 else -1.25), NAVY, "MOTOR ROW", GOLD)
				if back then
					s.CFrame = s.CFrame * CFrame.Angles(0, math.pi, 0)
				end
			end
			local rows = { { "🚗 SHOWROOM", Color3.fromHex("#e8323c") }, { "💧 CAR WASH", TEAL }, { "🎨 PAINT SHOP", Color3.fromHex("#ff7a1a") } }
			for k, r in rows do
				for _, back in { false, true } do
					local s = sign(lot, "PylonRow", 18, 2.6, x, LT + 24.2 - k * 3.2, z + (if back then 0.6 else -0.6), r[2], r[1], WHITE)
					if back then
						s.CFrame = s.CFrame * CFrame.Angles(0, math.pi, 0)
					end
				end
			end
			box(lot, "PylonPanel", Vector3.new(19, 10.2, 0.6), x, LT + 18.4, z, NAVY_DARK, {})
		end
	end

	for k, x in { -90, -62, -36, 36, 62, 90 } do
		flag(court, x, -H + 4, if k % 2 == 0 then BLUE else PINK, k)
	end
	for _, c in { { -92, 92 }, { 92, 92 }, { -24, -90 }, { 24, -90 } } do
		plant(court, c[1], c[2], T, 1.4)
	end
	lamp(court, -34, -64, true)
	lamp(court, 34, -64, false)

	-- The MOTOR ROW gate at the forecourt's front, over the crossing from the car park.
	local gate = Instance.new("Model")
	gate.Name = "Gate"
	gate.Parent = m
	for _, s in { -1, 1 } do
		local x = s * (pw / 2 + 4)
		box(gate, "GateFoot", Vector3.new(6, 2, 6), x, T + 1, -H + 2, NAVY_DARK, { Material = M.Slate, CastShadow = true })
		box(gate, "GatePillar", Vector3.new(4, 20, 4), x, T + 12, -H + 2, NAVY, { CastShadow = true })
		for _, y in { 6, 14 } do
			box(gate, "GateBand", Vector3.new(4.6, 0.8, 4.6), x, T + y, -H + 2, GOLD, { Material = M.Metal })
		end
		box(gate, "GateCap", Vector3.new(5.4, 1.2, 5.4), x, T + 22.6, -H + 2, GOLD, { Material = M.Metal })
		ball(gate, "GateBall", 3, x, T + 24.6, -H + 2, GOLD, { Material = M.Metal })
	end
	box(gate, "GateBeam", Vector3.new(pw + 12.6, 3, 3), 0, T + 20, -H + 2, NAVY_DARK, { Material = M.Metal, CastShadow = true })
	framed(gate, "GateSign", pw + 6, 6, 0, T + 25, -H + 1.2, NAVY, "MOTOR ROW", GOLD)
	box(gate, "GateGlow", Vector3.new(pw + 12, 0.5, 0.5), 0, T + 18.3, -H + 0.4, CYAN, { Material = M.Neon, CanCollide = false })

	-- ── Starline Motors: the showroom ──────────────────────────────────────────────────────────
	do
		local s = Instance.new("Model")
		s.Name = "Showroom"
		s.Parent = m
		local W, Z0, Z1 = 50, 10, 72 -- half its width, its front and back
		local F0 = T + 1 -- the showroom floor
		local HT = 28 -- wall height
		local ZM = (Z0 + Z1) / 2
		-- A marble plinth (the floor) a step up from the forecourt, with a gold edge.
		box(s, "Plinth", Vector3.new(2 * W + 4, 1, Z1 - Z0 + 4), 0, T + 0.5, ZM, WHITE, { Material = M.Marble })
		-- Back wall, with a big screen inside.
		box(s, "BackWall", Vector3.new(2 * W, HT, 2), 0, F0 + HT / 2, Z1 - 1, NAVY, { CastShadow = true })
		framed(s, "Screen", 46, 12, 0, F0 + 16, Z1 - 2.6, NAVY_DARK, "DRIVE YOUR DREAM", CYAN, STEEL)
		-- Side walls: a solid foot, a band of glass, a solid top.
		for _, x in { -W + 1, W - 1 } do
			box(s, "SideWall", Vector3.new(2, 10, Z1 - Z0), x, F0 + 5, ZM, NAVY, { CastShadow = true })
			box(s, "SideGlass", Vector3.new(1, 13, Z1 - Z0 - 2), x, F0 + 16.5, ZM - 1, GLASS, { Material = M.Glass, Transparency = 0.55 })
			box(s, "SideTop", Vector3.new(2, 5, Z1 - Z0), x, F0 + 25.5, ZM, NAVY, { CastShadow = true })
			box(s, "SideTrim", Vector3.new(2.4, 0.8, Z1 - Z0), x, F0 + 10, ZM, GOLD, { Material = M.Metal })
		end
		-- The glass front, with a doorway 22 across in the middle.
		local DOOR, DH, GH = 11, 14, 20
		for _, sx in { -1, 1 } do
			local x0, x1 = DOOR, W - 2
			box(s, "Window", Vector3.new(x1 - x0, GH, 0.6), sx * (x0 + x1) / 2, F0 + GH / 2, Z0 + 1, GLASS, { Material = M.Glass, Transparency = 0.6 })
		end
		box(s, "Window", Vector3.new(2 * DOOR, GH - DH, 0.6), 0, F0 + (GH + DH) / 2, Z0 + 1, GLASS, { Material = M.Glass, Transparency = 0.6 })
		for _, x in { -49, -40, -31, -21, -11, 11, 21, 31, 40, 49 } do
			box(s, "Mullion", Vector3.new(0.9, GH, 1.2), x, F0 + GH / 2, Z0 + 1, WHITE, { Material = M.Metal })
		end
		box(s, "Transom", Vector3.new(2 * DOOR, 0.9, 1.2), 0, F0 + DH, Z0 + 1, WHITE, { Material = M.Metal })
		-- A sill under the windows, each side of the door.
		for _, sx in { -1, 1 } do
			box(s, "Sill", Vector3.new(W - DOOR, 0.9, 1.4), sx * (W + DOOR) / 2, F0 + 0.45, Z0 + 1, WHITE, { Material = M.Metal })
		end
		-- The fascia over the glass, the name on it, a glowing line under it.
		box(s, "Fascia", Vector3.new(2 * W + 2, HT - GH, 2.4), 0, F0 + (HT + GH) / 2, Z0 + 1, NAVY, { CastShadow = true })
		box(s, "FasciaTrim", Vector3.new(2 * W + 2.4, 0.8, 2.8), 0, F0 + HT - 0.4, Z0 + 1, GOLD, { Material = M.Metal })
		sign(s, "Name", 70, 6, 0, F0 + 24, Z0 - 0.4, NAVY, "★ STARLINE MOTORS ★", GOLD)
		box(s, "Underglow", Vector3.new(2 * W + 2, 0.5, 0.5), 0, F0 + GH, Z0 - 0.3, CYAN, { Material = M.Neon, CanCollide = false })
		-- The roof, its gold edge and a star sign on top.
		box(s, "Roof", Vector3.new(2 * W + 6, 2, Z1 - Z0 + 6), 0, F0 + HT + 1, ZM, WHITE, { CastShadow = true })
		for _, sz in { -1, 1 } do
			box(s, "RoofTrim", Vector3.new(2 * W + 6.4, 1.2, 1.2), 0, F0 + HT + 2.6, ZM + sz * ((Z1 - Z0) / 2 + 2.6), GOLD, { Material = M.Metal })
			box(s, "RoofTrim", Vector3.new(1.2, 1.2, Z1 - Z0 + 6.4), sz * (W + 2.6), F0 + HT + 2.6, ZM, GOLD, { Material = M.Metal })
		end
		if winter then
			box(s, "Snow", Vector3.new(2 * W + 4, 1, Z1 - Z0 + 4), 0, F0 + HT + 2.5, ZM, SNOW, { Material = M.Snow })
		end
		for _, x in { -8, 8 } do
			box(s, "StarPost", Vector3.new(1, 8, 1), x, F0 + HT + 6, Z0 + 8, STEEL, { Material = M.Metal })
		end
		framed(s, "Star", 16, 10, 0, F0 + HT + 13, Z0 + 7.4, NAVY_DARK, "★", GOLD)
		box(s, "StarGlow", Vector3.new(17.4, 0.5, 0.5), 0, F0 + HT + 7.2, Z0 + 6.6, GOLD, { Material = M.Neon, CanCollide = false })
		-- Flags on the roof's front corners.
		for k, x in { -W + 2, W - 2 } do
			bar(s, "RoofPole", 0.5, 12, x, F0 + HT + 8, Z0 + 2, WHITE, false, { Material = M.Metal }).CFrame = F * CFrame.new(x, F0 + HT + 8, Z0 + 2) * UP
			box(s, "RoofFlag", Vector3.new(6, 3.6, 0.2), x + (if k == 1 then 3.2 else -3.2), F0 + HT + 12, Z0 + 2, if k == 1 then BLUE else GOLD, { Material = M.Fabric, CanCollide = false })
		end
		-- A canopy over the door on two round columns, lit underneath.
		box(s, "Canopy", Vector3.new(36, 1.4, 14), 0, F0 + GH + 0.7, Z0 - 6, WHITE, { CastShadow = true })
		box(s, "CanopyTrim", Vector3.new(36.4, 0.8, 0.8), 0, F0 + GH + 0.4, Z0 - 13, GOLD, { Material = M.Metal })
		box(s, "CanopyGlow", Vector3.new(30, 0.3, 0.8), 0, F0 + GH - 0.15, Z0 - 10, CYAN, { Material = M.Neon, CanCollide = false })
		for _, x in { -16, 16 } do
			drum(s, "Column", 2, GH, x, F0, Z0 - 11, WHITE, { Material = M.Marble })
			drum(s, "ColumnFoot", 3, 1, x, F0, Z0 - 11, GOLD, { Material = M.Metal })
		end
		-- A red carpet out of the door.
		-- What it is, in big letters over the door.
		framed(s, "What", 26, 4, 0, F0 + 17.2, Z0 - 14, Color3.fromHex("#e8323c"), "🚗 BUY CARS 🚗", WHITE)
		for _, x in { -10, 10 } do
			box(s, "WhatHanger", Vector3.new(0.4, 1.4, 0.4), x, F0 + 19.6, Z0 - 13.5, STEEL, { Material = M.Metal })
		end
		box(s, "Carpet", Vector3.new(12, 0.2, 12), 0, F0 + 0.1, Z0 - 6, Color3.fromHex("#c62828"), { Material = M.Fabric, CanCollide = false })
		-- Three turntables for the show cars (client/MotorRow), lit from the ceiling, each with a
		-- name plate in front.
		for i, x in { -30, 0, 30 } do
			local z = Z0 + 36
			drum(s, "TurntableGlow", 21, 0.6, x, F0, z, CYAN, { Material = M.Neon })
			local t = drum(s, `Turntable{i}`, 19, 1.2, x, F0, z, NAVY_DARK, { Material = M.Metal })
			t:SetAttribute("Shop", "showroom")
			drum(s, "SpotRing", 6, 0.6, x, F0 + HT - 0.8, z, IRON, { Material = M.Metal })
			drum(s, "Spot", 4.4, 0.3, x, F0 + HT - 1.1, z, Color3.fromHex("#fff4d0"), { Material = M.Neon, CanCollide = false })
			-- The plate leans back on a low post, below a player's head, so it never reads as
			-- part of the titles over a head (shared/HeadTitles), and it is wide enough for the
			-- longest name on two lines.
			box(s, "PlatePost", Vector3.new(0.8, 2, 0.8), x, F0 + 1, z - 12.6, STEEL, { Material = M.Metal })
			local plate = sign(s, `Plate{i}`, 15, 3.4, x, F0 + 2.6, z - 13, NAVY_DARK, "", WHITE)
			plate.CFrame = F * CFrame.new(x, F0 + 2.6, z - 13) * CFrame.Angles(0, math.pi, 0) * CFrame.Angles(math.rad(-35), 0, 0)
			plate.CanCollide = false
		end
		-- The sales desk, left of the door inside, under a BROWSE CARS sign.
		local desk = box(s, "Desk", Vector3.new(16, 4, 5), -38, F0 + 2, Z0 + 10, WHITE, { Material = M.Marble, CastShadow = true })
		desk:SetAttribute("Shop", "showroom")
		box(s, "DeskFront", Vector3.new(16.2, 2.4, 0.4), -38, F0 + 2, Z0 + 7.4, NAVY, {})
		box(s, "DeskTop", Vector3.new(16.6, 0.5, 5.6), -38, F0 + 4.25, Z0 + 10, GOLD, { Material = M.Metal })
		box(s, "Monitor", Vector3.new(4, 2.6, 0.3), -41, F0 + 6, Z0 + 11, IRON, {})
		box(s, "MonitorGlow", Vector3.new(3.4, 2, 0.1), -41, F0 + 6, Z0 + 10.8, CYAN, { Material = M.Neon })
		drum(s, "Stool", 2.4, 2.6, -38, F0, Z0 + 14.5, NAVY_DARK, { Material = M.Metal })
		framed(s, "DeskSign", 14, 3.4, -38, F0 + 11, Z0 + 10, NAVY, "BROWSE CARS", GOLD)
		for _, x in { -44, -32 } do
			rod(s, "SignWire", Vector3.new(x, F0 + 12.8, Z0 + 10.4), Vector3.new(x, F0 + HT, Z0 + 10.4), 0.2, IRON, { CanCollide = false })
		end
		-- Plants in the corners, a sofa and a coffee table by the windows.
		for _, c in { { -44, Z1 - 6 }, { 44, Z1 - 6 }, { 45, Z0 + 9 } } do
			plant(s, c[1], c[2], F0, 1)
		end
		box(s, "Sofa", Vector3.new(12, 2.4, 4), 36, F0 + 1.2, Z0 + 7, Color3.fromHex("#e8323c"), { Material = M.Fabric })
		box(s, "SofaBack", Vector3.new(12, 3, 1.4), 36, F0 + 3, Z0 + 4.6, Color3.fromHex("#c62828"), { Material = M.Fabric })
		drum(s, "CoffeeTable", 4, 1.6, 36, F0, Z0 + 13, WHITE, { Material = M.Marble })
		-- The hot car out front: a tilted ramp on a lit plinth (client/MotorRow puts a car on it).
		drum(s, "PodiumGlow", 23, 0.6, 0, T, -52, GOLD, { Material = M.Neon })
		drum(s, "PodiumBase", 22, 1.8, 0, T, -52, NAVY, { Material = M.Metal, CastShadow = true })
		local podium = box(s, "Podium", Vector3.new(12, 1, 18), 0, T + 3.2, -52, STEEL, { Material = M.DiamondPlate }, CFrame.Angles(math.rad(8), 0, 0))
		podium:SetAttribute("Shop", "showroom")
		box(s, "PodiumLeg", Vector3.new(2, 3, 2), 0, T + 2.6, -58, IRON, { Material = M.Metal })
		framed(s, "PodiumSign", 16, 3, 0, T + 1.9, -63.6, NAVY_DARK, "HOT RIDE", GOLD)
		-- A wavy tube man by the canopy.
		local tx, tz = 24, Z0 - 16
		drum(s, "TubeFan", 4, 2, tx, T, tz, IRON, { Material = M.Metal })
		drum(s, "TubeBody", 3, 11, tx, T + 2, tz, Color3.fromHex("#e8323c"), { Material = M.Fabric })
		ball(s, "TubeHead", 3.6, tx, T + 14.6, tz, Color3.fromHex("#e8323c"), { Material = M.Fabric })
		for _, sx in { -1, 1 } do
			ball(s, "TubeEye", 1, tx + sx * 0.7, T + 15, tz - 1.6, WHITE, {})
			ball(s, "TubePupil", 0.45, tx + sx * 0.7, T + 15, tz - 2.05, IRON, {})
			rod(s, "TubeArm", Vector3.new(tx + sx * 1.4, T + 10, tz), Vector3.new(tx + sx * 5, T + 15 + sx * 1.5, tz - 1), 1.4, GOLD, { Material = M.Fabric, CanCollide = false })
		end
		box(s, "TubeMouth", Vector3.new(1.4, 0.4, 0.3), tx, T + 14, tz - 1.7, IRON, {})
	end

	-- ── Bubble Bay: the drive-through car wash ─────────────────────────────────────────────────
	do
		local s = Instance.new("Model")
		s.Name = "CarWash"
		s.Parent = m
		local X = MotorRow.WASH.x
		local IN = 13 -- half the inside's width
		local Z0, Z1 = -70, 20
		local ZM = (Z0 + Z1) / 2
		local HT = 18
		for _, sx in { -1, 1 } do
			local x = X + sx * (IN + 1)
			box(s, "Wall", Vector3.new(2, 6, Z1 - Z0), x, T + 3, ZM, TEAL, { CastShadow = true })
			box(s, "WallGlass", Vector3.new(1, 6, Z1 - Z0), x, T + 9, ZM, AQUA, { Material = M.Glass, Transparency = 0.5 })
			box(s, "Wall", Vector3.new(2, 6, Z1 - Z0), x, T + 15, ZM, TEAL, { CastShadow = true })
			box(s, "WallStripe", Vector3.new(2.4, 1, Z1 - Z0), x, T + 6, ZM, WHITE, {})
			box(s, "WallStripe", Vector3.new(2.4, 1, Z1 - Z0), x, T + 12, ZM, PINK, {})
			-- Wheel guides along the floor.
			box(s, "Guide", Vector3.new(0.8, 0.8, Z1 - Z0 - 4), X + sx * 7, T + 0.4, ZM, GOLD, { Material = M.Metal, CanCollide = false })
		end
		box(s, "Roof", Vector3.new(2 * IN + 6, 1.6, Z1 - Z0 + 2), X, T + HT + 0.8, ZM, WHITE, { CastShadow = true })
		box(s, "RoofEdge", Vector3.new(2 * IN + 6.4, 1, Z1 - Z0 + 2.4), X, T + HT + 0.1, ZM, TEAL_DARK, {})
		if winter then
			box(s, "Snow", Vector3.new(2 * IN + 5, 0.8, Z1 - Z0), X, T + HT + 2, ZM, SNOW, { Material = M.Snow })
		end
		-- Giant soap bubbles piled on the roof.
		local bubbles = { { 0, 9, -50 }, { -6, 6, -42 }, { 7, 7, -38 }, { -2, 11, -20 }, { 8, 5, -14 }, { -7, 7, -6 }, { 2, 8, 6 } }
		for k, b in bubbles do
			local d = b[2] * 1.6
			ball(s, "Bubble", d, X + b[1], T + HT + 1.6 + d * 0.42, b[3], ({ AQUA, PINK, LILAC, WHITE })[k % 4 + 1], { Material = M.Glass, Transparency = 0.3, CanCollide = false })
			ball(s, "BubbleShine", d * 0.22, X + b[1] - d * 0.2, T + HT + 1.6 + d * 0.62, b[3] - d * 0.32, WHITE, { Material = M.Neon, CanCollide = false })
		end
		-- An arch at each end; the name over the way in.
		for _, z in { Z0 - 1, Z1 + 1 } do
			for _, sx in { -1, 1 } do
				box(s, "ArchPillar", Vector3.new(4, 22, 4), X + sx * (IN + 3), T + 11, z, PINK, { CastShadow = true })
				box(s, "ArchCap", Vector3.new(4.6, 1, 4.6), X + sx * (IN + 3), T + 22.5, z, WHITE, {})
				box(s, "ArchStripe", Vector3.new(4.4, 1.2, 4.4), X + sx * (IN + 3), T + 8, z, WHITE, {})
			end
			box(s, "ArchBeam", Vector3.new(2 * IN + 10.6, 4, 4.6), X, T + 20, z, PINK, { CastShadow = true })
			box(s, "ArchGlow", Vector3.new(2 * IN + 2, 0.5, 0.5), X, T + 17.8, z + (if z < 0 then -1.8 else 1.8), AQUA, { Material = M.Neon, CanCollide = false })
			-- Rubber strips hanging in the way in and out.
			for i = -5, 5 do
				box(s, "Flap", Vector3.new(1.8, 7, 0.2), X + i * 2.2, T + 14.2, z, ({ BLUE, PINK, AQUA })[(i + 6) % 3 + 1], { Material = M.Fabric, CanCollide = false, Transparency = 0.15 })
			end
		end
		framed(s, "Name", 28, 6, X, T + 26, Z0 - 2, TEAL_DARK, "💧 BUBBLE BAY 💧", WHITE, PINK)
		-- What it is, in big letters over the way in.
		sign(s, "What", 24, 3.6, X, T + 15.4, Z0 - 3.4, NAVY_DARK, "💧 CAR WASH 💧", GOLD).CanCollide = false
		-- The brushes: three pairs standing either side of the lane, two lying across over it.
		for i, z in { -48, -28, -8 } do
			for _, sx in { -1, 1 } do
				local x = X + sx * 10.2
				local r = drum(s, "Roller", 4.4, 13, x, T + 0.8, z, if (i + sx) % 2 == 0 then BLUE else PINK, { Material = M.Fabric, CanCollide = false })
				r:SetAttribute("Spin", sx)
				drum(s, "RollerCap", 2.4, 1.4, x, T + 13.8, z, STEEL, { Material = M.Metal })
				drum(s, "RollerFoot", 2.4, 0.8, x, T, z, STEEL, { Material = M.Metal })
			end
		end
		for _, z in { -38, -18, 4 } do
			local r = bar(s, "RollerTop", 4, 2 * IN - 3, X, T + 12, z, AQUA, false, { Material = M.Fabric, CanCollide = false })
			r:SetAttribute("Spin", 1)
		end
		-- The dryer at the way out: glowing hoods.
		for _, sx in { -1, 0, 1 } do
			box(s, "Dryer", Vector3.new(6, 2, 3), X + sx * 8, T + 15.4, Z1 - 8, STEEL, { Material = M.Metal })
			box(s, "DryerGlow", Vector3.new(5, 0.3, 2.2), X + sx * 8, T + 14.3, Z1 - 8, Color3.fromHex("#ff9a3c"), { Material = M.Neon, CanCollide = false })
		end
		-- The kiosk outside the way in: tap or press E to detail your car.
		local kx, kz = X + IN + 9, Z0 - 8
		local kiosk = box(s, "Desk", Vector3.new(5, 8, 4), kx, T + 4, kz, TEAL, { CastShadow = true })
		kiosk:SetAttribute("Shop", "wash")
		box(s, "KioskCap", Vector3.new(6.4, 1, 5.4), kx, T + 8.5, kz, PINK, {})
		box(s, "KioskScreen", Vector3.new(3.6, 2.6, 0.2), kx, T + 5.6, kz - 2.05, AQUA, { Material = M.Neon })
		box(s, "KioskSlot", Vector3.new(2, 0.5, 0.3), kx, T + 3, kz - 2.1, IRON, {})
		ball(s, "KioskBubble", 2.4, kx, T + 10.2, kz, AQUA, { Material = M.Glass, Transparency = 0.25 })
		framed(s, "KioskSign", 12, 2.8, kx, T + 13, kz - 0.4, TEAL_DARK, "DETAIL & SHINE ✨", WHITE, PINK)
		box(s, "KioskSignPost", Vector3.new(0.6, 3, 0.6), kx, T + 10.2, kz + 1, STEEL, { Material = M.Metal })
	end

	-- ── Splash Paint Co.: the paint shop ───────────────────────────────────────────────────────
	do
		local s = Instance.new("Model")
		s.Name = "PaintShop"
		s.Parent = m
		local X0, X1, Z0, Z1 = 58, 104, -40, 10
		local XM, ZM = (X0 + X1) / 2, (Z0 + Z1) / 2
		local HT = 22
		local DOOR, DH = 12, 15 -- half the big door's width, its height
		-- Brick walls: back, sides, and the front either side of (and over) the big door.
		box(s, "BackWall", Vector3.new(X1 - X0, HT, 2), XM, T + HT / 2, Z1 - 1, BRICK, { Material = M.Brick, CastShadow = true })
		for _, x in { X0 + 1, X1 - 1 } do
			box(s, "SideWall", Vector3.new(2, HT, Z1 - Z0 - 4), x, T + HT / 2, ZM, BRICK, { Material = M.Brick, CastShadow = true })
		end
		for _, sx in { -1, 1 } do
			local a, b = if sx < 0 then X0 else XM + DOOR, if sx < 0 then XM - DOOR else X1
			box(s, "FrontWall", Vector3.new(b - a, HT, 2), (a + b) / 2, T + HT / 2, Z0 + 1, BRICK, { Material = M.Brick, CastShadow = true })
			-- A window with a white frame.
			box(s, "WindowFrame", Vector3.new(7.4, 6.4, 0.6), (a + b) / 2, T + 9, Z0 - 0.2, WHITE, {})
			box(s, "Window", Vector3.new(6, 5, 0.8), (a + b) / 2, T + 9, Z0 - 0.3, GLASS, { Material = M.Glass, Transparency = 0.35 })
			box(s, "WindowSill", Vector3.new(8.4, 0.6, 1.4), (a + b) / 2, T + 5.6, Z0 - 0.6, WHITE, {})
		end
		box(s, "Header", Vector3.new(2 * DOOR, HT - DH, 2), XM, T + (HT + DH) / 2, Z0 + 1, BRICK, { Material = M.Brick, CastShadow = true })
		-- Dark brick corners and a cream band round the top.
		for _, x in { X0 + 1, X1 - 1 } do
			box(s, "Corner", Vector3.new(2.6, HT, 2.6), x, T + HT / 2, Z0 + 1, BRICK_DARK, { Material = M.Brick })
		end
		box(s, "TopBand", Vector3.new(X1 - X0 + 1, 1.4, 2.6), XM, T + HT - 0.7, Z0 + 1, CREAM, {})
		-- The roll-up door, rolled up over the doorway, and its yellow-black frame.
		bar(s, "DoorRoll", 3, 2 * DOOR, XM, T + DH + 1.6, Z0 - 0.8, STEEL, false, { Material = M.Metal })
		for _, sx in { -1, 1 } do
			box(s, "DoorFrame", Vector3.new(1, DH, 1), XM + sx * (DOOR - 0.5), T + DH / 2, Z0 - 0.3, GOLD, {})
		end
		box(s, "Roof", Vector3.new(X1 - X0 + 2, 1.4, Z1 - Z0 + 2), XM, T + HT + 0.7, ZM, CREAM, { CastShadow = true })
		if winter then
			box(s, "Snow", Vector3.new(X1 - X0, 0.8, Z1 - Z0), XM, T + HT + 1.8, ZM, SNOW, { Material = M.Snow })
		end
		-- Paint dripping over the top of the front, in every colour.
		for k = 0, 11 do
			local x = X0 + 3 + k * (X1 - X0 - 6) / 11
			local c = RAINBOW[k % #RAINBOW + 1]
			local drop = 2.5 + ((k * 7) % 5) * 1.1
			box(s, "Drip", Vector3.new(2.6, drop, 0.5), x, T + HT - drop / 2, Z0 - 0.3, c, {})
			ball(s, "DripEnd", 2.6, x, T + HT - drop, Z0 - 0.3, c, {})
			box(s, "Ledge", Vector3.new((X1 - X0) / 11 + 0.2, 1.2, 1.2), x, T + HT + 0.3, Z0 - 0.5, c, {})
		end
		-- The name on a board along the roof's front, and paint splats on the front.
		framed(s, "Name", 40, 6, XM, T + HT + 5, Z0 + 1.6, WHITE, "SPLASH PAINT CO.", Color3.fromHex("#e8323c"), Color3.fromHex("#2f6fe4"))
		for _, x in { XM - 4, XM + 4 } do
			box(s, "NamePost", Vector3.new(0.8, 3, 0.8), x, T + HT + 1.6, Z0 + 2.4, STEEL, { Material = M.Metal })
		end
		for k, sp in { { X0 + 5, 16, 2.6 }, { X1 - 6, 15, 3 }, { X0 + 9, 3.4, 1.8 }, { X1 - 4, 4, 2 } } do
			local c = RAINBOW[(k * 3) % #RAINBOW + 1]
			bar(s, "Splat", sp[3] * 2, 0.4, sp[1], T + sp[2], Z0 - 0.2, c, true, {})
			for j = 1, 3 do
				local a = j * 2.1 + k
				bar(s, "Splat", sp[3] * 0.6, 0.4, sp[1] + math.cos(a) * sp[3] * 1.5, T + sp[2] + math.sin(a) * sp[3] * 1.5, Z0 - 0.2, c, true, {})
			end
		end
		-- The giant paint can on the roof, its lid leaning on it, and a big brush beside it.
		local cx, cz, cy = XM + 6, ZM + 8, T + HT + 1.4
		drum(s, "Can", 14, 12, cx, cy, cz, STEEL, { Material = M.Metal, CastShadow = true })
		drum(s, "CanLabel", 14.3, 6, cx, cy + 3, cz, Color3.fromHex("#e8323c"), {})
		drum(s, "CanRim", 14.6, 0.8, cx, cy + 12, cz, STEEL, { Material = M.Metal })
		drum(s, "CanPaint", 12.6, 0.4, cx, cy + 12, cz, Color3.fromHex("#2f6fe4"), {})
		box(s, "CanLid", Vector3.new(0.6, 14, 14), cx - 8.2, cy + 6.4, cz, STEEL, { Material = M.Metal }, CFrame.Angles(0, 0, math.rad(-12))).Shape = Enum.PartType.Cylinder
		rod(s, "CanHandle", Vector3.new(cx - 7.2, cy + 12, cz), Vector3.new(cx, cy + 19, cz), 0.6, IRON, {})
		rod(s, "CanHandle", Vector3.new(cx, cy + 19, cz), Vector3.new(cx + 7.2, cy + 12, cz), 0.6, IRON, {})
		rod(s, "BrushHandle", Vector3.new(XM - 14, cy, ZM + 12), Vector3.new(XM - 8, cy + 16, ZM + 6), 1.6, WOOD, { Material = M.Wood })
		box(s, "BrushBand", Vector3.new(4.4, 2, 2), XM - 14.6, cy + 1.6, ZM + 12.6, STEEL, { Material = M.Metal })
		box(s, "BrushHead", Vector3.new(4.6, 3, 2.4), XM - 15.35, cy + 0.2, ZM + 13, Color3.fromHex("#ffc531"), {})
		-- Inside: the spray booth (client/MotorRow paints a car on its stand), a wall of swatches,
		-- shelves of cans and the counter.
		local bx, bz = XM, ZM + 6
		local stand = box(s, "PaintStand", Vector3.new(16, 1, 24), bx, T + 0.5, bz, IRON, { Material = M.DiamondPlate })
		stand:SetAttribute("Shop", "paint")
		for _, sx in { -1, 1 } do
			for _, sz in { -1, 1 } do
				box(s, "BoothPost", Vector3.new(1, 16, 1), bx + sx * 11, T + 8, bz + sz * 13, WHITE, { Material = M.Metal })
			end
			box(s, "BoothBeam", Vector3.new(1, 1, 27), bx + sx * 11, T + 16.5, bz, WHITE, { Material = M.Metal })
			box(s, "BoothSheet", Vector3.new(0.2, 12, 24), bx + sx * 11, T + 9, bz, Color3.fromHex("#dff3ff"), { Material = M.Glass, Transparency = 0.6, CanCollide = false })
			-- A spray arm reaching in at the car.
			rod(s, "SprayArm", Vector3.new(bx + sx * 10.6, T + 13, bz - 4), Vector3.new(bx + sx * 6, T + 8, bz - 4), 0.8, STEEL, { Material = M.Metal })
			box(s, "SprayGun", Vector3.new(1.4, 1.4, 2), bx + sx * 5.6, T + 7.6, bz - 4, Color3.fromHex("#ff7a1a"), {})
		end
		for _, sz in { -1, 1 } do
			box(s, "BoothBeam", Vector3.new(23, 1, 1), bx, T + 16.5, bz + sz * 13, WHITE, { Material = M.Metal })
		end
		for _, x in { bx - 5, bx + 5 } do
			box(s, "BoothLight", Vector3.new(1.4, 0.3, 22), x, T + 16, bz, Color3.fromHex("#fff4d0"), { Material = M.Neon, CanCollide = false })
		end
		-- The swatch wall: rows of colours on the back wall's inside, under a little sign.
		for r = 0, 2 do
			for c = 0, 7 do
				local col = RAINBOW[(c + r * 3) % #RAINBOW + 1]
				local x = X0 + 6 + c * 3.2
				box(s, "Swatch", Vector3.new(2.6, 2.6, 0.4), x, T + 7 + r * 3.2, Z1 - 2.2, if r == 1 then col:Lerp(WHITE, 0.35) else col, {})
			end
		end
		-- Shelves of cans along the right-hand wall's inside.
		for r, y in { 3, 7 } do
			box(s, "Shelf", Vector3.new(3, 0.5, 24), X1 - 3.6, T + y, ZM - 2, WOOD, { Material = M.WoodPlanks })
			for k = 0, 6 do
				drum(s, "PaintCan", 2, 2.4, X1 - 3.6, T + y + 0.25, ZM - 12 + k * 3.4, RAINBOW[(k + r * 2) % #RAINBOW + 1], {})
			end
		end
		-- The counter, by the door on the left inside, under a PAINT MY CAR sign.
		local desk = box(s, "Desk", Vector3.new(10, 4, 4), X0 + 9, T + 2, Z0 + 8, WHITE, { CastShadow = true })
		desk:SetAttribute("Shop", "paint")
		box(s, "DeskTop", Vector3.new(10.6, 0.5, 4.6), X0 + 9, T + 4.25, Z0 + 8, Color3.fromHex("#2f6fe4"), {})
		box(s, "DeskFront", Vector3.new(10.2, 1.2, 0.3), X0 + 9, T + 2.4, Z0 + 5.9, Color3.fromHex("#ff7a1a"), {})
		box(s, "Register", Vector3.new(2.4, 1.6, 2), X0 + 11, T + 5.3, Z0 + 8.4, IRON, {})
		drum(s, "TinCan", 1.6, 2, X0 + 7, T + 4.5, Z0 + 8.4, Color3.fromHex("#b06cff"), {})
		framed(s, "DeskSign", 12, 2.6, X0 + 9, T + 12, Z0 + 8, WHITE, "PAINT MY CAR 🎨", Color3.fromHex("#e8323c"), Color3.fromHex("#2f6fe4"))
		-- What it is, in big letters over the door.
		framed(s, "What", 21, 3.4, XM, T + DH + 2.4, Z0 - 3.4, WHITE, "🎨 PAINT SHOP 🎨", Color3.fromHex("#2f6fe4"), Color3.fromHex("#e8323c"))
		for _, x in { XM - 9, XM + 9 } do
			box(s, "WhatArm", Vector3.new(0.6, 0.6, 3.4), x, T + DH + 3.4, Z0 - 1.6, STEEL, { Material = M.Metal })
		end
		plant(s, X1 - 2, Z0 - 6, T, 1.1)
	end

	-- ── Detail: the things that make it look lived in ──────────────────────────────────────────
	do
		local d = Instance.new("Model")
		d.Name = "Detail"
		d.Parent = m
		local CHROME = Color3.fromHex("#dfe6ee")
		local ROPE = Color3.fromHex("#c62828")
		local YELLOW = Color3.fromHex("#ffd23f")
		local ORANGE = Color3.fromHex("#ff7a1a")

		-- A park bench facing the frame's +z (seat toward the shops) or -z.
		local function bench(x: number, z: number, faceBack: boolean)
			local s = if faceBack then 1 else -1
			for _, ox in { -3.6, 3.6 } do
				box(d, "BenchLeg", Vector3.new(0.6, 2.4, 2.6), x + ox, T + 1.2, z, IRON, { Material = M.Metal })
				box(d, "BenchArm", Vector3.new(0.6, 0.5, 2.8), x + ox, T + 3, z, IRON, { Material = M.Metal })
			end
			for k = -1, 1 do
				box(d, "BenchSlat", Vector3.new(8.6, 0.35, 0.7), x, T + 2.5, z + k * 0.85, WOOD, { Material = M.WoodPlanks })
			end
			for k = 0, 1 do
				box(d, "BenchBack", Vector3.new(8.6, 0.7, 0.35), x, T + 3.4 + k * 1, z - s * 1.4, WOOD, { Material = M.WoodPlanks })
			end
		end
		local function bin(x: number, z: number)
			drum(d, "Bin", 2.4, 3.4, x, T, z, NAVY, { Material = M.Metal })
			drum(d, "BinBand", 2.6, 0.5, x, T + 2.4, z, GOLD, { Material = M.Metal })
			drum(d, "BinLid", 2.7, 0.4, x, T + 3.4, z, NAVY_DARK, { Material = M.Metal })
		end
		-- Benches and bins round the hot car's ramp, facing the shops.
		for _, sx in { -1, 1 } do
			bench(sx * 22, -76, true)
			bin(sx * 28.5, -76)
		end

		-- Bunting between the flags and from the gate to the nearest flags.
		local tops = { -90, -62, -36, -(MotorRow.PATH_W / 2 + 4), MotorRow.PATH_W / 2 + 4, 36, 62, 90 }
		for i = 1, #tops - 1 do
			if i ~= 4 then
				local ya = if math.abs(tops[i]) < 20 then T + 22.6 else T + 21.6
				local yb = if math.abs(tops[i + 1]) < 20 then T + 22.6 else T + 21.6
				local za = if math.abs(tops[i]) < 20 then -H + 2 else -H + 4
				local zb = if math.abs(tops[i + 1]) < 20 then -H + 2 else -H + 4
				local a, b = Vector3.new(tops[i], ya, za), Vector3.new(tops[i + 1], yb, zb)
				local function at(t: number): Vector3
					return a:Lerp(b, t) - Vector3.new(0, 3 * 4 * t * (1 - t), 0)
				end
				for k = 0, 3 do
					rod(d, "Wire", at(k / 4), at((k + 1) / 4), 0.2, IRON, { CanCollide = false, CanQuery = false })
				end
				for k = 1, 6 do
					local p = at(k / 7)
					box(d, "Pennant", Vector3.new(1.6, 1.6, 0.15), p.X, p.Y - 1, p.Z, RAINBOW[(i + k) % #RAINBOW + 1], { CanCollide = false, CanQuery = false }, CFrame.Angles(0, 0, math.rad(45)))
				end
			end
		end

		-- Low hedges with flowers along the forecourt's front, between the flags.
		for _, seg in { { -86, -66 }, { -58, -40 }, { 40, 58 }, { 66, 86 } } do
			local x0, x1 = seg[1], seg[2]
			box(d, "HedgeBox", Vector3.new(x1 - x0, 1.2, 3.6), (x0 + x1) / 2, T + 0.6, -H + 9, CREAM, { Material = M.Brick })
			box(d, "Hedge", Vector3.new(x1 - x0 - 0.6, 2.4, 3), (x0 + x1) / 2, T + 2.4, -H + 9, LEAF, { Material = M.Grass })
			for k = 0, 3 do
				local x = x0 + 2.4 + k * (x1 - x0 - 4.8) / 3
				ball(d, "Bloom", 1.2, x, T + 3.8, -H + 8 + (k % 2) * 1.6, if winter then SNOW else RAINBOW[(k * 3 + math.floor(x0)) % #RAINBOW + 1], { CanCollide = false })
			end
		end

		-- A signpost inside the gate pointing to each shop.
		do
			local px, pz = -18, -90
			drum(d, "SignFoot", 2.4, 0.8, px, T, pz, NAVY_DARK, { Material = M.Metal })
			box(d, "SignPost", Vector3.new(0.8, 16, 0.8), px, T + 8, pz, WHITE, { Material = M.Metal })
			ball(d, "SignTop", 1.4, px, T + 16.4, pz, GOLD, { Material = M.Metal })
			sign(d, "Arrow", 11, 2.2, px - 3, T + 14, pz - 0.6, NAVY, "◀ CAR WASH 💧", WHITE)
			sign(d, "Arrow", 11, 2.2, px, T + 11.2, pz - 0.6, Color3.fromHex("#e8323c"), "▲ SHOWROOM 🚗", WHITE)
			sign(d, "Arrow", 11, 2.2, px + 3, T + 8.4, pz - 0.6, ORANGE, "PAINT SHOP 🎨 ▶", WHITE)
		end

		-- Balloon bunches tied to the showroom's canopy columns.
		for _, sx in { -1, 1 } do
			local x, z = sx * 16, -1
			for k, off in { { 0, 0 }, { 1.6, 1 }, { -1.4, 1.4 }, { 0.4, 2.6 } } do
				local top = Vector3.new(x + off[1], T + 1 + 26 + off[2], z - 1.4)
				ball(d, "Balloon", 2.6, top.X, top.Y, top.Z, ({ Color3.fromHex("#e8323c"), GOLD, BLUE, WHITE })[k], { CanCollide = false })
				rod(d, "String", Vector3.new(x, T + 1 + 19, z - 1.2), top - Vector3.new(0, 1.3, 0), 0.1, WHITE, { CanCollide = false, CanQuery = false })
			end
		end

		-- ── Trees round it ──
		local CROWNS: { [string]: { Color3 } } = {
			fall = { Color3.fromHex("#ff7a1a"), Color3.fromHex("#e8452c"), Color3.fromHex("#ffb627") },
			spring = { Color3.fromHex("#ffa9c9"), Color3.fromHex("#8fd14f"), Color3.fromHex("#ff8fb8") },
			winter = { Color3.fromHex("#3f6f4a"), Color3.fromHex("#f4f8fb"), Color3.fromHex("#e6eef3") },
			summer = { Color3.fromHex("#5cb83a"), Color3.fromHex("#7bcf48"), Color3.fromHex("#47a23a") },
		}
		local crowns = CROWNS[season or "summer"] or CROWNS.summer
		local rng = Random.new(7)
		local planted = 0
		-- (Each on a "HubTree" model: client/HubTrees swaps it for the towns' own pine or oak.)
		local function tree(x: number, z: number, size: number)
			planted += 1
			local holder = Instance.new("Model")
			holder.Name = "HubTree"
			holder:SetAttribute("Kind", if planted % 3 == 2 then "oak" else "pine")
			holder:SetAttribute("Foot", F:PointToWorldSpace(Vector3.new(x, T - 1, z)))
			holder:SetAttribute("Height", size * 1.1)
			holder.Parent = d
			drum(holder, "Trunk", size * 0.12, size * 0.5, x, T - 1, z, Color3.fromHex("#7a4b2c"), { Material = M.Wood })
			for k = 1, 3 do
				local o = Vector3.new(rng:NextNumber(-0.18, 0.18), 0, rng:NextNumber(-0.18, 0.18)) * size
				local dd = size * (0.62 - k * 0.1)
				ball(holder, "Crown", dd, x + o.X, T + size * (0.42 + k * 0.14), z + o.Z, crowns[(k - 1) % #crowns + 1], { Material = if winter and k > 1 then M.Snow else M.Grass, CanCollide = false, CastShadow = k == 1 })
			end
		end
		-- In rows behind and beside the forecourt.
		for k = 0, 6 do
			local t = -H + 15 + k * (2 * H - 30) / 6
			tree(t, H + 16, rng:NextNumber(26, 34))
			if t < H - 40 then
				tree(-H - 16, t + 20, rng:NextNumber(24, 32))
				tree(H + 16, t + 20, rng:NextNumber(24, 32))
			end
		end
		-- A hedge along the back kerb.
		box(d, "BackHedge", Vector3.new(2 * H - 12, 3, 4), 0, T + 1.5, H - 3.5, LEAF, { Material = M.Grass })

		-- ── Showroom inside ──
		local F0 = T + 1
		-- Strip lights across the ceiling and a warm glow for the evening.
		for _, z in { 22, 40, 58 } do
			local strip = box(d, "CeilingLight", Vector3.new(90, 0.3, 1.4), 0, F0 + 27.8, z, Color3.fromHex("#fff4d0"), { Material = M.Neon, CanCollide = false })
			if z == 40 then
				light(strip, 50)
			end
		end
		-- Posters either side of the big screen.
		framed(d, "Poster", 18, 7, -36, F0 + 15, 72 - 2.6, BLUE, "🏁 RACE READY", WHITE)
		framed(d, "Poster", 18, 7, 36, F0 + 15, 72 - 2.6, Color3.fromHex("#e8323c"), "✨ SHINE ON", WHITE)
		-- NEW ARRIVALS banners hanging over the turntables.
		for _, x in { -15, 15 } do
			framed(d, "Banner", 13, 3.2, x, F0 + 21, 40, NAVY_DARK, "NEW ARRIVALS", GOLD)
			for _, ox in { -5, 5 } do
				rod(d, "BannerWire", Vector3.new(x + ox, F0 + 22.6, 40.4), Vector3.new(x + ox, F0 + 27.6, 40.4), 0.15, IRON, { CanCollide = false })
			end
		end
		-- Chrome posts and red ropes round each turntable (open at the front, by its plate).
		for _, cx in { -30, 0, 30 } do
			local cz = 46
			local posts = {}
			for k = 0, 4 do
				local a = math.rad(-30 + k * 60) + math.pi / 2 -- from front-right round the back to front-left
				local p = Vector3.new(cx + math.cos(a) * 13, F0, cz + math.sin(a) * 13)
				drum(d, "Stanchion", 0.6, 3.4, p.X, F0, p.Z, CHROME, { Material = M.Metal })
				drum(d, "StanchionFoot", 1.6, 0.3, p.X, F0, p.Z, CHROME, { Material = M.Metal })
				ball(d, "StanchionTop", 0.9, p.X, F0 + 3.5, p.Z, GOLD, { Material = M.Metal })
				table.insert(posts, p + Vector3.new(0, 3.1, 0))
			end
			for k = 1, #posts - 1 do
				local a, b = posts[k], posts[k + 1]
				local mid = (a + b) / 2 - Vector3.new(0, 0.8, 0)
				rod(d, "Rope", a, mid, 0.35, ROPE, { Material = M.Fabric, CanCollide = false })
				rod(d, "Rope", mid, b, 0.35, ROPE, { Material = M.Fabric, CanCollide = false })
			end
		end
		-- A water cooler and a brochure stand by the desk.
		box(d, "CoolerBody", Vector3.new(2, 4, 2), -48, F0 + 2, 22, WHITE, {})
		drum(d, "CoolerJug", 1.8, 2.4, -48, F0 + 4, 22, Color3.fromHex("#7fd6ff"), { Material = M.Glass, Transparency = 0.25 })
		box(d, "Brochures", Vector3.new(3, 4.6, 1), -26, F0 + 2.3, 14, NAVY, {})
		for k = 0, 2 do
			box(d, "Brochure", Vector3.new(2.4, 1.2, 0.3), -26, F0 + 1.4 + k * 1.4, 13.4, RAINBOW[k * 2 + 1], {})
		end

		-- ── Car wash ──
		local X = MotorRow.WASH.x
		-- A rubber duck on the roof.
		do
			local y, z = T + 19.6, 12
			ball(d, "DuckBody", 9, X - 2, y + 3.6, z, YELLOW, { CastShadow = true })
			ball(d, "DuckTail", 4, X - 2, y + 5.6, z + 4.4, YELLOW, {})
			ball(d, "DuckHead", 6, X - 2, y + 9.4, z - 2.6, YELLOW, {})
			box(d, "DuckBeak", Vector3.new(2.6, 1, 2.6), X - 2, y + 9, z - 5.8, ORANGE, {})
			for _, sx in { -1, 1 } do
				ball(d, "DuckEye", 1.1, X - 2 + sx * 1.4, y + 10.4, z - 5.2, IRON, {})
				ball(d, "DuckShine", 0.4, X - 2 + sx * 1.4 - 0.2, y + 10.7, z - 5.7, WHITE, { Material = M.Neon })
			end
		end
		-- Soap bubbles drifting up off the roof.
		local big = box(d, "BubbleMaker", Vector3.new(2, 2, 2), X + 2, T + 24, -20, AQUA, { Transparency = 1, CanCollide = false, CanQuery = false })
		local att = Instance.new("Attachment")
		att.Parent = big
		local fx = Instance.new("ParticleEmitter")
		fx.Name = "Bubbles"
		fx.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		fx.Color = ColorSequence.new(Color3.fromHex("#ffffff"), Color3.fromHex("#ffb3e0"))
		fx.LightEmission = 0.4
		fx.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.2), NumberSequenceKeypoint.new(1, 2.4) })
		fx.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(0.8, 0.5), NumberSequenceKeypoint.new(1, 1) })
		fx.Lifetime = NumberRange.new(3, 5)
		fx.Rate = 5
		fx.Speed = NumberRange.new(3, 6)
		fx.SpreadAngle = Vector2.new(40, 40)
		fx.Acceleration = Vector3.new(0.6, 1.2, 0)
		fx.EmissionDirection = Enum.NormalId.Top
		fx.Parent = att
		-- A traffic light on the way in's left pillar: red over green.
		do
			local x, z = X - 16, -73.4
			box(d, "Signal", Vector3.new(2, 5.4, 1.4), x, T + 12, z, IRON, {})
			box(d, "SignalRed", Vector3.new(1.2, 1.2, 0.3), x, T + 13.4, z - 0.8, Color3.fromHex("#5a1212"), {})
			box(d, "SignalGreen", Vector3.new(1.2, 1.2, 0.3), x, T + 10.6, z - 0.8, Color3.fromHex("#3bff7a"), { Material = M.Neon })
			box(d, "SignalHood", Vector3.new(1.6, 0.3, 0.8), x, T + 11.4, z - 1, IRON, {})
		end
		-- Spray pipes along the inside of the roof, with nozzles.
		for _, sx in { -1, 1 } do
			bar(d, "Pipe", 0.8, 86, X + sx * 6, T + 17, -25, CHROME, true, { Material = M.Metal, CanCollide = false })
			for k = 0, 5 do
				box(d, "Nozzle", Vector3.new(0.6, 1, 0.6), X + sx * 6, T + 16.2, -62 + k * 15, CHROME, { Material = M.Metal, CanCollide = false })
			end
		end
		-- Two vacuum stations behind the wash.
		for k, z in { 34, 48 } do
			local x = X - 6
			box(d, "VacBase", Vector3.new(5, 1, 5), x, T + 0.5, z, CONCRETE_DARK, { Material = M.Concrete })
			box(d, "Vacuum", Vector3.new(3, 7, 3), x, T + 4.5, z, if k == 1 then PINK else TEAL, {})
			box(d, "VacTop", Vector3.new(3.6, 0.8, 3.6), x, T + 8.4, z, WHITE, {})
			drum(d, "VacDial", 1.6, 0.3, x, T + 6, z - 1.6, YELLOW, {}).CFrame = F * CFrame.new(x, T + 6, z - 1.65) * CFrame.Angles(0, math.pi / 2, 0)
			local a, b, c = Vector3.new(x + 1.6, T + 7, z), Vector3.new(x + 7, T + 9, z), Vector3.new(x + 9, T + 3, z)
			rod(d, "Hose", a, b, 0.6, IRON, { CanCollide = false })
			rod(d, "Hose", b, c, 0.6, IRON, { CanCollide = false })
			box(d, "Nozzle", Vector3.new(0.8, 2, 0.8), c.X, c.Y - 1, c.Z, YELLOW, { CanCollide = false })
		end
		sign(d, "VacSign", 10, 2.4, X - 6, T + 12, 27, TEAL_DARK, "VACUUM 🌀", WHITE)
		-- (Its post down to the ground, on a foot: it stands in front of the vacuums, not on them.)
		box(d, "VacSignPost", Vector3.new(0.6, 10.9, 0.6), X - 6, T + 5.45, 27.6, STEEL, { Material = M.Metal })
		box(d, "VacSignFoot", Vector3.new(1.6, 0.4, 1.6), X - 6, T + 0.2, 27.6, CONCRETE_DARK, { Material = M.Concrete })

		-- ── Paint shop ──
		local X0, X1, Z0 = 58, 104, -40
		local XM = (X0 + X1) / 2
		-- Striped awnings over the windows.
		for _, sx in { -1, 1 } do
			local wx = if sx < 0 then (X0 + XM - 12) / 2 else (XM + 12 + X1) / 2
			for k = -2, 2 do
				box(d, "Awning", Vector3.new(1.7, 0.3, 3.4), wx + k * 1.7, T + 13.2, Z0 - 1.6, if k % 2 == 0 then Color3.fromHex("#e8323c") else WHITE, { CanCollide = false }, CFrame.Angles(math.rad(-25), 0, 0))
			end
		end
		-- A ladder against the front, a pallet of paint and a pyramid of cans by the door.
		do
			local lx = X1 - 3
			for _, ox in { -1.2, 1.2 } do
				box(d, "LadderRail", Vector3.new(0.4, 18, 0.4), lx + ox, T + 8.6, Z0 - 3, WOOD, { Material = M.Wood }, CFrame.Angles(math.rad(-10), 0, 0))
			end
			for k = 0, 5 do
				local y = T + 2 + k * 2.8
				box(d, "LadderRung", Vector3.new(2.4, 0.3, 0.3), lx, y, Z0 - 4.4 + (y - T) * math.tan(math.rad(10)), WOOD, { Material = M.Wood })
			end
		end
		for k = 0, 2 do
			box(d, "Pallet", Vector3.new(6, 0.4, 1.4), X0 + 6, T + 0.2 + (k % 2) * 0.4, Z0 - 5 + (k - 1) * 2, WOOD, { Material = M.WoodPlanks })
		end
		for k = 0, 3 do
			drum(d, "PalletCan", 2, 2.4, X0 + 4.4 + (k % 2) * 3, T + 0.8, Z0 - 6 + math.floor(k / 2) * 2.4, RAINBOW[k * 2 + 1], {})
		end
		local stack = { { -2, 0 }, { 0, 0 }, { 2, 0 }, { -1, 1 }, { 1, 1 }, { 0, 2 } }
		for k, c in stack do
			drum(d, "StackCan", 1.9, 2.2, XM + 15 + c[1], T + c[2] * 2.2, Z0 - 4, RAINBOW[(k + 3) % #RAINBOW + 1], {})
		end
		-- Vents on the roof.
		for _, x in { X0 + 8, X1 - 8 } do
			box(d, "Vent", Vector3.new(5, 3, 5), x, T + 24.9, -2, STEEL, { Material = M.Metal })
			box(d, "VentCap", Vector3.new(6, 0.6, 6), x, T + 26.7, -2, IRON, { Material = M.Metal })
		end
		-- A colour wheel over the swatches inside.
		for k = 0, 7 do
			local a = k * math.pi / 8
			-- (Each spoke a hair in front of the last: in one plane they flickered where they cross.)
			box(d, "Wheel", Vector3.new(7, 1.2, 0.3), X0 + 17, T + 18, 10 - 2.3 - k * 0.04, RAINBOW[k + 1], { CanCollide = false }, CFrame.Angles(0, 0, a))
		end
		ball(d, "WheelHub", 1.6, X0 + 17, T + 18, 10 - 2.6, WHITE, {})
		-- A warm light in the booth for the evening.
		local glowPart = d:FindFirstChild("Wheel")
		if glowPart then
			light(glowPart :: BasePart, 30)
		end
	end

	m.Parent = parent
	return m
end

return MotorRow
