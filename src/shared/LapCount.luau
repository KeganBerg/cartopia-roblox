--!strict
-- Counts a car's laps in a race on a track (server/LapRaces through server/LapPasses, server/HubRace): each checkpoint in
-- order, the last one the finish line.
--
-- A checkpoint is a line right across the track, gravel and all, not a ring round its middle: a car
-- that slid wide at a corner missed the ring and nothing after it counted, so the race went on for
-- ever with no word why (Kegan, 2026-12-28: "Race not finishing"). And the finish is the line
-- itself: a ring ended the race a car's length or three before it, and rolling on over the line
-- then started the free-lap clock (server/Raceway).
--
-- A car that really cuts the track (back on the road well past a checkpoint it never crossed) is
-- told to go back ("back"), and is put at the last checkpoint it passed, so every race can always
-- be finished. So is a car wedged against something off the road ("stuck").
--
-- Pure: the tests run it (tests/lapcount.luau).

local LapCount = {}

LapCount.REACH = 70 -- studs either side of the middle a checkpoint's line runs (the barriers stand at 52)
LapCount.AWAY = 200 -- studs off the track's middle: gone
LapCount.JUMP = 400 -- studs in one look: a warp, not driving
LapCount.CUT = 30 -- studs past an uncrossed checkpoint, back on the road: a cut
LapCount.CUT_FOR = 0.6 -- for this long (s)
LapCount.CUT_CUSTOM, LapCount.CUT_CUSTOM_FOR = 60, 2 -- on a player's own track (up round a loop, where it is along the road is a guess)
LapCount.BACK_WAIT = 3 -- the longest to wait for a car sent back to get there (s)

LapCount.STUCK = 6 -- off the road and no further than this many studs from one spot...
LapCount.STUCK_FOR = 6 -- ...for this long (s): wedged

export type Point = { x: number, y: number?, z: number, dx: number, dz: number }

-- Whether the way from (ax, az) to (bx, bz) goes over the checkpoint's line the right way, within
-- `reach` of its middle: how far along the way (0..1), or nil.
function LapCount.crossed(ax: number, az: number, bx: number, bz: number, c: Point, reach: number): number?
	local before = (ax - c.x) * c.dx + (az - c.z) * c.dz
	local after = (bx - c.x) * c.dx + (bz - c.z) * c.dz
	if before >= -1e-6 or after < -1e-6 then
		return nil
	end
	local f = math.clamp(before / (before - after), 0, 1)
	local x, z = ax + (bx - ax) * f - c.x, az + (bz - az) * f - c.z
	return if x * x + z * z <= reach * reach then f else nil
end

-- Whether the way passes within r of the checkpoint's middle: where along it (0..1), or nil.
function LapCount.near(ax: number, az: number, bx: number, bz: number, c: Point, r: number): number?
	local vx, vz = bx - ax, bz - az
	local len2 = vx * vx + vz * vz
	local f = if len2 > 1e-9 then math.clamp(((c.x - ax) * vx + (c.z - az) * vz) / len2, 0, 1) else 1
	local x, z = ax + vx * f - c.x, az + vz * f - c.z
	return if x * x + z * z <= r * r then f else nil
end

export type Run = {
	track: any, -- shared/LapRace's Track
	points: { Point },
	per: number, -- checkpoints a lap
	next: number,
	goAt: number,
	x: number?,
	z: number?,
	at: number?,
	lapAt: number, -- when the lap under way began (server time)
	bestLap: number?,
	cutAt: number?, -- when it was first seen back on the road past a checkpoint it missed
	still: { x: number, z: number, at: number }?, -- off the road and hardly moving: since when, and where
	back: { x: number, z: number, till: number }?, -- sent back to here, on its way
	seen: { [number]: number }, -- when it was seen over each line (by checkpoint)
	-- For a car the server sees late (server/LapPasses sets them before each look):
	jump: number?, -- instead of JUMP
	cutFor: number?, -- the least time a cut takes to be called
	upTo: number?, -- checkpoints that count unseen, up to this one (never the finish)
}

function LapCount.new(track: any, laps: number, goAt: number): Run
	return { track = track, points = track.checkpoints(laps), per = #track.checkpoints(1), next = 1, goAt = goAt, lapAt = goAt, seen = {} }
end

-- Where a car sent back goes: the last checkpoint it passed, or its grid slot before the first.
function LapCount.backSpot(run: Run, slot: number): Point
	return if run.next > 1 then run.points[run.next - 1] else run.track.grid[slot]
end

-- One look at the car (world x, y, z) at server time `now`. Returns
--   nil                nothing new
--   "cp"               a checkpoint or more passed (run.next - 1 of them so far)
--   "finish", at       over the line for the last time, at that server time (run.bestLap is set)
--   "cut"              it cut the track: put it at LapCount.backSpot and call LapCount.sent
--   "stuck"            it's wedged off the road: put it back the same way
--   "gone"             off the track altogether, or warped
function LapCount.step(run: Run, x: number, y: number, z: number, now: number): (string?, number?)
	if now < run.goAt then
		run.x, run.z, run.at = x, z, now
		return nil, nil
	end
	local back = run.back
	if back then
		run.x, run.z, run.at = x, z, now
		run.still = nil
		if (x - back.x) ^ 2 + (z - back.z) ^ 2 < 40 * 40 or now > back.till then
			run.back = nil
		end
		return nil, nil
	end
	local d, s = run.track.nearest(x, z, y)
	if d > LapCount.AWAY then
		return "gone", nil
	end
	local px, pz = run.x or x, run.z or z
	local pt = math.max(run.goAt, run.at or now)
	run.x, run.z, run.at = x, z, now
	if (x - px) ^ 2 + (z - pz) ^ 2 > (run.jump or LapCount.JUMP) ^ 2 then
		return "gone", nil
	end
	if run.next > #run.points then
		return nil, nil -- (finished)
	end
	local reach = run.track.reach or LapCount.REACH
	local before = run.next
	while run.next <= #run.points do
		local c = run.points[run.next]
		local line = run.next % run.per == 0
		local f = LapCount.crossed(px, pz, x, z, c, reach)
		if not f and not line then
			-- (Close by its middle counts too, whichever way it's going: a loop's road doubles back.)
			f = LapCount.near(px, pz, x, z, c, run.track.radius)
		end
		if not f then
			break
		end
		if line then
			-- Over the line: a lap done, timed from the last time over it (or GO).
			local t = pt + (now - pt) * f
			local lap = t - run.lapAt
			run.bestLap = if run.bestLap then math.min(run.bestLap, lap) else lap
			run.lapAt = t
			run.seen[run.next] = t
			if run.next == #run.points then
				run.next += 1
				return "finish", t
			end
		end
		run.next += 1
	end
	run.next = math.max(run.next, math.min((run.upTo or 0) + 1, #run.points))
	-- Wedged off the road (against a wall, a post)?
	local still = run.still
	if d <= run.track.half + 4 then
		run.still = nil
	elseif not still or (x - still.x) ^ 2 + (z - still.z) ^ 2 > LapCount.STUCK ^ 2 then
		run.still = { x = x, z = z, at = now }
	elseif now - still.at >= LapCount.STUCK_FOR then
		run.still, run.cutAt = nil, nil
		return "stuck", nil
	end
	if run.next ~= before then
		run.cutAt = nil
		return "cp", nil
	end
	-- Back on the road past a checkpoint it never crossed?
	if s and d <= run.track.half + 4 then
		local L = run.track.length
		local c = run.points[run.next]
		local _, cs = run.track.nearest(c.x, c.z, c.y)
		local past = (s - (cs or 0)) % L
		local own = run.track.custom == true
		if past > (if own then LapCount.CUT_CUSTOM else LapCount.CUT) and past < L / 2 then
			run.cutAt = run.cutAt or now
			if now - (run.cutAt :: number) >= math.max(run.cutFor or 0, if own then LapCount.CUT_CUSTOM_FOR else LapCount.CUT_FOR) then
				run.cutAt = nil
				return "cut", nil
			end
			return nil, nil
		end
	end
	run.cutAt = nil
	return nil, nil
end

-- The car was sent back to (x, z): nothing counts till it's there.
function LapCount.sent(run: Run, x: number, z: number, now: number)
	run.back = { x = x, z = z, till = now + LapCount.BACK_WAIT }
end

return LapCount
