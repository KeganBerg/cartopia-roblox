--!strict
-- The town's life, as the web game's TownCars.tsx and Townspeople.tsx draw it: the player's cars
-- driving round their roads (the web's traffic sim, converted: Shared.Game.scene_traffic_sim), the
-- traffic lights and stop signs at junctions, and townspeople who live in the houses and walk the
-- sidewalks (walkGraph) to the shops, parks and showroom and back, crossing at the zebras.
--
-- It all runs here on the client, for this player's town only, like the countryside: it never
-- changes the game. The cars are the server's own car models (TownView), moved and resized here.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Game = Shared:WaitForChild("Game")
local Catalog = require(Shared:WaitForChild("Models"):WaitForChild("Catalog")) :: any
local Builder = require(Shared:WaitForChild("Models"):WaitForChild("Builder")) :: any
local CarDetail = require(script.Parent:WaitForChild("CarDetail"))
local Crashes = require(script.Parent:WaitForChild("Crashes"))
local InView = require(script.Parent:WaitForChild("InView"))
local Dogs = require(script.Parent:WaitForChild("Dogs"))
local lualib = require(Game:WaitForChild("lualib_bundle")) :: any
local data = require(Game:WaitForChild("data")) :: any
local placement = require(Game:WaitForChild("placement")) :: any
local TownLink = require(Shared:WaitForChild("TownLink")) :: any
local IceCave = require(Shared:WaitForChild("IceCave")) :: any
local Cove = require(Shared:WaitForChild("Cove")) :: any
local clock = require(Game:WaitForChild("clock")) :: any
-- The real date's season (scene/season.ts SEASON), as SeasonLook paints the town: beanies in winter.
local WINTER = (require(Game:WaitForChild("scene_season")) :: any).SEASON == "winter"
local trafficLevel = require(Game:WaitForChild("traffic")) :: any
local meet = require(Game:WaitForChild("meet")) :: any
local sim = require(Game:WaitForChild("scene_traffic_sim")) :: any
local layout = require(Game:WaitForChild("scene_traffic_layout")) :: any
local grid = require(Game:WaitForChild("scene_grid")) :: any
local walk = require(Game:WaitForChild("walkGraph")) :: any
local PeopleMotion = require(script.Parent:WaitForChild("PeopleMotion"))
local AvatarMeshes = require(script.Parent:WaitForChild("AvatarMeshes")) :: any
local AvatarShapes = require(Shared:WaitForChild("AvatarShapes")) :: any
local LowBench = require(Shared:WaitForChild("LowBench")) :: any
local Faces = require(Shared:WaitForChild("AvatarFaces")) :: any
-- (Uploaded pictures are decals: Pictures swaps in the image inside once the server finds it.)
local Pictures = require(Shared:WaitForChild("Pictures")) :: any
local Thought = require(script.Parent:WaitForChild("Thought"))
local Away = require(script.Parent.Away)
local ClockShift = require(script.Parent.ClockShift)

local TownLife = {}

local S = Catalog.SCALE -- studs per web unit
local TILE = data.TILE

-- Buses run the school routes (TownCars.tsx SCHOOLS); beaters under LOW_PI live at the trailers.
local SCHOOLS = { "school", "highschool", "university" }
local MAX_VISIBLE = 30
local LOW_PI = 40

local function map(t: { [string]: any }): any
	local m = lualib.__TS__New(lualib.Map)
	for k, v in t do
		m:set(k, v)
	end
	return m
end

---------------------------------------------------------------------------------------------------
-- Traffic: one sim for the town, stepped every frame (TownCars.tsx).

local traffic = lualib.__TS__New(sim.Traffic)
-- The middle of the town the traffic drives in (set by attach).
local townOrigin: Vector3? = nil
-- How far the town's land reaches from its middle (server/World TOWN).
local TOWN_REACH = 560
-- With the camera this far (studs) past the town's edge nobody in it is more than a pixel or two, and
-- its cars aren't even sent to this player: nothing's moved but the traffic's own clock, now and then,
-- so cars taken and given back still find their place.
local AWAY = 1700
local AWAY_EVERY = 0.5
-- How far round a person (with their dog) and a car the screen is checked for them.
local PERSON_R = 6 + InView.SHADOW
local CAR_R = 22 + InView.SHADOW
-- Cars this near the camera are always moved, seen or not: the player's car can run into them
-- (client/Crashes) and the player can walk up and get in.
local CAR_NEAR = 200
-- The quickest a townsperson's hand or foot moves (studs a second), and how often one that's out of
-- view goes on with their day.
local LIMB_SPEED = 12
local UNSEEN = 0.1
traffic.walkers = walk.pedestrianCrossings

-- The cars it drives, by uid: the scale each is drawn at (townCarSize.ts).
local scaleOf: { [string]: number } = {}

local townKey = ""
local carsKey = ""
local homesKey = ""

-- Cars taken off the road by the player (driving it, or just left where they parked it).
local taken: { [string]: boolean } = {}

-- A visitor's cars (client/VisitorCar), in the same traffic as the town's, ahead of them and on
-- top of the usual cap (TownCars.tsx), so everyone gives way to everyone at the junctions.
local guests: { any } = {}

-- The cars on show at the Car Meet (game/meet.ts showcaseOf: the picks, else the three best):
-- always out on the road, ahead of the rest, with a turning gold star over each (TownCars.tsx
-- ShowcaseStars).
local stars: { string } = {}
local STAR_GAP = 5.4 -- studs from the roof to the star's middle
local STAR_GROW = 0.6 -- how much bigger it's drawn from 520 studs off than from 200 and nearer
local STAR_LEAN = math.rad(40) -- the most it leans back towards a camera above it

-- The town's roads for its traffic: in the shared world with the lane out to the world's roads
-- (shared/TownLink) too, so the town's cars use it and give way where it joins.
local function drivenRoads(save: any): { string }
	local roads = save.roads or {}
	if not townOrigin or not workspace:FindFirstChild("World") then
		return roads
	end
	local o = townOrigin :: Vector3
	local lane = TownLink.tiles(o.X, o.Z, roads, TownLink.blockedOf(save.buildings or {}, data.buildingDef))
	if #lane == 0 then
		return roads
	end
	local all = table.clone(roads)
	for _, k in lane do
		table.insert(all, k)
	end
	return all
end

local function updateTraffic(save: any)
	local roads = drivenRoads(save)
	local buildings = save.buildings or {}
	local parts = {}
	for _, b in buildings do
		table.insert(parts, `{b.uid}:{b.def}:{b.x}:{b.z}:{b.rot or "-"}`)
	end
	local key = table.concat(roads, ";") .. "|" .. table.concat(parts, ";")
	local moved = key ~= townKey
	if moved then
		townKey = key
		traffic:setTown(roads, buildings, placement.turnOf)
	end
	local cars = save.cars or {}
	local pace = trafficLevel.townTraffic(save).pace
	local pis: { [string]: number } = {}
	local order = {}
	for _, c in cars do
		pis[c.uid] = data.performance(data.carDef(c.model), c.upgrades, c.mods)
		table.insert(order, c)
	end
	table.sort(order, function(a, b)
		return pis[a.uid] < pis[b.uid]
	end)
	local slow: { [string]: boolean } = {}
	for i = 1, math.ceil(#cars / 3) do
		slow[order[i].uid] = true
	end
	local specs = {}
	local sig = {}
	for _, g in guests do
		table.insert(specs, g)
		table.insert(sig, `{g.uid}:{g.cruise}`)
	end
	stars = {}
	local ordered = {}
	for _, c in meet.showcaseOf(cars, save.showcase) do
		-- (No star in the tutorial: a new player's one car isn't picked to show off yet.)
		if (save.tutorial or 99) >= 99 then
			table.insert(stars, c.uid)
		end
		table.insert(ordered, c)
	end
	for _, c in cars do
		if not table.find(ordered, c) then
			table.insert(ordered, c)
		end
	end
	table.insert(sig, "*" .. table.concat(stars, ","))
	for _, c in ordered do
		if taken[c.uid] then
			continue
		end
		local def = data.carDef(c.model)
		local size = (Catalog.TOWN_SIZE or {})[c.model] or { 0.8, 0.45, 0.8 }
		scaleOf[c.uid] = size[3]
		local stalled = (c.flat or c.lowFuel) and true or false
		table.insert(specs, {
			uid = c.uid,
			len = size[1],
			wid = size[2],
			cruise = (1.1 + pis[c.uid] / 45) * pace,
			stalled = stalled,
			low = pis[c.uid] < LOW_PI or slow[c.uid] == true,
			favors = if def.body == "bus" then SCHOOLS else nil,
		})
		table.insert(sig, `{c.uid}:{c.model}:{pis[c.uid]}:{stalled}`)
	end
	local max = math.min(MAX_VISIBLE, math.max(3, math.floor(#roads * 0.5))) + #guests
	for uid in taken do
		table.insert(sig, `-{uid}`)
	end
	local ck = table.concat(sig, ";") .. `|{pace}|{max}`
	if moved or ck ~= carsKey then
		carsKey = ck
		-- The sim keeps the stalled cars, then the first ones given, up to max; its sort here
		-- isn't stable, so the cut is made first (stalled, then in order: the cars on show lead).
		local kept = {}
		for pass = 1, 2 do
			for _, sp in specs do
				if #kept < max and (sp.stalled == true) == (pass == 1) then
					table.insert(kept, sp)
				end
			end
		end
		traffic:setCars(kept, max)
	end
	local homes = {}
	local hk = {}
	for _, b in buildings do
		if b.car then
			homes[b.car] = b.uid
			table.insert(hk, `{b.car}>{b.uid}`)
		end
	end
	local h = table.concat(hk, ",")
	if h ~= homesKey then
		homesKey = h
		traffic.homes = map(homes)
	end
end

-- May people cross on tile `tile` at its edge facing `side` (live.ts crossingSignal)? "walk" while
-- the cars heading into the junction from that road have a red light, "wait" otherwise, nil where
-- there are no lights.
local D = { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }
local function crossingSignal(tile: string, side: number): string?
	local tiles = traffic.net.layout.tiles
	local t = tiles:get(tile)
	if not t then
		return nil
	end
	local j = tiles:get(`{t.x + D[side + 1][1]},{t.z + D[side + 1][2]}`)
	local c = if j and j.cluster >= 0 then traffic.net.layout.clusters[j.cluster + 1] else nil
	if not c or not c.signal then
		return nil
	end
	if traffic:lightOf(c.id, side) == "red" then
		return "walk"
	end
	traffic:wantWalk(c.id, side)
	return "wait"
end

---------------------------------------------------------------------------------------------------
-- Traffic lights and stop signs at the junctions (TownCars.tsx TrafficSignals).

local function part(parent: Instance, shape: Enum.PartType?, size: Vector3, cf: CFrame, color: string, material: Enum.Material?): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = false
	if shape then
		p.Shape = shape
	end
	p.Size = size
	p.CFrame = cf
	p.Color = Color3.fromHex(color)
	p.Material = material or Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

-- A cylinder standing up (Roblox's run along x), `d` across and `h` tall, its middle at `cf`.
local UP = CFrame.Angles(0, 0, math.pi / 2)
local function post(parent: Instance, d: number, h: number, cf: CFrame, color: string): Part
	return part(parent, Enum.PartType.Cylinder, Vector3.new(h, d, d) * S, cf * UP, color)
end

local LIT = { red = "#f44336", yellow = "#ffb300", green = "#4caf50" }
local ORDER = { "red", "yellow", "green" }
local DARK = Color3.fromHex("#3a3a3a")

type Lamp = { part: Part, cluster: number, heading: number, look: string }
local signalsKey = ""
local signals: Folder? = nil
local lamps: { Lamp } = {}

local function drawSignals(origin: Vector3, roads: { string })
	local key = table.concat(roads, ";")
	if key == signalsKey then
		return
	end
	signalsKey = key
	if signals then
		signals:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = "TrafficSignals"
	signals = folder
	table.clear(lamps)
	local lay = layout.layoutRoads(roads)
	for _, c in lay.clusters do
		for _, e in c.entries do
			if not c.signal and not e.stop then
				continue
			end
			local from = lay.tiles:get(e.from)
			local w = grid.toWorld(from.x, from.z)
			local dir = grid.DIRS[e.heading + 1]
			local dx, dz = dir[1], dir[2]
			local rx, rz = -dz, dx
			local along = TILE / 2 - 0.3
			local side = TILE / 2 - 0.16
			local x, z = w[1] + dx * along + rx * side, w[2] + dz * along + rz * side
			local at = CFrame.new(origin + Vector3.new(x, 0, z) * S) * CFrame.Angles(0, math.atan2(-dx, -dz), 0)
			local function local_(lx: number, ly: number, lz: number): CFrame
				return at * CFrame.new(lx * S, ly * S, lz * S)
			end
			if not c.signal then
				-- Stop sign: pole, base, the octagon's white rim and red face, and its white bar.
				post(folder, 0.06, 1.2, local_(0, 0.6, 0), "#9e9e9e")
				post(folder, 0.11, 0.03, local_(0, 0.015, 0), "#9e9e9e")
				local face = local_(0, 1.15, 0) * CFrame.Angles(0, math.pi / 2, 0)
				part(folder, Enum.PartType.Cylinder, Vector3.new(0.02, 0.48, 0.48) * S, face * CFrame.new(-0.03 * S, 0, 0), "#fafafa")
				part(folder, Enum.PartType.Cylinder, Vector3.new(0.01, 0.43, 0.43) * S, face * CFrame.new(-0.042 * S, 0, 0), "#c62828")
				part(folder, nil, Vector3.new(0.24, 0.06, 0.005) * S, local_(0, 1.15, 0.05), "#fafafa")
				-- (Its back: bare metal, and two brackets round the pole.)
				part(folder, Enum.PartType.Cylinder, Vector3.new(0.006, 0.46, 0.46) * S, face * CFrame.new(-0.018 * S, 0, 0), "#a9b3b8", Enum.Material.Metal)
				for _, y in { 1.05, 1.25 } do
					part(folder, nil, Vector3.new(0.3, 0.035, 0.025) * S, local_(0, y, 0.004), "#67777f", Enum.Material.Metal)
				end
			else
				-- Light: pole and base, the arm out over the road and the housing hung from it.
				post(folder, 0.07, 1.5, local_(0, 0.75, 0), "#37474f")
				post(folder, 0.13, 0.1, local_(0, 0.05, 0), "#37474f")
				part(folder, nil, Vector3.new(0.5, 0.04, 0.04) * S, local_(-0.25, 1.46, 0), "#37474f")
				part(folder, nil, Vector3.new(0.17, 0.46, 0.12) * S, local_(-0.44, 1.2, 0), "#263238")
				for k = 0, 2 do
					for _, f in { 1, -1 } do
						local lamp = part(folder, Enum.PartType.Ball, Vector3.one * 0.116 * S, local_(-0.44, 1.2 + 0.145 - k * 0.145, f * 0.05), "#3a3a3a")
						lamp.Name = ORDER[k + 1]
						table.insert(lamps, { part = lamp, cluster = c.id, heading = e.heading, look = "" })
					end
				end
			end
		end
	end
	folder.Parent = workspace
end

local function stepSignals()
	for _, l in lamps do
		local now = traffic:lightOf(l.cluster, l.heading)
		if now ~= l.look then
			l.look = now
			local on = l.part.Name == now
			l.part.Color = if on then Color3.fromHex(LIT[now]) else DARK
			l.part.Material = if on then Enum.Material.Neon else Enum.Material.SmoothPlastic
		end
	end
end

---------------------------------------------------------------------------------------------------
-- Townspeople (Townspeople.tsx): residents of the houses, a few more as the town levels up.

local PERSON = { scale = 1.3, leg = 0.24 }
local LEG = PERSON.leg
-- Figures are drawn at a Roblox character's height (about 5.3 studs) rather than the web's 1.3x
-- scale, which would make them nearly twice the player's size. A figure is 0.69 model units tall
-- (shoes to hair); FIT is how much smaller than the web's scale that is, for the dogs too.
local K = 5.3 / 0.69 -- studs per model unit of a figure
local FIT = K / (PERSON.scale * S)
local SHIRTS = { "#e53935", "#1e88e5", "#fdd835", "#43a047", "#8e24aa", "#ff7043", "#fafafa", "#26c6da", "#ec407a", "#5c6bc0" }
local PANTS = { "#37474f", "#1565c0", "#5d4037", "#212121", "#78909c", "#283593" }
local SKIN = { "#f5d0b5", "#e0ac8a", "#c68863", "#8d5a3b", "#5c3a24", "#f1c27d" }
local HAIR = { "#3e2723", "#212121", "#6d4c41", "#fbc02d", "#bf360c", "#9e9e9e" }
local BEANIES = { "#d32f2f", "#1976d2", "#388e3c", "#fbc02d", "#7b1fa2" }
-- What they wear (the web draws one shirt over trousers; here there's more to see up close).
local JACKETS = { "#455a64", "#6d4c41", "#1a237e", "#2e7d32", "#c62828", "#37474f", "#f9a825" }
local SHOES = { "#2b2b2b", "#fafafa", "#5d4037", "#c62828", "#1565c0", "#2b2b2b" }
local HATS = { "#d32f2f", "#1976d2", "#212121", "#fbc02d", "#2e7d32", "#fafafa" }
local TOPS = { "tee", "tee", "stripe", "jacket", "hoodie", "polo", "jacket", "hoodie" }
local HAIRDOS = { "short", "spiky", "short", "curly", "cap", "buzz", "short", "spiky" }
local HER_HAIRDOS = { "long", "ponytail", "braids", "bun", "long", "curly", "cap", "ponytail" }
-- Now and then the bright yellow of a brand-new Roblox avatar, in its blue top and green trousers.
local CLASSIC = { skin = "#f5cd30", shirt = "#1e6fd0", pants = "#5aa83c" }
local DOG_SIZES = { 0.94, 0.97, 1, 1.03, 1.06 } -- (within its breed: client/Dogs has the breeds)
local LEASHES = { "#d32f2f", "#1565c0", "#2e7d32", "#00897b", "#f9a825", "#6a1b9a" }
local NAMES = { "Alex", "Sam", "Jordan", "Riley", "Casey", "Morgan", "Taylor", "Jamie", "Quinn", "Avery", "Rowan", "Skyler", "Drew", "Kai", "Robin", "Charlie", "Frankie", "Jesse", "Remy", "Sage" }
local DOGS = { "Biscuit", "Rocket", "Pepper", "Daisy", "Turbo", "Maple", "Nugget", "Scout" }

-- Where to stand at each decoration, how long to linger, which make a park, and the seats.
local SPOT: { [string]: number } = {
	bench = 0.06, fountain = 0.98, flowers = 0.86, tree = 0.5, palm = 0.5, statue = 0.78, lamp = 0.45, billboard = 0.7,
	pine = 0.7, picnic = 0.45, busstop = -0.22, hotdog = 0.5, flagpole = 0.6, gazebo = 0.25, clocktower = 0.8,
	pumpkins = 0.6, scarecrow = 0.55, graves = 0.65, deadtree = 0.6, court = 0.6, cauldron = 0.6, jacklamp = 0.5,
}
local LINGER: { [string]: { number } } = {
	bench = { 10, 24 }, fountain = { 5, 12 }, statue = { 4, 9 }, pond = { 6, 14 },
	picnic = { 12, 26 }, busstop = { 8, 18 }, hotdog = { 4, 8 }, gazebo = { 8, 18 }, playground = { 10, 22 }, clocktower = { 4, 9 },
	dogpark = { 10, 22 }, skatepark = { 8, 18 }, koi = { 8, 16 }, garden = { 10, 20 },
	pumpkins = { 5, 12 }, graves = { 4, 9 }, court = { 10, 22 }, tennis = { 10, 22 }, cornmaze = { 8, 18 }, cauldron = { 4, 9 },
}
local function set(list: { string }): { [string]: boolean }
	local s = {}
	for _, k in list do
		s[k] = true
	end
	return s
end
local PARKS = set({ "bench", "fountain", "flowers", "tree", "palm", "statue", "pond", "pine", "picnic", "busstop", "hotdog", "flagpole", "gazebo", "clocktower", "pumpkins", "scarecrow", "graves", "deadtree", "court", "cauldron", "jacklamp" })
local BIG_PARKS = set({ "pond", "playground", "dogpark", "skatepark", "koi", "garden", "tennis", "cornmaze" })
local SEATS: { [string]: string } = { bench = "back", busstop = "out", picnic = "in" }
local FRONT_DOOR = set({ "busstop", "gazebo" })
-- Food is the big draw (Townspeople.tsx ITEMS): those shops go in the list twice.
local FOOD = set({ "pizza", "coffee", "burger", "icecream", "bakery", "donut", "taco", "sushi", "diner", "hotdog", "juice", "bbq", "noodles", "cafe" })

local function seatFacing(seat: string, turn: number): number
	return if seat == "back" then (turn + 2) % 4 else turn
end

local function rand(a: number, b: number): number
	return a + math.random() * (b - a)
end
local function pick<T>(xs: { T }): T
	return xs[math.random(1, #xs)]
end
local function hash(s: string): number
	local h = 0
	for i = 1, #s do
		h = (h * 31 + string.byte(s, i)) % 4294967296
		if h >= 2147483648 then
			h -= 4294967296
		end
	end
	return math.abs(h)
end

type Pt = { number }
type Dest = { kind: string, key: string, def: string }
type Bit = { part: BasePart, bone: number, off: CFrame, near: boolean, foot: boolean?, fore: boolean? }
-- (sx ... front: the body style's joints, see Frame; own: how many of its bits figure() made.)
type Figure = { model: Model, bits: { Bit }, dog: Dogs.Dog?, shown: boolean, near: boolean, k: number, human: boolean, skirt: boolean, at: CFrame?, how: any, own: number, sx: number, sy: number, hx: number, neck: number, thigh: number, shin: number, ankle: number, front: number, still: boolean?, last: { CFrame }?, elbows: boolean?, fores: { [number]: CFrame }?, motion: any, seed: number? }
-- How a figure stands (see pose()): hips and head (figure units and radians), each leg's swing
-- and knee bend, and each arm's turn at the shoulder (left, then right). The rest are for moves made
-- in Blender (client/PeopleMotion): hips to one side, the body's and head's tip that way, how far
-- each elbow bends, how each shoe is tilted (toe down), and exact, that the legs are this body
-- style's own.
export type Pose = { hip: number, lean: number, twist: number, nod: number, look: number, legs: { { number } }, arms: { CFrame }, flat: boolean?, sway: number?, roll: number?, tilt: number?, elbows: { number }?, feet: { number }?, yaw: { number }?, exact: boolean? }
type Person = {
	leg: { any }?, -- the step it's on its way to, and where it set off for it from
	aside: number?, -- how far to the right of that line it's walking, to get by someone (studs)
	id: string,
	type: string,
	name: string,
	dogName: string,
	dogPos: Pt,
	dogHeading: number,
	dogSize: number,
	dogKind: number, -- which breed and coat (Dogs.pick)
	home: string,
	at: string,
	pos: Pt,
	heading: number,
	face: number?,
	speed: number,
	v: number?, -- how fast they're going now, studs a second (nil: standing)
	left: number?, -- how much they've still to turn, stood still (radians)
	stride: number,
	state: string,
	sit: boolean,
	timer: number,
	waited: number,
	steps: { any },
	si: number,
	crossing: string?,
	dest: Dest?,
	outings: number,
	colors: { shirt: string, pants: string, skin: string, hair: string },
	look: { top: string, hair: string, shorts: boolean, coat: string, trim: string, shoes: string, hat: string, body: string, woman: boolean, skirt: string?, plain: boolean?, keep: boolean? },
	queue: string?, -- the club whose line they're standing in
	fig: Figure?,
	owed: number?, -- seconds since they last moved (see attach's step)
	drawnAt: Vector3?, -- where they were last drawn
	-- How big the figure is drawn, 1 for a grown-up (CampusLife's schoolkids are smaller).
	size: number?,
}

local inLine: (p: any, dt: number) -> ()
local followThought: (list: { any }) -> ()

local function nodePos(n: any): Pt
	return if n.kind == "v" then n.pos else n.center
end

local function person(id: string, home: string, pos: Pt): Person
	local h = hash(id)
	-- (A second roll for the body, so it isn't tied to the rolls below.)
	local h2 = bit32.bxor(h, bit32.rshift(h, 13)) * 1103515 % 4294967296
	h2 = bit32.bxor(h2, bit32.rshift(h2, 16))
	local human = h2 % 2 == 0
	local woman = (h2 // 2) % 2 == 0
	local classic = not human and (h2 // 4) % 12 == 0
	local beanie = WINTER and (h2 // 64) % 3 == 0
	local skirt = if woman and (h2 // 256) % 5 < 2 then (if (h2 // 2048) % 2 == 0 then "dress" else "skirt") else nil
	local kind = if h % 6 == 0 then "jogger" elseif h % 6 == 1 then "dog" else "walker"
	return {
		id = id,
		type = kind,
		name = NAMES[(h // 16) % #NAMES + 1],
		dogName = DOGS[(h // 128) % #DOGS + 1],
		dogPos = { pos[1], pos[2] },
		dogHeading = 0,
		dogSize = DOG_SIZES[(h // 8192) % #DOG_SIZES + 1],
		dogKind = h // 6,
		home = home,
		at = `b{home}`,
		pos = { pos[1], pos[2] },
		heading = 0,
		face = nil,
		speed = if kind == "jogger" then rand(1.5, 1.8) else rand(0.65, 0.9),
		stride = rand(0, 6),
		state = "inside",
		sit = false,
		timer = rand(0.5, 10),
		waited = 0,
		steps = {},
		si = 1,
		crossing = nil,
		dest = nil,
		outings = 0,
		colors = {
			shirt = if classic then CLASSIC.shirt else SHIRTS[h % #SHIRTS + 1],
			pants = if classic then CLASSIC.pants else PANTS[(h // 8) % #PANTS + 1],
			skin = if classic then CLASSIC.skin else SKIN[(h // 64) % #SKIN + 1],
			hair = (if beanie then BEANIES else HAIR)[(h // 512) % 5 + 1],
		},
		look = {
			top = if kind == "jogger" then "tee" else TOPS[(h // 4096) % #TOPS + 1],
			hair = if beanie then "beanie" else (if woman then HER_HAIRDOS else HAIRDOS)[(h // 32768) % #HAIRDOS + 1],
			shorts = not WINTER and (kind == "jogger" or (h // 262144) % 4 == 0),
			coat = JACKETS[(h // 1048576) % #JACKETS + 1],
			trim = if (h // 4194304) % 2 == 0 then "#fafafa" else "#212121",
			shoes = if kind == "jogger" then "#fafafa" else SHOES[(h // 16777216) % #SHOES + 1],
			hat = HATS[(h // 67108864) % #HATS + 1],
			body = if human then "human" else "blocky",
			woman = woman,
			skirt = if kind == "jogger" or classic then nil else skirt,
		},
		queue = nil,
		fig = nil,
	}
end

type Club = { dest: Dest, center: Pt, turn: number }
type Places = { shops: { Dest }, browse: { Dest }, parks: { Dest }, houses: { Dest }, corners: { Dest }, clubs: { Club } }

-- Places worth walking to, sorted by what kind of outing they make.
local function destinations(g: any): Places
	local p: Places = { shops = {}, browse = {}, parks = {}, houses = {}, corners = {}, clubs = {} }
	g.byKey:forEach(function(_, _i, key)
		if string.sub(key, 1, 1) == "v" then
			table.insert(p.corners, { kind = "jog", key = key, def = "" })
		end
	end)
	for _, n in g.nodes do
		if n.kind == "b" then
			local def = data.buildingDef(n.def)
			local function d(k: string): Dest
				return { kind = k, key = `b{n.uid}`, def = n.def }
			end
			if def.nightOnly then
				table.insert(p.clubs, { dest = d("club"), center = n.center, turn = n.turn })
			elseif def.kind == "business" or def.kind == "gas" or def.kind == "parts" then
				table.insert(p.shops, d("shop"))
				if FOOD[n.def] then
					table.insert(p.shops, d("shop"))
				end
			elseif def.kind == "showroom" or def.kind == "garage" then
				table.insert(p.browse, d("browse"))
			elseif def.kind == "house" then
				table.insert(p.houses, d("friend"))
			elseif BIG_PARKS[n.def] then
				table.insert(p.parks, d("park"))
				table.insert(p.parks, d("park"))
			end
		elseif n.kind == "t" and n.decor and PARKS[n.decor] then
			table.insert(p.parks, { kind = "park", key = `t{n.tile[1]},{n.tile[2]}`, def = n.decor })
		end
	end
	return p
end

local function nearestNode(g: any, at: Pt): number?
	local best, bestD = nil, math.huge
	for i, n in g.nodes do
		if n.kind == "b" then
			continue
		end
		local q = nodePos(n)
		local d = math.sqrt((q[1] - at[1]) ^ 2 + (q[2] - at[2]) ^ 2)
		if d < bestD then
			bestD = d
			best = i - 1
		end
	end
	return best
end

local function nodeAt(g: any, key: string): number?
	return g.byKey:get(key)
end

local function turnTo(p: Person, target: number, dt: number)
	local was, v = p.heading, p.v or 0
	p.heading, p.left = PeopleMotion.turn(p.fig or {}, was, target, dt, v)
	if v == 0 and p.fig and not p.sit then
		p.stride += PeopleMotion.shuffle(p.fig, p.heading - was)
	end
end

local function leaveCrossing(p: Person)
	if not p.crossing then
		return
	end
	local c = walk.pedestrianCrossings
	local n = (c:get(p.crossing) or 1) - 1
	if n > 0 then
		c:set(p.crossing, n)
	else
		c:delete(p.crossing)
	end
	p.crossing = nil
end

local function carNear(at: Pt, r: number, moving: boolean?): boolean
	local near = false
	traffic.agents:forEach(function(_, a: any)
		if not near and (not moving or a.v > 0.1) and math.sqrt((a.x - at[1]) ^ 2 + (a.z - at[2]) ^ 2) < r then
			near = true
		end
	end)
	return near
end

-- Where a walked dog heads for: behind and beside its walker, or beside them while they stop.
local function dogSpot(p: Person): (number, number)
	local sin, cos = math.sin(p.heading), math.cos(p.heading)
	local still = p.state == "linger"
	local back = (if still then -0.1 else 0.4) * FIT
	local side = (if still then 0.4 else 0.3) * FIT
	return p.pos[1] - sin * back + cos * side, p.pos[2] - cos * back - sin * side
end

-- Closest a dog comes to its walker's middle: any nearer and it would show inside their legs.
local DOG_CLEAR = 0.3 * FIT

local function walkDog(p: Person, dt: number)
	if p.type ~= "dog" then
		return
	end
	local tx, tz = dogSpot(p)
	local dx, dz = tx - p.dogPos[1], tz - p.dogPos[2]
	local k = math.min(1, dt * 6)
	p.dogPos[1] += dx * k
	p.dogPos[2] += dz * k
	-- Catching up round a sharp turn, it goes round its walker rather than through them.
	local ox, oz = p.dogPos[1] - p.pos[1], p.dogPos[2] - p.pos[2]
	local off = math.sqrt(ox * ox + oz * oz)
	if off < DOG_CLEAR then
		if off < 1e-6 then
			ox, oz, off = tx - p.pos[1], tz - p.pos[2], math.sqrt((tx - p.pos[1]) ^ 2 + (tz - p.pos[2]) ^ 2)
		end
		p.dogPos[1] = p.pos[1] + ox / off * DOG_CLEAR
		p.dogPos[2] = p.pos[2] + oz / off * DOG_CLEAR
	end
	local target = if math.sqrt(dx * dx + dz * dz) > 0.03 then math.atan2(dx, dz) else p.heading
	local diff = target - p.dogHeading
	diff = math.atan2(math.sin(diff), math.cos(diff))
	p.dogHeading += diff * math.min(1, dt * 8)
end

-- Somewhere to go on an outing: food most often, then parks, the showroom or a neighbour.
local function outing(g: any, places: Places, p: Person): Dest?
	if p.type == "jogger" and #places.corners > 0 then
		local best, bestD = nil, -1
		for _ = 1, 4 do
			local c = pick(places.corners)
			local q = nodePos(g.nodes[(nodeAt(g, c.key) :: number) + 1])
			local d = math.sqrt((q[1] - p.pos[1]) ^ 2 + (q[2] - p.pos[2]) ^ 2)
			if d > bestD then
				bestD = d
				best = c
			end
		end
		return best
	end
	if p.type == "dog" and #places.parks > 0 and math.random() < 0.7 then
		return pick(places.parks)
	end
	local r = math.random()
	local others = {}
	for _, h in places.houses do
		if h.key ~= `b{p.home}` then
			table.insert(others, h)
		end
	end
	local order: { { Dest } } = if r < 0.45 then { places.shops, places.parks, places.browse }
		elseif r < 0.8 then { places.parks, places.shops, places.browse }
		elseif r < 0.9 then { places.browse, places.shops, places.parks }
		else { others, places.parks, places.shops }
	for _, l in order do
		if #l > 0 then
			return pick(l)
		end
	end
	return nil
end

-- The last few steps from the edge of a decoration to a good spot at it.
local function settle(p: Person, n: any)
	local entry = if #p.steps > 0 then p.steps[#p.steps].p else p.pos
	local c = n.center
	local seat = SEATS[n.decor or ""]
	local bench = seat == "out" or seat == "back"
	local near = walk.sideOf(c, entry)
	local front = FRONT_DOOR[n.decor or ""] == true
	local side = if bench or front then n.turn elseif seat == "in" and (near - n.turn) % 2 ~= 0 then n.turn else near
	local dir = walk.SIDES[side + 1]
	local dx, dz = dir[1], dir[2]
	local r = SPOT[n.decor or ""] or 0.8
	local along = if bench then rand(-0.25, 0.25) else rand(-0.3, 0.3)
	local spot = { c[1] + dx * r + dz * along, c[2] + dz * r - dx * along }
	local to = spot
	if front then
		to = { c[1] + dx * 0.95, c[2] + dz * 0.95 }
	end
	for _, w in walk.transit(n, entry, to) do
		table.insert(p.steps, { p = w })
	end
	table.insert(p.steps, { p = to })
	if front then
		table.insert(p.steps, { p = spot })
	end
end

-- The nightclub's line (Townspeople.tsx): people queue along the velvet rope, and the bouncer
-- (client/ClubLife draws him) lets the front of the line in every few seconds.
-- Where things stand at the club, in its lot's own units (clubLayout.ts CLUB).
local CLUB = { doorX = -1.0, doorZ = 0.36, queueZ = 0.82, queueX = -0.5, gap = 0.3, queueMax = 8, inPath = { { -0.55, 0.98 }, { -1.0, 0.98 } } }
local clubsNow: { Club } = {}
local queues: { [string]: { Person } } = {}
local gates: { [string]: number } = {}
-- What each club's bouncer sees at his rope (clubDoor.ts), by club key: where the club stands in
-- the world (studs), whether someone's waiting at the front, and when he last let someone in.
type Door = { at: Vector3, waiting: boolean, admitted: number }
local doors: { [string]: Door } = {}

local function clubAt(key: string): Club?
	for _, c in clubsNow do
		if c.dest.key == key then
			return c
		end
	end
	return nil
end

-- A point in front of the club, from its own coordinates to the town's.
local function clubPoint(c: Club, lx: number, lz: number): Pt
	local a = c.turn * math.pi / 2
	local cos, sin = math.cos(a), math.sin(a)
	return { c.center[1] + lx * cos + lz * sin, c.center[2] - lx * sin + lz * cos }
end

local function doorOf(key: string, c: Club): Door
	local at = (townOrigin or Vector3.zero) + Vector3.new(c.center[1], 0, c.center[2]) * S
	local d = doors[key]
	if not d then
		d = { at = at, waiting = false, admitted = 0 }
		doors[key] = d
	end
	d.at = at
	return d
end

-- The bouncer's view of the club standing at `at` (studs), if anyone has queued there.
function TownLife.clubDoor(at: Vector3): Door?
	for _, d in doors do
		if (Vector3.new(d.at.X - at.X, 0, d.at.Z - at.Z)).Magnitude < 0.75 * S then
			return d
		end
	end
	return nil
end

-- Each club's bouncer lets the front of the line in every few seconds, and sends everyone home
-- when the club closes at dawn.
local function bouncers(dt: number)
	local open = clock.isNight()
	for key, q in queues do
		local c = clubAt(key)
		if not c or not open then
			for _, p in q do
				p.queue = nil
				p.state = "linger"
				p.face = nil
				p.timer = rand(0.3, 2)
			end
			queues[key] = nil
			if doors[key] then
				doors[key].waiting = false
			end
			continue
		end
		local left = (gates[key] or rand(6, 10)) - dt
		gates[key] = left
		local first = q[1]
		local d = doorOf(key, c)
		-- Only once they've made it to the front of the rope.
		d.waiting = first ~= nil and first.face ~= nil
		if left > 0 or not d.waiting then
			continue
		end
		table.remove(q, 1)
		first.queue = nil
		first.face = nil
		first.dest = { kind = "door", key = key, def = c.dest.def }
		-- Round the end of the rope and in front of the canopy pole, then up the carpet.
		first.steps = {}
		for _, w in CLUB.inPath do
			table.insert(first.steps, { p = clubPoint(c, w[1], w[2]) })
		end
		table.insert(first.steps, { p = clubPoint(c, CLUB.doorX, CLUB.doorZ) })
		first.si = 1
		first.state = "walk"
		d.admitted = os.clock()
		gates[key] = rand(8, 15)
	end
end

-- Shuffle up to your place in line, then wait facing the door.
inLine = function(p: Person, dt: number)
	local c = if p.queue then clubAt(p.queue) else nil
	local q = if p.queue then queues[p.queue] else nil
	local i = if q then table.find(q, p) else nil
	if not c or not i then
		p.queue = nil
		p.state = "linger"
		p.timer = rand(0.3, 1.5)
		return
	end
	local spot = clubPoint(c, CLUB.queueX + (i - 1) * CLUB.gap, CLUB.queueZ)
	local dx, dz = spot[1] - p.pos[1], spot[2] - p.pos[2]
	local len = math.sqrt(dx * dx + dz * dz)
	-- (The line moves up one after another: each waits for the one ahead to have stepped off.)
	local ahead = if i > 1 then (q :: { Person })[i - 1] else nil
	local held = false
	if ahead and p.face then
		local to = clubPoint(c, CLUB.queueX + (i - 2) * CLUB.gap, CLUB.queueZ)
		held = math.sqrt((to[1] - ahead.pos[1]) ^ 2 + (to[2] - ahead.pos[2]) ^ 2) > CLUB.gap * 0.8
	end
	if len > 0.02 and not held then
		p.face = nil
		local top = p.speed * FIT * S
		local most = top * 0.8
		-- (Nor do they walk through a slower one who's still on their way.)
		if ahead and (ahead.v or 0) > 0 and math.sqrt((ahead.pos[1] - p.pos[1]) ^ 2 + (ahead.pos[2] - p.pos[2]) ^ 2) < CLUB.gap then
			most = math.min(most, (ahead.v :: number) * 0.9)
		end
		local v = PeopleMotion.pace(p.v or 0, most * math.clamp(math.cos(math.atan2(dx, dz) - p.heading), 0.4, 1), len * S, dt)
		p.v = v
		local move = math.min(v / S * dt, len)
		p.pos[1] += dx / len * move
		p.pos[2] += dz / len * move
		turnTo(p, math.atan2(dx, dz), dt)
		p.stride += move * S / K * 14 / PeopleMotion.effort(v, top)
		return
	end
	p.v = 0
	local a = c.turn * math.pi / 2
	p.face = math.atan2(-math.cos(a), math.sin(a))
	turnTo(p, p.face :: number, dt)
end

-- Done with the current stop (or time to leave home): work out the next one.
local function setOff(g: any, places: Places, p: Person, night: boolean)
	p.sit = false
	p.face = nil
	local atHome = p.at == `b{p.home}`
	-- After dark the nightclub is the place to be (not for joggers or dog walkers).
	local clubs = {}
	if night and p.type == "walker" then
		for _, c in places.clubs do
			if c.dest.key ~= p.at then
				table.insert(clubs, c)
			end
		end
	end
	local club = if #clubs > 0 and math.random() < (if atHome then 0.6 else 0.4) then pick(clubs).dest else nil
	if atHome and night and not club and math.random() < 0.85 then
		p.timer = rand(20, 45) -- most people stay in after dark
		return
	end
	local dest: Dest? = club
	if not dest and not atHome and (p.outings >= 3 or math.random() < 0.4 or night) then
		dest = { kind = "home", key = `b{p.home}`, def = "house" }
	end
	local start = nodeAt(g, p.at) or nearestNode(g, p.pos)
	for _ = 1, 4 do
		local d = dest or outing(g, places, p)
		if not d or d.key == p.at then
			continue
		end
		local goal = nodeAt(g, d.key)
		local route = if start ~= nil and goal ~= nil then walk.findPath(g, start, goal) else nil
		if not route then
			dest = nil
			continue
		end
		p.dest = d
		p.steps = walk.stepsFor(g, route, p.pos)
		p.si = 1
		local last = g.nodes[(goal :: number) + 1]
		if last.kind == "t" then
			settle(p, last)
		end
		if p.state == "inside" then
			-- Step out of the front door.
			local first = p.steps[1]
			if first then
				local from = nodePos(g.nodes[(start :: number) + 1])
				p.pos = { first.p[1], first.p[2] }
				p.heading = math.atan2(first.p[1] - from[1], first.p[2] - from[2])
				p.si = 2
			end
			-- The dog comes out at their heels (walkDog keeps it clear of their legs).
			p.dogPos = { p.pos[1], p.pos[2] }
			p.dogHeading = p.heading
			walkDog(p, 0)
		end
		p.state = "walk"
		p.outings += 1
		return
	end
	p.timer = rand(6, 14) -- nowhere reachable: try again in a bit
end

local function arrive(g: any, p: Person, night: boolean)
	leaveCrossing(p)
	p.v, p.left = 0, 0
	local d = p.dest
	p.steps = {}
	p.si = 1
	if not d then
		p.state = "inside"
		p.timer = 1
		return
	end
	p.at = d.key
	local i = nodeAt(g, d.key)
	local node = if i then g.nodes[i + 1] else nil
	if d.kind == "jog" then
		p.state = "linger"
		p.timer = rand(0.2, 0.8)
		return
	end
	if d.kind == "club" then
		local q = queues[d.key] or {}
		if not clock.isNight() or #q >= CLUB.queueMax or not clubAt(d.key) then
			-- Closed, or the line's too long: hang about a moment, then move on.
			p.state = "linger"
			p.timer = rand(1, 3)
			return
		end
		table.insert(q, p)
		queues[d.key] = q
		p.state = "queue"
		p.queue = d.key
		p.face = nil
		return
	end
	if d.kind == "park" then
		p.state = "linger"
		local span = LINGER[d.def] or { 3, 8 }
		p.timer = rand(span[1], span[2])
		if node and node.kind == "t" then
			local seat = SEATS[d.def]
			p.sit = seat ~= nil
			local fx, fz
			if seat == "out" or seat == "back" then
				local s = walk.SIDES[seatFacing(seat, node.turn) + 1]
				fx, fz = s[1], s[2]
			else
				fx, fz = node.center[1] - p.pos[1], node.center[2] - p.pos[2]
			end
			p.face = math.atan2(fx, fz)
		elseif node and node.kind == "b" then
			p.face = math.atan2(node.center[1] - p.pos[1], node.center[2] - p.pos[2])
		end
		return
	end
	p.state = "inside"
	if d.kind == "home" then
		p.outings = 0
		p.timer = if night then rand(40, 90) else rand(12, 35)
	elseif d.kind == "door" then
		p.timer = rand(35, 80) -- dancing the night away
	else
		p.timer = if d.kind == "shop" then rand(5, 12) else rand(6, 14)
	end
end

-- Everyone in town, for getting by each other.
-- (Kept on TownLife: this script is at Luau's limit of 200 locals.)
TownLife._crowd = {} :: { Person }
-- Getting by each other (as client/CityLife's people do): how far to the right of their line someone
-- walking along (ux, uz) should be (studs), and how fast they can go at the most.
function TownLife._makeWay(p: Person, ux: number, uz: number, top: number, dt: number): (number, number)
	local SHOULDER, ASIDE = 1.7, 1.1 -- studs between two people's middles as they pass; the most to the side
	local now = p.aside or 0
	local want, slow = 0, math.huge
	for _, o in TownLife._crowd do
		if o == p or o.state == "inside" then
			continue
		end
		local dx, dz = (o.pos[1] - p.pos[1]) * S, (o.pos[2] - p.pos[2]) * S
		local ahead = dx * ux + dz * uz
		local side = -dx * uz + dz * ux
		if ahead < -1.2 or ahead > 4 + top * 0.9 or math.abs(side) > SHOULDER + 0.4 then
			continue
		end
		local ov = if o.state == "walk" and o.waited == 0 then o.v or 0 else 0
		local facing = math.sin(o.heading) * ux + math.cos(o.heading) * uz
		-- (Off to whichever side of them they're on already; to their right, head on.)
		local away = if side > 0.15 or (math.abs(side) <= 0.15 and ov > 0.3 and facing > 0 and p.id > o.id) then now + side - SHOULDER else now + side + SHOULDER
		if ov > 0.3 and facing > 0.4 then
			-- Going the same way: round them if they're slower, a little apart if they're side by side.
			if math.abs(ahead) < 1.2 or ov < top - 0.15 then
				if ahead > -0.6 then
					want = away
				end
				if ahead > 0.3 and ahead < 2.4 and math.abs(side) < 1.2 then
					slow = math.min(slow, math.max(ov * 0.8, 1.1))
				end
			end
		elseif ov <= 0.3 or facing < -0.4 then
			want = away
		elseif ahead > 0.3 and ahead < 3 and math.abs(side) < 1.6 then
			-- Crossing in front: slowing to let them by.
			slow = math.min(slow, 1.1)
		end
	end
	want = math.clamp(want, -ASIDE, ASIDE)
	p.aside = now + math.clamp(want - now, -2.4 * dt, 2.4 * dt)
	return p.aside :: number, slow
end

local function updatePerson(g: any, places: Places, p: Person, dt: number, night: boolean)
	if p.state == "queue" then
		inLine(p, dt)
		return
	end
	if p.state == "inside" or p.state == "linger" then
		if p.face ~= nil then
			turnTo(p, p.face, dt)
		end
		if p.state == "linger" then
			walkDog(p, dt)
		end
		p.timer -= dt
		if p.timer <= 0 then
			setOff(g, places, p, night)
		end
		return
	end
	local step = p.steps[p.si]
	if not step then
		arrive(g, p, night)
		return
	end
	local cross = step.cross
	if cross and p.crossing ~= cross.id then
		-- At lights, wait for the walk signal; elsewhere look both ways and wait while a car is close.
		local signal = crossingSignal(cross.tile, cross.dir)
		local hold = if signal == "wait" then p.waited < 30 else (p.waited < 8 and carNear(cross.mid, if signal == "walk" then 1.1 else 1.7)) or (p.waited < 30 and carNear(cross.mid, 1.1, true))
		if hold then
			p.waited += dt
			p.v = 0
			turnTo(p, math.atan2(step.p[1] - p.pos[1], step.p[2] - p.pos[2]), dt)
			walkDog(p, dt)
			return
		end
		p.crossing = cross.id
		local c = walk.pedestrianCrossings
		c:set(cross.id, (c:get(cross.id) or 0) + 1)
	end
	p.waited = 0
	local dx, dz = step.p[1] - p.pos[1], step.p[2] - p.pos[2]
	local len = math.sqrt(dx * dx + dz * dz)
	-- The web's speeds suit its figures, which are 1/FIT times the size of ours: scaled the same, a
	-- walk is an easy stroll for a 5.3-stud person (about 4.5 studs a second) and a jog a jog.
	-- (Up to their pace and down again: slower round a corner, and to a stop at their seat or a red light.)
	local top = p.speed * FIT * S
	local room = math.huge
	local after = p.steps[p.si + 1]
	if not after then
		room = len * S
	elseif after.cross and crossingSignal(after.cross.tile, after.cross.dir) == "wait" then
		room = len * S
	end
	-- The stretch to there, walked along its line (or a little to the side of it, to get by someone).
	local leg = p.leg
	if not leg or leg[1] ~= step then
		leg = { step, p.pos[1], p.pos[2] }
		p.leg = leg
	end
	local lx, lz = step.p[1] - (leg :: any)[2], step.p[2] - (leg :: any)[3]
	local long = math.sqrt(lx * lx + lz * lz)
	local straight = long > 0.06
	local ux, uz = if straight then lx / long else math.sin(p.heading), if straight then lz / long else math.cos(p.heading)
	local left = if straight then dx * ux + dz * uz else len
	local aside, slow = TownLife._makeWay(p, ux, uz, top, dt)
	aside *= if after then 1 else math.clamp((left * S - 1) / 4, 0, 1)
	-- Right of (ux, uz) is (-uz, ux). Steering for a point a few steps on.
	local on = math.min(left, 2.6 / S)
	local want = math.atan2(step.p[1] - ux * (left - on) - uz * aside / S - p.pos[1], step.p[2] - uz * (left - on) + ux * aside / S - p.pos[2])
	local v = PeopleMotion.pace(p.v or 0, math.min(top * math.clamp(math.cos(want - p.heading), 0.25, 1), slow), room, dt)
	p.v = v
	local move = v / S * dt
	-- (Cutting a corner a little, as people do; right up to where they're going.)
	if left <= (if after and room == math.huge then math.max(move, 0.8 / S) else move) or len <= move then
		if not after then
			p.pos[1], p.pos[2] = step.p[1], step.p[2]
		end
		if cross then
			leaveCrossing(p)
		end
		p.si += 1
	else
		-- They go the way they face, turning as they walk: never off sideways.
		turnTo(p, want, dt)
		local off = (want - p.heading + math.pi) % (2 * math.pi) - math.pi
		local way = p.heading + math.clamp(off, -0.45, 0.45)
		p.pos[1] += math.sin(way) * move
		p.pos[2] += math.cos(way) * move
	end
	-- Legs keep pace with the ground (about one stride a step's length), so feet don't skate.
	p.stride += move * S / K * (if p.type == "jogger" then 10 else 14) / PeopleMotion.effort(v, top)
	walkDog(p, dt)
end

-- A figure looks like a Roblox player, in one of two body styles mixed through every crowd:
--   blocky  the classic avatar: square legs and arms, a flat chest, the rounded head with a face
--           picture on it (shared/AvatarFaces)
--   human   the newer avatar's proportions: long tapered legs, a shaped waist and shoulders, hands,
--           a smaller head with its own eyes, brows and mouth
-- Both wear modelled hair or a hat (client/AvatarMeshes) and a tee (some with a print or stripes), a
-- polo, an open jacket, a hoodie, or a dress or skirt. A walked dog and its
-- leash are client/Dogs'.
--
-- Each part rides a bone (hips, torso, head, a thigh, a shin or an arm) at a fixed offset, so
-- draw() works out nine bones and places every part from them. Parts marked `near` (a face's
-- features, collars, stripes, soles) only follow people close to the camera; far off they're
-- parked out of sight, which keeps a phone's busy town to about 16 moving parts a person.
local function ellipsoid(parent: Instance, size: Vector3, color: string): Part
	local p = part(parent, Enum.PartType.Block, size, CFrame.new(), color)
	local m = Instance.new("SpecialMesh")
	m.MeshType = Enum.MeshType.Sphere
	m.Parent = p
	return p
end

-- The classic rounded Roblox head shape, filling a cube of a part (hair caps use it too).
local function headShape(parent: Instance, size: Vector3, color: string): Part
	local p = part(parent, Enum.PartType.Block, size, CFrame.new(), color)
	local m = Instance.new("SpecialMesh")
	m.MeshType = Enum.MeshType.Head
	m.Parent = p
	return p
end

-- A hex colour `k` of the way to black (k < 0: to white).
local function shade(hex: string, k: number): string
	local out = "#"
	for i = 0, 2 do
		local v = tonumber(string.sub(hex, 2 + i * 2, 3 + i * 2), 16) :: number
		v = if k >= 0 then v * (1 - k) else v + (255 - v) * -k
		out ..= string.format("%02x", math.floor(v + 0.5))
	end
	return out
end

-- How light a hex colour is, 0 to 1.
local function lightness(hex: string): number
	local c = Color3.fromHex(hex)
	return 0.3 * c.R + 0.59 * c.G + 0.11 * c.B
end

local HIPS, TORSO, HEAD, THIGH_L, THIGH_R, SHIN_L, SHIN_R, ARM_L, ARM_R = 1, 2, 3, 4, 5, 6, 7, 8, 9
local SKIRT, LAP = 10, 11 -- (only on a figure wearing one: standing, and sitting)
local THIGH, SHIN = 0.115, 0.1 -- the blocky leg, hip to knee to ankle (LEG less the shoe)
-- The blocky body (figure units): legs LIMB square, arms ARM square, the chest CHEST_W wide and
-- CHEST_D deep up to NECK_Y; the head HEAD_D across, its middle at the head joint.
local LIMB, ARM, CHEST_W, CHEST_D, NECK_Y, HEAD_D = 0.1, 0.085, 0.2, 0.13, 0.28, 0.155
local ELBOW = 0.1 -- shoulder to elbow (tools/models/props/avatar.mjs cuts the human arm there)
local HAND = 0.205 -- shoulder to the middle of the hand, either style
-- Where a seated person's hips go: the web seats its figures at 0.26 of its (1/FIT bigger) scale,
-- which is where the bench's seat is.
local SIT_HIP = 0.26 / FIT
-- The picnic table's benches are lower than the park's and the bus stop's (figure units).
local PICNIC_HIP = 2.76 / K
-- The park bench is set down lower than the web's (shared/LowBench), so their feet reach the ground.
local BENCH_HIP = SIT_HIP - LowBench.LOW / K
-- Each style's joints: the shoulders' and hips' spread, how high the shoulders and head sit on the
-- torso, leg lengths, and how far the chest's front is from its middle.
type Frame = { sx: number, sy: number, hx: number, neck: number, thigh: number, shin: number, ankle: number, front: number }
local BLOCKY: Frame = { sx = (CHEST_W + ARM) / 2, sy = 0.255, hx = LIMB / 2, neck = 0.352, thigh = THIGH, shin = SHIN, ankle = LEG - THIGH - SHIN, front = CHEST_D / 2 }
local HUMAN: Frame = { sx = 0.097, sy = 0.225, hx = 0.038, neck = 0.27, thigh = AvatarShapes.THIGH, shin = AvatarShapes.SHIN, ankle = AvatarShapes.ANKLE, front = 0.052 }
-- A Roblox part's front is its -z; a figure faces +z, so its head and chest turn round to wear a
-- picture on their front.
local BACK = CFrame.Angles(0, math.pi, 0)
local FACE_KEYS = { "smile", "smile", "grin", "chill", "wink", "joy", "freckle", "cool", "shy" }
local TEE_KEYS = { "star", "bolt", "heart", "car" }
local HUMAN_FACES = { "hFaceSmile", "hFaceHappy", "hFaceCalm", "hFaceSmirk", "hFaceSmile" }
local HAIR_MESH: { [string]: string } = { short = "HairShort", long = "HairLong", curly = "HairCurly", ponytail = "HairPony", braids = "HairBraids", bun = "HairBun", spiky = "HairSpiky", buzz = "HairBuzz" }

type Dresser = {
	k: number,
	model: Model,
	add: (x: BasePart, bone: number, off: CFrame, near: boolean?) -> (),
	at: (x: number, y: number, z: number) -> CFrame,
	bends: boolean?, -- (its arms have elbows)
	-- (drop: how far under the bone its own joint is; fit: its size against the mesh's, about that joint)
	mesh: (name: string, bone: number, color: string, near: boolean?, drop: number?, fit: Vector3?) -> boolean,
}

-- The motorcyclist's helmet (client/WorldLife): a shell in the bike's colour, a dark visor across
-- the face and a chin bar, round a head whose middle is `up` over the head joint.
local function helmet(d: Dresser, color: string, up: number)
	local K = d.k
	d.add(ellipsoid(d.model, Vector3.new(0.2, 0.19, 0.205) * K, color), HEAD, d.at(0, up + 0.02, -0.006))
	d.add(ellipsoid(d.model, Vector3.new(0.16, 0.07, 0.04) * K, "#1f2a30"), HEAD, d.at(0, up + 0.004, 0.081))
	d.add(ellipsoid(d.model, Vector3.new(0.12, 0.04, 0.05) * K, shade(color, 0.25)), HEAD, d.at(0, up - 0.06, 0.07), true)
end

-- Hair or a hat; `style` is the meshes' first letter (h or b). A hat has cropped hair under it.
local function hairOf(d: Dresser, p: Person, style: string, hair: string)
	local look = p.look
	if look.hair == "beanie" then
		d.mesh(`{style}Beanie`, HEAD, p.colors.hair)
		d.mesh(`{style}HairBuzz`, HEAD, hair, true)
	elseif look.hair == "cap" then
		d.mesh(`{style}Cap`, HEAD, look.hat)
		d.mesh(`{style}HairBuzz`, HEAD, hair, true)
	else
		d.mesh(style .. (HAIR_MESH[look.hair] or "HairShort"), HEAD, hair)
	end
end

-- Trouser legs run on from the thigh at one width (bare shins are slimmer, under shorts' hems); short
-- sleeves sit close on the shoulder; hands are no wider than the wrist.
local TROUSER_FIT = Vector3.new(1.13, 1, 1.13)
local SLEEVE_FIT = Vector3.new(0.92, 1, 0.94)
local ARM_FIT = Vector3.new(0.89, 1, 0.9) -- (under a short sleeve)
local HAND_FIT = Vector3.new(0.92, 1, 0.92)
local function humanBody(d: Dresser, p: Person, hair: string)
	local c, look = p.colors, p.look
	local f = if look.woman then "F" else ""
	local top = look.top
	local covered = top == "jacket" or top == "hoodie"
	local sleeve = if covered then look.coat else c.shirt
	local bare = look.shorts or look.skirt ~= nil
	local legs = if look.skirt ~= nil and WINTER then "#23262b" else c.skin -- (tights under a winter skirt)
	d.mesh(`hChest{f}`, TORSO, if top == "hoodie" then look.coat else c.shirt)
	d.mesh(`hHips{f}`, TORSO, if look.skirt == "dress" then sleeve else c.pants)
	if look.skirt then
		d.mesh("hSkirt", SKIRT, if look.skirt == "dress" then sleeve else c.pants)
		d.mesh("hLap", LAP, if look.skirt == "dress" then sleeve else c.pants)
	end
	if top == "jacket" then
		d.mesh(`hJacket{f}`, TORSO, look.coat)
	elseif top == "hoodie" then
		d.mesh("hHood", TORSO, shade(look.coat, 0.12))
		d.mesh("hPocket", TORSO, shade(look.coat, 0.12), true)
	elseif top == "stripe" then
		d.mesh(`hStripes{f}`, TORSO, look.trim, true)
	elseif top == "polo" then
		d.mesh("hCollar", TORSO, shade(c.shirt, 0.2), true)
	end
	for _, bone in { ARM_L, ARM_R } do
		-- (One arm that can't bend till its two halves have been uploaded.)
		local color, fit = if covered then sleeve else c.skin, if covered then nil else ARM_FIT
		if d.mesh("hUpperArm", bone, color, false, nil, fit) then
			d.mesh("hForearm", bone, color, false, nil, fit)
			d.bends = true
		else
			d.mesh("hArm", bone, color, false, nil, fit)
		end
		if not covered then
			d.mesh("hSleeve", bone, sleeve, false, nil, SLEEVE_FIT)
		end
		d.mesh("hHand", bone, c.skin, false, nil, HAND_FIT)
	end
	for _, bone in { THIGH_L, THIGH_R } do
		d.mesh("hThigh", bone, if look.skirt then legs else c.pants)
	end
	for _, bone in { SHIN_L, SHIN_R } do
		d.mesh("hShin", bone, if bare then legs else c.pants, false, nil, if bare then nil else TROUSER_FIT)
		d.mesh("hShoe", bone, look.shoes, false, HUMAN.shin)
		d.mesh("hSole", bone, if lightness(look.shoes) > 0.8 then "#c9ccd1" else "#f2f2f2", true, HUMAN.shin)
	end
	d.mesh("hHead", HEAD, c.skin)
	if look.hair == "helmet" then
		helmet(d, look.hat, 0.066)
		return
	end
	d.mesh("hEyes", HEAD, "#ffffff", true)
	d.mesh(HUMAN_FACES[(hash(p.id) // 3) % #HUMAN_FACES + 1], HEAD, "#1c1412", true)
	hairOf(d, p, "h", hair)
end

-- meshes: whether the hair and clothes have arrived (plainer ones made of parts stand in till then).
local function blockyBody(d: Dresser, p: Person, hair: string, meshes: boolean)
	local K, m = d.k, d.model
	local c, look = p.colors, p.look
	local h = hash(p.id)
	local at = d.at
	local function box(bone: number, size: Vector3, off: CFrame, color: string, near: boolean?): Part
		local x = part(m, nil, size * K, CFrame.new(), color)
		d.add(x, bone, off, near)
		return x
	end
	local top = look.top
	local covered = top == "jacket" or top == "hoodie"
	local body = if covered then look.coat else c.shirt
	local legs = if look.skirt ~= nil and WINTER then "#23262b" else c.skin
	-- The head first (headOf finds it): rounded, a face picture on its front.
	local head = headShape(m, Vector3.one * HEAD_D * K, c.skin)
	head.Name = "Head"
	d.add(head, HEAD, BACK)
	local key = FACE_KEYS[(h // 3) % #FACE_KEYS + 1]
	local face = Faces.faces[key] or 0
	if look.hair == "helmet" then
		face = -1
	elseif face ~= 0 then
		local x = Instance.new("Decal")
		x.Name = key
		x.Face = Enum.NormalId.Front
		Pictures.set(x, "Texture", face)
		x.Parent = head
	else
		-- (Until the pictures are uploaded: two dark eyes and a smile.)
		for _, s in { -1, 1 } do
			d.add(ellipsoid(m, Vector3.new(0.022, 0.034, 0.012) * K, "#0d0b0a"), HEAD, at(s * 0.026, 0.014, HEAD_D / 2 - 0.002))
		end
		box(HEAD, Vector3.new(0.05, 0.008, 0.01), at(0, -0.03, HEAD_D / 2), "#0d0b0a", true)
	end
	-- Legs (bare under shorts or a skirt), a shoe a little longer than the leg is deep and its sole.
	for _, bone in { THIGH_L, THIGH_R } do
		box(bone, Vector3.new(LIMB * 0.99, THIGH + 0.02, LIMB), at(0, -THIGH / 2 + 0.01, 0), if look.skirt then legs else c.pants)
	end
	for _, bone in { SHIN_L, SHIN_R } do
		box(bone, Vector3.new(LIMB * 0.97, SHIN + 0.03, LIMB * 0.97), at(0, -SHIN / 2 + 0.013, 0), if look.shorts or look.skirt then legs else c.pants)
		box(bone, Vector3.new(LIMB * 0.99, 0.034, LIMB * 1.28), at(0, -SHIN - 0.002, 0.013), look.shoes)
		box(bone, Vector3.new(LIMB, 0.01, LIMB * 1.32), at(0, -SHIN - 0.02, 0.014), if lightness(look.shoes) > 0.8 then "#c9ccd1" else "#f2f2f2", true)
	end
	-- Seat, belt and chest (its front wears a tee's print).
	-- (Over tights the seat is a hair wider than the legs, or its sides would flicker against them.)
	local seatW = if look.skirt then CHEST_W + 0.008 else CHEST_W
	box(TORSO, Vector3.new(seatW, 0.075, CHEST_D * 0.96), at(0, 0.025, 0), if look.skirt == "dress" then body else c.pants)
	if not look.skirt then
		box(TORSO, Vector3.new(CHEST_W + 0.004, 0.016, CHEST_D + 0.004), at(0, 0.066, 0), "#3a3a3a")
	end
	local chestH = NECK_Y - 0.06
	local chest = box(TORSO, Vector3.new(CHEST_W, chestH, CHEST_D), at(0, NECK_Y - chestH / 2, 0) * BACK, if top == "jacket" and meshes then c.shirt else body)
	for _, bone in { ARM_L, ARM_R } do
		box(bone, Vector3.new(ARM, 0.125, ARM), at(0, -0.0375, 0), body)
		-- (Reaching up inside the sleeve, so a bent elbow has no gap.)
		box(bone, Vector3.new(ARM * 0.97, 0.107, ARM * 0.97), at(0, -0.1235, 0), if covered then body else c.skin)
		box(bone, Vector3.new(ARM * 0.95, 0.052, ARM * 0.95), at(0, -0.203, 0), c.skin)
	end
	if top == "stripe" then
		for _, y in { 0.13, 0.195 } do
			box(TORSO, Vector3.new(CHEST_W + 0.003, 0.028, CHEST_D + 0.003), at(0, y, 0), look.trim, true)
		end
	elseif top == "polo" then
		box(TORSO, Vector3.new(0.11, 0.02, CHEST_D + 0.006), at(0, NECK_Y - 0.005, 0), shade(c.shirt, 0.2), true)
	elseif top == "tee" and not look.plain and h % 2 == 0 then
		-- A print: white on a dark tee, a deeper shade on a light one.
		local id = Faces.tees[TEE_KEYS[(h // 11) % #TEE_KEYS + 1]] or 0
		if id ~= 0 then
			local x = Instance.new("Decal")
			x.Face = Enum.NormalId.Front
			Pictures.set(x, "Texture", id)
			x.Color3 = Color3.fromHex(if lightness(c.shirt) < 0.55 then "#ffffff" else shade(c.shirt, 0.55))
			x.Parent = chest
		end
	end
	if look.hair == "helmet" then
		helmet(d, look.hat, 0)
	end
	if meshes then
		if top == "jacket" then
			d.mesh("bJacket", TORSO, look.coat)
		elseif top == "hoodie" then
			d.mesh("bHood", TORSO, shade(look.coat, 0.12))
			d.mesh("bPocket", TORSO, shade(look.coat, 0.12), true)
		end
		if look.skirt then
			d.mesh("bSkirt", SKIRT, if look.skirt == "dress" then body else c.pants, false, 0.01) -- (its waist under the top's hem)
			d.mesh("bLap", LAP, if look.skirt == "dress" then body else c.pants)
		end
		if look.hair ~= "helmet" then
			hairOf(d, p, "b", hair)
			if look.hair == "braids" then
				d.mesh("bBraids", TORSO, hair, false, -BLOCKY.neck) -- (the head turns between them)
			end
		end
	elseif look.hair ~= "helmet" then
		local color = if look.hair == "cap" then look.hat elseif look.hair == "beanie" then c.hair else hair
		d.add(headShape(m, Vector3.new(HEAD_D + 0.014, 0.075, HEAD_D + 0.014) * K, color), HEAD, at(0, 0.062, -0.008) * CFrame.Angles(-0.26, 0, 0))
	end
end

-- Builds a figure's body into `fig` (its parts in fig.model): the style it asks for, or the blocky
-- one while the human style's meshes are still on their way.
local function buildBody(fig: any, p: Person)
	local K, m = fig.k, fig.model
	local bits: { Bit } = {}
	local ready = AvatarMeshes.ready()
	local d: any = { k = K, model = m }
	function d.add(x: BasePart, bone: number, off: CFrame, near: boolean?)
		x.CastShadow = false
		table.insert(bits, { part = x, bone = bone, off = off, near = near == true })
	end
	function d.at(x: number, y: number, z: number): CFrame
		return CFrame.new(x * K, y * K, z * K)
	end
	function d.mesh(name: string, bone: number, color: string, near: boolean?, drop: number?, fit: Vector3?): boolean
		local x, off = AvatarMeshes.make(name, K)
		if x then
			if fit then
				x.Size *= fit
				off = CFrame.new(off.Position * fit) * off.Rotation
			end
			x.Color = Color3.fromHex(color)
			x.Parent = m
			d.add(x, bone, if drop then CFrame.new(0, -drop * K, 0) * off else off, near)
		end
		return x ~= nil
	end
	-- (Hair isn't the colour of a winter hat someone took off.)
	local hair = p.colors.hair
	if p.look.hair == "beanie" or (WINTER and table.find(BEANIES, hair)) then
		hair = HAIR[(hash(p.id) // 512) % #HAIR + 1]
	end
	local human = p.look.body == "human" and ready
	if human then
		humanBody(d, p, hair)
	else
		blockyBody(d, p, hair, ready)
	end
	local frame = if human then HUMAN else BLOCKY
	for key, v in frame :: any do
		fig[key] = v
	end
	fig.human = human
	fig.skirt = p.look.skirt ~= nil and ready
	-- (Which are the shoes: a pose can keep them flat, for skis.)
	for _, b in bits do
		if (b.bone == SHIN_L or b.bone == SHIN_R) and b.off.Position.Y < -0.9 * frame.shin * K then
			b.foot = true
		end
	end
	-- (And which are below the elbow. A whole human arm, its halves not here yet, doesn't bend.)
	local bends = not human or d.bends == true
	for _, b in bits do
		if (b.bone == ARM_L or b.bone == ARM_R) and b.off.Position.Y < -ELBOW * K then
			b.fore = bends
		end
	end
	fig.elbows = bends
	fig.bits = bits
	fig.own = #bits
	fig.last = nil
	return ready
end

-- Figures built before the meshes came: rebuilt in their real hair, clothes and body once they do.
-- One that its owner has added pieces to, or that has gone limp, stays as it is.
local pose: (fig: any, base: CFrame, p: any, eye: Vector3?, list: { BasePart }, cfs: { CFrame }) -> { CFrame }
local waiting: { { fig: any, p: Person } } = {}
local function whenReady(fig: any, p: Person)
	table.insert(waiting, { fig = fig, p = p })
	if #waiting > 1 then
		return
	end
	task.spawn(function()
		while not AvatarMeshes.ready() do
			task.wait(1)
		end
		local list = waiting
		waiting = {}
		for i, w in list do
			local f = w.fig
			local first = f.bits[1]
			if f.model.Parent and #f.bits == f.own and first and first.part.Anchored then
				local old = f.bits
				buildBody(f, w.p)
				for _, b in f.bits do
					b.part.CFrame = CFrame.new(0, -10000, 0)
				end
				-- (Someone posed once and left standing gets no other chance to be placed.)
				if f.shown and f.at then
					local parts, cfs = {}, {}
					pose(f, f.at, f.how, nil, parts, cfs)
					for j, x in parts do
						x.CFrame = cfs[j]
					end
				end
				for _, b in old do
					b.part:Destroy()
				end
			end
			if i % 8 == 0 then
				task.wait()
			end
		end
	end)
end

local function figure(p: Person, parent: Instance, scale: number?): Figure
	local K = K * (scale or p.size or 1) -- studs per figure unit, for this figure (a bouncer's bigger)
	local m = Instance.new("Model")
	m.Name = p.id
	local c = p.colors
	local fig: any = { model = m, k = K, shown = true, near = true, seed = hash(p.id) % 1000003 }
	if not buildBody(fig, p) and not p.look.keep then
		whenReady(fig, p)
	end
	-- The dog and its leash (client/Dogs), drawn from the first time draw() places them.
	local dog: Dogs.Dog? = nil
	if p.type == "dog" then
		local breed, coat = Dogs.pick(p.dogKind)
		dog = Dogs.new(m, breed, coat, LEASHES[(#p.name * 3 + #p.dogName) % #LEASHES + 1], p.dogSize, p.dogKind % 97)
	end
	m.Parent = parent
	fig.dog = dog
	return fig
end

local HIDDEN = CFrame.new(0, -10000, 0)
-- How close (studs) the camera must be for a figure's small features to follow it.
local NEAR = 90

-- How far below the hips the lower foot reaches, legs bent as they are (figure units).
local function footDrop(f: any, legs: { { number } }): number
	local far = 0
	for _, l in legs do
		far = math.max(far, (f.thigh * math.cos(l[1]) + f.shin * math.cos(l[1] + l[2])) * math.cos(l[3] or 0))
	end
	return far + f.ankle
end

-- Places a figure's parts as `p` (a Pose) has it standing at `base` (its feet, facing +z), into the
-- lists BulkMoveTo takes, and returns its bones. Small parts only follow it within NEAR studs of
-- `eye` (the camera), if given. Also used for the club's dancers and bouncer (client/ClubLife).
function pose(fig: Figure, base: CFrame, p: Pose, eye: Vector3?, list: { BasePart }, cfs: { CFrame }): { CFrame }
	local K = fig.k
	local near = eye == nil or (eye - base.Position).Magnitude < NEAR
	-- (Poses are given for the blocky body's legs: longer ones stand the hips higher, bent as they
	-- are, so the feet stay where they were. Sitting, the hips stay on the seat.)
	local hip = p.hip
	local legs = p.legs
	local sitting = math.cos(legs[1][1]) <= 0.25
	if p.exact then
		if fig.skirt and not sitting then
			-- (A skirt's short steps: the clip's, less of them, the hips where the legs then reach.)
			local full = footDrop(fig, legs)
			legs = { { legs[1][1] * 0.6, legs[1][2] * 0.6, legs[1][3] }, { legs[2][1] * 0.6, legs[2][2] * 0.6, legs[2][3] } }
			hip += footDrop(fig, legs) - full
		end
	elseif not sitting and (fig.human or fig.skirt) then
		-- Longer legs swing less for the same step, and steps are short in a skirt.
		local k = if fig.skirt then 0.5 else 0.85
		legs = { { legs[1][1] * k, legs[1][2] * k, legs[1][3] }, { legs[2][1] * k, legs[2][2] * k, legs[2][3] } }
		hip += footDrop(fig, legs) - footDrop(BLOCKY, p.legs)
	end
	fig.at, fig.how = base, p
	local hips = base * CFrame.new((p.sway or 0) * K, hip * K, 0)
	local torso = hips * CFrame.Angles(p.lean, p.twist, p.roll or 0)
	local head = torso * CFrame.new(0, fig.neck * K, 0) * CFrame.Angles(p.nod, p.look, p.tilt or 0)
	local bones = { hips, torso, head }
	for i, s in { -1, 1 } do
		-- (legs[i][3] spreads a leg out to its side, for a snowboarder's stance.)
		-- (p.yaw turns it under the hips: a foot that stays put while they turn over it.)
		local under = if p.yaw and p.yaw[i] ~= 0 then hips * CFrame.Angles(0, p.yaw[i], 0) else hips
		local thigh = under * CFrame.new(s * fig.hx * K, 0, 0) * CFrame.Angles(0, 0, s * (legs[i][3] or 0)) * CFrame.Angles(legs[i][1], 0, 0)
		bones[3 + i] = thigh
		bones[5 + i] = thigh * CFrame.new(0, -fig.thigh * K, 0) * CFrame.Angles(legs[i][2], 0, 0)
		bones[7 + i] = torso * CFrame.new(s * fig.sx * K, fig.sy * K, 0) * p.arms[i]
	end
	if fig.skirt then
		-- (Seated, the standing skirt is put away for one that lies over the lap and knees.)
		bones[SKIRT] = if sitting then HIDDEN else torso
		bones[LAP] = if sitting then hips * CFrame.Angles((legs[1][1] + legs[2][1]) / 2 + math.pi / 2, 0, 0) else HIDDEN
	end
	-- (Feet flat with the hips, whatever the knees do: p.flat, for skis and boards.)
	local feet: { [number]: CFrame } = {}
	if p.flat then
		for _, bone in { SHIN_L, SHIN_R } do
			local ankle = (bones[bone] * CFrame.new(0, -fig.shin * K, 0)).Position
			feet[bone] = CFrame.new(ankle) * hips.Rotation * CFrame.new(0, fig.shin * K, 0)
		end
	elseif p.feet and near then
		-- (Each shoe tilted about its ankle: heel down first, then rolling off the toes.)
		for i, bone in { SHIN_L, SHIN_R } do
			local ankle = (bones[bone] * CFrame.new(0, -fig.shin * K, 0)).Position
			local turned = if p.yaw and p.yaw[i] ~= 0 then hips.Rotation * CFrame.Angles(0, p.yaw[i], 0) else hips.Rotation
			feet[bone] = CFrame.new(ankle) * turned * CFrame.Angles(p.feet[i] * (if fig.skirt and not sitting then 0.6 else 1), 0, 0) * CFrame.new(0, fig.shin * K, 0)
		end
	end
	-- Forearms, hinged at the elbow. (Pieces an owner hangs on an arm itself stay with the upper arm.)
	local fores: { [number]: CFrame } = {}
	if p.elbows and fig.elbows then
		for i, bone in { ARM_L, ARM_R } do
			fores[bone] = bones[bone] * CFrame.new(0, -ELBOW * K, 0) * CFrame.Angles(-p.elbows[i], 0, 0) * CFrame.new(0, ELBOW * K, 0)
		end
	end
	fig.fores = fores
	local function placeOf(b: Bit): CFrame
		return ((b.foot and feet[b.bone]) or (b.fore and fores[b.bone]) or bones[b.bone]) * b.off
	end
	-- (A figure marked `still` by its owner, e.g. the Raceway's stand fans, only sends the pieces
	-- whose bone moved since its last pose: a seated fan clapping moves its arms and head, not its
	-- whole body. Moving fewer parts is the crowd's biggest cost.)
	local last = fig.last
	if fig.still and not p.elbows and last and fig.shown and fig.near == near then
		local moved = table.create(#bones, false)
		local any = false
		for i, b in bones do
			if b ~= last[i] then
				moved[i] = true
				any = true
			end
		end
		if any then
			for _, b in fig.bits do
				if moved[b.bone] and (near or not b.near) then
					table.insert(list, b.part)
					table.insert(cfs, bones[b.bone] * b.off)
				end
			end
		end
	elseif near then
		for _, b in fig.bits do
			table.insert(list, b.part)
			table.insert(cfs, placeOf(b))
		end
	else
		for _, b in fig.bits do
			if not b.near then
				table.insert(list, b.part)
				table.insert(cfs, placeOf(b))
			elseif fig.near then
				table.insert(list, b.part)
				table.insert(cfs, HIDDEN)
			end
		end
	end
	fig.near = near
	fig.shown = true
	if fig.still then
		fig.last = bones
	end
	return bones
end

-- Where a figure's right palm is, from pose()'s bones (a dog walker's leash runs from it).
local function leashHand(fig: Figure, bones: { CFrame }): Vector3
	local arm = if fig.fores and fig.fores[ARM_R] then fig.fores[ARM_R] else bones[ARM_R]
	return (arm * CFrame.new(0, -HAND * fig.k, 0.004 * fig.k)).Position
end

-- Hides a figure (and its dog), once.
local function hide(fig: Figure, list: { BasePart }, cfs: { CFrame })
	if not fig.shown then
		return
	end
	fig.shown = false
	fig.near = false
	fig.last = nil
	for _, b in fig.bits do
		table.insert(list, b.part)
		table.insert(cfs, HIDDEN)
	end
	if fig.dog then
		Dogs.hide(fig.dog, list, cfs)
	end
end

-- Places a person's figure (Townspeople.tsx draw()) into the lists BulkMoveTo takes. `eye` is the
-- camera's position, if there is one.
local function draw(origin: Vector3, p: Person, wag: number, eye: Vector3?, list: { BasePart }, cfs: { CFrame })
	local fig = p.fig :: Figure
	if p.state == "inside" then
		hide(fig, list, cfs)
		return
	end
	local moving = (p.state == "walk" and p.waited == 0) or (p.state == "queue" and p.face == nil)
	local jog = p.type == "jogger"
	local seat = if p.dest and p.dest.def == "picnic" then PICNIC_HIP elseif p.dest and p.dest.def == "bench" then BENCH_HIP else SIT_HIP
	local base = CFrame.new(origin + Vector3.new(p.pos[1], 0, p.pos[2]) * S) * CFrame.Angles(0, p.heading, 0)
	-- (Moves made in Blender: client/PeopleMotion.)
	-- (Turning where they stand, they step round.)
	local round = not moving and not p.sit and math.abs(p.left or 0) > 0.12
	local effort = if (p.state == "walk" or p.state == "queue") and p.v then PeopleMotion.effort(p.v, p.speed * FIT * S) else nil
	local how: Pose = PeopleMotion.pose(fig, if p.sit then "sit" elseif round then "round" elseif not moving then "stand" elseif jog then "jog" else "walk", wag, p.stride, if p.sit then seat else nil, effort)
	if p.type == "dog" and not p.sit then
		-- A dog walker's right arm holds the leash out.
		how.arms[2] = CFrame.Angles(0, 0, 0.12) * CFrame.Angles(-0.12 + (if moving then math.sin(p.stride) * 0.08 else 0), 0, 0);
		(how.elbows :: { number })[2] = 0.75
	end
	local bones = pose(fig, base, how, eye, list, cfs)
	local dog = fig.dog
	if dog then
		-- (Its leash runs from the walker's right hand.)
		local hand = leashHand(fig, bones)
		Dogs.pose(dog, CFrame.new(origin + Vector3.new(p.dogPos[1], 0, p.dogPos[2]) * S) * CFrame.Angles(0, p.dogHeading, 0), wag, eye, hand, list, cfs)
	end
end
---------------------------------------------------------------------------------------------------

-- Set by attach: the latest save, re-running the traffic's cars, and a car's model by uid.
local lastSave: any = nil
local refresh: () -> () = function() end
local modelOf: (string) -> Model? = function()
	return nil
end

---------------------------------------------------------------------------------------------------
-- Thought bubbles (Townspeople.tsx thought() and where()): tap someone to see what they're up to.

-- The chip for where someone is headed ("☕ Coffee"), and whether they're there yet.
local function whereOf(p: Person): (string, boolean)
	local d = p.dest
	local there = p.state == "linger" or p.state == "queue"
	if not d or d.kind == "jog" then
		return if p.type == "jogger" then "🏃 Around the block" else "🚶 Around town", false
	end
	if d.kind == "home" then
		return "🏠 Home", there
	end
	if d.kind == "friend" then
		return "🏡 A neighbour's", there
	end
	local icon = Thought.SHOP[d.def] or Thought.PARK_GO[d.def]
	return Thought.placeChip(d.def, if icon then icon[1] else nil), there
end

-- One line for the bubble: who it is and what they're up to.
local function thoughtOf(p: Person): string
	local who = if p.type == "dog" then `{p.name} and {p.dogName} are` else `{p.name} is`
	local d = p.dest
	local idea = { "🚶", "out for a walk" }
	if p.type == "jogger" and (not d or d.kind ~= "home") then
		idea = { "🏃", "out for a run" }
	elseif d and d.kind == "home" then
		idea = { "🏠", "heading home" }
	elseif d and d.kind == "shop" then
		idea = Thought.SHOP[d.def] or { "🛍️", "running an errand" }
	elseif d and d.kind == "browse" then
		idea = if d.def == "garage" then { "🔧", "peeking into your garage" } else { "🚗", "looking at cars in the showroom" }
	elseif d and d.kind == "friend" then
		idea = { "👋", "visiting a neighbour" }
	elseif d and d.kind == "club" then
		idea = if p.state == "queue" then { "🎟️", "waiting in line for the club" } else { "🪩", "heading out dancing" }
	elseif d and d.kind == "door" then
		idea = { "🕺", "getting into the club" }
	elseif d and d.kind == "park" then
		idea = (if p.state == "linger" then Thought.PARK_AT else Thought.PARK_GO)[d.def] or { "🌳", "enjoying the park" }
	end
	return `{idea[1]} {who} {idea[2]}`
end

local function headOf(p: Person): BasePart?
	for _, b in if p.fig then p.fig.bits else {} do
		if b.bone == HEAD then
			return b.part
		end
	end
	return nil
end

-- Keeps the bubble over the person it belongs to, up to date, until it runs out or they go in.
followThought = function(list: { Person })
	local id = Thought.current()
	if not id then
		return
	end
	for _, p in list do
		if p.id == id then
			local head = headOf(p)
			if p.state == "inside" or not head then
				break
			end
			local where, there = whereOf(p)
			Thought.show(p.id, head, where, there, thoughtOf(p))
			return
		end
	end
	Thought.hide()
end

-- A tap (or click) on the town, `at` on screen: the townsperson nearest it, if one's close enough.
local function tapped(list: { Person }, at: Vector2): Person?
	local cam = workspace.CurrentCamera
	if not cam or not townOrigin then
		return nil
	end
	local best, bestD = nil, math.huge
	for _, p in list do
		if p.state == "inside" or not p.fig then
			continue
		end
		local world = (townOrigin :: Vector3) + Vector3.new(p.pos[1] * S, 2.7, p.pos[2] * S)
		local v, onScreen = cam:WorldToViewportPoint(world)
		if not onScreen then
			continue
		end
		-- A roomier target than the figure (Townspeople.tsx's invisible hit box), so they're easy
		-- to tap on a phone: about the figure's height on screen, and never under 28 pixels.
		local top = cam:WorldToViewportPoint(world + Vector3.new(0, 2.65, 0))
		local reach = math.max(28, math.abs(v.Y - top.Y) * 1.3)
		local d = (Vector2.new(v.X, v.Y) - at).Magnitude
		if d < reach and d < bestD then
			best, bestD = p, d
		end
	end
	return best
end

local function smallScreen(): boolean
	local v = workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize or Vector2.new(1280, 800)
	return math.min(v.X, v.Y) < 700
end

-- Brings a drawn town to life: returns a function that brings it up to date with a save, and one
-- that moves everything on by dt seconds (each frame).
function TownLife.attach(town: Folder): ((save: any) -> (), (rawDt: number) -> ())
	local origin: Vector3 = town:GetAttribute("Origin") :: any
	townOrigin = origin
	local carsFolder = town:WaitForChild("Cars")

	-- The player's cars' pieces, for showing the small ones only up close (client/CarDetail).
	-- By uid (a new model under the same uid, after the server draws it again, is tracked afresh).
	local serverDetails: { [string]: CarDetail.Detail } = {}
	local peopleFolder = Instance.new("Folder")
	peopleFolder.Name = "Townspeople"
	peopleFolder.Parent = workspace
	-- The gold star over each car on show (at most three): the SHOW button's star, modelled
	-- (tools/models/props/markers.mjs), turning just above the roof. Plain metal, not lit up, so the
	-- town's own light shades it.
	type Star = { parts: { BasePart }, sizes: { Vector3 }, offs: { CFrame }, k: number }
	local medals: { Star } = {}
	local starTime = 0
	local function newStar(): Star?
		-- (Nothing until its meshes are in: a stand-in box over a car would read as a glitch.)
		if not Builder.has("markers:show") or not Builder.complete("markers:show") then
			return nil
		end
		local model = Builder.build("markers:show")
		if not model then
			return nil
		end
		model.Name = "ShowcaseStar"
		local star: Star = { parts = {}, sizes = {}, offs = {}, k = 1 }
		for _, d in model:GetDescendants() do
			if d:IsA("BasePart") then
				d.Anchored, d.CanCollide, d.CanQuery, d.CanTouch, d.CastShadow = true, false, false, false, false
				d.Material = Enum.Material.SmoothPlastic
				d.Reflectance = 0.06
				table.insert(star.parts, d)
				table.insert(star.sizes, d.Size)
				table.insert(star.offs, d.CFrame)
			end
		end
		model.Parent = peopleFolder
		return star
	end
	local function stepStars(dt: number, eye: Vector3?)
		-- (Once a second: its full-detail meshes, when they've come since it was built.)
		if math.floor(starTime + dt) > math.floor(starTime) then
			for _, star in medals do
				for _, p in star.parts do
					Builder.sharpenPart(p)
				end
			end
		end
		starTime += dt
		local parts: { BasePart } = {}
		local cfs: { CFrame } = {}
		for i = 1, math.max(#stars, #medals) do
			local uid = stars[i]
			local a = uid and not taken[uid] and traffic.agents:get(uid)
			local car = if a and a.show > 0.05 then carsFolder:FindFirstChild(uid) :: Model? else nil
			local star = medals[i]
			if car and not star then
				star = newStar() :: Star
				if not star then
					return
				end
				medals[i] = star
			end
			if not star then
				continue
			end
			-- It grows and shrinks with its car as the car comes and goes, and is bigger from far off
			-- (the whole-town view), where its rim and facets would blur into specks.
			local far = if car and eye then (eye - car:GetPivot().Position).Magnitude else 0
			local big = 1 + STAR_GROW * math.clamp((far - 200) / 320, 0, 1)
			local k = if car then a.show * big else 0
			if math.abs(star.k - k) > 0.01 or (k == 0) ~= (star.k == 0) then
				star.k = k
				for n, p in star.parts do
					p.Transparency = if k > 0 then 0 else 1
					p.Size = star.sizes[n] * math.max(k, 0.01)
				end
			end
			if not car then
				continue
			end
			-- Over the roof (where the car wears a hat, clear of one), wherever the car really is.
			local spot = (Catalog.HAT_SPOTS or {})[car:GetAttribute("Model")]
			local roof = math.max(5.5, if spot then spot[2] else 0) * car:GetScale()
			local t = starTime * 1.1 + i * 1.3
			local at = car:GetPivot().Position + Vector3.new(0, roof + STAR_GAP + (big - 1) * 2.7 + math.sin(t * 1.4) * 0.35, 0)
			-- Leaned back towards the camera, so it's a star from the town view and from the street,
			-- and turning slower while a face is towards you.
			local face = CFrame.new(at)
			local to = if eye then eye - at else Vector3.zAxis
			local flat = Vector3.new(to.X, 0, to.Z).Magnitude
			if to.Magnitude > 0.1 then
				face *= CFrame.Angles(0, math.atan2(to.X, to.Z), 0) * CFrame.Angles(-math.min(math.atan2(math.max(to.Y, 0), flat), STAR_LEAN), 0, 0)
			end
			face *= CFrame.Angles(0, t - 0.42 * math.sin(2 * t), 0)
			for n, p in star.parts do
				local off = star.offs[n]
				table.insert(parts, p)
				table.insert(cfs, face * CFrame.new(off.Position * star.k) * off.Rotation)
			end
		end
		if #parts > 0 then
			workspace:BulkMoveTo(parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
		end
	end
	local maxPeople = if smallScreen() then 20 else 44
	local people: { Person } = {}
	local graph: any = nil
	local places: Places? = nil
	local graphKey = ""
	local peopleKey = ""

	local function updatePeople(save: any)
		local roads = save.roads or {}
		local buildings = save.buildings or {}
		local foot = {}
		for _, b in buildings do
			table.insert(foot, `{b.uid}:{b.def}:{b.x}:{b.z}:{b.rot or 0}`)
		end
		local land = save.land or data.START_LAND
		local gk = table.concat(roads, ";") .. "|" .. table.concat(foot, "|") .. "|" .. table.concat(land, ";")
		if gk ~= graphKey then
			graphKey = gk
			graph = walk.buildWalkGraph(lualib.__TS__New(lualib.Set, roads), buildings, land)
			places = destinations(graph)
			clubsNow = (places :: Places).clubs
			table.clear(queues)
			-- Anyone walking re-plans from where they stand; the simple way: home, indoors.
			for _, p in people do
				p.queue = nil
				if p.state == "walk" or p.state == "linger" or p.state == "queue" then
					leaveCrossing(p)
					p.state = "inside"
					p.at = `b{p.home}`
					p.timer = rand(1, 6)
				end
			end
		end
		-- Two per house (more in upgraded ones), plus a few as the town levels up.
		local homes, sizes = {}, {}
		local fallback = nil
		for _, n in graph.nodes do
			if n.kind == "b" then
				fallback = fallback or n
				if data.buildingDef(n.def).kind == "house" then
					table.insert(homes, n)
				end
			end
		end
		for _, b in buildings do
			if data.buildingDef(b.def).kind == "house" then
				sizes[b.uid] = data.houseResidents(data.buildingLevel(b))
			end
		end
		local wanted = {}
		if #homes > 0 then
			local function size(h: any): number
				return sizes[h.uid] or data.houseResidents(1)
			end
			local most = 0
			for _, h in homes do
				most = math.max(most, size(h))
			end
			for i = 0, most - 1 do
				for _, h in homes do
					if i < size(h) then
						table.insert(wanted, { id = `{h.uid}:{i}`, home = h })
					end
				end
			end
			local count = {}
			for _, h in homes do
				count[h.uid] = size(h)
			end
			for i = 0, math.min(10, math.floor((save.level or 1) / 2)) - 1 do
				local h = homes[i % #homes + 1]
				local n = count[h.uid]
				count[h.uid] = n + 1
				table.insert(wanted, { id = `{h.uid}:{n}`, home = h })
			end
		elseif fallback then
			for i = 0, 3 do
				table.insert(wanted, { id = `{fallback.uid}:{i}`, home = fallback })
			end
		end
		local ids = {}
		for i = 1, math.min(#wanted, maxPeople) do
			table.insert(ids, wanted[i].id)
		end
		local pk = table.concat(ids, ",")
		if pk == peopleKey then
			return
		end
		peopleKey = pk
		local old: { [string]: Person } = {}
		for _, p in people do
			old[p.id] = p
		end
		local next: { Person } = {}
		for i = 1, math.min(#wanted, maxPeople) do
			local w = wanted[i]
			local had: Person? = old[w.id]
			local p: Person
			if had then
				p = had
				old[w.id] = nil
			else
				p = person(w.id, w.home.uid, w.home.center)
				p.fig = figure(p, peopleFolder)
			end
			table.insert(next, p)
		end
		for _, p in old do
			leaveCrossing(p)
			if p.fig then
				p.fig.model:Destroy()
			end
		end
		people = next
		TownLife._crowd = next
	end

	local function update(save: any)
		if not save then
			return
		end
		lastSave = save
		updateTraffic(save)
		drawSignals(origin, drivenRoads(save))
		updatePeople(save)
	end
	refresh = function()
		if lastSave then
			updateTraffic(lastSave)
		end
	end
	modelOf = function(uid: string): Model?
		return carsFolder:FindFirstChild(uid) :: Model?
	end
	local parked: { [string]: boolean } = {}
	-- If the player's character ever ends up under their town's ground (fallen through before it
	-- streamed in), it's stood back on top.
	local nextCheck = 0
	local function rescueFall()
		local character = Players.LocalPlayer and Players.LocalPlayer.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if not (character and root and humanoid) or root.Anchored then
			return
		end
		local p = root.Position
		local flat = Vector3.new(p.X - origin.X, 0, p.Z - origin.Z)
		-- (Frostfall Cavern lies under the mountains' ground on purpose: shared/IceCave.)
		if p.Y > origin.Y - 2.5 or flat.Magnitude > 1900 or IceCave.inside(p.X, p.Y, p.Z) or Cove.inGrotto(p.X, p.Y, p.Z) then
			return
		end
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = { character }
		local hit = workspace:Raycast(Vector3.new(p.X, origin.Y + 3, p.Z), Vector3.new(0, -6, 0), params)
		local top = if hit then hit.Position.Y else origin.Y
		character:PivotTo(CFrame.new(p.X, top + humanoid.HipHeight + root.Size.Y / 2 + 0.1, p.Z) * root.CFrame.Rotation)
		root.AssemblyLinearVelocity = Vector3.zero
	end

	-- Town cars easing back into their lanes after a crash: from where they stopped, time left.
	local easing: { [string]: { from: CFrame, left: number } } = {}
	local awayLeft = 0
	local function step(rawDt: number)
		local dt = math.min(rawDt, 0.1)
		nextCheck -= rawDt
		if nextCheck <= 0 then
			nextCheck = 1
			rescueFall()
		end
		local cam0 = workspace.CurrentCamera
		local eyeAt = if cam0 then cam0.CFrame.Position else nil
		if eyeAt and math.max(math.abs(eyeAt.X - origin.X), math.abs(eyeAt.Z - origin.Z)) > TOWN_REACH + AWAY then
			awayLeft -= rawDt
			if awayLeft <= 0 then
				awayLeft = AWAY_EVERY
				traffic:step(0.1)
			end
			return
		end
		local see = InView.now()
		traffic:step(dt)
		stepSignals()
		-- The cars: each server model goes where the sim has it, at its town size.
		-- A car the player has taken stays wherever they left it.
		for _, m in carsFolder:GetChildren() do
			if not m:IsA("Model") or taken[m.Name] then
				continue
			end
			local a = traffic.agents:get(m.Name)
			if not a then
				-- Checked every frame: the server parks its models again whenever the town changes,
				-- which would leave them sitting (and floating) on their lots.
				if not parked[m.Name] or m:GetAttribute("TownLife") == nil or m:GetPivot().Position.Y > HIDDEN.Position.Y + 1 then
					parked[m.Name] = true
					m:SetAttribute("TownLife", true)
					m:PivotTo(HIDDEN)
				end
				continue
			end
			parked[m.Name] = nil
			m:SetAttribute("TownLife", true)
			local k = (scaleOf[m.Name] or 0.8) * math.max(0.01, a.show)
			if math.abs(m:GetScale() - k) > 0.001 then
				m:ScaleTo(k)
			end
			local tilt = if a.stalled and a.tow == 0 then 0.06 else 0
			local at = origin + Vector3.new(a.x * S, 0.02 * S, a.z * S)
			-- Out of view (where it should be, and where its model really stands: the server may have
			-- parked it again) and not close by: left there until it could be seen again.
			local was = m:GetPivot().Position
			local seen = not eyeAt or see(at, CAR_R) or see(was, CAR_R) or (at - eyeAt).Magnitude < CAR_NEAR or (was - eyeAt).Magnitude < CAR_NEAR
			if not seen and not easing[m.Name] then
				local d = serverDetails[m.Name]
				if d and d.wheels then
					d.wheels.last = nil -- (its wheels don't spin to catch up when it's back)
				end
				continue
			end
			local pose = CFrame.new(at) * CFrame.Angles(0, a.yaw, 0) * CFrame.Angles(0, 0, tilt)
			-- Hit by the player's car (client/Crashes): knocked aside, it holds its place on the
			-- road until its driver pulls back in (easing back over a moment).
			local key = `town:{m.Name}`
			local back = easing[m.Name]
			local shown = if back then back.from:Lerp(pose, 1 - math.clamp(back.left / 1.2, 0, 1) ^ 2) else pose
			local crashed = Crashes.car(key, m, shown, pose, dt)
			if crashed then
				a.v = 0
				shown = crashed
				easing[m.Name] = { from = crashed, left = 1.2 }
			elseif back then
				back.left -= dt
				if back.left <= 0 then
					easing[m.Name] = nil
				end
			end
			-- The player's own cars, from the server: tracked here, for their wheels.
			local d = serverDetails[m.Name]
			if not d or d.model ~= m then
				d = CarDetail.track(m)
				serverDetails[m.Name] = d
			end
			if d and eyeAt then
				-- (Signalling for the next junction it turns at.)
				d.signal = 0
				local way = -a.s
				for i = a.ci + 1, math.min(#a.legs, a.ci + 3) do
					local leg = a.legs[i]
					if leg.turn == 1 and leg.junction and not crashed then
						-- (Ways: 0 +x, 1 -x, 2 +z, 3 -z; right of +x is +z.)
						local right = ({ [0] = 2, 3, 1, 0 })[leg.inDir]
						d.signal = if leg.outDir == right then 1 else -1
						break
					end
					way += leg.c.len
					if way * S > 22 then
						break
					end
				end
				CarDetail.place(d, shown, (at - eyeAt).Magnitude, dt)
			else
				m:PivotTo(shown)
			end
		end
		stepStars(dt, eyeAt)
		-- The townspeople.
		if graph and places then
			local night = clock.nightAmount(clock.dayPhase(ClockShift.now())) > 0.5
			local wag = os.clock()
			local cam = workspace.CurrentCamera
			local eye = if cam then cam.CFrame.Position else nil
			local parts: { BasePart } = {}
			local cfs: { CFrame } = {}
			bouncers(dt)
			for i, p in people do
				-- Someone far off moves once it would show (InView.every: under a pixel in between),
				-- someone out of view ten times a second and without their figure. (The first turn is
				-- staggered, so a crowd's moves are spread over the frames.)
				local owed = (p.owed or (i % 4) / 120) + dt
				local at = origin + Vector3.new(p.pos[1], 0, p.pos[2]) * S
				local seen = not eye or not p.drawnAt or see(at, PERSON_R) or see(p.drawnAt, PERSON_R)
				local every = if not seen then UNSEEN elseif eye then InView.every((at - eye).Magnitude, LIMB_SPEED) else 0
				if owed < every - 0.002 then
					p.owed = owed
					continue
				end
				p.owed = 0
				updatePerson(graph, places, p, math.min(owed, 0.1), night)
				if seen and p.fig and p.fig.model.Parent then
					draw(origin, p, wag, eye, parts, cfs)
					p.drawnAt = origin + Vector3.new(p.pos[1], 0, p.pos[2]) * S
				end
			end
			followThought(people)
			if #parts > 0 then
				workspace:BulkMoveTo(parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
			end
		end
	end
	-- Tap someone to see what they're up to; a tap anywhere else (not a drag to pan) closes it.
	local down: { [InputObject]: Vector2 } = {}
	local function isTap(input: InputObject): boolean
		return input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch
	end
	UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
		if isTap(input) and not processed then
			down[input] = Vector2.new(input.Position.X, input.Position.Y)
		end
	end)
	UserInputService.InputEnded:Connect(function(input: InputObject)
		local from = down[input]
		down[input] = nil
		if not from then
			return
		end
		local at = Vector2.new(input.Position.X, input.Position.Y)
		if (at - from).Magnitude > 6 then
			return
		end
		local p = tapped(people, at)
		local head = p and headOf(p)
		if p and head then
			local where, there = whereOf(p)
			Thought.show(p.id, head, where, there, thoughtOf(p), true)
		else
			Thought.hide()
		end
	end)
	TownLife._people = function(): { Person }
		return people
	end
	return update, step
end

-- Puts a visitor's cars on the town's roads, or takes them off (empty): leaving visitors fade out
-- where they are. Each spec: { uid, len, wid, cruise, stalled }.
function TownLife.setGuests(list: { any })
	guests = list
	refresh()
end

-- For a town nobody has brought to life (attach): keeps the traffic up to date with `save` and
-- moves it on by dt, for the visitor's cars alone.
function TownLife.drive(save: any, dt: number)
	lastSave = save
	updateTraffic(save)
	traffic:step(dt)
end

TownLife.running = false

function TownLife.start()
	local Town = require(script.Parent.Town) :: any
	local Remote = require(script.Parent.Remote) :: any
	task.spawn(function()
		local folder: Folder? = nil
		while not folder do
			folder = Town.folder()
			if not folder then
				task.wait(0.5)
			end
		end
		local update, step = TownLife.attach(folder :: Folder)
		Remote.changed:Connect(function(snap)
			update(snap.save)
		end)
		if Remote.last then
			update(Remote.last.save)
		end
		TownLife.running = true
		RunService.RenderStepped:Connect(Away.gate(step))
	end)
end

-- Every car on the town's roads right now (the player's), for getting in:
-- uid -> model.
function TownLife.cars(): { [string]: Model }
	local out = {}
	traffic.agents:forEach(function(_, a: any, uid: string)
		local m = modelOf(uid)
		if m and a.show > 0.9 and not taken[uid] then
			out[uid] = m
		end
	end)
	return out
end

-- Takes a car off the road (the player is getting in): the sim lets go of it and its model
-- stays put for whoever moves it. Returns the model (nil while the town isn't streamed in: the
-- car is still kept out of the traffic, so it doesn't drive round the town while it's out).
function TownLife.take(uid: string): Model?
	local m = modelOf(uid)
	taken[uid] = true
	if m then
		CarDetail.darkModel(m)
	end
	Crashes.drop(`town:{uid}`)
	local a = traffic.agents:get(uid)
	if a then
		traffic:remove(a)
	end
	refresh()
	return m
end

-- A car's model (the player's, from the server) by uid.
function TownLife.modelOf(uid: string): Model?
	return modelOf(uid)
end

-- Gives a taken car back to the town's traffic (it fades in somewhere on the roads).
function TownLife.give(uid: string)
	if not taken[uid] then
		return
	end
	taken[uid] = nil
	local m = modelOf(uid)
	if m then
		m:PivotTo(HIDDEN)
	end
	refresh()
end

-- The middle of the nearest road tile to world point p, on the ground, when p is on this town's
-- land (nil outside it, or before the traffic has roads).
function TownLife.roadNear(p: Vector3): Vector3?
	local o = townOrigin
	if not o or math.abs(p.X - o.X) > TOWN_REACH or math.abs(p.Z - o.Z) > TOWN_REACH then
		return nil
	end
	local best: Vector3?, bestD = nil, math.huge
	local net = traffic.net
	if not net or not net.layout then
		return nil
	end
	net.layout.tiles:forEach(function(_, t: any)
		local w = grid.toWorld(t.x, t.z)
		local at = o + Vector3.new(w[1], 0, w[2]) * S
		local d = (Vector3.new(at.X - p.X, 0, at.Z - p.Z)).Magnitude
		if d < bestD then
			best, bestD = at, d
		end
	end)
	return best
end

TownLife._traffic = traffic
TownLife._crossingSignal = crossingSignal
TownLife._person = person
TownLife._figure = figure
TownLife._draw = draw
-- Where someone's drawn, in studs from the town's middle.
TownLife._shownAt = function(p: Person): (number, number)
	return p.pos[1] * S, p.pos[2] * S
end
TownLife._walkDog = walkDog
TownLife._updatePerson = updatePerson
TownLife._thoughtOf = thoughtOf
TownLife._whereOf = whereOf
TownLife._tapped = tapped
TownLife._queues = queues
-- (A club to queue at, for tools/emulate/queue.luau, and the bouncer's next look at the line.)
function TownLife._club(c: any, dt: number)
	clubsNow = { c }
	bouncers(dt)
end

-- The townspeople's figures, for other crowds drawn the same way (client/ClubLife): a new
-- person's look (from an id), a figure for it (`scale` for a bigger one), posing it and hiding it.
TownLife.person = person
TownLife.figure = figure
TownLife.pose = pose
TownLife.hideFigure = hide
TownLife.LEG = LEG
TownLife.UNIT = K -- studs to one of those
-- How high a seated figure's hips are, in model units (client/InsidePeople sits shoppers and diners down).
TownLife.SIT_HIP = SIT_HIP
TownLife.BENCH_HIP = BENCH_HIP
TownLife.THIGH = THIGH
TownLife.SHIN = SHIN
-- Studs per model unit of a grown-up's figure (LotPeople steps their legs to match the ground).
TownLife._K = K
-- The blocky body's sizes (model units), for code that dresses one itself.
TownLife.LIMB = LIMB
TownLife.ARM = ARM
TownLife.CHEST_W = CHEST_W
TownLife.CHEST_D = CHEST_D
TownLife.HEAD_D = HEAD_D

return TownLife
