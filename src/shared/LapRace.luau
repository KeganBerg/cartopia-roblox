--!strict
-- Lap races against AI drivers on the real tracks (Kegan's pick, 2026-12-22: "Build it"). The
-- Campaign, Quick Race and the rival in town race here instead of on a drag strip: the player in
-- their own car on the Hub Circuit (shared/HubCircuit) or the Cartopia Raceway (shared/Raceway),
-- starting at the back of a six-car grid, against five AI drivers, over one to three laps.
--
-- Pure, so the server (server/LapRaces judges the player's laps and the places) and the client
-- (client/LapRun draws the AI cars) work out exactly the same race from the same numbers:
--   - LapRace.track(id): a track's layout in the world (at, nearest, grid, checkpoints, bends);
--   - LapRace.plan(trackId, laps, car, seed): an AI driver's whole race, from its car's PI and its
--     pace: flat out on the straights, braking for each bend just in time (the racing licences'
--     ideal run, shared/Licences), then slowed by its pace (1.3 = 30% slower than perfect), a
--     little different each lap. No rubber-banding: nobody slows down or speeds up to keep it
--     close (Kegan turned that down, 2026-12-11);
--   - LapRace.distAt(plan, t) / LapRace.timeAt(plan, d): where it is t seconds after GO, and when
--     it gets to d studs from its grid slot.

local Shared = if (getfenv(1) :: any).game then (game :: any):GetService("ReplicatedStorage"):WaitForChild("Shared") else nil
local CarFeel = (if Shared then require(Shared:WaitForChild("CarFeel")) else (require :: any)("./CarFeel")) :: any
local HC = (if Shared then require(Shared:WaitForChild("HubCircuit")) else (require :: any)("./HubCircuit")) :: any
local R = (if Shared then require(Shared:WaitForChild("Raceway")) else (require :: any)("./Raceway")) :: any
local TrackKit = (if Shared then require(Shared:WaitForChild("TrackKit")) else (require :: any)("./TrackKit")) :: any

local LapRace = {}

LapRace.FIELD = 6 -- cars on the grid, the player's included
LapRace.ME = 6 -- the player's grid slot: the back of the field
LapRace.COUNT = 6 -- seconds from arriving on the grid to GO
LapRace.STEP = 4 -- studs between the AI's speed samples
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

-- How much slower than a perfect run the named rival drives (1 = perfect): easy in the first
-- chapters, sharper later, each chapter's rival a little quicker than the par of the racing
-- licence that opens it (shared/Licences: Rookie 2.4 for chapter 2 ... Champion 1.32 for chapter
-- 7), so a player who just passed it has a race on their hands. The others in the field are a
-- little slower again, spread out. (First guesses: tuned from real races.)
LapRace.RIVAL_PACE = { 2.2, 1.95, 1.75, 1.6, 1.5, 1.42, 1.32 }
LapRace.QUICK_PACE = 1.75
LapRace.TOWN_PACE = 1.65
LapRace.FIELD_SLOWER = { 0.04, 0.09, 0.15, 0.22 }
LapRace.LAP_JITTER = 0.015 -- each lap up to this much quicker or slower

function LapRace.rivalPace(mode: string, chapter: number?): number
	if mode == "campaign" then
		local i = math.clamp((chapter or 0) + 1, 1, #LapRace.RIVAL_PACE)
		return LapRace.RIVAL_PACE[i]
	elseif mode == "rival" then
		return LapRace.TOWN_PACE
	end
	return LapRace.QUICK_PACE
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

export type Plan = {
	slot: number,
	back: number, -- studs behind the line at the start
	dist: number, -- the whole race from its slot (back + laps x length)
	step: number,
	t: { number }, -- seconds after GO at each sample (every `step` studs from the slot)
	finish: number, -- seconds after GO it crosses the line the last time
}

-- A small, steady random number from a seed (so the server and every screen get the same).
local function jitter(seed: number, k: number): number
	local x = math.sin(seed * 12.9898 + k * 78.233) * 43758.5453
	return (x - math.floor(x)) * 2 - 1
end

-- car: { pi, pace, slot }. seed: the race's seed (each car mixes in its slot).
function LapRace.plan(trackId: string, laps: number, car: { pi: number, pace: number, slot: number }, seed: number): Plan
	local track = LapRace.track(trackId)
	local L = track.length
	local back = LapRace.back(track, car.slot)
	local dist = back + laps * L
	local tune = CarFeel.tune(car.pi)
	local top = tune.top * CarFeel.BOOST
	local pull = tune.accel * CarFeel.BOOST_ACCEL
	local n = math.max(1, math.ceil(dist / LapRace.STEP))
	local ds = dist / n
	local v = table.create(n + 1, 0)
	local cap = table.create(n + 1, 0)
	for i = 0, n do
		cap[i + 1] = math.min(top, cornerSpeed(track.bend(i * ds - back)))
	end
	v[1] = 0
	for i = 2, n + 1 do
		local u = v[i - 1]
		local room = 1 - (u / top) ^ 2
		local acc = pull * math.max(room, 0.08)
		v[i] = math.min(math.sqrt(u * u + 2 * acc * ds), cap[i])
	end
	for i = n, 1, -1 do
		v[i] = math.min(v[i], math.sqrt(v[i + 1] ^ 2 + 2 * CarFeel.BRAKE * ds))
	end
	local t = table.create(n + 1, 0)
	local now = 0
	t[1] = 0
	for i = 1, n do
		-- Which lap this stretch is on (0: the run up to the line from the grid).
		local d = i * ds - back
		local lap = if d <= 0 then 0 else math.floor(d / L) + 1
		local pace = car.pace * (1 + LapRace.LAP_JITTER * jitter(seed + car.slot * 101, lap))
		now += ds / math.max((v[i] + v[i + 1]) / 2, 1) * pace
		t[i + 1] = now
	end
	return { slot = car.slot, back = back, dist = dist, step = ds, t = t, finish = now }
end

-- How far it has gone from its slot t seconds after GO (0 before GO, the whole race after it's in).
function LapRace.distAt(plan: Plan, t: number): number
	local ts = plan.t
	if t <= 0 then
		return 0
	end
	if t >= plan.finish then
		return plan.dist
	end
	local lo, hi = 1, #ts
	while hi - lo > 1 do
		local mid = (lo + hi) // 2
		if ts[mid] <= t then
			lo = mid
		else
			hi = mid
		end
	end
	local f = (t - ts[lo]) / math.max(ts[hi] - ts[lo], 1e-6)
	return ((lo - 1) + f) * plan.step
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
	local f = k - i
	local ts = plan.t
	return ts[i + 1] + (ts[i + 2] - ts[i + 1]) * f
end

-- Its speed t seconds after GO (studs a second), for its wheels and sound.
function LapRace.speedAt(plan: Plan, t: number): number
	if t <= 0 or t >= plan.finish then
		return 0
	end
	local a = LapRace.distAt(plan, t - 0.05)
	local b = LapRace.distAt(plan, t + 0.05)
	return (b - a) / 0.1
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
