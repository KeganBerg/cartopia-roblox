--!strict
-- The story's street races (shared/Story): a rival of the Chrome Kings waits by a start box on a
-- Velora street; stop in the box beside their car and press RACE, and after a countdown you race
-- them round the streets, lap after lap, back to the box (server/StoryRace keeps the clock,
-- client/StoryRace draws their car, the rings and the result).
--
-- A rival drives the route as a good driver in a car of `pace` PI, boosting all the way, taking
-- `slack` times as long as a perfect one would (shared/Phantom.profile: the same top speed, pull and
-- turning shared/CarFeel gives a player's car), losing that time the way they drive (shared/
-- RivalDriver: early on the brakes, slow through the bends, late off the line), so the chapter's rival can be beaten by a
-- starter car driven well and later ones need a quicker car.
--
-- Plain arithmetic: shared/Story, the server, the client and the tests share it.

local function shared(name: string): any
	local env = (getfenv(1) :: any)
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end

local Metro = shared("Metro")
local CityRoute = shared("CityRoute")
local Phantom = shared("Phantom")
local CarFeel = shared("CarFeel")
local RivalDriver = shared("RivalDriver")
local Raceway = shared("Raceway")
local OldRoad = shared("OldRoad")
local Landscape = shared("Landscape")
local Baked = shared("Baked")

local StoryRace = {}

StoryRace.RADIUS = 34 -- how close (across the ground) a car must pass a checkpoint's middle
StoryRace.BOX = 24 -- the start box's reach round its middle
StoryRace.STOP = 10 -- slower than this (studs a second) in the box is stopped
StoryRace.COUNT = 3 -- seconds from RACE to GO
StoryRace.LOST = 45 -- seconds without the next checkpoint: the race is off
StoryRace.JUMP = 400 -- studs in one look: a warp, not driving
StoryRace.STATE = "story" -- server/SideQuests state keys: "story.<quest id>" = 1 once won
-- A drift duel (kind "drift"): from GO, `duration` seconds to drift longer than the rival's
-- `target` seconds, anywhere. A drift counts while the car slides at least DRIFT_SLIP off its nose
-- going at least DRIFT_SPEED (the server sees both: client/CarDrive turns the car to its nose and
-- moves it along the slide, shared/Drift).
StoryRace.DRIFT_SLIP = math.rad(9)
StoryRace.DRIFT_SPEED = 22

export type Point = { number } -- { x, y, z, dx, dz }: a checkpoint, as server/Trials sends them
export type Race = {
	id: string,
	quest: string, -- the mission (shared/Story) whose step it is
	name: string, -- on the cards
	rival: string, -- who (shared/Story.CAST)
	car: string, -- their car's model, and its paint
	color: string,
	pace: number,
	slack: number,
	need: number?, -- the PI a good driver needs to win (tests/story checks it), shown when you lose in less
	laps: number,
	path: { { number } }, -- { x, z, y } every few studs, as driven (the rival's line)
	cps: { Point },
	s: { number },
	t: { number },
	v: { number }, -- and how fast they're going there
	on: { Point }, -- the road past the finish, where the rival rolls to a stop
	time: number, -- the rival's time (seconds)
	kind: string, -- "race" | "drift"
	duration: number?, -- a drift duel's clock (seconds from GO)
	target: number?, -- seconds of drifting to beat (the rival's)
	box: { x: number, y: number, z: number, dx: number, dz: number },
	boxStand: { x: number, y: number, z: number, yaw: number, u: number, v: number },
	-- Where the rival waits: on the sidewalk by the box (shared/Story's giver), and their car
	-- beside the box, nose the way the race goes.
	giver: { x: number, y: number, z: number, yaw: number, u: number, v: number, reach: number },
	carAt: { x: number, y: number, z: number, dx: number, dz: number },
	carSide: number, -- how far left of the line their car waits (and starts)
	night: boolean?, -- only after dark (the game's clock): the final race
	where: string?, -- a world race's place (shared/Places id): out of the city's streets
}

-- A loop of corners (city u, v) driven `laps` times from `start` back to it: { { u, v } }.
local function laps(start: { number }, loop: { { number } }, n: number): { { number } }
	local out = { start }
	for _ = 1, n do
		for _, p in loop do
			table.insert(out, p)
		end
		table.insert(out, start)
	end
	return out
end

local function build(o: { [string]: any }): Race
	-- (A city race: laps of street corners, in the right-hand lane. Or a world line given as is,
	-- { x, z, y }: the highway, the Raceway's track, the Old Road.)
	local line: { { number } } = o.line or {}
	if not o.line then
		local corners = laps(o.start, o.loop, o.laps)
		local lane = CityRoute.lane(corners) -- world { x, y, z } in the right-hand lane
		for _, p in lane do
			table.insert(line, { p[1], p[3], p[2] })
		end
	end
	local path = Phantom.dense(line, 4)
	-- (Their time is a perfect run's, `slack` times over; how they lose it is the way they drive.)
	local s, _, perfect, limit = Phantom.profile(path, o.pace)
	local time = perfect * o.slack
	local tune = CarFeel.tune(o.pace)
	local drive = RivalDriver.run({
		s = s,
		limit = limit,
		top = tune.top * CarFeel.BOOST,
		pull = tune.accel * CarFeel.BOOST_ACCEL,
		brake = Phantom.BRAKE,
		target = time,
		style = RivalDriver.styleOf(o.rival),
		seed = #path,
	})
	local t, v = drive.t, drive.v
	t[#t] = time
	-- (Past the finish: straight on, unless the race says where its road goes.)
	local on = { path[#path] }
	if o.on then
		for _, p in o.on do
			table.insert(on, p)
		end
	else
		local e, f = path[#path], path[math.max(1, #path - 3)]
		local ex, ez = e[1] - f[1], e[2] - f[2]
		local el = math.max(1e-6, math.sqrt(ex * ex + ez * ez))
		table.insert(on, { e[1] + ex / el * 120, e[2] + ez / el * 120, e[3] })
	end
	-- The box: the line's start, facing along it.
	local a, b = path[1], path[2]
	local dx, dz = b[1] - a[1], b[2] - a[2]
	local l = math.max(1e-6, math.sqrt(dx * dx + dz * dz))
	dx, dz = dx / l, dz / l
	local box = { x = a[1], y = a[3], z = a[2], dx = dx, dz = dz }
	local bu, bv = Metro.toCity(a[1], a[2])
	local yaw = math.atan2(dx, dz)
	-- (Right of the way: (-dz, dx) in the world; the sidewalk's past the kerb.)
	local rx, rz = -dz, dx
	-- (Past the kerb and the parking bays, behind the box: clear of the lamp post and its banner.)
	-- (A world race says where: o.giverSide studs right of its line, on o.ground's ground.)
	local side = o.giverSide or (19.5 - CityRoute.LANE)
	local gx, gz = a[1] + rx * side + dx * (-17), a[2] + rz * side + dz * (-17)
	local gu, gv = Metro.toCity(gx, gz)
	local gy = if o.ground then o.ground(gx, gz) else Metro.Y
	-- (Facing the street: toward the box.)
	-- (reach: from the box too, so pulling into it starts the mission, shared/SideQuests.move.)
	local giver = { x = gx, y = gy + 0.4, z = gz, yaw = math.atan2(-rx, -rz), u = gu, v = gv, reach = 30 }
	-- (Jett's car: in the next lane, a car's width clear of yours in the box.)
	local carSide = o.carSide or 13
	-- (o.carAlong: how far ahead of the box's middle it waits; behind it, negative.)
	local carAlong = o.carAlong or 2
	local cx, cz = a[1] - rx * carSide + dx * carAlong, a[2] - rz * carSide + dz * carAlong
	return {
		id = o.id,
		quest = o.quest,
		kind = o.kind or "race",
		duration = o.duration,
		target = o.target,
		name = o.name,
		rival = o.rival,
		car = o.car,
		color = o.color,
		pace = o.pace,
		slack = o.slack,
		need = o.need,
		laps = o.laps,
		path = path,
		cps = Phantom.checkpoints(Phantom.dense(line, 10)),
		s = s,
		t = t,
		v = v,
		on = on,
		time = time,
		box = box,
		boxStand = { x = a[1], y = a[3], z = a[2], yaw = yaw, u = bu, v = bv },
		giver = giver,
		carAt = { x = cx, y = if o.ground then o.ground(cx, cz) else Metro.Y, z = cz, dx = dx, dz = dz },
		night = o.night,
		carSide = carSide,
		where = o.where,
	}
end

local U, V = Metro.U_LINES, Metro.V_LINES

-- (World lines: { x, z, y }.)
-- From a Velora street (V[2], by U[8]) to the city's gate on u = 0, out down the highway in the
-- right-hand lane, to its Highvale end.
local function highwayLine(): { { number } }
	local out: { { number } } = {}
	-- (From mid-block, not on the crossing: play-test 3 sat in the box on the crosswalk.)
	for _, p in CityRoute.lane({ { (U[7] + U[8]) / 2, V[2] }, { 0, V[2] }, { 0, Metro.V0 } }) do
		table.insert(out, { p[1], p[3], p[2] })
	end
	local v0, v1 = Metro.V0 - 20, Metro.HIGHWAY_FROM + 40
	local ax, az = Metro.toWorld(0, v0)
	local bx, bz = Metro.toWorld(0, v1)
	local dx, dz = bx - ax, bz - az
	local l = math.sqrt(dx * dx + dz * dz)
	dx, dz = dx / l, dz / l
	local rx, rz = -dz, dx
	local n = math.ceil((v0 - v1) / 20)
	for i = 0, n do
		local v = v0 + (v1 - v0) * i / n
		local x, z = Metro.toWorld(0, v)
		table.insert(out, { x + rx * CityRoute.LANE, z + rz * CityRoute.LANE, Metro.highwayY(v) })
	end
	return out
end

-- The Raceway's middle, n laps from its start line.
local AHEAD = 40
local function racewayLine(n: number): { { number } }
	local out: { { number } } = {}
	local y = Raceway.worldY(Raceway.TOP)
	local k = math.ceil(Raceway.LENGTH / 8)
	for i = 0, k * n do
		-- (From AHEAD past the start line, so the box is clear of the Grand Prix grid behind it:
		-- its false-start words showed in the duel's countdown, quick check 5.)
		local x, z = Raceway.at(AHEAD + i * Raceway.LENGTH / k)
		local wx, wz = Raceway.toWorld(x, z)
		table.insert(out, { wx, wz, y })
	end
	return out
end

-- The Old Road from where the Warp puts you (shared/OldRoad.spot: short of Hollow Peak Tunnel),
-- through it to its far end and back.
local function oldRoadLine(): { { number } }
	local out: { { number } } = {}
	local w = OldRoad.portalsAlong()
	-- (From just short of the west portal: ahead of where the Warp map leaves you (OldRoad.spot,
	-- 70 short), facing it, and well past the Midnight Run's TUNNEL GATE arch (45 short) so it's
	-- behind the camera. Play-test 3.)
	local s0, s1 = w - 15, OldRoad.length() - 60
	-- (Out in the right-hand lane, round at the far end, and back in the other.)
	local function at(s: number, side: number)
		local r = OldRoad.roadAt(s)
		-- (Right of (dx, dz): (-dz, dx).)
		table.insert(out, { r[1] - r[5] * side, r[2] + r[4] * side, r[3] })
	end
	local s = s0
	while s <= s1 do
		at(s, 4)
		s += 10
	end
	s = s1
	while s >= s0 do
		at(s, -4)
		s -= 10
	end
	return out
end

-- And on past its finish, back the way you came.
local function oldRoadOn(): { { number } }
	local out: { { number } } = {}
	local s0 = OldRoad.portalsAlong() - 15
	for k = 1, 12 do
		local r = OldRoad.roadAt(s0 - k * 10)
		table.insert(out, { r[1] + r[5] * 4, r[2] - r[4] * 4, r[3] })
	end
	return out
end

-- The races (invented names). Ids are saved by nothing (the quest's state is): safe to tune.
local SPECS: { () -> Race } = {
	-- Chapter 1: Jett, two laps of the Seaport's streets from Hill St (V[8]) round Ridge St (V[9]).
	function(): Race
		return build({
			id = "jett1",
			quest = "story1d",
			name = "Seaport Sprint",
			rival = "jett",
			car = "kitsune",
			color = "#8e44ff",
			pace = 40,
			slack = 1.2,
			laps = 2,
			start = { (U[16] + U[17]) / 2, V[8] },
			loop = { { U[14], V[8] }, { U[14], V[9] }, { U[17], V[9] }, { U[17], V[8] } },
		})
	end,
	-- Chapter 2: Jett's drift duel in the Financial district, the Kings' own streets (Bank St,
	-- V[7]). He drives a lap round the block while you drift; out-drift his 8 seconds in 45 (Studio play-test: 12 was too hard).
	function(): Race
		return build({
			id = "jett2",
			quest = "story2d",
			kind = "drift",
			duration = 45,
			target = 8,
			name = "Drift Duel",
			rival = "jett",
			car = "kitsune",
			color = "#8e44ff",
			pace = 30,
			slack = 1.3,
			laps = 2,
			start = { (U[9] + U[10]) / 2, V[7] },
			loop = { { U[9], V[7] }, { U[9], V[8] }, { U[10], V[8] }, { U[10], V[7] } },
		})
	end,
	-- Chapter 5: King of Velora. Rook, a Kings racer, on the Highvale highway: from a Velora
	-- street out of the city's gate and down the highway to its Highvale end.
	function(): Race
		return build({
			id = "kings1",
			quest = "story5a",
			name = "Highway Run",
			rival = "rook",
			car = "nightwing",
			color = "#5b2a86",
			pace = 50,
			slack = 1.2,
			need = 50,
			laps = 1,
			line = highwayLine(),
		})
	end,
	-- Vix, the Kings' track ace: two laps of the Cartopia Raceway from its start line.
	function(): Race
		return build({
			id = "kings2",
			quest = "story5b",
			name = "Raceway Duel",
			rival = "vix",
			car = "lancer",
			color = "#7b1fa2",
			pace = 60,
			slack = 1.2,
			need = 55,
			laps = 2,
			line = racewayLine(2),
			giverSide = 26,
			carSide = 9,
			ground = function(): number
				return Raceway.worldY(Raceway.TOP)
			end,
			where = "raceway",
		})
	end,
	-- Jett one last time, on the Old Road out through Hollow Peak Tunnel.
	function(): Race
		return build({
			id = "jett3",
			quest = "story5c",
			name = "Old Road Showdown",
			rival = "jett",
			car = "kitsune",
			color = "#8e44ff",
			pace = 70,
			slack = 1.2,
			need = 70,
			laps = 1,
			line = oldRoadLine(),
			on = oldRoadOn(),
			giverSide = 20,
			carSide = 8,
			ground = function(x: number, z: number): number
				return Landscape.sample(x, z).h
			end,
			where = "oldroad",
		})
	end,
	-- The final: Victor Steele in his Kingsway GT, two laps of downtown, only after dark.
	function(): Race
		return build({
			id = "steele",
			quest = "story5d",
			name = "Midnight Race",
			rival = "steele",
			car = "kingsway",
			color = "#2a1238",
			pace = 85,
			slack = 1.2,
			need = 80,
			laps = 2,
			night = true,
			start = { (U[8] + U[9]) / 2, V[5] },
			loop = { { U[7], V[5] }, { U[7], V[6] }, { U[9], V[6] }, { U[9], V[5] } },
		})
	end,
}
-- What a race's line comes to: hundreds of points each, wanted only by someone racing it.
local LINE = { "path", "cps", "s", "t", "v", "on" }
-- (The rest, where its box, giver and rival's car are, is worked out when the game is published:
-- shared/Baked. Its line is worked out when it's first asked for.)
StoryRace.LIST = Baked.get("storyraces", function(): { Race }
	local out = {}
	for i, spec in SPECS do
		local r = spec() :: any
		for _, k in LINE do
			r[k] = nil
		end
		out[i] = r
	end
	return out
end) :: { Race }
for i, r in StoryRace.LIST do
	setmetatable(r :: any, {
		__index = function(t: any, k: any): any
			if not table.find(LINE, k) then
				return nil
			end
			-- (Worked out first: let go of only once it's there, so one failed go isn't for good.)
			local full = SPECS[i]() :: any
			setmetatable(t, nil)
			for _, name in LINE do
				t[name] = full[name]
			end
			return t[k]
		end,
	})
end

-- (shared/AfterDarkRace builds its rival races the same way.)
StoryRace.build = build

StoryRace.byId = {} :: { [string]: Race }
for _, r in StoryRace.LIST do
	StoryRace.byId[r.id] = r
end

-- The race for a mission, or nil.
function StoryRace.forQuest(id: string): Race?
	for _, r in StoryRace.LIST do
		if r.quest == id then
			return r
		end
	end
	return nil
end

-- Whether world (x, z) is in a race's start box.
function StoryRace.inBox(r: Race, x: number, z: number): boolean
	return (x - r.box.x) ^ 2 + (z - r.box.z) ^ 2 < StoryRace.BOX * StoryRace.BOX
end

-- The spot d studs along the rival's way: along the race's line, then on past its finish. i: the
-- line's point before it, if it's known. x, y, z.
local function spot(r: Race, d: number, i: number?): (number, number, number)
	local n = #r.path
	local a, b, f
	if d >= r.s[n] then
		local left, k = d - r.s[n], 1
		while true do
			a, b = r.on[k], r.on[k + 1]
			local len = math.max(1e-6, math.sqrt((b[1] - a[1]) ^ 2 + (b[2] - a[2]) ^ 2))
			if left <= len or not r.on[k + 2] then
				f = math.min(left / len, 1)
				break
			end
			left -= len
			k += 1
		end
	else
		local k = math.clamp(i or 1, 1, n - 1)
		while k > 1 and r.s[k] > d do
			k -= 1
		end
		while k < n - 1 and r.s[k + 1] <= d do
			k += 1
		end
		a, b = r.path[k], r.path[k + 1]
		-- (Behind the start: straight back from it.)
		f = (d - r.s[k]) / math.max(r.s[k + 1] - r.s[k], 1e-6)
	end
	local x, y, z = a[1] + (b[1] - a[1]) * f, a[3] + (b[3] - a[3]) * f, a[2] + (b[2] - a[2]) * f
	-- (Pulling out from beside the box over the first stretch.)
	if d < 90 then
		local u = math.clamp(d / 90, 0, 1)
		local k = 1 - u * u * (3 - 2 * u)
		x += (r.carAt.x - r.box.x) * k
		z += (r.carAt.z - r.box.z) * k
	end
	return x, y, z
end

local NOSE = 9 -- studs before and behind a car's middle that say which way it faces
StoryRace.ROLL_OUT = 70 -- how hard a rival brakes past the finish (studs a second each second)

-- Where the rival is t seconds after GO: x, y (the road's top), z and the way they face (dx, dz),
-- how steep the road is there (studs up a stud on), their speed and their pull (braking negative).
-- Before GO they wait in their car beside the box; past the finish they brake to a stop.
function StoryRace.at(r: Race, t: number): (number, number, number, number, number, number, number, number)
	local n = #r.path
	if t <= 0 then
		local c = r.carAt
		return c.x, c.y, c.z, c.dx, c.dz, 0, 0, 0
	end
	local d, v, pull, i
	if t >= r.time then
		local v0 = r.v[n]
		local u = math.min(t - r.time, v0 / StoryRace.ROLL_OUT)
		d, v, i = r.s[n] + v0 * u - StoryRace.ROLL_OUT * u * u / 2, v0 - StoryRace.ROLL_OUT * u, n - 1
		pull = if v > 0 then -StoryRace.ROLL_OUT else 0
	else
		d, v, pull, i = RivalDriver.at({ s = r.s, t = r.t, v = r.v, finish = r.time } :: any, t)
	end
	local x, y, z = spot(r, d, i)
	-- (Facing along the road under the car, nose to tail, so it turns smoothly through a corner.)
	local ax, ay, az = spot(r, d - NOSE, i)
	local bx, by, bz = spot(r, d + NOSE, i)
	local dx, dz = bx - ax, bz - az
	local l = math.max(1e-6, math.sqrt(dx * dx + dz * dz))
	return x, y, z, dx / l, dz / l, (by - ay) / l, v, pull
end

-- The state key a win marks (server/SideQuests), and the flag a step needs.
function StoryRace.key(r: Race): string
	return `{StoryRace.STATE}.{r.quest}`
end

return StoryRace
