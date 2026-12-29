--!strict
-- Velora's harbour: the Seaport's corner block (Kegan, 2026-12-15: "a seaport ... district").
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

local function shared(name: string): any
	local env = (getfenv(1) :: any)
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end

local Sunbird = shared("Sunbird")
local Kit = shared("IslandKit")

local Harbour = {}

local function shared(name: string): any
	local env = (getfenv(1) :: any)
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end
local PropDetail = shared("PropDetail")
local Animals = shared("Animals")

-- A wooden crate's corner posts and braces round crate piece p (already placed).
local function trims(out: { any }, p: any)
	for _, t in PropDetail.crateTrims(p) do
		table.insert(out, t)
	end
end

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
-- The ferry to Mango Key (shared/Island): the Sunbird moored along the east quay, bow to the north,
-- its side ramp down on the quay; the terminal on the quay behind it, its front to the street.
Harbour.FERRY = { u = 126.5, v = 86 }
Harbour.TERMINAL = { u = 155, v = 82, w = 14, d = 28 }
-- Where the ticket window is (its clerk sells the crossing: client/Island's prompt) and where a
-- player comes back to (on the street outside, facing along it).
Harbour.TICKETS = { u = 162.6, v = 79.5 }
Harbour.ARRIVE = { u = 183, v = 82 }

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
	put({ n = pre .. "Band", s = "Block", y = high - 0.45, w = beam + 0.12, h = 0.7, d = body + 0.12, c = band, m = "SmoothPlastic", lod = "fine" }, 0, -beam / 4)
	put({ n = pre .. "BowBand", s = "Block", y = high - 0.45, w = side + 0.09, h = 0.7, d = side + 0.09, ry = math.pi / 4, c = band, m = "SmoothPlastic", lod = "fine" }, 0, body / 2 - beam / 4)
	put({ n = pre .. "Deck", s = "Block", y = high + 0.05, w = beam - 0.8, h = 0.1, d = body - 0.8, c = deck, m = "WoodPlanks", lod = "fine" }, 0, -beam / 4)
end

-- The boat's name on both sides of its hull, near the bow.
local function named(put: (Piece, number, number) -> Piece, beam: number, z: number, y: number, name: string, tc: string, pre: string)
	for _, sd in { -1, 1 } do
		put({ n = pre .. "Name", s = "Block", y = y, w = 7, h = 1.2, d = 0.1, ry = sd * -HALF_PI, c = "#000000", t = 1, text = name, font = "LuckiestGuy", tc = tc, ts = "none", lod = "fine" }, sd * (beam / 2 + 0.08), z)
	end
end

-- A wheelhouse or cabin with things inside (IslandKit), on the boat being drawn.
local function wheelhouse(put: (Piece, number, number) -> Piece, o: any)
	for _, p in Kit.wheelhouse(o) do
		p.n = "Boat" .. p.n
		put(p, p.u, p.v)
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
	wheelhouse(put, { z = wz, w = 7.5, d = 7, y0 = high + 0.1, sill = high + 3.5, head = high + 4.9, top = high + 5.7, c = "#f4f1ea" })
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
	wheelhouse(put, { z = 2, w = 7, d = 5, y0 = high + 5, sill = high + 5.75, head = high + 6.95, top = high + 7.4, c = "#f4f1ea" })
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
	wheelhouse(put, { z = 0, w = 4.2, d = 6.5, y0 = high, sill = high + 0.75, head = high + 1.45, top = high + 1.8, c = "#f4f4f2", cabin = true, bars = 1 })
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

-- A shipping container standing on (u, v) at y, long along u (turned: along v), in real
-- proportions (a 40-foot box 32 long, or a 20-foot one 16 long; 7.2 wide, 7.6 tall: a 5-stud
-- avatar comes up to the doors' middle): corrugated steel sides, the frame's corner posts and top
-- rails a shade darker, the doors' end with their locking bars and hinges, the line's name along
-- both sides.
local LINES = {
	{ c = "#1f5aa6", tc = "#ffffff", word = "VELORA LINE" },
	{ c = "#b3261e", tc = "#ffffff", word = "CARTOPIA" },
	{ c = "#2e7d4f", tc = "#f4f1ea", word = "BLUE GULL" },
	{ c = "#e07b24", tc = "#ffffff", word = "HARBOR STAR" },
	{ c = "#6b7178", tc = "#ffffff", word = "HIGHVALE CARGO" },
	{ c = "#00838f", tc = "#ffffff", word = "SEA TURTLE" },
	{ c = "#7b2d3b", tc = "#f4f1ea", word = "RED PELICAN" },
	{ c = "#c9a227", tc = "#1d1f22", word = "SUNNY SHIP CO" },
}
local CL, CW, CH = 32, 7.2, 7.6
Harbour.BOX = { L = CL, W = CW, H = CH }
local function darker(hex: string, k: number): string
	local r, g, b = tonumber(string.sub(hex, 2, 3), 16) :: number, tonumber(string.sub(hex, 4, 5), 16) :: number, tonumber(string.sub(hex, 6, 7), 16) :: number
	return string.format("#%02x%02x%02x", math.floor(r * k), math.floor(g * k), math.floor(b * k))
end
-- (u, v) in the block's frame of the point (x, z) in a thing's own frame at (a, b) turned yaw.
local function at(a: number, b: number, yaw: number, x: number, z: number): (number, number)
	local c, s = math.cos(yaw), math.sin(yaw)
	return a + x * c + z * s, b - x * s + z * c
end
-- (yaw: 0 long along v, HALF_PI long along u.)
-- (Also stacked over the old tunnel in the yard: shared/FathomGate.)
local function container(out: { Piece }, u: number, y: number, v: number, yaw: number, k: number, winter: boolean, len: number?, lod: string?)
	local L = len or CL
	local line = LINES[1 + math.floor(hash(k, 3) * #LINES)]
	local put = framed(out, u, v, yaw)
	local edge = darker(line.c, 0.72)
	-- (Its own frame: x across, z along; the doors at +z.)
	put({ n = "BoxBody", s = "Block", y = y + CH / 2, w = CW, h = CH, d = L, c = line.c, m = "CorrugatedSteel", solid = true, lod = lod or "near" }, 0, 0)
	-- The frame: four corner posts, the top side rails.
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			put({ n = "BoxPost", s = "Block", y = y + CH / 2, w = 0.5, h = CH + 0.06, d = 0.5, c = edge, m = "Metal", lod = "fine" }, sx * (CW / 2 - 0.2), sz * (L / 2 - 0.2))
		end
		put({ n = "BoxRail", s = "Block", y = y + CH - 0.3, w = 0.2, h = 0.44, d = L - 0.3, c = edge, m = "Metal", lod = "fine" }, sx * (CW / 2 + 0.02), 0)
		put({ n = "BoxWord", s = "Block", y = y + CH * 0.6, w = math.min(L * 0.7, 20), h = if L > 20 then 2 else 1.4, d = 0.1, ry = sx * -HALF_PI, c = "#000000", t = 1, text = line.word, font = "GothamBlack", tc = line.tc, ts = "none", lod = "fine" }, sx * (CW / 2 + 0.12), 0)
	end
	-- The doors' end: the seam down the middle, two locking bars on each door, hinges at the sides.
	put({ n = "BoxDoor", s = "Block", y = y + CH / 2, w = CW - 0.9, h = CH - 0.9, d = 0.12, c = darker(line.c, 0.9), m = "Metal", lod = "fine" }, 0, L / 2 + 0.06)
	for d = -1, 1, 2 do
		for bar = -1, 1, 2 do
			put({ n = "BoxBar", s = "Block", y = y + CH / 2, w = 0.2, h = CH - 1.2, d = 0.2, c = "#2a2d30", m = "Metal", lod = "fine" }, d * CW / 4 + bar * 0.8, L / 2 + 0.2)
		end
	end
	if winter then
		put({ n = "BoxSnow", s = "Block", y = y + CH + 0.15, w = CW - 0.3, h = 0.3, d = L - 0.3, c = "#eef3f6", m = "Snow", lod = "fine" }, 0, 0)
	end
end
Harbour.container = container

-- A ship-to-shore container crane on its rails along the south quay (turned yaw: in its own frame x
-- runs along the rails, +z out over the water). Its portal straddles the quay (waterside legs by
-- the edge, landside legs 32 back), the boom runs out over the moored ship and back over the yard,
-- held by stays from the A-frame's head; the trolley and the operator's cab under it, the spreader
-- on its ropes with a box in its grip.
Harbour.CRANE = { span = 32, gap = 18, legH = 40, boomY = 44, out = 58, back = -30 }
local function stsCrane(out: { Piece }, u: number, v: number, yaw: number, c1: string, seed: number, winter: boolean)
	local C = Harbour.CRANE
	local put = framed(out, u, v, yaw)
	local GAP, SPAN, H = C.gap, C.span, C.legH
	local zw, zl = SPAN / 2, -SPAN / 2 -- the waterside and landside legs
	local steel = "#2a2d30"
	for _, x in { -GAP / 2, GAP / 2 } do
		for _, z in { zw, zl } do
			put({ n = "CraneLeg", s = "Block", y = G + H / 2, w = 1.8, h = H, d = 1.8, c = c1, m = "Metal", solid = true, lod = "both" }, x, z)
			-- The bogies on the rail, and a yellow-and-black band round the leg's foot.
			put({ n = "CraneBogie", s = "Block", y = G + 1, w = 2.4, h = 2, d = 4.4, c = steel, m = "Metal", lod = "fine" }, x, z)
			for b = 0, 2 do
				put({ n = "CraneBand", s = "Block", y = G + 2.6 + b * 0.8, w = 1.9, h = 0.4, d = 1.9, c = if b % 2 == 0 then "#f6c445" else "#1d1f22", m = "SmoothPlastic", lod = "fine" }, x, z)
			end
		end
		-- The sill beam low across each side (the portal's knee), and a brace up the landside pair.
		put({ n = "CraneSill", s = "Block", y = G + 14, w = 1.4, h = 1.8, d = SPAN, c = c1, m = "Metal" }, x, 0)
		local bl = math.sqrt(SPAN * SPAN + (H - 16) ^ 2)
		put({ n = "CraneBrace", s = "Block", y = G + 14 + (H - 16) / 2, w = 0.8, h = 0.8, d = bl, rx = -math.atan2(H - 16, SPAN), c = c1, m = "Metal", lod = "fine" }, x, 0)
	end
	-- The portal's top beams along the rails, at both pairs of legs.
	for _, z in { zw, zl } do
		put({ n = "CraneBeam", s = "Block", y = G + H - 1, w = GAP + 1.8, h = 2, d = 1.8, c = c1, m = "Metal" }, 0, z)
		put({ n = "CraneBeam", s = "Block", y = G + 15, w = GAP, h = 1.2, d = 1.2, c = c1, m = "Metal", lod = "fine" }, 0, z)
	end
	-- The boom: two box girders, out over the water and back over the yard, with ties across.
	local by = G + C.boomY
	local z0, z1 = C.back, C.out
	local bl = z1 - z0
	for _, x in { -3.2, 3.2 } do
		put({ n = "CraneBoom", s = "Block", y = by, w = 1.6, h = 3, d = bl, c = c1, m = "Metal", lod = "both" }, x, (z0 + z1) / 2)
		put({ n = "CraneWalk", s = "Block", y = by - 1.4, w = 1, h = 0.2, d = bl, c = "#8a9096", m = "DiamondPlate", lod = "fine" }, x + (if x > 0 then 1.3 else -1.3), (z0 + z1) / 2)
	end
	-- (The boom stands on posts over the portal's top beams.)
	for _, z in { zw, zl } do
		for _, x in { -3.2, 3.2 } do
			put({ n = "CranePost", s = "Block", y = G + H + (C.boomY - H - 1.5) / 2, w = 1.4, h = C.boomY - H - 1.5, d = 1.4, c = c1, m = "Metal" }, x, z)
		end
	end
	local z = z0 + 4
	while z < z1 do
		put({ n = "CraneTie", s = "Block", y = by + 1.2, w = 6.4, h = 0.5, d = 0.5, c = c1, m = "Metal", lod = "fine" }, 0, z)
		z += 7
	end
	-- The A-frame over the waterside legs, and the stays from its head to the boom's ends.
	local ay = by + 20
	for _, x in { -3.2, 3.2 } do
		for _, dz in { -6, 6 } do
			local l = math.sqrt(36 + 20 * 20)
			put({ n = "CraneFrame", s = "Block", y = by + 10, w = 1.2, h = 1.2, d = l, rx = -math.atan2(20, -dz), c = c1, m = "Metal" }, x, zw - 4 + dz / 2)
		end
	end
	put({ n = "CraneApex", s = "Block", y = ay, w = 8, h = 1.6, d = 1.6, c = c1, m = "Metal" }, 0, zw - 4)
	put({ n = "CraneLamp", s = "Ball", y = ay + 1.3, w = 1, h = 1, d = 1, c = "#ff3b30", m = "SmoothPlastic", lamp = "#ff3b30" }, 0, zw - 4)
	for _, e in { { z1 - 6, 1 }, { zw + 22, 1 }, { z0 + 4, -1 } } do
		local ez = e[1]
		local dz, dy = ez - (zw - 4), (by + 1.5) - ay
		local l = math.sqrt(dz * dz + dy * dy)
		for _, x in { -3.2, 3.2 } do
			put({ n = "CraneStay", s = "Block", y = (ay + by + 1.5) / 2, w = 0.4, h = 0.4, d = l, rx = -math.atan2(dy, dz), c = steel, m = "Metal" }, x, (zw - 4 + ez) / 2)
		end
	end
	-- The machinery house on the back of the boom, the line's name down its side.
	put({ n = "CraneHouse", s = "Block", y = by + 4.6, w = 11, h = 6.2, d = 13, c = "#f4f1ea", m = "Metal" }, 0, z0 + 8)
	put({ n = "CraneStripe", s = "Block", y = by + 6.6, w = 11.1, h = 0.8, d = 13.1, c = c1, m = "Metal", lod = "fine" }, 0, z0 + 8)
	if winter then
		put({ n = "CraneSnow", s = "Block", y = by + 7.85, w = 10.8, h = 0.3, d = 12.8, c = "#eef3f6", m = "Snow", lod = "fine" }, 0, z0 + 8)
	end
	for _, sd in { -1, 1 } do
		put({ n = "CraneSign", s = "Block", y = by + 4.4, w = 11, h = 2.2, d = 0.1, ry = sd * -HALF_PI, c = "#000000", t = 1, text = "PORT OF VELORA", font = "GothamBlack", tc = "#1d3346", ts = "none", lod = "fine" }, sd * 5.56, z0 + 8)
	end
	-- The trolley on the boom over the ship, the cab under it, the spreader with a box below.
	local tz = 24 + 10 * hash(seed, 5)
	put({ n = "CraneTrolley", s = "Block", y = by + 0.2, w = 8.6, h = 2.2, d = 6, c = "#f4f1ea", m = "Metal" }, 0, tz)
	put({ n = "CraneCab", s = "Block", y = by - 3.6, w = 4, h = 3.6, d = 4.4, c = "#f4f1ea", m = "Metal" }, 0, tz + 4)
	put({ n = "CraneCabGlass", s = "Block", y = by - 3.4, w = 4.1, h = 2, d = 4.5, c = "#22343f", m = "Glass", lod = "fine" }, 0, tz + 4)
	local drop = 1.6 + 0.8 * hash(seed, 6) -- (the box carried up clear of the ship's stacks)
	for _, x in { -2.6, 2.6 } do
		put({ n = "CraneRope", s = "Block", y = by - 1 - drop / 2, w = 0.15, h = drop, d = 0.15, c = steel, m = "Metal", lod = "fine" }, x, tz)
	end
	local sy = by - 1 - drop
	put({ n = "CraneSpreader", s = "Block", y = sy - 0.5, w = 3.2, h = 1, d = CL, ry = HALF_PI, c = "#f6c445", m = "Metal" }, 0, tz)
	local line = LINES[1 + math.floor(hash(seed, 8) * #LINES)]
	put({ n = "CraneBox", s = "Block", y = sy - 1 - CH / 2, w = CL, h = CH, d = CW, c = line.c, m = "CorrugatedSteel" }, 0, tz)
	-- A ladder up the landside leg, lamps under the boom.
	put({ n = "CraneLadder", s = "Block", y = G + H / 2, w = 1.2, h = H - 2, d = 0.2, c = "#f6c445", m = "Metal", lod = "fine" }, -GAP / 2 - 1.5, zl)
	for _, lz in { zw + 6, zw + 26, z1 - 4 } do
		for _, x in { -3.2, 3.2 } do
			put({ n = "CraneFlood", s = "Block", y = by - 1.8, w = 1.2, h = 0.6, d = 1, c = "#fff7e0", m = "SmoothPlastic", lamp = "#fff3d6", lod = "fine" }, x, lz)
		end
	end
end

-- The container ship moored along the south quay, bow to +u (its own frame: +z its bow, x across,
-- +x to its quay side when turned): a dark hull with the red boot-topping at the water, a raised
-- forecastle, the hatch covers with boxes stacked on them, the white superstructure aft (cabins,
-- bridge with its wings, the funnel in the line's colours), lifeboats, masts and lights.
Harbour.SHIP = { u = -3, len = 96, beam = 24 }
local function containerShip(out: { Piece }, a: number, b: number, yaw: number, name: string, winter: boolean)
	local S = Harbour.SHIP
	local put = framed(out, a, b, yaw)
	local L, Bm = S.len, S.beam
	local low, deck = WY - 5, WY + 8
	local hullC, boot, sheer = "#203a5c", "#9c2a22", "#f4f1ea"
	local bowL = 18 -- the bow's taper, from z = L/2 - bowL to the stem
	local mid = (L - bowL) / 2
	local zs = -L / 2 -- the stern
	local zb = L / 2 - bowL -- where the bow's taper starts
	-- The hull's square body, the boot-topping band at the water, the sheer strake along the top.
	put({ n = "ShipHull", s = "Block", y = (low + deck) / 2, w = Bm, h = deck - low, d = mid * 2, c = hullC, m = "Metal", solid = true, lod = "both" }, 0, zs + mid)
	put({ n = "ShipBoot", s = "Block", y = WY + 0.3, w = Bm + 0.14, h = 1.6, d = mid * 2 + 0.1, c = boot, m = "Metal", lod = "near" }, 0, zs + mid)
	put({ n = "ShipSheer", s = "Block", y = deck - 0.5, w = Bm + 0.14, h = 0.6, d = mid * 2 + 0.1, c = sheer, m = "Metal", lod = "fine" }, 0, zs + mid)
	-- The bow: two wedges laid on their sides, back to back along the middle line, from the beam
	-- to the stem (a Wedge's triangle turned flat: its square end aft, its point at the stem), the
	-- red boot-topping round them at the water.
	local bowH = deck + 2 - low
	for _, sd in { -1, 1 } do
		put({ n = "ShipBow", s = "Wedge", y = low + bowH / 2, w = bowH, h = Bm / 2, d = bowL, ry = math.pi, rz = sd * HALF_PI, c = hullC, m = "Metal", solid = true, lod = "both" }, sd * Bm / 4, zb + bowL / 2)
		put({ n = "ShipBoot", s = "Wedge", y = WY + 0.3, w = 1.6, h = Bm / 2 + 0.08, d = bowL + 0.16, ry = math.pi, rz = sd * HALF_PI, c = boot, m = "Metal" }, sd * (Bm / 4 + 0.04), zb + bowL / 2 + 0.08)
		put({ n = "ShipFocsleDeck", s = "Wedge", y = deck + 2.1, w = 0.2, h = Bm / 2 - 0.5, d = bowL - 1, ry = math.pi, rz = sd * HALF_PI, c = "#5b6168", m = "DiamondPlate", lod = "fine" }, sd * (Bm / 4 - 0.25), zb + bowL / 2 - 0.5)
		put({ n = "ShipSheer", s = "Wedge", y = deck + 1.5, w = 0.6, h = Bm / 2 + 0.08, d = bowL + 0.16, ry = math.pi, rz = sd * HALF_PI, c = sheer, m = "Metal", lod = "fine" }, sd * (Bm / 4 + 0.04), zb + bowL / 2 + 0.08)
		-- The name on the bow, the anchor in its hawse.
		put({ n = "ShipName", s = "Block", y = deck - 2.2, w = 14, h = 2, d = 0.1, ry = sd * -HALF_PI, c = "#000000", t = 1, text = name, font = "GothamBlack", tc = "#f4f1ea", ts = "none", lod = "fine" }, sd * (Bm / 2 + 0.12), zb - 9)
		put({ n = "ShipHawse", s = "Cylinder", y = deck - 1, w = 0.3, h = 1.8, d = 1.8, c = "#141516", m = "Metal", lod = "fine" }, sd * (Bm / 2 + 0.1), zb - 3)
		put({ n = "ShipAnchor", s = "Block", y = deck - 2.8, w = 0.4, h = 2.4, d = 1.8, c = "#2a2d30", m = "Metal", lod = "fine" }, sd * (Bm / 2 + 0.25), zb - 3)
		-- Draught marks by the stern.
		for m = 0, 2 do
			put({ n = "ShipMark", s = "Block", y = WY + 1.4 + m * 1.4, w = 0.1, h = 0.3, d = 1.2, c = "#f4f1ea", m = "SmoothPlastic", lod = "fine" }, sd * (Bm / 2 + 0.1), zs + 3)
		end
	end
	-- The forecastle deck over the bow (a step up), its rail and the foremast with its light.
	put({ n = "ShipFocsle", s = "Block", y = deck + 1, w = Bm, h = 2, d = 6, c = hullC, m = "Metal", solid = true, lod = "near" }, 0, zb - 3)
	put({ n = "ShipFocsleDeck", s = "Block", y = deck + 2.05, w = Bm - 0.6, h = 0.1, d = 5.6, c = "#5b6168", m = "DiamondPlate", lod = "fine" }, 0, zb - 3)
	put({ n = "ShipForemast", s = "Cylinder", y = deck + 8, w = 12, h = 0.7, d = 0.7, rz = HALF_PI, c = "#f6c445", m = "Metal", lod = "near" }, 0, zb + 2)
	put({ n = "ShipLamp", s = "Ball", y = deck + 14.3, w = 0.7, h = 0.7, d = 0.7, c = "#ffffff", m = "SmoothPlastic", lamp = "#fff3d6", lod = "fine" }, 0, zb + 2)
	for _, sd in { -1, 1 } do
		put({ n = "ShipWinch", s = "Cylinder", y = deck + 2.8, w = 2.6, h = 1.4, d = 1.4, c = "#3f7d4f", m = "Metal", lod = "fine" }, sd * 5, zb - 3)
	end
	-- The deck: hatch covers in a row, each a shade lighter than the hull, with boxes on them.
	put({ n = "ShipDeck", s = "Block", y = deck + 0.1, w = Bm - 0.6, h = 0.2, d = mid * 2 - 0.6, c = "#5b6168", m = "DiamondPlate", lod = "near" }, 0, zs + mid)
	local hatches = { { zs + 19, CL + 1 }, { zs + 19 + CL + 3, 17 } }
	for hn, h in hatches do
		put({ n = "ShipHatch", s = "Block", y = deck + 0.7, w = Bm - 2, h = 1, d = h[2], c = "#3d6a84", m = "Metal", lod = "near" }, 0, h[1] + h[2] / 2)
		-- (Three rows across the hatch, one to three high, the bay's boxes 40-foot or 20-foot.)
		local boxL = if h[2] > 20 then CL else 16
		for r = -1, 1 do
			local tiers = 1 + math.floor(hash(hn * 5 + r, 31) * 3)
			local fu, fv = at(a, b, yaw, r * (CW + 0.3), h[1] + h[2] / 2)
			local top = LINES[1 + math.floor(hash(hn * 31 + r * 7 + tiers - 1, 3) * #LINES)]
			table.insert(out, { n = "BoxFar", s = "Block", u = fu, y = deck + 1.2 + tiers * CH / 2, v = fv, w = CW, h = tiers * CH, d = boxL, ry = yaw, c = top.c, m = "CorrugatedSteel", lod = "mid" })
			for t = 0, tiers - 1 do
				local cu, cv = at(a, b, yaw, r * (CW + 0.3), h[1] + h[2] / 2)
				container(out, cu, deck + 1.2 + t * CH, cv, yaw, hn * 31 + r * 7 + t, winter, boxL)
			end
		end
	end
	-- The rails round the main deck's edge (posts and a top rail; boxes take the deck).
	for _, sd in { -1, 1 } do
		put({ n = "ShipRail", s = "Block", y = deck + 1.9, w = 0.2, h = 0.2, d = mid * 2 - 8, c = "#e8e8e4", m = "Metal", lod = "fine" }, sd * (Bm / 2 - 0.3), zs + mid - 3)
		local z = zs + 2
		while z < zb - 6 do
			put({ n = "ShipRail", s = "Block", y = deck + 1, w = 0.15, h = 1.8, d = 0.15, c = "#e8e8e4", m = "Metal", lod = "fine" }, sd * (Bm / 2 - 0.3), z)
			z += 4
		end
	end
	-- The superstructure aft: four decks of cabins, the bridge on top with wings out to the sides,
	-- window bands on every deck, the funnel behind, the radar mast, lifeboats either side.
	local sz0, sd = zs + 4, 13 -- its back and depth
	local sw = Bm - 4
	local storey = 3.6
	for k = 0, 3 do
		local yk = deck + k * storey
		put({ n = "ShipHouse", s = "Block", y = yk + storey / 2, w = sw, h = storey, d = sd, c = "#f4f4f2", m = "SmoothPlastic", solid = k == 0, lod = "both" }, 0, sz0 + sd / 2)
		-- (A window a cabin, thin panes on the wall: client/WindowRooms puts the cabins behind them.)
		for q = -1, 1 do
			for _, sx in { -1, 1 } do
				put({ n = "ShipWindows", s = "Block", y = yk + storey * 0.55, w = 0.1, h = 1.3, d = 2.8, c = "#22343f", m = "Glass", lod = "near", room = "cabin" }, sx * (sw / 2 + 0.03), sz0 + sd / 2 + q * 3.7)
			end
		end
		for q = 0, 3 do
			put({ n = "ShipFront", s = "Block", y = yk + storey * 0.55, w = 2.8, h = 1.3, d = 0.1, c = "#22343f", m = "Glass", lod = "near", room = "cabin" }, (q - 1.5) * 3.7, sz0 + sd + 0.03)
		end
	end
	local brY = deck + 4 * storey
	put({ n = "ShipBridge", s = "Block", y = brY + 2, w = Bm + 2, h = 4, d = 7, c = "#f4f4f2", m = "SmoothPlastic", lod = "mid" }, 0, sz0 + sd - 3.5)
	for _, p in Kit.wheelhouse({ z = sz0 + sd - 3.5, w = Bm + 2, d = 7, y0 = brY, sill = brY + 1.6, head = brY + 3.2, top = brY + 4, c = "#f4f4f2", bars = 8 }) do
		p.n = "Ship" .. p.n
		put(p, p.u, p.v)
	end
	put({ n = "ShipBridgeTop", s = "Block", y = brY + 4.15, w = Bm + 2.4, h = 0.3, d = 7.4, c = if winter then "#eef3f6" else "#d6d8da", m = if winter then "Snow" else "Metal", lod = "near" }, 0, sz0 + sd - 3.5)
	put({ n = "ShipMast", s = "Block", y = brY + 8, w = 0.8, h = 8, d = 0.8, c = "#f4f4f2", m = "Metal", lod = "near" }, 0, sz0 + sd - 4)
	put({ n = "ShipRadar", s = "Block", y = brY + 10.5, w = 5, h = 0.4, d = 0.6, c = "#1d1f22", m = "Metal", lod = "fine" }, 0, sz0 + sd - 4)
	put({ n = "ShipRadar", s = "Block", y = brY + 8.5, w = 4, h = 0.3, d = 0.6, ry = 0.7, c = "#1d1f22", m = "Metal", lod = "fine" }, 0, sz0 + sd - 4)
	put({ n = "ShipLamp", s = "Ball", y = brY + 12.4, w = 0.7, h = 0.7, d = 0.7, c = "#ffffff", m = "SmoothPlastic", lamp = "#fff3d6", lod = "fine" }, 0, sz0 + sd - 4)
	-- (Port red and starboard green lamps on the bridge wings.)
	put({ n = "ShipLamp", s = "Ball", y = brY + 4.8, w = 0.8, h = 0.8, d = 0.8, c = "#e53935", m = "SmoothPlastic", lamp = "#ff3b30", lod = "fine" }, -(Bm / 2 + 0.6), sz0 + sd - 3.5)
	put({ n = "ShipLamp", s = "Ball", y = brY + 4.8, w = 0.8, h = 0.8, d = 0.8, c = "#43a047", m = "SmoothPlastic", lamp = "#5cff7a", lod = "fine" }, Bm / 2 + 0.6, sz0 + sd - 3.5)
	-- The funnel: black top, the line's red band, a white M.
	put({ n = "ShipFunnel", s = "Block", y = brY + 4.5, w = 5, h = 9, d = 5.5, c = "#c62828", m = "Metal", lod = "both" }, 0, sz0 + 3)
	put({ n = "ShipFunnelTop", s = "Block", y = brY + 9.6, w = 5.1, h = 1.4, d = 5.6, c = "#1d1f22", m = "Metal", lod = "near" }, 0, sz0 + 3)
	for _, sd2 in { -1, 1 } do
		put({ n = "ShipLogo", s = "Block", y = brY + 5, w = 3, h = 3, d = 0.1, ry = sd2 * -HALF_PI, c = "#000000", t = 1, text = "M", font = "LuckiestGuy", tc = "#f4f1ea", ts = "none", lod = "fine" }, sd2 * 2.56, sz0 + 3)
		-- An orange enclosed lifeboat in its davits on each side.
		put({ n = "ShipLifeboat", s = "Block", y = deck + storey * 2 + 1.4, w = 2.6, h = 2.4, d = 8, c = "#f57c00", m = "SmoothPlastic", lod = "near" }, sd2 * (sw / 2 + 1.6), sz0 + sd / 2)
		put({ n = "ShipLifeboatTop", s = "Block", y = deck + storey * 2 + 2.9, w = 2, h = 0.6, d = 6.4, c = "#f4f4f2", m = "SmoothPlastic", lod = "fine" }, sd2 * (sw / 2 + 1.6), sz0 + sd / 2)
		for _, dz in { -2.5, 2.5 } do
			put({ n = "ShipDavit", s = "Block", y = deck + storey * 2 + 2.75, w = 1.8, h = 0.4, d = 0.4, c = "#e8e8e4", m = "Metal", lod = "fine" }, sd2 * (sw / 2 + 0.8), sz0 + sd / 2 + dz)
		end
	end
	-- The stern: the transom with the ship's name and port, the flag on its staff.
	put({ n = "ShipStern", s = "Block", y = deck - 2.4, w = 13, h = 1.6, d = 0.1, c = "#000000", t = 1, text = name .. "  VELORA", font = "GothamBlack", tc = "#f4f1ea", ts = "none", lod = "fine" }, 0, zs - 0.06)
	put({ n = "ShipFlagstaff", s = "Block", y = deck + 3, w = 0.3, h = 6, d = 0.3, c = "#e8e8e4", m = "Metal", lod = "fine" }, 0, zs + 1)
	put({ n = "ShipFlag", s = "Block", y = deck + 5, w = 0.1, h = 2, d = 3, c = "#1f5aa6", m = "Fabric", lod = "fine" }, 0, zs - 0.6)
end

-- A reach stacker (the yard's big yellow lifter): a heavy chassis on four fat tyres, the cab to one
-- side, the telescopic boom from its back up over the front with a box held in its spreader.
local function reachStacker(out: { Piece }, u: number, v: number, yaw: number, seed: number)
	local put = framed(out, u, v, yaw)
	local Y = "#f2b705"
	put({ n = "StackerBody", s = "Block", y = G + 3, w = 6, h = 3, d = 14, c = Y, m = "Metal", solid = true }, 0, 0)
	put({ n = "StackerWeight", s = "Block", y = G + 3.6, w = 6.2, h = 3.6, d = 3, c = "#2a2d30", m = "Metal" }, 0, -6.4)
	put({ n = "StackerCab", s = "Block", y = G + 6.6, w = 3, h = 4, d = 3.6, c = Y, m = "Metal" }, -1.5, -1)
	put({ n = "StackerGlass", s = "Block", y = G + 7, w = 3.1, h = 2.4, d = 3.7, c = "#22343f", m = "Glass", lod = "fine" }, -1.5, -1)
	for _, sx in { -1, 1 } do
		for _, z in { -4.5, 5 } do
			put({ n = "StackerTyre", s = "Cylinder", y = G + 1.8, w = 1.6, h = 3.6, d = 3.6, c = "#1b1b1b", m = "SmoothPlastic" }, sx * 3.6, z)
			put({ n = "StackerHub", s = "Cylinder", y = G + 1.8, w = 1.7, h = 1.6, d = 1.6, c = "#b0b6bc", m = "Metal", lod = "fine" }, sx * 3.6, z)
		end
	end
	local lift = 0.38
	local bl = 20
	put({ n = "StackerBoom", s = "Block", y = G + 5 + math.sin(lift) * bl / 2, w = 1.8, h = 1.8, d = bl, rx = -lift, c = Y, m = "Metal" }, 1, -4 + math.cos(lift) * bl / 2)
	local hy, hz = G + 5 + math.sin(lift) * bl, -4 + math.cos(lift) * bl
	put({ n = "StackerSpreader", s = "Block", y = hy - 1, w = CL - 2, h = 1, d = 2.4, c = "#2a2d30", m = "Metal" }, 1, hz)
	local line = LINES[1 + math.floor(hash(seed, 9) * #LINES)]
	put({ n = "StackerBox", s = "Block", y = hy - 1.5 - CH / 2, w = CL, h = CH, d = CW, c = line.c, m = "CorrugatedSteel" }, 1, hz)
	put({ n = "StackerBeacon", s = "Ball", y = G + 8.9, w = 0.6, h = 0.6, d = 0.6, c = "#ff9800", m = "SmoothPlastic", lamp = "#ffb74d", lod = "fine" }, -1.5, -1)
end

-- A tractor unit with its trailer and a box on it, waiting at the yard (its own frame: +z ahead).
local function boxTruck(out: { Piece }, u: number, v: number, yaw: number, cab: string, seed: number, winter: boolean)
	local put = framed(out, u, v, yaw)
	local from = #out + 1
	put({ n = "TruckCab", s = "Block", y = G + 4.6, w = 6.4, h = 5, d = 5.4, c = cab, m = "SmoothPlastic", solid = true }, 0, 16)
	put({ n = "TruckGlass", s = "Block", y = G + 5.6, w = 5.8, h = 2, d = 0.1, c = "#22343f", m = "Glass", lod = "fine" }, 0, 18.75)
	put({ n = "TruckGrille", s = "Block", y = G + 3, w = 4.6, h = 1.6, d = 0.1, c = "#b0b6bc", m = "Metal", lod = "fine" }, 0, 18.76)
	put({ n = "TruckChassis", s = "Block", y = G + 3.3, w = 5, h = 1, d = 40, c = "#2a2d30", m = "Metal" }, 0, -2)
	for _, sx in { -1, 1 } do
		for _, z in { 16.5, 10, -14, -17 } do
			put({ n = "TruckTyre", s = "Cylinder", y = G + 1.5, w = 1.2, h = 3, d = 3, c = "#1b1b1b", m = "SmoothPlastic", lod = if z == 16.5 or z == -17 then "near" else "fine" }, sx * 2.8, z)
		end
		put({ n = "TruckLamp", s = "Block", y = G + 2.6, w = 0.9, h = 0.6, d = 0.1, c = "#fff7e0", m = "SmoothPlastic", lamp = "#fff3d6", lod = "fine" }, sx * 2.4, 18.77)
	end
	for i = from, #out do
		out[i].instead = "svc:boxrig"
	end
	-- (Up close: tools/servicecars' tractor and its bare trailer, the container lying on it.)
	put({ n = "TruckRig", s = "Car", car = "svc:boxrig", sc = 0.8, y = G, w = 0.05, h = 0.05, d = 0.05, c = cab }, 0, -1.5)
	local cu, cv = at(u, v, yaw, 0, -6.8)
	container(out, cu, G + 3.86, cv, yaw, seed, winter)
end

-- A gabled roof over a w x d box whose walls top out at y (its own frame), the ridge along x: the
-- gable ends filled in the walls' colour (two wedges back to back), the roof's two slopes as plates
-- overhanging a little, a ridge cap.
local function gable(put: (Piece, number, number) -> Piece, pre: string, y: number, w: number, d: number, rise: number, wall: string, wallM: string, roof: string, roofM: string, winter: boolean)
	for _, sd in { -1, 1 } do
		put({ n = pre .. "Gable", s = "Wedge", y = y + rise / 2, w = w, h = rise, d = d / 2, ry = if sd > 0 then math.pi else 0, c = wall, m = wallM, lod = "near" }, 0, sd * d / 4)
		-- (The plate along the slope, a half-thickness out from it, run on past the eaves by 1.2.)
		local pitch = math.atan2(rise, d / 2)
		local slope = math.sqrt((d / 2) ^ 2 + rise * rise)
		local over = 1.2
		local cz = d / 4 + 0.26 * math.sin(pitch) + over / 2 * math.cos(pitch)
		local cy = y + rise / 2 + 0.26 * math.cos(pitch) - over / 2 * math.sin(pitch)
		put({ n = pre .. "Roof", s = "Block", y = cy, w = w + 1.6, h = 0.5, d = slope + over, rx = sd * pitch, c = if winter then "#e8eef2" else roof, m = if winter then "Snow" else roofM, lod = "near" }, 0, sd * cz)
	end
	put({ n = pre .. "Ridge", s = "Block", y = y + rise + 0.25, w = w + 1.7, h = 0.6, d = 0.9, c = "#3a3f44", m = "Metal", lod = "fine" }, 0, 0)
end

-- A window on a wall face: glass (lit warm after dark) in a white frame with a sill. The wall's face
-- is at x (its own frame), facing out along sx (+1 or -1) when along is false; along z otherwise.
local function window(put: (Piece, number, number) -> Piece, pre: string, x: number, y: number, z: number, w: number, h: number, alongX: boolean, sd: number)
	local function at2(across: number, out2: number): (number, number)
		if alongX then
			return x + across, z + out2 * sd
		end
		return x + out2 * sd, z + across
	end
	local gx, gz = at2(0, 0.06)
	put({ n = pre .. "Glass", s = "Block", y = y, w = if alongX then w else 0.14, h = h, d = if alongX then 0.14 else w, c = "#2c3e4a", m = "Glass", lamp = "#ffd89a", lod = "fine" }, gx, gz)
	local fx, fz = at2(0, 0.12)
	put({ n = pre .. "Frame", s = "Block", y = y + h / 2 + 0.15, w = if alongX then w + 0.6 else 0.2, h = 0.3, d = if alongX then 0.2 else w + 0.6, c = "#f4f1ea", m = "SmoothPlastic", lod = "fine" }, fx, fz)
	local sx2, sz2 = at2(0, 0.22)
	put({ n = pre .. "Sill", s = "Block", y = y - h / 2 - 0.15, w = if alongX then w + 0.8 else 0.4, h = 0.3, d = if alongX then 0.4 else w + 0.8, c = "#f4f1ea", m = "SmoothPlastic", lod = "fine" }, sx2, sz2)
	put({ n = pre .. "Mullion", s = "Block", y = y, w = if alongX then 0.2 else 0.2, h = h, d = 0.2, c = "#f4f1ea", m = "SmoothPlastic", lod = "fine" }, fx, fz)
end

-- The harbour master's office: a two-storey brick house on a stone plinth, a slate roof with a
-- chimney, a lookout cupola on the ridge with a lamp, white-framed windows all round, the door
-- under a canopy facing the basin and its sign over it (its own frame: +x to the basin).
local function harbourOffice(out: { Piece }, u: number, v: number, winter: boolean)
	local put = framed(out, u, v, 0)
	local W, D, H = 28, 16, 12 -- along u, along v, the walls' height
	local brick, stone = "#9a4a36", "#8d8a82"
	put({ n = "OfficePlinth", s = "Block", y = G + 0.6, w = W + 0.8, h = 1.2, d = D + 0.8, c = stone, m = "Slate", solid = true }, 0, 0)
	put({ n = "OfficeWall", s = "Block", y = G + 1.2 + H / 2, w = W, h = H, d = D, c = brick, m = "Brick", solid = true, lod = "both" }, 0, 0)
	put({ n = "OfficeBand", s = "Block", y = G + 1.2 + H / 2, w = W + 0.3, h = 0.5, d = D + 0.3, c = "#e8e2d4", m = "Concrete", lod = "fine" }, 0, 0)
	put({ n = "OfficeEave", s = "Block", y = G + 1.2 + H - 0.3, w = W + 0.5, h = 0.6, d = D + 0.5, c = "#e8e2d4", m = "Concrete", lod = "fine" }, 0, 0)
	local top = G + 1.2 + H
	gable(put, "Office", top, W, D, 6, brick, "Brick", "#3b4450", "Slate", winter)
	-- The chimney at the back end, the cupola on the ridge.
	put({ n = "OfficeChimney", s = "Block", y = top + 5, w = 2.4, h = 6, d = 2.4, c = brick, m = "Brick" }, -W / 2 + 4, -3)
	put({ n = "OfficeCupola", s = "Block", y = top + 7.6, w = 4.4, h = 3.4, d = 4.4, c = "#f4f1ea", m = "WoodPlanks" }, 2, 0)
	put({ n = "OfficeCupolaGlass", s = "Block", y = top + 7.8, w = 4.5, h = 1.8, d = 4.5, c = "#2c3e4a", m = "Glass", lamp = "#ffd89a", lod = "fine" }, 2, 0)
	put({ n = "OfficeCupolaRoof", s = "Block", y = top + 9.6, w = 5.2, h = 0.6, d = 5.2, c = if winter then "#e8eef2" else "#2f6e5a", m = if winter then "Snow" else "Metal" }, 2, 0)
	put({ n = "OfficeVane", s = "Block", y = top + 11.2, w = 0.2, h = 2.6, d = 0.2, c = "#1d1f22", m = "Metal", lod = "fine" }, 2, 0)
	put({ n = "OfficeVaneArrow", s = "Block", y = top + 12, w = 2, h = 0.15, d = 0.15, c = "#1d1f22", m = "Metal", lod = "fine" }, 2, 0)
	-- The front (+x, to the basin): door with its canopy and steps, a window each side, three upstairs.
	local fx = W / 2
	put({ n = "OfficeDoor", s = "Block", y = G + 1.2 + 3.6, w = 0.3, h = 7.2, d = 3.6, c = "#1d3346", m = "WoodPlanks", lod = "near" }, fx + 0.1, 0)
	put({ n = "OfficeDoorFrame", s = "Block", y = G + 1.2 + 7.5, w = 0.4, h = 0.5, d = 4.6, c = "#f4f1ea", m = "SmoothPlastic", lod = "fine" }, fx + 0.15, 0)
	put({ n = "OfficeCanopy", s = "Block", y = G + 1.2 + 8.4, w = 3, h = 0.4, d = 6, c = "#1d3346", m = "Metal", lod = "near" }, fx + 1.5, 0)
	put({ n = "OfficeStep", s = "Block", y = G + 0.6, w = 2.4, h = 1.2, d = 6, c = stone, m = "Slate", solid = true, lod = "fine" }, fx + 1.6, 0)
	put({ n = "OfficeSign", s = "Block", y = G + 1.2 + 10.2, w = 13, h = 2.2, d = 0.3, ry = -HALF_PI, c = "#1d3346", m = "WoodPlanks", text = "HARBOR MASTER", font = "LuckiestGuy", tc = "#f6cf5a", ts = "none", lod = "both" }, fx + 0.2, 0)
	for _, z in { -5.2, 5.2 } do
		window(put, "Office", fx, G + 1.2 + 3.6, z, 2.8, 3.4, false, 1)
	end
	for _, z in { -5.2, 5.2 } do
		window(put, "Office", fx, G + 1.2 + 9.4, z, 2.4, 2.6, false, 1)
	end
	-- The long sides (+-z): four windows on each storey.
	for _, sd in { -1, 1 } do
		for k = 0, 3 do
			local x = -W / 2 + 4 + k * 6.6
			window(put, "Office", x, G + 1.2 + 3.6, sd * D / 2, 2.8, 3.4, true, sd)
			window(put, "Office", x, G + 1.2 + 9.2, sd * D / 2, 2.6, 2.8, true, sd)
		end
	end
	-- The flagpole by the back corner, the port's blue flag.
	put({ n = "OfficeMast", s = "Cylinder", y = G + 14, w = 28, h = 0.5, d = 0.5, rz = HALF_PI, c = "#f4f4f2", m = "Metal" }, -W / 2 - 2.5, 4)
	put({ n = "OfficeFlag", s = "Block", y = G + 25.2, w = 0.1, h = 3, d = 5, c = "#1e6f8a", m = "Fabric", lod = "fine" }, -W / 2 - 2.5, 6.75)
	put({ n = "OfficeMastTop", s = "Ball", y = G + 28.2, w = 0.8, h = 0.8, d = 0.8, c = "#c9a24a", m = "Metal", lod = "fine" }, -W / 2 - 2.5, 4)
end

-- The cold store: a long brick warehouse on the west quay, a corrugated roof, three roller doors on
-- a loading dock toward the basin, high windows, the name painted big on its walls (+x to the
-- basin, the ridge along x).
local function coldStore(out: { Piece }, u: number, v: number, winter: boolean)
	local put = framed(out, u, v, 0)
	local W, D, H = 44, 36, 16
	local brick = "#7d3a2d"
	put({ n = "StoreWall", s = "Block", y = G + H / 2, w = W, h = H, d = D, c = brick, m = "Brick", solid = true, lod = "both" }, 0, 0)
	put({ n = "StoreBase", s = "Block", y = G + 0.8, w = W + 0.3, h = 1.6, d = D + 0.3, c = "#5c5a55", m = "Concrete", lod = "fine" }, 0, 0)
	put({ n = "StoreEave", s = "Block", y = G + H - 0.4, w = W + 0.4, h = 0.8, d = D + 0.4, c = "#d9d2c3", m = "Concrete", lod = "fine" }, 0, 0)
	gable(put, "Store", G + H, W, D, 7, brick, "Brick", "#7f8a91", "CorrugatedSteel", winter)
	-- The loading dock along the front, its bumpers, three roller doors.
	local fx = W / 2
	put({ n = "StoreDock", s = "Block", y = G + 1.4, w = 5, h = 2.8, d = D - 4, c = "#8f8c85", m = "Concrete", solid = true }, fx + 2.5, 0)
	for k = -1, 1 do
		local z = k * 11
		put({ n = "StoreDoor", s = "Block", y = G + 2.8 + 4.5, w = 0.3, h = 9, d = 7.6, c = "#b8bec4", m = "CorrugatedSteel", lod = "near" }, fx + 0.1, z)
		put({ n = "StoreDoorFrame", s = "Block", y = G + 2.8 + 9.3, w = 0.5, h = 0.6, d = 8.6, c = "#f6c445", m = "Metal", lod = "fine" }, fx + 0.2, z)
		for _, e in { -1, 1 } do
			put({ n = "StoreDoorFrame", s = "Block", y = G + 2.8 + 4.5, w = 0.5, h = 9, d = 0.5, c = "#f6c445", m = "Metal", lod = "fine" }, fx + 0.2, z + e * 4.05)
			put({ n = "StoreBumper", s = "Block", y = G + 1.8, w = 0.6, h = 1.4, d = 0.9, c = "#141516", m = "SmoothPlastic", lod = "fine" }, fx + 5.3, z + e * 3)
		end
		put({ n = "StoreLamp", s = "Block", y = G + 2.8 + 10.4, w = 1, h = 0.5, d = 1.6, c = "#fff7e0", m = "SmoothPlastic", lamp = "#fff3d6", lod = "fine" }, fx + 0.8, z)
	end
	put({ n = "StoreSign", s = "Block", y = G + H + 3, w = 24, h = 3.2, d = 0.3, ry = -HALF_PI, c = "#000000", t = 1, text = "COLD STORE", font = "LuckiestGuy", tc = "#f4f1ea", ts = "none", lod = "both" }, fx + 0.2, 0)
	-- The long sides: the name painted big, a row of high windows.
	for _, sd in { -1, 1 } do
		put({ n = "StoreSign", s = "Block", y = G + H - 3.4, w = 34, h = 3.6, d = 0.3, ry = if sd > 0 then math.pi else 0, c = "#000000", t = 1, text = "VELORA COLD STORE", font = "LuckiestGuy", tc = "#f1e6cf", ts = "none", lod = "both" }, 0, sd * (D / 2 + 0.2))
		for k = 0, 4 do
			window(put, "Store", -W / 2 + 6 + k * 8, G + 6.5, sd * D / 2, 4, 2.6, true, sd)
		end
	end
	-- Pallets of crates by the dock.
	for k = 0, 2 do
		local z = -D / 2 + 3 + k * 2.8
		put({ n = "StorePallet", s = "Block", y = G + 0.3, w = 3.6, h = 0.6, d = 2.4, c = "#b08a5a", m = "WoodPlanks", lod = "fine" }, fx + 9, z + 30)
		local crate = put({ n = "StoreCrate", s = "Block", y = G + 1.8, w = 3.2, h = 2.4, d = 2.2, c = if k == 1 then "#e7e2d6" else "#c8a870", m = if k == 1 then "Fabric" else "WoodPlanks", lod = "fine" }, fx + 9, z + 30)
		if k ~= 1 then
			trims(out, crate)
		end
	end
end

-- Cruz Customs (the story missions' first chapter, shared/Story: Kegan's pick 2026-12-24): Maya
-- Cruz's little tuning garage at the harbour's north-west corner, its two bays opening onto Laurel
-- Ave (the block's -u street). Corrugated walls on a brick plinth, a flat roof with its parapet and
-- the name lit along the top; the left bay's door rolled up on a lift with a car's tyres stacked by
-- it, tool chests, a bench with a vice, a pegboard of tools, an engine on its stand and shop lamps
-- hung on chains; the right bay's door shut. Out front: an apron with an oil stain, tyres, oil
-- drums, an air pump and an OPEN sign.
-- In the block's frame like the rest: u, v its middle, its front (the doors) toward -u.
Harbour.CRUZ = { u = -146, v = 127, w = 22, d = 46, h = 14, bay = -9, shut = 11, door = 12 }
local function cruzCustoms(out: { Piece }, winter: boolean)
	local C = Harbour.CRUZ
	local put = framed(out, C.u, C.v, 0)
	local W, D, H = C.w, C.d, C.h
	local fx = -W / 2 -- the front wall's face (x)
	local side = "#5d6f7d" -- the corrugated siding
	local trim = "#ff6a13" -- Cruz Orange
	local navy = "#1c2733"
	local DOOR, DH = C.door, 10
	-- The plinth (brick, all round) and the floor slab (a step over the quay, inside and the apron).
	put({ n = "CruzFloor", s = "Block", y = G + 0.2, w = W, h = 0.4, d = D, c = "#a7a39b", m = "Concrete", solid = true, lod = "both" }, 0, 0)
	put({ n = "CruzApron", s = "Block", y = G + 0.15, w = 6, h = 0.3, d = D, c = "#b3afa6", m = "Concrete", solid = true, lod = "both" }, fx - 3, 0)
	put({ n = "CruzStain", s = "Cylinder", y = G + 0.32, w = 0.04, h = 3.6, d = 2.6, rz = HALF_PI, c = "#5b5750", m = "SmoothPlastic", t = 0.35, lod = "fine" }, fx - 3.2, C.bay + 1.5)
	-- The back and the two ends: siding over a brick plinth.
	put({ n = "CruzWall", s = "Block", y = G + H / 2, w = 1, h = H, d = D, c = side, m = "CorrugatedSteel", solid = true, lod = "both" }, W / 2 - 0.5, 0)
	for _, sd in { -1, 1 } do
		put({ n = "CruzWall", s = "Block", y = G + H / 2, w = W, h = H, d = 1, c = side, m = "CorrugatedSteel", solid = true, lod = "both" }, 0, sd * (D / 2 - 0.5))
		put({ n = "CruzPlinth", s = "Block", y = G + 1.2, w = W + 0.3, h = 2.4, d = 1.3, c = "#7d3a2d", m = "Brick", lod = "fine" }, 0, sd * (D / 2 - 0.5))
		-- A row of high windows down each end.
		for k = -1, 1 do
			window(put, "Cruz", k * 6, G + 9.5, sd * D / 2, 3.4, 2.2, true, sd)
		end
	end
	put({ n = "CruzPlinth", s = "Block", y = G + 1.2, w = 1.3, h = 2.4, d = D + 0.3, c = "#7d3a2d", m = "Brick", lod = "fine" }, W / 2 - 0.5, 0)
	-- The front: piers between the doors, the header over them.
	local open0, open1 = C.bay - DOOR / 2, C.bay + DOOR / 2
	local shut0, shut1 = C.shut - DOOR / 2, C.shut + DOOR / 2
	local piers = { { -D / 2, open0 }, { open1, shut0 }, { shut1, D / 2 } }
	for _, p in piers do
		local len = p[2] - p[1]
		if len > 0.2 then
			put({ n = "CruzPier", s = "Block", y = G + DH / 2, w = 1, h = DH, d = len, c = side, m = "CorrugatedSteel", solid = true, lod = "both" }, fx + 0.5, (p[1] + p[2]) / 2)
			put({ n = "CruzPlinth", s = "Block", y = G + 1.2, w = 1.3, h = 2.4, d = len + 0.15, c = "#7d3a2d", m = "Brick", lod = "fine" }, fx + 0.5, (p[1] + p[2]) / 2)
		end
	end
	put({ n = "CruzHeader", s = "Block", y = G + DH + (H - DH) / 2, w = 1, h = H - DH, d = D, c = side, m = "CorrugatedSteel", solid = true, lod = "both" }, fx + 0.5, 0)
	-- Inside: a wall between the bays (the shut bay's dark behind its door).
	put({ n = "CruzDivider", s = "Block", y = G + H / 2, w = W - 2, h = H, d = 0.8, c = "#c9c4b8", m = "Concrete", solid = true, lod = "near" }, 0.5, (open1 + shut0) / 2)
	-- Orange door frames and a yellow-and-black kerb stripe at each door's foot.
	for _, b in { C.bay, C.shut } do
		for _, e in { -1, 1 } do
			put({ n = "CruzDoorFrame", s = "Block", y = G + DH / 2, w = 0.6, h = DH, d = 0.6, c = trim, m = "Metal", lod = "fine" }, fx - 0.2, b + e * (DOOR / 2 + 0.24))
		end
		put({ n = "CruzDoorFrame", s = "Block", y = G + DH + 0.24, w = 0.6, h = 0.6, d = DOOR + 1.2, c = trim, m = "Metal", lod = "fine" }, fx - 0.2, b)
		for k = 0, 5 do
			put({ n = "CruzStripe", s = "Block", y = G + 0.42, w = 0.8, h = 0.04, d = DOOR / 6, c = if k % 2 == 0 then "#f6c445" else "#1d1f22", m = "SmoothPlastic", lod = "fine" }, fx + 0.4, b - DOOR / 2 + DOOR / 12 + k * DOOR / 6)
		end
		-- Its lamp over the door (lit after dark).
		put({ n = "CruzDoorLamp", s = "Block", y = G + DH + 1.6, w = 1.2, h = 0.6, d = 1.8, c = "#fff7e0", m = "SmoothPlastic", lamp = "#fff1d0", lod = "fine" }, fx - 0.7, b)
	end
	-- The open bay's door, rolled up in its drum over the opening; the shut bay's door down, ribbed.
	put({ n = "CruzDrum", s = "Cylinder", y = G + DH - 0.9, w = DOOR, h = 1.8, d = 1.8, c = "#8a949c", m = "Metal", lod = "near" }, fx + 1.6, C.bay)
	put({ n = "CruzRollDoor", s = "Block", y = G + DH / 2, w = 0.3, h = DH, d = DOOR, c = "#c7ccd0", m = "CorrugatedSteel", solid = true, lod = "both" }, fx + 0.6, C.shut)
	for k = 1, 9 do
		put({ n = "CruzRib", s = "Block", y = G + k * DH / 10, w = 0.12, h = 0.14, d = DOOR - 0.2, c = "#9aa2a8", m = "Metal", lod = "fine" }, fx + 0.42, C.shut)
	end
	put({ n = "CruzHandle", s = "Block", y = G + 1.2, w = 0.2, h = 0.3, d = 1.6, c = "#2a2d30", m = "Metal", lod = "fine" }, fx + 0.36, C.shut)
	-- The flat roof, its parapet and the name lit along the front.
	put({ n = "CruzRoof", s = "Block", y = G + H + 0.25, w = W + 0.6, h = 0.5, d = D + 0.6, c = if winter then "#e8eef2" else "#4a4f55", m = if winter then "Snow" else "Concrete", solid = true, lod = "both" }, 0, 0)
	for _, sd in { -1, 1 } do
		put({ n = "CruzParapet", s = "Block", y = G + H + 1, w = W + 0.8, h = 1.4, d = 0.6, c = trim, m = "Metal", lod = "near" }, 0, sd * (D / 2 + 0.1))
		put({ n = "CruzParapet", s = "Block", y = G + H + 1, w = 0.6, h = 1.4, d = D + 0.8, c = trim, m = "Metal", lod = "near" }, sd * (W / 2 + 0.1), 0)
	end
	put({ n = "CruzSignBoard", s = "Block", y = G + H + 3.6, w = 0.5, h = 4.4, d = 30, c = navy, m = "Metal", lod = "both" }, fx + 1.2, 0)
	put({ n = "CruzSign", s = "Block", y = G + H + 3.6, w = 28.4, h = 3.6, d = 0.1, ry = HALF_PI, c = "#000000", t = 1, text = "CRUZ CUSTOMS", font = "LuckiestGuy", tc = trim, ts = "#3a1500", lod = "both" }, fx + 0.9, 0)
	for _, e in { -1, 1 } do
		put({ n = "CruzSignLeg", s = "Block", y = G + H + 1.2, w = 0.4, h = 2, d = 0.4, c = "#2a2d30", m = "Metal", lod = "fine" }, fx + 1.4, e * 12)
	end
	-- The front's name painted small over each door, and a wrench painted big on the end wall.
	put({ n = "CruzBayNo", s = "Block", y = G + DH + 2.2, w = 3, h = 1.4, d = 0.1, ry = HALF_PI, c = "#000000", t = 1, text = "BAY 1", font = "LuckiestGuy", tc = "#f4f1ea", ts = "none", lod = "fine" }, fx - 0.1, C.bay - 4)
	put({ n = "CruzBayNo", s = "Block", y = G + DH + 2.2, w = 3, h = 1.4, d = 0.1, ry = HALF_PI, c = "#000000", t = 1, text = "BAY 2", font = "LuckiestGuy", tc = "#f4f1ea", ts = "none", lod = "fine" }, fx - 0.1, C.shut - 4)
	put({ n = "CruzMural", s = "Block", y = G + 6.4, w = 16, h = 3.4, d = 0.1, c = "#000000", t = 1, text = "CRUZ CUSTOMS", font = "LuckiestGuy", tc = trim, ts = navy, lod = "near" }, 0, -D / 2 - 0.1)
	put({ n = "CruzMuralBand", s = "Block", y = G + 6.4, w = W - 2, h = 4.2, d = 0.1, c = navy, m = "SmoothPlastic", lod = "near" }, 0, -D / 2 - 0.05)

	-- ---- Inside the open bay ----
	local b = C.bay
	-- Bay lines on the floor.
	for _, e in { -1, 1 } do
		put({ n = "CruzBayLine", s = "Block", y = G + 0.42, w = W - 4, h = 0.04, d = 0.3, c = "#f6c445", m = "SmoothPlastic", lod = "fine" }, 0, b + e * 5.2)
	end
	-- A two-post lift: grey posts, their arms swung in under nothing yet, the control box.
	for _, e in { -1, 1 } do
		local z = b + e * 4.2
		put({ n = "CruzLiftPost", s = "Block", y = G + 0.4 + 5, w = 1, h = 10, d = 1, c = "#5a6670", m = "Metal", lod = "near" }, 0.5, z)
		put({ n = "CruzLiftFoot", s = "Block", y = G + 0.5, w = 2, h = 0.2, d = 2, c = "#3d464d", m = "Metal", lod = "fine" }, 0.5, z)
		put({ n = "CruzLiftCap", s = "Block", y = G + 10.6, w = 1.4, h = 0.4, d = 1.4, c = "#f6c445", m = "Metal", lod = "fine" }, 0.5, z)
		for _, f in { -1, 1 } do
			put({ n = "CruzLiftArm", s = "Block", y = G + 1.1, w = 3.4, h = 0.3, d = 0.4, ry = f * 0.35, c = "#f6c445", m = "Metal", lod = "fine" }, 0.5 + f * 1.8, z - e * 0.9)
			put({ n = "CruzLiftPad", s = "Cylinder", y = G + 1.35, w = 0.2, h = 0.6, d = 0.6, rz = HALF_PI, c = "#1d1f22", m = "Rubber", lod = "fine" }, 0.5 + f * 3.3, z - e * 1.5)
		end
	end
	put({ n = "CruzLiftBeam", s = "Block", y = G + 10.4, w = 0.6, h = 0.6, d = 8.4, c = "#5a6670", m = "Metal", lod = "near" }, 0.5, b)
	put({ n = "CruzLiftBox", s = "Block", y = G + 0.4 + 4, w = 0.6, h = 1.2, d = 0.8, c = "#e9e6de", m = "SmoothPlastic", lod = "fine" }, 0.5, b - 4.2 - 1)
	put({ n = "CruzLiftButton", s = "Cylinder", y = G + 0.4 + 4.2, w = 0.1, h = 0.3, d = 0.3, rz = HALF_PI, c = "#2e7d32", m = "Neon", lod = "fine" }, 0.5, b - 4.2 - 1.42)
	-- Along the back wall: two red rolling tool chests, a bench with a vice and a pegboard of tools.
	local bx = W / 2 - 1.8
	for k, z in { b - 3.2, b + 0.4 } do
		put({ n = "CruzChest", s = "Block", y = G + 0.4 + 2, w = 2.2, h = 3.6, d = 3.2, c = "#c62828", m = "Metal", lod = "near" }, bx, z)
		for dr = 0, 4 do
			put({ n = "CruzDrawer", s = "Block", y = G + 0.9 + dr * 0.7, w = 0.06, h = 0.06, d = 2.6, c = "#d7dadc", m = "Metal", lod = "fine" }, bx - 1.13, z)
		end
		put({ n = "CruzChestTop", s = "Block", y = G + 0.4 + 3.95, w = 2.3, h = 0.3, d = 3.3, c = "#1d1f22", m = "Rubber", lod = "fine" }, bx, z)
		for _, e in { -1, 1 } do
			put({ n = "CruzCaster", s = "Cylinder", y = G + 0.4 + 0.15, w = 0.3, h = 0.3, d = 0.3, c = "#1d1f22", m = "Rubber", lod = "fine" }, bx - 0.8, z + e * 1.3)
		end
		if k == 1 then
			-- A spanner and a can of something left on top.
			put({ n = "CruzSpanner", s = "Block", y = G + 0.4 + 4.15, w = 0.3, h = 0.08, d = 1.6, ry = 0.4, c = "#b8bec4", m = "Metal", lod = "fine" }, bx - 0.2, z - 0.4)
			put({ n = "CruzCan", s = "Cylinder", y = G + 0.4 + 4.5, w = 0.7, h = 0.5, d = 0.5, rz = HALF_PI, c = "#1f5aa6", m = "Metal", lod = "fine" }, bx + 0.3, z + 0.8)
		end
	end
	-- The bench: a thick wooden top on a steel frame, a vice at one end, the pegboard over it.
	local benchZ = b + 3.8 - 0.4
	put({ n = "CruzBench", s = "Block", y = G + 0.4 + 3.1, w = 2.4, h = 0.3, d = 3.4, c = "#9b7a52", m = "Wood", lod = "near" }, bx, benchZ + 0.6)
	for _, e in { -1, 1 } do
		put({ n = "CruzBenchLeg", s = "Block", y = G + 0.4 + 1.5, w = 1.8, h = 3, d = 0.25, c = "#3d464d", m = "Metal", lod = "fine" }, bx, benchZ + 0.6 + e * 1.5)
	end
	put({ n = "CruzVice", s = "Block", y = G + 0.4 + 3.55, w = 0.9, h = 0.6, d = 0.6, c = "#1f5aa6", m = "Metal", lod = "fine" }, bx - 0.6, benchZ + 1.8)
	put({ n = "CruzPegboard", s = "Block", y = G + 7, w = 0.15, h = 4, d = 9, c = "#d9c9a3", m = "WoodPlanks", lod = "near" }, W / 2 - 1.08, b)
	for k = 0, 7 do
		local z = b - 3.8 + k * 1.1
		local long = k % 3 == 0
		put({ n = "CruzTool", s = "Block", y = G + 7 - (if long then 0.3 else 0.6), w = 0.12, h = if long then 2.2 else 1.4, d = 0.25, rz = 0, c = if k % 2 == 0 then "#9aa2a8" else "#c62828", m = "Metal", lod = "fine" }, W / 2 - 1.2, z)
	end
	-- An engine on its stand by the bench, and a trolley jack on the floor.
	put({ n = "CruzEngineStand", s = "Block", y = G + 0.4 + 1.2, w = 0.4, h = 2.4, d = 0.4, c = "#c62828", m = "Metal", lod = "fine" }, 5.2, b - 3.4)
	put({ n = "CruzEngineFoot", s = "Block", y = G + 0.55, w = 2.4, h = 0.3, d = 0.4, c = "#c62828", m = "Metal", lod = "fine" }, 5.2, b - 3.4)
	put({ n = "CruzEngine", s = "Block", y = G + 0.4 + 2.8, w = 1.8, h = 1.6, d = 2.2, c = "#6d747a", m = "Metal", lod = "near" }, 5.2, b - 3.4)
	put({ n = "CruzEngineHead", s = "Block", y = G + 0.4 + 3.75, w = 1.5, h = 0.4, d = 2.3, c = "#c62828", m = "Metal", lod = "fine" }, 5.2, b - 3.4)
	put({ n = "CruzPulley", s = "Cylinder", y = G + 0.4 + 2.7, w = 0.25, h = 0.9, d = 0.9, c = "#2a2d30", m = "Metal", lod = "fine" }, 5.2, b - 4.6)
	put({ n = "CruzJack", s = "Block", y = G + 0.75, w = 1.2, h = 0.7, d = 2.4, c = "#c62828", m = "Metal", lod = "fine" }, -5.4, b + 3.9)
	put({ n = "CruzJackBar", s = "Block", y = G + 1.4, w = 0.15, h = 0.15, d = 2.6, rx = 0.5, c = "#2a2d30", m = "Metal", lod = "fine" }, -5.4, b + 5.1)
	-- A rack of tyres against the divider, a compressor and an oil drum in the corner.
	for k = 0, 2 do
		put({ n = "CruzTyre", s = "Cylinder", y = G + 0.4 + 1.3, w = 1, h = 2.6, d = 2.6, rx = HALF_PI, c = "#1b1b1b", m = "Rubber", lod = "near" }, -2.5 + k * 1.15, b + 5.4)
		put({ n = "CruzRim", s = "Cylinder", y = G + 0.4 + 1.3, w = 1.02, h = 1.3, d = 1.3, rx = HALF_PI, c = "#9aa2a8", m = "Metal", lod = "fine" }, -2.5 + k * 1.15, b + 5.4)
	end
	put({ n = "CruzCompressor", s = "Cylinder", y = G + 0.4 + 1, w = 3.2, h = 2, d = 2, c = "#e07b24", m = "Metal", lod = "near" }, 7.6, b + 4.6)
	put({ n = "CruzCompressorTop", s = "Block", y = G + 0.4 + 2.3, w = 1.6, h = 0.7, d = 1.2, c = "#2a2d30", m = "Metal", lod = "fine" }, 7.6, b + 4.6)
	put({ n = "CruzDrum", s = "Cylinder", y = G + 0.4 + 1.5, w = 3, h = 2.2, d = 2.2, rz = HALF_PI, c = "#1f5aa6", m = "Metal", lod = "near" }, 8.6, b - 5.4)
	put({ n = "CruzDrumBand", s = "Cylinder", y = G + 0.4 + 2, w = 0.2, h = 2.25, d = 2.25, rz = HALF_PI, c = "#d7dadc", m = "Metal", lod = "fine" }, 8.6, b - 5.4)
	-- Shop lamps hung on chains, lit warm.
	for _, x in { -3.5, 4.5 } do
		put({ n = "CruzLampChain", s = "Block", y = G + H - 1.2, w = 0.1, h = 2.4, d = 0.1, c = "#2a2d30", m = "Metal", lod = "fine" }, x, b)
		put({ n = "CruzLampShade", s = "Block", y = G + H - 2.6, w = 1.2, h = 0.4, d = 4.4, c = "#2f5d7c", m = "Metal", lod = "near" }, x, b)
		local lamp = put({ n = "CruzLampTube", s = "Block", y = G + H - 2.9, w = 0.6, h = 0.2, d = 4, c = "#fffaf0", m = "SmoothPlastic", lamp = "#fff5e0", lod = "fine" }, x, b)
		lamp.light = { colour = "#ffe9c4", range = 18, brightness = 0.8 }
	end
	-- ---- Out front ----
	-- A stack of tyres by the open bay, two oil drums and an air pump by the shut one, the OPEN sign.
	for k = 0, 3 do
		put({ n = "CruzStackTyre", s = "Cylinder", y = G + 0.3 + 0.5 + k * 0.95, w = 0.9, h = 2.7, d = 2.7, rz = HALF_PI, c = "#1b1b1b", m = "Rubber", lod = "near" }, fx - 2.4, -D / 2 + 2.6)
	end
	for k, z in { C.shut + DOOR / 2 + 2.4, C.shut + DOOR / 2 + 4.8 } do
		put({ n = "CruzOilDrum", s = "Cylinder", y = G + 0.3 + 1.5, w = 3, h = 2.2, d = 2.2, rz = HALF_PI, c = if k == 1 then "#c62828" else "#2e7d32", m = "Metal", lod = "near" }, fx - 1.8, z)
		put({ n = "CruzOilBand", s = "Cylinder", y = G + 0.3 + 2.2, w = 0.2, h = 2.25, d = 2.25, rz = HALF_PI, c = "#d7dadc", m = "Metal", lod = "fine" }, fx - 1.8, z)
	end
	put({ n = "CruzPump", s = "Block", y = G + 0.3 + 2, w = 1, h = 4, d = 1.4, c = "#c62828", m = "Metal", lod = "near" }, fx - 1.4, (open1 + shut0) / 2 + 0.6)
	put({ n = "CruzPumpDial", s = "Cylinder", y = G + 0.3 + 3.2, w = 0.1, h = 0.8, d = 0.8, rz = HALF_PI, ry = 0, c = "#f4f1ea", m = "SmoothPlastic", lod = "fine" }, fx - 1.95, (open1 + shut0) / 2 + 0.6)
	put({ n = "CruzPumpHose", s = "Block", y = G + 0.3 + 1.4, w = 0.18, h = 0.18, d = 1.6, rx = 0.6, c = "#1d1f22", m = "Rubber", lod = "fine" }, fx - 1.95, (open1 + shut0) / 2)
	put({ n = "CruzOpenSign", s = "Block", y = G + 5.4, w = 0.3, h = 1.6, d = 3.6, c = navy, m = "SmoothPlastic", lod = "near" }, fx - 0.25, (open1 + shut0) / 2 + 0.6)
	put({ n = "CruzOpenWords", s = "Block", y = G + 5.4, w = 3.2, h = 1.2, d = 0.1, ry = HALF_PI, c = "#000000", t = 1, text = "OPEN", font = "LuckiestGuy", tc = "#7cf29c", ts = "#0b3d1a", lod = "fine" }, fx - 0.42, (open1 + shut0) / 2 + 0.6)
end

-- A navigation buoy floating in the basin: a can (red) or a cone-topped (green) float, a band, a
-- little cage with its light on top.
local function buoy(out: { Piece }, u: number, v: number, red: boolean)
	local c = if red then "#c62828" else "#2e7d32"
	table.insert(out, { n = "BuoyBody", s = "Cylinder", u = u, y = WY + 1.2, v = v, w = 4, h = 3.4, d = 3.4, rz = HALF_PI, c = c, m = "SmoothPlastic", lod = "near" })
	table.insert(out, { n = "BuoyBand", s = "Cylinder", u = u, y = WY + 2.2, v = v, w = 0.6, h = 3.5, d = 3.5, rz = HALF_PI, c = "#f4f1ea", m = "SmoothPlastic", lod = "fine" })
	if red then
		table.insert(out, { n = "BuoyTop", s = "Block", u = u, y = WY + 4.6, v = v, w = 1.6, h = 2.8, d = 1.6, c = c, m = "Metal", lod = "fine" })
	else
		table.insert(out, { n = "BuoyTop", s = "Wedge", u = u, y = WY + 4.6, v = v - 0.4, w = 1.6, h = 2.8, d = 0.8, c = c, m = "Metal", lod = "fine" })
		table.insert(out, { n = "BuoyTop", s = "Wedge", u = u, y = WY + 4.6, v = v + 0.4, w = 1.6, h = 2.8, d = 0.8, ry = math.pi, c = c, m = "Metal", lod = "fine" })
	end
	table.insert(out, { n = "BuoyLamp", s = "Ball", u = u, y = WY + 6.4, v = v, w = 0.8, h = 0.8, d = 0.8, c = if red then "#ff8a80" else "#b9f6ca", m = "SmoothPlastic", lamp = if red then "#ff3b30" else "#5cff7a", lod = "fine" })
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
	put({ n = "HallRidge", s = "Block", y = G + H + math.tan(pitch) * half + 0.2, w = 1.2, h = 0.6, d = D + 4.3, c = "#2f5d7c", m = "Metal" }, 0, 0)
	-- The gables: a board with the name across each end.
	for _, e in { -1, 1 } do
		put({ n = "HallGable", s = "Block", y = G + H + 2.4, w = W - 4, h = 4.6, d = 0.4, c = "#f4f1ea", m = "WoodPlanks" }, 0, e * (D / 2 + 0.5))
		put({ n = "HallName", s = "Block", y = G + H + 2.4, w = W - 6, h = 3.4, d = 0.1, ry = if e > 0 then math.pi else 0, c = "#000000", t = 1, text = "VELORA FISH MARKET", font = "LuckiestGuy", tc = "#1d3346", ts = "none", lod = "both" }, 0, e * (D / 2 + 0.75))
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
			trims(out, put({ n = "StallCrate", s = "Block", y = G + 0.3 + 0.7, w = 2.4, h = 1.4, d = 1.8, c = "#c8a870", m = "WoodPlanks", lod = "fine" }, x - row * 3.8, z - 2))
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
	for _, p in Animals.pieces("gull", nil, { turn = true, lod = "fine", idle = true }) do
		local pu, pv = p.u, p.v
		p.y += y
		put(p, pu, pv)
	end
end

-- ---- The block ----------------------------------------------------------------------------------

-- Everything on the quays, in the block's frame, added to out; the game's own models (lamps, bins)
-- through prop (shared/Metro's furniture prop).

-- The Seaport's ferry terminal (+x to the street, its back to the basin): a white timber hall on a
-- stone plinth, a blue tin roof, FERRY TO MANGO KEY lit over its doors under a canopy, a ticket
-- window with its clerk, the departures board, a travel poster, benches and potted palms, life
-- rings; out the back a covered gangway to the Sunbird's ramp.
local function ferryTerminal(out: { Piece }, winter: boolean)
	local T = Harbour.TERMINAL
	local put = framed(out, T.u, T.v, 0)
	local W, D, H = T.w, T.d, 11
	local white, blue = "#f4f1ea", "#2f6fb5"
	put({ n = "TerminalPlinth", s = "Block", y = G + 0.5, w = W + 0.8, h = 1, d = D + 0.8, c = "#8d8a82", m = "Slate", solid = true }, 0, 0)
	put({ n = "TerminalWall", s = "Block", y = G + 1 + H / 2, w = W, h = H, d = D, c = white, m = "WoodPlanks", solid = true, lod = "both" }, 0, 0)
	put({ n = "TerminalBand", s = "Block", y = G + 1.6, w = W + 0.3, h = 1.2, d = D + 0.3, c = blue, m = "WoodPlanks", lod = "near" }, 0, 0)
	put({ n = "TerminalEave", s = "Block", y = G + 1 + H - 0.3, w = W + 0.5, h = 0.6, d = D + 0.5, c = white, m = "Wood", lod = "near" }, 0, 0)
	local top = G + 1 + H
	gable(put, "Terminal", top, W, D, 5, white, "WoodPlanks", blue, "CorrugatedPlate", winter)
	-- A round clock in the gable over the doors' side? (The gables face the ends: a ship's wheel
	-- on the north one, a sun on the south.)
	put({ n = "TerminalWheel", s = "Cylinder", y = top + 1.8, w = 0.3, h = 3, d = 3, ry = HALF_PI, c = "#7a5a3a", m = "Wood", lod = "fine" }, 0, D / 2 + 0.05)
	put({ n = "TerminalSun", s = "Cylinder", y = top + 1.8, w = 0.3, h = 3, d = 3, ry = HALF_PI, c = "#ffc93c", m = "SmoothPlastic", lod = "fine" }, 0, -D / 2 - 0.05)
	-- The front: wide doors (dark glass), a window either side, the canopy and the lit sign.
	local fx = W / 2
	put({ n = "TerminalDoors", s = "Block", y = G + 1 + 3.8, w = 0.2, h = 7.6, d = 6, c = "#26465c", m = "Glass", t = 0.2, lamp = "#ffd89a", lod = "near" }, fx + 0.05, 4.8)
	put({ n = "TerminalDoorFrame", s = "Block", y = G + 1 + 3.8, w = 0.3, h = 8.2, d = 6.8, c = blue, m = "Wood", lod = "near" }, fx + 0.02, 4.8)
	put({ n = "TerminalDoorBar", s = "Block", y = G + 1 + 3.8, w = 0.35, h = 7.6, d = 0.25, c = blue, m = "Wood", lod = "fine" }, fx + 0.1, 4.8)
	put({ n = "TerminalCanopy", s = "Block", y = G + 1 + 8.6, w = 4, h = 0.4, d = 9, c = blue, m = "CorrugatedPlate", lod = "near" }, fx + 2, 4.8)
	for _, z in { 0.6, 9 } do
		put({ n = "TerminalCanopyPost", s = "Block", y = G + 1 + 4.3, w = 0.4, h = 8.6, d = 0.4, c = white, m = "Wood", lod = "near" }, fx + 3.7, z)
	end
	window(put, "Terminal", fx, G + 1 + 4.6, -7.6, 3.2, 3.6, false, 1)
	put({ n = "TerminalSign", s = "Block", y = G + 1 + 10.1, w = 22, h = 2.4, d = 0.3, ry = -HALF_PI, c = blue, m = "WoodPlanks", text = "FERRY TO MANGO KEY", font = "LuckiestGuy", tc = "#ffd54f", ts = "#0d2f44", tw = 4, glow = true, lod = "both" }, fx + 0.25, 0)
	put({ n = "TerminalSignFrame", s = "Block", y = G + 1 + 10.1, w = 0.2, h = 2.9, d = 22.6, c = white, m = "Wood", lod = "near" }, fx + 0.12, 0)
	-- The ticket window at the front's south end: a hatch, its sill, TICKETS over it, the clerk.
	local tz = Harbour.TICKETS.v - T.v
	put({ n = "TerminalHatch", s = "Block", y = G + 1 + 4.6, w = 0.15, h = 3, d = 3.6, c = "#3b2a1e", m = "SmoothPlastic", lod = "near" }, fx + 0.06, tz)
	put({ n = "TerminalSill", s = "Block", y = G + 1 + 3, w = 1.2, h = 0.25, d = 4.2, c = "#a77b4f", m = "Wood", lod = "near" }, fx + 0.6, tz)
	put({ n = "TerminalTickets", s = "Block", y = G + 1 + 7.2, w = 4.6, h = 1.2, d = 0.2, ry = -HALF_PI, c = "#ffd54f", m = "Wood", text = "TICKETS", font = "LuckiestGuy", tc = "#ffffff", ts = blue, tw = 4, lod = "near" }, fx + 0.12, tz)
	put({ n = "TerminalClerk", who = "staff", y = G + 1, w = 0, h = 0, d = 0, ry = HALF_PI, lod = "near" }, fx - 1.6, tz)
	-- The departures board by the doors, the travel poster beside the windows.
	put({ n = "TerminalBoard", s = "Block", y = G + 1 + 6, w = 0.25, h = 2.8, d = 5, c = "#1d2a33", m = "SmoothPlastic", lod = "near" }, fx + 0.14, 11.4)
	put({ n = "TerminalBoardText", s = "Block", y = G + 1 + 6, w = 4.6, h = 2.4, d = 0.1, ry = -HALF_PI, c = "#000000", m = "SmoothPlastic", t = 1, text = "SUNBIRD\nNOW BOARDING", font = "LuckiestGuy", tc = "#ffd54f", ts = "none", glow = true, lod = "near" }, fx + 0.3, 11.4)
	put({ n = "TerminalPoster", s = "Block", y = G + 1 + 4.8, w = 0.15, h = 4.6, d = 3.4, c = "#7fd3e0", m = "SmoothPlastic", lod = "near" }, fx + 0.1, -11.4)
	put({ n = "TerminalPosterSun", s = "Cylinder", y = G + 1 + 6, w = 0.08, h = 1.4, d = 1.4, c = "#ffc93c", m = "SmoothPlastic", lod = "fine" }, fx + 0.2, -10.7)
	put({ n = "TerminalPosterSea", s = "Block", y = G + 1 + 3.4, w = 0.08, h = 1.6, d = 3.2, c = "#1e88b5", m = "SmoothPlastic", lod = "fine" }, fx + 0.2, -11.4)
	put({ n = "TerminalPosterIsle", s = "Block", y = G + 1 + 4.4, w = 0.08, h = 0.8, d = 2, c = "#43a047", m = "SmoothPlastic", lod = "fine" }, fx + 0.22, -11.7)
	put({ n = "TerminalPosterText", s = "Block", y = G + 1 + 6.6, w = 3, h = 0.8, d = 0.05, ry = -HALF_PI, c = "#000000", m = "SmoothPlastic", t = 1, text = "MANGO KEY", font = "LuckiestGuy", tc = "#ffffff", ts = "#1d3346", lod = "fine" }, fx + 0.25, -11.4)
	-- Life rings on the north and south ends.
	for _, sd in { -1, 1 } do
		for k = 0, 7 do
			local a = k / 8 * math.pi * 2
			put({ n = "TerminalRing", s = "Block", y = G + 1 + 5 + math.sin(a) * 1.1, w = 0.6, h = 0.9, d = 0.4, rz = a + HALF_PI, c = if k % 2 == 0 then "#e53935" else "#f4f4f2", m = "SmoothPlastic", lod = "fine" }, math.cos(a) * 1.1 + 2, sd * (D / 2 + 0.25))
		end
	end
	-- Benches and potted palms along the front (the palms in white tubs).
	for _, z in { -6.4, 11.4 } do
		put({ n = "TerminalBench", s = "Block", y = G + 1.6, w = 1.6, h = 0.3, d = 5, c = "#8a6a4a", m = "WoodPlanks", lod = "near" }, fx + 1.4, z)
		put({ n = "TerminalBenchBack", s = "Block", y = G + 2.6, w = 0.25, h = 1.4, d = 5, c = "#8a6a4a", m = "WoodPlanks", lod = "fine" }, fx + 0.55, z)
		put({ n = "TerminalBenchLeg", s = "Block", y = G + 0.75, w = 1.2, h = 1.5, d = 4.4, c = "#2a2d30", m = "Metal", lod = "fine" }, fx + 1.4, z)
	end
	if not winter then
		for _, z in { -D / 2 + 1.2, 8.2 } do
			local tub = put({ n = "TerminalTub", s = "Cylinder", y = G + 1.3, w = 2.6, h = 3, d = 3, rz = HALF_PI, c = white, m = "Concrete", lod = "near" }, fx + 1.9, z)
			local palm: { Piece } = {}
			Kit.palm(palm, tub.u, G + 2.4, tub.v, math.floor(z * 31 + 500), nil, 0.55)
			for _, p in palm do
				p.n = "Terminal" .. p.n
				table.insert(out, p)
			end
		end
	end
	-- The back: a door to the gangway, which runs under a canopy to the ship's ramp.
	local gz = Harbour.FERRY.v + Sunbird.RAMP_Z - T.v
	put({ n = "TerminalBackDoor", s = "Block", y = G + 1 + 3.6, w = 0.2, h = 7.2, d = 4.6, c = "#26465c", m = "Glass", t = 0.2, lamp = "#ffd89a", lod = "near" }, -fx - 0.05, gz + 2.6)
	local g0 = (Harbour.BASIN.u1 + 1.6) - T.u -- (the coping's inner edge)
	local g1 = -fx
	for _, sd in { -1, 1 } do
		for _, x in { g0 + 0.6, (g0 + g1) / 2 } do
			put({ n = "TerminalGangPost", s = "Block", y = G + 4.5, w = 0.4, h = 9, d = 0.4, c = white, m = "Metal", lod = "near" }, x, gz + sd * 5.2)
		end
		put({ n = "TerminalGangRail", s = "Block", y = G + 3, w = g1 - g0, h = 0.25, d = 0.25, c = white, m = "Metal", lod = "fine" }, (g0 + g1) / 2, gz + sd * 5.2)
	end
	put({ n = "TerminalGangRoof", s = "Block", y = G + 9.2, w = g1 - g0 + 1, h = 0.35, d = 11.4, c = blue, m = "CorrugatedPlate", lod = "near" }, (g0 + g1) / 2, gz)
	put({ n = "TerminalGangSign", s = "Block", y = G + 8.2, w = 7, h = 1.4, d = 0.2, ry = HALF_PI, c = blue, m = "Wood", text = "SUNBIRD", font = "LuckiestGuy", tc = "#ffffff", ts = "#0d2f44", tw = 4, both = true, lod = "near" }, g0 + 0.4, gz)
end

-- The Sunbird at its berth: the ship's own pieces (shared/Sunbird) turned into the harbour's frame,
-- each named Ferry... (one object), its ramp down onto the east quay.
local function ferry(out: { Piece })
	local F = Harbour.FERRY
	local put = framed(out, F.u, F.v, 0)
	for _, p in Sunbird.pieces("down", 6, -(G - WY - Sunbird.DECK) - 0.45) do
		local x, z = p.u, p.v
		p.n = "Ferry" .. p.n
		p.y += WY
		put(p, x, z)
	end
end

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
	tug(out, P.u - P.w / 2 - 6.4, 8, math.pi, "BIG BERTHA")
	rope(out, P.u - P.w / 2 + 0.3, 2, deck + 0.4, P.u - P.w / 2 - 1.8, 4, WY + 2.8)
	dinghy(out, B.u1 - 4, 30, 0.3)
	ferry(out)
	ferryTerminal(out, winter)
	tug(out, 116, B.v0 + 7, HALF_PI, "LITTLE TOOT")
	-- The container ship along the south quay under the cranes, bow toward the pier, its lines
	-- out to the bollards fore and aft.
	local S = Harbour.SHIP
	local shipV = B.v0 + 3 + S.beam / 2
	containerShip(out, S.u, shipV, HALF_PI, "VELORA STAR", winter)
	local shipDeck = WY + 8
	for _, r in { { -46, -48 }, { -28, -38 }, { 8, 12 }, { 26, 18 } } do
		rope(out, r[1], B.v0 - 0.8, G + 2.2, r[2], shipV - S.beam / 2 + 0.4, shipDeck + 0.4)
	end
	-- Navigation buoys and white mooring buoys out in the basin.
	buoy(out, 100, 58, true)
	buoy(out, 100, 112, false)
	for _, m in { { 26, 52 }, { 34, 108 } } do
		table.insert(out, { n = "BuoyMooring", s = "Ball", u = m[1], y = WY + 0.4, v = m[2], w = 2.6, h = 2.6, d = 2.6, c = "#f4f4f2", m = "SmoothPlastic", lod = "near" })
		table.insert(out, { n = "BuoyRing", s = "Cylinder", u = m[1], y = WY + 1.8, v = m[2], w = 0.3, h = 1, d = 1, rz = HALF_PI, c = "#2a2d30", m = "Metal", lod = "fine" })
	end
	-- Along the walls at the water: the green weed line.
	do
		local cu, cv = (B.u0 + B.u1) / 2, (B.v0 + B.v1) / 2
		local W, D = B.u1 - B.u0, B.v1 - B.v0
		for _, q in { { B.u0 + 1.56, cv, 0.12, D - 3.2 }, { B.u1 - 1.56, cv, 0.12, D - 3.2 }, { cu, B.v0 + 1.56, W - 3.2, 0.12 }, { cu, B.v1 - 1.56, W - 3.2, 0.12 } } do
			table.insert(out, { n = "QuayWeed", s = "Block", u = q[1], y = WY + 0.35, v = q[2], w = q[3], h = 0.9, d = q[4], c = "#2f4a35", m = "Slate", lod = "near" })
		end
	end

	-- ---- The south quay: two ship-to-shore cranes over the ship, the container yard behind.
	local cv0 = B.v0 - 5 - Harbour.CRANE.span / 2
	for k, c in ({ { -18, "#c62828" }, { 18, "#f6b400" } } :: { { any } }) do
		stsCrane(out, c[1], cv0, 0, c[2], k, winter)
	end
	-- (Crane rails along the quay under both pairs of legs, a yellow-and-black edge line by the water.)
	for _, z in { cv0 + Harbour.CRANE.span / 2, cv0 - Harbour.CRANE.span / 2 } do
		table.insert(out, { n = "CraneRail", s = "Block", u = -10, y = G + 0.08, v = z, w = 120, h = 0.16, d = 0.7, c = "#55595d", m = "Metal", lod = "fine" })
	end
	do
		local x0, x1 = B.u0 + 1, P.u - P.w / 2 - 2
		local n = 0
		local x = x0
		while x < x1 do
			local len = math.min(3, x1 - x)
			table.insert(out, { n = "QuayStripe", s = "Block", u = x + len / 2, y = G + 0.05, v = B.v0 - 2.6, w = len, h = 0.1, d = 0.9, c = if n % 2 == 0 then "#f6c445" else "#1d1f22", m = "SmoothPlastic", lod = "fine" })
			x += 3
			n += 1
		end
	end
	-- The yard: two blocks of stacks (40-foot boxes, the odd pair of 20-foot ones), one to four
	-- high, a driving lane between them with its painted lines, a reach stacker carrying a box
	-- down the lane, two trucks waiting with theirs. (The corner by the cranes' west end stays open
	-- for Foreman Hank's pallet: shared/CityQuests.crates.)
	local COLS = { -128, -94, -60, -26, 8, 42, 76, 110 }
	local ROWS = { { v = -155, a = true }, { v = -147.5, a = true }, { v = -140, a = true }, { v = -120, a = false }, { v = -112.5, a = false } }
	local k = 0
	for ri, r in ROWS do
		for ci, cu in COLS do
			k += 1
			if not r.a and cu < -50 then
				continue -- (Hank's corner)
			end
			local roll = hash(k, 7)
			if roll < 0.1 or (not r.a and ci == 3) then
				continue -- (an empty slot)
			end
			local stack = 1 + math.floor(hash(k, 13) * (if r.a then 4 else 3))
			local pair = hash(k, 17) < 0.25
			-- (From far off, past the boxes' own detail: the stack as one block in its top box's colour.)
			local top = LINES[1 + math.floor(hash(k * 5 + stack - 1, 3) * #LINES)]
			table.insert(out, { n = "BoxFar", s = "Block", u = cu, y = G + stack * CH / 2, v = r.v, w = CL, h = stack * CH, d = CW, c = top.c, m = "CorrugatedSteel", lod = "mid" })
			for s = 0, stack - 1 do
				if pair and s == stack - 1 then
					container(out, cu - 8.1, G + s * CH, r.v, HALF_PI, k * 5 + s, winter, 15.8)
					container(out, cu + 8.1, G + s * CH, r.v, HALF_PI, k * 5 + s + 50, winter, 15.8)
				else
					container(out, cu, G + s * CH, r.v, HALF_PI, k * 5 + s, winter)
				end
			end
		end
	end
	for _, yv in { -135.4, -124.6 } do
		table.insert(out, { n = "YardLine", s = "Block", u = 0, y = G + 0.05, v = yv, w = 290, h = 0.1, d = 0.5, c = "#f6c445", m = "SmoothPlastic", lod = "fine" })
	end
	-- (The lane's dashed middle line.)
	for x = -140, 136, 12 do
		table.insert(out, { n = "YardLine", s = "Block", u = x, y = G + 0.05, v = -130, w = 6, h = 0.1, d = 0.4, c = "#f4f1ea", m = "SmoothPlastic", lod = "fine" })
	end
	-- Tall floodlight masts over the yard (lit after dark), a rail of lamps on each head.
	for _, m in { { -77, -96 }, { 25, -96 }, { 127, -96 } } do
		table.insert(out, { n = "MastPole", s = "Cylinder", u = m[1], y = G + 18, v = m[2], w = 36, h = 1.2, d = 1.2, rz = HALF_PI, c = "#8a9096", m = "Metal", solid = true, lod = "both" })
		table.insert(out, { n = "MastFoot", s = "Cylinder", u = m[1], y = G + 0.6, v = m[2], w = 1.2, h = 2.6, d = 2.6, rz = HALF_PI, c = "#6d7378", m = "Concrete", lod = "fine" })
		table.insert(out, { n = "MastHead", s = "Block", u = m[1], y = G + 36.4, v = m[2], w = 7, h = 0.6, d = 1.4, c = "#55595d", m = "Metal", lod = "near" })
		for q = -1, 1 do
			table.insert(out, { n = "MastLamp", s = "Block", u = m[1] + q * 2.4, y = G + 35.6, v = m[2], w = 1.8, h = 1, d = 1.2, c = "#fff7e0", m = "SmoothPlastic", lamp = "#fff3d6", lod = "fine" })
		end
	end
	reachStacker(out, -60, -112, math.pi, 4)
	boxTruck(out, -112, -130, HALF_PI, "#1f5aa6", 11, winter)
	boxTruck(out, 78, -130, -HALF_PI, "#c62828", 12, winter)

	-- ---- The west quay: the fish market hall, the harbour master's office, the anchor.
	fishHall(out, (-LOTS + B.u0) / 2 - 2, 52, winter)
	harbourOffice(out, (-LOTS + B.u0) / 2, -10, winter)
	-- The cold store at the quay's north end.
	coldStore(out, -109, 120, winter)
	-- Cruz Customs, Maya's garage, at the quay's north-west corner (the story missions, shared/Story).
	cruzCustoms(out, winter)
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
		table.insert(out, { n = "AnchorPlate", s = "Block", u = au + 3.05, y = G + 1, v = av, w = 4, h = 1, d = 0.1, ry = -HALF_PI, c = "#9c7a42", m = "Metal", text = "PORT OF VELORA", font = "Bodoni", tc = "#1c1d21", ts = "none", lod = "fine" })
	end
	-- The harbour's welcome sign over the way in from the corner, on two posts.
	for _, sd in { -1, 1 } do
		table.insert(out, { n = "PortPost", s = "Block", u = -LOTS + 8, y = G + 7, v = -80 + sd * 13, w = 1, h = 14, d = 1, c = "#1d3346", m = "Metal", solid = true })
	end
	table.insert(out, { n = "PortSign", s = "Block", u = -LOTS + 8, y = G + 12.4, v = -80, w = 26.4, h = 3.6, d = 0.5, ry = HALF_PI, c = "#1d3346", m = "WoodPlanks", text = "PORT OF VELORA", font = "LuckiestGuy", tc = "#f6cf5a", ts = "#0e1c28", both = true, lod = "both" })

	-- ---- Clutter on the quays: crates, barrels, lobster pots, nets; lamps and benches; gulls.
	local spots = { { -100, 8 }, { -70, 95 }, { -76, 146 }, { 150, 122 }, { 152, -20 }, { 20, 152 }, { 90, 152 }, { -40, 152 } }
	for n, s in spots do
		local su, sv = s[1], s[2]
		local r = hash(n, 11)
		if r < 0.4 then
			for q = 0, 2 do
				local crate = { n = "QuayCrate", s = "Block", u = su + (q % 2) * 3.2, y = G + 1.2 + math.floor(q / 2) * 2.4, v = sv + (if q == 2 then 1.6 else 0), w = 3, h = 2.4, d = 3, ry = hash(n, q) * 0.3, c = "#b08a5a", m = "WoodPlanks", lod = "fine" }
				table.insert(out, crate)
				trims(out, crate)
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
