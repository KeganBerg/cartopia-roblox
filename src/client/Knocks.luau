--!strict
-- Street furniture that gives way to a car (Kegan, 2026-12-28: "too many obstacles to drive
-- around"). Velora's and Highvale's bins, benches, meters, lamps, stalls, street trees and the rest
-- stood like walls: clip one at a corner and the car stopped dead. Now a car driven into one at any
-- real speed sends it tumbling and barely slows (how fast it takes and how much it costs, by kind:
-- shared/PropHits.KNOCK). It bounces to a stop on the pavement, fades away a moment later, and is
-- back in its place once the player's well away and not looking.
--
-- A thing that can be knocked is one or more models or parts sharing an id, `{kind}|{which}`: the id
-- is a tag on every piece of it, and the attribute "Knock" on what a car can touch (a model, or
-- its solid parts). client/CityProps marks the game's own models, client/Farmland the pieces
-- shared/Metro marked (`knock`), client/CityLife a traffic light's lit lamps.
--
-- It's all this player's own view, like the traffic (client/WorldLife): what one player flattens
-- still stands for the next. Nothing here is physics: a knocked thing is moved as one box, so a
-- whole market stall costs no more than a bin.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local PropHits = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("PropHits")) :: any
local InView = require(script.Parent:WaitForChild("InView"))

local Knocks = {}

local GRAVITY = 90
local BOUNCE = 0.32 -- of its falling speed kept each time it lands
local GRIP = 4.5 -- how fast it stops sliding on the ground (a second)
local TOPPLE = 11 -- how fast it topples over on to its side once it's down (radians a second, each second)
local LIE = 2.2 -- seconds it lies there...
local FADE = 0.5 -- ...and fades over
local SNAP = 0.25 -- seconds bulbs strung from it take to go
local MOST = 24 -- knocked over at once; past it the oldest go back early
local BACK_FAR, BACK_NEAR = 320, 110 -- it's back once the camera's this far off, or this far, looking away...
local BACK_AFTER = 45 -- ...and this many seconds have gone by

type Piece = { inst: Instance, parent: Instance, parts: { BasePart }, at: { CFrame }, solid: { boolean }, query: { boolean } }
-- One part of it, from the box's middle: round things (balls, and meshes, whose corners are empty)
-- reach as an egg does, a cylinder as one lying along its X.
type Lump = { at: CFrame, half: Vector3, kind: "box" | "egg" | "tube" }
type Down = {
	id: string,
	pieces: { Piece },
	hung: { Piece }, -- what was strung from it
	seen: { [Instance]: boolean },
	list: { BasePart }, -- every part...
	rel: { CFrame }, -- ...from the box's middle
	half: Vector3, -- the box
	shape: { Lump }, -- its parts, for how it lies
	sides: { Vector3 }, -- the ways it can come to rest: each is what's up then, in its own frame
	lie: Vector3?, -- the one it's going over to
	tip: number, -- how fast it's toppling
	home: Vector3,
	floor: number,
	pos: Vector3,
	rot: CFrame,
	v: Vector3,
	w: Vector3,
	age: number,
	rest: number, -- seconds lying still
	state: "moving" | "lying" | "gone",
	look: number, -- seconds to its next look for pieces built since
}

local downs: { [string]: Down } = {}
local count = 0
local params: RaycastParams? = nil

-- The id of the knockable thing a part belongs to, if any.
local function idOf(p: Instance): string?
	local a: Instance? = p
	for _ = 1, 3 do
		if not a or a == workspace then
			return nil
		end
		local id = a:GetAttribute("Knock")
		if type(id) == "string" then
			return id
		end
		a = a.Parent
	end
	return nil
end
Knocks.idOf = idOf

local function kindOf(id: string): { need: number, lose: number }?
	return PropHits.KNOCK[string.match(id, "^[^|]+") or ""]
end

-- Marks a model (or a part) as part of the knockable thing `id`; solid: a car touches it here.
function Knocks.mark(inst: Instance, id: string, solid: boolean)
	inst:AddTag(id)
	if solid then
		inst:SetAttribute("Knock", id)
	end
end

-- Something strung from the things with these ids (bulbs over a street, between two lamps): it
-- comes down when any of them is knocked over.
function Knocks.hang(inst: Instance, ids: { string })
	for _, id in ids do
		inst:AddTag("hang:" .. id)
	end
end

-- Whether that thing's been knocked over and isn't back yet.
function Knocks.down(id: string): boolean
	return downs[id] ~= nil
end

local function pieceOf(inst: Instance): Piece?
	local parent = inst.Parent
	if not parent then
		return nil
	end
	local parts: { BasePart } = {}
	if inst:IsA("BasePart") then
		table.insert(parts, inst)
	else
		for _, d in inst:GetDescendants() do
			if d:IsA("BasePart") then
				table.insert(parts, d)
			end
		end
	end
	local p: Piece = { inst = inst, parent = parent, parts = parts, at = {}, solid = {}, query = {} }
	for i, q in parts do
		p.at[i], p.solid[i], p.query[i] = q.CFrame, q.CanCollide, q.CanQuery
		q.CanCollide = false
		q.CanQuery = false
	end
	return p
end

-- Pieces of a knocked thing in the world that it doesn't have yet (its small pieces are built
-- separately, as the player comes nearer: client/Farmland).
local function gather(d: Down): { Piece }
	local new = {}
	for _, inst in CollectionService:GetTagged(d.id) do
		if not d.seen[inst] and inst:IsDescendantOf(workspace) then
			local p = pieceOf(inst)
			if p then
				d.seen[inst] = true
				table.insert(d.pieces, p)
				table.insert(new, p)
			end
		end
	end
	return new
end

-- What's strung from it comes down with it: faded out quickly, then out of the way. (The thing at
-- its other end may be back first, and the string with it: it's taken down again.)
local function unhang(d: Down)
	local k = math.clamp(d.age / SNAP, 0, 1)
	for _, inst in CollectionService:GetTagged("hang:" .. d.id) do
		if not inst:IsDescendantOf(workspace) then
			continue
		end
		if not d.seen[inst] then
			local p = pieceOf(inst)
			if p then
				d.seen[inst] = true
				table.insert(d.hung, p)
			end
		end
	end
	for _, p in d.hung do
		if p.inst:IsDescendantOf(workspace) then
			for _, q in p.parts do
				q.LocalTransparencyModifier = k
			end
			if k >= 1 then
				p.inst.Parent = nil
			end
		end
	end
end

-- Back in its place, as it was.
local function restore(d: Down)
	downs[d.id] = nil
	count -= 1
	for _, p in d.hung do
		table.insert(d.pieces, p)
	end
	for _, p in d.pieces do
		-- (Its block may have been cleared away meanwhile: it's built afresh next time.)
		if not p.parent.Parent then
			if p.inst.Parent == nil then
				p.inst:Destroy()
			end
			continue
		end
		for i, q in p.parts do
			q.CFrame = p.at[i]
			q.CanCollide = p.solid[i]
			q.CanQuery = p.query[i]
			q.LocalTransparencyModifier = 0
		end
		if p.inst.Parent ~= p.parent then
			-- (Destroyed since: it can't be put back, and needn't be.)
			pcall(function()
				p.inst.Parent = p.parent
			end)
		end
	end
end

-- The rays below see what's solid, but not anyone's character.
local function rays(): RaycastParams
	local ray = params
	if not ray then
		ray = RaycastParams.new()
		ray.FilterType = Enum.RaycastFilterType.Exclude
		ray.RespectCanCollide = true
		params = ray
	end
	local skip: { Instance } = {}
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(skip, p.Character)
		end
	end
	(ray :: RaycastParams).FilterDescendantsInstances = skip
	return ray :: RaycastParams
end

-- How far one part of it reaches in a direction (a unit vector in its own frame).
local function reaches(l: Lump, way: Vector3): number
	local x, y, z = l.at.XVector:Dot(way) * l.half.X, l.at.YVector:Dot(way) * l.half.Y, l.at.ZVector:Dot(way) * l.half.Z
	local far = l.at.Position:Dot(way)
	if l.kind == "egg" then
		return far + math.sqrt(x * x + y * y + z * z)
	elseif l.kind == "tube" then
		return far + math.abs(x) + math.sqrt(y * y + z * z)
	end
	return far + math.abs(x) + math.abs(y) + math.abs(z)
end

-- What it looks like, and the ways it can come to rest: on any side but standing as it stood
-- (knocked over, it's over) or up on end. Something wide at the top and narrow at the foot, a tree
-- or a lamp, lies aslant: its foot on the ground and its head propping it up.
local function shapeOf(d: Down)
	-- (A model's fitted shape, shared/PropHits, knows its foot better than its meshes' boxes: a
	-- tree's leaves and trunk share theirs.)
	local fitted: { [Lump]: boolean } = {}
	for i, q in d.list do
		local egg = q:IsA("MeshPart") or (q:IsA("Part") and q.Shape == Enum.PartType.Ball)
		local tube = q:IsA("Part") and q.Shape == Enum.PartType.Cylinder
		local l: Lump = { at = d.rel[i], half = q.Size / 2, kind = if egg then "egg" elseif tube then "tube" else "box" }
		table.insert(d.shape, l)
		if q.Name == "Hit" then
			fitted[l] = true
		end
	end
	-- How long and how wide its bulk is, the part of it a car can touch: a stall's body, not the
	-- canopy over it. It goes over on its long side, never up on its short one.
	local x0, x1, z0, z1, i = math.huge, -math.huge, math.huge, -math.huge, 0
	for _, p in d.pieces do
		for k in p.parts do
			i += 1
			local l = d.shape[i]
			if l and p.solid[k] then
				x0, x1 = math.min(x0, -reaches(l, -Vector3.xAxis)), math.max(x1, reaches(l, Vector3.xAxis))
				z0, z1 = math.min(z0, -reaches(l, -Vector3.zAxis)), math.max(z1, reaches(l, Vector3.zAxis))
			end
		end
	end
	local wide, deep = x1 - x0, z1 - z0
	local h = d.half
	local long = math.max(h.X, h.Y, h.Z)
	local up = Vector3.yAxis
	for _, a in { Vector3.xAxis, Vector3.yAxis, Vector3.zAxis } do
		if math.abs(h:Dot(a)) >= long - 1e-3 and long > math.min(h.X, h.Y, h.Z) * 1.3 then
			continue -- on end
		end
		if i > 0 and ((a.X == 1 and wide > deep * 1.3) or (a.Z == 1 and deep > wide * 1.3)) then
			continue -- on its short end
		end
		for _, s in { 1, -1 } do
			local n = a * s
			if a == up then
				-- (Low, flat things only: on their feet again or upside down.)
				if h.Y < math.min(h.X, h.Z) * 0.45 then
					table.insert(d.sides, n)
				end
				continue
			end
			-- Lying with n up, what's underneath: the lowest of its foot's end and of its head.
			local foot, head, footY, headY = -math.huge, -math.huge, -h.Y, h.Y
			for _, l in d.shape do
				local down, bottom = reaches(l, -n), -reaches(l, -up)
				if bottom < -h.Y * 0.7 and (fitted[l] or next(fitted) == nil) and down > foot then
					foot, footY = down, bottom
				elseif l.at.Position.Y >= 0 and down > head then
					head, headY = down, l.at.Position.Y
				end
			end
			if foot > -math.huge and head > -math.huge then
				local slope = math.clamp((head - foot) / math.max(headY - footY, 0.5), -0.6, 0.6)
				n = (n + up * slope).Unit
			end
			table.insert(d.sides, n)
		end
	end
	if #d.sides == 0 then
		d.sides = { Vector3.xAxis, -Vector3.xAxis, Vector3.zAxis, -Vector3.zAxis }
	end
end

local function start(id: string, struck: BasePart, v: Vector3)
	if count >= MOST then
		local oldest: Down? = nil
		for _, o in downs do
			if not oldest or o.age > oldest.age then
				oldest = o
			end
		end
		if oldest then
			restore(oldest)
		end
	end
	local d: Down = {
		id = id,
		pieces = {},
		hung = {},
		seen = {},
		list = {},
		rel = {},
		half = Vector3.one,
		shape = {},
		sides = {},
		lie = nil,
		tip = 1,
		home = struck.CFrame.Position,
		floor = 0,
		pos = struck.CFrame.Position,
		rot = CFrame.identity,
		v = Vector3.zero,
		w = Vector3.zero,
		age = 0,
		rest = 0,
		state = "moving",
		look = 0,
	}
	downs[id] = d
	count += 1
	-- One box round all of it, square to what was struck.
	local look = struck.CFrame.LookVector
	local flat = Vector3.new(look.X, 0, look.Z)
	local frame = if flat.Magnitude > 0.1 then CFrame.lookAt(struck.CFrame.Position, struck.CFrame.Position + flat) else CFrame.new(struck.CFrame.Position)
	local lo, hi = Vector3.one * math.huge, -Vector3.one * math.huge
	for _, p in gather(d) do
		for i, q in p.parts do
			local cf = frame:ToObjectSpace(p.at[i])
			local s = q.Size / 2
			local x, y, z = cf.XVector * s.X, cf.YVector * s.Y, cf.ZVector * s.Z
			local e = Vector3.new(math.abs(x.X) + math.abs(y.X) + math.abs(z.X), math.abs(x.Y) + math.abs(y.Y) + math.abs(z.Y), math.abs(x.Z) + math.abs(y.Z) + math.abs(z.Z))
			lo, hi = lo:Min(cf.Position - e), hi:Max(cf.Position + e)
			table.insert(d.list, q)
		end
	end
	if #d.list == 0 then
		return
	end
	local mid = frame * CFrame.new((lo + hi) / 2)
	d.half = (hi - lo) / 2
	d.pos, d.rot = mid.Position, mid.Rotation
	d.floor = mid.Position.Y - d.half.Y
	for i, q in d.list do
		d.rel[i] = mid:ToObjectSpace(q.CFrame)
	end
	shapeOf(d)
	-- Off ahead of the car, up a little and out to the side it was caught on, turning over as it
	-- goes: a small thing spins, a lamp or a tree goes over slowly.
	local speed = v.Magnitude
	local dir = v.Unit
	local side = Vector3.new(-dir.Z, 0, dir.X) * (if math.random() < 0.5 then -1 else 1)
	local tall = math.max(d.half.X, d.half.Y, d.half.Z)
	-- (Out over the road rather than through a shopfront.)
	if workspace:Raycast(Vector3.new(d.pos.X, d.floor + 3, d.pos.Z), side * (tall * 2 + 6), rays()) then
		side = -side
	end
	local light = math.clamp(3 / tall, 0.25, 1.2)
	d.v = dir * speed * 0.95 + side * (6 + speed * 0.12) + Vector3.new(0, 9 + speed * 0.14 * light, 0)
	d.w = Vector3.yAxis:Cross(dir) * (0.8 + speed * 0.07 * light) + Vector3.new(0, (math.random() - 0.5) * 5 * light, 0)
end

-- A car moving at `v` (studs a second, on the ground) is against this solid part. If it's
-- something that gives at that speed, over it goes; returns the share of its speed that costs the
-- car. nil: it stands (it isn't knockable, or the car's only nudging it).
function Knocks.hit(part: BasePart, v: Vector3): number?
	local id = idOf(part)
	if not id then
		return nil
	end
	local kind = kindOf(id)
	local flat = Vector3.new(v.X, 0, v.Z)
	if not kind or flat.Magnitude < kind.need then
		return nil
	end
	if not downs[id] then
		start(id, part, flat)
	end
	return kind.lose
end

-- The ground under it, near enough where it stood (not the roof of a car it's passing over).
local function ground(d: Down): number
	local hit = workspace:Raycast(Vector3.new(d.pos.X, d.floor + 1.2, d.pos.Z), Vector3.new(0, -4, 0), rays())
	return if hit then hit.Position.Y else d.floor
end

-- How far its lowest corner is below its middle, turned as it is.
local function reach(d: Down): number
	local down = d.rot:VectorToObjectSpace(-Vector3.yAxis)
	local far = -math.huge
	for _, l in d.shape do
		far = math.max(far, reaches(l, down))
	end
	return far
end

local parts: { BasePart } = {}
local cfs: { CFrame } = {}

local function move(d: Down, dt: number)
	d.v -= Vector3.new(0, GRAVITY * dt, 0)
	d.pos += d.v * dt
	local turn = d.w.Magnitude
	if turn > 1e-3 then
		d.rot = CFrame.fromAxisAngle(d.w / turn, turn * dt) * d.rot
	end
	local r = d.rot
	local under = reach(d)
	local floor = ground(d)
	if d.pos.Y - under <= floor then
		d.pos = Vector3.new(d.pos.X, floor + under, d.pos.Z)
		if d.v.Y < -8 then
			d.v = Vector3.new(d.v.X * 0.7, -d.v.Y * BOUNCE, d.v.Z * 0.7)
			d.w *= 0.6
			d.lie, d.tip = nil, 1
		else
			-- Down: sliding to a stop, and over on to its nearest side.
			local keep = math.exp(-GRIP * dt)
			d.v = Vector3.new(d.v.X * keep, 0, d.v.Z * keep)
			d.w *= math.exp(-10 * dt)
			-- (Whichever side it's leaning to: a post hit square goes over the way it was hit.)
			local lie = d.lie
			if not lie then
				local best = -math.huge
				for _, n in d.sides do
					local y = r:VectorToWorldSpace(n).Y
					if y > best then
						best, lie = y, n
					end
				end
				d.lie = lie
			end
			local axis = r:VectorToWorldSpace(lie or Vector3.yAxis)
			local off = math.acos(math.clamp(axis.Y, -1, 1))
			local about = axis:Cross(Vector3.yAxis)
			if off > 0.01 and about.Magnitude > 1e-4 then
				d.rot = CFrame.fromAxisAngle(about.Unit, math.min(off, d.tip * dt)) * d.rot
				d.tip += TOPPLE * dt
				d.pos = Vector3.new(d.pos.X, floor + reach(d), d.pos.Z)
			elseif Vector3.new(d.v.X, 0, d.v.Z).Magnitude < 1 then
				d.state = "lying"
			end
		end
	end
	local at = CFrame.new(d.pos) * d.rot
	for i, q in d.list do
		table.insert(parts, q)
		table.insert(cfs, at * d.rel[i])
	end
end

function Knocks._step(dt: number)
	if count == 0 then
		return
	end
	table.clear(parts)
	table.clear(cfs)
	local cam = workspace.CurrentCamera
	local eye = if cam then cam.CFrame.Position else Vector3.zero
	local see = InView.now()
	for _, d in downs do
		d.age += dt
		if d.state == "moving" then
			move(d, math.min(dt, 1 / 20))
			-- (Rolled off somewhere odd: that's long enough.)
			if d.age > 5 then
				d.state = "lying"
			end
		elseif d.state == "lying" then
			d.rest += dt
			local k = math.clamp((d.rest - LIE) / FADE, 0, 1)
			if k > 0 then
				for _, q in d.list do
					q.LocalTransparencyModifier = k
				end
			end
			if k >= 1 then
				d.state = "gone"
				for _, p in d.pieces do
					p.inst.Parent = nil
				end
			end
		end
		-- Its small pieces built since (the player's come nearer) aren't left standing without it.
		d.look -= dt
		if d.look <= 0 then
			d.look = if d.age < SNAP then 0 else 0.2
			unhang(d)
			for _, p in gather(d) do
				p.inst.Parent = nil
			end
		end
		if d.state == "gone" then
			local far = (eye - d.home).Magnitude
			if far > BACK_FAR or (d.age > BACK_AFTER and far > BACK_NEAR and not see(d.home, 20)) then
				restore(d)
			end
		end
	end
	if #parts > 0 then
		workspace:BulkMoveTo(parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

RunService.Heartbeat:Connect(Knocks._step)

-- For the emulator.
Knocks._downs = downs
Knocks._reach = reach

return Knocks
