--!strict
-- The rails of Canary Deep, the abandoned mine under the Old Granite Quarry (shared/Mine has the rules,
-- shared/MineRooms draws the rooms round them): each gallery's lines as curves between nodes, what
-- stands on them (hammers, gaps, a water wheel, gem veins, lanterns), and the ride itself, stepped the
-- same way for the player's cart, a friend's copy of it and the tests. Plain arithmetic.
--
-- A gallery is in its own frame: u is world x, v world z, y up. A node is { u, y, v, du, dv }: a place
-- and the way the rails run through it, so every line that meets there meets without a kink.

local Track = {}

export type Node = { number }
export type Thing = { k: string, s: number, e: number?, id: string?, T: number?, ph: number?, max: number? }
export type Edge = {
	id: string, len: number, line: { { number } }, step: number,
	from: string?, next: string?, L: string?, R: string?, def: string?,
	stop: string?, -- what's at its end: "dead" (a page of the logbook), "fall" (the roof's down), "done"
	ways: { { number } }?, -- the way it runs at each end
	quiet: boolean?, -- the canary won't sing on it
	things: { Thing },
}
export type Gallery = { id: string, first: string, edges: { [string]: Edge }, order: { string }, cruise: number, look: number }

-- ---- Curves -----------------------------------------------------------------------------------------------

local STEP = 2 -- studs between a line's kept points

local function hermite(a: number, b: number, ta: number, tb: number, t: number): number
	local t2, t3 = t * t, t * t * t
	return (2 * t3 - 3 * t2 + 1) * a + (t3 - 2 * t2 + t) * ta + (3 * t2 - 2 * t3) * b + (t3 - t2) * tb
end

-- A smooth line from node a by way of points to node b, as points STEP apart: { u, y, v }.
function Track.curve(a: Node, via: { { number } }, b: Node): ({ { number } }, number)
	local p: { { number } } = { a }
	for _, q in via do
		table.insert(p, q)
	end
	table.insert(p, b)
	local function gap(i: number): number
		return math.sqrt((p[i + 1][1] - p[i][1]) ^ 2 + (p[i + 1][2] - p[i][2]) ^ 2 + (p[i + 1][3] - p[i][3]) ^ 2)
	end
	-- (Each point's way: the ends' own, the rest from the points either side, as unit steps.)
	local way: { { number } } = {}
	for i = 1, #p do
		if i == 1 or i == #p then
			local q = p[i]
			local l = math.sqrt(q[4] ^ 2 + q[5] ^ 2)
			way[i] = { q[4] / l, 0, q[5] / l }
		else
			local g = gap(i - 1) + gap(i)
			way[i] = { (p[i + 1][1] - p[i - 1][1]) / g, (p[i + 1][2] - p[i - 1][2]) / g, (p[i + 1][3] - p[i - 1][3]) / g }
		end
	end
	local fine: { { number } } = {}
	for i = 1, #p - 1 do
		local g = gap(i)
		local n = math.max(4, math.ceil(g))
		for k = if i == 1 then 0 else 1, n do
			local t = k / n
			local q = {}
			for j = 1, 3 do
				q[j] = hermite(p[i][j], p[i + 1][j], way[i][j] * g, way[i + 1][j] * g, t)
			end
			table.insert(fine, q)
		end
	end
	-- Evened out by length.
	local total = 0
	local at = { 0 }
	for i = 2, #fine do
		total += math.sqrt((fine[i][1] - fine[i - 1][1]) ^ 2 + (fine[i][2] - fine[i - 1][2]) ^ 2 + (fine[i][3] - fine[i - 1][3]) ^ 2)
		at[i] = total
	end
	local n = math.max(1, math.floor(total / STEP + 0.5))
	local out = {}
	local j = 1
	for k = 0, n do
		local s = total * k / n
		while j < #fine - 1 and at[j + 1] < s do
			j += 1
		end
		local t = math.clamp((s - at[j]) / math.max(1e-6, at[j + 1] - at[j]), 0, 1)
		out[k + 1] = { fine[j][1] + (fine[j + 1][1] - fine[j][1]) * t, fine[j][2] + (fine[j + 1][2] - fine[j][2]) * t, fine[j][3] + (fine[j + 1][3] - fine[j][3]) * t }
	end
	return out, total
end

local function ways(a: Node, b: Node): { { number } }
	local out = {}
	for i, q in { a, b } do
		local l = math.sqrt(q[4] ^ 2 + q[5] ^ 2) / (STEP * 2)
		out[i] = { q[4] / l, 0, q[5] / l }
	end
	return out
end

-- Where a line is s studs along: u, y, v, the way it faces (yaw, as CFrame.Angles(0, yaw, 0)) and climbs.
function Track.at(e: Edge, s: number): (number, number, number, number, number)
	local n = #e.line - 1
	local q = math.clamp(s / e.len, 0, 1) * n
	local i = math.min(math.floor(q), n - 1)
	local t = q - i
	local a, b = e.line[i + 1], e.line[i + 2]
	-- (Its way eased from one short piece to the next, or a cart would turn in ticks.)
	local c = e.line[math.max(1, i)]
	local d = e.line[math.min(n + 1, i + 3)]
	local x0, y0, z0 = b[1] - c[1], b[2] - c[2], b[3] - c[3]
	local x1, y1, z1 = d[1] - a[1], d[2] - a[2], d[3] - a[3]
	-- (At its ends, the way through the node, so the next line carries straight on.)
	if i == 0 and e.ways then
		x0, y0, z0 = e.ways[1][1], e.ways[1][2], e.ways[1][3]
	elseif i == n - 1 and e.ways then
		x1, y1, z1 = e.ways[2][1], e.ways[2][2], e.ways[2][3]
	end
	local x, y, z = x0 + (x1 - x0) * t, y0 + (y1 - y0) * t, z0 + (z1 - z0) * t
	return a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t, a[3] + (b[3] - a[3]) * t, math.atan2(-x, -z), math.atan2(y, math.sqrt(x * x + z * z))
end

-- The ride out's forks: the rails part `from` studs before one, run through its two mouths `wide` studs
-- either side of the rock between them, and meet again past it.
Track.FORK = { from = -42, there = -10, back = 22, to = 56, wide = 11.5 }
-- The fork whose parted rails are at s, if any.
function Track.fork(e: Edge, s: number): Thing?
	for _, q in e.things do
		if q.k == "split" and s > q.s + Track.FORK.from and s < q.s + Track.FORK.to then
			return q
		end
	end
	return nil
end
-- How far off the line's middle the way `pick` runs at s (right is +), and how fast that grows.
function Track.sway(e: Edge, s: number, pick: string): (number, number)
	local q, F = Track.fork(e, s), Track.FORK
	if not q then
		return 0, 0
	end
	local d, side = s - q.s, if pick == "L" then -F.wide else F.wide
	local long = if d < F.there then F.there - F.from else F.to - F.back
	local t = if d < F.there then (d - F.from) / long elseif d > F.back then (F.to - d) / long else 1
	return side * t * t * (3 - 2 * t), if t >= 1 then 0 else side * 6 * t * (1 - t) / long * (if d < F.there then 1 else -1)
end
-- Track.at, down the way picked.
function Track.on(e: Edge, s: number, pick: string): (number, number, number, number, number)
	local u, y, v, yaw, climb = Track.at(e, s)
	local a, da = Track.sway(e, s, pick)
	return u + math.cos(yaw) * a, y, v - math.sin(yaw) * a, yaw - math.atan(da), climb
end

-- ---- The galleries -----------------------------------------------------------------------------------------------

type Spec = { a: string, via: { { number } }, b: string, L: string?, R: string?, def: string?, next: string?, stop: string?, quiet: boolean?, things: { any }? }
local function gallery(id: string, first: string, cruise: number, look: number, nodes: { [string]: Node }, specs: { { any } }): Gallery
	local g: Gallery = { id = id, first = first, edges = {}, order = {}, cruise = cruise, look = look }
	for _, q in specs do
		local name, s = q[1] :: string, q[2] :: Spec
		local line, len = Track.curve(nodes[s.a], s.via, nodes[s.b])
		local things: { Thing } = {}
		for _, t in (s.things or {}) :: { any } do
			-- (Places along a line are given as a share of its length.)
			local c = table.clone(t)
			c.s = t.s * len
			if t.wide then
				c.s -= t.wide / 2
				c.e = c.s + t.wide
			end
			table.insert(things, c)
		end
		g.edges[name] = { id = name, len = len, line = line, step = STEP, ways = ways(nodes[s.a], nodes[s.b]), L = s.L, R = s.R, def = s.def, next = s.next, stop = s.stop, quiet = s.quiet, things = things }
		table.insert(g.order, name)
	end
	for name, e in g.edges do
		for _, n in { e.L, e.R, e.next } do
			local to = g.edges[n :: string]
			if not to.from then
				to.from = name
			end
		end
	end
	return g
end

local VEIN, GAP = 30, 13
Track.VEIN, Track.GAP = VEIN, GAP
local function vein(s: number, id: string): any
	return { k = "vein", s = s, id = id, wide = VEIN }
end
local function gap(s: number, wide: number?): any
	return { k = "gap", s = s, wide = wide or GAP }
end
local function hammer(s: number, ph: number, T: number?): any
	return { k = "hammer", s = s, ph = ph, T = T or 2.8 }
end
local function lamp(s: number): any
	return { k = "lamp", s = s }
end

Track.GALLERIES = {
	-- An amethyst canyon crossed on trestles: throwing switches, one bend to brake for.
	violet = gallery("violet", "in", 36, 30, {
		IN = { 118, 40, -134, -1, 0 }, F1 = { -20, 37, -124, -1, 0 }, J1 = { -8, 23, -14, 1, -0.1 },
		F2 = { 74, 14, 56, -0.85, 0.5 }, P = { 98, 12, 130, 1, 0.1 }, F3 = { 2, 12, 68, -1, 0 }, J3 = { -26, 8, 132, 1, 0 }, OUT = { 44, 6, 156, 0.6, 1 },
	}, {
		{ "in", { a = "IN", via = { { 50, 39, -132 } }, b = "F1", L = "one", R = "two", def = "R", things = { lamp(0.05) } } },
		{ "one", { a = "F1", via = { { -62, 34, -104 }, { -78, 30, -72 }, { -54, 26, -36 } }, b = "J1", next = "mid", things = { vein(0.5, "v1") } } },
		{ "two", { a = "F1", via = { { -70, 36, -130 }, { -106, 32, -104 }, { -108, 28, -52 }, { -86, 25, -8 }, { -44, 24, -2 } }, b = "J1", next = "mid", things = { vein(0.52, "v2") } } },
		{ "mid", { a = "J1", via = { { 40, 21, -26 }, { 84, 18, -18 }, { 103, 16, 14 } }, b = "F2", L = "page", R = "on", def = "R", things = { lamp(0.06), { k = "bend", s = 0.68, wide = 46, max = 27 } } } },
		{ "page", { a = "F2", via = { { 52, 13, 84 }, { 62, 12, 116 } }, b = "P", stop = "dead", quiet = true } },
		{ "on", { a = "F2", via = { { 40, 13, 68 } }, b = "F3", L = "three", R = "round", def = "R" } },
		{ "three", { a = "F3", via = { { -32, 11, 74 }, { -57, 10, 98 }, { -50, 9, 124 } }, b = "J3", next = "out", things = { vein(0.5, "v3") } } },
		{ "round", { a = "F3", via = { { -46, 11, 54 }, { -90, 10, 62 }, { -106, 9, 98 }, { -82, 8, 126 } }, b = "J3", next = "out" } },
		{ "out", { a = "J3", via = {}, b = "OUT", stop = "done", things = { lamp(0.08) } } },
	}),
	-- The stamp mill: hammers over the track, molten channels beside it.
	mill = gallery("mill", "in", 38, 10, {
		IN = { -168, 10, -62, 1, 0 }, F1 = { -78, 10, -56, 1, 0.1 }, J1 = { 72, 10, -38, 1, 0 },
		F2 = { 94, 10, 34, -1, 0 }, P = { -8, 10, 4, -1, 0 }, F3 = { -70, 10, 36, -1, 0 }, J3 = { -66, 10, 79, 1, 0 }, OUT = { 174, 10, 70, 1, 0 },
	}, {
		{ "in", { a = "IN", via = {}, b = "F1", L = "one", R = "two", def = "L", things = { lamp(0.1), hammer(0.62, 0) } } },
		{ "one", { a = "F1", via = { { -36, 10, -68 }, { 10, 10, -70 }, { 44, 10, -56 } }, b = "J1", next = "mid", things = { hammer(0.2, 0.3), vein(0.52, "m1"), hammer(0.86, 0.7) } } },
		{ "two", { a = "F1", via = { { -46, 10, -40 }, { -6, 10, -24 }, { 36, 10, -26 } }, b = "J1", next = "mid", things = { hammer(0.24, 0.1, 2.3), vein(0.5, "m2"), hammer(0.72, 0.5, 2.3), hammer(0.84, 0.1, 2.3) } } },
		{ "mid", { a = "J1", via = { { 122, 10, -34 }, { 148, 10, 0 }, { 128, 10, 30 } }, b = "F2", L = "on", R = "page", def = "L", things = { lamp(0.06), hammer(0.36, 0.2), hammer(0.62, 0.65) } } },
		{ "page", { a = "F2", via = { { 60, 10, 20 }, { 24, 10, 6 } }, b = "P", stop = "dead", quiet = true, things = { hammer(0.6, 0.4) } } },
		{ "on", { a = "F2", via = { { 58, 10, 44 }, { 16, 10, 48 }, { -30, 10, 46 } }, b = "F3", L = "three", R = "round", def = "R", things = { hammer(0.4, 0.5) } } },
		{ "three", { a = "F3", via = { { -91, 10, 36 }, { -107, 10, 43 }, { -113, 10, 57.5 }, { -107, 10, 72 }, { -91, 10, 79 } }, b = "J3", next = "out", things = { vein(0.52, "m3") } } },
		{ "round", { a = "F3", via = { { -112, 10, 14 }, { -148, 10, 26 }, { -150, 10, 60 }, { -118, 10, 80 } }, b = "J3", next = "out", things = { hammer(0.55, 0) } } },
		{ "out", { a = "J3", via = { { 10, 10, 77 }, { 90, 10, 75 } }, b = "OUT", stop = "done", things = { lamp(0.05), hammer(0.4, 0, 2.2), hammer(0.52, 0.3, 2.2), hammer(0.64, 0.6, 2.2) } } },
	}),
	-- The flooded workings: hop the gaps, wait for the water wheel.
	sump = gallery("sump", "in", 40, 8, {
		IN = { 106, 10, 136, -1, 0 }, F1 = { 10, 8, 132, -1, 0 }, J1 = { -46, 8, 46, 0.6, -0.8 },
		F2 = { 66, 8, -4, 0.95, -0.2 }, P = { 52, 8, 62, -1, 0 }, F3 = { -4, 8, -60, -1, 0.05 }, J3 = { -18, 8, -126, 1, 0 }, OUT = { 84, 8, -160, 0.3, -1 },
	}, {
		{ "in", { a = "IN", via = {}, b = "F1", L = "one", R = "two", def = "R", things = { lamp(0.08), gap(0.55) } } },
		{ "one", { a = "F1", via = { { -40, 8, 142 }, { -84, 8, 120 }, { -88, 8, 78 } }, b = "J1", next = "mid", things = { gap(0.24), vein(0.54, "s1"), gap(0.82) } } },
		{ "two", { a = "F1", via = { { -26, 8, 112 }, { -50, 8, 84 } }, b = "J1", next = "mid", things = { gap(0.27), vein(0.62, "s2") } } },
		{ "mid", { a = "J1", via = { { -14, 8, 10 }, { 26, 8, 0 } }, b = "F2", L = "on", R = "page", def = "L", things = { lamp(0.06), gap(0.4), gap(0.68, 15) } } },
		{ "page", { a = "F2", via = { { 95, 8, 12 }, { 88, 8, 50 } }, b = "P", stop = "dead", quiet = true, things = { gap(0.45) } } },
		{ "on", { a = "F2", via = { { 95, 8, -30 }, { 78, 8, -60 }, { 38, 8, -64 } }, b = "F3", L = "three", R = "round", def = "R", things = { lamp(0.16), { k = "wheel", s = 0.66, T = 3.4, ph = 0 }, gap(0.66, 10) } } },
		{ "three", { a = "F3", via = { { -52, 8, -44 }, { -92, 8, -62 }, { -98, 8, -104 }, { -68, 8, -132 } }, b = "J3", next = "out", things = { gap(0.2), vein(0.5, "s3"), gap(0.75) } } },
		{ "round", { a = "F3", via = { { -41, 8, -69 }, { -52, 8, -93 }, { -43, 8, -118 } }, b = "J3", next = "out", things = { gap(0.5) } } },
		{ "out", { a = "J3", via = { { 34, 8, -128 } }, b = "OUT", stop = "done", things = { lamp(0.08), gap(0.45, 15) } } },
	}),
	-- Pitch dark: only the lantern, the bats and the canary.
	black = gallery("black", "in", 38, 7, {
		IN = { 168, 7, 44, -1, 0 }, F1 = { 98, 7, 40, -1, 0 }, J1 = { -8, 7, 36, -1, 0 }, F4 = { -44, 7, 36, -1, 0 }, X = { -108, 7, 62, -1, 0 },
		F2 = { -144, 7, 2, 0, -1 }, P = { -92, 7, -62, 1, 0 }, F3 = { -50, 7, -30, 1, 0 }, J3 = { 112, 7, -32, 1, 0 }, OUT = { 174, 7, -30, 1, 0 },
	}, {
		{ "in", { a = "IN", via = {}, b = "F1", L = "one", R = "two", def = "R", things = { lamp(0.1), { k = "bats", s = 0.6 } } } },
		{ "one", { a = "F1", via = { { 62, 7, 59 }, { 26, 7, 60 } }, b = "J1", next = "mid", things = { vein(0.5, "b1") } } },
		{ "two", { a = "F1", via = { { 64, 7, 17 }, { 28, 7, 13 } }, b = "J1", next = "mid", things = { gap(0.22), vein(0.55, "b2") } } },
		{ "mid", { a = "J1", via = {}, b = "F4", L = "bad", R = "on", def = "L", things = { lamp(0.1) } } },
		{ "bad", { a = "F4", via = { { -76, 7, 52 } }, b = "X", stop = "fall", quiet = true } },
		{ "on", { a = "F4", via = { { -80, 7, 22 }, { -120, 7, 28 } }, b = "F2", L = "page", R = "far", def = "L", things = { { k = "bats", s = 0.4 } } } },
		{ "page", { a = "F2", via = { { -146, 7, -34 }, { -126, 7, -58 } }, b = "P", stop = "dead", quiet = true, things = { gap(0.35) } } },
		{ "far", { a = "F2", via = { { -124, 7, -26 }, { -88, 7, -32 } }, b = "F3", L = "three", R = "round", def = "R", things = { lamp(0.4), { k = "bats", s = 0.6 } } } },
		{ "three", { a = "F3", via = { { -14, 7, -48 }, { 30, 7, -58 }, { 76, 7, -48 } }, b = "J3", next = "out", things = { gap(0.25), vein(0.56, "b3") } } },
		{ "round", { a = "F3", via = { { -8, 7, -12 }, { 40, 7, -8 }, { 82, 7, -20 } }, b = "J3", next = "out", things = { hammer(0.5, 0) } } },
		{ "out", { a = "J3", via = {}, b = "OUT", stop = "done", things = { lamp(0.1) } } },
	}),
} :: { [string]: Gallery }

-- ---- The Deep Line --------------------------------------------------------------------------------------------------

-- One chamber, dressed afresh for each fork (shared/MineDeep): the way in, and three tracks out of it.
do
	local function line(id: string, a: Node, via: { { number } }, b: Node): Edge
		local pts, len = Track.curve(a, via, b)
		return { id = id, len = len, line = pts, step = STEP, ways = ways(a, b), things = {} } :: any
	end
	local K = { 0, 0, 18, 0, -1 }
	Track.DEEP = {
		stem = line("stem", { 0, 0, 48, 0, -1 }, {}, K),
		line("1", K, { { -11, 0, -4 }, { -29, 0, -20 } }, { -38, 0, -44, -0.14, -1 }),
		line("2", K, {}, { 0, 0, -46, 0, -1 }),
		line("3", K, { { 11, 0, -4 }, { 29, 0, -20 } }, { 38, 0, -44, 0.14, -1 }),
	} :: any
end

-- ---- The ride out ---------------------------------------------------------------------------------------------------

-- One long climb, three times the length of the mountain: a fork (`side` is the good way), gaps, and
-- the old hammers still pounding. The mine comes down behind you.
do
	local pts = {}
	local function leg(u: number, v0: number, v1: number, y0: number, y1: number, n: number, seed: number)
		for i = 0, n do
			local t = i / n
			table.insert(pts, { u + math.sin(i * 1.9 + seed) * 15, y0 + (y1 - y0) * t, v0 + (v1 - v0) * t })
		end
	end
	leg(104, -500, 470, 4, 96, 9, 1)
	for i = 1, 4 do
		local a = i / 4 * math.pi - math.pi / 8
		table.insert(pts, { 52 + math.cos(a) * 52, 96 + i * 2.5, 500 + math.sin(a) * 52 })
	end
	leg(0, 470, -470, 108, 206, 9, 2.4)
	for i = 1, 4 do
		local a = i / 4 * math.pi - math.pi / 8
		table.insert(pts, { -52 + math.cos(a) * 52, 206 + i * 2.5, -500 - math.sin(a) * 52 })
	end
	leg(-104, -470, 440, 218, 318, 9, 0.7)
	local a, b = { 104, 4, -548, 0, 1 }, { -104, 326, 520, 0, 1 }
	local line, len = Track.curve(a, pts, b)
	local things: { Thing } = { { k = "lamp", s = 8 } }
	local function put(k: string, s: number, wide: number?, ph: number?)
		table.insert(things, { k = k, s = s - (wide or 0) / 2, e = if wide then s + wide / 2 else nil, ph = ph, T = 2.4 })
	end
	for _, s in { 330, 560, 1290, 1420, 1980, 2190, 2700, 2830, 2960 } do
		put("gap", s, 17)
	end
	for i, s in { 820, 1010, 1690, 2440, 2540 } do
		put("hammer", s, nil, i * 0.31 % 1)
	end
	for i, s in { 690, 1560, 2320, 3090 } do
		table.insert(things, { k = "split", s = s, id = tostring(i) })
	end
	table.insert(things, { k = "lamp", s = 1130 })
	table.insert(things, { k = "lamp", s = 2060 })
	table.sort(things, function(p, q)
		return p.s < q.s
	end)
	Track.CLIMB = { id = "climb", first = "up", cruise = 54, look = 40, order = { "up" }, edges = { up = { id = "up", len = len, line = line, step = STEP, ways = ways(a, b), stop = "done", things = things } } } :: Gallery
end
Track.SPLITS = 4
Track.CHASE = { speed = 41, lead = 190 } -- the roof coming down behind: how fast, and its start's distance back

-- ---- What moves ----------------------------------------------------------------------------------------------------------

-- A hammer (or the water wheel's paddle) at time t: how far it's up (0 on the rails, 1 clear), and
-- whether there's time to go through from a stand (its green lamps).
Track.HIT = 0.6 -- up less than this hits a cart
function Track.stamp(h: Thing, t: number): (number, boolean)
	local p = (t / (h.T :: number) + (h.ph :: number)) % 1
	local up
	if p < 0.05 then
		up = 1 - (p / 0.05) ^ 2 -- it drops
	elseif p < 0.14 then
		up = 0
	elseif p < 0.32 then
		local q = (p - 0.14) / 0.18
		up = q * q * (3 - 2 * q)
	else
		up = 1
	end
	return up, p >= 0.22 and p < 0.6
end

-- ---- The ride ---------------------------------------------------------------------------------------------------------------

export type Ride = {
	g: Gallery, edge: string, s: number, v: number, h: number, vy: number,
	heat: number, hot: boolean, -- the brake's, and whether it has to cool
	pick: string, -- the way the next switch lies: "L" or "R"
	split: { [string]: string }, -- the ride out's good ways
	t: number, mode: string, -- "ride" | "winch" | "stop"
	check: { edge: string, s: number }, dig: number, wild: number, chase: number?, got: { [string]: boolean },
}
export type Input = { brake: boolean?, hop: boolean?, side: string? }

local HOP, FALL = 25, 78
local PULL, STOPPING = 26, 50
Track.DIG_SPEED = 15 -- under this a vein can be dug
Track.DIG_TIME = 0.85
-- (The brake heats by how fast the wheels turn: a cart held still doesn't, so it can wait for a hammer.)
local HEAT, COOL = 1 / 70, 1 / 2.6
Track.HALF = 4 -- half the cart

local function lean(e: Edge): string
	return e.def or "L"
end
function Track.ride(g: Gallery, split: { [string]: string }?): Ride
	return {
		g = g, edge = g.first, s = 6, v = 0, h = 0, vy = 0, heat = 0, hot = false, pick = lean(g.edges[g.first]), split = split or {},
		t = 0, mode = "ride", check = { edge = g.first, s = 6 }, dig = 0, wild = 0, chase = if g.id == "climb" then -Track.CHASE.lead else nil, got = {},
	}
end
-- Back at the last lantern, stopped.
function Track.back(r: Ride)
	local e = r.g.edges[r.check.edge]
	r.edge, r.s, r.v, r.h, r.vy, r.dig, r.wild, r.mode = r.check.edge, r.check.s, 0, 0, 0, 0, 0, "ride"
	r.heat, r.hot = 0, false
	if e.L then
		r.pick = lean(e)
	end
	if r.chase then
		r.chase = r.s - Track.CHASE.lead
	end
end

-- The rails' own speed there: quicker downhill.
local function pace(r: Ride, e: Edge): number
	local _, _, _, _, climb = Track.at(e, r.s)
	return r.g.cruise * (1 - math.clamp(climb, -0.3, if r.chase then 0 else 0.3) * 1.6)
end

-- Steps the ride by dt; what happened comes back as { { kind, id or why } }:
--   "fork" onto a new line | "vein" dug | "lamp" passed | "bats" | "hop" | "hot" the brake gave out |
--   "crash" why | "page" at a dead end | "wound" back from one | "done"
function Track.step(r: Ride, i: Input, dt: number): { { string } }
	local out: { { string } } = {}
	r.t += dt
	local e = r.g.edges[r.edge]
	if r.mode == "stop" then
		return out
	elseif r.mode == "winch" then
		-- (Backward along the rails to a little before the switch.)
		r.v = math.min(26, r.v + 20 * dt)
		r.s -= r.v * dt
		if r.s <= 0 then
			local from = r.g.edges[e.from :: string]
			r.edge, r.s = from.id, from.len + r.s
			r.pick = if from.L == e.id then "R" else "L"
		elseif r.g.edges[r.edge].L and r.s < math.max(8, e.len - 34) then
			r.mode, r.v = "ride", 0
			table.insert(out, { "wound" })
		end
		return out
	end
	-- (Not while it's between parted rails: it's on its way.)
	if (i.side == "L" or i.side == "R") and not Track.fork(e, r.s) then
		r.pick = i.side :: string
	end
	-- The brake.
	local braking = i.brake == true and not r.hot
	if braking then
		r.heat = math.min(1, r.heat + HEAT * r.v * dt)
		if r.heat >= 1 then
			r.hot = true
			table.insert(out, { "hot" })
		end
	else
		r.heat = math.max(0, r.heat - COOL * dt)
		if r.hot and r.heat < 0.35 then
			r.hot = false
		end
	end
	local want = pace(r, e)
	if braking and r.h <= 0 then
		r.v = math.max(0, r.v - STOPPING * dt)
	elseif r.v < want then
		r.v = math.min(want, r.v + PULL * dt)
	else
		r.v = math.max(want, r.v - 7 * dt)
	end
	-- A hop.
	if i.hop and r.h <= 0 and r.vy <= 0 then
		r.vy = HOP
		table.insert(out, { "hop" })
	end
	if r.vy > 0 or r.h > 0 then
		r.h += r.vy * dt - FALL * dt * dt / 2
		r.vy -= FALL * dt
		if r.h <= 0 then
			r.h, r.vy = 0, 0
		end
	end
	local before = r.s
	r.s += r.v * dt
	local function crash(why: string): { { string } }
		r.mode = "stop"
		table.insert(out, { "crash", why })
		return out
	end
	local digging = false
	local bend = false
	for _, q in e.things do
		local e1 = q.e or q.s
		if q.k == "gap" then
			if r.h <= 0 and r.s > q.s + 0.6 and r.s < e1 - 0.6 then
				return crash("gap")
			end
		elseif q.k == "hammer" or q.k == "wheel" then
			if math.abs(r.s - q.s) < Track.HALF + 0.5 and (Track.stamp(q, r.t)) < Track.HIT then
				return crash(q.k)
			end
		elseif q.k == "bend" then
			if r.s > q.s and r.s < e1 and r.v > (q.max :: number) then
				bend = true
			end
		elseif q.k == "vein" then
			if r.s > q.s and r.s < e1 and r.v < Track.DIG_SPEED and not r.got[q.id :: string] then
				digging = true
				r.dig += dt / Track.DIG_TIME
				if r.dig >= 1 then
					r.dig = 0
					r.got[q.id :: string] = true
					table.insert(out, { "vein", q.id :: string })
				end
			end
		elseif q.k == "split" then
			if before < q.s and r.s >= q.s and r.pick ~= (r.split[q.id :: string] or "L") then
				return crash("fall")
			end
		elseif before < q.s and r.s >= q.s then
			if q.k == "lamp" then
				r.check = { edge = r.edge, s = q.s }
				table.insert(out, { "lamp" })
			else
				table.insert(out, { q.k })
			end
		end
	end
	if not digging then
		r.dig = math.max(0, r.dig - dt)
	end
	r.wild = if bend then r.wild + dt else math.max(0, r.wild - dt * 2)
	if r.wild > 0.5 then
		return crash("bend")
	end
	if r.chase then
		-- (It never drops too far back to be heard, and catches a cart that dawdles.)
		r.chase = math.max(r.chase + Track.CHASE.speed * dt, r.s - Track.CHASE.lead)
		if r.chase > r.s then
			return crash("caught")
		end
	end
	if r.s >= e.len then
		if e.L then
			local to = if r.pick == "L" then e.L else e.R :: string
			r.edge, r.s = to, r.s - e.len
			table.insert(out, { "fork", to })
		elseif e.next then
			r.edge, r.s = e.next :: string, r.s - e.len
		elseif e.stop == "dead" then
			r.s, r.v, r.mode = e.len, 0, "stop"
			table.insert(out, { "page" })
			return out
		elseif e.stop == "fall" then
			return crash("fall")
		else
			r.s, r.mode = e.len, "stop"
			table.insert(out, { "done" })
			return out
		end
		local now = r.g.edges[r.edge]
		if now.L then
			r.pick = lean(now)
		end
	end
	return out
end
-- Wound back from a dead end.
function Track.winch(r: Ride)
	r.mode, r.v, r.h, r.vy = "winch", 0, 0, 0
end

-- Whether the canary sings for the way the switch lies now: nil with no switch near.
function Track.sings(r: Ride): boolean?
	local e = r.g.edges[r.edge]
	if e.L and r.s > e.len - 90 then
		return r.g.edges[if r.pick == "L" then e.L else e.R :: string].quiet ~= true
	end
	for _, q in e.things do
		if q.k == "split" and r.s < q.s + Track.FORK.from and r.s > q.s - 180 then
			return r.pick == (r.split[q.id :: string] or "L")
		end
	end
	return if e.quiet then false else nil
end

return Track
