--!strict
-- People on the sidewalks of Velora City and Downtown Highvale (shared/CityStreets), and the
-- cities' traffic lights.
--
-- The people are the towns' townspeople (client/TownLife's figures: faces, hair, clothes and all),
-- walking round the blocks near the player, some strolling, some jogging. At a corner with lights
-- they may wait at the kerb by the zebra for the traffic going their way to get its green, and
-- cross to the next block. Now and then they walk in through a shop's open door
-- (shared/Metro.units, shared/Downtown.units) and come back out a while later.
-- The road traffic (client/WorldLife) drives the same streets and stops at the same lights, and
-- for anyone still out on the road (WorldLife.walkers).
--
-- The lights: both cities draw each crossing's two light boxes with unlit lenses; here the lit lamp
-- on each face of each box near the camera shows what the traffic facing it sees: green, amber or
-- red.
--
-- Like TownLife it runs on this player's client only, and only near them: people further from the
-- camera than REACH come back on a block nearer, the figures are made once and moved with one
-- BulkMoveTo each frame, and phones get half as many.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local SignText = require(Shared:WaitForChild("SignText")) :: any
local CityStreets = require(Shared:WaitForChild("CityStreets"))
local Metro = require(Shared:WaitForChild("Metro")) :: any
local Detail = require(script.Parent:WaitForChild("Detail"))
local InView = require(script.Parent:WaitForChild("InView"))
local Knocks = require(script.Parent:WaitForChild("Knocks"))
local TownLife = require(script.Parent:WaitForChild("TownLife")) :: any
local PeopleMotion = require(script.Parent:WaitForChild("PeopleMotion")) :: any
local WorldLife = require(script.Parent:WaitForChild("WorldLife")) :: any
local Crashes = require(script.Parent:WaitForChild("Crashes")) :: any
local CarDrive = require(script.Parent:WaitForChild("CarDrive")) :: any
local Ragdoll = require(script.Parent:WaitForChild("Ragdoll"))
local Emergency = require(script.Parent:WaitForChild("Emergency"))
local CarDoor = require(script.Parent:WaitForChild("CarDoor")) :: any
local Wanted = require(script.Parent:WaitForChild("Wanted"))
local Sfx = require(script.Parent:WaitForChild("Sounds"):WaitForChild("Sfx")) :: any
local Away = require(script.Parent.Away)

type District = CityStreets.District

local CityLife = {}

local PEOPLE, PEOPLE_PHONE = 36, 18
local REACH = 360 -- people further from the camera than this come back nearer
local SPAWN_NEAR, SPAWN_FAR = 110, 300 -- on a sidewalk this far from the camera
local DRAWN = 320 -- figures are drawn within this of the camera
local EDGE = 50 -- ... fading away over the last this many studs
local ACTIVE = 300 -- the camera this near a city's streets brings its people out
local LIGHTS_NEAR, LIGHTS_FAR = 520, 680 -- lit lamps made within, cleared past
local SIDE = 0.9 -- each way round a block keeps this far to its own side of the walking line
-- Where people wait to cross and walk over: along the zebra (its stripes run 15-21 studs from the
-- crossing's middle), on the outer side of it, clear of the light poles at the corners (17, 17);
-- and the kerb they wait at.
local ZEBRA = CityStreets.KERB + 5.5
local WAIT = CityStreets.KERB + 2

local FRONTAGE = 3.9 -- studs out from a shop's front that its table and chairs take up
local TABLES = 11.6 -- ... and along it from the door's middle

-- A shop's door, on a block's side: where along the side, and the points out front and inside.
type Door = { side: number, along: number, out: { number }, inside: { number }, inward: { number }, front: { number }, floor: number }

type Walker = {
	drawnAt: Vector3?, -- where they were last drawn (nil: not by draw)
	person: any, -- TownLife's person (looks)
	fig: any, -- and figure
	jog: boolean,
	d: District?,
	i: number,
	j: number,
	corner: number, -- the corner of block (i, j) it's walking to (1..4, anticlockwise from -x,-z)
	way: number, -- +1 anticlockwise round the block, -1 clockwise
	x: number,
	z: number,
	heading: number,
	path: { { number } }, -- points still to walk to, in the district's frame
	-- (fly .. off: knocked over by the player's car, see "Knocked over" below)
	state: "walk" | "wait" | "inside" | "gone" | "fly" | "down" | "rise" | "stand" | "off",
	timer: number,
	speed: number,
	stride: number,
	leg: { any }?, -- the stretch it's on: the point it's going to, and where it set off for it from
	aside: number?, -- how far to the right of that line it's walking, to get by someone (studs)
	held: number?, -- seconds it's let someone crossing its way go first
	slot: string?, -- its place at the kerb (so nobody waits in someone else)
	cross: { number }?, -- the crossing it's waiting at: x, z
	axis: "x" | "z", -- and the way it's crossing
	door: Door?, -- the shop it's going into / coming out of
	fade: number, -- 0 seen .. 1 gone (going in or out of a door, or just come onto the street)
	edge: number?, -- how far faded by being near the edge of DRAWN
	paused: boolean, -- stopped on the road for a car
	v: number?, -- how fast it's going now (nil: standing)
	left: number?, -- how much it's still to turn, stood waiting (radians)
	shown: boolean,
	bones: { CFrame }?, -- its bones as last drawn
	-- Knocked over: its ragdoll, the ambulance's call for it, and in world space where it stands
	-- once up (feet, facing) and where it's walking off to. timer counts each stage.
	rag: Ragdoll.Ragdoll?,
	call: Emergency.Call?,
	base: CFrame?,
	goal: Vector3?,
	led: boolean,
	from: { CFrame }?,
	up: number?, -- how far up into the ambulance (0 to 1), then over onto its stretcher (to 2)
	temp: boolean?, -- a motorcyclist thrown off their bike (client/WorldLife): gone for good after
}

local walkers: { Walker } = {}
-- Each Velora block's shop doors ("i,j" -> doors), from shared/Metro.units.
local doors: { [string]: { Door } } = {}

-- Phones and low graphics settings (client/Detail): fewer of them.
local function phone(): boolean
	return Detail.low()
end

-- The corners of a block in order round it (anticlockwise seen from above: -x-z, +x-z, +x+z, -x+z).
local CORNERS = { { -1, -1 }, { 1, -1 }, { 1, 1 }, { -1, 1 } }

-- The walking line round block (i, j): its corner `k`, kept to the walker's side.
local function cornerAt(d: District, i: number, j: number, k: number, way: number): (number, number)
	local cx, cz, hx, hz = CityStreets.block(d, i, j)
	local c = CORNERS[k]
	-- Anticlockwise walkers keep to the outside (nearer the kerb), clockwise to the inside.
	local r = d.ring - way * SIDE
	-- (A side along a wide street stands further back: Velora's race boulevard.)
	local rx = r + CityStreets.insetOf(d, i, j, if c[1] < 0 then 3 else 4)
	local rz = r + CityStreets.insetOf(d, i, j, if c[2] < 0 then 1 else 2)
	return cx + c[1] * (hx - rx), cz + c[2] * (hz - rz)
end

local function onRoad(d: District, x: number, z: number): boolean
	for _, l in d.xs do
		if math.abs(x - l) < d.kerb then
			return true
		end
	end
	for _, l in d.zs do
		if math.abs(z - l) < CityStreets.halfAt(d, "x", l, x) then
			return true
		end
	end
	return false
end

local function blocks(d: District): (number, number)
	return #d.xs - 1, #d.zs - 1
end

-- Both cities' shop doors (shared/Metro.units, shared/Downtown.units), by block and side (side k
-- runs from corner k to corner k + 1).
local function loadDoors()
	local Landscape = require(Shared:WaitForChild("Landscape")) :: any
	local Downtown = require(Shared:WaitForChild("Downtown")) :: any
	local lists = {
		{ CityStreets.MERIDIAN, if Metro.units then Metro.units() else {} },
		{ CityStreets.HIGHVALE, if Downtown.units then Downtown.units(Landscape) else {} },
	}
	for _, pair in lists do
		local d: District = pair[1]
		for _, u in pair[2] do
			local lx, lz = CityStreets.toLocal(d, u.x, u.z)
			local theta = u.yaw - d.yaw
			-- The shop's frame: a along its front, b inward; its outward face is (-sin, -cos).
			local fx, fz = -math.sin(theta), -math.cos(theta)
			local i, j = CityStreets.blockAt(d, lx, lz)
			local cx, cz = CityStreets.block(d, i, j)
			local side: number
			if math.abs(fz) > 0.5 then
				side = if fz < 0 then 1 else 3
			else
				side = if fx > 0 then 2 else 4
			end
			local along = if side == 1 or side == 3 then lx - cx else lz - cz
			local key = `{d.name}:{i},{j}`
			doors[key] = doors[key] or {}
			table.insert(doors[key], {
				side = side,
				along = along,
				out = { lx + fx * 2.2, lz + fz * 2.2 },
				inside = { lx - fx * 5, lz - fz * 5 },
				inward = { -fx, -fz },
				front = { lx, lz },
				floor = u.y,
			})
		end
	end
end

-- The next corner round from k.
local function nextCorner(k: number, way: number): number
	return (k - 1 + way) % 4 + 1
end

-- Sets off from where it stands toward the next corner, maybe calling in at a shop on the way.
local function nextLeg(w: Walker, rng: Random)
	local d = w.d :: District
	local to = nextCorner(w.corner, w.way)
	-- The side between them: side k joins corners k and k + 1.
	local side = if w.way > 0 then w.corner else to
	local tx, tz = cornerAt(d, w.i, w.j, to, w.way)
	w.path = {}
	local list = doors[`{d.name}:{w.i},{w.j}`]
	-- (A shop right at the corner, with tables out: round the outside of them.)
	for _, door in list or {} do
		local fx, fz = -door.inward[1], -door.inward[2]
		local qx, qz = tx - door.front[1], tz - door.front[2]
		local off = qx * fx + qz * fz
		if off > 0 and off < FRONTAGE and math.abs(qx * fz - qz * fx) < TABLES + 1 then
			tx += fx * (FRONTAGE - off)
			tz += fz * (FRONTAGE - off)
		end
	end
	if list and rng:NextNumber() < 0.3 then
		local cx, cz = CityStreets.block(d, w.i, w.j)
		-- A door on this side ahead of it (between here and the next corner).
		local here = if side == 1 or side == 3 then w.x - cx else w.z - cz
		local there = if side == 1 or side == 3 then tx - cx else tz - cz
		local lo, hi = math.min(here, there) + 6, math.max(here, there) - 6
		local choices = {}
		for _, door in list do
			if door.side == side and door.along > lo and door.along < hi then
				table.insert(choices, door)
			end
		end
		if #choices > 0 then
			local door = choices[rng:NextInteger(1, #choices)]
			-- Along the walking line to right outside it, in, and out again later.
			local px = if side == 1 or side == 3 then cx + door.along else w.x
			local pz = if side == 1 or side == 3 then w.z else cz + door.along
			table.insert(w.path, { px, pz })
			table.insert(w.path, { door.out[1], door.out[2] })
			table.insert(w.path, { door.inside[1], door.inside[2], 1 }) -- 1: goes in here
			w.door = door
		end
	end
	table.insert(w.path, { tx, tz, 2 }) -- 2: a corner
	w.corner = to
end

-- Where people stand waiting to cross: how far along the kerb from the zebra's line, and back from it.
local KERB_SPOTS = { { 0, 0 }, { 1.45, 0 }, { -1.45, 0 }, { 0.7, 1.7 }, { -0.75, 1.7 } }
-- Who has each of them ("<city>:<crossing>:<way over>:<corner>:<spot>").
local slots: { [string]: Walker } = {}
local function leaveSlot(w: Walker)
	local k = w.slot
	if k then
		if slots[k] == w then
			slots[k] = nil
		end
		w.slot = nil
	end
end

-- At a corner: on round the block, or (at a crossing with lights) over to the next block.
local function atCorner(w: Walker, rng: Random)
	local d = w.d :: District
	local c = CORNERS[w.corner]
	local ni, nj = blocks(d)
	-- The crossing at this corner: the street lines between this block and the ones beyond it.
	local ci = if c[1] > 0 then w.i + 1 else w.i
	local cj = if c[2] > 0 then w.j + 1 else w.j
	local options = {}
	if CityStreets.lit(d, ci, cj) and rng:NextNumber() < 0.55 then
		if w.i + c[1] >= 1 and w.i + c[1] <= ni and CityStreets.walkable(d, w.i + c[1], w.j) then
			table.insert(options, "x")
		end
		if w.j + c[2] >= 1 and w.j + c[2] <= nj and CityStreets.walkable(d, w.i, w.j + c[2]) then
			table.insert(options, "z")
		end
	end
	if #options == 0 then
		nextLeg(w, rng)
		return
	end
	local axis = options[rng:NextInteger(1, #options)]
	local X, Z = d.xs[ci], d.zs[cj]
	local sx, sz = c[1], c[2]
	-- A place of its own at the kerb there: side by side, then behind.
	local spot: { number }? = nil
	for k, q in KERB_SPOTS do
		local key = `{d.name}:{X},{Z}:{axis}:{sx},{sz}:{k}`
		if not slots[key] then
			spot = q
			slots[key] = w
			w.slot = key
			break
		end
	end
	if not spot then
		-- (A crowd there already: on round the block.)
		nextLeg(w, rng)
		return
	end
	local over, behind = spot[1], spot[2]
	w.path = {}
	-- (A wide street along x here, Velora's race boulevard, puts the zebras over the street at X
	-- further out, and the walk over it is longer.)
	local wideX = math.max(CityStreets.halfAt(d, "x", Z, X - 17), CityStreets.halfAt(d, "x", Z, X + 17)) - d.kerb
	if axis == "x" then
		-- Over the street at X, on the zebra on this block's side of the crossing.
		local zz = Z - sz * (ZEBRA + wideX) + over
		table.insert(w.path, { X - sx * (WAIT + behind), zz, 3 }) -- 3: waits here for the lights
		table.insert(w.path, { X + sx * WAIT, zz })
		w.i += sx
		-- Now at the new block's corner facing back over the street.
		w.corner = if sz < 0 then (if -sx < 0 then 1 else 2) else (if -sx < 0 then 4 else 3)
	else
		local xx = X - sx * ZEBRA + over
		local wait = WAIT + CityStreets.halfAt(d, "x", Z, xx) - d.kerb
		table.insert(w.path, { xx, Z - sz * (wait + behind), 3 })
		table.insert(w.path, { xx, Z + sz * wait })
		w.j += sz
		w.corner = if -sz < 0 then (if sx < 0 then 1 else 2) else (if sx < 0 then 4 else 3)
	end
	w.cross = { X, Z }
	w.axis = axis :: any
	w.way = if rng:NextNumber() < 0.5 then 1 else -1
	local tx, tz = cornerAt(d, w.i, w.j, w.corner, w.way)
	table.insert(w.path, { tx, tz, 2 })
end

-- Puts a walker on a sidewalk near the camera (or out of a shop's door), or nowhere if no city's
-- streets are near.
local function place(w: Walker, eye: Vector3, rng: Random): boolean
	local d: District? = nil
	for _, c in CityStreets.ALL do
		if CityStreets.distance(c, eye.X, eye.Z) < ACTIVE then
			d = c
		end
	end
	if not d then
		return false
	end
	local ex, ez = CityStreets.toLocal(d, eye.X, eye.Z)
	local ni, nj = blocks(d)
	local camera = workspace.CurrentCamera
	for attempt = 1, 10 do
		-- A block within reach, then a corner of it, and partway along the side after it.
		local x0, z0 = ex + rng:NextNumber(-SPAWN_FAR, SPAWN_FAR), ez + rng:NextNumber(-SPAWN_FAR, SPAWN_FAR)
		local i, j = CityStreets.blockAt(d, x0, z0)
		if i < 1 or j < 1 or i > ni or j > nj or not CityStreets.walkable(d, i, j) then
			continue
		end
		local way = if rng:NextNumber() < 0.5 then 1 else -1
		local k = rng:NextInteger(1, 4)
		local ax, az = cornerAt(d, i, j, k, way)
		local bx, bz = cornerAt(d, i, j, nextCorner(k, way), way)
		local f = rng:NextNumber(0.05, 0.95)
		local x, z = ax + (bx - ax) * f, az + (bz - az) * f
		local dist = math.sqrt((x - ex) ^ 2 + (z - ez) ^ 2)
		if dist < SPAWN_NEAR or dist > SPAWN_FAR then
			continue
		end
		-- Somewhere out of view if that can be found (round a corner, behind the camera), so no
		-- one appears on an open sidewalk; they fade in all the same.
		if camera and attempt < 8 then
			local wx, wz = CityStreets.toWorld(d, x, z)
			local _, onScreen = camera:WorldToViewportPoint(Vector3.new(wx, d.y + d.walk + 2.5, wz))
			if onScreen then
				continue
			end
		end
		w.d, w.i, w.j, w.way, w.corner = d, i, j, way, k
		w.x, w.z = x, z
		w.state = "walk"
		leaveSlot(w)
		w.leg, w.aside = nil, 0
		w.door = nil
		w.cross = nil
		w.fade = 1 -- (fading in over the first steps, as out of a door)
		w.heading = math.atan2(bx - ax, bz - az)
		nextLeg(w, rng)
		return true
	end
	return false
end

local function makeWalker(n: number): Walker
	local p = TownLife.person(`{n}:citywalker`, "", { 0, 0 })
	-- (No dogs on the city's sidewalks: a dog walker strolls.)
	if p.type == "dog" then
		p.type = "walker"
	end
	local folder = workspace:FindFirstChild("CityPeople") or (function()
		local f = Instance.new("Folder")
		f.Name = "CityPeople"
		f.Parent = workspace
		return f
	end)()
	local fig = TownLife.figure(p, folder)
	for _, x in fig.model:GetDescendants() do
		if x:IsA("BasePart") then
			x.CanCollide = false
			x.CanTouch = false
			x.CanQuery = false
		end
	end
	local jog = p.type == "jogger"
	return {
		person = p,
		fig = fig,
		jog = jog,
		d = nil,
		i = 1,
		j = 1,
		corner = 1,
		way = 1,
		x = 0,
		z = 0,
		heading = 0,
		path = {},
		state = "gone",
		timer = 0,
		-- Studs a second: a stroll (quick enough to be over a street in the walk time), or a jog.
		speed = if jog then 8 + (n % 5) * 0.4 else 4.6 + (n % 7) * 0.12,
		stride = n,
		cross = nil,
		axis = "x",
		door = nil,
		fade = 0,
		paused = false,
		shown = true,
		bones = nil,
		rag = nil,
		call = nil,
		base = nil,
		goal = nil,
		led = false,
		from = nil,
	}
end

-- How see-through a figure is (going in or coming out of a shop's door).
local function setFade(w: Walker, t: number)
	for _, b in w.fig.bits do
		b.part.Transparency = t
	end
end

-- The city cars near the camera this frame (client/WorldLife), for anyone out on the road.
local carsNow: { Vector3 } = {}
local CAR_CLEAR = 7.5 -- studs from a car's middle someone crossing keeps

-- Getting by each other. Someone walking along (ux, uz) with people in front: how far to the right
-- of their line to walk (up to `most` either way), and how fast they can go at the most. They keep
-- right of anyone coming, go round anyone slower (or walk behind them if there's no room), and let
-- someone crossing in front go first, for a moment.
local SHOULDER = 1.8 -- studs between two people's middles as they pass
local function makeWay(w: Walker, ux: number, uz: number, most: number, dt: number): (number, number)
	local want, slow, yields = 0, math.huge, false
	local now = w.aside or 0
	for _, o in walkers do
		if o == w or o.d ~= w.d or (o.state ~= "walk" and o.state ~= "wait") or o.fade > 0.8 then
			continue
		end
		local dx, dz = o.x - w.x, o.z - w.z
		if math.abs(dx) > 12 or math.abs(dz) > 12 then
			continue
		end
		local ahead = dx * ux + dz * uz
		-- (Right of (ux, uz) is (-uz, ux).)
		local side = -dx * uz + dz * ux
		if ahead < -1.2 or ahead > 4 + w.speed * 0.9 or math.abs(side) > SHOULDER + 0.4 then
			continue
		end
		local ov = if o.state == "wait" or o.paused then 0 else o.v or 0
		local facing = math.sin(o.heading) * ux + math.cos(o.heading) * uz
		if facing < -0.4 and ov > 0.3 then
			-- Coming the other way: each keeps to the side of the other they're on already (both to
			-- their right, if they're head on).
			if side > 0.15 then
				want = math.min(want, now + side - SHOULDER)
			else
				want = math.max(want, now + side + SHOULDER)
			end
		elseif facing > 0.4 or ov <= 0.3 then
			-- Going the same way, or standing there.
			local along = ov * math.max(0, facing)
			if math.abs(ahead) < 1.2 and ov > 0.3 and facing > 0.4 then
				-- Side by side: a little apart.
				want = if side > 0 or (side == 0 and w.stride > o.stride) then math.min(want, now + side - SHOULDER) else math.max(want, now + side + SHOULDER)
				if ahead <= 0.3 then
					continue
				end
			end
			if ahead > 0.3 or (math.abs(ahead) <= 0.3 and o.stride < w.stride) then
				if along < w.speed - 0.15 or ahead < 1.5 then
					local right, left = now + side + SHOULDER, now + side - SHOULDER
					local pick = if math.abs(right - now) <= math.abs(left - now) then right else left
					if math.abs(pick) > most then
						pick = if pick == right then left else right
					end
					if math.abs(pick) <= most then
						want = pick
					end
					if ahead < 2.6 and math.abs(side) < 1.25 then
						-- (Never to a dead stop: two in each other's way would both stand there for good.)
						slow = math.min(slow, math.max(if ahead < 1.5 then along * 0.7 else along, 1.1))
					end
				end
			end
		elseif ahead > 0 and ahead < 3 and math.abs(side) < 1.6 then
			-- Crossing in front.
			yields = true
		end
	end
	if yields and (w.held or 0) < 1.2 then
		w.held = (w.held or 0) + dt
		slow = 0
	elseif not yields then
		w.held = math.max(0, (w.held or 0) - dt)
	end
	want = math.clamp(want, -most, most)
	-- Clear of a shop's tables and stands out front, where the shops come right up to the walking line.
	for _, door in doors[`{(w.d :: District).name}:{w.i},{w.j}`] or {} do
		local fx, fz = -door.inward[1], -door.inward[2]
		if math.abs(ux * fx + uz * fz) > 0.7 and door ~= w.door then
			-- (Round the corner from it, on the line that passes the end of the tables.)
			local qx, qz = w.x - door.front[1], w.z - door.front[2]
			local off = qx * fx + qz * fz
			if off > -4 and off < FRONTAGE + 3 then
				local beside = -qx * uz + qz * ux -- (to the right of the door)
				local line = beside - now
				if math.abs(line) > 8 and math.abs(line) < TABLES then
					want = if line > 0 then math.max(want, TABLES - line) else math.min(want, -TABLES - line)
				end
			end
		elseif math.abs(ux * fx + uz * fz) < 0.3 and door ~= w.door then
			local qx, qz = w.x - door.front[1], w.z - door.front[2]
			local off = qx * fx + qz * fz
			if off > -1 and off < FRONTAGE + 2 and math.abs(qx * ux + qz * uz) < 12 then
				-- (The line itself, and how far out from the front it is: outward is right, or left.)
				local right = -fx * uz + fz * ux
				local need = FRONTAGE - (off - now * right)
				if need > 0 then
					want = if right > 0 then math.max(want, need) else math.min(want, -need)
				end
			end
		end
	end
	w.aside = now + math.clamp(want - now, -2.4 * dt, 2.4 * dt)
	return w.aside :: number, slow
end

-- Moves a walker on by dt.
local function step(w: Walker, dt: number, now: number, rng: Random)
	local d = w.d :: District
	if w.state == "inside" then
		w.timer -= dt
		if w.timer <= 0 then
			-- Out again: back through the door to the walking line, then on to the corner.
			local door = w.door :: Door
			w.state = "walk"
			w.fade = 1
			local cx, cz = CityStreets.block(d, w.i, w.j)
			local side = door.side
			local px = if side == 1 or side == 3 then cx + door.along else (cornerAt(d, w.i, w.j, w.corner, w.way))
			local _, cz2 = cornerAt(d, w.i, w.j, w.corner, w.way)
			local pz = if side == 1 or side == 3 then cz2 else cz + door.along
			table.insert(w.path, 1, { px, pz, 5 }) -- 5: back on the walking line
			table.insert(w.path, 1, { door.out[1], door.out[2] })
		end
		return
	end
	if w.fade > 0 and w.state == "walk" then
		-- Coming out of a door: in view again over the first steps.
		w.fade = math.max(0, w.fade - dt * 2.5)
		setFade(w, w.fade)
	end
	local goal = w.path[1]
	if not goal then
		atCorner(w, rng)
		return
	end
	if w.state == "wait" then
		-- Facing the street, until the traffic going its way gets the green (and only right as it
		-- does, so everyone's over before it changes).
		local cross = w.cross :: { number }
		local nextPoint = w.path[2]
		if nextPoint then
			local want = math.atan2(nextPoint[1] - w.x, nextPoint[2] - w.z)
			local was = w.heading
			w.heading, w.left = PeopleMotion.turn(w.fig, was, want, dt, 0)
			w.stride += PeopleMotion.shuffle(w.fig, w.heading - was)
		end
		w.timer += dt
		local since = CityStreets.walking(w.axis, CityStreets.phase(cross[1], cross[2], now))
		-- (Nobody steps out in front of a race.)
		local racing = CityStreets.held(w.d, cross[1], cross[2]) ~= nil
		if since and since < CityStreets.WALK_START and not racing then
			w.state = "walk"
			leaveSlot(w)
			table.remove(w.path, 1)
		end
		return
	end
	-- The stretch to there, walked along its line (or a little to the side of it, to get by someone).
	local leg = w.leg
	if not leg or leg[1] ~= goal then
		leg = { goal, w.x, w.z }
		w.leg = leg
	end
	local lx, lz = goal[1] - (leg :: any)[2], goal[2] - (leg :: any)[3]
	local long = math.sqrt(lx * lx + lz * lz)
	local gx, gz = goal[1] - w.x, goal[2] - w.z
	local ux, uz = if long > 0.5 then lx / long else math.sin(w.heading), if long > 0.5 then lz / long else math.cos(w.heading)
	local left = if long > 0.5 then gx * ux + gz * uz else math.sqrt(gx * gx + gz * gz)
	local out = onRoad(d, w.x, w.z)
	local aside, slow = makeWay(w, ux, uz, if out then 1 else 1.5, dt)
	-- (Back on the line for a kerb or a door.)
	if goal[3] == 3 or goal[3] == 1 then
		aside *= math.clamp((left - 1.5) / 4, 0, 1)
	end
	-- Right of (ux, uz) is (-uz, ux). Steering for a point a few steps on.
	local on = math.min(left, 3.5)
	local tx, tz = goal[1] - ux * (left - on) - uz * aside, goal[2] - uz * (left - on) + ux * aside
	local want = if left > 0.25 then math.atan2(tx - w.x, tz - w.z) else w.heading
	-- (Up to their pace and down again, slower round a corner, and to a stop at a kerb.)
	local bend = math.clamp(math.cos(want - w.heading), 0.25, 1)
	local v = PeopleMotion.pace(w.v or 0, math.min(w.speed * bend, slow), if goal[3] == 3 then left else math.huge, dt)
	if slow <= 0 then
		v = math.max(0, (w.v or 0) - 14 * dt)
	end
	w.v = v
	local move = v * dt
	-- (Cutting a corner a little, as people do; right up to a kerb or through a door.)
	if left <= (if goal[3] == 2 or goal[3] == 5 or goal[3] == nil then 0.9 else math.max(move, 0.15)) then
		if goal[3] == 3 then
			-- At the kerb by the zebra: wait for the lights.
			w.state = "wait"
			w.timer = 0
			w.v = 0
			return
		end
		table.remove(w.path, 1)
		if goal[3] == 1 then
			-- In through the door: gone from view over a step or two, a while inside.
			w.state = "inside"
			w.timer = rng:NextNumber(6, 22)
			w.fade = 1
			setFade(w, 1)
		elseif goal[3] == 5 then
			w.door = nil
		elseif goal[3] == 2 and #w.path == 0 then
			atCorner(w, rng)
		end
	else
		-- They go the way they face, turning as they walk: never off sideways.
		w.heading = PeopleMotion.turn(w.fig, w.heading, want, dt, math.max(v, 0.6))
		local off = (want - w.heading + math.pi) % (2 * math.pi) - math.pi
		local way = w.heading + math.clamp(off, -0.3, 0.3)
		local nx, nz = w.x + math.sin(way) * move, w.z + math.cos(way) * move
		if onRoad(d, nx, nz) then
			-- Out on the road: never into a car (one turning the corner waits for them, and they
			-- wait for one that's already there).
			local wx, wz = CityStreets.toWorld(d, nx, nz)
			for _, p in carsNow do
				if (p.X - wx) ^ 2 + (p.Z - wz) ^ 2 < CAR_CLEAR * CAR_CLEAR then
					w.paused = true
					w.v = 0
					return
				end
			end
		end
		w.paused = v < 0.05
		w.x, w.z = nx, nz
		-- Fading out over the last few studs into a shop.
		if goal[3] == 1 then
			w.fade = math.clamp(1 - (left - 0.5) / 4, 0, 1)
			setFade(w, w.fade)
		end
	end
	w.stride += PeopleMotion.steps(w.fig, if w.jog then "jog" else "walk", move, PeopleMotion.effort(v, w.speed))
end

-- Round a walker the screen's checked for them, and how near (studs) they're drawn seen or not: a car
-- may be about to knock them over from the pose they're in.
local SEE_R = 5 + InView.SHADOW
local ALWAYS = 60

-- Places a walker's figure into BulkMoveTo's lists (or hides it). One out of view, where they are and
-- where they were last drawn, is left till they aren't.
local function draw(w: Walker, eye: Vector3, see: (Vector3, number) -> boolean, list: { BasePart }, cfs: { CFrame })
	local d = w.d
	if not d or w.state == "inside" or w.state == "gone" then
		TownLife.hideFigure(w.fig, list, cfs)
		return
	end
	local wx, wz = CityStreets.toWorld(d, w.x, w.z)
	local y = d.y + (if onRoad(d, w.x, w.z) then 0 else d.walk)
	local door = w.door
	if door and (w.x - door.out[1]) * door.inward[1] + (w.z - door.out[2]) * door.inward[2] > 2 then
		-- In the doorway: on the shop's floor.
		y = door.floor
	end
	local at = Vector3.new(wx, y, wz)
	local far = (at - eye).Magnitude
	if far > DRAWN then
		TownLife.hideFigure(w.fig, list, cfs)
		return
	end
	if w.drawnAt and far > ALWAYS and not see(at, SEE_R) and not see(w.drawnAt :: Vector3, SEE_R) then
		return
	end
	w.drawnAt = at
	-- (Thinning away over the last EDGE studs before DRAWN rather than vanishing there.)
	if w.fade == 0 and w.state == "walk" then
		local edge = math.clamp((far - (DRAWN - EDGE)) / EDGE, 0, 1)
		if edge > 0 or (w.edge or 0) > 0 then
			w.edge = edge
			setFade(w, edge)
		end
	end
	local moving = w.state == "walk" and not w.paused
	local base = CFrame.new(at) * CFrame.Angles(0, d.yaw + w.heading, 0)
	-- (Turning round to the street, they step round.)
	local round = w.state == "wait" and math.abs(w.left or 0) > 0.12
	local how = if round then "round" elseif not moving then "stand" elseif w.jog then "jog" else "walk"
	local effort = PeopleMotion.effort(w.v or 0, w.speed)
	w.bones = TownLife.pose(w.fig, base, PeopleMotion.pose(w.fig, how, os.clock(), w.stride, nil, effort), eye, list, cfs)
end

---------------------------------------------------------------------------------------------------
-- Traffic lights: a lit lamp on each face of both of a crossing's light boxes.

-- walks: the crossing's walk signals, a head on each pole facing each of its crosswalks' far
-- ends: { part, label, axis (the way people walk while it says WALK) } each.
type Walk = { part: Part, label: TextLabel, axis: "x" | "z" }
type Lamps = { parts: { Part }, faces: { { any } }, d: District, x: number, z: number, shown: string, walks: { Walk } }
local WALK_ON = Color3.fromHex("#f4f7fa")
local WALK_OFF = Color3.fromHex("#ff8a1f")

local LIT = {
	red = Color3.fromHex("#ff3b30"),
	yellow = Color3.fromHex("#ffc107"),
	green = Color3.fromHex("#2ee86f"),
}

local function makeLamps(folder: Instance, d: District, X: number, Z: number): Lamps
	local parts, faces = {}, {}
	-- (Velora's light poles go over when a car hits them, shared/Metro: their lamps with them.)
	local function poleId(c: number): string?
		return if d.name == CityStreets.MERIDIAN.name then Metro.lightId(X, Z, c) else nil
	end
	for _, c in { { -1, -1 }, { 1, 1 } } do
		local id = poleId(c[1])
		local px, pz = CityStreets.pole(d, X, Z, c[1], c[2])
		local bx, bz = X + px, Z + pz
		-- A face looking along ±x is seen by traffic driving along x, ±z by traffic along z.
		for _, f in { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } do
			local p = Instance.new("Part")
			p.Name = "SignalLit"
			p.Shape = Enum.PartType.Cylinder
			p.Size = Vector3.new(0.14, 1.18, 1.18)
			p.Anchored = true
			p.CanCollide = false
			p.CanTouch = false
			p.CanQuery = false
			p.CastShadow = false
			p.Material = Enum.Material.Neon
			p.Parent = folder
			if id then
				Knocks.mark(p, id, false)
			end
			table.insert(parts, p)
			table.insert(faces, { bx + f[1] * (CityStreets.BOX + 0.15), bz + f[2] * (CityStreets.BOX + 0.15), if f[1] ~= 0 then "x" else "z", id })
		end
	end
	-- Walk signals: old-style word lamps (WALK / DONT WALK), one on each pole for each of the two
	-- crosswalks it stands by, facing the people waiting across the street.
	local walks: { Walk } = {}
	for _, c in { { -1, -1 }, { 1, 1 } } do
		local px, pz = CityStreets.pole(d, X, Z, c[1], c[2])
		local bx, bz = X + px, Z + pz
		for _, f in { { -c[1], 0 }, { 0, -c[2] } } do
			local wx, wz = CityStreets.toWorld(d, bx + f[1] * 0.85, bz + f[2] * 0.85)
			local dx, dz = CityStreets.toWorld(d, f[1], f[2])
			local at = Vector3.new(wx, d.lens + 9.4, wz)
			local p = Instance.new("Part")
			p.Name = "WalkSignal"
			p.Size = Vector3.new(1.5, 1.4, 0.7)
			p.CFrame = CFrame.lookAt(at, at + Vector3.new(dx, 0, dz))
			p.Color = Color3.fromHex("#1c1c1c")
			p.Material = Enum.Material.Metal
			p.Anchored = true
			p.CanCollide = false
			p.CanTouch = false
			p.CanQuery = false
			p.CastShadow = false
			p.Parent = folder
			local gui = Instance.new("SurfaceGui")
			gui.Face = Enum.NormalId.Front
			gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
			gui.PixelsPerStud = 40
			gui.LightInfluence = 0
			gui.Brightness = 1.6
			local label = Instance.new("TextLabel")
			label.BackgroundTransparency = 1
			label.Size = UDim2.fromScale(1, 1)
			label.TextScaled = true
			label.FontFace = Font.fromEnum(Enum.Font.Oswald)
			label.Text = ""
			local pad = Instance.new("UIPadding")
			for _, k in { "PaddingTop", "PaddingBottom", "PaddingLeft", "PaddingRight" } do
				(pad :: any)[k] = UDim.new(0, 6)
			end
			pad.Parent = label
			SignText.mark(label)
			label.Parent = gui
			gui.Parent = p
			local id = poleId(c[1])
			if id then
				Knocks.mark(p, id, false)
			end
			-- (Facing along f, it's read by people walking the other way along that axis.)
			table.insert(walks, { part = p, label = label, axis = if f[1] ~= 0 then "x" else "z" })
		end
	end
	return { parts = parts, faces = faces, d = d, x = X, z = Z, shown = "", walks = walks }
end

local function showLamps(L: Lamps, now: number)
	local t = CityStreets.phase(L.x, L.z, now)
	local lx, lz = CityStreets.show(L.d, L.x, L.z, now)
	local held = CityStreets.held(L.d, L.x, L.z) ~= nil
	local key = `{lx}{lz}{held}`
	if key == L.shown then
		return
	end
	L.shown = key
	for _, w in L.walks do
		if not held and CityStreets.walking(w.axis, t) then
			w.label.Text = "WALK"
			w.label.TextColor3 = WALK_ON
		else
			w.label.Text = "DONT\nWALK"
			w.label.TextColor3 = WALK_OFF
		end
	end
	local d = L.d
	for k, p in L.parts do
		local f = L.faces[k]
		if f[4] and Knocks.down(f[4]) then
			-- (Its pole's been knocked over: client/Knocks has it till it's back, then it's lit anew.)
			L.shown = ""
			continue
		end
		local light = if f[3] == "x" then lx else lz
		local wx, wz = CityStreets.toWorld(d, f[1], f[2])
		local turn = d.yaw + (if f[3] == "x" then 0 else math.pi / 2)
		-- (A cylinder's axis is its x: along the face's outward way.)
		p.CFrame = CFrame.new(wx, d.lens + (CityStreets.LAMPS :: any)[light], wz) * CFrame.Angles(0, turn, 0)
		p.Color = LIT[light]
	end
end

---------------------------------------------------------------------------------------------------

-- Brings the cities' sidewalks and lights to life: returns a function that moves everything on by
-- dt seconds for a camera at `eye`, at server time `now`.
---------------------------------------------------------------------------------------------------
-- Knocked over (Kegan, 2026-12-14): someone the player's car runs into goes limp and tumbles
-- (client/Ragdoll), and lies where they land. The ambulance comes from the hospital
-- (client/Emergency, client/WorldLife) and parks by them; its paramedic hops out of the back,
-- kneels by them, helps them up, and they walk to the ambulance together and climb in. If the
-- ambulance is busy with someone else, they get up on their own after a while, dust themselves
-- off and walk away. Nobody's hurt: it's all cartoon tumbles.
--
-- fly: tumbling; down: lying still; rise: getting up; stand: on their feet; off: walking (to the
-- ambulance, or away), fading out at the end.

type Pose = { hip: number, lean: number, twist: number, nod: number, look: number, legs: { { number } }, arms: { CFrame } }

local HIT_SPEED = 4 -- studs a second: a car slower than this just nudges past
local LIE_ALONE = 7 -- seconds lying there when no ambulance is coming
local RISE = 0.9 -- seconds to get up
local MEDIC_SPEED = 7

-- A figure's standing (or walking: phase s, 0 when still) pose.
local function standPose(fig: any, s: number, moving: boolean): Pose
	return PeopleMotion.pose(fig, if moving then "walk" else "stand", os.clock(), s)
end

-- Down on one knee, reaching forward (the paramedic by someone lying there).
local function kneelPose(): Pose
	return {
		hip = TownLife.LEG * 0.55,
		lean = 0.45,
		twist = 0,
		nod = 0.3,
		look = 0,
		legs = { { -1.45, 1.6 }, { -0.25, 2.2 } },
		arms = { CFrame.Angles(-1.1, 0, 0) * CFrame.Angles(0, 0, -0.1), CFrame.Angles(-0.9, 0, 0) * CFrame.Angles(0, 0, 0.1) },
	}
end

-- How high the ground is at world (x, z): the street, or the sidewalk's top.
local function groundAt(x: number, z: number, fallback: number): number
	local d = CityStreets.at(x, z, 60)
	if not d then
		return fallback
	end
	local lx, lz = CityStreets.toLocal(d, x, z)
	return d.y + (if onRoad(d, lx, lz) then 0 else d.walk)
end

local function fadeFig(fig: any, t: number)
	for _, b in fig.bits do
		b.part.Transparency = t
	end
end

-- The paramedic: one figure, in green with a cap, out of the ambulance's back doors.
type Medic = { fig: any, state: "off" | "open" | "down" | "out" | "kneel" | "help" | "back" | "up" | "shut", at: Vector3, heading: number, stride: number, timer: number, fade: number, patient: Walker?, call: Emergency.Call?,
	door: any, up: number, -- (its back doors, client/CarDoor; how high up they stand, on its floor)
	beside: number, -- which side of its step they wait (0 till they know)
	aboard: boolean } -- (the patient's in: whoever they're drawn as now, out on the streets again, is nobody's patient)
local medic: Medic? = nil

local function makeMedic(): Medic
	local p = TownLife.person("paramedic:city", "", { 0, 0 })
	p.type = "walker"
	p.colors.shirt = "#fafafa"
	p.colors.pants = "#263238"
	p.look.top = "jacket"
	p.look.coat = "#2e7d32"
	p.look.skirt = nil
	p.look.hair = "cap"
	p.look.hat = "#2e7d32"
	p.look.shorts = false
	p.look.shoes = "#212121"
	local folder = workspace:FindFirstChild("CityPeople") or (function()
		local f = Instance.new("Folder")
		f.Name = "CityPeople"
		f.Parent = workspace
		return f
	end)()
	local fig = TownLife.figure(p, folder)
	for _, x in fig.model:GetDescendants() do
		if x:IsA("BasePart") then
			x.CanCollide = false
			x.CanTouch = false
			x.CanQuery = false
		end
	end
	return { fig = fig, state = "off", at = Vector3.zero, heading = 0, stride = 0, timer = 0, fade = 1, patient = nil, call = nil, door = nil, up = 0, beside = 0, aboard = false }
end

-- Knocks walker w flying: the car's at `car` moving at `vel`.
local function knockOver(w: Walker, wx: number, wz: number, car: Vector3, vel: Vector3, rng: Random)
	local bones = w.bones
	if not bones then
		return
	end
	local speed = vel.Magnitude
	local away = Vector3.new(wx - car.X, 0, wz - car.Z)
	away = if away.Magnitude > 0.1 then away.Unit else vel.Unit
	-- Carried on the way the car's going, thrown a little to the side it was hit on, and up.
	local v = vel * 0.95 + away * (3 + speed * 0.25) + Vector3.new(0, math.min(9 + speed * 0.38, 46), 0)
	local axis = Vector3.new(rng:NextNumber(-1, 1), rng:NextNumber(-0.4, 0.4), rng:NextNumber(-1, 1))
	axis = if axis.Magnitude > 0.1 then axis.Unit else Vector3.xAxis
	w.rag = Ragdoll.knock(w.fig, bones, v, axis * math.min(2 + speed * 0.09, 9))
	w.state = "fly"
	leaveSlot(w)
	w.leg = nil
	w.timer = 0
	w.paused = false
	w.door = nil
	w.call = nil
	w.led = false
	setFade(w, 0)
	CarDrive.shake(math.clamp(speed / 160, 0.05, 0.3))
	Wanted.report("walker", Vector3.new(wx, car.Y, wz), speed)
	Sfx.play("arcade-bump", { volume = math.clamp(speed / 60, 0.25, 0.6), speed = 1.1 + rng:NextNumber() * 0.2 })
end

-- Back to walking the blocks: it's off the street, to turn up again nearer the camera.
local function backToStreets(w: Walker)
	if w.rag then
		Ragdoll.stop(w.rag)
		w.rag = nil
	end
	if w.temp then
		-- (A motorcyclist: their bike's gone, so they are too, once this frame's drawn.)
		w.state = "gone"
		w.fade = 2 -- (marks it for removal)
		return
	end
	w.state = "gone"
	w.d = nil
	w.call = nil
	w.base = nil
	w.goal = nil
	w.from = nil
	w.led = false
	w.up = nil
	setFade(w, 0)
end

-- Stands w up from its ragdoll at its torso's spot, facing `face` (world yaw).
local function getUp(w: Walker, face: number)
	local rag = w.rag :: Ragdoll.Ragdoll
	local _, from = Ragdoll.parts(rag)
	local at = Ragdoll.where(rag).Position
	Ragdoll.stop(rag)
	w.rag = nil
	w.from = from
	w.base = CFrame.new(at.X, groundAt(at.X, at.Z, at.Y - 1.5), at.Z) * CFrame.Angles(0, face, 0)
	w.state = "rise"
	w.timer = 0
end

-- The ambulance's back doors: its floor's height over the road, and how far in from its tail they stand on it.
local FLOOR, INSIDE = 2.55, 3.4
local DOORS_FAR = 120
local STEP_DOWN, STEP_UP = 0.7, 0.8 -- seconds

-- A spot on its floor, `deep` studs in from its tail (or behind it).
local function aboard(call: Emergency.Call, deep: number): Vector3
	local rear, car = call.rear :: Vector3, call.car :: Model
	local nose = car:GetPivot().ZVector
	return rear + Vector3.new(nose.X, 0, nose.Z).Unit * (2.5 + deep)
end

-- The way on foot from `from` to `goal` without going through the ambulance or its open doors: where to head
-- for now, the goal itself or a corner of it on the way.
local ROUND, BEHIND = 3.2, 2.35 -- (how far out from its middle it takes up, and its open doors behind its tail)
local function round(call: Emergency.Call, from: Vector3, goal: Vector3): Vector3
	local car = call.car
	if not car or not call.rear then
		return goal
	end
	local pose = (car :: Model):GetPivot()
	local tail = pose:PointToObjectSpace(call.rear).Z + 2.5
	local a, b = pose:PointToObjectSpace(from), pose:PointToObjectSpace(goal)
	local side = if math.abs(a.X) > math.abs(b.X) then math.sign(a.X) else math.sign(b.X)
	side = if side == 0 then 1 else side
	local function clear(to: Vector3): boolean
		for i = 0, 16 do
			local q = a:Lerp(to, i / 16)
			if math.abs(q.X) < ROUND and q.Z > tail - BEHIND and q.Z < 1 - tail then
				return false
			end
		end
		return true
	end
	for _, to in { b, Vector3.new(side * (ROUND + 1), 0, tail - BEHIND - 0.3), Vector3.new(side * (ROUND + 1), 0, 2 - tail) } do
		if clear(to) then
			local at = if to == b then goal else pose:PointToWorldSpace(to)
			return Vector3.new(at.X, goal.Y, at.Z)
		end
	end
	return goal
end

-- Getting up onto its floor or down off it, `u` of the way up: where, and how high (over its tail's edge, the
-- feet first).
local function climb(call: Emergency.Call, u: number, deep: number?): (Vector3, number)
	local e = u * u * (3 - 2 * u)
	local h = math.clamp((u - 0.1) / 0.45, 0, 1)
	return (call.rear :: Vector3):Lerp(aboard(call, deep or INSIDE), e), FLOOR * h * h * (3 - 2 * h)
end

-- Ducked under its roof, `s` of the way (0 upright): knees bent, over from the waist, feet where they were.
local STOOP_KNEE, STOOP_LEAN = 0.74, 0.66
local STOOP_SKIRT = 0.95 -- (whose knees bend less: further over instead)
local function stooped(fig: any, pose: Pose, s: number): Pose
	if s <= 0 then
		return pose
	end
	local p: any = table.clone(pose)
	local a = STOOP_KNEE * s
	p.legs = { { pose.legs[1][1] - a, pose.legs[1][2] + a * 2, pose.legs[1][3] }, { pose.legs[2][1] - a, pose.legs[2][2] + a * 2, pose.legs[2][3] } }
	if p.exact then
		p.hip = pose.hip - ((fig.thigh :: number) + (fig.shin :: number)) * (1 - math.cos(a))
	else
		p.hip = pose.hip - TownLife.LEG * (1 - math.cos(a))
	end
	local lean = (if fig.skirt then STOOP_SKIRT else STOOP_LEAN) * s
	p.lean = pose.lean + lean
	p.nod = pose.nod - lean * 0.5
	return p
end

-- Once in, the patient sits on the edge of the stretcher: how far in, how far to its side, and how high.
local SEAT_IN, SEAT_SIDE, SEAT_HIGH = 4.4, 1.6, 1.25
local HUNCH = 0.72
local SIT = 0.55 -- seconds
-- The paramedic stands nearer the doors than that.
local BY_DOORS = 2
-- (Before they're open, further in, bent towards them.)
local WAITING = 4.6

-- One frame of someone knocked over (and of the paramedic coming for them).
local function sceneStep(w: Walker, dt: number, now: number, rng: Random, list: { BasePart }, cfs: { CFrame })
	w.timer += dt
	if w.state == "fly" then
		if Ragdoll.still(w.rag :: Ragdoll.Ragdoll, dt) then
			w.state = "down"
			w.timer = 0
			w.call = Emergency.hurt(Ragdoll.where(w.rag :: Ragdoll.Ragdoll).Position, now)
		end
		return
	end
	if w.state == "down" then
		local call = w.call
		if call and call.state ~= "done" then
			if call.state == "there" and call.rear and (not medic or (medic :: Medic).state == "off") then
				-- The ambulance is here: out comes the paramedic.
				medic = medic or makeMedic()
				local m = medic :: Medic
				m.state = "out"
				m.at = call.rear :: Vector3
				m.fade = 1
				m.up = 0
				-- (Near enough to see them, its back doors open and out they step.)
				local cam, car = workspace.CurrentCamera, call.car
				local far = if cam and car then (m.at - cam.CFrame.Position).Magnitude else math.huge
				m.door = if car and far < DOORS_FAR then CarDoor.other(car, "svc:ambulance", math.clamp(1 - far / 90, 0, 1) * 0.6) else nil
				if m.door then
					m.state, m.fade, m.up = "open", 0, FLOOR
					m.at = aboard(call, WAITING)
				end
				m.patient = w
				m.call = call
				m.aboard = false
				m.beside = 0
				m.timer = 0
			end
			return
		end
		if w.timer > LIE_ALONE then
			getUp(w, rng:NextNumber(0, 2 * math.pi))
		end
		return
	end
	local base = w.base :: CFrame
	if w.state == "rise" then
		local t = math.min(1, w.timer / RISE)
		local e = t * t * (3 - 2 * t)
		local tlist, tcfs = {}, {}
		TownLife.pose(w.fig, base, standPose(w.fig, 0, false), nil, tlist, tcfs)
		local from = w.from :: { CFrame }
		for i, part in tlist do
			table.insert(list, part)
			table.insert(cfs, (from[i] or tcfs[i]):Lerp(tcfs[i], e))
		end
		if t >= 1 then
			w.state = "stand"
			w.timer = 0
		end
		return
	end
	if w.state == "stand" then
		-- On their feet. Alone, a moment to dust off, then off they go; led, they wait for the
		-- paramedic to set off.
		w.bones = TownLife.pose(w.fig, base, standPose(w.fig, 0, false), nil, list, cfs)
		if not w.led and w.timer > 1.2 then
			local f = base.ZVector -- (figures face their +z)
			w.goal = base.Position + Vector3.new(f.X, 0, f.Z) * 14
			w.state = "off"
			w.timer = 0
		end
		return
	end
	if w.state == "off" then
		local goal = w.goal :: Vector3
		local p = base.Position
		local dist = Vector3.new(goal.X - p.X, 0, goal.Z - p.Z).Magnitude
		local nextTo = if medic and medic.patient == w and medic.call and not w.up then round(medic.call, p, goal) else goal
		local flat = Vector3.new(nextTo.X - p.X, 0, nextTo.Z - p.Z)
		local move = math.min(flat.Magnitude, 5 * dt)
		local at = if flat.Magnitude > 1e-3 then p + flat.Unit * move else p
		local face = if dist > 0.3 then math.atan2(flat.X, flat.Z) else 0
		at = Vector3.new(at.X, groundAt(at.X, at.Z, p.Y), at.Z)
		base = if dist > 0.3 then CFrame.new(at) * CFrame.Angles(0, face, 0) else CFrame.new(at) * base.Rotation
		w.base = base
		w.stride += PeopleMotion.steps(w.fig, "walk", move)
		w.bones = TownLife.pose(w.fig, base, standPose(w.fig, w.stride, dist > 0.3), nil, list, cfs)
		-- Up into the ambulance by its open doors.
		local m = medic
		local call = if m and m.patient == w and m.door and CarDoor.isUp(m.door) then m.call else nil
		if call and (w.up or dist <= 0.3) then
			-- (Past 1, over onto the stretcher: there they sit till the doors are shut.)
			local up = math.min(2, (w.up or 0) + dt / (if (w.up or 0) < 1 then STEP_UP else SIT))
			w.up = up
			local spot, high = climb(call, math.min(1, up))
			local way = aboard(call, INSIDE) - (call.rear :: Vector3)
			local face = math.atan2(way.X, way.Z)
			local pose: Pose
			if up <= 1 then
				w.goal = Vector3.new(spot.X, p.Y, spot.Z)
				w.stride += PeopleMotion.steps(w.fig, "walk", dt * 6)
				pose = stooped(w.fig, standPose(w.fig, w.stride, true), high / FLOOR)
			else
				local u = up - 1
				u = u * u * (3 - 2 * u)
				local across = (call.car :: Model):GetPivot().XVector
				local seat = aboard(call, SEAT_IN) - Vector3.new(across.X, 0, across.Z).Unit * SEAT_SIDE
				spot = spot:Lerp(seat, u)
				local turn = (math.atan2(across.X, across.Z) - face + math.pi) % (2 * math.pi) - math.pi
				face += turn * u
				pose = stooped(w.fig, PeopleMotion.pose(w.fig, "sit", os.clock(), nil, SEAT_HIGH / (w.fig.k :: number)), 1 - u * 0.999)
				-- (Hunched over: they've been knocked down, and its roof's low.)
				pose.lean += HUNCH * math.min(1, u * 2)
				pose.nod -= HUNCH * 0.3 * math.min(1, u * 2)
			end
			w.base = CFrame.new(spot.X, groundAt(spot.X, spot.Z, call.pos.Y) + high, spot.Z) * CFrame.Angles(0, face, 0)
			w.bones = TownLife.pose(w.fig, w.base :: CFrame, pose, nil, list, cfs)
			setFade(w, 0)
			return
		end
		-- Fading out over the last steps (into the ambulance, or off out of the scene).
		local fade = if call then 0 else math.clamp(1 - (dist - 0.3) / 3, 0, 1)
		setFade(w, fade)
		if dist <= 0.3 or w.timer > (if w.led then 25 else 12) then
			backToStreets(w)
		end
	end
end

-- One frame of the paramedic.
local function medicStep(dt: number, list: { BasePart }, cfs: { CFrame })
	local m = medic
	if not m or m.state == "off" then
		return
	end
	local w = m.patient :: Walker
	local call = m.call :: Emergency.Call
	m.timer += dt
	local function hide()
		m.state = "off"
		m.patient = nil
		m.call = nil
		if m.door then
			CarDoor.shutOther(m.door, 0)
			m.door = nil
		end
		TownLife.hideFigure(m.fig, list, cfs)
	end
	m.aboard = m.aboard or (m.state == "back" and (w.state == "gone" or (w.up or 0) >= 1))
	if call.state == "done" or not (m.aboard or w.state == "down" or w.state == "rise" or w.state == "stand" or w.state == "off") then
		-- (Called off: the patient gets up on their own.)
		if w.state == "down" and w.rag then
			w.call = nil
			w.timer = LIE_ALONE
		end
		w.led = false
		hide()
		return
	end
	local function walkTo(goal: Vector3): number
		local to = round(call, m.at, goal)
		local flat = Vector3.new(to.X - m.at.X, 0, to.Z - m.at.Z)
		local dist = flat.Magnitude
		local move = math.min(dist, MEDIC_SPEED * dt)
		if dist > 1e-3 then
			m.at += flat.Unit * move
			m.heading = math.atan2(-flat.X, -flat.Z)
		end
		m.stride += PeopleMotion.steps(m.fig, "walk", move)
		return Vector3.new(goal.X - m.at.X, 0, goal.Z - m.at.Z).Magnitude
	end
	local where = if m.aboard then m.at elseif w.rag then Ragdoll.where(w.rag).Position elseif w.base then (w.base :: CFrame).Position else m.at
	local y = groundAt(m.at.X, m.at.Z, call.pos.Y)
	local pose: Pose = standPose(m.fig, 0, false)
	local doors = m.door ~= nil and CarDoor.isUp(m.door)
	if m.state == "open" then
		-- Stood in the back of it as its doors swing open, then down off its floor.
		local way = (call.rear :: Vector3) - m.at
		m.heading = math.atan2(-way.X, -way.Z)
		if not doors or m.door.swing.at > 0.7 or m.timer > 1.6 then
			m.state, m.timer = "down", 0
		end
	elseif m.state == "down" then
		local u = math.min(1, m.timer / STEP_DOWN)
		m.at, m.up = climb(call, 1 - u, WAITING)
		m.stride += PeopleMotion.steps(m.fig, "walk", dt * 6)
		pose = standPose(m.fig, m.stride, true)
		if u >= 1 then
			m.state, m.timer, m.up = "out", 0, 0
		end
	elseif m.state == "up" then
		local u = math.min(1, m.timer / STEP_UP)
		local way = aboard(call, INSIDE) - (call.rear :: Vector3)
		m.heading = math.atan2(-way.X, -way.Z)
		m.at, m.up = climb(call, u, BY_DOORS)
		m.stride += PeopleMotion.steps(m.fig, "walk", dt * 6)
		pose = standPose(m.fig, m.stride, u < 1)
		if u >= 1 then
			m.state, m.timer = "shut", 0
			if doors then
				CarDoor.shutOther(m.door, 0)
			end
		end
	elseif m.state == "shut" then
		-- (Off it goes once they're shut.)
		if not doors or m.timer > 1.5 then
			m.door = nil
			if w.up and w.state == "off" then
				backToStreets(w)
			end
			Emergency.finish(call, workspace:GetServerTimeNow())
			hide()
			return
		end
	elseif m.state == "out" then
		-- Out of the back doors (fading in) to the person's side.
		m.fade = math.max(0, m.fade - dt * 2.5)
		local side = Vector3.new(m.at.X - where.X, 0, m.at.Z - where.Z)
		side = if side.Magnitude > 0.1 then side.Unit else Vector3.xAxis
		local left = walkTo(Vector3.new(where.X, 0, where.Z) + side * 2.6)
		pose = standPose(m.fig, m.stride, left > 0.05)
		if left <= 0.05 then
			m.state = "kneel"
			m.timer = 0
			m.heading = math.atan2(-(where.X - m.at.X), -(where.Z - m.at.Z))
		end
	elseif m.state == "kneel" then
		pose = kneelPose()
		if m.timer > 1.4 then
			-- Up they get, facing the paramedic.
			w.led = true
			if w.rag then
				getUp(w, math.atan2(m.at.X - where.X, m.at.Z - where.Z))
			end
			m.state = "help"
			m.timer = 0
		end
	elseif m.state == "help" then
		if w.state == "stand" and w.timer > 0.5 then
			-- Back to the ambulance together, the patient just behind.
			m.state = "back"
			m.timer = 0
			w.goal = call.rear
			w.state = "off"
			w.timer = 0
		end
	elseif m.state == "back" then
		local goal = call.rear :: Vector3
		if doors and not m.aboard then
			-- (Beside the step while the patient goes up, out of their way: on the side they don't come from.)
			local way = (aboard(call, INSIDE) - goal).Unit
			local out = Vector3.new(way.Z, 0, -way.X)
			if m.beside == 0 then
				m.beside = if out:Dot(where - goal) > 0 then -1 else 1
			end
			goal += out * m.beside * 2.6 - way * 0.8
		end
		local left = walkTo(goal)
		pose = standPose(m.fig, m.stride, left > 0.05)
		if left <= 0.05 and not m.aboard then
			m.heading = math.atan2(-(where.X - m.at.X), -(where.Z - m.at.Z)) -- (watching them)
		end
		if doors then
			-- (The patient up first, then them.)
			if left <= 0.05 and m.aboard then
				m.state, m.timer = "up", 0
			end
		else
			m.fade = math.clamp(1 - (left - 0.3) / 3, 0, 1)
		end
		if not doors and left <= 0.05 and m.aboard then
			-- Both aboard: off the ambulance goes.
			Emergency.finish(call, workspace:GetServerTimeNow())
			hide()
			return
		end
	end
	pose = stooped(m.fig, pose, m.up / FLOOR)
	fadeFig(m.fig, m.fade)
	local base = CFrame.new(m.at.X, y + m.up, m.at.Z) * CFrame.Angles(0, m.heading + math.pi, 0)
	TownLife.pose(m.fig, base, pose, nil, list, cfs)
end

function CityLife.attach(): (rawDt: number, eye: Vector3, now: number) -> ()
	loadDoors()
	local rng = Random.new()
	local lightsFolder = Instance.new("Folder")
	lightsFolder.Name = "CityLights"
	lightsFolder.Parent = workspace
	local lamps: { [string]: Lamps } = {}
	local nextLights = 0
	local made = false
	local list: { BasePart } = {}
	local cfs: { CFrame } = {}
	return function(rawDt: number, eye: Vector3, now: number)
		local dt = math.min(rawDt, 0.1)
		local near = false
		for _, d in CityStreets.ALL do
			if CityStreets.distance(d, eye.X, eye.Z) < LIGHTS_FAR then
				near = true
			end
		end
		-- The lights near the camera, a few times a second.
		nextLights -= rawDt
		if nextLights <= 0 then
			nextLights = 0.2
			local keep: { [string]: boolean } = {}
			if near then
				for _, d in CityStreets.ALL do
					local ex, ez = CityStreets.toLocal(d, eye.X, eye.Z)
					for i, X in d.xs do
						if math.abs(X - ex) > LIGHTS_FAR then
							continue
						end
						for j, Z in d.zs do
							if not CityStreets.lit(d, i, j) then
								continue
							end
							local dist = math.sqrt((X - ex) ^ 2 + (Z - ez) ^ 2)
							local key = `{d.name}:{i},{j}`
							if lamps[key] and dist < LIGHTS_FAR then
								keep[key] = true
							elseif not lamps[key] and dist < LIGHTS_NEAR then
								lamps[key] = makeLamps(lightsFolder, d, X, Z)
								keep[key] = true
							end
						end
					end
				end
			end
			for key, L in lamps do
				if not keep[key] then
					for _, p in L.parts do
						p:Destroy()
					end
					for _, w in L.walks do
						w.part:Destroy()
					end
					lamps[key] = nil
				end
			end
		end
		for _, L in lamps do
			showLamps(L, now)
		end
		-- The people.
		table.clear(list)
		table.clear(cfs)
		local roadside: { Vector3 } = {}
		if near and not made then
			made = true
			for n = 1, if phone() then PEOPLE_PHONE else PEOPLE do
				table.insert(walkers, makeWalker(n))
			end
		end
		carsNow = if near then WorldLife.cityCars() else {}
		local active = false
		for _, d in CityStreets.ALL do
			if CityStreets.distance(d, eye.X, eye.Z) < ACTIVE then
				active = true
			end
		end
		-- The player's car running into anyone (but a stroll's pace past them is fine).
		local carAt, carVel, carBox = nil, nil, nil
		if near then
			carAt, carVel, carBox = Crashes.mine(rawDt)
		end
		local hitting = carAt ~= nil and carVel.Magnitude > HIT_SPEED
		-- Motorcyclists thrown off their bikes (client/WorldLife): looked after like anyone
		-- knocked over.
		for _, t in WorldLife.thrown do
			local w = {
				person = { id = "rider" },
				fig = t.fig,
				jog = false,
				d = nil,
				i = 1,
				j = 1,
				corner = 1,
				way = 1,
				x = 0,
				z = 0,
				heading = 0,
				path = {},
				state = "fly",
				timer = 0,
				speed = 5,
				stride = 0,
				cross = nil,
				axis = "x",
				door = nil,
				fade = 0,
				paused = false,
				shown = true,
				bones = nil,
				rag = t.rag,
				call = nil,
				base = nil,
				goal = nil,
				led = false,
				from = nil,
				temp = true,
			} :: Walker
			table.insert(walkers, w)
		end
		table.clear(WorldLife.thrown)
		local downs: { Vector3 } = {}
		local see = InView.now()
		for _, w in walkers do
			if w.state == "fly" or w.state == "down" or w.state == "rise" or w.state == "stand" or w.state == "off" then
				local at = if w.rag then Ragdoll.where(w.rag).Position else (w.base :: CFrame).Position
				if (at - eye).Magnitude > REACH + 200 then
					backToStreets(w)
					TownLife.hideFigure(w.fig, list, cfs)
					continue
				end
				if w.state ~= "off" then
					table.insert(downs, at)
				end
				w.drawnAt = nil
				sceneStep(w, dt, now, rng, list, cfs)
				continue
			end
			if hitting and (w.state == "walk" or w.state == "wait") and w.d and w.fade < 0.5 then
				local box = carBox :: any
				local hx, hz = CityStreets.toWorld(w.d :: District, w.x, w.z)
				local dx, dz = hx - box.x, hz - box.z
				local along = dx * box.fx + dz * box.fz
				local across = dx * box.fz - dz * box.fx
				if math.abs(along) < box.hl + 1.1 and math.abs(across) < box.hw + 1.1 then
					knockOver(w, hx, hz, carAt :: Vector3, carVel :: Vector3, rng)
					continue
				end
			end
			if w.state == "gone" then
				if not active or not place(w, eye, rng) then
					TownLife.hideFigure(w.fig, list, cfs)
					continue
				end
				setFade(w, w.fade)
			end
			local d = w.d :: District
			local wx, wz = CityStreets.toWorld(d, w.x, w.z)
			if not active or Vector2.new(wx - eye.X, wz - eye.Z).Magnitude > REACH then
				-- Out of reach: off the street, to come back nearer.
				w.state = "gone"
				leaveSlot(w)
				w.d = nil
				TownLife.hideFigure(w.fig, list, cfs)
				continue
			end
			step(w, dt, now, rng)
			if w.state == "walk" and onRoad(d, w.x, w.z) then
				table.insert(roadside, Vector3.new(wx, d.y, wz))
			end
			draw(w, eye, see, list, cfs)
		end
		medicStep(dt, list, cfs)
		WorldLife.walkers = roadside
		WorldLife.downs = downs
		if #list > 0 then
			workspace:BulkMoveTo(list, cfs, Enum.BulkMoveMode.FireCFrameChanged)
		end
		for k = #walkers, 1, -1 do
			local w = walkers[k]
			if w.temp and w.fade == 2 then
				w.fig.model:Destroy()
				table.remove(walkers, k)
			end
		end
	end
end

function CityLife.start()
	task.spawn(function()
		-- Only in the shared world (server/World sets its Reach).
		local world = workspace:WaitForChild("World", math.huge)
		while type(world:GetAttribute("Reach")) ~= "number" do
			task.wait(1)
		end
		local step = CityLife.attach()
		RunService.RenderStepped:Connect(function(rawDt: number)
			local cam = workspace.CurrentCamera
			if cam and not Away.on then
				step(rawDt, cam.CFrame.Position, workspace:GetServerTimeNow())
			end
		end)
	end)
end

-- For the tests: the walking line and the crossing points.
CityLife._cornerAt = cornerAt
CityLife._onRoad = onRoad
CityLife.ZEBRA = ZEBRA
CityLife.WAIT = WAIT
CityLife._walkers = walkers
CityLife._medic = function()
	return medic
end

return CityLife
