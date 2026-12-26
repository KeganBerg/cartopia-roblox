--!strict
-- Eagle Leap, Snowcrest Peaks' ski jump for cars (step 4 of Kegan's approved plan, 2026-12-26):
-- where it lies, how the ground is shaped under it (shared/Snowcrest cuts it in), and its rules.
-- Boost down the in-run, off the wooden take-off, and fly as far as you can down the hill: the
-- distance from the lip to where your wheels touch counts. Each week's longest jumps go on the
-- boards; the week's top three wear the title Ski Jump Legend while they're up there. Nothing to
-- pay, no coins to win, no prompt to press: every jump counts.
--
--   shared/SnowLeapSite  what's built there
--   client/SnowLeap      launches and floats the car, measures the jump, shows it, draws the boards
--   server/SnowLeap      checks it against what it saw and what the car can do, keeps the week's list
--
-- Everything here is in the hill's own frame: `s` studs down it from the start line, `o` studs to
-- the side (+x of a frame facing down it). Plain arithmetic, so the tests and preview tools can use it.

local function shared(name: string): any
	local env = (getfenv(1) :: any)
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end

local CarFeel = shared("CarFeel")

local Leap = {}

local R2 = math.sqrt(0.5)

-- From the start line at (u, v) in the resort's frame, straight down to the valley floor.
Leap.TOP = { u = -1300, v = 10900 }
Leap.FOOT = { u = -1000, v = 10100 }
Leap.LIP = 228 -- the take-off's edge
Leap.RAMP = 30 -- the wooden take-off's length, up to the lip
Leap.RISE = 9 -- ... and how high it stands over the snow there
Leap.END = 800 -- the ground's shape eases into the hillside's own past here
Leap.HALF = 15 -- the in-run's half width; the landing hill's is LAND
Leap.LAND = 36
Leap.TITLE = "Ski Jump Legend"
Leap.TOP_PLACES = 3
Leap.METRES = 0.5 -- a stud on the boards

local du, dv = Leap.FOOT.u - Leap.TOP.u, Leap.FOOT.v - Leap.TOP.v
local len = math.sqrt(du * du + dv * dv)
du, dv = du / len, dv / len
Leap.DU, Leap.DV = du, dv
-- (World x = (v + u)R2, z = (u - v)R2: shared/Snowcrest.toWorld.)
local DX, DZ = (du + dv) * R2, (du - dv) * R2
Leap.YAW = math.atan2(DX, DZ)
local X0, Z0 = (Leap.TOP.v + Leap.TOP.u) * R2, (Leap.TOP.u - Leap.TOP.v) * R2

function Leap.lane(x: number, z: number): (number, number)
	local a, b = x - X0, z - Z0
	return a * DX + b * DZ, a * DZ - b * DX
end
function Leap.world(s: number, o: number): (number, number)
	return X0 + DX * s + DZ * o, Z0 + DZ * s - DX * o
end

-- ---- The ground -------------------------------------------------------------------------------------

-- The bed's top down its middle: { s, y }, eased smoothly between (a monotone curve through them).
local PROFILE = {
	{ -60, 211 },
	{ 0, 210.5 },
	{ 50, 200 },
	{ 110, 182 },
	{ 160, 170.5 },
	{ 200, 166.5 },
	{ 232, 165.5 },
	{ 262, 160 },
	{ 320, 143.5 },
	{ 400, 118 },
	{ 460, 100 },
	{ 510, 89.5 },
	{ 570, 84 },
	{ 660, 82 },
	{ 800, 77.5 },
}
local slopes = {}
do
	local n = #PROFILE
	local d = {}
	for i = 1, n - 1 do
		d[i] = (PROFILE[i + 1][2] - PROFILE[i][2]) / (PROFILE[i + 1][1] - PROFILE[i][1])
	end
	slopes[1], slopes[n] = d[1], d[n - 1]
	for i = 2, n - 1 do
		-- (Harmonic mean: no overshoot.)
		slopes[i] = if d[i - 1] * d[i] <= 0 then 0 else 2 * d[i - 1] * d[i] / (d[i - 1] + d[i])
	end
end
function Leap.bed(s: number): number
	local n = #PROFILE
	if s <= PROFILE[1][1] then
		return PROFILE[1][2]
	elseif s >= PROFILE[n][1] then
		return PROFILE[n][2]
	end
	local i = 1
	while PROFILE[i + 1][1] < s do
		i += 1
	end
	local a, b = PROFILE[i], PROFILE[i + 1]
	local h = b[1] - a[1]
	local t = (s - a[1]) / h
	local t2, t3 = t * t, t * t * t
	return a[2] * (2 * t3 - 3 * t2 + 1) + slopes[i] * h * (t3 - 2 * t2 + t) + b[2] * (3 * t2 - 2 * t3) + slopes[i + 1] * h * (t3 - t2)
end

local function smooth(a: number, b: number, x: number): number
	local t = math.clamp((x - a) / (b - a), 0, 1)
	return t * t * (3 - 2 * t)
end

-- How wide the groomed snow is either side of the middle at s.
function Leap.half(s: number): number
	return if s < 20 then 24 - 7 * smooth(-10, 20, s) else Leap.HALF + 2 + (Leap.LAND - Leap.HALF) * smooth(Leap.LIP, Leap.LIP + 90, s)
end

Leap.CLEAR = 66 -- no trees this near it
Leap.REACH = 95 -- past the groomed snow's edge, the widest its banks blend out
-- At the resort's (u, v): how far outside the groomed snow it is (0 on it), and the bed's top there.
-- nil: nowhere near it.
function Leap.near(u: number, v: number): (number?, number)
	local a, b = u - Leap.TOP.u, v - Leap.TOP.v
	local s = a * du + b * dv
	if s < -60 - Leap.REACH or s > Leap.END + 60 + Leap.REACH then
		return nil, 0
	end
	local o = math.abs(a * dv - b * du)
	local past = math.max(o - Leap.half(s), 0)
	if past > Leap.REACH then
		return nil, 0
	end
	local over = math.max(-45 - s, s - Leap.END, 0)
	return math.sqrt(past * past + over * over), Leap.bed(s)
end
-- How far out its bank blends into ground `diff` studs away from its own level.
function Leap.edge(diff: number): number
	return math.min(26 + math.abs(diff) * 1.7, Leap.REACH)
end

-- ---- The flight --------------------------------------------------------------------------------------

-- Off the lip a car is thrown up: LIFT, and KICK of its speed; FLOAT of gravity is taken off while
-- it flies (as off the Stunt Park's ramps). The jump is all in the speed at the lip.
Leap.LIFT, Leap.KICK, Leap.FLOAT = 12, 0.2, 0.55
Leap.GRAVITY = 196.2
Leap.SLOWEST = 30 -- slower than this off the lip isn't a jump

-- The ground a car's wheels meet at s: the take-off's planks, then the snow.
function Leap.floor(s: number): number
	local y = Leap.bed(s)
	if s > Leap.LIP - Leap.RAMP and s <= Leap.LIP then
		-- (A curve of three planked slabs, steeper toward the lip.)
		local t = (s - Leap.LIP + Leap.RAMP) / Leap.RAMP
		y = math.max(y, Leap.bed(Leap.LIP) + Leap.RISE * t ^ 1.35)
	end
	return y
end

-- How far a car leaving the lip at `speed` flies, studs along the hill.
function Leap.flight(speed: number): number
	local g = Leap.GRAVITY * (1 - Leap.FLOAT)
	local up = Leap.LIFT + Leap.KICK * speed
	local y0 = Leap.floor(Leap.LIP)
	local t = 0
	while t < 6 do
		t += 1 / 120
		local d = speed * t
		if y0 + up * t - g * t * t / 2 <= Leap.bed(Leap.LIP + d) then
			return d
		end
	end
	return speed * t
end

-- The fastest a car of this PI can leave the lip, and the furthest it can fly.
function Leap.limit(pi: number?): number
	return Leap.flight(CarFeel.tune(pi).top * CarFeel.BOOST * 1.04) + 6
end

-- What a jump counts for (studs): the driver's own measure, as long as the server saw the car leave
-- the lip and come down about there, and the car can fly that far. nil: it doesn't count.
function Leap.judge(claimed: any, seen: number?, pi: number?): number?
	if type(claimed) ~= "number" or claimed ~= claimed or claimed <= 0 or not seen then
		return nil
	end
	if math.abs(claimed - seen) > 30 + 0.12 * seen then
		return nil
	end
	return math.min(claimed, Leap.limit(pi))
end

-- The boards keep tenths of a metre, as whole numbers.
function Leap.score(studs: number): number
	return math.floor(studs * Leap.METRES * 10 + 0.5)
end
function Leap.words(score: number): string
	return string.format("%.1f", score / 10)
end
Leap.MAX = Leap.score(Leap.flight(CarFeel.TOP_MAX * CarFeel.BOOST * 1.04) + 6)

-- One car's jump as the server sees it: watch(s, o, height over the bed, now) each look; returns the
-- distance once it's down.
export type Watch = { s: number?, off: boolean, at: number }
function Leap.watch(): Watch
	return { s = nil, off = false, at = 0 }
end
Leap.LOW = 6.5 -- a car's middle this close over the snow is down on it
function Leap.step(m: Watch, s: number, o: number, over: number, now: number): number?
	local ps = m.s
	m.s = s
	if not ps or math.abs(s - ps) > 60 or math.abs(o) > Leap.LAND + 30 then
		m.off = false
		return nil
	end
	if ps < Leap.LIP and s >= Leap.LIP and math.abs(o) < Leap.HALF + 4 then
		m.off, m.at = true, now
	end
	if m.off then
		if s < Leap.LIP - 4 or now - m.at > 8 then
			m.off = false
		elseif s > Leap.LIP + 14 and over < Leap.LOW then
			m.off = false
			return s - Leap.LIP
		end
	end
	return nil
end

-- ---- Where things are ----------------------------------------------------------------------------------

-- The boards: by the run-out, and by the start (s, o, how it's turned from facing up the hill).
Leap.BOARD = { w = 30, h = 17, up = 13.5 }
Leap.BOARDS = { { s = 640, o = 62, turn = -0.5 }, { s = -22, o = 46, turn = 0.9 } }
-- World x, y of the face's middle, z, yaw (its face toward local -z).
function Leap.board(i: number, ground: (number, number) -> number): (number, number, number, number)
	local b = Leap.BOARDS[i]
	local x, z = Leap.world(b.s, b.o)
	return x, ground(x, z) + Leap.BOARD.up, z, Leap.YAW + b.turn
end
-- The car lift: a pad at the run-out's side that takes you and your car back to the top.
Leap.LIFT_PAD = { s = 700, o = -72 }
Leap.START = { s = -26, o = 0 }
Leap.REACH_LIFT = 26

return Leap
