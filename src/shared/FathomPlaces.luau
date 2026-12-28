--!strict
-- Fathom's places (shared/Fathom says where they stand): Odessa's Dome and everything she lives
-- with, Town Square, the cinema, the bandstand, the funfair's big wheel and carousel, and the Sea
-- Gate, as pieces in shared/IslandKit's shape. Each is in a frame of its own, its middle at (0, 0);
-- shared/FathomTown sets them down. Plain arithmetic.

local function shared(name: string): any
	local env = (getfenv(1) :: any)
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end
local Fathom = shared("Fathom")
local Kit = shared("IslandKit")
local F = shared("FathomKit")

local Places = {}

type Piece = { [string]: any }
type Out = { Piece }

local PI, HALF_PI = math.pi, math.pi / 2
local box, post, span, rod, hash, shade = Kit.box, Kit.post, Kit.span, Kit.rod, Kit.hash, Kit.shade
local slab, ring, disc = F.slab, F.ring, F.disc
local BRASS, BRASS_DARK, VERDIGRIS, GLOW, WARM = F.BRASS, F.BRASS_DARK, F.VERDIGRIS, F.GLOW, F.WARM
local WOOD, WOOD_DARK = "#9a6a42", "#6b472c"

-- Words on a painted board with a brass edge, w by h, its face to -v (turned ry).
local function board(out: Out, u: number, y: number, v: number, w: number, h: number, words: string, ry: number?, c: string?, tc: string?, more: { [string]: any }?)
	local dark = c or "#174a54"
	local turn = ry or 0
	local back = box(out, "SignRim", "Block", u + math.sin(turn) * 0.1, y, v + math.cos(turn) * 0.1, w + 0.7, h + 0.7, 0.34, BRASS, "Metal", { lod = "near" })
	back.ry = turn
	local plain = box(out, "SignBack", "Block", u + math.sin(turn) * 0.24, y, v + math.cos(turn) * 0.24, w, h, 0.3, dark, "Wood", { lod = "near" })
	plain.ry = turn
	local e: { [string]: any } = { lod = "both", text = words, tc = tc or "#fff1c9", ts = shade(dark, 0.45), tw = 4, noFrame = true, dressed = true }
	for k, x in (more or {}) :: { [string]: any } do
		e[k] = x
	end
	local p = box(out, "PlaceSign", "Block", u - math.sin(turn) * 0.1, y, v - math.cos(turn) * 0.1, w, h, 0.3, dark, "Wood", e)
	p.ry = turn
	return p
end
Places.board = board

-- ---- The old road tunnel ------------------------------------------------------------------------

-- `len` of it along v, its middle at (0, 0), its road's top at y = 0: white tiles with a teal band,
-- rows of lamps (most of them dead), pipes, puddles and cracks. deep: the end by the town, where the
-- tiles give way to glass; otherwise the end by the harbour.
Places.BORE = { half = 13, high = 17 }
function Places.tunnel(len: number, deep: boolean): Out
	local out: Out = {}
	local H, T = Places.BORE.half, Places.BORE.high
	local h2 = len / 2
	slab(out, "BoreRoad", -11, 11, -h2, h2 + (if deep then 5 else 0), 0, 1.4, "#4a555a", "Asphalt")
	slab(out, "BoreRoof", -H - 1, H + 1, -h2, h2, T + 1.6, 1.6, "#3a474c", "Concrete")
	for e = -1, 1, 2 do
		slab(out, "BoreWalk", e * 11, e * H, -h2, h2 + (if deep then 5 else 0), 0.8, 2.2, "#7f8e90", "Concrete")
		box(out, "BoreWall", "Block", e * (H + 0.7), T / 2, 0, 1.4, T + 0.4, len, "#c9d2c8", "CeramicTiles", { lod = "both", solid = true })
		box(out, "BoreDado", "Block", e * (H - 0.05), 3, 0, 0.3, 4.4, len, "#2f6a70", "CeramicTiles", { lod = "both" })
		box(out, "BoreBand", "Block", e * (H - 0.08), 5.5, 0, 0.36, 0.5, len, BRASS, "Metal", { lod = "both" })
		-- (The roof's corners, slanted off.)
		local p = box(out, "BoreHaunch", "Block", e * (H - 1.5), T - 1.2, 0, 5.6, 0.8, len, "#aebab4", "CeramicTiles", { lod = "both" })
		p.rz = -e * PI / 4
		rod(out, "BorePipe", { e * (H - 0.7), 11.6, -h2 }, { e * (H - 0.7), 11.6, h2 }, 0.7, VERDIGRIS, "Metal", { lod = "both" })
		for k = 0, math.floor(len / 11) do
			local v = -h2 + 4 + k * 11
			if v < h2 - 2 then
				box(out, "PipeClip", "Block", e * (H - 0.5), 11.6, v, 1, 1.1, 0.5, BRASS_DARK, "Metal", { lod = "near" })
				if hash(k, e + 3) < 0.5 then
					F.drape(out, e * (H - 1), e * (H - 1) + 2.4, 11.2, v + 3, k * 7 + e)
				end
				if hash(k, e + 8) < 0.35 then
					-- (Tiles come away: a dark patch, the tiles on the walk under it.)
					box(out, "TileGap", "Block", e * (H - 0.04), 8 + 2 * hash(k, e), v + 2, 0.16, 1.6 + 2 * hash(k, 6), 2.4, "#4f5c5c", "Concrete", { lod = "near" })
					for q = 0, 3 do
						local t = box(out, "FallenTile", "Block", e * (H - 0.9 - 0.4 * q % 1), 0.9, v + 1 + q * 0.7, 0.7, 0.14, 0.7, "#dfe6dc", "CeramicTiles", { lod = "fine" })
						t.ry = q * 1.3
					end
				end
			end
		end
	end
	for k = 0, math.floor(len / 18) do
		local v = -h2 + 9 + k * 18
		if v < h2 - 3 then
			-- (Lamps down the middle of the roof: one in three still glows.)
			local on = k % 3 == 1
			box(out, "BoreLampCase", "Block", 0, T - 0.1, v, 1.8, 0.6, 6, "#5f6f72", "Metal", { lod = "both" })
			box(out, "BoreLamp", "Block", 0, T - 0.5, v, 1.2, 0.3, 5.2, if on then WARM else "#3f4a4c", if on then "Neon" else "SmoothPlastic", { lod = "both", light = if on then { range = 34, brightness = 1.2, colour = WARM } else nil })
			slab(out, "BoreDash", -0.3, 0.3, v - 3, v + 3, 0.03, 0.2, "#cfd8d2", "SmoothPlastic", { solid = false, lod = "near" })
		end
		if hash(k, 14) < 0.7 and v + 10 < h2 then
			disc(out, "Puddle", (hash(k, 15) - 0.5) * 14, v + 5, 2 + 2.4 * hash(k, 16), 0.04, 0.2, "#2b434b", "SmoothPlastic", { solid = false, lod = "near", t = 0.35 })
		end
	end
	if deep then
		-- The way out into the glass: a ring of brass-bound stone, and the town's welcome over it.
		for e = -1, 1, 2 do
			box(out, "BoreJamb", "Block", e * 13.6, T / 2, h2 + 2, 4, T + 1, 5, "#8b9ea0", "Limestone", { lod = "both", solid = true })
			box(out, "BoreJambLamp", "Ball", e * 11.4, 12.4, h2 - 1.4, 1.5, 1.5, 1.5, WARM, "Neon", { lod = "near", light = { range = 26, brightness = 1.2, colour = WARM } })
		end
		box(out, "BoreHead", "Block", 0, T + 1.62, h2 + 2, 31, 3.2, 5, "#8b9ea0", "Limestone", { lod = "both" })
		board(out, 0, T - 2.4, h2 - 0.8, 20, 3.4, "WELCOME TO FATHOM", 0)
		-- (Shut off behind: they've come through the dark.)
		box(out, "BoreEnd", "Block", 0, T / 2, -h2 - 1, H * 2 + 3, T + 4, 2, "#05090b", "SmoothPlastic", { lod = "both", solid = true })
	end
	return out
end

-- ---- Odessa's Dome ------------------------------------------------------------------------------

-- The glass bubble: brass ribs and rings round it, a low wall with a way in at each end (west, the
-- tunnel; east, the town), the sea held back at the east one by a skin of still water.
function Places.domeShell(): Out
	local out: Out = {}
	local r = Fathom.DOME.r
	disc(out, "DomeFloor", 0, 0, r, 0, 1.4, "#93a5a2", "Slate")
	ring(out, "DomeFooting", 0, 0, r + 1.2, 5, 0.5, 2.4, "#6f8a8c", "Concrete", 48, { solid = false })
	box(out, "DomeGlass", "Ball", 0, 0, 0, r * 2, r * 2, r * 2, F.PANE, "SmoothPlastic", { lod = "both", t = 0.88 })
	-- (Ribs either side of each doorway, none over it.)
	local N, SEG = 12, 7
	for k = 0, N - 1 do
		local an = (k + 0.5) * PI * 2 / N
		local function at(i: number): { number }
			local up = i / SEG * HALF_PI * 0.93
			return { math.sin(an) * math.cos(up) * r, math.sin(up) * r, math.cos(an) * math.cos(up) * r }
		end
		for i = 0, SEG - 1 do
			rod(out, "DomeRib", at(i), at(i + 1), 1.5, if i % 2 == 0 then VERDIGRIS else "#5fa694", "Metal", { lod = "both" })
			if i > 0 then
				local q = at(i)
				box(out, "DomeKnuckle", "Ball", q[1], q[2], q[3], 2.2, 2.2, 2.2, BRASS, "Metal", { lod = "near" })
			end
		end
	end
	for _, up in { 2, 4, 6 } do
		local a = up / SEG * HALF_PI * 0.93
		local rr, y = math.cos(a) * r, math.sin(a) * r
		for k = 0, 23 do
			local a0, a1 = k * PI / 12, (k + 1) * PI / 12
			rod(out, "DomeRing", { math.sin(a0) * rr, y, math.cos(a0) * rr }, { math.sin(a1) * rr, y, math.cos(a1) * rr }, 0.9, VERDIGRIS, "Metal", { lod = "both" })
		end
	end
	local top = math.sin(HALF_PI * 0.93) * r
	post(out, "DomeCap", 0, top - 1.2, 0, 2.2, 14, BRASS, "Metal", { lod = "both" })
	box(out, "DomeLamp", "Egg", 0, top - 2.2, 0, 8, 2.6, 8, WARM, "Neon", { lod = "both", light = { range = 60, brightness = 1.6, colour = WARM } })
	-- The low wall, open where the road goes through (at +-u).
	local gap = 0.24
	for _, q in { { -HALF_PI + gap, HALF_PI - gap }, { HALF_PI + gap, PI * 1.5 - gap } } do
		ring(out, "DomeWall", 0, 0, r - 0.8, 2, 3.2, 3.2, "#7f9a9a", "Concrete", 16, nil, q[1], q[2])
		ring(out, "DomeWallTop", 0, 0, r - 0.8, 2.6, 3.7, 0.5, BRASS, "Metal", 16, { solid = false }, q[1], q[2])
		ring(out, "DomeWallUnseen", 0, 0, r - 0.8, 1, 18, 18, F.PANE, nil, 16, { t = 1 }, q[1], q[2])
	end
	-- The doorways' arches.
	for s = -1, 1, 2 do
		for _, e in { -1, 1 } do
			box(out, "DoorPillar", "Block", s * (r - 0.6), 7.5, e * 14.2, 4.4, 15, 3.4, "#8ba0a0", "Limestone", { lod = "both", solid = true })
			box(out, "DoorPillarFoot", "Block", s * (r - 0.6), 0.9, e * 14.2, 5.2, 1.8, 4.2, "#6f8a8c", "Limestone", { lod = "near" })
			box(out, "DoorPillarCap", "Block", s * (r - 0.6), 15.3, e * 14.2, 5.2, 0.9, 4.2, BRASS, "Metal", { lod = "near" })
			box(out, "DoorLamp", "Ball", s * (r - 3.4), 11, e * 14.2, 1.6, 1.6, 1.6, WARM, "Neon", { lod = "near" })
		end
		box(out, "DoorLintel", "Block", s * (r - 0.6), 17.4, 0, 4, 3.4, 32, "#8ba0a0", "Limestone", { lod = "both" })
	end
	box(out, "WaterDoor", "Block", r - 0.4, 7.7, 0, 0.3, 15.6, 25, "#6fd6e8", "SmoothPlastic", { lod = "both", t = 0.72, tag = "waterdoor" })
	board(out, r - 3.1, 17.4, 0, 20, 2.2, "TOWN SQUARE", HALF_PI)
	board(out, r + 2, 17.4, 0, 20, 2.2, "ODESSA'S DOME", -HALF_PI)
	return out
end

-- Where the four brass gears go (client/Fathom fills them in): on a wheel-board by her workbench.
Places.SLOTS = { u = -8, y = 8.6, v = 50.4 }

-- What she lives with. The road runs through along v = 0; her workshop is on the +v side, her home
-- on the -v side.
function Places.domeHome(): Out
	local out: Out = {}
	-- The way through: a strip of road, brass studs down its sides.
	slab(out, "DomeRoad", -65, 65, -11, 11, 0.06, 0.4, "#58717c", "Asphalt", { solid = false })
	for i = -8, 8 do
		for s = -1, 1, 2 do
			box(out, "RoadStud", "Egg", i * 7.4, 0.08, s * 10.6, 0.8, 0.3, 0.8, "#e2bd6b", "Metal", { lod = "fine" })
		end
		slab(out, "RoadDash", i * 7.4 - 1.8, i * 7.4 + 1.8, -0.25, 0.25, 0.09, 0.1, "#dfeee9", "SmoothPlastic", { solid = false, lod = "near" })
	end
	-- ---- The workshop (+v) ----
	slab(out, "WorkFloor", -34, 34, 16, 48, 0.12, 0.4, "#8a6a4a", "WoodPlanks", { solid = false })
	-- (A long workbench with a vice, a lamp, jars and half a pump on it.)
	slab(out, "Workbench", 6, 28, 39.5, 45, 3.6, 0.6, WOOD, "WoodPlanks")
	for _, u in { 7.4, 17, 26.6 } do
		box(out, "BenchLeg", "Block", u, 1.65, 42.2, 1, 3.3, 4.6, WOOD_DARK, "Wood", { lod = "near" })
	end
	slab(out, "BenchShelf", 7, 27, 40, 44.6, 1.3, 0.3, WOOD_DARK, "WoodPlanks", { solid = false, lod = "near" })
	box(out, "Vice", "Block", 25.4, 4.4, 40.4, 1.5, 1.6, 1.5, "#3f6f8a", "Metal", { lod = "near" })
	rod(out, "ViceScrew", { 25.4, 4.3, 39.8 }, { 25.4, 4.3, 37.8 }, 0.34, "#cfd8de", "Metal", { lod = "fine" })
	rod(out, "ViceBar", { 24.6, 4.3, 38 }, { 26.2, 4.3, 38 }, 0.2, "#cfd8de", "Metal", { lod = "fine" })
	post(out, "PumpBody", 12, 3.6, 42, 2.6, 2.6, BRASS, "Metal", { lod = "near" })
	post(out, "PumpCollar", 12, 6.2, 42, 0.4, 3.1, BRASS_DARK, "Metal", { lod = "near" })
	rod(out, "PumpSpout", { 12, 5.2, 42 }, { 9.4, 5.2, 41.4 }, 0.9, VERDIGRIS, "Metal", { lod = "near" })
	for i = 0, 5 do
		local an = i * PI / 3
		box(out, "PumpBolt", "Egg", 12 + math.sin(an) * 1.3, 6.6, 42 + math.cos(an) * 1.3, 0.34, 0.24, 0.34, "#e2bd6b", "Metal", { lod = "fine" })
	end
	for i = 0, 3 do
		post(out, "BenchJar", 15.6 + i * 1.3, 3.6, 43.8, 1.5, 1, "#d5f1ee", "SmoothPlastic", { lod = "near", t = 0.4 })
		post(out, "JarBolts", 15.6 + i * 1.3, 3.65, 43.8, 0.8, 0.82, ({ BRASS, "#c96a4a", "#8fa5a6", "#4f9484" })[i + 1], "Pebble", { lod = "fine" })
		post(out, "JarLid", 15.6 + i * 1.3, 5.1, 43.8, 0.2, 1.06, BRASS_DARK, "Metal", { lod = "fine" })
	end
	-- (Her drawing of the tunnel, pinned out flat, a mug on its corner.)
	slab(out, "Blueprint", 17.4, 23.6, 40.2, 43, 3.65, 0.06, "#2f6f9c", "SmoothPlastic", { solid = false, lod = "near" })
	for i = 0, 3 do
		slab(out, "BlueprintLine", 18, 23, 40.7 + i * 0.6, 40.78 + i * 0.6, 3.68, 0.04, "#cfe8f4", "SmoothPlastic", { solid = false, lod = "fine" })
	end
	post(out, "Mug", 23.2, 3.65, 43.4, 0.9, 0.8, "#e5654b", "SmoothPlastic", { lod = "fine" })
	rod(out, "BenchLampArm", { 20.4, 3.6, 44.4 }, { 20.4, 6.6, 44.8 }, 0.2, BRASS, "Metal", { lod = "near" })
	rod(out, "BenchLampArm", { 20.4, 6.6, 44.8 }, { 20.4, 7.2, 42.6 }, 0.2, BRASS, "Metal", { lod = "near" })
	box(out, "BenchLampShade", "Egg", 20.4, 7, 42.4, 1.9, 1.1, 1.9, "#2f7a6d", "Metal", { lod = "near" })
	box(out, "BenchLampBulb", "Ball", 20.4, 6.6, 42.4, 0.8, 0.8, 0.8, WARM, "Neon", { lod = "near", light = { range = 22, brightness = 1.4, colour = WARM } })
	-- The tool board behind it.
	box(out, "ToolBoard", "Block", 17, 9.4, 46.6, 21, 7.4, 0.4, "#d9c39a", "WoodPlanks", { lod = "near" })
	for _, u in { 7, 27 } do
		box(out, "ToolBoardPost", "Block", u, 6.6, 46.9, 0.7, 13.2, 0.7, WOOD_DARK, "Wood", { lod = "near", solid = true })
	end
	for i = 0, 8 do
		local u, long = 8.8 + i * 2.05, 2.2 + 1.6 * hash(i, 3)
		box(out, "ToolGrip", "Block", u, 11.4, 46.25, 0.42, 1.5, 0.3, ({ "#c8452f", "#2f6f9c", "#d9a02f" })[i % 3 + 1], "SmoothPlastic", { lod = "fine" })
		box(out, "ToolShaft", "Block", u, 10.6 - long / 2, 46.25, 0.24, long, 0.18, "#cfd8de", "Metal", { lod = "fine" })
		box(out, "ToolHead", if i % 2 == 0 then "Egg" else "Block", u, 10.5 - long, 46.25, 0.95, 0.6, 0.26, "#aeb9bf", "Metal", { lod = "fine" })
	end
	-- The gear board: a round brass plate with four empty seats round a big wheel.
	local S = Places.SLOTS
	for _, e in { -1, 1 } do
		box(out, "GearPost", "Block", S.u + e * 7.4, 7, S.v + 0.9, 1.1, 14, 1.1, VERDIGRIS, "Metal", { lod = "near", solid = true })
	end
	box(out, "GearPlate", "Cylinder", S.u, S.y, S.v + 0.4, 0.7, 14.6, 14.6, "#2f5f66", "Metal", { lod = "near", ry = HALF_PI })
	box(out, "GearPlateRim", "Cylinder", S.u, S.y, S.v + 0.6, 0.7, 15.6, 15.6, BRASS, "Metal", { lod = "near", ry = HALF_PI })
	box(out, "GearHub", "Cylinder", S.u, S.y, S.v, 0.8, 4.4, 4.4, BRASS_DARK, "Metal", { lod = "near", ry = HALF_PI })
	for i = 0, 3 do
		local an = i * HALF_PI
		box(out, "GearSeat", "Cylinder", S.u + math.sin(an) * 4.7, S.y + math.cos(an) * 4.7, S.v - 0.02, 0.24, 4.2, 4.2, "#163a40", "Metal", { lod = "near", ry = HALF_PI })
		box(out, "GearPin", "Cylinder", S.u + math.sin(an) * 4.7, S.y + math.cos(an) * 4.7, S.v - 0.2, 0.7, 0.9, 0.9, BRASS, "Metal", { lod = "near", ry = HALF_PI })
	end
	-- Pipes along the floor, valves, a gauge or two, and a stack of crates.
	for k = 0, 1 do
		rod(out, "FloorPipe", { -33, 1 + k * 1.5, 47.6 }, { -16.6, 1 + k * 1.5, 51 }, 1, if k == 0 then VERDIGRIS else BRASS, "Metal", { lod = "near" })
	end
	for i = 0, 1 do
		local u = -29 + i * 7
		post(out, "GaugePost", u, 0, 45.4 + i * 1.2, 4.4, 0.5, VERDIGRIS, "Metal", { lod = "near" })
		box(out, "GaugeRim", "Cylinder", u, 5.6, 45.4 + i * 1.2, 0.5, 2.6, 2.6, BRASS, "Metal", { lod = "near", ry = HALF_PI })
		box(out, "GaugeFace", "Cylinder", u, 5.6, 45.12 + i * 1.2, 0.1, 2.1, 2.1, "#f6efd9", "Neon", { lod = "near", ry = HALF_PI })
		local n = box(out, "GaugeNeedle", "Block", u + 0.3, 5.85, 45.02 + i * 1.2, 0.14, 1, 0.06, "#c8452f", "SmoothPlastic", { lod = "fine" })
		n.rz = -0.85
	end
	Kit.crates(out, -30, 0, 34, 4, 7)
	Kit.barrel(out, -24, 0, 38, "#5f7f86")
	-- ---- Her home (-v) ----
	disc(out, "Rug", -4, -32, 12, 0.14, 0.2, "#b8483f", "Fabric", { solid = false, lod = "near" })
	disc(out, "RugRing", -4, -32, 10.6, 0.17, 0.2, "#f0dfb8", "Fabric", { solid = false, lod = "near" })
	disc(out, "RugHeart", -4, -32, 9.6, 0.2, 0.2, "#2f6f7a", "Fabric", { solid = false, lod = "near" })
	-- (A patched armchair, a round table with the record player on it.)
	local function chair(u: number, v: number, c: string)
		box(out, "Armchair", "Block", u, 1.5, v, 4.6, 1.6, 4.4, c, "Fabric", { lod = "near", solid = true })
		box(out, "ArmchairBack", "Block", u, 3.6, v - 1.9, 4.6, 4, 1.1, c, "Fabric", { lod = "near" })
		box(out, "ArmchairSeat", "Block", u, 2.5, v + 0.3, 3.2, 0.6, 3.5, shade(c, 1.2), "Fabric", { lod = "near" })
		for e = -1, 1, 2 do
			box(out, "ArmchairArm", "Block", u + e * 2.1, 2.9, v + 0.2, 0.8, 1.4, 4, shade(c, 0.85), "Fabric", { lod = "near" })
			box(out, "ArmchairFoot", "Block", u + e * 1.8, 0.35, v + 1.7, 0.5, 0.7, 0.5, WOOD_DARK, "Wood", { lod = "fine" })
		end
	end
	chair(-9, -38, "#3f7f78")
	chair(1.5, -39, "#c98a3a")
	post(out, "TeaTable", -4, 2.3, -33, 0.3, 5, WOOD, "Wood", { lod = "near", solid = true })
	post(out, "TeaTableLeg", -4, 0.1, -33, 2.3, 0.8, WOOD_DARK, "Wood", { lod = "near" })
	box(out, "RecordBox", "Block", -4, 3.1, -33, 3, 1, 2.6, "#7a3f2c", "Wood", { lod = "near" })
	post(out, "Record", -4, 3.6, -33, 0.12, 2.2, "#15181b", "SmoothPlastic", { lod = "near", tag = "record" })
	post(out, "RecordLabel", -4, 3.73, -33, 0.04, 0.7, "#e5654b", "SmoothPlastic", { lod = "fine" })
	-- (Its horn: rings opening out.)
	for i = 0, 5 do
		local t = i / 5
		local a, b = { -5 - t * 1.4, 4.2 + t * 2.4, -33.7 - t * 0.7 }, { -5 - (t + 0.2) * 1.4, 4.2 + (t + 0.2) * 2.4, -33.7 - (t + 0.2) * 0.7 }
		rod(out, "RecordHorn", a, b, 0.5 + t * t * 2.9, if i == 5 then "#e2bd6b" else BRASS, "Metal", { lod = "near" })
	end
	-- (The hammock between two posts, a blanket over its edge.)
	for e = -1, 1, 2 do
		post(out, "HammockPost", 21 + e * 8, 0, -36, 8, 0.8, WOOD_DARK, "Wood", { lod = "near", solid = true })
	end
	local hx, hy = { -8, -5.2, -2.6, 0, 2.6, 5.2, 8 }, { 7, 4.6, 3.4, 3, 3.4, 4.6, 7 }
	for i = 1, 6 do
		local wide = if i == 1 or i == 6 then 1.2 else 4.2
		span(out, "Hammock", "Block", { 21 + hx[i], hy[i], -36 }, { 21 + hx[i + 1], hy[i + 1], -36 }, wide, 0.24, if i % 2 == 0 then "#e9dcb8" else "#d98a5a", "Fabric", { lod = "near" })
	end
	box(out, "Blanket", "Block", 22, 2.6, -33.8, 3.6, 2.4, 0.2, "#4f7fae", "Fabric", { lod = "near" })
	box(out, "Pillow", "Egg", 16.6, 4.6, -36, 2, 1, 2.8, "#f6efd9", "Fabric", { lod = "near" })
	-- (Tomatoes: three raised beds under a warm lamp, the plants tied to canes.)
	for i = 0, 2 do
		local u = -36 + i * 7.4
		box(out, "PlantBed", "Block", u, 1, -44 + i * -2.4, 6, 2, 3.4, WOOD, "WoodPlanks", { lod = "near", solid = true })
		box(out, "PlantSoil", "Block", u, 2.02, -44 + i * -2.4, 5.4, 0.2, 2.8, "#4a3626", "Ground", { lod = "near" })
		for k = 0, 2 do
			local pu, pv = u - 1.9 + k * 1.9, -44 + i * -2.4
			post(out, "Cane", pu, 2, pv, 5, 0.14, "#d9c39a", "Wood", { lod = "fine" })
			for j = 0, 3 do
				local s = i * 9 + k * 3 + j
				box(out, "TomatoLeaf", "Egg", pu + (hash(s, 1) - 0.5) * 0.9, 2.9 + j * 1, pv + (hash(s, 2) - 0.5) * 0.9, 1.5, 1.1, 1.4, if j % 2 == 0 then "#4f9a45" else "#3f8240", "Grass", { lod = "near" })
				if hash(s, 3) < 0.75 then
					box(out, "Tomato", "Ball", pu + (hash(s, 4) - 0.5) * 1.6, 2.7 + j * 1, pv + 0.65, 0.55, 0.55, 0.55, if hash(s, 5) < 0.8 then "#e5412f" else "#f2a13a", "SmoothPlastic", { lod = "fine" })
				end
			end
		end
		rod(out, "GrowLampCord", { u, 14, -44 + i * -2.4 }, { u, 10.3, -44 + i * -2.4 }, 0.12, "#2b2b2b", "SmoothPlastic", { lod = "near" })
		box(out, "GrowLamp", "Egg", u, 10, -44 + i * -2.4, 2.6, 0.9, 2.6, "#ff9ad0", "Neon", { lod = "near", light = if i == 1 then { range = 22, brightness = 1.2, colour = "#ff9ad0" } else nil })
	end
	rod(out, "GrowRail", { -40, 14, -43 }, { -18, 14, -50 }, 0.3, VERDIGRIS, "Metal", { lod = "near" })
	for _, q in { { -40, -43 }, { -18, -50 } } do
		post(out, "GrowPost", q[1], 0, q[2], 14, 0.5, VERDIGRIS, "Metal", { lod = "near" })
	end
	-- (A bookcase with a radio, a stove with a kettle on.)
	box(out, "Bookcase", "Block", 7, 4.5, -47.6, 9, 9, 0.4, WOOD_DARK, "Wood", { lod = "near", solid = true })
	for k = 0, 3 do
		box(out, "BookShelf", "Block", 7, 0.6 + k * 2.6, -46.6, 9, 0.3, 2, WOOD, "Wood", { lod = "near" })
		if k < 3 then
			for i = 0, 9 do
				if hash(k, i) < 0.82 then
					local h = 1.3 + 0.7 * hash(k, i + 20)
					box(out, "Book", "Block", 3.2 + i * 0.84, 0.76 + k * 2.6 + h / 2, -46.5, 0.6, h, 1.3, F.pick({ "#c8452f", "#2f6f9c", "#d9a02f", "#4f9484", "#7a4a8a", "#e9dcb8" }, k, i + 40), "SmoothPlastic", { lod = "fine" })
				end
			end
		end
	end
	for e = -1, 1, 2 do
		box(out, "BookcaseSide", "Block", 7 + e * 4.5, 4.5, -46.6, 0.4, 9, 2.2, WOOD_DARK, "Wood", { lod = "near" })
	end
	box(out, "Stove", "Block", -14.5, 1.9, -48, 4, 3.8, 3.4, "#e9e2cf", "SmoothPlastic", { lod = "near", solid = true })
	box(out, "StoveDoor", "Block", -14.5, 1.7, -46.2, 3, 2, 0.16, "#2b3a3e", "Metal", { lod = "near" })
	box(out, "StoveGlow", "Block", -14.5, 1.7, -46.1, 2.2, 1.1, 0.1, "#ff9a4d", "Neon", { lod = "fine" })
	box(out, "Kettle", "Egg", -14, 4.6, -47.8, 1.7, 1.5, 1.7, "#c8452f", "Metal", { lod = "near" })
	rod(out, "KettleSpout", { -13.3, 4.5, -47.8 }, { -12.6, 5.2, -47.8 }, 0.3, "#c8452f", "Metal", { lod = "fine" })
	rod(out, "StovePipe", { -15.6, 3.8, -48.6 }, { -15.6, 13, -48.6 }, 0.8, "#6f8a8c", "Metal", { lod = "near" })
	-- Strings of lights across her side, and lamps by the way through.
	Kit.lights(out, { -30, 13, -20 }, { 30, 13, -20 }, 0.6, 3)
	Kit.lights(out, { -30, 13, 20 }, { 30, 13, 20 }, 0.6, 5)
	for _, u in { -30, 30 } do
		for s = -1, 1, 2 do
			F.lantern(out, u, 0, s * 20, HALF_PI, s == 1)
		end
	end
	for _, p in out do
		if p.n == "LightBulb" then
			p.c, p.m, p.lamp, p.lod = p.lamp, "Neon", nil, "near"
		end
	end
	return out
end
-- Where she stands (the dome's frame), and looks.
Places.ODESSA = { u = 14, v = 34, face = PI }

-- ---- Town Square --------------------------------------------------------------------------------

function Places.square(): Out
	local out: Out = {}
	local r = Fathom.SQUARE.r
	disc(out, "SquareFloor", 0, 0, r, 0, 1.4, "#7d959a", "Cobblestone")
	ring(out, "SquareKerb", 0, 0, r - 1, 2, 0.12, 0.8, "#a9bbb6", "Limestone", 48, { solid = false })
	-- The compass set in its floor: two rings, eight points, the four winds' letters.
	ring(out, "CompassRing", 0, 0, 38, 1, 0.1, 0.4, BRASS, "Metal", 40, { solid = false })
	ring(out, "CompassRing", 0, 0, 31, 0.6, 0.1, 0.4, BRASS, "Metal", 36, { solid = false, lod = "near" })
	disc(out, "CompassFloor", 0, 0, 30.6, 0.04, 0.3, "#2f6068", "Slate", { solid = false })
	for i = 0, 7 do
		local an = i * PI / 4
		local long = if i % 2 == 0 then 28.5 else 19
		local c = if i % 2 == 0 then "#f0e2b8" else BRASS
		-- (Each point: two long thin triangles back to back, one light, one dark.)
		for s = -1, 1, 2 do
			local w = if i % 2 == 0 then 4.6 else 3
			local p = box(out, "CompassPoint", "Wedge", math.sin(an) * long / 2 + math.cos(an) * s * w / 2, 0.08 + (i % 2) * -0.015, math.cos(an) * long / 2 - math.sin(an) * s * w / 2, 0.14, w, long, if s > 0 then c else shade(c, 0.68), "SmoothPlastic", { lod = "both" })
			-- (A wedge on its side: its upright edge along the point's middle line, narrowing outward.)
			p.ry, p.rz = an + PI, -s * HALF_PI
		end
	end
	for i, ch in { "S", "E", "N", "W" } do
		local an = (i - 1) * HALF_PI
		local p = box(out, "CompassLetter", "Block", math.sin(an) * 34.5, 0.06, math.cos(an) * 34.5, 5, 5, 0.12, "#7d959a", "SmoothPlastic", { lod = "near", text = ch, tc = "#f6e7b8", ts = "#22484f", tw = 5, noFrame = true, dressed = true })
		p.rx = HALF_PI
	end
	-- Lanterns, benches and beds of coral round it, clear of the four roads.
	for i = 0, 7 do
		local an = PI / 8 + i * PI / 4
		F.lantern(out, math.sin(an) * 57, 0, math.cos(an) * 57, an + HALF_PI, i % 2 == 0)
	end
	for i = 0, 3 do
		local an = PI / 4 + i * HALF_PI
		local u, v = math.sin(an) * 60, math.cos(an) * 60
		disc(out, "CoralBed", u, v, 7.4, 1.2, 1.4, "#a9bbb6", "Limestone")
		disc(out, "CoralBedSand", u, v, 6.6, 1.3, 0.3, F.SAND, "Sand", { solid = false, lod = "near" })
		F.reef(out, u, 1.2, v, 300 + i, 5, 6, 1.25)
		for s = -1, 1, 2 do
			local b = an + s * 0.2
			Kit.bench(out, math.sin(b) * 48, 0, math.cos(b) * 48, b + PI)
		end
	end
	-- The stand in the middle, its secret under a sailcloth.
	post(out, "StandStep", 0, 0, 0, 0.7, 26, "#a9bbb6", "Limestone", { lod = "both", solid = true })
	post(out, "Stand", 0, 0.7, 0, 1.3, 22, "#8b9ea0", "Limestone", { lod = "both", solid = true })
	ring(out, "StandTrim", 0, 0, 11, 0.6, 1.8, 0.5, BRASS, "Metal", 28, { solid = false, lod = "near" })
	return out
end
-- What's on the stand till it's theirs: a car's shape under a sheet.
function Places.sheet(): Out
	local out: Out = {}
	local c, d = "#d9d2bd", "#c3bca8"
	box(out, "Sheet", "Block", 0, 3.4, 0, 7.4, 2.6, 15.6, c, "Fabric", { lod = "both" })
	box(out, "Sheet", "Egg", 0, 4.6, 0.8, 7.2, 4.2, 11.4, c, "Fabric", { lod = "both" })
	for e = -1, 1, 2 do
		box(out, "Sheet", "Egg", 0, 3.9, e * 6.4, 7.3, 2.6, 4, c, "Fabric", { lod = "near" })
		for i = 0, 8 do
			local v = -7 + i * 1.75
			local p = box(out, "SheetFold", "Egg", e * 3.72, 3, v, 0.5, 2.9, 1.3, if i % 2 == 0 then d else c, "Fabric", { lod = "near" })
			p.rz = e * 0.08
		end
		for i = 0, 3 do
			box(out, "SheetFold", "Egg", -2.6 + i * 1.75, 3, e * 7.85, 1.3, 2.9, 0.5, if i % 2 == 0 then d else c, "Fabric", { lod = "near" })
		end
	end
	F.star(out, 1.2, 5.9, 3, 4, 1)
	return out
end

-- ---- The cinema ---------------------------------------------------------------------------------

-- The Royal: its front to -v. The middle of the front has fallen in, and the film's still running.
function Places.cinema(): Out
	local out: Out = {}
	local W, D, H = 74, 62, 34
	local wall, trim = "#c9785f", "#f0e2c4"
	slab(out, "CinemaFloor", -W / 2 + 0.3, W / 2 - 0.3, 0, D - 0.3, 0.5, 1.6, "#6f4a4a", "WoodPlanks")
	for e = -1, 1, 2 do
		box(out, "CinemaSide", "Block", e * (W / 2 - 0.8), H / 2, D / 2, 1.6, H, D, wall, "Concrete", { lod = "both", solid = true })
		-- The front's two towers, a stepped crown on each, a tall fin of neon between their windows.
		box(out, "CinemaTower", "Block", e * 28, 21, 1.5, 18, 42, 5, wall, "Concrete", { lod = "both", solid = true })
		for i, q in { { 14, 3 }, { 9.5, 3 }, { 5, 3 } } do
			box(out, "TowerCrown", "Block", e * 28, 42 + (i - 0.5) * 3, 1.5, q[1], q[2], 4.6, if i % 2 == 0 then wall else trim, "Concrete", { lod = "both" })
		end
		for _, x in { -5.6, 5.6 } do
			box(out, "TowerFin", "Block", e * 28 + x, 24, -1.4, 1.5, 34, 1, trim, "Concrete", { lod = "both" })
			box(out, "TowerNeon", "Block", e * 28 + x, 24, -2, 0.4, 32, 0.3, "#ff7ac0", "Neon", { lod = "both" })
		end
		for k = 0, 3 do
			box(out, "TowerWindow", "Block", e * 28, 14 + k * 7.4, -1.1, 6.6, 4.8, 0.3, if (k + e) % 2 == 0 then "#ffd890" else "#1c4a58", if (k + e) % 2 == 0 then "Neon" else "SmoothPlastic", { lod = "both" })
			box(out, "TowerSill", "Block", e * 28, 11.3 + k * 7.4, -1.4, 7.6, 0.5, 1, trim, "Concrete", { lod = "near" })
			box(out, "TowerMullion", "Block", e * 28, 14 + k * 7.4, -1.3, 0.36, 4.8, 0.3, trim, "Concrete", { lod = "fine" })
		end
		-- (A film poster in a brass frame.)
		local words = if e < 0 then "THE GIRL\nWHO DROVE\nTO SEA" else "NIGHT\nOF THE\nJELLYFISH"
		board(out, e * 28, 5.4, -1.3, 6.4, 8.4, words, 0, if e < 0 then "#1f5f8a" else "#5a2f7a", "#ffe9a8")
		F.crust(out, e * 28 - 9, e * 28 + 9, 0, -1.2, 40 + e, 3)
		F.drape(out, e * 28 - 8, e * 28 + 8, 42.1, -1.04, 44 + e)
	end
	box(out, "CinemaBack", "Block", 0, H / 2, D - 0.8, W, H, 1.6, wall, "Concrete", { lod = "both", solid = true })
	-- The roof: gone at the front, its beams left.
	slab(out, "CinemaRoof", -W / 2 - 0.4, W / 2 + 0.4, 26, D + 0.4, H + 1, 1.4, "#4a5f66", "Slate", { solid = false })
	for i = -2, 2 do
		box(out, "RoofBeam", "Block", i * 11, H - 0.4, 14, 1, 1.4, 26, "#4a5f66", "Metal", { lod = "both" })
	end
	-- The marquee over the way in, its letters and bulbs.
	box(out, "Marquee", "Block", 0, 16, -5, 38, 5.6, 9, "#a83f4a", "SmoothPlastic", { lod = "both" })
	box(out, "MarqueeFoot", "Block", 0, 13, -5, 39, 0.5, 9.6, BRASS, "Metal", { lod = "both" })
	box(out, "MarqueeTop", "Block", 0, 19, -5, 39, 0.5, 9.6, BRASS, "Metal", { lod = "both" })
	box(out, "MarqueeBoard", "Block", 0, 16, -9.65, 34, 4.4, 0.3, "#fff6df", "SmoothPlastic", { lod = "both", text = "NOW SHOWING: THE LONG WAY DOWN", tc = "#8a2f3a", ts = "none", noFrame = true, dressed = true, glow = true })
	for i = 0, 19 do
		for _, y in { 13.4, 18.6 } do
			box(out, "MarqueeBulb", "Ball", -18.4 + i * 1.94, y, -9.7, 0.6, 0.6, 0.6, if (i + y) % 3 < 1 then "#7a6a4a" else WARM, "Neon", { lod = "near" })
		end
	end
	box(out, "MarqueeLight", "Block", 0, 12.7, -5, 34, 0.2, 7, WARM, "Neon", { lod = "near", light = { range = 40, brightness = 1.6, colour = WARM } })
	box(out, "CinemaName", "Block", 0, 24, -3.4, 30, 7.4, 1, "#7a2f3a", "SmoothPlastic", { lod = "both", text = "THE ROYAL", tc = "#ffe9a8", ts = "#3a1218", tw = 6, noFrame = true, dressed = true, glow = true })
	for _, q in { { 0, 28, 31, 0.4 }, { 0, 20, 31, 0.4 }, { -15.4, 24, 0.4, 8 }, { 15.4, 24, 0.4, 8 } } do
		box(out, "NameNeon", "Block", q[1], q[2], -3.8, q[3], q[4], 0.4, "#ff7ac0", "Neon", { lod = "both" })
	end
	for e = -1, 1, 2 do
		rod(out, "MarqueeStay", { e * 16, 19, -8 }, { e * 16, 27, -1.6 }, 0.34, VERDIGRIS, "Metal", { lod = "near" })
		rod(out, "NamePost", { e * 14, 19, -3.4 }, { e * 14, 21, -3.4 }, 0.8, VERDIGRIS, "Metal", { lod = "near" })
	end
	-- Broken wall either side of the hole, rubble under it.
	for i = 0, 5 do
		local e = if i % 2 == 0 then -1 else 1
		local h = 8 + 7 * hash(i, 8)
		box(out, "BrokenWall", "Block", e * (18.6 - math.floor(i / 2) * 1.9), h / 2, 1.5, 2, h, 2, shade(wall, 0.9), "Concrete", { lod = "near", solid = true })
		F.rock(out, -14 + i * 5.6, 0, 2 + 3 * hash(i, 9), 60 + i, 2 + hash(i, 10) * 1.4)
	end
	-- Rows of red seats facing the screen, and the screen itself (client/FathomLife runs the film).
	for row = 0, 5 do
		for i = -7, 7 do
			if math.abs(i) > 1 and hash(row, i + 20) < 0.9 then
				local u, v = i * 3.4, 14 + row * 5
				box(out, "SeatBack", "Block", u, 3, v, 2.7, 3.2, 0.7, "#b8343f", "Fabric", { lod = "near", rx = 0.14 })
				box(out, "Seat", "Block", u, 1.9, v + 1.3, 2.7, 0.7, 2.2, "#98303a", "Fabric", { lod = "near" })
				box(out, "SeatFoot", "Block", u, 1, v + 1, 0.5, 1.2, 1.4, "#2f3f44", "Metal", { lod = "fine" })
			end
		end
	end
	box(out, "ScreenFrame", "Block", 0, 17, D - 3, 46, 25, 1, "#1a1418", "SmoothPlastic", { lod = "both" })
	for e = -1, 1, 2 do
		for _, y in { 9, 25 } do
			box(out, "ScreenArm", "Block", e * 16, y, D - 2, 1, 1, 1.6, "#2f3f44", "Metal", { lod = "near" })
		end
	end
	box(out, "ScreenFace", "Block", 0, 17, D - 3.7, 42, 21.5, 0.3, "#cfe6ff", "Neon", { lod = "both", light = { range = 58, brightness = 1.8, colour = "#bfe0ff" }, tag = "screen" })
	rod(out, "CurtainRail", { -W / 2 + 1, 29.2, D - 4.4 }, { W / 2 - 1, 29.2, D - 4.4 }, 0.5, BRASS, "Metal", { lod = "near" })
	for e = -1, 1, 2 do
		for i = 0, 3 do
			box(out, "Curtain", "Egg", e * (25.4 + i * 2), 16, D - 4.4, 2.3, 29, 1.8, if i % 2 == 0 then "#a8303c" else "#8a2530", "Fabric", { lod = "near" })
		end
	end
	for i = 0, 3 do
		F.reef(out, -32 + i * 21, H + 1, 34 + (i % 2) * 12, 700 + i, 5, 3, 1.6)
	end
	return out
end

-- ---- The bandstand ------------------------------------------------------------------------------

function Places.bandstand(): Out
	local out: Out = {}
	local R = 15
	post(out, "BandStep", 0, 0, 0, 0.9, R * 2 + 6, "#a9bbb6", "Limestone", { lod = "both", solid = true })
	post(out, "BandBase", 0, 0.9, 0, 1.5, R * 2 + 2, "#c9d2c6", "Limestone", { lod = "both", solid = true })
	disc(out, "BandFloor", 0, 0, R, 2.5, 0.2, WOOD, "WoodPlanks", { solid = true })
	for i = 0, 7 do
		local a0, a1 = (i + 0.5) * PI / 4, (i + 1.5) * PI / 4
		local u, v = math.sin(a0) * (R - 0.6), math.cos(a0) * (R - 0.6)
		local u2, v2 = math.sin(a1) * (R - 0.6), math.cos(a1) * (R - 0.6)
		post(out, "BandPost", u, 2.4, v, 11.6, 0.8, "#e9f0e4", "Metal", { lod = "both", solid = true })
		box(out, "BandKnob", "Ball", u, 12.6, v, 1.4, 1.4, 1.4, BRASS, "Metal", { lod = "near" })
		-- (Curled brackets under the eaves.)
		for s = -1, 1, 2 do
			local t = if s > 0 then { u2, v2 } else { math.sin(a0 - PI / 4) * (R - 0.6), math.cos(a0 - PI / 4) * (R - 0.6) }
			rod(out, "BandBracket", { u, 11, v }, { u + (t[1] - u) * 0.16, 13.6, v + (t[2] - v) * 0.16 }, 0.3, "#e9f0e4", "Metal", { lod = "near" })
		end
		span(out, "BandBeam", "Block", { u, 14, v }, { u2, 14, v2 }, 0.8, 1.2, "#3f8a86", "Wood", { lod = "both" })
		-- (Its rail, open to the promenade at -v.)
		if i ~= 3 then
			F.rail(out, { u, 2.4, v }, { u2, 2.4, v2 }, true, true)
		end
		-- The roof: eight sloping sides, alternately coral and cream, up to a lantern.
		local am = (a0 + a1) / 2
		local TIERS = 6
		for k = 0, TIERS - 1 do
			local r0, r1 = (R + 1.4) * (1 - k * 0.9 / TIERS), (R + 1.4) * (1 - (k + 1) * 0.9 / TIERS)
			local y0, y1 = 14.2 + k * 7.5 / TIERS, 14.2 + (k + 1) * 7.5 / TIERS
			local c = math.cos(PI / 8)
			local p = span(out, "BandRoof", "Block", { math.sin(am) * r0 * c, y0, math.cos(am) * r0 * c }, { math.sin(am) * r1 * c, y1, math.cos(am) * r1 * c }, (r0 + r1) * math.sin(PI / 8), 0.44, if i % 2 == 0 then "#e58a6a" else "#f0e2c4", "Wood", { lod = "both" })
			p.d += 0.1
		end
		rod(out, "BandHip", { math.sin(a0) * (R + 1.5), 14.3, math.cos(a0) * (R + 1.5) }, { math.sin(a0) * 1.8, 21.7, math.cos(a0) * 1.8 }, 0.8, "#3f8a86", "Metal", { lod = "both" })
		box(out, "BandBulb", "Ball", math.sin(am) * (R - 0.6) * math.cos(PI / 8), 13.1, math.cos(am) * (R - 0.6) * math.cos(PI / 8), 0.9, 0.9, 0.9, WARM, "Neon", { lod = "near" })
	end
	post(out, "BandCrown", 0, 20.6, 0, 2.4, 4.4, "#3f8a86", "Wood", { lod = "both" })
	box(out, "BandDome", "Egg", 0, 23.4, 0, 4.6, 3.6, 4.6, VERDIGRIS, "Metal", { lod = "both" })
	rod(out, "BandSpike", { 0, 24.6, 0 }, { 0, 28, 0 }, 0.34, BRASS, "Metal", { lod = "near" })
	box(out, "BandLamp", "Egg", 0, 14, 0, 3, 1.5, 3, WARM, "Neon", { lod = "both", light = { range = 42, brightness = 1.6, colour = WARM } })
	rod(out, "BandLampRod", { 0, 14.6, 0 }, { 0, 21, 0 }, 0.3, BRASS, "Metal", { lod = "near" })
	-- (Music stands and a drum the band left behind.)
	for i = -2, 2 do
		local an = i * 0.5
		local u, v = math.sin(an) * 7, math.cos(an) * 7
		rod(out, "MusicPole", { u, 2.5, v }, { u, 5.6, v }, 0.18, "#2f3f44", "Metal", { lod = "near" })
		local p = box(out, "MusicStand", "Block", u, 6, v, 1.9, 1.5, 0.12, "#2f3f44", "Metal", { lod = "near" })
		p.ry, p.rx = an, 0.5
		local s = box(out, "SheetMusic", "Block", u - math.sin(an) * 0.1, 6.05, v - math.cos(an) * 0.1, 1.5, 1.2, 0.06, "#f6efd9", "SmoothPlastic", { lod = "fine" })
		s.ry, s.rx = an, 0.5
	end
	box(out, "BandDrum", "Cylinder", 4, 4.4, 1.6, 2, 3.8, 3.8, "#c8452f", "SmoothPlastic", { lod = "near", ry = HALF_PI })
	box(out, "BandDrumSkin", "Cylinder", 4, 4.4, 1.6, 2.1, 3.3, 3.3, "#f6efd9", "SmoothPlastic", { lod = "near", ry = HALF_PI })
	F.reef(out, 0, 0, R + 5, 81, 4, 4, 1)
	return out
end

-- ---- The funfair --------------------------------------------------------------------------------

Places.CABINS = 10
-- The big wheel, its face to -v, its hub's height.
Places.HUB = Fathom.WHEEL.r + 8
function Places.wheelFrame(): Out
	local out: Out = {}
	local h = Places.HUB
	for e = -1, 1, 2 do
		for s = -1, 1, 2 do
			rod(out, "WheelLeg", { s * 19, 0, e * 8 }, { 0, h, e * 4.6 }, 2, "#e9f0e4", "Metal", { lod = "both" })
			box(out, "WheelFoot", "Block", s * 19, 0.8, e * 8, 6, 1.8, 6, "#8b9ea0", "Concrete", { lod = "both", solid = true })
			rod(out, "WheelLegStripe", { s * 15.2, h * 0.2, e * 7.32 }, { s * 11.4, h * 0.4, e * 6.64 }, 2.08, "#e58a6a", "Metal", { lod = "both" })
			rod(out, "WheelLegStripe", { s * 7.6, h * 0.6, e * 5.96 }, { s * 3.8, h * 0.8, e * 5.28 }, 2.08, "#e58a6a", "Metal", { lod = "both" })
		end
		rod(out, "WheelTie", { -13.2, h * 0.3, e * 6.9 }, { 13.2, h * 0.3, e * 6.9 }, 1, "#e9f0e4", "Metal", { lod = "both" })
	end
	box(out, "WheelAxle", "Cylinder", 0, h, 0, 13, 3, 3, BRASS_DARK, "Metal", { lod = "both", ry = HALF_PI })
	-- (The platform and its ticket hut.)
	slab(out, "WheelDeck", -15, 15, -13, -7, 1.4, 1.6, WOOD, "WoodPlanks")
	box(out, "TicketHut", "Block", 22, 4.4, -12, 6, 8.8, 5, "#3f8a86", "WoodPlanks", { lod = "both", solid = true })
	box(out, "TicketHatch", "Block", 22, 5.4, -14.55, 3.6, 2.6, 0.2, WARM, "Neon", { lod = "near" })
	box(out, "TicketSill", "Block", 22, 3.9, -14.9, 4.4, 0.3, 1, BRASS, "Metal", { lod = "near" })
	for i = -2, 2 do
		box(out, "HutRoof", "Block", 22 + i * 1.6, 9.6, -12, 1.6, 0.6, 7.4, if i % 2 == 0 then "#e58a6a" else "#f0e2c4", "Fabric", { lod = "both" })
	end
	board(out, 22, 7.8, -14.7, 5, 1.5, "RIDES", 0)
	F.crust(out, 19, 25, 0, -14.7, 91)
	return out
end
-- What turns (client/FathomLife), about the hub: rims, spokes, the lights round it.
function Places.wheelRim(): Out
	local out: Out = {}
	local r, N = Fathom.WHEEL.r, 20
	for _, v in { -3.4, 3.4 } do
		for k = 0, N - 1 do
			local a0, a1 = k * 2 * PI / N, (k + 1) * 2 * PI / N
			rod(out, "WheelRim", { math.sin(a0) * r, math.cos(a0) * r, v }, { math.sin(a1) * r, math.cos(a1) * r, v }, 1.1, "#e9f0e4", "Metal", { lod = "both" })
			rod(out, "WheelRimIn", { math.sin(a0) * r * 0.78, math.cos(a0) * r * 0.78, v }, { math.sin(a1) * r * 0.78, math.cos(a1) * r * 0.78, v }, 0.6, "#3f8a86", "Metal", { lod = "near" })
			box(out, "WheelBulb", "Ball", math.sin(a0) * r, math.cos(a0) * r, v * 1.24, 1.2, 1.2, 1.2, if k % 4 == 3 then "#4a5a5c" elseif k % 2 == 0 then "#ff7ac0" else WARM, "Neon", { lod = "both" })
			if k % 2 == 0 then
				rod(out, "WheelSpoke", { math.sin(a0) * 2, math.cos(a0) * 2, v * 0.8 }, { math.sin(a0) * r, math.cos(a0) * r, v }, 0.44, "#e9f0e4", "Metal", { lod = "both" })
			end
		end
		box(out, "WheelBoss", "Cylinder", 0, 0, v * 0.9, 1.4, 6.4, 6.4, "#e58a6a", "Metal", { lod = "both", ry = HALF_PI })
		box(out, "WheelStar", "Cylinder", 0, 0, v * 1.15, 0.8, 3.6, 3.6, WARM, "Neon", { lod = "both", ry = HALF_PI })
	end
	for k = 0, Places.CABINS - 1 do
		local a = k * 2 * PI / Places.CABINS
		rod(out, "CabinPin", { math.sin(a) * r, math.cos(a) * r, -3.6 }, { math.sin(a) * r, math.cos(a) * r, 3.6 }, 0.6, BRASS, "Metal", { lod = "near" })
	end
	return out
end
-- One cabin, hung from (0, 0).
function Places.cabin(i: number): Out
	local out: Out = {}
	local c = ({ "#e5654b", "#f0b83f", "#3fa39a", "#7a6ad0", "#e58ab8" })[i % 5 + 1]
	box(out, "Cabin", "Block", 0, -7, 0, 6, 2.8, 5, c, "SmoothPlastic", { lod = "both" })
	box(out, "CabinRound", "Egg", 0, -8.2, 0, 6.2, 2.2, 5.2, shade(c, 0.85), "SmoothPlastic", { lod = "both" })
	for a = -1, 1, 2 do
		for b = -1, 1, 2 do
			rod(out, "CabinPost", { a * 2.8, -5.8, b * 2.3 }, { a * 2.2, -2, b * 1.7 }, 0.26, BRASS, "Metal", { lod = "near" })
		end
		box(out, "CabinSeat", "Block", a * 2, -5.4, 0, 1.4, 0.5, 4, WOOD, "Wood", { lod = "fine" })
	end
	box(out, "CabinRoof", "Egg", 0, -1.7, 0, 6.8, 1.9, 5.8, c, "SmoothPlastic", { lod = "both" })
	box(out, "CabinBand", "Block", 0, -5.7, 0, 6.2, 0.4, 5.2, "#f0e2c4", "SmoothPlastic", { lod = "near" })
	return out
end

-- The carousel: seahorses on brass poles under a striped top. The deck and top turn slowly.
function Places.carousel(): (Out, Out)
	local still: Out, turn: Out = {}, {}
	local R = Fathom.CAROUSEL.r
	post(still, "CarouselStep", 0, 0, 0, 0.8, R * 2 + 5, "#a9bbb6", "Limestone", { lod = "both", solid = true })
	post(still, "CarouselCore", 0, 0.8, 0, 14.6, 7, "#f0e2c4", "Wood", { lod = "both", solid = true })
	for i = 0, 7 do
		local an = i * PI / 4
		local p = box(still, "CoreMirror", "Block", math.sin(an) * 3.4, 7.6, math.cos(an) * 3.4, 2, 8, 0.3, if i % 2 == 0 then "#8fd8e2" else BRASS, if i % 2 == 0 then "SmoothPlastic" else "Metal", { lod = "near" })
		p.ry = an
	end
	post(turn, "CarouselDeck", 0, 0.8, 0, 0.9, R * 2, WOOD, "WoodPlanks", { lod = "both" })
	ring(turn, "CarouselTrim", 0, 0, R, 0.5, 1.8, 1.1, BRASS, "Metal", 28, { solid = false, lod = "near" })
	for i = 0, 15 do
		local a0, a1 = i * PI / 8, (i + 1) * PI / 8
		local am = (a0 + a1) / 2
		local c = if i % 2 == 0 then "#e5654b" else "#f6ead0"
		for k = 0, 1 do
			local r0, r1 = if k == 0 then R + 1 else (R + 1) * 0.52, if k == 0 then (R + 1) * 0.52 else 0.6
			local p = span(turn, "CarouselTop", "Block", { math.sin(am) * r0 * 0.985, 16 + k * 3.2, math.cos(am) * r0 * 0.985 }, { math.sin(am) * r1, 19.2 + k * 3.2, math.cos(am) * r1 }, 2 * r0 * math.tan(PI / 16) + 0.06, 0.4, c, "Fabric", { lod = "both" })
			p.d += 0.3
		end
		local v = box(turn, "CarouselValance", "Block", math.sin(am) * (R + 0.8), 15.2, math.cos(am) * (R + 0.8), 2 * (R + 1) * math.tan(PI / 16), 1.9, 0.34, if i % 2 == 0 then "#f6ead0" else "#e5654b", "Fabric", { lod = "both" })
		v.ry = am
		box(turn, "CarouselBulb", "Ball", math.sin(a0) * (R + 1.05), 14.4, math.cos(a0) * (R + 1.05), 0.8, 0.8, 0.8, WARM, "Neon", { lod = "near" })
	end
	box(turn, "CarouselBall", "Ball", 0, 23.6, 0, 3, 3, 3, BRASS, "Metal", { lod = "both" })
	local COATS = { "#ff9a8a", "#8fd8c8", "#ffd27a", "#c9a0ff", "#8ac4ff", "#ffa0cc", "#b8e07a", "#ffb878" }
	for i = 0, 7 do
		local an = i * PI / 4
		local u, v = math.sin(an) * (R - 4.4), math.cos(an) * (R - 4.4)
		post(turn, "CarouselPole", u, 1.7, v, 14, 0.36, BRASS, "Metal", { lod = "near" })
		local own: Out = {}
		F.seahorse(own, u, 2.4 + (i % 2) * 1.3, v, an + HALF_PI, 1.05, false)
		for _, p in own do
			-- (Painted ones, not brass.)
			if p.c == VERDIGRIS then
				p.c, p.m = COATS[i + 1], "SmoothPlastic"
			elseif p.c == "#5fa694" then
				p.c, p.m = shade(COATS[i + 1], 0.88), "SmoothPlastic"
			end
			table.insert(turn, p)
		end
		local sad = box(turn, "Saddle", "Egg", u, 6.6 + (i % 2) * 1.3, v, 2.2, 0.8, 2, "#8a2f4a", "Fabric", { lod = "near" })
		sad.ry = an + HALF_PI
	end
	box(turn, "CarouselGlow", "Egg", 0, 15, 0, 10, 0.8, 10, WARM, "Neon", { lod = "near", light = { range = 40, brightness = 1.5, colour = WARM } })
	return still, turn
end

-- A fairground stall, its counter to -v.
Places.STALLS = {
	{ name = "HOOK A DUCK", c = "#f0b83f", d = "#fff3d0" },
	{ name = "TOFFEE APPLES", c = "#e5654b", d = "#fff3d0" },
	{ name = "RING TOSS", c = "#3fa39a", d = "#fff3d0" },
}
function Places.stall(i: number): Out
	local out: Out = {}
	local S = Places.STALLS[i]
	slab(out, "StallFloor", -7, 7, -4, 5, 0.4, 0.8, WOOD, "WoodPlanks")
	box(out, "StallBack", "Block", 0, 5.4, 4.7, 14, 10, 0.5, shade(S.c, 0.75), "WoodPlanks", { lod = "both", solid = true })
	box(out, "StallCounter", "Block", 0, 2, -3.4, 14, 3.4, 1, S.c, "WoodPlanks", { lod = "both", solid = true })
	box(out, "StallTop", "Block", 0, 3.8, -3.5, 14.6, 0.3, 1.9, "#f6ead0", "Wood", { lod = "near" })
	for e = -1, 1, 2 do
		post(out, "StallPost", e * 6.8, 0.4, -4, 11.4, 0.5, "#f6ead0", "Wood", { lod = "near", solid = true })
		box(out, "StallSide", "Block", e * 6.9, 5.4, 1.6, 0.4, 10, 6.4, shade(S.c, 0.75), "WoodPlanks", { lod = "near", solid = true })
	end
	for k = 0, 6 do
		local u = -6.6 + k * 2.2
		local c = if k % 2 == 0 then S.c else S.d
		span(out, "StallAwning", "Block", { u, 11.8, 5 }, { u, 11.3, -5.8 }, 2.2, 0.3, c, "Fabric", { lod = "both" })
		box(out, "StallValance", "Block", u, 10.7, -5.8, 2.2, 1.3, 0.2, c, "Fabric", { lod = "near" })
	end
	board(out, 0, 13.2, -5, 12.4, 2.2, S.name, 0, shade(S.c, 0.45))
	board(out, 0, 13.2, -4.2, 12.4, 2.2, S.name, PI, shade(S.c, 0.45))
	-- What it gives away, or sells.
	for k = 0, 2 do
		box(out, "StallShelf", "Block", 0, 4 + k * 2.4, 4, 12.6, 0.24, 1.3, WOOD, "Wood", { lod = "near" })
		for j = -3, 3 do
			local u, y, v = j * 1.75, 4.1 + k * 2.4, 4
			if i == 1 then
				box(out, "Duck", "Egg", u, y + 0.5, v, 1, 0.9, 1.3, "#ffd23f", "SmoothPlastic", { lod = "fine" })
				box(out, "DuckHead", "Ball", u, y + 1.15, v - 0.35, 0.7, 0.7, 0.7, "#ffd23f", "SmoothPlastic", { lod = "fine" })
				box(out, "DuckBill", "Egg", u, y + 1.08, v - 0.75, 0.36, 0.2, 0.4, "#ff8a2f", "SmoothPlastic", { lod = "fine" })
			elseif i == 2 then
				rod(out, "AppleStick", { u, y, v }, { u, y + 1, v }, 0.14, "#f0dcb0", "Wood", { lod = "fine" })
				box(out, "ToffeeApple", "Ball", u, y + 1.4, v, 1.1, 1.1, 1.1, "#c8202a", "SmoothPlastic", { lod = "fine" })
			else
				post(out, "RingPeg", u, y, v, 1.5, 0.3, if j % 2 == 0 then "#e5654b" else "#f0b83f", "Wood", { lod = "fine" })
				post(out, "RingBase", u, y, v, 0.3, 1, "#f6ead0", "Wood", { lod = "fine" })
			end
		end
	end
	box(out, "StallLamp", "Ball", 0, 10.4, 0, 1.2, 1.2, 1.2, WARM, "Neon", { lod = "near", light = { range = 20, brightness = 1.2, colour = WARM } })
	rod(out, "StallCord", { 0, 10.9, 0 }, { 0, 11.7, 0 }, 0.14, "#2f3f44", "Metal", { lod = "near" })
	F.crust(out, -7, 7, 0.4, -4, 120 + i)
	return out
end

-- ---- The Sea Gate -------------------------------------------------------------------------------

-- A round brass door as tall as a house, set in a wall of stone across the road (its face to -v).
Places.GATE_R = 17
Places.GATE_Y = 14
function Places.seaGate(): Out
	local out: Out = {}
	local R, y0 = Places.GATE_R, Places.GATE_Y
	-- The wall round the hole: a stepped ring of stone blocks, buttresses either side.
	for k = 0, 23 do
		local an = (k + 0.5) * PI / 12
		local p = box(out, "GateStone", "Block", math.sin(an) * (R + 3.4), y0 + math.cos(an) * (R + 3.4), 0, 5.7, 6.6, 9 + (k % 2) * 0.6, if k % 2 == 0 then "#8b9ea0" else "#7a9094", "Limestone", { lod = "both", solid = true })
		p.rz = -an
	end
	for e = -1, 1, 2 do
		box(out, "GateWallCap", "Block", e * 47, 52.6, 3.6, 47, 1.4, 12, "#8b9ea0", "Limestone", { lod = "both" })
		box(out, "GateWall", "Block", e * 46, 24, 4, 48, 56, 10, "#5f7a80", "Slate", { lod = "both", solid = true })
		box(out, "GateButtress", "Block", e * 27, 21, -3.4, 7, 50, 8, "#7a9094", "Limestone", { lod = "both", solid = true })
		box(out, "ButtressCap", "Block", e * 27, 46.6, -3.4, 9, 1.6, 10, BRASS, "Metal", { lod = "both" })
		box(out, "GateBeacon", "Egg", e * 27, 49.4, -3.4, 5, 5, 5, GLOW, "Neon", { lod = "both", light = { range = 56, brightness = 1.6, colour = GLOW } })
		for i = 0, 2 do
			box(out, "ButtressBand", "Block", e * 27, 8 + i * 13, -3.4, 7.5, 1, 8.5, BRASS, "Metal", { lod = "near" })
		end
		F.crust(out, e * 27 - 3.5, e * 27 + 3.5, 0, -7.5, 200 + e, 5)
		F.reef(out, e * 40, 0, -6, 210 + e, 7, 5, 1.7)
		-- (The wall's own courses, big stones standing proud of it, and a pipe up its face.)
		for k = 0, 6 do
			box(out, "GateCourse", "Block", e * 50, 3 + k * 7.6, -1.2, 39, 0.5, 0.6, "#46606a", "Slate", { lod = "both" })
			for q = 0, 2 do
				if hash(k * 3 + q, 30 + e) < 0.55 then
					box(out, "GateBlock", "Block", e * (37 + q * 12.4 + (k % 2) * 3), 6.8 + k * 7.6, -1.1, 10.6, 6.6, 0.9, if (k + q) % 2 == 0 then "#6b878d" else "#58747b", "Slate", { lod = "near" })
				end
			end
		end
		rod(out, "GatePipe", { e * 62, 0, -3 }, { e * 62, 52, -3 }, 3, VERDIGRIS, "Metal", { lod = "both" })
		for k = 0, 4 do
			rod(out, "GatePipeCollar", { e * 62, 5 + k * 11, -3 }, { e * 62, 6.2 + k * 11, -3 }, 3.9, BRASS, "Metal", { lod = "near" })
		end
		F.drape(out, e * 32, e * 68, 52, -1.6, 220 + e)
		F.reef(out, e * 58, 0, -9, 230 + e, 9, 6, 1.9)
	end
	box(out, "GateHead", "Block", 0, 42, 4, 48, 20, 10, "#5f7a80", "Slate", { lod = "both", solid = true })
	board(out, 0, 41, -1.4, 34, 6, "MANGO KEY", 0, "#174a54", "#ffe9a8")
	return out
end
-- The door itself (client/Fathom rolls it aside): its middle at (0, 0), four seats for the gears.
Places.GATE_SEATS = 9.6
function Places.gateDoor(): Out
	local out: Out = {}
	local R = Places.GATE_R
	box(out, "GateDoor", "Cylinder", 0, 0, 0, 3, R * 2 + 1, R * 2 + 1, "#3f7a72", "Metal", { lod = "both", ry = HALF_PI, solid = true })
	box(out, "GateDoorFace", "Cylinder", 0, 0, -1.7, 0.6, R * 1.72, R * 1.72, VERDIGRIS, "Metal", { lod = "both", ry = HALF_PI })
	for k = 0, 23 do
		local an = (k + 0.5) * PI / 12
		local p = box(out, "GateRim", "Block", math.sin(an) * (R - 0.8), math.cos(an) * (R - 0.8), -1.7, 4.3, 2.4, 1, if k % 2 == 0 then BRASS else BRASS_DARK, "Metal", { lod = "both" })
		p.rz = -an
		box(out, "GateRivet", "Egg", math.sin(an) * (R - 0.8), math.cos(an) * (R - 0.8), -2.3, 1, 1, 0.5, "#e2bd6b", "Metal", { lod = "near" })
	end
	for i = 0, 3 do
		local an = i * HALF_PI
		rod(out, "GateSpoke", { math.sin(an) * 3.4, math.cos(an) * 3.4, -2.2 }, { math.sin(an) * (R - 2), math.cos(an) * (R - 2), -2.2 }, 1.5, BRASS, "Metal", { lod = "both" })
		local a2 = an + PI / 4
		local u, y = math.sin(a2) * Places.GATE_SEATS, math.cos(a2) * Places.GATE_SEATS
		box(out, "GearSeatRim", "Cylinder", u, y, -2, 0.7, 7, 7, BRASS, "Metal", { lod = "both", ry = HALF_PI })
		box(out, "GearSeat", "Cylinder", u, y, -2.2, 0.7, 6, 6, "#163a40", "Metal", { lod = "both", ry = HALF_PI })
		box(out, "GearPin", "Cylinder", u, y, -2.7, 1, 1.3, 1.3, BRASS_DARK, "Metal", { lod = "near", ry = HALF_PI })
	end
	box(out, "GateHub", "Cylinder", 0, 0, -2.4, 2, 7.4, 7.4, BRASS_DARK, "Metal", { lod = "both", ry = HALF_PI })
	box(out, "GateHubFace", "Cylinder", 0, 0, -3, 1.2, 5.4, 5.4, BRASS, "Metal", { lod = "both", ry = HALF_PI })
	-- (A porthole in the hub, light behind it.)
	box(out, "GateEye", "Cylinder", 0, 0, -3.4, 0.8, 3, 3, GLOW, "Neon", { lod = "both", ry = HALF_PI })
	return out
end
-- One of the brass gears, its middle at (0, 0), its face to -v.
function Places.gear(k: number?): Out
	local out: Out = {}
	local s = k or 1
	box(out, "BrassGear", "Cylinder", 0, 0, 0, 0.9 * s, 4.4 * s, 4.4 * s, "#e0a94a", "Metal", { lod = "both", ry = HALF_PI })
	box(out, "BrassGearRing", "Cylinder", 0, 0, 0, 1.1 * s, 3.3 * s, 3.3 * s, "#c08a34", "Metal", { lod = "near", ry = HALF_PI })
	box(out, "BrassGearBoss", "Cylinder", 0, 0, 0, 1.4 * s, 1.6 * s, 1.6 * s, "#f3cd7c", "Metal", { lod = "near", ry = HALF_PI })
	for i = 0, 9 do
		local an = i * PI / 5
		local p = box(out, "BrassTooth", "Block", math.sin(an) * 2.45 * s, math.cos(an) * 2.45 * s, 0, 0.85 * s, 0.9 * s, 0.86 * s, "#e0a94a", "Metal", { lod = "both" })
		p.rz = -an
	end
	return out
end

return Places
