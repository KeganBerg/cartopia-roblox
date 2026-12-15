--!strict
-- Roadworks in Meridian's parking bays (shared/Metro.bays): now and then a bay is closed for street
-- works instead of holding parked cars. Water-filled barriers in orange and white close it off
-- from the road, with amber lamps on the end ones that glow at night; inside, a trench cut in the
-- asphalt with a steel road plate beside it, a heap of dug earth with a shovel in it, cones round
-- the hole, a little yellow digger with its bucket over the trench, and a ROAD WORK sign at the
-- upstream end. Two workers in hi-vis (client/InsidePeople, the "who" spots): one digging at the
-- trench, one standing by the sign. Everything stays inside the bay, so the road is still clear
-- kerb to kerb for traffic.
--
-- Roadworks.bay(out, u, v, turn, len, y, winter, seed): (u, v) the bay's middle, turn the way to
-- the street (as shared/DistrictKit: the bay runs along a, the road is out at +t), len its length,
-- y the road's top. The bay is Roadworks.DEPTH across (from its inner kerb at -DEPTH/2 to the road
-- edge at +DEPTH/2).

local Roadworks = {}

type Piece = { [string]: any }

local HALF_PI = math.pi / 2

Roadworks.DEPTH = 6.3

local ORANGE, WHITE, DARK = "#ff6d00", "#f2f2f2", "#262626"
local YELLOW = "#f9b90f"

local function placer(out: { Piece }, u: number, v: number, turn: number)
	local au, av = math.cos(turn), -math.sin(turn)
	local tu, tv = -math.sin(turn), -math.cos(turn)
	return function(p: Piece, a: number, t: number)
		p.u, p.v = u + au * a + tu * t, v + av * a + tv * t
		p.ry = turn + (p.ry or 0)
		p.lod = p.lod or "fine"
		table.insert(out, p)
	end
end

-- A water-filled barrier, its length along a (or across, turned), alternating colours.
local function barrier(put: (Piece, number, number) -> (), y: number, a: number, t: number, colour: string, across: boolean, lamp: boolean)
	local ry = if across then HALF_PI else 0
	put({ n = "Barrier", s = "Block", y = y + 1.2, w = 3.8, h = 1.6, d = 0.75, ry = ry, c = colour, m = "SmoothPlastic", solid = true, lod = "near" }, a, t)
	put({ n = "BarrierFoot", s = "Block", y = y + 0.2, w = 3.9, h = 0.4, d = 1.25, ry = ry, c = colour, m = "SmoothPlastic", solid = true }, a, t)
	-- The sloped skirt between foot and body: a band a little wider than the body.
	put({ n = "BarrierSkirt", s = "Block", y = y + 0.55, w = 3.85, h = 0.3, d = 1.0, ry = ry, c = colour, m = "SmoothPlastic" }, a, t)
	-- Two lifting slots through the top and the fill cap.
	for _, o in { -1, 1 } do
		local da, dt = if across then 0 else o * 1.0, if across then o * 1.0 else 0
		put({ n = "BarrierSlot", s = "Block", y = y + 1.75, w = 0.9, h = 0.35, d = 0.77, ry = ry, c = DARK, m = "SmoothPlastic" }, a + da, t + dt)
	end
	put({ n = "BarrierCap", s = "Cylinder", y = y + 2.03, w = 0.08, h = 0.38, d = 0.38, rz = HALF_PI, c = DARK, m = "SmoothPlastic" }, a, t)
	if lamp then
		-- An amber warning lamp clipped to the top.
		put({ n = "BarrierLampBox", s = "Block", y = y + 2.15, w = 0.4, h = 0.3, d = 0.3, ry = ry, c = DARK, m = "SmoothPlastic" }, a, t)
		put({ n = "BarrierLamp", s = "Cylinder", y = y + 2.4, w = 0.35, h = 0.5, d = 0.5, ry = ry + HALF_PI, c = "#ffb300", m = "Neon", lamp = "#ffb300", lod = "near" }, a, t)
	end
end

-- A traffic cone: square black base, orange body in three tiers, a white reflective band.
local function cone(put: (Piece, number, number) -> (), y: number, a: number, t: number)
	put({ n = "ConeBase", s = "Block", y = y + 0.06, w = 0.9, h = 0.12, d = 0.9, c = DARK, m = "SmoothPlastic" }, a, t)
	put({ n = "ConeBody", s = "Cylinder", y = y + 0.32, w = 0.4, h = 0.66, d = 0.66, rz = HALF_PI, c = ORANGE, m = "SmoothPlastic", lod = "near", solid = true }, a, t)
	put({ n = "ConeMid", s = "Cylinder", y = y + 0.66, w = 0.3, h = 0.52, d = 0.52, rz = HALF_PI, c = ORANGE, m = "SmoothPlastic" }, a, t)
	put({ n = "ConeBand", s = "Cylinder", y = y + 0.95, w = 0.28, h = 0.4, d = 0.4, rz = HALF_PI, c = WHITE, m = "SmoothPlastic" }, a, t)
	put({ n = "ConeTip", s = "Cylinder", y = y + 1.27, w = 0.36, h = 0.27, d = 0.27, rz = HALF_PI, c = ORANGE, m = "SmoothPlastic" }, a, t)
end

-- A little tracked digger, facing -a (its arm out that way), cab turned a touch.
local function digger(put: (Piece, number, number) -> (), y: number, a: number, t: number)
	-- Tracks: a long dark block each side with rollers and a sprocket, a blade at the back.
	for _, s in { -1, 1 } do
		local tt = t + s * 1.25
		put({ n = "DiggerTrack", s = "Block", y = y + 0.45, w = 4.2, h = 0.9, d = 0.75, c = DARK, m = "Rubber", solid = true, lod = "near" }, a, tt)
		for _, e in { -1, 1 } do
			put({ n = "DiggerIdler", s = "Cylinder", y = y + 0.45, w = 0.78, h = 0.9, d = 0.9, ry = HALF_PI, c = DARK, m = "Rubber" }, a + e * 2.1, tt)
		end
		for k = -1, 1 do
			put({ n = "DiggerRoller", s = "Cylinder", y = y + 0.42, w = 0.8, h = 0.42, d = 0.42, ry = HALF_PI, c = "#5a5a5a", m = "Metal" }, a + k * 1.2, tt)
		end
	end
	put({ n = "DiggerFrame", s = "Block", y = y + 1.0, w = 3.4, h = 0.3, d = 1.8, c = "#3a3a3a", m = "Metal" }, a, t)
	put({ n = "DiggerBlade", s = "Block", y = y + 0.4, w = 0.25, h = 0.7, d = 3.2, c = YELLOW, m = "Metal" }, a + 2.4, t)
	-- The upper: a yellow body, counterweight at the back, the cab with windows and a roof.
	put({ n = "DiggerBody", s = "Block", y = y + 1.6, w = 3.2, h = 0.9, d = 2.6, c = YELLOW, m = "SmoothPlastic", solid = true, lod = "near" }, a + 0.2, t)
	put({ n = "DiggerWeight", s = "Cylinder", y = y + 1.6, w = 2.5, h = 1.1, d = 1.1, ry = HALF_PI, c = "#3a3a3a", m = "Metal" }, a + 1.75, t)
	put({ n = "DiggerCab", s = "Block", y = y + 2.95, w = 1.7, h = 1.8, d = 1.5, c = YELLOW, m = "SmoothPlastic", lod = "near" }, a + 0.1, t - 0.45)
	put({ n = "DiggerGlass", s = "Block", y = y + 3.1, w = 1.72, h = 1.1, d = 1.3, c = "#2c3e50", m = "Glass", t = 0.25 }, a + 0.1, t - 0.45)
	put({ n = "DiggerRoof", s = "Block", y = y + 3.92, w = 1.9, h = 0.14, d = 1.7, c = YELLOW, m = "SmoothPlastic" }, a + 0.1, t - 0.45)
	put({ n = "DiggerBeacon", s = "Cylinder", y = y + 4.1, w = 0.22, h = 0.3, d = 0.3, rz = HALF_PI, c = "#ffb300", m = "Neon", lamp = "#ffb300" }, a + 0.6, t - 0.45)
	put({ n = "DiggerExhaust", s = "Cylinder", y = y + 2.4, w = 0.8, h = 0.16, d = 0.16, rz = HALF_PI, c = DARK, m = "Metal" }, a + 1.3, t + 0.9)
	-- The arm: a boom up and out, a stick down, the bucket at its foot, hydraulic rams along them.
	local boomA, boomY = a - 1.9, y + 3.0
	put({ n = "DiggerBoom", s = "Block", y = boomY, w = 2.6, h = 0.4, d = 0.35, rz = -0.55, c = YELLOW, m = "SmoothPlastic" }, boomA, t + 0.45)
	put({ n = "DiggerRam", s = "Cylinder", y = boomY - 0.35, w = 1.9, h = 0.16, d = 0.16, rz = -0.75, c = "#cfd4d8", m = "Metal" }, boomA + 0.25, t + 0.45)
	put({ n = "DiggerStick", s = "Block", y = y + 2.6, w = 0.35, h = 2.6, d = 0.3, rz = -0.35, c = YELLOW, m = "SmoothPlastic" }, a - 3.5, t + 0.45)
	put({ n = "DiggerBucket", s = "Block", y = y + 1.15, w = 0.9, h = 0.7, d = 1.0, rz = 0.5, c = "#4a4a4a", m = "Metal" }, a - 4.05, t + 0.45)
	for k = -1, 1 do
		put({ n = "DiggerTooth", s = "Block", y = y + 0.82, w = 0.12, h = 0.3, d = 0.14, c = "#4a4a4a", m = "Metal" }, a - 4.45, t + 0.45 + k * 0.32)
	end
end

function Roadworks.bay(out: { Piece }, u: number, v: number, turn: number, len: number, y: number, winter: boolean, seed: number)
	local put = placer(out, u, v, turn)
	local half = len / 2
	local D = Roadworks.DEPTH
	-- Barriers along the road edge, end to end, and one across each end of the bay.
	local edge = D / 2 - 0.7
	local n = math.floor((len - 2) / 3.9)
	local a0 = -(n - 1) * 3.9 / 2
	for k = 0, n - 1 do
		barrier(put, y, a0 + k * 3.9, edge, if k % 2 == 0 then ORANGE else WHITE, false, k == 0 or k == n - 1)
	end
	for _, e in { -1, 1 } do
		barrier(put, y, e * (half - 1.1), edge - 2.45, if e < 0 then WHITE else ORANGE, true, false)
	end
	-- The trench: torn asphalt round a dark hole, a steel plate laid over its other half.
	local ta, tl = 1, 7
	local inner = -0.4
	put({ n = "TrenchPit", s = "Block", y = y + 0.03, w = tl, h = 0.06, d = 2.4, c = "#2a1d14", m = "Ground", lod = "near" }, ta, inner)
	for _, s in { -1, 1 } do
		put({ n = "TrenchLip", s = "Block", y = y + 0.07, w = tl + 0.5, h = 0.14, d = 0.25, c = "#3d3f42", m = "Asphalt" }, ta, inner + s * 1.32)
		put({ n = "TrenchLip", s = "Block", y = y + 0.07, w = 0.25, h = 0.14, d = 2.4, c = "#3d3f42", m = "Asphalt" }, ta + s * (tl / 2 + 0.12), inner)
	end
	-- A pipe showing in the hole.
	put({ n = "TrenchPipe", s = "Cylinder", y = y + 0.1, w = tl - 0.4, h = 0.5, d = 0.5, c = "#4e7fa8", m = "SmoothPlastic" }, ta, inner + 0.3)
	put({ n = "RoadPlate", s = "Block", y = y + 0.08, w = 3.6, h = 0.16, d = 3, ry = 0.04, c = "#6f747a", m = "DiamondPlate", lod = "near" }, ta - tl / 2 - 2.2, inner)
	-- The spoil heap with a shovel stuck in it (snow on it in winter).
	local ha = ta - tl / 2 - 6.8
	put({ n = "Spoil", s = "Ball", y = y + 0.4, w = 4.2, h = 1.6, d = 3.2, c = "#6b4a2f", m = "Ground", lod = "near" }, ha, inner)
	put({ n = "Spoil", s = "Ball", y = y + 0.3, w = 2.4, h = 1.1, d = 2, c = "#5d4027", m = "Ground" }, ha + 1.6, inner + 0.6)
	if winter then
		put({ n = "SpoilSnow", s = "Ball", y = y + 0.62, w = 3.4, h = 1.25, d = 2.5, c = "#eef2f5", m = "Snow" }, ha - 0.2, inner - 0.1)
	end
	put({ n = "ShovelHandle", s = "Cylinder", y = y + 1.55, w = 2.6, h = 0.12, d = 0.12, rz = 1.25, c = "#8d6e63", m = "Wood" }, ha - 0.5, inner + 0.2)
	put({ n = "ShovelBlade", s = "Block", y = y + 0.45, w = 0.55, h = 0.6, d = 0.08, rz = 1.25 - HALF_PI, c = "#5f6468", m = "Metal" }, ha - 0.1, inner + 0.2)
	-- Cones round the hole's open sides.
	for _, c in { { ta - tl / 2 - 0.2, inner - 1.9 }, { ta, inner - 1.9 }, { ta + tl / 2 + 0.2, inner - 1.9 } } do
		cone(put, y, c[1], c[2])
	end
	-- The digger, its bucket over the far end of the trench.
	digger(put, y, ta + tl / 2 + 4.4, inner + 0.1)
	-- New pipe waiting to go in: a stack on timber bearers.
	local pa = ta + tl / 2 + 12
	for _, e in { -1.6, 1.6 } do
		put({ n = "PipeBearer", s = "Block", y = y + 0.15, w = 0.4, h = 0.3, d = 2.6, c = "#8d6e63", m = "Wood" }, pa + e, inner)
	end
	for k, q in { { -0.75, 0 }, { 0, 0 }, { 0.75, 0 }, { -0.375, 1 }, { 0.375, 1 } } do
		put({ n = "PipeStack", s = "Cylinder", y = y + 0.66 + q[2] * 0.64, w = 4.6, h = 0.72, d = 0.72, c = "#4e7fa8", m = "SmoothPlastic", lod = if k == 1 then "near" else "fine" }, pa, inner + q[1])
	end
	if winter then
		put({ n = "PipeSnow", s = "Block", y = y + 1.66, w = 4.4, h = 0.1, d = 1.0, c = "#eef2f5", m = "Snow" }, pa, inner)
	end
	-- The ROAD WORK sign at the upstream end: an A-frame stand, an orange diamond, black letters.
	local sa = -half + 3.4
	for _, s in { -1, 1 } do
		for _, e in { -1, 1 } do
			put({ n = "SignLeg", s = "Block", y = y + 1.32, w = 0.14, h = 2.7, d = 0.14, rz = e * 0.16, c = "#9aa0a6", m = "Metal" }, sa + e * 0.22, -1.2 + s * 0.85)
		end
	end
	put({ n = "SignBoard", s = "Block", y = y + 3.6, w = 2.3, h = 2.3, d = 0.1, rz = math.pi / 4, ry = HALF_PI, c = "#ff8f00", m = "SmoothPlastic", lod = "near" }, sa, -1.2)
	put({ n = "SignRim", s = "Block", y = y + 3.6, w = 2.5, h = 2.5, d = 0.08, rz = math.pi / 4, ry = HALF_PI, c = DARK, m = "SmoothPlastic" }, sa, -1.2)
	put({ n = "SignText", s = "Block", y = y + 3.6, w = 2.2, h = 1.3, d = 0.14, ry = HALF_PI, c = "#ff8f00", t = 1, m = "SmoothPlastic", text = "ROAD\nWORK", both = true, font = "Oswald", tc = "#111111", ts = "none", pad = 0.04 }, sa, -1.2)
	-- The workers: one at the trench with a spade's swing, one by the sign.
	put({ n = "Worker", who = "dig", dress = "work", keep = true, y = y + 0.16, w = 0, h = 0, d = 0, ry = HALF_PI, lod = "near" }, ta - tl / 2 - 1.4, inner)
	put({ n = "Worker", who = "staff", dress = "work", y = y, w = 0, h = 0, d = 0, ry = math.pi + (seed % 3) * 0.3, lod = "near" }, sa + 2.6, -1.6)
end

return Roadworks
