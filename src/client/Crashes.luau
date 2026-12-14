--!strict
-- Crashes out in the world: the player's car hitting the traffic, and other players' cars.
--
-- The traffic is drawn here on each player's own screen (client/WorldLife on the roads and in the
-- cities, client/TownLife in a town), so its cars aren't physics bodies and nothing used to stop a
-- car driving straight through them. Now each traffic car asks Crashes, every frame, where to draw
-- it (Crashes.car): a car the player hits is knocked out of its lane and slides, spins and rocks
-- to a stop as the hit says (shared/Crash: a heavier car shoves a lighter one further, a hit off
-- its middle spins it), stopping short at walls and riding up kerbs. It sits a moment, then its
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

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Crash = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Crash"))
local CarDrive = require(script.Parent:WaitForChild("CarDrive")) :: any
local Sfx = require(script.Parent:WaitForChild("Sounds"):WaitForChild("Sfx")) :: any
local Emergency = require(script.Parent:WaitForChild("Emergency"))

local Crashes = {}

-- How hard a knocked car slows (studs a second, a second): rolling on along its nose its driver
-- stands on the brakes; sliding sideways its tyres scrub.
local BRAKE = 60
local SCRUB = 140
local SPIN_GRIP = 2.6 -- and how fast its spin dies away (a second)
local GRAVITY = 110 -- for a hard hit's little hop
local RECOVER = 2.2 -- seconds at a stop before its driver pulls back into the lane
local BACK_MAX = 34 -- knocked further than this from its lane: it waits out of sight instead
local PLAYER_WEIGHT = 1.5 -- the player's car counts as this much heavier than its footprint
local MAX_PUSH = 40 -- the most another player's car can change this car's speed in one bump
local NEAR = 30 -- studs between middles worth checking for a hit
local SEEN = 420 -- studs: a wreck this near and on screen doesn't vanish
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
}

-- A car taking part in this frame's hits: the player's own, or another player's.
type Driver = { box: Crash.Box, body: Crash.Body, at: Vector3 }

local player = Players.LocalPlayer
local shapes: { [Instance]: Shape } = setmetatable({}, { __mode = "k" }) :: any
local knocked: { [string]: Knock } = {}
local last: { [string]: { x: number, z: number, t: number } } = {}
local frame, prepared = 0, -1
local clock = 0 -- seconds of traffic so far (each frame's dt added up)
local me: Driver? = nil
local others: { Driver } = {}
local params: RaycastParams? = nil -- (made when first needed)
local lastSound = 0

-- A model's footprint (half its length along Z, half its width along X, and its middle), measured
-- in `frame`'s space from every part that shows, at the model's present size.
local function measure(model: Model, f: CFrame): Shape?
	local minX, maxX, minZ, maxZ = math.huge, -math.huge, math.huge, -math.huge
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") and d.Transparency < 1 then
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
	local s = shapes[model]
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
	if not root or not car then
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
	if now - lastSound < 0.25 then
		return
	end
	lastSound = now
	if closing > 32 then
		Sfx.play("arcade-crash", { volume = math.clamp(closing / 70, 0.45, 1), speed = 0.9 + math.random() * 0.2 })
	else
		Sfx.play("arcade-bump", { volume = math.clamp(closing / 32, 0.25, 0.85), speed = 0.9 + math.random() * 0.2 })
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
	-- It rocks over, away from the side it was hit on.
	local right = kk.rot.RightVector
	local side = hit.nx * right.X + hit.nz * right.Z
	kk.rollV += math.clamp(side * closing * 0.025, -2.2, 2.2)
end

local function drawn(k: Knock): CFrame
	return CFrame.new(k.pos + Vector3.new(0, k.h, 0)) * k.rot * CFrame.Angles(0, 0, k.roll)
end

local function knockBox(k: Knock): Crash.Box
	local sc = k.model:GetScale()
	return boxOf(k.shape, CFrame.new(k.pos) * k.rot, sc)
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
	table.clear(others)
	local skip: { Instance } = {}
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(skip, p.Character)
		end
		if p ~= player then
			local d = driverOf(p)
			if d then
				table.insert(others, d)
			end
		end
	end
	local copy = workspace:FindFirstChild("DrivenCar")
	if copy then
		table.insert(skip, copy)
	end
	-- This player's car against the others': its own half of each bump.
	local mine = me
	if mine then
		for _, o in others do
			if not near(o.at, mine.box.x, mine.box.z, NEAR) then
				continue
			end
			local hit = Crash.hit(mine.box, o.box)
			if hit then
				local before = table.clone(mine.body)
				local theirs = table.clone(o.body)
				local closing = Crash.bump(mine.box, mine.body, o.box, theirs, hit)
				local back = Crash.apart(mine.body.m, o.body.m, hit.depth)
				takeHit(before, mine.body, hit, back, MAX_PUSH)
				felt(closing)
			end
		end
		-- (Against the traffic, the player's car counts a little heavier: it shoves cars aside.)
		mine.body.m *= PLAYER_WEIGHT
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
			-- Into a wall, a lamp post or a tree: it stops short and bounces back a little.
			local dir = Vector3.new(b.vx / speed, 0, b.vz / speed)
			local r = k.shape.hl * k.model:GetScale()
			local from = k.pos + Vector3.new(0, 2.5, 0)
			local wall = workspace:Raycast(from, dir * (r + speed * dt), ray)
			if wall then
				local n = Vector3.new(wall.Normal.X, 0, wall.Normal.Z)
				if n.Magnitude > 0.1 then
					n = n.Unit
					local into = b.vx * n.X + b.vz * n.Z
					if into < 0 then
						b.vx -= 1.35 * into * n.X
						b.vz -= 1.35 * into * n.Z
						b.w *= 0.5
					end
				end
			end
			local f = k.rot.ZVector
			local along = b.vx * f.X + b.vz * f.Z
			local sx, sz = b.vx - f.X * along, b.vz - f.Z * along
			local side = math.sqrt(sx * sx + sz * sz)
			along = math.sign(along) * math.max(0, math.abs(along) - BRAKE * dt)
			local keep = if side > 1e-3 then math.max(0, side - SCRUB * dt) / side else 0
			b.vx = f.X * along + sx * keep
			b.vz = f.Z * along + sz * keep
			k.pos += Vector3.new(b.vx * dt, 0, b.vz * dt)
			-- The ground under it (up onto a kerb or a verge).
			local ground = workspace:Raycast(k.pos + Vector3.new(0, 6, 0), Vector3.new(0, -14, 0), ray)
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
		else
			k.rest = 0
		end
		-- The player, or another player, running into it again.
		local kb = knockBox(k)
		local function against(d: Driver, isMe: boolean)
			if not near(d.at, kb.x, kb.z, NEAR) then
				return
			end
			local hit = Crash.hit(d.box, kb)
			if not hit then
				return
			end
			local before = table.clone(d.body)
			local pusher = if isMe then d.body else { vx = d.body.vx, vz = d.body.vz, w = 0, m = math.huge, i = math.huge }
			local closing = Crash.bump(d.box, pusher, kb, b, hit)
			local ma, mb = pusher.m, b.m
			local back, on = Crash.apart(ma, mb, hit.depth)
			k.pos += Vector3.new(hit.nx * on, 0, hit.nz * on)
			k.rest = 0
			if isMe then
				takeHit(before, d.body, hit, back, nil)
				felt(closing)
				if not string.find(tostring(k.model:GetAttribute("Build") or ""), "^bike:") then
					Emergency.crash(key, k.pos, closing, workspace:GetServerTimeNow())
				end
			end
			kb = knockBox(k)
		end
		if me then
			against(me, true)
		end
		for _, o in others do
			against(o, false)
		end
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
	prepare(dt)
	local k = knocked[key]
	if k then
		-- (A wreck the police and fire engine are coming to stays where it lies till they're done:
		-- client/Emergency.)
		if k.rest > RECOVER and not Emergency.holding(key) then
			local away = (k.pos - home.Position).Magnitude
			if away <= BACK_MAX then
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
	local mine = me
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
			local closing = Crash.bump(mine.box, mine.body, box, body, hit)
			local back, on = Crash.apart(mine.body.m, m, hit.depth)
			takeHit(before, mine.body, hit, back, nil)
			felt(closing)
			knock(key, model, s, at, body, closing, hit, on)
			-- Rammed hard: the police and the fire engine are called out to it (not to a motorbike,
			-- whose rider is thrown off: the ambulance comes for them, client/WorldLife).
			if not string.find(tostring(model:GetAttribute("Build") or ""), "^bike:") then
				Emergency.crash(key, at.Position, closing, workspace:GetServerTimeNow())
			end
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
			knock(key, model, s, at, body, closing, hit, on)
			return drawn(knocked[key]), false
		end
	end
	return nil, false
end

-- For the emulator (tools/emulate/crash.luau): a stand-in for the player's car, and the next frame.
Crashes._driver = nil :: (() -> Driver?)?
function Crashes._tick()
	frame += 1
end

RunService.Heartbeat:Connect(function()
	frame += 1
end)

return Crashes
