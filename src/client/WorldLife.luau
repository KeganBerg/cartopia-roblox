--!strict
-- Life on the shared world's roads between the plots (server/World): everyday cars driving the
-- road grid, keeping to their lane, following the car in front, turning at the crossroads and
-- stopping for the player, and street lamps, bushes and rocks along the verges.
--
-- It all runs here on the client, like TownLife: each player sees their own traffic. Only what's
-- near the camera is drawn (the verges in stretches, built as they come near and cleared as they
-- go), so phones stay smooth. The cars are the game's real models, with their small pieces hidden
-- far off (client/CarDetail). They can be got in like the town's (client/GetIn).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Game = Shared:WaitForChild("Game")
local data = require(Game:WaitForChild("data")) :: any
local Builder = require(Shared:WaitForChild("Models"):WaitForChild("Builder")) :: any
local Paint = require(Shared.Models:WaitForChild("Paint")) :: any
local Catalog = require(Shared.Models:WaitForChild("Catalog")) :: any
local Detail = require(script.Parent:WaitForChild("Detail"))
local TownCamera = require(script.Parent:WaitForChild("TownCamera")) :: any
local CarDetail = require(script.Parent:WaitForChild("CarDetail"))
local HallOfFame = require(script.Parent:WaitForChild("HallOfFame"))
local TownSquare = require(Shared:WaitForChild("TownSquare")) :: any
local TownLink = require(Shared:WaitForChild("TownLink")) :: any
local StuntPark = require(Shared:WaitForChild("StuntPark")) :: any
local Dragway = require(Shared:WaitForChild("Dragway")) :: any
local Derby = require(Shared:WaitForChild("Derby")) :: any
local Sparkplug = require(Shared:WaitForChild("Sparkplug")) :: any
local HubCircuit = require(Shared:WaitForChild("HubCircuit")) :: any
local SoccerField = require(Shared:WaitForChild("SoccerField")) :: any
local MotorRow = require(Shared:WaitForChild("MotorRow")) :: any
local HubEvents = require(Shared:WaitForChild("HubEvents")) :: any
local RoadClear = require(Shared:WaitForChild("RoadClear")) :: any
local Signposts = require(Shared:WaitForChild("Signposts")) :: any
local CityStreets = require(Shared:WaitForChild("CityStreets"))
local Metro = require(Shared:WaitForChild("Metro")) :: any
local Downtown = require(Shared:WaitForChild("Downtown")) :: any
local Landscape = require(Shared:WaitForChild("Landscape")) :: any
local Crashes = require(script.Parent:WaitForChild("Crashes"))
local InView = require(script.Parent:WaitForChild("InView"))
local ServiceFleet = require(Shared:WaitForChild("ServiceFleet")) :: any
local Sfx = require(script.Parent:WaitForChild("Sounds"):WaitForChild("Sfx")) :: any
local Emergency = require(script.Parent:WaitForChild("Emergency"))
local CarDoor = require(script.Parent:WaitForChild("CarDoor")) :: any
local CityServices = require(Shared:WaitForChild("CityServices")) :: any
local Crash = require(Shared:WaitForChild("Crash")) :: any
local RaceCourse = require(Shared:WaitForChild("RaceCourse"))
local TownLife = require(script.Parent:WaitForChild("TownLife")) :: any
local PeopleMotion = require(script.Parent:WaitForChild("PeopleMotion")) :: any
local Ragdoll = require(script.Parent:WaitForChild("Ragdoll"))

local TownTrees = require(script.Parent:WaitForChild("TownTrees"))
local Away = require(script.Parent.Away)

local WorldLife = {}

local CARS = 30
local CARS_PHONE = 16
-- ... and at most this many of them in the cities at once (their buses, trucks and emergency
-- vehicles, shared/ServiceFleet, come on top): room to drive (Kegan, 2026-12-28: "too dense").
local CITY_CARS = 14
local CITY_CARS_PHONE = 9
local SCALE = 0.8 -- the size cars are drawn at (server/Drive.SCALE)
local LANE = 0.25 -- of the road's width, right of the middle
local GAP = 22 -- studs between the middles of a stopped car and the one in front
local HEADWAY = 0.8 -- and seconds kept behind it on the move, so nobody rides a bumper
local SHOWN = 1400 -- studs from the camera a car is drawn within; past it, it comes back nearer
-- How far from the camera it comes back: just inside SHOWN, so cars drive in from the distance
-- rather than popping up close by.
local RESPAWN_NEAR, RESPAWN_FAR = 1150, 1350
-- In the cities (shared/CityStreets: Velora City, its highway and Downtown Highvale) the streets
-- are closer together and the towers hide what's round the corner, so the traffic stays nearer the
-- player: drawn within CITY_SHOWN, coming back between CITY_NEAR and CITY_FAR (and never closer
-- than 3/4 of CITY_FAR on the street the player is looking along).
local CITY_SHOWN = 820
local CITY_NEAR, CITY_FAR = 300, 720
-- A city car's middle, right of its street's, coming up to a turn and round it. On the straight it
-- keeps right over by the kerb instead (sideWant), so the middle of the street stays open: the
-- player can always drive between the two ways' traffic, moving or queueing at a light.
local CITY_LANE = 5.5
local TURN_IN = 75 -- studs before a crossing it's turning at that it comes over to CITY_LANE
-- The player driving through a crossing: cars that would cut across wait at their line while the
-- player's this close to it (seconds at the player's speed), if they can still stop.
local GIVE_WAY = 2.6
local GIVE_WAY_FROM = 18 -- studs a second: a player going slower takes their turn
-- Room kept (studs) between a city car and a car parked at the kerb or one coming the other way,
-- and between it and the kerb when it pulls in; and how fast it eases across its lane for them.
local SIDE_GAP = 0.35
local KERB_GAP = 0.5
local SIDE_EASE = 7 -- studs a second
local SIDE_STEER = 0.25 -- of its speed, at most
local SLANT = 0.9 -- radians a second its nose turns for it, at most
-- Corners: a car takes a turn on a quarter circle from its lane into the new one, slowing to the
-- speed that circle allows before it and picking up again after.
local BEND = 14 -- a right turn's radius at least (a left's is wider by both lanes)
local SIDE_PULL = 11 -- studs/s² sideways round a corner: the speed a corner allows is √(this × radius)
local EASE_IN = 14 -- studs/s² it slows at on the way in to a corner (gently, not a stamp on the brakes)
local FOLLOW_EASE = 28 -- studs/s² it slows at coming up behind something slower
local LIGHT_EASE = 30 -- studs/s² it slows at coming up to a red light or a crossing it waits at
local PICK_UP = 18 -- studs/s² it speeds up at (easing off as it nears the speed it wants)
local STOP = 28 -- a car waiting at a red light: its middle this far short of the crossing's
local VERGE_NEAR = 1100 -- verge stretches within this are built...
local VERGE_FAR = 1500 -- ...and cleared past this
local STRETCH = 700 -- studs of road per verge stretch
local HIDDEN = CFrame.new(0, -10000, 0)
-- Round a car (or truck) the screen's checked for it, and how near the camera (studs) it's moved seen
-- or not: the player's car can run into it there.
local SEE_R = 32 + InView.SHADOW
local ALWAYS = 200
local HAND_BACK = 300 -- a police car back from a chase (WorldLife.join) leaves once it's unseen this far off

-- A road network the traffic drives: straight roads on a grid, in its own frame (x across, z
-- along; turned into the world by `frame`). Roads along x lie on z = zs[j], crossing the roads
-- along z at x = xs[i]; a road runs between the outer crossings unless `ends` says otherwise.
type Net = {
	name: string,
	frame: CFrame,
	lane: number, -- a car's middle, right of its road's
	width: number, -- the road's width (for spotting the player in a car's way)
	top: number,
	height: ((x: number, z: number) -> number)?, -- the road's top where it isn't flat
	xs: { number },
	zs: { number },
	ends: { [string]: { number } }, -- "x<line>" / "z<line>": that road's own ends
	district: CityStreets.District?, -- a city: traffic lights at its inner crossings
	shown: number,
	near: number,
	far: number,
	-- A car at the end of one of its roads: true if it's been sent on elsewhere (another net).
	exit: ((c: Car, rng: Random) -> boolean)?,
	ready: ((Car) -> boolean)?, -- whether there's room now where the road's end hands it on
	-- Whether a car coming up to the crossing on l will go on to another net at the road's end
	-- there (decided as it comes up, so it doesn't start round the corner instead).
	leave: ((c: Car, l: number, rng: Random) -> boolean)?,
}

type Car = {
	uid: string,
	model: Model,
	detail: CarDetail.Detail,
	net: Net,
	along: "x" | "z", -- the axis it drives along (in its net's frame)
	line: number, -- the road's other coordinate
	dir: number, -- +1 or -1 along the axis
	s: number, -- where along the axis
	v: number,
	cruise: number,
	shown: CFrame?, -- where it's drawn (eases after the sim through turns)
	taken: boolean,
	away: boolean, -- off the roads while the player looks down on their town
	idle: number, -- seconds before it tries again for a road near the camera (none was)
	hold: string?, -- the crossing whose light it's stopping for (till it's green)
	plan: number?, -- the next crossing, once it's decided what to do there
	turn: number, -- 0: straight on there; else turning, then heading this way (+1 / -1)
	bend: Bend?, -- round a corner: already in the new lane (s where the arc's left to go puts it)
	off: CFrame, -- where it's drawn from where it is, easing out (after a crash, or a jump onto a road)
	last: CFrame?, -- where it was last frame (to spot a jump)
	back: number, -- seconds left easing back into its lane after a crash (client/Crashes)
	-- The city's service vehicles (shared/ServiceFleet): only on the city streets, never got into.
	service: boolean?,
	-- An emergency vehicle's light bar (two Neon halves), how long it stays out on its call, when
	-- it's next called out, and when its siren next sounds.
	flash: { BasePart }?,
	bar: any?, -- (its light bar's shape, ServiceFleet)
	call: number?,
	nextCall: number?,
	siren: number?,
	-- 0..1: pulled over for an emergency vehicle coming up behind.
	yield: number?,
	-- Sent to an emergency (client/Emergency): where to, and how it's getting on. kerb (0..1): how
	-- far it's pulled in to the kerb, parking there and easing back out after.
	job: Job?,
	kerb: number?,
	held: number?, -- seconds an emergency vehicle's waited for room round its corner
	-- On a city street: how far right of the road's middle it's drawn (studs), easing toward its
	-- lane, pull-over or kerb but never into a parked car or one coming the other way (sideStep).
	lat: number?,
	-- The city crossing it's gone into (or is going into): `{x},{z}` in its net, and where that is.
	-- Nobody crossing its way goes in till it's out (boxStep).
	inBox: string?,
	box: Vector3?,
	boxNet: Net?,
	slant: number?, -- the way its nose is turned moving across (radians, + to the right)
	-- A police car back from a chase (client/Police): driven as any other till it's out of sight, then
	-- handed back.
	giveBack: ((Model, CarDetail.Detail, { BasePart }) -> ())?,
	over: boolean?, -- (out of sight: to be handed back)
	mid: number?, -- 0..1, how far it's moved over toward the road's middle (rushing to a call)
	waitTurn: number?, -- seconds it's waited in a crossing to turn
	-- Off a race's course with nowhere to turn (courseFade): 0..1 gone, and its pieces as they were.
	gone: number?,
	pieces: { [BasePart]: number }?,
	-- A motorbike's rider (a townsperson's figure in a helmet, client/TownLife), how they sit on
	-- it, and their bones as last drawn (to send them flying from).
	rider: any?,
	seat: Seat?,
	riderBones: { CFrame }?,
}

-- Where a motorbike's rider sits (studs, from the bike's pivot on the road) and how: hips, torso
-- lean, thighs and knees, arms out to the grips.
type Seat = { y: number, z: number, lean: number, thigh: number, knee: number, reach: number, spread: number }

-- An emergency vehicle's call: the street the call's on (along, line) and where on it (s); it
-- parks `short` studs before that, then reports in.
type Job = {
	call: Emergency.Call,
	along: "x" | "z",
	line: number,
	s: number,
	short: number,
	parked: boolean,
	reported: boolean,
	fx: { Instance }, -- its water spray (the fire engine), cleared when it leaves
}

-- Where a job's call is along `axis` (net frame).
local function goalOn(j: Job, axis: "x" | "z"): number
	return if j.along == axis then j.s else j.line
end

local function sign(v: number): number
	return if v < 0 then -1 else 1
end

-- A quarter circle round a corner, in the net's frame (x, z as a Vector2's X, Y): from heading h0
-- into heading h1 about `center`, `d` of its `len` gone; and the lane it left, from s (for anyone
-- following it there).
type Bend = {
	center: Vector2,
	h0: Vector2,
	h1: Vector2,
	r: number,
	len: number,
	d: number,
	along: "x" | "z",
	line: number,
	dir: number,
	s: number,
	exit: number, -- s on the new road where it's round
	-- Off one net's road onto another's (their hand-overs): along a curve from one pose to the other
	-- instead (world), its len about the curve's.
	curve: { Vector3 }?, -- from, its way, to, its way
}

local cars: { Car } = {}
local route: (c: Car, at: number) -> number
local handBack: (c: Car) -> ()
local throwOff: (c: Car, at: CFrame, eye: Vector3, rng: Random, folder: Instance) -> ()
-- The road grid between the plots and every net the traffic drives (set by attach).
local theGrid: Grid? = nil
local nets: { Net } = {}
local netByName: { [string]: Net } = {}
local byUid: { [string]: Car } = {}
-- Where the knocked cars are this frame (client/Crashes).
local wrecks: { Vector3 } = {}
-- People out on a city's road (client/CityLife), whom cars stop for as they do for the player.
WorldLife.walkers = {} :: { Vector3 }
-- The police cars in a chase (client/Police) and their roadblocks: where, how fast, half their width.
WorldLife.cops = {} :: { { at: Vector3, vel: Vector3, hw: number } }
-- People knocked down (client/CityLife): nobody drives over them.
WorldLife.downs = {} :: { Vector3 }

-- Phones and low graphics settings (client/Detail): fewer of them.
local function phone(): boolean
	return Detail.low()
end

-- The everyday cars (as client/TownLife's townsfolk drive).
local function pool(): { any }
	local out = {}
	for _, c in data.CARS do
		if not c.bucks and (c.price or 0) > 0 and c.price <= 22000 and c.colors and #c.colors > 0 then
			table.insert(out, c)
		end
	end
	table.sort(out, function(a, b)
		return a.price < b.price
	end)
	return out
end

-- The grid: road lines at (k - 0.5) * pitch for k = -rings .. rings + 1, both ways.
type Grid = { pitch: number, width: number, rings: number, top: number, lines: { number }, reach: number }

local function gridOf(world: Instance): Grid
	local pitch = (world:GetAttribute("Pitch") :: number?) or 1400
	local rings = (world:GetAttribute("Rings") :: number?) or 2
	local lines = {}
	for k = -rings, rings + 1 do
		table.insert(lines, (k - 0.5) * pitch)
	end
	return {
		pitch = pitch,
		width = (world:GetAttribute("RoadWidth") :: number?) or 44,
		rings = rings,
		top = (world:GetAttribute("RoadTop") :: number?) or -0.5,
		lines = lines,
		reach = (2 * rings + 1) * pitch / 2,
	}
end

local function nearestOf(list: { number }, v: number): number
	local best, d = list[1], math.huge
	for _, l in list do
		if math.abs(l - v) < d then
			best, d = l, math.abs(l - v)
		end
	end
	return best
end

local function nearestLine(g: Grid, v: number): number
	return nearestOf(g.lines, v)
end

-- The lines the roads along `along` lie on, and the lines they cross.
local function roadsOf(n: Net, along: "x" | "z"): { number }
	return if along == "x" then n.zs else n.xs
end
local function crossesOf(n: Net, along: "x" | "z"): { number }
	return if along == "x" then n.xs else n.zs
end
local function other(along: "x" | "z"): "x" | "z"
	return if along == "x" then "z" else "x"
end

-- Where a road along `along` on `line` begins and ends.
local function span(n: Net, along: "x" | "z", line: number): (number, number)
	local e = n.ends[`{along}{line}`]
	if e then
		return e[1], e[2]
	end
	local c = crossesOf(n, along)
	return c[1], c[#c]
end

-- Whether the road along `along` on `line` is closed at s (a city's streets inside the Cartopia
-- Raceway's arena, shared/Metro.closed): no car goes there.
local function shut(n: Net, along: "x" | "z", line: number, s: number): boolean
	local d = n.district
	return d ~= nil and d.closed ~= nil and d.closed(along, line, s)
end

-- The turn (+1 / -1 along the road across, 0 straight on) for a car meeting the road across on
-- `l`, given the one it would like: never into a closed street, and never straight into one.
local function openTurn(c: Car, l: number, want: number, rng: Random): number
	local n = c.net
	local across = other(c.along)
	local function ok(t: number): boolean
		if t == 0 then
			local lo, hi = span(n, c.along, c.line)
			local past = l + c.dir * 2
			return past > lo and past < hi and not shut(n, c.along, c.line, past)
		end
		return not shut(n, across, l, c.line + t * 2)
	end
	if ok(want) then
		return want
	end
	local first = if rng:NextNumber() < 0.5 then 1 else -1
	for _, t in { first, -first, 0 } do
		if ok(t) then
			return t
		end
	end
	return want
end

-- The race this player's in: the stretches of each net's roads it runs down, by the net's name
-- (WorldLife.clearCourse), and when it was cleared. Their traffic keeps off them: cars on the side
-- streets wait at the lights, and the ones already on the course turn off it at the next crossing.
local courses: { [string]: RaceCourse.Course } = {}
local courseAt = 0
local COURSE_EXIT = 40 -- studs past a crossing its next street's looked at

local function racedOn(n: Net, along: "x" | "z", line: number, s: number, margin: number?): boolean
	local course = courses[n.name]
	return course ~= nil and RaceCourse.on(course, along, line, s, margin)
end

-- The way off the course (openTurn's: 0 straight on, +1 / -1 along the road across) at the crossing
-- on `l`, or nil if every street there is raced down, closed or ends.
local function wayOff(c: Car, l: number, rng: Random): number?
	local n = c.net
	local across = other(c.along)
	local function open(along: "x" | "z", line: number, s: number): boolean
		local lo, hi = span(n, along, line)
		return s > lo and s < hi and not shut(n, along, line, s) and not racedOn(n, along, line, s)
	end
	local first = if rng:NextNumber() < 0.5 then 1 else -1
	for _, t in { first, -first } do
		if open(across, l, c.line + t * COURSE_EXIT) then
			return t
		end
	end
	return if open(c.along, c.line, l + c.dir * COURSE_EXIT) then 0 else nil
end

local function heightAt(n: Net, x: number, z: number): number
	return if n.height then n.height(x, z) else n.top
end

-- How far world point p is from a net's roads (0 on or among them).
local function distanceTo(n: Net, p: Vector3): number
	local q = n.frame:PointToObjectSpace(Vector3.new(p.X, 0, p.Z))
	local dx = math.max(0, n.xs[1] - q.X, q.X - n.xs[#n.xs])
	local dz = math.max(0, n.zs[1] - q.Z, q.Z - n.zs[#n.zs])
	local best = math.sqrt(dx * dx + dz * dz)
	for key, e in n.ends do
		local along, line = string.sub(key, 1, 1), tonumber(string.sub(key, 2)) :: number
		local s = if along == "x" then q.X else q.Z
		local across = if along == "x" then q.Z else q.X
		local ds = math.max(0, e[1] - s, s - e[2])
		best = math.min(best, math.sqrt(ds * ds + (across - line) ^ 2))
	end
	return best
end

-- Each model's half length and half width, at the size traffic is drawn (from its parts in
-- Catalog.MODELS, mirrors and all), for keeping clear of the cars beside it.
local footprints: { [string]: { number } } = {}
local function footprint(id: string): (number, number)
	local f = footprints[id]
	if not f then
		local mx, mz = 0, 0
		for _, p in (Catalog.MODELS[id] or {}) :: { any } do
			if type(p[2]) == "number" and type(p[11]) == "number" then
				local cf = CFrame.new(p[2], p[3], p[4], p[5], p[6], p[7], p[8])
				local hx, hy, hz = p[9] / 2, p[10] / 2, p[11] / 2
				for _, a in { -1, 1 } do
					for _, b in { -1, 1 } do
						local q = cf * Vector3.new(a * hx, b * hy, hz)
						local r = cf * Vector3.new(a * hx, b * hy, -hz)
						mx = math.max(mx, math.abs(q.X), math.abs(r.X))
						mz = math.max(mz, math.abs(q.Z), math.abs(r.Z))
					end
				end
			end
		end
		-- (Nothing drawn yet: an everyday car's size.)
		f = if mx > 0 then { mz * SCALE, mx * SCALE } else { 5.5, 3.1 }
		footprints[id] = f
	end
	return f[1], f[2]
end

local function sizeOf(c: Car): (number, number)
	return footprint((c.model:GetAttribute("Build") or c.model:GetAttribute("Model") or "") :: string)
end

-- How far a car's kerb is from its road's middle (Velora's highway is wider).
local function kerbOf(c: Car): number
	local n = c.net
	if n.name == CityStreets.MERIDIAN.name and c.along == "z" and c.line == 0 and c.s < Metro.V0 then
		return Metro.HIGHWAY_HALF
	end
	return n.width / 2
end

-- Where a car wants to be across its road, right of the middle: its lane; nearer the middle while
-- an emergency vehicle rushes to a call; nearer the kerb pulling over for one, or parking at a call.
-- (On a city street, pulling over goes right in to the kerb, so there's room to get by.)
-- And on a city street, always: right over by the kerb unless it's turning or rushing to a call.
local function sideWant(c: Car): number
	local n = c.net
	local centre = ServiceFleet.CENTRE * (c.mid or 0) * (1 - (c.kerb or 0))
	local pull = ServiceFleet.PULL
	local over = (c.yield or 0) + (c.kerb or 0)
	if n.district then
		local _, hw = sizeOf(c)
		pull = math.max(pull, kerbOf(c) - KERB_GAP - hw - n.lane)
		local turning = c.bend ~= nil or (c.turn ~= 0 and c.plan ~= nil and math.abs((c.plan :: number) - c.s) < TURN_IN)
		if not turning and (c.call or 0) == 0 then
			over = 1
		end
	end
	return n.lane + math.min(1, over) * pull - centre
end

-- Where a car is on the road: its lane, right of the road's middle, facing the way it goes (and
-- tipped up or down a slope).
local function poseOf(c: Car): CFrame
	local n = c.net
	local lane = c.lat or sideWant(c)
	local b = c.bend
	if b then
		local k = b.curve
		if k then
			local t = math.clamp(b.d / b.len, 0, 1)
			local t2, t3 = t * t, t * t * t
			local p = k[1] * (2 * t3 - 3 * t2 + 1) + k[2] * (t3 - 2 * t2 + t) + k[3] * (3 * t2 - 2 * t3) + k[4] * (t3 - t2)
			local way = k[1] * (6 * t2 - 6 * t) + k[2] * (3 * t2 - 4 * t + 1) + k[3] * (6 * t - 6 * t2) + k[4] * (3 * t2 - 2 * t)
			return CFrame.new(p) * CFrame.Angles(0, math.atan2(way.X, way.Z), 0)
		end
		local a = b.d / b.r
		local h = b.h0 * math.cos(a) + b.h1 * math.sin(a)
		-- The bend runs down the middle of the lane: off to the side of it the same as on the straight.
		local p = b.center - b.h1 * (b.r * math.cos(a)) + b.h0 * (b.r * math.sin(a))
			+ Vector2.new(-h.Y, h.X) * (lane - n.lane)
		return n.frame * CFrame.new(p.X, heightAt(n, p.X, p.Y), p.Y) * CFrame.Angles(0, math.atan2(h.X, h.Y) - (c.slant or 0), 0)
	end
	local fx, fz = if c.along == "x" then c.dir else 0, if c.along == "z" then c.dir else 0
	-- Right of a car facing (fx, fz) is (-fz, fx).
	local x = (if c.along == "x" then c.s else c.line) - fz * lane
	local z = (if c.along == "z" then c.s else c.line) + fx * lane
	local y = heightAt(n, x, z)
	local pitch = 0
	if n.height then
		pitch = math.atan2(heightAt(n, x + fx * 4, z + fz * 4) - heightAt(n, x - fx * 4, z - fz * 4), 8)
	end
	-- Car models face +Z.
	return n.frame * CFrame.new(x, y, z) * CFrame.Angles(0, math.atan2(fx, fz) - (c.slant or 0), 0) * CFrame.Angles(-pitch, 0, 0)
end

-- Cars parked at the city streets' kerbs (shared/Metro's and shared/Downtown's "car" props, each
-- the model client/CityProps picks for it), by net and road (`{along}{line}`): where along the
-- road, how far off its middle (+ toward +x or +z) and their half length and width.
type Parked = { s: number, off: number, hl: number, hw: number }
local parkedOn: { [Net]: { [string]: { Parked } } } = {}

local function indexParked(props: { any })
	local list = pool()
	if #list == 0 then
		return
	end
	for _, n in nets do
		if not n.district then
			continue
		end
		local byRoad: { [string]: { Parked } } = {}
		for _, p in props do
			if p.name ~= "car" or math.abs(p.y - n.top) > 3 then
				continue
			end
			local def = list[p.seed % #list + 1]
			local hl, hw = footprint(def.id)
			local q = n.frame:PointToObjectSpace(Vector3.new(p.x, n.top, p.z))
			for _, along in { "x", "z" } :: { "x" | "z" } do
				local at = if along == "x" then q.X else q.Z
				local across = if along == "x" then q.Z else q.X
				for _, line in roadsOf(n, along) do
					-- (Those in the parking bays, just off the street, too: they stick out a little.)
					if math.abs(across - line) < n.width / 2 + 5 then
						local key = `{along}{line}`
						byRoad[key] = byRoad[key] or {}
						table.insert(byRoad[key], { s = at, off = across - line, hl = hl, hw = hw })
					end
				end
			end
		end
		parkedOn[n] = byRoad
	end
end

-- How far right of a city street's middle a car can be: where it wants to be (sideWant), but
-- never into a car parked at the kerb beside it (or just ahead, so it eases out in good time) nor
-- one coming the other way, and never over the kerb. It eases across, never jumps.
local function sideStep(c: Car, dt: number)
	local n = c.net
	if not n.district then
		c.lat = nil
		return
	end
	if c.bend and c.bend.curve then
		return -- (handed over from another net: the curve ends in its lane)
	end
	local want = sideWant(c)
	local hl, hw = sizeOf(c)
	local hi, lo = kerbOf(c) - KERB_GAP - hw, -math.huge
	if not c.bend then
		local road = parkedOn[n] and parkedOn[n][`{c.along}{c.line}`]
		local reach = hl + c.v * 0.8 + 4
		for _, p in road or {} do
			local d = (p.s - c.s) * c.dir
			if d > -(hl + p.hl + 1) and d < reach + p.hl then
				local side = if c.along == "x" then p.off * c.dir else -p.off * c.dir
				if side > 0 then
					hi = math.min(hi, side - p.hw - SIDE_GAP - hw)
				end
			end
		end
		for _, o in cars do
			if o ~= c and o.net == n and not o.taken and o.shown and o.along == c.along and o.line == c.line and o.dir == c.dir and not o.bend and c.lat and o.lat and c.lat ~= o.lat then
				-- Side by side the same way (an emergency vehicle that's come up beside someone pulled
				-- over for it): neither moves over into the other.
				local oh, ow = sizeOf(o)
				if math.abs(o.s - c.s) < hl + oh + 1 then
					local room = ow + hw + SIDE_GAP
					if (o.lat :: number) > (c.lat :: number) then
						hi = math.min(hi, (o.lat :: number) - room)
					else
						lo = math.max(lo, (o.lat :: number) + room)
					end
				end
			end
			if o ~= c and o.net == n and not o.taken and o.shown and o.along == c.along and o.line == c.line and o.dir ~= c.dir and not o.bend then
				local oh, ow = sizeOf(o)
				local d = (o.s - c.s) * c.dir
				if d > -(hl + oh + 1) and d < hl + oh + (c.v + o.v) * 0.5 + 4 then
					lo = math.max(lo, -(o.lat or sideWant(o)) + ow + hw + SIDE_GAP)
				end
			end
		end
	end
	local target = if lo > hi then (lo + hi) / 2 else math.clamp(want, lo, hi)
	local at = c.lat
	if not at or not c.shown then
		c.lat, c.slant = target, 0
	else
		-- It steers across: only as it rolls along (never sliding sideways on the spot), its nose
		-- turned the way it's going, no quicker than its wheels could turn it.
		local most = math.min(SIDE_EASE, c.v * SIDE_STEER)
		local way = math.atan2(math.clamp((target - at) * 1.6, -most, most), math.max(c.v, 1))
		local slant = c.slant or 0
		local turn = math.min(SLANT, c.v / 22) * dt
		slant += math.clamp(way - slant, -turn, turn)
		c.slant = slant
		c.lat = at + c.v * math.sin(slant) * dt
	end
end

-- Whether a car pulled over on a city street leaves room for an emergency vehicle (the widest,
-- rushing along nearer the middle) to get by.
local EMERGENCY_HW = 3.7
local function roomy(c: Car): boolean
	local _, hw = sizeOf(c)
	return (c.lat or sideWant(c)) - hw - SIDE_GAP >= c.net.lane - ServiceFleet.CENTRE + EMERGENCY_HW
end

-- Whether an emergency vehicle `e` has room to get by `o`, pulled over in its lane ahead of it.
local function roomBy(e: Car, o: Car): boolean
	local _, ew = sizeOf(e)
	local _, ow = sizeOf(o)
	return (o.lat or sideWant(o)) - ow - SIDE_GAP >= (e.lat or sideWant(e)) + ew
end

-- A road car: the real model, painted, at the size cars are driven at. Returns it with its detail.
local function carModel(id: string, color: string?): (Model?, CarDetail.Detail?)
	local m = Builder.build(id)
	if not m then
		return nil, nil
	end
	-- (The service vehicles come in their own livery.)
	if color then
		Paint.apply(m, Paint.jobOf({ color = color }))
	end
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanTouch = false
		end
	end
	local detail = CarDetail.track(m)
	CarDetail.far(detail, id)
	if math.abs(m:GetScale() - SCALE) > 1e-3 then
		m:ScaleTo(SCALE)
	end
	return m, detail
end

-- The motorbikes (the web's bike bodies): their riders sit on them as separate figures, drawn
-- without the rider baked in ("bike:<id>", tools/servicecars/apply.mjs), so a knock can throw them
-- off. Seat heights from the web's bike frames (CarModel.tsx BIKE), at the traffic's 8 studs a unit.
local U = 8
local SEATS: { [string]: Seat } = {
	scooter = { y = (0.4 + 0.07) * U, z = -0.1 * U, lean = 0.42, thigh = -1.05, knee = 1.35, reach = -1.15, spread = 0.3 },
	chopper = { y = (0.34 + 0.07) * U, z = -0.14 * U, lean = 0.12, thigh = -1.45, knee = 0.75, reach = -1.45, spread = 0.45 },
	sportbike = { y = (0.44 + 0.07) * U, z = -0.12 * U, lean = 0.8, thigh = -1.2, knee = 2.1, reach = -0.95, spread = 0.25 },
}
local riderCount = 0
local riders: Folder? = nil

-- A rider for a bike painted `color`: a townsperson in a helmet that matches, and a dark jacket.
local function makeRider(color: string): any
	riderCount += 1
	local p = TownLife.person(`{riderCount}:rider`, "", { 0, 0 })
	p.type = "walker"
	p.look.hair = "helmet"
	p.look.skirt, p.look.body = nil, "blocky" -- (the saddle poses are fitted to its legs)
	p.look.hat = color
	p.look.top = "jacket"
	p.look.coat = "#24282c"
	p.look.shorts = false
	p.look.shoes = "#1b1b1b"
	p.colors.pants = "#3b4a5a"
	if not riders then
		local f = Instance.new("Folder")
		f.Name = "Riders"
		f.Parent = workspace
		riders = f
	end
	local fig = TownLife.figure(p, riders)
	for _, x in fig.model:GetDescendants() do
		if x:IsA("BasePart") then
			x.CanCollide = false
			x.CanTouch = false
			x.CanQuery = false
		end
	end
	return fig
end

-- The rider in the saddle of a bike at `at`.
local function sitRider(c: Car, at: CFrame, eye: Vector3, list: { BasePart }, cfs: { CFrame })
	local seat = c.seat :: Seat
	local fig = c.rider
	local K = fig.k
	local HIP = 0.25
	local base = at * CFrame.new(0, seat.y - HIP * K, seat.z)
	local legs, arms = {}, {}
	for i, sd in { -1, 1 } do
		legs[i] = { seat.thigh, seat.knee }
		arms[i] = CFrame.Angles(seat.reach, 0, 0) * CFrame.Angles(0, 0, sd * seat.spread)
	end
	local look, tilt, nod = PeopleMotion.rider(fig, at, os.clock())
	c.riderBones = TownLife.pose(fig, base, { hip = HIP, lean = seat.lean, twist = 0, nod = -seat.lean * 0.7 + nod, look = look, tilt = tilt, legs = legs, arms = arms }, eye, list, cfs)
end

-- Bikes knocked over (and their riders thrown): the bike tumbles on its own (physics, on this
-- player's client), lies there a while and is cleared once nobody's near.
local dropped: { { model: Model, age: number } } = {}
-- Riders thrown off, for client/CityLife to look after (lying there, the ambulance, getting up).
WorldLife.thrown = {} :: { { fig: any, rag: Ragdoll.Ragdoll } }

local function tumble(m: Model, v: Vector3, spin: Vector3)
	local cf, size = m:GetBoundingBox()
	local box = Instance.new("Part")
	box.Name = "Tumble"
	box.Transparency = 1
	box.Size = Vector3.new(math.max(1.5, size.X * 0.8), math.max(1.5, size.Y * 0.75), math.max(2, size.Z * 0.9))
	box.CFrame = cf
	box.CanQuery = false
	box.CanTouch = false
	box.CustomPhysicalProperties = PhysicalProperties.new(0.8, 0.8, 0.1, 1, 1)
	box.Parent = m
	for _, x in m:GetDescendants() do
		if x:IsA("BasePart") and x ~= box then
			x.Anchored = false
			x.Massless = true
			x.CanCollide = false
			local w = Instance.new("WeldConstraint")
			w.Part0 = box
			w.Part1 = x
			w.Parent = x
		end
	end
	local me = Players.LocalPlayer and Players.LocalPlayer.Character
	if me then
		for _, x in me:GetDescendants() do
			if x:IsA("BasePart") and x.CanCollide then
				local nc = Instance.new("NoCollisionConstraint")
				nc.Part0 = box
				nc.Part1 = x
				nc.Parent = box
			end
		end
	end
	box.AssemblyLinearVelocity = v
	box.AssemblyAngularVelocity = spin
end

local function spawnCars(n: Net, folder: Folder)
	local list = pool()
	if #list == 0 then
		return
	end
	local count = if phone() then CARS_PHONE else CARS
	local rng = Random.new(7)
	for i = 1, count do
		local def = list[(i * 5) % #list + 1]
		local color = def.colors[(i * 3) % #def.colors + 1]
		-- (A motorbike without its rider, who rides as a figure of their own.)
		local seat = SEATS[def.body]
		local build = if seat and Builder.has(`bike:{def.id}`) then `bike:{def.id}` else def.id
		local m, detail = carModel(build, color)
		if not m or not detail then
			continue
		end
		local uid = `visitor:road:{i}`
		m.Name = uid
		m:SetAttribute("Uid", uid)
		m:SetAttribute("Model", def.id)
		m:SetAttribute("Build", build)
		m:SetAttribute("Color", color)
		m:PivotTo(HIDDEN)
		m.Parent = folder
		local cruise = rng:NextNumber(55, 85)
		local along: "x" | "z" = if i % 2 == 0 then "x" else "z"
		local lines = roadsOf(n, along)
		local lo, hi = span(n, along, lines[1])
		local line, s0 = lines[rng:NextInteger(1, #lines)], rng:NextNumber(lo, hi)
		for _ = 1, 12 do
			if not shut(n, along, line, s0) then
				break
			end
			line, s0 = lines[rng:NextInteger(1, #lines)], rng:NextNumber(lo, hi)
		end
		local c: Car = {
			uid = uid,
			model = m,
			detail = detail,
			net = n,
			along = along,
			line = line,
			dir = if rng:NextNumber() < 0.5 then 1 else -1,
			s = s0,
			v = cruise,
			cruise = cruise,
			shown = nil,
			taken = false,
			away = false,
			idle = 0,
			hold = nil,
			plan = nil,
			turn = 0,
			bend = nil,
			off = CFrame.identity,
			last = nil,
			back = 0,
		}
		if build ~= def.id then
			c.seat = seat
			c.rider = makeRider(color)
		end
		table.insert(cars, c)
		byUid[uid] = c
	end
end

-- An emergency vehicle's light bar: two Neon halves (with a glow for the night) laid over its
-- lenses, dark until it's out on a call.
local function lightBar(m: Model, bar: any): { BasePart }
	local U = ServiceFleet.UNIT
	local out = {}
	for _, sd in { -1, 1 } do
		local p = Instance.new("Part")
		p.Name = "Flash"
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		p.Material = Enum.Material.Neon
		p.Color = Color3.fromHex(if sd < 0 then bar.left else bar.right)
		p.Size = Vector3.new((bar.w / 2 - 0.02) * U, 0.05 * U, (bar.d + 0.012) * U)
		p.Transparency = 1
		p.CFrame = m:GetPivot() * CFrame.new(sd * bar.w / 4 * U, (bar.y + 0.002) * U, bar.z * U)
		local glow = Instance.new("PointLight")
		glow.Color = p.Color
		glow.Range = 16
		glow.Brightness = 2.5
		glow.Enabled = false
		glow.Parent = p
		p.Parent = m
		table.insert(out, p)
	end
	return out
end

-- The city's service vehicles (shared/ServiceFleet): buses, delivery trucks, police, the
-- ambulance, the fire engine, the garbage truck or (in winter) snowplows. They wait out of sight
-- till the camera's in a city, then drive its streets like the rest of the traffic.
local function spawnServices(folder: Folder)
	local meridian = netByName[CityStreets.MERIDIAN.name]
	if not meridian then
		return
	end
	local rng = Random.new(11)
	for _, e in ServiceFleet.kinds(Catalog.SEASON, phone()) do
		local k = e.kind
		for i = 1, e.n do
			local m, detail = carModel(k.model, k.color)
			if not m or not detail then
				continue
			end
			local uid = `service:{k.model}:{i}`
			m.Name = uid
			m:SetAttribute("Uid", uid)
			m:SetAttribute("Model", k.model)
			m:SetAttribute("Service", true)
			local flash = if k.bar then lightBar(m, k.bar) else nil
			m:PivotTo(HIDDEN)
			m.Parent = folder
			local cruise = rng:NextNumber(k.cruise[1], k.cruise[2])
			local c: Car = {
				uid = uid,
				model = m,
				detail = detail,
				net = meridian,
				along = "z",
				line = meridian.xs[1],
				dir = 1,
				s = meridian.zs[1],
				v = cruise,
				cruise = cruise,
				shown = nil,
				taken = false,
				away = false,
				idle = rng:NextNumber(0.2, 1.5),
				hold = nil,
				plan = nil,
				turn = 0,
				back = 0,
				service = true,
				flash = flash,
				bar = k.bar,
				nextCall = if flash then rng:NextNumber(5, ServiceFleet.CALL_EVERY[2]) else nil,
			}
			table.insert(cars, c)
			byUid[uid] = c
		end
	end
end

-- Emergency vehicles out on calls now and then: their light bars flash, their sirens sound near the
-- camera, and the cars ahead of them in their lane pull over to let them by.
local callRng = Random.new()
local function serviceStep(dt: number, eye: Vector3, now: number)
	local onCall: { Car } = {}
	local phase = math.floor(now * (if Players.LocalPlayer:GetAttribute("CalmFlashing") == true then 1 else 6)) % 2 == 0
	for _, c in cars do
		local flash = c.flash
		if not flash then
			continue
		end
		if c.job then
			c.call = 1 -- (out on its emergency till it's over)
		elseif (c.call or 0) > 0 then
			c.call = math.max(0, (c.call :: number) - dt)
			if c.call == 0 then
				c.nextCall = callRng:NextNumber(ServiceFleet.CALL_EVERY[1], ServiceFleet.CALL_EVERY[2])
			end
		else
			c.nextCall = (c.nextCall or ServiceFleet.CALL_EVERY[2]) - dt
			if (c.nextCall :: number) <= 0 then
				c.call = callRng:NextNumber(ServiceFleet.CALL_FOR[1], ServiceFleet.CALL_FOR[2])
			end
		end
		-- (Over toward the road's middle while it's rushing, easing across, never a jump.)
		local m = c.mid or 0
		local mt = if (c.call or 0) > 0 then 1 else 0
		if m ~= mt then
			m += math.clamp(mt - m, -dt * 0.8, dt * 0.8)
			c.mid = if m > 1e-3 then m else nil
		end
		local on = (c.call or 0) > 0 and c.shown ~= nil
		local a, b = flash[1], flash[2]
		local la, lb = on and phase, on and not phase
		if (a.Transparency == 0) ~= la then
			a.Transparency = if la then 0 else 1
			(a:FindFirstChildOfClass("PointLight") :: PointLight).Enabled = la
		end
		if (b.Transparency == 0) ~= lb then
			b.Transparency = if lb then 0 else 1
			(b:FindFirstChildOfClass("PointLight") :: PointLight).Enabled = lb
		end
		if on and not (c.job and c.job.parked) then
			table.insert(onCall, c)
			if now >= (c.siren or 0) and (a.CFrame.Position - eye).Magnitude < ServiceFleet.SIREN_RANGE then
				Sfx.play("arcade-siren", { at = a, volume = 0.55 })
				c.siren = now + 1.4
			end
		end
	end
	for _, c in cars do
		local want = 0
		if (c.call or 0) == 0 and not c.taken and not c.job then
			for _, e in onCall do
				if e.net == c.net and e.along == c.along and e.line == c.line and e.dir == c.dir then
					-- (Ahead of it, or still alongside: it stays pulled over till it's by.)
					local d = (c.s - e.s) * c.dir
					if d > -12 and d < ServiceFleet.YIELD then
						want = 1
					end
				end
			end
		end
		local y = c.yield or 0
		if want > 0 or y > 0 then
			y += math.clamp(want - y, -dt * 0.6, dt * 1.6)
			c.yield = if y > 1e-3 then y else nil
		end
	end
end

---------------------------------------------------------------------------------------------------
-- Emergencies (client/Emergency): the ambulance to someone knocked down, the police car and the
-- fire engine to a wreck, from their stations by Velora's square (shared/CityServices).

local MAX_TRIP = 2600 -- studs (block by block) from its station a vehicle drives; further, it
-- comes in from out of sight on the way from there instead
local FROM_AWAY = 1300 -- (that far from the call)
-- The police are always about, so they're at a wreck in seconds: from under a block off, on
-- a street the camera isn't looking down (Kegan, 2026-12-28: "they should respond immediately").
local POLICE_AWAY = 300
local UNITS = {
	hurt = { { model = "svc:ambulance", station = "hospital" } },
	crash = { { model = "svc:police", station = "police" }, { model = "fireline", station = "firehouse" } },
}

-- Each station's door on the street, in world space.
local stations: { [string]: Vector3 }? = nil
local function stationAt(id: string): Vector3?
	if not stations then
		local out = {}
		for _, b in CityServices.buildings() do
			local fx, fz = math.sin(b.yaw), math.cos(b.yaw)
			out[b.id] = Vector3.new(b.x + fx * (b.front + 12), Metro.Y, b.z + fz * (b.front + 12))
		end
		stations = out
	end
	return (stations :: any)[id]
end

-- The city net a world point is in, if any.
local function cityAt(p: Vector3): Net?
	for _, n in nets do
		if n.district then
			local q = n.frame:PointToObjectSpace(p)
			if q.X > n.xs[1] - 150 and q.X < n.xs[#n.xs] + 150 and q.Z > n.zs[1] - 150 and q.Z < n.zs[#n.zs] + 150 then
				return n
			end
			if n.ends[`z0`] and math.abs(q.X) < 150 and q.Z > n.ends[`z0`][1] and q.Z < n.zs[1] then
				return n -- (Velora's highway)
			end
		end
	end
	return nil
end

-- The nearest point on a net's roads to q (net frame): the road (along, line) and where on it.
local function roadPoint(n: Net, q: Vector3): ("x" | "z", number, number)
	local best, ba, bl, bs = math.huge, "x" :: "x" | "z", 0, 0
	for _, along in { "x", "z" } :: { "x" | "z" } do
		local s = if along == "x" then q.X else q.Z
		local across = if along == "x" then q.Z else q.X
		for _, l in roadsOf(n, along) do
			local lo, hi = span(n, along, l)
			local at = math.clamp(s, lo + 30, hi - 30)
			local d = math.abs(across - l) + math.abs(at - s)
			if d < best and not shut(n, along, l, at) then
				best, ba, bl, bs = d, along, l, at
			end
		end
	end
	return ba, bl, bs
end

-- Sends a car of `model` from `station` to a call on net n (parking `short` before it). False if
-- there's none.
local function dispatch(model: string, station: string, call: Emergency.Call, n: Net, short: number, eye: Vector3): boolean
	if next(courses) then
		-- (Not across a race.)
		return false
	end
	local c: Car? = nil
	for _, o in cars do
		if o.service and not o.taken and not o.job and o.model:GetAttribute("Model") == model then
			c = o
			break
		end
	end
	if not c then
		return false
	end
	local car = c :: Car
	local gq = n.frame:PointToObjectSpace(call.pos)
	local ga, gl, gs = roadPoint(n, gq)
	local job: Job = { call = call, along = ga, line = gl, s = gs, short = short, parked = false, reported = false, fx = {} }
	-- Out of its station's door, if that's in this city and not too far; else in from out of
	-- sight, on the way from there.
	local from = stationAt(station)
	local sq: Vector3? = nil
	if from and cityAt(from) == n then
		local q = n.frame:PointToObjectSpace(from)
		if math.abs(q.X - gq.X) + math.abs(q.Z - gq.Z) <= MAX_TRIP then
			sq = q
		end
	end
	if not sq then
		-- Along whichever way (of the four) is toward the station (or, without one here, away
		-- from the camera), FROM_AWAY out.
		local toward = if from and cityAt(from) == n then n.frame:PointToObjectSpace(from) - gq else gq - n.frame:PointToObjectSpace(eye)
		local dx, dz = toward.X, toward.Z
		local off = if math.abs(dx) > math.abs(dz) then Vector3.new(sign(dx) * FROM_AWAY, 0, 0) else Vector3.new(0, 0, sign(dz) * FROM_AWAY)
		local q = gq + off
		q = Vector3.new(math.clamp(q.X, n.xs[1], n.xs[#n.xs]), 0, math.clamp(q.Z, n.zs[1], n.zs[#n.zs]))
		sq = q
	end
	if station == "police" then
		local cam = workspace.CurrentCamera
		local view = if cam then n.frame:VectorToObjectSpace(cam.CFrame.LookVector) else Vector3.zero
		local least = math.huge
		for _, o in { Vector3.xAxis, -Vector3.xAxis, Vector3.zAxis, -Vector3.zAxis } do
			local q = gq + o * POLICE_AWAY
			if q.X > n.xs[1] and q.X < n.xs[#n.xs] and q.Z > n.zs[1] and q.Z < n.zs[#n.zs] and o:Dot(view) < least then
				least = o:Dot(view)
				sq = q
			end
		end
	end
	local along, line, s = roadPoint(n, sq :: Vector3)
	-- Heading toward the call.
	local dir = sign(goalOn(job, along) - s)
	if along == ga and line == gl then
		dir = sign(gs - s)
	end
	-- Not on top of a car already there.
	for _ = 1, 6 do
		local clear = true
		for _, o in cars do
			if o ~= car and o.net == n and o.along == along and o.line == line and math.abs(o.s - s) < GAP * 1.5 then
				clear = false
			end
		end
		if clear then
			break
		end
		s -= dir * GAP * 1.5
	end
	Crashes.drop(car.uid)
	car.net, car.along, car.line, car.s, car.dir = n, along, line, s, dir
	car.v, car.idle, car.back = 0, 0, 0
	car.hold, car.plan, car.turn, car.shown = nil, nil, 0, nil
	car.yield, car.kerb, car.waitTurn, car.bend, car.held, car.lat = nil, nil, nil, nil, nil, nil
	car.job = job
	car.call = 1
	call.units[car.uid] = false
	return true
end

-- A vehicle's done with its call: off it drives, back to its rounds.
local function leave(c: Car)
	local job = c.job
	if not job then
		return
	end
	for _, x in job.fx do
		x:Destroy()
	end
	Emergency.release(job.call, c.uid)
	c.job = nil
	c.waitTurn = nil
	c.call = 0
	c.nextCall = callRng:NextNumber(ServiceFleet.CALL_EVERY[1], ServiceFleet.CALL_EVERY[2])
	c.plan, c.turn = nil, 0
end

-- The fire engine's hose on a wreck: a spray of water from its side toward it.
local function spray(c: Car, at: Vector3): { Instance }
	local from = (c.shown or poseOf(c)) * CFrame.new(0, 6, 0)
	local p = Instance.new("Part")
	p.Name = "Hose"
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Transparency = 1
	p.Size = Vector3.new(0.4, 0.4, 0.4)
	local to = at + Vector3.new(0, 2, 0)
	local flat = Vector3.new(to.X - from.Position.X, 0, to.Z - from.Position.Z)
	local dist = math.max(4, flat.Magnitude)
	-- Aimed up a little, so the water arcs down onto it.
	p.CFrame = CFrame.lookAt(from.Position, from.Position + flat.Unit * dist + Vector3.new(0, dist * 0.35, 0))
	p.Parent = workspace
	local e = Instance.new("ParticleEmitter")
	e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	e.Color = ColorSequence.new(Color3.fromHex("#dff4ff"), Color3.fromHex("#8fd3ff"))
	e.LightEmission = 0.4
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(1, 1.4) })
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.15), NumberSequenceKeypoint.new(1, 0.9) })
	e.EmissionDirection = Enum.NormalId.Front
	e.SpreadAngle = Vector2.new(4, 4)
	-- (Launched at atan(0.35) under gravity G, it comes down dist away.)
	local G = 60
	local angle = math.atan(0.35)
	local speed = math.sqrt(dist * G / math.sin(2 * angle))
	local flight = 2 * speed * math.sin(angle) / G
	e.Speed = NumberRange.new(speed * 0.96, speed * 1.04)
	e.Acceleration = Vector3.new(0, -G, 0)
	e.Lifetime = NumberRange.new(flight, flight * 1.1)
	e.Rate = 90
	e.Parent = p
	return { p }
end

-- A wreck's smoke, till the fire engine's put it out.
local function smoke(model: Model): Instance
	local a = Instance.new("Attachment")
	a.Name = "WreckSmoke"
	a.Position = Vector3.new(0, 4, 0)
	a.Parent = model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart", true)
	local e = Instance.new("ParticleEmitter")
	e.Texture = "rbxasset://textures/particles/smoke_main.dds"
	e.Color = ColorSequence.new(Color3.fromHex("#8a8a8a"), Color3.fromHex("#d0d0d0"))
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 2), NumberSequenceKeypoint.new(1, 7) })
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 1) })
	e.Speed = NumberRange.new(5, 8)
	e.SpreadAngle = Vector2.new(15, 15)
	e.EmissionDirection = Enum.NormalId.Top
	e.Lifetime = NumberRange.new(2, 3.2)
	e.Rate = 12
	e.RotSpeed = NumberRange.new(-30, 30)
	e.Parent = a
	return a
end

local smokes: { [number]: Instance } = {}

-- Once a frame: new calls get their vehicles sent, vehicles that have got there report in, and
-- vehicles whose call is over drive off.
local function emergencyStep(dt: number, eye: Vector3, now: number)
	Emergency.step(dt, eye, now)
	for _, call in Emergency.calls() do
		if call.sent or call.state ~= "waiting" then
			continue
		end
		call.sent = true
		if call.kind == "hurt" then
			CarDoor.fetch("svc:ambulance")
		end
		local n = cityAt(call.pos)
		local any = false
		if n then
			for _, u in UNITS[call.kind] do
				-- (Parked short of it: the ambulance just behind the person; at a wreck the police
				-- car behind it, and the fire engine behind that.)
				-- (A wreck's first vehicle there parks just behind it; the next pulls up behind that.)
				local short = if call.kind == "hurt" then 12 else 22
				if dispatch(u.model, u.station, call, n, short, eye) then
					any = true
				end
			end
		end
		if not any then
			Emergency.finish(call, now)
		elseif call.kind == "crash" and call.wreck then
			local wm = Crashes.wreck(call.wreck)
			if wm then
				smokes[call.id] = smoke(wm)
			end
		end
	end
	-- A wreck still sliding: the call's where it ends up.
	for _, call in Emergency.calls() do
		if call.wreck and call.state ~= "done" then
			local _, at = Crashes.wreck(call.wreck)
			if at then
				call.pos = at
			end
		end
	end
	for _, c in cars do
		local job = c.job
		if not job then
			continue
		end
		local call = job.call
		if not job.parked and call.kind == "crash" then
			local ga, gl, gs = roadPoint(c.net, c.net.frame:PointToObjectSpace(call.pos))
			if ga ~= job.along or gl ~= job.line or math.abs(gs - job.s) > 4 then
				job.along, job.line, job.s = ga, gl, gs
				c.plan, c.turn, c.waitTurn = nil, 0, nil
			end
		end
		if call.state == "done" then
			leave(c)
			continue
		end
		if job.parked and not job.reported then
			job.reported = true
			call.units[c.uid] = true
			local at = c.shown or poseOf(c)
			if call.kind == "hurt" then
				-- Its back doors, for the paramedic.
				local _, size = c.model:GetBoundingBox()
				call.rear = (at * CFrame.new(0, 0, -(size.Z / 2 + 2.5))).Position
				call.car = c.model
				call.state = "there"
			elseif c.model:GetAttribute("Model") == "fireline" then
				-- The hose on the wreck, and the smoke dies away.
				for _, x in spray(c, call.pos) do
					table.insert(job.fx, x)
				end
				local sm = smokes[call.id]
				local e = sm and sm:FindFirstChildOfClass("ParticleEmitter")
				if e then
					e.Rate = 3
				end
			end
		end
		if call.kind == "crash" and call.state == "waiting" then
			local all = true
			for _, there in call.units do
				all = all and there
			end
			if all then
				call.state = "there"
				call.clearAt = now + 8
			end
		end
		if call.kind == "crash" and call.state == "there" and now >= (call.clearAt or math.huge) then
			-- Hosed down and the scene cleared: the wreck's driver carries on, and so do they.
			local sm = smokes[call.id]
			if sm then
				sm:Destroy()
				smokes[call.id] = nil
			end
			Emergency.finish(call, now)
		end
	end
	for id, sm in smokes do
		local live = false
		for _, call in Emergency.calls() do
			if call.id == id and call.state ~= "done" then
				live = true
			end
		end
		if not live then
			sm:Destroy()
			smokes[id] = nil
		end
	end
end

-- Puts a car on a road some way from `eye` (not on top of another): on the net nearest the camera
-- mostly, now and then another within reach. False if no road is near enough.
local function respawn(c: Car, eye: Vector3, rng: Random): boolean
	local near: { Net } = {}
	local best, bestD = nil :: Net?, math.huge
	for _, n in nets do
		if c.service and not n.district then
			continue
		end
		local d = distanceTo(n, eye)
		if d < n.far then
			table.insert(near, n)
			if d < bestD then
				best, bestD = n, d
			end
		end
	end
	if not best then
		return false
	end
	if not c.service then
		-- Enough of them in the cities already: this one keeps to the roads between, if they're near.
		local inCity = 0
		for _, o in cars do
			if o ~= c and not o.service and o.net.district and o.idle <= 0 and not o.taken then
				inCity += 1
			end
		end
		if inCity >= (if phone() then CITY_CARS_PHONE else CITY_CARS) then
			best = nil
			for k = #near, 1, -1 do
				if near[k].district then
					table.remove(near, k)
				else
					best = near[k]
				end
			end
			if not best then
				return false
			end
		end
	end
	local n = if #near > 1 and rng:NextNumber() < 0.25 then near[rng:NextInteger(1, #near)] else best :: Net
	local q = n.frame:PointToObjectSpace(eye)
	local city = n.district ~= nil
	for _ = 1, 8 do
		local along: "x" | "z" = if rng:NextNumber() < 0.5 then "x" else "z"
		local across = if along == "x" then q.Z else q.X
		local alongAt = if along == "x" then q.X else q.Z
		-- A road within reach: in a city, mostly the nearer streets.
		local lines, weights, total = {}, {}, 0
		for _, l in roadsOf(n, along) do
			local d = math.abs(l - across)
			if d < n.far then
				local w = if city then 1 / (1 + d / 200) else 1
				table.insert(lines, l)
				table.insert(weights, w)
				total += w
			end
		end
		if #lines == 0 then
			continue
		end
		local pick = rng:NextNumber() * total
		local line = lines[#lines]
		for k, w in weights do
			pick -= w
			if pick <= 0 then
				line = lines[k]
				break
			end
		end
		local d = math.abs(line - across)
		local lo = math.max(0, n.near ^ 2 - d ^ 2) ^ 0.5
		local hi = math.max(0, n.far ^ 2 - d ^ 2) ^ 0.5
		if city and d < 30 then
			-- The street the camera's on: right down the far end, not popping up in plain view.
			lo = math.max(lo, n.far * 0.75)
		end
		if hi <= lo then
			continue
		end
		local sAt = alongAt + rng:NextNumber(lo, hi) * (if rng:NextNumber() < 0.5 then 1 else -1)
		local slo, shi = span(n, along, line)
		-- Not where it would have to stop short for a light, or in a crossing (or so near one it
		-- couldn't slow down gently for a turn there).
		for _, l in crossesOf(n, along) do
			if math.abs(sAt - l) < (if city then STOP + 120 else 170) then
				sAt = math.huge
			end
		end
		if not city and sAt < math.huge then
			sAt = math.clamp(sAt, slo + 170, shi - 170)
		elseif sAt < slo + 20 or sAt > shi - 20 then
			continue
		end
		if shut(n, along, line, sAt) or racedOn(n, along, line, sAt, 20) then
			continue
		end
		local clear = true
		for _, o in cars do
			if o ~= c and o.net == n and o.along == along and o.line == line and math.abs(o.s - sAt) < GAP * (if city then 7 else 4.5) then
				clear = false
			end
		end
		if clear then
			Crashes.drop(c.uid)
			c.back = 0
			c.net, c.along, c.line, c.s = n, along, line, sAt
			c.dir = if rng:NextNumber() < 0.5 then 1 else -1
			c.v = c.cruise
			c.inBox, c.lat = nil, nil
			c.hold = nil
			c.plan = nil
			c.turn = 0
			c.bend = nil
			return true
		end
	end
	return false
end

-- How far ahead the nearest thing in a car's lane is: another car, the player, or someone
-- crossing a city street.
-- (And how fast it's going, if it's a car: 0 for anything else.)
local aheadV = 0
-- The player's car this frame, if they're driving (client/Crashes): where, how fast, and its box.
type Mine = { at: Vector3, vel: Vector3, speed: number, hw: number }
local mine: Mine? = nil
local function clearAhead(c: Car, me: Vector3?): number
	local best = math.huge
	aheadV = 0
	for _, o in cars do
		if o ~= c and not o.taken and o.net == c.net and o.along == c.along and o.line == c.line and o.dir == c.dir then
			local d = (o.s - c.s) * c.dir
			-- (Out on a call, it goes by the cars pulled over for it.)
			if (c.call or 0) > 0 and (o.yield or 0) > 0.5 and roomBy(c, o) then
				continue
			end
			if d > 0 and d < best then
				best = d
				aheadV = o.v
			end
		end
		local b = o.bend
		if o ~= c and b and not o.taken and o.net == c.net and b.along == c.along and b.line == c.line and b.dir == c.dir then
			-- Turning out of this lane up ahead: still in the way till it's round.
			local d = (b.s + b.dir * b.d - c.s) * c.dir
			if d > 0 and d < best then
				best = d
				aheadV = o.v
			end
		end
	end
	local here: CFrame? = nil
	local function check(p: Vector3, wide: number)
		here = here or poseOf(c)
		local at = (here :: CFrame).Position
		-- (Car models face +Z: LookVector is behind them.)
		local fwd = (here :: CFrame).ZVector
		local rel = p - at
		local ahead = rel:Dot(fwd)
		local side = (rel - fwd * ahead).Magnitude
		if ahead > 0 and side < wide and ahead < best then
			best = ahead
			aheadV = 0
		end
	end
	if mine and c.net.district then
		-- (In a city, only for a player's car it would run into: it doesn't stop dead across the
		-- street because they're coming the other way or going by.)
		local _, hw = sizeOf(c)
		check(mine.at, hw + mine.hw + 0.8)
	elseif me then
		check(me, c.net.width * 0.35)
	end
	if c.net.district and #WorldLife.cops > 0 then
		local _, hw = sizeOf(c)
		for _, k in WorldLife.cops do
			local was = best
			check(k.at, hw + k.hw + 0.8)
			if best < was then
				aheadV = math.max(0, k.vel:Dot((here :: CFrame).ZVector))
			end
		end
	end
	-- Cars knocked out of their lanes (client/Crashes): it stops short of a wreck in its way.
	for _, p in wrecks do
		check(p, 8)
	end
	for _, p in WorldLife.downs do
		check(p, 6)
	end
	if c.net.district then
		for _, p in WorldLife.walkers do
			-- (Someone right by the car waits for it instead: client/CityLife.)
			here = here or poseOf(c)
			if (p - (here :: CFrame).Position).Magnitude > 8.5 then
				check(p, 6)
			end
		end
	end
	return best
end

-- Whether the crossing ahead of c (on its road, at `at` along it) is clear of the cross traffic:
-- nobody in it or about to pull into it.
local function crossingClear(c: Car, at: number): boolean
	for _, o in cars do
		if o ~= c and not o.taken and o.net == c.net and o.along ~= c.along and math.abs(o.line - at) < 1 then
			local gap = (c.line - o.s) * o.dir -- how far it is short of the crossing
			if (gap > -16 and gap < 22) or (gap >= 22 and gap < 30 + o.v * 1.2 and o.v > 4) then
				return false
			end
		end
	end
	return true
end

-- An unlit crossing: whether c can go over it now (major: on the road with the right of way).
local function openCrossing(c: Car, at: number, major: boolean): boolean
	if not major then
		return crossingClear(c, at)
	end
	for _, o in cars do
		if o ~= c and not o.taken and o.net == c.net and o.along ~= c.along and math.abs(o.line - at) < 1 then
			local gap = (c.line - o.s) * o.dir
			local ol = sizeOf(o)
			if gap > -(ol + 10) and gap < ol + 6 then
				return false
			end
		end
	end
	return true
end

-- A city crossing, kept to one way across at a time: as a car comes up to the next crossing (as
-- close as it can still stop short of it) it goes in only if nobody's in it going across its way
-- (or turning, or about to turn across the cars coming the other way), and holds it till it's out
-- the other side, so two cars never meet in the middle. Returns how far it can go before it must
-- stop, while it waits.
local function boxStep(c: Car): number?
	local n = c.net
	if not n.district then
		c.inBox = nil
		return nil
	end
	local hl = sizeOf(c)
	local half = n.width / 2
	if c.inBox then
		local box = c.box :: Vector3
		local at = n.frame:PointToObjectSpace((c.shown or poseOf(c)).Position)
		if c.boxNet ~= n or math.max(math.abs(at.X - box.X), math.abs(at.Z - box.Z)) > half + hl + 1 then
			c.inBox = nil
		else
			return nil
		end
	end
	if c.bend then
		return nil
	end
	local nextLine, ahead = nil :: number?, math.huge
	for _, l in crossesOf(n, c.along) do
		local a = (l - c.s) * c.dir
		if a > 0 and a < ahead then
			nextLine, ahead = l, a
		end
	end
	local stopping = c.v * c.v / (2 * LIGHT_EASE) + 8
	if not nextLine or ahead > math.max(half + hl, stopping) + STOP then
		return nil
	end
	-- (Waiting, it waits at the stop line, off the zebra, as for a red.)
	local before = ahead - STOP
	if before < -2 then
		-- Already over the line: it can't stop now, so in it goes.
		before = 0
	elseif before > stopping then
		return nil
	end
	local bx = if c.along == "x" then nextLine else c.line
	local bz = if c.along == "x" then c.line else nextLine
	local key = `{bx},{bz}`
	for _, o in cars do
		if o ~= c and o.inBox == key and o.boxNet == n and not o.taken then
			local follow = o.along == c.along and o.dir == c.dir and o.line == c.line and not o.bend
			local passing = o.along == c.along and o.dir ~= c.dir and not o.bend and o.turn == 0 and c.turn == 0
			if not follow and not passing then
				return math.max(0, before)
			end
		end
	end
	if ahead > half + hl + STOP then
		return nil -- (clear as far as it can see: its turn to go in comes nearer to)
	end
	c.inBox, c.box, c.boxNet = key, Vector3.new(bx, 0, bz), n
	return nil
end

-- Whether an emergency vehicle is going over (or right at) the crossing of the road along `along`
-- on `line` and the road across it at `at`.
local function emergencyAt(n: Net, along: "x" | "z", at: number, line: number): boolean
	for _, o in cars do
		if o.job and o.net == n and o.along ~= along and math.abs(o.line - at) < 1 then
			local gap = (line - o.s) * o.dir
			if gap > -18 and gap < 70 then
				return true
			end
		end
	end
	return false
end

-- The light at the next crossing ahead, if it has lights and the car should stop for it: how far
-- the car can go before it must be stopped.
local function stopForLight(c: Car, now: number): number?
	local n = c.net
	local d = n.district
	if not d then
		return nil
	end
	local nextLine, ahead = nil :: number?, math.huge
	for _, l in crossesOf(n, c.along) do
		local a = (l - c.s) * c.dir
		if a > -1 and a < ahead then
			nextLine, ahead = l, a
		end
	end
	if not nextLine or ahead > 220 then
		return nil
	end
	-- (Short of a wide street across, Velora's race boulevard, by as much more as it's wider.)
	local across = if c.along == "x" then "z" else "x"
	local before = ahead - STOP - (CityStreets.halfAt(d, across, nextLine, c.line) - d.kerb)
	if before < -2 then
		-- Past the stop line already: through it goes.
		return nil
	end
	local cx = if c.along == "x" then nextLine else c.line
	local cz = if c.along == "x" then c.line else nextLine
	if CityStreets.held(d, cx, cz) then
		-- On a race's course: off it with whoever's still on it, and everyone else waits at the red.
		if racedOn(n, c.along, c.line, c.s) then
			c.hold = nil
			return nil
		end
		c.hold = `{cx},{cz}`
		return math.max(0, before)
	end
	if not CityStreets.litAt(d, cx, cz) then
		-- No lights (the city's outer crossings): the roads along z have the right of way. A car
		-- along x gives way to anyone on the crossing or coming up to it; one along z waits only
		-- for a car already out on it. (Never both waiting on each other, never both going.)
		local key = `{cx},{cz}`
		if not openCrossing(c, nextLine, c.along == "z") then
			c.hold = key
			return math.max(0, before)
		end
		if c.hold == key then
			c.hold = nil
		end
		return nil
	end
	if c.job then
		-- On its way to an emergency: through a red, once the crossing's clear.
		if crossingClear(c, nextLine) then
			c.hold = nil
			return nil
		end
		c.hold = `{cx},{cz}`
		return math.max(0, before)
	end
	if emergencyAt(n, c.along, nextLine, c.line) then
		-- An emergency vehicle going over: everyone else waits, green or not.
		return math.max(0, before)
	end
	local t = CityStreets.phase(cx, cz, now)
	local lightX, lightZ = CityStreets.show(d, cx, cz, now)
	local light = if c.along == "x" then lightX else lightZ
	local key = `{cx},{cz}`
	if light == "yellow" and c.hold ~= key then
		-- On amber: through if it'll be over the line before red, or if it couldn't stop in time;
		-- else it stops. (Once it's stopping it keeps stopping: slowing down mustn't make it look
		-- too close to stop after all.)
		local makesIt = before < c.v * CityStreets.left(c.along, t) - 1
		local canStop = c.v * c.v / 80 < before - 2
		if makesIt or not canStop then
			return nil
		end
	end
	if light ~= "green" then
		c.hold = key
		return math.max(0, before)
	end
	c.hold = nil
	return nil
end

-- Whether a city car should wait at the crossing ahead (on its road, at `nextLine`) for the player,
-- driving up to it across its way (or, if it's turning, the other way along its own street): how
-- far it can go before it must stop. nil: no need, or too late to stop.
local function giveWayTo(c: Car, nextLine: number, ahead: number): number?
	local m = mine
	local n = c.net
	if not m or m.speed < GIVE_WAY_FROM or c.job or c.inBox then
		return nil
	end
	local before = ahead - STOP
	if before < 1 or before > 90 or c.v * c.v / 110 > before then
		return nil
	end
	local p = n.frame:PointToObjectSpace(m.at)
	local v = n.frame:VectorToObjectSpace(m.vel)
	local cx = if c.along == "x" then nextLine else c.line
	local cz = if c.along == "x" then c.line else nextLine
	local dx, dz = cx - p.X, cz - p.Z
	local alongX = math.abs(v.X) > math.abs(v.Z)
	-- On the street up to that crossing, heading for it (or just going over it).
	local off = if alongX then math.abs(dz) else math.abs(dx)
	local togo = if alongX then dx * sign(v.X) else dz * sign(v.Z)
	if off > n.width / 2 + 4 or togo < -20 or togo > m.speed * GIVE_WAY then
		return nil
	end
	if alongX == (c.along == "x") then
		-- Along its own street: only a car turning across them waits, and only for one coming.
		local facing = if alongX then v.X * c.dir < 0 else v.Z * c.dir < 0
		if c.turn == 0 or not facing then
			return nil
		end
	end
	return before
end

-- Whether a lane (net, axis, line, way) has room for a car at s: nobody within a gap of it.
-- (A car coming up behind needs room to slow down for it, too.)
local function laneClear(c: Car, n: Net, along: "x" | "z", line: number, dir: number, s: number): boolean
	for _, o in cars do
		if o ~= c and not o.taken and o.net == n and o.along == along and o.line == line and o.dir == dir then
			local ahead = (o.s - s) * dir
			local need = if ahead >= 0 then GAP * 1.1 else GAP + o.v * HEADWAY + o.v * o.v / 60
			if math.abs(ahead) < need then
				return false
			end
		end
	end
	return true
end

-- The way a car turning onto the road along `along` on `line` (meeting it at s) heads, and where
-- along it it joins: `dir` unless that's straight into the new road's end.
local function wayOnto(n: Net, along: "x" | "z", line: number, s: number, dir: number): (number, number)
	local lo, hi = span(n, along, line)
	local at = math.clamp(s, lo + 11, hi - 11)
	local way = if at < lo + 40 then 1 elseif at > hi - 40 then -1 else dir
	return at, way
end

-- Whether there's anyone on the zebra round the corner at (along, line, at): a car won't turn
-- into them.
local function zebraBusy(n: Net, along: "x" | "z", line: number, at: number): boolean
	if not n.district or #WorldLife.walkers == 0 then
		return false
	end
	local wx = if along == "x" then at else line
	local wz = if along == "x" then line else at
	local p = n.frame * Vector3.new(wx, n.top, wz)
	for _, q in WorldLife.walkers do
		if Vector2.new(q.X - p.X, q.Z - p.Z).Magnitude < 30 then
			return true
		end
	end
	return false
end

-- Onto the road along the other axis on `line`, at s (where it meets the road it was on),
-- heading `dir` unless that's straight into the new road's end. False (and it stays put) if that
-- lane has no room there.
local function turnOnto(c: Car, line: number, s: number, dir: number): boolean
	local n = c.net
	local along: "x" | "z" = other(c.along)
	local at, way = wayOnto(n, along, line, s, dir)
	if not laneClear(c, n, along, line, way, at) then
		return false
	end
	if not c.job and zebraBusy(n, along, line, at) then
		-- Not round the corner into people on the zebra there: straight on instead.
		return false
	end
	c.along, c.line, c.s, c.dir = along, line, at, way
	c.hold = nil
	c.plan = nil
	c.turn = 0
	c.bend = nil
	return true
end

-- The fixed coordinate of a lane (a car's middle, right of the road's): its z on a road along x.
local function laneAt(n: Net, along: "x" | "z", line: number, dir: number): number
	return if along == "x" then line + dir * n.lane else line - dir * n.lane
end

local function headingOf(along: "x" | "z", dir: number): Vector2
	return if along == "x" then Vector2.new(dir, 0) else Vector2.new(0, dir)
end

-- The corner a car would take turning `turn` at the crossing on `l`: the new road and way, the
-- circle (tangent to both lanes where they meet), and where on its road the car starts round it.
type Corner = {
	along: "x" | "z",
	line: number,
	at: number,
	way: number,
	center: Vector2,
	h0: Vector2,
	h1: Vector2,
	r: number,
	entry: number, -- s on its road where the arc starts
	exit: number, -- s on the new road where it ends
	speed: number, -- the speed round it
}
local function cornerAt(c: Car, l: number, turn: number): Corner
	local n = c.net
	local along: "x" | "z" = other(c.along)
	local line = nearestOf(roadsOf(n, along), l)
	local at, way = wayOnto(n, along, line, c.line, turn)
	local was, into = laneAt(n, c.along, c.line, c.dir), laneAt(n, along, line, way)
	local h0, h1 = headingOf(c.along, c.dir), headingOf(along, way)
	-- Right of a heading (x, z) is (-z, x): a right turn hugs the near kerb, a left swings wide
	-- round the same middle (both lanes further out).
	local right = h1.X == -h0.Y and h1.Y == h0.X
	local tight = math.max(n.lane * 1.5, BEND)
	local r = if right then tight else tight + 2 * n.lane
	-- Where the two lanes meet, in the net's frame.
	local q = if c.along == "x" then Vector2.new(into, was) else Vector2.new(was, into)
	return {
		along = along,
		line = line,
		at = at,
		way = way,
		center = q - h0 * r + h1 * r,
		h0 = h0,
		h1 = h1,
		r = r,
		entry = into - c.dir * r,
		exit = was + way * r,
		speed = math.sqrt(SIDE_PULL * r),
	}
end

-- The side a car signals: the one it's turning to, from this far off till it's round.
local SIGNAL_FROM = 75 -- studs before the crossing (by then it knows the street round the corner has room)
local function signalOf(c: Car): number
	local h0, h1 = nil :: Vector2?, nil :: Vector2?
	local b = c.bend
	if b then
		if not b.curve then
			h0, h1 = b.h0, b.h1
		end
	elseif c.turn ~= 0 and c.plan and math.abs(c.plan - c.s) < SIGNAL_FROM then
		local k = cornerAt(c, c.plan, c.turn)
		h0, h1 = k.h0, k.h1
	end
	if not h0 or not h1 then
		return 0
	end
	-- (Right of a heading (x, z) is (-z, x).)
	return if h1.X * -h0.Y + h1.Y * h0.X > 0 then 1 else -1
end

-- Where a car round a corner counts as on its new road: from just past the middle of the road it
-- left to the corner's end (never back over the crossing, behind it).
local function bendS(b: Bend, exit: number, way: number): number
	local from = b.line + way * 1.5
	return from + (exit - from) * (b.d / b.len)
end

-- Starts a car round a corner (at its start, `extra` studs on into it). False if the lane round
-- the corner has no room (or someone's crossing it), and it stays where it is.
local function startBend(c: Car, k: Corner, extra: number): boolean
	local n = c.net
	if not laneClear(c, n, k.along, k.line, k.way, k.exit) or (not c.job and zebraBusy(n, k.along, k.line, k.at)) then
		return false
	end
	local len = math.pi / 2 * k.r
	local d = math.clamp(extra, 0, len)
	c.bend = {
		center = k.center,
		h0 = k.h0,
		h1 = k.h1,
		r = k.r,
		len = len,
		d = d,
		along = c.along,
		line = c.line,
		dir = c.dir,
		s = k.entry,
		exit = k.exit,
	}
	c.along, c.line, c.dir = k.along, k.line, k.way
	c.s = bendS(c.bend :: Bend, k.exit, k.way)
	c.hold = nil
	c.plan = nil
	c.turn = 0
	return true
end

-- An emergency vehicle's way at the crossing ahead (at `at` along its road): 0 straight on, else
-- the way to head along the road across. It heads for the call's street block by block: on along
-- its road to the crossing nearest the call, turning there toward it (and round the block if it's
-- gone past).
route = function(c: Car, at: number): number
	local j = c.job :: Job
	local n = c.net
	local A = c.along
	if j.along == A and math.abs(j.line - c.line) < 1 then
		-- On the call's street: on to it, or round the block if it's behind.
		return if (j.s - c.s) * c.dir > 0 then 0 else 1
	end
	local ga = goalOn(j, A)
	local gb = goalOn(j, other(A))
	local nearest = nearestOf(crossesOf(n, A), ga)
	if math.abs(at - nearest) < 1 or (nearest - at) * c.dir < 0 then
		-- The crossing nearest the call (or past it): turn toward it.
		return sign(gb - c.line)
	end
	return 0
end

-- Speeds a car up or down towards `want`: up gently (easing off as it gets there), and down as
-- hard as `brake` allows, but only as hard as it needs: a little too fast, it just eases off
-- (`firm` for a red light, where it must stop short of the line).
local function speedTo(c: Car, want: number, brake: number, dt: number, firm: boolean?)
	local gap = want - c.v
	if gap > 0 then
		c.v += math.min(gap, PICK_UP * math.clamp(0.3 + gap / 20, 0.3, 1) * dt)
	else
		local ease = if firm then 1 else math.clamp(0.2 + -gap / 25, 0.2, 1)
		c.v += math.max(gap, -brake * ease * dt)
	end
end

-- A car just handed over to another net's road (at c.s there, from where it was drawn): it drives
-- there on a curve, rather than being slid over.
local GLIDE = 24 -- studs on along the new road it's in its lane
local function glide(c: Car, dt: number, from: CFrame?, was: { along: "x" | "z", line: number, dir: number, s: number })
	c.bend, c.slant, c.plan, c.turn = nil, 0, nil, 0
	if not from then
		return
	end
	c.s += c.dir * GLIDE
	local _, hw = sizeOf(c)
	c.lat = kerbOf(c) - KERB_GAP - hw
	local to = poseOf(c)
	local far = (to.Position - from.Position).Magnitude
	if far < 4 or far > 120 then
		return
	end
	c.bend = {
		center = Vector2.zero, h0 = Vector2.zero, h1 = Vector2.zero,
		r = 24,
		len = far * 1.06,
		d = c.v * dt,
		along = was.along,
		line = was.line,
		dir = was.dir,
		s = was.s,
		exit = c.s,
		curve = { from.Position, from.ZVector * far, to.Position, to.ZVector * far },
	}
end

local function stepCar(c: Car, dt: number, me: Vector3?, rng: Random, now: number)
	local n = c.net
	if c.waitTurn and not c.plan then
		c.waitTurn = nil
	end
	if c.waitTurn then
		-- Waiting in a crossing to turn (an emergency vehicle): again, or on straight after a while.
		local l = c.plan :: number
		if c.job and turnOnto(c, nearestOf(roadsOf(n, other(c.along)), l), c.line, c.turn) then
			c.waitTurn = nil
			return
		end
		c.waitTurn = (c.waitTurn :: number) + dt
		if not c.job or (c.waitTurn :: number) > 3 then
			c.waitTurn = nil
			c.plan, c.turn = nil, 0
		else
			c.v = 0
			return
		end
	end
	local room = clearAhead(c, me)
	-- (Who's in front, apart from any line it must stop at.)
	local ahead1, aheadV1 = room, aheadV
	local b = c.bend
	if b then
		-- Round the corner at the speed it allows (or behind whoever's in the lane there).
		local want = math.min(math.clamp((room - GAP) / HEADWAY, 0, c.cruise), math.sqrt(SIDE_PULL * b.r))
		speedTo(c, want, 90, dt)
		local step = c.v * dt
		b.d += step
		if b.d >= b.len then
			-- Out of it, straight in its new lane.
			c.s = b.exit + (b.d - b.len) * c.dir
			c.bend = nil
		else
			c.s = if b.curve then b.exit - (b.len - b.d) * c.dir else bendS(b, b.exit, c.dir)
		end
		return
	end
	-- The next crossing: decided on as it comes up, whether to turn there (and slow down for it).
	local nextLine, ahead = nil :: number?, math.huge
	for _, l in crossesOf(n, c.along) do
		local a = (l - c.s) * c.dir
		if a > 0 and a < ahead then
			nextLine, ahead = l, a
		end
	end
	if nextLine ~= c.plan then
		c.plan = nextLine
		c.held = nil
		c.turn = if nextLine and rng:NextNumber() < 0.35 then (if rng:NextNumber() < 0.5 then 1 else -1) else 0
		if c.job then
			-- (On its way to an emergency: toward it.)
			c.turn = if nextLine then route(c, nextLine) else 0
		end
		if nextLine and not c.job and n.leave and n.leave(c, nextLine, rng) then
			-- Off this net at the road's end (client/WorldLife's hand-offs): straight on to it.
			c.turn = 0
		elseif nextLine then
			c.turn = openTurn(c, nextLine, c.turn, rng)
		end
		if nextLine and racedOn(n, c.along, c.line, c.s) then
			-- On a race's course: off it here, if there's a street to take.
			c.turn = wayOff(c, nextLine, rng) or openTurn(c, nextLine, 0, rng)
		end
	end
	-- The corner ahead, if it's turning: slowing to its speed on the way in, gently.
	local corner: Corner? = if c.turn ~= 0 and nextLine then cornerAt(c, nextLine, c.turn) else nil
	local toCorner = math.huge
	if corner then
		toCorner = (corner.entry - c.s) * c.dir
		local full = toCorner < 60 and not laneClear(c, n, corner.along, corner.line, corner.way, corner.exit)
		if full or (toCorner < 60 and not c.job and zebraBusy(n, corner.along, corner.line, corner.at)) then
			-- The street round the corner is full: straight on instead if it can, or else it eases
			-- to a stop where the corner starts and waits (not a stop dead from the corner's speed).
			-- (An emergency vehicle waits a few seconds for its way round before giving up on it. So
			-- does a city car, which has signalled by now, for that or for people on the zebra there.)
			local waits = (c.job ~= nil or n.district ~= nil) and (c.held or 0) < 4
			if waits and (c.job or c.v < 6) then
				c.held = (c.held or 0) + dt
			end
			if not waits and openTurn(c, nextLine :: number, 0, rng) == 0 then
				c.turn = 0
				c.held = nil
				corner = nil
				toCorner = math.huge
			else
				room = math.min(room, math.max(0, toCorner) + GAP)
			end
		end
	end
	local red = stopForLight(c, now)
	local brake = 90
	if not red then
		-- (The light's with it, or there's none: it still waits for the crossing to be clear of
		-- anyone going across its way, or turning across it.)
		-- And for the player, driving up to it across its way.
		red = if n.district and nextLine then giveWayTo(c, nextLine, ahead) else nil
		if not red then
			red = boxStep(c)
		end
	end
	local stopAt = math.huge
	if red and c.v > 15 then
		-- (Something's come up too late to stop short of: as quick as its brakes can, a little over,
		-- not stopped dead.)
		red = math.max(red, c.v * c.v / 200)
	end
	if red then
		-- Easing down to the line from a way off, not stamping on the brakes at it.
		stopAt = math.sqrt(2 * LIGHT_EASE * math.max(0, red - 1))
		-- (A stud short of the line, and as hard on the brakes as stopping there takes.)
		room = math.min(room, math.max(0, red - 1) + GAP)
		brake = math.clamp(c.v * c.v / (2 * math.max(red - 1, 0.5)) * 1.25, LIGHT_EASE * 1.3, 220)
		if ahead1 < GAP + c.v * HEADWAY then
			brake = math.max(brake, 90) -- (right behind someone who's stopping)
		end
	end
	-- Sent to an emergency: easing in to the kerb and stopping short of it, once on its street.
	local job = c.job
	if job then
		if job.parked then
			room = GAP
		elseif job.along == c.along and job.line == c.line then
			-- (Never in a crossing: short of it instead.)
			local park = job.s - c.dir * job.short
			for _, l in crossesOf(n, c.along) do
				if math.abs(park - l) < 26 then
					park = l - c.dir * 28
				end
			end
			local togo = (park - c.s) * c.dir
			if togo > -3 then
				room = math.min(room, math.max(0, togo) + GAP)
				c.kerb = math.clamp(1 - togo / 70, c.kerb or 0, 1)
				if togo < 3 and c.v < 2 then
					job.parked = true
					c.v = 0
				end
			end
			if not job.parked and c.v < 2 then
				-- Pulled up behind another vehicle already parked at the same call: here's as good.
				for _, o in cars do
					if o ~= c and o.job and o.job.call == job.call and o.job.parked and o.along == c.along and o.line == c.line and o.dir == c.dir then
						local gap = (o.s - c.s) * c.dir
						if gap > 0 and gap < GAP + 14 then
							job.parked = true
							c.v = 0
						end
					end
				end
			end
		end
		if not job.parked and c.v < 2 then
			-- Stopped right by the call (held up by the other vehicles there, say): here's as good.
			local here = poseOf(c).Position
			if Vector2.new(here.X - job.call.pos.X, here.Z - job.call.pos.Z).Magnitude < 70 then
				job.parked = true
				c.waitTurn = nil
			end
		end
	elseif (c.kerb or 0) > 0 then
		-- Pulling back out after a call.
		local k = (c.kerb :: number) - dt * 0.6
		c.kerb = if k > 0 then k else nil
	end
	-- The speed it can go and still keep its distance: the gap grows with speed. And coming up on
	-- something slower (a car that's just turned in ahead), it eases off early rather than closing
	-- right up and braking hard.
	local cruise = if (c.call or 0) > 0 then c.cruise * ServiceFleet.RUSH else c.cruise
	local want = math.min(if red then cruise else math.clamp((room - GAP) / HEADWAY, 0, cruise), stopAt)
	if red then
		want = math.min(want, math.clamp((ahead1 - GAP) / HEADWAY, 0, cruise))
	end
	if ahead1 < math.huge and not c.job then
		want = math.min(want, math.sqrt(aheadV1 ^ 2 + 2 * FOLLOW_EASE * math.max(0, ahead1 - GAP - aheadV1 * HEADWAY)))
	end
	if room < math.huge and not red and not c.job then
		want = math.min(want, math.sqrt(aheadV ^ 2 + 2 * FOLLOW_EASE * math.max(0, room - GAP - aheadV * HEADWAY)))
	end
	if not corner and n.exit then
		-- The road's end coming up, where it's handed on to another: slowing for the bend there.
		local lo, hi = span(n, c.along, c.line)
		local left = (if c.dir < 0 then c.s - lo else hi - c.s) - 10
		-- (No room there yet: down to a stop at the end, not stopped dead on getting there.)
		local pace = if n.ready and left < 60 and not n.ready(c) then 1.5 else 16
		want = math.min(want, math.sqrt(pace ^ 2 + 2 * EASE_IN * math.max(0, left)))
	end
	if (c.yield or 0) > 0 and (not c.net.district or roomy(c)) then
		-- Pulled over for an emergency vehicle: easing down to a stop at the side. (On a city street
		-- only where there's room to get by it: beside a parked car, or too wide, it drives on to a
		-- space rather than stop in the way.)
		want = math.min(want, c.cruise * (1 - (c.yield :: number)))
	end
	if corner then
		want = math.min(want, math.sqrt(corner.speed ^ 2 + 2 * EASE_IN * math.max(0, toCorner)))
		if toCorner < 60 then
			-- Held up on the way in (behind someone, at a light): it doesn't rush the last bit
			-- only to brake again, just picks up to the corner's own speed.
			want = math.min(want, math.max(c.v, corner.speed))
		end
	end
	speedTo(c, want, brake, dt, red ~= nil)
	local before = c.s
	local step = c.v * dt
	if red and step > red then
		-- Stopping for the light: it never rolls over the line, however late it braked.
		step = math.max(0, red)
		c.v = math.min(c.v, step / math.max(dt, 1e-3))
	end
	if corner and step >= toCorner then
		-- At the corner: round it, if there's room in the lane it's turning into.
		local extra = step - math.max(0, toCorner)
		c.s += math.max(0, toCorner) * c.dir
		if startBend(c, corner, extra) then
			c.held = nil
			return
		end
		if not ((c.job or n.district) and (c.held or 0) < 4) and openTurn(c, nextLine :: number, 0, rng) == 0 then
			-- No room round the corner, but straight on's open: straight on.
			c.turn = 0
			c.s += extra * c.dir
		else
			-- No room round the corner, and straight on is closed: it waits there.
			c.v = 0
			return
		end
	else
		c.s += step * c.dir
	end
	-- The end of the road: on to another net (the city's highway, Highvale) or onto the road
	-- across it there, as at any crossroads (turning round on the spot would slide the car sideways
	-- across into the other lane).
	local lo, hi = span(n, c.along, c.line)
	if (c.dir < 0 and c.s < lo + 10) or (c.dir > 0 and c.s > hi - 10) then
		local was = { along = c.along, line = c.line, dir = c.dir, s = c.s }
		if n.exit and n.exit(c, rng) then
			if c.net ~= n then
				glide(c, dt, c.shown, was)
			end
			return
		end
		local at = if c.dir < 0 then lo else hi
		local road = nearestOf(roadsOf(n, other(c.along)), at)
		local way = if rng:NextNumber() < 0.5 then 1 else -1
		if c.job then
			-- (Toward the call.)
			way = if goalOn(c.job, other(c.along)) < c.line then -1 else 1
		end
		if shut(n, other(c.along), road, c.line + way * 2) then
			way = -way
		end
		if not turnOnto(c, road, c.line, way) then
			-- No room to turn out yet: it waits at the end of the road.
			c.s = if c.dir < 0 then lo + 10 else hi - 10
			c.v = 0
		end
		return
	end
	-- Crossing a road: turning onto it if that's still the plan (it's normally round the corner by
	-- now; and there's room in its lane; if not, straight on).
	for _, l in crossesOf(n, c.along) do
		if (before - l) * (c.s - l) < 0 or (c.s == l and before ~= l) then
			local turn = c.turn
			c.plan, c.turn = nil, 0
			if turn ~= 0 then
				if not turnOnto(c, nearestOf(roadsOf(n, other(c.along)), l), c.line, turn) then
					if c.job then
						-- On its way to an emergency, it waits in the crossing to turn (a moment).
						c.s, c.v = l, 0
						c.plan, c.turn = l, turn
						c.waitTurn = 0
					elseif shut(n, c.along, c.line, l + c.dir * 2) then
						-- No room round the corner, and straight on is closed: it waits at the line.
						c.s = l - c.dir
						c.v = 0
					end
				end
			end
			break
		end
	end
end

-- A race's course is cleared by the cars driving off it. Three that can't, or needn't: one nobody can
-- see is simply put on another road; one with no street to turn off into for a long way (on the
-- highway), and one the racer's about to reach, fade softly out first. True once it's to go.
local COURSE_LONG = 420 -- studs to the next crossing that's too far to wait for
local COURSE_CLOSE = 170 -- the racer this near a car still on the course (once they've had time to go)
local COURSE_TIME = 3
local COURSE_FADE = 0.7 -- seconds
local function courseStep(c: Car, at: Vector3, eye: Vector3, me: Vector3?, dt: number, now: number, see: (Vector3, number) -> boolean): boolean
	if (at - eye).Magnitude > 60 and not see(at, SEE_R) then
		return true
	end
	if not c.gone then
		local ahead = math.huge
		for _, l in crossesOf(c.net, c.along) do
			local a = (l - c.s) * c.dir
			if a > 0 then
				ahead = math.min(ahead, a)
			end
		end
		-- (Right by the box as the racer waits in it, it's held up by them: it goes before GO.)
		local since = now - courseAt
		local gap = if me then (me - at).Magnitude else math.huge
		local close = gap < COURSE_CLOSE and (since > COURSE_TIME or (since > 0.8 and (c.v < 2 or gap < 80)))
		if ahead < COURSE_LONG and not close then
			return false
		end
		c.gone = 0
		local pieces: { [BasePart]: number } = {}
		for _, d in c.model:GetDescendants() do
			if d:IsA("BasePart") then
				pieces[d] = 0
			end
		end
		-- (Its small pieces, or all but its far shape, are already hidden this far off: client/CarDetail.)
		for _, d in CarDetail.hidden(c.detail) do
			pieces[d] = 1
		end
		c.pieces = pieces
	end
	local gone = math.min(1, (c.gone :: number) + dt / COURSE_FADE)
	c.gone = gone
	for p, was in c.pieces :: { [BasePart]: number } do
		p.LocalTransparencyModifier = math.max(was, gone * gone * (3 - 2 * gone))
	end
	return gone >= 1
end

-- A faded car's itself again (out of sight, on its next road).
local function unfade(c: Car)
	for p, was in c.pieces or {} :: { [BasePart]: number } do
		p.LocalTransparencyModifier = was
	end
	if c.pieces then
		CarDetail.redraw(c.detail)
	end
	c.gone, c.pieces = nil, nil
end

-- Clears the roads along a race's line (world points, from where it starts) for this player, till
-- it's called with nil: their traffic turns off or waits at the lights, and nobody crosses.
function WorldLife.clearCourse(line: { Vector3 }?)
	courses = {}
	CityStreets.course = {}
	if line and #line > 1 then
		courseAt = workspace:GetServerTimeNow()
		for _, n in nets do
			local own = {}
			for _, p in line do
				local q = n.frame:PointToObjectSpace(p)
				table.insert(own, { q.X, q.Z, math.abs(p.Y - heightAt(n, q.X, q.Z)) > 14 } :: any)
			end
			local course = RaceCourse.build(n, own)
			if course then
				courses[n.name] = course
				if n.district then
					CityStreets.course[n.name] = course.crossings
				end
			end
		end
	end
	for _, c in cars do
		-- (An emergency call on the course ends there: its vehicles drive on as any other.)
		if c.job and next(courses) then
			Emergency.finish(c.job.call, workspace:GetServerTimeNow())
			leave(c)
		end
		-- Think again about the crossing ahead, unless it's as good as in it.
		if c.plan and math.abs(c.plan - c.s) > 60 and racedOn(c.net, c.along, c.line, c.s) then
			c.plan, c.turn = nil, 0
		end
		c.hold = nil
		if c.gone and not next(courses) then
			unfade(c)
		end
	end
end

-- The traffic's nets: the roads between the plots, and each city's streets (Velora's with its
-- highway out to Highvale's outer crossing, where the two hand cars over to each other).
local function buildNets(g: Grid): { Net }
	local world: Net = {
		name = "world",
		frame = CFrame.new(),
		lane = g.width * LANE,
		width = g.width,
		top = g.top,
		height = nil,
		xs = g.lines,
		zs = g.lines,
		ends = {},
		district = nil,
		shown = SHOWN,
		near = RESPAWN_NEAR,
		far = RESPAWN_FAR,
		exit = nil,
		leave = nil,
	}
	local out = { world }
	local M, H = CityStreets.MERIDIAN, CityStreets.HIGHVALE
	local function city(d: CityStreets.District): Net
		return {
			name = d.name,
			frame = CFrame.Angles(0, d.yaw, 0),
			lane = CITY_LANE,
			width = d.kerb * 2,
			top = d.y,
			height = nil,
			xs = d.xs,
			zs = d.zs,
			ends = {},
			district = d,
			shown = CITY_SHOWN,
			near = CITY_NEAR,
			far = CITY_FAR,
			exit = nil,
			leave = nil,
		}
	end
	local meridian, highvale = city(M), city(H)
	-- The highway: the city's middle street (x = 0) carries on out of it, down to Highvale.
	local hwFrom = M.highway :: number
	meridian.ends[`z0`] = { hwFrom, M.zs[#M.zs] }
	local first = M.zs[1]
	meridian.height = function(_x: number, z: number): number
		return if z < first then Metro.highwayY(z) else M.y
	end
	-- Off the highway's end at Highvale's outer crossing, onto one of its two outer streets.
	-- Room to come off the highway onto Highvale's first street one way.
	local function offHighway(c: Car, along: "x" | "z"): boolean
		local line, s = roadsOf(highvale, along)[1], crossesOf(highvale, along)[1] + 12
		return laneClear(c, highvale, along, line, 1, s) and laneClear(c, highvale, along, line, 1, s + GLIDE)
	end
	meridian.ready = function(c: Car): boolean
		return c.job ~= nil or c.along ~= "z" or c.line ~= 0 or c.dir > 0 or offHighway(c, "x") or offHighway(c, "z")
	end
	meridian.exit = function(c: Car, rng: Random): boolean
		if c.job or c.along ~= "z" or c.line ~= 0 or c.dir > 0 then
			return false
		end
		local along: "x" | "z" = if rng:NextNumber() < 0.5 then "x" else "z"
		-- (Not onto a street a race runs down, if the other's free.)
		if racedOn(highvale, along, roadsOf(highvale, along)[1], crossesOf(highvale, along)[1] + 12) then
			along = other(along)
		elseif not offHighway(c, along) then
			along = other(along)
		end
		local line, s = roadsOf(highvale, along)[1], crossesOf(highvale, along)[1] + 12
		if not offHighway(c, along) then
			-- No room yet: it waits at the highway's end.
			c.s, c.v = hwFrom + 10, 0
			return true
		end
		c.net, c.along, c.line, c.s, c.dir, c.hold = highvale, along, line, s, 1, nil
		return true
	end
	-- And from that crossing, now and then, up the highway to the city.
	local function upTheHighway(c: Car): boolean
		return not c.job and c.dir < 0 and c.line == roadsOf(highvale, c.along)[1] and not racedOn(meridian, "z", 0, hwFrom + 12)
	end
	highvale.leave = function(c: Car, l: number, rng: Random): boolean
		local lo = span(highvale, c.along, c.line)
		return upTheHighway(c) and math.abs(l - lo) < 1 and rng:NextNumber() >= 0.4
	end
	highvale.exit = function(c: Car, _rng: Random): boolean
		if not upTheHighway(c) then
			return false
		end
		if not laneClear(c, meridian, "z", 0, 1, hwFrom + 12) or not laneClear(c, meridian, "z", 0, 1, hwFrom + 12 + GLIDE) then
			return false
		end
		c.net, c.along, c.line, c.s, c.dir, c.hold = meridian, "z", 0, hwFrom + 12, 1, nil
		return true
	end
	table.insert(out, meridian)
	table.insert(out, highvale)
	return out
end

---------------------------------------------------------------------------------------------------
-- The verges: lamps either side, a bush or rock here and there, in stretches near the camera.

-- One of the web game's models, anchored and out of the way of clicks, at p turned `turn` about
-- the vertical and scaled.
local function placeModel(parent: Instance, name: string, p: Vector3, turn: number, scale: number?): Model?
	local piece = Builder.build(name)
	if not piece then
		return nil
	end
	if scale then
		piece:ScaleTo(scale)
	end
	for _, d in piece:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanTouch = false
			d.CanQuery = false
		end
	end
	piece:PivotTo(CFrame.new(p) * CFrame.Angles(0, turn, 0))
	piece.Parent = parent
	return piece
end

-- A street lamp by a world road, in plain parts (the web prop:lamp mesh read as a dark slab in
-- Roblox): a dark teal post on a foot, a gold band, an arm reaching over the verge toward the
-- road and a glowing lamp head under a cap. `inward` points from the lamp to the road. Seven parts.
local LAMP_POST = Color3.fromHex("#1f4d4a")
local LAMP_GOLD = Color3.fromHex("#ffc531")
local LAMP_GLOW = Color3.fromHex("#fff4cc")
local function makeLamp(parent: Instance, p: Vector3, inward: Vector3)
	local m = Instance.new("Model")
	m.Name = "Lamp"
	local function piece(name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?, shape: Enum.PartType?): Part
		local q = Instance.new("Part")
		q.Name = name
		q.Anchored = true
		q.CanCollide = false
		q.CanTouch = false
		q.CanQuery = false
		q.CastShadow = false
		q.TopSurface = Enum.SurfaceType.Smooth
		q.BottomSurface = Enum.SurfaceType.Smooth
		if shape then
			q.Shape = shape
		end
		q.Size = size
		q.CFrame = cf
		q.Color = color
		q.Material = material or Enum.Material.SmoothPlastic
		q.Parent = m
		return q
	end
	local H = 30
	local face = CFrame.lookAt(p, p + inward)
	piece("Foot", Vector3.new(3.4, 1.6, 3.4), face * CFrame.new(0, 0.8, 0), LAMP_POST)
	local post = piece("Post", Vector3.new(H, 1.3, 1.3), CFrame.new(p + Vector3.new(0, H / 2, 0)) * CFrame.Angles(0, 0, math.pi / 2), LAMP_POST, nil, Enum.PartType.Cylinder)
	post.CanCollide = true
	piece("Band", Vector3.new(2, 0.8, 2), face * CFrame.new(0, 6, 0), LAMP_GOLD, Enum.Material.Metal)
	piece("Arm", Vector3.new(0.8, 0.8, 9), face * CFrame.new(0, H - 0.6, -4.2), LAMP_POST)
	piece("Head", Vector3.new(3.4, 1.2, 4.4), face * CFrame.new(0, H - 1.6, -8.2), LAMP_POST)
	piece("Glow", Vector3.new(2.8, 0.5, 3.6), face * CFrame.new(0, H - 2.35, -8.2), LAMP_GLOW, Enum.Material.Neon)
	piece("Top", Vector3.new(1.6, 1.6, 1.6), face * CFrame.new(0, H + 0.6, 0), LAMP_GOLD, Enum.Material.Metal, Enum.PartType.Ball)
	m.Parent = parent
	return m
end

-- A tree by the road: the towns' own oak or (now and then) pine, size studs tall or so, with this
-- season's look (bare snowy boughs in winter) and a post round its trunk that stops cars
-- (client/TownTrees). It was a ball on a stick, which read as a placeholder beside the towns'.
local function makeTree(parent: Instance, p: Vector3, size: number, rng: Random)
	local kind: TownTrees.Kind = if rng:NextNumber() < 0.3 then "pine" else "oak"
	local turn = rng:NextNumber(0, 2 * math.pi)
	local tree = TownTrees.build(kind, size / TownTrees.HEIGHT[kind], { solid = true, shadow = true })
	if not tree then
		return
	end
	tree:PivotTo(CFrame.new(p) * CFrame.Angles(0, turn, 0))
	tree.Parent = parent
end

-- The web game's wild meadow (Outskirts.tsx, Shared.Models.Scenery "wilds:x,z") on the land plots
-- round every plot that nobody has bought: round free plots all but the new town's land (the fenced
-- lawn), round a neighbour's town all but the plots they own. The player's own town has its own
-- (client/Countryside). Only plots near where the camera looks are drawn, so phones stay smooth.
-- Drawn out to about twice the camera's height, between these radii, and only for a camera down
-- at driving or walking height: each plot's grass is a few big merged meshes, which Roblox draws
-- coarsely from far off (Automatic render fidelity, see Builder.sharpenRaces), so from a town
-- camera they came out as flat dark slabs, a patch of them round wherever the camera looked.
-- (Kept tight: out to 1,400 studs it was over a hundred plots of trees, too many for slow PCs.)
local WILDS_MIN, WILDS_MAX, WILDS_MAX_PHONE = 450, 650, 500
local WILDS_TOP = 400
local LAND_W = data.PLOT * data.TILE * Catalog.SCALE -- a land plot, across, in studs
local START: { [string]: boolean } = {}
for _, k in data.START_LAND do
	START[k] = true
end

-- The middle of land plot (px, pz), in studs from its town's middle (Countryside's edge()).
local function landMiddle(px: number, pz: number): (number, number)
	local function edge(p: number): number
		return ((p * data.PLOT - (data.GRID - 1) / 2) * data.TILE - data.TILE / 2) * Catalog.SCALE
	end
	return edge(px) + LAND_W / 2, edge(pz) + LAND_W / 2
end

-- The land plots a plot's town owns: the starting land while it's free; once claimed, its town's
-- Land parts (server/TownView names them "x,z"), or the starting land until they stream in.
local function ownedLand(plot: Instance, towns: Instance?): { [string]: boolean }
	if plot:GetAttribute("Free") ~= false or not towns then
		return START
	end
	local origin = plot:GetAttribute("Origin")
	for _, t in towns:GetChildren() do
		if t:GetAttribute("Origin") == origin then
			local land = t:FindFirstChild("Land")
			local out = {}
			local any = false
			if land then
				for _, p in land:GetChildren() do
					out[p.Name] = true
					any = true
				end
			end
			return if any then out else START
		end
	end
	return START
end

-- The tiles of a claimed plot's lane out to the world's roads (shared/TownLink), as its town
-- lists them (server/TownView's Link attribute): the list as written, and as a set.
local function laneOf(plot: Instance, towns: Instance?): (string, { [string]: boolean })
	local origin = plot:GetAttribute("Origin")
	if plot:GetAttribute("Free") ~= false or not towns then
		return "", {}
	end
	for _, t in towns:GetChildren() do
		if t:GetAttribute("Origin") == origin then
			local text = (t:GetAttribute("Link") :: string?) or ""
			local set = {}
			for k in string.gmatch(text, "[^;]+") do
				set[k] = true
			end
			return text, set
		end
	end
	return "", {}
end

-- The shared ground's meadow picture: up close it's the web game's meadow, but from far back its
-- little tufts blur into speckle (the zoomed-out claim view looked like noisy carpet), so it gives way
-- to the meadow's own flat colour once the camera is high.
-- (Off, not faded: a part's Texture drawn see-through can show over the roads lying on it.)
local TEXTURE_OFF = 1500 -- camera height, in studs

local function buildStretch(g: Grid, folder: Folder, along: "x" | "z", line: number, from: number): Model
	local m = Instance.new("Model")
	m.Name = `{along}{line}:{from}`
	local rng = Random.new(math.floor(line * 31 + from * 7 + (if along == "x" then 1 else 2)))
	local edge = g.width / 2
	local function at(s: number, side: number, out: number): Vector3
		if along == "x" then
			return Vector3.new(s, g.top - 0.4, line + side * (edge + out))
		end
		return Vector3.new(line + side * (edge + out), g.top - 0.4, s)
	end
	local function near(s: number): boolean
		-- Not in the crossroads or on the hub's square.
		for _, l in g.lines do
			if math.abs(s - l) < edge + 16 then
				return true
			end
		end
		return math.abs(s) < 200 and math.abs(line) < 200
	end
	local function place(name: string, p: Vector3, turn: number, scale: number?)
		placeModel(m, name, p, turn, scale)
	end
	local function tree(p: Vector3, size: number)
		makeTree(m, p, size, rng)
	end
	local s = from + 60
	local side = 1
	while s < from + STRETCH do
		if not near(s) then
			-- A lamp facing the road, sides taking turns (not in the mouth of a town's spur road,
			-- shared/TownLink, nor on another world road: the Hub's spokes meet the ring road between
			-- the crossroads near() knows).
			local lamp = at(s, side, 6)
			-- (Stepped along, clear of a crossroads sign's panel, rather than in front of it.)
			if Signposts.nearSmall(lamp.X, lamp.Z, 30) then
				for _, shift in { 40, -40 } do
					local p = at(s + shift, side, 6)
					if not near(s + shift) and not Signposts.nearSmall(p.X, p.Z, 30) then
						lamp = p
						break
					end
				end
			end
			if not RoadClear.onGrid(lamp.X, lamp.Z, 2) and not RoadClear.onPit(lamp.X, lamp.Z, 4) and not TownLink.covers(lamp.X, lamp.Z, 8) and not TownSquare.covers(lamp.X, lamp.Z, 8) and not StuntPark.inside(lamp.X, lamp.Z, 8) and not SoccerField.covers(lamp.X, lamp.Z, 8) and not Dragway.covers(lamp.X, lamp.Z, 8) and not Derby.covers(lamp.X, lamp.Z, 8) and not Sparkplug.covers(lamp.X, lamp.Z, 8) and not HubCircuit.lampBlocked(lamp.X, lamp.Z) and not MotorRow.inside(lamp.X, lamp.Z, 8) and not HubEvents.onLot(lamp.X, lamp.Z, 8) and not HubEvents.nearArch(lamp.X, lamp.Z) and not Signposts.nearSmall(lamp.X, lamp.Z, 30) then
				makeLamp(m, lamp, if along == "x" then Vector3.new(0, 0, -side) else Vector3.new(-side, 0, 0))
			end
			-- Something growing further out: mostly trees in little clumps.
			local other = -side
			for _ = 1, rng:NextInteger(1, 3) do
				local r = rng:NextNumber()
				local out = rng:NextNumber(20, 90)
				local p = at(s + rng:NextNumber(-55, 55), if rng:NextNumber() < 0.7 then other else side, out)
				-- What grows here, and how far it reaches round its spot.
				local name, scale, reach
				if r < 0.6 then
					name, scale = "tree", rng:NextNumber(14, 22)
					reach = scale / TownTrees.HEIGHT.oak * TownTrees.REACH -- (makeTree's crown)
				else
					if r < 0.8 then
						name, scale = "bush", rng:NextNumber(2, 3)
					elseif r < 0.9 then
						name, scale = `rock:{rng:NextInteger(1, 3)}`, rng:NextNumber(0.8, 1.4)
					else
						name, scale = `tuft:{rng:NextInteger(1, 5)}`, 3
					end
					reach = RoadClear.spread(name, scale)
				end
				local turn = rng:NextNumber(0, 6.28)
				-- Nothing on any road, lane, car park or path (shared/RoadClear), its whole crown
				-- or spread kept off them with room to spare. (The spot is picked beside this
				-- road, but it can land on the road crossing it, a hub spoke or a countryside road.)
				-- (Nor through a crossroads sign, shared/Signposts.grid.)
				-- (Nor in the Dragway's cell: its own woods grow there, client/DragwayLife.)
				if RoadClear.blocked(p.X, p.Z, reach + 4) or SoccerField.covers(p.X, p.Z, 40) or Signposts.nearSmall(p.X, p.Z, reach + 3) or Dragway.inCell(p.X, p.Z) or Derby.inCell(p.X, p.Z) then
					continue
				end
				if name == "tree" then
					tree(p, scale)
				else
					place(name, p, turn, scale)
				end
			end
		end
		side = -side
		s += 120
	end
	m.Parent = folder
	return m
end

---------------------------------------------------------------------------------------------------

-- Every road car near enough to get in: uid -> model.
function WorldLife.cars(): { [string]: Model }
	local out = {}
	for _, c in cars do
		if not c.taken and c.shown and not c.service then
			out[c.uid] = c.model
		end
	end
	return out
end

-- The city's patrolling police cars where they show now (client/Police: they see crimes).
function WorldLife.patrols(): { CFrame }
	local out = {}
	for _, c in cars do
		local shown = c.shown
		if shown and not c.taken and string.sub(c.uid, 1, 19) == "service:svc:police:" then
			table.insert(out, shown :: CFrame)
		end
	end
	return out
end

-- The patrolling police car nearest `p` (within `reach`, not on its way to a wreck) gives chase:
-- where it was, for client/Police to carry on from with its own car, while this one goes back to
-- its rounds on some other street.
function WorldLife.hail(p: Vector3, reach: number): CFrame?
	local best: Car?, bestAt: CFrame?, near = nil, nil, reach
	for _, c in cars do
		local shown = c.shown
		if shown and not c.taken and not c.job and not c.gone and not Crashes.knocked(c.uid) and string.sub(c.uid, 1, 19) == "service:svc:police:" then
			local dist = (shown.Position - p).Magnitude
			if dist < near then
				best, bestAt, near = c, shown, dist
			end
		end
	end
	if best then
		local cam = workspace.CurrentCamera
		Crashes.drop(best.uid)
		best.shown = nil
		best.model:PivotTo(HIDDEN)
		if best.giveBack then
			handBack(best)
		elseif not respawn(best, if cam then cam.CFrame.Position else p, callRng) then
			best.idle = 1
		end
	end
	return bestAt
end

-- A car's done being lent to the traffic: back to whoever it came from.
handBack = function(c: Car)
	local give = c.giveBack
	if not give then
		return
	end
	if c.job then
		Emergency.finish(c.job.call, workspace:GetServerTimeNow())
		leave(c)
	end
	Crashes.drop(c.uid)
	byUid[c.uid] = nil
	c.model:SetAttribute("Uid", nil)
	c.model:PivotTo(HIDDEN)
	local k = table.find(cars, c)
	if k then
		table.remove(cars, k)
	end
	give(c.model, c.detail, c.flash or {})
end

-- A police car whose chase is over (client/Police's own: `model`, its detail and light bar) goes back
-- into the city's traffic from where it is (`at`, going `v`), if there's room in its lane there. It
-- drives on like the rest, and once nobody can see it `giveBack` gets it back (its model may have been
-- built afresh since). False if there's no room yet.
local joined = 0
function WorldLife.join(model: Model, detail: CarDetail.Detail, flash: { BasePart }, at: CFrame, v: number, giveBack: (Model, CarDetail.Detail, { BasePart }) -> ()): boolean
	local n = cityAt(at.Position)
	if not n then
		return false
	end
	local q = n.frame:PointToObjectSpace(at.Position)
	local h = n.frame:VectorToObjectSpace(at.ZVector)
	-- The street it's on (in a crossing, the one it's more along).
	local best, along, line = 0.05, nil :: ("x" | "z")?, 0
	for _, a in { "x", "z" } :: { "x" | "z" } do
		local s, across, heading = if a == "x" then q.X else q.Z, if a == "x" then q.Z else q.X, if a == "x" then h.X else h.Z
		local l = nearestOf(roadsOf(n, a), across)
		local lo, hi = span(n, a, l)
		if math.abs(across - l) < n.width / 2 + 2 and s > lo + 12 and s < hi - 12 and not shut(n, a, l, s) and not racedOn(n, a, l, s) and math.abs(heading) > best then
			best, along, line = math.abs(heading), a, l
		end
	end
	if not along then
		return false
	end
	local s = if along == "x" then q.X else q.Z
	local dir = sign(if along == "x" then h.X else h.Z)
	local hl, hw = footprint("svc:police")
	local lat = if along == "x" then (q.Z - line) * dir else (line - q.X) * dir
	for _, o in cars do
		if not o.taken and o.idle <= 0 and o.net == n and o.along == along and o.line == line then
			local d = (o.s - s) * dir
			if o.dir == dir then
				if math.abs(d) < (if d > 0 then GAP else GAP + o.v * HEADWAY) then
					return false
				end
			elseif lat < hw + SIDE_GAP and d > -GAP and d < GAP + (o.v + v) * 1.5 then
				-- (Over on the wrong side: not across in front of someone coming.)
				return false
			end
		end
	end
	joined += 1
	local uid = `service:svc:police:chase{joined}`
	model.Name = uid
	model:SetAttribute("Uid", uid)
	model:SetAttribute("Model", "svc:police")
	model:SetAttribute("Service", true)
	local roads = workspace:FindFirstChild("RoadTraffic")
	if roads then
		model.Parent = roads
	end
	local bar = nil
	for _, k in ServiceFleet.KINDS do
		if k.model == "svc:police" then
			bar = k.bar
		end
	end
	local c: Car = {
		uid = uid,
		model = model,
		detail = detail,
		net = n,
		along = along,
		line = line,
		dir = dir,
		s = s,
		v = math.min(v, 50),
		cruise = 60,
		shown = at,
		taken = false,
		away = false,
		idle = 0,
		hold = nil,
		plan = nil,
		turn = 0,
		back = 1.6,
		off = CFrame.identity,
		last = nil,
		service = true,
		flash = flash,
		bar = bar,
		nextCall = callRng:NextNumber(ServiceFleet.CALL_EVERY[1], ServiceFleet.CALL_EVERY[2]),
		lat = math.clamp(lat, -(n.width / 2 - hw), n.width / 2 - hw),
		giveBack = giveBack,
	}
	c.last = poseOf(c)
	c.off = (c.last :: CFrame):ToObjectSpace(at)
	table.insert(cars, c)
	byUid[uid] = c
	return true
end

-- The city's cars as outlines (shared/Crash) and how fast they're going, for the police to keep out of.
function WorldLife.boxes(): { { box: any, vx: number, vz: number } }
	local out = {}
	for _, c in cars do
		local shown = c.shown
		if shown and not c.taken and c.net.district and not Crashes.knocked(c.uid) then
			local f = (shown :: CFrame).ZVector
			local hl, hw = sizeOf(c)
			table.insert(out, { box = Crash.box(shown.X, shown.Z, f.X, f.Z, hl, hw), vx = f.X * c.v, vz = f.Z * c.v })
		end
	end
	return out
end

-- A police car as the traffic draws one (shared/ServiceFleet's "svc:police" at the traffic's size,
-- anchored, not solid), its detail (client/CarDetail) and its light bar's two halves, dark.
function WorldLife.policeCar(): (Model?, CarDetail.Detail?, { BasePart }?)
	local kind = nil
	for _, k in ServiceFleet.KINDS do
		if k.model == "svc:police" then
			kind = k
		end
	end
	if not kind then
		return nil, nil, nil
	end
	local m, detail = carModel(kind.model, kind.color)
	if not m then
		return nil, nil, nil
	end
	return m, detail, lightBar(m, kind.bar)
end

-- An everyday car (not a motorbike) as the traffic draws one: anchored, not solid, at the traffic's
-- size, picked by `seed` (client/Taxi's "follow that car!" fares). Its nose faces +Z.
function WorldLife.everydayCar(seed: number): (Model?, CarDetail.Detail?)
	local list = {}
	for _, def in pool() do
		if not SEATS[def.body] then
			table.insert(list, def)
		end
	end
	if #list == 0 then
		return nil, nil
	end
	local def = list[seed % #list + 1]
	return carModel(def.id, def.colors[seed % #def.colors + 1])
end

-- A car model (id) as the traffic draws one, painted `color` (client/IslandLife's island traffic),
-- with its detail tracker; and a motorbike's helmeted rider and how they sit (bikes "bike:<id>").
function WorldLife.trafficCar(id: string, color: string?): (Model?, CarDetail.Detail?)
	return carModel(id, color)
end
function WorldLife.bikeSeat(body: string): Seat?
	return SEATS[body]
end
function WorldLife.rider(color: string): any
	return makeRider(color)
end

function WorldLife.modelOf(uid: string): Model?
	local c = byUid[uid]
	return c and c.model
end

-- Takes a road car out of the traffic (the player's getting in); its model stays where it is.
function WorldLife.take(uid: string): Model?
	local c = byUid[uid]
	if not c then
		return nil
	end
	c.taken = true
	CarDetail.dark(c.detail)
	Crashes.drop(uid)
	return c.model
end

-- Back into the traffic, on the nearest road.
function WorldLife.give(uid: string)
	local c = byUid[uid]
	if not c or not c.taken then
		return
	end
	c.taken = false
	c.shown = nil
	c.bend = nil
	c.v = 0
end

-- A parking spot on the verge of the road nearest world point p, just off the asphalt on p's side,
-- facing along the road with the verge on its right (car models face +Z). In a city, by the kerb
-- in the parking lane, at a street lamp (where the city never parks its own cars); on the city's
-- highway, on its shoulder. lane: the middle of the nearest road's right-hand lane instead.
function WorldLife.roadsideNear(p: Vector3, lane: boolean?): CFrame?
	local d = CityStreets.at(p.X, p.Z, 60)
	local n = d and netByName[d.name]
	if d and n then
		local lx, lz = CityStreets.toLocal(d, p.X, p.Z)
		if lane then
			local sx, sz = nearestOf(d.xs, lx), nearestOf(d.zs, lz)
			if math.abs(lx - sx) <= math.abs(lz - sz) then
				-- A street along z: right of a car facing (0, fz) is (-fz, 0).
				local side = if lx >= sx then 1 else -1
				return n.frame * CFrame.new(sx + side * n.lane, d.y, lz) * CFrame.Angles(0, math.atan2(0, -side), 0)
			end
			local side = if lz >= sz then 1 else -1
			return n.frame * CFrame.new(lx, d.y, sz + side * n.lane) * CFrame.Angles(0, math.atan2(side, 0), 0)
		end
		local x, z, along, dir = CityStreets.parking(d, lx, lz)
		local turn = if along == "x" then math.atan2(dir, 0) else math.atan2(0, dir)
		return n.frame * CFrame.new(x, d.y, z) * CFrame.Angles(0, turn, 0)
	end
	if Metro.inside(p.X, p.Z, 30) then
		-- On the highway (along v at u = 0): its lane, or the shoulder past the lane's line.
		local u, v = Metro.toCity(p.X, p.Z)
		v = math.clamp(v, Metro.HIGHWAY_FROM + 20, Metro.V0 - 30)
		local side = if u >= 0 then 1 else -1
		local off = if lane then CITY_LANE else Metro.HIGHWAY_HALF - 4
		local x, z = Metro.toWorld(side * off, v)
		local fx, fz = Metro.toWorld(0, -side)
		return CFrame.new(x, Metro.highwayY(v), z) * CFrame.Angles(0, math.atan2(fx, fz), 0)
	end
	local g = theGrid
	if not g then
		return nil
	end
	local lx, lz = nearestLine(g, p.X), nearestLine(g, p.Z)
	-- On the verge, or (lane) in the middle of the road's right-hand lane.
	local off = if lane then g.width / 4 else g.width / 2 + 9
	if math.abs(p.X - lx) <= math.abs(p.Z - lz) then
		-- A road running along z at x = lx.
		local side = if p.X >= lx then 1 else -1
		local z = math.clamp(p.Z, -g.reach, g.reach)
		-- Right of a car facing (0, fz) is (-fz, 0): the verge on the right means fz = -side.
		return CFrame.new(lx + side * off, g.top, z) * CFrame.Angles(0, math.atan2(0, -side), 0)
	end
	local side = if p.Z >= lz then 1 else -1
	local x = math.clamp(p.X, -g.reach, g.reach)
	-- Right of a car facing (fx, 0) is (0, fx): fx = side.
	return CFrame.new(x, g.top, lz + side * off) * CFrame.Angles(0, math.atan2(side, 0), 0)
end

-- Brings the world's roads to life: returns a function that moves everything on by dt seconds,
-- for a camera at `eye` and the player at `me`. `board` is true while the player looks down on
-- their town (the web game's view of it): the road traffic stays off then, as the camera up there
-- is far enough off that cars would keep popping in and out round the edge of the town.
-- Throws c's rider off its bike (knocked at `at`): the rider goes limp (client/Ragdoll, handed
-- to client/CityLife), the bike's model tumbles off as a loose prop, and c gets a fresh bike and
-- rider to come back on elsewhere.
throwOff = function(c: Car, at: CFrame, eye: Vector3, rng: Random, folder: Instance)
	local _, vel = Crashes.mine(0)
	local v = if vel and vel.Magnitude > 1 then vel else at.ZVector * c.v
	local speed = v.Magnitude
	local bones = c.riderBones
	if bones then
		local up = Vector3.new(0, math.min(12 + speed * 0.35, 46), 0)
		local axis = Vector3.new(rng:NextNumber(-1, 1), rng:NextNumber(-0.3, 0.3), rng:NextNumber(-1, 1))
		axis = if axis.Magnitude > 0.1 then axis.Unit else Vector3.xAxis
		local rag = Ragdoll.knock(c.rider, bones, v * 0.9 + up, axis * math.min(3 + speed * 0.08, 9))
		table.insert(WorldLife.thrown, { fig = c.rider, rag = rag })
	else
		c.rider.model:Destroy()
	end
	local old = c.model
	Crashes.drop(c.uid)
	-- (No police or fire engine for a bike: the ambulance comes for its rider.)
	for _, call in Emergency.calls() do
		if call.wreck == c.uid then
			Emergency.finish(call, workspace:GetServerTimeNow())
		end
	end
	old:PivotTo(at)
	old.Name = "KnockedBike"
	tumble(old, v * 0.6 + Vector3.new(0, 7, 0), Vector3.new(rng:NextNumber(-3, 3), rng:NextNumber(-2, 2), rng:NextNumber(-3, 3)))
	table.insert(dropped, { model = old, age = 0 })
	local color = old:GetAttribute("Color") :: string
	local fresh, detail = carModel(old:GetAttribute("Build") :: string, color)
	if fresh and detail then
		for k, val in old:GetAttributes() do
			fresh:SetAttribute(k, val)
		end
		fresh.Name = c.uid
		fresh:PivotTo(HIDDEN)
		fresh.Parent = folder
		c.model, c.detail = fresh, detail
		c.rider = makeRider(color)
	else
		c.rider = nil
	end
	old.Parent = workspace
	c.riderBones = nil
	c.shown = nil
	c.back = 0
	c.v = c.cruise
	if not respawn(c, eye, rng) then
		c.idle = 1
	end
end

function WorldLife.attach(world: Instance): (rawDt: number, eye: Vector3, me: Vector3?, board: boolean?) -> ()
	local g = gridOf(world)
	theGrid = g
	nets = buildNets(g)
	for _, n in nets do
		netByName[n.name] = n
	end
	local folder = Instance.new("Folder")
	folder.Name = "RoadTraffic"
	folder.Parent = workspace
	local verges = Instance.new("Folder")
	verges.Name = "Verges"
	verges.Parent = workspace
	spawnCars(nets[1], folder)
	spawnServices(folder)
	local props = Metro.props()
	for _, q in Downtown.props(Landscape) do
		table.insert(props, q)
	end
	indexParked(props)
	-- Rate My Town's Hall of Fame, on the hub's square.
	local hub = world:FindFirstChild("Hub")
	local square = hub and hub:FindFirstChild("Square")
	HallOfFame.attach(if square and square:IsA("BasePart") then square.CFrame.Position.Y + square.Size.Y / 2 else g.top - 0.4)
	-- (A free plot's meadow comes back when its town leaves: it takes the setting as it arrives.)
	local ground = world:FindFirstChild("Ground")
	local textureFade = 0
	if ground then
		ground.DescendantAdded:Connect(function(d)
			if d:IsA("Texture") then
				d.Transparency = textureFade
			end
		end)
	end
	local wildsFolder = Instance.new("Folder")
	wildsFolder.Name = "WorldWilds"
	wildsFolder.Parent = workspace
	local wilds: { [string]: Model } = {}
	local wildLane: { [string]: string } = {}
	local rng = Random.new()
	local stretches: { [string]: Model } = {}
	local nextVerge = 0
	local nextUpgrade = 0
	return function(rawDt: number, eye: Vector3, me: Vector3?, board: boolean?)
		local dt = math.min(rawDt, 0.1)
		-- Cars built before their meshes reached this player are built again once they have.
		nextUpgrade -= rawDt
		if nextUpgrade <= 0 then
			nextUpgrade = 1
			for _, c in cars do
				if not c.taken and not Crashes.knocked(c.uid) and CarDetail.ready(c.detail) then
					local build = (c.model:GetAttribute("Build") or c.model:GetAttribute("Model")) :: string
					local fresh, detail = carModel(build, c.model:GetAttribute("Color") :: string)
					if fresh and detail then
						c.detail = CarDetail.swap(c.detail, fresh, detail)
						c.model = fresh
						if c.bar then
							-- (Its light bar went with the old model.)
							c.flash = lightBar(fresh, c.bar)
						end
					end
				end
			end
		end
		local now = workspace:GetServerTimeNow()
		wrecks = Crashes.spots()
		local at, vel, box = Crashes.mine(rawDt)
		mine = if at and vel and box then { at = at, vel = vel, speed = vel.Magnitude, hw = box.hw } else nil
		emergencyStep(dt, eye, now)
		serviceStep(rawDt, eye, now)
		local rlist: { BasePart }, rcfs: { CFrame } = {}, {}
		local seated: { [Car]: boolean } = {}
		local see = InView.now()
		for _, c in cars do
			if c.taken then
				continue
			end
			if board then
				if c.job then
					Emergency.finish(c.job.call, now)
					leave(c)
				end
				c.over = c.giveBack ~= nil or nil
				if not c.away then
					c.away = true
					c.shown = nil
					Crashes.drop(c.uid)
					c.model:PivotTo(HIDDEN)
				end
				continue
			elseif c.away then
				-- Back out in the world: on a road a little way off.
				c.away = false
				if not respawn(c, eye, rng) then
					c.idle = 0.5
				end
			end
			if c.idle > 0 then
				-- No road near the camera last time it looked: it waits out of sight.
				c.idle -= rawDt
				continue
			end
			-- Taken off a race's course with no road free just then: another look, never back onto it.
			if not c.shown and not c.job and racedOn(c.net, c.along, c.line, c.s) and not respawn(c, eye, rng) then
				c.idle = 0.5
				continue
			end
			-- Knocked out of its lane in a crash (client/Crashes), its place in the lane waits for it.
			if Crashes.knocked(c.uid) then
				c.v = 0
			else
				stepCar(c, dt, me, rng, now)
			end
			sideStep(c, dt)
			local pose = poseOf(c)
			local function away()
				-- Too far to see: it turns up again on a road a little way from the camera (in the
				-- city when the camera's there), so the roads round the player always have traffic.
				c.shown = nil
				Crashes.drop(c.uid)
				c.model:PivotTo(HIDDEN)
				if c.giveBack then
					c.over = true
				elseif not respawn(c, eye, rng) then
					c.idle = 0.5 + rng:NextNumber() * 0.5
				end
			end
			if racedOn(c.net, c.along, c.line, c.s) and not c.bend and courseStep(c, pose.Position, eye, me, dt, now, see) then
				away()
				unfade(c)
				continue
			end
			if (pose.Position - eye).Magnitude > c.net.shown then
				if c.job then
					-- On its way to an emergency: out of sight, it drives on all the same.
					if c.shown then
						c.shown = nil
						c.model:PivotTo(HIDDEN)
					end
					continue
				end
				away()
				continue
			end
			-- Drawn where it is: corners are curves in the sim itself. Only a jump (onto another road
			-- at its end, a hand-off) or pulling back into its lane after a crash eases in, from where
			-- it was drawn, without lagging behind it on the move.
			local last = c.last
			if not c.shown then
				c.off = CFrame.identity
			elseif last and ((pose.Position - last.Position).Magnitude > c.v * dt * 1.5 + 2 or pose.LookVector:Dot(last.LookVector) < 0.97) then
				c.off = pose:ToObjectSpace(c.shown :: CFrame)
			end
			c.last = pose
			c.off = c.off:Lerp(CFrame.identity, math.min(1, dt * (if c.back > 0 then 2.2 else 6)))
			local shown = pose * c.off
			c.back = math.max(0, c.back - dt)
			-- Out of view, both where it is and where its model was last put, and not close by: it drives
			-- on in the sim and its model waits till it could be seen.
			if (shown.Position - eye).Magnitude > ALWAYS and not see(shown.Position, SEE_R) and not Crashes.knocked(c.uid) and not see(c.model:GetPivot().Position, SEE_R) then
				c.shown = shown
				if c.giveBack and not c.job and (shown.Position - eye).Magnitude > HAND_BACK then
					c.over = true
				end
				seated[c] = c.rider ~= nil or nil
				local w = c.detail.wheels
				if w then
					w.last = nil -- (its wheels don't spin to catch up)
				end
				continue
			end
			local crashed, gone = Crashes.car(c.uid, c.model, shown, pose, dt)
			if gone then
				away()
				continue
			end
			if crashed and c.rider then
				-- A motorbike knocked over: the rider's thrown off and the bike tumbles away on
				-- its own; this bike and rider turn up again elsewhere, a fresh pair.
				throwOff(c, crashed, eye, rng, folder)
				continue
			end
			if crashed then
				shown = crashed
				c.back = 1.6
				-- Its place in the lane keeps level with it, so its driver pulls straight back in.
				local q = c.net.frame:PointToObjectSpace(crashed.Position)
				local lo, hi = span(c.net, c.along, c.line)
				c.s = math.clamp(if c.along == "x" then q.X else q.Z, lo + 12, hi - 12)
				c.plan, c.turn, c.hold, c.bend = nil, 0, nil, nil
				c.last = poseOf(c)
				c.off = c.last:ToObjectSpace(crashed)
			end
			c.shown = shown
			c.detail.signal = if crashed then 0 else signalOf(c)
			local stand = CarDetail.place(c.detail, shown, (shown.Position - eye).Magnitude, dt)
			if c.rider then
				sitRider(c, stand, eye, rlist, rcfs)
				seated[c] = true
			end
		end
		for k = #cars, 1, -1 do
			if cars[k].over then
				handBack(cars[k])
			end
		end
		-- Riders not on a bike drawn this frame (out of sight, or taken by the player) are hidden.
		for _, c in cars do
			if c.rider and not seated[c] then
				TownLife.hideFigure(c.rider, rlist, rcfs)
			end
		end
		if #rlist > 0 then
			workspace:BulkMoveTo(rlist, rcfs, Enum.BulkMoveMode.FireCFrameChanged)
		end
		-- Knocked-over bikes are cleared once they've lain a while out of the way.
		for k = #dropped, 1, -1 do
			local b = dropped[k]
			b.age += rawDt
			local p = b.model:GetPivot().Position
			if b.age > 120 or (b.age > 20 and (p - eye).Magnitude > 500) or p.Y < -500 then
				b.model:Destroy()
				table.remove(dropped, k)
			end
		end
		-- The verges near the camera, a couple of times a second.
		nextVerge -= rawDt
		if nextVerge > 0 then
			return
		end
		nextVerge = 0.5
		local hide = if eye.Y > TEXTURE_OFF then 1 else 0
		if hide ~= textureFade then
			textureFade = hide
			for _, t in (if ground then ground:GetDescendants() else {}) :: { Instance } do
				if t:IsA("Texture") then
					t.Transparency = hide
				end
			end
		end
		-- Where the camera looks on the ground.
		local cam = workspace.CurrentCamera
		local look = if cam then cam.CFrame.LookVector else Vector3.new(0, -1, 0)
		local focus = if look.Y < -0.05 then eye + look * ((eye.Y - g.top) / -look.Y) else eye
		local near = if eye.Y > WILDS_TOP then -1 else math.clamp(eye.Y * 2, WILDS_MIN, if phone() then WILDS_MAX_PHONE else WILDS_MAX)
		local far = near + 250
		local me = if Players.LocalPlayer then Players.LocalPlayer.UserId else nil
		local towns = workspace:FindFirstChild("Towns")
		local plots = world:FindFirstChild("Plots")
		local keepWilds: { [string]: boolean } = {}
		for _, plot in (if plots then plots:GetChildren() else {}) :: { Instance } do
			local origin = plot:GetAttribute("Origin")
			if typeof(origin) ~= "Vector3" or (me ~= nil and plot:GetAttribute("Owner") == me) then
				continue
			end
			local owned: { [string]: boolean }? = nil
			local lane: { [string]: boolean }? = nil
			local text = ""
			for px = data.PLOT_MIN, data.PLOT_MAX do
				for pz = data.PLOT_MIN, data.PLOT_MAX do
					local mx, mz = landMiddle(px, pz)
					local d = Vector2.new(origin.X + mx - focus.X, origin.Z + mz - focus.Z).Magnitude
					local key = `{plot.Name}:{px},{pz}`
					if d > (if wilds[key] then far else near) then
						continue
					end
					owned = owned or ownedLand(plot, towns)
					if (owned :: any)[`{px},{pz}`] then
						continue
					end
					if not lane then
						text, lane = laneOf(plot, towns)
					end
					keepWilds[key] = true
					if wilds[key] and wildLane[key] ~= text then
						-- Its town's lane out moved: plant it afresh.
						wilds[key]:Destroy()
						wilds[key] = nil
					end
					if not wilds[key] then
						local m = Builder.build(`wilds:{px},{pz}`)
						if m then
							for _, x in m:GetDescendants() do
								if x:IsA("BasePart") then
									x.CanTouch = false
									x.CanQuery = false
									x.CastShadow = false
								end
							end
							m:PivotTo(CFrame.new(origin))
							TownLink.clearWilds(m, origin.X, origin.Z, lane :: any)
							m.Parent = wildsFolder
							wilds[key] = m
							wildLane[key] = text
						end
					end
				end
			end
		end
		for key, m in wilds do
			if not keepWilds[key] then
				m:Destroy()
				wilds[key] = nil
				wildLane[key] = nil
			end
		end
		local keep: { [string]: boolean } = {}
		for _, line in g.lines do
			for _, along in { "x", "z" } do
				local from = -g.reach
				while from < g.reach do
					local mid = from + STRETCH / 2
					local p = if along == "x" then Vector3.new(mid, 0, line) else Vector3.new(line, 0, mid)
					local d = (Vector3.new(eye.X, 0, eye.Z) - p).Magnitude
					local key = `{along}{line}:{from}`
					if stretches[key] and d < VERGE_FAR then
						keep[key] = true
					elseif not stretches[key] and d < VERGE_NEAR and TownTrees.ready() then
						-- (Once the trees' meshes are here, so no stretch is planted without them.)
						stretches[key] = buildStretch(g, verges, along :: any, line, from)
						keep[key] = true
					end
					from += STRETCH
				end
			end
		end
		for key, m in stretches do
			if not keep[key] then
				m:Destroy()
				stretches[key] = nil
			end
		end
	end
end

-- Where the city cars near the camera are now (for people crossing to keep clear of them).
function WorldLife.cityCars(): { Vector3 }
	local out = {}
	for _, c in cars do
		if not c.taken and c.shown and c.net.district then
			table.insert(out, (c.shown :: CFrame).Position)
		end
	end
	return out
end

-- For the emulator: the cars and the nets.
WorldLife._cars = cars
WorldLife._nets = function()
	return nets
end
WorldLife._STOP = STOP
WorldLife.sizeOf = sizeOf

function WorldLife.start()
	task.spawn(function()
		local world = workspace:WaitForChild("World", 120)
		if not world then
			return
		end
		Builder.useLibrary(60)
		local step = WorldLife.attach(world)
		RunService.RenderStepped:Connect(function(rawDt: number)
			if Away.on then
				return
			end
			local cam = workspace.CurrentCamera
			local character = Players.LocalPlayer.Character
			local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
			step(rawDt, if cam then cam.CFrame.Position else Vector3.zero, if root then root.Position else nil, not TownCamera.isWalking())
		end)
	end)
end

return WorldLife
