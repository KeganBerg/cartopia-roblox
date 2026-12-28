--!strict
-- Life on Mango Key, on this player's client while they're on the island (client/Island sets
-- OnIsland):
--
--   - the Coast Road's traffic (shared/IslandTraffic): island jeeps, beach cars, a camper,
--     scooters with their riders, tuk-tuks and the open-top Port Sol bus going round both ways,
--     keeping to their lane, following at a gap, slowing for the bends, passing the slow ones when
--     the other lane is clear, and stopping for anyone on the road in front of them (then swinging
--     round if they stay put). The cars are the game's real models (client/WorldLife's traffic
--     size, small pieces hidden far off, wheels rolling); the tuk-tuks and the bus are built from
--     IslandTraffic's pieces, wheels turning, a driver at the wheel.
--   - its people and animals (shared/IslandFolk): strollers on Port Sol's sidewalks, promenade and
--     pier, anglers off the pier, sunbathers on their towels, beachcombers at the water's edge,
--     swimmers in the shallows and surfers riding in off Surf Point (the townspeople's figures,
--     client/TownLife); crabs scuttling on the sand, sea turtles crawling up Turtle Beach, gulls and
--     pelicans wheeling over the coast, parrots and toucans over the jungle, dolphins leaping in the
--     lagoon, a whale's tail far out and fish schooling over the reef. Each only drawn near enough
--     to see.
--   - its sea and sky (shared/IslandSea): foam running up every sandy beach and sliding back, the
--     breaking wave under each surfer riding in, the lighthouses' turning beams after dark, and
--     Mount Ember's soft plume of smoke;
--   - its sounds (client/PlaceSounds' "island"): waves, gulls, a far-off steel drum, its own tune.
--
-- None of it touches the game: each player sees their own. Nothing is made until the player first
-- lands on the island; when they leave it all goes out of sight and stops. Parts are moved with one
-- BulkMoveTo a frame, and a phone gets the smaller fleet.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Island = require(Shared:WaitForChild("Island")) :: any
local Traffic = require(Shared:WaitForChild("IslandTraffic")) :: any
local Folk = require(Shared:WaitForChild("IslandFolk")) :: any
local Sea = require(Shared:WaitForChild("IslandSea")) :: any
local clock = require(Shared:WaitForChild("Game"):WaitForChild("clock")) :: any
local ClockShift = require(script.Parent.ClockShift) :: any
local Builder = require(Shared:WaitForChild("Models"):WaitForChild("Builder")) :: any
local Farmland = require(script.Parent.Farmland) :: any
local AnimalMeshes = require(script.Parent.AnimalMeshes)
local WorldLife = require(script.Parent.WorldLife) :: any
local CarDetail = require(script.Parent.CarDetail) :: any
local RealCar = require(Shared:WaitForChild("RealCar")) :: any
local TownLife = require(script.Parent.TownLife) :: any
local Detail = require(script.Parent.Detail) :: any

local IslandLife = {}
-- The clock the people and animals move by (previews and checks pin it).
IslandLife._clock = os.clock

local player = Players.LocalPlayer
local HIDDEN = CFrame.new(0, -10000, 0)
local SHOWN = 1300 -- studs from the camera a vehicle is drawn within
local WHEEL = "Tyre$" -- (and its Rim and Hub: the built vehicles' wheel pieces)

type Ride = {
	car: any, -- IslandTraffic's Car
	model: Model?, -- a game car (or bike)
	detail: any?,
	parts: { BasePart }?, -- a built one (tuk-tuk, bus): its parts, where each sits on it, which turn
	rests: { CFrame }?,
	wheels: { [number]: number }?, -- part index -> wheel radius
	roll: number,
	fig: any?, -- its driver or rider
	seat: any?,
	shown: boolean,
	lat: number,
}

local rides: { Ride } = {}
local folder: Folder? = nil

-- The bus and the tuk-tuks' real models (tools/servicecars). Until one's shapes have arrived it's
-- drawn from IslandTraffic's pieces.
local REAL: { [string]: string } = { bus = "svc:islandbus", tuktuk = "svc:tuktuk" }

-- Swaps a ride's pieces for its real model once that's in (all but the bus's sign).
local function dress(r: Ride)
	local id = REAL[r.car.kind.kind]
	if r.model or not r.parts or not id or not RealCar.ready({ [id] = true }) then
		return
	end
	-- (The tuk-tuk's three wheels are drawn on it; the four every model comes with are left off.)
	local m = RealCar.build({ model = id, color = Color3.fromHex(r.car.color), scale = 1, cf = HIDDEN, wheels = if id == "svc:tuktuk" then false else nil })
	if not m then
		return
	end
	m.Name = `island{r.car.kind.kind}`
	m:SetAttribute("Build", id) -- (whose wheels to roll)
	r.model, r.detail = m, CarDetail.track(m)
	m.Parent = folder
	local parts, rests = {}, {}
	for i, part in r.parts do
		if part.Name == "BusSign" then
			table.insert(parts, part)
			table.insert(rests, (r.rests :: { CFrame })[i])
		else
			part:Destroy()
		end
	end
	r.parts, r.rests, r.wheels = parts, rests, {}
end

local function quiet(part: BasePart)
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
end

-- A driver for a tuk-tuk or the bus: one of the townspeople, in a bright island shirt.
local SHIRTS = { "#ff8a5b", "#3fc1c9", "#ffd166", "#f78fb3", "#8bd17c" }
local function driver(i: number, parent: Instance): any
	local p = TownLife.person(`{i * 131}:islanddriver`, "", { 0, 0 })
	p.type = "walker"
	p.look.top = "tee"
	p.colors.shirt = SHIRTS[i % #SHIRTS + 1]
	p.look.skirt, p.look.body = nil, "blocky" -- (the seats' poses are fitted to its legs)
	local fig = TownLife.figure(p, parent)
	for _, x in fig.model:GetDescendants() do
		if x:IsA("BasePart") then
			quiet(x)
		end
	end
	return fig
end

-- Seats a driver or rider at `at` (the vehicle's pivot on the road), as client/WorldLife seats its
-- bikes' riders.
local function sit(fig: any, seat: any, at: CFrame, eye: Vector3, list: { BasePart }, cfs: { CFrame })
	local K = fig.k
	local HIP = 0.25
	local base = at * CFrame.new(seat.x or 0, seat.y - HIP * K, seat.z)
	local legs, arms = {}, {}
	for i, sd in { -1, 1 } do
		legs[i] = { seat.thigh, seat.knee }
		arms[i] = CFrame.Angles(seat.reach, 0, 0) * CFrame.Angles(0, 0, sd * seat.spread)
	end
	TownLife.pose(fig, base, { hip = HIP, lean = seat.lean, twist = 0, nod = -seat.lean * 0.7, look = 0, legs = legs, arms = arms }, eye, list, cfs)
end

-- ---- People and animals ---------------------------------------------------------------------------

local K = TownLife._K :: number -- studs per figure unit
local LEG = TownLife.LEG :: number
local PEOPLE_NEAR = 280 -- people drawn this close to the camera
-- Animals drawn this close, by kind.
local ANIMAL_NEAR = { crab = 140, turtle = 220, bird = 650, dolphin = 900, whale = 1600, fish = 170 }

type Folk = {
	one: any, -- IslandFolk's One
	fig: any,
	stride: number,
	shown: boolean,
	props: { BasePart }?, -- its board (moves with it) or towel / rod (placed once)
	rests: { CFrame }?,
	moves: boolean, -- its props move with it
	lip: { BasePart }?, -- a surfer's breaking wave
	lipRests: { CFrame }?,
	lipShown: boolean?,
}
type Beast = {
	a: any, -- IslandFolk's Animal
	parts: { { BasePart } }, -- one set for each (a fish school: each fish)
	rests: { CFrame },
	pieces: { any },
	model: string, -- which of shared/Animals it is
	shown: boolean,
}

local folk: { Folk } = {}
local beasts: { Beast } = {}

local function partsOf(pieces: { any }, parent: Instance): ({ BasePart }, { CFrame })
	local parts, rests = {}, {}
	for _, p in pieces do
		local part, cf = Farmland.make(p, CFrame.identity)
		quiet(part)
		part.CastShadow = false
		part.Parent = parent
		table.insert(parts, part)
		table.insert(rests, cf)
	end
	return parts, rests
end

local SUN_HAIR = { "short", "long", "ponytail", "bun", "cap", "curly", "buzz", "short" }
local HAIR_COLS = { "#3e2723", "#212121", "#6d4c41", "#fbc02d", "#bf360c", "#8d6e63" }
local SUN_SHIRTS = { "#ff6f61", "#4fc3f7", "#ffd54f", "#81c784", "#f48fb1", "#ffffff", "#ffb74d", "#9575cd" }
local function buildFolk(parent: Instance)
	local phone = Detail.low()
	for i, o in Folk.people() do
		-- (Phones: every other one.)
		if phone and i % 2 == 0 then
			continue
		end
		local p = TownLife.person(`{o.id * 7919}:islandfolk`, "", { 0, 0 })
		p.type = "walker"
		-- Always summer here (whatever the season back home): tees and polos, shorts, sun hair, no beanies.
		p.look.top = if o.id % 3 == 0 then "polo" elseif o.id % 5 == 0 then "stripe" else "tee"
		p.colors.shirt = SUN_SHIRTS[o.id % #SUN_SHIRTS + 1]
		p.look.hair = SUN_HAIR[o.id % #SUN_HAIR + 1]
		p.colors.hair = HAIR_COLS[(o.id * 7) % #HAIR_COLS + 1]
		p.look.shorts = o.kind ~= "walk" or o.id % 2 == 0
		local fig = TownLife.figure(p, parent)
		for _, x in fig.model:GetDescendants() do
			if x:IsA("BasePart") then
				quiet(x)
				x.CastShadow = false
			end
		end
		local f: Folk = { one = o, fig = fig, stride = o.id, shown = true, moves = false }
		if o.kind == "towel" then
			local parts, rests = partsOf(Folk.towel(o.color or "#ef5350"), parent)
			local at = CFrame.new(o.x, o.y, o.z) * CFrame.Angles(0, o.face, 0)
			for k, part in parts do
				part.CFrame = at * rests[k]
			end
			f.props = parts
		elseif o.kind == "stand" then
			local drop = o.y + 2.95 + 3.4 - Island.WATER
			local parts, rests = partsOf(Folk.rod(drop), parent)
			local at = CFrame.new(o.x, o.y, o.z) * CFrame.Angles(0, o.face, 0) * CFrame.new(0, 2.95, 1.3)
			for k, part in parts do
				part.CFrame = at * rests[k]
			end
			f.props = parts
		elseif o.kind == "surf" then
			local parts, rests = partsOf(Folk.board(o.id), parent)
			f.props, f.rests, f.moves = parts, rests, true
			f.lip, f.lipRests = partsOf(Sea.lip(), parent)
		end
		table.insert(folk, f)
	end
	for _, a in Folk.animals() do
		if phone and (a.kind == "bird" or a.kind == "fish") and a.id % 2 == 0 then
			continue
		end
		local pieces = Folk.pieces(a.look)
		local sets = {}
		local rests: { CFrame } = {}
		for _ = 1, (if a.kind == "fish" then a.n or 6 else 1) do
			local parts
			parts, rests = partsOf(pieces, parent)
			table.insert(sets, parts)
		end
		table.insert(beasts, { a = a, parts = sets, rests = rests, pieces = pieces, model = Folk.model(a.look), shown = true })
	end
end

local function hideLip(f: Folk, list: { BasePart }, cfs: { CFrame })
	if f.lipShown and f.lip then
		f.lipShown = false
		for _, part in f.lip do
			table.insert(list, part)
			table.insert(cfs, HIDDEN)
		end
	end
end

local LEGS_STRAIGHT = { { 0, 0 }, { 0, 0 } }

-- One person's pose this frame into the move lists.
local function drawFolk(f: Folk, t: number, dt: number, eye: Vector3, list: { BasePart }, cfs: { CFrame })
	local o = f.one
	local x, y, z, fx, fz, doing = Folk.at(o, t)
	local at = Vector3.new(x, y, z)
	if (at - eye).Magnitude > PEOPLE_NEAR then
		if f.shown then
			f.shown = false
			TownLife.hideFigure(f.fig, list, cfs)
			if f.moves and f.props then
				for _, part in f.props do
					table.insert(list, part)
					table.insert(cfs, HIDDEN)
				end
			end
			hideLip(f, list, cfs)
		end
		return
	end
	f.shown = true
	f.fig.shown = true
	local heading = math.atan2(fx, fz)
	local k = t + o.id
	local base: CFrame
	local pose: any
	if doing == "walk" then
		f.stride += o.speed * dt / K * 14
		local swing = math.sin(f.stride) * 0.55
		local legs, arms = {}, {}
		for i, sd in { -1, 1 } do
			legs[i] = { swing * sd, math.max(0, math.cos(f.stride) * sd) * 0.55 }
			arms[i] = CFrame.Angles(-swing * sd * 0.8, 0, 0) * CFrame.Angles(0, 0, sd * 0.1)
		end
		base = CFrame.new(at) * CFrame.Angles(0, heading, 0)
		pose = { hip = LEG + math.abs(math.cos(f.stride)) * 0.025, lean = 0.05, twist = swing * 0.12, nod = -0.03, look = -swing * 0.1, legs = legs, arms = arms }
	elseif doing == "stand" then
		-- Holding the rod out, now and then giving it a twitch, looking out at the bobber.
		local twitch = math.max(0, math.sin(k * 0.7)) ^ 12 * 0.25
		local arms = {}
		for i, sd in { -1, 1 } do
			arms[i] = CFrame.Angles(-1.0 - twitch, 0, 0) * CFrame.Angles(0, 0, -sd * 0.28)
		end
		base = CFrame.new(at) * CFrame.Angles(0, heading, 0)
		pose = { hip = LEG, lean = 0.04, twist = 0, nod = 0.12, look = math.sin(k * 0.3) * 0.15, legs = LEGS_STRAIGHT, arms = arms }
	elseif doing == "lie" then
		-- On their back on the towel, feet to the sea, one knee up, hands behind the head.
		base = CFrame.new(at) * CFrame.Angles(0, heading, 0) * CFrame.new(0, 0.32, 2.55) * CFrame.Angles(-math.pi / 2, 0, 0)
		local knee = if o.id % 2 == 0 then 0.7 else 0
		pose = {
			hip = LEG,
			lean = 0,
			twist = 0,
			nod = 0.15,
			look = math.sin(k * 0.2) * 0.2,
			legs = { { -knee, knee * 1.9 }, { 0, 0 } },
			arms = { CFrame.Angles(-2.7, 0, 0) * CFrame.Angles(0, 0, 0.5), CFrame.Angles(-2.7, 0, 0) * CFrame.Angles(0, 0, -0.5) },
		}
	elseif doing == "swim" or doing == "paddle" then
		-- Face down along the way they're going: crawl strokes (on a board: paddling both arms).
		local top = if doing == "paddle" then Island.WATER + 0.75 else Island.WATER - 0.35
		base = CFrame.new(x, top, z) * CFrame.Angles(0, heading, 0) * CFrame.new(0, 0, -2.4) * CFrame.Angles(1.45, 0, 0)
		local arms, legs = {}, {}
		for i, sd in { -1, 1 } do
			local stroke = if doing == "paddle" then k * 2.4 else k * 2.2 + i * math.pi
			arms[i] = CFrame.Angles(-(stroke % (2 * math.pi)), 0, 0) * CFrame.Angles(0, 0, sd * 0.15)
			local kick = if doing == "paddle" then 0.05 else math.sin(k * 6 + i * math.pi) * 0.3
			legs[i] = { kick, 0.1 }
		end
		pose = { hip = LEG, lean = 0, twist = 0, nod = -0.9, look = 0, legs = legs, arms = arms }
	else -- ride: standing sideways on the board, knees bent, arms out
		-- (Up on the wave's face.)
		base = CFrame.new(x, Island.WATER + 1.02, z) * CFrame.Angles(0, heading + math.pi / 2, 0)
		local sway = math.sin(k * 1.6) * 0.12
		pose = {
			hip = LEG * 0.82,
			lean = 0.22,
			twist = -0.5,
			nod = -0.1,
			look = -1.0,
			legs = { { -0.55, 1.0 }, { -0.55, 1.0 } },
			arms = { CFrame.Angles(0, 0, -1.25 + sway), CFrame.Angles(0, 0, 1.25 + sway) },
		}
	end
	TownLife.pose(f.fig, base, pose, eye, list, cfs)
	if f.moves and f.props and f.rests then
		-- The board under them, nose the way they're going (a little tipped up when riding).
		local bcf = CFrame.new(x, Island.WATER + (if doing == "ride" then 0.7 else 0.1), z) * CFrame.Angles(0, heading, 0) * CFrame.Angles(if doing == "ride" then -0.06 else 0, 0, 0)
		for i, part in f.props do
			table.insert(list, part)
			table.insert(cfs, bcf * f.rests[i])
		end
		-- Riding in: the wave breaking under them, its lip at the board's tail.
		if doing == "ride" and f.lip and f.lipRests then
			f.lipShown = true
			local wcf = CFrame.new(x, Island.WATER, z) * CFrame.Angles(0, heading, 0)
			for i, part in f.lip do
				table.insert(list, part)
				table.insert(cfs, wcf * f.lipRests[i])
			end
		else
			hideLip(f, list, cfs)
		end
	end
end

local function hideBeast(b: Beast, list: { BasePart }, cfs: { CFrame })
	if b.shown then
		b.shown = false
		for _, set in b.parts do
			for _, part in set do
				table.insert(list, part)
				table.insert(cfs, HIDDEN)
			end
		end
	end
end

-- How a beast's moving, for its beat (0 to 1, once a stroke or a step).
local function motion(b: Beast, t: number, i: number, beat: number): any
	local kind = b.a.kind
	local swing = math.sin(beat * 2 * math.pi)
	if kind == "bird" then
		return AnimalMeshes.flap(t, b.a.phase, if b.a.look == "pelican" then 0.9 else 1.6)
	elseif kind == "dolphin" then
		return { paddle = math.sin(t * 9) }
	elseif kind == "fish" then
		return { turn = math.sin(t * 7 + i * 1.9) * 0.16 }
	end
	return { paddle = swing }
end

local function drawBeast(b: Beast, t: number, eye: Vector3, list: { BasePart }, cfs: { CFrame })
	local a = b.a
	local reach = ANIMAL_NEAR[a.kind] or 300
	if (Vector3.new(a.x, a.y, a.z) - eye).Magnitude > reach + a.r + 300 then
		hideBeast(b, list, cfs)
		return
	end
	for i, set in b.parts do
		local x, y, z, fx, fz, pitch, beat, under = Folk.pose(a, t, i)
		if under or (Vector3.new(x, y, z) - eye).Magnitude > reach then
			for _, part in set do
				table.insert(list, part)
				table.insert(cfs, HIDDEN)
			end
			continue
		end
		b.shown = true
		local cf = CFrame.new(x, y, z) * CFrame.Angles(0, math.atan2(fx, fz), 0) * CFrame.Angles(-pitch, 0, 0)
		local bones = AnimalMeshes.bones(b.model, 1, motion(b, t, i, beat))
		for k, part in set do
			local p = b.pieces[k]
			table.insert(list, part)
			table.insert(cfs, cf * AnimalMeshes.moved(p, b.rests[k], bones) * AnimalMeshes.turnOf(p))
		end
	end
end

-- ---- The sea and the sky -------------------------------------------------------------------------

local FOAM_NEAR = 360 -- foam drawn this close to the camera
local FOAM_EVERY = 1 / 20 -- (its see-through-ness set 20 times a second)

type Foam = { p: any, swash: { BasePart }, rests: { CFrame }, out: BasePart, shown: boolean }
local foams: { Foam } = {}
local beamParts: { { anchor: BasePart, list: { Beam }, at: Vector3 } } = {}
local plume: ParticleEmitter? = nil
local foamClock = 0

local function buildSea(parent: Instance)
	local phone = Detail.low()
	for i, p in Sea.patches() do
		if phone and i % 2 == 0 then
			continue
		end
		local swash, rests = partsOf(Sea.patchPieces(i), parent)
		local outs = partsOf({ Sea.patchPieces(i + 1)[1] }, parent)
		table.insert(foams, { p = p, swash = swash, rests = rests, out = outs[1], shown = true })
	end
	-- The lighthouses' beams: two each, opposite ways, each a bright core inside softer, wider
	-- glows (soft edges, no hard line), turning slowly, only after dark.
	for _, l in Sea.lanterns() do
		local anchor = Instance.new("Part")
		anchor.Name = "LighthouseBeam"
		anchor.Size = Vector3.one
		anchor.Transparency = 1
		quiet(anchor)
		anchor.CastShadow = false
		anchor.CFrame = CFrame.new(l[1], l[2], l[3])
		anchor.Parent = parent
		local a0 = Instance.new("Attachment")
		a0.Parent = anchor
		local list = {}
		for _, way in { -1, 1 } do
			local a1 = Instance.new("Attachment")
			a1.Position = Vector3.new(0, -Sea.BEAM_LONG * 0.06, way * Sea.BEAM_LONG)
			a1.Parent = anchor
			for _, layer in { { 2.2, 26, 0.35 }, { 5, 60, 0.7 }, { 9, 110, 0.86 } } do
				local b = Instance.new("Beam")
				b.Attachment0 = a0
				b.Attachment1 = a1
				b.Width0 = layer[1]
				b.Width1 = layer[2]
				b.FaceCamera = true
				b.LightEmission = 1
				b.LightInfluence = 0
				b.Segments = 1
				b.Color = ColorSequence.new(Color3.fromHex("#ffe9b0"))
				b.Enabled = false
				b:SetAttribute("Clear", layer[3])
				b.Parent = anchor
				table.insert(list, b)
			end
		end
		table.insert(beamParts, { anchor = anchor, list = list, at = Vector3.new(l[1], l[2], l[3]) })
	end
	-- Mount Ember's smoke: soft grey puffs out of the crater, rising slow and drifting off.
	local px, py, pz = Sea.plume()
	local vent = Instance.new("Part")
	vent.Name = "EmberSmoke"
	vent.Size = Vector3.new(40, 1, 40)
	vent.Transparency = 1
	quiet(vent)
	vent.CastShadow = false
	vent.CFrame = CFrame.new(px, py, pz)
	vent.Parent = parent
	local e = Instance.new("ParticleEmitter")
	e.Name = "Smoke"
	e.Texture = "rbxasset://textures/particles/smoke_main.dds"
	e.Color = ColorSequence.new(Color3.fromHex("#d9d6d2"), Color3.fromHex("#a9a6a3"))
	e.LightEmission = 0
	e.LightInfluence = 1
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.12, 0.62), NumberSequenceKeypoint.new(0.6, 0.78), NumberSequenceKeypoint.new(1, 1) })
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 22), NumberSequenceKeypoint.new(1, 95) })
	e.Lifetime = NumberRange.new(16, 22)
	e.Rate = if phone then 1.2 else 2.4
	e.Speed = NumberRange.new(7, 11)
	e.SpreadAngle = Vector2.new(12, 12)
	e.Acceleration = Vector3.new(1.6, 0.4, 0.9) -- (a gentle sea breeze)
	e.Drag = 0.15
	e.RotSpeed = NumberRange.new(-6, 6)
	e.Rotation = NumberRange.new(0, 360)
	e.LockedToPart = false
	e.Enabled = false
	e.Parent = vent
	plume = e
end

local function hideSea(list: { BasePart }, cfs: { CFrame })
	for _, f in foams do
		if f.shown then
			f.shown = false
			for _, part in f.swash do
				table.insert(list, part)
				table.insert(cfs, HIDDEN)
			end
			table.insert(list, f.out)
			table.insert(cfs, HIDDEN)
		end
	end
	for _, b in beamParts do
		for _, x in b.list do
			x.Enabled = false
		end
	end
	if plume then
		plume.Enabled = false
	end
end

local function drawSea(t: number, dt: number, eye: Vector3, list: { BasePart }, cfs: { CFrame })
	foamClock -= dt
	local fade = foamClock <= 0
	if fade then
		foamClock = FOAM_EVERY
	end
	for _, f in foams do
		local p = f.p
		local dx, dz = p.x - eye.X, p.z - eye.Z
		if dx * dx + dz * dz > FOAM_NEAR * FOAM_NEAR then
			if f.shown then
				f.shown = false
				for _, part in f.swash do
					table.insert(list, part)
					table.insert(cfs, HIDDEN)
				end
				table.insert(list, f.out)
				table.insert(cfs, HIDDEN)
			end
			continue
		end
		f.shown = true
		local up, clear, out, outClear = Sea.foam(p, t)
		-- Lying flat on the sea, long along the beach (+x along it, +z up the sand).
		-- (+z of tangent x up points out to sea when the beach runs one way, up the sand the other.)
		local toSea = if p.sx * -p.tz + p.sz * p.tx > 0 then 1 else -1
		local base = CFrame.fromMatrix(Vector3.new(p.x, p.y + Sea.LIFT, p.z), Vector3.new(p.tx, 0, p.tz), Vector3.yAxis)
		local at = base * CFrame.new(0, Sea.foamY(p, up) - p.y - Sea.LIFT, -up * toSea)
		for i, part in f.swash do
			table.insert(list, part)
			table.insert(cfs, at * f.rests[i])
		end
		table.insert(list, f.out)
		table.insert(cfs, base * CFrame.new(0, -0.02, out * toSea))
		if fade then
			for _, part in f.swash do
				part.Transparency = clear
			end
			f.out.Transparency = outClear
		end
	end
	-- The beams after dark, turning.
	local night = clock.nightAmount(clock.dayPhase(ClockShift.now()))
	local lit = night > 0.15
	for _, b in beamParts do
		local turn = t * Sea.BEAM_TURN
		b.anchor.CFrame = CFrame.new(b.at) * CFrame.Angles(0, turn, 0)
		for _, x in b.list do
			if x.Enabled ~= lit then
				x.Enabled = lit
			end
			if lit and fade then
				local c = 1 - (1 - (x:GetAttribute("Clear") :: number)) * math.min(1, (night - 0.15) / 0.35)
				x.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, c), NumberSequenceKeypoint.new(0.7, 1 - (1 - c) * 0.5), NumberSequenceKeypoint.new(1, 1) })
			end
		end
	end
	if plume and not plume.Enabled then
		plume.Enabled = true
	end
end

local function build()
	local f = Instance.new("Folder")
	f.Name = "IslandLife"
	f.Parent = workspace
	folder = f
	for i, car in Traffic.fleet(Detail.low()) do
		local k = car.kind
		local r: Ride = { car = car, roll = 0, shown = true, lat = car.lat }
		local pieces = Traffic.pieces(k, car.color)
		if pieces then
			local m = Instance.new("Model")
			m.Name = `island{k.kind}{i}`
			local parts, rests, wheels = {}, {}, {}
			for _, p in pieces do
				local part, cf = Farmland.make(p, CFrame.identity)
				quiet(part)
				part.Parent = m
				table.insert(parts, part)
				table.insert(rests, cf)
				if string.match(p.n, WHEEL) or string.match(p.n, "Rim$") or string.match(p.n, "Hub$") then
					-- (Spare wheels hang still.)
					if not string.match(p.n, "Spare") then
						wheels[#parts] = p.y
					end
				end
			end
			m.Parent = f
			r.parts, r.rests, r.wheels = parts, rests, wheels
			r.seat = Traffic.SEATS[k.kind]
			r.fig = driver(i, f)
		else
			local id = k.model :: string
			local seat = if k.kind == "scooter" then WorldLife.bikeSeat("scooter") else nil
			local build = if seat and Builder.has(`bike:{id}`) then `bike:{id}` else id
			local m, detail = WorldLife.trafficCar(build, car.color)
			if not m then
				continue
			end
			m.Name = `island{id}{i}`
			m:PivotTo(HIDDEN)
			m.Parent = f
			r.model, r.detail = m, detail
			if seat and build ~= id then
				r.seat = seat
				r.fig = WorldLife.rider(car.color)
			end
		end
		table.insert(rides, r)
	end
	buildFolk(f)
	buildSea(f)
end

-- Everyone standing or driving on the road: the traffic stops for them.
local function blocks(): { any }
	local out = {}
	for _, p in Players:GetPlayers() do
		local ch = p.Character
		local root = ch and ch:FindFirstChild("HumanoidRootPart") :: BasePart?
		local hum = ch and ch:FindFirstChildOfClass("Humanoid")
		if root and Island.inBox(root.Position.X, root.Position.Z) then
			-- (In a car they take a car's room.)
			local seated = hum ~= nil and hum.SeatPart ~= nil
			local b = Traffic.blockAt(root.Position.X, root.Position.Z, if seated then 7 else 2.5)
			if b then
				table.insert(out, b)
			end
		end
	end
	return out
end

local function hideAll(list: { BasePart }, cfs: { CFrame })
	for _, f in folk do
		if f.shown then
			f.shown = false
			TownLife.hideFigure(f.fig, list, cfs)
			if f.moves and f.props then
				for _, part in f.props do
					table.insert(list, part)
					table.insert(cfs, HIDDEN)
				end
			end
			hideLip(f, list, cfs)
		end
	end
	for _, b in beasts do
		hideBeast(b, list, cfs)
	end
	hideSea(list, cfs)
	for _, r in rides do
		if r.shown then
			r.shown = false
			if r.model then
				r.model:PivotTo(HIDDEN)
			end
			if r.parts then
				for _, part in r.parts do
					table.insert(list, part)
					table.insert(cfs, HIDDEN)
				end
			end
			if r.fig then
				TownLife.hideFigure(r.fig, list, cfs)
			end
		end
	end
end

-- One frame of it (rawDt seconds); `eye` the camera's position (default: the current camera's).
-- Returned by IslandLife.attach for client/IslandLife.start and the emulator
-- (tools/emulate/islandlife.luau).
function IslandLife.attach(): (rawDt: number, eye: Vector3?) -> ()
	local away = true
	return function(rawDt: number, eyeAt: Vector3?)
		local on = player:GetAttribute("OnIsland") == true
		local list, cfs = {}, {}
		if not on then
			if not away then
				away = true
				hideAll(list, cfs)
				if #list > 0 then
					workspace:BulkMoveTo(list, cfs, Enum.BulkMoveMode.FireCFrameChanged)
				end
			end
			return
		end
		away = false
		if not folder then
			build()
		end
		local dt = math.min(rawDt, 0.1)
		local cars = {}
		for _, r in rides do
			table.insert(cars, r.car)
		end
		Traffic.step(cars, blocks(), dt)
		local cam = workspace.CurrentCamera
		local eye = eyeAt or (if cam then cam.CFrame.Position else Vector3.zero)
		for _, r in rides do
			local c = r.car
			local rate = (c.lat - r.lat) / dt
			r.lat = c.lat
			local x, y, z, fx, fz, pitch = Traffic.pose(c, rate)
			local at = Vector3.new(x, y, z)
			local far = (at - eye).Magnitude
			if far > SHOWN then
				if r.shown then
					r.shown = false
					if r.model then
						r.model:PivotTo(HIDDEN)
					end
					if r.parts then
						for _, part in r.parts do
							table.insert(list, part)
							table.insert(cfs, HIDDEN)
						end
					end
					if r.fig then
						TownLife.hideFigure(r.fig, list, cfs)
					end
				end
				continue
			end
			r.shown = true
			-- (The models face +z.)
			local cf = CFrame.new(at) * CFrame.Angles(0, math.atan2(fx, fz), 0) * CFrame.Angles(-pitch, 0, 0)
			dress(r)
			if r.model then
				r.model:PivotTo(cf)
				if r.detail then
					CarDetail.lod(r.detail, far)
					CarDetail.wheels(r.detail, cf, dt)
				end
			end
			if r.parts and r.rests then
				local wheels = r.wheels or {}
				r.roll += c.v * dt
				for i, part in r.parts do
					local rest = r.rests[i]
					local rad = wheels[i]
					if rad then
						rest *= CFrame.Angles(r.roll / rad, 0, 0)
					end
					table.insert(list, part)
					table.insert(cfs, cf * rest)
				end
			end
			if r.fig and r.seat then
				sit(r.fig, r.seat, cf, eye, list, cfs)
			end
		end
		local t = IslandLife._clock()
		for _, f in folk do
			drawFolk(f, t, dt, eye, list, cfs)
		end
		for _, b in beasts do
			drawBeast(b, t, eye, list, cfs)
		end
		drawSea(t, dt, eye, list, cfs)
		if #list > 0 then
			workspace:BulkMoveTo(list, cfs, Enum.BulkMoveMode.FireCFrameChanged)
		end
	end
end

-- The traffic, people and animals now (for the emulator's checks).
function IslandLife._rides(): { Ride }
	return rides
end
function IslandLife._folk(): ({ Folk }, { Beast })
	return folk, beasts
end
function IslandLife._sea(): ({ Foam }, { any }, ParticleEmitter?)
	return foams, beamParts, plume
end

function IslandLife.start()
	local step = IslandLife.attach()
	-- The island's sounds while you're on it: soft waves, gulls, a far-off steel drum and its own
	-- tune in place of the game's music (client/PlaceSounds' "island").
	pcall(function()
		local PlaceSounds = require(script.Parent:WaitForChild("PlaceSounds")) :: any
		PlaceSounds.place("island", function(_p: Vector3): number
			return if player:GetAttribute("OnIsland") == true then 1 else 0
		end)
	end)
	RunService.Heartbeat:Connect(function(dt: number)
		step(dt)
	end)
end

return IslandLife
