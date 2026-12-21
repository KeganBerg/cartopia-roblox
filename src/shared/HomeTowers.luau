--!strict
-- Where players' homes are (shared/Homes): the home towers of Meridian City and Downtown Highvale
-- (shared/HomeBand picks them), the home storeys in each (shared/Floors plans them as "lofts",
-- "apartments" and "penthouse" kinds) and how every home storey is laid out: two rows of flats
-- along the tower's long faces, their glass the tower's own face, a corridor behind each row and a
-- lift hall round the lift core joining them. The penthouse storey is one flat: the whole floor.
--
-- Plain data (no Instances), the same on the server (which flat is whose) and every client (what's
-- drawn where). A flat's id is "<tower seed>:<storey label>:<slot>" and never changes.
--
-- Frames. A storey's floor frame is shared/Floors' (a across the tower's W, b across its D, the lift
-- core at the middle, its doors facing +b). Its rows run along u in a row frame turned `turn` from
-- the floor frame (0 when the long faces are the ±b ones, a quarter turn when they're ±a), the two
-- rows' glass at v = ±T / 2. A flat's own frame has x across its glass and z in from the glass (0 at
-- the glass, d at its door wall): shared/Homes' plan frame, so a layout moves from flat to flat.

local env = (getfenv(1) :: any)
local function shared(name: string): any
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end
local Homes = shared("Homes")
local HomeBand = shared("HomeBand")
local Floors = shared("Floors")

local HomeTowers = {}

HomeTowers.CORRIDOR = 7 -- corridor width behind each row of flats (at least)
HomeTowers.CORRIDOR_WIDE = 10 -- ...and where the lift hall between them stays deep enough
HomeTowers.END = 3 -- solid wall at each end of a row, to the tower's corner
HomeTowers.HALL = 13 -- the lift hall's half width along the rows
HomeTowers.WALL = 1 -- party walls between flats
HomeTowers.H = Floors.H -- floor to ceiling
HomeTowers.STOREY = Floors.STOREY

export type Rect = { x0: number, x1: number, z0: number, z1: number }

-- Each tier's fixed flat: its door (x from..to on the door wall), the bathroom and inner walls,
-- the balcony out past the glass and the balcony door in the glass.
export type Shape = {
	w: number,
	d: number,
	door: { number }, -- x0, x1 of the front door in the back wall (z = d)
	bath: Rect?, -- the bathroom's room (walls round it, a door on its +x side)
	part: Rect?, -- an inner wall (the bedroom's), with a doorway
	gap: { number }?, -- that doorway: z0, z1
	balcony: { number }, -- x0, x1, depth out past the glass
	slide: { number }, -- the balcony door in the glass: x0, x1
	kitchen: { number }, -- the kitchenette along the back wall: x0, x1 (2.6 deep)
	brick: boolean?, -- a bare brick feature wall (old buildings over shops)
	island: { number }?, -- a kitchen island: x0, x1, z0, z1 (stools on its z0 side)
	wardrobe: { number }?, -- a built-in wardrobe wall on the back wall: x0, x1 (2.2 deep)
	stairs: Rect?, -- the stairs up to the built-in storeys over it (duplex, townhouse)
	style: string?, -- the over-shop flats' own looks (shared/HomeRooms.STYLES)
}

local SHAPES: { [string]: Shape } = {
	-- (Twice the old sizes since 2026-12-21, Kegan's pick: lofts were 28 x 18, City Apartments
	-- 40 x 22. Saved layouts are stretched to fit: shared/Homes.load, OLD_SIZES.)
	loft = {
		w = Homes.TIERS.loft.w,
		d = Homes.TIERS.loft.d,
		door = { -9, -5 },
		bath = { x0 = -20, x1 = -11, z0 = 18, z1 = 26 },
		part = { x0 = 9, x1 = 10, z0 = 0, z1 = 26 },
		gap = { 17, 21.5 },
		balcony = { -7, 7, 4 },
		slide = { -3, 3 },
		kitchen = { -2, 7 },
		island = { 0, 6, 17.5, 20 },
		wardrobe = { 12.5, 19.5 },
		brick = true,
	},
	-- The flats over shops (shared/HomeStreet): no corridor behind, so the "front door" in the
	-- back wall is the door to the stairs down to the street.
	-- (About twice their old sizes since 2026-12-21 too, each with its own plan: the cafe studio's
	-- bedroom on the left with the bathroom in it, the neon studio's on the right, the market
	-- warehouse's past an island kitchen; the duplex and townhouse a guest room downstairs.)
	cafe = {
		w = Homes.TIERS.cafe.w,
		d = Homes.TIERS.cafe.d,
		door = { 12, 16 },
		bath = { x0 = -20, x1 = -13, z0 = 19, z1 = 26 },
		part = { x0 = -9, x1 = -8, z0 = 0, z1 = 26 },
		gap = { 14, 18.5 },
		balcony = { -6, 6, 2.5 },
		slide = { -3, 3 },
		kitchen = { -1, 8 },
		style = "cafe",
	},
	market = {
		w = Homes.TIERS.market.w,
		d = Homes.TIERS.market.d,
		door = { -6, -2 },
		bath = { x0 = -22, x1 = -15, z0 = 19, z1 = 26 },
		part = { x0 = 12, x1 = 13, z0 = 0, z1 = 26 },
		gap = { 16, 20.5 },
		balcony = { -7, 7, 2.5 },
		slide = { -3, 3 },
		kitchen = { 1, 10 },
		island = { 2, 9, 15.5, 18 },
		wardrobe = { 15, 21 },
		brick = true,
		style = "market",
	},
	neon = {
		w = Homes.TIERS.neon.w,
		d = Homes.TIERS.neon.d,
		door = { 3, 7 },
		bath = { x0 = -20, x1 = -13, z0 = 19, z1 = 26 },
		part = { x0 = 10, x1 = 11, z0 = 0, z1 = 26 },
		gap = { 15, 19.5 },
		balcony = { -6, 6, 2.5 },
		slide = { -3, 3 },
		kitchen = { -9.5, 0.5 },
		wardrobe = { 13, 20 },
		style = "neon",
	},
	duplex = {
		w = Homes.TIERS.duplex.w,
		d = Homes.TIERS.duplex.d,
		door = { 10, 14 },
		bath = { x0 = -28, x1 = -21, z0 = 19, z1 = 26 },
		part = { x0 = -13, x1 = -12, z0 = 0, z1 = 26 },
		gap = { 13, 17.5 },
		balcony = { -7, 7, 2.5 },
		slide = { -3, 3 },
		kitchen = { -6, 6 },
		island = { -4, 4, 16.5, 19 },
		stairs = { x0 = 23.5, x1 = 28, z0 = 6, z1 = 25 },
		style = "duplex",
	},
	townhouse = {
		w = Homes.TIERS.townhouse.w,
		d = Homes.TIERS.townhouse.d,
		door = { 9, 13 },
		bath = { x0 = -30, x1 = -23, z0 = 19, z1 = 26 },
		part = { x0 = -15, x1 = -14, z0 = 0, z1 = 26 },
		gap = { 13, 17.5 },
		balcony = { -7, 7, 2.5 },
		slide = { -3, 3 },
		kitchen = { -8, 6 },
		stairs = { x0 = 25.5, x1 = 30, z0 = 6, z1 = 25 },
		brick = true,
		style = "townhouse",
	},
	apartment = {
		w = Homes.TIERS.apartment.w,
		d = Homes.TIERS.apartment.d,
		door = { -15, -11 },
		bath = { x0 = -28, x1 = -17, z0 = 24, z1 = 34 },
		part = { x0 = 8, x1 = 9, z0 = 0, z1 = 34 },
		gap = { 24, 29 },
		balcony = { -24, 4, 8 },
		slide = { -14, -6 },
		kitchen = { -9, 3 },
		island = { -7, 1, 25, 27.5 },
		wardrobe = { 15, 25 },
	},
}
HomeTowers.SHAPES = SHAPES

export type Flat = {
	id: string,
	slot: string,
	tier: string,
	side: number, -- +1 / -1: which row (glass at v = side * T / 2)
	u: number, -- its middle along the row
	w: number,
	d: number,
	-- Its frame in the floor frame: origin (oa, ob) on the glass line, turned yaw (x across, z in).
	oa: number,
	ob: number,
	yaw: number,
}

export type Storey = {
	f: any, -- shared/Floors.Floor
	tier: string,
	turn: number,
	L: number, -- along the rows
	T: number, -- across them (glass to glass)
	span: number, -- the rows' half length
	flats: { Flat },
	coreW: number,
}

local cos, sin = math.cos, math.sin

-- (x, z) turned by th the way CFrame.Angles(0, th, 0) turns a vector.
local function turn(x: number, z: number, th: number): (number, number)
	local c, s = cos(th), sin(th)
	return x * c + z * s, -x * s + z * c
end
HomeTowers.turn = turn

-- A row storey's corridor width (T: the storey's short side, d: its flats' depth): wide where the
-- lift hall between the two corridors keeps at least 14 studs of depth each side of the middle
-- (the lift core and the way out of it, Floors.SPAWN), else the narrow one.
function HomeTowers.corridor(T: number, d: number): number
	if T / 2 - d - 1 - HomeTowers.CORRIDOR_WIDE >= 14 then
		return HomeTowers.CORRIDOR_WIDE
	end
	return HomeTowers.CORRIDOR
end

local function key(n: number): number
	return math.floor(n * 1000 + 0.5) / 1000
end

local fill: (st: any, P: any) -> { any }
local cache: { [any]: Storey } = setmetatable({}, { __mode = "k" }) :: any

-- How a home storey is laid out (nil for a storey that isn't homes).
function HomeTowers.storey(f: any): Storey?
	if not f or not f.homes or f.homes == "roof" then
		return nil
	end
	local hit = cache[f]
	if hit then
		return hit
	end
	local W, D = f.W, f.D
	local th = if W >= D then 0 else math.pi / 2
	local L, T = math.max(W, D), math.min(W, D)
	local coreW = if W >= 70 then 16 else 10
	local st: Storey = { f = f, tier = f.homes, turn = th, L = L, T = T, span = 0, flats = {}, coreW = coreW }
	if Homes.TOP[f.homes] then
		-- One flat, the whole floor: its frame on the +v glass looking in.
		local oa, ob = turn(0, T / 2, th)
		table.insert(st.flats, { id = `{f.towerKey or 0}:{f.label}:P`, slot = "P", tier = f.homes, side = 1, u = 0, w = L, d = T, oa = key(oa), ob = key(ob), yaw = th + math.pi })
		st.span = L / 2
	else
		local s = SHAPES[f.homes]
		local n = math.max(1, math.floor((L - 2 * HomeTowers.END + HomeTowers.WALL) / (s.w + HomeTowers.WALL)))
		local total = n * s.w + (n - 1) * HomeTowers.WALL
		st.span = total / 2
		for _, side in { 1, -1 } do
			for i = 1, n do
				local u = -total / 2 + s.w / 2 + (i - 1) * (s.w + HomeTowers.WALL)
				-- (Numbered along the row the way you walk it from the hall: A1.. on one side, B1.. on the other.)
				local slot = (if side == 1 then "A" else "B") .. tostring(i)
				local oa, ob = turn(u, side * T / 2, th)
				table.insert(st.flats, {
					id = `{f.towerKey or 0}:{f.label}:{slot}`,
					slot = slot,
					tier = f.homes,
					side = side,
					u = u,
					w = s.w,
					d = s.d,
					oa = key(oa),
					ob = key(ob),
					yaw = th + (if side == 1 then math.pi else 0),
				})
			end
		end
	end
	cache[f] = st
	return st
end

-- A point in a flat's frame (x across, z in) to the floor frame (a, b).
function HomeTowers.toFloor(flat: Flat, x: number, z: number): (number, number)
	local a, b = turn(x, z, flat.yaw)
	return flat.oa + a, flat.ob + b
end

-- A point in the floor frame to a flat's frame.
function HomeTowers.toFlat(flat: Flat, a: number, b: number): (number, number)
	return turn(a - flat.oa, b - flat.ob, -flat.yaw)
end

-- A rectangle in the floor frame as seen in a flat's frame.
local function rectIn(flat: Flat, a0: number, a1: number, b0: number, b1: number): Rect
	local x0, x1, z0, z1 = math.huge, -math.huge, math.huge, -math.huge
	for _, c in { { a0, b0 }, { a1, b0 }, { a0, b1 }, { a1, b1 } } do
		local x, z = HomeTowers.toFlat(flat, c[1], c[2])
		x0, x1, z0, z1 = math.min(x0, x), math.max(x1, x), math.min(z0, z), math.max(z1, z)
	end
	return { x0 = key(x0), x1 = key(x1), z0 = key(z0), z1 = key(z1) }
end

-- The buy ring outside a home tower's street door (client/HomeRings): its pad's middle on the
-- sidewalk, RING_OUT studs out from the lobby's front, and the way the front faces.
HomeTowers.RING_OUT = -4.2
HomeTowers.RING_R = 2.8
-- (Some doors have a bench, a tree or a bin right outside: those rings slide along the front this
-- far, by tower key. tools/check/cityfit.mjs fails on a ring with anything in it and says where it
-- would be clear.)
HomeTowers.RING_SHIFT = {
	[114114] = 2,
	[181115] = 6,
	[298214] = -4,
	[406114] = 2,
	[512114] = -4,
	[512214] = -4,
	[777214] = -2,
	[797214] = 2,
	[839114] = 4,
} :: { [number]: number }
function HomeTowers.ringAt(t: any, shift: number?): (number, number, number, number)
	local u = t.tower.unit
	local c, s = math.cos(u.yaw), math.sin(u.yaw)
	local a = shift or HomeTowers.RING_SHIFT[t.key] or 0
	-- (CFrame.Angles(0, yaw, 0) * (a, 0, RING_OUT): x += a * cos + RING_OUT * sin, z += -a * sin + RING_OUT * cos.)
	return u.x + a * c + HomeTowers.RING_OUT * s, u.y, u.z - a * s + HomeTowers.RING_OUT * c, u.yaw
end

-- The penthouse's own bathroom suite: behind the lift core, in the floor frame (a0, a1, b0, b1).
function HomeTowers.suite(st: Storey): { number }
	return { -10, 10, -16, -4 }
end

-- ---- Filling a top floor -------------------------------------------------------------------------

-- The kinds of extra room, in the order a floor is furnished with them (one of each first, then
-- round again), and the least room each needs across (u) and deep (v).
HomeTowers.ROOM_KINDS = {
	{ "guest", 26, 24 },
	{ "bath", 16, 14 },
	{ "cinema", 24, 24 },
	{ "dining", 24, 16 },
	{ "gym", 20, 16 },
	{ "wine", 22, 18 },
	{ "arcade", 18, 14 },
	{ "library", 22, 20 },
	{ "music", 20, 16 },
	{ "spa", 20, 18 },
	{ "office", 18, 14 },
	{ "gallery", 20, 14 },
	{ "lounge", 20, 16 },
	{ "trophy", 16, 14 },
}
local ROOM_MAX_U, ROOM_MAX_V = 32, 26
local WALK = 3 -- the walkway kept round every room
local G = 2 -- the grid the free space is measured on

local fills: { [any]: any } = setmetatable({}, { __mode = "k" }) :: any

function fill(st: any, P: any): { any }
	local hit = fills[st]
	if hit then
		return hit
	end
	local L2, T2 = st.L / 2, st.T / 2
	local nu = math.floor((st.L - 2) / G)
	local nv = math.floor((st.T - 2) / G)
	local ua, va = -L2 + 1, -T2 + 1
	local busy: { { boolean } } = {}
	for i = 1, nu do
		busy[i] = table.create(nv, false)
	end
	local function mark(u0: number, u1: number, v0: number, v1: number)
		local i0 = math.max(1, math.floor((u0 - ua) / G) + 1)
		local i1 = math.min(nu, math.ceil((u1 - ua) / G))
		local j0 = math.max(1, math.floor((v0 - va) / G) + 1)
		local j1 = math.min(nv, math.ceil((v1 - va) / G))
		for i = i0, i1 do
			local col = busy[i]
			for j = j0, j1 do
				col[j] = true
			end
		end
	end
	-- What's already there, a walkway wide round it.
	local W = WALK
	-- The lift core with the way out of the lifts, and the suite behind it (floor frame, turned
	-- into the row frame).
	local function fromFloor(a0: number, a1: number, b0: number, b1: number)
		local x0, x1, y0, y1 = math.huge, -math.huge, math.huge, -math.huge
		for _, c in { { a0, b0 }, { a1, b0 }, { a0, b1 }, { a1, b1 } } do
			local u, v = turn(c[1], c[2], -st.turn)
			x0, x1, y0, y1 = math.min(x0, u), math.max(x1, u), math.min(y0, v), math.max(y1, v)
		end
		mark(x0 - W, x1 + W, y0 - W, y1 + W)
	end
	local cw = st.coreW / 2
	fromFloor(-cw - 1, cw + 1, -4.5, 13)
	local q = HomeTowers.suite(st)
	fromFloor(q[1] - 0.5, q[2] + 0.5, q[3] - 0.5, q[4])
	mark(P.bed[1] - W, P.bed[2] + 1.5 + W, P.bed[3] - W, P.bed[4] + 1.5 + W)
	mark(P.kitchen[1] - W, P.kitchen[2] + W, P.kitchen[3] - W, P.kitchen[4] + 8 + W)
	mark(P.media[1] - W, P.media[2] + W, P.media[3] - 1 - W, P.media[3] + 2.5)
	local big = P.lounge or P.pool or P.garage
	if big then
		mark(big[1] - W, big[2] + W, big[3], big[4] + W)
	end
	if P.den then
		mark(P.den[1] - W, P.den[2] + W, P.den[3] - W, P.den[4] + W)
		mark(P.study[1] - W, P.study[2] + W, P.study[3] - W, P.study[4] + W)
	end
	if P.car then
		mark(P.car[1] - 7 - W, P.car[1] + 7 + W, P.car[2] - 10 - W, P.car[2] + 10 + W)
		mark(P.piano[1] - 5 - W, P.piano[1] + 5 + W, P.piano[2] - 5 - W, P.piano[2] + 5 + W)
	end
	for _, e in { -1, 1 } do
		mark(e * (L2 - 3) - 3, e * (L2 - 3) + 3, T2 - 6, T2)
	end
	-- The starter set's spot by the terrace glass (shared/Homes.STARTER), and the way to it.
	mark(-20, 20, T2 - 22, T2)
	-- Largest free rectangle, again and again (the histogram way, a column of the grid at a time).
	local out = {}
	local k = 0
	local seed = st.f.seed
	local shift = seed % #HomeTowers.ROOM_KINDS
	local heights = table.create(nv, 0)
	local bigs = 0
	local hasBath = false
	for _ = 1, 90 do
		for j = 1, nv do
			heights[j] = 0
		end
		local best, bi, bj0, bj1, bw = 0, 0, 0, 0, 0
		for i = 1, nu do
			local col = busy[i]
			for j = 1, nv do
				heights[j] = if col[j] then 0 else heights[j] + 1
			end
			-- (heights[j]: free cells running back from column i along u; the widest span of
			-- rows j0..j1 all at least h gives a rectangle h by (j1 - j0 + 1).)
			local stack: { number } = {}
			for j = 1, nv + 1 do
				local h = if j <= nv then heights[j] else 0
				while #stack > 0 and heights[stack[#stack]] >= h do
					local top = table.remove(stack) :: number
					local th = heights[top]
					local j0 = if #stack > 0 then stack[#stack] + 1 else 1
					local wcells = j - j0
					local area = math.min(th * G, 60 + 2 * W) * math.min(wcells * G, 48 + 2 * W)
					if th > 0 and area > best then
						best, bi, bj0, bj1, bw = area, i, j0, j - 1, th
					end
				end
				if j <= nv then
					table.insert(stack, j)
				end
			end
		end
		if best == 0 then
			break
		end
		-- The rectangle: cells (bi - bw + 1 .. bi) along u, bj0 .. bj1 along v; a room inside it
		-- (its walkway round it), at most ROOM_MAX, set against the end nearest the floor's edge.
		local u0 = ua + (bi - bw) * G
		local u1 = ua + bi * G
		local v0 = va + (bj0 - 1) * G
		local v1 = va + bj1 * G
		local ru0, ru1, rv0, rv1 = u0 + W, u1 - W, v0 + W, v1 - W
		-- (Against the glass when the gap reaches it: no walkway needed there.)
		if u0 <= -L2 + 1.5 then
			ru0 = u0
		end
		if u1 >= L2 - 1.5 then
			ru1 = u1
		end
		if v0 <= -T2 + 1.5 then
			rv0 = v0
		end
		-- (A big gap takes a big room that costs few parts: an indoor sports court or a garden
		-- atrium; and once a floor has its fill of furnished rooms, the rest are gardens.)
		local bigKind = nil
		local maxU, maxV = ROOM_MAX_U, ROOM_MAX_V
		if ru1 - ru0 >= 44 and rv1 - rv0 >= 30 and bigs < 3 then
			bigKind = if bigs == 0 then "court" else "garden"
			maxU, maxV = 60, 48
		elseif #out - bigs >= 14 then
			bigKind = "garden"
			maxU, maxV = 60, 48
		end
		if ru1 - ru0 > maxU then
			if math.abs(ru0) > math.abs(ru1) then
				ru1 = ru0 + maxU
			else
				ru0 = ru1 - maxU
			end
		end
		if rv1 - rv0 > maxV then
			if math.abs(rv0) > math.abs(rv1) then
				rv1 = rv0 + maxV
			else
				rv0 = rv1 - maxV
			end
		end
		local kind = nil
		-- (Every top floor gets a second full bathroom, the first room there's space for.)
		if not hasBath and not bigKind and ru1 - ru0 >= 16 and rv1 - rv0 >= 14 then
			kind = "bath"
			hasBath = true
		end
		if not kind and bigKind and ru1 - ru0 >= 14 and rv1 - rv0 >= 12 then
			-- (A smaller leftover gap past the floor's fill: a planted bed, cheaper still.)
			kind = if bigKind == "garden" and #out - bigs >= 14 and math.min(ru1 - ru0, rv1 - rv0) < 30 then "beds" else bigKind
			bigs += 1
		end
		for n = 0, #HomeTowers.ROOM_KINDS - 1 do
			local c = HomeTowers.ROOM_KINDS[1 + (k + shift + n) % #HomeTowers.ROOM_KINDS]
			if kind then
				break
			end
			if ru1 - ru0 >= c[2] and rv1 - rv0 >= c[3] and not (c[1] == "bath" and hasBath) then
				kind = c[1]
				k += n + 1
				break
			end
		end
		if kind then
			table.insert(out, { kind, ru0, ru1, rv0, rv1 })
			mark(ru0 - W, ru1 + W, rv0 - W, rv1 + W)
		elseif ru1 - ru0 >= 5 and rv1 - rv0 >= 5 then
			-- (Too small for any room: a planted bed, so no corner stands bare.)
			table.insert(out, { "beds", ru0, ru1, rv0, rv1 })
			mark(ru0 - W, ru1 + W, rv0 - W, rv1 + W)
		else
			mark(u0, u1, v0, v1)
		end
	end
	fills[st] = out
	return out
end

-- The penthouse's rooms, in the storey's row frame (u along L, v across T; terrace glass at
-- v = +T / 2, back glass at -T / 2), clear of the lift core and the suite (both inside |u| < 17,
-- |v| < 17 whichever way the floor turns): a walled master bedroom at the -u end of the back
-- half, an open kitchen and dining wing at the +u end (a bar on the living side of its wall),
-- and a media wall facing the terrace.
function HomeTowers.penthouse(st: Storey): any
	local L2, T2 = st.L / 2, st.T / 2
	local v0 = -T2 + 0.6
	local v1 = math.min(-T2 + 40.6, 4)
	-- A sunken lounge facing the media wall, then a games den (+u) and a study (-u) between the
	-- back rooms and the terrace, a show car and a grand piano by the terrace glass where they fit.
	local top = math.min(T2 - 16, 36)
	local wing = math.min(L2 - 4, 60)
	local P: any = {
		bed = { math.max(-L2 + 0.6, -62), -24, v0, v1 },
		kitchen = { 24, math.min(L2 - 0.6, 62), v0, v1 },
		media = { -18, 18, 20 },
	}
	-- (Shallow floors leave the space by the terrace glass to the starter set instead.)
	if T2 >= 55 then
		P.lounge = { -15, 15, 21.5, 37 }
		-- (The Sky Villa's indoor pool and the Crown Suite's car showroom take the lounge's place;
		-- shared/HomeBand only puts them on floors this deep.)
		if st.tier == "villa" then
			P.pool, P.lounge = P.lounge, nil
		elseif st.tier == "crown" then
			P.garage, P.lounge = P.lounge, nil
		end
	end
	if wing - 26 >= 18 and top - 20 >= v1 + 10 then
		P.den = { 26, wing, top - 20, top }
		P.study = { -wing, -26, top - 20, top }
	end
	if T2 - 24 > top + 2 then
		local cu = math.min(L2 - 10, 48)
		if cu - 6 > 16 then
			P.car = { cu, T2 - 14 }
			P.piano = { -cu, T2 - 13 }
		end
	end
	-- The rest of the floor is furnished too, so none of it stands empty: rooms of every kind
	-- (shared/HomeRooms draws each) packed into the space left, largest gap first, with a
	-- walkway round each. Only the spot by the terrace glass where a new home's starter set
	-- stands is kept clear.
	P.extra = fill(st, P)
	return P
end

-- What a flat's furniture may stand on (shared/Homes.Plan).
function HomeTowers.plan(flat: Flat, st: Storey?): any
	local blocked: { Rect } = {}
	if Homes.TOP[flat.tier] then
		local s = st :: Storey
		local cw = s.coreW / 2
		-- The lift core and the way out of the lifts, and the bathroom suite behind the core.
		table.insert(blocked, rectIn(flat, -cw - 1, cw + 1, -4.5, 11))
		local q = HomeTowers.suite(s)
		table.insert(blocked, rectIn(flat, q[1] - 0.5, q[2] + 0.5, q[3] - 0.5, q[4]))
		-- The rooms (row frame, turned into the floor frame).
		local P = HomeTowers.penthouse(s)
		local function rowRect(u0: number, u1: number, v0: number, v1: number)
			local a0, a1, b0, b1 = math.huge, -math.huge, math.huge, -math.huge
			for _, c in { { u0, v0 }, { u1, v0 }, { u0, v1 }, { u1, v1 } } do
				local a, b = HomeTowers.turn(c[1], c[2], s.turn)
				a0, a1, b0, b1 = math.min(a0, a), math.max(a1, a), math.min(b0, b), math.max(b1, b)
			end
			table.insert(blocked, rectIn(flat, a0, a1, b0, b1))
		end
		rowRect(P.bed[1] - 0.5, P.bed[2] + 1.5, P.bed[3] - 1, P.bed[4] + 1.5)
		rowRect(P.kitchen[1] - 0.5, P.kitchen[2] + 1, P.kitchen[3] - 1, P.kitchen[4] + 8)
		rowRect(P.media[1] - 0.5, P.media[2] + 0.5, P.media[3] - 1, P.media[3] + 2.5)
		local big = P.lounge or P.pool or P.garage
		if big then
			rowRect(big[1] - 0.5, big[2] + 0.5, big[3], big[4] + 0.5)
		end
		if P.den then
			rowRect(P.den[1] - 0.5, P.den[2] + 0.5, P.den[3] - 0.5, P.den[4] + 0.5)
			rowRect(P.study[1] - 0.5, P.study[2] + 0.5, P.study[3] - 0.5, P.study[4] + 0.5)
		end
		for _, x in P.extra do
			rowRect(x[2], x[3], x[4], x[5])
		end
		if P.car then
			rowRect(P.car[1] - 7, P.car[1] + 7, P.car[2] - 10, P.car[2] + 10)
			rowRect(P.piano[1] - 5, P.piano[1] + 5, P.piano[2] - 5, P.piano[2] + 5)
		end
		return { w = flat.w, d = flat.d, blocked = blocked }
	end
	local s = SHAPES[flat.tier]
	-- The front door's swing, the bathroom (and its door), the bedroom wall and its doorway.
	table.insert(blocked, { x0 = s.door[1] - 0.5, x1 = s.door[2] + 0.5, z0 = s.d - 4, z1 = s.d })
	if s.bath then
		local b = s.bath
		table.insert(blocked, { x0 = b.x0, x1 = b.x1 + 0.5, z0 = b.z0 - 0.5, z1 = b.z1 })
		-- (Its door opens on its +x side, in from the corner.)
		table.insert(blocked, { x0 = b.x1, x1 = b.x1 + 3, z0 = b.z0, z1 = b.z0 + 4 })
	end
	if s.part then
		local p = s.part
		table.insert(blocked, { x0 = p.x0 - 0.5, x1 = p.x1 + 0.5, z0 = p.z0, z1 = p.z1 })
		if s.gap then
			table.insert(blocked, { x0 = p.x0 - 2.5, x1 = p.x1 + 2.5, z0 = s.gap[1], z1 = s.gap[2] })
		end
	end
	-- The balcony door's way, the kitchenette, the curtains at both ends of the glass.
	table.insert(blocked, { x0 = s.slide[1], x1 = s.slide[2], z0 = 0, z1 = 2.5 })
	table.insert(blocked, { x0 = s.kitchen[1], x1 = s.kitchen[2], z0 = s.d - 2.7, z1 = s.d })
	if s.island then
		table.insert(blocked, { x0 = s.island[1] - 0.5, x1 = s.island[2] + 0.5, z0 = s.island[3] - 1.5, z1 = s.island[4] + 0.5 })
	end
	if s.wardrobe then
		table.insert(blocked, { x0 = s.wardrobe[1], x1 = s.wardrobe[2], z0 = s.d - 3.5, z1 = s.d })
	end
	if s.stairs then
		local q = s.stairs
		table.insert(blocked, { x0 = q.x0 - 1, x1 = q.x1, z0 = q.z0 - 2, z1 = q.z1 })
	end
	table.insert(blocked, { x0 = -s.w / 2, x1 = -s.w / 2 + 2.9, z0 = 0, z1 = 1.1 })
	table.insert(blocked, { x0 = s.w / 2 - 2.9, x1 = s.w / 2, z0 = 0, z1 = 1.1 })
	return { w = s.w, d = s.d, blocked = blocked }
end

-- ---- The towers ---------------------------------------------------------------------------------

export type Tower = {
	key: number, -- its lobby unit's seed (client/Lifts keys towers the same way)
	tower: any, -- Metro.lobbies / Downtown.lobbies entry
	band: any,
	floors: { any }, -- its Floors.plan (all of it, home storeys marked .homes)
	homes: { any }, -- only the home storeys, low to high (not the roof)
	city: string, -- "Meridian" / "Highvale"
	area: string, -- what its rent goes by (shared/Homes.AREAS): "highvale" or its Meridian district
}

-- Every home tower, in a fixed order (the server and every client agree on it).
function HomeTowers.list(Metro: any, Downtown: any, Landscape: any): { Tower }
	local out: { Tower } = {}
	for i, src in { Metro.lobbies(), Downtown.lobbies(Landscape) } do
		for _, t in src do
			local band = HomeBand.of(t)
			if not band then
				continue
			end
			local k = t.unit.seed
			local floors = Floors.plan(t, k)
			local homes = {}
			for _, f in floors do
				if f.homes then
					f.towerKey = k
				end
				if f.homes and f.homes ~= "roof" then
					table.insert(homes, f)
				end
			end
			if #homes > 0 then
				local area = "highvale"
				if i == 1 then
					local cu, cv = Metro.toCity(t.unit.x, t.unit.z)
					area = Metro.district(cu, cv)
				end
				table.insert(out, { key = k, tower = t, band = band, floors = floors, homes = homes, city = if i == 1 then "Meridian" else "Highvale", area = area })
			end
		end
	end
	return out
end

-- Every flat of a tier, tower by tower, low storeys first.
function HomeTowers.flats(towers: { Tower }, tier: string): { { tower: Tower, f: any, flat: Flat } }
	local out = {}
	for _, t in towers do
		for _, f in t.homes do
			if f.homes ~= tier then
				continue
			end
			local st = HomeTowers.storey(f) :: Storey
			for _, flat in st.flats do
				table.insert(out, { tower = t, f = f, flat = flat })
			end
		end
	end
	return out
end

-- A flat by id: its tower, storey and flat (or nil).
function HomeTowers.find(towers: { Tower }, id: string): (Tower?, any, Flat?)
	local k, label, slot = string.match(id, "^(%-?%d+):([^:]+):(%w+)$")
	if not k then
		return nil, nil, nil
	end
	local seed = tonumber(k)
	for _, t in towers do
		if t.key == seed then
			for _, f in t.homes do
				if f.label == label then
					local st = HomeTowers.storey(f) :: Storey
					for _, flat in st.flats do
						if flat.slot == slot then
							return t, f, flat
						end
					end
				end
			end
		end
	end
	return nil, nil, nil
end

return HomeTowers
