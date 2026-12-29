--!strict
-- Crashes out in the world: the player's car hitting the traffic, and other players' cars.
--
-- The traffic is drawn here on each player's own screen (client/WorldLife on the roads and in the
-- cities, client/TownLife in a town), so its cars aren't physics bodies and nothing used to stop a
-- car driving straight through them. Now each traffic car asks Crashes, every frame, where to draw
-- it (Crashes.car): a car the player hits is knocked out of its lane and slides, spins and rocks
-- to a stop as the hit says (shared/Crash: a heavier car shoves a lighter one further, a hit off
-- its middle spins it), stopping against walls, parked cars and posts and riding up kerbs. It sits a moment, then its
-- driver pulls back into the lane and drives on (WorldLife eases it back); knocked well off the
-- road, it waits until it's out of sight and turns up somewhere else instead. A knocked car that
-- slides into another knocks that one too, and the traffic stops for wrecks in its lane.
--
-- The player's own car takes the other half of the hit (client/CarDrive.knock): slowed by a heavy
-- truck, barely by a small car, pushed aside by a glancing one, with a bump or a crunch and a
-- little shake of the camera.
--
-- Player cars bump each other too. Each player's client moves only its own car (Roblox gives each
-- player their own avatar's physics), so each works out its own half of the bump from both cars'
-- positions and speeds: the two push apart and trade speed like the traffic does. As each side
-- caps what it takes (MAX_PUSH, flat on the ground only), nobody can launch anyone off the map.
-- Other players' cars shove this player's traffic aside too, without being slowed by it.
--
-- In a race (server/RaceGhost sets the player's RaceGhost attribute) a car goes straight through
-- every other car: rivals, players, traffic, wrecks, parked and police cars (Kegan, 2026-12-28).
-- Walls, posts and barriers still stop it.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Crash = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Crash"))
local Chase = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Chase"))
local CarDrive = require(script.Parent:WaitForChild("CarDrive")) :: any
local Sfx = require(script.Parent:WaitForChild("Sounds"):WaitForChild("Sfx")) :: any
local Emergency = require(script.Parent:WaitForChild("Emergency"))
local Wanted = require(script.Parent:WaitForChild("Wanted"))
local Knocks = require(script.Parent:WaitForChild("Knocks"))

local Crashes = {}

-- The Scrap Crew's cars in the demolition derby (client/Derby), bumped like other players' cars.
Crashes.racers = nil :: (() -> { any })?
-- The police cars chasing this player (client/Police): bumped like other players' cars, each
-- told when the player's car hits it (hit(closing, nx, nz), the push's direction from the player).
Crashes.police = nil :: (() -> { any })?

-- The Breakaway (client/Breakaway), near this player: it shoves the traffic aside.
Crashes.wild = nil :: (() -> { any })?

-- How hard a knocked car slows (studs a second, a second): rolling on along its nose its driver
-- stands on the brakes; sliding sideways its tyres scrub.
local BRAKE = 80
local SCRUB = 70
local SPIN_GRIP = 2.6 -- and how fast its spin dies away (a second)
local GRAVITY = 110 -- for a hard hit's little hop
local CLIMB = 1.2 -- studs: the most a knocked car's ground steps up at once (a kerb, not a car)
local RECOVER = 2.2 -- seconds at a stop before its driver pulls back into the lane
local BACK_MAX = 34 -- knocked further than this from its lane: it waits out of sight instead
local PLAYER_WEIGHT = 1.5 -- the player's car counts as this much heavier than its footprint
local MAX_PUSH = 40 -- the most another player's car can change this car's speed in one bump
local NEAR = 30 -- studs between middles worth checking for a hit
local SEEN = 420 -- studs: a wreck this near and on screen doesn't vanish
local SWEEP = 300 -- studs: other players' (and police) cars this near the camera knock street things over
local PUSHED = 4 -- studs a second: a knocked car slower than this doesn't knock others on

type Shape = { cx: number, cz: number, hl: number, hw: number, scale: number }

-- A traffic car knocked out of its lane.
type Knock = {
	model: Model,
	shape: Shape,
	pos: Vector3, -- its pivot, on the ground
	rot: CFrame, -- its turn
	h: number, -- how high it's hopped
	vy: number,
	body: Crash.Body,
	roll: number, -- the drawn body's rock (radians)
	rollV: number,
	rest: number, -- seconds it's been sitting still
	age: number,
	pinned: number, -- seconds left that it's jammed against something solid (it won't be pushed in)
	parked: boolean, -- a car parked at the kerb (client/CityProps): it stays wherever it comes to rest
	up: Vector3, -- square to the ground it's on: a parked car lies along a hill (client/CarDrive.lie)
	lain: boolean?, -- it's come to rest, and lies as it will
}

-- A car taking part in this frame's hits: the player's own, or another player's.
type Driver = { box: Crash.Box, body: Crash.Body, at: Vector3, floor: number, hit: ((closing: number, nx: number, nz: number) -> ())? }

local player = Players.LocalPlayer
local shapes: { [Instance]: Shape } = setmetatable({}, { __mode = "k" }) :: any
local knocked: { [string]: Knock } = {}
local last: { [string]: { x: number, z: number, t: number } } = {}
local frame, prepared = 0, -1
local passing = false -- this player is in a race: their car goes through other cars
-- Parked cars the racer has gone through: the parts turned off, solid again after the race.
local eased: { [Model]: { BasePart } } = {}
local clock = 0 -- seconds of traffic so far (each frame's dt added up)
local me: Driver? = nil
local others: { Driver } = {}
local params: RaycastParams? = nil -- (made when first needed)
local overlap: OverlapParams? = nil
local skipList: { Instance } = {}
-- Every traffic car model Crashes has seen (they're drawn here, never solid to each other's checks).
local traffic: { [Instance]: boolean } = setmetatable({}, { __mode = "k" }) :: any
local lastSound = 0

-- A model's footprint (half its length along Z, half its width along X, and its middle), measured
-- in `frame`'s space from every part that shows, at the model's present size.
local function measure(model: Model, f: CFrame): Shape?
	local minX, maxX, minZ, maxZ = math.huge, -math.huge, math.huge, -math.huge
	for _, d in model:GetDescendants() do
		-- (A derby car's box is unseen, server/Derby: its looks are drawn by client/DerbyCars.)
		if d:IsA("BasePart") and (d.Transparency < 1 or d:GetAttribute("CrashBox") == true) then
			local h = d.Size / 2
			for _, s in { Vector3.new(1, 1, 1), Vector3.new(-1, 1, 1), Vector3.new(1, 1, -1), Vector3.new(-1, 1, -1) } do
				local p = f:PointToObjectSpace(d.CFrame * (h * s))
				minX, maxX = math.min(minX, p.X), math.max(maxX, p.X)
				minZ, maxZ = math.min(minZ, p.Z), math.max(maxZ, p.Z)
			end
		end
	end
	if maxX <= minX or maxZ <= minZ then
		return nil
	end
	local k = model:GetScale()
	return {
		cx = (minX + maxX) / 2 / k,
		cz = (minZ + maxZ) / 2 / k,
		-- (A touch inside the mirrors and bumpers, so cars only just touching don't count.)
		hl = (maxZ - minZ) / 2 / k * 0.96,
		hw = (maxX - minX) / 2 / k * 0.9,
		scale = k,
	}
end

local function shapeOf(model: Model, f: CFrame): Shape?
	local s: Shape? = shapes[model]
	if not s then
		s = measure(model, f)
		if s then
			shapes[model] = s
		end
	end
	return s
end

-- The box of a car drawn at cf (its frame: length along its Z), at size k.
local function boxOf(s: Shape, cf: CFrame, k: number): Crash.Box
	local mid = cf * Vector3.new(s.cx * k, 0, s.cz * k)
	local z = cf.ZVector
	return Crash.box(mid.X, mid.Z, z.X, z.Z, s.hl * k, s.hw * k)
end

local function massOf(s: Shape, k: number): (number, number)
	return Crash.mass(s.hl * k, s.hw * k)
end

-- A driving player's car this frame, from their avatar (the car is welded round it, nose the way
-- it faces).
local function driverOf(p: Player): Driver?
	local character = p.Character
	if not character or p:GetAttribute("Driving") ~= true then
		return nil
	end
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local car = character:FindFirstChild("Car") :: Model?
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not root or not car or not humanoid then
		return nil
	end
	local s = shapeOf(car, root.CFrame)
	if not s then
		return nil
	end
	local k = car:GetScale()
	local cf = root.CFrame
	local mid = cf * Vector3.new(s.cx * k, 0, s.cz * k)
	local look = cf.LookVector
	local v = root.AssemblyLinearVelocity
	local m = Crash.mass(s.hl * k, s.hw * k)
	return {
		box = Crash.box(mid.X, mid.Z, look.X, look.Z, s.hl * k, s.hw * k),
		body = { vx = v.X, vz = v.Z, w = 0, m = m, i = math.huge },
		at = mid,
		floor = root.Position.Y - root.Size.Y / 2 - humanoid.HipHeight,
	}
end

local function near(a: Vector3, x: number, z: number, r: number): boolean
	local dx, dz = a.X - x, a.Z - z
	return dx * dx + dz * dz < r * r
end

-- The bump or crunch of the player's own car hitting something, and a shake of the camera.
local function felt(closing: number)
	if closing < 5 then
		return
	end
	CarDrive.shake(math.clamp(closing / 70, 0.1, 1))
	local now = os.clock()
	-- (Scraping along a car is one sound, not a rattle of them.)
	if now - lastSound < 0.6 or closing < 8 then
		return
	end
	lastSound = now
	if closing > 32 then
		Sfx.play("arcade-crash", { volume = math.clamp(closing / 70, 0.2, 0.45), speed = 0.95 + math.random() * 0.1 })
	else
		Sfx.play("arcade-bump", { volume = math.clamp(closing / 32, 0.12, 0.35), speed = 0.95 + math.random() * 0.1 })
	end
end

-- The player's own car takes its half of a bump: the change in its speed, and a step back out.
local function takeHit(before: Crash.Body, after: Crash.Body, hit: Crash.Hit, back: number, cap: number?)
	local dvx, dvz = after.vx - before.vx, after.vz - before.vz
	local mag = math.sqrt(dvx * dvx + dvz * dvz)
	if cap and mag > cap then
		dvx, dvz = dvx / mag * cap, dvz / mag * cap
	end
	CarDrive.knock(dvx, dvz)
	CarDrive.nudge(-hit.nx * back, -hit.nz * back)
end

-- A traffic car knocked out of its lane at cf, moving as `body` says.
local function knock(key: string, model: Model, s: Shape, cf: CFrame, body: Crash.Body, closing: number, hit: Crash.Hit, push: number)
	local k = knocked[key]
	if not k then
		local look = cf.ZVector
		local flat = Vector3.new(look.X, 0, look.Z)
		local turn = if flat.Magnitude > 1e-3 then CFrame.lookAt(Vector3.zero, -flat.Unit) else CFrame.new()
		k = {
			model = model,
			shape = s,
			pos = cf.Position,
			rot = turn.Rotation,
			h = 0,
			vy = 0,
			body = body,
			roll = 0,
			rollV = 0,
			rest = 0,
			age = 0,
			pinned = 0,
			parked = false,
			up = Vector3.yAxis,
		}
		knocked[key] = k
	end
	local kk = k :: Knock
	kk.pos += Vector3.new(hit.nx * push, 0, hit.nz * push)
	kk.rest = 0
	if closing > 40 and kk.h <= 0 then
		-- A hard hit: it's jolted up off its wheels a little.
		kk.vy = math.min(18, (closing - 30) * 0.45)
	end
	-- Real hits are never perfectly square: a little twist either way, more the harder the hit,
	-- so even a straight ram slews the car round a bit as it skids (and the scrub slows it sooner).
	kk.body.w += (math.random() * 2 - 1) * math.min(closing, 90) * 0.014
	-- It rocks over, away from the side it was hit on.
	local right = kk.rot.RightVector
	local side = hit.nx * right.X + hit.nz * right.Z
	kk.rollV += math.clamp(side * closing * 0.025, -2.2, 2.2)
end

-- The turn that lays something standing upright over to `up`.
local function tilted(up: Vector3): CFrame
	local axis = Vector3.yAxis:Cross(up)
	if axis.Magnitude < 1e-4 then
		return CFrame.identity
	end
	return CFrame.fromAxisAngle(axis.Unit, math.atan2(axis.Magnitude, up.Y))
end

local function drawn(k: Knock): CFrame
	return CFrame.new(k.pos + Vector3.new(0, k.h, 0)) * tilted(k.up) * k.rot * CFrame.Angles(0, 0, k.roll)
end

local function knockBox(k: Knock): Crash.Box
	local sc = k.model:GetScale()
	return boxOf(k.shape, CFrame.new(k.pos) * k.rot, sc)
end

-- The parked car (client/CityProps marks them "Parked") a part belongs to, if any.
local function parkedOf(p: Instance): Model?
	local a = p.Parent
	while a and a ~= workspace do
		if a:IsA("Model") and a:GetAttribute("Parked") == true then
			return a
		end
		a = a.Parent
	end
	return nil
end

local nextParked = 0

-- A parked car something has run into: from now on it's moved here like a knocked car (its parts
-- stop being solid, so Crashes alone decides where it goes), and it stays wherever it stops.
local function wake(m: Model): Knock?
	local id = m:GetAttribute("CrashId")
	if type(id) ~= "number" then
		nextParked += 1
		id = nextParked
		m:SetAttribute("CrashId", id)
	end
	local key = `parked:{id}`
	local k = knocked[key]
	if k then
		return k
	end
	local cf = m:GetPivot()
	local s = shapeOf(m, cf)
	if not s then
		return nil
	end
	local mass, spin = massOf(s, m:GetScale())
	local look = cf.ZVector
	local flat = Vector3.new(look.X, 0, look.Z)
	local turn = if flat.Magnitude > 1e-3 then CFrame.lookAt(Vector3.zero, -flat.Unit) else CFrame.new()
	local fresh: Knock = {
		model = m,
		shape = s,
		pos = cf.Position,
		rot = turn.Rotation,
		h = 0,
		vy = 0,
		body = { vx = 0, vz = 0, w = 0, m = mass, i = spin },
		roll = 0,
		rollV = 0,
		rest = 0,
		age = 0,
		pinned = 0,
		parked = true,
		up = if cf.UpVector.Y > 0.7 then cf.UpVector else Vector3.yAxis,
	}
	knocked[key] = fresh
	traffic[m] = true
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.CanCollide = false
			d.CanQuery = false
		end
	end
	return fresh
end

-- The solid things a car's box overlaps, standing taller than a kerb (a parked car, a lamp post, a
-- hydrant, a wall), each part as a box. Ramps and anything tilted are left out (cars drive up
-- those), and so are the ground, kerbs and the traffic. The third list is each box's part.
local function solids(box: Crash.Box, floor: number): ({ Crash.Box }, { Model }, { BasePart })
	local o = overlap or OverlapParams.new()
	overlap = o
	o.FilterType = Enum.RaycastFilterType.Exclude
	o.RespectCanCollide = true
	o.FilterDescendantsInstances = skipList
	o.MaxParts = 80
	local mid = Vector3.new(box.x, floor + 2.6, box.z)
	local cf = CFrame.lookAt(mid, mid + Vector3.new(box.fx, 0, box.fz))
	local found = workspace:GetPartBoundsInBox(cf, Vector3.new(box.hw * 2 + 0.4, 2.2, box.hl * 2 + 0.4), o)
	local out: { Crash.Box } = {}
	local cars: { Model } = {}
	local parts: { BasePart } = {}
	for _, p in found do
		local m = p:FindFirstAncestorOfClass("Model")
		if m and traffic[m] then
			continue
		end
		-- (A bank to drive over, shared/BreakawayProps: its back is upright, but it's no wall.)
		if p:GetAttribute("Ramp") then
			continue
		end
		-- A parked car isn't a wall: it's shoved like any car (Crashes wakes it).
		local car = parkedOf(p)
		if car then
			if not table.find(cars, car) then
				table.insert(cars, car)
			end
			continue
		end
		-- Which of its sides stands upright (a lamp's pole is often a cylinder lying on its side,
		-- turned up). None: it's tilted, a ramp (cars drive up those).
		local pc, sz = p.CFrame, p.Size
		local X, Y, Z = pc.XVector, pc.YVector, pc.ZVector
		local ax, ay, az = math.abs(X.Y), math.abs(Y.Y), math.abs(Z.Y)
		if math.max(ax, ay, az) < 0.95 then
			continue
		end
		local ext = (ax * sz.X + ay * sz.Y + az * sz.Z) / 2
		if pc.Y + ext < floor + 1.6 or pc.Y - ext > floor + 3.8 then
			continue
		end
		-- Each part as its own box (a lamp's pole, not the reach of its arm; a parked car's
		-- body, wheels and bumpers), so the car stops where the thing really is: its footprint is
		-- its two sides that lie flat.
		local f, hl, hw
		if ay >= ax and ay >= az then
			f, hl, hw = Z, sz.Z / 2, sz.X / 2
		elseif ax >= az then
			f, hl, hw = Z, sz.Z / 2, sz.Y / 2
		else
			f, hl, hw = Y, sz.Y / 2, sz.X / 2
		end
		table.insert(out, Crash.box(pc.X, pc.Z, f.X, f.Z, hl, hw))
		table.insert(parts, p)
	end
	return out, cars, parts
end

-- Whether a car whose speed is `body`'s goes through what it's touching (part): a bin, a bench or
-- a lamp it knocks over (client/Knocks), for a little of its speed. False: it's stopped by it.
local function flattens(part: BasePart, body: Crash.Body): boolean
	-- (Knocked already this frame, with another part of it.)
	if not part.CanCollide then
		return true
	end
	local lose = Knocks.hit(part, Vector3.new(body.vx, 0, body.vz))
	if not lose then
		return false
	end
	body.vx *= 1 - lose
	body.vz *= 1 - lose
	return true
end

-- A parked car in a racer's way: not solid (on this screen) till the race is over.
local function ease(m: Model)
	if eased[m] then
		return
	end
	local off = {}
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") and d.CanCollide then
			d.CanCollide = false
			table.insert(off, d)
		end
	end
	eased[m] = off
end

-- After the race: solid again, once the player's car isn't in it any more.
local function settle(at: Vector3?)
	for m, off in eased do
		if m.Parent and at and near(at, m:GetPivot().X, m:GetPivot().Z, 14) then
			continue
		end
		-- (One knocked since then stays Crashes' to move.)
		if m:GetAttribute("CrashId") == nil then
			for _, d in off do
				d.CanCollide = true
			end
		end
		eased[m] = nil
	end
end

local STILL: Crash.Body = { vx = 0, vz = 0, w = 0, m = math.huge, i = math.huge }

-- A driving car (the player's, or another player's) against a knocked or parked car: the bump,
-- each taking their part of it (another player's car only pushes here).
-- The player rammed a city car (key) hard: the police and the fire engine are called out to it
-- (client/Emergency). Not to a motorbike, whose rider is thrown off: the ambulance comes for them
-- (client/WorldLife).
local function callOut(key: string, model: Model, pos: Vector3, closing: number, d: Driver, before: Crash.Body)
	-- (And a police car that saw it gives chase: client/Police.)
	Wanted.report(if model:GetAttribute("Model") == "svc:police" then "cop" else "ram", pos, Chase.own(before.vx, before.vz, pos.X - d.at.X, pos.Z - d.at.Z, closing))
	if string.find(tostring(model:GetAttribute("Build") or ""), "^bike:") then
		return
	end
	Emergency.crash(key, pos, closing, workspace:GetServerTimeNow())
end

local function hitKnock(d: Driver, isMe: boolean, k: Knock, key: string?)
	local kb = knockBox(k)
	if not near(d.at, kb.x, kb.z, NEAR) then
		return
	end
	local hit = Crash.hit(d.box, kb)
	if not hit then
		return
	end
	local before = table.clone(d.body)
	local pusher = if isMe then d.body else { vx = d.body.vx, vz = d.body.vz, w = 0, m = math.huge, i = math.huge }
	-- Jammed against a wall or a parked car, it stops the player's car like they do.
	local target = if k.pinned > 0 and isMe then table.clone(STILL) else k.body
	local closing, slide = Crash.bump(d.box, pusher, kb, target, hit)
	local back, on = Crash.apart(pusher.m, target.m, hit.depth)
	k.pos += Vector3.new(hit.nx * on, 0, hit.nz * on)
	k.rest = 0
	if target == k.body and closing > 0 then
		k.body.w += (math.random() * 2 - 1) * math.min(closing, 90) * 0.01
		if closing > 40 and k.h <= 0 then
			k.vy = math.min(18, (closing - 30) * 0.45)
		end
	end
	if isMe then
		takeHit(before, d.body, hit, back, nil)
		felt(math.max(closing, slide * 0.35))
		if key then
			callOut(key, k.model, k.pos, closing, d, before)
		end
	end
end

-- Two knocked (or parked) cars touching: they bump each other like any two cars.
local function hitPair(k: Knock, o: Knock)
	local kb, ob = knockBox(k), knockBox(o)
	local hit = Crash.hit(kb, ob)
	if hit then
		Crash.bump(kb, k.body, ob, o.body, hit)
		local back, on = Crash.apart(k.body.m, o.body.m, hit.depth)
		k.pos -= Vector3.new(hit.nx * back, 0, hit.nz * back)
		o.pos += Vector3.new(hit.nx * on, 0, hit.nz * on)
		o.rest = 0
	end
end

-- Out of anything solid a knocked car has ended up against (parked cars, posts, walls): it stops
-- there, bouncing off a little.
local function unstick(k: Knock)
	local kb = knockBox(k)
	local walls, cars, parts = solids(kb, k.pos.Y)
	for _, m in cars do
		local o = wake(m)
		if o and o ~= k then
			hitPair(k, o)
		end
	end
	kb = knockBox(k)
	for n, w in walls do
		local hit = Crash.hit(kb, w)
		if hit and not flattens(parts[n], k.body) then
			Crash.bump(kb, k.body, w, table.clone(STILL), hit, 0.2)
			k.pos -= Vector3.new(hit.nx * hit.depth, 0, hit.nz * hit.depth)
			k.body.w *= 0.6
			k.pinned = 0.3
			kb = knockBox(k)
		end
	end
end

-- Once a frame (the first traffic module to draw calls it): where the drivers are, players' cars
-- bumping each other, and the knocked cars sliding on.
local function prepare(dt: number)
	if prepared == frame then
		return
	end
	prepared = frame
	clock += dt
	-- The drivers.
	local fake = Crashes._driver
	me = if fake then fake() elseif CarDrive.isActive() then driverOf(player) else nil
	passing = player:GetAttribute("RaceGhost") == true
	if not passing and next(eased) ~= nil then
		settle(if me then me.at else nil)
	end
	table.clear(others)
	local skip: { Instance } = {}
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(skip, p.Character)
		end
		-- (Someone in a race is a ghost to everyone else too.)
		if p ~= player and p:GetAttribute("RaceGhost") ~= true then
			local d = driverOf(p)
			if d then
				table.insert(others, d)
			end
		end
	end
	local racers = Crashes.racers
	if racers then
		for _, d in racers() do
			table.insert(others, d)
		end
	end
	local police = Crashes.police
	if police then
		for _, d in police() do
			table.insert(others, d)
		end
	end
	local wild = Crashes.wild
	if wild then
		for _, d in wild() do
			table.insert(others, d)
		end
	end
	local copy = workspace:FindFirstChild("DrivenCar")
	if copy then
		table.insert(skip, copy)
	end
	local roads = workspace:FindFirstChild("RoadTraffic")
	if roads then
		table.insert(skip, roads)
	end
	skipList = skip
	-- This player's car against the others': its own half of each bump.
	local mine = me
	if mine then
		for _, o in if passing then {} else others do
			if not near(o.at, mine.box.x, mine.box.z, NEAR) then
				continue
			end
			local hit = Crash.hit(mine.box, o.box)
			if hit then
				local before = table.clone(mine.body)
				local theirs = table.clone(o.body)
				local closing, slide = Crash.bump(mine.box, mine.body, o.box, theirs, hit)
				local back = Crash.apart(mine.body.m, o.body.m, hit.depth)
				takeHit(before, mine.body, hit, back, MAX_PUSH)
				felt(math.max(closing, slide * 0.35))
				if o.hit then
					o.hit(closing, hit.nx, hit.nz)
				end
			end
		end
		-- Parked cars, lamp posts, hydrants and walls: it stops against them instead of driving into
		-- them (off the stunt park's ramps and loop, which carry the car themselves).
		if CarDrive.hooks == nil then
			local walls, cars, parts = solids(mine.box, mine.floor)
			for _, m in cars do
				if passing then
					ease(m)
					continue
				end
				local k = wake(m)
				if k then
					hitKnock(mine, true, k, `parked:{m:GetAttribute("CrashId")}`)
				end
			end
			for n, w in walls do
				local hit = Crash.hit(mine.box, w)
				if hit then
					local before = table.clone(mine.body)
					if flattens(parts[n], mine.body) then
						local dvx, dvz = mine.body.vx - before.vx, mine.body.vz - before.vz
						if dvx ~= 0 or dvz ~= 0 then
							CarDrive.knock(dvx, dvz)
							felt(8 + math.sqrt(dvx * dvx + dvz * dvz))
						end
						continue
					end
					local closing, slide = Crash.bump(mine.box, mine.body, w, table.clone(STILL), hit, 0.2)
					takeHit(before, mine.body, hit, hit.depth, nil)
					felt(math.max(closing, slide * 0.2))
				end
			end
		end
		-- (Against the traffic, the player's car counts a little heavier: it shoves cars aside.)
		mine.body.m *= PLAYER_WEIGHT
	end
	-- Other players' cars (and the police's) flatten the street's small things too, as seen here.
	local cam = workspace.CurrentCamera
	if cam then
		local eye = cam.CFrame.Position
		for _, o in others do
			if (o.at - eye).Magnitude < SWEEP and o.body.vx * o.body.vx + o.body.vz * o.body.vz > 100 then
				local walls, _, parts = solids(o.box, o.floor)
				for n, w in walls do
					if parts[n].CanCollide and Crash.hit(o.box, w) then
						Knocks.hit(parts[n], Vector3.new(o.body.vx, 0, o.body.vz))
					end
				end
			end
		end
	end
	-- The knocked cars slide, spin and hop on.
	if next(knocked) == nil then
		return
	end
	local ray = params or RaycastParams.new()
	params = ray
	ray.FilterType = Enum.RaycastFilterType.Exclude
	ray.RespectCanCollide = true
	ray.FilterDescendantsInstances = skip
	for key, k in knocked do
		k.age += dt
		local b = k.body
		local speed = math.sqrt(b.vx * b.vx + b.vz * b.vz)
		if speed > 0.5 then
			local f = k.rot.ZVector
			local along = b.vx * f.X + b.vz * f.Z
			local sx, sz = b.vx - f.X * along, b.vz - f.Z * along
			local side = math.sqrt(sx * sx + sz * sz)
			along = math.sign(along) * math.max(0, math.abs(along) - BRAKE * dt)
			local keep = if side > 1e-3 then math.max(0, side - SCRUB * dt) / side else 0
			b.vx = f.X * along + sx * keep
			b.vz = f.Z * along + sz * keep
			k.pos += Vector3.new(b.vx * dt, 0, b.vz * dt)
			-- The ground under it (up onto a kerb or a verge). Never up onto anything taller than a
			-- kerb: a parked car's roof, a player's car or a bench isn't ground, so it isn't climbed
			-- (it stops against those instead: unstick), nor driven on and stacked.
			local ground = workspace:Raycast(k.pos + Vector3.new(0, 6, 0), Vector3.new(0, -14, 0), ray)
			if ground and ground.Position.Y - k.pos.Y > CLIMB then
				ground = nil
			end
			if ground and k.parked and ground.Normal.Y > 0.8 then
				k.up = k.up:Lerp(ground.Normal, math.min(1, dt * 10)).Unit
			end
			if ground then
				k.pos = Vector3.new(k.pos.X, k.pos.Y + (ground.Position.Y - k.pos.Y) * math.min(1, dt * 12), k.pos.Z)
			end
		else
			b.vx, b.vz = 0, 0
		end
		b.w *= math.exp(-SPIN_GRIP * dt) * (if speed < 3 then math.exp(-4 * dt) else 1)
		k.rot = CFrame.Angles(0, b.w * dt, 0) * k.rot
		if k.h > 0 or k.vy > 0 then
			k.vy -= GRAVITY * dt
			k.h += k.vy * dt
			if k.h <= 0 then
				k.h = 0
				k.vy = if k.vy < -8 then -k.vy * 0.25 else 0
			end
		end
		k.rollV += -k.roll * 70 * dt
		k.rollV *= math.exp(-5 * dt)
		k.roll = math.clamp(k.roll + k.rollV * dt, -0.35, 0.35)
		if speed < 1.5 and math.abs(b.w) < 0.15 and k.h <= 0 then
			k.rest += dt
			-- (Come to rest, all four wheels on the ground: as it would lie parked there.)
			if k.parked and k.model.Parent and not k.lain then
				local flat = CFrame.new(k.pos) * k.rot
				local ok, at = pcall(CarDrive.lie, k.model, flat)
				-- (Given back as it was: no wheels known, so it goes by the ground under its middle.)
				if ok and typeof(at) == "CFrame" and at ~= flat then
					local w = math.min(1, dt * 8)
					k.up = k.up:Lerp(at.UpVector, w).Unit
					k.pos += Vector3.new(0, (at.Y - k.pos.Y) * w, 0)
				end
				k.lain = k.rest > 0.9
			end
		else
			k.rest = 0
			k.lain = false
		end
		-- The player, or another player, running into it again.
		if me and not passing then
			hitKnock(me, true, k, key)
		end
		for _, o in others do
			hitKnock(o, false, k)
		end
		-- (A parked car that's come to rest again just sits there until something hits it.)
		local still = k.parked and k.rest > 1 and k.h <= 0 and math.abs(k.rollV) < 0.05
		if not still then
			local kb = knockBox(k)
			-- Other knocked cars: they bump each other like any two cars.
			for key2, o in knocked do
				if key2 ~= key and near(o.pos, kb.x, kb.z, NEAR) then
					hitPair(k, o)
				end
			end
			-- Last, anything solid it's ended up against (parked cars, posts, walls): out of it,
			-- always.
			unstick(k)
			if k.parked and k.model.Parent then
				-- Nobody else draws a parked car: it's moved here.
				k.model:PivotTo(drawn(k))
			end
		end
		k.pinned = math.max(0, k.pinned - dt)
		if not k.model.Parent then
			knocked[key] = nil
		end
	end
end

-- This player's car this frame, if they're driving: where its middle is, its velocity, and its
-- footprint (for client/CityLife: people it runs into).
function Crashes.mine(dt: number): (Vector3?, Vector3?, Crash.Box?)
	prepare(dt)
	local m = me
	if not m then
		return nil, nil, nil
	end
	return m.at, Vector3.new(m.body.vx, 0, m.body.vz), m.box
end

-- A knocked car's model and where it is now (key: as Crashes.car's, or a parked car's), if it's
-- still knocked.
function Crashes.wreck(key: string): (Model?, Vector3?)
	local k = knocked[key]
	if not k then
		return nil, nil
	end
	return k.model, k.pos
end

-- Whether a traffic car is knocked out of its lane just now (its lane should hold its place).
function Crashes.knocked(key: string): boolean
	return knocked[key] ~= nil
end

-- Forgets a knocked car (it's been taken off the road, or sent elsewhere).
function Crashes.drop(key: string)
	knocked[key] = nil
	last[key] = nil
end

-- Where the knocked cars are, for the traffic to stop short of them.
function Crashes.spots(): { Vector3 }
	local out = {}
	for _, k in knocked do
		table.insert(out, k.pos)
	end
	return out
end

local function onScreen(p: Vector3): boolean
	local cam = workspace.CurrentCamera
	if not cam or (cam.CFrame.Position - p).Magnitude > SEEN then
		return false
	end
	local _, visible = cam:WorldToViewportPoint(p + Vector3.new(0, 3, 0))
	return visible
end

-- Each frame, for each traffic car (key: its own id): where it would be drawn (`at`) and where its
-- lane has it (`home`). Returns where to draw it instead while it's knocked out of its lane (nil
-- when it isn't), and true once a knocked car far from its lane is out of sight and should be put
-- back on the road somewhere else.
function Crashes.car(key: string, model: Model, at: CFrame, home: CFrame, dt: number): (CFrame?, boolean)
	traffic[model] = true
	prepare(dt)
	local k = knocked[key]
	if k then
		-- (A wreck the police and fire engine are coming to stays where it lies till they're done:
		-- client/Emergency.)
		if k.rest > RECOVER and not Emergency.holding(key) then
			local away = (k.pos - home.Position).Magnitude
			-- Back the way it came only with nothing solid between (a parked car, a post): it
			-- doesn't drive through one to get there.
			local clear = away <= BACK_MAX
			if clear and away > 1 and params then
				local lift = Vector3.new(0, 2.5, 0)
				clear = workspace:Raycast(k.pos + lift, home.Position - k.pos, params) == nil
			end
			if clear then
				-- Its driver pulls back into the lane.
				Crashes.drop(key)
				return nil, false
			elseif not onScreen(k.pos) or k.age > 60 then
				Crashes.drop(key)
				return nil, true
			end
		end
		return drawn(k), false
	end
	-- Not knocked: is anything running into it?
	local now = clock
	local p = at.Position
	local prev = last[key]
	local vx, vz = 0, 0
	if prev and now > prev.t then
		local step = now - prev.t
		if step < 0.25 then
			vx, vz = math.clamp((p.X - prev.x) / step, -120, 120), math.clamp((p.Z - prev.z) / step, -120, 120)
		end
	end
	if prev then
		prev.x, prev.z, prev.t = p.X, p.Z, now
	else
		last[key] = { x = p.X, z = p.Z, t = now }
	end
	local mine = if passing then nil else me
	local close = mine ~= nil and near(mine.at, p.X, p.Z, NEAR)
	if not close then
		for _, o in others do
			if near(o.at, p.X, p.Z, NEAR) then
				close = true
				break
			end
		end
	end
	if not close then
		for _, o in knocked do
			if near(o.pos, p.X, p.Z, NEAR) then
				close = true
				break
			end
		end
	end
	if not close then
		return nil, false
	end
	local s = shapeOf(model, model:GetPivot())
	if not s then
		return nil, false
	end
	local sc = model:GetScale()
	local box = boxOf(s, at, sc)
	local m, i = massOf(s, sc)
	local body: Crash.Body = { vx = vx, vz = vz, w = 0, m = m, i = i }
	-- The player's car.
	if mine then
		local hit = Crash.hit(mine.box, box)
		if hit then
			local before = table.clone(mine.body)
			local closing, slide = Crash.bump(mine.box, mine.body, box, body, hit)
			local back, on = Crash.apart(mine.body.m, m, hit.depth)
			takeHit(before, mine.body, hit, back, nil)
			felt(math.max(closing, slide * 0.35))
			knock(key, model, s, at, body, closing, hit, on)
			unstick(knocked[key])
			callOut(key, model, at.Position, closing, mine, before)
			return drawn(knocked[key]), false
		end
	end
	-- Another player's car: it shoves the traffic aside.
	for _, o in others do
		local hit = Crash.hit(o.box, box)
		if hit then
			local pusher = { vx = o.body.vx, vz = o.body.vz, w = 0, m = math.huge, i = math.huge }
			local closing = Crash.bump(o.box, pusher, box, body, hit)
			knock(key, model, s, at, body, closing, hit, hit.depth)
			unstick(knocked[key])
			return drawn(knocked[key]), false
		end
	end
	-- A knocked car sliding into it, or one it's driving into.
	for _, o in knocked do
		if not near(o.pos, p.X, p.Z, NEAR) then
			continue
		end
		local ob = knockBox(o)
		local hit = Crash.hit(ob, box)
		if hit then
			local closing = Crash.bump(ob, o.body, box, body, hit)
			local speed = math.sqrt(o.body.vx ^ 2 + o.body.vz ^ 2)
			if closing <= 0 and speed < PUSHED and math.sqrt(vx * vx + vz * vz) < PUSHED then
				continue
			end
			local back, on = Crash.apart(o.body.m, m, hit.depth)
			o.pos -= Vector3.new(hit.nx * back, 0, hit.nz * back)
			o.rest = 0
			unstick(o)
			knock(key, model, s, at, body, closing, hit, on)
			unstick(knocked[key])
			return drawn(knocked[key]), false
		end
	end
	return nil, false
end

-- For the emulator (tools/emulate/crash.luau): a stand-in for the player's car, and the next frame.
Crashes._driver = nil :: (() -> Driver?)?
function Crashes._box(key: string): Crash.Box?
	local k = knocked[key]
	return if k then knockBox(k) else nil
end
function Crashes._tick()
	frame += 1
end

RunService.Heartbeat:Connect(function()
	frame += 1
end)

return Crashes
