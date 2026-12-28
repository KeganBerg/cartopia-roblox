--!strict
-- A lap race's car when what the server sees of it is late (server/LapRaces). shared/LapCount counts
-- the laps from where the server sees the car; on a slow connection the car freezes for some seconds
-- and then turns up far on, which was called a warp ("You left the track") or a cut (put back at a
-- corner it had driven right through), and every second its news was late was added to its time.
--
-- So the player's own device reports each checkpoint it drives over too (client/LapRun), by the
-- rules of server/RacePasses. The shortcut check stays the server's:
--   - a checkpoint counts on a report alone only while the server has lost sight of the car for a
--     moment (it has just hopped on); the rest of the time it has to see the car drive over it;
--   - a car that cuts the track reports nothing for the corner it missed, so it's still sent back.
-- The finish and the laps go by the reported times, where there are any.
--
-- Pure: tests/lappasses.luau runs it.

local game_ = (getfenv(1) :: any).game
local LapCount = (if game_
	then require((game :: any):GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("LapCount"))
	else (require :: any)("../shared/LapCount")) :: any
local RacePasses = (if game_ then require((script :: any).Parent.RacePasses) else (require :: any)("./RacePasses")) :: any

local LapPasses = {}

LapPasses.HOP = 30 -- studs in one look no car drives: the server lost sight of it for a moment
LapPasses.BLIND = 4 -- s after a hop the reports may stand in for what it didn't see
LapPasses.CUT_FOR = 3 -- s a cut takes to be called then (its reports may still be on their way)
LapPasses.BACK_LATE = 8 -- s: the most a late connection adds to the wait for a car sent back, each way

function LapPasses.new(track: any, laps: number, goAt: number): any
	local run = LapCount.new(track, laps, goAt)
	run.cps = {}
	for _, c in run.points do
		table.insert(run.cps, { c.x, c.y or 0, c.z })
	end
	run.told = {} -- when the player's device says it was over each line (by checkpoint)
	return run
end

-- A checkpoint the player's device says it drove over. Whether it's believed.
function LapPasses.pass(run: any, i: any, at: any, now: number): boolean
	local ok = RacePasses.report(run, run.cps, run.track.reach or LapCount.REACH, i, at, now, 0)
	if ok then
		run.told[i] = at
		if run.back and i == run.next then
			-- (Sent back, and already driving on from there: the server only missed seeing it land.)
			run.back = nil
			run.blindTill = now + LapPasses.BLIND
		end
	end
	return ok
end

-- The quickest lap. (Both ends by the same clock: a late sighting to a reported time would be short.)
local function bestLap(run: any, finishAt: number): number?
	local best: number? = nil
	for i = run.per, #run.points, run.per do
		local first = i == run.per
		local stop = run.told[i] or (if i == #run.points then finishAt else run.seen[i])
		local start = if first then run.goAt else run.told[i - run.per] or (if run.told[i] then nil else run.seen[i - run.per])
		if start and stop and (not best or stop - start < best) then
			best = stop - start
		end
	end
	return best
end

-- One look at the car, as LapCount.step (the same answers).
function LapPasses.step(run: any, x: number, y: number, z: number, now: number): (string?, number?)
	if now < run.goAt or run.back or not run.x then
		return LapCount.step(run, x, y, z, now)
	end
	local hop = math.sqrt((x - run.x) ^ 2 + (z - run.z) ^ 2)
	local still = now - (run.movedAt or run.goAt)
	if hop > 0.1 then
		run.movedAt = now
	end
	if RacePasses.warped(run, x, z, now, LapCount.JUMP) then
		return "gone", nil
	end
	-- (No further than it can have driven since it was last seen to move: that's a jump, not lost sight.)
	if hop > LapPasses.HOP and hop < still * RacePasses.FASTEST + LapPasses.HOP then
		run.blindTill = now + LapPasses.BLIND
	end
	local blind = now < (run.blindTill or 0)
	run.jump = math.huge -- (judged just above)
	run.cutFor = if blind then LapPasses.CUT_FOR else nil
	run.upTo = if blind then RacePasses.reached(run, run.cps) - 1 else nil
	local what, at = LapCount.step(run, x, y, z, now)
	if what == "gone" then
		return what, nil
	end
	if run.next >= #run.points then
		local secs = RacePasses.finish(run, run.cps, x, z, now, if at then at - run.goAt else nil)
		if secs then
			run.bestLap = bestLap(run, run.goAt + secs)
			return "finish", run.goAt + secs
		end
	end
	if what == "finish" then
		return nil, nil -- (over the line; its report has the true time and is a moment behind)
	end
	return what, at
end

-- The car was sent back to (x, z), its last checkpoint.
function LapPasses.sent(run: any, x: number, z: number, now: number)
	LapCount.sent(run, x, z, now)
	local lag = RacePasses.back(run, now)
	run.back.till += 2 * math.min(lag, LapPasses.BACK_LATE)
end

-- Whether it's over by one account and the other's awaited: not out of time yet.
function LapPasses.pending(run: any, now: number): boolean
	return run.next >= #run.points and RacePasses.pending(run, run.cps, now)
end

return LapPasses
