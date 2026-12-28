--!strict
-- Scrapyard Bowl's derby cars on this screen (shared/Derby, shared/DerbyRules; server/Derby runs
-- the match): every car in the arena, the players' and the Scrap Crew's, drawn here in panels so
-- each one can be beaten up as the match goes (Kegan, 2026-12-25: "car demolition like scratches,
-- dents, chassis crumbling").
--
-- The cars: a sedan, a wagon, a pickup and a hatchback, stripped for the derby (no glass, a roll
-- cage, a window net, a push bar on the nose, exhaust stacks through the hood), painted in the
-- driver's colour with their number on the roof board and both front doors.
--
-- What server/Derby keeps on each car (ReplicatedStorage.DerbyMatch.Cars, one Configuration a car):
-- its health and how hurt each side is (Front, Rear, Left, Right: 0..1). From those, the same on
-- every screen:
--   1 scratched (under 100): scratches to bare metal and chips on the hit sides, mud, the other
--     car's paint smeared where it hit (client/Derby passes each hit's colour on: DerbyCars.hit);
--   2 dented (under 75): panels pushed in where hit and creased, a smashed headlight, the push bar
--     bent, a mirror and a hubcap fallen off onto the mud;
--   3 crumpled (under 50): the front folds back, the hood tents up, a door springs open, a front
--     wheel leans out, the car sits low on its hurt corner, steam from the nose;
--   4 burning (under 20): black smoke, small flames, soot;
--   5 wrecked (0): the hood pops up, the rear bumper hangs, a wheel comes off.
-- Parts that fall off stay on the mud till the match ends (DerbyCars.clear fades them).
--
-- Each car is an anchored root moved to its car's pose every frame with every other part welded
-- to it (one move a car); damage only changes the welds. Players' cars follow their avatar (the
-- car server/Drive welds round it is an invisible box); the Scrap Crew's follow the server's
-- poses (DerbyCars.setPoses), eased between updates.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Rules = require(Shared:WaitForChild("DerbyRules")) :: any
local Derby = require(Shared:WaitForChild("Derby")) :: any
local SignText = require(Shared:WaitForChild("SignText")) :: any
local MotorShapes = require(Shared:WaitForChild("MotorShapes")) :: any
local Builder = require(Shared:WaitForChild("Models"):WaitForChild("Builder")) :: any
local AnimalMeshes = require(script.Parent:WaitForChild("AnimalMeshes")) :: any

local DerbyCars = {}

DerbyCars.REACH = 700 -- cars are drawn within this of the camera
DerbyCars.FINE = 160 -- scratches, creases and smoke within this (phones: FINE_PHONE)
DerbyCars.FINE_PHONE = 90
DerbyCars.LAG = 0.12 -- seconds behind the server's poses the Scrap Crew are drawn (smooth)

local player = Players.LocalPlayer
local M = Enum.Material

local function hexc(h: string): Color3
	return Color3.fromHex(h)
end
local PRIMER = hexc("#3b3f45")
local DARK = hexc("#15171a")
local INSIDE = hexc("#2d3238")
local STEEL = hexc("#8a939b")
local CHROME = hexc("#cfd6dc")
local RUBBER = hexc("#1c1d20")
local LAMP = hexc("#fff6d6")
local TAIL = hexc("#d01c1c")
local BARE = hexc("#d9dde0")
local MUD = hexc("#5a4330")
local CAGE = hexc("#e8e8e8")

-- ---------------------------------------------------------------------------------------------
-- The cars' shapes (studs as drawn, nose at +Z, x across (+x the driver's side), y up from the
-- ground under the middle).

DerbyCars.HL = 13.6 -- half the length
DerbyCars.HW = 6.1 -- half the width
local BELT = 5.6 -- the body's top (the window line)
local SILL = 1.9 -- its bottom
local WHEEL_Z = 8.6
local WHEEL_X = 4.95
local WHEEL_D = 4.2
local ARCH = 2.55 -- the wheel openings' radius, and a little

-- Per kind: where the hood meets the windscreen, the doors (each from its back edge to its front
-- one), the roof's height and middle. (The panels themselves are drawn by
-- tools/models/props/motor/derby.mjs to these same numbers.)
local KIND = {
	sedan = { hood = 4.5, roof = 9.3, mid = -0.75, doors = { { -0.5, 5.4 }, { -5.6, -0.5 } } },
	wagon = { hood = 5.0, roof = 9.5, mid = -4.75, doors = { { 0, 5.9 }, { -5.2, 0 } } },
	pickup = { hood = 5.0, roof = 9.6, mid = 0.35, doors = { { -1.4, 5.9 } } },
	hatch = { hood = 6.0, roof = 9.1, mid = -2.6, doors = { { -0.6, 6.9 } } },
}
DerbyCars.KIND = KIND

export type Def = {
	name: string,
	size: Vector3,
	cf: CFrame,
	role: string, -- the colour it takes: paint, trim, primer, dark, steel, chrome, rubber, lamp, tail, cage, driver, white
	zones: { string }?, -- which sides' damage moves it
	shape: string?, -- "Cylinder" | "Ball" | "Wedge"
	material: Enum.Material?,
	tag: string?, -- what it is to the damage rules (hoodA, hoodB, nose, door, wheel, ...)
	side: number?, -- +1 the driver's (+x) side, -1 the other
	normal: Vector3?, -- the way its outside faces (dents push in against it)
	hinge: Vector3?, -- where it turns when it springs open / pops / hangs (in the car's frame)
	mesh: string?, -- its shape (Catalog.MODELS), filling its size
}

local function add(list: { Def }, d: Def)
	table.insert(list, d)
end

-- What each drawn panel (a group in tools/models/props/motor/derby.mjs, less its L or R) is to the
-- damage: the colour it takes, the ends it belongs to (its own side is added), its tag, the way its
-- outside faces ("side" out to its side).
type What = { role: string, zones: { string }?, side: boolean?, tag: string?, normal: (Vector3 | string)?, material: Enum.Material? }
local WHAT: { [string]: What } = {
	Fender = { role = "paint", zones = { "front" }, side = true, tag = "fender", normal = "side" },
	Door1 = { role = "paint", side = true, tag = "door", normal = "side" },
	Door2 = { role = "paint", side = true, tag = "door2", normal = "side" },
	Quarter = { role = "paint", zones = { "rear" }, side = true, tag = "quarter", normal = "side" },
	Seams = { role = "dark" },
	Sill = { role = "dark", side = true },
	Handle1 = { role = "chrome", side = true, tag = "doorbit" },
	Handle2 = { role = "chrome", side = true },
	HoodA = { role = "paint", zones = { "front" }, tag = "hoodA", normal = Vector3.yAxis },
	HoodB = { role = "paint", zones = { "front" }, tag = "hoodB", normal = Vector3.yAxis },
	Trunk = { role = "paint", zones = { "rear" }, tag = "trunk", normal = Vector3.yAxis },
	Roof = { role = "paint", zones = { "left", "right" }, tag = "roof" },
	CabBack = { role = "paint", zones = { "rear" } },
	Cabin = { role = "inside" },
	Cage = { role = "cage" },
	ScreenBars = { role = "steel" },
	Net = { role = "dark" },
	Core = { role = "primer", tag = "core" },
	BedFloor = { role = "inside" },
	BedTyre = { role = "rubber", material = M.Rubber },
	Nose = { role = "paint", zones = { "front" }, tag = "nose", normal = Vector3.zAxis },
	Grille = { role = "dark", zones = { "front" }, tag = "nose" },
	GrilleBars = { role = "chrome", zones = { "front" }, tag = "nose" },
	Headlight = { role = "lamp", zones = { "front" }, tag = "headlight", material = M.Neon },
	HeadRing = { role = "chrome", zones = { "front" }, tag = "nose" },
	Bumper = { role = "chrome", zones = { "front" }, tag = "nose" },
	PushBar = { role = "steel", zones = { "front" }, tag = "pushbar", material = M.DiamondPlate },
	Stack = { role = "steel", zones = { "front" }, tag = "stack" },
	Mirror = { role = "trim", side = true, tag = "mirror" },
	Tail = { role = "paint", zones = { "rear" }, tag = "tail", normal = -Vector3.zAxis },
	TailFrame = { role = "dark", zones = { "rear" }, tag = "tail" },
	TailLight = { role = "tail", zones = { "rear" }, tag = "tail", material = M.Neon },
	RearBumper = { role = "chrome", zones = { "rear" }, tag = "rearbumper" },
	Exhaust = { role = "steel", zones = { "rear" }, tag = "tail" },
	Wells = { role = "dark" },
	Under = { role = "dark" },
	Suit = { role = "driver" },
	Helmet = { role = "white" },
	Visor = { role = "dark" },
}

-- A panel's name and side: "FenderL" is the fender on +1, the driver's side (the car's left is +x).
local function sided(name: string): (string, number?)
	local base, last = string.sub(name, 1, -2), string.sub(name, -1)
	if (last == "L" or last == "R") and (WHAT[base] or base == "Rim" or base == "Cap") then
		return base, if last == "L" then 1 else -1
	end
	return name, nil
end

-- The pieces of a kind of car: plain numbers, so the tests and previews can count them.
function DerbyCars.pieces(kind: string): { Def }
	if not KIND[kind] then
		kind = "sedan"
	end
	local K = KIND[kind]
	local out: { Def } = {}
	local HL, HW = DerbyCars.HL, DerbyCars.HW
	-- Where the pieces drawn about a foot of their own stand.
	local foot = {
		Stack = Vector3.new(0, BELT + 0.05, K.hood + 1.5),
		Suit = Vector3.new(2.2, BELT - 0.3, K.doors[1][1] + 1.9),
		Helmet = Vector3.new(2.2, BELT - 0.3, K.doors[1][1] + 1.9),
		Visor = Vector3.new(2.2, BELT - 0.3, K.doors[1][1] + 1.9),
	}
	local hoodMid = (K.hood + HL - 0.55) / 2
	for _, model in { `derby{kind}`, "derbyparts" } do
		for _, row in MotorShapes[model] or {} do
			local name: string = row[1]
			local base, side = sided(name)
			local what = WHAT[base]
			local mesh = `motor:{model}:{name}:{row[2]}`
			local at, size = Vector3.new(row[3], row[4], row[5]), Vector3.new(row[6], row[7], row[8])
			if what then
				local zones = table.clone(what.zones or {})
				if what.side and side then
					table.insert(zones, if side > 0 then "left" else "right")
				end
				local hinge: Vector3? = nil
				if base == "Door1" or base == "Door2" then
					hinge = Vector3.new((side or 1) * (HW - 0.2), at.Y, K.doors[if base == "Door1" then 1 else 2][2])
				elseif base == "HoodA" then
					hinge = Vector3.new(0, BELT + 0.12, K.hood)
				elseif base == "HoodB" then
					hinge = Vector3.new(0, BELT + 0.12, hoodMid)
				elseif base == "RearBumper" then
					hinge = Vector3.new(HW - 0.6, at.Y, at.Z)
				end
				local on = if base == "Mirror" then Vector3.new((side or 1) * (HW - 0.55), BELT, K.hood - 0.6) else foot[base]
				add(out, {
					name = name,
					size = size,
					cf = CFrame.new(at + (on or Vector3.zero)),
					role = what.role,
					zones = if #zones > 0 then zones else nil,
					material = what.material,
					tag = what.tag,
					side = side,
					normal = if what.normal == "side" then Vector3.new(side or 1, 0, 0) else what.normal :: Vector3?,
					hinge = hinge,
					mesh = mesh,
				})
			elseif base == "Tyre" or base == "Rim" or base == "Cap" then
				-- (A wheel at each corner, its rim's outside to its own side.)
				for _, s in { 1, -1 } do
					if side and side ~= s then
						continue
					end
					for _, wz in { WHEEL_Z, -WHEEL_Z } do
						local front = wz > 0
						add(out, {
							name = `{if base == "Cap" then "Hubcap" else base}{if front then "F" else "R"}{if s > 0 then "L" else "R"}`,
							size = size,
							cf = CFrame.new(at + Vector3.new(s * WHEEL_X, WHEEL_D / 2, wz)),
							role = if base == "Tyre" then "rubber" elseif base == "Rim" then "steel" else "chrome",
							material = if base == "Tyre" then M.Rubber else nil,
							tag = if base == "Cap" then "hubcap" else "wheel",
							side = s,
							zones = { if front then "front" else "rear", if s > 0 then "left" else "right" },
							mesh = mesh,
						})
					end
				end
			end
		end
	end
	-- The roof's number board.
	add(out, { name = "NumberBoard", size = Vector3.new(0.3, 3.2, 5.0), cf = CFrame.new(0, K.roof + 2.35, K.mid), role = "white", zones = { "left", "right" }, tag = "board" })
	for _, s in { -1, 1 } do
		add(out, { name = "BoardPost", size = Vector3.new(0.3, 0.9, 0.3), cf = CFrame.new(0, K.roof + 0.55, K.mid + s * 1.8), role = "steel" })
	end
	return out
end

-- How far the drawn skin is in from a panel's box at a place on it (from the panel's middle): marks
-- lie on the metal, not in the air over its curves. The same curves as derby.mjs (inset, dome, end).
local CREASE = 0.62
local function inset(y: number, z: number): number
	local t = math.clamp((y - SILL) / (BELT - SILL), 0, 1)
	local low = if t < 0.36 then 0.5 * ((0.36 - t) / 0.36) ^ 1.7 else 0
	local up = if t > CREASE then 0.1 * math.min(1, (t - CREASE) / 0.03) + 0.4 * ((t - CREASE) / (1 - CREASE)) ^ 2.2 else 0
	local plan = if math.abs(z) > 9.2 then 0.35 * ((math.abs(z) - 9.2) / 4.4) ^ 2 else 0
	return low + up + plan
end
local function sunk(d: Def, p: Vector3): number
	local n = d.normal :: Vector3
	local at = d.cf.Position + p
	if math.abs(n.X) > 0.5 then
		return math.max(0, math.abs(d.cf.X) + d.size.X / 2 - (DerbyCars.HW - 0.13 - inset(at.Y, at.Z)))
	elseif math.abs(n.Z) > 0.5 then
		local over = math.clamp(math.abs(at.X) - 4.72, 0, 0.94)
		return 0.95 - math.sqrt(0.9025 - over * over) + 0.14 * math.min(1, at.X / 4.72) ^ 2 + inset(at.Y, 0)
	end
	local t = math.clamp((2.9 - math.abs(at.X)) / 0.55, 0, 1)
	local bulge = if d.tag == "hoodB" then 0.17 * (1 - t * t * (3 - 2 * t)) else 0
	return 0.1 * (at.X / 5.7) ^ 2 + bulge
end

-- ---------------------------------------------------------------------------------------------
-- Building one.

-- Whether every shape of a kind has arrived (they come in a pack after the game has started).
local readyKinds: { [string]: boolean } = {}
function DerbyCars.ready(kind: string): boolean
	if not readyKinds[kind] then
		for _, d in DerbyCars.pieces(kind) do
			if d.mesh and not (Builder.has(d.mesh) and Builder.complete(d.mesh)) then
				return false
			end
		end
		readyKinds[kind] = true
	end
	return true
end

export type Car = {
	id: string,
	kind: string,
	model: Model,
	root: BasePart,
	parts: { BasePart },
	turns: { CFrame }, -- how each part's shape is turned in its own box
	at: { [BasePart]: number }, -- which piece a part is
	rough: boolean, -- made of plain blocks: its shapes hadn't come yet
	defs: { Def },
	welds: { Weld },
	base: { CFrame },
	byTag: { [string]: { number } },
	paint: Color3,
	overlays: Folder,
	fine: boolean, -- its scratches and creases are drawn
	drawn: { [string]: boolean }, -- which damage pieces are in (so each is made once)
	fx: { [string]: Instance },
	state: { health: number, front: number, rear: number, left: number, right: number },
	seed: number,
	spin: number,
	smears: { { any } },
	lostWheel: string?,
}

local function rngFor(seed: number): () -> number
	local s = seed % 2147483647
	if s <= 0 then
		s += 2147483646
	end
	return function(): number
		s = (s * 16807) % 2147483647
		return s / 2147483647
	end
end

local function hashOf(text: string): number
	local h = 5381
	for i = 1, #text do
		h = (h * 33 + string.byte(text, i)) % 2147483647
	end
	return h
end

local function colourOf(role: string, paint: Color3, driver: Color3): Color3
	if role == "paint" then
		return paint
	elseif role == "trim" then
		return paint:Lerp(DARK, 0.25)
	elseif role == "primer" then
		return PRIMER
	elseif role == "dark" then
		return DARK
	elseif role == "inside" then
		return INSIDE
	elseif role == "steel" then
		return STEEL
	elseif role == "chrome" then
		return CHROME
	elseif role == "rubber" then
		return RUBBER
	elseif role == "lamp" then
		return LAMP
	elseif role == "tail" then
		return TAIL
	elseif role == "cage" then
		return CAGE
	elseif role == "driver" then
		return driver
	end
	return Color3.new(1, 1, 1)
end

local function numberGui(board: BasePart, face: Enum.NormalId, n: number, ink: Color3, canvas: Vector2)
	local gui = Instance.new("SurfaceGui")
	gui.Name = "Number"
	gui.Face = face
	gui.CanvasSize = canvas
	gui.LightInfluence = 0.4
	gui.Parent = board
	local t = Instance.new("TextLabel")
	t.Name = "Text"
	t.BackgroundTransparency = 1
	t.Size = UDim2.fromScale(0.86, 0.8)
	t.Position = UDim2.fromScale(0.07, 0.1)
	t.Font = Enum.Font.LuckiestGuy
	t.TextScaled = true
	t.Text = tostring(n)
	t.TextColor3 = ink
	t.TextStrokeTransparency = 0
	t.TextStrokeColor3 = Color3.new(1, 1, 1)
	pcall(SignText.mark, t, "LuckiestGuy")
	t.Parent = gui
end

-- The face of a part (its shape turned by `turn` in its box) that looks along v.
local function faceTo(turn: CFrame, v: Vector3): Enum.NormalId
	local l = turn:VectorToObjectSpace(v)
	if math.abs(l.X) > 0.7 then
		return if l.X > 0 then Enum.NormalId.Right else Enum.NormalId.Left
	elseif math.abs(l.Y) > 0.7 then
		return if l.Y > 0 then Enum.NormalId.Top else Enum.NormalId.Bottom
	end
	return if l.Z > 0 then Enum.NormalId.Back else Enum.NormalId.Front
end

-- A derby car's model: { id, kind, color (hex), number }. At cf (its ground point under the
-- middle, nose along the look).
function DerbyCars.build(spec: { id: string, kind: string, color: string, number: number, driver: string? }, cf: CFrame?, parent: Instance?): Car
	local kind = if KIND[spec.kind] then spec.kind else "sedan"
	local paint = Color3.fromHex(spec.color)
	local driverCol = Color3.fromHex(spec.driver or "#263238")
	local model = Instance.new("Model")
	model.Name = `DerbyCar_{spec.id}`
	local root = Instance.new("Part")
	root.Name = "Root"
	root.Size = Vector3.new(1, 1, 1)
	root.Transparency = 1
	root.Anchored = true
	root.CanCollide, root.CanQuery, root.CanTouch, root.CastShadow = false, false, false, false
	root.CFrame = cf or CFrame.new()
	root.Parent = model
	model.PrimaryPart = root
	local defs = DerbyCars.pieces(kind)
	local parts, welds, base = {}, {}, {}
	local byTag: { [string]: { number } } = {}
	-- Ink for the numbers: black on a light car, white-edged black on the roof board always.
	local light = (paint.R * 0.3 + paint.G * 0.59 + paint.B * 0.11) > 0.62
	local rough = not DerbyCars.ready(kind)
	local turns: { CFrame }, at: { [BasePart]: number } = {}, {}
	for i, d in defs do
		local p: BasePart
		local turn = CFrame.identity
		if d.mesh and not rough then
			p, turn = AnimalMeshes.part({ n = d.name, mesh = d.mesh, w = d.size.X, h = d.size.Y, d = d.size.Z, c = "ffffff" })
		else
			p = Instance.new("Part")
			if d.tag == "wheel" or d.tag == "hubcap" then
				(p :: Part).Shape = Enum.PartType.Cylinder
			end
			p.Size = d.size
			-- (Open work and what's inside wait for their shapes.)
			if d.role == "cage" or d.name == "Net" or d.name == "ScreenBars" or d.name == "Wells" or d.name == "Under" then
				p.Transparency = 1
			end
		end
		turns[i], at[p] = turn, i
		p.Name = d.name
		p.Color = colourOf(d.role, paint, driverCol)
		p.Material = d.material or (if d.role == "steel" or d.role == "chrome" then M.Metal else M.SmoothPlastic)
		if d.role == "paint" then
			p.Reflectance = 0.04
		end
		p.Anchored = false
		p.Massless = true
		p.CanCollide, p.CanQuery, p.CanTouch = false, false, false
		p.CastShadow = d.role == "paint" or d.role == "rubber"
		p.CFrame = root.CFrame * d.cf * turn
		local w = Instance.new("Weld")
		w.Part0 = root
		w.Part1 = p
		w.C0 = d.cf * turn
		w.Parent = p
		p.Parent = model
		parts[i], welds[i], base[i] = p, w, d.cf
		if d.tag then
			byTag[d.tag] = byTag[d.tag] or {}
			table.insert(byTag[d.tag], i)
		end
		if d.name == "NumberBoard" then
			numberGui(p, Enum.NormalId.Left, spec.number, DARK, Vector2.new(160, 100))
			numberGui(p, Enum.NormalId.Right, spec.number, DARK, Vector2.new(160, 100))
		elseif d.tag == "door" then
			-- The number on each front door, in a white roundel.
			local face = faceTo(turn, Vector3.new(d.side or 1, 0, 0))
			local gui = Instance.new("SurfaceGui")
			gui.Name = "Number"
			gui.Face = face
			gui.CanvasSize = Vector2.new(200, 100)
			gui.LightInfluence = 0.4
			gui.Parent = p
			local t = Instance.new("TextLabel")
			t.Name = "Text"
			t.AnchorPoint = Vector2.new(0.5, 0.5)
			t.Position = UDim2.fromScale(0.5, 0.5)
			t.Size = UDim2.fromOffset(84, 84)
			t.BackgroundColor3 = if light then DARK else Color3.new(1, 1, 1)
			t.Font = Enum.Font.LuckiestGuy
			t.TextScaled = true
			t.Text = tostring(spec.number)
			t.TextColor3 = if light then Color3.new(1, 1, 1) else DARK
			local c = Instance.new("UICorner")
			c.CornerRadius = UDim.new(0.5, 0)
			c.Parent = t
			local pad = Instance.new("UIPadding")
			pad.PaddingTop, pad.PaddingBottom = UDim.new(0.16, 0), UDim.new(0.16, 0)
			pad.PaddingLeft, pad.PaddingRight = UDim.new(0.14, 0), UDim.new(0.14, 0)
			pad.Parent = t
			pcall(SignText.mark, t, "LuckiestGuy")
			t.Parent = gui
		end
	end
	local overlays = Instance.new("Folder")
	overlays.Name = "Damage"
	overlays.Parent = model
	model.Parent = parent
	local car: Car = {
		id = spec.id,
		kind = kind,
		model = model,
		root = root,
		parts = parts,
		turns = turns,
		at = at,
		rough = rough,
		defs = defs,
		welds = welds,
		base = base,
		byTag = byTag,
		paint = paint,
		overlays = overlays,
		fine = false,
		drawn = {},
		fx = {},
		state = { health = 100, front = 0, rear = 0, left = 0, right = 0, dents = {} },
		seed = hashOf(spec.id),
		spin = 0,
		smears = {},
		lostWheel = nil,
	}
	return car
end

-- ---------------------------------------------------------------------------------------------
-- Damage.

local function zoneHurt(car: Car, d: Def): number
	local s = car.state :: any
	local v = 0
	for _, z in d.zones or {} do
		v = math.max(v, s[z] or 0)
	end
	return v
end

-- A piece's footprint seen from above (in the car's frame): x0, x1, z0, z1.
local function footprint(d: Def): (number, number, number, number)
	local p, h = d.cf.Position, d.size / 2
	local r, u, b = d.cf.RightVector, d.cf.UpVector, -d.cf.LookVector
	local ex = math.abs(r.X) * h.X + math.abs(u.X) * h.Y + math.abs(b.X) * h.Z
	local ez = math.abs(r.Z) * h.X + math.abs(u.Z) * h.Y + math.abs(b.Z) * h.Z
	return p.X - ex, p.X + ex, p.Z - ez, p.Z + ez
end

-- How hurt a piece is where it is: from the dents near it (the hits land where they land), with a
-- little of its side's overall damage. Also where along the piece the dents are (-1..1).
local function localHurt(car: Car, d: Def): (number, number)
	local dents = (car.state :: any).dents
	if not dents or #dents == 0 then
		return zoneHurt(car, d), 0
	end
	local x0, x1, z0, z1 = footprint(d)
	local hurt, lean = Rules.dentAt(dents, x0, x1, z0, z1)
	-- (Hits land at bumper height: the roof and what's on it only feel the big ones, the hood and
	-- trunk tops less than the sides.)
	if d.cf.Position.Y > BELT + 1 then
		hurt *= 0.35
	elseif d.normal and math.abs((d.normal :: Vector3).Y) > 0.5 then
		hurt *= 0.6
	end
	return math.max(hurt, zoneHurt(car, d) * 0.08), lean
end

-- Turns a dent point from the server's box onto this car's outline.
local function onOutline(x: number, z: number): (number, number)
	local k = math.max(math.abs(x) / DerbyCars.HW, math.abs(z) / DerbyCars.HL, 1e-6)
	return x / k, z / k
end

-- A small piece stuck on a panel (a scratch, a chip, a crease, mud, a smear), welded to it so it
-- moves with the panel.
local function stick(car: Car, on: BasePart, size: Vector3, rel: CFrame, colour: Color3, tr: number?, material: Enum.Material?, ball: boolean?)
	local i = car.at[on]
	local d = i and car.defs[i]
	if d and d.normal and not car.rough then
		-- (Never over a wheel opening: up onto the metal round it.)
		if d.tag == "fender" or d.tag == "quarter" then
			local at = d.cf.Position + rel.Position
			local off = math.abs(math.abs(at.Z) - WHEEL_Z)
			if off < ARCH then
				local edge = WHEEL_D / 2 + math.sqrt(ARCH * ARCH - off * off) + size.Y / 2
				rel += Vector3.new(0, math.max(0, math.min(edge, BELT - 0.3) - at.Y), 0)
			end
		end
		rel -= (d.normal :: Vector3) * sunk(d, rel.Position)
	end
	if i then
		rel = car.turns[i]:Inverse() * rel
	end
	local p = Instance.new("Part")
	p.Name = "Mark"
	if ball then
		p.Shape = Enum.PartType.Cylinder
	end
	p.Size = size
	p.Color = colour
	p.Material = material or M.SmoothPlastic
	p.Transparency = tr or 0
	p.Anchored = false
	p.Massless = true
	p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = false, false, false, false
	p.CFrame = on.CFrame * rel
	local w = Instance.new("Weld")
	w.Part0 = on
	w.Part1 = p
	w.C0 = rel
	w.Parent = p
	p.Parent = car.overlays
	return p
end

-- The outside face of a side panel or hood: where marks go (rel to the panel), and its extent.
local function faceOf(d: Def): (CFrame, number, number)
	local n = d.normal or Vector3.xAxis
	if math.abs(n.Y) > 0.5 then
		-- On top (hood, roof, trunk): marks lie flat on it.
		return CFrame.new(0, d.size.Y / 2 + 0.03, 0), d.size.X, d.size.Z
	elseif math.abs(n.Z) > 0.5 then
		return CFrame.new(0, 0, n.Z * (d.size.Z / 2 + 0.03)) * CFrame.Angles(0, math.pi / 2, 0), d.size.X, d.size.Y
	end
	return CFrame.new(n.X * (d.size.X / 2 + 0.03), 0, 0), d.size.Z, d.size.Y
end

-- Scratches, chips and creases on a panel, as hurt as `hurt` (0..1) says; made once a step.
local function markPanel(car: Car, i: number, hurt: number, stage: number)
	local d = car.defs[i]
	local p = car.parts[i]
	if not d.normal or d.role ~= "paint" then
		return
	end
	local key = `{i}:{stage}`
	if car.drawn[key] then
		return
	end
	car.drawn[key] = true
	local rnd = rngFor(car.seed + i * 97 + stage * 13)
	local face, a, b = faceOf(d)
	local top = math.abs((d.normal :: Vector3).Y) > 0.5
	-- Near the dents when there are some (the scrapes are where the hits were), else anywhere.
	local focus: { number }? = nil
	local dents = (car.state :: any).dents
	if dents and #dents > 0 then
		local x0, x1, z0, z1 = footprint(d)
		local best, bestF = nil, 0
		for _, dn in dents do
			local ex = math.max(x0 - dn[1], 0, dn[1] - x1)
			local ez = math.max(z0 - dn[2], 0, dn[2] - z1)
			local f = dn[3] * (1 - math.sqrt(ex * ex + ez * ez) / Rules.DENT_REACH)
			if f > bestF then
				best, bestF = dn, f
			end
		end
		if best then
			local lp = d.cf:PointToObjectSpace(Vector3.new(best[1], SILL + 1.3, best[2]))
			local n = d.normal :: Vector3
			if top then
				focus = { lp.X / a + 0.5, lp.Z / b + 0.5 }
			elseif math.abs(n.X) > 0.5 then
				focus = { lp.Z / a + 0.5, lp.Y / b + 0.5 }
			else
				focus = { lp.X / a + 0.5, lp.Y / b + 0.5 }
			end
		end
	end
	local function at(fa: number, fb: number, turn: number): CFrame
		if focus then
			local f = focus :: { number }
			fa = math.clamp(f[1] + (fa - 0.5) * math.min(1, 3.2 / a), 0.05, 0.95)
			fb = math.clamp(f[2] + (fb - 0.5) * math.min(1, 2.4 / b), 0.05, 0.95)
		end
		if top then
			return face * CFrame.new((fa - 0.5) * a * 0.85, 0, (fb - 0.5) * b * 0.85) * CFrame.Angles(0, turn, 0)
		end
		return face * CFrame.new(0, (fb - 0.5) * b * 0.8, (fa - 0.5) * a * 0.85) * CFrame.Angles(turn, 0, 0)
	end
	local function sz(len: number, w: number): Vector3
		if top then
			return Vector3.new(w, 0.04, len)
		end
		return Vector3.new(0.04, w, len)
	end
	if stage == 1 then
		-- Scratches to bare metal, a few chips.
		local n = 1 + math.floor(hurt * 3 + rnd())
		for _ = 1, n do
			stick(car, p, sz(1.2 + rnd() * 2.6, 0.1 + rnd() * 0.06), at(rnd(), rnd(), (rnd() - 0.5) * 0.6), BARE, 0.05)
		end
		for _ = 1, math.floor(hurt * 2) do
			stick(car, p, sz(0.35 + rnd() * 0.3, 0.22 + rnd() * 0.15), at(rnd(), rnd(), rnd() * 3), PRIMER, 0)
		end
	elseif stage == 2 then
		-- Creases: darker folds where the panel's pushed in, and rust-dark chips.
		local n = 1 + math.floor(hurt * 1.5)
		for _ = 1, n do
			stick(car, p, sz(1.8 + rnd() * 1.8, 0.14 + rnd() * 0.08), at(0.2 + rnd() * 0.6, 0.25 + rnd() * 0.5, (rnd() - 0.5) * 1.2), car.paint:Lerp(DARK, 0.5), 0.2)
			stick(car, p, sz(1.0 + rnd() * 1.2, 0.1), at(0.2 + rnd() * 0.6, 0.25 + rnd() * 0.5, (rnd() - 0.5) * 1.2), car.paint:Lerp(Color3.new(1, 1, 1), 0.45), 0.2)
		end
	elseif stage == 4 then
		-- Soot: dark smudges.
		for _ = 1, 2 do
			stick(car, p, sz(2 + rnd() * 2.4, 1.2 + rnd() * 1.2), at(rnd(), rnd(), rnd() * 3), DARK, 0.45)
		end
	end
end

-- Mud splashed up the sides (once the car's in the action).
local function mud(car: Car)
	if car.drawn.mud then
		return
	end
	car.drawn.mud = true
	local rnd = rngFor(car.seed + 5)
	for i, d in car.defs do
		if d.normal and math.abs(d.normal.X) > 0.5 and (d.tag == "door" or d.tag == "door2") then
			local face = faceOf(d)
			for _ = 1, 2 do
				local len = 1 + rnd() * 2.2
				stick(car, car.parts[i], Vector3.new(0.04, 0.4 + rnd() * 0.6, len), face * CFrame.new(0, -d.size.Y / 2 + 0.4 + rnd() * 0.4, (rnd() - 0.5) * d.size.Z * 0.8), MUD, 0.15, M.Mud)
			end
		end
	end
end

-- A part that's fallen off: a copy lying on the mud beside the car (DerbyCars.clear takes them).
local debris: Folder? = nil
local function debrisFolder(): Folder
	if not debris or not debris.Parent then
		local f = Instance.new("Folder")
		f.Name = "DerbyDebris"
		f.Parent = workspace
		debris = f
	end
	return debris :: Folder
end

local function drop(car: Car, i: number, spread: number)
	local src = car.parts[i]
	local rnd = rngFor(car.seed + i * 31)
	local p = src:Clone()
	for _, c in p:GetChildren() do
		c:Destroy()
	end
	p.Anchored = true
	local at = src.CFrame.Position
	local ang = rnd() * math.pi * 2
	local x, z = at.X + math.cos(ang) * spread, at.Z + math.sin(ang) * spread
	-- Lying flat on the mud.
	local d = car.defs[i]
	local round = d.tag == "wheel" or d.tag == "hubcap"
	local lie = if round then d.size.X / 2 else math.min(d.size.X, d.size.Y, d.size.Z) / 2
	p.CFrame = CFrame.new(x, Derby.TOP + 0.24 + lie, z) * CFrame.Angles(0, rnd() * 6.28, 0) * (if round then CFrame.Angles(0, 0, math.pi / 2) else CFrame.identity) * car.turns[i]
	p.Parent = debrisFolder()
	src.Transparency = 1
	for _, c in src:GetChildren() do
		if c:IsA("SurfaceGui") then
			c.Enabled = false
		end
	end
end

local function emitter(car: Car, key: string, at: Vector3, colour: Color3, texture: string, rate: number, size: number, rise: number, life: number)
	if car.fx[key] or DerbyCars.previewing then
		return
	end
	local a = Instance.new("Attachment")
	a.Name = key
	a.Position = at
	a.Parent = car.root
	local e = Instance.new("ParticleEmitter")
	e.Texture = texture
	e.Color = ColorSequence.new(colour)
	e.Rate = rate
	e.Lifetime = NumberRange.new(life * 0.7, life)
	e.Speed = NumberRange.new(rise * 0.6, rise)
	e.SpreadAngle = Vector2.new(14, 14)
	e.EmissionDirection = Enum.NormalId.Top
	e.LightInfluence = if texture:find("fire") then 0 else 0.6
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, size * 0.5), NumberSequenceKeypoint.new(1, size * 1.6) })
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 1) })
	e.Acceleration = Vector3.new(0, 1.5, 0)
	e.Parent = a
	car.fx[key] = a
end

-- The paint panel nearest a point on the car's outline (in the car's frame), and where on its
-- outside face that point is: a CFrame on the face (x out of the panel) for marks to sit at.
-- (Which way is out of a side or end face, along the face's own x.)
local function outward(d: Def): number
	local n = d.normal :: Vector3
	return if math.abs(n.X) > 0.5 then math.sign(n.X) else -math.sign(n.Z)
end
local HIT_Y = SILL + 1.3 -- how high the hits land (bumper and door bottoms)
local function panelAt(car: Car, x: number, z: number): (number?, CFrame?, boolean?, { number }?)
	local best, bestD = nil, 1.6
	for i, d in car.defs do
		if d.normal and d.role == "paint" and d.cf.Position.Y < BELT + 1 and car.parts[i].Transparency < 1 then
			local x0, x1, z0, z1 = footprint(d)
			local dist = math.sqrt(math.max(x0 - x, 0, x - x1) ^ 2 + math.max(z0 - z, 0, z - z1) ^ 2)
			-- (Side panels beat the hood for a hit at bumper height.)
			if math.abs((d.normal :: Vector3).Y) > 0.5 then
				dist += 0.8
			end
			if dist < bestD then
				best, bestD = i, dist
			end
		end
	end
	if not best then
		return nil
	end
	local d = car.defs[best]
	local face, a, b = faceOf(d)
	local p = d.cf:PointToObjectSpace(Vector3.new(x, HIT_Y, z))
	local top = math.abs((d.normal :: Vector3).Y) > 0.5
	if top then
		local cx, cz = math.clamp(p.X, -a / 2 + 0.5, a / 2 - 0.5), math.clamp(p.Z, -b / 2 + 0.5, b / 2 - 0.5)
		-- (room: how far the marks may run each way and still be on the panel: du lo, hi, dv lo, hi)
		return best, face * CFrame.new(cx, 0, cz), true, { -b / 2 - cz + 0.15, b / 2 - cz - 0.15, -a / 2 - cx + 0.15, a / 2 - cx - 0.15 }
	end
	local along = if math.abs((d.normal :: Vector3).X) > 0.5 then p.Z else p.X
	local cy, cu = math.clamp(p.Y, -b / 2 + 0.45, b / 2 - 0.45), math.clamp(along, -a / 2 + 0.45, a / 2 - 0.45)
	return best, face * CFrame.new(0, cy, cu), false, { -a / 2 - cu + 0.15, a / 2 - cu - 0.15, -b / 2 - cy + 0.15, b / 2 - cy - 0.15 }
end

-- Each dent drawn where its hit landed: a pushed-in hollow (dark below, a bright crease above),
-- folds running out of it, paint scraped to bare metal round it, and a split in the worst ones.
-- Drawn again, bigger, as a dent deepens.
local function dentMarks(car: Car)
	local c = car :: any
	c.dentParts = c.dentParts or {}
	for k, dent in (car.state :: any).dents or {} do
		local amt = dent[3]
		local bucket = math.floor(amt * 4)
		local key = `dent{k}`
		if car.drawn[key] == bucket then
			continue
		end
		car.drawn[key] = bucket
		for _, old in c.dentParts[k] or {} do
			old:Destroy()
		end
		local made = {}
		c.dentParts[k] = made
		local i, at, top, room = panelAt(car, dent[1], dent[2])
		if not i or not at or not room then
			continue
		end
		local rm = room :: { number }
		local on = car.parts[i]
		local rnd = rngFor(car.seed + k * 211 + bucket)
		local r = math.min(0.6 + amt * 1.5, (rm[2] - rm[1]) * 0.45, (rm[4] - rm[3]) * 0.6)
		local function flat(w: number, len: number): Vector3
			return if top then Vector3.new(w, 0.04, len) else Vector3.new(0.04, w, len)
		end
		local function spot(du: number, dv: number, turn: number, lift: number?): CFrame
			-- du along the face's long way, dv across it (up the side); lift off the face. Kept on
			-- the panel.
			local l = lift or 0
			du, dv = math.clamp(du, rm[1], rm[2]), math.clamp(dv, rm[3], rm[4])
			if top then
				return at * CFrame.new(dv, l, du) * CFrame.Angles(0, turn, 0)
			end
			return at * CFrame.new(l * outward(car.defs[i]), dv, du) * CFrame.Angles(turn, 0, 0)
		end
		-- The hollow: crumpled metal, small plates of the panel's paint each tipped a different way
		-- (so the light catches them unevenly), darker toward the middle where it's pushed in most.
		local function plate(w: number, h: number, du: number, dv: number, ta: number, tb: number, colour: Color3)
			local rel = spot(du, dv, 0, -0.05)
			local size = if top then Vector3.new(h, 0.12, w) else Vector3.new(0.12, h, w)
			rel = rel * (if top then CFrame.Angles(ta, 0, tb) else CFrame.Angles(0, ta, tb))
			table.insert(made, stick(car, on, size, rel, colour, 0))
		end
		local ring = 4 + math.floor(amt * 3)
		for f = 1, ring do
			local ang = (f / ring) * math.pi * 2 + (rnd() - 0.5) * 0.5
			local dist = r * (0.45 + rnd() * 0.2)
			local tip = math.rad(6 + amt * 10)
			-- (Each plate leans in toward the middle.)
			local o = if top then 1 else outward(car.defs[i])
			local ta, tb = math.cos(ang) * tip * o, -math.sin(ang) * tip * o
			if top then
				ta, tb = -math.cos(ang) * tip, math.sin(ang) * tip
			end
			local shade = if math.sin(ang) > 0.2 then car.paint:Lerp(Color3.new(1, 1, 1), 0.1 + rnd() * 0.08) else car.paint:Lerp(DARK, 0.12 + rnd() * 0.14)
			plate(r * (0.6 + rnd() * 0.25), r * (0.45 + rnd() * 0.2), math.cos(ang) * dist, math.sin(ang) * dist * 0.75, ta, tb, shade)
		end
		plate(r * 0.7, r * 0.5, 0, -r * 0.05, (rnd() - 0.5) * 0.2, (rnd() - 0.5) * 0.2, car.paint:Lerp(DARK, 0.38))
		table.insert(made, stick(car, on, flat(0.1, r * 1.3), spot(0, r * 0.55, 0, 0.07), car.paint:Lerp(Color3.new(1, 1, 1), 0.45), 0.25))
		-- Folds running out of the hollow.
		for f = 1, 3 + math.floor(amt * 3) do
			local ang = (f / (3 + math.floor(amt * 3))) * math.pi * 2 + (rnd() - 0.5) * 0.6
			local len = r * (0.3 + rnd() * 0.3)
			local du, dv = math.cos(ang) * (r * 0.75 + len / 2), math.sin(ang) * (r * 0.75 + len / 2) * 0.75
			table.insert(made, stick(car, on, flat(0.07, len), spot(du, dv, if top then ang else -ang, 0.08), car.paint:Lerp(DARK, 0.45), 0.35))
		end
		-- Paint scraped off, the way the other car slid.
		for _ = 1, 2 + math.floor(amt * 4) do
			table.insert(made, stick(car, on, flat(0.07 + rnd() * 0.05, 0.6 + rnd() * r * 1.1), spot((rnd() - 0.5) * r * 2, (rnd() - 0.5) * r * 1.1, (rnd() - 0.5) * 0.3, 0.09), BARE, 0.05))
		end
		for _ = 1, 1 + math.floor(amt * 3) do
			table.insert(made, stick(car, on, flat(0.18 + rnd() * 0.15, 0.22 + rnd() * 0.25), spot((rnd() - 0.5) * r * 2, (rnd() - 0.5) * r * 1.2, rnd() * 3, 0.1), PRIMER, 0))
		end
		-- A split in the metal on the deepest.
		if amt >= 0.6 then
			table.insert(made, stick(car, on, flat(0.12, r * 0.8), spot(0, -r * 0.1, (rnd() - 0.5) * 0.5, 0.11), hexc("#15171a"), 0))
		end
	end
end

-- Turns a part about a point (in the car's frame) by `rot`, from its base place.
local function turned(base: CFrame, hinge: Vector3, rot: CFrame): CFrame
	return CFrame.new(hinge) * rot * CFrame.new(-hinge) * base
end

-- Puts the car's looks to its state: { health, front, rear, left, right }. Safe to call again
-- with the same state (nothing moves twice: every weld is worked out from its base place).
function DerbyCars.apply(car: Car, state: { health: number, front: number, rear: number, left: number, right: number, dents: { { number } }? })
	local dents = {}
	for _, d in state.dents or {} do
		local x, z = onOutline(d[1], d[2])
		table.insert(dents, { x, z, d[3] })
	end
	state.dents = dents
	car.state = state
	local stage = Rules.stage(state.health)
	local K = KIND[car.kind]
	local rnd = rngFor(car.seed)
	-- The side that's hurt most (+1 the driver's side), and how folded the front is.
	local worse = if state.left >= state.right then 1 else -1
	local fold = if stage >= 3 then math.clamp(state.front * 1.25, 0.25, 1) else 0
	local fall = if stage >= 5 then 1 else 0
	-- The body sits low on its hurt corner from step 3: a little roll and pitch.
	local sag = CFrame.new()
	if stage >= 3 then
		local pitch = math.rad(1.6) * (state.front - state.rear)
		local roll = math.rad(2.4) * worse * (if stage >= 5 then 1.6 else 1)
		sag = CFrame.new(0, -0.25, 0) * CFrame.Angles(-pitch, 0, roll)
	end
	local moved: { [string]: CFrame } = {} -- how each door's been pushed, for what's fixed to it
	for i, d in car.defs do
		local cf = car.base[i]
		local tag = d.tag
		local hurt, lean = localHurt(car, d)
		local isWheel = tag == "wheel" or tag == "hubcap"
		-- Dents: a panel's pushed in where it was hit, deepest at that end, so one hit on the back
		-- door leaves the front door straight.
		if d.normal and hurt > 0.06 then
			local n = d.normal :: Vector3
			local depth = math.min(0.5, 0.55 * hurt)
			local x0, x1, z0, z1 = footprint(d)
			local half = math.max(0.5, math.max(x1 - x0, z1 - z0) / 2)
			local tilt = depth * 0.5 * lean / half
			local tw = (rnd() - 0.5) * math.rad(4) * hurt
			local rot
			if math.abs(n.X) > 0.5 then
				rot = CFrame.Angles(tw, -n.X * tilt, 0)
			elseif math.abs(n.Z) > 0.5 then
				rot = CFrame.Angles(tw, n.Z * tilt, 0)
			else
				rot = CFrame.Angles(0, 0, -tilt) * CFrame.Angles(tw, 0, 0)
			end
			cf = cf * CFrame.new(-n * depth * 0.5) * rot
		end
		-- The front folding back.
		if fold > 0 then
			local back = 2.2 * fold
			if tag == "nose" or tag == "headlight" or tag == "pushbar" or tag == "stack" then
				cf = CFrame.new(0, 0, -back) * cf
			elseif tag == "fender" then
				cf = CFrame.new(0, 0.1 * fold, -back / 2) * cf * CFrame.Angles(0, (d.side or 1) * math.rad(5) * fold, 0)
			elseif tag == "hoodA" then
				cf = turned(cf, d.hinge :: Vector3, CFrame.Angles(-math.rad(14) * fold, 0, 0))
			elseif tag == "hoodB" then
				local h = (d.hinge :: Vector3) + Vector3.new(0, math.sin(math.rad(14) * fold) * 3.6, -back * 0.4)
				cf = CFrame.new(0, 0, -back * 0.4) * CFrame.new(0, math.sin(math.rad(14) * fold) * 3.6, 0) * turned(car.base[i], d.hinge :: Vector3, CFrame.Angles(math.rad(16) * fold, 0, 0))
				_ = h
			end
		end
		-- (The core under the skin folds with the front: shorter at its nose end.)
		if tag == "core" then
			local full = d.size.Z
			car.parts[i].Size = AnimalMeshes.along(car.turns[i], Vector3.new(d.size.X, d.size.Y, full - 2.2 * fold))
			cf = cf * CFrame.new(0, 0, -1.1 * fold)
		end
		-- The push bar bends with the front's damage (from step 2).
		if tag == "pushbar" and stage >= 2 then
			cf = cf * CFrame.new(0, 0, -0.5 * state.front) * CFrame.Angles(0, math.rad(11) * state.front * worse, math.rad(4) * state.front)
		end
		-- The front door on the worse side springs open (step 3).
		if tag == "door" and stage >= 3 and (d.side or 1) == worse and hurt > 0.3 then
			cf = turned(cf, d.hinge :: Vector3, CFrame.Angles(0, (d.side or 1) * math.rad(24), 0))
		end
		-- (A door's handle goes with it.)
		if tag == "door" or tag == "door2" then
			moved[string.sub(d.name, 5)] = cf * car.base[i]:Inverse()
		elseif string.sub(d.name, 1, 6) == "Handle" then
			cf = (moved[string.sub(d.name, 7)] or CFrame.identity) * cf
		end
		-- Wrecked: the hood pops up, the rear bumper hangs.
		if fall > 0 then
			if tag == "hoodB" then
				cf = turned(car.base[i], d.hinge :: Vector3, CFrame.Angles(math.rad(-38), 0, 0)) * CFrame.new(0, 0.4, -1.6)
			elseif tag == "hoodA" then
				cf = turned(car.base[i], d.hinge :: Vector3, CFrame.Angles(math.rad(-22), 0, 0))
			elseif tag == "rearbumper" then
				cf = turned(car.base[i], d.hinge :: Vector3, CFrame.Angles(0, 0, math.rad(-20)))
			end
		end
		-- A front wheel leans out on the worse side (step 3).
		if isWheel and stage >= 3 and d.side == worse and string.sub(d.name, -2, -2) == "F" then
			local p = cf.Position
			cf = CFrame.new(p) * CFrame.Angles(0, 0, worse * math.rad(13)) * (cf - p)
		end
		-- (Wheels keep their own spin: DerbyCars.step turns them.)
		if not isWheel then
			cf = sag * cf
		end
		car.base[i] = car.base[i] -- (the base never changes)
		car.welds[i].C0 = cf * car.turns[i]
		car.defs[i] = d
		-- The bent pose, kept for the wheels' spin.
		;(car :: any).pose = (car :: any).pose or {}
		;(car :: any).pose[i] = cf
	end
	-- Steps 2 and 5: a headlight smashed, a mirror and a hubcap off, then a wheel off.
	if stage >= 2 and not car.drawn.smash then
		car.drawn.smash = true
		for _, i in car.byTag.headlight or {} do
			if car.defs[i].side == worse or state.front > 0.55 then
				local p = car.parts[i]
				p.Material = M.Slate
				p.Color = hexc("#3a3f44")
			end
		end
		for _, i in car.byTag.mirror or {} do
			if car.defs[i].side == worse then
				drop(car, i, 4)
			end
		end
		for _, i in car.byTag.hubcap or {} do
			if car.defs[i].side == worse and string.sub(car.defs[i].name, -2, -2) == "R" then
				drop(car, i, 6)
			end
		end
	end
	if stage >= 5 and not car.drawn.wheel then
		car.drawn.wheel = true
		local want = `F{if worse > 0 then "L" else "R"}`
		car.lostWheel = want
		for i, d in car.defs do
			if d.name == `Tyre{want}` or d.name == `Rim{want}` or d.name == `Hubcap{want}` then
				if d.name == `Tyre{want}` then
					drop(car, i, 9)
				else
					car.parts[i].Transparency = 1
				end
			end
		end
	end
	-- Soot over the paint when it's burning.
	if stage >= 4 and not car.drawn.soot then
		car.drawn.soot = true
		for i, d in car.defs do
			if d.role == "paint" then
				car.parts[i].Color = car.paint:Lerp(DARK, 0.38)
			end
		end
	end
	-- Smoke, steam and flames (drawn near the camera only: DerbyCars.step sets fine).
	if car.fine then
		local nose = Vector3.new(0, BELT + 0.4, DerbyCars.HL - 2.5)
		if stage == 3 then
			emitter(car, "Steam", nose, hexc("#f4f6f8"), "rbxasset://textures/particles/smoke_main.dds", 7, 2.2, 5, 1.4)
		elseif stage >= 4 then
			if car.fx.Steam then
				car.fx.Steam:Destroy()
				car.fx.Steam = nil
			end
			emitter(car, "Smoke", nose, hexc("#2b2b2b"), "rbxasset://textures/particles/smoke_main.dds", if stage >= 5 then 14 else 9, 3.2, 7, 2.4)
			if stage == 4 then
				emitter(car, "Flame", nose + Vector3.new(0.6, 0, 0.8), hexc("#ff8a1e"), "rbxasset://textures/particles/fire_main.dds", 12, 1.1, 3, 0.6)
			elseif car.fx.Flame then
				car.fx.Flame:Destroy()
				car.fx.Flame = nil
			end
		end
		-- The dents themselves, right where each hit landed.
		dentMarks(car)
		-- The marks on each panel, step by step.
		if stage >= 1 then
			mud(car)
		end
		for i, d in car.defs do
			if d.normal then
				local hurt = localHurt(car, d)
				if hurt > 0.08 then
					markPanel(car, i, hurt, 1)
				end
				if hurt > 0.3 then
					markPanel(car, i, hurt, 2)
				end
				if stage >= 4 and d.role == "paint" then
					markPanel(car, i, 1, 4)
				end
			end
		end
	end
	_ = K
end

-- The other car's paint smeared where a hit landed: zone, colour (hex).
function DerbyCars.smear(car: Car, zone: string, colour: string, x: number?, z: number?)
	if not car.fine or #car.smears > 10 then
		return
	end
	-- Where the hit landed, when that's known: the other car's paint right there.
	if x and z then
		local ox, oz = onOutline(x, z)
		local i, at, top = panelAt(car, ox, oz)
		if i and at then
			local rnd = rngFor(car.seed + #car.smears * 71 + 5)
			for _ = 1, 3 do
				local len = 1.2 + rnd() * 1.6
				local off = CFrame.new(0, (rnd() - 0.5) * 0.7, (rnd() - 0.5) * 1.2)
				local rel = if top then at * CFrame.new((rnd() - 0.5) * 0.7, 0.12, (rnd() - 0.5) * 1.2) * CFrame.Angles(0, (rnd() - 0.5) * 0.4, 0) else at * off * CFrame.new(0.12 * outward(car.defs[i]), 0, 0) * CFrame.Angles((rnd() - 0.5) * 0.4, 0, 0)
				local size = if top then Vector3.new(0.12 + rnd() * 0.14, 0.04, len) else Vector3.new(0.04, 0.12 + rnd() * 0.14, len)
				stick(car, car.parts[i], size, rel, Color3.fromHex(colour), 0.2)
			end
			table.insert(car.smears, { zone, colour })
			return
		end
	end
	local list = {}
	for i, d in car.defs do
		if d.normal and table.find(d.zones or {}, zone) and d.role == "paint" then
			table.insert(list, i)
		end
	end
	if #list == 0 then
		return
	end
	local rnd = rngFor(car.seed + #car.smears * 71 + 3)
	local i = list[math.floor(rnd() * #list) + 1]
	local d = car.defs[i]
	local face, a, b = faceOf(d)
	local top = math.abs((d.normal :: Vector3).Y) > 0.5
	local rel = if top then face * CFrame.new((rnd() - 0.5) * a * 0.6, 0, (rnd() - 0.5) * b * 0.6) * CFrame.Angles(0, rnd() * 3, 0) else face * CFrame.new(0, (rnd() - 0.5) * b * 0.5, (rnd() - 0.5) * a * 0.6) * CFrame.Angles((rnd() - 0.5) * 0.5, 0, 0)
	local size = if top then Vector3.new(0.5 + rnd() * 0.4, 0.04, 2 + rnd() * 2) else Vector3.new(0.04, 0.5 + rnd() * 0.4, 2 + rnd() * 2)
	stick(car, car.parts[i], size, rel, Color3.fromHex(colour), 0.1)
	table.insert(car.smears, { zone, colour })
end

-- Moves the car to cf (its ground point, nose along the look) and turns its wheels for `speed`.
function DerbyCars.place(car: Car, cf: CFrame, speed: number, dt: number)
	car.root.CFrame = cf
	car.spin = (car.spin + speed * dt / (WHEEL_D / 2)) % (math.pi * 2)
	local pose = (car :: any).pose
	for _, tag in { "wheel", "hubcap" } do
		for _, i in car.byTag[tag] or {} do
			local base = if pose then pose[i] else car.base[i]
			car.welds[i].C0 = base * CFrame.Angles(-car.spin, 0, 0) * car.turns[i]
		end
	end
end

-- Lays every part where its weld says (the emulator has no physics to do it).
function DerbyCars.settle(car: Car)
	for i, p in car.parts do
		p.CFrame = car.root.CFrame * car.welds[i].C0
	end
	for _, m in car.overlays:GetChildren() do
		local w = m:FindFirstChildOfClass("Weld")
		if w and w.Part0 and m:IsA("BasePart") then
			m.CFrame = w.Part0.CFrame * w.C0
		end
	end
end

-- Fades and takes away the parts that fell off (the match is over: the bowl's tidied up).
function DerbyCars.clear()
	local f = debris
	debris = nil
	if not f then
		return
	end
	task.spawn(function()
		for t = 0, 1, 0.1 do
			for _, p in f:GetChildren() do
				if p:IsA("BasePart") then
					p.Transparency = t
				end
			end
			task.wait(0.15)
		end
		f:Destroy()
	end)
end

-- ---------------------------------------------------------------------------------------------
-- Every car in the match, drawn where it is.

type Live = { car: Car?, spec: Configuration, sig: string, last: Vector3?, speed: number }
local live: { [string]: Live } = {}
local folder: Folder? = nil
-- The Scrap Crew's poses from the server: id -> list of { t, x, z, yaw, speed }.
local poses: { [string]: { { number } } } = {}

function DerbyCars.setPoses(t: number, list: { any })
	for _, p in list do
		local id = tostring(p[1])
		local q = poses[id]
		if not q then
			q = {}
			poses[id] = q
		end
		table.insert(q, { t, p[2], p[3], p[4], p[5] or 0 })
		while #q > 8 do
			table.remove(q, 1)
		end
	end
end

-- Where a Scrap Crew car is drawn now: (x, z, yaw, speed), eased between the server's poses.
function DerbyCars.crewPose(id: string): (number?, number?, number?, number?)
	local q = poses[id]
	if not q or #q == 0 then
		return nil, nil, nil, nil
	end
	local t = workspace:GetServerTimeNow() - DerbyCars.LAG
	local a, b = q[1], q[#q]
	for k = 1, #q - 1 do
		if q[k][1] <= t and q[k + 1][1] >= t then
			a, b = q[k], q[k + 1]
			break
		end
	end
	if t >= b[1] then
		return b[2], b[3], b[4], b[5]
	end
	local f = if b[1] > a[1] then math.clamp((t - a[1]) / (b[1] - a[1]), 0, 1) else 1
	local dy = (b[4] - a[4] + math.pi) % (math.pi * 2) - math.pi
	return a[2] + (b[2] - a[2]) * f, a[3] + (b[3] - a[3]) * f, a[4] + dy * f, a[5] + (b[5] - a[5]) * f
end

local function specState(c: Configuration): { health: number, front: number, rear: number, left: number, right: number, dents: { { number } } }
	local function n(k: string, d: number): number
		local v = c:GetAttribute(k)
		return if type(v) == "number" then v else d
	end
	return { health = n("Health", 100), front = n("Front", 0), rear = n("Rear", 0), left = n("Left", 0), right = n("Right", 0), dents = Rules.decodeDents(c:GetAttribute("Dents")) }
end

-- Where a car in the match is now: its ground CFrame (nose along the look) and speed.
function DerbyCars.where(c: Configuration): (CFrame?, number)
	local uid = c:GetAttribute("Player")
	if type(uid) == "number" and uid > 0 then
		local p = Players:GetPlayerByUserId(uid)
		local character = p and p.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local hum = character and character:FindFirstChildOfClass("Humanoid")
		if not root or not hum or not character:FindFirstChild("Car") then
			return nil, 0
		end
		local feet = root.CFrame * CFrame.new(0, -(root.Size.Y / 2 + hum.HipHeight), 0)
		local look = feet.LookVector
		local flat = Vector3.new(look.X, 0, look.Z)
		if flat.Magnitude < 1e-3 then
			flat = Vector3.zAxis
		end
		local v = root.AssemblyLinearVelocity
		local speed = Vector3.new(v.X, 0, v.Z):Dot(flat.Unit)
		-- (Avatars face -Z; the car's nose is its avatar's look.)
		local at = Vector3.new(feet.X, Derby.TOP, feet.Z)
		return CFrame.lookAt(at, at + flat) * CFrame.Angles(0, math.pi, 0), speed
	end
	local x, z, yaw, speed = DerbyCars.crewPose(tostring(c:GetAttribute("Id") or c.Name))
	if not x then
		return nil, 0
	end
	return CFrame.new(x :: number, Derby.TOP, z :: number) * CFrame.Angles(0, yaw :: number, 0), speed or 0
end

-- The cars in the match now, for the crashes (client/Crashes.racers: the Scrap Crew only; players
-- are bumped as players) and the HUD: { id, spec, cf, speed, crew }.
function DerbyCars.list(): { any }
	local out = {}
	for id, l in live do
		local cf, speed = DerbyCars.where(l.spec)
		if cf then
			local uid = l.spec:GetAttribute("Player")
			table.insert(out, { id = id, spec = l.spec, cf = cf, speed = speed, crew = not (type(uid) == "number" and uid > 0) })
		end
	end
	return out
end

function DerbyCars.carOf(id: string): Car?
	local l = live[id]
	return l and l.car
end

local function dropCar(id: string)
	local l = live[id]
	if l and l.car then
		l.car.model:Destroy()
	end
	live[id] = nil
	poses[id] = nil
end

local holder: Folder? = nil
local function carFolder(): Folder
	if not holder or not holder.Parent then
		local f = Instance.new("Folder")
		f.Name = "DerbyCars"
		f.Parent = workspace
		holder = f
	end
	return holder :: Folder
end

local function step(dt: number)
	local cam = workspace.CurrentCamera
	local eye = cam and cam.CFrame.Position or Vector3.zero
	local phone = false
	pcall(function()
		phone = (require(script.Parent:WaitForChild("Detail")) :: any).phone()
	end)
	local fineReach = if phone then DerbyCars.FINE_PHONE else DerbyCars.FINE
	for id, l in live do
		local cf, speed = DerbyCars.where(l.spec)
		local near = cf ~= nil and (cf.Position - eye).Magnitude < DerbyCars.REACH
		if l.car and l.car.rough and DerbyCars.ready(l.car.kind) then
			l.car.model:Destroy()
			l.car = nil
		end
		if near and not l.car then
			l.car = DerbyCars.build({
				id = id,
				kind = tostring(l.spec:GetAttribute("Kind") or "sedan"),
				color = tostring(l.spec:GetAttribute("Color") or "#e53935"),
				number = tonumber(l.spec:GetAttribute("Number")) or 0,
				driver = tostring(l.spec:GetAttribute("Suit") or "#263238"),
			}, cf, carFolder())
			l.sig = ""
		elseif not near and l.car then
			l.car.model:Destroy()
			l.car = nil
		end
		local car = l.car
		if car and cf then
			local fine = (cf.Position - eye).Magnitude < fineReach
			local st = specState(l.spec)
			local sig = `{tostring(l.spec:GetAttribute("Dents") or "")}|{math.floor(st.health)}|{math.floor(st.front * 20)}|{math.floor(st.rear * 20)}|{math.floor(st.left * 20)}|{math.floor(st.right * 20)}|{fine}`
			if fine ~= car.fine then
				car.fine = fine
				if not fine then
					for k, a in car.fx do
						a:Destroy()
						car.fx[k] = nil
					end
				end
			end
			if sig ~= l.sig then
				l.sig = sig
				DerbyCars.apply(car, st)
			end
			-- (A wrecked car's speed is nothing: it's a hulk.)
			DerbyCars.place(car, cf, if st.health <= 0 then 0 else speed, dt)
		end
	end
end

-- Follows server/Derby's cars (ReplicatedStorage.DerbyMatch.Cars).
function DerbyCars.start()
	task.spawn(function()
		local match = ReplicatedStorage:WaitForChild("DerbyMatch")
		local cars = match:WaitForChild("Cars") :: Folder
		folder = cars
		local function added(c: Instance)
			if c:IsA("Configuration") then
				live[c.Name] = { car = nil, spec = c, sig = "", last = nil, speed = 0 }
			end
		end
		for _, c in cars:GetChildren() do
			added(c)
		end
		cars.ChildAdded:Connect(added)
		cars.ChildRemoved:Connect(function(c: Instance)
			dropCar(c.Name)
			if next(live) == nil then
				DerbyCars.clear()
			end
		end)
		RunService.RenderStepped:Connect(function(dt: number)
			if next(live) ~= nil then
				local ok, err = pcall(step, dt)
				if not ok then
					warn("DerbyCars:", err)
				end
			end
		end)
	end)
end

-- ---------------------------------------------------------------------------------------------
-- Previews (tools/emulate/derby.luau CARS=1): the four kinds fresh, then each damage step.

DerbyCars.previewing = false
function DerbyCars._preview(which: number?): Folder
	DerbyCars.previewing = true
	local f = Instance.new("Folder")
	f.Name = "DerbyCarsPreview"
	f.Parent = workspace
	local spots = Derby.slots()
	if which == 3 then
		-- One car alone by the gate, hit hard on its driver's side back door and its front corner:
		-- the close-ups (tools/emulate/derby.luau CARS=3, cams dent1..dent4).
		local x, z = Derby.toWorld(0, 100)
		local at = Vector3.new(x, Derby.TOP, z)
		local car = DerbyCars.build({ id = "dent", kind = "sedan", color = "#e53935", number = 7 }, CFrame.lookAt(at, at + Vector3.new(0, 0, -1)), f)
		car.fine = true
		local dents = { { 6.1, -3.5, 0.8 }, { 3.6, 13.6, 0.55 }, { -6.1, 9, 0.3 } }
		DerbyCars.apply(car, { health = 62, front = 0.3, rear = 0, left = 0.6, right = 0.1, dents = dents })
		DerbyCars.smear(car, "left", "#1e88e5", 6.1, -3.5)
		DerbyCars.smear(car, "front", "#fdd835", 3.6, 13.6)
		DerbyCars.settle(car)
		return f
	end
	local looks = {
		{ kind = "sedan", color = "#e53935", number = 7, health = 100, d = { 0, 0, 0, 0 } },
		{ kind = "wagon", color = "#8e24aa", number = 13, health = 90, d = { 0.1, 0, 0.3, 0 }, dents = { { 6.1, -3, 0.35 } } },
		{ kind = "pickup", color = "#fb8c00", number = 31, health = 66, d = { 0.4, 0.2, 0.6, 0.1 }, dents = { { 6.1, -4, 0.7 }, { 2, 13.6, 0.4 } } },
		{ kind = "hatch", color = "#43a047", number = 22, health = 40, d = { 0.8, 0.3, 0.2, 0.7 }, dents = { { 4.5, 13.6, 0.9 }, { -6.1, 6, 0.8 }, { -6.1, -8, 0.5 } } },
		{ kind = "sedan", color = "#1e88e5", number = 44, health = 15, d = { 0.9, 0.5, 0.8, 0.4 }, dents = { { 0, 13.6, 1 }, { 6.1, 1, 0.9 }, { 6.1, -9, 0.6 }, { -6.1, 3, 0.5 }, { -2, -13.6, 0.6 } } },
		{ kind = "pickup", color = "#fdd835", number = 58, health = 0, d = { 1, 0.6, 0.9, 0.5 }, dents = { { -3, 13.6, 1 }, { 6.1, 4, 1 }, { 6.1, -5, 0.8 }, { -6.1, -2, 0.7 }, { 3, -13.6, 0.7 } } },
		{ kind = "wagon", color = "#00acc1", number = 66, health = 100, d = { 0, 0, 0, 0 } },
		{ kind = "hatch", color = "#ffffff", number = 89, health = 80, d = { 0.2, 0, 0, 0.3 }, dents = { { 6.1, 9.5, 0.5 } } },
	}
	for i, lk in looks do
		local s = spots[i]
		local at = Vector3.new(s[1], Derby.TOP, s[2])
		local cf = CFrame.lookAt(at, at + Vector3.new(s[3], 0, s[4]))
		if which == 2 then
			-- In a row by the gate, side on, for a close look.
			local x, z = Derby.toWorld(-84 + i * 19, 100)
			at = Vector3.new(x, Derby.TOP, z)
			cf = CFrame.lookAt(at, at + Vector3.new(0, 0, -1))
		end
		local car = DerbyCars.build({ id = `p{i}`, kind = lk.kind, color = lk.color, number = lk.number }, cf, f)
		car.fine = true
		local dents = (lk :: any).dents or {}
		DerbyCars.apply(car, { health = lk.health, front = lk.d[1], rear = lk.d[2], left = lk.d[3], right = lk.d[4], dents = dents })
		for k, d in dents do
			DerbyCars.smear(car, "left", if k % 2 == 0 then "#1e88e5" else "#fdd835", d[1], d[2])
		end
		DerbyCars.settle(car)
	end
	if debris then
		debris.Parent = f
	end
	return f
end

return DerbyCars
