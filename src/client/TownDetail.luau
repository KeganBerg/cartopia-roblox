--!strict
-- Fine detail on the buildings of players' towns, near the camera: window frames and bars, sills,
-- lintels, corner stones, a stone foot, bands and brackets, awning stripes, shutter slats, door
-- panels, downpipes and roof plant. shared/TownDetail works it out from each building's own pieces;
-- this reads them, builds the result on this screen only (nothing for the server to keep or send),
-- and takes it away as the camera moves on or the building is rebuilt, moved or sold.
--
-- The street furniture between them (signs, lamps, bins, benches) gets its own: shared/StreetDetail.
--
-- The bigger pieces (awning stripes, bands, roof plant) go further out, for the town view from above.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local FlatPaint = require(Shared:WaitForChild("FlatPaint")) :: any
local Shape = require(Shared:WaitForChild("TownDetail")) :: any
local Street = require(Shared:WaitForChild("StreetDetail")) :: any
local Yard = require(Shared:WaitForChild("TownYard")) :: any
local Park = require(Shared:WaitForChild("ParkDetail")) :: any
local SignText = require(Shared:WaitForChild("SignText")) :: any
local Detail = require(script.Parent.Detail)
local AnimalMeshes = require(script.Parent.AnimalMeshes) :: any
local TownTrees = require(script.Parent.TownTrees) :: any
local Builder = require(Shared:WaitForChild("Models"):WaitForChild("Builder")) :: any
local Catalog = require(Shared:WaitForChild("Models"):WaitForChild("Catalog")) :: any

local AuraTextures = require(Shared:WaitForChild("AuraTextures")) :: any
local Pictures = require(Shared:WaitForChild("Pictures")) :: any

local data = require(Shared:WaitForChild("Game"):WaitForChild("data")) :: any

local TownDetail = {}

-- How far off a building gets everything, and its bigger pieces, in studs as an ordinary camera
-- (70 degrees) would see it: the town view's narrow lens counts as nearer.
local NEAR, FAR = 130, 330
local NEAR_LOW, FAR_LOW = 65, 150
-- At most this many pieces up at once, nearest buildings first.
local MOST, MOST_LOW = 4500, 1100
-- Street furniture is small: dressed only this share as far off as a building.
local STREET = 0.6
local KEEP = 1.15 -- kept till this much further out, so nothing flickers on the edge
local EVERY = 0.4 -- seconds between looks round
local BUDGET = 0.0015 -- of each frame spent building
local PLAN = 0.002 -- of each frame spent working out new buildings
-- After dark the nearest lanterns throw a little light on the wall and step by them (not on phones).
local LIGHTS = 10
local LIGHT_REACH = 70

local function paneOf(p: Instance): boolean
	return p:HasTag("Window") or p:HasTag("Curtain") or p:HasTag("SeeGlass")
end

-- A building's own frame, on the ground under its middle. (Its pivot is its tap box's middle, half
-- way up.)
function TownDetail.frame(model: Model): CFrame
	local hit = model.PrimaryPart
	if not hit then
		return model:GetPivot()
	end
	-- (The tap box itself never turns with the building: its front is where Turn says.)
	local turn = model:GetAttribute("Turn")
	return hit.CFrame * CFrame.new(0, -hit.Size.Y / 2, 0) * CFrame.Angles(0, (if type(turn) == "number" then turn else 0) * math.pi / 2, 0)
end

-- A building's pieces as boxes in its own frame (shared/TownDetail Box), square to it.
function TownDetail.read(model: Model): { any }
	local pivot = TownDetail.frame(model)
	local out = {}
	for _, p in model:GetDescendants() do
		if not p:IsA("BasePart") or p.Name == "Hit" or p.Name == "Lot" or p.Name == "Embers" then
			continue
		end
		local pane = paneOf(p)
		if p.Transparency > 0.9 then
			continue
		end
		local cf = pivot:ToObjectSpace(p.CFrame)
		local s = p.Size
		local X, Y, Z = cf.XVector, cf.YVector, cf.ZVector
		local ex = (math.abs(X.X) * s.X + math.abs(Y.X) * s.Y + math.abs(Z.X) * s.Z) / 2
		local ey = (math.abs(X.Y) * s.X + math.abs(Y.Y) * s.Y + math.abs(Z.Y) * s.Z) / 2
		local ez = (math.abs(X.Z) * s.X + math.abs(Y.Z) * s.Y + math.abs(Z.Z) * s.Z) / 2
		local at = cf.Position
		local plain = p:IsA("Part") and (p :: Part).Shape == Enum.PartType.Block
		-- (Turned in quarters only: each of its axes along one of the building's.)
		local function along(v: Vector3): boolean
			return math.max(math.abs(v.X), math.abs(v.Y), math.abs(v.Z)) > 0.999
		end
		local square = along(X) and along(Y)
		-- (To a thousandth: pieces that just touch must touch whichever way the building is turned.)
		local function even(v: number): number
			return math.round(v * 1000) / 1000
		end
		local box: any = {
			x0 = even(at.X - ex), x1 = even(at.X + ex), y0 = even(at.Y - ey), y1 = even(at.Y + ey), z0 = even(at.Z - ez), z1 = even(at.Z + ez),
			c = string.lower(p.Color:ToHex()), m = p.Material.Name,
			pane = pane, block = plain and square and p.Transparency < 0.9, vehicle = p:GetAttribute("Vehicle") ~= nil,
		}
		local glass = if pane and plain and square then p:FindFirstChild("Curtain") else nil
		if p:HasTag("Lantern") and square then
			box.lamp = if plain then "block" elseif p:IsA("Part") and (p :: Part).Shape == Enum.PartType.Ball then "ball" else nil
		end
		if glass and glass:IsA("Texture") then
			box.grid = { glass.StudsPerTileU / 4, glass.StudsPerTileV / 4 }
			box.tint = string.lower(glass.Color3:ToHex())
		end
		if plain and not square and not pane then
			-- A slab tilted about one level axis: an awning, perhaps.
			local sizes = { { v = X, s = s.X }, { v = Y, s = s.Y }, { v = Z, s = s.Z } }
			table.sort(sizes, function(a, b)
				return a.s < b.s
			end)
			local up, a, b = sizes[1], sizes[2], sizes[3]
			local n = if up.v.Y < 0 then -up.v else up.v
			local wide, run = if math.abs(a.v.Y) < 0.01 then a else b, if math.abs(a.v.Y) < 0.01 then b else a
			if n.Y > 0.3 and n.Y < 0.999 and math.abs(wide.v.Y) < 0.01 and (math.abs(n.X) < 0.01 or math.abs(n.Z) < 0.01) then
				local axis = if math.abs(n.X) > math.abs(n.Z) then "x" else "z"
				local h = if axis == "x" then n.X else n.Z
				box.slope = { x = at.X, y = at.Y, z = at.Z, wide = wide.s, run = run.s, thick = up.s, axis = axis, sign = if h > 0 then 1 else -1, tilt = math.acos(math.clamp(n.Y, -1, 1)) }
			end
		end
		table.insert(out, box)
	end
	return out
end

local template = Instance.new("Part")
template.Anchored = true
template.CanCollide = false
template.CanQuery = false
template.CanTouch = false
template.CastShadow = false
template.TopSurface = Enum.SurfaceType.Smooth
template.BottomSurface = Enum.SurfaceType.Smooth

-- (Snow and icicles: a ball drawn out to the piece's size.)
local mound = Instance.new("SpecialMesh")
mound.MeshType = Enum.MeshType.Sphere

-- (A chimney's smoke: swells and thins out as it drifts off on the breeze.)
local smoke = Instance.new("ParticleEmitter")
smoke.Name = "ChimneySmoke"
smoke.Texture = "rbxasset://textures/particles/smoke_main.dds"
smoke.Color = ColorSequence.new(Color3.fromHex("#eef1f4"), Color3.fromHex("#c3cbd2"))
smoke.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.1, 0.62), NumberSequenceKeypoint.new(0.6, 0.85), NumberSequenceKeypoint.new(1, 1) })
smoke.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(1, 3.6) })
smoke.Lifetime = NumberRange.new(4, 5.5)
smoke.Rate = 2.5
smoke.Speed = NumberRange.new(1.6, 2.4)
smoke.SpreadAngle = Vector2.new(6, 6)
smoke.Acceleration = Vector3.new(0.45, 0.05, 0.2)
smoke.EmissionDirection = Enum.NormalId.Top
smoke.Rotation = NumberRange.new(0, 360)
smoke.RotSpeed = NumberRange.new(-14, 14)
smoke.LightInfluence = 1

-- Which way a slope's downhill faces, as a turn about the vertical from +z.
local function yaw(s: any): number
	if s.axis == "z" then
		return if s.sign > 0 then 0 else math.pi
	end
	return if s.sign > 0 then math.pi / 2 else -math.pi / 2
end

-- Lettering: the speed limit, set out as on a real sign (two small words over a big number), and
-- the golden car's plaque. Each line: its words, how far down it starts and how tall it is.
local SIGNS: { [string]: { face: Enum.NormalId, ink: string, lines: { { any } } } } = {
	speed = { face = Enum.NormalId.Front, ink = "#14171a", lines = { { "SPEED", 0.07, 0.2 }, { "LIMIT", 0.27, 0.2 }, { "25", 0.48, 0.45 } } },
	plaque = { face = Enum.NormalId.Back, ink = "#3d2c10", lines = { { "GOLDEN CAR", 0.18, 0.64 } } },
}
local function letter(part: Part, kind: string)
	local sign = SIGNS[kind]
	local gui = Instance.new("SurfaceGui")
	gui.Face = sign.face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 60
	gui.LightInfluence = 1
	for _, t in sign.lines do
		local l = Instance.new("TextLabel")
		l.BackgroundTransparency = 1
		l.Position, l.Size = UDim2.fromScale(0.1, t[2] :: number), UDim2.fromScale(0.8, t[3] :: number)
		l.Text = t[1] :: string
		l.Font = Enum.Font.Oswald
		l.FontFace = Font.new(l.FontFace.Family, Enum.FontWeight.Bold)
		l.TextScaled = true
		l.TextColor3 = Color3.fromHex(sign.ink)
		l.Parent = gui
		SignText.centre(l, "Oswald")
	end
	gui.Parent = part
end

-- Where a piece goes in its thing's frame, its own shape's turn left out.
local function placeOf(p: any): CFrame
	local cf = CFrame.new(p.x, p.y, p.z)
	if p.slope then
		cf = cf * CFrame.Angles(0, yaw(p.slope), 0) * CFrame.Angles(p.slope.tilt, 0, 0)
	end
	if p.ry or p.rx or p.rz then
		cf = cf * CFrame.Angles(0, p.ry or 0, 0) * CFrame.Angles(p.rx or 0, 0, 0) * CFrame.Angles(0, 0, p.rz or 0)
	end
	return cf
end

-- A flag's piece, where the breeze has it `t` seconds in.
local LYING = CFrame.Angles(0, math.pi / 2, 0) -- (a disc facing along z)
local function waved(p: any, t: number): CFrame
	local z, turn = Park.ripple(p.wave, t)
	local cf = CFrame.new(p.x, p.y, z) * CFrame.Angles(0, turn, 0)
	return if p.s == "CylZ" then cf * LYING else cf
end

-- Whether everything a list is made of has come (the plants' and trees' meshes come late).
local function ready(plan: { any }): boolean
	local asked: { [string]: boolean } = {}
	for _, p in plan do
		if p.s == "Tree" then
			if not TownTrees.ready() then
				return false
			end
		elseif p.mesh and not asked[p.mesh] then
			asked[p.mesh] = true
			if not Builder.has(p.mesh) or not Builder.complete(p.mesh) then
				return false
			end
		end
	end
	return true
end

-- A decoration's own pieces, as shared/ParkDetail looks them over for the garden round it.
local function boxes(model: Model): { any }
	local out = {}
	local frame = TownDetail.frame(model)
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") and d.Transparency < 1 then
			local cf = frame:ToObjectSpace(d.CFrame)
			local s = d.Size
			table.insert(out, {
				x = cf.X,
				y = cf.Y,
				z = cf.Z,
				w = math.abs(cf.XVector.X) * s.X + math.abs(cf.YVector.X) * s.Y + math.abs(cf.ZVector.X) * s.Z,
				h = math.abs(cf.XVector.Y) * s.X + math.abs(cf.YVector.Y) * s.Y + math.abs(cf.ZVector.Y) * s.Z,
				d = math.abs(cf.XVector.Z) * s.X + math.abs(cf.YVector.Z) * s.Y + math.abs(cf.ZVector.Z) * s.Z,
				c = string.upper(d.Color:ToHex()),
				ball = d:IsA("Part") and d.Shape == Enum.PartType.Ball,
			})
		end
	end
	return out
end

-- The pieces under `root` whose middles are at these places in `frame`.
local function at(root: Instance, frame: CFrame, places: { { number } }): { BasePart }
	local out: { BasePart } = {}
	for _, d in root:GetDescendants() do
		if d:IsA("BasePart") then
			local p = frame:PointToObjectSpace(d.CFrame.Position)
			for _, h in places do
				if math.abs(p.X - h[1]) < 0.12 and math.abs(p.Y - h[2]) < 0.12 and math.abs(p.Z - h[3]) < 0.12 then
					table.insert(out, d)
					break
				end
			end
		end
	end
	return out
end

-- Takes a plain piece off this screen, its lettering and pictures too (those stay on show over a part
-- that's only faded), or puts it back.
local function hide(p: BasePart, off: boolean)
	p.LocalTransparencyModifier = if off then 1 else 0
	for _, c in p:GetChildren() do
		if c:IsA("SurfaceGui") then
			c.Enabled = not off
		elseif c:IsA("Decal") then
			c.LocalTransparencyModifier = if off then 1 else 0
		end
	end
end

-- The plain pieces of a decoration that its own list stands in for, or a building's round bushes and
-- flowers (shared/TownYard plants).
function TownDetail.stoodIn(model: Model): { BasePart }
	local kind = `decor:{model:GetAttribute("Def")}`
	if not Street.pieces(kind, Catalog.SEASON, model:GetAttribute("Level")) then
		if not model:FindFirstChild("Lot") then
			return {}
		end
		local balls = {}
		for _, one in Yard.plants(TownDetail.read(model), model:GetAttribute("Grown") :: number?) do
			local b = one.from or one.b
			table.insert(balls, { (b.x0 + b.x1) / 2, (b.y0 + b.y1) / 2, (b.z0 + b.z1) / 2 })
		end
		return if #balls > 0 then at(model, TownDetail.frame(model), balls) else {}
	end
	local places = table.clone(Street.hides(kind, Catalog.SEASON) or {})
	local _, more = Street.garden(kind, Catalog.SEASON, function()
		return boxes(model)
	end)
	table.move(more, 1, #more, #places + 1, places)
	return if #places > 0 then at(model, TownDetail.frame(model), places) else {}
end

-- The tint for a picture drawn against the road's own colour (tools/auratex/road.mjs, LEVEL).
local function onRoad(c: Color3): Color3
	return Color3.new(c.R / 0.7, c.G / 0.7, c.B / 0.7)
end

-- road: the colour of the road a picture is laid on.
-- How many times prouder road pictures stand from far off than up close: as the paint, which is built
-- 0.5 proud (server/TownView PAINT_UP).
TownDetail.LIFT = 0.5 / FlatPaint.LOW
local ROAD_TOP = 0.2

function TownDetail.build(p: any, pivot: CFrame, road: Color3?): Instance
	local cf = placeOf(p)
	if p.s == "Mesh" then
		local mesh, turn = AnimalMeshes.part({ n = p.n, mesh = p.mesh, w = p.w, h = p.h, d = p.d, c = p.c, m = p.m })
		mesh.CFrame = pivot * cf * turn
		return mesh
	elseif p.s == "Tree" then
		local tree = TownTrees.build("oak", 0.9 + math.abs(pivot.X * 3 + pivot.Z * 7) % 1 * 0.15, { shadow = true }) or Instance.new("Model")
		tree:PivotTo(pivot)
		return tree
	end
	local part = template:Clone()
	if p.slope then
		part.Size = Vector3.new(p.w, p.h, p.d)
		if p.s == "Drop" then
			mound:Clone().Parent = part
		end
	elseif p.s == "Drop" then
		part.Size = Vector3.new(p.w, p.h, p.d)
		mound:Clone().Parent = part
	elseif p.s == "Cyl" then
		part.Shape = Enum.PartType.Cylinder
		part.Size = Vector3.new(p.h, p.w, p.d)
		cf = cf * CFrame.Angles(0, 0, math.pi / 2)
	elseif p.s == "CylX" or p.s == "CylZ" then
		-- (Lying down.)
		part.Shape = Enum.PartType.Cylinder
		part.Size = if p.s == "CylX" then Vector3.new(p.w, p.h, p.d) else Vector3.new(p.d, p.h, p.w)
		if p.s == "CylZ" then
			cf = cf * LYING
		end
	else
		part.Size = Vector3.new(p.w, p.h, p.d)
	end
	part.CanCollide = p.solid == true
	part.CFrame = pivot * cf
	part.Color = Color3.fromHex(p.c)
	if p.s == "Smoke" then
		part.Transparency = 1
		smoke:Clone().Parent = part
		return part
	end
	part.Material = (Enum.Material :: any)[p.m]
	if p.pic then
		-- (Only the picture on its top is seen: nothing at all until that's uploaded.)
		-- (Studio, 2027-01-02: a picture on a part's top has its own top at +Z. These are drawn for -Z.)
		part.CFrame *= CFrame.Angles(0, math.pi, 0)
		part.Transparency = 1
		part.CastShadow = false
		-- (Built proud of the road and sunk near the camera in step with the paint round it, so from far
		-- off the two neither flicker nor swap places. What leans on the kerb goes up over the road's tone.)
		local low = p.y + p.h / 2 - ROAD_TOP
		local sink = if p.rx then 0.7 else low * (TownDetail.LIFT - 1)
		part.CFrame += Vector3.yAxis * sink
		FlatPaint.mark(part, low + sink, low)
		local art = AuraTextures[p.pic]
		if art and art.id ~= 0 then
			local d = Instance.new("Decal")
			d.Name = if p.tint == "road" then "OnRoad" else "Lying"
			d.Face = Enum.NormalId.Top
			d.Transparency = p.t or 0
			if p.tint == "road" and road then
				d.Color3 = onRoad(road)
			end
			Pictures.set(d, "Texture", art.id)
			d.Parent = part
		end
		return part
	end
	if p.sign then
		letter(part, p.sign)
	end
	return part
end

-- A building's detail as worked out (also for previews, tools/emulate).
function TownDetail.plan(model: Model, rest: (() -> ())?): { any }
	-- (A bench, a bus stop: its own list.)
	local kind = `decor:{model:GetAttribute("Def")}`
	local placed = Street.pieces(kind, Catalog.SEASON, model:GetAttribute("Level"))
	if placed then
		local garden = Street.garden(kind, Catalog.SEASON, function()
			return boxes(model)
		end)
		return if #garden > 0 then table.move(garden, 1, #garden, #placed + 1, table.clone(placed)) else placed
	end
	local at = model:GetPivot().Position
	local yard: any = nil
	local lot = model:FindFirstChild("Lot")
	if lot and lot:IsA("BasePart") then
		local cf = TownDetail.frame(model):ToObjectSpace(lot.CFrame)
		local s = lot.Size
		local ex = (math.abs(cf.XVector.X) * s.X + math.abs(cf.ZVector.X) * s.Z) / 2
		local ez = (math.abs(cf.XVector.Z) * s.X + math.abs(cf.ZVector.Z) * s.Z) / 2
		local def = data.buildingDef(model:GetAttribute("Def"))
		yard = {
			lot = { x0 = cf.X - ex, x1 = cf.X + ex, y0 = cf.Y - s.Y / 2, y1 = cf.Y + s.Y / 2, z0 = cf.Z - ez, z1 = cf.Z + ez, c = "eadfc8", m = "Pavement", block = true },
			home = def ~= nil and def.kind == "house",
		}
	end
	return Shape.pieces(TownDetail.read(model), math.floor(math.abs(at.X * 3 + at.Z * 7)) + 1, model:GetAttribute("Neon") ~= nil, model:GetAttribute("Grown") :: number?, rest, Catalog.SEASON, yard)
end

-- The plain strips of dirt along a tile's kerbs: the road's own picture has it, with no edges. (Left be
-- until that's uploaded.)
function TownDetail.grime(tile: Instance): { BasePart }
	local out: { BasePart } = {}
	local art = AuraTextures.roadtone
	for _, p in tile:GetChildren() do
		if p.Name == "Grime" and p:IsA("BasePart") and art and art.id ~= 0 then
			table.insert(out, p)
		end
	end
	return out
end

-- What stands along a town's streets: where, and its detail (shared/StreetDetail).
-- tile, hides: where the plain pieces are that it stands in for. road: the asphalt it's the wear of.
type Stand = { id: number, cf: CFrame, plan: { any }, tile: Instance?, hides: { { number } }?, road: BasePart? }
function TownDetail.stands(roads: Instance, idOf: (Instance) -> number): { Stand }
	local out: { Stand } = {}
	for _, tile in roads:GetChildren() do
		-- (TileWas: what it still shows while a road crew's at work on it, client/RoadCare.)
		local words, asphalt = tile:GetAttribute("TileWas") or tile:GetAttribute("Tile"), tile:FindFirstChild("Asphalt")
		if type(words) == "string" and asphalt and asphalt:IsA("BasePart") then
			local plan = Street.road(words, Catalog.SEASON or "summer")
			if plan then
				-- (From the ground: the asphalt's top is 0.2 over it.)
				table.insert(out, { id = idOf(tile) + 1 / 128, cf = CFrame.new(asphalt.CFrame.Position + Vector3.new(0, asphalt.Size.Y / 2 - 0.2, 0)), plan = plan, tile = tile, road = asphalt })
			end
		end
		local text = tile:GetAttribute("Stands")
		if type(text) == "string" then
			for i, one in string.split(text, ";") do
				local kind, x, y, z, turn = string.match(one, "^(%w+),([^,]+),([^,]+),([^,]+),([^,]+)$")
				local plan = kind and Street.pieces("prop:" .. kind, Catalog.SEASON)
				if plan then
					-- (A tile's things share its number, a fraction apart.)
					table.insert(out, { id = idOf(tile) + i / 64, cf = CFrame.new(tonumber(x) :: number, tonumber(y) :: number, tonumber(z) :: number) * CFrame.Angles(0, tonumber(turn) :: number, 0), plan = plan, tile = tile, hides = Street.hides("prop:" .. kind, Catalog.SEASON) })
				end
			end
		end
		for _, lamp in tile:GetChildren() do
			if lamp.Name == "StreetLamp" and lamp:IsA("Model") then
				local plan = Street.pieces(`lamp:{lamp:GetAttribute("Kind")}`, Catalog.SEASON)
				if plan then
					table.insert(out, { id = idOf(lamp), cf = lamp:GetPivot(), plan = plan })
				end
			end
		end
	end
	return out
end

-- Has the streets looked over again at once (client/RoadCare, as a stretch is repaved).
local stale = false
function TownDetail.refresh()
	stale = true
end

-- ---- Watching ---------------------------------------------------------------------------------

-- waves: a flag's moving pieces. old: what it showed before (fewer pieces, or more), up till this is.
-- stoodIn: the plain model's pieces taken off the screen meanwhile.
type Dressed = { cf: CFrame, near: boolean, folder: Model, left: { any }, on: boolean, waves: { any }, old: Dressed?, model: Model?, stand: Stand?, stoodIn: { BasePart }?, tint: Color3? }
-- plan: nil while it's being worked out.
type Known = { cf: CFrame, plan: { any }?, lamps: { Part }?, ready: boolean? }

-- (Kept by a number on each model, not the model itself: the emulator's instances aren't the same
-- table key twice.)
local ids = 0
local function idOf(m: Instance): number
	local k = m:GetAttribute("DetailId")
	if type(k) ~= "number" then
		ids += 1
		k = ids
		m:SetAttribute("DetailId", k)
	end
	return k :: number
end

function TownDetail.start()
	local home = Instance.new("Folder")
	home.Name = "TownDetail"
	home.Parent = workspace
	local up: { [number]: Dressed } = {}
	local known: { [number]: Known } = {}
	local queue: { Dressed } = {}
	local planning: { { model: Model, known: Known, job: thread? } } = {}
	-- Each town's street furniture, listed afresh now and then (roads get built, lamps swapped).
	local streets: { [string]: { at: number, list: { Stand } } } = {}
	local wait = 0
	local blew = 0 -- when the flags last moved
	local turn = 0 -- when this frame's planning began

	local function drop(id: number)
		local d = up[id]
		if d then
			up[id] = nil
			for _, e in { d, d.old or d } do
				e.on = false
				e.left = {}
				e.folder:Destroy()
				for _, p in e.stoodIn or {} do
					hide(p, false)
				end
			end
		end
	end

	-- The lanterns with a light in them now.
	local glowing: { PointLight } = {}
	local function light(close: { Model }, eye: Vector3)
		local list = {}
		for _, m in close do
			local k = known[idOf(m)]
			if not k then
				continue
			end
			local lamps = k.lamps
			if not lamps then
				-- (Not the strings of little bulbs, which are meshes.)
				local found: { Part } = {}
				for _, p in m:GetDescendants() do
					if p:IsA("Part") and p:HasTag("Lantern") and math.max(p.Size.X, p.Size.Y, p.Size.Z) < 2 then
						table.insert(found, p)
					end
				end
				k.lamps = found
				lamps = found
			end
			for _, p in lamps :: { Part } do
				-- (Lit by client/WindowLights, each at its moment in the dusk.)
				if p.Material == Enum.Material.Neon and p.Parent then
					local d = (p.Position - eye).Magnitude
					if d < LIGHT_REACH then
						table.insert(list, { p = p, d = d })
					end
				end
			end
		end
		table.sort(list, function(a, b)
			return a.d < b.d
		end)
		local keep: { PointLight } = {}
		for i = 1, math.min(LIGHTS, #list) do
			local p = list[i].p :: Part
			local l = p:FindFirstChild("LanternLight") :: PointLight?
			if not l then
				local new = Instance.new("PointLight")
				new.Name = "LanternLight"
				new.Color = Color3.fromHex("#ffbe66")
				new.Range = 11
				new.Shadows = false
				new.Brightness = 0
				new.Parent = p
				l = new
			end
			-- (Fades out with distance, so none pops on or off.)
			if (l :: PointLight):GetAttribute("RaveBrightness") == nil then
				(l :: PointLight).Brightness = 0.9 * math.clamp((LIGHT_REACH - list[i].d) / 25, 0, 1)
			end
			table.insert(keep, l :: PointLight)
		end
		for _, l in glowing do
			if not table.find(keep, l) then
				l:Destroy()
			end
		end
		glowing = keep
	end

	local function look()
		local cam = workspace.CurrentCamera
		local towns = workspace:FindFirstChild("Towns")
		if not cam or not towns then
			return
		end
		local eye = cam.CFrame.Position
		local lens = math.tan(math.rad(cam.FieldOfView) / 2) / math.tan(math.rad(35))
		-- (The phone speed check holds the view somewhere of its own: server/Admin/SpeedTour.)
		local held = Players.LocalPlayer:GetAttribute("SpeedView")
		if typeof(held) == "CFrame" then
			eye, lens = held.Position, 1
		end
		local low = Detail.low()
		local near, far = if low then NEAR_LOW else NEAR, if low then FAR_LOW else FAR
		local list: { { d: number, m: Model?, stand: Stand? } } = {}
		local seen: { [number]: boolean } = {}
		for _, town in towns:GetChildren() do
			local buildings = town:FindFirstChild("Buildings")
			if not buildings then
				continue
			end
			for _, m in buildings:GetChildren() do
				if m:IsA("Model") and m:GetAttribute("Def") and m.PrimaryPart then
					seen[idOf(m)] = true
					local d = (m:GetPivot().Position - eye).Magnitude * lens
					if d < far * KEEP then
						table.insert(list, { m = m, d = d })
					end
				end
			end
			local roads = town:FindFirstChild("Roads")
			local origin = town:GetAttribute("Origin")
			if roads and typeof(origin) == "Vector3" and ((origin :: Vector3) - eye).Magnitude * lens < 1400 then
				local s = streets[town.Name]
				if not s or os.clock() - s.at > 3 then
					s = { at = os.clock(), list = TownDetail.stands(roads, idOf) }
					streets[town.Name] = s
				end
				for _, e in s.list do
					local d = (e.cf.Position - eye).Magnitude * lens
					-- (A road's pictures are seen from as far as a building's bigger pieces: its wear shows from above.)
					if d < (if e.road then FAR else near) * STREET * KEEP then
						seen[e.id] = true
						table.insert(list, { stand = e, d = d / STREET })
					end
				end
			end
		end
		table.sort(list, function(a, b)
			return a.d < b.d
		end)
		if not low then
			local close = {}
			for _, e in list do
				if e.d >= near or #close == 8 then
					break
				end
				if e.m then
					table.insert(close, e.m)
				end
			end
			light(close, eye)
		end
		local want: { [number]: boolean } = {}
		local room = if low then MOST_LOW else MOST
		for _, e in list do
			local stand = e.stand
			local id = if stand then stand.id else idOf(e.m :: Model)
			local cf = if stand then stand.cf else TownDetail.frame(e.m :: Model)
			local k: Known? = known[id]
			if k and (k.cf ~= cf or (stand and k.plan ~= stand.plan)) then
				drop(id)
				k = nil
			end
			local have: Dressed? = up[id]
			local close = e.d < (if have and have.near then near * KEEP else near)
			if not close and e.d > (if have then far * KEEP else far) then
				continue
			end
			if not k then
				local fresh: Known = { cf = cf, plan = if stand then stand.plan else nil }
				known[id] = fresh
				k = fresh
				if not stand then
					table.insert(planning, { model = e.m :: Model, known = fresh })
				end
			end
			local plan = (k :: Known).plan
			if not plan then
				continue
			end
			if not (k :: Known).ready then
				if not ready(plan) then
					continue
				end
				(k :: Known).ready = true
			end
			local function pick(all: boolean): { any }
				local out = {}
				for _, p in plan do
					if (all or p.far) and not (low and p.s == "Smoke") then
						table.insert(out, p)
					end
				end
				return out
			end
			local pieces = pick(close)
			if #pieces > room and close then
				-- (Too many for what's left: its bigger pieces only.)
				close = false
				pieces = pick(false)
			end
			if #pieces > room then
				break
			end
			room -= #pieces
			want[id] = true
			local old: Dressed? = nil
			if have and have.near ~= close then
				if have.folder.Parent == nil or #pieces == 0 then
					drop(id)
				else
					old = have
				end
				have = nil
			end
			if not have and #pieces > 0 then
				local f = Instance.new("Model")
				f.Name = "Detail"
				local d: Dressed = { cf = cf, near = close, folder = f, left = pieces, on = true, waves = {}, old = old, model = e.m, stand = stand }
				up[id] = d
				table.insert(queue, d)
			end
		end
		-- The marks on a road change with it, as rain and snow come and go (client/TownWeather).
		for _, d in up do
			local road = d.stand and d.stand.road
			if road and d.folder.Parent and d.tint ~= road.Color then
				d.tint = road.Color
				for _, p in d.folder:GetChildren() do
					local mark = p:FindFirstChild("OnRoad")
					if mark and mark:IsA("Decal") then
						mark.Color3 = onRoad(road.Color)
					end
				end
			end
		end
		for id in known do
			local gone = not seen[id]
			if gone then
				known[id] = nil
			end
			if gone or not want[id] then
				drop(id)
			end
		end
	end

	-- Nothing until the player's town is in, and a little more (loading comes first).
	local began, readyAt = os.clock(), nil :: number?
	RunService.RenderStepped:Connect(function(dt)
		if not readyAt then
			local me = Players.LocalPlayer
			if me and me:GetAttribute("TownReady") ~= true and os.clock() - began < 60 then
				return
			end
			readyAt = os.clock() + 2
		end
		if os.clock() < (readyAt :: number) then
			return
		end
		wait -= dt
		if stale then
			stale = false
			wait = 0
			table.clear(streets)
		end
		if wait <= 0 then
			wait = EVERY
			look()
		end
		local start = os.clock()
		-- New buildings, nearest first, each worked out over as many frames as it takes.
		while #planning > 0 and os.clock() - start < PLAN do
			local j = planning[1]
			local job = j.job or coroutine.create(function()
				return TownDetail.plan(j.model, function()
					if os.clock() - turn > PLAN then
						coroutine.yield(nil)
					end
				end)
			end)
			j.job = job
			turn = start
			local ok, plan = coroutine.resume(job)
			if not ok or plan then
				-- (A building taken away half way: nothing for it.)
				j.known.plan = if ok then plan else {}
				table.remove(planning, 1)
				if #planning % 4 == 0 then
					wait = 0
				end
			end
		end
		-- The flags close by, in the breeze.
		if os.clock() - blew > 1 / 30 and not Detail.low() then
			blew = os.clock()
			local parts, frames = {}, {}
			for _, d in up do
				if d.near then
					for _, w in d.waves do
						table.insert(parts, w.part)
						table.insert(frames, d.cf * waved(w.p, blew))
					end
				end
			end
			if #parts > 0 then
				workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
			end
		end
		start = os.clock()
		while #queue > 0 and os.clock() - start < BUDGET do
			local d = queue[1]
			-- (Shown whole: a building's detail comes in together.)
			for _ = 1, 20 do
				local p = table.remove(d.left)
				if not p then
					break
				end
				local road = d.stand and d.stand.road
				local part = TownDetail.build(p, d.cf, if road then road.Color else nil)
				part.Parent = d.folder
				if p.wave then
					table.insert(d.waves, { p = p, part = part })
				end
			end
			if #d.left == 0 then
				table.remove(queue, 1)
				if d.on then
					d.folder.Parent = home
					local old = d.old
					d.old = nil
					if old then
						old.on = false
						old.folder:Destroy()
						d.stoodIn = old.stoodIn
					elseif d.model or (d.stand and (d.stand.hides or d.stand.road)) then
						local s = d.stand
						d.stoodIn = if d.model then TownDetail.stoodIn(d.model) elseif s and s.road and s.tile then TownDetail.grime(s.tile) elseif s and s.tile and s.hides then at(s.tile, d.cf, s.hides) else {}
						for _, p in d.stoodIn :: { BasePart } do
							hide(p, true)
						end
					end
				end
			end
		end
	end)
end

return TownDetail
