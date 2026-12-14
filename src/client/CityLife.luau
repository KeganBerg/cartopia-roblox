--!strict
-- People on the sidewalks of Meridian City and Downtown Highvale (shared/CityStreets), and the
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
local CityStreets = require(Shared:WaitForChild("CityStreets"))
local Metro = require(Shared:WaitForChild("Metro")) :: any
local Detail = require(script.Parent:WaitForChild("Detail"))
local TownLife = require(script.Parent:WaitForChild("TownLife")) :: any
local WorldLife = require(script.Parent:WaitForChild("WorldLife")) :: any

type District = CityStreets.District

local CityLife = {}

local PEOPLE, PEOPLE_PHONE = 36, 18
local REACH = 360 -- people further from the camera than this come back nearer
local SPAWN_NEAR, SPAWN_FAR = 110, 300 -- on a sidewalk this far from the camera
local DRAWN = 320 -- figures are drawn within this of the camera
local ACTIVE = 300 -- the camera this near a city's streets brings its people out
local LIGHTS_NEAR, LIGHTS_FAR = 520, 680 -- lit lamps made within, cleared past
local SIDE = 0.9 -- each way round a block keeps this far to its own side of the walking line
-- Where people wait to cross and walk over: along the zebra (its stripes run 15-21 studs from the
-- crossing's middle), on the outer side of it, clear of the light poles at the corners (17, 17);
-- and the kerb they wait at.
local ZEBRA = CityStreets.KERB + 5.5
local WAIT = CityStreets.KERB + 2

-- A shop's door, on a block's side: where along the side, and the points out front and inside.
type Door = { side: number, along: number, out: { number }, inside: { number }, inward: { number }, floor: number }

type Walker = {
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
	state: "walk" | "wait" | "inside" | "gone",
	timer: number,
	speed: number,
	stride: number,
	cross: { number }?, -- the crossing it's waiting at: x, z
	axis: "x" | "z", -- and the way it's crossing
	door: Door?, -- the shop it's going into / coming out of
	fade: number, -- 0 seen .. 1 gone (going in or out of a door)
	paused: boolean, -- stopped on the road for a car
	shown: boolean,
}

local walkers: { Walker } = {}
-- Each Meridian block's shop doors ("i,j" -> doors), from shared/Metro.units.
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
	return cx + c[1] * (hx - r), cz + c[2] * (hz - r)
end

local function onRoad(d: District, x: number, z: number): boolean
	for _, l in d.xs do
		if math.abs(x - l) < d.kerb then
			return true
		end
	end
	for _, l in d.zs do
		if math.abs(z - l) < d.kerb then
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
	w.path = {}
	if axis == "x" then
		-- Over the street at X, on the zebra on this block's side of the crossing.
		local zz = Z - sz * ZEBRA
		table.insert(w.path, { X - sx * WAIT, zz, 3 }) -- 3: waits here for the lights
		table.insert(w.path, { X + sx * WAIT, zz })
		w.i += sx
		-- Now at the new block's corner facing back over the street.
		w.corner = if sz < 0 then (if -sx < 0 then 1 else 2) else (if -sx < 0 then 4 else 3)
	else
		local xx = X - sx * ZEBRA
		table.insert(w.path, { xx, Z - sz * WAIT, 3 })
		table.insert(w.path, { xx, Z + sz * WAIT })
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
	for _ = 1, 10 do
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
		w.d, w.i, w.j, w.way, w.corner = d, i, j, way, k
		w.x, w.z = x, z
		w.state = "walk"
		w.door = nil
		w.cross = nil
		w.fade = 0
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
			w.heading += ((want - w.heading + math.pi) % (2 * math.pi) - math.pi) * math.min(1, dt * 6)
		end
		w.timer += dt
		local since = CityStreets.walking(w.axis, CityStreets.phase(cross[1], cross[2], now))
		if since and since < CityStreets.WALK_START then
			w.state = "walk"
			table.remove(w.path, 1)
		end
		return
	end
	local dx, dz = goal[1] - w.x, goal[2] - w.z
	local dist = math.sqrt(dx * dx + dz * dz)
	local move = w.speed * dt
	if dist <= move then
		w.x, w.z = goal[1], goal[2]
		if goal[3] == 3 then
			-- At the kerb by the zebra: wait for the lights.
			w.state = "wait"
			w.timer = 0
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
		local nx, nz = w.x + dx / dist * move, w.z + dz / dist * move
		if onRoad(d, nx, nz) then
			-- Out on the road: never into a car (one turning the corner waits for them, and they
			-- wait for one that's already there).
			local wx, wz = CityStreets.toWorld(d, nx, nz)
			for _, p in carsNow do
				if (p.X - wx) ^ 2 + (p.Z - wz) ^ 2 < CAR_CLEAR * CAR_CLEAR then
					w.paused = true
					return
				end
			end
		end
		w.paused = false
		w.x, w.z = nx, nz
		local want = math.atan2(dx, dz)
		w.heading += ((want - w.heading + math.pi) % (2 * math.pi) - math.pi) * math.min(1, dt * 8)
		-- Fading out over the last few studs into a shop.
		if goal[3] == 1 then
			w.fade = math.clamp(1 - (dist - 0.5) / 4, 0, 1)
			setFade(w, w.fade)
		end
	end
	-- A stride is about two-fifths of a person's height; a full swing of the legs is two of them.
	w.stride += move * 2 * math.pi / (if w.jog then 5.4 else 4.2)
end

-- Places a walker's figure into BulkMoveTo's lists (or hides it).
local function draw(w: Walker, eye: Vector3, list: { BasePart }, cfs: { CFrame })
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
	if (at - eye).Magnitude > DRAWN then
		TownLife.hideFigure(w.fig, list, cfs)
		return
	end
	local moving = w.state == "walk" and not w.paused
	local jog = w.jog
	local swing = if moving then math.sin(w.stride) * (if jog then 0.85 else 0.55) else 0
	local bob = if moving then math.abs(math.cos(w.stride)) * (if jog then 0.05 else 0.025) else 0
	local lean = if moving then (if jog then 0.16 else 0.05) else 0
	local legs, arms = {}, {}
	for k, s in { -1, 1 } do
		legs[k] = { swing * s, if moving then math.max(0, math.cos(w.stride) * s) * (if jog then 1.1 else 0.55) else 0 }
		arms[k] = CFrame.Angles(-swing * s * (if jog then 1.1 else 0.8), 0, 0) * CFrame.Angles(0, 0, s * 0.1)
	end
	local idle = if w.state == "wait" then math.sin(w.timer * 0.7 + w.stride) * 0.35 else 0
	local base = CFrame.new(at) * CFrame.Angles(0, d.yaw + w.heading, 0)
	TownLife.pose(w.fig, base, {
		hip = TownLife.LEG + bob,
		lean = lean,
		twist = swing * 0.12,
		nod = -lean * 0.6,
		look = idle - swing * 0.1,
		legs = legs,
		arms = arms,
	}, eye, list, cfs)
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
	for _, c in { { -1, -1 }, { 1, 1 } } do
		local bx, bz = X + c[1] * CityStreets.POLE, Z + c[2] * CityStreets.POLE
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
			table.insert(parts, p)
			table.insert(faces, { bx + f[1] * (CityStreets.BOX + 0.15), bz + f[2] * (CityStreets.BOX + 0.15), if f[1] ~= 0 then "x" else "z" })
		end
	end
	-- Walk signals: old-style word lamps (WALK / DONT WALK), one on each pole for each of the two
	-- crosswalks it stands by, facing the people waiting across the street.
	local walks: { Walk } = {}
	for _, c in { { -1, -1 }, { 1, 1 } } do
		local bx, bz = X + c[1] * CityStreets.POLE, Z + c[2] * CityStreets.POLE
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
			label.Parent = gui
			gui.Parent = p
			-- (Facing along f, it's read by people walking the other way along that axis.)
			table.insert(walks, { part = p, label = label, axis = if f[1] ~= 0 then "x" else "z" })
		end
	end
	return { parts = parts, faces = faces, d = d, x = X, z = Z, shown = "", walks = walks }
end

local function showLamps(L: Lamps, now: number)
	local t = CityStreets.phase(L.x, L.z, now)
	local lx, lz = CityStreets.light("x", t), CityStreets.light("z", t)
	local key = lx .. lz
	if key == L.shown then
		return
	end
	L.shown = key
	for _, w in L.walks do
		if CityStreets.walking(w.axis, t) then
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
		for _, w in walkers do
			if w.state == "gone" then
				if not active or not place(w, eye, rng) then
					TownLife.hideFigure(w.fig, list, cfs)
					continue
				end
				setFade(w, 0)
			end
			local d = w.d :: District
			local wx, wz = CityStreets.toWorld(d, w.x, w.z)
			if not active or Vector2.new(wx - eye.X, wz - eye.Z).Magnitude > REACH then
				-- Out of reach: off the street, to come back nearer.
				w.state = "gone"
				w.d = nil
				TownLife.hideFigure(w.fig, list, cfs)
				continue
			end
			step(w, dt, now, rng)
			if w.state == "walk" and onRoad(d, w.x, w.z) then
				table.insert(roadside, Vector3.new(wx, d.y, wz))
			end
			draw(w, eye, list, cfs)
		end
		WorldLife.walkers = roadside
		if #list > 0 then
			workspace:BulkMoveTo(list, cfs, Enum.BulkMoveMode.FireCFrameChanged)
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
			if cam then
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

return CityLife
