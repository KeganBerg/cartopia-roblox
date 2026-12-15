--!strict
-- Meridian Arena: the Meridian Meteors' basketball arena downtown, on the block across Meridian
-- Ave from the Cartopia Raceway (Kegan, 2026-12-15: "a basketball stadium downtown ... fans,
-- jumbotron, bowl stadium, inner snack bar, concessions"). The Town League's games
-- (shared/HoopsLeague, shared/HoopsSim) are played here, one every in-game day.
--
-- The building, inside out (arena space: x across the court, z along it, y up from the event
-- floor's top, which is the ground floor everywhere inside; the court's middle at 0):
--   - the court (shared/HoopsSim's real sizes), benches and the scorer's table on its -x side,
--     courtside seats on the +x side, the baskets' stanchions behind the baselines
--   - the lower bowl: LOWER rows rising from the event floor all the way round (a rounded
--     rectangle), aisles up it, the vomitories (tunnels) through it out to the concourse, the
--     teams' tunnels in its two -x corners
--   - the concourse at street level, round under the bowl's back rows: concession stands, the
--     Sixth Man snack bar, the team store, restrooms, TVs; the main doors on the +x side
--   - the upper bowl over the concourse (scenery: no way up), the roof and its catwalks, the
--     jumbotron hung over centre court
-- The front (+x) faces Meridian Ave across a plaza: the marquee, the entrance canopy.
--
-- Plain arithmetic (no Roblox calls): shared/Metro (the block it takes), the server (seats), the
-- client (client/Arena draws it), the tests and the preview tools all use it.

local env = (getfenv(1) :: any)
local function shared(name: string): any
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end
local Sim = shared("HoopsSim")

local Arena = {}

Arena.NAME = "Meridian Arena"
-- Its block in Meridian (shared/Metro): between avenue lines U_LINES[I], [I + 1] and street lines
-- V_LINES[J], [J + 1]. Metro.LANDMARKS keeps towers and lots off it (by "<u line>,<j>").
Arena.I, Arena.J = 9, 5
Arena.KEY = "-380,5"
Arena.YAW = -3 * math.pi / 4 -- shared/Metro.YAW
Arena.STREET_Y = 21 -- shared/Metro.Y
Arena.BLOCK_U, Arena.BLOCK_V = -190, 11130 -- the block's middle (u, v)
-- The court's middle in the city (set back from the avenue: the plaza's in front).
Arena.U, Arena.V = -208, 11130
-- The event floor's top: a step up from the block's cobbles (the street + 0.4).
Arena.FLOOR = Arena.STREET_Y + 1
Arena.COURT_TOP = 0.25 -- the court's boards over the floor (arena space)
Arena.LOTS = 163 -- the block's middle to its sidewalk (shared/Metro LOTS)

local COS, SIN = math.cos(Arena.YAW), math.sin(Arena.YAW)

-- Arena space (x, z) to the world (x, z), and back. (x runs along the city's u, z along v.)
function Arena.toWorld(x: number, z: number): (number, number)
	local u, v = Arena.U + x, Arena.V + z
	return u * COS + v * SIN, -u * SIN + v * COS
end
function Arena.toLocal(wx: number, wz: number): (number, number)
	local u, v = wx * COS - wz * SIN, wx * SIN + wz * COS
	return u - Arena.U, v - Arena.V
end
-- What client/Arena multiplies its pieces by: { x, y, z, yaw } (arena space's origin in the world).
Arena.PLACE = (function()
	local x, z = Arena.toWorld(0, 0)
	return { x = x, y = Arena.FLOOR, z = z, yaw = Arena.YAW }
end)()

-- ---- The bowl ----------------------------------------------------------------------------------

-- The event floor: a rounded rectangle (half sizes, corner radius). The lower bowl's first row
-- stands on its edge; every ring outward is this one grown by d.
Arena.HX, Arena.HZ, Arena.RC = 34, 56, 14
Arena.LOWER = 12 -- rows
Arena.TREAD = 2.8 -- each row's depth
Arena.RISE = 1.35 -- and step up
Arena.ROW1 = 1.4 -- the first row's top over the floor
Arena.FRONT = 3.6 -- the wall in front of the first row (its LED ribbon board), over the floor
Arena.UPPER = 7
Arena.UP_RISE = 1.85
Arena.UP_D = Arena.LOWER * Arena.TREAD + 2.6 -- where the upper bowl's first row is (out from the floor's edge)
Arena.UP_Y = 21.4 -- its first row's top
Arena.CONCOURSE_D = 7 * Arena.TREAD -- the concourse runs from under row 8 out
Arena.CEILING = Arena.ROW1 + 7 * Arena.RISE - 0.8 -- the concourse's ceiling under the bowl
Arena.OUTER = Arena.UP_D + Arena.UPPER * Arena.TREAD + 1.2 -- the outer wall (d)
Arena.ROOF = 46 -- the roof's underside over the bowl's back
Arena.TOP = 58 -- the roof's crown outside
Arena.SEAT = 2.1 -- seat spacing along a row

-- The outline d out from the floor's edge: { x, z, nx, nz, s } points every ~`step` round it
-- (s: distance round from the +x side's middle, anticlockwise seen from above), the outward
-- normal at each.
export type Pt = { x: number, z: number, nx: number, nz: number, s: number }
function Arena.ring(d: number, step: number): { Pt }
	local hx, hz, r = Arena.HX - Arena.RC, Arena.HZ - Arena.RC, Arena.RC + d
	local out: { Pt } = {}
	-- Four straights and four quarter circles, in order from the +x side's middle.
	local segs = {
		{ "line", hx + r, 0, 0, 1, hz }, -- +x side, z from 0 up to hz (half), then later the other half
	}
	local s = 0
	local function add(x: number, z: number, nx: number, nz: number)
		table.insert(out, { x = x, z = z, nx = nx, nz = nz, s = s })
	end
	local function line(x0: number, z0: number, x1: number, z1: number, nx: number, nz: number)
		local L = math.sqrt((x1 - x0) ^ 2 + (z1 - z0) ^ 2)
		local n = math.max(1, math.floor(L / step + 0.5))
		for k = 0, n - 1 do
			local f = k / n
			add(x0 + (x1 - x0) * f, z0 + (z1 - z0) * f, nx, nz)
			s += L / n
		end
	end
	local function corner(cx: number, cz: number, a0: number)
		local L = r * math.pi / 2
		local n = math.max(2, math.floor(L / step + 0.5))
		for k = 0, n - 1 do
			local a = a0 + (math.pi / 2) * k / n
			add(cx + math.cos(a) * r, cz + math.sin(a) * r, math.cos(a), math.sin(a))
			s += L / n
		end
	end
	local _ = segs
	line(hx + r, 0, hx + r, hz, 1, 0)
	corner(hx, hz, 0)
	line(hx, hz + r, -hx, hz + r, 0, 1)
	corner(-hx, hz, math.pi / 2)
	line(-hx - r, hz, -hx - r, -hz, -1, 0)
	corner(-hx, -hz, math.pi)
	line(-hx, -hz - r, hx, -hz - r, 0, -1)
	corner(hx, -hz, 3 * math.pi / 2)
	line(hx + r, -hz, hx + r, 0, 1, 0)
	return out
end

-- The outline d out, as its nine pieces from the +x side's middle round (anticlockwise from
-- above): straights { line, x0, z0, x1, z1, nx, nz, len } and quarter circles { arc, cx, cz, a0, r,
-- len }.
export type Piece = { kind: string, x0: number, z0: number, x1: number, z1: number, nx: number, nz: number, cx: number, cz: number, a0: number, r: number, len: number, s0: number }
local pathCache: { [number]: { Piece } } = {}
function Arena.path(d: number): { Piece }
	local key = math.floor(d * 1000 + 0.5)
	local have = pathCache[key]
	if have then
		return have
	end
	local hx, hz, r = Arena.HX - Arena.RC, Arena.HZ - Arena.RC, Arena.RC + d
	local out: { Piece } = {}
	local s = 0
	local function line(x0: number, z0: number, x1: number, z1: number, nx: number, nz: number)
		local len = math.sqrt((x1 - x0) ^ 2 + (z1 - z0) ^ 2)
		table.insert(out, { kind = "line", x0 = x0, z0 = z0, x1 = x1, z1 = z1, nx = nx, nz = nz, cx = 0, cz = 0, a0 = 0, r = r, len = len, s0 = s })
		s += len
	end
	local function arc(cx: number, cz: number, a0: number)
		local len = r * math.pi / 2
		table.insert(out, { kind = "arc", x0 = 0, z0 = 0, x1 = 0, z1 = 0, nx = 0, nz = 0, cx = cx, cz = cz, a0 = a0, r = r, len = len, s0 = s })
		s += len
	end
	line(hx + r, 0, hx + r, hz, 1, 0)
	arc(hx, hz, 0)
	line(hx, hz + r, -hx, hz + r, 0, 1)
	arc(-hx, hz, math.pi / 2)
	line(-hx - r, hz, -hx - r, -hz, -1, 0)
	arc(-hx, -hz, math.pi)
	line(-hx, -hz - r, hx, -hz - r, 0, -1)
	arc(hx, -hz, 3 * math.pi / 2)
	line(hx + r, -hz, hx + r, 0, 1, 0)
	pathCache[key] = out
	return out
end

-- The point s round the outline d out: x, z, the outward normal, the way round (tangent).
function Arena.at(d: number, s: number): (number, number, number, number, number, number)
	local P = Arena.path(d)
	local L = Arena.around(d)
	s = s % L
	local q = P[#P]
	for _, p in P do
		if s < p.s0 + p.len then
			q = p
			break
		end
	end
	local f = s - q.s0
	if q.kind == "line" then
		local t = if q.len > 0 then f / q.len else 0
		local tx, tz = (q.x1 - q.x0) / math.max(1e-6, q.len), (q.z1 - q.z0) / math.max(1e-6, q.len)
		return q.x0 + (q.x1 - q.x0) * t, q.z0 + (q.z1 - q.z0) * t, q.nx, q.nz, tx, tz
	end
	local a = q.a0 + f / q.r
	local nx, nz = math.cos(a), math.sin(a)
	return q.cx + nx * q.r, q.cz + nz * q.r, nx, nz, -nz, nx
end

-- How far round the outline d out the point nearest the ray from the middle through (x, z) is.
function Arena.sOf(d: number, x: number, z: number): number
	local px, pz, nx, nz = Arena.onRing(d, x, z)
	local P = Arena.path(d)
	local best, bd = 0, math.huge
	for _, p in P do
		local s, e
		if p.kind == "line" then
			local tx, tz = (p.x1 - p.x0) / math.max(1e-6, p.len), (p.z1 - p.z0) / math.max(1e-6, p.len)
			local f = math.clamp((px - p.x0) * tx + (pz - p.z0) * tz, 0, p.len)
			local qx, qz = p.x0 + tx * f, p.z0 + tz * f
			e = (qx - px) ^ 2 + (qz - pz) ^ 2
			s = p.s0 + f
		else
			local a = math.atan2(pz - p.cz, px - p.cx)
			local da = (a - p.a0) % (2 * math.pi)
			if da > math.pi / 2 + 0.2 then
				-- (Outside this quarter: measure to its nearer end.)
				da = if da > math.pi + math.pi / 4 then 0 else math.pi / 2
			end
			da = math.clamp(da, 0, math.pi / 2)
			local qx, qz = p.cx + math.cos(p.a0 + da) * p.r, p.cz + math.sin(p.a0 + da) * p.r
			e = (qx - px) ^ 2 + (qz - pz) ^ 2
			s = p.s0 + da * p.r
		end
		if e < bd then
			best, bd = s, e
		end
	end
	local _ = nx + nz
	return best
end

-- The stretches of row `row` (lower bowl; upper: no gaps) round the outline d out, gaps left out:
-- { { s0, s1 } } with 0 <= s0 < s1 <= around(d).
function Arena.runs(d: number, row: number, upper: boolean, kinds: { [string]: boolean }?): { { number } }
	local L = Arena.around(d)
	local cuts: { { number } } = {}
	if not upper then
		for _, g in Arena.GAPS do
			if row <= g.rows and (kinds == nil or kinds[g.kind]) then
				local c = Arena.sOf(d, g.x + g.nx * (d + 1), g.z + g.nz * (d + 1))
				local a, b = c - g.half, c + g.half
				if a < 0 then
					table.insert(cuts, { a + L, L })
					table.insert(cuts, { 0, b })
				elseif b > L then
					table.insert(cuts, { a, L })
					table.insert(cuts, { 0, b - L })
				else
					table.insert(cuts, { a, b })
				end
			end
		end
	end
	table.sort(cuts, function(x: { number }, y: { number }): boolean
		return x[1] < y[1]
	end)
	local out: { { number } } = {}
	local s = 0
	for _, c in cuts do
		if c[1] > s + 0.05 then
			table.insert(out, { s, c[1] })
		end
		s = math.max(s, c[2])
	end
	if s < L - 0.05 then
		table.insert(out, { s, L })
	end
	return out
end

-- Cuts the stretch s0..s1 of the outline d out into pieces no more than `turn` radians round on
-- the curves (straights whole): calls fn(s0, s1) for each.
function Arena.chunks(d: number, s0: number, s1: number, turn: number, fn: (number, number) -> ())
	local P = Arena.path(d)
	for _, p in P do
		local a, b = math.max(s0, p.s0), math.min(s1, p.s0 + p.len)
		if b - a > 0.02 then
			if p.kind == "line" then
				fn(a, b)
			else
				local step = turn * p.r
				local n = math.max(1, math.ceil((b - a) / step - 1e-6))
				for k = 0, n - 1 do
					fn(a + (b - a) * k / n, a + (b - a) * (k + 1) / n)
				end
			end
		end
	end
end

-- How far round the outline at d is (its length).
function Arena.around(d: number): number
	return 2 * (2 * (Arena.HX - Arena.RC) + 2 * (Arena.HZ - Arena.RC)) + 2 * math.pi * (Arena.RC + d)
end

-- The point d out at angle-like position: the outline point nearest the ray from the middle
-- through (x, z) (for placing things on a ring).
function Arena.onRing(d: number, x: number, z: number): (number, number, number, number)
	local hx, hz, r = Arena.HX - Arena.RC, Arena.HZ - Arena.RC, Arena.RC + d
	local cx, cz = math.clamp(x, -hx, hx), math.clamp(z, -hz, hz)
	local dx, dz = x - cx, z - cz
	local L = math.sqrt(dx * dx + dz * dz)
	if L < 1e-6 then
		-- On the inner rectangle's line: push straight out to its nearest side.
		if hx - math.abs(x) < hz - math.abs(z) then
			dx, dz, L = (if x >= 0 then 1 else -1), 0, 1
		else
			dx, dz, L = 0, (if z >= 0 then 1 else -1), 1
		end
	end
	return cx + dx / L * r, cz + dz / L * r, dx / L, dz / L
end

-- How far (x, z) is out past the floor's edge (negative: on the floor).
function Arena.depth(x: number, z: number): number
	local hx, hz = Arena.HX - Arena.RC, Arena.HZ - Arena.RC
	local dx, dz = math.max(0, math.abs(x) - hx), math.max(0, math.abs(z) - hz)
	return math.sqrt(dx * dx + dz * dz) - Arena.RC
end

-- Gaps in the rows: aisles (stairs up the bowl) and the tunnels through it. Positions are given
-- as a point on the floor's edge each (arena space); a gap is the rows within `half` of the line
-- out from it.
export type Gap = { x: number, z: number, nx: number, nz: number, half: number, kind: string, rows: number }
Arena.GAPS = (function(): { Gap }
	local out: { Gap } = {}
	local function at(x: number, z: number, half: number, kind: string, rows: number)
		local px, pz, nx, nz = Arena.onRing(0, x, z)
		table.insert(out, { x = px, z = pz, nx = nx, nz = nz, half = half, kind = kind, rows = rows })
	end
	-- Vomitories: tunnels from the concourse out onto the floor through rows 1..7, an aisle up the
	-- bowl beside each (the rows above step back round its mouth). Two each long side, one each end.
	for _, z in { -24, 24 } do
		at(40, z, 3.2, "vom", 7)
	end
	at(-40, 0, 3.2, "vom", 7)
	at(0, 70, 3.2, "vom", 7)
	at(0, -70, 3.2, "vom", 7)
	-- Aisles: stairs up the whole bowl.
	for _, z in { -48, 0, 48 } do
		at(40, z, 1.4, "aisle", Arena.LOWER)
	end
	for _, z in { -24, 24 } do
		at(-40, z, 1.4, "aisle", Arena.LOWER)
	end
	at(28, 70, 1.4, "aisle", Arena.LOWER)
	at(28, -70, 1.4, "aisle", Arena.LOWER)
	at(-60, 82, 1.4, "aisle", Arena.LOWER)
	at(60, 82, 1.4, "aisle", Arena.LOWER)
	at(-60, -82, 1.4, "aisle", Arena.LOWER)
	at(60, -82, 1.4, "aisle", Arena.LOWER)
	-- The teams' tunnels to the locker rooms, in the -x corners (shared/HoopsSim.TUNNEL).
	for t = 1, 2 do
		local p = Sim.TUNNEL[t]
		at(p[1] - 6, p[2] + (if p[2] > 0 then 6 else -6), 3.6, "team", 6)
	end
	return out
end)()

-- Which gap (if any) row `row` of the lower bowl has at (x, z) (a point on that row).
function Arena.gapAt(x: number, z: number, row: number): Gap?
	for _, g in Arena.GAPS do
		if row <= g.rows then
			-- Distance from the gap's line (from its point, out along its normal).
			local dx, dz = x - g.x, z - g.z
			local along = dx * g.nx + dz * g.nz
			local across = math.abs(dx * -g.nz + dz * g.nx)
			if along > -2 and across < g.half then
				return g
			end
		end
	end
	return nil
end

-- Rows of the lower bowl, by row k (1..LOWER): d out from the floor's edge (the row's front), its
-- seat top.
function Arena.lowerRow(k: number): (number, number)
	return (k - 1) * Arena.TREAD, Arena.ROW1 + (k - 1) * Arena.RISE
end
function Arena.upperRow(k: number): (number, number)
	return Arena.UP_D + (k - 1) * Arena.TREAD, Arena.UP_Y + (k - 1) * Arena.UP_RISE
end

-- Every seat in the bowl: { x, y (the cushion's top), z, nx, nz (facing out: a fan looks -n), row,
-- upper, open (the open-seating section by the front doors: real Seats, no townspeople) }.
export type Seat = { x: number, y: number, z: number, nx: number, nz: number, row: number, upper: boolean, open: boolean, k: number }
local SEATS: { Seat }? = nil
-- The open section: lower rows 2..6 on the +x side, |z| < 18 (between the vomitories).
function Arena.isOpen(x: number, z: number, row: number, upper: boolean): boolean
	return not upper and row >= 2 and row <= 6 and x > 0 and math.abs(z) < 18
end
function Arena.seats(): { Seat }
	if SEATS then
		return SEATS
	end
	local out: { Seat } = {}
	local n = 0
	for _, up in { false, true } do
		for k = 1, (if up then Arena.UPPER else Arena.LOWER) do
			local d, y
			if up then
				d, y = Arena.upperRow(k)
			else
				d, y = Arena.lowerRow(k)
			end
			-- The seat's middle sits ~1 stud in from the row's front; seats spread evenly along each
			-- run between the gaps, half a seat clear of its ends.
			local dm = d + 1.1
			for _, r in Arena.runs(dm, k, up) do
				local len = r[2] - r[1]
				local count = math.floor((len - 0.4) / Arena.SEAT)
				if count >= 1 then
					local pad = (len - count * Arena.SEAT) / 2
					for q = 0, count - 1 do
						local x, z, nx, nz = Arena.at(dm, r[1] + pad + (q + 0.5) * Arena.SEAT)
						n += 1
						table.insert(out, { x = x, y = y + 0.5, z = z, nx = nx, nz = nz, row = k, upper = up, open = Arena.isOpen(x, z, k, up), k = n })
					end
				end
			end
		end
	end
	SEATS = out
	return out
end

-- ---- The concourse -----------------------------------------------------------------------------

-- Its stands, round the outer wall's inside (counters facing in): { id, name, icon, kind, x, z,
-- nx, nz (facing in: toward the court), w }. Kinds: food stands (client/Arena dresses each),
-- the snack bar, the team store, restrooms.
export type Stand = { id: string, name: string, icon: string, kind: string, x: number, z: number, nx: number, nz: number, w: number, menu: { string } }
Arena.STANDS = (function(): { Stand }
	local out: { Stand } = {}
	-- (Their counters on this line, facing in; their kitchens behind, to the outer wall.)
	local d = Arena.OUTER - 7.2
	local function at(id: string, name: string, icon: string, kind: string, x: number, z: number, w: number, menu: { string })
		local px, pz, nx, nz = Arena.onRing(d, x, z)
		table.insert(out, { id = id, name = name, icon = icon, kind = kind, x = px, z = pz, nx = -nx, nz = -nz, w = w, menu = menu })
	end
	-- (The front doors are on the +x side's middle: nothing there.)
	at("snackbar", "SIXTH MAN SNACK BAR", "🥤", "bar", 60, 96, 34, { "🌭 Hot Dogs", "🍕 Pizza", "🍟 Fries", "🥤 Sodas", "🍦 Shakes" })
	at("dogs", "SLAM DOGS", "🌭", "food", 90, 40, 18, { "🌭 Classic Dog", "🌭 Chili Dog", "🧀 Cheese Dog", "🥤 Soda" })
	at("pizza", "FAST BREAK PIZZA", "🍕", "food", 90, -40, 18, { "🍕 Cheese Slice", "🍕 Pepperoni", "🥖 Garlic Knots", "🥤 Soda" })
	at("store", "METEORS TEAM STORE", "🏀", "store", 60, -96, 26, {})
	at("fries", "FULL COURT FRIES", "🍟", "food", 0, -120, 18, { "🍟 Fries", "🧅 Onion Rings", "🍗 Tenders", "🥤 Soda" })
	at("popcorn", "METEOR POPS", "🍿", "food", -60, -96, 18, { "🍿 Popcorn", "🥨 Pretzel", "🍬 Candy", "🥤 Soda" })
	at("nachos", "REBOUND NACHOS", "🧀", "food", -90, -30, 18, { "🧀 Nachos", "🌮 Tacos", "🌯 Burrito", "🥤 Soda" })
	at("restrooms", "RESTROOMS", "🚻", "restroom", -90, 30, 20, {})
	at("icecream", "BUZZER BEATER SCOOPS", "🍦", "food", -60, 96, 18, { "🍦 Cone", "🍨 Sundae", "🥤 Shake", "🍪 Cookie" })
	at("drinks", "TIP-OFF DRINKS", "🥤", "food", 0, 120, 18, { "🥤 Soda", "🧃 Juice", "💧 Water", "☕ Cocoa" })
	return out
end)()

-- The main doors: the +x side's middle, this wide.
Arena.DOORS = { z0 = -16, z1 = 16 }

-- ---- Where things are -------------------------------------------------------------------------

-- Inside the building (arena space, y over the floor): within the outer wall, under the roof.
function Arena.insideLocal(x: number, y: number, z: number): boolean
	return Arena.depth(x, z) < Arena.OUTER and y > -4 and y < Arena.ROOF + 4
end
function Arena.inside(wx: number, wy: number, wz: number): boolean
	local x, z = Arena.toLocal(wx, wz)
	return Arena.insideLocal(x, wy - Arena.FLOOR, z)
end
-- On its block (the plaza included), `m` studs to spare.
function Arena.onBlock(wx: number, wz: number, m: number?): boolean
	local x, z = Arena.toLocal(wx, wz)
	local bx, bz = x + Arena.U - Arena.BLOCK_U, z + Arena.V - Arena.BLOCK_V
	local L = Arena.LOTS + (m or 0)
	return math.abs(bx) < L and math.abs(bz) < L
end

-- The Warp menu's drive-in: on Meridian Ave beside the plaza, right-hand lane, heading on (+v),
-- 70 studs short of the arena's middle (it's on your left).
function Arena.spot(): { x: number, y: number, z: number, dx: number, dz: number }
	local u, v = -8, Arena.V - 70
	local x, z = u * COS + v * SIN, -u * SIN + v * COS
	local x2, z2 = u * COS + (v + 10) * SIN, -u * SIN + (v + 10) * COS
	return { x = x, y = Arena.STREET_Y, z = z, dx = (x2 - x) / 10, dz = (z2 - z) / 10 }
end

return Arena
