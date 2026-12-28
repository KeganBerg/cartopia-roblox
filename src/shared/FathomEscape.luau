--!strict
-- The way out of Fathom (shared/Fathom): through the Sea Gate and up the old Mango Key tunnel, the
-- water let go behind and coming after them. How the tunnel runs, what's in the way, the wave and
-- the three flood doors that hold it back, and what it's built from. client/FathomEscape runs it;
-- once it's been done the same tunnel is a dry road with its lamps lit.
--
-- s: studs along it from the gate; u: across, + to the right going up. The town's frame (a east, b
-- south, y over its roads), far up over the town where nothing else is. Plain arithmetic.

local function shared(name: string): any
	local env = (getfenv(1) :: any)
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end
local Kit = shared("IslandKit")
local F = shared("FathomKit")
local Places = shared("FathomPlaces")

local Escape = {}

type Out = { any }
local PI, HALF_PI = math.pi, math.pi / 2
local box, post, rod, hash = Kit.box, Kit.post, Kit.rod, Kit.hash

-- ---- How it runs --------------------------------------------------------------------------------

Escape.LEG, Escape.R = 900, 130 -- three long straights, and the bends between them
local LEG, R = Escape.LEG, Escape.R
local BEND = PI * R
Escape.LENGTH = LEG * 3 + BEND * 2
Escape.WEST, Escape.EAST = -500, 400
Escape.Y, Escape.RISE = 330, 150 -- how high it starts (over the town's roads), how far it climbs
Escape.PITCH = math.atan2(Escape.RISE, Escape.LENGTH) -- (nose up)
-- (a, y, b) at s, and which way it's heading (a car's yaw: nose to -z at 0).
function Escape.at(s: number): (number, number, number, number)
	local y = Escape.Y + Escape.RISE * math.clamp(s / Escape.LENGTH, -0.1, 1.1)
	if s < LEG then
		return Escape.WEST + s, y, -260, -HALF_PI
	end
	s -= LEG
	if s < BEND then
		local an = s / R -- (round to the right: from heading east, by south, to west)
		return Escape.EAST + math.sin(an) * R, y, -130 - math.cos(an) * R, -HALF_PI - an
	end
	s -= BEND
	if s < LEG then
		return Escape.EAST - s, y, 0, -HALF_PI - PI
	end
	s -= LEG
	if s < BEND then
		local an = s / R -- (and to the left, back to the east)
		return Escape.WEST - math.sin(an) * R, y, 130 - math.cos(an) * R, -HALF_PI - PI + an
	end
	s -= BEND
	return Escape.WEST + s, y, 260, -HALF_PI
end
-- A place beside it: u studs to the right of the middle.
function Escape.beside(s: number, u: number): (number, number, number, number)
	local a, y, b, yaw = Escape.at(s)
	return a + math.cos(yaw) * u, y, b - math.sin(yaw) * u, yaw
end
-- How far along (a, b) is, and how far to the right, looked for round `near`.
function Escape.where(a: number, b: number, near: number?): (number, number)
	local best, bs = math.huge, 0
	local from, to = if near then near - 90 else 0, if near then near + 90 else Escape.LENGTH
	local function look(s: number)
		local pa, _, pb = Escape.at(s)
		local d = (a - pa) ^ 2 + (b - pb) ^ 2
		if d < best then
			best, bs = d, s
		end
	end
	for s = from, to, 10 do
		look(s)
	end
	local mid = bs
	for s = mid - 10, mid + 10, 1 do
		look(s)
	end
	local pa, _, pb, yaw = Escape.at(bs)
	return bs, (a - pa) * math.cos(yaw) - (b - pb) * math.sin(yaw)
end

Escape.START = 24 -- where they come in from the gate
Escape.DOORS = { LEG + BEND + 40, LEG * 2 + BEND * 2 + 40 } -- the flood doors; the last is the way out
Escape.OUT = Escape.LENGTH - 60
-- A spot from s on where the camera, 30 behind a car at rest, hangs just past a ceiling lamp (they're
-- 24 apart) and not right under one, which would fill the top of the view.
local function clear(s: number): number
	return math.ceil(s / 24) * 24
end
Escape.CALM = clear(Escape.DOORS[2] + 34) -- where they come in once it's a dry road
Escape.TOP, Escape.ACCEL = 62, 46 -- how it's driven
Escape.LEAST = 40 -- seconds nobody could do it under (server/Fathom)
-- Which stretch s is in: 1, 2 or 3.
function Escape.stretch(s: number): number
	local n = 1
	for _, d in Escape.DOORS do
		n += if s > d + 14 then 1 else 0
	end
	return n
end
-- Where they start again when it's caught them: just past the last door they made it through.
function Escape.from(n: number): number
	return if n <= 1 then Escape.START else clear(Escape.DOORS[n - 1] + 34)
end

-- ---- The wave -----------------------------------------------------------------------------------

Escape.HEAD = 130 -- how far behind it starts
Escape.CLEAR = 9 -- how far behind the camera its wall keeps, so it never swallows the view
Escape.HOLD = 2.6 -- seconds a flood door holds it
-- Its place `dt` later: never far behind for long, and never quite as fast as a car that keeps going.
function Escape.wave(w: number, s: number, dt: number): number
	local gap = s - w
	-- (Well behind, as when a flood door's held it, it comes on faster till it's near again.)
	return w + (50 + math.clamp((gap - 60) / 70, 0, 1) * 13 + math.max(0, gap - 130) / 7) * dt
end

-- Where its wall is drawn, with the camera at `cam` along the tunnel: where it is, unless that's on
-- top of the camera while it looks on up the tunnel (the wash still runs on ahead to the car).
function Escape.wall(w: number, s: number, cam: number): number
	return if cam < s then math.min(w, cam - Escape.CLEAR) else w
end

-- What's in the way { s, side (1 right, -1 left), kind }: each leaves the other side clear.
export type Block = { s: number, side: number, kind: string }
Escape.BLOCKS = {
	{ s = 190, side = 1, kind = "slab" },
	{ s = 310, side = -1, kind = "van" },
	{ s = 430, side = 1, kind = "jet" },
	{ s = 540, side = -1, kind = "slab" },
	{ s = 660, side = 1, kind = "barrier" },
	{ s = 790, side = -1, kind = "jet" },
	{ s = 1440, side = -1, kind = "van" },
	{ s = 1540, side = 1, kind = "slab" },
	{ s = 1640, side = -1, kind = "barrier" },
	{ s = 1735, side = 1, kind = "jet" },
	{ s = 1830, side = 1, kind = "van" },
	{ s = 1930, side = -1, kind = "slab" },
	{ s = 2030, side = 1, kind = "barrier" },
	{ s = 2120, side = -1, kind = "jet" },
	{ s = 2770, side = 1, kind = "van" },
	{ s = 2860, side = -1, kind = "slab" },
	{ s = 2945, side = 1, kind = "jet" },
	{ s = 3030, side = 1, kind = "barrier" },
	{ s = 3115, side = -1, kind = "van" },
	{ s = 3200, side = 1, kind = "slab" },
	{ s = 3285, side = -1, kind = "jet" },
} :: { Block }
Escape.NARROW = 2 -- how much of the middle they take: from the wall to this far short of it
-- How hard a jet pushes a car at (s, u) across, studs a second.
function Escape.push(s: number, u: number): number
	for _, q in Escape.BLOCKS do
		if q.kind == "jet" and math.abs(s - q.s) < 5 then
			return -q.side * 15 * math.clamp((12 + u * q.side) / 20, 0.25, 1)
		end
	end
	return 0
end

-- ---- What it's built from -----------------------------------------------------------------------

Escape.STEP = 24
Escape.COUNT = math.ceil((Escape.LENGTH + 24) / Escape.STEP)
local TILE, DADO, WALL = "#8d9c97", "#2f6a70", "#3a474c"
-- Length i (from 0) of the tunnel, in a frame at its middle, its v running back down it (nose to
-- -v): client/FathomEscape puts them up as they're come to. lit: once it's a dry road again.
function Escape.bay(i: number, lit: boolean): Out
	local out: Out = {}
	local s = (i + 0.5) * Escape.STEP
	local bent = (s > LEG - 20 and s < LEG + BEND + 20) or (s > LEG * 2 + BEND - 20 and s < LEG * 2 + BEND * 2 + 20)
	local L = Escape.STEP + (if bent then 2.7 else 0.1)
	local H, T = 13, 17
	local e2 = (i % 2) * 0.03 -- (neighbours a hair apart where they lap)
	box(out, "RiseRoad", "Block", 0, -0.7 - e2, 0, 22, 1.4, L, "#4a555a", "Asphalt", { lod = "both", solid = true })
	box(out, "RiseRoof", "Block", 0, T + 0.8 + e2, 0, H * 2 + 3, 1.6, L, WALL, "Concrete", { lod = "both", solid = true })
	for e = -1, 1, 2 do
		box(out, "RiseWalk", "Block", e * 12.2, -0.2 - e2, 0, 2.6, 1.6, L, "#7f8e90", "Concrete", { lod = "both", solid = true })
		box(out, "RiseWall", "Block", e * (H + 0.7 + e2), T / 2, 0, 1.4, T + 0.4, L, TILE, "CeramicTiles", { lod = "both", solid = true })
		box(out, "RiseDado", "Block", e * (H - 0.05 + e2), 3, 0, 0.3, 4.4, L, DADO, "CeramicTiles", { lod = "both" })
		box(out, "RiseBand", "Block", e * (H - 0.08 + e2), 5.5, 0, 0.36, 0.5, L, F.BRASS, "Metal", { lod = "both" })
		local p = box(out, "RiseHaunch", "Block", e * (H - 1.5 + e2), T - 1.2, 0, 5.6, 0.8, L, "#76847f", "CeramicTiles", { lod = "both" })
		p.rz = -e * PI / 4
		rod(out, "RisePipe", { e * (H - 0.7), 11.6, -L / 2 }, { e * (H - 0.7), 11.6, L / 2 }, 0.7, F.VERDIGRIS, "Metal", { lod = "both" })
		box(out, "RiseClip", "Block", e * (H - 0.5), 11.6, 0, 1, 1.1, 0.5, F.BRASS_DARK, "Metal", { lod = "near" })
		-- (Arrows along the wall: this way up. Round a bend only on the outside, the wall you're
		-- looking at: the inside's would seem to point back across the road.)
		if i % 2 == 0 and not (bent and e == (if s < LEG * 2 then 1 else -1)) then
			for q = -1, 1, 2 do
				local c = box(out, "RiseArrow", "Block", e * (H - 0.24), 8.4 + q * 0.62, 0, 0.12, 0.5, 2.2, if lit then "#ffe9a8" else "#ffb03a", "Neon", { lod = "both" })
				c.rx = -q * 0.62
			end
		end
	end
	-- Lamps: amber and every other one out while the sea's coming; warm, all of them, after.
	local on = lit or i % 2 == 0
	local col = if lit then F.WARM else "#ff9a3c"
	box(out, "RiseLampCase", "Block", 0, T - 0.1, 0, 1.8, 0.6, 7, "#5f6f72", "Metal", { lod = "both" })
	box(out, "RiseLamp", "Block", 0, T - 0.5, 0, 1.2, 0.3, 6.2, if on then col else "#3f4a4c", if on then "Neon" else "SmoothPlastic", { lod = "both", light = if on then { range = 34, brightness = if lit then 0.8 else 1, colour = col } else nil })
	box(out, "RiseDash", "Block", 0, 0.04, 0, 0.6, 0.1, 8, "#e6ecea", "SmoothPlastic", { lod = "both" })
	if not lit then
		-- Water down the walls and over the road.
		for k = 0, 2 do
			if hash(i, k + 3) < 0.6 then
				local e = if hash(i, k + 5) < 0.5 then -1 else 1
				box(out, "RiseSeep", "Block", e * (H - 0.3), 6, (hash(i, k + 7) - 0.5) * 18, 0.14, 12, 0.35 + 0.5 * hash(i, k + 9), "#bfeef6", "SmoothPlastic", { lod = "near", t = 0.5 })
			end
		end
		-- (Three pools run together, so no puddle's a plain round one.)
		local pu, pv, pr = (if hash(i, 11) < 0.5 then -1 else 1) * (2.4 + 5 * hash(i, 16)), (hash(i, 12) - 0.5) * 13, 2.1 + 1.1 * hash(i, 13)
		local taken = false -- (none where something's come down on the road: it would lie under it)
		for _, q in Escape.BLOCKS do
			taken = taken or math.abs(q.s - s) < Escape.STEP
		end
		for k = 0, if taken then -1 else 2 do
			local an = hash(i, 14) * 6 + k * 2.3
			local far = if k == 0 then 0 else pr * (0.8 + 0.4 * hash(i, 15 + k))
			local p = box(out, "RisePuddle", "Egg", pu + math.sin(an) * far, 0.055 + k * 0.012, pv + math.cos(an) * far, pr * (2 - k * 0.4), 0.1, pr * (3 - k * 0.5), "#2b434b", "SmoothPlastic", { lod = "near", t = 0.25 })
			p.ry = an * 0.5
		end
	end
	return out
end

-- What's in the way, in a frame like a bay's; its side already in it.
function Escape.block(q: Block): Out
	local out: Out = {}
	local e = q.side
	local n = math.floor(q.s)
	if q.kind == "slab" then
		-- A piece of the roof come down, its bars sticking out.
		local p = box(out, "FallenSlab", "Block", e * 7.4, 2.2, 0, 11, 2, 9, WALL, "Concrete", { lod = "both", solid = true })
		p.rz, p.ry = e * 0.3, 0.2
		for k = 0, 5 do
			local r = box(out, "Rubble", "Block", e * (3.6 + 8.6 * hash(n, k)), 0.8, (hash(n, k + 7) - 0.5) * 13, 1.6 + 2.2 * hash(n, k + 14), 1.8, 1.6 + 1.8 * hash(n, k + 21), if k % 2 == 0 then "#6d7b7e" else TILE, "Concrete", { lod = "both", solid = k < 2 })
			r.ry, r.rz = k * 1.3, 0.3
		end
		for k = 0, 3 do
			rod(out, "SlabBar", { e * 3, 1 + k * 0.1, -3 + k * 2 }, { e * 1.9, 2.2 + hash(n, k + 30), -3 + k * 2 }, 0.24, "#8a5a3a", "Metal", { lod = "near" })
		end
		box(out, "RoofHole", "Block", e * 7, 16.9, 0, 9, 0.4, 8, "#0a1114", "SmoothPlastic", { lod = "both" })
	elseif q.kind == "van" then
		-- A van left where it stood in opening week, slewed across a lane.
		local g: Out = {}
		box(g, "OldVanBody", "Block", 0, 4.2, 0, 7, 5, 14, "#c96a4a", "Metal", { lod = "both", solid = true })
		box(g, "OldVanRoof", "Block", 0, 6.95, 0.6, 6.6, 0.7, 12.2, "#f0e2c4", "Metal", { lod = "both" })
		box(g, "OldVanNose", "Block", 0, 2.9, -7.4, 6.6, 2.6, 1.6, "#c96a4a", "Metal", { lod = "both" })
		box(g, "OldVanGlass", "Block", 0, 5.3, -7.02, 6, 1.9, 0.2, "#23404a", "SmoothPlastic", { lod = "both" })
		box(g, "OldVanBand", "Block", 0, 3.4, 0, 7.12, 0.7, 14.1, "#f0e2c4", "Metal", { lod = "both" })
		for s = -1, 1, 2 do
			for k = 0, 2 do
				box(g, "OldVanGlass", "Block", s * 3.52, 5.3, -4 + k * 4.2, 0.14, 1.8, 3.2, "#23404a", "SmoothPlastic", { lod = "near" })
			end
			for _, v in { -4.4, 4.4 } do
				box(g, "OldVanTyre", "Cylinder", s * 3.1, 1.5, v, 1.3, 3, 3, "#1c2326", "SmoothPlastic", { lod = "both" })
				box(g, "OldVanHub", "Cylinder", s * 3.3, 1.5, v, 1.1, 1.5, 1.5, "#c9d6d2", "Metal", { lod = "near" })
			end
			box(g, "OldVanLamp", "Ball", s * 2.4, 3, -8.2, 1.1, 1.1, 0.7, "#f6efd0", "SmoothPlastic", { lod = "near" })
			box(g, "OldVanTail", "Block", s * 2.8, 3, 7.05, 0.8, 1, 0.14, "#ff5a3c", "Neon", { lod = "both" })
			box(g, "OldVanRack", "Block", s * 2.6, 7.5, 0.6, 0.3, 0.3, 10, F.BRASS, "Metal", { lod = "near" })
		end
		box(g, "OldVanCase", "Block", -0.6, 8.1, -1, 3.2, 1.4, 2.6, "#8a5a3a", "Fabric", { lod = "near" })
		box(g, "OldVanCase", "Block", 0.8, 8, 2.6, 2.4, 1.2, 3, "#3f7f86", "Fabric", { lod = "near" })
		local an = e * 0.24
		for _, p in g do
			p.u, p.v = e * 7.3 + p.u * math.cos(an) + p.v * math.sin(an), p.v * math.cos(an) - p.u * math.sin(an)
			p.ry = (p.ry or 0) + an
			table.insert(out, p)
		end
	elseif q.kind == "barrier" then
		-- Works barriers and cones across a lane, still blinking.
		for k = 0, 1 do
			local v = k * 4 - 2
			for s = -1, 1, 2 do
				post(out, "BarrierLeg", e * 7.4 + s * 4.6, 0, v, 4, 0.5, "#dfe6e2", "Metal", { lod = "both", solid = true })
			end
			for j = 0, 5 do
				box(out, "BarrierBoard", "Block", e * 7.4 - 4.6 + j * 1.84, 3.2, v, 1.84, 1.5, 0.4, if j % 2 == 0 then "#e5654b" else "#f4f1ea", "SmoothPlastic", { lod = "both", solid = true })
			end
			box(out, "BarrierLamp", "Ball", e * 7.4 - e * 4.6, 4.6, v, 1.3, 1.3, 1.3, "#ffb03a", "Neon", { lod = "both", light = { range = 18, brightness = 1.2, colour = "#ffb03a" } })
		end
		for k = 0, 2 do
			local v = 7 + k * 5
			box(out, "ConeFoot", "Block", e * (9 - k * 2), 0.15, v, 2.2, 0.3, 2.2, "#c8452f", "SmoothPlastic", { lod = "near" })
			for j = 0, 3 do
				post(out, "Cone", e * (9 - k * 2), 0.3 + j * 0.7, v, 0.72, 1.6 - j * 0.38, if j == 2 then "#f4f1ea" else "#f0703a", "SmoothPlastic", { lod = "both" })
			end
		end
	else
		-- A pipe burst: a jet of water clean across the tunnel.
		rod(out, "JetPipe", { e * 13, 5, 0 }, { e * 11.4, 5, 0 }, 2.2, F.VERDIGRIS, "Metal", { lod = "both" })
		rod(out, "JetCollar", { e * 12, 5, 0 }, { e * 11.6, 5, 0 }, 2.9, F.BRASS, "Metal", { lod = "both" })
		for k = 0, 3 do
			rod(out, "JetWater", { e * (11 - k * 5.6), 5 - k * k * 0.28, 0 }, { e * (11 - (k + 1) * 5.6), 5 - (k + 1) ^ 2 * 0.28, 0 }, 1.6 + k * 0.7, if k % 2 == 0 then "#d8f6fa" else "#bfeef8", "SmoothPlastic", { lod = "both", t = 0.35 + k * 0.08, tag = "jet" })
		end
	end
	return out
end

-- A flood door's frame across the tunnel, its number over it; and the door itself, down (its foot
-- at y = 0), which client/FathomEscape drops behind them.
function Escape.frame(n: number, last: boolean): Out
	local out: Out = {}
	for e = -1, 1, 2 do
		box(out, "FloodJamb", "Block", e * 12.6, 8.5, 0, 2.6, 17, 5, "#4d6a70", "Metal", { lod = "both", solid = true })
		for k = 0, 3 do
			box(out, "FloodBolt", "Ball", e * 11.4, 2.4 + k * 4, 2.6, 0.8, 0.8, 0.5, F.BRASS, "Metal", { lod = "near" })
		end
		for k = 0, 5 do
			local p = box(out, "FloodStripe", "Block", e * 11.28, 1.6 + k * 2.2, 0, 0.1, 1.1, 5, if k % 2 == 0 then "#f2b233" else "#22282b", "SmoothPlastic", { lod = "both" })
			p.rx = 0
		end
		box(out, "FloodLamp", "Ball", e * 9.6, 13.2, 3.1, 1.6, 1.6, 1.6, if last then "#6ff2c0" else "#ff7a3c", "Neon", { lod = "both", light = { range = 30, brightness = 1.6, colour = if last then "#6ff2c0" else "#ff7a3c" } })
	end
	box(out, "FloodHead", "Block", 0, 15.6, 0, 26, 3.4, 5, "#4d6a70", "Metal", { lod = "both" })
	Places.board(out, 0, 15.2, 2.9, 15, 2.6, if last then "MANGO KEY" else `FLOOD DOOR {n}`, PI)
	return out
end
function Escape.door(): Out
	local out: Out = {}
	box(out, "FloodDoor", "Block", 0, 8, 0, 23, 16, 1.4, "#6f8a8c", "Metal", { lod = "both", solid = true })
	for k = 0, 3 do
		box(out, "FloodRib", "Block", 0, 2 + k * 4, -0.9, 22.6, 0.9, 0.7, F.VERDIGRIS, "Metal", { lod = "both" })
	end
	box(out, "FloodFoot", "Block", 0, 0.5, 0, 23, 1, 1.8, "#f2b233", "Metal", { lod = "both" })
	return out
end

-- The wave: a breaker as high as the tunnel, curling over at the top, its foot at v = 0 and the rest
-- behind it (+v).
local FACE = { { 0.6, 0.2 }, { 3.2, 1.3 }, { 5.2, 3.4 }, { 6.2, 6 }, { 6, 8.8 }, { 4.6, 11.2 }, { 2.2, 12.9 }, { -0.8, 13.5 }, { -3.2, 12.7 }, { -4.6, 11 } } -- { v, y }
local WATER = { "#15606f", "#1a6f7f", "#208090", "#2992a1", "#36a5b2", "#48b8c2", "#63cad1", "#86dadd", "#b2eaea" }
function Escape.surge(): Out
	local out: Out = {}
	box(out, "SurgeWater", "Block", 0, 6.2, 19, 25.8, 12.4, 24, "#1d7484", "SmoothPlastic", { lod = "both" })
	for k = 1, #FACE - 1 do
		local p, q = FACE[k], FACE[k + 1]
		-- (Thicker at the foot, thin where it curls over; the roll in each bend keeps it round.)
		local thick = 2.8 - 0.2 * k
		Kit.span(out, "SurgeFace", "Block", { 0, p[2], p[1] }, { 0, q[2], q[1] }, 25.8, thick, WATER[k], "SmoothPlastic", { lod = "both" })
		rod(out, "SurgeRoll", { -12.8, q[2], q[1] }, { 12.8, q[2], q[1] }, thick, WATER[k], "SmoothPlastic", { lod = "both" })
	end
	-- White water drawn up the face in long threads.
	for n = 0, 18 do
		local u = -11.6 + 23.2 * (n + 0.5) / 19 + (hash(n, 41) - 0.5) * 1
		local last = 3 + math.floor(4.9 * hash(n, 43))
		for k = 1 + math.floor(2 * hash(n, 47)), last do
			local p, q = FACE[k], FACE[k + 1]
			local d = (0.14 + 0.3 * hash(n, 53) ^ 2) * (if k == last then 0.6 else 1)
			local off = 1.35 - 0.1 * k
			-- (Out from the middle of the water to the side it's seen from.)
			local dv, dy = q[1] - p[1], q[2] - p[2]
			local l = math.sqrt(dv * dv + dy * dy)
			local ov, oy = -dy / l * off, dv / l * off
			local w0, w1 = math.sin(n * 2 + k) * 0.35, math.sin(n * 2 + k + 1) * 0.35
			rod(out, "SurgeThread", { u + w0, p[2] + oy, p[1] + ov }, { u + w1, q[2] + oy, q[1] + ov }, d, if n % 3 == 0 then "#d8f4f5" else "#8fd3da", "SmoothPlastic", { lod = "near" })
		end
	end
	-- The crest breaking: big soft lumps along the lip, small ones thrown off it.
	for k = 0, 33 do
		local row = k % 3
		local u = -12 + 24 * (k + hash(k, 3)) / 34
		local d = if row == 2 then 0.45 + 0.65 * hash(k, 7) else 1.9 + 1.9 * hash(k, 7) ^ 2
		local y = if row == 0 then 12.6 + 0.9 * hash(k, 5) elseif row == 1 then 10.1 + 2 * hash(k, 5) else 6.4 + 7 * hash(k, 5)
		local v = if row == 0 then -2.4 + 1.6 * hash(k, 9) elseif row == 1 then -4.7 + 0.8 * hash(k, 9) else -9 + 4 * hash(k, 9)
		box(out, "SurgeFoam", "Egg", u, y, v, d * 1.35, d, d * 1.1, if k % 4 == 0 then "#dff6f8" else "#f8ffff", "SmoothPlastic", { lod = if row == 2 then "near" else "both" })
	end
	-- And the churn along its foot.
	for k = 0, 23 do
		local d = 1.7 + 1.7 * hash(k, 17)
		box(out, "SurgeChurn", "Egg", -12 + 24 * (k + hash(k, 13)) / 24, 0.5 + 1.1 * hash(k, 15), 0.2 + 2.8 * hash(k, 19), d * 1.4, d, d * 1.2, if k % 3 == 0 then "#d5f1f3" else "#f4ffff", "SmoothPlastic", { lod = "both" })
	end
	return out
end
-- What runs out ahead of it over the road: a thin sheet of water with a lacy edge, low enough to
-- see over from behind the car. Its edge at v = 0.
function Escape.wash(): Out
	local out: Out = {}
	box(out, "WashWater", "Block", 0, 0.4, 24, 24.8, 0.36, 40, "#3fa3b0", "SmoothPlastic", { lod = "both", t = 0.25 })
	for k = 0, 12 do
		local u = -11.6 + 23.2 * k / 12
		local run = 4 + 3 * hash(k, 21)
		box(out, "WashTongue", "Egg", u, 0.42, 4.4 + run * 0.1, 3.4, 0.5, run + 3, if k % 2 == 0 then "#eafafa" else "#f8ffff", "SmoothPlastic", { lod = "both" })
	end
	for k = 0, 19 do
		local d = 0.8 + 1.1 * hash(k, 27)
		box(out, "WashFoam", "Egg", -11.6 + 23.2 * hash(k, 23), 0.6, 7 + 34 * hash(k, 25), d * 2, d * 0.6, d * 3, "#eafafa", "SmoothPlastic", { lod = if k % 2 == 0 then "both" else "near" })
	end
	return out
end

-- The far end: daylight.
function Escape.mouth(): Out
	local out: Out = {}
	box(out, "Daylight", "Block", 0, 8, 0, 26, 18, 1, "#fff6dc", "Neon", { lod = "both", light = { range = 60, brightness = 2, colour = "#ffeec4" } })
	return out
end
-- The dark where the built tunnel stops for now, both ways: client/FathomEscape keeps one at each end.
function Escape.dark(calm: boolean): Out
	local out: Out = {}
	box(out, "RiseDark", "Block", 0, 8, 0, 34, 26, 1, if calm then "#26343a" else "#0d1a20", "SmoothPlastic", { lod = "both" })
	return out
end
-- The near end, shut behind.
function Escape.back(): Out
	local out: Out = {}
	box(out, "RiseEnd", "Block", 0, 8, 0, 29, 20, 2, "#05090b", "SmoothPlastic", { lod = "both", solid = true })
	return out
end

return Escape
