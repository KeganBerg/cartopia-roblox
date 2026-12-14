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
local SoccerField = require(Shared:WaitForChild("SoccerField")) :: any
local MotorRow = require(Shared:WaitForChild("MotorRow")) :: any
local HubEvents = require(Shared:WaitForChild("HubEvents")) :: any
local RoadClear = require(Shared:WaitForChild("RoadClear")) :: any
local CityStreets = require(Shared:WaitForChild("CityStreets"))
local Metro = require(Shared:WaitForChild("Metro")) :: any
local Crashes = require(script.Parent:WaitForChild("Crashes"))

-- Leaves for the season the models were made in (Catalog.SEASON), like the countryside's trees.
local LEAVES: { [string]: { string } } = {
	fall = { "#d84315", "#ef6c00", "#f9a825", "#c62828", "#2e7d32" },
	winter = { "#eceff1", "#cfd8dc", "#2e5d3a" },
	spring = { "#7cb342", "#9ccc65", "#f8bbd0", "#558b2f" },
	summer = { "#558b2f", "#689f38", "#33691e", "#7cb342" },
}

local WorldLife = {}

local CARS = 30
local CARS_PHONE = 16
local SCALE = 0.8 -- the size cars are drawn at (server/Drive.SCALE)
local LANE = 0.25 -- of the road's width, right of the middle
local GAP = 22 -- studs between the middles of a stopped car and the one in front
local HEADWAY = 0.8 -- and seconds kept behind it on the move, so nobody rides a bumper
local SHOWN = 1400 -- studs from the camera a car is drawn within; past it, it comes back nearer
-- How far from the camera it comes back: just inside SHOWN, so cars drive in from the distance
-- rather than popping up close by.
local RESPAWN_NEAR, RESPAWN_FAR = 1150, 1350
-- In the cities (shared/CityStreets: Meridian City, its highway and Downtown Highvale) the streets
-- are closer together and the towers hide what's round the corner, so the traffic stays nearer the
-- player: drawn within CITY_SHOWN, coming back between CITY_NEAR and CITY_FAR (and never closer
-- than 3/4 of CITY_FAR on the street the player is looking along).
local CITY_SHOWN = 820
local CITY_NEAR, CITY_FAR = 300, 720
local CITY_LANE = 5.5 -- a city car's middle, right of its street's (clear of the parked cars)
-- Corners: a car takes a turn on a quarter circle from its lane into the new one, slowing to the
-- speed that circle allows before it and picking up again after.
local BEND = 14 -- a right turn's radius at least (a left's is wider by both lanes)
local SIDE_PULL = 11 -- studs/s² sideways round a corner: the speed a corner allows is √(this × radius)
local EASE_IN = 14 -- studs/s² it slows at on the way in to a corner (gently, not a stamp on the brakes)
local FOLLOW_EASE = 28 -- studs/s² it slows at coming up behind something slower
local PICK_UP = 18 -- studs/s² it speeds up at (easing off as it nears the speed it wants)
local STOP = 28 -- a car waiting at a red light: its middle this far short of the crossing's
local VERGE_NEAR = 1100 -- verge stretches within this are built...
local VERGE_FAR = 1500 -- ...and cleared past this
local STRETCH = 700 -- studs of road per verge stretch
local HIDDEN = CFrame.new(0, -10000, 0)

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
}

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
}

local cars: { Car } = {}
-- The road grid between the plots and every net the traffic drives (set by attach).
local theGrid: Grid? = nil
local nets: { Net } = {}
local netByName: { [string]: Net } = {}
local byUid: { [string]: Car } = {}
-- Where the knocked cars are this frame (client/Crashes).
local wrecks: { Vector3 } = {}
-- People out on a city's road (client/CityLife), whom cars stop for as they do for the player.
WorldLife.walkers = {} :: { Vector3 }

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

-- Where a car is on the road: its lane, right of the road's middle, facing the way it goes (and
-- tipped up or down a slope).
local function poseOf(c: Car): CFrame
	local n = c.net
	local b = c.bend
	if b then
		local a = b.d / b.r
		local p = b.center - b.h1 * (b.r * math.cos(a)) + b.h0 * (b.r * math.sin(a))
		local h = b.h0 * math.cos(a) + b.h1 * math.sin(a)
		return n.frame * CFrame.new(p.X, heightAt(n, p.X, p.Y), p.Y) * CFrame.Angles(0, math.atan2(h.X, h.Y), 0)
	end
	local fx, fz = if c.along == "x" then c.dir else 0, if c.along == "z" then c.dir else 0
	-- Right of a car facing (fx, fz) is (-fz, fx).
	local x = (if c.along == "x" then c.s else c.line) - fz * n.lane
	local z = (if c.along == "z" then c.s else c.line) + fx * n.lane
	local y = heightAt(n, x, z)
	local pitch = 0
	if n.height then
		pitch = math.atan2(heightAt(n, x + fx * 4, z + fz * 4) - heightAt(n, x - fx * 4, z - fz * 4), 8)
	end
	-- Car models face +Z.
	return n.frame * CFrame.new(x, y, z) * CFrame.Angles(0, math.atan2(fx, fz), 0) * CFrame.Angles(-pitch, 0, 0)
end

-- A road car: the real model, painted, at the size cars are driven at. Returns it with its detail.
local function carModel(id: string, color: string): (Model?, CarDetail.Detail?)
	local m = Builder.build(id)
	if not m then
		return nil, nil
	end
	Paint.apply(m, Paint.jobOf({ color = color }))
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanTouch = false
		end
	end
	local detail = CarDetail.track(m)
	if math.abs(m:GetScale() - SCALE) > 1e-3 then
		m:ScaleTo(SCALE)
	end
	return m, detail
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
		local m, detail = carModel(def.id, color)
		if not m or not detail then
			continue
		end
		local uid = `visitor:road:{i}`
		m.Name = uid
		m:SetAttribute("Uid", uid)
		m:SetAttribute("Model", def.id)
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
		table.insert(cars, c)
		byUid[uid] = c
	end
end

-- Puts a car on a road some way from `eye` (not on top of another): on the net nearest the camera
-- mostly, now and then another within reach. False if no road is near enough.
local function respawn(c: Car, eye: Vector3, rng: Random): boolean
	local near: { Net } = {}
	local best, bestD = nil :: Net?, math.huge
	for _, n in nets do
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
			if math.abs(sAt - l) < (if city then STOP + 70 else 170) then
				sAt = math.huge
			end
		end
		if not city and sAt < math.huge then
			sAt = math.clamp(sAt, slo + 170, shi - 170)
		elseif sAt < slo + 20 or sAt > shi - 20 then
			continue
		end
		if shut(n, along, line, sAt) then
			continue
		end
		local clear = true
		for _, o in cars do
			if o ~= c and o.net == n and o.along == along and o.line == line and math.abs(o.s - sAt) < GAP * 4.5 then
				clear = false
			end
		end
		if clear then
			Crashes.drop(c.uid)
			c.back = 0
			c.net, c.along, c.line, c.s = n, along, line, sAt
			c.dir = if rng:NextNumber() < 0.5 then 1 else -1
			c.v = c.cruise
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
local function clearAhead(c: Car, me: Vector3?): number
	local best = math.huge
	aheadV = 0
	for _, o in cars do
		if o ~= c and not o.taken and o.net == c.net and o.along == c.along and o.line == c.line and o.dir == c.dir then
			local d = (o.s - c.s) * c.dir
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
		local fwd = (here :: CFrame).LookVector
		local rel = p - at
		local ahead = rel:Dot(fwd)
		local side = (rel - fwd * ahead).Magnitude
		if ahead > 0 and side < wide and ahead < best then
			best = ahead
			aheadV = 0
		end
	end
	if me then
		check(me, c.net.width * 0.35)
	end
	-- Cars knocked out of their lanes (client/Crashes): it stops short of a wreck in its way.
	for _, p in wrecks do
		check(p, 8)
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
	local before = ahead - STOP
	if before < -2 then
		-- Past the stop line already: through it goes.
		return nil
	end
	local cx = if c.along == "x" then nextLine else c.line
	local cz = if c.along == "x" then c.line else nextLine
	if not CityStreets.litAt(d, cx, cz) then
		return nil
	end
	local t = CityStreets.phase(cx, cz, now)
	local light = CityStreets.light(c.along, t)
	local key = `{cx},{cz}`
	if light == "yellow" and c.hold ~= key then
		-- On amber: through if it'll be over the line before red, or if it couldn't stop in time;
		-- else it stops. (Once it's stopping it keeps stopping: slowing down mustn't make it look
		-- too close to stop after all.)
		local makesIt = before < c.v * CityStreets.left(c.along, t) - 1
		local canStop = c.v * c.v / 160 < before - 2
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
	if zebraBusy(n, along, line, at) then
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
	if not laneClear(c, n, k.along, k.line, k.way, k.exit) or zebraBusy(n, k.along, k.line, k.at) then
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

local function stepCar(c: Car, dt: number, me: Vector3?, rng: Random, now: number)
	local n = c.net
	local room = clearAhead(c, me)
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
			c.s = bendS(b, b.exit, c.dir)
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
		c.turn = if nextLine and rng:NextNumber() < 0.35 then (if rng:NextNumber() < 0.5 then 1 else -1) else 0
		if nextLine and n.leave and n.leave(c, nextLine, rng) then
			-- Off this net at the road's end (client/WorldLife's hand-offs): straight on to it.
			c.turn = 0
		elseif nextLine then
			c.turn = openTurn(c, nextLine, c.turn, rng)
		end
	end
	-- The corner ahead, if it's turning: slowing to its speed on the way in, gently.
	local corner: Corner? = if c.turn ~= 0 and nextLine then cornerAt(c, nextLine, c.turn) else nil
	local toCorner = math.huge
	if corner then
		toCorner = (corner.entry - c.s) * c.dir
		if toCorner < 60 and not laneClear(c, n, corner.along, corner.line, corner.way, corner.exit) then
			-- The street round the corner is full: straight on instead if it can, or else it eases
			-- to a stop where the corner starts and waits (not a stop dead from the corner's speed).
			if openTurn(c, nextLine :: number, 0, rng) == 0 then
				c.turn = 0
				corner = nil
				toCorner = math.huge
			else
				room = math.min(room, math.max(0, toCorner) + GAP)
			end
		end
	end
	local red = stopForLight(c, now)
	local brake = 90
	if red then
		-- (A stud short of the line, and as hard on the brakes as stopping there takes.)
		room = math.min(room, math.max(0, red - 1) + GAP)
		brake = math.clamp(c.v * c.v / (2 * math.max(red - 1, 0.5)) * 1.25, 90, 220)
	end
	-- The speed it can go and still keep its distance: the gap grows with speed. And coming up on
	-- something slower (a car that's just turned in ahead), it eases off early rather than closing
	-- right up and braking hard.
	local want = math.clamp((room - GAP) / HEADWAY, 0, c.cruise)
	if room < math.huge and not red then
		want = math.min(want, math.sqrt(aheadV ^ 2 + 2 * FOLLOW_EASE * math.max(0, room - GAP - aheadV * HEADWAY)))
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
			return
		end
		if openTurn(c, nextLine :: number, 0, rng) == 0 then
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
		if n.exit and n.exit(c, rng) then
			return
		end
		local at = if c.dir < 0 then lo else hi
		local road = nearestOf(roadsOf(n, other(c.along)), at)
		local way = if rng:NextNumber() < 0.5 then 1 else -1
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
				if not turnOnto(c, nearestOf(roadsOf(n, other(c.along)), l), c.line, turn) and shut(n, c.along, c.line, l + c.dir * 2) then
					-- No room round the corner, and straight on is closed: it waits at the line.
					c.s = l - c.dir
					c.v = 0
				end
			end
			break
		end
	end
end

-- The traffic's nets: the roads between the plots, and each city's streets (Meridian's with its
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
	meridian.exit = function(c: Car, rng: Random): boolean
		if c.along ~= "z" or c.line ~= 0 or c.dir > 0 then
			return false
		end
		local along: "x" | "z" = if rng:NextNumber() < 0.5 then "x" else "z"
		local line, s = roadsOf(highvale, along)[1], crossesOf(highvale, along)[1] + 12
		if not laneClear(c, highvale, along, line, 1, s) then
			-- No room yet: it waits at the highway's end.
			c.s, c.v = hwFrom + 10, 0
			return true
		end
		c.net, c.along, c.line, c.s, c.dir, c.hold = highvale, along, line, s, 1, nil
		return true
	end
	-- And from that crossing, now and then, up the highway to the city.
	local function upTheHighway(c: Car): boolean
		return c.dir < 0 and c.line == roadsOf(highvale, c.along)[1]
	end
	highvale.leave = function(c: Car, l: number, rng: Random): boolean
		local lo = span(highvale, c.along, c.line)
		return upTheHighway(c) and math.abs(l - lo) < 1 and rng:NextNumber() >= 0.4
	end
	highvale.exit = function(c: Car, _rng: Random): boolean
		if not upTheHighway(c) then
			return false
		end
		if not laneClear(c, meridian, "z", 0, 1, hwFrom + 12) then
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

-- A low-poly tree like the town's: a short trunk and a round crown of leaves in the season's
-- colours. Two parts.
local function makeTree(parent: Instance, p: Vector3, size: number, rng: Random)
	local leaves = LEAVES[Catalog.SEASON or "summer"] or LEAVES.summer
	local trunk = Instance.new("Part")
	trunk.Name = "TreeTrunk"
	trunk.Shape = Enum.PartType.Cylinder
	trunk.Size = Vector3.new(size * 0.6, size * 0.16, size * 0.16)
	trunk.CFrame = CFrame.new(p + Vector3.new(0, size * 0.3, 0)) * CFrame.Angles(0, 0, math.pi / 2)
	trunk.Color = Color3.fromHex("#6d4c41")
	local crown = Instance.new("Part")
	crown.Name = "TreeCrown"
	crown.Shape = Enum.PartType.Ball
	crown.Size = Vector3.new(size * 0.8, size * 0.8, size * 0.8)
	crown.CFrame = CFrame.new(p + Vector3.new(0, size * 0.85, 0))
	crown.Color = Color3.fromHex(leaves[rng:NextInteger(1, #leaves)])
	for _, x in { trunk, crown } do
		x.Anchored = true
		x.CanCollide = x == trunk
		x.CanTouch = false
		x.CanQuery = false
		x.Material = Enum.Material.SmoothPlastic
		x.TopSurface = Enum.SurfaceType.Smooth
		x.BottomSurface = Enum.SurfaceType.Smooth
		x.Parent = parent
	end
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
			-- shared/TownLink).
			local lamp = at(s, side, 6)
			if not TownLink.covers(lamp.X, lamp.Z, 8) and not TownSquare.covers(lamp.X, lamp.Z, 8) and not StuntPark.inside(lamp.X, lamp.Z, 8) and not SoccerField.covers(lamp.X, lamp.Z, 8) and not MotorRow.inside(lamp.X, lamp.Z, 8) and not HubEvents.onLot(lamp.X, lamp.Z, 8) and not HubEvents.nearArch(lamp.X, lamp.Z) then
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
					reach = scale * 0.4 -- (makeTree's crown)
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
				if RoadClear.blocked(p.X, p.Z, reach + 4) or SoccerField.covers(p.X, p.Z, 40) then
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
		if not c.taken and c.shown then
			out[c.uid] = c.model
		end
	end
	return out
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
					local fresh, detail = carModel(c.model:GetAttribute("Model") :: string, c.model:GetAttribute("Color") :: string)
					if fresh and detail then
						c.detail = CarDetail.swap(c.detail, fresh, detail)
						c.model = fresh
					end
				end
			end
		end
		local now = workspace:GetServerTimeNow()
		wrecks = Crashes.spots()
		for _, c in cars do
			if c.taken then
				continue
			end
			if board then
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
			-- Knocked out of its lane in a crash (client/Crashes), its place in the lane waits for it.
			if Crashes.knocked(c.uid) then
				c.v = 0
			else
				stepCar(c, dt, me, rng, now)
			end
			local pose = poseOf(c)
			local function away()
				-- Too far to see: it turns up again on a road a little way from the camera (in the
				-- city when the camera's there), so the roads round the player always have traffic.
				c.shown = nil
				Crashes.drop(c.uid)
				c.model:PivotTo(HIDDEN)
				if not respawn(c, eye, rng) then
					c.idle = 0.5 + rng:NextNumber() * 0.5
				end
			end
			if (pose.Position - eye).Magnitude > c.net.shown then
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
			local crashed, gone = Crashes.car(c.uid, c.model, shown, pose, dt)
			if gone then
				away()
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
			c.model:PivotTo(shown)
			CarDetail.lod(c.detail, (shown.Position - eye).Magnitude)
			CarDetail.wheels(c.detail, shown, dt)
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
					elseif not stretches[key] and d < VERGE_NEAR then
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

function WorldLife.start()
	task.spawn(function()
		local world = workspace:WaitForChild("World", 120)
		if not world then
			return
		end
		Builder.useLibrary(60)
		local step = WorldLife.attach(world)
		RunService.RenderStepped:Connect(function(rawDt: number)
			local cam = workspace.CurrentCamera
			local character = Players.LocalPlayer.Character
			local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
			step(rawDt, if cam then cam.CFrame.Position else Vector3.zero, if root then root.Position else nil, not TownCamera.isWalking())
		end)
	end)
end

return WorldLife
