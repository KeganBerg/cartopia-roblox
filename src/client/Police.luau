--!strict
-- Police chases in Velora City and Downtown Highvale (Kegan's pick, 2026-12-23; rules and prizes
-- in shared/Chase). On this player's own screen: the traffic's police cars (client/WorldLife) patrol
-- the streets like any other car, in their lane and stopping at the lights, and a
-- crime one sees (ramming a city car or a police car, knocking someone over, a red light, flying
-- past a police car) makes the player WANTED. The police then chase them: more cars and harder
-- tricks the more stars (PIT bumps, roadblocks, spike strips, the helicopter's spotlight). Out of
-- every police car's sight they only know where they last saw the player, and search the streets
-- round there. Unseen for a while, or tucked into a multi-storey car park with none close, and
-- they've ESCAPED: server/Chase pays the bounty. Stopped, or out of the car and running, and the
-- police pull up and an officer gets out after them (client/PoliceOfficers): held by one until the
-- bar fills, BUSTED, the bounty's gone (nothing else). Driving off or outrunning them empties it.
--
-- Chasing, the police cars drive themselves here (they aren't the traffic's): along the streets the way
-- shared/Chase.route finds, in the right-hand lane but for going round what's in their way, straight
-- at the player when they can see them, kept between the kerbs (Chase.toStreet) and never into each
-- other or the traffic (apart). The chase over, each goes back into the traffic from where it is
-- (WorldLife.join). They bump like other cars (client/Crashes.police). The HUD (the WANTED bar,
-- the meters, the cards) is client/Popups/Chase, which reads Police.state().
--
-- Never during a race (client/RaceLock), a timed quest step, the tutorial, or off the streets
-- (under them in the sewer, up on the roofs); never when Settings has chases off.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local SignText = require(Shared:WaitForChild("SignText")) :: any
local Chase = require(Shared:WaitForChild("Chase")) :: any
local Heists = require(Shared:WaitForChild("Heists")) :: any
local CityStreets = require(Shared:WaitForChild("CityStreets")) :: any
local Metro = require(Shared:WaitForChild("Metro")) :: any
local Crash = require(Shared:WaitForChild("Crash")) :: any
local store = require(Shared:WaitForChild("Game"):WaitForChild("store")) :: any
local WorldLife = require(script.Parent:WaitForChild("WorldLife")) :: any
local Crashes = require(script.Parent:WaitForChild("Crashes")) :: any
local CarDrive = require(script.Parent:WaitForChild("CarDrive")) :: any
local CarDetail = require(script.Parent:WaitForChild("CarDetail")) :: any
local Detail = require(script.Parent:WaitForChild("Detail")) :: any
local RaceLock = require(script.Parent:WaitForChild("RaceLock")) :: any
local Prefs = require(script.Parent:WaitForChild("Prefs")) :: any
local Wanted = require(script.Parent:WaitForChild("Wanted")) :: any
local Officers = require(script.Parent:WaitForChild("PoliceOfficers")) :: any
local Sfx = require(script.Parent:WaitForChild("Sounds"):WaitForChild("Sfx")) :: any

local Police = {}
-- (Previews: the player's root and whether they're driving, instead of the real player's.)
Police._where = nil :: (() -> (any, boolean))?
Police._clock = nil :: (() -> number)?

local HIDDEN = CFrame.new(0, -10000, 0)
local PATROL_SPEED = 46
local LANE = 5.5 -- studs right of the street's middle they drive (client/WorldLife's CITY_LANE)
local LOOK = 60 -- studs ahead a police car looks for cars in its way
local ROOM = 0.8 -- studs kept between a police car's sides and whatever it goes round
local SPAWN_NEAR, SPAWN_FAR = 260, 480 -- studs from the player a new police car turns up (out of sight)...
local FIRST_NEAR, FIRST_FAR = 120, 300 -- ...and the first one after them, if there's none this near already
local ARRIVE = 8 -- seconds the first police car's told where the player is, on its way
local RUSH = 1.4 -- how much faster than usual it drives till it's caught up
local DIRECT = 170 -- studs: this near and in sight, a police car drives straight at the player
local STAND_OFF = 22 -- below PIT_FROM stars they keep this far behind, not ramming
local SIREN_EVERY = 1.4
local SIREN_RANGE = 320
local ROUTE_EVERY = 1.2 -- seconds between a police car's route updates
local BLOCK_EVERY = 22 -- seconds between roadblocks (3 stars and up)
local SPIKE_EVERY = 16 -- and spike strips (4 stars and up)
local AHEAD_BLOCK, AHEAD_SPIKE = 300, 230 -- studs ahead of the player they're laid
local HELI_UP = 85 -- the helicopter's height over the street
local CONE_K = 1.5 -- cones at the traffic's size (shared/Roadworks' cone, scaled)

export type Cop = {
	model: Model,
	detail: any,
	flash: { BasePart },
	x: number,
	z: number,
	a: number, -- heading: its nose along (sin a, cos a), as car models face +Z
	speed: number,
	pushX: number,
	pushZ: number,
	hl: number,
	hw: number,
	mode: "chase" | "leave", -- (leave: the chase is over, it's off back into the traffic)
	route: { { number } }, -- world { x, z } points ahead
	routeAt: number,
	siren: number,
	seen: boolean,
	hitAt: number,
	officer: any, -- its officer, out of the car (client/PoliceOfficers), or nil: at the wheel
	side: number, -- how far right of the street's middle it's driving (studs)
	look: { number }?, -- where it's searching (world), the player out of sight
}

type Block = { kind: "block" | "spike", parts: { Instance }, cops: { Cop }, x: number, z: number, ax: number, az: number, len: number, age: number, done: boolean }

export type State = {
	stars: number,
	bounty: number,
	-- The meters: 0..1 each (losing them, hiding in a car park, being busted).
	losing: number,
	hiding: number,
	bust: number,
	foot: boolean, -- the bust bar's for someone on foot
	-- A player cop's BUSTED bar on you (server/Chase judges those; 0..1).
	copBust: number,
	-- A result to show (client/Popups/Chase clears it): "busted" with the bounty lost.
	result: { kind: string, stars: number, bounty: number, by: string? }?,
	since: number, -- when this chase began (os.clock)
	cops: number,
}

local me = Players.LocalPlayer
local folder: Folder? = nil
local cops: { Cop } = {}
local spare: { Cop } = {}
local blocks: { Block } = {}
local heli: { model: Model, rotor: BasePart, tail: BasePart, beam: Beam?, ring: BasePart, x: number, z: number, y: number, spin: number }? = nil
local district: any = nil

local state: State = { stars = 0, bounty = 0, losing = 0, hiding = 0, bust = 0, foot = false, copBust = 0, result = nil, since = 0, cops = 0 }
local unseen = 0 -- seconds out of every police car's sight
-- Where any of the police last saw the player, and the way they were going: out of sight, the
-- police know no more than this.
local lastX, lastZ, lastVX, lastVZ = 0, 0, 0, 0
local slowFor = 0 -- seconds the player's been nearly stopped, or on foot
local quickFor = 0 -- seconds they've been driving off since (a jolt in a jam isn't driving off)
local starClock = 0 -- seconds of chase (seen) toward the next star
local lastCrime = -math.huge
local lastEscape = -math.huge
-- A heist's alarm forced this chase on (the player's HeistStars, server/Heists): no bounty of its
-- own (the WANTED bar shows the heist's take, Police.take), and it ends when the server says.
local forced = false
local heistOver = false -- (its escape or bust sent: no new chase till the server clears HeistStars)
local nextBlock, nextSpike = 0, 0
local lastPos: Vector3? = nil
local garages: { { number } }? = nil
local lastVel = Vector3.zero -- the player's car's, as of the last frame
local arrived = false -- a police car's caught up with the player this chase
local fedUp = 0 -- 0..1: how close the police are to coming after someone not wanted (Chase.crime)

-- Seconds, for the chase's timers (previews run their own clock).
local function clockNow(): number
	local f = Police._clock
	return if f then f() else os.clock()
end

local function phone(): boolean
	return Detail.low()
end

local function remote(): RemoteEvent?
	local f = ReplicatedStorage:FindFirstChild("Cartopia")
	local r = f and f:FindFirstChild("Chase")
	return if r and r:IsA("RemoteEvent") then r else nil
end

local function send(...: any)
	local r = remote()
	if r then
		r:FireServer(...)
	end
end

local function level(): number
	local ok, s = pcall(function()
		return store.useGame.getState()
	end)
	return if ok and s then tonumber(s.level) or 1 else 1
end

-- The player's root and whether they're at the wheel.
local function where(): (BasePart?, boolean)
	local fake = Police._where
	if fake then
		return fake()
	end
	local c = me.Character
	local root = c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
	return root, CarDrive.isActive() and me:GetAttribute("Driving") == true
end

-- Whether a chase may happen now (anywhere it may, crimes count).
local function allowed(root: BasePart?): boolean
	if Police._where then
		return root ~= nil
	end
	-- (A heist's alarm: the police come whatever the Settings say, server/Heists.)
	if root and type(me:GetAttribute("HeistStars")) == "number" then
		return true
	end
	if not root or not Prefs.get().chases or RaceLock.active() then
		return false
	end
	-- (An After Dark drift battle, and a few seconds after: client/AfterDarkBattle; or one of its
	-- rival races, server/AfterDark.)
	if me:GetAttribute("AfterDarkBattle") == true or me:GetAttribute("AfterDarkRacing") == true then
		return false
	end
	local leg = me:GetAttribute("QuestLeg")
	if type(leg) == "string" and leg ~= "" then
		return false
	end
	local ok, s = pcall(function()
		return store.useGame.getState()
	end)
	if ok and s and (s.tutorial or 99) < 99 then
		return false
	end
	return true
end

-- The district the player's on the streets of (not under or over them).
local function streetsAt(root: BasePart, margin: number): any
	local d = CityStreets.at(root.Position.X, root.Position.Z, margin)
	if d and math.abs(root.Position.Y - d.y) < 14 then
		return d
	end
	return nil
end

local function onScreen(p: Vector3): boolean
	local cam = workspace.CurrentCamera
	if not cam then
		return false
	end
	local v, on = cam:WorldToViewportPoint(p)
	return on and v.Z > 0 and v.Z < 700
end

---------------------------------------------------------------------------------------------------
-- Sight.

local ray: RaycastParams? = nil
local rayAt = -1
local function sightParams(): RaycastParams
	local now = clockNow()
	local r = ray or RaycastParams.new()
	if now - rayAt > 1 then
		rayAt = now
		r.FilterType = Enum.RaycastFilterType.Exclude
		r.RespectCanCollide = true
		local skip: { Instance } = {}
		for _, p in Players:GetPlayers() do
			if p.Character then
				table.insert(skip, p.Character)
			end
		end
		for _, n in { "PoliceChase", "RoadTraffic", "DrivenCar", "Riders" } do
			local f = workspace:FindFirstChild(n)
			if f then
				table.insert(skip, f)
			end
		end
		r.FilterDescendantsInstances = skip
	end
	ray = r
	return r
end

-- Whether a police car at a sees p (in range, nothing solid between).
local function sees(ax: number, ay: number, az: number, p: Vector3, range: number): boolean
	local dx, dz = p.X - ax, p.Z - az
	local d2 = dx * dx + dz * dz
	if d2 > range * range then
		return false
	end
	if d2 < 45 * 45 then
		return true
	end
	local from = Vector3.new(ax, ay + 4, az)
	local hit = workspace:Raycast(from, Vector3.new(p.X, p.Y + 2, p.Z) - from, sightParams())
	return hit == nil
end

-- Whether the player could see something there: on screen, and no building in the way.
local function inView(p: Vector3): boolean
	local cam = workspace.CurrentCamera
	return cam ~= nil and onScreen(p) and workspace:Raycast(cam.CFrame.Position, p - cam.CFrame.Position, sightParams()) == nil
end

-- Whether any police see something at p: patrols in the traffic and these police cars. After
-- someone (`alert`) they see all round; else only what's up the street ahead of them, or close by.
local function witnessed(p: Vector3, alert: boolean): boolean
	local y = if district then district.y else p.Y
	for _, c in cops do
		if (alert or Chase.spots(p.X - c.x, p.Z - c.z, math.sin(c.a), math.cos(c.a))) and sees(c.x, y, c.z, p, Chase.SEE) then
			return true
		end
	end
	for _, at in WorldLife.patrols() do
		-- (Car models face +Z.)
		local face = at.ZVector
		if (alert or Chase.spots(p.X - at.X, p.Z - at.Z, face.X, face.Z)) and sees(at.X, at.Y, at.Z, p, Chase.SEE) then
			return true
		end
	end
	return false
end

-- The other players on duty as police (server/Chase), at the wheel of their duty car: where.
local function playerCops(): { Vector3 }
	local out = {}
	for _, p in Players:GetPlayers() do
		if p ~= me and p:GetAttribute("OnDuty") == true then
			local c = p.Character
			local root = c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
			if root then
				table.insert(out, root.Position)
			end
		end
	end
	return out
end

-- Whether the local player's on duty as police (no crimes, no chases for them).
local function onDuty(): boolean
	return me:GetAttribute("OnDuty") == true
end

---------------------------------------------------------------------------------------------------
-- Police cars.

local function holder(): Folder
	local f = folder
	if f and f.Parent then
		return f
	end
	local n = Instance.new("Folder")
	n.Name = "PoliceChase"
	n.Parent = workspace
	folder = n
	return n
end

local function lights(c: Cop, on: boolean, phase: boolean)
	local a, b = c.flash[1], c.flash[2]
	if not a or not b then
		return
	end
	local la, lb = on and phase, on and not phase
	if (a.Transparency == 0) ~= la then
		a.Transparency = if la then 0 else 1
		local l = a:FindFirstChildOfClass("PointLight")
		if l then
			l.Enabled = la
		end
	end
	if (b.Transparency == 0) ~= lb then
		b.Transparency = if lb then 0 else 1
		local l = b:FindFirstChildOfClass("PointLight")
		if l then
			l.Enabled = lb
		end
	end
end

local function newCop(): Cop?
	local c = table.remove(spare)
	if c then
		return c
	end
	local m, detail, flash = WorldLife.policeCar()
	if not m then
		return nil
	end
	m.Name = "PoliceCar"
	m:PivotTo(HIDDEN)
	m.Parent = holder()
	local size = m:GetExtentsSize()
	return {
		model = m,
		detail = detail,
		flash = flash or {},
		x = 0,
		z = 0,
		a = 0,
		speed = 0,
		pushX = 0,
		pushZ = 0,
		hl = math.max(4, size.Z / 2),
		hw = math.max(2.5, size.X / 2),
		mode = "chase",
		route = {},
		routeAt = 0,
		siren = 0,
		seen = false,
		hitAt = -math.huge,
		officer = nil,
		side = LANE,
		look = nil,
	}
end

local function park(c: Cop)
	if c.officer then
		Officers.away(c.officer)
		c.officer = nil
	end
	Officers.gone(c.model)
	c.look, c.side = nil, LANE
	c.model:PivotTo(HIDDEN)
	lights(c, false, false)
	c.route = {}
	table.insert(spare, c)
end

-- The cars round the police this frame (WorldLife.boxes): each one's outline and speed.
type Other = { box: any, vx: number, vz: number }
local traffic: { Other } = {}

-- Whether nobody (police, traffic) is within `r` studs of world (x, z).
local function free(x: number, z: number, r: number): boolean
	for _, c in cops do
		if (c.x - x) ^ 2 + (c.z - z) ^ 2 < (r + c.hl) ^ 2 then
			return false
		end
	end
	for _, o in traffic do
		if (o.box.x - x) ^ 2 + (o.box.z - z) ^ 2 < (r + o.box.hl) ^ 2 then
			return false
		end
	end
	return true
end

-- A spot on the streets `from`..`to` studs from the player and out of their sight (behind them
-- if it can be), facing toward them along the street. World x, z and heading.
local function spawnSpot(d: any, p: Vector3, look: Vector3, from: number, to: number): (number?, number?, number?)
	local best: { { number } } = {}
	local lx0, lz0 = CityStreets.toLocal(d, p.X, p.Z)
	-- (At a crossing, or for the first one after them halfway along a street too.)
	local first = from == FIRST_NEAR
	local spots: { { number } } = {}
	for i, xi in d.xs do
		for j, zj in d.zs do
			table.insert(spots, { xi, zj })
			if first and d.xs[i + 1] then
				table.insert(spots, { (xi + d.xs[i + 1]) / 2, zj })
			end
			if first and d.zs[j + 1] then
				table.insert(spots, { xi, (zj + d.zs[j + 1]) / 2 })
			end
		end
	end
	for _, q in spots do
		local xi, zj = q[1], q[2]
		local dx, dz = xi - lx0, zj - lz0
		local dist = math.sqrt(dx * dx + dz * dz)
		if dist >= from and dist <= to then
			local wx, wz = CityStreets.toWorld(d, xi, zj)
			local at = Vector3.new(wx, d.y + 3, wz)
			if not (if first then inView(at) else onScreen(at)) and Chase.onStreet(d, xi, zj) and free(wx, wz, 16) then
				local behind = -((wx - p.X) * look.X + (wz - p.Z) * look.Z) / dist
				table.insert(best, { wx, wz, behind + math.random() * 0.6 })
			end
		end
	end
	if #best == 0 then
		return nil, nil, nil
	end
	table.sort(best, function(a, b)
		return a[3] > b[3]
	end)
	local pick = best[math.random(1, math.min(3, #best))]
	return pick[1], pick[2], math.atan2(p.X - pick[1], p.Z - pick[2])
end

local function addCop(d: any, p: Vector3, look: Vector3, top: number): Cop?
	local x, z, a = nil :: number?, nil :: number?, nil :: number?
	if #cops == 0 then
		x, z, a = spawnSpot(d, p, look, FIRST_NEAR, FIRST_FAR)
	end
	if not x then
		x, z, a = spawnSpot(d, p, look, SPAWN_NEAR, SPAWN_FAR)
	end
	if not x or not z or not a then
		return nil
	end
	local c = newCop()
	if not c then
		return nil
	end
	c.x, c.z, c.a = x, z, a
	c.speed = math.max(40, top * 0.8)
	c.mode = "chase"
	c.route, c.routeAt = {}, 0
	c.pushX, c.pushZ = 0, 0
	table.insert(cops, c)
	return c
end

-- Points along the streets from a police car to world (tx, tz), as world { x, z }.
local function routeTo(d: any, c: Cop, tx: number, tz: number): { { number } }
	local x0, z0 = CityStreets.toLocal(d, c.x, c.z)
	local x1, z1 = CityStreets.toLocal(d, tx, tz)
	local out = {}
	for _, q in Chase.route(d, x0, z0, x1, z1) do
		local wx, wz = CityStreets.toWorld(d, q[1], q[2])
		table.insert(out, { wx, wz })
	end
	return out
end

local function wrap(a: number): number
	return (a + math.pi) % (2 * math.pi) - math.pi
end

-- What to steer for on the way to gx, gz: itself if it's along the street the car is on (or
-- near), else the crossing ahead on this street first, where it turns.
local function carrot(d: any, c: Cop, gx: number, gz: number): (number, number)
	local lx, lz = CityStreets.toLocal(d, c.x, c.z)
	local tx, tz = CityStreets.toLocal(d, gx, gz)
	if math.abs(tx - lx) < 24 or math.abs(tz - lz) < 24 or (tx - lx) ^ 2 + (tz - lz) ^ 2 < 60 * 60 then
		return gx, gz
	end
	local i, j = Chase.crossing(d, lx, lz)
	local xi, zj = d.xs[i], d.zs[j]
	local onX = math.abs(lx - xi) < math.abs(lz - zj) -- on the street along z (x = xi)
	local cx, cz
	if onX then
		-- Along z to the crossing toward the goal's side.
		local best, bz = math.huge, zj
		for _, z in d.zs do
			local dz = math.abs(z - lz) + math.abs(tz - z)
			if dz < best then
				best, bz = dz, z
			end
		end
		cx, cz = xi, bz
	else
		local best, bx = math.huge, xi
		for _, x in d.xs do
			local dx = math.abs(x - lx) + math.abs(tx - x)
			if dx < best then
				best, bx = dx, x
			end
		end
		cx, cz = bx, zj
	end
	return CityStreets.toWorld(d, cx, cz)
end

-- A police car as an outline (shared/Crash).
local function outline(c: Cop): any
	return Crash.box(c.x, c.z, math.sin(c.a), math.cos(c.a), c.hl, c.hw)
end

-- On the way along a street to gx, gz: where to steer for to keep to the right-hand lane, or to go
-- round whoever's in it (down the middle, then the far side, whichever's clear), and how fast it can
-- go behind them if there's no way round.
local function laneTo(d: any, c: Cop, gx: number, gz: number, dt: number): (number, number, number)
	local lx, lz = CityStreets.toLocal(d, c.x, c.z)
	local tx, tz = CityStreets.toLocal(d, gx, gz)
	local i, j = Chase.crossing(d, lx, lz)
	local onX = math.abs(tx - lx) > math.abs(tz - lz)
	local line = if onX then d.zs[j] else d.xs[i]
	local at, to = if onX then lx else lz, if onX then tx else tz
	local dir = if to >= at then 1 else -1
	if math.abs((if onX then lz else lx) - line) > 20 then
		return gx, gz, math.huge
	end
	-- Right of a car facing +x is +z; facing +z, -x.
	local right = if onX then dir else -dir
	-- Who's ahead on this street: how far, how far right of its middle, how fast they're going its way.
	local ways = { LANE, 0, -LANE }
	local best, bestRoom, cap = LANE, -1, math.huge
	for _, way in ways do
		local room, speed = math.huge, math.huge
		local function look(box: any, vx: number, vz: number)
			local ox, oz = CityStreets.toLocal(d, box.x, box.z)
			local ahead = ((if onX then ox else oz) - at) * dir
			local side = ((if onX then oz else ox) - line) * right
			local fx, fz = CityStreets.toLocal(d, box.fx, box.fz)
			local turned = math.abs(if onX then fx else fz)
			local long = box.hl * turned + box.hw * (1 - turned)
			local wide = box.hw * turned + box.hl * (1 - turned)
			local gap = ahead - long - c.hl
			if ahead > 0 and gap < LOOK and math.abs(side - way) < wide + c.hw + ROOM and gap < room then
				local wx, wz = CityStreets.toLocal(d, vx, vz)
				room, speed = gap, (if onX then wx else wz) * dir
			end
		end
		for _, o in traffic do
			look(o.box, o.vx, o.vz)
		end
		for _, o in cops do
			if o ~= c then
				look(outline(o), math.sin(o.a) * o.speed, math.cos(o.a) * o.speed)
			end
		end
		if room > bestRoom + 12 then
			best, bestRoom = way, room
			-- (As fast as it can go and still be down to their speed by the time it's there.)
			cap = if room == math.huge then math.huge else math.sqrt(math.max(0, speed) ^ 2 + 2 * 60 * math.max(0, room - 3))
		end
		if room == math.huge then
			break
		end
	end
	c.side += math.clamp(best - c.side, -14 * dt, 14 * dt)
	local s = at + dir * math.min(math.abs(to - at), 20 + c.speed * 0.3)
	local across = line + right * c.side
	local wx, wz = CityStreets.toWorld(d, if onX then s else across, if onX then across else s)
	return wx, wz, cap
end

-- One police car's frame: steer for gx, gz at up to `top`, then kept on the street. `lane`: on its
-- way along the streets, in its lane (else straight for it).
local function drive(d: any, c: Cop, gx: number, gz: number, top: number, dt: number, lane: boolean)
	gx, gz = carrot(d, c, gx, gz)
	if lane then
		local cap
		gx, gz, cap = laneTo(d, c, gx, gz, dt)
		top = math.min(top, cap)
	end
	local want = math.atan2(gx - c.x, gz - c.z)
	local diff = wrap(want - c.a)
	local rate = (3.2 - math.clamp(c.speed / 120, 0, 1) * 1.4) * math.clamp(c.speed / 12, 0.2, 1)
	c.a = wrap(c.a + math.clamp(diff, -rate * dt, rate * dt))
	local t = top * math.clamp(1 - math.abs(diff) / math.pi * 1.4, 0.3, 1)
	c.speed += math.clamp(t - c.speed, -90 * dt, 48 * dt)
	local fx, fz = math.sin(c.a), math.cos(c.a)
	local nx = c.x + (fx * c.speed + c.pushX) * dt
	local nz = c.z + (fz * c.speed + c.pushZ) * dt
	local k = math.exp(-3 * dt)
	c.pushX *= k
	c.pushZ *= k
	local lx, lz = CityStreets.toLocal(d, nx, nz)
	local sx, sz = Chase.toStreet(d, lx, lz)
	if math.abs(sx - lx) + math.abs(sz - lz) > 0.05 then
		-- (Along the kerb, a little slower: it scrubs.)
		c.speed *= math.exp(-1.2 * dt)
		nx, nz = CityStreets.toWorld(d, sx, sz)
	end
	c.x, c.z = nx, nz
end

-- One police car's frame pulling up where it is (its officer's out, or about to be).
local function brake(c: Cop, dt: number)
	c.speed = math.max(0, c.speed - 90 * dt)
	c.x += (math.sin(c.a) * c.speed + c.pushX) * dt
	c.z += (math.cos(c.a) * c.speed + c.pushZ) * dt
	local k = math.exp(-3 * dt)
	c.pushX *= k
	c.pushZ *= k
	if district then
		local lx, lz = CityStreets.toLocal(district, c.x, c.z)
		c.x, c.z = CityStreets.toWorld(district, Chase.toStreet(district, lx, lz))
	end
end

-- Where a police car looks for a player none of them can see: where they were last seen first
-- (on a little the way they were going), then the crossings round there, further out as it goes on.
local function searchSpot(d: any, c: Cop, first: boolean): { number }
	local cx, cz = lastX + lastVX * 1.5, lastZ + lastVZ * 1.5
	if first then
		return { cx, cz }
	end
	local lx, lz = CityStreets.toLocal(d, cx, cz)
	local reach = 180 + unseen * 14
	local near: { { number } } = {}
	for _, xi in d.xs do
		for _, zj in d.zs do
			if (xi - lx) ^ 2 + (zj - lz) ^ 2 < reach * reach then
				local wx, wz = CityStreets.toWorld(d, xi, zj)
				if (wx - c.x) ^ 2 + (wz - c.z) ^ 2 > 50 * 50 then
					table.insert(near, { wx, wz })
				end
			end
		end
	end
	return if #near > 0 then near[math.random(1, #near)] else { cx, cz }
end

local function draw(c: Cop, y: number, eye: Vector3, dt: number)
	local cf = CFrame.new(c.x, y, c.z) * CFrame.Angles(0, c.a, 0)
	if c.detail then
		CarDetail.place(c.detail, cf, (cf.Position - eye).Magnitude, dt)
	else
		c.model:PivotTo(cf)
	end
end

-- Keeps the police cars out of each other, the roadblocks' and the traffic: any two whose outlines
-- meet are moved apart the shortest way (a police car pulled up, or someone else's, stays put).
local APART = 0.5 -- studs left between them
local function apart()
	-- A few rounds, as moving out of one can be into another.
	for _ = 1, 4 do
		local moved = false
		local function out(c: Cop, box: any, share: number, v: number)
			local mine = outline(c)
			mine.hl += APART
			mine.hw += APART / 2
			local hit = Crash.hit(mine, box)
			if hit then
				c.x -= hit.nx * hit.depth * share
				c.z -= hit.nz * hit.depth * share
				moved = true
				-- (Nose into the back of them: no faster than they're going.)
				if hit.nx * math.sin(c.a) + hit.nz * math.cos(c.a) > 0.7 then
					c.speed = math.min(c.speed, math.max(0, v))
				end
			end
		end
		for i, a in cops do
			for j = i + 1, #cops do
				local b = cops[j]
				local stillA, stillB = a.speed < 1, b.speed < 1
				local share = if stillA == stillB then 0.5 elseif stillA then 0 else 1
				local va = b.speed * math.cos(b.a - a.a)
				local vb = a.speed * math.cos(b.a - a.a)
				local boxA, boxB = outline(a), outline(b)
				if (a.x - b.x) ^ 2 + (a.z - b.z) ^ 2 < (a.hl + b.hl + 4) ^ 2 then
					if share > 0 then
						out(a, boxB, share, va)
					end
					if share < 1 then
						out(b, boxA, 1 - share, vb)
					end
				end
			end
			for _, b in blocks do
				for _, k in b.cops do
					out(a, outline(k), 1, 0)
				end
			end
			for _, o in traffic do
				if (o.box.x - a.x) ^ 2 + (o.box.z - a.z) ^ 2 < (o.box.hl + a.hl + 4) ^ 2 then
					out(a, o.box, 1, o.vx * math.sin(a.a) + o.vz * math.cos(a.a))
				end
			end
		end
		if not moved then
			break
		end
	end
end

---------------------------------------------------------------------------------------------------
-- Roadblocks, spike strips, the helicopter.

local function part(name: string, size: Vector3, cf: CFrame, color: string, material: Enum.Material?, parent: Instance): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Size = size
	p.CFrame = cf
	p.Color = Color3.fromHex(color)
	p.Material = material or Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

-- A traffic cone (shared/Roadworks' cone at the traffic's size): square base, three orange tiers
-- and a white band.
local function cone(at: CFrame, parent: Instance)
	local K = CONE_K
	local up = CFrame.Angles(0, 0, math.pi / 2)
	part("ConeBase", Vector3.new(0.9, 0.12, 0.9) * K, at * CFrame.new(0, 0.06 * K, 0), "#2a2a2a", nil, parent)
	part("ConeBody", Vector3.new(0.4, 0.66, 0.66) * K, at * CFrame.new(0, 0.32 * K, 0) * up, "#ff6d00", nil, parent).Shape = Enum.PartType.Cylinder
	part("ConeMid", Vector3.new(0.3, 0.52, 0.52) * K, at * CFrame.new(0, 0.66 * K, 0) * up, "#ff6d00", nil, parent).Shape = Enum.PartType.Cylinder
	part("ConeBand", Vector3.new(0.28, 0.4, 0.4) * K, at * CFrame.new(0, 0.95 * K, 0) * up, "#f5f5f5", nil, parent).Shape = Enum.PartType.Cylinder
	part("ConeTip", Vector3.new(0.36, 0.27, 0.27) * K, at * CFrame.new(0, 1.27 * K, 0) * up, "#ff6d00", nil, parent).Shape = Enum.PartType.Cylinder
end

-- Where on the player's street a thing goes `ahead` studs in front of them: the street's middle
-- line there, the way across it (world), and half the street's width. nil if that's off the grid.
local function ahead(d: any, p: Vector3, look: Vector3, dist: number): (number?, number?, number?, number?, number?)
	local lx, lz = CityStreets.toLocal(d, p.X, p.Z)
	local fx, fz = CityStreets.toLocal(d, look.X, look.Z)
	local along = if math.abs(fx) > math.abs(fz) then "x" else "z"
	local sign = if along == "x" then math.sign(fx) else math.sign(fz)
	local line, s
	if along == "x" then
		-- Driving along x: on the street z = the nearest line.
		local best = math.huge
		for _, zj in d.zs do
			if math.abs(zj - lz) < best then
				best, line = math.abs(zj - lz), zj
			end
		end
		s = lx + sign * dist
		if best > 30 or s < d.xs[1] or s > d.xs[#d.xs] then
			return nil
		end
	else
		local best = math.huge
		for _, xi in d.xs do
			if math.abs(xi - lx) < best then
				best, line = math.abs(xi - lx), xi
			end
		end
		s = lz + sign * dist
		if best > 30 or s < d.zs[1] or s > d.zs[#d.zs] then
			return nil
		end
	end
	-- (Not in the middle of a crossing: just short of it.)
	local list = if along == "x" then d.xs else d.zs
	for _, c in list do
		if math.abs(c - s) < 34 then
			s = c - sign * 34
		end
	end
	local half = CityStreets.halfAt(d, along, line, s)
	local qx, qz = if along == "x" then s else line, if along == "x" then line else s
	if not Chase.onStreet(d, qx, qz) then
		return nil
	end
	local wx, wz = CityStreets.toWorld(d, qx, qz)
	local ax, az = CityStreets.toWorld(d, if along == "x" then 0 else 1, if along == "x" then 1 else 0)
	return wx, wz, ax, az, half
end

-- Two police cars across the street with their lights going, cones in the gap between, and a gap
-- at one kerb wide enough to squeeze a car through.
local function roadblock(d: any, p: Vector3, look: Vector3): Block?
	local x, z, ax, az, half = ahead(d, p, look, AHEAD_BLOCK)
	if not x or not z or not ax or not az or not half then
		return nil
	end
	-- (Never on top of the traffic.)
	if not free(x, z, half) then
		return nil
	end
	local m = Instance.new("Model")
	m.Name = "Roadblock"
	m.Parent = holder()
	local block: Block = { kind = "block", parts = { m }, cops = {}, x = x, z = z, ax = ax, az = az, len = half, age = 0, done = false }
	local gapSide = if math.random() < 0.5 then -1 else 1
	local facing = math.atan2(ax, az)
	for i, off in { -0.42, 0.2 } do
		local c = newCop()
		if c then
			local o = off * half * -gapSide
			c.x, c.z = x + ax * o, z + az * o
			c.a = facing + (if i == 1 then 0.35 else -0.35)
			c.speed = 0
			c.mode = "chase"
			table.insert(block.cops, c)
		end
	end
	-- Cones between them and on toward the gap's far side.
	for _, o in { -0.08, 0.5 } do
		local q = o * half * -gapSide
		cone(CFrame.new(x + ax * q, d.y, z + az * q), m)
	end
	return block
end

-- A spike strip across most of the street: a dark steel bar with rows of teeth and yellow ends.
local function spikes(d: any, p: Vector3, look: Vector3): Block?
	local x, z, ax, az, half = ahead(d, p, look, AHEAD_SPIKE)
	if not x or not z or not ax or not az or not half then
		return nil
	end
	local m = Instance.new("Model")
	m.Name = "SpikeStrip"
	m.Parent = holder()
	local len = half * 1.5
	local base = CFrame.new(x, d.y + 0.08, z) * CFrame.Angles(0, math.atan2(ax, az), 0)
	-- (Its length runs across the street: the frame's +Z is across.)
	part("Bar", Vector3.new(1.3, 0.16, len), base, "#30333a", Enum.Material.Metal, m)
	for _, sd in { -1, 1 } do
		part("End", Vector3.new(1.5, 0.3, 1.1), base * CFrame.new(0, 0.07, sd * (len / 2 + 0.4)), "#ffc400", nil, m)
	end
	local n = math.floor(len / 1.4)
	for i = 0, n do
		local t = -len / 2 + 0.7 + i * (len - 1.4) / math.max(1, n)
		for _, r in { -0.35, 0.35 } do
			part("Tooth", Vector3.new(0.18, 0.4, 0.18), base * CFrame.new(r, 0.24, t) * CFrame.Angles(0, math.pi / 4, 0), "#c9ced6", Enum.Material.Metal, m)
		end
	end
	return { kind = "spike", parts = { m }, cops = {}, x = x, z = z, ax = ax, az = az, len = len / 2, age = 0, done = false }
end

local function dropBlock(b: Block)
	for _, inst in b.parts do
		inst:Destroy()
	end
	for _, c in b.cops do
		park(c)
	end
	b.cops = {}
end

-- The police helicopter: a navy and white body with a tinted glass nose, tail boom and fin, skids,
-- a two-blade main rotor and tail rotor turning, red and blue lights, and its spotlight: a soft
-- beam down to a glowing ring on the street round the player.
local function buildHeli(): any
	local m = Instance.new("Model")
	m.Name = "PoliceHelicopter"
	local root = CFrame.new()
	local NAVY, WHITE, GLASS, DARK = "#1b2a4a", "#f2f4f8", "#7fb6d9", "#22252b"
	local function ellipsoid(name: string, size: Vector3, cf: CFrame, color: string, mat: Enum.Material?, tr: number?): Part
		local p = part(name, size, cf, color, mat, m)
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Parent = p
		p.Transparency = tr or 0
		return p
	end
	local body = ellipsoid("Body", Vector3.new(8, 7.5, 17), root, NAVY)
	ellipsoid("Belly", Vector3.new(7.6, 4.2, 15.5), root * CFrame.new(0, -1.9, 0.3), WHITE)
	ellipsoid("Nose", Vector3.new(7, 5.6, 8), root * CFrame.new(0, 0.6, 5.6), GLASS, Enum.Material.Glass, 0.25)
	part("Boom", Vector3.new(1.6, 1.8, 15), root * CFrame.new(0, 1.2, -14), NAVY, nil, m)
	part("BoomStripe", Vector3.new(1.65, 0.5, 15), root * CFrame.new(0, 0.6, -14), WHITE, nil, m)
	part("Fin", Vector3.new(0.5, 6, 3.6), root * CFrame.new(0, 3.6, -21.2) * CFrame.Angles(-0.3, 0, 0), NAVY, nil, m)
	part("Stab", Vector3.new(6.5, 0.35, 2.2), root * CFrame.new(0, 1.3, -18.5), NAVY, nil, m)
	part("Mast", Vector3.new(1.4, 1.6, 1.4), root * CFrame.new(0, 4.4, 0.4), DARK, Enum.Material.Metal, m)
	part("Engine", Vector3.new(4, 1.8, 7), root * CFrame.new(0, 3.6, -2), NAVY, nil, m)
	for _, sd in { -1, 1 } do
		local skid = part("Skid", Vector3.new(15, 0.5, 0.5), root * CFrame.new(sd * 3.9, -5, 0.5) * CFrame.Angles(0, math.pi / 2, 0), DARK, Enum.Material.Metal, m)
		skid.Shape = Enum.PartType.Cylinder
		for _, zz in { -3.5, 4 } do
			part("Strut", Vector3.new(0.35, 2.6, 0.35), root * CFrame.new(sd * 3.4, -3.8, zz) * CFrame.Angles(0, 0, sd * 0.35), DARK, Enum.Material.Metal, m)
		end
		local nav = part("Nav", Vector3.new(0.5, 0.5, 0.5), root * CFrame.new(sd * 3.3, 3, -20.5), if sd < 0 then "#ff2b2b" else "#2f6bff", Enum.Material.Neon, m)
		nav.Shape = Enum.PartType.Ball
	end
	-- POLICE down each side of the white belly.
	for _, face in { Enum.NormalId.Left, Enum.NormalId.Right } do
		local g = Instance.new("SurfaceGui")
		g.Face = face
		g.CanvasSize = Vector2.new(300, 60)
		g.LightInfluence = 0.6
		g.Parent = part("Side", Vector3.new(7.7, 1.6, 8), root * CFrame.new(0, -1.3, -0.5), WHITE, nil, m)
		local t = Instance.new("TextLabel")
		t.BackgroundTransparency = 1
		t.Size = UDim2.fromScale(1, 1)
		t.Font = Enum.Font.LuckiestGuy
		t.TextScaled = true
		t.Text = "POLICE"
		t.TextColor3 = Color3.fromHex(NAVY)
		SignText.sides(t)
		SignText.mark(t, "LuckiestGuy")
		t.Parent = g
	end
	local rotor = part("Rotor", Vector3.new(36, 0.25, 1.4), root * CFrame.new(0, 5.4, 0.4), DARK, Enum.Material.Metal, m)
	part("Rotor2", Vector3.new(1.4, 0.25, 36), root * CFrame.new(0, 5.4, 0.4), DARK, Enum.Material.Metal, m).Name = "RotorB"
	local tail = part("TailRotor", Vector3.new(0.25, 5.5, 0.8), root * CFrame.new(0.9, 3.2, -21.4), DARK, Enum.Material.Metal, m)
	-- The spotlight: a lamp under the nose, a beam from it to a glow on the street.
	local lamp = part("Lamp", Vector3.new(1.2, 1.2, 1.2), root * CFrame.new(0, -3.6, 5.5), "#fff6d8", Enum.Material.Neon, m)
	lamp.Shape = Enum.PartType.Ball
	local ring = part("Spot", Vector3.new(30, 0.1, 30), CFrame.new(0, -10000, 0), "#fff6d8", nil, holder())
	ring.Transparency = 1
	local glow = Instance.new("Decal")
	glow.Face = Enum.NormalId.Top
	glow.Texture = "rbxasset://textures/particles/forcefield_glow_main.dds"
	glow.Color3 = Color3.fromHex("#fff2c4")
	glow.Transparency = 0.25
	glow.Parent = ring
	local light = Instance.new("SpotLight")
	light.Face = Enum.NormalId.Bottom
	light.Angle = 30
	light.Range = 120
	light.Brightness = 3
	light.Color = Color3.fromHex("#fff2c4")
	light.Parent = lamp
	local a0 = Instance.new("Attachment")
	a0.Parent = lamp
	local a1 = Instance.new("Attachment")
	a1.Parent = ring
	local beam = Instance.new("Beam")
	beam.Attachment0 = a0
	beam.Attachment1 = a1
	beam.Width0 = 1.5
	beam.Width1 = 22
	beam.FaceCamera = true
	beam.LightEmission = 1
	beam.LightInfluence = 0
	beam.Color = ColorSequence.new(Color3.fromHex("#fff2c4"))
	beam.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.55), NumberSequenceKeypoint.new(0.6, 0.85), NumberSequenceKeypoint.new(1, 0.95) })
	beam.Segments = 1
	beam.Parent = lamp
	m.PrimaryPart = body
	m:PivotTo(HIDDEN)
	m.Parent = holder()
	return { model = m, rotor = rotor, tail = tail, beam = beam, ring = ring, x = 0, z = 0, y = 0, spin = 0, lamp = lamp }
end

---------------------------------------------------------------------------------------------------
-- The chase.

local function bountyOf(stars: number): number
	return if stars > 0 then Chase.pay(stars, level()).coins else 0
end

-- Whoever's nearest comes at once: a patrol car in the traffic by the player gives chase from where
-- it is; those too far off to be any use are put away, for one to turn up round the corner (step).
local function respond(p: Vector3)
	local d = district
	local near = math.huge
	for i = #cops, 1, -1 do
		local c = cops[i]
		local dist = math.sqrt((c.x - p.X) ^ 2 + (c.z - p.Z) ^ 2)
		if dist > FIRST_FAR and not inView(Vector3.new(c.x, p.Y + 2, c.z)) then
			park(c)
			table.remove(cops, i)
		else
			near = math.min(near, dist)
		end
	end
	local at = if d then WorldLife.hail(p, math.min(near, FIRST_FAR)) else nil
	local c = if at then newCop() else nil
	if at and c then
		local face = at.ZVector
		c.x, c.z, c.a = at.X, at.Z, math.atan2(face.X, face.Z)
		c.speed, c.mode = PATROL_SPEED, "chase"
		c.route, c.routeAt = {}, 0
		c.pushX, c.pushZ = 0, 0
		table.insert(cops, c)
	end
end

-- (quiet: the server already knows, a heist's alarm forced this chase on.)
local function setStars(n: number, quiet: boolean?)
	n = math.clamp(n, 0, Chase.MAX)
	if n == state.stars then
		return
	end
	local was = state.stars
	state.stars = n
	state.bounty = bountyOf(n)
	if was == 0 and n > 0 then
		state.since = clockNow()
		-- (Whoever saw the crime tells the rest where.)
		local root = where()
		if root then
			lastX, lastZ, lastVX, lastVZ = root.Position.X, root.Position.Z, 0, 0
		end
		unseen, slowFor, fedUp = 0, 0, 0
		arrived = false
		if root then
			respond(root.Position)
		end
		if not quiet then
			send("start")
			for i = 2, n do
				send("star", i)
			end
		end
	elseif n > was then
		for i = was + 1, n do
			send("star", i)
		end
	end
	if n > was and was > 0 then
		pcall(Sfx.play, "arcade-bump", { volume = 0.18, speed = 1.6 })
	end
end

local function endChase(kind: "escape" | "busted" | "stop", quiet: boolean?)
	local stars, bounty = state.stars, state.bounty
	if stars == 0 then
		return
	end
	if not quiet then
		send(kind)
	end
	local wasForced = forced
	forced = false
	if wasForced and kind ~= "stop" then
		heistOver = true
	end
	if kind == "escape" then
		lastEscape = clockNow()
	end
	state.stars, state.bounty = 0, 0
	state.losing, state.hiding, state.bust, state.copBust = 0, 0, 0, 0
	unseen, starClock, slowFor = 0, 0, 0
	if kind == "busted" and not wasForced then
		state.result = { kind = "busted", stars = stars, bounty = bounty }
		pcall(CarDrive.setSpeed, 0)
	end
	-- The chase's police cars go back into the traffic (or are put away if out of sight);
	-- roadblocks, strips and the helicopter go at once if out of sight, else when they are.
	for _, c in cops do
		c.mode = "leave"
		c.route, c.look = {}, nil
		if c.officer then
			c.officer.back = true
		end
	end
	for _, b in blocks do
		b.done = true
	end
end

-- Something the player did at p (shared/Chase.crime: `kind`, how hard): if the police see it and
-- it's enough they're wanted, or get one more star if they are already.
local function crime(kind: string, p: Vector3, speed: number)
	local bad = Chase.crime(kind, speed)
	if bad <= 0 then
		return
	end
	-- (After the Breakaway through Velora's traffic: the police leave that chase be, client/Breakaway.)
	if game:GetService("Players").LocalPlayer:GetAttribute("WildChase") == true then
		return
	end
	local root = where()
	if not root or not allowed(root) or not district or onDuty() then
		return
	end
	local now = clockNow()
	-- (Just after an escape the police cool off: server/Chase pays escapes ESCAPE_GAP apart.)
	if now - lastCrime < Chase.CRIME_GAP or (state.stars == 0 and now - lastEscape < Chase.ESCAPE_GAP) then
		return
	end
	-- (The police car that was hit needs no witness.)
	if kind ~= "cop" and not witnessed(p, state.stars > 0) then
		return
	end
	lastCrime = now
	-- (In a chase too: it takes as much again for each star more.)
	fedUp += bad
	if fedUp < 1 then
		return
	end
	-- (Whoever saw it, a patrol in the traffic too, tells the rest where: no more losing them.)
	unseen = 0
	lastX, lastZ, lastVX, lastVZ = root.Position.X, root.Position.Z, 0, 0
	for _, c in cops do
		c.look = nil
	end
	if state.stars == 0 then
		setStars(1)
	elseif state.stars < Chase.MAX and now - state.since > Chase.MIN_STAR * state.stars then
		setStars(state.stars + 1)
		starClock, fedUp = 0, 0
	end
end

-- How hard the player drove into a police car at (x, z): only their own part of the bump, so one
-- driving into them is never their crime.
local function drove(x: number, z: number, closing: number): number
	local root = where()
	return if root then Chase.own(lastVel.X, lastVel.Z, x - root.Position.X, z - root.Position.Z, closing) else 0
end

-- A police car hit by the player's car: shoved, and a crime if the player drove into it hard. Not in
-- a chase: they're all round you then, and bumping into them is part of it.
local function copHit(c: Cop, closing: number, nx: number, nz: number)
	local push = math.min(closing, 80) * 0.7
	c.pushX += nx * push
	c.pushZ += nz * push
	c.speed *= 0.55
	local now = clockNow()
	if state.stars == 0 and closing > 14 and now - c.hitAt > 2 then
		c.hitAt = now
		crime("cop", Vector3.new(c.x, if district then district.y else 0, c.z), drove(c.x, c.z, closing))
	end
end

-- Inside one of Velora's multi-storey car parks.
local function inGarage(p: Vector3): boolean
	if district ~= CityStreets.MERIDIAN then
		return false
	end
	local list = garages
	if not list then
		local ok, g = pcall(Metro.garages)
		list = if ok then g else {}
		garages = list
	end
	local u, v = Metro.toCity(p.X, p.Z)
	for _, g in list :: { { number } } do
		if math.abs(u - g[1]) < g[3] / 2 - 3 and math.abs(v - g[2]) < g[4] / 2 - 3 then
			return true
		end
	end
	return false
end

local function copsWanted(): number
	return if state.stars > 0 then Chase.cops(state.stars, phone()) else 0
end

-- Police cars for Crashes: each a car to bump.
local function asDrivers(): { any }
	local out = {}
	local y = if district then district.y else 0
	local function add(c: Cop, block: boolean)
		local fx, fz = math.sin(c.a), math.cos(c.a)
		local m = Crash.mass(c.hl, c.hw)
		local still = c.speed < 1
		table.insert(out, {
			box = Crash.box(c.x, c.z, fx, fz, c.hl, c.hw),
			body = { vx = fx * c.speed + c.pushX, vz = fz * c.speed + c.pushZ, w = 0, m = if still then m * 6 else m, i = math.huge },
			at = Vector3.new(c.x, y, c.z),
			floor = y,
			hit = function(closing: number, nx: number, nz: number)
				if not block then
					copHit(c, closing, nx, nz)
				elseif state.stars > 0 then
					-- (Smashing through a roadblock is one more crime.)
					crime("cop", Vector3.new(c.x, y, c.z), drove(c.x, c.z, closing))
				end
			end,
		})
	end
	for _, c in cops do
		add(c, false)
	end
	for _, b in blocks do
		for _, c in b.cops do
			add(c, true)
		end
	end
	return out
end

local spikedTill = 0

local function step(dt: number)
	local root, driving = where()
	local now = clockNow()
	-- A heist's alarm: wanted at its stars at once; the heist over: the chase goes quietly.
	local heistStars = me:GetAttribute("HeistStars")
	if type(heistStars) == "number" and heistStars > 0 then
		if state.stars == 0 and root and not heistOver then
			setStars(heistStars, true)
			forced = true
		end
		if forced then
			state.bounty = Police.take or 0
		end
	else
		heistOver = false
		if forced and state.stars > 0 then
			endChase("stop", true)
		end
	end
	local eye = (workspace.CurrentCamera and workspace.CurrentCamera.CFrame.Position) or Vector3.zero
	local ok = allowed(root)
	-- (In a chase, wherever they are over the city: up a car park's ramps or down in a tunnel too.)
	local d = if not root then nil elseif state.stars > 0 then CityStreets.at(root.Position.X, root.Position.Z, Chase.GIVE_UP) else streetsAt(root, 40)
	-- A warp (a jump of hundreds of studs in a frame) ends a chase with nothing paid.
	if root and lastPos and (root.Position - lastPos).Magnitude > 300 and state.stars > 0 then
		endChase("stop")
	end
	lastPos = if root then root.Position else nil
	if not ok or not d then
		if state.stars > 0 and (not ok or not root) then
			endChase("stop")
		end
		if state.stars > 0 and root and not d then
			-- Gone past where the police follow: they've lost you (a chase that short pays nothing).
			endChase(if clockNow() - state.since >= Chase.LOSE_TIME then "escape" else "stop")
		end
		-- Nobody about: every police car put away (it's out of the city or not allowed).
		if #cops > 0 or #blocks > 0 or heli then
			for _, c in cops do
				park(c)
			end
			table.clear(cops)
			for _, b in blocks do
				dropBlock(b)
			end
			table.clear(blocks)
			if heli then
				heli.model:PivotTo(HIDDEN)
				heli.ring.CFrame = HIDDEN
			end
		end
		district = d
		state.cops = 0
		WorldLife.cops = {}
		return
	end
	district = d
	traffic = if #cops > 0 or state.stars > 0 then WorldLife.boxes() else {}
	local p = (root :: BasePart).Position
	local look = (root :: BasePart).CFrame.LookVector
	local vel = (root :: BasePart).AssemblyLinearVelocity
	fedUp = math.max(0, fedUp - Chase.CALM * dt)
	lastVel = if driving then Vector3.new(vel.X, 0, vel.Z) else Vector3.zero
	local speed = Vector3.new(vel.X, 0, vel.Z).Magnitude
	local top = 80
	pcall(function()
		top = math.max(40, CarDrive.engine().top)
	end)
	-- How many police cars: more join out of sight, extras leave once out of sight.
	local wantN = copsWanted()
	-- (None join while the police are searching: they'd turn up right on top of the player.)
	if #cops < wantN and (unseen < 1 or #cops == 0) then
		addCop(d, p, look, top)
	elseif #cops > wantN then
		-- (The furthest first: never the one that's just seen the crime.)
		table.sort(cops, function(a, b)
			return (a.x - p.X) ^ 2 + (a.z - p.Z) ^ 2 < (b.x - p.X) ^ 2 + (b.z - p.Z) ^ 2
		end)
		for i = #cops, wantN + 1, -1 do
			local c = cops[i]
			if not onScreen(Vector3.new(c.x, d.y + 3, c.z)) then
				park(c)
				table.remove(cops, i)
			end
		end
	end
	if state.stars > 0 then
		for _, c in cops do
			c.mode = "chase"
		end
	end
	-- Nearly stopped in the car, or on foot: long enough and the police pull up and get out.
	local foot = not driving
	if foot or speed < Chase.BUST_SPEED then
		slowFor += dt
		quickFor = 0
	else
		quickFor += dt
		if quickFor > 0.7 then
			slowFor = 0
		end
	end
	local stopped = state.stars > 0 and slowFor > 0.5
	if state.stars > 0 then
		Officers.fetch()
	end
	local searching = unseen > 1.5
	local held = false
	-- Each police car.
	local seenNow = false
	local nearest = math.huge
	local phase = math.floor(now * (if Prefs.calmFlash() then 1 else 6)) % 2 == 0
	local copTop = Chase.copTop(top, math.max(1, state.stars))
	local sirenDone = false
	for i = #cops, 1, -1 do
		local c = cops[i]
		local dx, dz = p.X - c.x, p.Z - c.z
		local dist = math.sqrt(dx * dx + dz * dz)
		nearest = math.min(nearest, dist)
		-- Its officer, out of the car: after the player, or back to the wheel.
		local o = c.officer
		if o then
			local gone = (o.x - p.X) ^ 2 + (o.z - p.Z) ^ 2
			o.back = c.mode ~= "chase" or not stopped or searching or dist > Chase.LEASH or (foot and gone > 60 * 60)
			local at, home = Officers.step(o, p, vel, foot, state.stars, c.x, c.z, sightParams(), dt)
			if at and not o.back and o.age > 0.4 then
				held = true
			end
			if (o.back and home) or (dist > 160 and not onScreen(Vector3.new(o.x, o.y + 3, o.z))) then
				Officers.away(o)
				c.officer = nil
			end
		end
		if c.officer then
			c.seen = c.mode == "chase" and sees(c.officer.x, c.officer.y, c.officer.z, p, Chase.SEE)
			seenNow = seenNow or c.seen
			brake(c, dt)
			lights(c, c.mode == "chase", if i % 2 == 0 then phase else not phase)
		elseif c.mode == "leave" then
			-- The chase over: back into the traffic as soon as there's a gap in its lane, its officer
			-- at the wheel; till then it waits where it is.
			brake(c, dt)
			lights(c, false, phase)
			local cf = CFrame.new(c.x, d.y, c.z) * CFrame.Angles(0, c.a, 0)
			if WorldLife.join(c.model, c.detail, c.flash, cf, c.speed, function(m: Model, detail: any, flash: { BasePart })
				c.model, c.detail, c.flash = m, detail, flash
				m.Name = "PoliceCar"
				m.Parent = holder()
				park(c)
			end) then
				table.remove(cops, i)
			end
		else
			c.seen = (not searching or Chase.spots(dx, dz, math.sin(c.a), math.cos(c.a))) and sees(c.x, d.y, c.z, p, Chase.SEE)
			if c.seen then
				seenNow = true
				c.look = nil
			end
			-- Near a player who's stopped or on foot (or as near as the street gets): the officer
			-- gets out, once the car's stopped.
			local pull = stopped and c.seen and (dist < Chase.PULL_UP or (dist < Chase.LEASH * 0.8 and c.speed < 4))
			local gx, gz
			if not pull then
				Officers.gone(c.model)
			end
			local lane = false
			if pull then
				Officers.coming(c.model, c.x, c.z, c.a, p.X, p.Z)
				if c.speed < 3 then
					c.officer = Officers.out(holder(), c.x, d.y, c.z, c.a, c.hw, p.X, p.Z, c.model)
				end
				gx, gz = c.x, c.z
			elseif c.seen and dist < DIRECT then
				gx, gz = p.X, p.Z
				if state.stars < Chase.PIT_FROM and dist < STAND_OFF * 2 and not stopped then
					-- Hanging back behind, not ramming.
					gx, gz = p.X - look.X * STAND_OFF, p.Z - look.Z * STAND_OFF
				elseif dist < 40 then
					-- Up beside and into their back corner (a PIT): aim a little ahead of them.
					gx, gz = p.X + vel.X * 0.25, p.Z + vel.Z * 0.25
				end
				c.route = {}
			else
				-- Seen by another of them: on the radio, straight there. By none: the search.
				local tx, tz = p.X, p.Z
				if unseen > 0 then
					local at = c.look
					if not at then
						at = searchSpot(d, c, true)
						c.look = at
						c.routeAt = 0
					elseif (at[1] - c.x) ^ 2 + (at[2] - c.z) ^ 2 < 40 * 40 then
						at = searchSpot(d, c, false)
						c.look = at
						c.routeAt = 0
					end
					local a = at :: { number }
					tx, tz = a[1], a[2]
				else
					c.look = nil
				end
				if now >= c.routeAt or #c.route == 0 then
					c.routeAt = now + ROUTE_EVERY + math.random() * 0.4
					c.route = routeTo(d, c, tx, tz)
				end
				local wp = c.route[1]
				while wp and #c.route > 1 and ((wp[1] - c.x) ^ 2 + (wp[2] - c.z) ^ 2) < 18 * 18 do
					table.remove(c.route, 1)
					wp = c.route[1]
				end
				gx, gz = if wp then wp[1] else tx, if wp then wp[2] else tz
				lane = true
			end
			local cap = copTop * (if arrived then 1 else RUSH)
			if state.stars < Chase.PIT_FROM and c.seen and dist < STAND_OFF * 2 and not stopped then
				cap = math.min(copTop, speed + 4)
			end
			if stopped and c.seen then
				-- (Pulling up, not ploughing into them.)
				cap = math.min(cap, math.max(24, (dist - 14) * 1.6))
			elseif searching then
				cap *= 0.75
			end
			if pull then
				brake(c, dt)
			else
				drive(d, c, gx, gz, cap, dt, lane)
			end
			lights(c, true, if i % 2 == 0 then phase else not phase)
			if not sirenDone and dist < SIREN_RANGE and now >= c.siren then
				-- (One siren at a time, soft, from the nearest that's due.)
				sirenDone = true
				c.siren = now + SIREN_EVERY
				pcall(Sfx.play, "arcade-siren", { at = c.flash[1], volume = 0.32 })
			end
		end
	end
	apart()
	-- (The traffic keeps clear of them: client/WorldLife.)
	local inWay = {}
	for _, c in cops do
		table.insert(inWay, { at = Vector3.new(c.x, d.y, c.z), vel = Vector3.new(math.sin(c.a), 0, math.cos(c.a)) * c.speed, hw = c.hw })
	end
	for _, b in blocks do
		for _, c in b.cops do
			table.insert(inWay, { at = Vector3.new(c.x, d.y, c.z), vel = Vector3.zero, hw = c.hl })
		end
	end
	WorldLife.cops = inWay
	local out = {}
	for _, c in cops do
		draw(c, d.y, eye, dt)
		if c.officer then
			table.insert(out, c.officer)
		end
	end
	Officers.draw(out, eye)
	state.cops = #cops
	if state.stars == 0 then
		for i = #blocks, 1, -1 do
			local b = blocks[i]
			if not onScreen(Vector3.new(b.x, d.y + 3, b.z)) then
				dropBlock(b)
				table.remove(blocks, i)
			end
		end
		if heli and not onScreen(heli.model:GetPivot().Position) then
			heli.model:PivotTo(HIDDEN)
			heli.ring.CFrame = HIDDEN
		end
		return
	end
	-- Players on duty as police: they see you too, and keep car parks from hiding you.
	for _, at in playerCops() do
		local dist = Vector3.new(at.X - p.X, 0, at.Z - p.Z).Magnitude
		nearest = math.min(nearest, dist)
		if not seenNow and sees(at.X, at.Y - 2, at.Z, p, Chase.SEE) then
			seenNow = true
		end
	end
	local by = me:GetAttribute("BustBy")
	state.copBust = if type(by) == "number" then math.clamp(by, 0, 1) else 0
	-- Roadblocks, spike strips.
	if state.stars >= Chase.BLOCK_FROM and now >= nextBlock and driving then
		local b = roadblock(d, p, look)
		nextBlock = now + (if b then BLOCK_EVERY else 1)
		if b then
			table.insert(blocks, b)
		end
	end
	if state.stars >= Chase.SPIKE_FROM and now >= nextSpike and driving then
		nextSpike = now + SPIKE_EVERY
		local b = spikes(d, p, look)
		if b then
			table.insert(blocks, b)
		end
	end
	for i = #blocks, 1, -1 do
		local b = blocks[i]
		b.age += dt
		local dx, dz = p.X - b.x, p.Z - b.z
		local across = dx * b.ax + dz * b.az
		local along = dx * -b.az + dz * b.ax
		if b.kind == "spike" and not b.done and math.abs(along) < 3 and math.abs(across) < b.len + 1 and driving then
			b.done = true
			spikedTill = now + Chase.SPIKE_TIME
			pcall(Sfx.play, "arcade-bump", { volume = 0.3, speed = 0.7 })
			pcall(CarDrive.shake, 0.5)
		end
		for k, c in b.cops do
			lights(c, true, if k % 2 == 0 then phase else not phase)
			draw(c, d.y, eye, dt)
		end
		local far = dx * dx + dz * dz > 700 * 700
		if (b.done or b.age > 60 or far) and not onScreen(Vector3.new(b.x, d.y + 3, b.z)) then
			dropBlock(b)
			table.remove(blocks, i)
		end
	end
	-- Spikes: the car can't go faster than part of its top speed for a while.
	if now < spikedTill and driving then
		local cap = top * Chase.SPIKE_SLOW
		if CarDrive.speed() > cap then
			pcall(CarDrive.setSpeed, cap)
		end
	end
	-- The helicopter at five stars: it follows overhead (a little slower than the fastest cars),
	-- its spotlight on the player; it sees them unless they're in a car park.
	local hiding = inGarage(p)
	if state.stars >= Chase.HELI_FROM then
		if not heli then
			heli = buildHeli()
			local h = heli :: any
			h.x, h.z = p.X - look.X * 200, p.Z - look.Z * 200
			h.y = d.y + HELI_UP
		end
		local h = heli :: any
		local hx, hz = p.X - h.x, p.Z - h.z
		local hd = math.sqrt(hx * hx + hz * hz)
		local hs = math.min(hd * 1.5, top * 0.92)
		if hd > 1 then
			h.x += hx / hd * hs * dt
			h.z += hz / hd * hs * dt
		end
		h.spin = (h.spin + dt * 28) % (2 * math.pi)
		local yaw = if hd > 2 then math.atan2(hx, hz) else (h.yaw or 0)
		h.yaw = yaw
		local tilt = math.clamp(hs / 120, 0, 0.25)
		local cf = CFrame.new(h.x, h.y, h.z) * CFrame.Angles(0, yaw, 0) * CFrame.Angles(-tilt, 0, 0)
		h.model:PivotTo(cf)
		h.rotor.CFrame = cf * CFrame.new(0, 5.4, 0.4) * CFrame.Angles(0, h.spin, 0)
		local rb = h.model:FindFirstChild("RotorB") :: BasePart?
		if rb then
			rb.CFrame = cf * CFrame.new(0, 5.4, 0.4) * CFrame.Angles(0, h.spin, 0)
		end
		h.tail.CFrame = cf * CFrame.new(0.9, 3.2, -21.4) * CFrame.Angles(h.spin * 1.7, 0, 0)
		local onIt = hd < 140 and not hiding
		h.ring.CFrame = if onIt then CFrame.new(p.X, d.y + 0.15, p.Z) else CFrame.new(h.x + math.sin(yaw) * 30, d.y + 0.15, h.z + math.cos(yaw) * 30)
		if onIt then
			seenNow = true
		end
	elseif heli then
		heli.model:PivotTo(HIDDEN)
		heli.ring.CFrame = HIDDEN
	end
	-- Seen or not: the star clock, LOSING THEM.
	-- (Whoever saw the crime tells the first of them the way, till they're on the player's tail.)
	arrived = arrived or (seenNow and nearest < 80)
	if not arrived and now - state.since < ARRIVE then
		unseen = 0
		lastX, lastZ, lastVX, lastVZ = p.X, p.Z, vel.X, vel.Z
	elseif seenNow then
		unseen = 0
		lastX, lastZ, lastVX, lastVZ = p.X, p.Z, vel.X, vel.Z
		starClock += dt
		if starClock >= Chase.STAR_EVERY and state.stars < Chase.MAX then
			starClock = 0
			setStars(state.stars + 1)
		end
	else
		unseen += dt
	end
	state.losing = math.clamp((unseen - 0.8) / (Chase.loseTime(state.stars) - 0.8), 0, 1)
	-- Hiding in a car park with no police car close.
	if hiding and nearest > Chase.HIDE_CLEAR then
		state.hiding = math.min(1, state.hiding + dt / Chase.HIDE_TIME)
	else
		state.hiding = math.max(0, state.hiding - dt / Chase.HIDE_TIME * 2)
	end
	-- A heist's chase: no losing them while still by the bank (shared/Heists.GETAWAY).
	local from = me:GetAttribute("HeistFrom")
	if forced and root and typeof(from) == "Vector3" then
		local flat = Vector3.new(root.Position.X - from.X, 0, root.Position.Z - from.Z)
		if flat.Magnitude < Heists.GETAWAY then
			unseen = 0
			lastX, lastZ, lastVX, lastVZ = p.X, p.Z, vel.X, vel.Z
			state.losing = 0
			state.hiding = 0
		end
	end
	-- Busted: an officer has hold of them (on foot) or is at their stopped car's door, until the
	-- bar fills. Driving off or running clear empties it.
	if now - state.since < Chase.BUST_GRACE or (driving and speed >= Chase.BUST_SPEED) then
		held = false
	end
	state.foot = foot
	state.bust = Chase.bust(state.bust, held, state.stars, foot, dt)
	if state.bust >= 1 then
		endChase("busted")
	elseif state.losing >= 1 or (state.hiding >= 1 and clockNow() - state.since >= Chase.LOSE_TIME) then
		-- (A chase is at least LOSE_TIME long before it pays: hidden sooner, they wait it out.)
		endChase("escape")
	end
end

---------------------------------------------------------------------------------------------------

-- The heist's take while its getaway's on (client/Heist sets it): the WANTED bar shows it.
Police.take = nil :: number?

function Police.state(): State
	return state
end

-- Whether they're driving the streets of a city where chases happen now.
function Police.patrolled(): boolean
	return district ~= nil and (state.cops > 0 or #WorldLife.patrols() > 0)
end

-- Where the police cars are (for the minimap).
function Police.dots(): { Vector3 }
	local out = {}
	if state.stars == 0 then
		return out
	end
	local y = if district then district.y else 0
	for _, c in cops do
		table.insert(out, Vector3.new(c.x, y, c.z))
	end
	for _, at in playerCops() do
		table.insert(out, at)
	end
	return out
end

-- Where the wanted players are, for a player on duty (their minimap's stars).
function Police.wantedDots(): { Vector3 }
	local out = {}
	if not onDuty() then
		return out
	end
	for _, p in Players:GetPlayers() do
		local n = p:GetAttribute("Wanted")
		if p ~= me and type(n) == "number" and n > 0 then
			local c = p.Character
			local root = c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
			if root then
				table.insert(out, root.Position)
			end
		end
	end
	return out
end

-- A note from the server for the HUD ("wanted": can't go on duty wanted; "left": off duty, out
-- of the city). client/Popups/CopHud sets it.
Police.onNote = nil :: ((string) -> ())?

-- The After Dark meet's dawn raid (client/AfterDarkRaid): still at the meet in your car when the
-- cops arrive, a one-star chase starts, as if they'd seen a crime (the same stars, cops, escapes
-- and bounty as any chase; nothing if chases are off in Settings or the police don't reach here).
-- True if it started.
function Police.raid(): boolean
	local root, driving = where()
	if not root or not driving or not allowed(root) or onDuty() or state.stars > 0 then
		return false
	end
	if not CityStreets.at(root.Position.X, root.Position.Z, Chase.GIVE_UP) then
		return false
	end
	lastCrime = clockNow()
	setStars(1)
	return true
end

-- Whether a chase could start here now (the raid's warnings only show where it could).
function Police.allowedHere(): boolean
	local root = where()
	return root ~= nil and allowed(root) and not onDuty() and CityStreets.at(root.Position.X, root.Position.Z, Chase.GIVE_UP) ~= nil
end

-- Clears a shown result (client/Popups/Chase showed it).
function Police.seen()
	state.result = nil
end

function Police.start()
	Wanted.listen(function(kind: string, at: Vector3, speed: number)
		crime(kind, at, speed)
	end)
	Crashes.police = function(): { any }
		if #cops == 0 and #blocks == 0 then
			return {}
		end
		return asDrivers()
	end
	local ok, CityMapUi = pcall(function()
		return require(script.Parent:WaitForChild("Popups"):WaitForChild("CityMap")) :: any
	end)
	if ok and CityMapUi then
		CityMapUi.dots = Police.dots
		CityMapUi.stars = Police.wantedDots
	end
	-- Busted by a player cop (server/Chase judged it), and the server's notes.
	task.spawn(function()
		local r = nil
		for _ = 1, 60 do
			r = remote()
			if r then
				break
			end
			task.wait(1)
		end
		if not r then
			return
		end
		r.OnClientEvent:Connect(function(op: any, arg: any)
			if op == "busted" and state.stars > 0 then
				endChase("busted")
				local res = state.result
				if res and type(arg) == "string" then
					res.by = arg
				end
			elseif op == "note" and type(arg) == "string" then
				local f = Police.onNote
				if f then
					f(arg)
				end
			end
		end)
	end)
	RunService.Heartbeat:Connect(function(dt: number)
		local okStep, err = pcall(step, math.min(dt, 0.1))
		if not okStep then
			warn(`[Cartopia] police: {err}`)
		end
	end)
end

-- For tests and previews.
Police._step = step
Police._state = state
Police._cops = cops
Police._blocks = blocks
Police._ahead = ahead
Police._crime = crime
Police._setStars = setStars
Police._over = function()
	endChase("stop", true)
end
Police._heli = function(): any
	return heli
end

return Police
