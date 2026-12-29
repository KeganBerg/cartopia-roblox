--!strict
-- The driver's door of the car you're getting in or out of, swinging open and shut (client/GetIn).
--
-- A car is drawn whole: its door is part of its body until someone uses it. Then the parts it's cut
-- from are hidden and the car with the door out of it ("shell:<car>") and the door itself
-- ("door:<car>", tools/models/doors.mjs) stand in their place, in the same paint, skins and all,
-- until the door's shut again. They follow whichever model is the car just then: the parked one,
-- the driver's own copy once they're in it (client/CarDrive), and the parked one it leaves behind.
--
-- Looks only: nobody waits for it. A car driven off has its door pulled shut on the way.

local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Models = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Models")
local Builder = require(Models:WaitForChild("Builder")) :: any
local Catalog = require(Models:WaitForChild("Catalog")) :: any
local Swing = require(ReplicatedStorage.Shared:WaitForChild("DoorSwing")) :: any

type Entry = { side: number, hinge: Vector3, back: number, cut: { number }, door: { number }, shell: { number }, panels: any }
type Piece = { part: BasePart, at: CFrame }
type Open = {
	id: string,
	entry: Entry,
	folder: Model,
	door: { Piece },
	shell: { Piece },
	car: Model?, -- the car it's on now
	hidden: { Instance }, -- that car's parts it stands in for
	ref: BasePart?, -- one of them, which the rest is placed by
	refAt: CFrame, -- (where that one stands in the car, at the car's size)
	size: number, -- the car's size (1: as the model build made it)
	swing: any,
	base: CFrame?, -- where the car last stood
	cover: number, -- seconds left of the pieces standing over the whole car, before it's hidden
	lost: number, -- since when it's had no car (os.clock()), or 0
}

local CarDoor = {}

-- Roblox only fetches a shape the first time it's drawn, a moment later than asked: the pieces stand over the
-- whole car this long before it's hidden, or its body blinks out.
local COVER = 0.12

-- How the shapes are drawn once before they're needed: "" (they aren't), "view", "ghost" or "apart".
CarDoor.WARM = ""

-- The one switch for all of it: off, the cars get in and out without a door (as they do while a door's shapes
-- aren't in yet).
CarDoor.ON = true

-- A latch letting go, and the soft thump of the door meeting its frame: quiet, under everything else.
local function sound(speed: number, volume: number)
	pcall(function()
		(require(script.Parent.Sounds.Sfx) :: any).play("rescue-clunk", { speed = speed, volume = volume })
	end)
end

-- Called as the door shuts (client/CarDrive rocks the car).
CarDoor.onShut = nil :: ((side: number) -> ())?

local now: Open? = nil
local lastSide = 1

local function entryOf(id: any): Entry?
	local all = Catalog.DOORS
	return if type(id) == "string" and type(all) == "table" then all[id] else nil
end

-- Draws models for a second where nobody sees them, so their shapes are on the graphics card by the time they're
-- wanted: Roblox leaves out everything drawn along with a new shape until that's in.
local function drawOnce(models: { Model })
	local camera = workspace.CurrentCamera
	if CarDoor.WARM == "view" then
		local gui = Instance.new("ScreenGui")
		gui.Name, gui.ResetOnSpawn = "CarDoorShapes", false
		local frame = Instance.new("ViewportFrame")
		frame.Size, frame.BackgroundTransparency, frame.ImageTransparency = UDim2.fromOffset(48, 48), 1, 0.98
		local eye = Instance.new("Camera")
		eye.CFrame = CFrame.lookAt(Vector3.new(14, 8, 18), Vector3.zero)
		eye.Parent = frame
		frame.CurrentCamera = eye
		frame.Parent = gui
		for _, m in models do
			m.Parent = frame
		end
		gui.Parent = Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
		task.wait(1)
		gui:Destroy()
	elseif CarDoor.WARM == "ghost" then
		for _, m in models do
			for _, d in m:GetDescendants() do
				if d:IsA("BasePart") then
					d.Anchored, d.CanCollide, d.CanQuery, d.CanTouch, d.CastShadow = true, false, false, false, false
					d.LocalTransparencyModifier = 0.985
				end
			end
			m.Parent = workspace
		end
		local t0 = os.clock()
		while os.clock() - t0 < 1 do
			for _, m in models do
				m:PivotTo(camera.CFrame * CFrame.new(0, 8, -45))
			end
			RunService.RenderStepped:Wait()
		end
	end
end

local warm: { [string]: boolean } = {} -- each car's door shapes: being fetched (false), fetched (true)

-- Whether a car has a door to open, all its shapes in and fetched. (The server loads them as you walk
-- up: server/GetIn "door". The first time they're all in, this sets about fetching them.)
function CarDoor.ready(id: any): boolean
	if not CarDoor.has(id) then
		return false
	end
	if warm[id] ~= nil then
		return warm[id]
	end
	local names = {}
	for _, name in { `door:{id}`, `shell:{id}`, `door:{id}:panels`, `shell:{id}:panels` } do
		if not Builder.complete(name) then
			return false
		end
		if Catalog.MODELS[name] then
			table.insert(names, name)
		end
	end
	warm[id] = false
	task.spawn(function()
		pcall(function()
			local models = {}
			for _, name in names do
				table.insert(models, Builder.build(name))
			end
			ContentProvider:PreloadAsync(models)
			drawOnce(models)
			for _, m in models do
				m:Destroy()
			end
		end)
		warm[id] = true
	end)
	return warm[id]
end

function CarDoor.has(id: any): boolean
	return CarDoor.ON and entryOf(id) ~= nil
end

-- What a door's put together from on this very car: its parts that are hidden, and each piece of the
-- door and of the car without it, with the part it takes its paint from.
type Bit = { spec: any, from: BasePart?, fromSpec: any }
type Plan = { hide: { BasePart }, door: { Bit }, shell: { Bit }, ref: BasePart, refSpec: any }

local function numbered(folder: Instance?, i: number): BasePart?
	local p = folder and folder:FindFirstChild(tostring(i))
	return if p and p:IsA("BasePart") then p else nil
end

-- nil for a car whose paint isn't its own any more (a wing or a hood that came with new bodywork):
-- it keeps its door shut.
local function planFor(car: Model, id: string, entry: Entry): Plan?
	local stock = Catalog.MODELS[id]
	if not stock then
		return nil
	end
	local plan = { hide = {}, door = {}, shell = {} } :: any
	local from: { [number]: BasePart } = {}
	local paint: { [number]: boolean } = {}
	local folder = car:FindFirstChild("Panels")
	if folder then
		for _, i in (Catalog.PANEL_DROPS or {})[id] or {} do
			paint[i] = true
		end
	end
	-- (An exhaust or a body kit redraws a car's trim without the piece it replaces: that part's
	-- hidden in its place.)
	local standIns: { [number]: BasePart } = {}
	for _, d in car:GetDescendants() do
		local i = d:GetAttribute("For")
		if type(i) == "number" and d:IsA("BasePart") then
			standIns[i] = d
		end
	end
	for _, i in entry.cut do
		if paint[i] then
			continue
		end
		local p = numbered(car, i)
		if not p then
			p = standIns[i]
			if not p or p:GetAttribute("Paint") then
				return nil
			end
		elseif not plan.ref then
			plan.ref, plan.refSpec = p, stock[i]
		end
		from[i] = p :: BasePart
		table.insert(plan.hide, p)
	end
	local function add(name: string, sources: { number }, list: { Bit })
		for k, spec in Catalog.MODELS[name] or {} do
			local i = sources[k]
			if not paint[i] then
				table.insert(list, { spec = spec, from = from[i], fromSpec = stock[i], name = name, k = k } :: any)
			end
		end
	end
	add(`door:{id}`, entry.door, plan.door)
	add(`shell:{id}`, entry.shell, plan.shell)
	if folder then
		local own = entry.panels
		if not own then
			return nil
		end
		local zones: { [string]: { [number]: BasePart } } = {}
		for _, p in folder:GetChildren() do
			local z, i = p:GetAttribute("Panel"), tonumber(p.Name)
			if type(z) == "string" and i and p:IsA("BasePart") then
				zones[z] = zones[z] or {}
				zones[z][i] = p
			end
		end
		for _, c in own.cut do
			local p = zones[c[1]] and zones[c[1]][c[2]]
			if not p then
				return nil
			end
			table.insert(plan.hide, p)
			if not plan.ref then
				plan.ref, plan.refSpec = p, Catalog.MODELS[`panel:{id}:{c[1]}`][c[2]]
			end
		end
		for _, list in { "door", "shell" } do
			local name = `{list}:{id}:panels`
			for k, spec in Catalog.MODELS[name] or {} do
				local c = own[list][k]
				table.insert(plan[list], { spec = spec, from = zones[c[1]][c[2]], fromSpec = Catalog.MODELS[`panel:{id}:{c[1]}`][c[2]], name = name, k = k })
			end
		end
	end
	return if plan.ref then plan else nil
end

-- A tile laid on a part starts at the corner of the part's own box, so on a piece of it the same
-- tile has to be slid along to carry on where the whole one had it.
local SPAN: { [Enum.NormalId]: (Vector3) -> (number, number) } = {
	[Enum.NormalId.Front] = function(v)
		return v.X, v.Y
	end,
	[Enum.NormalId.Back] = function(v)
		return -v.X, v.Y
	end,
	[Enum.NormalId.Left] = function(v)
		return -v.Z, v.Y
	end,
	[Enum.NormalId.Right] = function(v)
		return v.Z, v.Y
	end,
	[Enum.NormalId.Top] = function(v)
		return -v.X, v.Z
	end,
	[Enum.NormalId.Bottom] = function(v)
		return -v.X, -v.Z
	end,
}
local function corner(face: Enum.NormalId, middle: Vector3, size: Vector3): (number, number)
	local u, v = SPAN[face](middle)
	local w, h = SPAN[face](size)
	return u + math.abs(w) / 2, v + math.abs(h) / 2
end

-- Paints a piece as the part it's from is painted now.
local function dress(piece: BasePart, from: BasePart, offset: CFrame)
	piece.Color = from.Color
	piece.Material = from.Material
	piece.MaterialVariant = from.MaterialVariant
	piece.Reflectance = from.Reflectance
	piece.Transparency = from.Transparency
	for _, d in from:GetChildren() do
		if d:IsA("Texture") then
			local t = d:Clone()
			local pu, pv = corner(t.Face, offset.Position, piece.Size)
			local fu, fv = corner(t.Face, Vector3.zero, from.Size)
			t.OffsetStudsU += fu - pu
			t.OffsetStudsV += fv - pv
			t.LocalTransparencyModifier = 0
			t.Parent = piece
		end
	end
end

local function letGo(o: Open)
	for _, d in o.hidden do
		(d :: any).LocalTransparencyModifier = 0
	end
	table.clear(o.hidden)
	o.car, o.ref = nil, nil
end

local function drop()
	local o = now
	if o then
		now = nil
		letGo(o)
		o.folder:Destroy()
	end
end

-- (Roblox's glTF import turns a mesh half round about Y; Builder's makePart turns the part back, so its
-- CFrame is half a turn from where Catalog.MODELS says. The stand-in box for a mesh that isn't in isn't.)
local HALF = CFrame.Angles(0, math.pi, 0)
local function turned(cf: CFrame, part: BasePart?): CFrame
	return if part and part:IsA("MeshPart") then cf * HALF else cf
end

-- Puts the door on a model of the car (or moves it there from another).
local function hang(o: Open, car: Model): boolean
	if o.car == car then
		return true
	end
	local plan = planFor(car, o.id, o.entry)
	if not plan then
		return false
	end
	letGo(o)
	for _, d in o.folder:GetChildren() do
		if d:IsA("BasePart") then
			d:Destroy()
		end
	end
	o.door, o.shell = {}, {}
	local size = plan.ref.Size.X / plan.refSpec[9]
	local function at(p: any): CFrame
		return CFrame.new(p[2] * size, p[3] * size, p[4] * size, p[5], p[6], p[7], p[8])
	end
	local built: { [string]: Model } = {}
	for _, pair in { { plan.door, o.door }, { plan.shell, o.shell } } :: { any } do
		for _, bit in pair[1] do
			local model = built[bit.name] or Builder.build(bit.name)
			built[bit.name] = model
			local part = numbered(model, bit.k)
			if not part then
				continue
			end
			part.Anchored = true
			part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
			part.Size = Vector3.new(bit.spec[9], bit.spec[10], bit.spec[11]) * size
			local piece = { part = part, at = turned(at(bit.spec), part) }
			if bit.from then
				dress(part, bit.from, turned(at(bit.fromSpec), bit.from):ToObjectSpace(piece.at))
			end
			part.Parent = o.folder
			table.insert(pair[2], piece)
		end
	end
	for _, m in built do
		m:Destroy()
	end
	o.car, o.ref, o.refAt, o.size = car, plan.ref, turned(at(plan.refSpec), plan.ref), size
	for _, p in plan.hide do
		table.insert(o.hidden, p)
		for _, d in p:GetChildren() do
			if d:IsA("Decal") then
				table.insert(o.hidden, d)
			end
		end
	end
	return true
end

-- Where the car is just now, whatever moved it: from one of its own parts.
local function draw(o: Open)
	local ref = o.ref
	if ref and o.car and o.car.Parent then
		o.base = ref.CFrame * o.refAt:Inverse()
	end
	-- (Between the parked car and the driver's own copy of it, or the other way round, it stays put.)
	local base = o.base
	if not base then
		return
	end
	local covering = o.cover > 0
	local pin = CFrame.new(o.entry.hinge * o.size)
	local open = base * pin * CFrame.Angles(0, Swing.angle(o.swing) * -o.entry.side, 0) * pin:Inverse()
	local parts: { BasePart }, cfs: { CFrame } = {}, {}
	for _, p in o.shell do
		table.insert(parts, p.part)
		table.insert(cfs, base * p.at)
		p.part.LocalTransparencyModifier = if covering and p.part.Transparency > 0.05 then 0.97 else 0
	end
	for _, p in o.door do
		table.insert(parts, p.part)
		table.insert(cfs, open * p.at)
		p.part.LocalTransparencyModifier = if covering and p.part.Transparency > 0.05 then 0.97 else 0
	end
	workspace:BulkMoveTo(parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
	for _, d in o.hidden do
		(d :: any).LocalTransparencyModifier = if covering then 0 else 1
	end
end

local function step(dt: number)
	local o = now
	if not o then
		return
	end
	local shut = false
	local here = o.car ~= nil and o.car.Parent ~= nil
	if o.cover > 0 and here then
		o.cover -= dt
	else
		o.cover = 0
		shut = Swing.step(o.swing, dt)
	end
	if here then
		o.lost = 0
	elseif o.lost == 0 then
		o.lost = os.clock()
	elseif os.clock() - o.lost > 1.5 then
		drop()
		return
	end
	if shut then
		local side = o.entry.side
		drop()
		sound(0.95, 0.3)
		if CarDoor.onShut then
			CarDoor.onShut(side)
		end
		return
	end
	draw(o)
end

-- Swings the door of `car` (a model of car `id`) open. Does nothing for a car with no door to open.
function CarDoor.open(car: Model, id: any)
	local entry = entryOf(id)
	if not entry or not CarDoor.ready(id) then
		return
	end
	if now and now.id == id and hang(now, car) then
		Swing.open(now.swing)
		return
	end
	drop()
	local folder = Instance.new("Model")
	folder.Name = "CarDoor"
	if CarDoor.WARM == "apart" then
		-- (Roblox draws what's in a model with a Humanoid on its own, apart from what's round it.)
		local h = Instance.new("Humanoid")
		h.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		h.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
		h.Parent = folder
	end
	local o: Open = { id = id, entry = entry, folder = folder, door = {}, shell = {}, car = nil, hidden = {}, ref = nil, refAt = CFrame.identity, size = 1, swing = Swing.new(), base = nil, cover = if CarDoor.WARM == "view" or CarDoor.WARM == "ghost" then 0 else COVER, lost = 0 }
	if not hang(o, car) then
		folder:Destroy()
		return
	end
	now = o
	lastSide = entry.side
	sound(1.8, 0.14)
	Swing.open(o.swing)
	draw(o)
	folder.Parent = workspace
end

-- `car` is about to go (or be put away): if the door's on it, the car stays drawn where it stands till `ride` says
-- which model it is next.
function CarDoor.hold(car: Model)
	if now and now.car == car then
		draw(now)
		letGo(now)
	end
end

-- The car's drawn by another model now.
function CarDoor.ride(car: Model, id: any)
	local o = now
	if not o then
		return
	end
	if o.id ~= id or not hang(o, car) then
		drop()
		return
	end
	draw(o)
end

-- Shuts it, `wait` seconds from now.
function CarDoor.shut(wait: number?)
	if now then
		Swing.shut(now.swing, wait or 0)
	end
end

-- Which side the open door's on, in the car's own frame (1: +X, the left of a car facing +Z).
function CarDoor.side(): number
	return if now then now.entry.side else lastSide
end

function CarDoor.isOpen(): boolean
	return now ~= nil
end

CarDoor._step = step

function CarDoor.start()
	-- (After the car itself has been moved this frame: client/CarDrive runs just after the camera.)
	RunService:BindToRenderStep("CarDoor", Enum.RenderPriority.Camera.Value + 5, step)
end

return CarDoor
