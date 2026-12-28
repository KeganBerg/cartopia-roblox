--!strict
-- Races on open roads when what the server sees of a car is late (Kegan's Seaport Sprint, 2026-12-28:
-- three checkpoints driven through and still "0/28"). The server watches the car ten times a second,
-- but on a slow connection the car's place reaches it seconds late or in one big hop, and the race was
-- then missed, called off as a warp, or timed too slow.
--
-- So the player's own device also reports each checkpoint as it drives through it, with the server's
-- clock ("pass", i, at: client/Trials.watchGates). The server still decides:
--   - reports must come in order (one missed is made up by the next), after GO, never from the future,
--     and no faster than any car can drive;
--   - a reported finish counts only once the server has seen the car go at least half as far as the
--     course is long, and near the finish, too;
--   - with no reports, or bad ones, only what the server sees counts, as before.
-- Pure rules, used by server/StoryRace (After Dark's races too), Phantom, IslandRaces, Trials
-- (the street race), HubRace (the Grand Prix) and LapPasses (the solo lap races).
--
-- `run` is the race's own state: { goAt, next, x, z, ... }; this keeps its things in run.passes.

local RacePasses = {}

RacePasses.FASTEST = 200 -- studs a second no car can do between two checkpoints
RacePasses.SKIP = 1 -- how many in a row may go unreported
RacePasses.EARLY = 0.3 -- s ahead of the server's clock a report may be (the clocks' own error)
RacePasses.LATE = 12 -- s: the longest a report may take to arrive
RacePasses.WAIT = 10 -- s a reported finish waits for the server to see the car there
RacePasses.DRIVEN = 0.5 -- how much of the course's length the server must have seen the car go
RacePasses.GRACE = 5 -- s: the most a late connection holds back "you lost"

type Passes = {
	i: number, -- the last checkpoint reported (0: none yet)
	at: number, -- when (server time)
	x: number, -- where: the checkpoint, or the start
	z: number,
	lag: number, -- how late reports have been arriving (s)
	went: number, -- how far the server has seen the car go since GO (studs)
	long: number, -- how long the course is up to checkpoint i
	movedAt: number, -- when the server last saw the car move
	seen: { secs: number, at: number }?, -- the finish as the server saw it, and when
}

export type Point = { number } -- { x, y, z, ... }

local function of(run: any): Passes
	local p = run.passes
	if not p then
		p = { i = 0, at = run.goAt, x = run.x or 0, z = run.z or 0, lag = 0, went = 0, long = 0, movedAt = run.goAt }
		run.passes = p
	end
	return p
end

-- A report from the player: checkpoint i at time `at`. Whether it's believed. skip: how many may go
-- unreported (RacePasses.SKIP; 0 on a track, where a missed one is a cut), besides those the server
-- has seen for itself.
function RacePasses.report(run: any, cps: { Point }, radius: number, i: any, at: any, now: number, skip: number?): boolean
	if type(i) ~= "number" or type(at) ~= "number" or i ~= i or at ~= at then
		return false
	end
	if now < run.goAt or not run.x then
		return false
	end
	local p = of(run)
	local cp = cps[i]
	if not cp or i <= p.i or i > math.max(p.i + 1 + (skip or RacePasses.SKIP), run.next) then
		return false
	end
	if at < p.at or at > now + RacePasses.EARLY or now - at > RacePasses.LATE then
		return false
	end
	-- (Round the checkpoints between: past each, not straight across the block.)
	local far, x, z = 0, p.x, p.z
	for k = p.i + 1, i do
		local c = cps[k]
		far += math.sqrt((c[1] - x) ^ 2 + (c[3] - z) ^ 2)
		x, z = c[1], c[3]
	end
	if far - radius * 2 > (at - p.at) * RacePasses.FASTEST then
		return false
	end
	p.i, p.at, p.x, p.z = i, at, x, z
	p.long += far
	p.lag = math.max(p.lag * 0.7, now - at)
	return true
end

-- The server's look at the car, before run.x, run.z are moved on: whether it's a warp. (A car it
-- hasn't seen move for a while may turn up as far on as it could have driven since.)
function RacePasses.warped(run: any, x: number, z: number, now: number, jump: number): boolean
	local p = of(run)
	local d2 = (x - (run.x or x)) ^ 2 + (z - (run.z or z)) ^ 2
	local still = math.min(now - p.movedAt, RacePasses.LATE)
	if d2 > 0.01 then
		p.movedAt = now
		p.went += math.sqrt(d2)
	end
	return d2 > math.max(jump, still * RacePasses.FASTEST) ^ 2
end

-- The next checkpoint the reports have got to (the finish is left for finish() below).
function RacePasses.reached(run: any, cps: { Point }): number
	return math.min(of(run).i + 1, #cps)
end

-- The race's time (s from GO) once it's over, or nil. seen: the finish the server saw on this look.
function RacePasses.finish(run: any, cps: { Point }, x: number, z: number, now: number, seen: number?): number?
	local p = of(run)
	-- (Reported round but never seen driving it: no finish, seen or not.)
	if p.i > 0 and p.went <= p.long * RacePasses.DRIVEN then
		return nil
	end
	if seen and not p.seen then
		p.seen = { secs = seen, at = now }
	end
	if p.i == #cps then
		-- (How far behind the server's view may still be, for how late it is.)
		local reach = math.min(60 + (now - p.at) * RacePasses.FASTEST, 400)
		if p.seen or (x - p.x) ^ 2 + (z - p.z) ^ 2 < reach * reach then
			return p.at - run.goAt
		end
		return nil
	end
	-- (Seen over the line first: its report's a moment behind, and has the truer time.)
	if p.seen and (p.i < #cps - 1 - RacePasses.SKIP or now - p.seen.at > 0.5 + math.min(p.lag, 2)) then
		return p.seen.secs
	end
	return nil
end

-- Puts a finisher ({ ms, ... }) among a race's others by time, not by whose news came first, and
-- numbers their places again. Returns their place.
function RacePasses.rank(finished: { any }, f: any): number
	local at = #finished + 1
	while at > 1 and finished[at - 1].ms > f.ms do
		at -= 1
	end
	table.insert(finished, at, f)
	for i, o in finished do
		o.place = i
	end
	return at
end

-- The car was put back at the last checkpoint counted: reports go on from there. Returns how late
-- its news has been (s).
function RacePasses.back(run: any, now: number): number
	local p = of(run)
	p.i = math.min(p.i, run.next - 1)
	p.movedAt = now
	return p.lag
end

-- Whether they've finished by one account and the other's still awaited: not lost yet.
function RacePasses.pending(run: any, cps: { Point }, now: number): boolean
	local p = of(run)
	return p.seen ~= nil or (p.i == #cps and now - p.at < RacePasses.WAIT)
end

-- How long past the rival's finish to wait before it's lost: as late as this player's news is.
function RacePasses.grace(run: any, now: number): number
	local p = of(run)
	local late = p.lag
	if now - p.movedAt > 0.4 then
		late = RacePasses.GRACE -- (nothing seen of the car: stopped, or its news is held up)
	end
	return 0.25 + math.min(late, RacePasses.GRACE)
end

return RacePasses
