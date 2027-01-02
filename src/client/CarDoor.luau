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
--
-- Other players' doors too, as you see them get in and out (client/OtherCars): CarDoor.other.

local ContentProvider = game:GetService("ContentProvider")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Models = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Models")
local Builder = require(Models:WaitForChild("Builder")) :: any
local Catalog = require(Models:WaitForChild("Catalog")) :: any
local Swing = require(ReplicatedStorage.Shared:WaitForChild("DoorSwing")) :: any

type Entry = { car: string?, leaves: { number }?, side: number, lid: boolean?, hinge: Vector3, back: number, cut: { number }, door: { number }, shell: { number }, panels: any }
type Piece = { part: BasePart, at: CFrame, from: BasePart?, shade: boolean, tiles: { Texture } }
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
	near: boolean, -- put up and unseen: nobody's opened it yet
	up: number, -- since when its pieces have stood there (os.clock())
	cover: number, -- seconds left of the pieces standing over the whole car, before it's hidden
	key: string, -- which pieces they are
	lost: number, -- since when it's had no car (os.clock()), or 0
	loud: number, -- how loud its latch is (another player's: further off)
}

local CarDoor = {}

-- A new part takes Roblox up to a third of a second to draw (filmed in Studio 2026-12-29), and a car hidden
-- before that blinks out. So the pieces are put up, unseen, as you come up to the car (`near`), and the car's
-- hidden once they've stood there this long, and drawn over it for at least COVER.
local DRAWN = 0.4
local COVER = 0.1
-- A kind of door nobody's opened yet takes longer still: 0.4 wasn't enough for the first one of a car, and its
-- body was gone for a frame (Studio, 2027-01-01).
local FIRST = 0.7
local drawn: { [string]: boolean } = {}
local UNSEEN = 0.985 -- (see-through enough not to be seen, and still drawn)
-- The windows wait down inside the doors: exactly on the car's own, the two flicker.
local LIFT = 0.85 -- how far a dome lifts, as a share of a door's swing
local PAIR = 1.55 -- how far round each of a pair of back doors goes, as a share of a car door's swing
local SUNK = CFrame.new(0, -1.5, 0)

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
local others: { Open } = {} -- other players'

local function entryOf(id: any): Entry?
	local all = Catalog.DOORS
	return if type(id) == "string" and type(all) == "table" then all[id] else nil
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
			for _, m in models do
				m:Destroy()
			end
		end)
		warm[id] = true
	end)
	return warm[id]
end

-- Asks for a door's shapes (a police car's, an ambulance's: nobody walks up to those to get in). Whether they're in.
local asked: { [string]: boolean } = {}
function CarDoor.fetch(id: string): boolean
	if CarDoor.ready(id) then
		return true
	end
	if CarDoor.has(id) and not asked[id] then
		asked[id] = true
		task.spawn(function()
			pcall(function()
				local folder = ReplicatedStorage:WaitForChild("Cartopia", 30);
				(folder :: any):WaitForChild("GetIn", 30):InvokeServer("door", { model = id })
			end)
		end)
	end
	return false
end

-- Whether its door's a glass dome over the seats.
function CarDoor.lid(id: any): boolean
	local entry = entryOf(id)
	return entry ~= nil and entry.lid == true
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
	-- (`entry.car`: a second door of a car that has one already, a police car's other side.)
	local stock = Catalog.MODELS[entry.car or id]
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

-- Whether a piece still looks like the part it's from (it was painted from it a while ago, maybe).
local function alike(piece: BasePart, from: BasePart?): boolean
	if not from then
		return true
	end
	local function skin(p: BasePart): string
		local t = p:FindFirstChildOfClass("Texture")
		return if t then `{t.Texture} {t.Color3}` else ""
	end
	return piece.Color == from.Color and piece.Material == from.Material and piece.MaterialVariant == from.MaterialVariant and skin(piece) == skin(from)
end

local function letGo(o: Open)
	for _, d in o.hidden do
		(d :: any).LocalTransparencyModifier = 0
	end
	table.clear(o.hidden)
	o.car, o.ref = nil, nil
end

-- How much longer its pieces need before the car can be hidden behind them.
local function cover(o: Open): number
	return math.max(COVER, (if drawn[o.id] then DRAWN else FIRST) - (os.clock() - o.up))
end

local function drop(which: Open?)
	local o = which or now
	if o then
		if os.clock() - o.up > FIRST then
			drawn[o.id] = true
		end
		if o == now then
			now = nil
		else
			local i = table.find(others, o)
			if i then
				table.remove(others, i)
			end
		end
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
	local size = plan.ref.Size.X / plan.refSpec[9]
	local function at(p: any): CFrame
		return CFrame.new(p[2] * size, p[3] * size, p[4] * size, p[5], p[6], p[7], p[8])
	end
	-- (The same car drawn by another model: the pieces that are up already do for it.)
	local names = { string.format("%.4f", size) }
	for _, list in { plan.door, plan.shell } :: { any } do
		for _, bit in list do
			table.insert(names, `{bit.name}/{bit.k}`)
		end
	end
	local key = table.concat(names, " ")
	local same = o.key == key and #o.door == #plan.door and #o.shell == #plan.shell
	for _, pair in { { plan.door, o.door }, { plan.shell, o.shell } } :: { any } do
		for i, bit in pair[1] do
			same = same and alike(pair[2][i].part, bit.from)
		end
	end
	if same then
		for _, pair in { { plan.door, o.door }, { plan.shell, o.shell } } :: { any } do
			for i, bit in pair[1] do
				pair[2][i].from = bit.from
			end
		end
	else
		o.folder:ClearAllChildren()
		o.door, o.shell, o.key, o.up = {}, {}, key, os.clock()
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
				local piece: Piece = { part = part, at = turned(at(bit.spec), part), from = bit.from, shade = part.CastShadow, tiles = {} }
				if bit.from then
					dress(part, bit.from, turned(at(bit.fromSpec), bit.from):ToObjectSpace(piece.at))
				end
				for _, d in part:GetChildren() do
					if d:IsA("Texture") then
						table.insert(piece.tiles, d)
					end
				end
				part.Parent = o.folder
				table.insert(pair[2], piece)
			end
		end
		for _, m in built do
			m:Destroy()
		end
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
	local pin = CFrame.new(o.entry.hinge * o.size)
	local angle = Swing.angle(o.swing)
	-- (A glass dome lifts up and back instead.)
	local turn = if o.entry.lid then CFrame.Angles(-angle * LIFT, 0, 0) else CFrame.Angles(0, angle * -o.entry.side, 0)
	local open = base * pin * turn * pin:Inverse()
	-- (A pair of doors, an ambulance's: each swings out its own way, further round than a car's.)
	local leaves, pair = o.entry.leaves, nil :: { [number]: CFrame }?
	if leaves then
		pair = {}
		for _, way in { 1, -1 } do
			local hinge = CFrame.new(Vector3.new(o.entry.hinge.X * way, o.entry.hinge.Y, o.entry.hinge.Z) * o.size);
			(pair :: any)[way] = base * hinge * CFrame.Angles(0, -angle * way * PAIR, 0) * hinge:Inverse()
		end
	end
	local parts: { BasePart }, cfs: { CFrame } = {}, {}
	for i, list in { o.shell, o.door } do
		for k, p in list do
			local pane = p.part.Transparency > 0.05
			local seen = not o.near and (o.cover <= 0 or not pane)
			table.insert(parts, p.part)
			table.insert(cfs, (if i == 1 then base elseif pair then pair[(leaves :: any)[k]] else open) * (if pane and not seen then SUNK else CFrame.identity) * p.at)
			p.part.LocalTransparencyModifier = if seen then 0 else UNSEEN
			p.part.CastShadow = seen and p.shade
			for _, t in p.tiles do
				t.LocalTransparencyModifier = if seen then 0 else UNSEEN
			end
		end
	end
	workspace:BulkMoveTo(parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
	if o.near then
		return
	end
	for _, d in o.hidden do
		local part: any = d
		part.LocalTransparencyModifier = if o.cover > 0 then 0 else 1
	end
end

local function stepOne(o: Open, dt: number)
	if o.near then
		-- (Gone from beside you: nothing to see, nothing to hear.)
		if not (o.car and o.car.Parent) then
			drop(o)
		else
			draw(o)
		end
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
		drop(o)
		return
	end
	if shut then
		local side = o.entry.side
		local mine = o == now
		drop(o)
		sound(0.95, 0.3 * o.loud)
		if mine and CarDoor.onShut then
			CarDoor.onShut(side)
		end
		return
	end
	draw(o)
end

local function step(dt: number)
	if now then
		stepOne(now, dt)
	end
	for i = #others, 1, -1 do
		stepOne(others[i], dt)
	end
end

-- Puts the pieces up on a car, unseen: yours, or another player's (`theirs`).
local function put(car: Model, id: string, entry: Entry, theirs: boolean?): Open?
	if not theirs then
		drop()
	end
	local folder = Instance.new("Model")
	folder.Name = "CarDoor"
	local o: Open = {
		id = id, entry = entry, folder = folder, door = {}, shell = {}, car = nil, hidden = {}, ref = nil, refAt = CFrame.identity,
		size = 1, swing = Swing.new(), base = nil, near = true, up = os.clock(), cover = 0, key = "", lost = 0, loud = 1,
	}
	if not hang(o, car) then
		folder:Destroy()
		return nil
	end
	if theirs then
		table.insert(others, o)
	else
		now = o
	end
	draw(o)
	folder.Parent = workspace
	return o
end

-- The car you could get in or out of just now (nil for none): its door's pieces go up, unseen, ready to be
-- opened. Called every frame (client/GetIn).
local cannot: { [Model]: boolean } = setmetatable({}, { __mode = "k" }) :: any
function CarDoor.near(car: Model?, id: any)
	local o = now
	if o and not o.near then
		return
	end
	if o and o.car == car then
		return
	end
	local entry = entryOf(id)
	if not car or not entry or cannot[car] or not CarDoor.ready(id) then
		drop()
		return
	end
	if not (o and o.id == id and hang(o, car)) and not put(car, id, entry) then
		cannot[car] = true
	end
end

-- Swings the door of `car` (a model of car `id`) open. Does nothing for a car with no door to open.
-- Says how long until it starts to move.
function CarDoor.open(car: Model, id: any): number
	local entry = entryOf(id)
	if not entry or not CarDoor.ready(id) then
		return 0
	end
	local o = now
	if o and o.id == id and not o.near and hang(o, car) then
		Swing.open(o.swing)
		return o.cover
	end
	-- (Put up as you came near, and not painted since: it's drawn already.)
	local fresh = o and o.id == id and o.car == car
	for _, list in if o and fresh then { o.door, o.shell } else {} do
		for _, p in list do
			fresh = fresh and alike(p.part, p.from)
		end
	end
	if not fresh then
		o = put(car, id, entry)
	end
	if not o then
		return 0
	end
	o.near = false
	o.cover = cover(o)
	lastSide = entry.side
	sound(1.8, 0.14)
	Swing.open(o.swing)
	draw(o)
	return o.cover
end

-- The car's drawn by another model now.
function CarDoor.ride(car: Model, id: any)
	local o = now
	if not o or o.near then
		return
	end
	if o.id ~= id or not hang(o, car) then
		drop()
		return
	end
	draw(o)
end

-- Where a hand takes hold of it (a door's handle, by its back edge; a dome's rim), as far as it's swung, and how
-- far that is (0 to 1). nil: no door up. `o`: another player's (CarDoor.other).
function CarDoor.handle(other: any): (Vector3?, number)
	local o = (other or now) :: Open?
	if not o then
		return nil, 0
	end
	-- (By its outer skin: the biggest piece.)
	local skin: Piece? = nil
	local most = 0
	for _, p in o.door do
		local s = p.part.Size
		local area = s.X * s.Y * s.Z / math.max(0.01, math.min(s.X, s.Y, s.Z))
		if area > most and p.part.Parent then
			skin, most = p, area
		end
	end
	if not skin then
		return nil, 0
	end
	local cf, half = skin.at, skin.part.Size / 2
	local function span(x: Vector3, y: Vector3, z: Vector3, way: Vector3): number
		return math.abs(x:Dot(way)) * half.X + math.abs(y:Dot(way)) * half.Y + math.abs(z:Dot(way)) * half.Z
	end
	local x, y, z = cf.XVector, cf.YVector, cf.ZVector
	local w, h, l = span(x, y, z, Vector3.xAxis), span(x, y, z, Vector3.yAxis), span(x, y, z, Vector3.zAxis)
	local at = cf.Position + (if o.entry.lid then Vector3.new(o.entry.side * w, -h * 0.9, 0) else Vector3.new(o.entry.side * w, h * 0.35, -l * 0.8))
	return skin.part.CFrame * (cf:Inverse() * at), o.swing.at
end

-- Shuts it, `wait` seconds from now.
function CarDoor.shut(wait: number?)
	if now and not now.near then
		Swing.shut(now.swing, wait or 0)
	end
end

-- Which side the open door's on, in the car's own frame (1: +X, the left of a car facing +Z).
function CarDoor.side(): number
	return if now then now.entry.side else lastSide
end

-- Where someone sliding in or out through a door is, from their seat (in the car's own frame): `share` of the way
-- out, `lift` of the way through the small hop over the sill, in car `id` with its door on `side`.
-- (A seat behind its own door, a tank's: forward to the doorway first, or they came out through the pillar.)
local BODY = 0.9 -- a seated body's half depth and a bit, at the car's own size
local DRIVEN = 0.8 -- a driven car's size
function CarDoor.way(share: number, lift: number, id: any, side: number): CFrame
	local entry, cabin = entryOf(id), (Catalog.CABINS or {})[id]
	local ahead = if entry and cabin and not entry.lid then math.max(0, entry.back + BODY - cabin.hip.Z) * DRIVEN else 0
	local t = math.clamp(share / 0.35, 0, 1)
	return CFrame.new(side * 2.4 * share, math.sin(math.pi * lift) * 0.35, ahead * t * t * (3 - 2 * t))
end

function CarDoor.isOpen(): boolean
	return now ~= nil and not now.near
end

-- Another player's door, swung open on `car` (`loud`: 0 to 1). Drives itself from then on: shut it with
-- CarDoor.shutOther, and tell it when their car's drawn by another model (CarDoor.rideOther). nil: that car
-- has no door to open, or there are enough open already.
-- `unseen`: only put up, ready for CarDoor.openOther.
function CarDoor.other(car: Model, id: any, loud: number, unseen: boolean?): any
	local entry = entryOf(id)
	if not entry or not CarDoor.ready(id) or #others >= 3 then
		return nil
	end
	local o = put(car, id, entry, true)
	if not o then
		return nil
	end
	o.loud = loud
	if not unseen then
		CarDoor.openOther(o)
	end
	return o
end

-- How many other players' doors are up just now.
function CarDoor.others(): number
	return #others
end

function CarDoor.openOther(o: any)
	if not o.near or not table.find(others, o) then
		return
	end
	o.near, o.cover = false, cover(o)
	sound(1.8, 0.14 * o.loud)
	Swing.open(o.swing)
	draw(o)
end

function CarDoor.shutOther(o: any, wait: number?)
	if o.near then
		-- (Never opened.)
		drop(o)
		return
	end
	Swing.shut(o.swing, wait or 0)
end

function CarDoor.rideOther(o: any, car: Model)
	if table.find(others, o) then
		if hang(o, car) then
			draw(o)
		else
			drop(o)
		end
	end
end

-- (Gone: shut, or its car's no longer there.)
function CarDoor.isUp(o: any): boolean
	return table.find(others, o) ~= nil
end

CarDoor._step = step
-- (How far open the door drawn in `folder` is: tools/emulate/boarding.)
function CarDoor._ajar(folder: Instance): number
	for _, o in others do
		if o.folder == folder then
			return o.swing.at
		end
	end
	return 0
end

function CarDoor.start()
	-- (After the car itself has been moved this frame: client/CarDrive runs just after the camera.)
	RunService:BindToRenderStep("CarDoor", Enum.RenderPriority.Camera.Value + 5, step)
end

return CarDoor
