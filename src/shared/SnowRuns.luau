--!strict
--!native
-- Snowcrest Peaks' three ski runs: where each goes down the mountain, how wide it's groomed, its
-- gates and its times (Kegan, 2026-12-26). shared/Snowcrest grooms the ground along them (near()),
-- shared/SnowSlopes dresses them, client/Skiing and server/SkiRuns time them.
--
--   Bunny Slope      green  off the knoll beside the village
--   Edelweiss Glide  blue   Halfway Station down to the village (the chairlift's top)
--   Devil's Drop     black  Mount Halvard's summit, round the back of the peak, down to the village
--
-- Plain arithmetic in the resort's own frame (shared/Snowcrest: u, v), needing nothing else.

local Runs = {}

export type Run = {
	key: string,
	name: string,
	color: string, -- the run's own colour (its signs, flags and gates)
	level: string, -- as its signs say it
	half: number, -- the groomed snow's half width
	pts: { { number } }, -- { u, v, height }
	gates: number, -- how many gates between the start and the finish
	gold: number, -- seconds, as Kegan approved them (2026-12-26)
	silver: number,
	bronze: number,
	jumps: { number }?, -- how far down (0..1) its kickers stand
}

Runs.LIST = {
	{
		key = "bunny",
		name = "BUNNY SLOPE",
		color = "#2e9e4f",
		level = "GREEN RUN",
		half = 20,
		pts = { { 478, 10118, 107 }, { 425, 10190, 103 }, { 352, 10205, 100 }, { 318, 10140, 97 }, { 330, 10075, 94 }, { 262, 10050, 74 }, { 205, 10095, 71 } },
		gates = 4,
		gold = 25,
		silver = 32,
		bronze = 45,
	},
	{
		key = "edelweiss",
		name = "EDELWEISS GLIDE",
		color = "#2f7fe0",
		level = "BLUE RUN",
		half = 23,
		pts = { { 340, 10846, 285 }, { 282, 10842, 276 }, { 215, 10846, 250 }, { 130, 10832, 206 }, { 58, 10770, 160 }, { 90, 10690, 136 }, { 225, 10655, 130 }, { 390, 10625, 123 }, { 545, 10600, 116 }, { 625, 10530, 109 }, { 540, 10462, 104 }, { 390, 10470, 97 }, { 235, 10490, 90 }, { 115, 10430, 84 }, { 125, 10335, 75 }, { 165, 10240, 71 } },
		gates = 10,
		gold = 65,
		silver = 80,
		bronze = 105,
		jumps = { 0.3, 0.62 },
	},
	{
		key = "devil",
		name = "DEVIL'S DROP",
		color = "#23262b",
		level = "BLACK RUN",
		half = 24,
		pts = { { 742, 11152, 737 }, { 796, 11146, 724 }, { 850, 11158, 698 }, { 926, 11226, 652 }, { 930, 11345, 604 }, { 815, 11440, 562 }, { 640, 11462, 548 }, { 490, 11372, 534 }, { 416, 11210, 520 }, { 470, 11050, 488 }, { 610, 10935, 457 }, { 800, 10870, 372 }, { 965, 10838, 300 }, { 1028, 10792, 272 }, { 1022, 10738, 251 }, { 965, 10706, 236 }, { 860, 10704, 226 }, { 752, 10704, 214 }, { 696, 10676, 200 }, { 690, 10626, 184 }, { 734, 10590, 162 }, { 830, 10570, 134 }, { 910, 10528, 116 }, { 922, 10470, 111 }, { 880, 10424, 108 }, { 810, 10408, 105 }, { 650, 10385, 97 }, { 470, 10370, 89 }, { 330, 10310, 83 }, { 265, 10235, 71 } },
		gates = 18,
		gold = 105,
		silver = 130,
		bronze = 165,
		jumps = { 0.16, 0.36, 0.495, 0.71, 0.86 },
	},
} :: { Run }
Runs.BY_KEY = {} :: { [string]: Run }
for _, r in Runs.LIST do
	Runs.BY_KEY[r.key] = r
end

Runs.EASE = 90 -- the ground eases back to the mountain's within this far past the groomed edge
local STEP = 8 -- studs between a line's points

-- A run's line, a point every STEP studs or so: { u, v, h, how far down it }.
export type Line = { pts: { { number } }, len: number }
local lines: { [string]: Line } = {}
function Runs.line(key: string): Line
	local have = lines[key]
	if have then
		return have
	end
	local P = Runs.BY_KEY[key].pts
	local raw: { { number } } = {}
	local n = #P
	for i = 1, n - 1 do
		local a, b, c, d = P[math.max(i - 1, 1)], P[i], P[i + 1], P[math.min(i + 2, n)]
		local seg = math.sqrt((c[1] - b[1]) ^ 2 + (c[2] - b[2]) ^ 2)
		local k = math.max(2, math.ceil(seg / STEP))
		for j = 0, k - (if i == n - 1 then 0 else 1) do
			local t = j / k
			local t2, t3 = t * t, t * t * t
			local q = {}
			for e = 1, 2 do
				q[e] = 0.5 * (2 * b[e] + (c[e] - a[e]) * t + (2 * a[e] - 5 * b[e] + 4 * c[e] - d[e]) * t2 + (3 * b[e] - a[e] - 3 * c[e] + d[e]) * t3)
			end
			-- (Heights straight between points, then smoothed below: a spline could rise.)
			q[3] = b[3] + (c[3] - b[3]) * t
			table.insert(raw, q)
		end
	end
	for _ = 1, 5 do
		local h = {}
		for i, q in raw do
			local a, b = raw[math.max(i - 1, 1)], raw[math.min(i + 1, #raw)]
			h[i] = (a[3] + 2 * q[3] + b[3]) / 4
		end
		for i, q in raw do
			q[3] = h[i]
		end
	end
	local len = 0
	for i, q in raw do
		if i > 1 then
			local p = raw[i - 1]
			len += math.sqrt((q[1] - p[1]) ^ 2 + (q[2] - p[2]) ^ 2)
		end
		q[4] = len
	end
	local line = { pts = raw, len = len }
	lines[key] = line
	return line
end

-- Where a run is s studs down it: u, v, height, and the way it heads there (du, dv).
function Runs.at(key: string, s: number): (number, number, number, number, number)
	local line = Runs.line(key)
	local pts = line.pts
	s = math.clamp(s, 0, line.len)
	local lo, hi = 1, #pts
	while hi - lo > 1 do
		local mid = (lo + hi) // 2
		if pts[mid][4] <= s then
			lo = mid
		else
			hi = mid
		end
	end
	local a, b = pts[lo], pts[hi]
	local seg = math.max(b[4] - a[4], 1e-6)
	local t = (s - a[4]) / seg
	return a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t, a[3] + (b[3] - a[3]) * t, (b[1] - a[1]) / seg, (b[2] - a[2]) / seg
end

-- The segments near a place, in squares, so asking is quick (the whole valley's ground does).
local CELL = 128
local REACH = 24 + Runs.EASE + 2
local grid: { [number]: { { number } } }? = nil
local names: { string } = {}
local function cellOf(iu: number, iv: number): number
	return iu * 4096 + iv
end
local function squares(): { [number]: { { number } } }
	if grid then
		return grid
	end
	local g: { [number]: { { number } } } = {}
	for i, r in Runs.LIST do
		names[i] = r.key
		local pts = Runs.line(r.key).pts
		for k = 1, #pts - 1 do
			local a, b = pts[k], pts[k + 1]
			local e = { a[1], a[2], a[3], b[1], b[2], b[3], a[4], i, r.half }
			for iu = math.floor((math.min(a[1], b[1]) - REACH) / CELL), math.floor((math.max(a[1], b[1]) + REACH) / CELL) do
				for iv = math.floor((math.min(a[2], b[2]) - REACH) / CELL), math.floor((math.max(a[2], b[2]) + REACH) / CELL) do
					local c = cellOf(iu, iv)
					local list = g[c]
					if not list then
						list = {}
						g[c] = list
					end
					table.insert(list, e)
				end
			end
		end
	end
	grid = g
	return g
end

-- The nearest run within reach of (u, v): how far outside its groomed snow (0 on it), its height
-- there, its key, how far down it, and how far off its line; nil away from them all.
function Runs.near(u: number, v: number): (number?, number, string, number, number)
	local list = squares()[cellOf(math.floor(u / CELL), math.floor(v / CELL))]
	if not list then
		return nil, 0, "", 0, 0
	end
	-- (The height a blend of the line's about here, the nearest counting most by far: where two
	-- legs of a run pass one another the ground between runs smoothly from one's to the other's.)
	local best, key, s, off, sum, all = math.huge, 0, 0, 0, 0, 0
	for _, e in list do
		local du, dv = e[4] - e[1], e[5] - e[2]
		local L2 = du * du + dv * dv
		local t = math.clamp(((u - e[1]) * du + (v - e[2]) * dv) / math.max(L2, 1e-6), 0, 1)
		local d = math.sqrt((u - e[1] - du * t) ^ 2 + (v - e[2] - dv * t) ^ 2)
		-- (Nothing at the edge of the squares' reach, so no step where a segment drops out.)
		local w = 1 / (d * d + 1) ^ 3 * math.max(1e-6, 1 - d / REACH) ^ 2
		sum += w * (e[3] + (e[6] - e[3]) * t)
		all += w
		if d - e[9] < best then
			best, off = d - e[9], d
			key = e[8]
			s = e[7] + math.sqrt(L2) * t
		end
	end
	if best > Runs.EASE then
		return nil, 0, "", 0, 0
	end
	return math.max(best, 0), sum / all, names[key], s, off
end

-- ---- Gates and kickers --------------------------------------------------------------------------

-- A gate stands across part of the run, first to one side of its line, then to the other; you go
-- between its two flagged poles.
export type Gate = { s: number, off: number, u: number, v: number, h: number, du: number, dv: number }
Runs.GATE_HALF = 7.5 -- half the way between its poles
local gateLists: { [string]: { Gate } } = {}
function Runs.gates(key: string): { Gate }
	local have = gateLists[key]
	if have then
		return have
	end
	local r = Runs.BY_KEY[key]
	local len = Runs.line(key).len
	local out: { Gate } = {}
	for i = 1, r.gates do
		local s = len * i / (r.gates + 1)
		-- (Clear of a kicker: before you're lined up for it or well after you've landed.)
		for _, j in r.jumps or {} do
			local d = s - j * len
			if d > -40 and d < 70 then
				s = j * len + (if d < 0 then -40 else 70)
			end
		end
		-- (And never in the tightest of a bend, where you couldn't line up for it.)
		for _, shift in { 0, 12, -12, 24, -24, 36, -36, 48 } do
			local _, _, _, ax, ay = Runs.at(key, s + shift - 12)
			local _, _, _, bx, by = Runs.at(key, s + shift + 12)
			if ax * bx + ay * by > 0.93 then
				s += shift
				break
			end
		end
		local off = (if i % 2 == 0 then 1 else -1) * (r.half - Runs.GATE_HALF) * 0.62
		local u, v, h, du, dv = Runs.at(key, s)
		table.insert(out, { s = s, off = off, u = u - dv * off, v = v + du * off, h = h, du = du, dv = dv })
	end
	gateLists[key] = out
	return out
end

-- The kickers: ramps of packed snow in the middle of a run, KICK.len long, curving up to KICK.h.
Runs.KICK = { len = 16, h = 3.8, half = 9 }
-- How high a kicker stands t of the way along it (0..1).
function Runs.kickRise(t: number): number
	return Runs.KICK.h * t ^ 1.7
end
-- How much higher than the ground the snow is at (u, v): on a kicker (0 anywhere else).
function Runs.kicker(u: number, v: number): number
	for _, r in Runs.LIST do
		if r.jumps then
			local len = Runs.line(r.key).len
			for _, j in r.jumps :: { number } do
				local ku, kv, _, du, dv = Runs.at(r.key, j * len)
				local a, b = u - ku, v - kv
				if math.abs(a) < 30 and math.abs(b) < 30 then
					local along, across = a * du + b * dv, -a * dv + b * du
					if along >= 0 and along <= Runs.KICK.len and math.abs(across) <= Runs.KICK.half then
						return Runs.kickRise(along / Runs.KICK.len)
					end
				end
			end
		end
	end
	return 0
end

-- The Magic Carpet up to Bunny Slope's start: a moving belt from the depot's side to the knoll.
Runs.CARPET = { u0 = 420, v0 = 10049, u1 = 493, v1 = 10115, speed = 12, half = 3 }

function Runs.clock(ms: number): string
	local t = math.max(0, math.floor(ms / 10 + 0.5))
	return string.format("%d:%02d.%02d", t // 6000, (t // 100) % 60, t % 100)
end

return Runs
