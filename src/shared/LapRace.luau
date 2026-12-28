--!strict
-- Lap races against AI drivers on the real tracks (Kegan's pick, 2026-12-22: "Build it"). The
-- Campaign, Quick Race and the rival in town race here instead of on a drag strip: the player in
-- their own car on the Hub Circuit (shared/HubCircuit) or the Cartopia Raceway (shared/Raceway),
-- starting at the back of a six-car grid, against five AI drivers, over one to three laps.
--
-- Pure, so the server (server/LapRaces judges the player's laps and the places) and the client
-- (client/LapRun draws the AI cars) work out exactly the same race from the same numbers:
--   - LapRace.track(id): a track's layout in the world (at, nearest, grid, checkpoints, bends);
--   - LapRace.line(track): the racing line: wide into a bend, in to its apex, wide out again;
--   - LapRace.plan(trackId, laps, car, seed): an AI driver's whole race along that line, from its
--     car's PI and its pace (1.3 = takes 30% longer than a perfect run).
--     How they lose that time is the way they drive (shared/RivalDriver): early on the brakes,
--     slow through the bends, off the throttle on the straights, a bend got wrong. No
--     rubber-banding: nobody slows down or speeds up to keep it close (Kegan turned that down,
--     2026-12-11);
--   - LapRace.distAt(plan, t) / LapRace.timeAt(plan, d): where it is t seconds after GO, and when
--     it gets to d studs from its grid slot.

local Shared = if (getfenv(1) :: any).game then (game :: any):GetService("ReplicatedStorage"):WaitForChild("Shared") else nil
local CarFeel = (if Shared then require(Shared:WaitForChild("CarFeel")) else (require :: any)("./CarFeel")) :: any
local HC = (if Shared then require(Shared:WaitForChild("HubCircuit")) else (require :: any)("./HubCircuit")) :: any
local R = (if Shared then require(Shared:WaitForChild("Raceway")) else (require :: any)("./Raceway")) :: any
local TrackKit = (if Shared then require(Shared:WaitForChild("TrackKit")) else (require :: any)("./TrackKit")) :: any
local RivalDriver = (if Shared then require(Shared:WaitForChild("RivalDriver")) else (require :: any)("./RivalDriver")) :: any

local LapRace = {}

LapRace.FIELD = 6 -- cars on the grid, the player's included
LapRace.ME = 6 -- the player's grid slot: the back of the field
LapRace.COUNT = 6 -- seconds from arriving on the grid to GO
LapRace.STEP = 8 -- studs between the AI's speed samples
LapRace.LIMIT = 4 -- a race is called off this many times the slowest AI's time after GO

-- Laps by race: a Quick Race is one lap, a campaign race two, a chapter's boss race three.
function LapRace.lapsFor(mode: string, race: number?, races: number?): number
	if mode == "quick" or mode == "next" then
		return 1
	end
	if mode == "campaign" and race ~= nil and races ~= nil and race >= races - 1 then
		return 3
	end
	return 2
end

-- How much longer than a perfect run the named rival takes (1 = perfect). Measured with drivers put
-- through the car's real handling (tools/check/rivalpace.luau, 2026-12-28): someone who never finds
-- the boost takes about 1.5, someone who boosts and brakes roughly right 1.04 in a slow car and up to 1.15 in
-- a quick one, a tidy driver on the racing line 1.02. So the first race is won by anyone who gets
-- round, the first chapter by a careful newcomer, the next few need the boost, and the last ones
-- need clean laps. (The first guesses never pressed anybody: even the last chapter's boss was
-- slower than a driver who never boosts.)
LapRace.FIRST_PACE = 1.7 -- a new player's very first race
LapRace.EASY_PACE = 1.55 -- the campaign's first race
LapRace.HARD_PACE = 1.08 -- its last
LapRace.QUICK_PACES = { 1.36, 1.26, 1.16 } -- a Quick Race's three rivals, easy to hard
LapRace.CHALLENGER_PACE = { from = 1.24, step = 0.03 } -- the challengers after a win, each a bit quicker
LapRace.TOWN_PACES = { 1.32, 1.22, 1.13 } -- the rival in town, by visit
LapRace.TRACK_PACE = 1.28 -- a player's own track
-- However quick the rival's car, a race asks no more of the player's than this much over perfect.
LapRace.FAIR = 1.07
LapRace.FIELD_SLOWER = { 0.03, 0.07, 0.12, 0.18 }
LapRace.LAP_JITTER = 0.01 -- a race up to this much quicker or slower

-- mode, and which race of it: { chapter, race, races } (0-based, the campaign), first (a new
-- player's first race), id (a Quick Race's rival, "ai-0" to "ai-2", or challenger, "chal-0" on),
-- visit (0-based, the rival in town).
function LapRace.rivalPace(mode: string, of: any?): number
	local o = of or {}
	if mode == "campaign" then
		if o.first then
			return LapRace.FIRST_PACE
		end
		local races = o.races or 5
		local far = math.clamp(((o.chapter or 0) + (o.race or 0) / math.max(races - 1, 1)) / 7, 0, 1)
		return LapRace.EASY_PACE + (LapRace.HARD_PACE - LapRace.EASY_PACE) * far ^ 0.8
	elseif mode == "rival" then
		return LapRace.TOWN_PACES[math.clamp((o.visit or 0) + 1, 1, #LapRace.TOWN_PACES)]
	elseif mode == "track" then
		return LapRace.TRACK_PACE
	end
	local id = tostring(o.id or "")
	local n = tonumber(string.match(id, "^chal%-(%d+)$"))
	if n then
		return math.max(LapRace.CHALLENGER_PACE.from - LapRace.CHALLENGER_PACE.step * n, LapRace.HARD_PACE)
	end
	return LapRace.QUICK_PACES[math.clamp((tonumber(string.match(id, "^ai%-(%d+)$")) or 1) + 1, 1, #LapRace.QUICK_PACES)]
end

-- The other drivers in the field (invented names).
LapRace.DRIVERS = { "Dina Drift", "Rusty Rob", "Lola Loop", "Turbo Tess", "Benny Brakes", "Penny Piston", "Max Muffler", "Gus Gearbox", "Sally Slipstream", "Hank Hairpin", "Zoe Zoom", "Carl Clutch" }

-- ── Tracks ──────────────────────────────────────────────────────────────────────────────────

export type Spot = { x: number, z: number, dx: number, dz: number }
export type Track = {
	id: string,
	name: string,
	length: number,
	y: number, -- the asphalt's top in the world
	half: number, -- half the asphalt's width
	radius: number, -- how close to a checkpoint's middle counts as passing it
	reach: number?, -- studs either side a checkpoint's line runs (shared/LapCount.REACH)
	grid: { Spot },
	at: (s: number) -> (number, number, number, number), -- world x, z, dx, dz s studs on from the line
	bend: (s: number) -> number, -- the bend's radius there (huge on a straight)
	-- How far, s, side (world x, z; y: which level, where a player's track crosses over itself).
	nearest: (x: number, z: number, y: number?) -> (number, number?, number),
	checkpoints: (laps: number) -> { any }, -- in the world; the last is the line
	minLap: number, -- the quickest real lap (s)
	-- A player's own track (shared/TrackKit, raced on a Track Lab stage): where a car `lane`
	-- studs off the middle is s studs on, riding its ramps, jumps and loops (feet, facing, up).
	custom: boolean?,
	room: ((s: number) -> number)?, -- how far off the middle a car may drive there (nil: up to the edge)
	pose: ((s: number, lane: number) -> (Vector3, Vector3, Vector3))?,
}

local tracks: { [string]: Track } = {}

-- Players' own tracks (Track Lab, server/TrackLab): raced as "u:<code>" on one of the stages,
-- registered on the server and on the racer's screen before the race from what the race spec
-- carries: { p = the pieces (TrackKit.encode), stage, name }.
LapRace.CUSTOM = "u:"
local customs: { [string]: any } = {}
function LapRace.custom(id: string, data: any)
	local old = customs[id]
	if old and old.p == data.p and old.stage == data.stage then
		return
	end
	customs[id] = { p = data.p, stage = data.stage, name = data.name }
	tracks[id] = nil
end

function LapRace.isCustom(id: string): boolean
	return string.sub(id, 1, #LapRace.CUSTOM) == LapRace.CUSTOM
end

local function customTrack(id: string): Track
	local data = customs[id]
	assert(data, `no track {id}`)
	local pieces = TrackKit.decode(data.p)
	assert(pieces, `bad track {id}`)
	local walk = TrackKit.walk(pieces)
	local line = TrackKit.line(pieces, walk)
	local ox, oy, oz = TrackKit.stage(data.stage)
	local grid = {}
	-- (The back slot is the player's, LapRace.ME: the grid's slots in race order.)
	for _, g in TrackKit.grid(line) do
		table.insert(grid, { x = ox + g.x, z = oz + g.z, dx = g.dx, dz = g.dz })
	end
	local V3 = (Vector3 :: any)
	return {
		id = id,
		name = data.name or "Player track",
		length = line.length,
		y = oy + 0.5,
		half = TrackKit.HALF,
		radius = TrackKit.RADIUS,
		reach = TrackKit.RADIUS + 6, -- (its stretches can run side by side)
		grid = grid,
		at = function(s: number): (number, number, number, number)
			local x, _, z, dx, dz = TrackKit.at(line, s)
			return ox + x, oz + z, dx, dz
		end,
		bend = function(s: number): number
			local _, _, _, _, _, r = TrackKit.at(line, s)
			return r
		end,
		nearest = function(x: number, z: number, y: number?): (number, number?, number)
			local d, at, side = TrackKit.nearest(line, x - ox, if y then y - oy else nil, z - oz)
			if y and not at then
				-- (Up in the air off a jump or round a loop: whichever road's below.)
				return TrackKit.nearest(line, x - ox, nil, z - oz)
			end
			return d, at, side
		end,
		checkpoints = function(laps: number): { any }
			local out = {}
			for _, c in TrackKit.checkpoints(line, laps) do
				table.insert(out, { x = ox + c.x, y = oy + c.y, z = oz + c.z, dx = c.dx, dz = c.dz })
			end
			return out
		end,
		minLap = line.length / R.FASTEST, -- (flat out the whole way: TrackKit.minLap is under a quick car's real lap)
		custom = true,
		-- (Straight up the middle of a jump, a loop or a ramp, and lined up for it in good time.)
		room = function(s: number): number
			for _, ahead in { 0, 20, 40, 60, -20 } do
				local _, _, _, _, _, _, kind = TrackKit.at(line, s + ahead)
				if kind == "jump" or kind == "loop" then
					return 3
				end
			end
			return TrackKit.HALF - LapRace.KEEP_IN
		end,
		pose = function(s: number, lane: number): (Vector3, Vector3, Vector3)
			local feet, fwd, up = TrackKit.pose(line, s, lane)
			return V3.new(ox + feet[1], oy + 0.5 + feet[2], oz + feet[3]), V3.new(fwd[1], fwd[2], fwd[3]), V3.new(up[1], up[2], up[3])
		end,
	}
end

function LapRace.track(id: string): Track
	local t = tracks[id]
	if t then
		return t
	end
	if LapRace.isCustom(id) then
		t = customTrack(id)
	elseif id == "raceway" then
		t = {
			id = "raceway",
			name = R.NAME,
			length = R.LENGTH,
			y = R.FLOOR_Y + (R.TOP - R.GROUND),
			half = R.HALF,
			radius = R.RADIUS,
			grid = R.WORLD_GRID,
			at = function(s: number): (number, number, number, number)
				local x, z, dx, dz = R.at(s)
				local wx, wz = R.toWorld(x, z)
				local fx, fz = R.turnToWorld(dx, dz)
				return wx, wz, fx, fz
			end,
			bend = R.radiusAt,
			nearest = function(x: number, z: number): (number, number?, number)
				local lx, lz = R.toLocal(x, z)
				return R.nearest(lx, lz)
			end,
			checkpoints = R.checkpointsWorld,
			minLap = R.minLap(),
		}
	else
		t = {
			id = "hub",
			name = HC.NAME,
			length = HC.LENGTH,
			y = HC.TOP,
			half = HC.HALF,
			radius = HC.RADIUS,
			grid = HC.GRID,
			at = HC.at,
			bend = HC.radiusAt,
			nearest = function(x: number, z: number): (number, number?, number)
				return HC.nearest(x, z)
			end,
			checkpoints = HC.checkpoints,
			minLap = HC.LENGTH / HC.FASTEST,
		}
	end
	tracks[id] = t :: Track
	return t :: Track
end

-- How far behind the line a grid slot is (studs along the lap).
function LapRace.back(track: Track, slot: number): number
	local g = track.grid[slot]
	local _, s = track.nearest(g.x, g.z)
	local L = track.length
	return (L - (s or 0)) % L
end

-- Which side of the middle a grid slot is (studs, + right of the way cars go).
function LapRace.side(track: Track, slot: number): number
	local g = track.grid[slot]
	local x, z, dx, dz = track.at(-LapRace.back(track, slot))
	return (g.x - x) * -dz + (g.z - z) * dx
end

-- ── The AI drivers' races ───────────────────────────────────────────────────────────────────

-- The fastest a car may take a bend of radius r (studs a second): where its turn rate at full
-- lock just keeps up (shared/Licences' ideal run).
local function cornerSpeed(r: number): number
	if r == math.huge then
		return math.huge
	end
	local v = 200
	for _ = 1, 40 do
		v = r * CarFeel.turnRate(v)
	end
	return v
end

LapRace.KEEP_IN = 6 -- studs a car's middle keeps from the asphalt's edge

export type Line = {
	n: number, -- points round the lap, evenly along its middle
	lane: { number }, -- studs right of the middle at each
	limit: { number }, -- the fastest a car can take the line there
	long: { number }, -- studs of line for each stud of the middle, from this point to the next
}
local lines: { [string]: { track: Track, line: Line } } = {}

-- The racing line: of all the ways round inside the edges, (nearly) the one that bends least.
-- Worked out from coarse to fine: each point in turn put where the line through the two either side
-- bends least.
function LapRace.line(track: Track): Line
	local known = lines[track.id]
	if known and known.track == track then
		return known.line
	end
	local L = track.length
	local n = 1
	while L / n > 9 do
		n *= 2
	end
	local cx, cz, nx, nz, room = table.create(n, 0), table.create(n, 0), table.create(n, 0), table.create(n, 0), table.create(n, 0)
	for i = 1, n do
		local s = (i - 1) * L / n
		local x, z, dx, dz = track.at(s)
		cx[i], cz[i], nx[i], nz[i] = x, z, -dz, dx
		room[i] = if track.room then track.room(s) else track.half - LapRace.KEEP_IN
	end
	local lane = table.create(n, 0)
	local gap = 1
	while L / n * gap < 60 do
		gap *= 2
	end
	while true do
		-- (Point k, counted round the lap in steps of gap.)
		local function px(i: number): number
			local k = (i - 1) % n + 1
			return cx[k] + nx[k] * lane[k]
		end
		local function pz(i: number): number
			local k = (i - 1) % n + 1
			return cz[k] + nz[k] * lane[k]
		end
		for _ = 1, 30 do
			for i = 1, n, gap do
				local x = (4 * (px(i - gap) + px(i + gap)) - px(i - 2 * gap) - px(i + 2 * gap)) / 6
				local z = (4 * (pz(i - gap) + pz(i + gap)) - pz(i - 2 * gap) - pz(i + 2 * gap)) / 6
				lane[i] = math.clamp((x - cx[i]) * nx[i] + (z - cz[i]) * nz[i], -room[i], room[i])
			end
		end
		if gap == 1 then
			break
		end
		-- Twice as fine: the new points start half way between the old ones.
		for i = 1, n, gap do
			local mid = i + gap // 2
			lane[mid] = math.clamp((lane[i] + lane[(i + gap - 1) % n + 1]) / 2, -room[mid], room[mid])
		end
		gap //= 2
	end
	local limit, long = table.create(n, 0), table.create(n, 0)
	local step = L / n
	for i = 1, n do
		local function at(k: number): (number, number)
			local j = (k - 1) % n + 1
			return cx[j] + nx[j] * lane[j], cz[j] + nz[j] * lane[j]
		end
		-- The bend's radius, from the points either side.
		local ax, az = at(i - 2)
		local bx, bz = at(i)
		local dx, dz = at(i + 2)
		local ab, bc, ca = math.sqrt((bx - ax) ^ 2 + (bz - az) ^ 2), math.sqrt((dx - bx) ^ 2 + (dz - bz) ^ 2), math.sqrt((dx - ax) ^ 2 + (dz - az) ^ 2)
		local cross = math.abs((bx - ax) * (dz - az) - (bz - az) * (dx - ax))
		-- (Never tighter than the track says a loop or a ramp's run-in is; a jump or loop is driven straight.)
		local r = if room[i] <= 3 then track.bend((i - 1) * step) elseif cross < 1e-6 then math.huge else ab * bc * ca / (2 * cross)
		limit[i] = cornerSpeed(if r > 2000 then math.huge else r)
		local qx, qz = at(i + 1)
		long[i] = if track.custom then 1 else math.sqrt((qx - bx) ^ 2 + (qz - bz) ^ 2) / step
	end
	local line = { n = n, lane = lane, limit = limit, long = long }
	lines[track.id] = { track = track, line = line }
	return line
end

-- How far right of the middle the racing line is, s studs on from the line.
function LapRace.laneAt(track: Track, s: number): number
	local line = LapRace.line(track)
	local u = (s % track.length) / track.length * line.n
	local i = math.floor(u)
	local a, b = line.lane[i % line.n + 1], line.lane[(i + 1) % line.n + 1]
	return a + (b - a) * (u - i)
end

export type Plan = {
	slot: number,
	back: number, -- studs behind the line at the start
	dist: number, -- the whole race from its slot (back + laps x length)
	step: number,
	run: any, -- shared/RivalDriver: speeds and times along the driver's line
	t: { number }, -- seconds after GO at each sample (every `step` studs from the slot)
	style: any, -- how they drive (shared/RivalDriver.STYLES)
	finish: number, -- seconds after GO it crosses the line the last time
}

-- A small, steady random number from a seed (so the server and every screen get the same).
local function jitter(seed: number, k: number): number
	local x = math.sin(seed * 12.9898 + k * 78.233) * 43758.5453
	return (x - math.floor(x)) * 2 - 1
end

-- What a car of this PI can do, boosting (shared/CarFeel).
local function carOf(pi: number): (number, number)
	local tune = CarFeel.tune(pi)
	return tune.top * CarFeel.BOOST, tune.accel * CarFeel.BOOST_ACCEL
end

-- The driver's line from `back` studs behind the line, sampled every ds studs of track, n + 1 points:
-- the studs driven at each, and the fastest its bends can be taken there.
local function sample(track: Track, back: number, ds: number, n: number): ({ number }, { number })
	local line, L = LapRace.line(track), track.length
	local s, limit = table.create(n + 1, 0), table.create(n + 1, 0)
	local before = 1
	for i = 0, n do
		local k = math.floor(((i * ds - back) % L) / L * line.n) % line.n + 1
		limit[i + 1] = line.limit[k]
		if i > 0 then
			s[i + 1] = s[i] + ds * line.long[before]
		end
		before = k
	end
	return s, limit
end

-- A perfect run round the racing line in a car of this PI (seconds after GO), from `back` studs
-- behind the line: what paces are measured against.
local ideals: { [string]: number } = {}
function LapRace.ideal(track: Track, laps: number, back: number, pi: number): number
	local key = `{track.id}:{laps}:{math.floor(back + 0.5)}:{pi}`
	local known = ideals[key]
	if known and not track.custom then
		return known
	end
	local top, pull = carOf(pi)
	local dist = back + laps * track.length
	local n = math.max(1, math.ceil(dist / LapRace.STEP))
	local s, limit = sample(track, back, dist / n, n)
	local time = RivalDriver.run({ s = s, limit = limit, top = top, pull = pull, brake = CarFeel.BRAKE, perfect = true }).finish
	if not track.custom then
		ideals[key] = time
	end
	return time
end

-- car: { pi, pace, slot, name }. seed: the race's seed (each car mixes in its slot).
function LapRace.plan(trackId: string, laps: number, car: { pi: number, pace: number, slot: number, name: string? }, seed: number): Plan
	local track = LapRace.track(trackId)
	local back = LapRace.back(track, car.slot)
	local dist = back + laps * track.length
	local top, pull = carOf(car.pi)
	local style = RivalDriver.styleOf(car.name)
	local n = math.max(1, math.ceil(dist / LapRace.STEP))
	local ds = dist / n
	local s, limit = sample(track, back, ds, n)
	local pace = car.pace * (1 + LapRace.LAP_JITTER * jitter(seed, car.slot))
	local run = RivalDriver.run({
		s = s,
		limit = limit,
		top = top,
		pull = pull,
		brake = CarFeel.BRAKE,
		target = LapRace.ideal(track, laps, back, car.pi) * pace,
		style = style,
		seed = seed + car.slot * 101,
	})
	return { slot = car.slot, back = back, dist = dist, step = ds, run = run, t = run.t, style = style, finish = run.finish }
end

-- How far it has gone from its slot t seconds after GO (0 before GO, the whole race after it's in),
-- its speed, and how hard it's pulling (braking negative).
function LapRace.stateAt(plan: Plan, t: number): (number, number, number)
	local _, v, a, i, f = RivalDriver.at(plan.run, t)
	return (i - 1 + f) * plan.step, v, a
end
function LapRace.distAt(plan: Plan, t: number): number
	return (LapRace.stateAt(plan, t))
end

-- When it gets d studs from its slot (seconds after GO).
function LapRace.timeAt(plan: Plan, d: number): number
	if d <= 0 then
		return 0
	end
	if d >= plan.dist then
		return plan.finish
	end
	local k = d / plan.step
	local i = math.floor(k)
	local s = plan.run.s
	return RivalDriver.when(plan.run, s[i + 1] + (s[i + 2] - s[i + 1]) * (k - i))
end

-- Its speed t seconds after GO (studs a second), for its wheels and sound.
function LapRace.speedAt(plan: Plan, t: number): number
	if t <= 0 or t >= plan.finish then
		return 0
	end
	local _, v = LapRace.stateAt(plan, t)
	return v
end

-- Over the line and done: lifting off and rolling on at an easy speed. Where it is, its speed, its pull.
LapRace.LIFT = 16 -- studs a second it slows each second
function LapRace.after(plan: Plan, t: number): (number, number, number)
	local v0 = plan.run.v[#plan.run.v]
	local v1 = v0 * 0.5
	local u = t - plan.finish
	local slowing = (v0 - v1) / LapRace.LIFT
	if u < slowing then
		return plan.dist + v0 * u - LapRace.LIFT * u * u / 2, v0 - LapRace.LIFT * u, -LapRace.LIFT
	end
	return plan.dist + (v0 + v1) / 2 * slowing + v1 * (u - slowing), v1, 0
end

-- How wide a slip has carried it at d studs from its slot: 0 to 1 toward the outside of the bend it
-- got wrong and back, + right.
function LapRace.slipAt(plan: Plan, track: Track, d: number): number
	local k = d / plan.step + 1
	for _, slip in plan.run.slips do
		-- (From the middle of the bend till a while after it.)
		local from, to = (slip.from + slip.to) / 2, slip.to + 100 / plan.step
		if k > from and k < to then
			-- (The racing line comes out of a bend on its outside.)
			local out = LapRace.laneAt(track, slip.to * plan.step - plan.back)
			return math.sin((k - from) / (to - from) * math.pi) ^ 2 * (if out >= 0 then 1 else -1)
		end
	end
	return 0
end

-- ── The cars on the road ────────────────────────────────────────────────────────────────────

-- An AI car on the track: prog, studs on from the line (negative: still on the grid); lane, studs
-- right of the middle; way, how far it's turned across the track (studs across a stud on).
export type Racer = {
	plan: Plan,
	prog: number,
	speed: number,
	pull: number,
	lane: number,
	way: number,
	line: number,
	drift: number,
	side: number,
	hold: number,
	hl: number,
	hw: number,
	half: number,
}

-- The driver's own line: the racing line as they take it.
local function driverLine(track: Track, plan: Plan, s: number): number
	return LapRace.laneAt(track, s) * plan.style.line + plan.style.side
end

-- The car for a plan, on its grid slot. hl, hw: half its length and width.
function LapRace.racer(track: Track, plan: Plan, hl: number, hw: number): Racer
	local lane = LapRace.side(track, plan.slot)
	local line = driverLine(track, plan, -plan.back)
	return { plan = plan, prog = -plan.back, speed = 0, pull = 0, lane = lane, way = 0, line = line, drift = 0, side = 0, hold = 0, hl = hl, hw = hw, half = track.half - 4 }
end

-- Moves every AI car to t seconds after GO: along by its plan, across by its line and whoever's
-- in the way. me: the player's car { prog, lane, speed, hl, hw }, or nil.
function LapRace.move(track: Track, racers: { Racer }, me: any?, t: number, dt: number)
	if t <= 0 then
		return
	end
	local edge = track.half - 4
	local was = table.create(#racers, 0)
	for i, a in racers do
		local plan = a.plan
		was[i] = a.lane
		local d
		if t <= plan.finish then
			d, a.speed, a.pull = LapRace.stateAt(plan, t)
			-- (Closed up again by the line, so they cross it when their times say.)
			a.hold = math.min(a.hold, (plan.dist - d) / 10)
		else
			d, a.speed, a.pull = LapRace.after(plan, t)
			a.hold = 0
		end
		a.prog = d - plan.back
		local on = a.prog - a.hold
		local line = driverLine(track, plan, on)
		if t > plan.finish then
			-- Done: over to the side, out of the way of those still racing.
			line = if a.lane >= 0 then edge else -edge
		else
			local slip = LapRace.slipAt(plan, track, d)
			line += (edge * (if slip > 0 then 1 else -1) - line) * math.abs(slip) * 0.8
		end
		local sweep = a.speed * 0.5
		a.drift = if dt > 0 then math.clamp((line - a.line) / dt, -sweep, sweep) else 0
		a.line = line
		-- (A jump or a loop is driven down its middle.)
		local half = if track.room and track.room(on) < 8 then 8 else edge
		a.half += math.clamp(half - a.half, -14 * dt, 14 * dt)
	end
	RivalDriver.space(racers, me, dt)
	for i, a in racers do
		local way = if a.speed > 5 and dt > 0 then math.clamp((a.lane - was[i]) / dt / a.speed, -0.45, 0.45) else 0
		a.way += (way - a.way) * (1 - math.exp(-6 * dt))
	end
end

-- Every AI driver's plan, by slot.
function LapRace.plans(spec: any): { Plan }
	local out = {}
	for _, car in spec.field do
		table.insert(out, LapRace.plan(spec.track, spec.laps, car, spec.seed))
	end
	return out
end

-- The player's distance from their slot, from where they are (world x, z) and how many
-- checkpoints they've passed (per: checkpoints a lap). nil off the track.
function LapRace.myDist(track: Track, back: number, per: number, passed: number, x: number, z: number): number?
	local _, s = track.nearest(x, z)
	if not s then
		return nil
	end
	local L = track.length
	local lap = passed // per
	if passed == 0 and s > L * 0.5 then
		-- Still behind the line, on the grid.
		s -= L
	elseif passed % per == 0 and passed > 0 and s > L * 0.5 then
		-- Just over a checkpoint at the line, before the lap's s wraps.
		s -= L
	end
	return back + lap * L + s
end

-- ── Picking the track ───────────────────────────────────────────────────────────────────────

-- Campaign chapters take turns between the two tracks; Quick Races and the rival in town race on
-- either (their seed picks). gpOn: a Grand Prix is on the tracks right now (shared/HubEvents);
-- the solo races still run (other players show as ghosts to the racer), the grid's slots are the
-- same.
function LapRace.trackFor(mode: string, chapter: number?, seed: number): string
	if mode == "campaign" then
		return if (chapter or 0) % 2 == 0 then "hub" else "raceway"
	end
	return if seed % 2 == 0 then "hub" else "raceway"
end

-- A time as "1:02.35" (or "42.10" under a minute).
function LapRace.clock(seconds: number): string
	local ms = math.max(0, math.floor(seconds * 1000 + 0.5))
	local cs = math.floor(ms / 10) % 100
	local s = math.floor(ms / 1000) % 60
	local m = math.floor(ms / 60000)
	if m > 0 then
		return string.format("%d:%02d.%02d", m, s, cs)
	end
	return string.format("%d.%02d", s, cs)
end

-- "1st", "2nd", "3rd", "4th"...
function LapRace.ordinal(n: number): string
	local last = n % 10
	local suffix = if n % 100 >= 11 and n % 100 <= 13 then "th" elseif last == 1 then "st" elseif last == 2 then "nd" elseif last == 3 then "rd" else "th"
	return `{n}{suffix}`
end

return LapRace
