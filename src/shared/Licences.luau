--!strict
-- Racing licences (Roblox only; Kegan's pick, 2026-12-15): six short driving tests at the
-- Cartopia Raceway, one for each campaign chapter after the first. A chapter opens only once its
-- licence is passed (on top of the web's stars and boss), so reaching the end of the campaign
-- takes driving skill as well as a fast car. Tests are timed and judged by the server from the
-- car's position, speed and slide (server/Licences); no prize but the chapter itself.
--
-- Every par time is worked out for the car being driven: an ideal run of that car's top speed
-- and pull (shared/CarFeel, boost held) round the lap's corners, times the licence's pace. So a
-- faster car doesn't make a test easier, and a starter car can pass every one.
--
-- The tests run along the lap measured from the start line (s, studs; shared/Raceway).
-- Shared: the server judges with it, the client draws the card, markings and live readouts.

local Shared = script and script.Parent
local R = (if (getfenv(1) :: any).game then require((Shared :: any):WaitForChild("Raceway")) else (require :: any)("./Raceway")) :: any
local CarFeel = (if (getfenv(1) :: any).game then require((Shared :: any):WaitForChild("CarFeel")) else (require :: any)("./CarFeel")) :: any

local Licences = {}

-- How far off the lap's middle a car may go and still be on the track: the asphalt, its white
-- line and the kerbs (the gravel and grass past them are off).
Licences.ON_TRACK = R.EDGE + R.KERB + 1
-- Slower than this (studs a second) counts as stopped.
Licences.STOPPED = 2
-- A slide at least this wide (degrees, nose against the way the car is going) counts as drifting,
-- going at least DRIFT_SPEED.
Licences.SLIP = 12
Licences.DRIFT_SPEED = 25
-- Seconds after GO with no start crossed: the test ends.
Licences.START_WAIT = 20

export type Test = {
	kind: string, -- "lap" | "box" | "sector" | "drift"
	from: number, -- s where the clock starts
	to: number, -- s where it ends (a lap: from + LENGTH)
	pace: number?, -- par = ideal run x pace (nil: a fixed limit)
	limit: number?, -- seconds, when there's no par
	clean: boolean?, -- leaving the track fails it
	fast: number?, -- "box": reach this share of the car's top speed first
	box: { number }?, -- stop between these s (after `to` for a lap)
	drift: { number }?, -- "drift": the zone (s0, s1) ...
	need: number?, -- ... and the seconds of drifting in it
}

export type Licence = {
	id: string,
	name: string,
	short: string,
	color: string,
	chapter: number, -- the campaign chapter it opens (0-based, as Races uses)
	what: string, -- the one line on the card
	steps: { string }, -- the test, step by step (the card's list)
	test: Test,
}

local L = R.LENGTH

Licences.LIST = {
	{
		id = "rookie",
		name = "Rookie Licence",
		short = "ROOKIE",
		color = "#3cc85a",
		chapter = 1,
		what = "One clean lap",
		steps = { "Drive one full lap", "Stay on the track (kerbs are fine)" },
		test = { kind = "lap", from = 0, to = L, pace = 2.4, clean = true },
	},
	{
		id = "bronze",
		name = "Bronze Licence",
		short = "BRONZE",
		color = "#cd7f32",
		chapter = 2,
		what = "Brake test",
		steps = { "Get up to full speed on the straight", "Stop inside the box before Turn 1" },
		test = { kind = "box", from = 0, to = 520, limit = 25, fast = 0.85, box = { 470, 520 } },
	},
	{
		id = "silver",
		name = "Silver Licence",
		short = "SILVER",
		color = "#b8c4d6",
		chapter = 3,
		what = "Turns 2 to 6",
		steps = { "Drive Turns 2 to 6 on the track", "Beat the par time" },
		test = { kind = "sector", from = 775, to = 2099, pace = 1.55, clean = true },
	},
	{
		id = "gold",
		name = "Gold Licence",
		short = "GOLD",
		color = "#ffb300",
		chapter = 4,
		what = "Hairpin drift",
		steps = { "Drift through the hairpin (hold DRIFT)", "Slide for 1.2 seconds, stay on the track" },
		test = { kind = "drift", from = 2187, to = 2700, limit = 30, clean = true, drift = { 2470, 2645 }, need = 1.2 },
	},
	{
		id = "platinum",
		name = "Platinum Licence",
		short = "PLATINUM",
		color = "#7df9ff",
		chapter = 5,
		what = "Clean lap on time",
		steps = { "Drive one full lap on the track", "Beat the par time" },
		test = { kind = "lap", from = 0, to = L, pace = 1.45, clean = true },
	},
	{
		id = "champion",
		name = "Champion Licence",
		short = "CHAMPION",
		color = "#d7a6ff",
		chapter = 6,
		what = "Fast lap, then stop",
		steps = { "A clean lap faster than par", "Then stop inside the box past the line" },
		test = { kind = "lap", from = 0, to = L, pace = 1.32, clean = true, box = { L + 70, L + 110 } },
	},
} :: { Licence }

-- The licence that opens campaign chapter ci (0-based), and its number (1..6). nil: chapter 1.
function Licences.forChapter(ci: number): (Licence?, number?)
	for i, l in Licences.LIST do
		if l.chapter == ci then
			return l, i
		end
	end
	return nil, nil
end

-- The highest licence passed (s.stats.licence). Licence n is held once passed, or once its chapter
-- or a later one has been raced (players who got there before licences keep them).
function Licences.passed(s: any): number
	local st = type(s) == "table" and s.stats
	return if type(st) == "table" and type(st.licence) == "number" then st.licence else 0
end

function Licences.has(s: any, data: any, n: number): boolean
	if n <= 0 or Licences.passed(s) >= n then
		return true
	end
	local l = Licences.LIST[n]
	if not l then
		return false
	end
	-- Its chapter or a later one already raced.
	local done = type(s) == "table" and type(s.campaign) == "table" and s.campaign or {}
	for ci = l.chapter + 1, #data.CAMPAIGN do
		local ch = data.CAMPAIGN[ci]
		for i = 0, data.CAMPAIGN_RACES - 1 do
			if (done[data.campaignRaceId(ch, i)] or 0) > 0 then
				return true
			end
		end
	end
	return false
end

-- May they take licence n's test? The one before it held.
function Licences.canTake(s: any, data: any, n: number): boolean
	return Licences.LIST[n] ~= nil and Licences.has(s, data, n - 1)
end

-- Is campaign chapter ci (0-based) allowed by the licences?
function Licences.chapterOk(s: any, data: any, ci: number): boolean
	local _, n = Licences.forChapter(ci)
	return n == nil or Licences.has(s, data, n)
end

-- ── Par times ───────────────────────────────────────────────────────────────────────────────

-- The fastest a car may take a bend of radius r (studs a second): where its turn rate at full
-- lock just keeps up.
local function cornerSpeed(r: number): number
	local v = 200
	for _ = 1, 40 do
		v = r * CarFeel.turnRate(v)
	end
	return v
end

-- The bend radius at s (huge on a straight).
local function radiusAt(s: number): number
	local raw = (R.START_S + s) % L
	for _, p in R.PIECES do
		if raw <= p.s0 + p.len + 1e-6 then
			return if p.kind == "arc" then p.r else math.huge
		end
	end
	return math.huge
end

local STEP = 4
-- An ideal run from a standstill at s = a to s = b (b > a) in a car of this PI, boost held:
-- flat out, braking just in time for each bend. Seconds.
function Licences.ideal(pi: number?, a: number, b: number): number
	local tune = CarFeel.tune(pi)
	local top = tune.top * CarFeel.BOOST
	local pull = tune.accel * CarFeel.BOOST_ACCEL
	local n = math.max(1, math.ceil((b - a) / STEP))
	local ds = (b - a) / n
	local cap = table.create(n + 1, 0)
	for i = 0, n do
		cap[i + 1] = math.min(top, cornerSpeed(radiusAt(a + i * ds)))
	end
	local v = table.create(n + 1, 0)
	v[1] = 0
	for i = 2, n + 1 do
		local u = v[i - 1]
		local room = 1 - (u / top) ^ 2
		local acc = pull * math.max(room, 0.08)
		local w = math.sqrt(u * u + 2 * acc * ds)
		v[i] = math.min(w, cap[i])
	end
	for i = n, 1, -1 do
		v[i] = math.min(v[i], math.sqrt(v[i + 1] ^ 2 + 2 * CarFeel.BRAKE * ds))
	end
	local t = 0
	for i = 1, n do
		t += ds / math.max((v[i] + v[i + 1]) / 2, 1)
	end
	return t
end

-- The test's time limit for a car of this PI (seconds, one decimal).
function Licences.par(test: Test, pi: number?): number
	if test.pace then
		return math.floor(Licences.ideal(pi, test.from, test.to) * test.pace * 10 + 0.5) / 10
	end
	return test.limit or 60
end

-- ── Judging a run ───────────────────────────────────────────────────────────────────────────

export type Run = {
	n: number,
	test: Test,
	par: number,
	top: number, -- the car's top speed without boost
	state: string, -- "wait" (not over the start yet) | "go" | "stop" (lap done, stopping in the box)
	s: number?, -- distance along the test so far (unwrapped, from `from`)
	raw: number?, -- the last raw s round the lap
	startAt: number?,
	lapTime: number?,
	waitAt: number,
	maxSpeed: number,
	drifted: number,
	lastAt: number?,
}

function Licences.newRun(n: number, pi: number?, now: number): Run
	local l = Licences.LIST[n]
	return {
		n = n,
		test = l.test,
		par = Licences.par(l.test, pi),
		top = CarFeel.tune(pi).top,
		state = "wait",
		s = nil,
		raw = nil,
		waitAt = now,
		maxSpeed = 0,
		drifted = 0,
	}
end

-- One look at the car: track-space x, z (shared/Raceway.toLocal), speed (studs a second), slip
-- (degrees between nose and travel), now (seconds). Returns nil while the run goes on, or
-- { pass = true, time } / { pass = false, why }. `tick` fields for the live readout too.
function Licences.step(run: Run, x: number, z: number, speed: number, slip: number, now: number): any?
	local t = run.test
	local d, raw = R.nearest(x, z)
	if raw == nil or d > 160 then
		return { pass = false, why = "You left the track" }
	end
	if run.state == "wait" then
		-- Over the start: the clock runs. (The car waits a few studs before it.)
		local rel = ((raw - t.from) + L / 2) % L - L / 2
		if rel >= 0 and rel < 40 then
			run.state = "go"
			run.s = rel
			run.raw = raw
			run.startAt = now
			run.lastAt = now
			return nil
		end
		if now - run.waitAt > Licences.START_WAIT then
			return { pass = false, why = "The test timed out" }
		end
		run.raw = raw
		return nil
	end
	local dt = now - (run.lastAt or now)
	run.lastAt = now
	-- Along the lap since the last look (wrapping).
	local step = ((raw - (run.raw :: number)) + L / 2) % L - L / 2
	run.raw = raw
	if step < -30 then
		return { pass = false, why = "Wrong way!" }
	end
	if step > 180 then
		return { pass = false, why = "You cut the track" }
	end
	run.s = (run.s :: number) + step
	local s = run.s :: number
	local elapsed = now - (run.startAt :: number)
	run.maxSpeed = math.max(run.maxSpeed, speed)
	if t.clean and d > Licences.ON_TRACK and run.state ~= "stop" then
		return { pass = false, why = "Off the track" }
	end
	local span = t.to - t.from
	if (run.state :: string) == "go" then
		if elapsed > run.par then
			return { pass = false, why = if t.pace then "Slower than par" else "Out of time" }
		end
		if t.kind == "drift" and t.drift and s + t.from >= t.drift[1] and s + t.from <= t.drift[2] then
			if slip >= Licences.SLIP and speed >= Licences.DRIFT_SPEED then
				run.drifted += math.clamp(dt, 0, 0.5)
			end
		end
		if t.kind == "box" and t.box then
			local at = s + t.from
			if at > t.box[2] + 4 then
				return { pass = false, why = "You overshot the box" }
			end
			if speed <= Licences.STOPPED then
				if at >= t.box[1] and d <= R.HALF then
					if run.maxSpeed < (t.fast or 0) * run.top then
						return { pass = false, why = "Too slow before braking" }
					end
					return { pass = true, time = elapsed }
				elseif at > 20 then
					return { pass = false, why = "You stopped short of the box" }
				end
			end
			return nil
		end
		if s >= span then
			if t.kind == "drift" and run.drifted < (t.need or 0) then
				return { pass = false, why = `Drift {string.format("%.1f", run.drifted)} s of {t.need} s` }
			end
			if t.box then
				run.state = "stop"
				run.lapTime = elapsed
				return nil
			end
			return { pass = true, time = elapsed }
		end
		return nil
	end
	-- "stop": the lap's done on time; now into the box past the line.
	local at = s + t.from
	local box = t.box :: { number }
	if at > box[2] + 4 then
		return { pass = false, why = "You overshot the box" }
	end
	if elapsed - (run.lapTime :: number) > 15 then
		return { pass = false, why = "Stop inside the box" }
	end
	if speed <= Licences.STOPPED and at >= box[1] and d <= R.HALF then
		return { pass = true, time = run.lapTime }
	end
	return nil
end

-- Time as the card shows it: 1:04.3 or 42.7.
function Licences.clock(sec: number): string
	sec = math.max(0, sec)
	local m = math.floor(sec / 60)
	local r = sec - m * 60
	if m > 0 then
		return string.format("%d:%04.1f", m, r)
	end
	return string.format("%.1f", r)
end

return Licences
