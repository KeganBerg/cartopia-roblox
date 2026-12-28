--!strict
-- Snowcrest Peaks' ice races (step 4 of Kegan's approved plan, 2026-12-26), in your own car, with ice
-- under the tyres (shared/Ice):
--
--   Ice Oval       three laps of the oval on Lake Glassmere against five drivers
--   Ice Drift      60 seconds in the two drift rings inside the oval, scored like the Stunt Park's
--                  Drift Ring (shared/StuntScore)
--   Glacier Rally  from Rescue Hut 7 down the mountain (shared/SnowTrack) to the lake, against three
--                  ghost times, with pace notes
--   Championship   all three back to back, opened by Silver on all three; its medal is the lowest
--                  of the three won on the way
--
-- Prizes (approved): each first Gold pays 10,000 coins; Gold on all four gives Spindrift (a studded
-- ice rally car to keep, PI 114), 50,000 coins and the title Ice Racer.
--
-- The races run on Mango Key's code (server/IslandRaces, client/IslandRaces build both from a course
-- module like this one). Two kinds are new to it: one scored in points (race.points: what's kept as
-- milliseconds elsewhere is points here, more is better), and one of legs (race.legs).
--
-- Plain arithmetic, so the tests and preview tools can use it.

local function shared(name: string): any
	local env = (getfenv(1) :: any)
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end

local Snow = shared("Snowcrest")
local Track = shared("SnowTrack")
local Kit = shared("IslandKit")
local Town = shared("SnowTown")
local CarFeel = shared("CarFeel")
local RivalDriver = shared("RivalDriver")
local Ice = shared("Ice")
local Rally = shared("DesertRally")
local StuntScore = shared("StuntScore")

local Races = {}

type Piece = { [string]: any }

Races.KIND = "ice"
Races.WORD = "races"

-- Medals, best first (the same as Mango Key's).
Races.MEDALS = { "gold", "silver", "bronze" }
Races.MEDAL_NAME = { gold = "GOLD", silver = "SILVER", bronze = "BRONZE" }
Races.MEDAL_COLOR = { gold = "#ffd23f", silver = "#dfe6ee", bronze = "#e0915a" }
Races.RANK = { gold = 3, silver = 2, bronze = 1 }

-- The prizes (Kegan's approved plan).
Races.FIRST_GOLD = 10000
Races.ALL_GOLD = { car = "spindrift", carName = "Spindrift", coins = 50000, title = "Ice Racer", color = "#f4f8fb" }
Races.ALL_HEAD = "Gold on every ice race!"
Races.LOCK_WORDS = "SILVER ON ALL 3 RACES"

Races.COUNT = 3 -- seconds of countdown
Races.LOST = 45 -- seconds without the next checkpoint: the run is called off
Races.JUMP = 400 -- studs in one look: a warp, not driving
Races.REACH = 40 -- how close to the start arch the race can be started
Races.STEP = 200 -- the longest gap between checkpoints along a route
Races.BREAK = 4 -- seconds between two legs of the Championship

-- The Glacier Rally's ghosts: who sets each medal's pace (invented names).
Races.RIVALS = { gold = "Astrid Frost", silver = "Bjorn Icewell", bronze = "Snowy Pete" }
-- The oval's five drivers: { name, car's paint, seconds behind Gold's time (shares of the gap to
-- Bronze's), lane (studs across, + right), studs up or back on the grid }.
Races.DRIVERS = {
	{ "Astrid Frost", "#e8394d", 0.01, -5, 12 },
	{ "Lars Halvorsen", "#2f80ed", 0.2, 5, 12 },
	{ "Bjorn Icewell", "#ffb020", 0.42, -10, 0 },
	{ "Mila Storm", "#8e4bd8", 0.68, 10, 0 },
	{ "Snowy Pete", "#3fae5a", 1.0, -5, -16 },
}

export type Race = {
	id: string,
	name: string,
	color: string,
	times: { gold: number, silver: number, bronze: number }, -- seconds (points: thousands of them)
	radius: number,
	laps: number,
	points: boolean?, -- scored, not timed
	secs: number?, -- ... for this long
	legs: { string }?, -- run one after the other
	needs: string?, -- "silver": opened by Silver (or better) on every other race
}
-- Keep ids stable: medals and best times are saved under them. The times come from a driving bot
-- (Races.botTime: a PI 100 car flat out on this ice, braking for each bend); Gold is about 15% over
-- it, Silver 20% over Gold, Bronze 55% over Gold (Mango Key's spacing). The drift's from a bot too
-- (tests/iceraces): Gold is about three quarters of what it scores.
Races.LIST = {
	{ id = "oval", name = "Ice Oval", color = "#ff9628", times = { gold = 43, silver = 52, bronze = 67 }, radius = 26, laps = 3 },
	{ id = "drift", name = "Ice Drift", color = "#b06cff", times = { gold = 2.9, silver = 2, bronze = 1.2 }, radius = 26, laps = 1, points = true, secs = 60 },
	{ id = "rally", name = "Glacier Rally", color = "#ec4040", times = { gold = 25, silver = 30, bronze = 39 }, radius = 24, laps = 1 },
	{ id = "champ", name = "Snowcrest Championship", color = "#ffd23f", times = { gold = 68, silver = 82, bronze = 106 }, radius = 26, laps = 1, needs = "silver", legs = { "oval", "drift", "rally" } },
} :: { Race }

function Races.get(id: any): Race?
	for _, r in Races.LIST do
		if r.id == id then
			return r
		end
	end
	return nil
end

-- The medal for a result (seconds; thousands of points for the drift).
function Races.medal(race: Race, amount: number): string?
	for _, m in Races.MEDALS do
		local want = (race.times :: any)[m]
		if race.points and amount >= want or not race.points and amount <= want then
			return m
		end
	end
	return nil
end

function Races.medalKey(id: string): string
	return `iceRace.{id}`
end
function Races.bestKey(id: string): string
	return `iceBest.{id}`
end
Races.ALL_KEY = "iceRace.all"
Races.CAR_KEY = "iceRace.car"

function Races.clock(ms: number): string
	local secs = ms / 1000
	return string.format("%d:%05.2f", math.floor(secs / 60), secs % 60)
end

local function commas(n: number): string
	local s = tostring(math.floor(n + 0.5))
	return (string.gsub(string.gsub(string.reverse(s), "(%d%d%d)", "%1,"), ",$", "") :: any):reverse()
end

-- A result in words, as the cards and boards show it.
function Races.words(race: Race, ms: number): string
	return if race.points then commas(ms) else Races.clock(ms)
end
-- What a medal takes, in words.
function Races.goal(race: Race, medal: string): string
	if race.legs then
		return "ALL 3"
	end
	return (string.gsub(Races.words(race, (race.times :: any)[medal] * 1000), "%.00$", ""))
end

-- A player's IceMedals attribute (server/IslandRaces medals for this course).
function Races.decode(s: any): { [string]: { rank: number, best: number? } }
	local out = {}
	for _, r in Races.LIST do
		out[r.id] = { rank = 0 }
	end
	if type(s) ~= "string" then
		return out
	end
	for id, rank, best in string.gmatch(s, "(%w+)=(%d+):(%d+)") do
		if out[id] then
			local b = tonumber(best) or 0
			out[id] = { rank = tonumber(rank) or 0, best = if b > 0 then b else nil }
		end
	end
	return out
end

function Races.medalOf(rank: number): string?
	return if rank >= 3 then "gold" elseif rank == 2 then "silver" elseif rank == 1 then "bronze" else nil
end

-- The races still short of Silver while the Championship is shut (nil: it's open, or another race).
Races.locked = function(race: Race, medals: { [string]: any }): { string }?
	if race.needs ~= "silver" then
		return nil
	end
	local short = {}
	for _, r in Races.LIST do
		if not r.needs then
			local m = medals[r.id]
			local rank = if type(m) == "table" then m.rank or 0 elseif type(m) == "number" then m else 0
			if rank < Races.RANK.silver then
				table.insert(short, r.id)
			end
		end
	end
	return if #short > 0 then short else nil
end

-- ---- Where they run ---------------------------------------------------------------------------------

-- The oval on the lake, in the resort's frame (u, v): two straights along u and a half round at each
-- end, its middle line R from the middles of the rounds. Its start line is half way along the south
-- straight, in front of the grandstand (shared/SnowLake), and it runs toward +u.
Races.OVAL = { u = 1000, v = 9685, straight = 170, r = 135, half = 15 }
-- The two drift rings inside it: round a snow island, out to the cones.
Races.RINGS = { { u = 903, v = 9685 }, { u = 1097, v = 9685 } }
Races.RING = { inner = 13, outer = 60 }
-- The drift's start gate between the rings, and the Championship's by the lake road's end.
Races.DRIFT_GATE = { u = 1000, v = 9672 }
Races.CHAMP_GATE = { u = 676, v = 9868 }
-- Where else a race can be started from: the rally at its desk by the grandstand (shared/SnowLake),
-- which sends you and your car up to the start.
Races.DESKS = { rally = { u = 1098, v = 9524 } } :: { [string]: { u: number, v: number } }
function Races.desk(race: Race): (number?, number?, number?)
	local d = Races.DESKS[race.id]
	if not d then
		return nil, nil, nil
	end
	local x, z = Snow.toWorld(d.u, d.v)
	return x, Snow.sample(x, z).h, z
end

local R2 = math.sqrt(0.5)
local LAKE_Y = Snow.LAKE.y
local STEP = 8

-- A path point from the resort's frame: { x, y, z, dx, dz, s }.
local function point(u: number, v: number, y: number, tu: number, tv: number, s: number): { number }
	local x, z = Snow.toWorld(u, v)
	return { x, y, z, (tv + tu) * R2, (tu - tv) * R2, s }
end

local O = Races.OVAL
local LAP = 4 * O.straight + 2 * math.pi * O.r
Races.LAP = LAP
-- Where s studs round the oval is: u, v and its way.
function Races.ovalAt(s: number): (number, number, number, number)
	s %= LAP
	local h, r = O.straight, O.r
	if s < h then
		return O.u + s, O.v - r, 1, 0
	end
	s -= h
	local arc = math.pi * r
	if s < arc then
		local a = s / r
		return O.u + h + math.sin(a) * r, O.v - math.cos(a) * r, math.cos(a), math.sin(a)
	end
	s -= arc
	if s < 2 * h then
		return O.u + h - s, O.v + r, -1, 0
	end
	s -= 2 * h
	if s < arc then
		local a = s / r
		return O.u - h - math.sin(a) * r, O.v + math.cos(a) * r, -math.cos(a), -math.sin(a)
	end
	s -= arc
	return O.u - h + s, O.v - r, 1, 0
end

-- How far (u, v) is from the oval's middle line.
function Races.ovalOff(u: number, v: number): number
	local du = math.max(math.abs(u - O.u) - O.straight, 0)
	return math.abs(math.sqrt(du * du + (v - O.v) ^ 2) - O.r)
end

-- Which drift ring (u, v) is sliding ground of (1, 2), if any.
function Races.ringAt(u: number, v: number): number?
	for i, g in Races.RINGS do
		local d2 = (u - g.u) ^ 2 + (v - g.v) ^ 2
		if d2 > Races.RING.inner ^ 2 and d2 < (Races.RING.outer + 4) ^ 2 then
			return i
		end
	end
	return nil
end

-- What a car earns in dt seconds, `slip` radians off the way its nose points, at `speed`: the Stunt
-- Park's drift points, for sliding round a ring.
Races.SLIP = 0.2 -- radians: sliding, not just turning on ice
Races.SLOW = 24
function Races.driftPoints(dt: number, u: number, v: number, speed: number, slip: number): number
	if speed < Races.SLOW or math.abs(slip) < Races.SLIP or not Races.ringAt(u, v) then
		return 0
	end
	return StuntScore.driftPoints(dt, speed)
end

-- The most the server lets that be, from where and how fast it saw the car (it doesn't see the slide).
function Races.seenPoints(dt: number, x: number, z: number, speed: number): number
	local u, v = Snow.frame(x, z)
	if speed < Races.SLOW * 0.7 or not Races.ringAt(u, v) then
		return 0
	end
	return StuntScore.driftPoints(dt, speed) * 1.15
end

-- A race's middle line, every STEP studs from its start line to its finish. (The drift's: from its
-- gate up between the rings, only to face the car; the Championship's its first leg's gate.)
local paths: { [string]: { { number } } } = {}
function Races.path(race: Race): { { number } }
	local cached = paths[race.id]
	if cached then
		return cached
	end
	local p: { { number } } = {}
	if race.id == "oval" then
		local n = math.floor(LAP / STEP + 0.5)
		for i = 0, n * race.laps do
			local s = i * LAP / n
			local u, v, tu, tv = Races.ovalAt(s)
			table.insert(p, point(u, v, LAKE_Y, tu, tv, s))
		end
	elseif race.id == "rally" then
		for _, q in Track.points() do
			table.insert(p, point(q[1], q[2], q[3], q[5], q[6], q[4]))
		end
	else
		local g = if race.points then Races.DRIFT_GATE else Races.CHAMP_GATE
		local tu, tv = if race.points then 0 else 1, if race.points then 1 else 0
		for i = 0, 4 do
			table.insert(p, point(g.u + tu * i * STEP, g.v + tv * i * STEP, LAKE_Y, tu, tv, i * STEP))
		end
	end
	paths[race.id] = p
	return p
end

function Races.length(race: Race): number
	if race.legs then
		return 0
	end
	local p = Races.path(race)
	return p[#p][6]
end

function Races.half(race: Race): number
	return if race.id == "oval" then O.half else Track.HALF
end

-- The checkpoints, in order (the last the finish). (None for the drift, or for the legs' race.)
local cps: { [string]: { { number } } } = {}
function Races.checkpoints(race: Race): { { number } }
	local cached = cps[race.id]
	if cached then
		return cached
	end
	local c: { { number } } = {}
	if not race.points and not race.legs then
		local p = Races.path(race)
		-- (Evenly spaced, so every lap of the oval passes the same places.)
		local n = race.laps * math.ceil(p[#p][6] / race.laps / Races.STEP)
		for k = 1, n do
			table.insert(c, p[math.floor(1 + (#p - 1) * k / n + 0.5)])
		end
	end
	cps[race.id] = c
	return c
end

-- Where the car is put to start: 16 studs behind the start line, facing along.
function Races.startSpot(race: Race): (number, number, number, number, number)
	local p = Races.path(race)[1]
	local x, z = p[1] - p[4] * 16, p[3] - p[5] * 16
	return x, Snow.sample(x, z).h, z, p[4], p[5]
end

function Races.arch(race: Race): (number, number, number, number)
	local p = Races.path(race)[1]
	return p[1], p[2], p[3], math.atan2(p[4], p[5])
end

-- The best-time board beside the start line, its face toward the cars waiting on it: inside the oval;
-- on the rally's left, out of its first bend's way.
Races.BOARD = Rally.BOARD
function Races.board(race: Race): (number, number, number, number)
	local p = Races.path(race)[1]
	-- (To the right of the way it runs: (-dz, dx).)
	local side, off, on = -1, Races.half(race) + 13, 6
	if race.points then
		-- Past the gate, between the rings' far sides.
		side, off, on = 0, 0, 92
	elseif race.legs then
		side, off, on = -1, 26, 4
	end
	local x, z = p[1] - p[5] * side * off + p[4] * on, p[3] + p[4] * side * off + p[5] * on
	return x, Snow.sample(x, z).h + Races.BOARD.up, z, math.atan2(p[4], p[5])
end

-- ---- The bot, the ghosts and the drivers --------------------------------------------------------------

local BOT_PI = 100
-- How sharply a path bends at point i: radius (studs, huge when straight) and which way (1 right,
-- -1 left), over w points each side.
local function bendAt(p: { { number } }, i: number, w: number): (number, number)
	local lo, hi = math.max(1, i - w), math.min(#p, i + w)
	local a, b = p[lo], p[hi]
	local turn = math.atan2(a[4] * b[5] - a[5] * b[4], a[4] * b[4] + a[5] * b[5])
	return (hi - lo) * STEP / math.max(math.abs(turn), 1e-6), if turn > 0 then 1 else -1
end
Races.bendAt = bendAt

-- (order: what shared/RivalDriver needs to drive it: the course's bends and the bot's car on ice.)
local profiles: { [string]: { t: { number }, order: any } } = {}
local function profile(race: Race): { t: { number }, order: any }
	local cached = profiles[race.id]
	if cached then
		return cached
	end
	local p = Races.path(race)
	local grip = if race.id == "oval" then Ice.ICE else Ice.TRACK
	local tune = CarFeel.tune(BOT_PI)
	local top = tune.top * CarFeel.BOOST
	local accel = tune.accel * CarFeel.BOOST_ACCEL * Ice.pull(grip)
	local brake = CarFeel.BRAKE * Ice.brake(grip)
	local v = table.create(#p, 0)
	for i = 1, #p do
		local r = bendAt(p, i, 3)
		local lim = top
		while lim > 12 and lim / r > CarFeel.turnRate(lim) * Ice.turn(grip) do
			lim -= 1
		end
		v[i] = lim
	end
	local limit = table.clone(v)
	v[1] = 0
	for i = 2, #p do
		-- (The pull fades toward the top speed, as CarFeel's.)
		local room = math.max(1 - (v[i - 1] / top) ^ 2, 0.08)
		v[i] = math.min(v[i], math.sqrt(v[i - 1] ^ 2 + 2 * accel * room * STEP))
	end
	for i = #p - 1, 1, -1 do
		v[i] = math.min(v[i], math.sqrt(v[i + 1] ^ 2 + 2 * brake * STEP))
	end
	local t = { 0 }
	for i = 2, #p do
		t[i] = t[i - 1] + (p[i][6] - p[i - 1][6]) / math.max((v[i] + v[i - 1]) / 2, 1)
	end
	local along = table.create(#p, 0)
	for i = 1, #p do
		along[i] = p[i][6]
	end
	local pr = { t = t, order = { s = along, limit = limit, top = top, pull = accel, brake = brake } }
	profiles[race.id] = pr
	return pr
end

function Races.botTime(race: Race): number
	local t = profile(race).t
	return t[#t]
end

-- Who races you: { key (a medal, or a driver's number), name, color, secs (their finish), lane,
-- solid (a real car, not a ghost) }.
export type Rival = { key: any, name: string, color: string, secs: number, lane: number, solid: boolean? }
function Races.rivals(race: Race): { Rival }
	local out: { Rival } = {}
	if race.id == "oval" then
		local T = race.times
		for i, d in Races.DRIVERS do
			table.insert(out, { key = i, name = d[1] :: string, color = d[2] :: string, secs = T.gold + (T.bronze - T.gold) * (d[3] :: number), lane = d[4] :: number, solid = true })
		end
	elseif race.id == "rally" then
		for i, m in { "bronze", "silver", "gold" } do
			table.insert(out, { key = m, name = Races.RIVALS[m], color = Races.MEDAL_COLOR[m], secs = (race.times :: any)[m], lane = ({ 7, 0, -7 })[i] })
		end
	end
	return out
end

-- A rival's own run, over the line after exactly `finish` seconds, the way they drive.
local runs: { [string]: any } = {}
local function runOf(race: Race, key: any, name: string, finish: number): any
	local id = `{race.id}:{key}`
	local run = runs[id]
	if not run then
		local o = table.clone(profile(race).order)
		o.target, o.style, o.seed = finish, RivalDriver.styleOf(name), #name * 31 + #o.s
		run = RivalDriver.run(o)
		runs[id] = run
	end
	return run
end

-- Where a rival is, secs after GO: x, y, z (the track's bed), its way (dx, dz), whether it has
-- finished, and how far along it is (studs).
function Races.ghostAt(race: Race, key: any, secs: number): (number, number, number, number, number, boolean, number)
	local p = Races.path(race)
	local name = Races.RIVALS[key]
	local finish, grid = (race.times :: any)[key], 0
	if not finish then
		local d = Races.DRIVERS[key]
		name = d[1]
		finish = race.times.gold + (race.times.bronze - race.times.gold) * d[3]
		-- (Their place on the grid, lost over the first seconds, once they're rolling: any sooner and a
		-- car still waiting on the line slid backwards.)
		local u = math.clamp((secs - 1) / 7, 0, 1)
		grid = d[5] * (1 - u * u * (3 - 2 * u))
	end
	local _, _, _, lo, f = RivalDriver.at(runOf(race, key, name, finish), secs)
	local done = secs >= finish
	local a, b = p[lo], p[math.min(lo + 1, #p)]
	local dx, dz = a[4] + (b[4] - a[4]) * f, a[5] + (b[5] - a[5]) * f
	local l = math.sqrt(dx * dx + dz * dz)
	dx, dz = dx / l, dz / l
	return a[1] + (b[1] - a[1]) * f + dx * grid, a[2] + (b[2] - a[2]) * f, a[3] + (b[3] - a[3]) * f + dz * grid, dx, dz, done, a[6] + (b[6] - a[6]) * f + grid
end

-- ---- Pace notes ----------------------------------------------------------------------------------------

local notes: { { number } }? = nil
-- The rally's bends worth a warning: { s0, s1, way, grade (1 a hairpin to 4 a fast bend) }.
function Races.paceNotes(): { { number } }
	if notes then
		return notes
	end
	local out = {}
	local p = Races.path(assert(Races.get("rally")))
	local i = 2
	while i < #p do
		local r, way = bendAt(p, i, 4)
		if r >= 210 then
			i += 1
			continue
		end
		local j, best = i, r
		while j < #p do
			local rj, wj = bendAt(p, j, 4)
			if rj >= 210 or wj ~= way then
				break
			end
			best = math.min(best, rj)
			j += 1
		end
		if j - i >= 3 then
			table.insert(out, { p[i][6], p[j - 1][6], way, if best < 45 then 1 elseif best < 90 then 2 elseif best < 140 then 3 else 4 })
		end
		i = math.max(j, i + 1)
	end
	notes = out
	return out
end

-- What the co-driver calls down the rally (client/PaceNotes), in order. (Nothing on the lake.)
Races.CALLED = { rally = true } :: { [string]: boolean }
function Races.calls(race: Race): { any }
	local list: { any } = {}
	if race.id ~= "rally" then
		return list
	end
	local p = Races.path(race)
	local function add(s: number, way: number, grade: number, word: string)
		if s > 24 and s < p[#p][6] - 24 then
			local q = p[math.clamp(math.floor(s / STEP + 1.5), 1, #p)]
			table.insert(list, { s = s, x = q[1], y = q[2], z = q[3], way = way, grade = grade, word = word })
		end
	end
	for _, n in Races.paceNotes() do
		add(n[1], n[3], n[4], string.format(Rally.GRADE_WORD[n[4]], if n[3] > 0 then "RIGHT" else "LEFT"))
	end
	for _, s in Track.JUMPS do
		add(s, 0, 0, "JUMP")
	end
	table.sort(list, function(a, b)
		return a.s < b.s
	end)
	return list
end

-- ---- The arches, boards and chevrons, in their winter dress ---------------------------------------------

local SNOW, ICICLE = "#f4f7fa", "#cfeaf7"
local WINTER = { ["#5d646b"] = "#33566e", ["#3e4449"] = "#24404f", ["#8a4a2a"] = "#6b4428", ["#9c968c"] = "#aab4bb", ["#2a1a12"] = "#1f3b5a" }
local hash = Kit.hash

local function winter(pieces: { Piece }): { Piece }
	for _, p in pieces do
		p.c = WINTER[p.c] or p.c
	end
	return pieces
end

local function icicles(out: { Piece }, y: number, z: number, x0: number, x1: number, seed: number)
	local n = math.floor((x1 - x0) / 1.7)
	for k = 0, n do
		local h = 0.5 + 1.1 * hash(k + seed, 41)
		Kit.box(out, "Icicle", "Wedge", x0 + (x1 - x0) * k / n, y - h / 2, z, 0.3, h, 0.3, ICICLE, "Ice", { lod = "fine", rx = math.pi, t = 0.2 })
	end
end

local function snowArch(race: Race, span: number, feet: { number }, title: string?, finish: boolean, half: number): { Piece }
	local out = winter(Rally.pieces.arch(race, span, feet, title, finish, half))
	-- Snow lying along the truss and on the towers' feet, icicles under its back.
	Kit.box(out, "GantrySnow", "Block", 0, 19.85, 0, span + 3, 0.7, 2.7, SNOW, "Snow", { lod = "both" })
	for i, sd in { -1, 1 } do
		Kit.box(out, "GantryDrift", "Ball", sd * (span / 2 + 1.8), feet[i] + 0.3, 0.6, 7, 2.4, 7.5, SNOW, "Snow", { lod = "near" })
	end
	icicles(out, 15.8, 1.1, -span / 2 + 2, span / 2 - 2, 3)
	return out
end

local function snowBoard(race: Race): { Piece }
	local out = winter(Rally.pieces.board(race))
	local B = Races.BOARD
	local y = B.up + B.h / 2 + 4
	for _, p in out do
		-- (Its tin roof is planks here, under snow.)
		if p.n == "BoardRoof" then
			p.c, p.m = "#5a3a22", "WoodPlanks"
		elseif p.n == "RoofRib" then
			p.c, p.m = "#6b4428", "Wood"
		elseif p.text == "BEST TIMES" and race.points then
			p.text = "BEST SCORES"
		end
	end
	Town.boardBack(out, B.up, 0.4, B.w - 3, B.h, string.upper(race.name), race.color)
	Kit.box(out, "BoardSnow", "Block", 0, y + 0.45, 0.4, B.w + 2.2, 0.55, 4.2, SNOW, "Snow", { lod = "both", rx = -0.12 })
	icicles(out, y - 0.35, -1.7, -B.w / 2 - 0.6, B.w / 2 + 0.6, 9)
	return out
end

function Races.spots(): { { [string]: any } }
	local out = {}
	local function ground(x: number, z: number): number
		return Snow.sample(x, z).h
	end
	local function arch(race: Race, p: { number }, span: number, half: number, title: string?, finish: boolean)
		local x, z = p[1], p[3]
		local yaw = math.atan2(p[4], p[5])
		local feet = {}
		for i, sd in { -1, 1 } do
			feet[i] = ground(x + math.cos(yaw) * sd * span / 2, z - math.sin(yaw) * sd * span / 2) - p[2]
		end
		table.insert(out, { x = x, y = p[2] + 0.6, z = z, yaw = yaw, kind = "icearch", make = function()
			return snowArch(race, span, feet, title, finish, half)
		end })
	end
	for _, race in Races.LIST do
		local p = Races.path(race)
		local half = if race.points or race.legs then 13 else Races.half(race)
		arch(race, p[1], (half + 6) * 2, half, nil, false)
		if race.id == "rally" then
			arch(race, p[#p], (half + 6) * 2, half, "FINISH", true)
		end
		local bx, by, bz, yaw = Races.board(race)
		table.insert(out, { x = bx, y = by - Races.BOARD.up + 0.6, z = bz, yaw = yaw, kind = "iceboard", make = function()
			return snowBoard(race)
		end })
	end
	-- Chevrons down the outside of the rally's bends.
	local p = Races.path(assert(Races.get("rally")))
	for _, n in Races.paceNotes() do
		local s0, s1, way, grade = n[1], n[2], n[3], n[4]
		local count = ({ 5, 4, 3, 2 })[grade]
		for k = 0, count - 1 do
			local q = p[math.clamp(math.floor((s0 + (s1 - s0) * (k + 0.5) / count) / STEP + 1.5), 1, #p)]
			local off = Track.HALF + 6
			local x, z = q[1] + q[5] * way * off, q[3] - q[4] * way * off
			table.insert(out, { x = x, y = ground(x, z) + 0.6, z = z, yaw = math.atan2(q[4], q[5]), kind = "icechevron", make = function()
				local c = Rally.pieces.chevron(way, grade <= 2)
				local w = if grade <= 2 then 4.2 else 3.2
				Kit.box(c, "ChevronSnow", "Block", 0, 3.4 + (if grade <= 2 then 3.2 else 2.5) + 0.12, 0.05, w + 0.1, 0.3, 0.4, SNOW, "Snow", { lod = "near" })
				return c
			end })
		end
	end
	return Kit.dressSpots(out)
end

return Races
