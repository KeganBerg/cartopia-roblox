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
-- (strip: the venue's scenery, for a stop clear of its lamps; short: as in FinishFilm.rest.)
function FinishFilm.run(v0: number, room: number, reach: number?, strip: string?, short: boolean?): Run
	local v = math.max(v0, 40)
	local length = math.min(room, v * (reach or 1.3))
	if strip then
		length = math.min(room, FinishFilm.rest(strip, length, short))
	end
	return { v0 = v, length = length, time = 2 * length / v }
end

-- Where a car can stop past the line (studs) with nothing standing between it and the last shot's
-- camera or the win screen, at each venue's strip: the street lamps, palms and flag poles there are
-- in the drawn scenery, and one right by the lens cut the picture in half (Studio, 2026-12-28).
-- Measured from the scenery's own shapes by tools/check/finishclear.py; run it again if they change.
FinishFilm.CLEAR = {
	["beach"] = { { 40, 70 }, { 115, 250 }, { 295, 345 } },
	["beach:half"] = { { 40, 150 }, { 195, 330 } },
	["desert"] = { { 40, 70 }, { 115, 250 }, { 295, 345 } },
	["desert:half"] = { { 40, 150 }, { 195, 330 } },
	["docks"] = { { 40, 70 }, { 115, 250 }, { 295, 345 } },
	["docks:half"] = { { 40, 150 }, { 195, 330 } },
	["docks:mile"] = { { 40, 130 }, { 175, 310 } },
	["farm"] = { { 40, 70 }, { 115, 250 }, { 295, 345 } },
	["farm:half"] = { { 40, 150 }, { 195, 330 } },
	["farm:mile"] = { { 40, 130 }, { 175, 310 } },
	["main"] = { { 40, 55 }, { 100, 145 }, { 185, 210 }, { 255, 300 }, { 345, 345 } },
	["main:half"] = { { 75, 120 }, { 165, 190 }, { 230, 275 }, { 320, 345 } },
	["main:mile"] = { { 60, 105 }, { 150, 195 }, { 235, 260 }, { 305, 345 } },
	["snow"] = { { 40, 70 }, { 115, 250 }, { 295, 345 } },
	["snow:half"] = { { 40, 150 }, { 195, 330 } },
}

-- The clear place to stop nearest to `want` studs past the line. short: never past it (a loser must
-- not pull up beside the winner).
function FinishFilm.rest(strip: string, want: number, short: boolean?): number
	local best, off = want, 45 -- (Further off than that, the braking would look wrong.)
	for _, r in FinishFilm.CLEAR[strip] or {} do
		local at = math.clamp(want, r[1], r[2])
		local d = math.abs(at - want)
		if d < off and not (short and at > want) then
			best, off = at, d
		end
	end
	return best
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
		-- Low by the front corner, the road rushing by, the car coming up on the lens. (Well inside
		-- the kerb, so a lamp going by stays at the edge.)
		local k = smooth((t - FinishFilm.START) / (FinishFilm.CUT - FinishFilm.START))
		return 1, side * (5.4 + 1.6 * k), 3.4 + 0.6 * k, 33 - 7 * k, 46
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
