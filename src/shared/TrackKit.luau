--!strict
-- Build-your-own race tracks (Kegan's pick, 2026-12-24: "Build it as shown"): the pieces a
-- player snaps together on the Track Lab's grid, how a track is written down and saved, whether
-- it makes a proper lap, and that lap's line for timing (and, later, AI drivers).
--
--   - The grid: 16 x 16 squares, TILE studs each, on a stage of its own far from the map
--     (TrackKit.stage: every player testing gets one, so tracks never touch the towns).
--   - A piece: a kind, the square it starts on (x, z), and a quarter turn (r). Each kind has one or
--     two passes: a way through it from one edge square to another (a cross has two, so a track
--     can cross itself, flat or over a bridge). Kinds marked oneway (the start, the jump) must be
--     driven the way they point.
--   - Heights: ramps lift the road one LEVEL (driven the other way, they drop it). Every piece's
--     height comes from walking the lap from the start, so nobody sets heights by hand.
--   - A track is written as a short string, four letters a piece (TrackKit.encode/decode), with
--     its two name words and its look, so it saves small (server/TrackLab's own store, never in a
--     town save).
--
-- Plain arithmetic: the server (checking and timing), the client (drawing, the builder) and the
-- tests all use it.

local TrackKit = {}

TrackKit.GRID = 16 -- squares a side
TrackKit.TILE = 80 -- studs a square
TrackKit.HALF = 18 -- half the asphalt's width
TrackKit.LEVEL = 16 -- studs a ramp climbs
TrackKit.MAX_LEVEL = 2 -- the highest a road may go
TrackKit.MAX_PIECES = 120
TrackKit.SLOTS = 3 -- tracks a player can keep (3 more for gems: TrackKit.EXTRA_SLOTS)
TrackKit.EXTRA_SLOTS = 3
TrackKit.EXTRA_GEMS = 100
TrackKit.STEP = 4 -- studs between the lap line's points
TrackKit.RADIUS = 30 -- how close a car must pass a checkpoint
TrackKit.CHECK_EVERY = 120 -- studs between checkpoints
TrackKit.FASTEST = 120 -- studs a second: no car laps faster

-- Each tester's stage (TrackKit.stage(i)): far from the map, side by side, a whole grid apart and
-- some, so two never see each other.
TrackKit.STAGE_X = 42000
TrackKit.STAGE_Z = -42000
TrackKit.STAGE_GAP = 1800
TrackKit.STAGES = 24
TrackKit.STAGE_Y = 0 -- the ground's top on every stage

local T = TrackKit.TILE

-- Headings: 0 = +z, 1 = +x, 2 = -z, 3 = -x.
TrackKit.DIR = { [0] = { 0, 1 }, [1] = { 1, 0 }, [2] = { 0, -1 }, [3] = { -1, 0 } }
local DIR = TrackKit.DIR

-- ── The pieces ──────────────────────────────────────────────────────────────────────────────
-- Laid out pointing +z, entering the square (0, 0) through its -z edge. Paths are in studs from
-- the middle of square (0, 0). A segment: { "line", ax, az, bx, bz } or { "arc", cx, cz, r, a0, da }
-- (a0 the start angle, atan2(z, x) from the centre; da the turn, signed).

export type Pass = {
	enter: { number }, -- { cell x, cell z, heading } going in
	exit: { number }, -- { cell x, cell z, heading } coming out
	path: { { any } },
	rise: number, -- levels it climbs, start to end
}

export type Kind = {
	id: string,
	code: string, -- its letter in a saved track
	cells: { { number } },
	passes: { Pass },
	oneway: boolean?,
	scenery: boolean?,
}

local h = T / 2
local SB = 1.25 * T -- an S-bend's two arcs
local SBA = math.atan2(4, 3) -- 53.13 degrees: each arc's turn

local function straightPass(len: number): Pass
	return { enter = { 0, 0, 0 }, exit = { 0, len - 1, 0 }, path = { { "line", 0, -h, 0, (len - 1) * T + h } }, rise = 0 }
end

TrackKit.KINDS = {
	{ id = "start", code = "S", cells = { { 0, 0 } }, passes = { straightPass(1) }, oneway = true },
	{ id = "straight", code = "s", cells = { { 0, 0 } }, passes = { straightPass(1) } },
	{ id = "curve", code = "c", cells = { { 0, 0 } }, passes = { { enter = { 0, 0, 0 }, exit = { 0, 0, 1 }, path = { { "arc", h, -h, h, math.pi, -math.pi / 2 } }, rise = 0 } } },
	{
		id = "wide",
		code = "w",
		cells = { { 0, 0 }, { 1, 0 }, { 0, 1 }, { 1, 1 } },
		passes = { { enter = { 0, 0, 0 }, exit = { 1, 1, 1 }, path = { { "arc", 3 * h, -h, 3 * h, math.pi, -math.pi / 2 } }, rise = 0 } },
	},
	{
		id = "sbendR",
		code = "b",
		cells = { { 0, 0 }, { 1, 0 }, { 0, 1 }, { 1, 1 } },
		passes = { { enter = { 0, 0, 0 }, exit = { 1, 1, 0 }, path = { { "arc", SB, -h, SB, math.pi, -SBA }, { "arc", T - SB, 3 * h, SB, -SBA, SBA } }, rise = 0 } },
	},
	{
		id = "sbendL",
		code = "B",
		cells = { { 0, 0 }, { -1, 0 }, { 0, 1 }, { -1, 1 } },
		passes = { { enter = { 0, 0, 0 }, exit = { -1, 1, 0 }, path = { { "arc", -SB, -h, SB, 0, SBA }, { "arc", SB - T, 3 * h, SB, math.pi + SBA, -SBA } }, rise = 0 } },
	},
	{
		id = "bank",
		code = "k",
		cells = { { 0, 0 }, { 1, 0 }, { 0, 1 }, { 1, 1 } },
		passes = { { enter = { 0, 0, 0 }, exit = { 1, 1, 1 }, path = { { "arc", 3 * h, -h, 3 * h, math.pi, -math.pi / 2 } }, rise = 0 } },
	},
	{ id = "ramp", code = "r", cells = { { 0, 0 } }, passes = { { enter = { 0, 0, 0 }, exit = { 0, 0, 0 }, path = { { "line", 0, -h, 0, h } }, rise = 1 } } },
	{ id = "jump", code = "j", cells = { { 0, 0 }, { 0, 1 } }, passes = { straightPass(2) }, oneway = true },
	{ id = "loop", code = "l", cells = { { 0, 0 }, { 0, 1 } }, passes = { straightPass(2) } },
	{ id = "boost", code = "o", cells = { { 0, 0 } }, passes = { straightPass(1) } },
	{
		id = "cross",
		code = "x",
		cells = { { 0, 0 } },
		passes = {
			straightPass(1),
			{ enter = { 0, 0, 1 }, exit = { 0, 0, 1 }, path = { { "line", -h, 0, h, 0 } }, rise = 0 },
		},
	},
	-- Scenery: one square each, nothing to drive.
	{ id = "stand", code = "T", cells = { { 0, 0 } }, passes = {}, scenery = true },
	{ id = "trees", code = "t", cells = { { 0, 0 } }, passes = {}, scenery = true },
	{ id = "tyres", code = "y", cells = { { 0, 0 } }, passes = {}, scenery = true },
	{ id = "flags", code = "f", cells = { { 0, 0 } }, passes = {}, scenery = true },
	{ id = "lights", code = "L", cells = { { 0, 0 } }, passes = {}, scenery = true },
} :: { Kind }

TrackKit.BY_ID = {} :: { [string]: Kind }
TrackKit.BY_CODE = {} :: { [string]: Kind }
for _, k in TrackKit.KINDS do
	TrackKit.BY_ID[k.id] = k
	TrackKit.BY_CODE[k.code] = k
end

-- The builder's tray, in order (road first, then scenery).
TrackKit.TRAY = { "straight", "curve", "wide", "bank", "sbendR", "sbendL", "ramp", "jump", "loop", "boost", "cross", "start", "stand", "trees", "tyres", "flags", "lights" }

-- The looks a track can have: ground, sky and the trackside's colours (client/TrackStage).
TrackKit.THEMES = { "raceway", "snow", "desert", "neon" }

-- A track's name: one word from each wheel (no typed words, so nothing needs filtering).
TrackKit.WORDS_A = { "Thunder", "Sunset", "Turbo", "Neon", "Frosty", "Dusty", "Rocket", "Golden", "Midnight", "Crazy", "Lucky", "Wild", "Blazing", "Silver", "Coral", "Storm", "Velvet", "Hyper", "Maple", "Cosmic", "Rusty", "Crystal", "Lightning", "Jungle" }
TrackKit.WORDS_B = { "Canyon", "Loop", "Raceway", "Ring", "Speedway", "Circuit", "Valley", "Twister", "Run", "Dash", "Rally", "Summit", "Harbor", "Hills", "Spiral", "Sprint", "Bend", "Park", "Rush", "Ridge", "Drift", "Point", "Grove", "Strip" }

function TrackKit.name(a: number, b: number): string
	local wa = TrackKit.WORDS_A[math.clamp(math.floor(a), 1, #TrackKit.WORDS_A)]
	local wb = TrackKit.WORDS_B[math.clamp(math.floor(b), 1, #TrackKit.WORDS_B)]
	return `{wa} {wb}`
end

-- ── Turning pieces ──────────────────────────────────────────────────────────────────────────

-- A square offset turned r quarter turns (each: +z becomes +x).
function TrackKit.turnCell(cx: number, cz: number, r: number): (number, number)
	for _ = 1, r % 4 do
		cx, cz = cz, -cx
	end
	return cx, cz
end
local turnCell = TrackKit.turnCell

-- A point (studs) turned the same way.
local function turnPoint(x: number, z: number, r: number): (number, number)
	for _ = 1, r % 4 do
		x, z = z, -x
	end
	return x, z
end
TrackKit.turnPoint = turnPoint

export type Piece = { k: string, x: number, z: number, r: number }

-- The squares a placed piece covers.
function TrackKit.cells(p: Piece): { { number } }
	local kind = TrackKit.BY_ID[p.k]
	local out = {}
	if not kind then
		return out
	end
	for _, c in kind.cells do
		local cx, cz = turnCell(c[1], c[2], p.r)
		table.insert(out, { p.x + cx, p.z + cz })
	end
	return out
end

-- The middle of square (x, z), studs from the grid's corner.
function TrackKit.middle(x: number, z: number): (number, number)
	return (x + 0.5) * T, (z + 0.5) * T
end

-- ── Writing a track down ────────────────────────────────────────────────────────────────────

local DIGITS = "0123456789abcdef"

-- "Sxzr" a piece: its kind's letter, its square as two hex digits, its turn.
function TrackKit.encode(pieces: { Piece }): string
	local out = table.create(#pieces)
	for _, p in pieces do
		local kind = TrackKit.BY_ID[p.k]
		if kind then
			table.insert(out, kind.code .. DIGITS:sub(p.x + 1, p.x + 1) .. DIGITS:sub(p.z + 1, p.z + 1) .. tostring(p.r % 4))
		end
	end
	return table.concat(out)
end

-- The pieces back from encode's string; nil if it isn't one.
function TrackKit.decode(s: any): { Piece }?
	if type(s) ~= "string" or #s % 4 ~= 0 or #s > TrackKit.MAX_PIECES * 4 then
		return nil
	end
	local out = {}
	for i = 1, #s, 4 do
		local kind = TrackKit.BY_CODE[s:sub(i, i)]
		local x = DIGITS:find(s:sub(i + 1, i + 1), 1, true)
		local z = DIGITS:find(s:sub(i + 2, i + 2), 1, true)
		local r = tonumber(s:sub(i + 3, i + 3))
		if not kind or not x or not z or not r or r > 3 then
			return nil
		end
		table.insert(out, { k = kind.id, x = x - 1, z = z - 1, r = r })
	end
	return out
end

-- Whether a piece fits: inside the grid and on no other piece's squares (skip: an index to leave
-- out, the piece being moved). occupied: TrackKit.occupancy's map.
function TrackKit.fits(p: Piece, occupied: { [number]: number }, skip: number?): boolean
	for _, c in TrackKit.cells(p) do
		if c[1] < 0 or c[2] < 0 or c[1] >= TrackKit.GRID or c[2] >= TrackKit.GRID then
			return false
		end
		local o = occupied[c[1] * 64 + c[2]]
		if o and o ~= skip then
			return false
		end
	end
	return true
end

-- Square key -> the index of the piece on it.
function TrackKit.occupancy(pieces: { Piece }): { [number]: number }
	local map = {}
	for i, p in pieces do
		for _, c in TrackKit.cells(p) do
			map[c[1] * 64 + c[2]] = i
		end
	end
	return map
end

-- Whether a list of pieces is a fair track to keep: known kinds, inside the grid, no overlaps,
-- at most one start, not too many. (A track that isn't a whole lap yet can still be kept.)
function TrackKit.valid(pieces: { Piece }): (boolean, string?)
	if #pieces > TrackKit.MAX_PIECES then
		return false, "too many pieces"
	end
	local starts = 0
	local occupied: { [number]: number } = {}
	for i, p in pieces do
		if not TrackKit.BY_ID[p.k] then
			return false, "unknown piece"
		end
		if not TrackKit.fits(p, occupied) then
			return false, "pieces overlap"
		end
		for _, c in TrackKit.cells(p) do
			occupied[c[1] * 64 + c[2]] = i
		end
		if p.k == "start" then
			starts += 1
		end
	end
	if starts > 1 then
		return false, "two starts"
	end
	return true
end

-- ── Walking the lap ─────────────────────────────────────────────────────────────────────────

export type Step = {
	piece: number, -- index in the pieces list
	pass: number,
	back: boolean, -- driven against the way it's laid out
	level: number, -- the road's height going in (levels)
	rise: number, -- levels it climbs going this way
}

export type Walk = {
	closed: boolean, -- a whole lap, back to the start at its own height
	steps: { Step },
	levels: { [number]: number }, -- piece index -> its height (levels); a cross's lower pass
	upper: { [number]: number }, -- a cross whose second pass runs higher: that pass's height
	loose: { [number]: boolean }, -- road pieces the lap never reaches
	open: { x: number, z: number, heading: number }?, -- where the road runs out (the square it runs into)
	problem: string?, -- "start", "open", "height", "loose", "wrongway", "self"
}

-- Where a placed piece's pass goes in or comes out: square x, z and heading.
local function placedEnd(p: Piece, e: { number }): (number, number, number)
	local cx, cz = turnCell(e[1], e[2], p.r)
	return p.x + cx, p.z + cz, (e[3] + p.r) % 4
end
TrackKit.placedEnd = placedEnd

-- Walks the lap from the start piece (pieces: the track; it doesn't change them).
function TrackKit.walk(pieces: { Piece }): Walk
	local walk: Walk = { closed = false, steps = {}, levels = {}, upper = {}, loose = {}, open = nil, problem = nil }
	local startIdx = nil
	for i, p in pieces do
		if p.k == "start" then
			startIdx = i
			break
		end
	end
	local occupied = TrackKit.occupancy(pieces)
	if not startIdx then
		walk.problem = "start"
	else
		local sp = pieces[startIdx]
		local sx, sz, sh = placedEnd(sp, TrackKit.BY_ID.start.passes[1].enter)
		local x, z, heading, level = sx, sz, sh, 0
		local used: { [string]: boolean } = {}
		local guard = 0
		while guard < 600 do
			guard += 1
			local idx = occupied[x * 64 + z]
			if not idx or x < 0 or z < 0 or x >= TrackKit.GRID or z >= TrackKit.GRID then
				walk.open = { x = x, z = z, heading = heading }
				walk.problem = "open"
				break
			end
			local p = pieces[idx]
			local kind = TrackKit.BY_ID[p.k]
			local found, back = nil, false
			for pi, pass in kind.passes do
				local ex, ez, eh = placedEnd(p, pass.enter)
				if ex == x and ez == z and eh == heading then
					found, back = pi, false
					break
				end
				local ox, oz, oh = placedEnd(p, pass.exit)
				if ox == x and oz == z and (oh + 2) % 4 == heading then
					found, back = pi, true
					break
				end
			end
			if not found then
				walk.open = { x = x, z = z, heading = heading }
				walk.problem = if #kind.passes > 0 then "open" else "open"
				break
			end
			if back and kind.oneway then
				walk.open = { x = x, z = z, heading = heading }
				walk.problem = "wrongway"
				break
			end
			local key = `{idx}:{found}`
			if used[key] then
				if idx == startIdx and found == 1 and not back then
					if level == 0 then
						walk.closed = true
					else
						walk.problem = "height"
					end
				else
					walk.problem = "self"
				end
				break
			end
			used[key] = true
			local pass = kind.passes[found]
			local rise = if back then -pass.rise else pass.rise
			table.insert(walk.steps, { piece = idx, pass = found, back = back, level = level, rise = rise })
			-- A piece's height is its lower pass's; a cross's other pass, if higher, is a bridge.
			local lowAt = math.min(level, level + rise)
			if kind.id == "cross" and walk.levels[idx] ~= nil then
				local other = walk.levels[idx] :: number
				if level > other then
					walk.upper[idx] = level
				elseif level < other then
					walk.upper[idx] = other
					walk.levels[idx] = level
				end
			else
				walk.levels[idx] = lowAt
			end
			level += rise
			if level < 0 or level > TrackKit.MAX_LEVEL then
				walk.problem = "height"
				break
			end
			local ox, oz, oh
			if back then
				local ex, ez, eh = placedEnd(p, pass.enter)
				ox, oz, oh = ex, ez, (eh + 2) % 4
			else
				ox, oz, oh = placedEnd(p, pass.exit)
			end
			x, z, heading = ox + DIR[oh][1], oz + DIR[oh][2], oh
		end
	end
	-- Road the lap never reaches.
	local reached: { [number]: boolean } = {}
	for _, st in walk.steps do
		reached[st.piece] = true
	end
	for i, p in pieces do
		local kind = TrackKit.BY_ID[p.k]
		if kind and not kind.scenery and not reached[i] then
			walk.loose[i] = true
		end
	end
	if walk.closed and next(walk.loose) ~= nil then
		walk.problem = "loose"
	end
	return walk
end

-- Whether the pieces make a track that can be raced: a whole lap and nothing loose.
function TrackKit.raceable(pieces: { Piece }): boolean
	local w = TrackKit.walk(pieces)
	return w.closed and w.problem == nil
end

-- ── The lap's line ──────────────────────────────────────────────────────────────────────────

export type Point = { x: number, y: number, z: number, s: number, dx: number, dz: number, r: number, kind: string, piece: number, a: number, total: number, level: number }

-- A pass's path in grid studs, the way it's driven: segments turned and moved to its piece's
-- square, reversed when driven backwards.
local function placedPath(p: Piece, pass: Pass, back: boolean): { { any } }
	local mx, mz = TrackKit.middle(p.x, p.z)
	local out = {}
	for _, seg in pass.path do
		if seg[1] == "line" then
			local ax, az = turnPoint(seg[2], seg[3], p.r)
			local bx, bz = turnPoint(seg[4], seg[5], p.r)
			table.insert(out, { "line", mx + ax, mz + az, mx + bx, mz + bz })
		else
			local cx, cz = turnPoint(seg[2], seg[3], p.r)
			table.insert(out, { "arc", mx + cx, mz + cz, seg[4], seg[5] - (p.r % 4) * math.pi / 2, seg[6] })
		end
	end
	if back then
		local rev = {}
		for i = #out, 1, -1 do
			local seg = out[i]
			if seg[1] == "line" then
				table.insert(rev, { "line", seg[4], seg[5], seg[2], seg[3] })
			else
				table.insert(rev, { "arc", seg[2], seg[3], seg[4], seg[5] + seg[6], -seg[6] })
			end
		end
		out = rev
	end
	return out
end
TrackKit.placedPath = placedPath

local function segLength(seg: { any }): number
	if seg[1] == "line" then
		return math.sqrt((seg[4] - seg[2]) ^ 2 + (seg[5] - seg[3]) ^ 2)
	end
	return math.abs(seg[6]) * seg[4]
end

-- A point f (0..1) along a segment: x, z, dx, dz.
local function segAt(seg: { any }, f: number): (number, number, number, number)
	if seg[1] == "line" then
		local len = math.max(segLength(seg), 1e-6)
		return seg[2] + (seg[4] - seg[2]) * f, seg[3] + (seg[5] - seg[3]) * f, (seg[4] - seg[2]) / len, (seg[5] - seg[3]) / len
	end
	local a = seg[5] + seg[6] * f
	local sgn = if seg[6] >= 0 then 1 else -1
	return seg[2] + seg[4] * math.cos(a), seg[3] + seg[4] * math.sin(a), -math.sin(a) * sgn, math.cos(a) * sgn
end
TrackKit.segAt = segAt

export type Line = {
	points: { Point },
	length: number,
	startS: number, -- where the start line is (studs round from the first point)
	buckets: { [number]: { number } },
}

local CELL = 64
local REACH = 120
local function bucketKey(cx: number, cz: number): number
	return (cx + 1000) * 4096 + (cz + 1000)
end

-- The lap's middle line from a closed walk, a point every STEP studs, from the start piece's
-- back edge: grid studs (x, z), the road's top over the stage's ground (y), heading, and the
-- bend's radius (huge on a straight).
function TrackKit.line(pieces: { Piece }, walk: Walk): Line
	local raw: { Point } = {}
	local s = 0
	for _, st in walk.steps do
		local p = pieces[st.piece]
		local kind = TrackKit.BY_ID[p.k]
		local segs = placedPath(p, kind.passes[st.pass], st.back)
		local total = 0
		for _, seg in segs do
			total += segLength(seg)
		end
		local done = 0
		for _, seg in segs do
			local len = segLength(seg)
			local n = math.max(1, math.ceil(len / TrackKit.STEP))
			for i = 0, n - 1 do
				local f = i / n
				local x, z, dx, dz = segAt(seg, f)
				local along = (done + len * f) / math.max(total, 1e-6)
				local y = (st.level + st.rise * along) * TrackKit.LEVEL
				table.insert(raw, { x = x, y = y, z = z, s = s, dx = dx, dz = dz, r = if seg[1] == "arc" then seg[4] else math.huge, kind = kind.id, piece = st.piece, a = done + len * f, total = total, level = st.level })
				s += len / n
			end
			done += len
		end
	end
	local line: Line = { points = raw, length = s, startS = 0, buckets = {} }
	-- The start line: the start square's far edge, a little short of it.
	line.startS = math.max(0, T - 10)
	for i = 1, #raw do
		local a, b = raw[i], raw[i % #raw + 1]
		for cx = math.floor((math.min(a.x, b.x) - REACH) / CELL), math.floor((math.max(a.x, b.x) + REACH) / CELL) do
			for cz = math.floor((math.min(a.z, b.z) - REACH) / CELL), math.floor((math.max(a.z, b.z) + REACH) / CELL) do
				local k = bucketKey(cx, cz)
				local list = line.buckets[k]
				if not list then
					list = {}
					line.buckets[k] = list
				end
				table.insert(list, i)
			end
		end
	end
	return line
end

-- The point s studs on from the start line (wrapping): x, y, z, dx, dz, bend radius.
function TrackKit.at(line: Line, s: number): (number, number, number, number, number, number, string)
	local pts = line.points
	local L = line.length
	local u = (line.startS + s) % L
	local i = math.clamp(math.floor(u / L * #pts) + 1, 1, #pts)
	while i > 1 and pts[i].s > u do
		i -= 1
	end
	while i < #pts and pts[i + 1].s <= u do
		i += 1
	end
	local a, b = pts[i], pts[i % #pts + 1]
	local sb = if i == #pts then L else b.s
	local f = math.clamp((u - a.s) / math.max(sb - a.s, 1e-6), 0, 1)
	local dx, dz = a.dx + (b.dx - a.dx) * f, a.dz + (b.dz - a.dz) * f
	local m = math.max(math.sqrt(dx * dx + dz * dz), 1e-6)
	return a.x + (b.x - a.x) * f, a.y + (b.y - a.y) * f, a.z + (b.z - a.z) * f, dx / m, dz / m, a.r, a.kind
end

-- Where a car `lane` studs right of the middle is, s studs on from the start line, riding the
-- road as it is drawn: up the jump's kicker, through the air over its gap to the landing, round
-- a loop (the AI drivers' cars, client/LapRun). Grid studs; feet, the way it faces, its up.
-- (Round a loop the piece's two squares are driven a little faster than the line, so the full
-- circle fits in: LOOP_WINDOW studs of line either side of the foot are the circle.)
TrackKit.LOOP_WINDOW = 54
function TrackKit.pose(line: Line, s: number, lane: number): ({ number }, { number }, { number })
	local x, y, z, dx, dz, _, kind = TrackKit.at(line, s)
	local pts = line.points
	local u = (line.startS + s) % line.length
	local i = math.clamp(math.floor(u / line.length * #pts) + 1, 1, #pts)
	while i > 1 and pts[i].s > u do
		i -= 1
	end
	while i < #pts and pts[i + 1].s <= u do
		i += 1
	end
	local pt = pts[i]
	local along = pt.a + (u - pt.s)
	local sx, sz = -dz, dx
	local px, pz = x + sx * lane, z + sz * lane
	if kind == "jump" then
		local J = TrackKit.JUMP
		local land = J.crest + 10
		local function h(a: number): number
			if a > J.lip and a < land then
				local f = (a - J.lip) / (land - J.lip)
				return J.top + (TrackKit.jumpHeight(land) - J.top) * f + 4 * 9 * f * (1 - f)
			end
			return TrackKit.jumpHeight(a)
		end
		local y0, y1 = h(along - 1), h(along + 1)
		local fy = (y1 - y0) / 2
		local m = math.sqrt(1 + fy * fy)
		return { px, y + h(along), pz }, { dx / m, fy / m, dz / m }, { -dx * fy / m, 1 / m, -dz * fy / m }
	elseif kind == "loop" then
		local mid = pt.total / 2
		local w = TrackKit.LOOP_WINDOW
		local r = TrackKit.LOOP_R
		local k = mid / (mid - w) -- the straights' stretch, so the circle fits between them
		if along >= mid - w and along <= mid + w then
			local t = 2 * math.pi * (along - (mid - w)) / (2 * w)
			local back = along - mid -- studs from the foot along the line (the car's own spot)
			local fx, fz = px - dx * back, pz - dz * back
			local fwd, up = r * math.sin(t), r - r * math.cos(t)
			local ct, st = math.cos(t), math.sin(t)
			return { fx + dx * fwd, y + up, fz + dz * fwd }, { dx * ct, st, dz * ct }, { -dx * st, ct, -dz * st }
		end
		local off = if along < mid - w then (along - (mid - w)) * k - (along - mid) else (along - (mid + w)) * k - (along - mid)
		return { px + dx * off, y, pz + dz * off }, { dx, 0, dz }, { 0, 1, 0 }
	end
	-- Up or down a ramp: the slope from the line's own heights.
	local _, ya = TrackKit.at(line, s - 2)
	local _, yb = TrackKit.at(line, s + 2)
	local fy = (yb - ya) / 4
	local m = math.sqrt(1 + fy * fy)
	return { px, y, pz }, { dx / m, fy / m, dz / m }, { -dx * fy / m, 1 / m, -dz * fy / m }
end

-- The nearest point of the line to grid studs (x, y, z): how far (flat), studs on from the start
-- line, the side (+1 right of the way cars go). y picks the right road where one crosses over
-- another. huge, nil, 0 when far from the road.
function TrackKit.nearest(line: Line, x: number, y: number?, z: number): (number, number?, number)
	local list = line.buckets[bucketKey(math.floor(x / CELL), math.floor(z / CELL))]
	if not list then
		return math.huge, nil, 0
	end
	local pts = line.points
	local L = line.length
	local best, bestS, bestSide = math.huge, nil, 0
	for _, i in list do
		local a, b = pts[i], pts[i % #pts + 1]
		if y and math.abs(y - (a.y + b.y) / 2) > TrackKit.LEVEL * 0.6 then
			continue
		end
		local vx, vz = b.x - a.x, b.z - a.z
		local len2 = vx * vx + vz * vz
		local t = if len2 > 0 then math.clamp(((x - a.x) * vx + (z - a.z) * vz) / len2, 0, 1) else 0
		local px, pz = a.x + vx * t, a.z + vz * t
		local d = math.sqrt((x - px) ^ 2 + (z - pz) ^ 2)
		if d < best then
			best = d
			local sb = if i == #pts then L else b.s
			bestS = ((a.s + (sb - a.s) * t) - line.startS) % L
			local side = (x - px) * -vz + (z - pz) * vx
			bestSide = if side >= 0 then 1 else -1
		end
	end
	if best > REACH then
		return math.huge, nil, 0
	end
	return best, bestS, bestSide
end

-- Checkpoints round the lap, about every CHECK_EVERY studs, the last on the start line, `laps`
-- laps of them: { x, y, z, dx, dz } in grid studs. None sits on a loop or a jump (the car is up in
-- the air there, nowhere near the road's height): those move on past it.
function TrackKit.checkpoints(line: Line, laps: number?): { any }
	local per = math.max(4, math.floor(line.length / TrackKit.CHECK_EVERY + 0.5))
	local out = {}
	for _ = 1, laps or 1 do
		for i = 1, per do
			local s = line.length * i / per
			local x, y, z, dx, dz, _, kind = TrackKit.at(line, s)
			local tries = 0
			while i < per and (kind == "loop" or kind == "jump") and tries < 200 do
				s += TrackKit.STEP
				tries += 1
				x, y, z, dx, dz, _, kind = TrackKit.at(line, s)
			end
			table.insert(out, { x = x, y = y, z = z, dx = dx, dz = dz })
		end
	end
	return out
end

-- The start grid (six cars, two by two behind the line), grid studs and heading.
function TrackKit.grid(line: Line): { { x: number, y: number, z: number, dx: number, dz: number } }
	local out = {}
	for row = 0, 2 do
		for col = 0, 1 do
			local back = 12 + row * 20 + col * 8
			local x, y, z, dx, dz = TrackKit.at(line, -back)
			local side = if col == 0 then -8 else 8
			table.insert(out, { x = x - dz * side, y = y, z = z + dx * side, dx = dx, dz = dz })
		end
	end
	return out
end

-- The quickest a lap of it could be driven (s): no car goes faster than FASTEST.
function TrackKit.minLap(line: Line): number
	return line.length / TrackKit.FASTEST
end


-- ── Placing pieces so they join up ─────────────────────────────────────────────────────────

-- Every pass end of a placed piece, pointing out of it: square x, z and the heading out through
-- its edge. (A pass's enter end points out backwards.)
function TrackKit.pieceEnds(p: Piece): { { number } }
	local kind = TrackKit.BY_ID[p.k]
	local out = {}
	if not kind then
		return out
	end
	for _, pass in kind.passes do
		local ex, ez, eh = placedEnd(p, pass.enter)
		table.insert(out, { ex, ez, (eh + 2) % 4 })
		local ox, oz, oh = placedEnd(p, pass.exit)
		table.insert(out, { ox, oz, oh })
	end
	return out
end

-- Whether a piece's end (x, z, out heading) meets another piece's end across that edge.
local function joined(pieces: { Piece }, occupied: { [number]: number }, x: number, z: number, h: number): boolean
	local nx, nz = x + DIR[h][1], z + DIR[h][2]
	local idx = occupied[nx * 64 + nz]
	if not idx then
		return false
	end
	for _, e in TrackKit.pieceEnds(pieces[idx]) do
		if e[1] == nx and e[2] == nz and e[3] == (h + 2) % 4 then
			return true
		end
	end
	return false
end

-- Ends of road that run into nothing: { x, z, heading } (the square the end is on, pointing out).
function TrackKit.openEnds(pieces: { Piece }): { { number } }
	local occupied = TrackKit.occupancy(pieces)
	local out = {}
	for _, p in pieces do
		for _, e in TrackKit.pieceEnds(p) do
			if not joined(pieces, occupied, e[1], e[2], e[3]) then
				table.insert(out, e)
			end
		end
	end
	return out
end

-- The ways a piece of this kind can go down with one of its squares on (x, z): every turn and
-- every end of it there, those that join the most road first (then the rest, so the rotate button
-- still reaches every turn). Each: { piece, joins }.
function TrackKit.placements(pieces: { Piece }, kindId: string, x: number, z: number, skip: number?): { { piece: Piece, joins: number, reach: number? } }
	local kind = TrackKit.BY_ID[kindId]
	local out = {}
	if not kind then
		return out
	end
	local occupied = TrackKit.occupancy(pieces)
	local seen: { [string]: boolean } = {}
	local function try(p: Piece)
		local key = `{p.x},{p.z},{p.r}`
		if seen[key] or not TrackKit.fits(p, occupied, skip) then
			return
		end
		seen[key] = true
		local joins = 0
		for _, e in TrackKit.pieceEnds(p) do
			if joined(pieces, occupied, e[1], e[2], e[3]) then
				joins += 1
			end
		end
		table.insert(out, { piece = p, joins = joins, reach = 0 })
	end
	-- Each of its ends on the square, each turn; then each of its squares on it, each turn.
	for r = 0, 3 do
		for _, pass in kind.passes do
			for _, e in { pass.enter, pass.exit } do
				local cx, cz = turnCell(e[1], e[2], r)
				try({ k = kindId, x = x - cx, z = z - cz, r = r })
			end
		end
	end
	for r = 0, 3 do
		for _, cell in kind.cells do
			local cx, cz = turnCell(cell[1], cell[2], r)
			try({ k = kindId, x = x - cx, z = z - cz, r = r })
		end
	end
	-- Most joins first; among equals, the one that lets the lap run on furthest from the start
	-- (so a jump or the start goes down pointing on round the lap, not against it).
	for _, o in out do
		local test = table.clone(pieces)
		if skip then
			test[skip] = o.piece
		else
			table.insert(test, o.piece)
		end
		local w = TrackKit.walk(test)
		o.reach = #w.steps + (if w.closed then 1000 else 0)
	end
	table.sort(out, function(a, b)
		if a.joins ~= b.joins then
			return a.joins > b.joins
		end
		return (a.reach or 0) > (b.reach or 0)
	end)
	return out
end

-- A turtle that lays pieces one after another from (x, z) heading h (tests, previews, samples):
--   local t = TrackKit.turtle(x, z, h); t.go("straight"); t.go("curve", true) ...
-- go(kind, other): lays it on from where the road is, the way it's laid out, or with other = true
-- driven backwards (a curve turning the other way, an S-bend the other way...). Returns pieces.
function TrackKit.turtle(x: number, z: number, h: number): any
	local pieces: { Piece } = {}
	local t = {}
	function t.go(kindId: string, other: boolean?): any
		local kind = TrackKit.BY_ID[kindId]
		local pass = kind.passes[1]
		if not other then
			local r = (h - pass.enter[3]) % 4
			local cx, cz = turnCell(pass.enter[1], pass.enter[2], r)
			local p = { k = kindId, x = x - cx, z = z - cz, r = r }
			table.insert(pieces, p)
			local ox, oz, oh = placedEnd(p, pass.exit)
			x, z, h = ox + DIR[oh][1], oz + DIR[oh][2], oh
		else
			local r = (h - pass.exit[3] - 2) % 4
			local cx, cz = turnCell(pass.exit[1], pass.exit[2], r)
			local p = { k = kindId, x = x - cx, z = z - cz, r = r }
			table.insert(pieces, p)
			local ex, ez, eh = placedEnd(p, pass.enter)
			local oh = (eh + 2) % 4
			x, z, h = ex + DIR[oh][1], ez + DIR[oh][2], oh
		end
		return t
	end
	function t.add(p: Piece): any
		table.insert(pieces, p)
		return t
	end
	function t.pieces(): { Piece }
		return pieces
	end
	function t.at(): (number, number, number)
		return x, z, h
	end
	return t
end

-- ── Stunts ──────────────────────────────────────────────────────────────────────────────────

-- The jump, along its pass (studs from the start of its first square, 0..2 TILE): a run-up, the
-- kicker up to KICK_TOP at its lip, a gap, then a mound (its back face gentle, so a car that falls
-- short drives up and over) and the landing slope down to the road.
TrackKit.JUMP = { lip0 = 40, lip = 72, gap = 112, crest = 126, land = 160, top = 7 }

-- The road's height over the jump's own level at `along` studs into it (0 in the gap).
function TrackKit.jumpHeight(along: number): number
	local J = TrackKit.JUMP
	if along <= J.lip0 or along >= J.land then
		return 0
	elseif along <= J.lip then
		return J.top * (along - J.lip0) / (J.lip - J.lip0)
	elseif along <= J.gap then
		return 0
	elseif along <= J.crest then
		return J.top * (along - J.gap) / (J.crest - J.gap)
	end
	return J.top * (J.land - along) / (J.land - J.crest)
end

-- The throw off the jump's lip: how fast up (studs a second) at a speed along the ground, so the
-- car comes down on the landing slope (aiming just past the crest) under gravity g.
function TrackKit.jumpThrow(speed: number, g: number, from: number?): number
	local J = TrackKit.JUMP
	local land = J.crest + 10
	-- (From where the car really left the ramp: a slow car can leave it short of the lip.)
	local at = math.clamp(from or J.lip, J.lip0, J.lip)
	local t = (land - at) / math.max(speed, 1)
	local yLand = TrackKit.jumpHeight(land)
	return (yLand - TrackKit.jumpHeight(at) + 0.5 * g * t * t) / t
end
TrackKit.JUMP_SPEED = { 55, 95 } -- the speed a car leaves the lip at, held to this range

-- The loop: in the middle of its two squares, radius LOOP_R to the wheels, shifting LOOP_SHIFT
-- sideways by the end so the way out misses the way in. Laid out for the way it points: in on the
-- left lane (-LOOP_SHIFT/2 across, seen driving in), out on the right.
TrackKit.LOOP_R = 26
TrackKit.LOOP_SHIFT = 18
TrackKit.LOOP_MIN = 30 -- slower than this and the car won't go round

-- The car's feet round a loop at angle t (0..2 pi), the way it faces and its up, from the foot
-- (x, y, z) heading (fx, fz) with sideways (sx, sz) the way it shifts. Plain { x, y, z } tables.
function TrackKit.loopPoint(x: number, y: number, z: number, fx: number, fz: number, sx: number, sz: number, t: number): ({ number }, { number }, { number })
	local r, shift = TrackKit.LOOP_R, TrackKit.LOOP_SHIFT
	local s = (1 - math.cos(t / 2)) / 2
	local ds = math.sin(t / 2) / 4 * shift
	local along, up = r * math.sin(t), r - r * math.cos(t)
	local feet = { x + fx * along + sx * shift * s, y + up, z + fz * along + sz * shift * s }
	local tx, ty, tz = fx * r * math.cos(t) + sx * ds, r * math.sin(t), fz * r * math.cos(t) + sz * ds
	local tl = math.sqrt(tx * tx + ty * ty + tz * tz)
	return feet, { tx / tl, ty / tl, tz / tl }, { -fx * math.sin(t), math.cos(t), -fz * math.sin(t) }
end

-- A loop piece's foot in grid studs and its heading/sideways (laid out the way it points).
function TrackKit.loopFoot(p: Piece, level: number): (number, number, number, number, number, number, number)
	local mx, mz = TrackKit.middle(p.x, p.z)
	local ax, az = turnPoint(-TrackKit.LOOP_SHIFT / 2, T / 2, p.r)
	local fx, fz = turnPoint(0, 1, p.r)
	local sx, sz = turnPoint(1, 0, p.r)
	return mx + ax, level * TrackKit.LEVEL, mz + az, fx, fz, sx, sz
end

-- ── Ghosts ──────────────────────────────────────────────────────────────────────────────────

-- A clean lap's path as server/TrackLab keeps it ("ms|x,y,z;x,y,z;...", grid studs, a point every
-- `every` seconds from the line) back as { ms, every, points = { { x, y, z } } }, or nil.
function TrackKit.ghostRead(text: any, every: number?): any
	if type(text) ~= "string" then
		return nil
	end
	local ms, rest = string.match(text, "^(%d+)|(.*)$")
	if not ms then
		return nil
	end
	local pts = {}
	for x, y, z in string.gmatch(rest, "(-?[%d%.]+),(-?[%d%.]+),(-?[%d%.]+)") do
		table.insert(pts, { tonumber(x), tonumber(y), tonumber(z) })
	end
	if #pts < 4 then
		return nil
	end
	return { ms = tonumber(ms), every = every or 0.3, points = pts }
end

-- Where a ghost is t seconds into its lap (grid studs) and the way it's heading.
function TrackKit.ghostAt(g: any, t: number): ({ number }, { number })
	local pts = g.points
	local k = math.clamp(t / g.every, 0, #pts - 1)
	local i = math.floor(k)
	local f = k - i
	local a, b = pts[i + 1], pts[math.min(i + 2, #pts)]
	local p = { a[1] + (b[1] - a[1]) * f, a[2] + (b[2] - a[2]) * f, a[3] + (b[3] - a[3]) * f }
	local c = pts[math.min(i + 3, #pts)]
	local d = { c[1] - a[1], c[2] - a[2], c[3] - a[3] }
	local m = math.sqrt(d[1] ^ 2 + d[2] ^ 2 + d[3] ^ 2)
	if m < 1e-3 then
		return p, { 0, 0, 1 }
	end
	return p, { d[1] / m, d[2] / m, d[3] / m }
end

-- ── Stages ──────────────────────────────────────────────────────────────────────────────────

-- Stage i's corner (the grid's (0, 0) corner) in the world.
function TrackKit.stage(i: number): (number, number, number)
	return TrackKit.STAGE_X + (i - 1) * TrackKit.STAGE_GAP, TrackKit.STAGE_Y, TrackKit.STAGE_Z
end

-- Which stage a world point is on (or near), or nil.
function TrackKit.stageAt(x: number, z: number): number?
	local size = TrackKit.GRID * T
	local i = math.floor((x - TrackKit.STAGE_X + (TrackKit.STAGE_GAP - size) / 2) / TrackKit.STAGE_GAP) + 1
	if i < 1 or i > TrackKit.STAGES then
		return nil
	end
	local ox, _, oz = TrackKit.stage(i)
	local m = (TrackKit.STAGE_GAP - size) / 2
	if x < ox - m or x > ox + size + m or z < oz - m or z > oz + size + m then
		return nil
	end
	return i
end

-- Whether a world point is anywhere out on the stages (so the land's fall catcher leaves it be).
function TrackKit.onStages(x: number, z: number): boolean
	return x > TrackKit.STAGE_X - 1000 and x < TrackKit.STAGE_X + TrackKit.STAGES * TrackKit.STAGE_GAP + 1000 and math.abs(z - (TrackKit.STAGE_Z + TrackKit.GRID * T / 2)) < 2500
end

-- ── A short sample track (the builder starts a new slot with it: a lap to change, not a blank) ──

-- A plain oval round the middle of the grid: the start on the bottom straight heading +x, round
-- anticlockwise seen from above (+x right, +z up).
function TrackKit.sample(): { Piece }
	local p: { Piece } = {}
	local function add(k: string, x: number, z: number, r: number)
		table.insert(p, { k = k, x = x, z = z, r = r })
	end
	add("start", 6, 5, 1)
	for x = 7, 9 do
		add("straight", x, 5, 1)
	end
	add("curve", 10, 5, 2)
	for z = 6, 8 do
		add("straight", 10, z, 0)
	end
	add("curve", 10, 9, 1)
	for x = 6, 9 do
		add("straight", x, 9, 1)
	end
	add("curve", 5, 9, 0)
	for z = 6, 8 do
		add("straight", 5, z, 0)
	end
	add("curve", 5, 5, 3)
	return p
end

return TrackKit
