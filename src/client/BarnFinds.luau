--!strict
-- Barn finds on each screen (rules in shared/BarnFinds, the server's side in server/BarnFinds, the
-- prize cards Popups/BarnFinds, the week's card in Rusty's menu client/Rescue; Kegan's approved
-- plan, 2026-12-24):
--   • this week's five barns and the old shed stand with their doors shut (client/Farmland's
--     pieces, slid or swung shut here); on foot, "Open" opens them, and inside under a tarp is the
--     car; the server's "Pull tarp" prompt shows only then (not from a car, not once towed home);
--   • the tarp flies off, the rusty car shows (the card says which), and it's hooked on behind
--     your car as soon as you drive: towed on a bar for everyone to see, your top speed held to
--     TOW_SPEED and no boost, a beam over your town to drive to; once home it's in Rusty's lot;
--   • a found car's barn keeps its doors open and its tarp lies crumpled on the floor;
--   • a beam and a marker over the barn picked in Rusty's menu (BarnFinds.guide), and over any
--     barn find within NEARBY, with a "Barn find nearby!" title the first time each week.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ProximityPromptService = game:GetService("ProximityPromptService")
local HttpService = game:GetService("HttpService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Game = Shared:WaitForChild("Game")
local data = require(Game.data) :: any
local Barn = require(Shared:WaitForChild("BarnFinds")) :: any
local BarnShed = require(Shared:WaitForChild("BarnShed")) :: any
local Builder = require(Shared:WaitForChild("Models"):WaitForChild("Builder")) :: any
local Farmland = require(script.Parent.Farmland) :: any
local CarDrive = require(script.Parent.CarDrive) :: any
local PlaceBanner = require(script.Parent.PlaceBanner) :: any
local RaceLock = require(script.Parent.RaceLock) :: any
local Ui = require(script.Parent.Ui) :: any
local Sfx = require(script.Parent.Sounds.Sfx) :: any

local BarnFinds = {}

local player = Players.LocalPlayer
local SCALE = 0.8 -- cars are driven at this size (server/Drive.SCALE)
local DRAW = 320 -- the week's cars and tarps are drawn this close
local OPEN_PROMPT = "BarnOpen"
local BAR = 2.6 -- the tow bar's length
local AMBER = Color3.fromHex("#ffb74d")

local changedEvent = Instance.new("BindableEvent")
-- Fired when the week's card in Rusty's menu should redraw (the record, the tow, a new week).
BarnFinds.changed = changedEvent.Event

local function hex(s: string): Color3
	return Color3.fromHex(s)
end

function BarnFinds.week(): number
	return Barn.weekOf(workspace:GetServerTimeNow())
end

-- The player's record (shared/BarnFinds.Record) from their "Barn" attribute.
function BarnFinds.record(): any
	return Barn.decode(player:GetAttribute("Barn")) or Barn.clean(nil)
end

-- The slot the player is towing this week, or nil.
function BarnFinds.towing(): number?
	local w, k = Barn.readTow(player:GetAttribute("BarnTow"))
	return if w == BarnFinds.week() then k else nil
end

-- Whether this week's slot i is towed home already.
function BarnFinds.got(i: number): boolean
	return Barn.has(BarnFinds.record(), BarnFinds.week(), i)
end

-- Seconds till Monday's new finds.
function BarnFinds.left(): number
	local now = workspace:GetServerTimeNow()
	return Barn.weekEnds(Barn.weekOf(now)) - now
end

-- ---- Pictures of the car --------------------------------------------------------------------

-- The rusty car (its paint pulled most of the way to rust, as Rusty's finds), at driving size.
local function rustyCar(model: string): Model?
	local def = data.carDef(model)
	if not def then
		return nil
	end
	local c = hex((def.colors or { "#9e9e9e" })[1])
	local ok, m = pcall(Builder.build, model, c:Lerp(hex("#8a5a3c"), 0.72))
	if not ok or not m then
		return nil
	end
	m:ScaleTo(SCALE)
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
		end
	end
	return m
end
BarnFinds.rustyCar = rustyCar

-- The canvas car cover over a find still waiting in its barn: the car's own shape (bonnet, roof,
-- arches) in dusty canvas, a touch bigger than the car, its hem held down by four stones.
local CANVAS = Color3.fromHex("#8a8466")
local function coverFor(model: string): Model?
	local m = rustyCar(model)
	if not m then
		return nil
	end
	m.Name = "BarnCover"
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.Color = CANVAS:Lerp(Color3.fromHex("#6f6a52"), (d.Size.X * 7.3 + d.Size.Z * 3.1) % 1 * 0.5)
			d.Material = Enum.Material.Fabric
			d.Reflectance = 0
			d.Transparency = 0
			if d:IsA("MeshPart") then
				pcall(function()
					(d :: any).TextureID = ""
				end)
			end
		elseif d:IsA("SurfaceAppearance") or d:IsA("Decal") or d:IsA("Texture") or d:IsA("Light") or d:IsA("ParticleEmitter") or d:IsA("BillboardGui") or d:IsA("SurfaceGui") then
			d:Destroy()
		end
	end
	local pivot = m:GetPivot()
	m:ScaleTo(m:GetScale() * 1.04)
	m:PivotTo(pivot)
	local size = m:GetExtentsSize()
	for k = 0, 3 do
		local sx, sz = if k % 2 == 0 then 1 else -1, if k < 2 then 1 else -1
		local stone = Instance.new("Part")
		stone.Name = "CoverStone"
		stone.Shape = Enum.PartType.Ball
		stone.Size = Vector3.new(1.1, 1.1, 1.1)
		-- (Near the corners, past the lantern by the front wheel.)
		stone.CFrame = pivot * CFrame.new(sx * (size.X / 2 + 0.1), 0.25, sz * (size.Z / 2 - 0.7))
		stone.Color = Color3.fromHex(if k % 2 == 0 then "#7d7a74" else "#6e6a63")
		stone.Material = Enum.Material.Slate
		stone.Anchored = true
		stone.CanCollide = false
		stone.CanQuery = false
		stone.CanTouch = false
		stone.Parent = m
	end
	return m
end

-- A dust sheet over the car: Rusty's draped tarp (its rope-tied sheet and the stones holding it
-- down), fitted to the car's own length, width and height so it hugs that car's shape, not a box.
-- (The thin flap left lying at one corner is dropped: on a small car it read as a stray corner.)
local function tarpFor(len: number, wid: number?, high: number?): Model?
	local ok, t = pcall(Builder.build, "rescue:tarp:farm:1")
	if not ok or not t then
		return nil
	end
	for _, d in t:GetDescendants() do
		if d:IsA("BasePart") and math.min(d.Size.X, d.Size.Y, d.Size.Z) < 0.1 then
			d:Destroy()
		end
	end
	local pivot = t:GetPivot()
	local size = t:GetExtentsSize()
	local sx = if size.X > 0 then (wid or len * 0.5) * 1.12 / size.X else 1
	local sy = if size.Y > 0 then (high or len * 0.4) * 1.04 / size.Y else 1
	local sz = if size.Z > 0 then len * 1.08 / size.Z else 1
	local s3 = Vector3.new(sx, sy, sz)
	for _, d in t:GetDescendants() do
		if d:IsA("BasePart") then
			local rel = pivot:ToObjectSpace(d.CFrame)
			-- Each of the part's own axes stretches as much as the sheet does along it.
			local function along(axis: Vector3): number
				return (rel.Rotation:VectorToWorldSpace(axis) * s3).Magnitude
			end
			d.Size = d.Size * Vector3.new(along(Vector3.xAxis), along(Vector3.yAxis), along(Vector3.zAxis))
			d.CFrame = pivot * CFrame.new(rel.Position * s3) * rel.Rotation
			d.Anchored = true
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
		end
	end
	return t
end

-- A warm oil lantern on the floor by the car, so the barn's inside (and its tarp) can be seen at
-- night: a tin base and cap, a glowing glass chimney in a wire cage, a bail handle, and its light.
local LANTERN_GLOW = Color3.fromHex("#ffb25c")
local function lantern(parent: Instance, at: CFrame): PointLight
	local m = Instance.new("Model")
	m.Name = "BarnLantern"
	local function piece(name: string, shape: Enum.PartType, size: Vector3, cf: CFrame, color: string, material: Enum.Material, glass: number?): Part
		local p = Instance.new("Part")
		p.Name = name
		p.Shape = shape
		p.Size = size
		p.CFrame = at * cf
		p.Color = Color3.fromHex(color)
		p.Material = material
		p.Transparency = glass or 0
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		p.Parent = m
		return p
	end
	local up = CFrame.Angles(0, 0, math.pi / 2) -- a cylinder's length is its X: stand it up
	piece("Base", Enum.PartType.Cylinder, Vector3.new(0.3, 0.9, 0.9), CFrame.new(0, 0.15, 0) * up, "#3e4a3d", Enum.Material.Metal)
	piece("Font", Enum.PartType.Cylinder, Vector3.new(0.12, 0.7, 0.7), CFrame.new(0, 0.36, 0) * up, "#b08d57", Enum.Material.Metal)
	local flame = piece("Chimney", Enum.PartType.Cylinder, Vector3.new(0.85, 0.5, 0.5), CFrame.new(0, 0.85, 0) * up, "#ffd28a", Enum.Material.Neon, 0.15)
	piece("Glass", Enum.PartType.Cylinder, Vector3.new(0.9, 0.62, 0.62), CFrame.new(0, 0.85, 0) * up, "#fff3dc", Enum.Material.Glass, 0.6)
	for k = 0, 3 do
		local a = k * math.pi / 2 + math.pi / 4
		piece("Wire", Enum.PartType.Block, Vector3.new(0.06, 0.95, 0.06), CFrame.new(math.cos(a) * 0.36, 0.85, math.sin(a) * 0.36), "#2f3a2e", Enum.Material.Metal)
	end
	piece("Cap", Enum.PartType.Cylinder, Vector3.new(0.18, 0.78, 0.78), CFrame.new(0, 1.38, 0) * up, "#3e4a3d", Enum.Material.Metal)
	piece("Vent", Enum.PartType.Cylinder, Vector3.new(0.22, 0.4, 0.4), CFrame.new(0, 1.56, 0) * up, "#3e4a3d", Enum.Material.Metal)
	-- The bail: a wire arch over the cap, in three short bends.
	piece("BailL", Enum.PartType.Block, Vector3.new(0.05, 0.5, 0.05), CFrame.new(-0.4, 1.6, 0) * CFrame.Angles(0, 0, -0.35), "#2f3a2e", Enum.Material.Metal)
	piece("BailR", Enum.PartType.Block, Vector3.new(0.05, 0.5, 0.05), CFrame.new(0.4, 1.6, 0) * CFrame.Angles(0, 0, 0.35), "#2f3a2e", Enum.Material.Metal)
	piece("BailTop", Enum.PartType.Block, Vector3.new(0.5, 0.05, 0.05), CFrame.new(0, 1.83, 0), "#2f3a2e", Enum.Material.Metal)
	local light = Instance.new("PointLight")
	light.Color = LANTERN_GLOW
	light.Range = 18
	light.Brightness = 1.2
	-- (Walls stop its light: a shut barn or shed doesn't glow through.)
	light.Shadows = true
	light.Enabled = false
	light.Parent = flame
	m.Parent = parent
	return light
end

-- Squashes a model flat (a tarp lying crumpled on the floor) about its pivot.
local function squash(m: Model, k: number)
	local pivot = m:GetPivot()
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			local rel = pivot:ToObjectSpace(d.CFrame)
			d.Size = Vector3.new(d.Size.X, math.max(0.05, d.Size.Y * k), d.Size.Z)
			d.CFrame = pivot * CFrame.new(rel.X, rel.Y * k, rel.Z) * rel.Rotation
		end
	end
end

local function fade(m: Instance, t: number)
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.LocalTransparencyModifier = t
		end
	end
end

-- A puff of dust (the car leaving, the doors opening): a few soft particles for a moment.
local function dust(at: Vector3, size: number)
	local p = Instance.new("Part")
	p.Name = "BarnDust"
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Transparency = 1
	p.Size = Vector3.new(size, 1, size)
	p.CFrame = CFrame.new(at)
	local e = Instance.new("ParticleEmitter")
	e.Texture = "rbxasset://textures/particles/smoke_main.dds"
	e.Color = ColorSequence.new(hex("#cdb79a"), hex("#a89176"))
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.2, 0.55), NumberSequenceKeypoint.new(1, 1) })
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, size * 0.25), NumberSequenceKeypoint.new(1, size * 0.6) })
	e.Lifetime = NumberRange.new(1.2, 2)
	e.Speed = NumberRange.new(1, 3)
	e.SpreadAngle = Vector2.new(180, 30)
	e.Rotation = NumberRange.new(0, 360)
	e.RotSpeed = NumberRange.new(-20, 20)
	e.Drag = 2
	e.LightInfluence = 1
	e.Rate = 0
	e.Parent = p
	p.Parent = workspace
	pcall(function()
		e:Emit(14)
	end)
	task.delay(2.5, function()
		p:Destroy()
	end)
end

-- ---- The doors --------------------------------------------------------------------------------

type DoorPart = { part: BasePart, base: CFrame, side: number, panel: boolean }
type Doors = { kind: string, frame: CFrame, parts: { DoorPart }, k: number }
local doorsOf: { [Model]: Doors } = setmetatable({}, { __mode = "k" }) :: any

-- The doors' pieces in a barn's (near) or a shed's model.
local function findDoors(model: Model, frame: CFrame, slot: any): Doors
	local list: { DoorPart } = {}
	if slot.kind == "barn" then
		local bu, bv = Barn.barnUV(slot.farm)
		local f = bv - Barn.BARN_D / 2 - 0.2
		for _, d in model:GetChildren() do
			if d:IsA("BasePart") and (d.Name == "Door" or d.Name == "Trim" or d.Name == "Brace") then
				local p = frame:PointToObjectSpace(d.CFrame.Position)
				if p.Z < f - 0.4 and p.Z > f - 1.2 then
					for _, side in { -1, 1 } do
						if math.abs(p.X - (bu + side * 10.6)) <= 3.9 then
							table.insert(list, { part = d, base = d.CFrame, side = side, panel = d.Name == "Door" })
						end
					end
				end
			end
		end
	else
		for _, d in model:GetChildren() do
			if d:IsA("BasePart") and string.sub(d.Name, 1, 8) == "ShedDoor" then
				local side = if string.sub(d.Name, 9, 9) == "L" then -1 else 1
				table.insert(list, { part = d, base = d.CFrame, side = side, panel = d.Name == "ShedDoorL" or d.Name == "ShedDoorR" })
			end
		end
	end
	return { kind = slot.kind, frame = frame, parts = list, k = 0 }
end

-- Puts the doors at k: 0 standing open (as built), 1 shut.
local function placeDoors(doors: Doors, k: number)
	doors.k = k
	local frame = doors.frame
	if doors.kind == "barn" then
		local along = frame.XVector
		for _, d in doors.parts do
			d.part.CFrame = d.base + along * (-d.side * 7 * k)
			if d.panel then
				d.part.CanCollide = k > 0.5
			end
		end
	else
		local hv = -BarnShed.D / 2 - 0.55
		for _, d in doors.parts do
			local hu = d.side * BarnShed.OPEN_W / 2
			local turn = frame * CFrame.new(hu, 0, hv) * CFrame.Angles(0, d.side * BarnShed.DOOR_OPEN * k, 0) * CFrame.new(-hu, 0, -hv) * frame:Inverse()
			d.part.CFrame = turn * d.base
			if d.panel then
				d.part.CanCollide = k > 0.5
			end
		end
	end
end

-- ---- Each slot on this screen -----------------------------------------------------------------

type View = {
	slot: any,
	key: string,
	folder: Folder,
	tarp: Model?,
	car: Model?,
	pile: Model?,
	state: string, -- "tarp" | "revealed" | "gone" | "pile"
	anchor: Part,
	prompt: ProximityPrompt,
	marker: BillboardGui,
	distance: TextLabel,
	beam: Beam,
	lamp: PointLight,
}

local opened: { [string]: boolean } = {}
local pulled: { [string]: number } = {} -- when this screen saw each tarp pulled (os.clock)
local told: { [string]: boolean } = {}
local guided: number? = nil
local views: { [number]: View } = {}
local viewWeek: number? = nil
local root: Folder? = nil

local function keyOf(w: number, i: number): string
	return `{w}:{i}`
end

local function tagOf(slot: any): string
	return if slot.kind == "barn" then `farm:{slot.farm.seed}` else `shed:{slot.shed.id}`
end

-- The marker over a place: a tall soft beam (seen from far off) and a floating badge with its
-- picture and how far it is.
local function marker(parent: Instance, at: Vector3, icon: string, color: Color3): (Part, BillboardGui, TextLabel, Beam)
	local anchor = Instance.new("Part")
	anchor.Name = "Marker"
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor.Transparency = 1
	anchor.Size = Vector3.new(1, 1, 1)
	anchor.CFrame = CFrame.new(at)
	anchor.Parent = parent
	local a0 = Instance.new("Attachment")
	a0.Parent = anchor
	local a1 = Instance.new("Attachment")
	a1.Position = Vector3.new(0, 260, 0)
	a1.Parent = anchor
	local beam = Instance.new("Beam")
	beam.Attachment0 = a0
	beam.Attachment1 = a1
	beam.Width0 = 7
	beam.Width1 = 3
	beam.FaceCamera = true
	beam.LightEmission = 0.6
	beam.LightInfluence = 0
	beam.Segments = 1
	beam.Color = ColorSequence.new(color)
	beam.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(0.6, 0.75), NumberSequenceKeypoint.new(1, 1) })
	beam.Enabled = false
	beam.Parent = anchor
	local gui = Instance.new("BillboardGui")
	gui.Name = "BarnMarker"
	gui.Size = UDim2.fromOffset(96, 104)
	gui.StudsOffsetWorldSpace = Vector3.new(0, 26, 0)
	gui.AlwaysOnTop = true
	gui.LightInfluence = 0
	gui.MaxDistance = math.huge
	gui.ResetOnSpawn = false
	gui.Enabled = false
	gui.Adornee = anchor
	gui.Parent = anchor
	local tile = Ui.new("Frame", { Name = "Tile", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0), Size = UDim2.fromOffset(64, 64), BackgroundColor3 = Ui.WHITE, Parent = gui }, {
		Ui.corner(18),
		Ui.stroke(4, Ui.LINE),
		Ui.new("UIGradient", { Rotation = 90, Color = ColorSequence.new(color:Lerp(Color3.new(1, 1, 1), 0.35), color) }),
	})
	Ui.text({ Text = icon, TextSize = 38, Size = UDim2.fromScale(1, 1), Parent = tile })
	local dist = Ui.text({ Name = "Distance", Text = "", TextSize = 26, TextColor3 = Ui.WHITE, Stroke = 3, StrokeColor = Ui.LINE, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 1), Size = UDim2.new(1, 0, 0, 34), Parent = gui })
	return anchor, gui, dist, beam
end

local function clearViews()
	for _, v in views do
		v.folder:Destroy()
	end
	table.clear(views)
end

local function viewFor(w: number, slot: any): View
	local v = views[slot.slot]
	if v then
		return v
	end
	local folder = Instance.new("Folder")
	folder.Name = `BarnFind{slot.slot}`
	folder.Parent = root
	local color = hex(Barn.RARITY_COLOR[slot.rarity] or "#ffb74d"):Lerp(AMBER, 0.5)
	local anchor, gui, dist, beam = marker(folder, Vector3.new(slot.x, slot.y, slot.z), if slot.kind == "shed" then "🌲" else "🏚️", color)
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = OPEN_PROMPT
	prompt.ActionText = "Open"
	prompt.ObjectText = if slot.kind == "shed" then "Old shed" else "Old barn"
	prompt.HoldDuration = 0.4
	prompt.MaxActivationDistance = 12
	prompt.RequiresLineOfSight = false
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.Enabled = false
	local door = Instance.new("Part")
	door.Name = "DoorSpot"
	door.Anchored = true
	door.CanCollide = false
	door.CanQuery = false
	door.CanTouch = false
	door.Transparency = 1
	door.Size = Vector3.new(1, 1, 1)
	door.CFrame = CFrame.new(slot.door[1], slot.door[2] + 4, slot.door[3])
	door:SetAttribute("Slot", slot.slot)
	prompt.Parent = door
	door.Parent = folder
	-- The lantern on the floor by the car (shared/BarnFinds barnLamp, shedLamp).
	local lamp = lantern(folder, CFrame.new(slot.lamp[1], slot.lamp[2], slot.lamp[3]) * CFrame.Angles(0, slot.yaw, 0))
	v = {
		slot = slot,
		key = keyOf(w, slot.slot),
		folder = folder,
		state = "none",
		anchor = anchor,
		prompt = prompt,
		marker = gui,
		distance = dist,
		beam = beam,
		lamp = lamp,
	}
	views[slot.slot] = v :: View
	return v :: View
end

local function carFrame(slot: any): CFrame
	return CFrame.new(slot.x, slot.y, slot.z) * CFrame.Angles(0, slot.yaw, 0)
end

-- Shows the slot's car as it should be: under its tarp, revealed (pulled, not hooked on yet),
-- gone (being towed), or the empty tarp lying on the floor (towed home).
local function setState(v: View, want: string)
	if v.state == want then
		return
	end
	v.state = want
	if v.tarp then
		v.tarp:Destroy()
		v.tarp = nil
	end
	if v.pile then
		v.pile:Destroy()
		v.pile = nil
	end
	if v.car and want ~= "revealed" then
		v.car:Destroy()
		v.car = nil
	end
	local at = carFrame(v.slot)
	if want == "tarp" then
		-- (The car itself stays unseen under the sheet: only its shape shows.)
		local t = coverFor(v.slot.model)
		if t then
			t:PivotTo(at)
			t.Parent = v.folder
			v.tarp = t
		end
	elseif want == "revealed" then
		if not v.car then
			local car = rustyCar(v.slot.model)
			if car then
				car:PivotTo(at)
				car.Parent = v.folder
				v.car = car
			end
		end
	elseif want == "pile" then
		local t = tarpFor(9, 6, 5)
		if t then
			-- (On the far side from the lantern, clear of it.)
			local lampX = at:PointToObjectSpace(Vector3.new(v.slot.lamp[1], v.slot.lamp[2], v.slot.lamp[3])).X
			t:PivotTo(at * CFrame.new(-math.sign(lampX) * 1.2, 0, -1.5) * CFrame.Angles(0, 0.7, 0))
			squash(t, 0.22)
			t.Parent = v.folder
			v.pile = t
		end
	end
end

-- The tarp flying off the car: up, back and away, fading, the car under it.
local function pullTarp(v: View)
	local t = v.tarp
	v.tarp = nil
	local at = carFrame(v.slot)
	local car = rustyCar(v.slot.model)
	if car then
		car:PivotTo(at)
		car.Parent = v.folder
		v.car = car
	end
	v.state = "revealed"
	if not t then
		return
	end
	local start = t:GetPivot()
	local t0 = os.clock()
	local conn: RBXScriptConnection
	conn = RunService.RenderStepped:Connect(function()
		local k = math.clamp((os.clock() - t0) / 0.9, 0, 1)
		local e = 1 - (1 - k) ^ 3
		t:PivotTo(start * CFrame.new(0, 7 * e - 2 * k * k, -10 * e) * CFrame.Angles(-1.2 * e, 0.4 * e, 0))
		fade(t, k)
		if k >= 1 then
			conn:Disconnect()
			t:Destroy()
		end
	end)
	dust(at.Position + Vector3.new(0, 1, 0), 8)
end

-- ---- Towing -----------------------------------------------------------------------------------

type Tow = { model: string, car: Model, bar: { BasePart }, at: Vector3?, fwd: Vector3, len: number, rear: CFrame?, of: Model?, lastHitch: Vector3? }
local MAX_FOLD = math.rad(65) -- the most the find turns off the car's line (radians)
local tows: { [Player]: Tow } = {}
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.IgnoreWater = false

local function bar(parent: Instance): BasePart
	local p = Instance.new("Part")
	p.Name = "TowBar"
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Material = Enum.Material.Metal
	p.Color = hex("#3b3f45")
	p.Size = Vector3.new(0.28, 0.28, BAR)
	p.Parent = parent
	return p
end

local function dropTow(p: Player)
	local t = tows[p]
	if t then
		t.car:Destroy()
		for _, b in t.bar do
			b:Destroy()
		end
		tows[p] = nil
	end
end

-- Where the ground is under (x, z), near height y.
local function groundAt(x: number, y: number, z: number): number?
	local hit = workspace:Raycast(Vector3.new(x, y + 8, z), Vector3.new(0, -24, 0), rayParams)
	return if hit then hit.Position.Y else nil
end

-- A driven car's frame this frame (front +Z, at the wheels). The car is welded round the avatar
-- and has no PrimaryPart, so its own pivot stays where it was spawned: go by the avatar's root,
-- the way server/Drive placed it (feet, turned to face the same way).
local function carPivot(car: Model): CFrame
	if car.PrimaryPart then
		return car:GetPivot()
	end
	local character = car.Parent
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not root then
		return car:GetPivot()
	end
	local hip = if humanoid then humanoid.HipHeight else 2
	return root.CFrame * CFrame.new(0, -(root.Size.Y / 2 + hip), 0) * CFrame.Angles(0, math.pi, 0)
end

-- One player's towed car, behind their car this frame: dragged along on its bar like a trailer.
local function stepTow(p: Player, model: string, car: Model)
	local t = tows[p]
	if t and t.model ~= model then
		dropTow(p)
		t = nil
	end
	if not t then
		local m = rustyCar(model)
		if not m then
			return
		end
		m.Name = "BarnTow"
		m.Parent = root
		local bars = { bar(root), bar(root) }
		t = { model = model, car = m, bar = bars, at = nil, fwd = Vector3.zAxis, len = m:GetExtentsSize().Z }
		tows[p] = t
	end
	local tw = t :: Tow
	if tw.of ~= car or not tw.rear then
		-- The car's back bumper, low, in its pivot's frame (a car model faces +Z): from its parts'
		-- corners, once per car.
		local pivot = carPivot(car)
		local back, low = math.huge, math.huge
		for _, d in car:GetDescendants() do
			if d:IsA("BasePart") then
				local h = d.Size / 2
				for _, c in { Vector3.new(h.X, h.Y, h.Z), Vector3.new(-h.X, -h.Y, -h.Z), Vector3.new(h.X, -h.Y, -h.Z), Vector3.new(-h.X, h.Y, h.Z) } do
					local q = pivot:PointToObjectSpace(d.CFrame:PointToWorldSpace(c))
					back = math.min(back, q.Z)
					low = math.min(low, q.Y)
				end
			end
		end
		tw.rear = CFrame.new(0, (if low < math.huge then low else 0) + 1.1, (if back < math.huge then back else -6) - 0.2)
		tw.of = car
	end
	local hitch = (carPivot(car) * (tw.rear :: CFrame)).Position
	-- (A car model's front is its +Z; LookVector is its -Z, so it points backwards.)
	local back = carPivot(car).LookVector * Vector3.new(1, 0, 1)
	local reach = tw.len / 2 + BAR
	local at = tw.at
	if not at or (Vector3.new(hitch.X, 0, hitch.Z) - Vector3.new(at.X, 0, at.Z)).Magnitude > reach + 25 then
		-- New, or the car jumped: start straight behind it.
		local b = if back.Magnitude > 0.01 then back.Unit else Vector3.xAxis
		at = hitch + b * reach
	end
	local d = Vector3.new(hitch.X - (at :: Vector3).X, 0, hitch.Z - (at :: Vector3).Z)
	local fwd = if d.Magnitude > 0.01 then d.Unit else tw.fwd
	-- Backing up: a real trailer jackknifes and folds into the car. This one is on a stiff bar, so
	-- it's pushed back straight: as the hitch backs, the find swings in line behind the car. And
	-- whichever way you drive, it never turns more than MAX_FOLD off the car's line.
	local carFwd = if back.Magnitude > 0.01 then -back.Unit else fwd
	local last = tw.lastHitch
	tw.lastHitch = hitch
	if last then
		local moved = (hitch - last) * Vector3.new(1, 0, 1)
		local backing = -moved:Dot(carFwd)
		if backing > 0 then
			fwd = fwd:Lerp(carFwd, math.clamp(backing / reach * 3, 0, 1))
			fwd = if fwd.Magnitude > 0.01 then fwd.Unit else carFwd
		end
	end
	local off = math.acos(math.clamp(fwd:Dot(carFwd), -1, 1))
	if off > MAX_FOLD then
		local sideSign = if carFwd:Cross(fwd).Y >= 0 then 1 else -1
		fwd = (CFrame.fromAxisAngle(Vector3.yAxis, sideSign * MAX_FOLD) * carFwd).Unit
	end
	tw.fwd = fwd
	local c = Vector3.new(hitch.X, 0, hitch.Z) - fwd * reach
	local list = { root :: Instance }
	for _, pl in Players:GetPlayers() do
		if pl.Character then
			table.insert(list, pl.Character)
		end
	end
	rayParams.FilterDescendantsInstances = list
	local gy = groundAt(c.X, hitch.Y, c.Z) or (hitch.Y - 1.1)
	local pos = Vector3.new(c.X, gy, c.Z)
	tw.at = pos
	-- (CFrame.lookAt points -Z at the target: the model's front, +Z, points along fwd.)
	tw.car:PivotTo(CFrame.lookAt(pos, pos - fwd))
	-- The A-frame bar from the towed car's nose to the hitch.
	local nose = pos + fwd * (tw.len / 2 - 0.3) + Vector3.new(0, 1.1, 0)
	local side = fwd:Cross(Vector3.yAxis)
	for i, b in tw.bar do
		local from = nose + side * (if i == 1 then 1 else -1)
		local span = hitch - from
		b.Size = Vector3.new(0.28, 0.28, math.max(0.2, span.Magnitude))
		b.CFrame = CFrame.lookAt(from + span / 2, hitch)
	end
end

-- ---- Guiding ----------------------------------------------------------------------------------

local home: { anchor: Part, gui: BillboardGui, distance: TextLabel, beam: Beam }? = nil

-- Points the way to this week's slot i (Rusty's menu: a tile tapped), or nothing.
function BarnFinds.guide(i: number?)
	guided = i
end
function BarnFinds.guided(): number?
	return guided
end

-- The middle of the player's own town, or nil (server/World's plot markers).
local function ownTown(): Vector3?
	local world = workspace:FindFirstChild("World")
	local plots = world and world:FindFirstChild("Plots")
	if not plots then
		return nil
	end
	for _, m in plots:GetChildren() do
		if m:GetAttribute("Owner") == player.UserId then
			local o = m:GetAttribute("Origin")
			if typeof(o) == "Vector3" then
				return o
			end
		end
	end
	return nil
end

local function distanceText(d: number): string
	return if d >= 1000 then string.format("%.1fK", d / 1000) else tostring(math.floor(d / 10 + 0.5) * 10)
end

-- ---- Words ------------------------------------------------------------------------------------

BarnFinds.WHY = {
	seated = "Get out of your car to pull the tarp!",
	far = "Get closer to the car.",
	got = "You've towed this one home already. New finds come on Monday!",
	towing = "It's already hooked on. Drive it home!",
	["towing other"] = "You're towing a car already. Take it home first!",
	full = "Rusty's lot is full! Restore or scrap a car first.",
	["town not loaded"] = "Your town is still loading. Try again in a moment.",
	busy = "Try again in a moment.",
	["slow down"] = "Try again in a moment.",
	gone = "This car has moved on. New finds come on Monday!",
}
BarnFinds.DROPPED = {
	warp = "Your barn find rolled back to its barn. Drive it home without warping!",
	car = "Your barn find went back to its barn. Tow it home with one car.",
	["let go"] = "You let your barn find go. It's back in its barn.",
}

-- ---- Starting ---------------------------------------------------------------------------------

-- Opens this week's slot i's doors on this screen (its "Open" prompt).
function BarnFinds.open(i: number)
	local w = BarnFinds.week()
	if opened[keyOf(w, i)] then
		return
	end
	opened[keyOf(w, i)] = true
	local slot = Barn.slot(w, i)
	if slot then
		Sfx.rescue.clunk()
		dust(Vector3.new(slot.door[1], slot.door[2] + 1, slot.door[3]), 10)
	end
end

-- Starts it all once the HUD is up. on.found(result) once the tarp is off; on.home(result) once a
-- car is towed home (Popups/BarnFinds shows the cards).
function BarnFinds.start(ctx: any, on: { found: (any) -> (), home: (any) -> () })
	local function say(text: string)
		if ctx.toast then
			ctx.toast(text)
		end
	end
	local folder = Instance.new("Folder")
	folder.Name = "BarnFindsView"
	folder.Parent = workspace
	root = folder
	local function fire()
		changedEvent:Fire()
	end
	player:GetAttributeChangedSignal("Barn"):Connect(fire)
	player:GetAttributeChangedSignal("BarnTow"):Connect(fire)

	local remote = ReplicatedStorage:WaitForChild("BarnFinds", math.huge) :: RemoteEvent
	remote.OnClientEvent:Connect(function(op: string, payload: any)
		if op == "found" or op == "home" then
			local ok, result = pcall(function()
				return HttpService:JSONDecode(payload)
			end)
			if not ok or type(result) ~= "table" then
				return
			end
			if op == "found" then
				local v = views[result.slot]
				pulled[keyOf(BarnFinds.week(), result.slot)] = os.clock()
				if v then
					pullTarp(v)
				end
				Sfx.rescue.reveal(result.rarity)
				guided = nil
				task.delay(0.9, function()
					on.found(result)
				end)
			else
				Sfx.rescue.home()
				on.home(result)
			end
			fire()
		elseif op == "no" and type(payload) == "string" then
			say(BarnFinds.WHY[payload] or "That didn't work. Try again.")
		elseif op == "dropped" and type(payload) == "string" then
			say(BarnFinds.DROPPED[payload] or BarnFinds.DROPPED["let go"])
			fire()
		end
	end)

	-- Opening a barn's doors (this screen only: everyone opens their own).
	ProximityPromptService.PromptTriggered:Connect(function(p: ProximityPrompt)
		if p.Name ~= OPEN_PROMPT or not p.Parent then
			return
		end
		local i = p.Parent:GetAttribute("Slot")
		if type(i) == "number" then
			BarnFinds.open(i)
		end
	end)

	-- Whether slot's doors stand shut now on this screen.
	local function shut(w: number, slot: any): boolean
		return not opened[keyOf(w, slot.slot)] and not Barn.has(BarnFinds.record(), w, slot.slot) and BarnFinds.towing() ~= slot.slot
	end

	-- The doors of every tagged model this week, eased to where they should be; the wheelbarrow
	-- moved out of a barn with a car in it. Done for new models as they're built, and each look.
	local hidden: { [Model]: boolean } = setmetatable({}, { __mode = "k" }) :: any
	local bySlotTag: { [string]: any } = {}
	local bagWeek: number? = nil
	local function slotFor(tag: string): any
		local w = BarnFinds.week()
		if bagWeek ~= w then
			bagWeek = w
			table.clear(bySlotTag)
			for _, s in Barn.slots(w) do
				bySlotTag[tagOf(s)] = s
			end
		end
		return bySlotTag[tag]
	end
	local function doorsFor(model: Model, frame: CFrame, slot: any): Doors
		local d = doorsOf[model]
		if not d then
			d = findDoors(model, frame, slot)
			doorsOf[model] = d
		end
		return d :: Doors
	end
	local function easeDoors(dt: number)
		local w = BarnFinds.week()
		for tag, live in Farmland.live do
			local slot = slotFor(tag)
			local near = live.near
			if near and near.Parent then
				local d = doorsOf[near]
				if slot or (d and d.k > 0) then
					d = d or doorsFor(near, live.frame, slot)
					local want = if slot and shut(w, slot) then 1 else 0
					local dd = d :: Doors
					if dd.k ~= want then
						-- (A model just built is put shut at once; opening eases over a second.)
						local k = if dt <= 0 then want else dd.k + math.clamp(want - dd.k, -dt / 1.1, dt / 1.1)
						placeDoors(dd, k)
					end
				end
			end
			local fine = live.fine
			if fine and fine.Parent and slot and slot.kind == "barn" and not hidden[fine] then
				hidden[fine] = true
				for _, part in fine:GetChildren() do
					if part:IsA("BasePart") and Barn.MOVE_ASIDE[part.Name] then
						part.LocalTransparencyModifier = 1
						part.CanCollide = false
					end
				end
			elseif fine and fine.Parent and not slot and hidden[fine] then
				hidden[fine] = nil
				for _, part in fine:GetChildren() do
					if part:IsA("BasePart") and Barn.MOVE_ASIDE[part.Name] then
						part.LocalTransparencyModifier = 0
					end
				end
			end
		end
	end
	Farmland.built = function(tag: string, lod: string, model: Model, frame: CFrame)
		local slot = slotFor(tag)
		if lod == "near" and slot and shut(BarnFinds.week(), slot) then
			placeDoors(doorsFor(model, frame, slot), 1)
		end
	end
	easeDoors(0)

	local function feet(): (Vector3?, boolean)
		local character = player.Character
		local hrp = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local hum = character and character:FindFirstChildOfClass("Humanoid")
		if not hrp or not hum then
			return nil, false
		end
		return hrp.CFrame.Position - Vector3.new(0, 3, 0), hum.Sit or hum.SeatPart ~= nil or player:GetAttribute("Driving") == true
	end

	local acc = 0
	local hinted = -1
	RunService.Heartbeat:Connect(function(dt: number)
		local w = BarnFinds.week()
		if w ~= viewWeek then
			viewWeek = w
			clearViews()
			guided = nil
			fire()
		end
		local rec = BarnFinds.record()
		local towing = BarnFinds.towing()
		local pos, seated = feet()
		local cam = workspace.CurrentCamera
		local eye = if cam then cam.CFrame.Position else pos
		easeDoors(dt)
		CarDrive.speedScale = if towing then Barn.TOW_SPEED else 1

		-- The week's six: what's drawn at each, the prompts, the markers.
		local tarps = workspace:FindFirstChild("BarnFinds")
		for _, slot in Barn.slots(w) do
			local i = slot.slot
			local got = Barn.has(rec, w, i)
			local d = if eye then (Vector3.new(slot.x, slot.y, slot.z) - eye).Magnitude else math.huge
			local v = views[i]
			if d < DRAW or (v and d < DRAW + 60) or guided == i then
				v = v or viewFor(w, slot)
				local vv = v :: View
				local justPulled = os.clock() - (pulled[keyOf(w, i)] or -99) < 4
				local want = if got then "pile" elseif towing == i or justPulled then (if seated and towing == i then "gone" else "revealed") else "tarp"
				if d > DRAW + 60 then
					want = "none"
				end
				if vv.state == "revealed" and want == "gone" then
					dust(Vector3.new(slot.x, slot.y + 1, slot.z), 9)
				end
				setState(vv, want)
				local feetD = if pos then (pos - Vector3.new(slot.x, slot.y, slot.z)).Magnitude else math.huge
				local key = keyOf(w, i)
				vv.prompt.Enabled = pos ~= nil and not seated and not got and towing ~= i and not opened[key] and feetD < 40
				-- The marker: the barn picked in the menu, or any not found yet nearby, until you're
				-- right there.
				local show = not got and towing ~= i and (guided == i or d < Barn.NEARBY) and feetD > 30
				vv.marker.Enabled = show
				-- (The tall beam only for the barn picked in the menu, and not once you're close:
				-- it would stand up through the barn's middle.)
				vv.beam.Enabled = show and guided == i and feetD > 60
				-- The lantern's lit once its doors are open (yours, or a find already towed home).
				vv.lamp.Enabled = got or opened[key] == true
				if show then
					vv.distance.Text = distanceText(feetD)
				end
				-- The server's tarp prompt: on foot, doors open, not found, not towing.
				local part = tarps and tarps:FindFirstChild(`BarnFind{i}`)
				local tp = part and part:FindFirstChild("BarnTarp") :: ProximityPrompt?
				if tp then
					tp.Enabled = pos ~= nil and not seated and not got and towing == nil and opened[key] == true
				end
			elseif v then
				v.folder:Destroy()
				views[i] = nil
			end
		end

		-- Every player's towed car behind their car.
		for _, p in Players:GetPlayers() do
			local tw, slotI, model = Barn.readTow(p:GetAttribute("BarnTow"))
			local car = p.Character and p.Character:FindFirstChild("Car")
			local driving = p:GetAttribute("Driving") == true
			if tw == w and slotI and model and car and car:IsA("Model") and driving then
				local far = eye and (carPivot(car).Position - eye).Magnitude > 700
				if far then
					dropTow(p)
				else
					stepTow(p, model, car)
				end
			elseif tows[p] then
				dropTow(p)
			end
		end
		for p in tows do
			if not p.Parent then
				dropTow(p)
			end
		end

		acc += dt
		if acc < 0.5 then
			return
		end
		acc = 0
		-- Towing: a beam over your town.
		local town = if towing then ownTown() else nil
		if town and pos then
			if not home then
				local anchor, gui, dist, beam = marker(folder, town + Vector3.new(0, 4, 0), "🏠", hex("#66bb6a"))
				home = { anchor = anchor, gui = gui, distance = dist, beam = beam }
			end
			local h = home :: any
			h.anchor.CFrame = CFrame.new(town + Vector3.new(0, 4, 0))
			h.gui.Enabled = true
			h.beam.Enabled = true
			h.distance.Text = distanceText((town - pos).Magnitude)
		elseif home then
			home.anchor:Destroy()
			home = nil
		end
		if towing and seated and hinted ~= w * 10 + towing then
			hinted = w * 10 + towing
			say("Tow it home to your town! 🏠")
		end
		-- The first time near one each week: its title.
		-- (Not across a race: the next time by.)
		if pos and not RaceLock.active() then
			for _, slot in Barn.slots(w) do
				local key = keyOf(w, slot.slot)
				if not told[key] and not Barn.has(rec, w, slot.slot) and towing ~= slot.slot then
					local d = (Vector3.new(slot.x, 0, slot.z) - Vector3.new(pos.X, 0, pos.Z)).Magnitude
					if d < Barn.NEARBY then
						told[key] = true
						PlaceBanner.show("Barn find nearby!", if slot.kind == "shed" then "In an old shed in the woods" else "Open the old barn's doors", if slot.kind == "shed" then "🌲" else "🏚️")
					end
				end
			end
		end
	end)
	Players.PlayerRemoving:Connect(dropTow)
end

return BarnFinds
