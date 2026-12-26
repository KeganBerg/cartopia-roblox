--!strict
-- The Glacier Rally's track in Snowcrest Peaks (step 4 of Kegan's approved plan, 2026-12-26): one
-- winding track of hard-packed snow and blue ice from beside Rescue Hut 7, high on the east ridge,
-- down through the foothills' pines to the shore of Lake Glassmere (shared/IceRaces runs the rally on it).
--
-- A Catmull-Rom curve through COURSE (u, v in the resort's frame, shared/Snowcrest; the first and last
-- only steer it). Its bed is the ground under it, smoothed and held near it, with kickers to fly off.
-- shared/Snowcrest levels the ground to it and gives it the ground's own height (Track.ground), so this
-- needs nothing of the resort's.
--
-- Plain arithmetic, so the tests and preview tools can use it.

local Track = {}

Track.COURSE = {
	{ 1548, 10880 }, { 1566, 10800 }, { 1590, 10700 }, { 1660, 10610 }, { 1672, 10490 }, { 1600, 10400 }, { 1590, 10300 }, { 1660, 10200 },
	{ 1640, 10090 }, { 1540, 10060 }, { 1480, 10140 }, { 1420, 10230 }, { 1320, 10220 }, { 1290, 10120 }, { 1350, 10030 }, { 1440, 9960 },
	{ 1500, 9870 }, { 1480, 9770 }, { 1390, 9715 }, { 1300, 9700 },
} :: { { number } }
Track.HALF = 11 -- the track's half width
Track.BED = 30 -- the ground eases from the bed back to its own shape out to here (further where
-- the track is cut into a hill, or built up over a dip: Track.edge)
Track.REACH = 64 -- ... and never further than this
Track.GRADE = 0.34 -- the steepest it runs, a kicker's face apart
Track.STEP = 8 -- a point every this far along
Track.HOLD = 22 -- the bed never strays further than this from the ground under it
-- The kickers, by where along the track (studs) their lip is.
Track.JUMPS = { 1040, 1500 } :: { number }
Track.KICK_H = 5.5
Track.KICK_RUN = 30
Track.KICK_DROP = 12

-- The ground's height at (u, v) without the track (shared/Snowcrest sets it).
Track.ground = nil :: ((number, number) -> number)?

-- How far out from its middle the ground eases back to its own shape, `diff` studs off the bed.
function Track.edge(diff: number): number
	return math.min(Track.BED + math.abs(diff) * 1.6, Track.REACH)
end

-- { u, v, y (the bed's top), s (how far along), tu, tv (its way) }.
export type Pt = { number }
local built: { Pt }? = nil
local length = 0
local cells: { [number]: { number } } = {}
local building = false
local CELL = 64
local function key(cu: number, cv: number): number
	return (cu + 200) * 8192 + (cv + 200)
end

local function smooth(e0: number, e1: number, x: number): number
	local t = math.clamp((x - e0) / (e1 - e0), 0, 1)
	return t * t * (3 - 2 * t)
end

function Track.kick(s: number): number
	local h = 0
	for _, lip in Track.JUMPS do
		if s > lip - Track.KICK_RUN and s <= lip then
			h = math.max(h, Track.KICK_H * ((s - lip + Track.KICK_RUN) / Track.KICK_RUN) ^ 1.5)
		elseif s > lip and s < lip + Track.KICK_DROP then
			h = math.max(h, Track.KICK_H * (1 - smooth(lip, lip + Track.KICK_DROP, s)))
		end
	end
	return h
end

local function blur(src: { number }, w: number): { number }
	local out = table.create(#src)
	for i = 1, #src do
		local sum, n = 0, 0
		for j = math.max(1, i - w), math.min(#src, i + w) do
			sum += src[j]
			n += 1
		end
		out[i] = sum / n
	end
	return out
end

-- A curve's points every `step` studs: { u, v, 0, s, tu, tv } (closed: round and back to its start).
function Track.curve(ctrl: { { number } }, step: number): ({ Pt }, number)
	local fine: { Pt } = {}
	for i = 2, #ctrl - 2 do
		local p0, p1, p2, p3 = ctrl[i - 1], ctrl[i], ctrl[i + 1], ctrl[i + 2]
		local n = math.max(1, math.ceil(math.sqrt((p2[1] - p1[1]) ^ 2 + (p2[2] - p1[2]) ^ 2) / 2))
		for k = 0, if i == #ctrl - 2 then n else n - 1 do
			local t = k / n
			local t2, t3 = t * t, t * t * t
			local pt = {}
			for j = 1, 2 do
				pt[j] = 0.5 * (2 * p1[j] + (-p0[j] + p2[j]) * t + (2 * p0[j] - 5 * p1[j] + 4 * p2[j] - p3[j]) * t2 + (-p0[j] + 3 * p1[j] - 3 * p2[j] + p3[j]) * t3)
			end
			table.insert(fine, pt)
		end
	end
	local even: { Pt } = { { fine[1][1], fine[1][2], 0, 0 } }
	local run, want = 0, step
	for i = 2, #fine do
		local a, b = fine[i - 1], fine[i]
		local l = math.sqrt((b[1] - a[1]) ^ 2 + (b[2] - a[2]) ^ 2)
		while run + l >= want do
			local f = (want - run) / l
			table.insert(even, { a[1] + (b[1] - a[1]) * f, a[2] + (b[2] - a[2]) * f, 0, want })
			want += step
		end
		run += l
	end
	for i, p in even do
		local a, b = even[math.max(1, i - 1)], even[math.min(#even, i + 1)]
		local du, dv = b[1] - a[1], b[2] - a[2]
		local l = math.sqrt(du * du + dv * dv)
		p[5], p[6] = du / l, dv / l
	end
	return even, even[#even][4]
end

local function build(): { Pt }
	local ground = assert(Track.ground, "SnowTrack: no ground yet")
	building = true
	local even, len = Track.curve(Track.COURSE, Track.STEP)
	length = len
	local raw = table.create(#even)
	for i, p in even do
		raw[i] = ground(p[1], p[2])
	end
	local bed = blur(raw, 9)
	for i = 1, #bed do
		bed[i] = math.clamp(bed[i], raw[i] - Track.HOLD, raw[i] + Track.HOLD)
	end
	-- (No steeper than GRADE: what's too high for the way down from it, or up to it, is cut.)
	local most = (Track.GRADE - 0.02) * Track.STEP
	for i = #bed - 1, 1, -1 do
		bed[i] = math.min(bed[i], bed[i + 1] + most)
	end
	for i = 2, #bed do
		bed[i] = math.min(bed[i], bed[i - 1] + most)
	end
	bed = blur(bed, 3)
	for i, p in even do
		p[3] = bed[i] + Track.kick(p[4])
	end
	-- Each segment in every cell it (and its bed's reach) touches.
	local reach = Track.REACH
	for i = 1, #even - 1 do
		local a, b = even[i], even[i + 1]
		for cu = math.floor((math.min(a[1], b[1]) - reach) / CELL), math.floor((math.max(a[1], b[1]) + reach) / CELL) do
			for cv = math.floor((math.min(a[2], b[2]) - reach) / CELL), math.floor((math.max(a[2], b[2]) + reach) / CELL) do
				local k = key(cu, cv)
				local list = cells[k]
				if not list then
					list = {}
					cells[k] = list
				end
				table.insert(list, i)
			end
		end
	end
	built = even
	building = false
	return even
end

-- The track's points and its length.
function Track.points(): ({ Pt }, number)
	return built or build(), length
end

-- The box round the course, so the ground far from it needn't look (u0, u1, v0, v1).
local U0, U1, V0, V1 = math.huge, -math.huge, math.huge, -math.huge
for _, p in Track.COURSE do
	U0, U1 = math.min(U0, p[1]), math.max(U1, p[1])
	V0, V1 = math.min(V0, p[2]), math.max(V1, p[2])
end
local PAD = Track.REACH + 40

-- At (u, v): how far the track's middle is (huge when nowhere near), its bed's top there, and how far
-- along it that is.
function Track.near(u: number, v: number): (number, number, number)
	if building or u < U0 - PAD or u > U1 + PAD or v < V0 - PAD or v > V1 + PAD then
		return math.huge, 0, 0
	end
	local pts = built or build()
	local list = cells[key(math.floor(u / CELL), math.floor(v / CELL))]
	if not list then
		return math.huge, 0, 0
	end
	local best, y, s = math.huge, 0, 0
	for _, i in list do
		local a, b = pts[i], pts[i + 1]
		local du, dv = b[1] - a[1], b[2] - a[2]
		local t = math.clamp(((u - a[1]) * du + (v - a[2]) * dv) / (du * du + dv * dv), 0, 1)
		local d = (a[1] + du * t - u) ^ 2 + (a[2] + dv * t - v) ^ 2
		if d < best then
			best, y, s = d, a[3] + (b[3] - a[3]) * t, a[4] + (b[4] - a[4]) * t
		end
	end
	return math.sqrt(best), y, s
end

return Track
