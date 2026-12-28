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

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Models = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Models")
local Builder = require(Models:WaitForChild("Builder")) :: any
local Catalog = require(Models:WaitForChild("Catalog")) :: any
local Swing = require(ReplicatedStorage.Shared:WaitForChild("DoorSwing")) :: any

type Entry = { side: number, hinge: Vector3, back: number, cut: { number }, door: { number }, shell: { number } }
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
	swing: any,
	lost: number, -- since when it's had no car (os.clock()), or 0
}

local CarDoor = {}

-- Called as the door shuts (client/CarDrive rocks the car).
CarDoor.onShut = nil :: ((side: number) -> ())?

local now: Open? = nil
local lastSide = 1

local function entryOf(id: any): Entry?
	local all = Catalog.DOORS
	return if type(id) == "string" and type(all) == "table" then all[id] else nil
end

-- Whether a car has a door to open, all its shapes in. (The server loads them as you walk up:
-- server/GetIn "door".)
function CarDoor.ready(id: any): boolean
	return entryOf(id) ~= nil and Builder.complete(`door:{id}`) and Builder.complete(`shell:{id}`)
end

function CarDoor.has(id: any): boolean
	return entryOf(id) ~= nil
end

-- The car's own parts the door's cut from, if it still has every one (a mod or custom paint panels
-- may have taken some away and drawn others: that car keeps its door shut).
local function cutParts(car: Model, entry: Entry): { [number]: BasePart }?
	local out: { [number]: BasePart } = {}
	for _, i in entry.cut do
		local p = car:FindFirstChild(tostring(i))
		if not (p and p:IsA("BasePart")) then
			return nil
		end
		out[i] = p
	end
	return out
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

-- Puts the door on a model of the car (or moves it there from another).
local function hang(o: Open, car: Model): boolean
	local cut = cutParts(car, o.entry)
	local stock = Catalog.MODELS[o.id]
	if not cut or not stock then
		return false
	end
	if o.car == car then
		return true
	end
	letGo(o)
	local i = o.entry.cut[1]
	local ref = cut[i]
	local spec = stock[i]
	local size = ref.Size.X / spec[9]
	local function at(p: any): CFrame
		return CFrame.new(p[2] * size, p[3] * size, p[4] * size, p[5], p[6], p[7], p[8])
	end
	local function set(name: string, from: { number }, pieces: { Piece })
		for k, p in Catalog.MODELS[name] do
			local piece = pieces[k]
			piece.part.Size = Vector3.new(p[9], p[10], p[11]) * size
			piece.at = at(p)
			piece.part:ClearAllChildren()
			local source = cut[from[k]]
			if source then
				dress(piece.part, source, at(stock[from[k]]):ToObjectSpace(piece.at))
			end
		end
	end
	set(`door:{o.id}`, o.entry.door, o.door)
	set(`shell:{o.id}`, o.entry.shell, o.shell)
	o.car, o.ref, o.refAt = car, ref, at(spec)
	for _, p in cut do
		table.insert(o.hidden, p)
		for _, d in p:GetChildren() do
			if d:IsA("Decal") then
				table.insert(o.hidden, d)
			end
		end
	end
	return true
end

local function pieces(name: string, folder: Model): { Piece }?
	local built = Builder.build(name) :: Model?
	if not built then
		return nil
	end
	local out: { Piece } = {}
	for k in Catalog.MODELS[name] do
		local p = built:FindFirstChild(tostring(k))
		if not (p and p:IsA("BasePart")) then
			built:Destroy()
			return nil
		end
		p.Anchored = true
		p.CanCollide, p.CanQuery, p.CanTouch = false, false, false
		out[k] = { part = p, at = CFrame.identity }
	end
	built.Parent = folder
	return out
end

-- Where the car is just now, whatever moved it: from one of its own parts.
local function draw(o: Open)
	local ref = o.ref
	local gone = not ref or not (o.car and o.car.Parent)
	if gone then
		-- (Between the parked car and the driver's own copy of it, or the other way round.)
		for _, list in { o.door, o.shell } do
			for _, p in list do
				p.part.LocalTransparencyModifier = 1
			end
		end
		return
	end
	local base = (ref :: BasePart).CFrame * o.refAt:Inverse()
	local size = (ref :: BasePart).Size.X / Catalog.MODELS[o.id][o.entry.cut[1]][9]
	local pin = CFrame.new(o.entry.hinge * size)
	local open = base * pin * CFrame.Angles(0, Swing.angle(o.swing) * -o.entry.side, 0) * pin:Inverse()
	local parts: { BasePart }, cfs: { CFrame } = {}, {}
	for _, p in o.shell do
		table.insert(parts, p.part)
		table.insert(cfs, base * p.at)
		p.part.LocalTransparencyModifier = 0
	end
	for _, p in o.door do
		table.insert(parts, p.part)
		table.insert(cfs, open * p.at)
		p.part.LocalTransparencyModifier = 0
	end
	workspace:BulkMoveTo(parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
	for _, d in o.hidden do
		(d :: any).LocalTransparencyModifier = 1
	end
end

local function step(dt: number)
	local o = now
	if not o then
		return
	end
	local shut = Swing.step(o.swing, dt)
	if o.car and o.car.Parent then
		o.lost = 0
	elseif o.lost == 0 then
		o.lost = os.clock()
	elseif os.clock() - o.lost > 2 then
		drop()
		return
	end
	if shut then
		local side = o.entry.side
		drop()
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
	if not cutParts(car, entry) then
		return
	end
	local folder = Instance.new("Model")
	folder.Name = "CarDoor"
	local door, shell = pieces(`door:{id}`, folder), pieces(`shell:{id}`, folder)
	if not (door and shell) then
		folder:Destroy()
		return
	end
	local o: Open = { id = id, entry = entry, folder = folder, door = door, shell = shell, car = nil, hidden = {}, ref = nil, refAt = CFrame.identity, swing = Swing.new(), lost = 0 }
	if not hang(o, car) then
		folder:Destroy()
		return
	end
	now = o
	lastSide = entry.side
	Swing.open(o.swing)
	draw(o)
	folder.Parent = workspace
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
