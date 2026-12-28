--!strict
-- The last seconds of a drag race, filmed (client/DragStrip): past the line the car brakes to a
-- stop, a winner sliding round on its handbrake, while the camera leaves the chase for two shots of
-- it. Plain maths on the seconds since the car crossed the line, so tests/finishfilm.luau can check
-- every frame: the camera stays on one side of the car, never cuts more than once, and never comes
-- near the shops along the kerb.

local FinishFilm = {}

FinishFilm.START = 0.25 -- the chase camera's last moment after the line
FinishFilm.CUT = 1.5 -- a win's second shot
FinishFilm.SLIDE = 36 -- degrees the nose comes round, for a win
FinishFilm.SLANT = 16 -- and for a loss, which just rolls to a stop at an angle
FinishFilm.TUCK = 2.5 -- studs the slide carries the car toward the middle of the road
local SLIDE_TIME = 1.35
local SWEEP = 3.4 -- seconds the last shot takes to settle

local function smooth(k: number): number
	k = math.clamp(k, 0, 1)
	return k * k * (3 - 2 * k)
end
local function out(k: number): number
	return 1 - (1 - math.clamp(k, 0, 1)) ^ 3
end

export type Run = { v0: number, length: number, time: number }

-- A car over the line at v0 studs a second with `room` studs ahead of it: braking evenly to a stop.
function FinishFilm.run(v0: number, room: number, reach: number?): Run
	local v = math.max(v0, 40)
	local length = math.min(room, v * (reach or 1.3))
	return { v0 = v, length = length, time = 2 * length / v }
end

-- How far past the line it is after t seconds, and how fast.
function FinishFilm.at(run: Run, t: number): (number, number)
	local k = math.clamp(t / run.time, 0, 1)
	return run.length * (1 - (1 - k) ^ 2), run.v0 * (1 - k)
end

-- How far round a winner's slide is (0 to 1), and whether its tyres are smoking.
function FinishFilm.slide(run: Run, t: number): (number, boolean)
	local from = run.time - SLIDE_TIME
	return smooth((t - from) / (SLIDE_TIME - 0.05)), t > from + 0.1 and t < run.time - 0.12
end

-- The camera t seconds after the line: which shot (0 = still the chase), where it stands from the
-- car's middle (tucks: whether the car comes in toward the middle as it stops; x across the road, y up, z ahead; side: +1 or -1, the car's outer side of the road),
-- and its field of view.
function FinishFilm.camera(t: number, won: boolean, side: number, tucks: boolean): (number, number, number, number, number)
	if t < FinishFilm.START then
		return 0, 0, 0, 0, 55
	end
	if won and t < FinishFilm.CUT then
		-- Low by the front corner, the road rushing by, the car coming up on the lens.
		local k = smooth((t - FinishFilm.START) / (FinishFilm.CUT - FinishFilm.START))
		return 1, side * (7.6 + 0.8 * k), 3.4 + 0.6 * k, 33 - 7 * k, 46
	end
	local s = t - (if won then FinishFilm.CUT else FinishFilm.START)
	local k = out(s / SWEEP)
	-- Then it rides on, slowly, to and fro behind the card. (Never past the kerb: the street lamps
	-- stand there, and would cross in front of the car.)
	local idle = 1 - math.cos(math.max(0, s - SWEEP) * 0.35)
	local x = 8.4 + (if tucks then 1.8 * smooth((t - 1.4) / 1.6) else 0) - 1.1 * idle
	return 2, side * x, 7.6 - 1.2 * k + 0.3 * idle, 26 + 12 * k - 1.2 * idle, 46
end

return FinishFilm
