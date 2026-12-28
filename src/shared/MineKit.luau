--!strict
-- The parts Canary Deep is put together from (shared/MineRooms): rough rock caverns, rails on timber
-- trestles, tunnel mouths, crystals, lanterns, stamp hammers, the ore cart with its canary. Pieces in
-- shared/FarmProps' shape, in whatever frame they're asked for. Plain arithmetic, for the tests too.

local function shared(name: string): any
	local env = (getfenv(1) :: any)
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end

local Props = shared("IslandKit")
local Track = shared("MineTrack")

local Kit = {}

type Piece = { [string]: any }
type Out = { Piece }
type Extra = { [string]: any }

local box, post, rod, span, hash, orient = Props.box, Props.post, Props.rod, Props.span, Props.hash, Props.orient
Kit.box, Kit.post, Kit.rod, Kit.span, Kit.hash = box, post, rod, span, hash
local HALF_PI = math.pi / 2

Kit.WOOD = "#9a6a42"
Kit.WOOD2 = "#75492b"
Kit.WOOD3 = "#b98756"
Kit.IRON = "#3f474e"
Kit.STEEL = "#c3ccd4"
Kit.RUST = "#8a4524"
Kit.BRASS = "#d9a236"
Kit.CREAM = "#f4ead0"
Kit.FLAME = "#ffc46a"
Kit.DARK = "#08070a"

function Kit.shade(c: string, k: number): string
	local out = "#"
	for i = 0, 2 do
		local x = tonumber(string.sub(c, 2 + i * 2, 3 + i * 2), 16) :: number
		out ..= string.format("%02x", math.clamp(math.floor(x * k + 0.5), 0, 255))
	end
	return out
end
local shade = Kit.shade

-- Pieces built about (0, 0, 0) facing -v, turned by yaw and moved to (u, y, v).
function Kit.place(out: Out, list: Out, u: number, y: number, v: number, yaw: number)
	local c, s = math.cos(yaw), math.sin(yaw)
	for _, p in list do
		local a, b = p.u, p.v
		p.u, p.y, p.v = u + a * c + b * s, y + p.y, v - a * s + b * c
		p.ry = (p.ry or 0) + yaw
		table.insert(out, p)
	end
end

-- Lettering on a board that faces +v before it's turned: the painted board and its words.
function Kit.board(out: Out, text: string, u: number, y: number, v: number, w: number, h: number, yaw: number, c: string?, tc: string?, e: Extra?)
	local list: Out = {}
	box(list, "SignBack", "Block", 0, 0, -0.16, w + 0.6, h + 0.6, 0.26, Kit.WOOD2, "Wood", { lod = "near" })
	local x: Extra = { lod = "near", text = text, tc = tc or Kit.CREAM, ts = "none", ry = math.pi, pad = 0.12 }
	for k, q in (e or {}) :: Extra do
		x[k] = q
	end
	box(list, "SignBoard", "Block", 0, 0, 0.1, w, h, 0.3, c or Kit.WOOD, "WoodPlanks", x)
	for _, a in { -1, 1 } do
		box(list, "SignNail", "Ball", a * (w / 2 - 0.35), h / 2 - 0.35, 0.27, 0.22, 0.22, 0.22, Kit.IRON, "Metal", { lod = "fine" })
	end
	Kit.place(out, list, u, y, v, yaw)
end

-- ---- Light -------------------------------------------------------------------------------------------------------

-- A brass miner's lantern, hanging from (u, y, v) or standing on it.
function Kit.lantern(out: Out, u: number, y: number, v: number, hang: boolean?, light: any?, size: number?)
	local k = size or 1
	local y0 = if hang then y - 3.1 * k else y
	post(out, "LanternFoot", u, y0, v, 0.35 * k, 1.6 * k, Kit.BRASS, "Metal", { lod = "near" })
	post(out, "LanternGlass", u, y0 + 0.35 * k, v, 1.4 * k, 1.05 * k, "#ffd890", "Neon", { lod = "near", light = light })
	post(out, "LanternCap", u, y0 + 1.75 * k, v, 0.4 * k, 1.5 * k, Kit.BRASS, "Metal", { lod = "near" })
	post(out, "LanternHood", u, y0 + 2.1 * k, v, 0.35 * k, 0.8 * k, Kit.BRASS, "Metal", { lod = "near" })
	for i = 0, 3 do
		local a = i * HALF_PI + 0.78
		post(out, "LanternBar", u + math.cos(a) * 0.62 * k, y0 + 0.3 * k, v + math.sin(a) * 0.62 * k, 1.5 * k, 0.13 * k, Kit.BRASS, "Metal", { lod = "fine" })
	end
	box(out, "LanternRing", "Block", u, y0 + 2.75 * k, v, 0.7 * k, 0.12 * k, 0.12 * k, Kit.BRASS, "Metal", { lod = "fine" })
	for _, a in { -1, 1 } do
		box(out, "LanternRing", "Block", u + a * 0.32 * k, y0 + 2.45 * k, v, 0.12 * k, 0.6 * k, 0.12 * k, Kit.BRASS, "Metal", { lod = "fine" })
	end
	if hang then
		post(out, "LanternHook", u, y0 + 2.75 * k, v, 0.5 * k, 0.14 * k, Kit.IRON, "Metal", { lod = "near" })
	end
end
Kit.LIGHT = { range = 34, brightness = 1.3, colour = Kit.FLAME }

-- A lamp on a post beside the rails, its arm toward -u before it's turned.
function Kit.lampPost(out: Out, u: number, y: number, v: number, yaw: number, light: any?, down: number?)
	local list: Out = {}
	local d = down or 0
	post(list, "LampPost", 0, -d, 0, 9.5 + d, 0.8, Kit.WOOD2, "Wood", { lod = "near" })
	box(list, "LampArm", "Block", -1.4, 9, 0, 3.4, 0.5, 0.5, Kit.WOOD2, "Wood", { lod = "near" })
	box(list, "LampBrace", "Block", -0.9, 8, 0, 2.2, 0.35, 0.35, Kit.WOOD, "Wood", { lod = "fine", rz = -0.8 })
	Kit.lantern(list, -2.4, 8.8, 0, true, light)
	Kit.place(out, list, u, y, v, yaw)
end

-- ---- Rock --------------------------------------------------------------------------------------------------------

export type Cave = { hu: number, hv: number, low: number, high: number, rock: { string }, cell: number?, seed: number, floor: string?, flat: boolean?, deep: number? }
local FLAT = 7 -- how square a cavern is, seen from above

-- A cavern's wall `a` round it (0 to 1) and h up it (0 the foot, 1 the top's middle): where, and the
-- way out of the room there.
local function skin(c: Cave, a: number, h: number): (number, number, number)
	local q = a * math.pi * 2
	local cu, cv = math.cos(q), math.sin(q)
	local r = (math.abs(cu) ^ FLAT + math.abs(cv) ^ FLAT) ^ (-1 / FLAT)
	-- (Straight up for a bit over half its height, then round into the roof.)
	local tall = c.high - c.low
	local y, k = 0, 1
	if h < 0.55 then
		y = h / 0.55 * 0.58
	else
		local t = (h - 0.55) / 0.45 * HALF_PI
		k = math.cos(t) ^ 0.7
		y = 0.58 + 0.42 * math.sin(t) ^ 0.8
	end
	return cu * r * k * c.hu, c.low + y * tall, cv * r * k * c.hv
end
Kit.skin = skin

local function norm(a: { number }): { number }
	local l = math.max(1e-6, math.sqrt(a[1] ^ 2 + a[2] ^ 2 + a[3] ^ 2))
	return { a[1] / l, a[2] / l, a[3] / l }
end
local function cross(a: { number }, b: { number }): { number }
	return { a[2] * b[3] - a[3] * b[2], a[3] * b[1] - a[1] * b[3], a[1] * b[2] - a[2] * b[1] }
end
Kit.norm, Kit.cross = norm, cross
-- A block w by h by d whose near face looks back along -Z (Z the way into the rock), tipped a little.
local function slab(out: Out, name: string, at: { number }, X: { number }, Y: { number }, Z: { number }, w: number, h: number, d: number, c: string, m: string, seed: number, tip: number, e: Extra)
	local a, b, r = (hash(seed, 41) - 0.5) * tip, (hash(seed, 42) - 0.5) * tip, (hash(seed, 43) - 0.5) * tip * 1.6
	local z = norm({ Z[1] + X[1] * a + Y[1] * b, Z[2] + X[2] * a + Y[2] * b, Z[3] + X[3] * a + Y[3] * b })
	local x0 = { X[1] + Y[1] * r, X[2] + Y[2] * r, X[3] + Y[3] * r }
	local y = norm(cross(z, x0))
	local x = cross(y, z)
	local p = box(out, name, "Block", at[1] + z[1] * d / 2, at[2] + z[2] * d / 2, at[3] + z[3] * d / 2, w, h, d, c, m, e)
	orient(p, x, y, z)
end

-- Points along a gallery's rails (for keeping rock and posts clear of them): { u, y, v }.
function Kit.points(g: any, every: number): { { number } }
	local out = {}
	for _, name in g.order do
		local e = g.edges[name]
		for s = 0, e.len, every do
			local u, y, v = Track.at(e, s)
			table.insert(out, { u, y, v })
		end
	end
	return out
end
-- How near the rails' own space (a cart and its riders over them) a place comes.
function Kit.clear(points: { { number } }, u: number, y: number, v: number): number
	local best = math.huge
	for _, p in points do
		local dy = y - (p[2] + 5)
		dy = math.max(0, math.abs(dy) - 5)
		best = math.min(best, (u - p[1]) ^ 2 + (v - p[3]) ^ 2 + dy * dy)
	end
	return math.sqrt(best)
end

-- A cavern: big rough blocks all round and over it, smaller ones standing out from them, its floor.
-- mouths: { u, y, v } where the rails go through its wall (left open for Kit.mouth).
function Kit.cave(out: Out, c: Cave, points: { { number } }, mouths: { { number } })
	local cell = c.cell or 24
	local n = 0
	local mat = "Slate"
	-- (How far from the nearest tunnel's middle.)
	local function near(u: number, y: number, v: number): number
		local best = math.huge
		for _, m in mouths do
			best = math.min(best, math.sqrt((u - m[1]) ^ 2 + (y - m[2] - 7) ^ 2 + (v - m[3]) ^ 2))
		end
		return best
	end
	local function lay(a: number, h: number, w: number, tall: number)
		n += 1
		local seed = c.seed * 977 + n
		local u, y, v = skin(c, a, h)
		local u1, y1, v1 = skin(c, a + 0.004, h)
		local u2, y2, v2 = skin(c, a, math.min(1, h + 0.02))
		local X = norm({ u1 - u, y1 - y, v1 - v })
		local Y = norm({ u2 - u, y2 - y, v2 - v })
		local Z = norm(cross(X, Y))
		if Z[1] * u + Z[2] * (y - (c.low + c.high) / 2) + Z[3] * v < 0 then
			Z = { -Z[1], -Z[2], -Z[3] }
			X = { -X[1], -X[2], -X[3] }
		end
		Y = cross(Z, X)
		-- (Cut down by a tunnel, so none hangs across it.)
		local room = (near(u, y, v) - 11) * 1.35
		if room < 9 then
			return
		end
		w, tall = math.min(w, room / 1.4), math.min(tall, room / 1.4)
		local push = (hash(seed, 1) - 0.45) * 6
		local col = c.rock[math.floor(hash(seed, 2) * #c.rock) + 1]
		slab(out, "Rock", { u + Z[1] * push, y + Z[2] * push, v + Z[3] * push }, X, Y, Z, w * (1.34 + 0.2 * hash(seed, 3)), tall * (1.34 + 0.2 * hash(seed, 4)), 9 + 4 * hash(seed, 5), col, mat, seed, 0.5, { lod = "both" })
		-- One or two standing out of it.
		for k = 1, if hash(seed, 6) < 0.3 then 2 else 1 do
			local size = cell * (0.4 + 0.35 * hash(seed, 7 + k))
			local da, db = (hash(seed, 10 + k) - 0.5) * w, (hash(seed, 13 + k) - 0.5) * tall
			local jut = 1.5 + 4 * hash(seed, 16 + k)
			local pu, py, pv = u + X[1] * da + Y[1] * db - Z[1] * jut, y + X[2] * da + Y[2] * db - Z[2] * jut, v + X[3] * da + Y[3] * db - Z[3] * jut
			if near(pu, py, pv) > size * 0.8 + 11 and Kit.clear(points, pu, py, pv) > size * 0.75 + 7 then
				slab(out, "Outcrop", { pu, py, pv }, X, Y, Z, size, size * (0.8 + 0.4 * hash(seed, 19 + k)), size * 0.7, shade(col, 0.9 + 0.25 * hash(seed, 22 + k)), mat, seed + 5000 * k, 1.1, { lod = "near" })
			end
		end
	end
	-- (Rows up the walls; fewer to a row as the roof closes in.)
	local tall = c.high - c.low
	local round = 2 * 3.6 * (c.hu + c.hv) / 2
	local wall = math.max(2, math.floor(0.58 * tall / cell + 0.5))
	for i = 0, wall - 1 do
		local m = math.floor(round / cell + 0.5)
		for k = 0, m - 1 do
			-- (Evened out along the walls' length, or the corners would bunch.)
			lay((k + (i % 2) * 0.5) / m, (i + 0.5) / wall * 0.55, cell * 1.25, 0.58 * tall / wall)
		end
	end
	local over = (0.42 * tall + math.min(c.hu, c.hv)) * 0.95
	local rows = math.max(3, math.floor(over / cell + 0.5))
	for i = 0, rows - 1 do
		local h = 0.55 + 0.45 * (i + 0.5) / rows
		local t = (h - 0.55) / 0.45 * HALF_PI
		local k1 = math.cos(t) ^ 0.7
		local m = math.max(4, math.floor(round * k1 / cell + 0.5))
		for k = 0, m - 1 do
			lay((k + (i % 2) * 0.5) / m, h, cell * 1.25, over / rows)
		end
	end
	-- The roof's middle, and (in a long room) the strip the rows leave down it.
	for k = -3, 3 do
		local u, v = 0, 0
		if c.hu > c.hv then
			u = k * c.hu * 0.13
		else
			v = k * c.hv * 0.13
		end
		slab(out, "Rock", { u, c.high - 1 + hash(k + 9, c.seed) * 2, v }, { 1, 0, 0 }, { 0, 0, -1 }, { 0, 1, 0 }, cell * 1.6, cell * 1.6, 9, c.rock[(k + 3) % #c.rock + 1], mat, c.seed + k, 0.25, { lod = "both" })
	end
	-- Its floor.
	local fc = c.floor or c.rock[1]
	if c.flat then
		box(out, "CaveFloor", "Block", 0, c.low - 2, 0, c.hu * 2 + 6, 4, c.hv * 2 + 6, fc, "Slate", { lod = "both", solid = true })
	else
		local nu, nv = math.ceil(c.hu * 2 / 30), math.ceil(c.hv * 2 / 30)
		for i = 0, nu - 1 do
			for k = 0, nv - 1 do
				local seed = c.seed * 31 + i * 57 + k
				slab(out, "CaveFloor", { -c.hu + (i + 0.5) * c.hu * 2 / nu, c.low + hash(seed, 3) * 4, -c.hv + (k + 0.5) * c.hv * 2 / nv }, { 1, 0, 0 }, { 0, 0, 1 }, { 0, -1, 0 }, 40, 40, 8, shade(fc, 0.8 + 0.35 * hash(seed, 1)), "Slate", seed, 0.3, { lod = "both" })
			end
		end
	end
end

-- A tunnel's mouth in a cavern's wall, where the rails come through at (u, y, v): yaw, the way INTO the
-- tunnel; a timber frame, the rock closed in round it, the dark behind.
function Kit.mouth(out: Out, u: number, y: number, v: number, yaw: number, rock: { string }, seed: number, deep: number?, bare: boolean?)
	local list: Out = {}
	local D = deep or 26
	-- (Its inside, unlit: into nothing.)
	for _, a in { -1, 1 } do
		box(list, "TunnelWall", "Block", a * 7.6, 5, -D / 2, 1.4, 18, D, "#17120f", "Slate", { lod = "both" })
		box(list, "TunnelWall", "Block", a * 7.2, 5, -D * 0.72, 1.4, 18, D * 0.56, Kit.DARK, "SmoothPlastic", { lod = "both" })
	end
	box(list, "TunnelRoof", "Block", 0, 14.4, -D / 2, 16.6, 1.6, D, "#17120f", "Slate", { lod = "both" })
	box(list, "TunnelRoof", "Block", 0, 13.6, -D * 0.72, 14, 1, D * 0.56, Kit.DARK, "SmoothPlastic", { lod = "both" })
	box(list, "TunnelFloor", "Block", 0, -1.6, -D / 2, 16.6, 1.8, D, "#1d1612", "Slate", { lod = "both" })
	box(list, "TunnelEnd", "Block", 0, 6, -D + 0.6, 15.6, 17, 1, "#030304", "SmoothPlastic", { lod = "both" })
	for k = 0, if bare then -1 else 1 do
		Kit.timber(list, 0, -0.6, -k * 7 - 0.6, 0, 6.2, 12.8, { near = k == 0 })
	end
	-- Going back into the rock, not to a black wall: its sides hewn rough, darker the further in, a lantern
	-- somebody left burning, and the bend it goes round. (The same down every one of the Deep Line's, or
	-- it'd be a sign.)
	for k = 0, 4 do
		for _, a in { -1, 1 } do
			local q = seed * 37 + k * 2 + a
			local z = -2.6 - k * 4.4
			box(list, "TunnelRib", "Block", a * (7.5 + hash(q, 1) * 0.4), 3 + hash(q, 2) * 2, z, 1.6, 7 + 3 * hash(q, 3), 5.2, shade(rock[(k + a) % #rock + 1], 0.8 - k * 0.09), "Slate", { lod = "near", ry = a * (hash(q, 4) - 0.5) * 0.22, rz = a * 0.08, rx = (hash(q, 5) - 0.5) * 0.5 })
			box(list, "TunnelRib", "Block", a * (7.4 + k * 0.07), 10.4 + hash(q, 6), z - 1.4, 1.8, 5.5, 4.6, shade(rock[(k + a + 1) % #rock + 1], 0.7 - k * 0.09), "Slate", { lod = "near", rz = -a * 0.3, rx = (hash(q, 7) - 0.5) * 0.5 })
		end
	end
	if not bare then
		Kit.timber(list, 0, -0.6, -15, 0, 6.2, 12.8)
	end
	Kit.lantern(list, 4.9, 11.6, -16.4, true, { range = 16, brightness = 0.55, colour = Kit.FLAME }, 0.9)
	box(list, "TunnelBend", "Block", 4.6, 6, -D + 4.6, 9.5, 17, 4, shade(rock[2], 0.5), "Slate", { lod = "both", ry = 0.55 })
	box(list, "TunnelBend", "Block", 1.4, 3, -D + 2.2, 5, 10, 2.4, shade(rock[3], 0.42), "Slate", { lod = "near", ry = 0.8, rz = 0.1 })
	-- The rock its frame's set in: close about the posts and over the cap (flat black showed between them
	-- and the rock further out; Studio, 2026-12-28).
	for _, a in { -1, 1 } do
		for k = 0, 2 do
			local q = seed * 53 + k * 2 + a
			box(list, "MouthRock", "Block", a * (9.85 + hash(q, 1) * 0.2), 1.4 + k * 5.6, -1.75 - hash(q, 2) * 0.35, 6.4, 6.6, 4.6, shade(rock[(k + a) % #rock + 1], 0.8 + 0.14 * hash(q, 3)), "Slate", { lod = "both", ry = a * (0.08 + 0.12 * hash(q, 4)), rz = (hash(q, 5) - 0.5) * 0.14 })
		end
	end
	for k = 0, 2 do
		local q = seed * 59 + k
		box(list, "MouthRock", "Block", (k - 1) * 6.4, 16.5 + hash(q, 1) * 0.2, -1.8 - hash(q, 2) * 0.3, 7.4, 6, 4.6, shade(rock[k % #rock + 1], 0.8 + 0.14 * hash(q, 3)), "Slate", { lod = "both", rz = (hash(q, 4) - 0.5) * 0.12, rx = -0.08 })
	end
	for k = 0, 13 do
		local a = -0.5 + k / 13 * (math.pi + 1)
		-- (Bare mouths stand close together: only the rock over them goes further out.)
		for ring = 0, if not bare then 2 elseif a > 0.9 and a < 2.24 then 1 else 0 do
			local r = 17.2 + ring * 9
			local q = seed * 91 + k * 7 + ring
			local size = 11 + 4 * hash(q, 1) + ring
			slab(list, "MouthRock", { math.cos(a) * r, 5 + math.sin(a) * r * 1.05, 1.6 - ring * 2.5 - hash(q, 2) * 2.5 }, { 1, 0, 0 }, { 0, 1, 0 }, { 0, 0, -1 }, size, size, 9, shade(rock[(k + ring) % #rock + 1], 0.86 + 0.24 * hash(q, 3)), "Slate", q, 0.3, { lod = "both" })
			local p = list[#list]
			-- (Z runs into the rock, X to its left there: turned to match.)
			p.rz = (p.rz or 0) + a
		end
	end
	for _, a in { -1, 1 } do
		box(list, "MouthRock", "Block", a * 16, -9, -3, 16, 17, 10, rock[1], "Slate", { lod = "both", ry = a * 0.15 })
	end
	box(list, "MouthRock", "Block", 0, -10, -4, 20, 17, 9, rock[2], "Slate", { lod = "both" })
	Kit.place(out, list, u, y, v, yaw)
end

-- Dark all round a room, outside its rock: the slabs don't meet everywhere, and through the gaps round
-- the tunnels' mouths the sky showed (Studio, 2026-12-28).
function Kit.backed(out: Out): Out
	if #out == 0 then
		return out -- (the climb: drawn a stretch at a time)
	end
	local lo, hi = { math.huge, math.huge, math.huge }, { -math.huge, -math.huge, -math.huge }
	for _, p in out do
		local r = math.sqrt(p.w ^ 2 + p.h ^ 2 + p.d ^ 2) / 2
		for i, q in { p.u, p.y, p.v } do
			lo[i], hi[i] = math.min(lo[i], q - r), math.max(hi[i], q + r)
		end
	end
	Kit.backing(out, lo, hi)
	return out
end
function Kit.backing(out: Out, lo: { number }, hi: { number })
	local m, s = {}, {}
	for i = 1, 3 do
		m[i], s[i] = (lo[i] + hi[i]) / 2, hi[i] - lo[i] + 8
	end
	for _, a in { -1, 1 } do
		box(out, "Backing", "Block", m[1] + a * s[1] / 2, m[2], m[3], 2, s[2] - 2, s[3] - 2, "#040304", "SmoothPlastic", { lod = "both" })
		box(out, "Backing", "Block", m[1], m[2] + a * s[2] / 2, m[3], s[1] + 2, 2, s[3] + 2, "#040304", "SmoothPlastic", { lod = "both" })
		box(out, "Backing", "Block", m[1], m[2], m[3] + a * s[3] / 2, s[1] - 2, s[2] - 2, 2, "#040304", "SmoothPlastic", { lod = "both" })
	end
end

-- A timber set across a tunnel: two posts, a cap, corner braces, iron bands. hw: from the middle to a post.
function Kit.timber(out: Out, u: number, y: number, v: number, yaw: number, hw: number, h: number, o: Extra?)
	local e: Extra = o or {}
	local list: Out = {}
	local lod = if e.near == false then "both" else "near"
	for _, a in { -1, 1 } do
		box(list, "SetPost", "Block", a * hw, h / 2, 0, 1.5, h, 1.5, if a > 0 then Kit.WOOD else Kit.shade(Kit.WOOD, 0.93), "Wood", { lod = "both", rz = if e.crack and a < 0 then 0.07 else nil })
		box(list, "SetBrace", "Block", a * (hw - 1.7), h - 1.9, 0, 0.9, 4.6, 0.9, Kit.WOOD2, "Wood", { lod = lod, rz = -a * 0.78 })
		box(list, "SetBand", "Block", a * hw, h - 1.1, 0, 1.72, 0.5, 1.72, Kit.IRON, "Metal", { lod = "fine" })
	end
	box(list, "SetCap", "Block", 0, h + 0.75, 0, hw * 2 + 3.4, 1.5, 1.7, Kit.shade(Kit.WOOD, 1.06), "Wood", { lod = "both", rz = if e.crack then -0.06 else nil })
	Kit.place(out, list, u, y, v, yaw)
end

-- A boulder: two rough blocks and a lump.
function Kit.boulder(out: Out, u: number, y: number, v: number, r: number, c: string, seed: number, solid: boolean?)
	for k = 0, 1 do
		local t = hash(seed, 3 + k) * 6
		slab(out, "Boulder", { u + math.sin(t) * r * 0.25 * k, y - r * (0.35 + 0.2 * k), v + math.cos(t) * r * 0.25 * k }, { math.cos(t), 0, -math.sin(t) }, { math.sin(t), 0, math.cos(t) }, { 0, 1, 0 }, r * (1.6 - 0.35 * k), r * (1.3 - 0.1 * k), r * (1.2 + 0.25 * k), shade(c, 0.9 + 0.2 * hash(seed, 5 + k)), "Slate", seed + k * 77, 0.7, { lod = if k == 0 then "both" else "near", solid = solid })
	end
end

-- A flat floor broken up: bare patches worn into it, loose stones, bits of board. o.hu and o.hv: how far
-- out it goes; o.free(u, v): whether a place that far from everything is clear, in studs.
export type Strew = { hu: number, hv: number, seed: number, floor: string, rock: { string }, patches: number, stones: number, boards: number?, free: (number, number) -> number }
function Kit.strew(out: Out, o: Strew)
	local function spot(i: number, k: number, need: number): (number?, number)
		for try = 0, 5 do
			local u, v = (hash(o.seed + i * 13 + try, k) - 0.5) * 2 * o.hu, (hash(o.seed + i * 13 + try, k + 1) - 0.5) * 2 * o.hv
			if o.free(u, v) > need then
				return u, v
			end
		end
		return nil, 0
	end
	for i = 1, o.patches do
		local q = o.seed * 3 + i
		local r = 3.4 + 3.6 * hash(q, 3)
		local u, v = spot(i, 10, r + 1)
		if u then
			-- (Three blocks turned over each other make a rough round; each a hair higher than the last.)
			local c = shade(o.floor, if i % 3 == 0 then 1.16 else 0.8 + 0.08 * hash(q, 4))
			for k = 0, 2 do
				box(out, "FloorPatch", "Block", u + (hash(q, 5 + k) - 0.5) * r * 0.5, 0.02 + ((i * 3 + k) % 24) * 0.007, v + (hash(q, 8 + k) - 0.5) * r * 0.5, r * (1.5 - k * 0.15), 0.2, r * (1.1 + k * 0.12), c, "Slate", { lod = "near", ry = q + k * 1.05 })
			end
		end
	end
	for i = 1, o.stones do
		local u, v = spot(i, 20, 3)
		if u then
			for k = 0, 2 + i % 3 do
				local q = o.seed * 7 + i * 11 + k
				local s = (0.45 + 0.9 * hash(q, 1)) * (if k == 0 then 1.5 else 1)
				box(out, "LooseStone", "Block", u + math.cos(k * 1.4 + i) * (if k == 0 then 0 else 1.5 + hash(q, 2)), s * 0.22, v + math.sin(k * 1.4 + i) * (if k == 0 then 0 else 1.5 + hash(q, 3)), s * 1.25, s * 0.8, s, shade(o.rock[q % #o.rock + 1], 0.85 + 0.3 * hash(q, 4)), "Slate", { lod = if k == 0 then "near" else "fine", ry = q, rx = (hash(q, 5) - 0.5) * 0.7, rz = (hash(q, 6) - 0.5) * 0.7 })
			end
		end
	end
	for i = 1, o.boards or 0 do
		local q = o.seed * 5 + i
		local u, v = spot(i, 30, 4)
		if u then
			box(out, "LooseBoard", "Block", u, 0.42, v, 4 + 2.4 * hash(q, 1), 0.28, 0.95, if i % 2 == 0 then Kit.WOOD2 else Kit.WOOD, "WoodPlanks", { lod = "near", ry = q * 1.7 })
		end
	end
end

-- ---- Crystals ----------------------------------------------------------------------------------------------------

export type Hue = { c: string, edge: string, glow: string }
Kit.HUES = {
	violet = { c = "#a55cf0", edge = "#d6a6ff", glow = "#c07bff" },
	pink = { c = "#e85fc8", edge = "#ffb3ec", glow = "#ff7ad9" },
	amber = { c = "#f08a2c", edge = "#ffce85", glow = "#ff9b3d" },
	green = { c = "#27b981", edge = "#96f5cf", glow = "#3fe0a0" },
	blue = { c = "#3d86ea", edge = "#a8d2ff", glow = "#5aaaff" },
} :: { [string]: Hue }

-- One crystal growing from (u, y, v) the way Y points: a six-sided shaft, its faces a shade apart, and
-- a point; the great ones lit from inside.
local function shaft(out: Out, at: { number }, X: { number }, Y: { number }, Z: { number }, h: number, w: number, hue: Hue, great: boolean, lod: string)
	local body = h * 0.72
	local tip = h - body
	local function add(n: string, s: string, a: number, up: number, b: number, sw: number, sh: number, sd: number, c: string, m: string, t: number, l: string, light: any?): Piece
		return box(out, n, s, at[1] + X[1] * a + Y[1] * up + Z[1] * b, at[2] + X[2] * a + Y[2] * up + Z[2] * b, at[3] + X[3] * a + Y[3] * up + Z[3] * b, sw, sh, sd, c, m, { t = t, lod = l, light = light })
	end
	local function turned(k: number): ({ number }, { number })
		local c, s = math.cos(k), math.sin(k)
		return { X[1] * c - Z[1] * s, X[2] * c - Z[2] * s, X[3] * c - Z[3] * s }, { X[1] * s + Z[1] * c, X[2] * s + Z[2] * c, X[3] * s + Z[3] * c }
	end
	for k = 0, if great then 2 else 1 do
		local x, z = turned(k * math.pi / (if great then 3 else 2))
		-- (Each a hair shorter than the last, or their ends flicker through each other.)
		orient(add("Crystal", "Block", 0, body / 2, 0, w, body - k * 0.16, w * (if great then 0.577 else 0.66), if k == 0 then hue.c elseif k == 1 then shade(hue.c, 1.18) else hue.edge, "Glass", 0.12, if k == 0 then lod else "near"), x, Y, z)
	end
	if great then
		orient(add("CrystalHeart", "Block", 0, h * 0.36, 0, w * 0.36, h * 0.6, w * 0.36, hue.glow, "Neon", 0.15, "near"), X, Y, Z)
	end
	-- Its point: two ridges crossed.
	for q = 0, if great then 1 else 0 do
		local x, z = turned(q * HALF_PI + 0.3)
		for _, e in { -1, 1 } do
			local X1 = { x[1] * e, x[2] * e, x[3] * e }
			local Z1 = { z[1] * e, z[2] * e, z[3] * e }
			local p = box(out, "CrystalTip", "Wedge", at[1] + Y[1] * (body + tip / 2) - Z1[1] * w * (if great then 0.2 else 0.24), at[2] + Y[2] * (body + tip / 2) - Z1[2] * w * (if great then 0.2 else 0.24), at[3] + Y[3] * (body + tip / 2) - Z1[3] * w * (if great then 0.2 else 0.24), w * 0.8, tip, w * (if great then 0.4 else 0.48), if (q + e) % 2 == 0 then hue.edge else shade(hue.c, 1.15), "Glass", { t = 0.1, lod = if q == 0 then lod else "fine" })
			orient(p, X1, Y, Z1)
		end
	end
end
-- A cluster growing from a point the way `dir` points, `size` studs to its tallest tip.
function Kit.crystals(out: Out, u: number, y: number, v: number, dir: { number }, size: number, hue: Hue, seed: number, n: number, light: number?, rock: string?)
	local Y = norm(dir)
	local X = norm(cross(Y, if math.abs(Y[2]) > 0.9 then { 1, 0, 0 } else { 0, 1, 0 }))
	local Z = cross(X, Y)
	if rock then
		slab(out, "CrystalRock", { u - Y[1] * size * 0.14, y - Y[2] * size * 0.14, v - Y[3] * size * 0.14 }, X, Z, Y, size * 0.75, size * 0.65, size * 0.24, rock, "Slate", seed, 0.5, { lod = "near" })
	end
	for i = 0, n - 1 do
		local a = i * 2.4 + hash(seed, 1) * 6
		local lean = if i == 0 then 0.06 else 0.35 + 0.45 * hash(seed, 10 + i)
		local r = if i == 0 then 0 else size * 0.13
		local c, s = math.cos(a), math.sin(a)
		local sl, cl = math.sin(lean), math.cos(lean)
		local out1 = { X[1] * c + Z[1] * s, X[2] * c + Z[2] * s, X[3] * c + Z[3] * s }
		local y1 = norm({ Y[1] * cl + out1[1] * sl, Y[2] * cl + out1[2] * sl, Y[3] * cl + out1[3] * sl })
		local x1 = norm(cross(y1, { X[1] * s - Z[1] * c, X[2] * s - Z[2] * c, X[3] * s - Z[3] * c }))
		local z1 = cross(x1, y1)
		local h = size * (if i == 0 then 1 else 0.4 + 0.35 * hash(seed, 20 + i))
		shaft(out, { u + out1[1] * r - Y[1] * size * 0.06, y + out1[2] * r - Y[2] * size * 0.06, v + out1[3] * r - Y[3] * size * 0.06 }, x1, y1, z1, h, h * (0.19 + 0.06 * hash(seed, 30 + i)) + size * 0.03, hue, i == 0, if i < 2 then "both" else "near")
	end
	if light then
		box(out, "CrystalGlow", "Block", u + Y[1] * size * 0.7, y + Y[2] * size * 0.7, v + Y[3] * size * 0.7, 0.2, 0.2, 0.2, "#000000", "SmoothPlastic", { t = 1, lod = "near", light = { range = light, brightness = 1.5, colour = hue.glow } })
	end
end

-- A gem vein beside the rails, to be dug from the cart: a split geode in a knuckle of rock, its gems
-- tagged so they can go when they've been dug. (u, y, v) at the rails' height, `out` toward it.
function Kit.vein(out: Out, u: number, y: number, v: number, dir: { number }, hue: Hue, seed: number, rock: string, gem: string, side: number)
	local X = { -side * dir[2], 0, side * dir[1] } -- along the rails, back toward whoever's coming
	for k = 0, 5 do
		local a = k / 5 * math.pi
		local ax, up = math.cos(a) * 6, math.sin(a) * 7 - 1
		-- (Low on the side it's seen from, so the gems show all the way along.)
		if ax > 1 then
			up = -2.4
		end
		slab(out, "VeinRock", { u + X[1] * ax + dir[1] * 1.5, y + up, v + X[3] * ax + dir[2] * 1.5 }, X, { 0, 1, 0 }, { dir[1], 0, dir[2] }, 5.4, 5, 6, shade(rock, 0.85 + 0.3 * hash(seed, k)), "Slate", seed + k, 0.8, { lod = "near" })
	end
	slab(out, "VeinBack", { u + dir[1] * 4, y + 2.4, v + dir[2] * 4 }, X, { 0, 1, 0 }, { dir[1], 0, dir[2] }, 13, 10, 3, shade(rock, 0.7), "Slate", seed + 9, 0.1, { lod = "near" })
	local from = #out + 1
	for k = 0, 3 do
		local a = 0.3 + k * 0.72
		Kit.crystals(out, u + X[1] * (math.cos(a) * 3.3 + 1.4) + dir[1] * 3.4, y + 0.8 + math.sin(a) * 4, v + X[3] * (math.cos(a) * 3.3 + 1.4) + dir[2] * 3.4, { X[1] * 0.9 - dir[1] * 0.6, 0.55, X[3] * 0.9 - dir[2] * 0.6 }, 5 + 1.8 * hash(seed, 50 + k), hue, seed * 7 + k, 4, if k == 1 then 30 else nil)
	end
	for k = from, #out do
		out[k].tag = gem
	end
end

-- ---- Rails -------------------------------------------------------------------------------------------------------------

Kit.GAUGE = 2
export type Lay = { ground: ((number, number) -> number)?, rust: boolean?, from: number?, to: number?, points: { { number } }?, bents: number?, seed: number, plain: boolean?, tieFrom: number?, tieTo: number?, sink: number?, colour: string?, pick: string? }

-- One line of a gallery: sleepers, two rails, and (over a drop) the trestle under them. Its gaps are
-- left open, the timbers broken off either side.
function Kit.rails(out: Out, e: any, o: Lay)
	local len = e.len
	local s0, s1 = o.from or 0, o.to or len
	local gaps = {}
	for _, q in e.things do
		if q.k == "gap" then
			table.insert(gaps, q)
		end
	end
	local function open(s: number): boolean
		for _, q in gaps do
			if s > q.s - 0.2 and s < q.e + 0.2 then
				return true
			end
		end
		return false
	end
	-- (Down one way of the ride out's forks: `pick`.)
	local function spot(s: number): (number, number, number, number, number)
		if o.pick then
			return Track.on(e, s, o.pick)
		end
		return Track.at(e, s)
	end
	local rail = o.colour or (if o.rust then Kit.RUST else Kit.STEEL)
	local function at(s: number, a: number, up: number): { number }
		-- (On past the line's ends, straight.)
		local q = math.clamp(s, 0, len)
		local u, y, v, yaw = spot(q)
		local d = s - q
		return { u + math.cos(yaw) * a - math.sin(yaw) * d, y + up, v - math.sin(yaw) * a - math.cos(yaw) * d }
	end
	local t0, t1 = math.max(s0, o.tieFrom or s0), math.min(s1, o.tieTo or s1)
	local sink = o.sink or 0
	-- The rails: longer lengths on the straight, short ones round a bend.
	local s = s0
	while s < s1 - 0.01 do
		local _, _, _, yaw0, c0 = spot(math.clamp(s, 0, len))
		local L = 12
		while L > 3 do
			local _, _, _, yaw1, c1 = spot(math.clamp(s + L, 0, len))
			local turn = math.abs((yaw1 - yaw0 + math.pi) % (math.pi * 2) - math.pi) + math.abs(c1 - c0)
			if turn < 0.13 then
				break
			end
			L /= 2
		end
		local t = math.min(s1, s + L)
		-- (Stopped at a gap's lip.)
		for _, q in gaps do
			if s < q.s and t > q.s then
				t = q.s
			elseif s >= q.s - 0.01 and s < q.e then
				s = q.e
				t = math.min(s1, math.max(t, s + 3))
			end
		end
		if t > s + 0.05 then
			for _, a in { -1, 1 } do
				local p, q = at(s, a * Kit.GAUGE, 0.72 - sink), at(t, a * Kit.GAUGE, 0.72 - sink)
				local b = span(out, "Rail", "Block", p, q, 0.42, 0.5, rail, "Metal", { lod = "both" })
				b.d += 0.12
			end
		end
		s = t
	end
	-- Sleepers.
	local n = 0
	for k = t0 + 1, t1 - 0.5, 3 do
		n += 1
		if not open(k) then
			local p = at(k, 0, 0.24 - sink)
			local _, _, _, yaw, climb = spot(math.clamp(k, 0, len))
			local q = o.seed * 13 + n
			box(out, "Sleeper", "Block", p[1], p[2], p[3], 7 + 0.7 * hash(q, 1), 0.5, 1.5, if hash(q, 2) < 0.5 then Kit.WOOD else Kit.WOOD2, "Wood", { lod = "near", ry = yaw + (hash(q, 3) - 0.5) * 0.09, rx = climb })
		end
	end
	-- (Broken ends hanging over each gap, and a splintered plank.)
	for i, q in gaps do
		for _, side in { -1, 1 } do
			local s2 = if side < 0 then q.s - 0.6 else q.e + 0.6
			if s2 > s0 and s2 < s1 then
				local _, _, _, yaw = Track.at(e, s2)
				for _, a in { -1, 1 } do
					local p = at(s2 - side * 1.7, a * Kit.GAUGE, 0.1)
					box(out, "BentRail", "Block", p[1], p[2], p[3], 0.42, 0.45, 3, Kit.RUST, "Metal", { lod = "near", ry = yaw + a * 0.12, rx = side * (0.35 + 0.2 * hash(i, a + 3)) })
				end
				for k = 0, 2 do
					local p = at(s2 - side * 0.8, (k - 1) * 2.2, -0.5)
					box(out, "Splinter", "Block", p[1], p[2], p[3], 0.7, 0.35, 2.6 + k * 0.5, Kit.WOOD3, "Wood", { lod = "near", ry = yaw + (k - 1) * 0.2, rx = side * 0.5 })
				end
				-- Marker boards at its lip: hop here.
				if side < 0 then
					for _, a in { -1, 1 } do
						local p = at(s2 - 1, a * 4.2, 0)
						box(out, "GapPost", "Block", p[1], p[2] + 1.6, p[3], 0.45, 3.6, 0.45, Kit.WOOD2, "Wood", { lod = "near", ry = yaw })
						box(out, "GapMarker", "Block", p[1], p[2] + 3.5, p[3], 1.5, 1.5, 0.35, "#ffb72e", "Neon", { lod = "both", ry = yaw, rz = math.pi / 4 })
					end
				end
			end
		end
	end
	if o.plain or not o.ground then
		return
	end
	-- The trestle: stringers under the sleepers, and bents down to the ground.
	local every = o.bents or 19
	local list = {}
	for k = t0 + every / 2, t1 - 2, every do
		local b = k
		-- (Never in a gap, nor with its feet on another line.)
		for _, q in gaps do
			if b > q.s - 2 and b < q.e + 2 then
				b = if b - q.s < q.e - b then q.s - 2 else q.e + 2
			end
		end
		table.insert(list, b)
	end
	for s2 = t0, t1 - 4, 12 do
		if not (open(s2 + 1) or open(s2 + 5) or open(s2 + 11)) then
			for _, a in { -1, 1 } do
				span(out, "Stringer", "Block", at(s2, a * 2.4, -0.5), at(math.min(t1, s2 + 12.2), a * 2.4, -0.5), 0.9, 1, Kit.shade(Kit.WOOD2, 0.94), "Wood", { lod = "near" })
			end
		end
	end
	for i, b in list do
		local _, _, _, yaw = Track.at(e, math.clamp(b, 0, len))
		local top = at(b, 0, -1)
		local gy = (o.ground :: any)(top[1], top[3])
		local h = top[2] - gy
		if h > 1.5 then
			local bad = false
			if o.points then
				for _, p in o.points do
					if p[2] < top[2] - 7 and (p[1] - top[1]) ^ 2 + (p[3] - top[3]) ^ 2 < (8.5 + h * 0.08) ^ 2 then
						bad = true
						break
					end
				end
			end
			if not bad then
				local feet = {}
				local lean = math.min(0.12 * h, 5)
				for _, a in { -1, 1 } do
					local foot = at(b, a * (2.8 + lean), -1 - h)
					local head = at(b, a * 2.6, -1.2)
					feet[a] = { foot, head }
					span(out, "TrestlePost", "Block", foot, head, 1.1, 1.1, if (i + a) % 3 == 0 then Kit.WOOD2 else Kit.WOOD, "Wood", { lod = "both" })
				end
				local cap = box(out, "TrestleCap", "Block", top[1], top[2] - 0.6, top[3], 8.4, 1.1, 1.3, Kit.WOOD2, "Wood", { lod = "near" })
				cap.ry = yaw
				local tiers = math.min(3, math.floor(h / 14))
				local function mid(a: number, t: number): { number }
					local f, g = feet[a][1], feet[a][2]
					return { f[1] + (g[1] - f[1]) * t, f[2] + (g[2] - f[2]) * t, f[3] + (g[3] - f[3]) * t }
				end
				for k = 0, tiers - 1 do
					-- (From the top: what's below is lost in the dark.)
					local k1, k0 = 1 - k * 14 / h, 1 - (k + 1) * 14 / h
					span(out, "TrestleGirt", "Block", mid(-1, k0), mid(1, k0), 0.7, 0.9, Kit.WOOD2, "Wood", { lod = "near" })
					span(out, "TrestleBrace", "Block", mid(if (k + i) % 2 == 0 then -1 else 1, k0), mid(if (k + i) % 2 == 0 then 1 else -1, k1), 0.5, 0.7, Kit.WOOD3, "Wood", { lod = "near" })
				end
			end
		end
	end
end

-- A switch's stand by the rails: a round target on an iron post, the arrow over the fork the client
-- turns (Kit.arrow).
function Kit.stand(out: Out, u: number, y: number, v: number, yaw: number)
	local list: Out = {}
	post(list, "StandPost", 0, -1, 0, 5, 0.4, Kit.IRON, "Metal", { lod = "near" })
	box(list, "StandBase", "Block", 0, -0.6, 0, 1.8, 0.8, 1.8, Kit.IRON, "Metal", { lod = "near" })
	box(list, "StandLever", "Block", 0.5, 1.2, 0, 0.3, 3, 0.3, Kit.STEEL, "Metal", { lod = "near", rz = -0.5 })
	box(list, "StandGrip", "Ball", 1.2, 2.5, 0, 0.7, 0.7, 0.7, "#e8433a", "SmoothPlastic", { lod = "near" })
	Kit.place(out, list, u, y, v, yaw)
end
-- The big glowing arrow over a fork: about (0, 0, 0), pointing left (-u) as you ride at it.
function Kit.arrow(): Out
	local out: Out = {}
	box(out, "ArrowShaft", "Block", 1.3, 0, 0, 4.4, 1.3, 0.7, "#ffd35c", "Neon", { lod = "both" })
	for _, a in { -1, 1 } do
		box(out, "ArrowHead", "Block", -1.7, a * 1.05, 0, 3.6, 1.3, 0.72, "#ffd35c", "Neon", { lod = "both", rz = a * 0.72 })
	end
	return out
end

-- ---- What moves ----------------------------------------------------------------------------------------------------------

-- A stamp hammer's frame over the rails, about (0, 0, 0) on them, facing the rider (+v): two iron-shod
-- posts, a cam shaft and wheel, a pair of signal lamps tagged "green" / "red".
function Kit.stamp(out: Out, u: number, y: number, v: number, yaw: number, id: string, foot: number)
	local list: Out = {}
	for _, a in { -1, 1 } do
		box(list, "StampPost", "Block", a * 6, 9 - foot / 2, 0, 2, 20 + foot, 2.4, Kit.WOOD2, "Wood", { lod = "both" })
		box(list, "StampShoe", "Block", a * 6, 0.4, 0, 2.5, 2.4, 2.9, Kit.IRON, "Metal", { lod = "near" })
		box(list, "StampBand", "Block", a * 6, 13, 0, 2.3, 0.7, 2.7, Kit.IRON, "Metal", { lod = "near" })
		box(list, "StampGuide", "Block", a * 4.6, 12.5, 0, 0.7, 12, 0.7, Kit.STEEL, "Metal", { lod = "near" })
		box(list, "StampBrace", "Block", a * 4.6, 17.2, 0, 1, 4, 1, Kit.WOOD, "Wood", { lod = "near", rz = -a * 0.8 })
		-- (A lamp each side, seen well before you're there.)
		post(list, "SignalBox", a * 7.9, 6.2, 0.4, 4.2, 1.9, Kit.IRON, "Metal", { lod = "near" })
		box(list, "SignalLamp", "Ball", a * 7.9, 9.2, 1.1, 1.5, 1.5, 1.5, "#ff4a3a", "Neon", { lod = "both", tag = `red:{id}`, light = if a > 0 then { range = 20, brightness = 1.2, colour = "#ff6a4a" } else nil })
		box(list, "SignalLamp", "Ball", a * 7.9, 7.3, 1.1, 1.5, 1.5, 1.5, "#46e07a", "Neon", { lod = "both", tag = `green:{id}` })
	end
	box(list, "StampBeam", "Block", 0, 19.6, 0, 16, 2.2, 2.8, Kit.WOOD, "Wood", { lod = "both" })
	rod(list, "CamShaft", { -7.6, 17, 1.8 }, { 7.6, 17, 1.8 }, 0.8, Kit.STEEL, "Metal", { lod = "near" })
	rod(list, "CamWheel", { 7.6, 17, 1.8 }, { 8.6, 17, 1.8 }, 6, Kit.IRON, "Metal", { lod = "near" })
	rod(list, "CamHub", { 7.4, 17, 1.8 }, { 8.9, 17, 1.8 }, 1.4, Kit.BRASS, "Metal", { lod = "near" })
	-- The anvil it drops onto, between the rails.
	box(list, "StampAnvil", "Block", 0, 0.45, 0, 3.2, 0.6, 5, Kit.IRON, "Metal", { lod = "near" })
	Kit.place(out, list, u, y, v, yaw)
end
-- The hammer itself, its face at y 0 when it's down.
Kit.STAMP_UP = 10.5 -- how far it lifts
function Kit.hammer(): Out
	local out: Out = {}
	box(out, "HammerHead", "Block", 0, 2.4, 0, 7.6, 3.2, 5, "#59636b", "Metal", { lod = "both" })
	box(out, "HammerFace", "Block", 0, 0.7, 0, 7, 1, 4.4, Kit.STEEL, "Metal", { lod = "both" })
	box(out, "HammerRim", "Block", 0, 3.7, 0, 8, 0.7, 5.4, Kit.IRON, "Metal", { lod = "near" })
	for _, a in { -1, 1 } do
		box(out, "HammerStripe", "Block", a * 1.9, 2.4, 2.54, 1.2, 3.2, 0.1, "#ffc531", "SmoothPlastic", { lod = "near", rz = 0.5 })
	end
	box(out, "HammerStripe", "Block", 0, 2.4, 2.54, 1.2, 3.2, 0.1, "#ffc531", "SmoothPlastic", { lod = "near", rz = 0.5 })
	box(out, "HammerStem", "Block", 0, 9, 0, 1.6, 10, 1.6, Kit.STEEL, "Metal", { lod = "both" })
	return out
end

-- ---- The cart -------------------------------------------------------------------------------------------------------------

-- An ore cart, the rails' top at y 0, facing -v. Tagged: "wheel" (they turn), "bird" and "bill" (the
-- canary, bobbing when she sings), "cage", "lens".
function Kit.cart(colour: string?): Out
	local out: Out = {}
	local C = colour or "#b5562b"
	local lod = "both"
	for _, a in { -1, 1 } do
		box(out, "CartSide", "Block", a * 2.55, 3.1, 0, 0.32, 3.5, 7.8, C, "Metal", { lod = lod, rz = -a * 0.24 })
		box(out, "CartEnd", "Block", 0, 3.05, a * 3.8, 5.1, 3.4, 0.32, shade(C, 0.9), "Metal", { lod = lod })
		box(out, "CartRim", "Block", a * 2.98, 4.85, 0, 0.5, 0.45, 8.3, Kit.STEEL, "Metal", { lod = lod })
		box(out, "CartRim", "Block", 0, 4.85, a * 3.95, 6.4, 0.45, 0.5, Kit.STEEL, "Metal", { lod = lod })
		for _, z in { -2.6, 0, 2.6 } do
			box(out, "CartStrap", "Block", a * 2.75, 3.1, z, 0.2, 3.5, 0.6, Kit.IRON, "Metal", { lod = "near", rz = -a * 0.24 })
			for _, h in { 2, 3.2, 4.3 } do
				box(out, "Rivet", "Ball", a * (2.62 + (h - 3.1) * 0.245 + 0.27), h, z, 0.26, 0.26, 0.26, Kit.STEEL, "Metal", { lod = "fine" })
			end
			if z ~= 0 then
				rod(out, "CartWheel", { a * 1.75, 0.95, z }, { a * 2.25, 0.95, z }, 1.9, Kit.IRON, "Metal", { lod = lod, tag = "wheel" })
				rod(out, "WheelFlange", { a * 1.6, 0.95, z }, { a * 1.78, 0.95, z }, 2.3, shade(Kit.IRON, 0.8), "Metal", { lod = "near", tag = "wheel" })
				rod(out, "WheelHub", { a * 2.2, 0.95, z }, { a * 2.45, 0.95, z }, 0.75, Kit.STEEL, "Metal", { lod = "near", tag = "wheel" })
			end
		end
		for _, q in { -1.5, 1.5 } do
			box(out, "CartStrap", "Block", q, 3.05, a * 4, 0.6, 3.4, 0.16, Kit.IRON, "Metal", { lod = "near" })
		end
		rod(out, "Axle", { -1.8, 0.95, a * 2.6 }, { 1.8, 0.95, a * 2.6 }, 0.4, Kit.IRON, "Metal", { lod = "near" })
		rod(out, "Buffer", { a * 1.5, 1.3, -4.1 }, { a * 1.5, 1.3, -4.9 }, 0.7, Kit.STEEL, "Metal", { lod = "near" })
	end
	box(out, "CartFloor", "Block", 0, 1.5, 0, 4.4, 0.4, 7.4, Kit.WOOD2, "WoodPlanks", { lod = lod })
	box(out, "CartFrame", "Block", 0, 1.15, 0, 2.6, 0.6, 8.6, Kit.IRON, "Metal", { lod = lod })
	box(out, "CartBench", "Block", 0, 2.2, 0.6, 4.1, 0.4, 1.4, Kit.WOOD, "WoodPlanks", { lod = "near" })
	for _, a in { -1, 1 } do
		box(out, "BenchFoot", "Block", a * 1.7, 1.85, 0.6, 0.3, 0.4, 1.2, Kit.IRON, "Metal", { lod = "fine" })
	end
	-- Its headlamp.
	rod(out, "HeadLamp", { 0, 3.9, -4.05 }, { 0, 3.9, -4.8 }, 1.5, Kit.BRASS, "Metal", { lod = "near" })
	rod(out, "HeadLens", { 0, 3.9, -4.78 }, { 0, 3.9, -4.92 }, 1.25, "#fff0c0", "Neon", { lod = "near", tag = "lens" })
	return out
end
-- The brass canary in her cage, hung on the cart's front corner: about (0, 0, 0), the cage's foot.
function Kit.canary(): Out
	local out: Out = {}
	local B = Kit.BRASS
	post(out, "CageFoot", 0, 0, 0, 0.25, 2.1, B, "Metal", { lod = "near", tag = "cage" })
	post(out, "CageRing", 0, 1.75, 0, 0.12, 2, B, "Metal", { lod = "near", tag = "cage" })
	for k = 0, 7 do
		local a = k * math.pi / 4
		local c, s = math.cos(a), math.sin(a)
		rod(out, "CageBar", { c * 0.93, 0.2, s * 0.93 }, { c * 0.93, 1.8, s * 0.93 }, 0.08, B, "Metal", { lod = "near", tag = "cage" })
		rod(out, "CageBar", { c * 0.93, 1.8, s * 0.93 }, { c * 0.6, 2.4, s * 0.6 }, 0.08, B, "Metal", { lod = "near", tag = "cage" })
		rod(out, "CageBar", { c * 0.6, 2.4, s * 0.6 }, { 0, 2.65, 0 }, 0.08, B, "Metal", { lod = "near", tag = "cage" })
	end
	box(out, "CageTop", "Ball", 0, 2.7, 0, 0.34, 0.34, 0.34, B, "Metal", { lod = "near", tag = "cage" })
	box(out, "CagePerch", "Block", 0, 0.62, 0, 1.7, 0.1, 0.1, Kit.WOOD2, "Wood", { lod = "near", tag = "cage" })
	box(out, "BirdBody", "Ball", 0, 1.02, 0.02, 0.76, 0.8, 1, "#ffd21f", "SmoothPlastic", { lod = "near", tag = "bird" })
	box(out, "BirdHead", "Ball", 0, 1.5, -0.28, 0.58, 0.58, 0.58, "#ffdd4a", "SmoothPlastic", { lod = "near", tag = "bird" })
	box(out, "BirdTail", "Block", 0, 0.92, 0.6, 0.28, 0.1, 0.62, "#e9b21a", "SmoothPlastic", { lod = "near", tag = "bird", rx = 0.35 })
	box(out, "BirdBill", "Wedge", 0, 1.47, -0.64, 0.16, 0.16, 0.24, "#ff8a2a", "SmoothPlastic", { lod = "near", tag = "bird", rx = 0 })
	for _, a in { -1, 1 } do
		box(out, "BirdWing", "Ball", a * 0.38, 1.05, 0.1, 0.16, 0.5, 0.76, "#f2bd1c", "SmoothPlastic", { lod = "near", tag = "bird" })
		box(out, "BirdEye", "Ball", a * 0.25, 1.58, -0.45, 0.12, 0.12, 0.12, "#1a1410", "SmoothPlastic", { lod = "fine", tag = "bird" })
	end
	return out
end
Kit.CAGE_AT = { 1.75, 5.1, -3.4 } -- on the cart

-- ---- Odds and ends ---------------------------------------------------------------------------------------------------------

function Kit.crate(out: Out, u: number, y: number, v: number, k: number, turn: number, word: string?)
	local list: Out = {}
	box(list, "Crate", "Block", 0, k / 2, 0, k, k, k, Kit.WOOD, "WoodPlanks", { lod = "both", solid = true })
	for _, a in { -1, 1 } do
		for _, b in { -1, 1 } do
			box(list, "CratePost", "Block", a * k * 0.46, k / 2, b * k * 0.46, k * 0.16, k * 1.03, k * 0.16, Kit.WOOD2, "Wood", { lod = "near" })
		end
		box(list, "CrateRail", "Block", 0, k * 0.915, a * k * 0.5, k * 0.8, k * 0.14, 0.24, Kit.WOOD2, "Wood", { lod = "near" })
		box(list, "CrateRail", "Block", 0, k * 0.08, a * k * 0.5, k * 0.8, k * 0.14, 0.24, Kit.WOOD2, "Wood", { lod = "near" })
	end
	if word then
		box(list, "CrateWord", "Block", 0, k / 2, k / 2 + 0.06, k * 0.7, k * 0.34, 0.1, Kit.WOOD, "SmoothPlastic", { lod = "near", t = 1, text = word, tc = "#2a1d12", ts = "none", ry = math.pi })
	end
	Kit.place(out, list, u, y, v, turn)
end
function Kit.barrel(out: Out, u: number, y: number, v: number, k: number)
	post(out, "Barrel", u, y, v, 3.4 * k, 2.5 * k, Kit.WOOD, "WoodPlanks", { lod = "both", solid = true })
	post(out, "BarrelBelly", u, y + 0.9 * k, v, 1.6 * k, 2.72 * k, Kit.WOOD, "WoodPlanks", { lod = "near" })
	for _, h in { 0.5, 2.7 } do
		post(out, "BarrelHoop", u, y + h * k, v, 0.24 * k, 2.8 * k, Kit.IRON, "Metal", { lod = "near" })
	end
	post(out, "BarrelLid", u, y + 3.4 * k, v, 0.1, 2.1 * k, Kit.WOOD2, "WoodPlanks", { lod = "near" })
end
-- A pickaxe leaning on something at its +v side.
function Kit.pick(out: Out, u: number, y: number, v: number, yaw: number)
	local list: Out = {}
	box(list, "PickHaft", "Block", 0, 2.4, 0, 0.3, 4.9, 0.32, Kit.WOOD, "Wood", { lod = "near", rx = 0.2 })
	for _, a in { -1, 1 } do
		box(list, "PickArm", "Block", a * 0.75, 4.6, 0.45, 1.5, 0.34, 0.34, "#7c868e", "Metal", { lod = "near", rz = -a * 0.2 })
		box(list, "PickPoint", "Wedge", a * 1.65, 4.36, 0.45, 0.3, 0.7, 0.3, Kit.STEEL, "Metal", { lod = "fine", rz = a * (HALF_PI + 0.35) })
	end
	Kit.place(out, list, u, y, v, yaw)
end
-- A page of the logbook pinned to a post by a lantern, tagged "page"; it faces +v before it's turned.
function Kit.page(out: Out, u: number, y: number, v: number, yaw: number, light: any?)
	local list: Out = {}
	post(list, "PagePost", 0, -0.5, 0, 9, 1.1, Kit.WOOD2, "Wood", { lod = "near" })
	box(list, "PageBoard", "Block", 0, 5.4, 0.7, 4.4, 5, 0.4, Kit.WOOD, "WoodPlanks", { lod = "near" })
	box(list, "PageRoof", "Block", 0, 8.4, 1, 5.4, 0.4, 2.2, Kit.WOOD2, "WoodPlanks", { lod = "near", rx = 0.3 })
	box(list, "Page", "Block", 0, 5.4, 0.96, 2.9, 3.7, 0.1, "#f3e3bd", "SmoothPlastic", { lod = "near", tag = "page", rz = 0.05 })
	for k = 0, 4 do
		box(list, "PageLine", "Block", -0.1 + 0.05 * k, 6.6 - k * 0.5, 1.03, 2.1 - (k % 3) * 0.35, 0.12, 0.04, "#6b5138", "SmoothPlastic", { lod = "near", tag = "page", rz = 0.05 })
	end
	box(list, "PagePin", "Ball", 0, 7.05, 1.06, 0.32, 0.32, 0.32, "#e8433a", "SmoothPlastic", { lod = "near" })
	Kit.lantern(list, -3.6, -0.4, 0.6, false, light, 1.1)
	Kit.place(out, list, u, y, v, yaw)
end
-- Birdie's mark: a little bird in chalk, on whatever faces +v before it's turned.
function Kit.chalk(out: Out, u: number, y: number, v: number, yaw: number, k: number)
	local list: Out = {}
	local W: Extra = { lod = "near" }
	local function line(a: number, b: number, w: number, r: number)
		local e = table.clone(W)
		e.rz = r
		box(list, "ChalkBird", "Block", a * k, b * k, 0, w * k, 0.22 * k, 0.08, "#fff8e6", "Neon", e)
	end
	line(0, 0, 1.6, 0.25)
	line(-0.2, 0.55, 1.5, 0.5)
	line(0.75, 0.55, 0.8, -0.9)
	line(1.05, 0.95, 0.5, 0.2)
	line(1.4, 0.95, 0.4, -0.35)
	line(-0.95, -0.05, 0.8, 0.75)
	line(0.05, -0.42, 0.4, 1.4)
	line(0.35, -0.4, 0.4, 1.4)
	Kit.place(out, list, u, y, v, yaw)
end

return Kit
