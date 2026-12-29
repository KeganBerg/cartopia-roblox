--!strict
-- The old town's own places (shared/PastTown): the square's garden and motor-show stage, the Quill
-- Motor Works, the Starlight Diner, the Bijou, the Telephone Exchange, the Herald, the radio
-- station, the Steele mansion, the cannery, the filling station and the drive-in, seen from
-- outside. Each is drawn in a frame of its own: u across its front, v in from it (the street at
-- -v), y up from the ground it stands on. Plain arithmetic, so the tests can use it.

local function shared(name: string): any
	local env = (getfenv(1) :: any)
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end

local Props = shared("IslandKit")
local Cannery = shared("PastCannery")
local Clues = shared("PastClues")
local Manor = shared("PastManor")
local Kit = shared("PastKit")
local Marks = shared("PastMarks")

local Places = {}

type Piece = { [string]: any }
type Out = { Piece }

local HALF_PI = math.pi / 2
local box, post, rod, shade = Props.box, Props.post, Props.rod, Props.shade
local CHROME, IRON, STONE = Kit.CHROME, Kit.IRON, Kit.STONE
local GLASS, PANE = "#a9d7e6", "#5f8fa8"
local WALK = 0.7

type Extra = { [string]: any }

-- A maker of blocks in out: put(name, u, y, v, w, h, d, colour, material, extra).
local function maker(out: Out): (string, number, number, number, number, number, number, string, string?, Extra?) -> Piece
	return function(n, u, y, v, w, h, d, c, m, e)
		return box(out, n, "Block", u, y, v, w, h, d, c, m, e)
	end
end
-- (Fresh tables: a piece keeps none of these, but a caller may add to one.)
local function NEAR(e: Extra?): Extra
	local x: Extra = e or {}
	x.lod = "near"
	return x
end
local function FINE(e: Extra?): Extra
	local x: Extra = e or {}
	x.lod = "fine"
	return x
end
local function BOTH(e: Extra?): Extra
	local x: Extra = e or {}
	x.lod = "both"
	return x
end
local function SOLID(e: Extra?): Extra
	local x: Extra = e or {}
	x.lod, x.solid = "both", true
	return x
end

-- Ground that swells up to a level place Y high: r0 out from (0, v) it's flat, and by r1 it has
-- sloped away to nothing.
local function rise(out: Out, v: number, Y: number, r0: number, r1: number, c: string)
	post(out, "Rise", 0, Y - 4, v, 4, 2 * r0 + 1, c, "Grass", SOLID())
	local n = 24
	local lean = math.atan((Y + 0.15) / (r1 - r0))
	for k = 0, n - 1 do
		local an = k / n * math.pi * 2
		local mid = (r0 + r1) / 2
		local p = box(out, "RiseSide", "Block", math.sin(an) * mid, (Y - 0.15) / 2 - 1, v + math.cos(an) * mid, 2 * r1 * math.tan(math.pi / n), 2, (r1 - r0) / math.cos(lean), c, "Grass", SOLID())
		p.ry, p.rx = an, lean
	end
end

-- Lettering with nothing but its face: a board's words, lit.
local function words(e: Extra): Extra
	e.noFrame, e.dressed = true, true
	e.ts = e.ts or "none"
	e.font = e.font or "LuckiestGuy"
	e.lod = e.lod or "both"
	return e
end

-- A flat star of five points on a face looking down -v, r to its tips: ten slim wedges' worth of
-- neon tube round its outline.
local function star(out: Out, u: number, y: number, v: number, r: number, c: string, t: number, lod: string)
	local pts = {}
	for i = 0, 9 do
		local a = i / 10 * math.pi * 2
		local q = if i % 2 == 0 then r else r * 0.42
		table.insert(pts, { u + math.sin(a) * q, y + math.cos(a) * q, v })
	end
	for i = 1, 10 do
		rod(out, "NeonStar", pts[i], pts[i % 10 + 1], t, c, "Neon", { lod = lod, lamp = c })
	end
end

-- ---- The square's garden ------------------------------------------------------------------------

-- The round garden in the middle of the square, R to its kerb: lawns between four paths, flower
-- beds, benches, and the motor show's stage in the middle with its banner arch.
function Places.garden(out: Out, R: number)
	local put = maker(out)
	post(out, "GardenKerb", 0, -0.6, 0, 1.3 + 0.04, 2 * R, "#a79e8d", "Concrete", SOLID())
	post(out, "GardenWalk", 0, -0.6, 0, 1.36, 2 * R - 1.8, "#c3b9a6", "Concrete", SOLID())
	-- One round lawn, with the paths and the paving round the stage laid over it.
	post(out, "Lawn", 0, -0.6, 0, 1.5, 2 * R - 7, "#5b8f42", "Grass", SOLID())
	post(out, "StagePaving", 0, -0.6, 0, 1.58, 36, "#c3b9a6", "Concrete", SOLID())
	post(out, "PavingRim", 0, -0.6, 0, 1.56, 37.2, "#a79e8d", "Concrete", NEAR())
	put("GardenPath", 0, 0.1, 0, 9, 1.72, 2 * R - 5, "#c3b9a6", "Concrete", SOLID())
	put("GardenPath", 0, 0.1, 0, 2 * R - 5, 1.7, 9, "#c3b9a6", "Concrete", SOLID())
	for _, sa in { -1, 1 } do
		for _, sb in { -1, 1 } do
			-- A flower bed on the lawn, a bench by the path, a lamp at the path's end.
			local q = 21 / math.sqrt(2)
			post(out, "BedRim", sa * q, 0.9, sb * q, 0.5, 7, "#a79e8d", "Concrete", NEAR())
			post(out, "BedSoil", sa * q, 0.95, sb * q, 0.52, 6.3, "#5a4633", "Ground", NEAR())
			for f = 0, 15 do
				local an = f / 16 * math.pi * 2
				local r = if f % 2 == 0 then 2.5 else 1.4
				box(out, "Bloom", "Ball", sa * q + math.sin(an) * r, 1.9, sb * q + math.cos(an) * r, 0.9, 0.9, 0.9, ({ "#e5484d", "#f7f1e1", "#f2b632", "#e5484d" })[(f + (if sa > 0 then 1 else 0)) % 4 + 1], "SmoothPlastic", NEAR())
				box(out, "Leaf", "Ball", sa * q + math.sin(an) * r, 1.5, sb * q + math.cos(an) * r, 1, 0.7, 1, "#4a7a3a", "Grass", FINE())
			end
			Props.bench(out, sa * 7, WALK, sb * 24, if sa > 0 then -HALF_PI else HALF_PI)
			Kit.lamp(out, sa * 23.5, WALK, sb * 6.2, 0)
		end
	end
	-- The stage: a round turntable the winning car will stand on, draped and ringed with bulbs.
	post(out, "StageStep", 0, WALK, 0, 0.7, 28, "#d8cdb6", "Limestone", SOLID())
	post(out, "StageDrape", 0, WALK, 0, 2, 25, "#9c2b3a", "Fabric", SOLID())
	post(out, "StageRim", 0, WALK + 1.9, 0, 0.35, 25.6, "#d9b45a", "Metal", BOTH())
	post(out, "StageTop", 0, WALK + 2, 0, 0.32, 24.4, "#2b2f3f", "SmoothPlastic", SOLID())
	post(out, "TurntableEdge", 0, WALK + 2.1, 0, 0.3, 20, "#d9b45a", "Metal", NEAR())
	post(out, "Turntable", 0, WALK + 2.12, 0, 0.32, 19.4, "#e9e2d0", "SmoothPlastic", SOLID())
	for k = 0, 35 do
		local an = k / 36 * math.pi * 2
		box(out, "StageBulb", "Ball", math.sin(an) * 12.9, WALK + 1.55, math.cos(an) * 12.9, 0.55, 0.55, 0.55, "#ffe2a0", "Neon", NEAR({ lamp = "#ffe2a0" }))
		-- (The drape hangs in swags between the bulbs.)
		local s = put("Swag", math.sin(an + 0.087) * 12.6, WALK + 1.05, math.cos(an + 0.087) * 12.6, 1.5, 0.5, 0.3, "#c2414f", "Fabric", FINE())
		s.ry = an + 0.087
	end
	-- Rope stands round it, the way in on the south side.
	for k = 0, 15 do
		local an = (k + 0.5) / 16 * math.pi * 2
		if math.abs(math.cos(an) - 1) > 0.09 then
			post(out, "RopePost", math.sin(an) * 15.6, WALK, math.cos(an) * 15.6, 2.9, 0.3, "#d9b45a", "Metal", NEAR())
			box(out, "RopeKnob", "Ball", math.sin(an) * 15.6, WALK + 3, math.cos(an) * 15.6, 0.55, 0.55, 0.55, "#d9b45a", "Metal", FINE())
			local a2 = (k + 1.5) / 16 * math.pi * 2
			if k ~= 15 and math.abs(math.cos(a2) - 1) > 0.09 then
				local x0, z0, x1, z1 = math.sin(an) * 15.6, math.cos(an) * 15.6, math.sin(a2) * 15.6, math.cos(a2) * 15.6
				local mx, mz = (x0 + x1) / 2, (z0 + z1) / 2
				rod(out, "Rope", { x0, WALK + 2.6, z0 }, { mx, WALK + 2, mz }, 0.22, "#9c2b3a", "Fabric", NEAR())
				rod(out, "Rope", { mx, WALK + 2, mz }, { x1, WALK + 2.6, z1 }, 0.22, "#9c2b3a", "Fabric", NEAR())
			end
		end
	end
	-- The show's banner on two lattice towers over the stage, read from both ends of Main Street.
	for _, s in { -1, 1 } do
		for _, e in { { -0.9, -0.9 }, { -0.9, 0.9 }, { 0.9, -0.9 }, { 0.9, 0.9 } } do
			put("ArchLeg", e[1], WALK + 13, s * 17.6 + e[2], 0.35, 26, 0.35, "#e9e2d0", "Metal", BOTH())
		end
		for k = 0, 7 do
			local y = WALK + 1.6 + k * 3.2
			for _, e in { -0.9, 0.9 } do
				rod(out, "ArchBrace", { e, y, s * 17.6 - 0.9 }, { e, y + 3.2, s * 17.6 + 0.9 }, 0.18, "#e9e2d0", "Metal", NEAR())
				rod(out, "ArchBrace", { -0.9, y, s * 17.6 + e }, { 0.9, y + 3.2, s * 17.6 + e }, 0.18, "#e9e2d0", "Metal", FINE())
			end
		end
		put("ArchFoot", 0, WALK + 0.5, s * 17.6, 3, 1, 3, "#a79e8d", "Concrete", SOLID())
		box(out, "ArchBall", "Ball", 0, WALK + 27.2, s * 17.6, 2, 2, 2, "#d9b45a", "Metal", BOTH())
	end
	local b = put("ShowBanner", 0, WALK + 22, 0, 33.2, 6.4, 0.7, "#24506b", "SmoothPlastic", words({ text = "1955 VELORA\nMOTOR SHOW", tc = "#fff1c9", glow = true, both = true, pad = 0.09 }))
	b.ry = HALF_PI
	for _, e in { -1, 1 } do
		put("BannerEdge", 0, WALK + 22 + e * 3.35, 0, 1, 0.35, 33.4, "#d9b45a", "Metal", BOTH())
		for _, sx in { -0.62, 0.62 } do
			Kit.bulbs(out, { sx, WALK + 22 + e * 3.35, -16.2 }, { sx, WALK + 22 + e * 3.35, 16.2 }, 1.8, "#ffe2a0", 0.5)
		end
	end
	-- Strings of bulbs from the towers down to the garden's lamps.
	for _, s in { -1, 1 } do
		for _, sa in { -1, 1 } do
			Props.lights(out, { 0, WALK + 25, s * 17.6 }, { sa * 23.5, WALK + 13.6, s * 6.2 }, 3, s + sa + 5)
		end
	end
end

-- One of the square's four corners, between its sidewalk and the first buildings: a clipped hedge,
-- trees, a bench under them, and a round poster column for the show. (su, sv: which corner; its
-- middle is the frame's.)
local function corner(out: Out, su: number, sv: number)
	local put = maker(out)
	put("CornerLawn", 0, -0.1, 0, 28, 1.3, 28, "#5b8f42", "Grass", SOLID())
	-- (The hedge along the two sides away from the square.)
	put("Hedge", su * 12.6, 1.8, 0, 2, 2.8, 24, "#46703a", "Grass", SOLID())
	put("Hedge", 0, 1.8, sv * 12.6, 24, 2.8, 2, "#46703a", "Grass", SOLID())
	for _, q in { { su * 12.6, sv * 12.6 }, { su * 12.6, -sv * 12.6 }, { -su * 12.6, sv * 12.6 } } do
		box(out, "HedgeBall", "Ball", q[1], 2.6, q[2], 4, 4, 4, "#46703a", "Grass", BOTH())
	end
	box(out, "Tree", "Model", su * 6, 0.5, sv * 6, 1, 1, 1, "#4c7a3a", nil, { tree = "oak", sc = 1.35, ry = su + sv * 2, lod = "both", solid = true, season = "summer" })
	Props.bench(out, su * 1.6, 0.55, sv * 1.6, math.atan2(-su, -sv))
	-- The poster column.
	local u, v = -su * 7, sv * 6.4
	post(out, "ColumnFoot", u, 0.5, v, 1, 4.2, IRON, "Metal", NEAR())
	post(out, "PosterColumn", u, 0.5, v, 10, 3.4, "#e9dcbf", "SmoothPlastic", SOLID())
	post(out, "ColumnRim", u, 10.3, v, 0.6, 4.4, IRON, "Metal", BOTH())
	box(out, "ColumnDome", "Ball", u, 10.9, v, 4, 3.4, 4, "#2f5a50", "Metal", BOTH())
	box(out, "ColumnKnob", "Ball", u, 12.9, v, 0.9, 0.9, 0.9, "#d9b45a", "Metal", NEAR())
	for i, q in { { "MOTOR\nSHOW\nTONIGHT", "#c8372d", "#fff1c9" }, { "SEE THE\nTOMORROW", "#24506b", "#ffe07a" }, { "DANCE\nSATURDAY", "#d59a2f", "#3a2414" }, { "FIZZ\nPOP", "#2f7a6d", "#fff1c9" } } do
		local an = (i - 1) * HALF_PI + math.pi / 4
		local p = put("Poster", u + math.sin(an) * 1.66, 6, v + math.cos(an) * 1.66, 2.5, 5, 0.12, q[2], "SmoothPlastic", words({ text = q[1], tc = q[3], lod = "near", pad = 0.1 }))
		p.ry = an + math.pi
	end
	for f = 0, 8 do
		box(out, "Bloom", "Ball", su * 10.6, 1 + (f % 2) * 0.25, -10 * sv + f * 2.4 * sv, 0.9, 0.9, 0.9, ({ "#e5484d", "#f7f1e1", "#f2b632" })[f % 3 + 1], "SmoothPlastic", NEAR())
		box(out, "Leaf", "Ball", su * 10.6, 0.7, -10 * sv + f * 2.4 * sv, 1.5, 0.8, 1.5, "#4a7a3a", "Grass", FINE())
	end
end

-- ---- Quill Motor Works --------------------------------------------------------------------------

Places.QUILL = { a = 119, b = -31, yaw = math.pi, w = 70 }
local function quill(out: Out)
	local put = maker(out)
	local W, D, H = 70, 36, 20
	local BR, TR, GR = "#9a4a38", "#e8dcc4", "#2f5a50"
	for _, s in { -1, 1 } do
		put("WorksSide", s * (W / 2 - 0.5), H / 2, D / 2, 1, H, D, BR, "Brick", SOLID())
	end
	put("WorksBack", 0, H / 2, D - 0.5, W - 2, H, 1, BR, "Brick", SOLID())
	put("WorksFloor", 0, 0.05, D / 2, W - 2, 0.12, D - 1, "#8c8a84", "Concrete", SOLID())
	-- The front: brick piers, two tall workshop doors, and the office with its show window.
	local bays = { { -34.2, 1.6 }, { -13.4, 1.8 }, { 7.4, 1.8 }, { 34.2, 1.6 } }
	for _, p in bays do
		put("WorksPier", p[1], H / 2, -0.12, p[2] + 0.4, H, 1.6, BR, "Brick", SOLID())
		put("PierFoot", p[1], 0.8, -0.25, p[2] + 0.9, 1.6, 1.9, TR, "Limestone", NEAR())
		put("PierCap", p[1], H - 4, -0.3, p[2] + 0.9, 0.8, 1.9, TR, "Limestone", NEAR())
	end
	put("WorksLintel", 0, H - 1.8, 0, W, 3.6, 1.4, BR, "Brick", SOLID())
	for i = 0, 1 do
		local c = -23.8 + i * 20.8
		-- (A sectioned wooden door, a row of panes across it, shut.)
		-- (The first stands open: shared/PastClues has it rolled up, and what's inside.)
		for r = if i == 0 then 6 else 0, 5 do
			local y = 1.35 + r * 2.6
			put("WorkDoor", c, y, 0.1, 18.6, 2.52, 0.5, GR, "Wood", SOLID())
			for k = 0, 4 do
				local u = c - 7.4 + k * 3.7
				if r == 3 then
					put("DoorPane", u, y, -0.18, 3, 1.8, 0.12, "#ffdf9e", "Glass", NEAR({ lamp = "#ffcf7a", t = 0.1 }))
				else
					put("DoorPanel", u, y, -0.2, 3, 1.7, 0.12, shade(GR, 1.18), "Wood", if r % 2 == 0 then NEAR() else FINE())
				end
			end
		end
		if i == 1 then
			put("DoorHandle", c, 3.4, -0.35, 1.2, 0.3, 0.35, "#d9b45a", "Metal", NEAR())
		end
		put("DoorHead", c, 16.2, -0.4, 19.4, 0.7, 1.2, TR, "Limestone", NEAR())
		put("Apron", c, 0.05, -3, 18, 0.1, 5, "#a49b8a", "Concrete", NEAR())
		put("BayNumber", c, 18.2, -0.78, 2.4, 2.2, 0.15, "#24302c", "Metal", words({ text = tostring(i + 1), tc = "#fff1c9", lod = "near" }))
		-- A gooseneck lamp each side of the number.
		for _, e in { -5, 5 } do
			rod(out, "GooseNeck", { c + e, 18.4, -0.7 }, { c + e, 19, -2.4 }, 0.2, IRON, "Metal", NEAR())
			rod(out, "GooseNeck", { c + e, 19, -2.4 }, { c + e, 18.2, -3 }, 0.2, IRON, "Metal", FINE())
			post(out, "GooseShade", c + e, 17.5, -3, 0.8, 1.9, IRON, "Metal", NEAR())
			box(out, "GooseBulb", "Ball", c + e, 17.4, -3, 0.9, 0.9, 0.9, "#fff1cf", "Neon", NEAR({ lamp = "#ffdf9e" }))
		end
	end
	-- The office: a wide window with the shop's plans behind it, and its door.
	put("OfficeRiser", 17.2, 1.5, 0, 17.4, 3, 1, TR, "Limestone", SOLID())
	put("OfficeGlass", 17.2, 8.6, 0, 17.4, 11.2, 0.3, GLASS, "Glass", SOLID({ t = 0.55 }))
	for k = 0, 4 do
		put("OfficeMullion", 8.5 + k * 4.35, 8.6, -0.12, 0.35, 11.2, 0.5, GR, "Wood", NEAR())
	end
	put("OfficeRail", 17.2, 11.4, -0.13, 17.4, 0.35, 0.5, GR, "Wood", NEAR())
	put("OfficeHead", 17.2, 15.2, -0.2, 25.4, 2.4, 1, GR, "Wood", BOTH())
	put("OfficeWords", 17.2, 15.2, -0.78, 17, 1.8, 0.12, GR, "Wood", words({ text = "D. QUILL, INVENTOR", tc = "#fff1c9", lod = "near", glow = true }))
	put("OfficeDoorPost", 26.4, 7, -0.1, 0.7, 14, 0.9, GR, "Wood", BOTH())
	put("OfficeDoor", 29.8, 6.2, 0.1, 6, 12.2, 0.4, shade(GR, 0.8), "Wood", SOLID())
	put("OfficeDoorGlass", 29.8, 8.2, -0.14, 4.2, 6, 0.14, "#ffdf9e", "Glass", NEAR({ lamp = "#ffcf7a", t = 0.15 }))
	put("OfficeDoorPanel", 29.8, 2.8, -0.14, 4.2, 2.8, 0.14, GR, "Wood", NEAR())
	box(out, "OfficeKnob", "Ball", 27.7, 5.6, -0.5, 0.5, 0.5, 0.5, "#d9b45a", "Metal", NEAR())
	put("OfficeStep", 29.8, 0.2, -1.4, 7, 0.4, 2, TR, "Limestone", SOLID())
	-- Behind the glass: a bench, a blueprint on an easel, a wheel, a desk lamp.
	put("OfficeWall", 17.2, 8, 9, 18.8, 16, 0.5, "#e9dcbf", "SmoothPlastic", SOLID())
	for _, e in { 7.8, 26.6 } do
		put("OfficeWall", e, 8, 4.6, 0.5, 16, 9, "#e9dcbf", "SmoothPlastic", BOTH())
	end
	put("OfficeCeiling", 17.2, 15.6, 4.6, 18.8, 0.4, 9, "#f4ecd8", "SmoothPlastic", NEAR())
	put("DeskTop", 13.4, 4.2, 5, 7.5, 0.4, 3.2, "#8a5a34", "Wood", NEAR())
	for _, e in { -3.2, 3.2 } do
		put("DeskLeg", 13.4 + e, 2, 5, 0.9, 4.1, 2.8, "#7a4d2c", "Wood", NEAR())
	end
	put("Blueprint", 13.4, 9.6, 8.6, 8, 5, 0.12, "#2f5f9a", "SmoothPlastic", NEAR())
	for _, q in { { 0, -0.8, 5.4, 0.12 }, { -0.4, 0.4, 3, 0.12 }, { -1.9, -0.2, 0.12, 1.2 }, { 1.1, -0.2, 0.12, 1.2 }, { 2.7, -0.4, 0.12, 0.9 } } do
		put("BlueLine", 13.4 + q[1], 9.6 + q[2], 8.5, q[3], q[4], 0.06, "#e6f2ff", "SmoothPlastic", FINE())
	end
	for _, e in { -1.7, 1.7 } do
		local w = box(out, "BlueWheel", "Cylinder", 13.4 + e, 8.6, 8.5, 0.07, 1.2, 1.2, "#e6f2ff", "SmoothPlastic", FINE())
		w.ry = HALF_PI
	end
	post(out, "DeskLampFoot", 16, 4.4, 5, 0.2, 0.9, "#2f5a50", "Metal", FINE())
	post(out, "DeskLampStem", 16, 4.6, 5, 1.6, 0.15, "#d9b45a", "Metal", FINE())
	put("DeskLampShade", 16, 6.3, 5, 1.8, 0.5, 0.8, "#2f8f6a", "Glass", NEAR({ lamp = "#9fe0b8" }))
	local tyre = box(out, "ShowTyre", "Cylinder", 22, 3.6, 4, 1.4, 5.4, 5.4, "#1f1d1c", "Rubber", NEAR())
	tyre.ry = HALF_PI
	for _, s in { -1, 1 } do -- (chocked on a little plinth)
		put("TyreChock", 22 + s * 1.7, 0.9, 4, 1, 1.4, 1.8, "#8a6a48", "Wood", NEAR())
	end
	put("TyrePlinth", 22, 0.5, 4, 6.4, 0.8, 3, TR, "Limestone", NEAR({ solid = true }))
	for i, q in { { 4.3, "#f3efe4" }, { 3.4, "#1f1d1c" }, { 3, CHROME }, { 1, "#9c2b3a" } } :: { { any } } do
		local d = q[1]
		local w = box(out, "ShowWheel", "Cylinder", 22, 3.6, 4, 1.4 + i * 0.06, d, d, q[2], if i >= 3 then "Metal" else "SmoothPlastic", NEAR())
		w.ry = HALF_PI
	end
	box(out, "OfficeLight", "Ball", 17.2, 13.6, 4.4, 1.4, 1.4, 1.4, "#fff1cf", "Neon", NEAR({ lamp = "#ffdf9e", light = { range = 18, brightness = 0.7, colour = "#ffdca0" } }))
	-- The saw-tooth roof with its north lights.
	for k = 0, 3 do
		local v = 1 + k * 9
		local r = put("SawRoof", 0, H + 2.1, v + 4.5, W, 0.5, 9.9, "#5d5a58", "Slate", SOLID())
		r.rx = 0.43
		put("SawGlass", 0, H + 2.1, v + 0.1, W - 2, 3.4, 0.3, "#ffdf9e", "Glass", BOTH({ lamp = "#ffcf7a", t = 0.1 }))
		for j = 0, 10 do
			put("SawBar", -W / 2 + 1 + j * (W - 2) / 10, H + 2.1, v - 0.1, 0.35, 3.6, 0.3, IRON, "Metal", NEAR())
		end
		for _, s in { -1, 1 } do
			local g = box(out, "SawGable", "Wedge", s * (W / 2 - 0.5), H + 2.05, v + 4.5, 1, 4.1, 9, BR, "Brick", BOTH())
			g.ry = math.pi
		end
	end
	-- The parapet and its great sign: a gear with a wing, and the name in neon.
	put("WorksCoping", 0, H + 0.25, -0.2, W + 1, 0.7, 2.2, TR, "Limestone", BOTH())
	put("SignWall", -4, H + 4.2, -0.2, 46, 7.4, 1, BR, "Brick", BOTH())
	put("SignCoping", -4, H + 8.1, -0.2, 47, 0.6, 1.8, TR, "Limestone", BOTH())
	put("WorksSign", -1, H + 4.2, -0.86, 38, 5, 0.3, "#24302c", "Metal", words({ text = "QUILL MOTOR WORKS", tc = "#ffe2a0", glow = true, pad = 0.1 }))
	Kit.neonFrame(out, -1, H + 4.2, -1.1, 39, 5.7, "#ffb84d")
	local gu, gy = -23.4, H + 4.4
	local g1 = box(out, "GearDisc", "Cylinder", gu, gy, -1, 0.6, 5.6, 5.6, "#d9b45a", "Metal", BOTH())
	g1.ry = HALF_PI
	local g2 = box(out, "GearHub", "Cylinder", gu, gy, -1.1, 0.7, 2.6, 2.6, "#24302c", "Metal", BOTH())
	g2.ry = HALF_PI
	for k = 0, 9 do
		local an = k / 10 * math.pi * 2
		local t = put("GearTooth", gu + math.sin(an) * 3.1, gy + math.cos(an) * 3.1, -1, 1.1, 1.1, 0.6, "#d9b45a", "Metal", BOTH())
		t.rz = -an
	end
	-- Out front: a hand-cranked pump, oil drums, tyres in a stack.
	for k = 0, 2 do
		post(out, "TyreStack", 7.4, k * 1, -2.6, 0.95, 3.2, "#1f1d1c", "Rubber", NEAR())
		post(out, "TyreWall", 7.4, k * 1 + 0.03, -2.6, 0.97, 2.3, "#f3efe4", "Rubber", FINE())
		post(out, "TyreWell", 7.4, k * 1 + 0.02, -2.6, 0.99, 1.8, "#2a2827", "Rubber", FINE())
	end
	for k = 0, 1 do
		Props.barrel(out, -34 + k * 2.6, 0, -2.6, ({ "#2f5a50", "#9c2b3a" })[k + 1])
	end
	Clues.works(out)
end

-- ---- The Starlight Diner ------------------------------------------------------------------------

Places.DINER = { a = 122, b = 31, yaw = 0, w = 62, room = 45 }
-- (Its tubes are the colour the player picked: shared/PastMarks. Today's is built from it too:
-- shared/OldTown.)
local function diner(out: Out)
	local put = maker(out)
	local W, D, H = Places.DINER.room, 30, 16.4
	local CH, RED, TEAL = "#d5dde2", "#c4303a", Marks.neon()
	local R = 7 -- its rounded ends
	-- The shell: a long chrome car with rounded ends, three red bands round it.
	put("DinerBack", 0, H / 2, D + 0.5, W + 2 * R, H, 1, CH, "Metal", SOLID())
	for _, s in { -1, 1 } do
		put("DinerParty", s * (W / 2 + 0.4), H / 2, D / 2, 0.8, H, D, CH, "Metal", SOLID())
		put("DinerEnd", s * (W / 2 + R - 0.4), H / 2, (R + D) / 2, 0.8, H, D - R, CH, "Metal", SOLID())
		local N = 7
		for k = 0, N - 1 do
			local an = (k + 0.5) / N * HALF_PI
			local len = 2 * R * math.tan(HALF_PI / N / 2) + 0.05
			local function bend(n: string, y: number, h: number, off: number, d: number, c: string, m: string, e: Extra)
				local p = put(n, s * (W / 2 + math.sin(an) * (R - 0.4 + off)), y, R - math.cos(an) * (R - 0.4 + off), len + off * 0.25, h, d, c, m, e)
				p.ry = -s * an
			end
			bend("DinerBend", H / 2, H, 0, 0.8, CH, "Metal", SOLID())
			for r = 0, 2 do
				bend("DinerBand", 1.4 + r * 1, 0.42, 0.45, 0.2, RED, "Metal", BOTH())
			end
			-- (Glass bricks round the ends, lit from inside.)
			if k > 0 and k < N - 1 then
				bend("GlassBrick", 7.4, 6.6, 0.42, 0.2, "#dff5ff", "Glass", BOTH({ lamp = "#ffe3b0", t = 0.1 }))
				for r = 0, 3 do
					bend("BrickJoint", 5 + r * 1.65, 0.14, 0.56, 0.1, CH, "Metal", FINE())
				end
			end
			bend("DinerEave", H - 0.6, 1.2, 0.9, 1, RED, "Metal", BOTH())
			bend("EaveNeon", H - 1.5, 0.24, 1.2, 0.24, TEAL, "Neon", BOTH({ lamp = TEAL }))
		end
	end
	put("DinerRoof", 0, H + 0.3, D / 2 + 0.4, W + 2 * R - 1, 0.8, D + 0.4, "#b9c4ca", "Metal", SOLID())
	put("DinerRoofUp", 0, H + 1.4, D / 2 + 1, W - 4, 1.6, D - 10, "#c9d2d7", "Metal", BOTH())
	put("DinerRoofBand", 0, H + 1.4, D / 2 + 1, W - 3.7, 0.4, D - 9.7, RED, "Metal", NEAR())
	-- The front: a riser with its bands, a long row of round-cornered windows, the door in the middle.
	local half = W / 2
	for _, s in { -1, 1 } do
		local g0, g1 = 3.6, half
		local gc, gw = s * (g0 + g1) / 2, g1 - g0
		put("DinerRiser", gc, 2, -0.1, gw, 4, 0.8, CH, "Metal", SOLID())
		for r = 0, 2 do
			put("DinerBand", gc, 1.4 + r * 1, -0.55, gw, 0.42, 0.2, RED, "Metal", BOTH())
		end
		put("DinerGlass", gc, 7.6, 0, gw, 7.2, 0.3, GLASS, "Glass", SOLID({ t = 0.62 }))
		put("DinerHead", gc, 13.4, -0.1, gw, 4.4, 0.8, CH, "Metal", SOLID())
		local n = 4
		for k = 0, n do
			local u = s * (g0 + k * gw / n)
			put("WindowPost", u, 7.6, -0.2, 0.9, 7.4, 0.8, CH, "Metal", BOTH())
			if k < n then
				local c = s * (g0 + (k + 0.5) * gw / n)
				put("WindowSill", c, 4.15, -0.5, gw / n, 0.35, 0.9, "#eef3f5", "Metal", NEAR())
				-- A pleated blind half way down each pane, and corners rounded off.
				put("Blind", c, 10.4, 0.35, gw / n - 0.9, 1.6, 0.1, RED, "Fabric", NEAR())
				for _, e in { -1, 1 } do
					for _, h in { 4.5, 10.9 } do
						local p = put("PaneCorner", c + e * (gw / n / 2 - 0.55), h, -0.2, 0.9, 0.9, 0.5, CH, "Metal", FINE())
						p.rz = math.pi / 4
					end
				end
			end
		end
		for r = 0, 3 do
			put("DinerFlute", gc, 11.8 + r * 0.7, -0.52, gw, 0.16, 0.1, "#9aa7ae", "Metal", FINE())
		end
		-- The way in: a little vestibule of glass and chrome.
		put("DoorPost", s * 3.3, 6.2, -0.23, 0.8, 12.4, 1, RED, "Metal", BOTH())
		put("DoorLeaf", s * 3.0, 5, 2.4, 0.22, 9.6, 3.2, CH, "Metal", NEAR({ t = 0 }))
		put("DoorPorthole", s * 2.86, 6.8, 2.4, 0.1, 2.4, 2, "#ffe3b0", "Glass", NEAR({ lamp = "#ffe3b0", t = 0.2 }))
		post(out, "PlanterPot", s * 5, 0, -2, 1.7, 2.2, CH, "Metal", NEAR())
		box(out, "PlanterBush", "Ball", s * 5, 2.7, -2, 2.4, 2.4, 2.4, "#4f8a3f", "Grass", NEAR())
	end
	put("DoorHead", 0, 13, -0.24, 7.4, 5, 1, RED, "Metal", SOLID())
	put("OpenSign", 0, 11.55, -5.4, 5.6, 1.9, 0.3, "#1b2a4a", "SmoothPlastic", words({ text = "OPEN LATE", tc = "#ffe07a", glow = true, lod = "near" }))
	put("EntryCanopy", 0, 10.4, -3, 9, 0.5, 5.4, CH, "Metal", BOTH())
	put("CanopyNeon", 0, 10.4, -5.8, 9.2, 0.26, 0.26, TEAL, "Neon", BOTH({ lamp = TEAL }))
	for k = 0, 2 do
		put("EntryStep", 0, 0.06, -1.6 - k * 1.4, 6, 0.1, 1.3, if k % 2 == 0 then "#1f1d1c" else "#f3efe4", "SmoothPlastic", NEAR())
	end
	put("DinerEave", 0, H - 0.6, -0.9, W, 1.2, 1.4, RED, "Metal", BOTH())
	put("EaveNeon", 0, H - 1.5, -1.2, W, 0.24, 0.24, TEAL, "Neon", BOTH({ lamp = TEAL }))
	-- The sign on the roof: the name on midnight blue between two chrome fins, a star over it.
	local y = H + 7.2
	put("SignBoard", 0, y, 1.6, 40, 8, 0.9, "#1b2a4a", "SmoothPlastic", BOTH())
	put("StarlightSign", 0, y, 1.1, 37, 6, 0.12, "#1b2a4a", "SmoothPlastic", words({ text = "STARLIGHT DINER", tc = "#d4fff5", glow = true, pad = 0.1 }))
	Kit.neonFrame(out, 0, y, 1, 39.2, 7.2, TEAL, "both")
	for _, s in { -1, 1 } do
		for k = 0, 2 do
			put("SignFin", s * (20.9 + k * 1), y - k * 1.2, 1.6, 0.6, 9.4 - k * 2.4, 1.5, CH, "Metal", BOTH())
		end
		for _, e in { -0.9, -3.1 } do
			put("FinBar", s * 21.4, y + e, 1.6, 3, 0.4, 0.5, "#8d979d", "Metal", NEAR())
		end
		rod(out, "SignStay", { s * 12, H + 0.6, 7 }, { s * 12, y, 2 }, 0.4, "#8d979d", "Metal", NEAR())
		put("SignLeg", s * 12, H + 2, 1.6, 0.8, 3, 0.8, "#8d979d", "Metal", BOTH())
	end
	star(out, 0, y + 7.6, 1.6, 3.8, "#ffe07a", 0.34, "both")
	star(out, 0, y + 7.6, 1.6, 2.2, "#ff5d8f", 0.24, "near")
	rod(out, "StarPost", { 0, y + 4, 2 }, { 0, y + 9, 2 }, 0.4, "#8d979d", "Metal", BOTH())
	-- The tall EAT sign by the kerb with its arrow of bulbs.
	local eu = half + R + 6
	for _, s in { -1, 1 } do
		put("EatPole", eu + s * 1.6, 12, -4, 0.7, 24, 0.7, CH, "Metal", SOLID())
	end
	put("EatFoot", eu, 0.6, -4, 5.4, 1.2, 1.6, "#a79e8d", "Concrete", SOLID())
	for i, ch in { "E", "A", "T" } do
		local ly = 26 - (i - 1) * 5.4
		local p = put("EatBoard", eu, ly, -4, 5.2, 5, 1.4, RED, "Metal", words({ text = ch, tc = "#fff1c9", glow = true, both = true, pad = 0.06 }))
		p.ry = HALF_PI
		for _, y in { -1.6, 1.6 } do
			put("EatBar", eu, ly + y, -4, 3.3, 0.36, 0.5, CH, "Metal", NEAR())
		end
		for _, e in { -1, 1 } do
			put("EatNeon", eu + 0.78, ly, -4 + e * 2.45, 0.2, 4.8, 0.2, TEAL, "Neon", NEAR({ lamp = TEAL }))
			put("EatNeon", eu - 0.78, ly, -4 + e * 2.45, 0.2, 4.8, 0.2, TEAL, "Neon", NEAR({ lamp = TEAL }))
		end
	end
	local function bend(k: number): { number }
		local an = k / 6 * HALF_PI
		return { eu, 29.2 + math.sin(an) * 2.7, -4 + math.cos(an) * 2.3 }
	end
	post(out, "ArrowPost", eu, 28.4, -4, 3.6, 0.4, CH, "Metal", NEAR())
	for k = 0, 6 do
		local q = bend(k)
		if k < 6 then
			rod(out, "ArrowArm", q, bend(k + 1), 0.4, CH, "Metal", NEAR())
		end
		for _, s in { -1, 1 } do
			box(out, "ArrowBulb", "Ball", eu + s * 0.3, q[2], q[3], 0.7, 0.7, 0.7, "#ffe07a", "Neon", NEAR({ lamp = "#ffe07a" }))
		end
	end
	post(out, "ArrowFoot", eu, 28.3, -1.7, 1, 0.4, CH, "Metal", NEAR())
	-- The back and sides: the front's red bands carried round, seams between the chrome sheets, and
	-- the kitchen's frosted windows, high up.
	do
		local w = W + 2 * R
		for r = 0, 2 do
			for _, q in { { -(w / 2 + 12.6) / 2, w / 2 - 12.6 }, { (w / 2 - 7.4) / 2, w / 2 + 7.4 } } do
				put("BackBand", q[1], 1.4 + r, D + 1.1, q[2], 0.42, 0.2, RED, "Metal", BOTH())
			end
			for _, s in { -1, 1 } do
				put("BackBand", s * (W / 2 + R + 0.1), 1.4 + r, (R + D) / 2 + 0.5, 0.2, 0.42, D - R + 1.2, RED, "Metal", BOTH())
			end
		end
		for k = 1, 8 do
			put("BackSeam", -w / 2 + k * w / 9, H / 2, D + 1.03, 0.22, H, 0.1, "#9aa7ae", "Metal", NEAR())
		end
		for _, s in { -1, 1 } do
			for k = 1, 3 do
				put("BackSeam", s * (W / 2 + R + 0.03), H / 2, R + k * (D - R) / 4, 0.1, H, 0.22, "#9aa7ae", "Metal", NEAR())
			end
		end
		put("BackEave", 0, H - 0.55, D + 1.2, w + 0.12, 1.2, 0.6, RED, "Metal", BOTH())
		for _, u in { -22.5, 3.3, 9.8, 22.9 } do
			put("KitchenWindowFrame", u, 9.6, D + 1.08, 5.4, 3.4, 0.2, "#8d979d", "Metal", NEAR())
			put("KitchenWindow", u, 9.6, D + 1.16, 4.8, 2.8, 0.2, "#c3d6d8", "Glass", NEAR({ lamp = "#ffe3b0", t = 0.05 }))
			put("KitchenWindowBar", u, 9.6, D + 1.24, 0.2, 2.8, 0.14, "#8d979d", "Metal", FINE())
			put("KitchenWindowBar", u, 9.6, D + 1.24, 4.8, 0.2, 0.14, "#8d979d", "Metal", FINE())
			put("KitchenWindowSill", u, 7.75, D + 1.3, 5.8, 0.3, 0.6, "#8d979d", "Metal", NEAR())
		end
		-- The grill's extractor and its flue up to the roof, the meter and its conduit, a hose.
		put("GrillHood", 16.4, 9.4, D + 1.7, 3.4, 2.6, 1.4, "#aeb7bc", "Metal", NEAR())
		for k = 0, 3 do
			put("GrillLouvre", 16.4, 8.6 + k * 0.55, D + 2.44, 2.8, 0.2, 0.1, "#79848a", "Metal", FINE())
		end
		post(out, "GrillFlue", 16.4, 10.7, D + 1.9, H - 8.6, 1, "#8d979d", "Metal", NEAR())
		post(out, "FlueCap", 16.4, H + 2.1, D + 1.9, 0.4, 1.7, "#79848a", "Metal", NEAR())
		put("MeterBox", -16, 6, D + 1.35, 1.7, 2.4, 0.7, "#8d979d", "Metal", NEAR())
		put("MeterDial", -16, 6.4, D + 1.74, 0.9, 0.9, 0.08, "#f3efe4", "SmoothPlastic", FINE())
		post(out, "MeterPipe", -16, 7.2, D + 1.3, H - 8, 0.26, "#79848a", "Metal", FINE())
		put("BackLampArm", -10, 10.6, D + 1.6, 0.24, 0.24, 1.2, "#8d979d", "Metal", FINE())
		put("BackLamp", -10, 10.3, D + 2.2, 1.5, 0.5, 1.5, RED, "Metal", NEAR())
		put("BackLampBulb", -10, 9.95, D + 2.2, 0.8, 0.35, 0.8, "#ffe3b0", "Neon", NEAR({ lamp = "#ffd890" }))
		put("KitchenDoorPlate", -10, 1, D + 1.28, 3.9, 1.4, 0.06, CH, "Metal", FINE())
		put("KitchenDoorPane", -10, 6.8, D + 1.24, 1.9, 1.9, 0.14, "#c3d6d8", "Glass", NEAR({ lamp = "#ffe3b0", t = 0.05 }))
		put("KitchenDoorPull", -8.4, 4.4, D + 1.4, 0.24, 1.2, 0.3, CH, "Metal", FINE())
		for k, q in { { 0, 0 }, { 0, 1.35 }, { 2.4, 0 } } do
			put("MilkCrate", 22 + q[1], 0.65 + q[2], D + 2.4, 2, 1.2, 1.6, if k == 2 then "#c98a3a" else "#4f7f9a", "Wood", NEAR())
			for b = -1, 1 do
				post(out, "MilkBottle", 22 + q[1] + b * 0.6, 0.9 + q[2], D + 2.4, 0.75, 0.42, "#f3f7f7", "SmoothPlastic", FINE())
			end
		end
	end
	-- The kitchen's vent, bins and door round the back.
	put("KitchenVent", 14, H + 2.6, 22, 3, 4, 3, "#aeb7bc", "Metal", NEAR())
	post(out, "VentCowl", 14, H + 4.6, 22, 1.4, 2.4, "#8d979d", "Metal", NEAR())
	put("KitchenDoor", -10, 4.4, D + 1.1, 4.4, 8.8, 0.3, RED, "Metal", NEAR())
	put("KitchenStep", -10, 0.3, D + 2.2, 6, 0.6, 2.2, "#a9a08f", "Concrete", NEAR())
	for k = 0, 1 do
		post(out, "AshCan", -4 + k * 2.6, 0, D + 2.4, 2.7, 2, "#8d979d", "Metal", NEAR())
		post(out, "AshCanLid", -4 + k * 2.6, 2.7, D + 2.4, 0.25, 2.2, "#79848a", "Metal", NEAR())
	end
end

Places.diner = diner

Places.NEON = { a = Places.DINER.a - 15, b = Places.DINER.b - 2, yaw = 0 }
-- Sal the neon man's easel on the diner's sidewalk: a tube of every colour he has, lit, and which
-- one's up now.
local function neonStand(out: Out)
	local put = maker(out)
	local n = #Marks.NEON
	for _, s in { -1, 1 } do
		rod(out, "EaselLeg", { s * 2.3, 0, -0.5 }, { s * 1.7, 6.2, 0.35 }, 0.26, "#7a4d2c", "Wood", NEAR())
	end
	rod(out, "EaselLeg", { 0, 0, 0.95 }, { 0, 6, 0.3 }, 0.26, "#7a4d2c", "Wood", NEAR())
	put("SampleBoard", 0, 3.9, 0, 5.4, 3.5, 0.24, "#1b2a4a", "Wood", BOTH())
	put("SampleShelf", 0, 2.05, -0.2, 5.6, 0.22, 0.7, "#7a4d2c", "Wood", NEAR())
	put("SampleTitle", 0, 6.1, 0, 5.5, 0.95, 0.32, "#c4303a", "Wood", words({ text = "PICK THE NEON", tc = "#fff1c9", lod = "near", pad = 0.1 }))
	for k, q in Marks.NEON do
		local u = ((n + 1) / 2 - k) * 0.82 -- (the first at the left, from the front)
		local on = k == (Marks.mine.neon or 1)
		post(out, "SampleTube", u, 2.5, -0.26, 2.6, 0.24, q.c, "Neon", NEAR({ lamp = q.c }))
		for _, y in { 2.42, 5.02 } do
			post(out, "SampleCap", u, y, -0.26, 0.2, 0.34, "#d5dde2", "Metal", FINE())
		end
		if on then
			box(out, "SamplePick", "Ball", u, 2.3, -0.42, 0.34, 0.34, 0.34, "#ffe07a", "SmoothPlastic", NEAR())
		end
	end
	-- His toolbox and a coil of cable.
	put("ToolBox", 3.9, 0.5, 0.2, 1.9, 1, 1, "#c4303a", "Metal", NEAR({ solid = true }))
	put("ToolBoxLid", 3.9, 1.06, 0.2, 2, 0.14, 1.1, "#8a222a", "Metal", NEAR())
	rod(out, "ToolBoxGrip", { 3.4, 1.35, 0.2 }, { 4.4, 1.35, 0.2 }, 0.16, IRON, "Metal", FINE())
	for _, e in { 3.4, 4.4 } do
		post(out, "GripPost", e, 1.1, 0.2, 0.3, 0.14, IRON, "Metal", FINE())
	end
	for k = 0, 2 do
		post(out, "CableCoil", -3.7, k * 0.17, 0.3, 0.17, 1.7 - k * 0.12, if k % 2 == 0 then "#24302c" else "#34433e", "Rubber", NEAR())
	end
end

-- The two things to do on the square's south corners, on the lawn beside the bench: a hole dug
-- for a tree (their sapling in it, once it's planted), and the statue's footing, its cement still
-- wet (their name in it, once it's written).
Places.SAPLING = { a = -75.5, b = 63.5, yaw = -HALF_PI }
Places.CEMENT = { a = 75.5, b = 64, yaw = HALF_PI }
local function sapling(out: Out)
	local put = maker(out)
	local Y = 0.55 -- (the corner lawn's top)
	post(out, "SoilRing", 0, Y - 0.3, 0, 0.42, 5.4, "#5a4633", "Ground", NEAR())
	if Marks.mine.oak then
		post(out, "SoilHeap", 0, Y - 0.2, 0, 0.5, 3.6, "#4a3828", "Ground", NEAR())
		rod(out, "SaplingStem", { 0, Y, 0 }, { 0.12, Y + 4.6, 0 }, 0.24, "#7a5a3a", "Wood", BOTH())
		for k, q in { { 0.9, 3.2, 0.2 }, { -0.9, 3.7, -0.3 }, { 0.3, 4.3, 0.8 }, { 0.2, 4.5, -0.7 } } do
			rod(out, "SaplingTwig", { 0.08, Y + q[2] - 0.8, 0 }, { q[1], Y + q[2], q[3] }, 0.12, "#7a5a3a", "Wood", NEAR())
			box(out, "SaplingLeaves", "Ball", q[1], Y + q[2] + 0.2, q[3], 1.5, 1.3, 1.5, if k % 2 == 0 then "#6fa548" else "#5e943c", "LeafyGrass", BOTH())
		end
		box(out, "SaplingLeaves", "Ball", 0.1, Y + 5.2, 0, 1.6, 1.5, 1.6, "#7ab552", "LeafyGrass", BOTH())
		-- (A stake to lean on, tied with string.)
		post(out, "Stake", -0.8, Y - 0.2, 0.5, 3.6, 0.2, "#b98a5a", "Wood", NEAR())
		rod(out, "StakeString", { -0.8, Y + 2.7, 0.5 }, { 0.1, Y + 2.7, 0 }, 0.09, "#efe6d2", "Fabric", FINE())
	else
		post(out, "PlantHole", 0, Y - 0.2, 0, 0.36, 3, "#2f2219", "Ground", NEAR())
		-- The young oak in its sack, waiting by the hole.
		post(out, "SackFoot", 3.6, Y, 0.4, 1.3, 1.7, "#b99a6a", "Fabric", NEAR())
		post(out, "SackTie", 3.6, Y + 1.25, 0.4, 0.2, 1.2, "#7a5a3a", "Fabric", FINE())
		rod(out, "SaplingStem", { 3.6, Y + 1.2, 0.4 }, { 3.7, Y + 4.6, 0.4 }, 0.22, "#7a5a3a", "Wood", NEAR())
		for k, q in { { 0.7, 3.7, 0.2 }, { -0.7, 4.1, -0.2 }, { 0.1, 5, 0.1 } } do
			box(out, "SaplingLeaves", "Ball", 3.6 + q[1], Y + q[2], 0.4 + q[3], 1.4, 1.3, 1.4, if k % 2 == 0 then "#6fa548" else "#5e943c", "LeafyGrass", NEAR())
		end
	end
	-- The spade stuck in what came out of the hole, a watering can.
	box(out, "DirtPile", "Ball", -3.7, Y - 0.1, 0.6, 2.6, 1.5, 2.2, "#6b5440", "Ground", NEAR())
	rod(out, "SpadeShaft", { -3.7, Y + 0.6, 0.6 }, { -4.2, Y + 3.6, 0.9 }, 0.18, "#b98a5a", "Wood", NEAR())
	rod(out, "SpadeGrip", { -4.6, Y + 3.6, 0.9 }, { -3.8, Y + 3.6, 0.9 }, 0.2, "#8a5f3a", "Wood", FINE())
	put("TreeSign", 0, Y + 1.3, -3.2, 5.4, 1.3, 0.2, "#2f5a50", "Wood", words({ text = "PLANT A TREE FOR VELORA", tc = "#fff1c9", lod = "near", pad = 0.1 }))
	for _, s in { -1, 1 } do
		put("TreeSignPost", s * 2.2, Y + 0.9, -3.05, 0.22, 2.2, 0.22, "#7a4d2c", "Wood", NEAR())
	end
end
local function cement(out: Out)
	local put = maker(out)
	local Y = 0.55
	-- Boards round a square of fresh cement, a barrow of it alongside.
	put("WetCement", 0, Y + 0.18, 0, 7, 0.6, 4.4, "#b3aea4", "Concrete", NEAR({ solid = true }))
	for _, s in { -1, 1 } do
		put("CementForm", 0, Y + 0.24, s * 2.32, 7.6, 0.76, 0.24, "#a9774a", "Wood", NEAR())
		put("CementForm", s * 3.62, Y + 0.24, 0, 0.24, 0.74, 4.4, "#a9774a", "Wood", NEAR())
		for _, e in { -2.9, 2.9 } do
			put("FormPeg", e, Y + 0.3, s * 2.56, 0.26, 1, 0.24, "#8a5f3a", "Wood", FINE())
		end
	end
	if Marks.mine.name then
		local p = put("CementName", 0, Y + 0.465, 0, 6.2, 2.4, 0.05, "#b3aea4", "Concrete", words({ text = Marks.player, tc = "#6f6a61", lod = "near", pad = 0.08 }))
		p.rx = HALF_PI
	end
	put("FootingSign", 0, Y + 2.2, 3.5, 6.6, 2.2, 0.24, "#f3ead6", "Wood", words({ text = "A STATUE FOR THE\nSHOW'S WINNER", tc = "#24302c", lod = "near", pad = 0.1 }))
	put("FootingSignTop", 0, Y + 3.4, 3.5, 6.8, 0.22, 0.4, "#c4303a", "Wood", NEAR())
	for _, s in { -1, 1 } do
		put("FootingSignPost", s * 2.8, Y + 1.5, 3.7, 0.28, 3.4, 0.28, "#7a4d2c", "Wood", NEAR())
	end
	-- (The barrow: a tray on a wheel, two legs and its handles.)
	local bu = 6.2
	put("BarrowTray", bu, Y + 1.5, 0, 2, 0.9, 2.8, "#7f9a8a", "Metal", NEAR())
	put("BarrowLoad", bu, Y + 1.9, 0, 1.7, 0.2, 2.5, "#b3aea4", "Concrete", NEAR())
	local w = box(out, "BarrowWheel", "Cylinder", bu, Y + 0.6, 1.7, 0.4, 1.2, 1.2, "#24221f", "Rubber", NEAR())
	w.ry = 0
	for _, s in { -1, 1 } do
		rod(out, "BarrowHandle", { bu + s * 0.8, Y + 1.1, 1.7 }, { bu + s * 0.9, Y + 1.7, -3 }, 0.18, "#8a5f3a", "Wood", NEAR())
		rod(out, "BarrowLeg", { bu + s * 0.8, Y + 1.2, -1 }, { bu + s * 0.8, Y, -1.3 }, 0.16, "#5a5f5a", "Metal", NEAR())
	end
end

-- ---- The Bijou ----------------------------------------------------------------------------------

Places.BIJOU = { a = -116, b = 31, yaw = 0, w = 62 }
local function bijou(out: Out)
	local put = maker(out)
	local W, D, H = 62, 46, 40
	local CR, RO, GO = "#e6d6b4", "#8a2f3f", "#d9b45a"
	put("HouseBlock", 0, H * 0.45, D / 2 + 6, W, H * 0.9, D - 12, "#a5654f", "Brick", SOLID())
	put("HouseRoof", 0, H * 0.9 + 0.3, D / 2 + 6, W + 0.6, 0.6, D - 11.6, "#55504e", "Slate", BOTH())
	-- The front over the lobby: a stepped cream tower of fins between plain wings.
	put("FrontBlock", 0, (17 + H) / 2, 6.2, W + 0.1, H - 17, 12, CR, "SmoothPlastic", SOLID())
	for i, q in { { 40, 4 }, { 28, 8 }, { 16, 12 } } do
		put("FrontStep", 0, H + q[2] / 2, 6.2 - i * 0.2, q[1], q[2], 11 - i, CR, "SmoothPlastic", BOTH())
		put("StepCap", 0, H + q[2] + 0.2, 6.2 - i * 0.2, q[1] + 0.7, 0.45, 11.7 - i, GO, "Metal", BOTH())
	end
	put("WingCap", 0, H + 0.2, 6.2, W + 0.7, 0.5, 12.8, GO, "Metal", BOTH())
	for i = -4, 4 do
		local h = 24 + (4 - math.abs(i)) * 2.6
		put("FrontFin", i * 3, 20 + h / 2, -0.2, 1, h, 1.2, if i % 2 == 0 then RO else GO, if i % 2 == 0 then "SmoothPlastic" else "Metal", BOTH())
	end
	for _, s in { -1, 1 } do
		for k = 0, 2 do
			put("WingLine", s * 23, H - 3 - k * 1.3, -0.1, 14, 0.4, 0.4, RO, "SmoothPlastic", NEAR())
		end
		-- Two tall windows a side, glass brick and lit.
		for k = 0, 1 do
			local u = s * (19.6 + k * 6.6)
			put("LobbyLight", u, 27.4, 0, 3.6, 12, 0.5, "#ffe3b0", "Glass", BOTH({ lamp = "#ffd890", t = 0.1 }))
			for r = 0, 5 do
				put("LightBar", u, 22.4 + r * 2, -0.3, 3.8, 0.2, 0.2, GO, "Metal", if r % 2 == 0 then NEAR() else FINE())
			end
			put("LightBar", u, 27.4, -0.32, 0.2, 12, 0.2, GO, "Metal", NEAR())
			put("LightHead", u, 33.8, -0.2, 4.8, 0.8, 1, RO, "SmoothPlastic", NEAR())
			put("LightSill", u, 21, -0.3, 4.8, 0.6, 1.2, RO, "SmoothPlastic", NEAR())
		end
		put("FrontPier", s * (W / 2 - 1.4), 8.5, 0, 3.1, 17, 1.4, RO, "Marble", SOLID())
		put("LobbyWall", s * (W / 2 - 0.4), 8.5, 6, 0.8, 17, 12, CR, "SmoothPlastic", SOLID())
	end
	-- The open lobby: a carpeted porch with the ticket booth in its middle, doors along its back.
	put("LobbyFloor", 0, 0.06, 6, W - 2, 0.12, 12, "#6a2433", "Fabric", SOLID())
	for k = 0, 4 do
		local p = put("CarpetDiamond", -20 + k * 10, 0.14, 4, 3, 0.06, 3, GO, "Fabric", FINE())
		p.ry = math.pi / 4
	end
	put("LobbyBack", 0, 8.5, 12, W - 2, 17, 0.8, "#c9a878", "Wood", SOLID())
	put("LobbyCeiling", 0, 16.6, 5.8, W - 2.1, 0.8, 12, "#f4e6c4", "SmoothPlastic", BOTH())
	for i = -3, 3 do
		local u = i * 6.4
		if i ~= 0 then
			put("HouseDoor", u, 5.6, 11.4, 5, 11, 0.4, RO, "Wood", BOTH())
			local q = box(out, "DoorPort", "Cylinder", u, 7.4, 11.15, 0.12, 2.4, 2.4, "#ffe3b0", "Glass", NEAR({ lamp = "#ffd890", t = 0.1 }))
			q.ry = HALF_PI
			put("DoorBar", u, 4.2, 11, 3.4, 0.3, 0.4, GO, "Metal", NEAR())
			put("DoorKick", u, 1, 11.15, 4.4, 1.5, 0.12, GO, "Metal", FINE())
		end
	end
	for k = 0, 3 do
		put("LobbyLamp", -21 + k * 14, 16.05, 6, 5, 0.2, 2, "#fff1cf", "Neon", NEAR({ lamp = "#ffe2a8", light = if k % 2 == 1 then { range = 20, brightness = 0.7, colour = "#ffdca0" } else nil }))
	end
	-- The booth: an eight-sided glass box with a brass grille.
	for k = 0, 7 do
		local an = k / 8 * math.pi * 2
		local u, v = math.sin(an) * 2.7, 3.6 + math.cos(an) * 2.7
		local a = put("BoothBase", u, 2, v, 2.35, 4, 0.4, RO, "Marble", SOLID())
		a.ry = an
		local g = put("BoothGlass", u, 6.4, v, 2.2, 4.8, 0.2, GLASS, "Glass", NEAR({ t = 0.5 }))
		g.ry = an
		local an2 = an + math.pi / 8
		put("BoothRib", math.sin(an2) * 2.95, 5.2, 3.6 + math.cos(an2) * 2.95, 0.3, 10, 0.3, GO, "Metal", NEAR())
	end
	post(out, "BoothRoof", 0, 9.6, 3.6, 1.1, 7, GO, "Metal", BOTH())
	post(out, "BoothRoof", 0, 10.7, 3.6, 0.8, 5, RO, "SmoothPlastic", NEAR())
	put("BoothSign", 0, 9.9, 0.05, 4, 1, 0.12, RO, "SmoothPlastic", words({ text = "TICKETS", tc = "#fff1c9", glow = true, lod = "near" }))
	put("PriceCard", 0, 5, 0.75, 1.8, 1.3, 0.1, "#fff8e4", "SmoothPlastic", words({ text = "50c", tc = "#8a2f3f", lod = "fine" }))
	-- Poster cases on the piers.
	for _, q in { { -26.4, "STAR\nOF THE\nWEST", "#c8872d", "#3a2414" }, { 26.4, "NIGHT\nTRAIN", "#24405e", "#f2d27a" } } :: { { any } } do
		local u = q[1]
		put("PosterCase", u, 7.6, 11.3, 5.4, 8, 0.5, GO, "Metal", NEAR())
		put("Poster", u, 7.6, 11, 4.6, 7.2, 0.12, q[3], "SmoothPlastic", words({ text = q[2], tc = q[4], lod = "near", pad = 0.12 }))
	end
	-- The marquee: a deep canopy whose three faces carry the film's letters, bulbs all round and under.
	local MW, MD, MY = 46, 13, 14.6
	put("Marquee", 0, MY + 3, -MD / 2 + 0.6, MW, 6, MD, RO, "Metal", BOTH())
	put("MarqueeUnder", 0, MY - 0.1, -MD / 2 + 0.6, MW - 0.6, 0.3, MD - 0.6, "#f4e6c4", "SmoothPlastic", BOTH())
	put("MarqueeTop", 0, MY + 6.2, -MD / 2 + 0.6, MW + 0.8, 0.5, MD + 0.8, GO, "Metal", BOTH())
	put("MarqueeFoot", 0, MY + 0.05, -MD / 2 + 0.6, MW + 0.8, 0.5, MD + 0.8, GO, "Metal", BOTH())
	put("LetterBoard", 0, MY + 3.1, -MD + 0.54, MW - 3, 4.4, 0.2, "#fff6df", "SmoothPlastic", words({ text = "MOON OVER VELORA\nTONIGHT AT EIGHT", tc = "#2a1c1c", glow = true, font = "Oswald", pad = 0.08 }))
	for _, s in { -1, 1 } do
		local p = put("LetterBoard", s * (MW / 2 + 0.08), MY + 3.1, -MD / 2 + 0.6, MD - 2.4, 4.4, 0.2, "#fff6df", "SmoothPlastic", words({ text = "MOON OVER\nVELORA", tc = "#2a1c1c", glow = true, font = "Oswald", pad = 0.1 }))
		p.ry = -s * HALF_PI
		for _, y in { MY + 0.05, MY + 6.2 } do
			Kit.bulbs(out, { s * (MW / 2 + 0.5), y, 0 }, { s * (MW / 2 + 0.5), y, -MD + 0.2 }, 1.3)
		end
		rod(out, "MarqueeStay", { s * 17, 30, -0.4 }, { s * 17, MY + 6.4, -MD + 3 }, 0.3, "#8d979d", "Metal", NEAR())
	end
	for _, y in { MY + 0.05, MY + 6.2 } do
		Kit.bulbs(out, { -MW / 2 - 0.4, y, -MD + 0.1 }, { MW / 2 + 0.4, y, -MD + 0.1 }, 1.3)
	end
	for r = 0, 2 do
		for k = 0, 7 do
			box(out, "UnderBulb", "Ball", -MW / 2 + 3 + k * (MW - 6) / 7, MY - 0.35, -2.4 - r * 3.8, 0.7, 0.7, 0.7, "#ffe2a0", "Neon", NEAR({ lamp = "#ffe2a0" }))
		end
	end
	-- BIJOU, tall over the street, read both ways.
	local bh = 27
	local by, bv = MY + 9 + bh / 2, -3.6
	put("BladeSign", 0, by, bv, 1.8, bh, 5.8, RO, "Metal", BOTH())
	put("BladeCrown", 0, by + bh / 2 + 0.8, bv, 2.4, 1.6, 6.6, GO, "Metal", BOTH())
	put("BladeCrown", 0, by + bh / 2 + 2.2, bv, 1.6, 1.4, 4, RO, "Metal", BOTH())
	box(out, "BladeBall", "Ball", 0, by + bh / 2 + 4, bv, 2.6, 2.6, 2.6, "#ffe2a0", "Neon", BOTH({ lamp = "#ffe2a0" }))
	for k = 1, 5 do
		local p = put("BladeLetter", 0, by + bh / 2 - 0.6 - (k - 0.5) * (bh - 1.2) / 5, bv, 5, 5, 1.9, RO, "Metal", words({ text = string.sub("BIJOU", k, k), tc = "#fff1c9", glow = true, both = true, pad = 0.04 }))
		p.ry = HALF_PI
	end
	for _, s in { -1, 1 } do
		for _, e in { -1, 1 } do
			Kit.bulbs(out, { s * 1, by - bh / 2 + 0.6, bv + e * 2.7 }, { s * 1, by + bh / 2 - 0.6, bv + e * 2.7 }, 1.4)
			put("BladeNeon", s * 1, by, bv + e * 2.2, 0.2, bh - 1, 0.2, "#ff5d8f", "Neon", BOTH({ lamp = "#ff5d8f" }))
		end
	end
	-- Up on the roof round the back: the projector room and the iron ladder to it.
	Clues.booth(out)
end

-- ---- The Telephone Exchange and the Herald ------------------------------------------------------

-- A tall arched window w by h, its foot at y, in a wall whose face is at v (looking to -v).
local function archWindow(out: Out, u: number, y: number, v: number, w: number, h: number, trim: string, frame: string, lamp: string?)
	local put = maker(out)
	put("TallGlass", u, y + h / 2, v - 0.05, w, h, 0.24, PANE, "Glass", BOTH({ t = 0.1, lamp = lamp }))
	local disc = box(out, "FanGlass", "Cylinder", u, y + h, v - 0.02, 0.24, w, w, PANE, "Glass", BOTH({ t = 0.1, lamp = lamp }))
	disc.ry = HALF_PI
	for _, e in { -1, 1 } do
		put("TallFrame", u + e * (w / 2 + 0.2), y + h / 2, v - 0.2, 0.5, h, 0.5, frame, "Wood", NEAR())
	end
	put("TallBar", u, y + h / 2 + w / 4, v - 0.25, 0.2, h + w / 2, 0.2, frame, "Wood", NEAR())
	for _, q in { 0.33, 0.66, 1 } do
		put("TallBar", u, y + h * q, v - 0.25, w, 0.22, 0.2, frame, "Wood", if q == 1 then NEAR() else FINE())
	end
	for k = 0, 8 do
		local an = -HALF_PI + (k + 0.5) / 9 * math.pi
		local r = w / 2 + 0.7
		local key = k == 4
		local s = put("ArchStone", u + math.sin(an) * r, y + h + math.cos(an) * r, v - 0.2, 1.05 + w * 0.09, if key then 1.9 else 1.3, if key then 0.9 else 0.6, trim, "Limestone", NEAR())
		s.rz = -an
	end
	put("TallSill", u, y - 0.3, v - 0.4, w + 1.6, 0.6, 1.1, trim, "Limestone", NEAR())
end

-- A double door up a couple of steps, in a stone surround with a little pediment.
-- (open: its leaves swung back inside.)
local function grandDoor(out: Out, u: number, v: number, c: string, trim: string, open: boolean?)
	local put = maker(out)
	for k = 0, 2 do
		put("GrandStep", u, 0.2 + k * 0.4, v - 3.4 + k * 1.1, 13 - k * 1.4, 0.42 + k * 0.4, 1.2, trim, "Limestone", SOLID()).y = (0.42 + k * 0.4) / 2
	end
	for _, s in { -1, 1 } do
		if open then
			put("DoorLeaf", u + s * 3.3, 6.2, v + 2.5, 0.4, 10, 3.4, c, "Wood", BOTH())
			put("DoorGlass", u + s * 3.06, 7.6, v + 2.5, 0.12, 5.4, 2.2, "#ffe3b0", "Glass", NEAR({ lamp = "#ffd890", t = 0.1 }))
			put("DoorPanel", u + s * 3.06, 2.9, v + 2.5, 0.12, 2.2, 2.2, shade(c, 1.25), "Wood", FINE())
		else
			put("DoorLeaf", u + s * 1.75, 6.2, v - 0.2, 3.4, 10, 0.4, c, "Wood", BOTH())
			put("DoorGlass", u + s * 1.75, 7.6, v - 0.44, 2.2, 5.4, 0.12, "#ffe3b0", "Glass", NEAR({ lamp = "#ffd890", t = 0.1 }))
			put("DoorPanel", u + s * 1.75, 2.9, v - 0.44, 2.2, 2.2, 0.12, shade(c, 1.25), "Wood", FINE())
			box(out, "DoorKnob", "Ball", u + s * 0.4, 5.6, v - 0.65, 0.45, 0.45, 0.45, "#d9b45a", "Metal", NEAR())
		end
		post(out, "DoorColumn", u + s * 4.8, 1.2, v - 1.4, 11.4, 1.2, trim, "Limestone", SOLID())
		put("ColumnFoot", u + s * 4.8, 1.4, v - 1.4, 1.8, 0.6, 1.8, trim, "Limestone", NEAR())
		put("ColumnHead", u + s * 4.8, 12.7, v - 1.4, 1.8, 0.6, 1.8, trim, "Limestone", NEAR())
		rod(out, "WallLampArm", { u + s * 7, 8.6, v }, { u + s * 7, 8.9, v - 1.3 }, 0.2, IRON, "Metal", FINE())
		box(out, "WallLamp", "Ball", u + s * 7, 9.6, v - 1.4, 1.4, 1.4, 1.4, "#fff4d6", "Neon", NEAR({ lamp = "#ffdf9e" }))
	end
	put("DoorBeam", u, 13.5, v - 1, 12, 1, 2.6, trim, "Limestone", BOTH())
	for _, s in { -1, 1 } do
		local g = box(out, "Pediment", "Wedge", u + s * 3, 15, v - 1, 2, 2, 6, trim, "Limestone", BOTH())
		g.ry = -s * HALF_PI
	end
end

Places.EXCHANGE = { a = -27, b = -109, yaw = -HALF_PI, w = 52 }
local function exchange(out: Out)
	local put = maker(out)
	local W, D, H = 52, 32, 32
	local BR, TR = "#b07a58", "#eadfc8"
	-- (Hollow to 16.6 up, its door open: the switchboard room's in shared/PastClues.)
	local G = 16.6
	put("ExchangeBlock", 0, (G + H) / 2, D / 2, W, H - G, D, BR, "Brick", SOLID())
	put("ExchangeWall", 0, G / 2, D - 0.5, W, G, 1, BR, "Brick", SOLID())
	put("Plinth", 0, 1.5, D + 0.05, W + 0.8, 3, 0.9, TR, "Limestone", SOLID())
	for _, s in { -1, 1 } do
		put("ExchangeWall", s * (W / 2 - 0.5), G / 2, D / 2, 1, G, D - 2, BR, "Brick", SOLID())
		put("ExchangeWall", s * (3.6 + W / 2) / 2, G / 2, 0.5, W / 2 - 3.6, G, 1, BR, "Brick", SOLID())
		put("Plinth", s * (W / 2 + 0.05), 1.5, D / 2 - 0.2, 0.7, 3, D + 0.76, TR, "Limestone", SOLID())
		put("Plinth", s * (5.5 + W / 2) / 2, 1.5, -0.2, W / 2 - 5.5, 3, 0.8, TR, "Limestone", SOLID())
	end
	put("ExchangeWall", 0, (11.2 + G) / 2, 0.5, 7.2, G - 11.2, 1, BR, "Brick", SOLID())
	put("BeltCourse", 0, 18.4, D / 2 - 0.2, W + 0.6, 1, D + 0.6, TR, "Limestone", BOTH())
	put("Cornice", 0, H - 0.3, D / 2 - 0.4, W + 2, 1.2, D + 2, TR, "Limestone", BOTH())
	put("Parapet", 0, H + 1.4, 0.4, W, 2.4, 1, BR, "Brick", BOTH())
	put("ParapetCap", 0, H + 2.8, 0.4, W + 0.8, 0.5, 1.8, TR, "Limestone", BOTH())
	for k = 0, 20 do
		put("Dentil", -W / 2 + 1 + k * (W - 2) / 20, H - 1.3, -0.4, 1.1, 0.8, 0.8, TR, "Limestone", NEAR())
	end
	for _, s in { -1, 1 } do
		for k = 0, 9 do
			put("Quoin", s * (W / 2 - 0.9), 3.9 + k * 2.8, -0.1, if k % 2 == 0 then 2.4 else 1.7, 1.5, 0.5, TR, "Limestone", NEAR())
		end
		for k = 0, 1 do
			archWindow(out, s * (12.4 + k * 7), 4.6, 0, 4.2, 8.4, TR, "#2f4f3f", "#ffd890")
		end
	end
	for i = 0, 5 do
		Kit.sash(out, -W / 2 + (i + 0.5) * W / 6, 25, 0, -1, 4.2, 7.4, TR, "key", 700 + i)
		Kit.sash(out, -W / 2 + (i + 0.5) * W / 6, 25, D, 1, 4.2, 7.4, TR, "flat", 720 + i)
		Kit.sash(out, -W / 2 + (i + 0.5) * W / 6, 9.4, D, 1, 4.2, 7.4, TR, "flat", 740 + i)
	end
	grandDoor(out, 0, 0, "#2f4f3f", TR, true)
	Clues.exchange(out)
	put("ExchangeSign", 0, 18.9, -0.3, 34, 2.4, 0.4, TR, "Limestone", words({ text = "TELEPHONE EXCHANGE", tc = "#2f4f3f", pad = 0.08 }))
	-- Bell's own emblem in a round stone over the door: a receiver on its hook.
	local r0 = box(out, "Roundel", "Cylinder", 0, 30.4, -0.3, 0.5, 5.4, 5.4, TR, "Limestone", BOTH())
	r0.ry = HALF_PI
	local r1 = box(out, "RoundelFace", "Cylinder", 0, 30.4, -0.42, 0.5, 4.4, 4.4, "#24506b", "SmoothPlastic", BOTH())
	r1.ry = HALF_PI
	put("Receiver", 0, 31, -0.75, 2.6, 0.5, 0.2, "#fff1c9", "SmoothPlastic", NEAR())
	for _, s in { -1, 1 } do
		put("Receiver", s * 1.2, 30.5, -0.75, 0.7, 0.9, 0.2, "#fff1c9", "SmoothPlastic", NEAR())
	end
	put("Receiver", 0, 29.6, -0.75, 1.6, 1.3, 0.2, "#fff1c9", "SmoothPlastic", NEAR())
	-- The rack of insulators on the roof that every wire in town comes to.
	for k = 0, 3 do
		put("RackPost", -9 + k * 6, H + 5, 14, 0.5, 10, 0.5, "#5a4a3a", "Wood", BOTH())
	end
	for r = 0, 2 do
		put("RackBar", 0, H + 4.4 + r * 2.4, 14, 22, 0.45, 0.5, "#5a4a3a", "Wood", BOTH())
		for k = 0, 9 do
			post(out, "Insulator", -10 + k * 20 / 9, H + 4.7 + r * 2.4, 14, 0.7, 0.5, "#6fb6a4", "Glass", FINE())
		end
	end
	for _, s in { -1, 1 } do
		box(out, "PhoneWire", "Block", s * 10, H + 9.5, 14, 0.1, 0.1, 0.1, "#1d1d1f", "SmoothPlastic", NEAR({ t = 1, wire = { u = s * 26, y = 21, v = -8, sag = 3 } }))
	end
end

Places.HERALD = { a = 27, b = -165, yaw = HALF_PI, w = 46 }
local function herald(out: Out)
	local put = maker(out)
	local W, D, H = 46, 32, 40
	local BR, TR, BL = "#8f4f3f", "#e2d6bd", "#26344a"
	put("HeraldBlock", 0, H / 2 + 8, D / 2, W, H - 16, D, BR, "Brick", SOLID())
	for _, s in { -1, 1 } do
		put("HeraldSide", s * (W / 2 - 0.5), 8.2, D / 2, 1, 16.4, D, BR, "Brick", SOLID())
	end
	put("HeraldBack", 0, 8.2, D - 0.5, W, 16.4, 1, BR, "Brick", SOLID())
	-- The press room's great window on the street, the press inside running tonight's paper.
	put("PressRiser", 7.4, 1, 0, 28, 2, 1, TR, "Limestone", SOLID())
	put("PressGlass", 7.4, 7.6, 0.1, 28, 11.2, 0.3, GLASS, "Glass", SOLID({ t = 0.6 }))
	for k = 0, 5 do
		put("PressMullion", -6.6 + k * 5.6, 7.6, 0, 0.5, 11.2, 0.6, BL, "Metal", NEAR())
	end
	put("PressRail", 7.4, 10.6, 0, 28, 0.4, 0.6, BL, "Metal", NEAR())
	put("HeraldBand", 0, 14.8, 0, W + 0.1, 3.16, 1.04, BL, "Metal", SOLID())
	put("HeraldWords", 7.4, 14.8, -0.62, 24, 2.2, 0.16, BL, "Metal", words({ text = "READ ALL ABOUT IT", tc = "#fff1c9", glow = true, lod = "near" }))
	for _, s in { { -22.2, 1.6 }, { -7.4, 1.6 }, { 22.2, 1.6 } } do
		put("HeraldPier", s[1], 8.2, -0.1, s[2], 16.4, 1.4, BR, "Brick", SOLID())
	end
	put("PressFloor", 7.4, 0.1, 12, 28, 0.2, 23, "#77726a", "Concrete", SOLID())
	put("PressBackWall", 7.4, 8, 23.6, 28.4, 16, 0.5, "#d8cdb6", "SmoothPlastic", SOLID())
	put("PressSideWall", -7, 8, 12, 0.5, 16, 23, "#d8cdb6", "SmoothPlastic", SOLID())
	put("PressCeiling", 7.4, 15.4, 12, 28, 0.4, 23, "#efe6d2", "SmoothPlastic", NEAR())
	put("PressBody", 7.4, 3.6, 12, 18, 6.4, 6, "#2f4a44", "Metal", SOLID())
	for _, e in { -9.4, -3.1, 3.1, 9.4 } do
		put("PressFrame", 7.4 + e, 5, 12, 0.9, 9.6, 7.4, "#263c37", "Metal", BOTH())
	end
	for k = 0, 2 do
		for r = 0, 1 do
			box(out, "PressRoller", "Cylinder", 1.2 + k * 6.2, 5.6 + r * 2.6, 9.2 + r * 1.2, 5.2, 2.2, 2.2, if (k + r) % 2 == 0 then CHROME else "#2b2b2b", "Metal", NEAR())
		end
		local p = put("PaperWeb", 1.2 + k * 6.2, 8.6, 9.4, 4.6, 0.08, 5.4, "#f6f0df", "SmoothPlastic", NEAR())
		p.rx = 0.5 - k * 0.25
	end
	for k = 0, 2 do
		post(out, "PaperRoll", 2 + k * 5.4, 0.2, 5, 3.4, 3.2, "#f6f0df", "SmoothPlastic", NEAR())
	end
	for k = 0, 1 do
		put("PressLamp", 1 + k * 13, 14.6, 10, 6, 0.3, 1.6, "#fff1cf", "Neon", NEAR({ lamp = "#ffe7b8", light = { range = 24, brightness = 0.7, colour = "#ffdca0" } }))
	end
	-- The way in, left of the press.
	for _, s in { -1, 1 } do
		put("HeraldEntry", -14.8 + s * 5.15, 6.95, 1, 3.1, 13.9, 0.8, BR, "Brick", SOLID())
	end
	put("HeraldEntry", -14.8, 12.55, 1, 7.2, 2.7, 0.8, BR, "Brick", SOLID())
	grandDoor(out, -14.8, 0.6, BL, TR, true)
	Clues.herald(out)
	-- Two floors of windows, a stone frame round each, and the name across the top.
	for f = 0, 1 do
		for i = 0, 4 do
			Kit.sash(out, -W / 2 + (i + 0.5) * W / 5, 21.6 + f * 9.6, 0, -1, 4.4, 6.2, TR, if f == 1 then "arch" else "flat", 800 + f * 9 + i)
			Kit.sash(out, -W / 2 + (i + 0.5) * W / 5, 21.6 + f * 9.6, D, 1, 4.4, 6.2, TR, "flat", 830 + f * 9 + i)
		end
	end
	put("Cornice", 0, H + 0.4, D / 2 - 0.5, W + 2.4, 1.2, D + 2.4, TR, "Limestone", BOTH())
	put("CorniceFoot", 0, H - 0.6, D / 2 - 0.3, W + 1.2, 0.8, D + 1.2, TR, "Limestone", NEAR())
	put("NameBoard", 0, H + 5.6, 2, 38, 7, 0.8, BL, "Metal", words({ text = "VELORA HERALD", tc = "#fff1c9", glow = true, both = true, pad = 0.12 }))
	Kit.neonFrame(out, 0, H + 5.6, 1.5, 39, 7.8, "#ffe07a", "both")
	for k = 0, 4 do
		put("NameLeg", -16 + k * 8, H + 1.6, 2, 0.4, 2, 0.4, IRON, "Metal", BOTH())
		rod(out, "NameStay", { -16 + k * 8, H + 7, 2.4 }, { -16 + k * 8, H + 1, 7 }, 0.3, IRON, "Metal", NEAR())
	end
	-- A paper stand and a bundle or two by the door.
	put("PaperStand", -24.6, 1.6, -2.4, 3.4, 3.2, 2, "#b8372f", "Metal", NEAR({ solid = true }))
	local t = put("PaperTop", -24.6, 3.5, -2.5, 3.4, 0.2, 2.4, "#f6f0df", "SmoothPlastic", NEAR())
	t.rx = -0.35
	put("PaperWords", -24.6, 1.8, -3.45, 2.9, 0.9, 0.08, "#b8372f", "Metal", words({ text = "HERALD 5c", tc = "#fff1c9", lod = "near" }))
	for k = 0, 2 do
		put("PaperBundle", -6.4, 0.45 + k * 0.9, -1.9 - (k % 2) * 0.15, 2.2, 0.86, 1.6, "#efe6d0", "SmoothPlastic", NEAR())
		put("BundleString", -6.4, 0.45 + k * 0.9, -1.9 - (k % 2) * 0.15, 0.12, 0.9, 1.66, "#8a6a44", "Fabric", FINE())
	end
end

-- ---- Out of the middle of town ------------------------------------------------------------------

-- A filling station: a white box with a rounded canopy over two pumps, service bay, tall sign.
Places.GAS = { a = 372, b = -52, yaw = math.pi, w = 60 }
local function gas(out: Out)
	local put = maker(out)
	local WH, RE, TL = "#f1ead8", "#c8372d", "#2f8f8a"
	put("Forecourt", 0, 0, -12, 78, 0.24, 44, "#a9a294", "Concrete", SOLID())
	put("StationBlock", -2, 7, 14, 46, 14, 20, WH, "SmoothPlastic", SOLID())
	for k = 0, 2 do
		put("StationBand", -2, 11.4 + k * 0.8, 14, 46.5, 0.4, 20.5, if k == 1 then RE else TL, "SmoothPlastic", BOTH())
	end
	put("StationRoof", -2, 14.3, 14, 47, 0.7, 21, "#d9d2c0", "SmoothPlastic", BOTH())
	-- Office window and door, then two service bays.
	put("StationGlass", -17, 6, 3.9, 13, 7, 0.3, "#ffe3b0", "Glass", BOTH({ lamp = "#ffd890", t = 0.15 }))
	for k = 0, 3 do
		put("StationBar", -23.5 + k * 4.33, 6, 3.7, 0.35, 7.2, 0.4, TL, "Metal", NEAR())
	end
	put("StationSill", -17, 2.3, 3.6, 13.6, 0.5, 1, TL, "SmoothPlastic", NEAR())
	put("StationDoor", -7.6, 4.9, 3.8, 4, 9.6, 0.4, RE, "Metal", BOTH())
	put("StationDoorGlass", -7.6, 6, 3.56, 2.8, 5.4, 0.14, "#ffe3b0", "Glass", NEAR({ lamp = "#ffd890", t = 0.15 }))
	for i = 0, 1 do
		local c = 2.4 + i * 12.4
		put("BayFrame", c, 5.4, 3.86, 11.4, 10.8, 0.3, TL, "SmoothPlastic", BOTH())
		for r = 0, 4 do
			put("BayDoor", c, 1.1 + r * 2, 3.66, 10.2, 1.9, 0.3, WH, "Metal", NEAR())
			if r == 3 then
				for k = 0, 3 do
					put("BayPane", c - 3.8 + k * 2.55, 1.1 + r * 2, 3.48, 2, 1.3, 0.1, "#ffe3b0", "Glass", NEAR({ lamp = "#ffd890" }))
				end
			end
		end
	end
	put("BayWords", 8.6, 12.2, 3.6, 20, 2, 0.2, RE, "SmoothPlastic", words({ text = "SERVICE", tc = "#fff6e0", glow = true, lod = "near" }))
	-- The canopy on two slanted posts.
	put("Canopy", 0, 13.4, -9, 34, 1.4, 20, WH, "SmoothPlastic", BOTH())
	put("CanopyBand", 0, 13.4, -9, 34.5, 0.6, 20.5, RE, "SmoothPlastic", BOTH())
	for _, s in { -1, 1 } do
		local e = box(out, "CanopyEnd", "Cylinder", s * 17, 13.4, -9, 20, 1.4, 1.4, WH, "SmoothPlastic", BOTH())
		e.ry = HALF_PI
		put("CanopyNeon", s * 17.6, 13.4, -9, 0.24, 0.24, 20, "#ff6a5a", "Neon", BOTH({ lamp = "#ff6a5a" }))
		post(out, "CanopyPost", s * 11, 0, -10, 13, 1, TL, "Metal", SOLID())
		put("CanopyLight", s * 7, 12.6, -9, 7, 0.2, 2.2, "#fff1cf", "Neon", NEAR({ lamp = "#ffe7b8", light = { range = 26, brightness = 0.8, colour = "#ffe2b0" } }))
	end
	put("CanopyNeon", 0, 13.4, -19.3, 34.4, 0.24, 0.24, "#ff6a5a", "Neon", BOTH({ lamp = "#ff6a5a" }))
	put("CanopyWords", 0, 15.7, -18, 26, 3.2, 0.5, TL, "Metal", words({ text = "SPARKY'S GAS", tc = "#fff6e0", glow = true }))
	-- The island: two pumps with glass globes, an oil rack, a water can.
	put("PumpIsland", 0, 0.45, -10, 17, 0.7, 4, "#d8cdb6", "Concrete", SOLID())
	for _, s in { -1, 1 } do
		local u = s * 4
		put("PumpBody", u, 3.6, -10, 2.4, 5.6, 1.8, RE, "Metal", SOLID())
		put("PumpFace", u, 5, -10.95, 1.8, 1.8, 0.12, "#fff6e0", "SmoothPlastic", NEAR())
		put("PumpDigits", u, 5.3, -11.04, 1.4, 0.6, 0.06, "#24302c", "SmoothPlastic", words({ text = "0 29", tc = "#fff6e0", lod = "fine" }))
		put("PumpTrim", u, 6.6, -10, 2.6, 0.35, 2, CHROME, "Metal", NEAR())
		put("PumpTrim", u, 0.95, -10, 2.7, 0.35, 2.1, CHROME, "Metal", NEAR())
		put("PumpTop", u, 7, -10, 1.6, 0.6, 1.3, RE, "Metal", NEAR())
		box(out, "PumpGlobe", "Ball", u, 8.3, -10, 2.2, 2.2, 2.2, "#fff4d6", "Neon", BOTH({ lamp = "#ffe7b8" }))
		put("PumpNozzle", u + s * 1.4, 4.4, -10, 0.35, 1.4, 0.4, CHROME, "Metal", NEAR())
		rod(out, "PumpHose", { u + s * 1.4, 3.8, -10 }, { u + s * 1.8, 1.9, -10.3 }, 0.24, "#1f1d1c", "Rubber", NEAR())
		rod(out, "PumpHose", { u + s * 1.8, 1.9, -10.3 }, { u + s * 1.2, 2.6, -10.2 }, 0.24, "#1f1d1c", "Rubber", FINE())
	end
	for k = 0, 5 do
		post(out, "OilCan", -1.4 + (k % 3) * 1.4, 1 + math.floor(k / 3) * 1.3, -10, 1.1, 0.9, ({ RE, "#f2c230", TL })[k % 3 + 1], "Metal", NEAR())
	end
	put("OilShelf", 0, 2.2, -10, 4.4, 0.14, 1.3, CHROME, "Metal", NEAR())
	-- The roadside sign: a winged shield on a pole.
	post(out, "GasPole", 32, 0, -26, 26, 1, "#e9e2d0", "Metal", SOLID())
	local d = box(out, "GasDisc", "Cylinder", 32, 27, -26, 1.2, 11, 11, RE, "Metal", BOTH())
	d.ry = 0
	local d2 = box(out, "GasDisc", "Cylinder", 32, 27, -26, 1.4, 9.8, 9.8, "#fff6e0", "SmoothPlastic", BOTH())
	d2.ry = 0
	local g = put("GasWord", 32, 27, -26, 8.4, 4.2, 1.6, "#fff6e0", "SmoothPlastic", words({ text = "GAS", tc = "#c8372d", glow = true, both = true, pad = 0.04 }))
	g.ry = HALF_PI
	put("PriceBoard", 32, 18.6, -26, 1, 3.4, 5.6, TL, "Metal", BOTH())
	local pb = put("PriceWords", 32, 18.6, -26, 5.2, 3, 1.1, TL, "Metal", words({ text = "29c", tc = "#fff6e0", glow = true, both = true }))
	pb.ry = HALF_PI
end

-- The drive-in: a great white screen, rows of humps with speaker posts, the snack bar in the middle.
Places.DRIVEIN = { a = 480, b = 116, yaw = HALF_PI }
local function driveIn(out: Out)
	local put = maker(out)
	-- (Its frame: the screen at +v, the rows back from it towards -v.)
	put("DriveInLot", 0, -0.05, 0, 140, 0.2, 170, "#8f8877", "Ground", SOLID())
	local SW, SH, V = 92, 44, 78
	put("ScreenFace", 0, 12 + SH / 2, V, SW, SH, 1.2, "#f6f3ea", "SmoothPlastic", SOLID({ lamp = "#cfdcf2" }))
	put("ScreenEdge", 0, 12 + SH + 0.8, V, SW + 4, 1.6, 2, "#24506b", "Metal", BOTH())
	put("ScreenEdge", 0, 11.2, V, SW + 4, 1.6, 2, "#24506b", "Metal", BOTH())
	for _, s in { -1, 1 } do
		put("ScreenEdge", s * (SW / 2 + 1), 12 + SH / 2, V, 2, SH, 2, "#24506b", "Metal", BOTH())
	end
	for k = 0, 6 do
		local u = -SW / 2 + 4 + k * (SW - 8) / 6
		put("ScreenPost", u, 28, V + 2.2, 1.6, 56, 1.6, "#6b5540", "Wood", BOTH())
		rod(out, "ScreenBrace", { u, 42, V + 3 }, { u, 0, V + 24 }, 1.2, "#6b5540", "Wood", BOTH())
	end
	for r = 0, 4 do
		put("ScreenRail", 0, 14 + r * 9.4, V + 1.4, SW, 1, 0.8, "#6b5540", "Wood", NEAR())
	end
	put("ScreenSkirt", 0, 5.4, V, SW - 8, 10.4, 0.8, "#2f7d8c", "WoodPlanks", SOLID())
	put("ScreenName", 0, 5.4, V - 0.6, 60, 6.4, 0.2, "#2f7d8c", "WoodPlanks", words({ text = "SKYLINE DRIVE-IN", tc = "#fff1c9", glow = true }))
	-- Four rows, each a low hump with a speaker post every 14 studs, and the lines between.
	for r = 0, 3 do
		local v = 44 - r * 28
		for _, s in { -1, 1 } do
			for k = 0, 3 do
				local u = s * (13 + k * 14)
				post(out, "SpeakerPost", u, 0, v + 9, 4.2, 0.4, "#e9e2d0", "Metal", NEAR({ solid = true }))
				for _, e in { -1, 1 } do
					put("Speaker", u + e * 0.62, 3.8, v + 9, 0.7, 1.1, 0.7, "#8b949a", "Metal", NEAR())
					put("SpeakerGrille", u + e * 0.62, 3.8, v + 8.6, 0.5, 0.7, 0.08, "#2b2b2b", "Metal", FINE())
				end
				post(out, "SpeakerLight", u, 4.2, v + 9, 0.4, 0.5, "#ffd890", "Neon", FINE({ lamp = "#ffd890" }))
				put("RowLine", u, 0.08, v, 0.35, 0.1, 16, "#efe9da", "SmoothPlastic", NEAR())
			end
		end
	end
	-- The snack bar, a striped hut with a hatch either side and the projector on its roof.
	local cv = -26
	put("SnackHut", 0, 5.4, cv, 15, 10.8, 13, "#f2d9a0", "WoodPlanks", SOLID())
	put("SnackRoof", 0, 11.2, cv, 19, 0.8, 17, "#c8372d", "Metal", BOTH())
	for k = 0, 8 do
		for _, s in { -1, 1 } do
			put("SnackFringe", -8.4 + k * 2.1, 10.3, cv + s * 8.5, 2.1, 1.2, 0.16, if k % 2 == 0 then "#fff6e0" else "#c8372d", "Fabric", NEAR())
		end
	end
	for _, s in { -1, 1 } do
		local f = cv + s * 6.5 -- (its front this side)
		put("SnackHatch", 0, 6, f + s * 0.05, 9, 4.4, 0.2, "#ffe3b0", "SmoothPlastic", BOTH({ lamp = "#ffd890" }))
		for _, e in { -1, 1 } do
			put("HatchFrame", e * 4.7, 6, f + s * 0.2, 0.5, 5, 0.5, "#c8372d", "Wood", NEAR())
		end
		put("HatchFrame", 0, 8.4, f + s * 0.2, 9.9, 0.5, 0.5, "#c8372d", "Wood", NEAR())
		put("SnackCounter", 0, 3.6, f + s * 0.9, 10.6, 0.4, 2, "#fff6e0", "SmoothPlastic", NEAR({ solid = true }))
		put("CounterEdge", 0, 3.6, f + s * 1.92, 10.7, 0.28, 0.1, "#d5dde2", "Metal", FINE())
		for _, e in { -4.4, 4.4 } do
			put("CounterBracket", e, 3, f + s * 0.6, 0.3, 0.9, 1.2, "#c8372d", "Wood", NEAR())
		end
		-- On it: the popping machine, a row of striped boxes, straws and two soda taps.
		put("PopperBase", -2.7, 4.3, f + s * 0.8, 2.2, 1, 1.4, "#c8372d", "Metal", NEAR())
		put("PopperCorn", -2.7, 5.2, f + s * 0.8, 1.9, 0.8, 1.1, "#fff0b8", "Sand", NEAR())
		put("PopperGlass", -2.7, 5.9, f + s * 0.8, 2.1, 2.2, 1.3, "#e8f4fa", "Glass", NEAR({ t = 0.6 }))
		put("PopperTop", -2.7, 7.2, f + s * 0.8, 2.4, 0.5, 1.6, "#c8372d", "Metal", NEAR())
		post(out, "PopperKettle", -2.7, 6.2, f + s * 0.8, 0.6, 0.8, "#b9c4ca", "Metal", FINE())
		for k = 0, 3 do
			put("CornBox", -0.7 + k * 0.85, 4.3, f + s * 0.9, 0.62, 1, 0.5, if k % 2 == 0 then "#c8372d" else "#fff6e0", "SmoothPlastic", NEAR())
			put("BoxCorn", -0.7 + k * 0.85, 4.88, f + s * 0.9, 0.54, 0.24, 0.42, "#fff0b8", "Sand", FINE())
		end
		put("SodaTower", 3.5, 4.8, f + s * 0.6, 1.8, 2, 0.8, "#d5dde2", "Metal", NEAR())
		for _, e in { -0.4, 0.4 } do
			put("SodaTap", 3.5 + e, 5.1, f + s * 1.15, 0.2, 0.7, 0.3, "#2b2b2b", "Metal", FINE())
			post(out, "SodaCup", 3.5 + e, 3.8, f + s * 1.3, 0.7, 0.5, "#fff6e0", "SmoothPlastic", FINE())
		end
		-- The price list by the hatch, and a poster the other side of it.
		local list = put("PriceList", s * 6.1, 6.1, f + s * 0.12, 2.2, 4.6, 0.2, "#24506b", "Wood", words({ text = "CORN 10c\nSODA 5c\nHOT DOG 15c", tc = "#fff1c9", lod = "near", pad = 0.08 }))
		local bill = put("ShowBill", -s * 6.1, 6.1, f + s * 0.12, 2.2, 3.4, 0.2, "#a83232", "Wood", words({ text = "MOON\nOVER\nVELORA", tc = "#fff1c9", lod = "near", pad = 0.1 }))
		if s > 0 then
			list.ry, bill.ry = math.pi, math.pi
		end
		-- Red bands round its foot.
		put("SnackBand", 0, 1.2, f + s * 0.06, 15.1, 1.4, 0.16, "#c8372d", "WoodPlanks", BOTH())
	end
	for _, e in { -1, 1 } do
		put("SnackBand", e * 7.56, 1.2, cv, 0.16, 1.4, 13.1, "#c8372d", "WoodPlanks", BOTH())
		put("SideShutter", e * 7.6, 6.4, cv, 0.2, 3.6, 5, "#2f7d8c", "Wood", NEAR())
		for k = -1, 1 do
			put("ShutterSlat", e * 7.74, 6.4 + k * 1.1, cv, 0.1, 0.16, 4.6, "#24606c", "Wood", FINE())
		end
	end
	put("SnackSign", 0, 13.6, cv - 7.6, 14, 3, 0.5, "#24506b", "Metal", words({ text = "POPCORN", tc = "#ffe07a", glow = true, both = true }))
	for _, e in { -5, 5 } do
		put("SnackSignLeg", e, 12, cv - 7.6, 0.4, 1.2, 0.4, "#8d979d", "Metal", NEAR())
	end
	put("ProjectorBox", 0, 13.6, cv + 2, 7, 4, 7, "#e6cf98", "WoodPlanks", BOTH())
	put("ProjectorHole", 0, 14, cv + 5.6, 1.6, 1, 0.2, "#ffffff", "Neon", BOTH({ lamp = "#dfe8ff" }))
	-- The fence round it and the ticket hut by the road (the road is at -v... its left).
	for _, s in { -1, 1 } do
		for k = 0, 8 do
			put("LotFence", s * 70, 3, -76 + k * 19, 0.4, 6, 18.6, "#7a8f7a", "WoodPlanks", SOLID())
		end
	end
	put("TicketHut", 40, 4.6, -80, 6, 9.2, 6, "#2f7d8c", "WoodPlanks", SOLID())
	put("TicketRoof", 40, 9.6, -80, 8, 0.8, 8, "#c8372d", "Metal", BOTH())
	put("TicketWindow", 36.9, 5.6, -80, 0.2, 3.4, 3.8, "#ffe3b0", "Glass", NEAR({ lamp = "#ffd890" }))
end

-- Station VLRA: a low rounded building and a lattice mast with red lamps, on its rise.
Places.RADIO = { a = 0, b = -548, yaw = math.pi, y = 0 }
local function radio(out: Out)
	local put = maker(out)
	local CR, TL, RE = "#ead9b6", "#2f7d8c", "#c8372d"
	local Y = 1.4
	rise(out, 14, Y, 46, 72, "#5b8542")
	put("StationDrive", 0, Y - 0.12, -23, 22, 0.5, 20, "#8f8877", "Ground", SOLID())
	put("StationDrive", 0, Y / 2 - 0.12, -46, 22, 0.5, 26.2, "#8f8877", "Ground", SOLID()).rx = -math.atan(Y / 26)
	put("StationDrive", 0, -0.12, -63, 22, 0.5, 9, "#8f8877", "Ground", SOLID())
	-- (Hollow between its round ends, its door open: the studio's in shared/PastClues.)
	put("RadioBlock", 0, Y + 14.6, 8, 50, 2.8, 24, CR, "SmoothPlastic", SOLID())
	put("RadioWall", 0, Y + 6.6, 19.5, 50, 13.2, 1, CR, "SmoothPlastic", SOLID())
	for _, s in { -1, 1 } do
		put("RadioWall", s * 13.9, Y + 6.6, -3.5, 22.2, 13.2, 1, CR, "SmoothPlastic", SOLID())
		put("RadioWall", s * 13, Y + 6.6, 8, 1, 13.2, 22, CR, "SmoothPlastic", SOLID())
	end
	for _, s in { -1, 1 } do
		post(out, "RadioEnd", s * 25, Y, 8, 16, 24, CR, "SmoothPlastic", SOLID())
		for k = 0, 1 do
			post(out, "RadioEndBand", s * 25, Y + 12.4 + k * 1.1, 8, 0.5, 24.5, TL, "SmoothPlastic", BOTH())
		end
		post(out, "RadioEndCap", s * 25, Y + 16, 8, 0.7, 25, TL, "SmoothPlastic", BOTH())
		for k = -1, 1 do
			local u = s * (14 + k * 5.4)
			-- (Office windows with their blinds half down, warm at night.)
			put("RadioWindowFrame", u, Y + 7.6, -4.05, 4.6, 6.6, 0.2, TL, "Metal", NEAR())
			put("RadioWindow", u, Y + 7.6, -4.1, 4, 6, 0.3, "#6f9aa3", "Glass", BOTH({ lamp = "#ffd890", t = 0.05 }))
			local down = 1.6 + ((k + s) % 3) * 0.9
			put("RadioBlind", u, Y + 10.6 - down / 2, -4.27, 3.9, down, 0.06, "#efe6d2", "Fabric", NEAR())
			for r = 1, math.floor(down / 0.4) do
				put("RadioBlindSlat", u, Y + 10.6 - r * 0.4, -4.42, 3.9, 0.05, 0.05, "#c9bda2", "SmoothPlastic", FINE())
			end
			for r = 0, 2 do
				put("RadioBar", u, Y + 5.8 + r * 1.8, -4.3, 4.3, 0.22, 0.2, TL, "Metal", NEAR())
			end
			put("RadioSill", u, Y + 4.3, -4.5, 5, 0.5, 1, TL, "SmoothPlastic", NEAR())
		end
	end
	for k = 0, 1 do
		put("RadioBand", 0, Y + 12.4 + k * 1.1, 8, 50, 0.5, 24.5, TL, "SmoothPlastic", BOTH())
	end
	put("RadioRoof", 0, Y + 16.35, 8, 50, 0.7, 25, TL, "SmoothPlastic", BOTH())
	-- The entrance: a taller tower of three fins and the call sign.
	put("RadioTower", 0, Y + 18, -4, 14, 16, 5, CR, "SmoothPlastic", SOLID())
	for _, s in { -1, 1 } do
		put("RadioTower", s * 4.9, Y + 5, -4, 4.2, 10, 5, CR, "SmoothPlastic", SOLID())
	end
	for i = -1, 1 do
		put("RadioFin", i * 3.4, Y + 24 + (1 - math.abs(i)) * 2, -6.8, 1, 18 + (1 - math.abs(i)) * 4, 1, RE, "SmoothPlastic", BOTH())
	end
	put("RadioSign", 0, Y + 17, -7.6, 16, 6, 0.6, TL, "Metal", words({ text = "VLRA", tc = "#fff1c9", glow = true }))
	Kit.neonFrame(out, 0, Y + 17, -8, 16.6, 6.6, "#ff6a5a", "both")
	for _, s in { -1, 1 } do
		put("RadioDoor", s * 2.62, Y + 5.1, -5, 0.3, 9.6, 2.6, TL, "Wood", BOTH())
		put("RadioDoorGlass", s * 2.42, Y + 6.2, -5, 0.12, 5.6, 1.6, "#ffe3b0", "Glass", NEAR({ lamp = "#ffd890", t = 0.1 }))
		put("RadioDoorTrim", s * 3.05, Y + 5.1, -6.6, 0.6, 10.2, 0.4, TL, "Wood", BOTH())
	end
	put("RadioDoorTrim", 0, Y + 10.2, -6.6, 6.8, 0.5, 0.4, TL, "Wood", BOTH())
	Clues.studio(out)
	-- Round the back: high windows for the record library, the engineers' door under a hood, the
	-- transmitter's louvred cabinet with its pipes up to the mast's feed, a bench for the night shift.
	do
		local V = 20
		put("BackSkirt", 0, Y + 0.9, V + 0.1, 50, 1.8, 0.3, TL, "SmoothPlastic", BOTH())
		for _, u in { -20, -13.5, 13.5, 20 } do
			put("RadioWindowFrame", u, Y + 8.6, V + 0.08, 5, 3.6, 0.2, TL, "Metal", NEAR())
			put("RadioWindow", u, Y + 8.6, V + 0.16, 4.4, 3, 0.2, "#6f9aa3", "Glass", NEAR({ lamp = "#ffd890", t = 0.05 }))
			put("RadioBar", u, Y + 8.6, V + 0.28, 0.2, 3, 0.1, TL, "Metal", FINE())
			put("RadioSill", u, Y + 6.7, V + 0.4, 5.4, 0.4, 0.9, TL, "SmoothPlastic", NEAR())
		end
		put("EngineerDoorFrame", -5, Y + 4.7, V + 0.1, 5.4, 9.4, 0.3, RE, "SmoothPlastic", NEAR())
		put("EngineerDoor", -5, Y + 4.5, V + 0.24, 4.4, 8.6, 0.24, TL, "Wood", NEAR())
		put("EngineerDoorPane", -5, Y + 6.8, V + 0.34, 2, 2, 0.14, "#6f9aa3", "Glass", NEAR({ lamp = "#ffd890", t = 0.05 }))
		put("EngineerDoorKnob", -3.4, Y + 4.4, V + 0.5, 0.35, 0.35, 0.35, "#c9a24a", "Metal", FINE())
		put("EngineerStep", -5, Y + 0.2, V + 1.5, 7, 0.5, 2.8, STONE, "Limestone", SOLID())
		put("EngineerHood", -5, Y + 10.2, V + 1.4, 7.4, 0.5, 3, RE, "Metal", BOTH())
		put("EngineerLamp", -5, Y + 9.8, V + 1.2, 1.4, 0.3, 0.9, "#ffe3b0", "Neon", NEAR({ lamp = "#ffd890" }))
		put("StaffSign", 1.6, Y + 7.6, V + 0.2, 5, 1.7, 0.2, TL, "Metal", words({ text = "ENGINEERS", tc = "#fff1c9", lod = "near" })).ry = math.pi
		put("Transmitter", 5.4, Y + 2.7, V + 1.4, 4.6, 5.4, 2.2, "#8d979d", "Metal", SOLID())
		put("TransmitterTop", 5.4, Y + 5.5, V + 1.4, 5, 0.3, 2.6, "#79848a", "Metal", NEAR())
		for r = 0, 5 do
			put("TransmitterLouvre", 5.4, Y + 1.4 + r * 0.55, V + 2.54, 3.6, 0.22, 0.12, "#5f6a70", "Metal", FINE())
		end
		put("TransmitterLight", 6.9, Y + 4.8, V + 2.54, 0.35, 0.35, 0.12, "#ff4a3a", "Neon", FINE({ lamp = "#ff4a3a" }))
		for _, u in { 4.4, 6.4 } do
			post(out, "FeedPipe", u, Y + 5.5, V + 0.9, 10.6, 0.34, "#79848a", "Metal", NEAR())
		end
	end
	put("RadioCanopy", 0, Y + 11, -9, 14.2, 0.7, 6, RE, "Metal", BOTH())
	put("RadioStep", 0, Y + 0.2, -8.4, 12, 0.5, 4, STONE, "Limestone", SOLID())
	-- The mast.
	local mv, H, B = Clues.MAST.v, Clues.MAST.h, Clues.MAST.foot
	Clues.mast(out)
	for _, e in { { -1, -1 }, { -1, 1 }, { 1, -1 }, { 1, 1 } } do
		put("MastFoot", e[1] * B, Y + 1, mv + e[2] * B, 3, 2.4, 3, "#a79e8d", "Concrete", SOLID())
		rod(out, "MastLeg", { e[1] * B, Y, mv + e[2] * B }, { e[1] * 0.9, Y + H, mv + e[2] * 0.9 }, 0.8, "#c8372d", "Metal", SOLID())
	end
	for k = 0, 11 do
		local y0, y1 = k / 12, (k + 1) / 12
		local r0, r1 = B + (0.9 - B) * y0, B + (0.9 - B) * y1
		local c = if k % 2 == 0 then "#f3efe4" else "#c8372d"
		for i = 0, 3 do
			local a = i * HALF_PI + math.pi / 4
			local a2 = a + HALF_PI
			local q = math.sqrt(2)
			local p0 = { math.sin(a) * r0 * q, Y + y0 * H, mv + math.cos(a) * r0 * q }
			local p1 = { math.sin(a2) * r1 * q, Y + y1 * H, mv + math.cos(a2) * r1 * q }
			local p2 = { math.sin(a2) * r0 * q, Y + y0 * H, mv + math.cos(a2) * r0 * q }
			rod(out, "MastBrace", p0, p1, 0.36, c, "Metal", BOTH())
			rod(out, "MastRing", p0, p2, 0.36, c, "Metal", NEAR())
		end
	end
	post(out, "MastTip", 0, Y + H, mv, 16, 0.4, "#f3efe4", "Metal", BOTH())
	put("MastCap", 0, Y + H, mv, 2.8, 0.6, 2.8, "#c8372d", "Metal", BOTH())
	box(out, "MastLamp", "Ball", 0, Y + H + 16, mv, 1.8, 1.8, 1.8, "#ff4a3a", "Neon", BOTH({ lamp = "#ff4a3a" }))
	for _, h in { 0.34, 0.67 } do -- (on its legs, a pair a level)
		local o = B + (0.9 - B) * h
		for _, e in { -1, 1 } do
			box(out, "MastLamp", "Ball", e * o, Y + H * h, mv + e * o, 1.8, 1.8, 1.8, "#ff4a3a", "Neon", BOTH({ lamp = "#ff4a3a" }))
		end
	end
end

-- The Steele house on its knoll: white columns, a slate roof, dark windows but one.
Places.MANSION = { a = -600, b = -360, yaw = math.pi, y = 0 }
local function mansion(out: Out)
	local put = maker(out)
	local WA, TR, RO, DK = "#b9a58c", "#efe6d4", "#3f454d", "#2a2f38"
	local Y = 3.4
	rise(out, 20, Y, 56, 98, "#5b8542")
	-- (How high the ground is down the middle, for what runs along the drive.)
	local function at(v: number): number
		return math.clamp((78 + v) / 42, 0, 1) * Y
	end
	local W, D, H = 74, 34, 30
	-- (Hollow, its kitchen door open at the back: the rooms and the garden are in shared/PastManor.)
	Manor.shell(out, WA, TR)
	Manor.rooms(out)
	put("SteeleFoot", 0, Y + 1.2, D / 2, W + 1.4, 2.4, D + 1.4, TR, "Limestone", SOLID())
	put("SteeleEave", 0, Y + H + 0.4, D / 2, W + 4, 1.2, D + 4, TR, "Limestone", BOTH())
	-- A steep hipped roof, a flat deck with an iron rail on top.
	for _, s in { -1, 1 } do
		local r = put("SteeleRoof", 0, Y + H + 7, D / 2 + s * 12.2, W - 10, 0.9, 18, RO, "RoofShingles", BOTH())
		r.rx = s * 0.8
		local g = put("SteeleHip", s * 33, Y + H + 7, D / 2, 18, 0.9, 24, RO, "RoofShingles", BOTH())
		g.rz = -s * 0.8
	end
	put("AtticBlock", 0, Y + H + 6, D / 2, W - 20, 11.6, D - 16, RO, "RoofShingles", BOTH())
	put("RoofDeck", 0, Y + H + 12.8, D / 2, W - 18, 0.8, 14, DK, "Slate", BOTH())
	for k = 0, 14 do
		for _, s in { -1, 1 } do
			post(out, "RoofIron", -27 + k * 54 / 14, Y + H + 13, D / 2 + s * 6.6, 2.4, 0.25, DK, "Metal", NEAR())
		end
	end
	for _, s in { -1, 1 } do
		put("RoofRail", 0, Y + H + 15.2, D / 2 + s * 6.6, 54, 0.25, 0.25, DK, "Metal", NEAR())
		put("SteeleChimney", s * 30, Y + H + 11, D / 2, 4.4, 20, 4.4, "#8f6a55", "Brick", BOTH())
		put("ChimneyCap", s * 30, Y + H + 21.2, D / 2, 5.4, 0.9, 5.4, TR, "Limestone", BOTH())
	end
	for i = 0, 6 do
		local u = -30.6 + i * 10.2
		if i ~= 3 then
			Kit.sash(out, u, Y + 8.6, 0, -1, 4.6, 9, TR, "key", 900 + i)
		end
		-- (Under the portico, shorter ones: clear of its beam.)
		local porch = i >= 2 and i <= 4
		Kit.sash(out, u, if porch then Y + 21.2 else Y + 22.4, 0, -1, 4.6, if porch then 6.6 else 8, TR, "flat", 910 + i)
		Kit.sash(out, u, Y + 22.4, D, 1, 4.6, 8, TR, "flat", 920 + i)
		if i ~= 1 then -- (the kitchen door)
			Kit.sash(out, u, Y + 8.6, D, 1, 4.6, 9, TR, "flat", 930 + i)
		end
	end
	-- (Someone's up late: the study's lamp.)
	put("StudyLight", 30.6, Y + 22.4, -0.1, 4.4, 7.8, 0.1, "#ffd890", "Glass", BOTH({ lamp = "#ffcf7a" }))
	-- The portico.
	put("PorticoFloor", 0, Y + 1, -5, 30, 2, 11, TR, "Marble", SOLID())
	for k = 0, 2 do
		put("PorticoStep", 0, Y + 0.8 - k * 0.45, -11.2 - k * 1.3, 18, 0.5, 1.5, TR, "Marble", SOLID())
	end
	for _, u in { -13, -5.4, 5.4, 13 } do
		put("ColumnFoot", u, Y + 2.4, -8.6, 3, 0.9, 3, TR, "Marble", NEAR())
		post(out, "Column", u, Y + 2, -8.6, 24, 2.2, "#f7f1e4", "Marble", SOLID())
		put("ColumnHead", u, Y + 26, -8.6, 3.2, 1, 3.2, TR, "Marble", BOTH())
	end
	put("PorticoBeam", 0, Y + 27.6, -5, 32, 2.6, 11, TR, "Limestone", BOTH())
	for _, s in { -1, 1 } do
		local g = box(out, "PorticoGable", "Wedge", s * 8, Y + 32, -5, 10, 6.4, 16, TR, "Limestone", BOTH())
		g.ry = -s * HALF_PI
	end
	local crest = box(out, "CrestDisc", "Cylinder", 0, Y + 31.4, -10.2, 0.5, 4.2, 4.2, "#c9a24a", "Metal", BOTH())
	crest.ry = HALF_PI
	put("CrestLetter", 0, Y + 31.4, -10.5, 2.8, 2.8, 0.1, "#c9a24a", "Metal", words({ text = "S", tc = "#2a2f38", lod = "near", pad = 0.02 }))
	put("SteeleDoor", 0, Y + 8, -0.2, 7, 12, 0.5, "#4a2320", "Wood", BOTH())
	for _, s in { -1, 1 } do
		put("DoorPanel", s * 1.6, Y + 5.2, -0.5, 2.2, 3.6, 0.14, "#5f2e29", "Wood", NEAR())
		put("DoorPanel", s * 1.6, Y + 10.2, -0.5, 2.2, 5, 0.14, "#5f2e29", "Wood", NEAR())
		box(out, "DoorLion", "Ball", s * 0.6, Y + 7.4, -0.7, 0.6, 0.6, 0.6, "#c9a24a", "Metal", NEAR())
		rod(out, "LanternArm", { s * 5.6, Y + 10.4, 0 }, { s * 5.6, Y + 10.4, -1.2 }, 0.24, DK, "Metal", NEAR())
		box(out, "PorchLantern", "Ball", s * 5.6, Y + 10, -1.2, 1.2, 1.2, 1.2, "#fff1cf", "Neon", NEAR({ lamp = "#ffdf9e" }))
		-- Clipped box trees in urns, a stone lion's plinth each side of the steps.
		post(out, "Urn", s * 11.4, Y - 0.4, -14.6, 2.4, 2.4, TR, "Marble", NEAR({ solid = true }))
		for k = 0, 2 do
			box(out, "BoxTree", "Ball", s * 11.4, Y + 3.2 + k * 2, -14.6, 3.2 - k * 0.8, 3.2 - k * 0.8, 3.2 - k * 0.8, "#3f6b35", "Grass", NEAR())
		end
	end
	-- The drive, the hedges and the gates.
	put("SteeleDrive", 0, Y - 0.12, -25, 14, 0.5, 24, "#b3a68c", "Pebble", SOLID())
	put("SteeleDrive", 0, Y / 2 - 0.12, -57, 14, 0.5, 42.3, "#b3a68c", "Pebble", SOLID()).rx = -math.atan(Y / 42)
	put("SteeleDrive", 0, -0.12, -91, 14, 0.5, 27, "#b3a68c", "Pebble", SOLID())
	for _, s in { -1, 1 } do
		for k = 0, 5 do
			local v = -26 - k * 13
			local h = put("Hedge", s * 10.5, at(v) + 1.6, v, 3, 4, 13.2, "#3f6b35", "Grass", SOLID())
			h.rx = -math.atan((at(v + 6) - at(v - 6)) / 12)
		end
		put("GatePier", s * 10, 5, -100, 4, 12, 4, WA, "Brick", SOLID())
		put("GatePierCap", s * 10, 11.4, -100, 5, 0.9, 5, TR, "Limestone", BOTH())
		box(out, "GateBall", "Ball", s * 10, 13.2, -100, 2.8, 2.8, 2.8, TR, "Limestone", BOTH())
		for k = 0, 7 do
			-- (The gates stand open.)
			post(out, "GateBar", s * 8, -0.1, -100 - 0.6 - k * 1, 8.4 + math.sin(k / 7 * math.pi) * 1.4, 0.25, DK, "Metal", NEAR())
		end
		for _, y in { 1.4, 7.4 } do
			put("GateRail", s * 8, y, -104, 0.3, 0.4, 8, DK, "Metal", NEAR())
		end
		for j = 0, 3 do
			put("WallRun", s * (12 + 11 + j * 22), 3, -100, 21.96, 6.4, 1.6, WA, "Brick", SOLID())
			put("WallCap", s * (12 + 11 + j * 22), 6.4, -100, 22, 0.6, 2.4, TR, "Limestone", BOTH())
		end
	end
	put("GateName", 10, 7, -102.2, 3.4, 1.6, 0.3, "#c9a24a", "Metal", words({ text = "STEELE", tc = "#2a2f38", lod = "near" }))
end

-- The shut cannery out east: two long brick sheds, a chimney, a loading dock and a faded name.
Places.CANNERY = { a = 590, b = 330, yaw = 0, y = 0 }
local function cannery(out: Out)
	local put = maker(out)
	local BR, TR, TIN = "#7f4a3c", "#bfb39a", "#6f7a78"
	put("CanneryYard", 0, -0.05, 10, 190, 0.24, 130, "#8f8877", "Ground", SOLID())
	for i = 0, 1 do
		local c = -34 + i * 58
		local W, D, H = 56, 76, 26
		if i == 0 then
			put("ShedBlock", c, H / 2, 40, W, H, D, BR, "Brick", SOLID())
		else
			Cannery.shed(out, BR, TR) -- (hollow, with its own doors: shared/PastCannery)
		end
		for _, s in { -1, 1 } do
			local r = put("ShedRoof", c + s * 14.6, H + 5.6, 40, 31.6, 0.8, D + 3, TIN, "CorrodedMetal", BOTH())
			r.rz = -s * 0.4
			for _, v in { 2.4, D + 1.6 } do
				local g = box(out, "ShedGable", "Wedge", c + s * W / 4, H + 5.6, v, 1, 11.4, W / 2, BR, "Brick", BOTH())
				g.ry = -s * HALF_PI
			end
			for k = 0, 4 do
				put("ShedButtress", c + s * (W / 2 + 0.4), H / 2, 8 + k * 16, 1.4, H, 2.4, BR, "Brick", NEAR())
			end
		end
		put("ShedRidge", c, H + 11.6, 40, 3, 0.8, D + 3, TIN, "CorrodedMetal", BOTH())
		-- Tall windows, half of them boarded, broken panes in the rest.
		for k = 0, 3 do
			local u = c - 20 + k * 13.4
			if not (k == 1 or k == 2) then -- (the doors)
				put("ShedWindow", u, 15, 1.9, 7, 12, 0.3, "#4f5f66", "Glass", BOTH({ t = 0.05 }))
				for r = 0, 3 do
					put("ShedBar", u, 10.4 + r * 3, 1.7, 7, 0.24, 0.24, TR, "Metal", NEAR())
				end
				for q = 0, 2 do
					put("ShedBar", u - 1.8 + q * 1.8, 15, 1.7, 0.24, 12, 0.24, TR, "Metal", NEAR())
				end
				put("ShedSill", u, 8.7, 1.5, 8, 0.6, 1.2, TR, "Limestone", NEAR())
				put("ShedLintel", u, 21.6, 1.7, 8.4, 1.2, 0.8, TR, "Limestone", NEAR())
				if (k + i) % 2 == 0 then
					for q = 0, 2 do
						local b = put("WindowBoard", u, 11 + q * 3.4, 1.35, 8, 1.3, 0.3, "#8a6a48", "WoodPlanks", NEAR())
						b.rz = ({ 0.12, -0.08, 0.16 })[q + 1]
					end
				end
			end
		end
	end
	-- The loading dock and its sliding door, a chain across it.
	put("Dock", -34, 1.9, -3, 40, 3.8, 9, "#8f8a80", "Concrete", SOLID())
	put("DockEdge", -34, 3.7, -7.5, 40, 0.5, 0.4, "#d9a520", "Metal", NEAR())
	put("DockDoor", -34, 10, 1.5, 22, 13, 0.8, "#4f6b66", "WoodPlanks", SOLID())
	for _, s in { -1, 1 } do
		local x = put("DoorBrace", -34 + s * 5.5, 10, 1, 1, 15.6, 0.3, "#3f5652", "Wood", NEAR())
		x.rz = s * 0.72
	end
	put("DoorTrack", -34, 17, 1, 40, 0.6, 0.8, IRON, "Metal", NEAR())
	put("DoorChain", -34, 9, 0.7, 7, 0.35, 0.35, "#8b949a", "Metal", NEAR())
	put("DoorLock", -34, 8.4, 0.6, 1.2, 1.4, 0.5, "#d9a520", "Metal", NEAR())
	put("DockCanopy", -34, 18.4, -3, 42, 0.5, 11, TIN, "CorrodedMetal", BOTH()).rx = -0.14
	for k = 0, 3 do
		post(out, "DockPost", -52 + k * 12, 3.8, -7, 14, 0.7, "#5a4a3a", "Wood", BOTH())
	end
	local steps = 4
	for k = 0, steps - 1 do
		put("DockStep", -12.4 + k * 1.2, (3.8 - k * 0.95) / 2, -3, 1.3, 3.8 - k * 0.95, 6, "#8f8a80", "Concrete", SOLID())
	end
	put("CannerySign", -5, 24, 1.4, 46, 5.4, 0.3, "#5f372d", "Brick", words({ text = "SILVER FIN CANNERY", tc = "#d8c9a6", pad = 0.08 }))
	-- The stack, banded with iron.
	for k = 0, 5 do
		post(out, "Stack", 66, k * 12, 40, 12.05, 10 - k * 0.8, BR, "Brick", SOLID())
		post(out, "StackBand", 66, 11.4 + k * 12, 40, 0.7, 10.3 - k * 0.8, IRON, "Metal", NEAR())
	end
	post(out, "StackLip", 66, 72, 40, 1.4, 7.4, TR, "Limestone", BOTH())
	-- Crates, barrels and a lone lamp by the dock.
	Props.crates(out, -58, 0, -6, 5, 3)
	Props.crates(out, 6, 0, -5, 4, 8)
	for k = 0, 3 do
		Props.barrel(out, 44 + k * 2.6, 0, -4 - (k % 2) * 1.6, "#5f6f6a")
	end
	post(out, "YardPole", -62, 0, -14, 22, 0.7, "#5a4a3a", "Wood", SOLID())
	rod(out, "YardArm", { -62, 21, -14 }, { -57, 22, -14 }, 0.3, IRON, "Metal", NEAR())
	post(out, "YardShade", -57, 20.8, -14, 0.8, 2.6, IRON, "Metal", NEAR())
	box(out, "YardBulb", "Ball", -57, 20.6, -14, 1.2, 1.2, 1.2, "#fff1cf", "Neon", BOTH({ lamp = "#ffdf9e", light = { range = 40, brightness = 0.8, colour = "#ffdca0" } }))
end

-- The barn on the way into town, where a time traveller's own car is left to cool: red boards, a
-- gambrel roof, its doors wide open to the road.
Places.BARN = { a = -560, b = -46, yaw = math.pi, w = 40, d = 46 }
local function barn(out: Out)
	local put = maker(out)
	local RE, WH, RO = "#9c3a2e", "#f3ece0", "#5d5a58"
	local W, D, H = 40, 46, 15
	put("BarnFloor", 0, 0.05, D / 2, W - 0.1, 0.3, D - 0.1, "#8a6f4f", "WoodPlanks", SOLID())
	put("BarnApron", 0, 0.02, -11, 20, 0.2, 24, "#a08e6f", "Ground", SOLID())
	for _, s in { -1, 1 } do
		put("BarnSide", s * (W / 2 - 0.4), H / 2, D / 2, 0.8, H, D, RE, "WoodPlanks", SOLID())
		put("BarnFront", s * 15, H / 2, 0.4, 10, H, 0.8, RE, "WoodPlanks", SOLID())
		put("BarnCorner", s * (W / 2 - 0.3), H / 2, -0.1, 1.2, H, 0.5, WH, "Wood", NEAR())
		put("BarnDoorTrim", s * 10.2, H / 2, -0.1, 0.9, H, 0.5, WH, "Wood", BOTH())
		-- (The doors slid back along the front.)
		put("BarnDoor", s * 15.2, 7, -0.6, 9.6, 13.6, 0.5, shade(RE, 0.85), "WoodPlanks", BOTH())
		for _, y in { 0.7, 13.3 } do
			put("BarnDoorRail", s * 15.2, y, -0.95, 9.6, 0.9, 0.25, WH, "Wood", NEAR())
		end
		for _, e in { -4.4, 4.4 } do
			put("BarnDoorRail", s * 15.2 + e, 7, -0.95, 0.9, 13.6, 0.25, WH, "Wood", NEAR())
		end
		for _, q in { -1, 1 } do
			local x = put("BarnDoorCross", s * 15.2, 7, -0.92, 0.8, 14.6, 0.2, WH, "Wood", NEAR())
			x.rz = q * 0.6
		end
		-- The gambrel's two slopes a side.
		local lo = put("BarnRoof", s * 17.2, H + 4.6, D / 2, 0.8, 12.4, D + 4, RO, "RoofShingles", BOTH())
		lo.rz = s * 0.62
		local hi = put("BarnRoof", s * 6.9, H + 12, D / 2, 14.8, 0.8, D + 4, RO, "RoofShingles", BOTH())
		hi.rz = -s * 0.36
		for _, v in { 0.4, D - 0.4 } do
			put("BarnGable", s * 6.2, H + 4.7, v, 12.6, 9.4, 0.8, RE, "WoodPlanks", BOTH())
			local g = box(out, "BarnGable", "Wedge", s * 16.1, H + 4.7, v, 0.8, 9.4, 7.4, RE, "WoodPlanks", BOTH())
			g.ry = -s * HALF_PI
			local g2 = box(out, "BarnGable", "Wedge", s * 6.3, H + 11.9, v, 0.8, 5, 12.6, RE, "WoodPlanks", BOTH())
			g2.ry = -s * HALF_PI
		end
	end
	put("BarnBack", 0, H / 2, D - 0.4, W, H, 0.8, RE, "WoodPlanks", SOLID())
	put("BarnHead", 0, H - 0.6, 0.2, 20.4, 1.4, 1, WH, "Wood", BOTH())
	put("BarnTrack", 0, 14.2, -0.7, 39, 0.5, 0.5, IRON, "Metal", NEAR())
	put("Hayloft", 0, H + 5, -0.1, 6, 6, 0.3, "#3a2a22", "WoodPlanks", BOTH())
	for _, s in { -1, 1 } do
		put("LoftTrim", s * 3.2, H + 5, -0.25, 0.6, 6.8, 0.4, WH, "Wood", NEAR())
		put("LoftTrim", 0, H + 5 + s * 3.2, -0.25, 7, 0.6, 0.4, WH, "Wood", NEAR())
	end
	put("LoftBeam", 0, H + 10, -3, 0.8, 0.8, 7, "#6b4a30", "Wood", BOTH())
	-- Inside: posts, hay, a workbench and a lantern.
	for _, s in { -1, 1 } do
		for k = 0, 2 do
			put("BarnPost", s * 12, H / 2, 8 + k * 15, 0.9, H, 0.9, "#6b4a30", "Wood", SOLID())
		end
	end
	for k = 0, 6 do
		put("HayBale", 16 - (k % 2) * 0.4, 1.4 + math.floor(k / 3) * 2.4, 14 + (k % 3) * 5, 3.6, 2.4, 4.6, "#d9b45a", "Fabric", SOLID())
	end
	put("BarnBench", -16.6, 3.2, 26, 4, 0.5, 12, "#8a6a48", "Wood", SOLID())
	for _, v in { 21, 31 } do
		put("BenchLeg", -16.6, 1.5, v, 3.4, 3, 0.6, "#6b4a30", "Wood", NEAR())
	end
	put("BarnTie", 0, H + 4, 20, 34, 0.9, 0.9, "#6b4a30", "Wood", NEAR())
	post(out, "BarnLampCord", 0, 14, 20, 5, 0.12, "#2b2b2b", "SmoothPlastic", NEAR())
	post(out, "BarnShade", 0, 13.2, 20, 0.9, 2.8, IRON, "Metal", NEAR())
	box(out, "BarnBulb", "Ball", 0, 12.9, 20, 1.2, 1.2, 1.2, "#fff1cf", "Neon", NEAR({ lamp = "#ffdf9e", light = { range = 34, brightness = 0.9, colour = "#ffdca0" } }))
end

-- The town's water tower, its name round the tank.
Places.TOWER = { a = -380, b = -112 }
local function waterTower(out: Out)
	local put = maker(out)
	local WH, BL = "#dfe4dc", "#2f7d8c"
	local H, B, T = 74, 15, 10
	for i = 0, 5 do
		local a = i / 6 * math.pi * 2
		put("TowerFoot", math.sin(a) * B, 0.8, math.cos(a) * B, 3, 1.8, 3, "#a79e8d", "Concrete", SOLID())
		rod(out, "TowerLeg", { math.sin(a) * B, 0, math.cos(a) * B }, { math.sin(a) * T, H, math.cos(a) * T }, 1.1, WH, "Metal", SOLID())
		local a2 = (i + 1) / 6 * math.pi * 2
		for k = 0, 2 do
			local y0, y1 = k * H / 3, (k + 1) * H / 3
			local r0, r1 = B + (T - B) * k / 3, B + (T - B) * (k + 1) / 3
			rod(out, "TowerTie", { math.sin(a) * r0, y0, math.cos(a) * r0 }, { math.sin(a2) * r1, y1, math.cos(a2) * r1 }, 0.3, WH, "Metal", NEAR())
			rod(out, "TowerTie", { math.sin(a2) * r0, y0, math.cos(a2) * r0 }, { math.sin(a) * r1, y1, math.cos(a) * r1 }, 0.3, WH, "Metal", NEAR())
			rod(out, "TowerRing", { math.sin(a) * r1, y1, math.cos(a) * r1 }, { math.sin(a2) * r1, y1, math.cos(a2) * r1 }, 0.5, WH, "Metal", BOTH())
		end
	end
	post(out, "TowerPipe", 0, 0, 0, H, 2.6, WH, "Metal", BOTH())
	post(out, "TowerTank", 0, H, 0, 20, 30, WH, "Metal", SOLID())
	box(out, "TankBowl", "Ball", 0, H + 0.4, 0, 29.6, 12, 29.6, WH, "Metal", BOTH())
	box(out, "TankDome", "Ball", 0, H + 20, 0, 30.6, 14, 30.6, BL, "Metal", BOTH())
	post(out, "TankBand", 0, H + 1, 0, 0.8, 30.6, BL, "Metal", BOTH())
	post(out, "TankWalk", 0, H + 0.2, 0, 0.5, 36, "#8b949a", "Metal", BOTH())
	for k = 0, 23 do
		local a = k / 24 * math.pi * 2
		post(out, "WalkPost", math.sin(a) * 17.7, H + 0.6, math.cos(a) * 17.7, 3.4, 0.24, WH, "Metal", NEAR())
		local a2 = (k + 1) / 24 * math.pi * 2
		rod(out, "WalkRail", { math.sin(a) * 17.7, H + 4, math.cos(a) * 17.7 }, { math.sin(a2) * 17.7, H + 4, math.cos(a2) * 17.7 }, 0.24, WH, "Metal", NEAR())
	end
	post(out, "TankFinial", 0, H + 26, 0, 5, 0.6, BL, "Metal", BOTH())
	box(out, "TankLamp", "Ball", 0, H + 31.6, 0, 1.6, 1.6, 1.6, "#ff4a3a", "Neon", BOTH({ lamp = "#ff4a3a" }))
	-- (The letters follow the tank round, on the two sides seen from the roads.)
	for _, face in { math.pi * 0.25, math.pi * 1.25 } do
		local word = "VELORA"
		for k = 1, #word do
			local a = face - (k - (#word + 1) / 2) * -0.3
			local p = put("TankLetter", math.sin(a) * 15.02, H + 10.4, math.cos(a) * 15.02, 4.6, 7.4, 0.12, WH, "Metal", words({ text = string.sub(word, k, k), tc = "#2f7d8c", pad = 0 }))
			p.ry = a + math.pi
		end
	end
end

-- The sign that greets you at the edge of town.
Places.WELCOME = { a = -452, b = 33, yaw = HALF_PI }
local function welcome(out: Out)
	local put = maker(out)
	for _, s in { -1, 1 } do
		put("WelcomePost", s * 10.4, 6, 0, 1.6, 12, 1.6, STONE, "Limestone", SOLID())
		put("WelcomeCap", s * 10.4, 12.4, 0, 2.4, 0.8, 2.4, "#2f5a50", "Wood", BOTH())
		box(out, "WelcomeLamp", "Ball", s * 10.4, 13.7, 0, 1.6, 1.6, 1.6, "#fff4d6", "Neon", BOTH({ lamp = "#ffdf9e" }))
	end
	put("WelcomeBoard", 0, 7.8, 0, 19, 7.4, 0.8, "#2f5a50", "Wood", words({ text = "WELCOME TO\nVELORA", tc = "#fff1c9", glow = true, both = true, pad = 0.12 }))
	put("WelcomeBoardTop", 0, 11.9, 0, 19.2, 0.6, 1.3, "#d9b45a", "Metal", BOTH())
	put("WelcomeBoardFoot", 0, 3.8, 0, 19.2, 0.6, 1.3, "#d9b45a", "Metal", BOTH())
	put("WelcomeYear", 0, 2.4, 0, 12, 1.8, 0.5, "#24302c", "Wood", words({ text = "POPULATION 8,214", tc = "#fff1c9", both = true, lod = "near" }))
	for f = 0, 13 do
		box(out, "Bloom", "Ball", -9 + f * 1.38, 0.9 + (f % 2) * 0.3, -1.6 + (f % 3) * 0.3, 1, 1, 1, ({ "#e5484d", "#f7f1e1", "#f2b632" })[f % 3 + 1], "SmoothPlastic", NEAR())
		box(out, "Leaf", "Ball", -9 + f * 1.38, 0.4, -1.5, 1.6, 1, 1.4, "#4a7a3a", "Grass", NEAR())
	end
end

-- The road home at the other end of town (shared/PastTrip.GATE): an arch over the road like the
-- welcome's, its board lit, and the ring of light under it (client/Past).
Places.GATE = { a = 712, b = 0, yaw = HALF_PI }
local function gate(out: Out)
	local put = maker(out)
	for _, s in { -1, 1 } do
		put("GateFoot", s * 25, 1.4, 0, 5, 2.8, 5, STONE, "Limestone", SOLID())
		put("GatePost", s * 25, 18, 0, 3, 32, 3, STONE, "Limestone", SOLID())
		put("GateCap", s * 25, 34.4, 0, 4.4, 1, 4.4, "#2f5a50", "Wood", BOTH())
		box(out, "GateLamp", "Ball", s * 25, 36.4, 0, 2.6, 2.6, 2.6, "#fff4d6", "Neon", BOTH({ lamp = "#ffdf9e" }))
		for _, y in { 8, 16, 24 } do
			put("GateBand", s * 25, y, 0, 3.4, 0.5, 3.4, "#d9b45a", "Metal", NEAR())
		end
	end
	put("GateBoard", 0, 38, 0, 46, 7, 1, "#2f5a50", "Wood", words({ text = "BACK TO TODAY", tc = "#fff1c9", glow = true, both = true, pad = 0.12 }))
	put("GateBeam", 0, 33.6, 0, 47, 1, 1.8, "#d9b45a", "Metal", BOTH())
	put("GateBoardTop", 0, 41.8, 0, 46.4, 0.7, 1.6, "#d9b45a", "Metal", BOTH())
	for _, v in { -0.95, 0.95 } do
		Kit.bulbs(out, { -22, 42.6, v }, { 22, 42.6, v }, 2.2, "#ffdf9e", 0.7)
	end
end

-- ---- Everything ---------------------------------------------------------------------------------

type AddSpot = (string, number, number, number, number?, () -> Out, number?) -> any
function Places.spots(spot: AddSpot)
	local function place(kind: string, at: { [string]: number }, close: number, draw: (Out) -> (), y: number?): any
		local s = spot(kind, at.a, at.b, at.yaw or 0, close, function()
			local out: Out = {}
			draw(out)
			return out
		end, y)
		s.wide = true
		s.tag = `past:{kind}` -- (client/Past shows the drive-in's film on its screen.)
		return s
	end
	for _, su in { -1, 1 } do
		for _, sv in { -1, 1 } do
			spot("corner", su * 70, sv * 70, 0, 200, function()
				local out: Out = {}
				corner(out, su, sv)
				return out
			end)
		end
	end
	place("quill", Places.QUILL, 260, quill, WALK)
	place("diner", Places.DINER, 260, diner, WALK).version = Marks.version
	place("neonstand", Places.NEON, 200, neonStand, WALK).version = Marks.version
	place("sapling", Places.SAPLING, 200, sapling).version = Marks.version
	place("cement", Places.CEMENT, 200, cement).version = Marks.version
	place("bijou", Places.BIJOU, 280, bijou, WALK)
	place("exchange", Places.EXCHANGE, 250, exchange, WALK)
	place("herald", Places.HERALD, 250, herald, WALK)
	place("gas", Places.GAS, 250, gas)
	place("drivein", Places.DRIVEIN, 260, driveIn)
	place("radio", Places.RADIO, 280, radio)
	place("mansion", Places.MANSION, 280, mansion)
	place("cannery", Places.CANNERY, 260, cannery)
	place("barn", Places.BARN, 230, barn)
	place("tower", Places.TOWER, 260, waterTower)
	place("welcome", Places.WELCOME, 220, welcome)
	place("gate", Places.GATE, 260, gate)
end

-- ---- Where the clues are (shared/PastCase, shared/PastClues) --------------------------------------

local CLUE_IN = { dottie = "QUILL", marks = "QUILL", stand = "QUILL", reel = "BIJOU", darkroom = "HERALD", switchboard = "EXCHANGE", jukebox = "DINER", slips = "DINER", aerial = "RADIO", tape = "RADIO", lou = "RADIO", land = "RADIO", safe = "MANSION", gate = "CANNERY", tomorrow = "CANNERY" }
-- A point { u, y, v } of a place's frame in the town's: a, b, y over the road.
function Places.point(place: any, p: { number }): (number, number, number)
	local c, s = math.cos(place.yaw), math.sin(place.yaw)
	return place.a + p[1] * c + p[3] * s, place.b - p[1] * s + p[3] * c, p[2] + (place.y or WALK)
end
-- (Out in the streets: Steele's gates, where the race in the Tomorrow ends, the show's stage, and
-- where she waits on Main Street to go home. The stage's is beside the banner's tower, not behind
-- it. a, b, y.)
local CLUE_AT: { [string]: { number } } = { gates = { -598, -254, 0 }, square = { -5, -82, 0 }, stage = { 6.5, 14, WALK }, start = { 82, 5, 0 }, neon = { Places.NEON.a, Places.NEON.b - 2, WALK }, sapling = { Places.SAPLING.a, Places.SAPLING.b, 0.55 }, cement = { Places.CEMENT.a, Places.CEMENT.b, 0.55 } }
Places.CLUE_ROOMS = CLUE_IN
function Places.clue(what: string): (number?, number?, number?)
	local at = CLUE_AT[what]
	if at then
		return at[1], at[2], at[3]
	end
	local name, p = CLUE_IN[what], Clues.SPOTS[what]
	if not name or not p then
		return nil
	end
	return Places.point((Places :: any)[name], p)
end

return Places
