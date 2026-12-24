--!strict
-- The story's street races (shared/Story): a rival of the Chrome Kings waits by a start box on a
-- Meridian street; stop in the box beside their car and press RACE, and after a countdown you race
-- them round the streets, lap after lap, back to the box (server/StoryRace keeps the clock,
-- client/StoryRace draws their car, the rings and the result).
--
-- A rival drives the route as a good driver in a car of `pace` PI, boosting all the way, taking
-- `slack` times as long as a perfect one would (shared/Phantom.profile: the same top speed, pull and
-- turning shared/CarFeel gives a player's car), so the chapter's rival can be beaten by a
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
	laps: number,
	path: { { number } }, -- { x, z, y } every few studs, as driven (the rival's line)
	cps: { Point },
	s: { number },
	t: { number },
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
	local s, t, time = Phantom.profile(path, o.pace)
	for i = 1, #t do
		t[i] *= o.slack
	end
	time *= o.slack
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
	local cx, cz = a[1] - rx * carSide + dx * 2, a[2] - rz * carSide + dz * 2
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
		laps = o.laps,
		path = path,
		cps = Phantom.checkpoints(Phantom.dense(line, 10)),
		s = s,
		t = t,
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

-- The races (invented names). Ids are saved by nothing (the quest's state is): safe to tune.
StoryRace.LIST = {
	-- Chapter 1: Jett, two laps of the Seaport's streets from Hill St (V[8]) round Ridge St (V[9]).
	build({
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
	}),
	-- Chapter 2: Jett's drift duel in the Financial district, the Kings' own streets (Bank St,
	-- V[7]). He drives a lap round the block while you drift; out-drift his 8 seconds in 45 (Studio play-test: 12 was too hard).
	build({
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
	}),
} :: { Race }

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

-- Where the rival is t seconds after GO: x, y (the road's top), z and the way they face (dx, dz).
-- Before GO they wait in their car beside the box; past the finish they stay there.
function StoryRace.at(r: Race, t: number): (number, number, number, number, number)
	local n = #r.path
	if t <= 0 then
		local c = r.carAt
		return c.x, c.y, c.z, c.dx, c.dz
	end
	local i
	if t >= r.time then
		i = n - 1
	else
		local lo, hi = 1, n
		while hi - lo > 1 do
			local mid = (lo + hi) // 2
			if r.t[mid] <= t then
				lo = mid
			else
				hi = mid
			end
		end
		i = lo
	end
	local a, b = r.path[i], r.path[math.min(n, i + 1)]
	local f = 0
	if t >= r.time then
		f = 1
	elseif r.t[i + 1] and r.t[i + 1] > r.t[i] then
		f = (t - r.t[i]) / (r.t[i + 1] - r.t[i])
	end
	local dx, dz = b[1] - a[1], b[2] - a[2]
	local l = math.max(1e-6, math.sqrt(dx * dx + dz * dz))
	local x, y, z = a[1] + dx * f, a[3] + (b[3] - a[3]) * f, a[2] + dz * f
	-- (Pulling out from beside the box over the first stretch.)
	local s = r.s[i] + (r.s[math.min(n, i + 1)] - r.s[i]) * f
	if s < 90 then
		local k = 1 - s / 90
		local c = r.carAt
		local ox, oz = c.x - r.box.x, c.z - r.box.z
		x += ox * k
		z += oz * k
	end
	return x, y, z, dx / l, dz / l
end

-- The state key a win marks (server/SideQuests), and the flag a step needs.
function StoryRace.key(r: Race): string
	return `{StoryRace.STATE}.{r.quest}`
end

return StoryRace
