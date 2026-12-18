--!strict
-- Meridian's harbour: the Seaport's corner block (Kegan, 2026-12-15: "a seaport ... district").
-- One whole block at the city's back corner (shared/Metro.LANDMARKS) is a dock basin with quays
-- round it, the street's sidewalks still running along its four sides:
--   - the basin: water a few studs under the quays (Metro cuts the street's slab away under it),
--     stone quay walls with coping, mooring bollards, rubber fenders and ladders
--   - the south quay: a container yard (stacks of shipping containers in the lines' colours) and
--     two harbour cranes on rails, their jibs out over the water
--   - the west quay: the fish market hall (open sides, stalls of fish on ice, crates) and a
--     fishing trawler moored alongside
--   - a timber pier out into the basin with the harbour's lighthouse at its head (its lamp lit
--     after dark), a tug moored by it; a jetty off the north quay with yachts either side
--   - the harbour master's office, an anchor on a plinth, lamps, crates, barrels, lobster pots,
--     life rings, benches and gulls about the quays
-- An invisible rail along every quay edge (and the piers' sides) keeps cars and players out of
-- the water.
--
-- Pieces in shared/FarmProps' shape, in the block's frame: u, v from the block's middle, y from
-- the frame (the street's top is SINK: 0.6; the quays' top G). Plain arithmetic: shared/Metro,
-- the tests and the preview tools use it.

local Harbour = {}

type Piece = { [string]: any }
type Prop = (name: string, u: number, v: number, y: number, turn: number, extra: { [string]: any }?) -> ()

local HALF_PI = math.pi / 2
local SINK = 0.6 -- the frame's y of the street's top (shared/Metro's SINK): props stand at y over it

Harbour.I, Harbour.J = 18, 9 -- the block (shared/Metro: between U_LINES[I], [I + 1], V_LINES[J], [J + 1])
Harbour.G = 1.0 -- the quays' top (the block's cobbles), in the frame
Harbour.WATER = -2.0 -- the water's top: 3 studs under the quays
Harbour.BED = -11.4 -- the basin's floor
-- The basin, in the block's frame (the block's lots reach 163 from its middle).
Harbour.BASIN = { u0 = -55, u1 = 140, v0 = -45, v1 = 140 }
-- The lighthouse pier (from the south quay) and the yachts' jetty (from the north quay).
Harbour.PIER = { u = 60, w = 14, v1 = 56 } -- its head: a deck round the lighthouse
Harbour.HEAD = { u = 60, v = 66, w = 22, d = 20 }
Harbour.JETTY = { u = -2, w = 6, v0 = 78 }
Harbour.LIGHT = { u = 60, v = 66 }

local G, WY, BED = Harbour.G, Harbour.WATER, Harbour.BED
local B = Harbour.BASIN

local function hash(a: number, b: number): number
	local n = bit32.bxor(a * 73856093 % 4294967296, b * 19349663 % 4294967296)
	n = bit32.bxor(n, bit32.rshift(n, 13))
	n = (n * 1103515) % 4294967296
	n = bit32.bxor(n, bit32.rshift(n, 16))
	return n / 4294967296
end

-- Is (u, v) (the block's frame) over the basin's water?
function Harbour.inBasin(u: number, v: number, margin: number?): boolean
	local m = margin or 0
	return u > B.u0 - m and u < B.u1 + m and v > B.v0 - m and v < B.v1 + m
end

-- The basin's own pieces, always drawn with the city's ground (shared/Metro.fixed): the water, the
-- bed under it and the quay walls down to it. Same frame (u, v from the block's middle).
function Harbour.fixed(winter: boolean): { Piece }
	local out: { Piece } = {}
	local cu, cv = (B.u0 + B.u1) / 2, (B.v0 + B.v1) / 2
	local W, D = B.u1 - B.u0, B.v1 - B.v0
	table.insert(out, { n = "HarbourWater", s = "Block", u = cu, y = WY - 0.2, v = cv, w = W, h = 0.4, d = D, c = if winter then "#3f6878" else "#2b7590", m = "Glass", t = 0.2 })
	table.insert(out, { n = "HarbourBed", s = "Block", u = cu, y = BED - 0.5, v = cv, w = W, h = 1, d = D, c = "#1f2f33", m = "Slate", solid = true })
	local wall, wallM = "#6f6a62", "Slate"
	local h = G - BED
	for _, q in { { B.u0 + 0.75, cv, 1.5, D }, { B.u1 - 0.75, cv, 1.5, D }, { cu, B.v0 + 0.75, W - 3, 1.5 }, { cu, B.v1 - 0.75, W - 3, 1.5 } } do
		table.insert(out, { n = "QuayWall", s = "Block", u = q[1], y = BED + h / 2, v = q[2], w = q[3], h = h, d = q[4], c = wall, m = wallM, solid = true })
	end
	return out
end

-- ---- Helpers ------------------------------------------------------------------------------------

-- A thing in its own frame (x across, z along its heading, y up), placed at (a, b) turned yaw.
local function framed(out: { Piece }, a: number, b: number, yaw: number)
	local c, s = math.cos(yaw), math.sin(yaw)
	return function(p: Piece, x: number, z: number): Piece
		p.u, p.v = a + x * c + z * s, b - x * s + z * c
		p.ry = yaw + (p.ry or 0)
		p.lod = p.lod or "near"
		table.insert(out, p)
		return p
	end
end

-- ---- Boats --------------------------------------------------------------------------------------

-- A hull: a box with a pointed bow (a square turned 45 degrees), a painted band and a deck.
local function hull(put: (Piece, number, number) -> Piece, len: number, beam: number, low: number, high: number, c: string, band: string, deck: string, pre: string)
	local h = high - low
	local body = len - beam / 2
	put({ n = pre .. "Hull", s = "Block", y = low + h / 2, w = beam, h = h, d = body, c = c, m = "SmoothPlastic" }, 0, -beam / 4)
	local side = beam / math.sqrt(2)
	put({ n = pre .. "Bow", s = "Block", y = low + h / 2, w = side, h = h, d = side, ry = math.pi / 4, c = c, m = "SmoothPlastic" }, 0, body / 2 - beam / 4)
	put({ n = pre .. "Band", s = "Block", y = high - 0.45, w = beam + 0.12, h = 0.7, d = body, c = band, m = "SmoothPlastic", lod = "fine" }, 0, -beam / 4)
	put({ n = pre .. "BowBand", s = "Block", y = high - 0.45, w = side + 0.09, h = 0.7, d = side + 0.09, ry = math.pi / 4, c = band, m = "SmoothPlastic", lod = "fine" }, 0, body / 2 - beam / 4)
	put({ n = pre .. "Deck", s = "Block", y = high + 0.05, w = beam - 0.8, h = 0.1, d = body - 0.8, c = deck, m = "WoodPlanks", lod = "fine" }, 0, -beam / 4)
end

-- The boat's name on both sides of its hull, near the bow.
local function named(put: (Piece, number, number) -> Piece, beam: number, z: number, y: number, name: string, tc: string, pre: string)
	for _, sd in { -1, 1 } do
		put({ n = pre .. "Name", s = "Block", y = y, w = 7, h = 1.2, d = 0.1, ry = sd * -HALF_PI, c = "#000000", t = 1, text = name, font = "LuckiestGuy", tc = tc, ts = "none", lod = "fine" }, sd * (beam / 2 + 0.08), z)
	end
end

-- A fishing trawler: red hull, white wheelhouse aft, a mast with its booms, an orange gantry at the
-- stern, nets and floats on deck.
local function trawler(out: { Piece }, a: number, b: number, yaw: number, name: string)
	local put = framed(out, a, b, yaw)
	local low, high = WY - 1.6, WY + 3.2
	hull(put, 36, 11, low, high, "#b3261e", "#f4f1ea", "#7a5a3a", "Boat")
	named(put, 11, 9, high - 1.6, name, "#f4f1ea", "Boat")
	-- The wheelhouse: white, a band of windows, a roof with a rail and lights.
	local wz = -6
	put({ n = "BoatCabin", s = "Block", y = high + 2.9, w = 7.5, h = 5.6, d = 7, c = "#f4f1ea", m = "SmoothPlastic" }, 0, wz)
	put({ n = "BoatWindows", s = "Block", y = high + 4.2, w = 7.6, h = 1.4, d = 7.1, c = "#1e2a33", m = "Glass", lod = "fine" }, 0, wz)
	put({ n = "BoatRoof", s = "Block", y = high + 5.9, w = 8.3, h = 0.4, d = 7.8, c = "#2b3a46", m = "Metal" }, 0, wz)
	put({ n = "BoatHorn", s = "Cylinder", y = high + 6.5, w = 1.2, h = 0.5, d = 0.5, c = "#f6c445", m = "Metal", lod = "fine" }, 1.6, wz + 1)
	put({ n = "BoatRadar", s = "Block", y = high + 6.7, w = 3.2, h = 0.3, d = 0.5, c = "#eceff1", m = "SmoothPlastic", lod = "fine" }, -1, wz - 1)
	-- The mast forward of it, a crosstree, a boom out each side.
	local mz = 4
	put({ n = "BoatMast", s = "Cylinder", y = high + 7, w = 14, h = 0.6, d = 0.6, rz = HALF_PI, c = "#eceff1", m = "Metal" }, 0, mz)
	put({ n = "BoatSpar", s = "Block", y = high + 11.5, w = 5, h = 0.3, d = 0.3, c = "#eceff1", m = "Metal", lod = "fine" }, 0, mz)
	put({ n = "BoatLamp", s = "Ball", y = high + 14.2, w = 0.6, h = 0.6, d = 0.6, c = "#ffffff", m = "SmoothPlastic", lamp = "#fff3d6", lod = "fine" }, 0, mz)
	-- (Each from the mast's foot out over the side, forward.)
	for _, sd in { -1, 1 } do
		put({ n = "BoatBoom", s = "Block", y = high + 4.5, w = 0.35, h = 0.35, d = 9, ry = sd * 0.55, c = "#f28c28", m = "Metal", lod = "fine" }, sd * 4.5 * math.sin(0.55), mz + 4.5 * math.cos(0.55))
	end
	-- The stern gantry (an A-frame) and the net drum under it.
	local gz = -14.5
	for _, sd in { -1, 1 } do
		put({ n = "BoatGantry", s = "Block", y = high + 3.4, w = 0.6, h = 6.8, d = 0.6, c = "#f28c28", m = "Metal" }, sd * 4.2, gz)
	end
	put({ n = "BoatGantry", s = "Block", y = high + 7, w = 9, h = 0.6, d = 0.6, c = "#f28c28", m = "Metal" }, 0, gz)
	put({ n = "BoatDrum", s = "Cylinder", y = high + 1.4, w = 6, h = 2.6, d = 2.6, c = "#2f5a3a", m = "Fabric" }, 0, gz + 3)
	-- Nets in a heap, floats on the rails.
	put({ n = "BoatNets", s = "Block", y = high + 0.7, w = 5, h = 1.3, d = 4, c = "#35543c", m = "Fabric", lod = "fine" }, 1.5, 9)
	for k = 0, 3 do
		put({ n = "BoatFloat", s = "Ball", y = high + 0.9, w = 1.1, h = 1.1, d = 1.1, c = if k % 2 == 0 then "#f28c28" else "#f6c445", m = "SmoothPlastic", lod = "fine" }, -5.1, -2 + k * 3)
	end
	-- Car tyres hung over the side as fenders (the quay side, -x).
	for k = 0, 2 do
		put({ n = "BoatTyre", s = "Cylinder", y = high - 1.2, w = 0.8, h = 1.8, d = 1.8, ry = HALF_PI, c = "#1b1b1b", m = "SmoothPlastic", lod = "fine" }, -5.9, -9 + k * 8)
	end
end

-- A harbour tug: black hull with a red band, fat fenders all round, a tall white wheelhouse, a
-- funnel with the line's band.
local function tug(out: { Piece }, a: number, b: number, yaw: number, name: string)
	local put = framed(out, a, b, yaw)
	local low, high = WY - 1.4, WY + 2.8
	hull(put, 24, 10, low, high, "#1d1f22", "#c62828", "#8a6a4a", "Boat")
	named(put, 10, 5, high - 1.6, name, "#f4f1ea", "Boat")
	put({ n = "BoatFender", s = "Block", y = high - 0.6, w = 10.8, h = 1.2, d = 15.5, c = "#121314", m = "SmoothPlastic", lod = "fine" }, 0, -2.5)
	put({ n = "BoatCabin", s = "Block", y = high + 2.5, w = 6.5, h = 5, d = 7, c = "#f4f1ea", m = "SmoothPlastic" }, 0, 1)
	put({ n = "BoatBridge", s = "Block", y = high + 6.2, w = 7, h = 2.4, d = 5, c = "#f4f1ea", m = "SmoothPlastic" }, 0, 2)
	put({ n = "BoatWindows", s = "Block", y = high + 6.4, w = 7.1, h = 1.1, d = 5.1, c = "#1e2a33", m = "Glass", lod = "fine" }, 0, 2)
	put({ n = "BoatRoof", s = "Block", y = high + 7.6, w = 7.6, h = 0.4, d = 5.6, c = "#c62828", m = "Metal" }, 0, 2)
	put({ n = "BoatFunnel", s = "Cylinder", y = high + 6.5, w = 5, h = 2.6, d = 2.6, rz = HALF_PI, c = "#1d1f22", m = "Metal" }, 0, -4)
	put({ n = "BoatFunnelBand", s = "Cylinder", y = high + 7.4, w = 1.1, h = 2.7, d = 2.7, rz = HALF_PI, c = "#f6c445", m = "Metal", lod = "fine" }, 0, -4)
	put({ n = "BoatBitt", s = "Cylinder", y = high + 1, w = 2, h = 1, d = 1, rz = HALF_PI, c = "#c62828", m = "Metal", lod = "fine" }, 0, -8.5)
	put({ n = "BoatLamp", s = "Ball", y = high + 8.3, w = 0.6, h = 0.6, d = 0.6, c = "#ffffff", m = "SmoothPlastic", lamp = "#fff3d6", lod = "fine" }, 0, 3)
end

-- A sailing yacht: white hull, a teak deck, a low cabin, a tall mast with its sail furled on the
-- boom.
local function yacht(out: { Piece }, a: number, b: number, yaw: number, name: string, seed: number)
	local put = framed(out, a, b, yaw)
	local low, high = WY - 1, WY + 1.8
	local band = ({ "#1f4e79", "#2e7d32", "#b3261e", "#263238" })[1 + math.floor(hash(seed, 1) * 4)]
	hull(put, 20, 6.5, low, high, "#f4f4f2", band, "#b08a5a", "Boat")
	named(put, 6.5, 4, high - 1, name, band, "Boat")
	put({ n = "BoatCabin", s = "Block", y = high + 0.9, w = 4.2, h = 1.8, d = 6.5, c = "#f4f4f2", m = "SmoothPlastic" }, 0, 0)
	put({ n = "BoatWindows", s = "Block", y = high + 1.1, w = 4.3, h = 0.6, d = 5, c = "#1e2a33", m = "Glass", lod = "fine" }, 0, 0)
	local mh = 24 + 6 * hash(seed, 2)
	put({ n = "BoatMast", s = "Cylinder", y = high + mh / 2, w = mh, h = 0.45, d = 0.45, rz = HALF_PI, c = "#d9dcde", m = "Metal" }, 0, 3.6)
	put({ n = "BoatBoom", s = "Cylinder", y = high + 3.4, w = 9, h = 0.35, d = 0.35, ry = HALF_PI, c = "#d9dcde", m = "Metal" }, 0, -1)
	put({ n = "BoatSail", s = "Cylinder", y = high + 4, w = 8, h = 0.9, d = 0.9, ry = HALF_PI, c = band, m = "Fabric", lod = "fine" }, 0, -1)
	put({ n = "BoatLamp", s = "Ball", y = high + mh + 0.3, w = 0.5, h = 0.5, d = 0.5, c = "#ffffff", m = "SmoothPlastic", lamp = "#fff3d6", lod = "fine" }, 0, 3.6)
	put({ n = "BoatRail", s = "Block", y = high + 1.1, w = 0.15, h = 0.15, d = 12, c = "#d9dcde", m = "Metal", lod = "fine" }, 2.9, -1)
	put({ n = "BoatRail", s = "Block", y = high + 1.1, w = 0.15, h = 0.15, d = 12, c = "#d9dcde", m = "Metal", lod = "fine" }, -2.9, -1)
end

-- A little rowing boat.
local function dinghy(out: { Piece }, a: number, b: number, yaw: number)
	local put = framed(out, a, b, yaw)
	hull(put, 9, 3.6, WY - 0.5, WY + 1, "#2e6f8e", "#f4f1ea", "#9a7a50", "Boat")
	put({ n = "BoatSeat", s = "Block", y = WY + 0.95, w = 3.2, h = 0.2, d = 0.9, c = "#9a7a50", m = "WoodPlanks", lod = "fine" }, 0, 0)
	put({ n = "BoatOar", s = "Block", y = WY + 1.25, w = 0.25, h = 0.15, d = 6, ry = 0.12, c = "#c8a870", m = "Wood", lod = "fine" }, 0.6, -0.5)
end

-- ---- Quay things --------------------------------------------------------------------------------

-- A cast-iron mooring bollard on the coping.
local function bollard(out: { Piece }, u: number, v: number)
	table.insert(out, { n = "MooringBollard", s = "Cylinder", u = u, y = G + 0.3 + 0.8, v = v, w = 1.6, h = 1.1, d = 1.1, rz = HALF_PI, c = "#1d1f22", m = "Metal", lod = "fine" })
	table.insert(out, { n = "MooringBollard", s = "Cylinder", u = u, y = G + 0.3 + 1.75, v = v, w = 0.3, h = 1.5, d = 1.5, rz = HALF_PI, c = "#1d1f22", m = "Metal", lod = "fine" })
end

-- A rope from a bollard's head down to a boat's deck edge (a straight line, sagging a little).
local function rope(out: { Piece }, u0: number, v0: number, y0: number, u1: number, v1: number, y1: number)
	local du, dv, dy = u1 - u0, v1 - v0, y1 - y0
	local flat = math.sqrt(du * du + dv * dv)
	local len = math.sqrt(flat * flat + dy * dy)
	table.insert(out, { n = "MooringRope", s = "Block", u = (u0 + u1) / 2, y = (y0 + y1) / 2, v = (v0 + v1) / 2, w = 0.22, h = 0.22, d = len, ry = math.atan2(du, dv), rx = math.atan2(-dy, flat), c = "#d8c49a", m = "Fabric", lod = "fine" })
end

-- A shipping container standing on (u, v) at y, long along u (turned: along v): ribbed sides, the
-- doors' end with their locking bars, the line's name along both sides.
local LINES = {
	{ c = "#1f5aa6", tc = "#ffffff", word = "MERIDIAN LINE" },
	{ c = "#b3261e", tc = "#ffffff", word = "CARTOPIA" },
	{ c = "#2e7d4f", tc = "#f4f1ea", word = "BLUE GULL" },
	{ c = "#e07b24", tc = "#ffffff", word = "HARBOR STAR" },
	{ c = "#6b7178", tc = "#ffffff", word = "HIGHVALE CARGO" },
	{ c = "#00838f", tc = "#ffffff", word = "SEA TURTLE" },
}
local CL, CW, CH = 24, 9.6, 10
local function container(out: { Piece }, u: number, y: number, v: number, along: boolean, k: number, winter: boolean)
	local line = LINES[1 + math.floor(hash(k, 3) * #LINES)]
	local put = framed(out, u, v, if along then HALF_PI else 0)
	-- (Its own frame: x across, z along.)
	put({ n = "BoxBody", s = "Block", y = y + CH / 2, w = CW, h = CH, d = CL, c = line.c, m = "Metal", solid = true }, 0, 0)
	for _, sd in { -1, 1 } do
		for r = 1, 5 do
			put({ n = "BoxRib", s = "Block", y = y + CH / 2, w = 0.25, h = CH - 1, d = 0.8, c = line.c, m = "Metal", lod = "fine" }, sd * (CW / 2 + 0.1), -CL / 2 + r * CL / 6)
		end
		put({ n = "BoxWord", s = "Block", y = y + CH * 0.62, w = CL * 0.62, h = 2.4, d = 0.1, ry = sd * -HALF_PI, c = "#000000", t = 1, text = line.word, font = "GothamBlack", tc = line.tc, ts = "none", lod = "fine" }, sd * (CW / 2 + 0.25), 0)
	end
	-- The doors' end: two locking bars on each door.
	for d = -1, 1, 2 do
		for bar = -1, 1, 2 do
			put({ n = "BoxBar", s = "Block", y = y + CH / 2, w = 0.25, h = CH - 1.4, d = 0.25, c = "#2a2d30", m = "Metal", lod = "fine" }, d * CW / 4 + bar * 1.1, CL / 2 + 0.12)
		end
	end
	if winter then
		put({ n = "BoxSnow", s = "Block", y = y + CH + 0.2, w = CW - 0.2, h = 0.4, d = CL - 0.2, c = "#eef3f6", m = "Snow", lod = "fine" }, 0, 0)
	end
end

-- A harbour crane on its rails along the quay's edge, its jib out over the water (turned yaw: in
-- its own frame x runs along the rails and +z out to the water).
local function crane(out: { Piece }, u: number, v: number, yaw: number, c1: string, seed: number)
	local put = framed(out, u, v, yaw)
	local GAP, SPAN = 12, 14 -- legs apart along the rails, and across them
	local legH = 22
	for _, x in { -GAP / 2, GAP / 2 } do
		for _, z in { -SPAN / 2, SPAN / 2 } do
			put({ n = "CraneLeg", s = "Block", y = G + legH / 2, w = 1.4, h = legH, d = 1.4, c = c1, m = "Metal", solid = true }, x, z)
			put({ n = "CraneBogie", s = "Block", y = G + 0.8, w = 2.8, h = 1.6, d = 2.2, c = "#2a2d30", m = "Metal", lod = "fine" }, x, z)
		end
		-- Braces across each side of the portal.
		put({ n = "CraneBrace", s = "Block", y = G + legH * 0.55, w = 0.6, h = 0.6, d = math.sqrt(SPAN * SPAN + 100), rx = math.atan2(10, SPAN), c = c1, m = "Metal", lod = "fine" }, x, 0)
	end
	for _, z in { -SPAN / 2, SPAN / 2 } do
		put({ n = "CraneBeam", s = "Block", y = G + legH - 0.7, w = GAP + 1.4, h = 1.4, d = 1.4, c = c1, m = "Metal" }, 0, z)
	end
	-- The machinery house on top, the operator's cab at its water side, the A-frame behind.
	local top = G + legH
	put({ n = "CraneHouse", s = "Block", y = top + 3.5, w = 10, h = 7, d = 12, c = "#f4f1ea", m = "Metal" }, 0, -1)
	put({ n = "CraneStripe", s = "Block", y = top + 6.2, w = 10.1, h = 0.8, d = 12.1, c = c1, m = "Metal", lod = "fine" }, 0, -1)
	put({ n = "CraneCab", s = "Block", y = top + 2.4, w = 4, h = 4, d = 3.6, c = "#f4f1ea", m = "Metal" }, 3, 6.6)
	put({ n = "CraneCabGlass", s = "Block", y = top + 3, w = 4.1, h = 2, d = 3.7, c = "#1e2a33", m = "Glass", lod = "fine" }, 3, 6.6)
	put({ n = "CraneMast", s = "Block", y = top + 12, w = 1.4, h = 10, d = 1.4, c = c1, m = "Metal" }, 0, -5)
	-- The jib: a lattice boom rising out over the water, a tie back to the mast's head.
	local jl, lift = 34, 0.42
	local jy, jz = top + 7.4 + math.sin(lift) * jl / 2, 4 + math.cos(lift) * jl / 2
	put({ n = "CraneJib", s = "Block", y = jy, w = 2, h = 1.6, d = jl, rx = -lift, c = c1, m = "Metal" }, 0, jz)
	for k = 1, 6 do
		local f = k / 7
		put({ n = "CraneLattice", s = "Block", y = top + 7.4 + math.sin(lift) * jl * f, w = 2.1, h = 1.7, d = 0.3, rx = -lift, c = "#2a2d30", m = "Metal", lod = "fine" }, 0, 4 + math.cos(lift) * jl * f)
	end
	local hy, hz = top + 7.4 + math.sin(lift) * jl, 4 + math.cos(lift) * jl
	local ty, tz = top + 17, -5
	local tl = math.sqrt((hy - ty) ^ 2 + (hz - tz) ^ 2)
	put({ n = "CraneTie", s = "Block", y = (hy + ty) / 2, w = 0.3, h = 0.3, d = tl, rx = -math.atan2(hy - ty, hz - tz), c = "#2a2d30", m = "Metal", lod = "fine" }, 0, (hz + tz) / 2)
	-- The hook on its cable from the jib's head, hanging over the water.
	local cable = 9 + 8 * hash(seed, 4)
	put({ n = "CraneCable", s = "Block", y = hy - cable / 2, w = 0.15, h = cable, d = 0.15, c = "#2a2d30", m = "Metal", lod = "fine" }, 0, hz)
	put({ n = "CraneHook", s = "Block", y = hy - cable - 0.7, w = 1.4, h = 1.4, d = 1.4, c = "#f6c445", m = "Metal", lod = "fine" }, 0, hz)
	put({ n = "CraneLamp", s = "Ball", y = hy + 1.1, w = 0.6, h = 0.6, d = 0.6, c = "#ff3b30", m = "SmoothPlastic", lamp = "#ff3b30", lod = "fine" }, 0, hz)
	put({ n = "CraneSign", s = "Block", y = top + 4, w = 9, h = 1.8, d = 0.1, ry = math.pi, c = "#000000", t = 1, text = "PORT OF MERIDIAN", font = "GothamBlack", tc = c1, ts = "none", lod = "fine" }, 0, -7.06)
end

-- The fish market hall: an open-sided steel shed with a gabled roof, its name on both gables, stalls
-- of fish on ice down its middle, crates and scales.
local function fishHall(out: { Piece }, u: number, v: number, winter: boolean)
	local put = framed(out, u, v, 0)
	local W, D, H = 40, 64, 13
	for _, x in { -W / 2, W / 2 } do
		for k = 0, 4 do
			put({ n = "HallColumn", s = "Block", y = G + H / 2, w = 1, h = H, d = 1, c = "#2f5d7c", m = "Metal", solid = true }, x, -D / 2 + k * D / 4)
		end
		put({ n = "HallEaves", s = "Block", y = G + H - 0.5, w = 1, h = 1, d = D + 1, c = "#2f5d7c", m = "Metal" }, x, 0)
	end
	-- The roof's two slopes and its ridge.
	local pitch = 0.42
	local half = W / 2 + 2
	local sl = half / math.cos(pitch)
	for _, sd in { -1, 1 } do
		put({ n = "HallRoof", s = "Block", y = G + H + math.tan(pitch) * half / 2, w = sl, h = 0.6, d = D + 4, rz = sd * -pitch, c = if winter then "#e8eef2" else "#9aa7ae", m = if winter then "Snow" else "Metal" }, sd * half / 2, 0)
	end
	put({ n = "HallRidge", s = "Block", y = G + H + math.tan(pitch) * half + 0.2, w = 1.2, h = 0.6, d = D + 4, c = "#2f5d7c", m = "Metal" }, 0, 0)
	-- The gables: a board with the name across each end.
	for _, e in { -1, 1 } do
		put({ n = "HallGable", s = "Block", y = G + H + 2.4, w = W - 4, h = 4.6, d = 0.4, c = "#f4f1ea", m = "WoodPlanks" }, 0, e * (D / 2 + 0.5))
		put({ n = "HallName", s = "Block", y = G + H + 2.4, w = W - 6, h = 3.4, d = 0.1, ry = if e > 0 then math.pi else 0, c = "#000000", t = 1, text = "MERIDIAN FISH MARKET", font = "LuckiestGuy", tc = "#1d3346", ts = "none", lod = "both" }, 0, e * (D / 2 + 0.75))
	end
	-- The floor: wet grey concrete a step up.
	put({ n = "HallFloor", s = "Block", y = G + 0.15, w = W, h = 0.3, d = D, c = "#9ea3a8", m = "Concrete", solid = true }, 0, 0)
	-- Stalls in two rows: a white counter, ice on top, fish laid on the ice, a striped awning over.
	local FISH = { "#c0c8cf", "#e6835a", "#9aa7b0", "#f0b27a", "#7f8c8d" }
	local AWN = { "#1f5aa6", "#b3261e", "#2e7d4f", "#e07b24" }
	for row = -1, 1, 2 do
		for k = 0, 3 do
			local z = -D / 2 + 9 + k * 15
			local x = row * 8
			put({ n = "StallCounter", s = "Block", y = G + 0.3 + 1.6, w = 5, h = 3.2, d = 10, c = "#f4f4f2", m = "SmoothPlastic", solid = true }, x, z)
			put({ n = "StallIce", s = "Block", y = G + 0.3 + 3.35, w = 4.6, h = 0.3, d = 9.6, rz = row * 0.12, c = "#dff4fb", m = "Ice", lod = "fine" }, x, z)
			for f = 0, 4 do
				put({ n = "StallFish", s = "Ball", y = G + 0.3 + 3.7, w = 0.8, h = 0.5, d = 2.6, c = FISH[1 + (f + k) % #FISH], m = "SmoothPlastic", lod = "fine" }, x + (f % 2 - 0.5) * 1.6, z - 3.6 + f * 1.8)
			end
			put({ n = "StallAwning", s = "Block", y = G + 0.3 + 7.6, w = 6, h = 0.2, d = 10.4, rz = row * 0.3, c = AWN[1 + (k + (row + 1) / 2) % #AWN], m = "Fabric" }, x - row * 0.6, z)
			for _, e in { -1, 1 } do
				put({ n = "StallPole", s = "Block", y = G + 0.3 + 3.65 + 1.9, w = 0.25, h = 3.8, d = 0.25, c = "#2a2d30", m = "Metal", lod = "fine" }, x - row * 2.6, z + e * 4.8)
			end
			put({ n = "StallScale", s = "Block", y = G + 0.3 + 3.2 + 0.5, w = 1.2, h = 1, d = 1.2, c = "#b0b6bc", m = "Metal", lod = "fine" }, x + row * 2.2, z + 4)
			put({ n = "StallCrate", s = "Block", y = G + 0.3 + 0.7, w = 2.4, h = 1.4, d = 1.8, c = "#c8a870", m = "WoodPlanks", lod = "fine" }, x - row * 3.8, z - 2)
		end
	end
	-- Lights hung from the eaves' level on cords.
	for k = 0, 3 do
		local z = -D / 2 + 9 + k * 15
		put({ n = "HallCord", s = "Block", y = G + H - 1.5, w = 0.1, h = 3, d = 0.1, c = "#1b1b1b", m = "Metal", lod = "fine" }, 0, z)
		put({ n = "HallLamp", s = "Ball", y = G + H - 3.3, w = 1.6, h = 1, d = 1.6, c = "#2f5d7c", m = "Metal", lamp = "#fff3d6", lod = "fine" }, 0, z)
		put({ n = "HallBeam", s = "Block", y = G + H - 0.25, w = W, h = 0.5, d = 0.5, c = "#2f5d7c", m = "Metal", lod = "fine" }, 0, z)
	end
end

-- The lighthouse at the pier's head: a white tower in red bands on a stone base, a gallery with a
-- rail round it, the lantern (lit after dark) under a red dome.
local function lighthouse(out: { Piece }, u: number, v: number, deck: number)
	local put = framed(out, u, v, 0)
	put({ n = "LightBase", s = "Cylinder", y = deck + 1.5, w = 3, h = 11, d = 11, rz = HALF_PI, c = "#8d8a82", m = "Slate", solid = true }, 0, 0)
	local y = deck + 3
	local radii = { 8.4, 7.8, 7.2, 6.6, 6 }
	for k, r in radii do
		put({ n = "LightTower", s = "Cylinder", y = y + 3, w = 6, h = r, d = r, rz = HALF_PI, c = if k % 2 == 0 then "#c62828" else "#f4f4f2", m = "SmoothPlastic", solid = true }, 0, 0)
		y += 6
	end
	put({ n = "LightDoor", s = "Block", y = deck + 3 + 3, w = 2.6, h = 5, d = 0.4, c = "#1d3346", m = "WoodPlanks", lod = "fine" }, 0, -4.15)
	for k = 1, 3 do
		put({ n = "LightWindow", s = "Block", y = deck + 3 + k * 6 + 3, w = 1.2, h = 1.8, d = 0.3, c = "#1e2a33", m = "Glass", lod = "fine" }, 0, -(radii[k + 1] / 2) - 0.05)
	end
	put({ n = "LightGallery", s = "Cylinder", y = y + 0.3, w = 0.6, h = 9.4, d = 9.4, rz = HALF_PI, c = "#1d1f22", m = "Metal" }, 0, 0)
	for k = 0, 11 do
		local a = k / 12 * math.pi * 2
		put({ n = "LightRail", s = "Block", y = y + 1.4, w = 0.2, h = 1.6, d = 0.2, c = "#1d1f22", m = "Metal", lod = "fine" }, math.cos(a) * 4.5, math.sin(a) * 4.5)
	end
	put({ n = "LightRoom", s = "Cylinder", y = y + 2.6, w = 4, h = 4.6, d = 4.6, rz = HALF_PI, c = "#cfe8f2", m = "Glass", t = 0.35 }, 0, 0)
	put({ n = "LightLamp", s = "Ball", y = y + 2.6, w = 2.4, h = 2.4, d = 2.4, c = "#fff1b8", m = "SmoothPlastic", lamp = "#fff1b8" }, 0, 0)
	put({ n = "LightDome", s = "Ball", y = y + 4.9, w = 5.4, h = 3, d = 5.4, c = "#c62828", m = "Metal" }, 0, 0)
	put({ n = "LightVane", s = "Block", y = y + 7.2, w = 0.2, h = 2.4, d = 0.2, c = "#1d1f22", m = "Metal", lod = "fine" }, 0, 0)
	put({ n = "LightVane", s = "Block", y = y + 7.9, w = 0.1, h = 0.6, d = 1.6, c = "#1d1f22", m = "Metal", lod = "fine" }, 0, 0.5)
end

-- A gull standing on something at y (its feet), facing yaw.
local function gull(out: { Piece }, u: number, v: number, y: number, yaw: number)
	local put = framed(out, u, v, yaw)
	put({ n = "Gull", s = "Ball", y = y + 0.55, w = 0.7, h = 0.7, d = 1.3, c = "#f4f4f2", m = "SmoothPlastic", lod = "fine" }, 0, 0)
	put({ n = "GullWing", s = "Ball", y = y + 0.65, w = 0.8, h = 0.35, d = 1.2, c = "#9aa3a8", m = "SmoothPlastic", lod = "fine" }, 0, -0.15)
	put({ n = "GullHead", s = "Ball", y = y + 1.05, w = 0.45, h = 0.45, d = 0.5, c = "#f4f4f2", m = "SmoothPlastic", lod = "fine" }, 0, 0.55)
	put({ n = "GullBeak", s = "Block", y = y + 1.0, w = 0.1, h = 0.1, d = 0.35, c = "#f6c445", m = "SmoothPlastic", lod = "fine" }, 0, 0.9)
	put({ n = "GullLeg", s = "Block", y = y + 0.12, w = 0.1, h = 0.3, d = 0.1, c = "#f6c445", m = "SmoothPlastic", lod = "fine" }, 0, 0)
end

-- ---- The block ----------------------------------------------------------------------------------

-- Everything on the quays, in the block's frame, added to out; the game's own models (lamps, bins)
-- through prop (shared/Metro's furniture prop).
function Harbour.build(out: { Piece }, prop: Prop, winter: boolean)
	local P, Hd, J = Harbour.PIER, Harbour.HEAD, Harbour.JETTY
	local LOTS = 163
	local first = #out + 1
	-- The coping along the quay edges (a pale stone lip a little proud of the cobbles), and the
	-- invisible rail along it, open where the pier and the jetty come off.
	local cope, copeM = if winter then "#d7dadc" else "#c4beb2", "Concrete"
	local edges = {
		-- { along u?, at, from, to, out sign (toward the quay) }
		{ true, B.v0, B.u0, B.u1, -1 },
		{ true, B.v1, B.u0, B.u1, 1 },
		{ false, B.u0, B.v0, B.v1, -1 },
		{ false, B.u1, B.v0, B.v1, 1 },
	}
	local function gaps(e: { any }): { { number } }
		if e[1] and e[2] == B.v0 then
			return { { P.u - P.w / 2, P.u + P.w / 2 } }
		elseif e[1] and e[2] == B.v1 then
			return { { J.u - J.w / 2, J.u + J.w / 2 } }
		end
		return {}
	end
	for _, e in edges do
		local along, at, from, to, sgn = e[1], e[2], e[3], e[4], e[5]
		local mid = at + sgn * 0.8
		-- The coping, whole (the pier's deck meets it).
		local len = to - from + (if along then 3.2 else 0)
		local c = (from + to) / 2
		table.insert(out, { n = "QuayCoping", s = "Block", u = if along then c else mid, y = G + 0.15, v = if along then mid else c, w = if along then len else 1.6, h = 0.3, d = if along then 1.6 else len, c = cope, m = copeM, lod = "both" })
		-- The rail: in stretches between the gaps.
		local stops = { from }
		for _, g in gaps(e) do
			table.insert(stops, g[1])
			table.insert(stops, g[2])
		end
		table.insert(stops, to)
		for k = 1, #stops - 1, 2 do
			local a0, a1 = stops[k], stops[k + 1]
			local cc = (a0 + a1) / 2
			table.insert(out, { n = "QuayRail", s = "Block", u = if along then cc else mid, y = G + 2.5, v = if along then mid else cc, w = if along then a1 - a0 else 0.6, h = 5, d = if along then 0.6 else a1 - a0, c = "#000000", t = 1, solid = true, lod = "near" })
		end
		-- Bollards along it every 18 studs (not on the gaps), fenders down the wall between.
		local a = from + 9
		while a < to - 6 do
			local clear = true
			for _, g in gaps(e) do
				if a > g[1] - 3 and a < g[2] + 3 then
					clear = false
				end
			end
			if clear then
				bollard(out, if along then a else mid, if along then mid else a)
				local fu, fv = if along then a + 9 else at - sgn * 0.25, if along then at - sgn * 0.25 else a + 9
				local fa = a + 9
				local free = true
				for _, g in gaps(e) do
					if fa > g[1] - 2 and fa < g[2] + 2 then
						free = false
					end
				end
				if fa < to - 3 and free then
					table.insert(out, { n = "QuayFender", s = "Block", u = fu, y = (G - 0.1 + WY - 1) / 2, v = fv, w = if along then 1.4 else 0.5, h = G - WY + 0.9, d = if along then 0.5 else 1.4, c = "#141516", m = "SmoothPlastic", lod = "fine" })
				end
			end
			a += 18
		end
	end
	-- Ladders down the quay walls to the water, one on each side.
	for _, l in ({ { B.u0 + 0.1, 0, false }, { B.u1 - 0.1, 30, false }, { -20, B.v0 + 0.1, true }, { 60, B.v1 - 0.1, true } } :: { { any } }) do
		for _, sd in { -0.7, 0.7 } do
			table.insert(out, { n = "QuayLadder", s = "Block", u = if l[3] then l[1] + sd else l[1], y = (G + 1 + WY - 1) / 2, v = if l[3] then l[2] else l[2] + sd, w = 0.2, h = G + 2 - WY, d = 0.2, c = "#c9a24a", m = "Metal", lod = "fine" })
		end
		for r = 0, 3 do
			table.insert(out, { n = "QuayLadder", s = "Block", u = l[1], y = WY + 0.6 + r * 0.9, v = l[2], w = if l[3] then 1.6 else 0.15, h = 0.15, d = if l[3] then 0.15 else 1.6, c = "#c9a24a", m = "Metal", lod = "fine" })
		end
	end

	-- ---- The lighthouse pier: a timber deck on piles from the south quay, its head round the light.
	local deck = G -- (its top, level with the quays)
	local wood = if winter then "#8f8378" else "#8a6a4a"
	-- (From the quay wall's inner face: over its top the two tops flickered.)
	local pv0, pv1 = B.v0 + 1.5, Hd.v - Hd.d / 2
	table.insert(out, { n = "PierDeck", s = "Block", u = P.u, y = deck - 0.4, v = (pv0 + pv1) / 2, w = P.w, h = 0.8, d = pv1 - pv0, c = wood, m = "WoodPlanks", solid = true })
	table.insert(out, { n = "PierDeck", s = "Block", u = Hd.u, y = deck - 0.4, v = Hd.v, w = Hd.w, h = 0.8, d = Hd.d, c = wood, m = "WoodPlanks", solid = true })
	for _, sd in { -1, 1 } do
		local z = pv0 + 6
		while z < Hd.v + Hd.d / 2 do
			local x = if z < pv1 then P.u + sd * (P.w / 2 - 0.8) else Hd.u + sd * (Hd.w / 2 - 0.8)
			table.insert(out, { n = "PierPile", s = "Cylinder", u = x, y = (BED + deck - 0.8) / 2, v = z, w = deck - 0.8 - BED, h = 1.3, d = 1.3, rz = HALF_PI, c = "#4e3b2a", m = "Wood", lod = "fine" })
			z += 12
		end
	end
	-- Rails along the pier's sides and round its head (visible posts and rail; an invisible wall).
	local function rail(u0: number, v0: number, u1: number, v1: number)
		local len = math.sqrt((u1 - u0) ^ 2 + (v1 - v0) ^ 2)
		local ry = math.atan2(u1 - u0, v1 - v0)
		local cu, cv = (u0 + u1) / 2, (v0 + v1) / 2
		table.insert(out, { n = "PierRail", s = "Block", u = cu, y = deck + 3.2, v = cv, w = 0.35, h = 0.35, d = len, ry = ry, c = "#f4f1ea", m = "WoodPlanks", lod = "fine" })
		table.insert(out, { n = "PierRail", s = "Block", u = cu, y = deck + 1.8, v = cv, w = 0.2, h = 0.2, d = len, ry = ry, c = "#f4f1ea", m = "WoodPlanks", lod = "fine" })
		table.insert(out, { n = "PierWall", s = "Block", u = cu, y = deck + 2.5, v = cv, w = 0.5, h = 5, d = len, ry = ry, c = "#000000", t = 1, solid = true, lod = "near" })
		local n = math.max(1, math.floor(len / 6))
		for k = 0, n do
			local f = k / n
			table.insert(out, { n = "PierPost", s = "Block", u = u0 + (u1 - u0) * f, y = deck + 1.7, v = v0 + (v1 - v0) * f, w = 0.4, h = 3.4, d = 0.4, c = "#f4f1ea", m = "WoodPlanks", lod = "fine" })
		end
	end
	local hu0, hu1, hv0, hv1 = Hd.u - Hd.w / 2 + 0.4, Hd.u + Hd.w / 2 - 0.4, Hd.v - Hd.d / 2 + 0.4, Hd.v + Hd.d / 2 - 0.4
	for _, sd in { -1, 1 } do
		local x = P.u + sd * (P.w / 2 - 0.4)
		rail(x, pv0 + 1.6, x, hv0)
		rail(x, hv0, if sd < 0 then hu0 else hu1, hv0)
		rail(if sd < 0 then hu0 else hu1, hv0, if sd < 0 then hu0 else hu1, hv1)
	end
	rail(hu0, hv1, hu1, hv1)
	lighthouse(out, Harbour.LIGHT.u, Harbour.LIGHT.v, deck)
	-- Lamps along the pier, benches facing out at its head, a life ring on a post.
	for _, z in { -20, 10, 40 } do
		prop("prop:lamp", P.u + P.w / 2 - 1.4, z, deck - SINK, -HALF_PI)
	end
	for _, sd in { -1, 1 } do
		table.insert(out, { n = "PierBench", s = "Block", u = Hd.u + sd * (Hd.w / 2 - 2.6), y = deck + 1.1, v = Hd.v + 4, w = 1.6, h = 0.3, d = 5, c = "#8a6a4a", m = "WoodPlanks", lod = "fine" })
		table.insert(out, { n = "PierBench", s = "Block", u = Hd.u + sd * (Hd.w / 2 - 2.6), y = deck + 0.5, v = Hd.v + 4, w = 1.2, h = 1, d = 4.4, c = "#2a2d30", m = "Metal", lod = "fine" })
	end
	-- (A life ring on a post at the pier's root: a white ring in red quarters.)
	local lu, lv = P.u - P.w / 2 + 1.4, B.v0 + 6
	table.insert(out, { n = "RingPost", s = "Block", u = lu, y = deck + 2.4, v = lv, w = 0.5, h = 4.8, d = 0.5, c = "#1d3346", m = "WoodPlanks", lod = "fine" })
	for k = 0, 7 do
		local a = k / 8 * math.pi * 2
		table.insert(out, { n = "RingBuoy", s = "Block", u = lu + 0.45, y = deck + 3.4 + math.sin(a) * 1.1, v = lv + math.cos(a) * 1.1, w = 0.4, h = 0.9, d = 0.6, rx = -a, c = if k % 2 == 0 then "#e53935" else "#f4f4f2", m = "SmoothPlastic", lod = "fine" })
	end

	-- ---- The yachts' jetty off the north quay.
	local jd = G - 0.6
	table.insert(out, { n = "JettyDeck", s = "Block", u = J.u, y = jd - 0.3, v = (J.v0 + B.v1) / 2, w = J.w, h = 0.6, d = B.v1 - J.v0, c = wood, m = "WoodPlanks", solid = true })
	for _, sd in { -1, 1 } do
		local x = J.u + sd * (J.w / 2 - 0.5)
		local z = J.v0 + 3
		while z < B.v1 - 2 do
			table.insert(out, { n = "JettyPile", s = "Cylinder", u = x, y = (BED + jd - 0.6) / 2, v = z, w = jd - 0.6 - BED, h = 0.9, d = 0.9, rz = HALF_PI, c = "#4e3b2a", m = "Wood", lod = "fine" })
			z += 10
		end
		table.insert(out, { n = "JettyWall", s = "Block", u = x + sd * 0.4, y = jd + 2.5, v = (J.v0 + B.v1) / 2, w = 0.4, h = 5, d = B.v1 - J.v0, c = "#000000", t = 1, solid = true, lod = "near" })
	end
	table.insert(out, { n = "JettyWall", s = "Block", u = J.u, y = jd + 2.5, v = J.v0 - 0.2, w = J.w, h = 5, d = 0.4, c = "#000000", t = 1, solid = true, lod = "near" })
	-- Cleats along it, yachts either side.
	local names = { "SEA BREEZE", "LUCKY GULL", "WAVE RIDER", "SALTY DOG" }
	for k = 0, 1 do
		for _, sd in { -1, 1 } do
			local z = J.v0 + 14 + k * 26
			local yu = J.u + sd * (J.w / 2 + 3.6)
			yacht(out, yu, z, if sd < 0 then 0 else math.pi, names[1 + k * 2 + (sd + 1) / 2], k * 7 + sd + 20)
			table.insert(out, { n = "JettyCleat", s = "Block", u = J.u + sd * (J.w / 2 - 0.4), y = jd + 0.2, v = z, w = 0.5, h = 0.4, d = 1.6, c = "#2a2d30", m = "Metal", lod = "fine" })
			rope(out, J.u + sd * (J.w / 2 - 0.4), z, jd + 0.4, yu - sd * 3, z, WY + 1.8)
		end
	end

	-- ---- Boats along the quays.
	-- The trawler alongside the west quay, two ropes to bollards; a tug by the pier's root.
	local tu = B.u0 + 1.5 + 6.2
	trawler(out, tu, 70, 0, "SALTY SUE")
	rope(out, B.u0 - 0.8, 63, G + 2.2, tu - 5.5, 58, WY + 3.2)
	rope(out, B.u0 - 0.8, 99, G + 2.2, tu - 5.5, 84, WY + 3.2)
	tug(out, P.u - P.w / 2 - 6.4, -14, math.pi, "BIG BERTHA")
	rope(out, P.u - P.w / 2 + 0.3, -20, deck + 0.4, P.u - P.w / 2 - 1.8, -18, WY + 2.8)
	dinghy(out, B.u1 - 4, 30, 0.3)
	tug(out, 116, B.v0 + 7, HALF_PI, "LITTLE TOOT")

	-- ---- The south quay: the container yard and two cranes.
	for k, c in ({ { -24, "#c62828" }, { 30, "#f6b400" } } :: { { any } }) do
		crane(out, c[1], B.v0 - 8, 0, c[2], k)
	end
	-- (Crane rails along the quay.)
	for _, z in { B.v0 - 1, B.v0 - 15 } do
		table.insert(out, { n = "CraneRail", s = "Block", u = (B.u0 + B.u1) / 2 - 20, y = G + 0.05, v = z, w = B.u1 - B.u0 - 40, h = 0.1, d = 0.5, c = "#55595d", m = "Metal", lod = "fine" })
	end
	-- Containers: stacks in rows along u behind the cranes, 1 to 3 high.
	local k = 0
	for row = 0, 2 do
		local cv = -LOTS + 18 + row * 13
		local cu = -LOTS + 30
		while cu < B.u1 - 4 do
			if cu > -50 or row < 2 then
				local stack = 1 + math.floor(hash(k, 7) * 3)
				for s = 0, stack - 1 do
					container(out, cu, G + s * CH, cv, true, k * 3 + s, winter)
				end
			end
			k += 1
			cu += CL + 3
		end
	end

	-- ---- The west quay: the fish market hall, the harbour master's office, the anchor.
	fishHall(out, (-LOTS + B.u0) / 2 - 2, 52, winter)
	do
		local ou, ov = (-LOTS + B.u0) / 2, -10
		local put = framed(out, ou, ov, 0)
		put({ n = "OfficeWall", s = "Block", y = G + 6, w = 28, h = 12, d = 16, c = "#f4f1ea", m = "WoodPlanks", solid = true }, 0, 0)
		put({ n = "OfficeRoof", s = "Block", y = G + 12.4, w = 30, h = 0.8, d = 18, c = "#1d3346", m = "Metal" }, 0, 0)
		put({ n = "OfficeDoor", s = "Block", y = G + 3.6, w = 3.6, h = 7.2, d = 0.3, c = "#1d3346", m = "WoodPlanks", lod = "fine" }, 14.1, 0).ry = HALF_PI
		for _, z in { -5, 5 } do
			put({ n = "OfficeWindow", s = "Block", y = G + 6, w = 3.2, h = 3.6, d = 0.3, c = "#1e2a33", m = "Glass", lod = "fine" }, 14.1, z).ry = HALF_PI
		end
		put({ n = "OfficeSign", s = "Block", y = G + 10, w = 16, h = 2.4, d = 0.3, ry = -HALF_PI, c = "#1d3346", m = "WoodPlanks", text = "HARBOR MASTER", font = "LuckiestGuy", tc = "#f4f1ea", ts = "none", lod = "both" }, 14.2, 0)
		put({ n = "OfficeMast", s = "Cylinder", y = G + 14, w = 28, h = 0.5, d = 0.5, rz = HALF_PI, c = "#f4f4f2", m = "Metal" }, -16.5, 4)
		put({ n = "OfficeFlag", s = "Block", y = G + 25.2, w = 0.1, h = 3, d = 5, c = "#1e6f8a", m = "Fabric", lod = "fine" }, -16.5, 6.75)
	end
	do
		-- An old ship's anchor on a stone plinth on the west quay, between the office and the hall.
		local au, av = -LOTS + 22, 8
		table.insert(out, { n = "AnchorPlinth", s = "Block", u = au, y = G + 1, v = av, w = 6, h = 2, d = 6, c = "#8d8a82", m = "Slate", solid = true })
		table.insert(out, { n = "AnchorShank", s = "Block", u = au, y = G + 2 + 4.5, v = av, w = 0.9, h = 9, d = 0.9, c = "#2a2d30", m = "Metal" })
		table.insert(out, { n = "AnchorStock", s = "Block", u = au, y = G + 2 + 8.2, v = av, w = 5.6, h = 0.7, d = 0.7, ry = math.pi / 4, c = "#2a2d30", m = "Metal" })
		table.insert(out, { n = "AnchorRing", s = "Cylinder", u = au, y = G + 2 + 9.6, v = av, w = 0.4, h = 2, d = 2, ry = math.pi / 4 + HALF_PI, c = "#2a2d30", m = "Metal", lod = "fine" })
		for _, sd in { -1, 1 } do
			table.insert(out, { n = "AnchorArm", s = "Block", u = au + sd * 1.4 * 0.707, y = G + 2 + 1.6, v = av - sd * 1.4 * 0.707, w = 3.6, h = 0.8, d = 0.8, ry = -math.pi / 4 + math.pi / 2, rz = sd * 0.6, c = "#2a2d30", m = "Metal" })
		end
		table.insert(out, { n = "AnchorPlate", s = "Block", u = au + 3.05, y = G + 1, v = av, w = 4, h = 1, d = 0.1, ry = -HALF_PI, c = "#9c7a42", m = "Metal", text = "PORT OF MERIDIAN", font = "Bodoni", tc = "#1c1d21", ts = "none", lod = "fine" })
	end
	-- The harbour's welcome sign over the way in from the corner, on two posts.
	for _, sd in { -1, 1 } do
		table.insert(out, { n = "PortPost", s = "Block", u = -LOTS + 8, y = G + 7, v = -80 + sd * 13, w = 1, h = 14, d = 1, c = "#1d3346", m = "Metal", solid = true })
	end
	table.insert(out, { n = "PortSign", s = "Block", u = -LOTS + 8, y = G + 12.4, v = -80, w = 27, h = 3.6, d = 0.5, ry = HALF_PI, c = "#1d3346", m = "WoodPlanks", text = "PORT OF MERIDIAN", font = "LuckiestGuy", tc = "#f6cf5a", ts = "#0e1c28", both = true, lod = "both" })

	-- ---- Clutter on the quays: crates, barrels, lobster pots, nets; lamps and benches; gulls.
	local spots = { { -100, 8 }, { -70, 95 }, { -110, 110 }, { 150, 60 }, { 152, -20 }, { 20, 152 }, { 90, 152 }, { -40, 152 } }
	for n, s in spots do
		local su, sv = s[1], s[2]
		local r = hash(n, 11)
		if r < 0.4 then
			for q = 0, 2 do
				table.insert(out, { n = "QuayCrate", s = "Block", u = su + (q % 2) * 3.2, y = G + 1.2 + math.floor(q / 2) * 2.4, v = sv + (if q == 2 then 1.6 else 0), w = 3, h = 2.4, d = 3, ry = hash(n, q) * 0.3, c = "#b08a5a", m = "WoodPlanks", lod = "fine" })
			end
		elseif r < 0.7 then
			for q = 0, 2 do
				table.insert(out, { n = "QuayBarrel", s = "Cylinder", u = su + q * 2.4, y = G + 1.6, v = sv, w = 3.2, h = 2.2, d = 2.2, rz = HALF_PI, c = if q == 1 then "#1f5aa6" else "#7a5a3a", m = "WoodPlanks", lod = "fine" })
			end
		else
			for q = 0, 3 do
				table.insert(out, { n = "QuayPot", s = "Block", u = su + (q % 2) * 2.8, y = G + 0.9 + math.floor(q / 2) * 1.8, v = sv, w = 2.6, h = 1.8, d = 3.6, c = "#35543c", m = "Fabric", lod = "fine" })
			end
			table.insert(out, { n = "QuayFloat", s = "Ball", u = su + 1.4, y = G + 4.3, v = sv, w = 1.2, h = 1.2, d = 1.2, c = "#f28c28", m = "SmoothPlastic", lod = "fine" })
		end
	end
	-- The quays' lamps (the game's own), along the north and east quays.
	for _, s in { { -40, B.v1 + 10 }, { 40, B.v1 + 10 }, { 110, B.v1 + 10 }, { B.u1 + 10, 100 }, { B.u1 + 10, 30 }, { B.u1 + 10, -40 } } do
		prop("prop:lamp", s[1], s[2], G - SINK, if s[2] > B.v1 then math.pi else -HALF_PI)
	end
	-- Gulls on bollards and the pier's rail.
	for n, g in { { B.u0 - 0.8, 27 }, { B.u1 + 0.8, 81 }, { 53, B.v1 + 0.8 } } do
		gull(out, g[1], g[2], G + 0.3, n * 1.7)
	end
	gull(out, Hd.u - Hd.w / 2 + 0.4, Hd.v + 3, deck + 3.4, 0.4)
	for i = first, #out do
		out[i].lod = out[i].lod or "near"
	end
end

return Harbour
