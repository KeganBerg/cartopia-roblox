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
local Builder = require(Shared:WaitForChild("Models"):WaitForChild("Builder")) :: any
local Farmland = require(script.Parent.Farmland) :: any
local WorldLife = require(script.Parent.WorldLife) :: any
local CarDetail = require(script.Parent.CarDetail) :: any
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
}
type Beast = {
	a: any, -- IslandFolk's Animal
	parts: { { BasePart } }, -- one set for each (a fish school: each fish)
	rests: { CFrame },
	flaps: { { axis: string, side: number, pivot: CFrame }? },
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
		local flaps = {}
		-- The flapping pieces turn about the body's side (birds' wings: the shoulder; legs and
		-- flippers about where they join).
		local body = 1
		for _, p in pieces do
			if p.n == "BirdBody" then
				body = p.w / 0.9
			end
		end
		for k, p in pieces do
			local side = p.side
			if side then
				local axis = if string.match(p.n, "^Wing") then "z" elseif string.match(p.n, "^Flipper") then "y" else "x"
				local px = if axis == "z" then side * 0.45 * body else p.u
				flaps[k] = { axis = axis, side = side, pivot = CFrame.new(px, p.y, if axis == "z" then 0 else p.v) }
			end
		end
		for _ = 1, (if a.kind == "fish" then a.n or 6 else 1) do
			local parts
			parts, rests = partsOf(pieces, parent)
			table.insert(sets, parts)
		end
		table.insert(beasts, { a = a, parts = sets, rests = rests, flaps = flaps, shown = true })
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
		base = CFrame.new(x, Island.WATER + 0.42, z) * CFrame.Angles(0, heading + math.pi / 2, 0)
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
		local bcf = CFrame.new(x, Island.WATER + 0.1, z) * CFrame.Angles(0, heading, 0) * CFrame.Angles(if doing == "ride" then -0.06 else 0, 0, 0)
		for i, part in f.props do
			table.insert(list, part)
			table.insert(cfs, bcf * f.rests[i])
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
		local swing = math.sin(beat * 2 * math.pi)
		for k, part in set do
			local rest = b.rests[k]
			local fl = b.flaps[k]
			if fl then
				local ang
				if fl.axis == "z" then
					ang = CFrame.Angles(0, 0, fl.side * swing * 0.6)
				elseif fl.axis == "y" then
					ang = CFrame.Angles(0, fl.side * swing * 0.45, 0)
				else
					ang = CFrame.Angles(swing * 0.35, 0, 0)
				end
				rest = fl.pivot * ang * fl.pivot:Inverse() * rest
			end
			table.insert(list, part)
			table.insert(cfs, cf * rest)
		end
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
		end
	end
	for _, b in beasts do
		hideBeast(b, list, cfs)
	end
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
			if r.model then
				r.model:PivotTo(cf)
				if r.detail then
					CarDetail.lod(r.detail, far)
					CarDetail.wheels(r.detail, cf, dt)
				end
			elseif r.parts and r.rests then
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

function IslandLife.start()
	local step = IslandLife.attach()
	RunService.Heartbeat:Connect(function(dt: number)
		step(dt)
	end)
end

return IslandLife
