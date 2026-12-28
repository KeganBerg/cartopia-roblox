--!strict
-- How a race rival drives (Kegan, 2026-12-28: "make them more realistic"). Every computer driver that
-- races along a worked-out line (shared/LapRace's field, shared/StoryRace's and After Dark's rivals,
-- shared/IceRaces' oval) used to be a perfect run played back slowly: 1.5 times as long meant every
-- car did two thirds of the speed everywhere, on the straights and in the bends alike. Here a slower
-- driver is slower the way people are: they lift early on the straights, brake sooner and softer,
-- carry less speed through the bends, get away late, and now and then get a bend wrong.
--
--   RivalDriver.run(o): a driver's whole race along a line, taking exactly o.target seconds: the
--     speed and the time at every point. How hard they push is worked out from the target.
--   RivalDriver.styleOf(name): how this driver drives. By name, so a rival you meet twice drives
--     the same way twice.
--   RivalDriver.at / when: where a run is at a time, and when it's somewhere, with the speed changing
--     smoothly between the points.
--   RivalDriver.lean(body, heading, speed, pull, dt): how the car's body tips in the bends and on the
--     brakes, as the player's own does (client/CarDrive).
--   RivalDriver.space(cars, me, dt): moves cars across the road: round each other and
--     round the player, never through them.
--
-- Nobody speeds up or slows down to keep a race close: a run is settled before the start.
-- Plain arithmetic: the server, every screen and the tests work out the same race.

local RivalDriver = {}

-- What a driver who isn't pushing at all still does, as shares of what the car can do. The styles
-- lean on these: corner 1.3 is a driver who loses more of their time in the bends.
RivalDriver.EASY = { top = 0.44, pull = 0.45, corner = 0.36, brake = 0.55 }

export type Style = {
	id: string,
	top: number, -- how much of their time they lose on the straights,
	pull: number, -- getting up to speed,
	corner: number, -- in the bends,
	brake: number, -- and braking early (each about 1)
	launch: number, -- seconds slower off the line than the quickest driver
	slips: number, -- bends got wrong, a bend raced (0.05: one in twenty)
	line: number, -- how much of the racing line they use (1: kerb to kerb)
	side: number, -- studs right of it they like to sit
}
RivalDriver.STYLES = {
	-- Neat and quick in the bends, gentle on the throttle; hardly ever slips.
	{ id = "smooth", top = 1.15, pull = 1.1, corner = 0.75, brake = 1.05, launch = 0.12, slips = 0.02, line = 1, side = 0 },
	-- Flat out on the straights and hard on the brakes, scruffy in the bends.
	{ id = "bold", top = 0.75, pull = 0.8, corner = 1.25, brake = 0.55, launch = 0.02, slips = 0.1, line = 0.9, side = 1.5 },
	-- Brakes early, takes no chances.
	{ id = "careful", top = 1, pull = 1, corner = 1.05, brake = 1.5, launch = 0.22, slips = 0.01, line = 0.75, side = -1.5 },
	-- A bit of everything, quick off the line.
	{ id = "steady", top = 1, pull = 0.95, corner = 1, brake = 1, launch = 0.08, slips = 0.04, line = 0.9, side = 0 },
} :: { Style }

local function hash(name: string): number
	local h = 7
	for i = 1, #name do
		h = (h * 31 + string.byte(name, i)) % 1000003
	end
	return h
end

function RivalDriver.styleOf(name: string?): Style
	return RivalDriver.STYLES[hash(name or "") % #RivalDriver.STYLES + 1]
end

-- A steady random number, 0 to 1, from a seed (Park-Miller: whole numbers only, so the server and
-- every screen get the same one).
local function stream(seed: number): () -> number
	local s = math.floor(seed) % 2147483646 + 1
	return function()
		s = (s * 16807) % 2147483647
		return (s - 1) / 2147483646
	end
end

export type Slip = { from: number, to: number } -- point numbers of a bend got wrong
export type Run = {
	s: { number }, -- studs along the line at each point (as given)
	v: { number }, -- speed there
	t: { number }, -- seconds after GO
	finish: number,
	push: number, -- 0 (a Sunday drive) to 1 (all the car has)
	slips: { Slip },
}

-- s: studs driven at each point, from 0. limit: the fastest the bend there can be taken (huge on a
-- straight). top, pull, brake: the car's. target: seconds, GO to the last point (nil: the quickest this
-- driver could go). perfect: no style, no slips and no waiting on the line.
export type Order = {
	s: { number },
	limit: { number },
	top: number,
	pull: number,
	brake: number,
	target: number?,
	style: Style?,
	seed: number?,
	perfect: boolean?,
}

function RivalDriver.run(o: Order): Run
	local s, n = o.s, #o.s
	local style = o.style or RivalDriver.STYLES[4]
	local roll = stream((o.seed or 1) * 7 + 3)
	-- Each bend driven a little differently, and the odd one got wrong: too quick in, then wide and
	-- slow out of it.
	local feel = table.create(n, 1)
	local slips: { Slip } = {}
	if not o.perfect then
		local i = 1
		while i <= n do
			if o.limit[i] < o.top * 0.95 then
				local j = i
				while j < n and o.limit[j + 1] < o.top * 0.95 do
					j += 1
				end
				local k = 1 - 0.05 * roll()
				-- (Never the first bend, with the whole field in it, nor the run to the line.)
				if roll() < style.slips and s[i] > 500 and s[n] - s[j] > 250 then
					k *= 0.78
					table.insert(slips, { from = i, to = j })
				end
				for q = i, j do
					feel[q] = k
				end
				i = j + 1
			else
				i += 1
			end
		end
	end
	local E = RivalDriver.EASY
	local v = table.create(n, 0)
	local wait = 0
	-- Drives the line pushing this hard; the time it takes.
	local function drive(push: number): number
		local ease = 1 - push
		local top = o.top * (1 - ease * E.top * style.top)
		local pull = o.pull * (1 - ease * E.pull * style.pull)
		local corner = 1 - ease * E.corner * style.corner
		local brake = o.brake * (1 - ease * E.brake * math.min(style.brake, 1.5))
		wait = if o.perfect then 0 else 0.15 + ease * 0.45 + style.launch
		v[1] = 0
		for i = 2, n do
			local u = v[i - 1]
			local acc = pull * math.max(1 - (u / top) ^ 2, 0.08)
			v[i] = math.min(math.sqrt(u * u + 2 * acc * (s[i] - s[i - 1])), top, o.limit[i] * corner * feel[i])
		end
		local total = wait
		for i = n - 1, 1, -1 do
			local ds = s[i + 1] - s[i]
			v[i] = math.min(v[i], math.sqrt(v[i + 1] ^ 2 + 2 * brake * ds))
			total += 2 * ds / math.max(v[i] + v[i + 1], 0.5)
		end
		return total
	end
	local push = 1
	local total = drive(1)
	local target = o.target
	if target and target > total then
		local lo, hi = 0, 1
		for _ = 1, 9 do
			push = (lo + hi) / 2
			if drive(push) > target then
				lo = push
			else
				hi = push
			end
		end
		total = drive(push)
	end
	-- (What the search leaves, a hair either way, or a target outside what a driver does: spread evenly.)
	local k = if target then target / total else 1
	local t = table.create(n, 0)
	t[1] = wait * k
	v[1] /= k
	for i = 2, n do
		v[i] /= k
		t[i] = t[i - 1] + 2 * (s[i] - s[i - 1]) / math.max(v[i] + v[i - 1], 0.5 / k)
	end
	return { s = s, v = v, t = t, finish = t[n], push = push, slips = slips }
end

-- The stretch of a rising list that x is in (its first point's number).
local function stretch(list: { number }, x: number): number
	local lo, hi = 1, #list
	while hi - lo > 1 do
		local mid = (lo + hi) // 2
		if list[mid] <= x then
			lo = mid
		else
			hi = mid
		end
	end
	return lo
end

-- Where a run is, t seconds after GO: the studs driven, the speed, the pull (studs a second each
-- second, braking negative), and the point it has passed with how far on to the next (0 to 1).
function RivalDriver.at(run: Run, t: number): (number, number, number, number, number)
	local ts, n = run.t, #run.t
	if t <= ts[1] then
		return run.s[1], 0, 0, 1, 0
	end
	if t >= run.finish then
		return run.s[n], run.v[n], 0, n - 1, 1
	end
	local i = stretch(ts, t)
	local dt = math.max(ts[i + 1] - ts[i], 1e-6)
	local a = (run.v[i + 1] - run.v[i]) / dt
	local u = t - ts[i]
	local ds = run.s[i + 1] - run.s[i]
	local d = math.clamp(run.v[i] * u + a * u * u / 2, 0, ds)
	return run.s[i] + d, run.v[i] + a * u, a, i, if ds > 0 then d / ds else 0
end

-- When a run has driven d studs (seconds after GO).
function RivalDriver.when(run: Run, d: number): number
	local n = #run.s
	if d <= run.s[1] then
		return run.t[1]
	elseif d >= run.s[n] then
		return run.finish
	end
	local i = stretch(run.s, d)
	local dt = run.t[i + 1] - run.t[i]
	local a = (run.v[i + 1] - run.v[i]) / math.max(dt, 1e-6)
	local v2 = run.v[i] ^ 2 + 2 * a * (d - run.s[i])
	-- (d = (v0 + v) / 2 x time, whatever the pull.)
	return run.t[i] + math.min(2 * (d - run.s[i]) / math.max(run.v[i] + math.sqrt(math.max(v2, 0)), 1e-6), dt)
end

-- ── The body ────────────────────────────────────────────────────────────────────────────────

-- How a car's body is tipped (radians): pitch, nose up; roll, to its left. heading: the last way it faced.
export type Body = { heading: number?, pitch: number, roll: number }

-- One frame: leaning out of the bends, nose up pulling away and down on the brakes. heading: which way
-- it faces, math.atan2(dz, dx) in the world.
function RivalDriver.lean(body: Body, heading: number, speed: number, pull: number, dt: number)
	local turn = if body.heading and dt > 0 then ((heading - body.heading + math.pi) % (2 * math.pi) - math.pi) / dt else 0
	body.heading = heading
	local ease = 1 - math.exp(-7 * dt)
	body.roll += (math.clamp(speed * turn * 0.0011, -0.06, 0.06) - body.roll) * ease
	body.pitch += (math.clamp(pull * 0.0009, -0.045, 0.03) - body.pitch) * ease
end

-- ── Room on the road ────────────────────────────────────────────────────────────────────────

RivalDriver.GAP = 1.6 -- studs of air kept beside another car
RivalDriver.SIDE_SPEED = 11 -- studs a second a car moves off its line, at most
RivalDriver.SIDE_PULL = 90 -- and how fast it can change direction (studs a second each second)
RivalDriver.HOLD = 16 -- studs a boxed-in car drops back at most, till there's room

-- A car on the road: prog (studs along), speed, line (studs right of the middle its driver wants
-- to be), drift (how fast that line is moving across), hl and hw (half its length and width), half (how
-- far off the middle it may go). lane: where it is across the road, side how fast that's changing;
-- hold: studs it has dropped back.
export type Car = { prog: number, speed: number, line: number, drift: number, hl: number, hw: number, half: number, lane: number, side: number, hold: number }

-- One step of every car finding room. me: the player's { prog, lane, speed, hl, hw }, or nil: they
-- can't be asked to move, so the others do.
function RivalDriver.space(cars: { Car }, me: any?, dt: number)
	for i, a in cars do
		local half = a.half
		local lo, hi = -half, half
		local blocks: { { number } } = {}
		local stuck: any = nil
		local function look(b: any, bHold: number, player: boolean)
			local along = (b.prog - bHold) - (a.prog - a.hold)
			local touch = a.hl + b.hl
			local sep = a.hw + b.hw + RivalDriver.GAP
			-- (Seen in time to go round: further off the quicker it's being caught.)
			local seen = touch + 5 + math.max(a.speed - b.speed, 0) * 1.6
			if math.abs(along) < touch + 1 then
				if math.abs(b.lane - a.lane) >= sep * 0.6 then
					-- Side by side: each keeps to its own side.
					if b.lane > a.lane then
						hi = math.min(hi, b.lane - sep)
					else
						lo = math.max(lo, b.lane + sep)
					end
				elseif along > 0 or player then
					table.insert(blocks, { b.lane - sep, b.lane + sep })
				end
			elseif along > 0 and along < seen then
				table.insert(blocks, { b.lane - sep, b.lane + sep })
			end
			-- Nose to tail with no room to go round yet: drop back.
			if along > 0 and along < touch + 3 and math.abs(b.lane - a.lane) < sep - RivalDriver.GAP then
				stuck = touch + 3 - along
			end
		end
		for j, b in cars do
			if j ~= i then
				look(b, b.hold, false)
			end
		end
		if me then
			look(me, 0, true)
		end
		if lo > hi then
			-- (Squeezed from both sides: the middle of what there is.)
			lo = math.clamp((lo + hi) / 2, -half, half)
			hi = lo
		end
		-- The spot nearest the driver's own line with nobody in it.
		local best, bestCost = math.clamp(a.line, lo, hi), math.huge
		local function try(x: number)
			if x < lo - 1e-6 or x > hi + 1e-6 then
				return
			end
			for _, k in blocks do
				if x > k[1] + 1e-6 and x < k[2] - 1e-6 then
					return
				end
			end
			local cost = math.abs(x - a.line) + math.abs(x - a.lane) * 1.5
			if cost < bestCost then
				best, bestCost = x, cost
			end
		end
		try(best)
		try(lo)
		try(hi)
		for _, k in blocks do
			try(k[1])
			try(k[2])
		end
		-- Over there, the way a car goes: building up sideways speed and easing out of it.
		-- (On its own line it follows the line across the road; held off it, it just keeps clear.)
		local reach = math.min(RivalDriver.SIDE_SPEED, a.speed * 0.2)
		local follow = if math.abs(best - a.line) < 0.01 then a.drift else 0
		local want = follow + math.clamp((best - a.lane) * 2.4, -reach, reach)
		a.side += math.clamp(want - a.side, -RivalDriver.SIDE_PULL * dt, RivalDriver.SIDE_PULL * dt)
		if stuck then
			a.hold = math.min(a.hold + math.min(stuck * 3, 14, a.speed * 0.3) * dt, RivalDriver.HOLD)
		else
			a.hold = math.max(a.hold - 5 * dt, 0)
		end
	end
	for _, a in cars do
		a.lane += a.side * dt
		if math.abs(a.lane) > a.half then
			a.lane = math.clamp(a.lane, -a.half, a.half)
			a.side = 0
		end
	end
end

-- A race's clock for drawing its cars, called every frame with the true time: it runs on by each
-- frame's own length and drifts gently to the true time. (The server's clock doesn't step evenly
-- from frame to frame, and at 280 studs a second a few thousandths of a second is a visible twitch.
-- Seen in Studio 2026-12-28.) Never backwards; more than CLOCK_SNAP out, it goes straight there.
RivalDriver.CLOCK_SNAP = 0.25
function RivalDriver.clock(): (number, number) -> number
	local t: number? = nil
	return function(now: number, dt: number): number
		local on = (t or now) + (if t then dt else 0)
		local off = now - on
		if math.abs(off) > RivalDriver.CLOCK_SNAP then
			on = now
		else
			on += math.clamp(off * 3 * dt, -0.2 * dt, 0.2 * dt)
		end
		t = on
		return on
	end
end

return RivalDriver
