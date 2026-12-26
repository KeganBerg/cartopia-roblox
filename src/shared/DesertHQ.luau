--!strict
-- Rally HQ (desert step 3 of Kegan's approved plan, 2026-12-25): the canyon rally's garage beside
-- Mesa Sprint's start line, at the Mesa Road's end. Two open bays you can drive into: in one the
-- Dust Devil stands on a plinth, the very car that Gold on every stage wins (client/DesertHQ puts
-- the real one there), with what it takes on the wall behind; the other is the workshop, with the
-- course map on its back wall, each stage in its own colour.
--
-- Its frame: a = along the front (+u, the desert's), y up from the floor, b = back from the front
-- (+v); the front faces -b, the start line. Plain arithmetic, so the tests and preview tools can
-- use it.

local function shared(name: string): any
	local env = (getfenv(1) :: any)
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end

local Desert = shared("Desert")
local Kit = shared("IslandKit")
local Rally = shared("DesertRally")

type Piece = { [string]: any }

local HQ = {}

local PAD = Desert.PADS.hq
HQ.U, HQ.V = PAD.u, PAD.v + 4 -- its middle
HQ.W, HQ.D, HQ.H = 60, 34, 16
HQ.YAW = math.pi / 4 -- its +a along +u, its +b along +v
local FLOOR = Desert.PAD_Y + 0.3
-- The Dust Devil's plinth: its middle, top and radius, and the way the car's nose points (round
-- from straight out of the front).
HQ.PLINTH = { a = 15, b = -2, top = 1.1, r = 11, turn = 0.6 }

-- Where a point of the frame is in the world.
function HQ.world(a: number, y: number, b: number): (number, number, number)
	local x, z = Desert.toWorld(HQ.U + a, HQ.V + b)
	return x, FLOOR + y, z
end

local HALF_PI = math.pi / 2
local CREAM, RED, RUST, DARK, STEEL, STEEL_DARK = "#efe3c8", "#c8391f", "#8a4a2a", "#2a2622", "#9aa0a3", "#5c6468"
local CONCRETE, GOLD, WOOD = "#b9b0a2", "#ffc531", "#9a6b3f"
local box, post, span = Kit.box, Kit.post, Kit.span
local W, D, H = HQ.W, HQ.D, HQ.H
local F, B = -D / 2, D / 2 -- its front and back

-- A drive-in bay's opening: its middle and half width.
local BAYS = { { a = -15, half = 11.5 }, { a = 15, half = 11.5 } }
local DOOR_H = 12.4

local function shell(out: { Piece })
	-- The forecourt and the floor inside, with a painted border and the bays' lines.
	box(out, "HqSlab", "Block", 0, -0.75, -9, W + 10, 1.5, D + 26, CONCRETE, "Concrete", { lod = "both", solid = true })
	for _, x in { -20, 0, 20 } do
		box(out, "SlabJoint", "Block", x, 0.01, F - 11, 0.18, 0.04, 20, "#8f877a", "Concrete", { lod = "fine" })
	end
	box(out, "HqFloor", "Block", 0, 0.03, 0, W - 2, 0.1, D - 2, "#6d7276", "SmoothPlastic", { lod = "near" })
	for _, bay in BAYS do
		for _, s in { -1, 1 } do
			box(out, "BayLine", "Block", bay.a + s * 10, 0.07, -2, 0.4, 0.08, D - 8, GOLD, "SmoothPlastic", { lod = "fine" })
		end
	end
	-- The back and side walls: ribbed cream sheet over a concrete footing, a red band and rails.
	local wall = "CorrodedMetal"
	local function sheet(n: string, a: number, b: number, w: number, d: number)
		box(out, n, "Block", a, H / 2, b, w, H, d, CREAM, "Metal", { lod = "both", solid = true })
	end
	sheet("HqWall", 0, B - 0.4, W, 0.8)
	for _, s in { -1, 1 } do
		sheet("HqWall", s * (W / 2 - 0.4), -0.4, 0.8, D - 0.8)
		box(out, "HqFooting", "Block", s * (W / 2 + 0.12), 0.9, 0, 0.5, 1.8, D + 0.4, CONCRETE, "Concrete", { lod = "near" })
		box(out, "HqBand", "Block", s * (W / 2 + 0.06), H - 3, 0, 0.3, 1.6, D, RED, "Metal", { lod = "both" })
		for k = 0, 9 do
			box(out, "WallRib", "Block", s * (W / 2 + 0.08), (H + 1.8) / 2, F + 2 + k * (D - 4) / 9, 0.3, H - 2.2, 0.35, "#dccfb2", "Metal", { lod = "fine" })
		end
	end
	box(out, "HqFooting", "Block", 0, 0.9, B + 0.12, W + 0.4, 1.8, 0.5, CONCRETE, "Concrete", { lod = "near" })
	box(out, "HqBand", "Block", 0, H - 3, B + 0.06, W, 1.6, 0.3, RED, "Metal", { lod = "both" })
	for k = 0, 17 do
		local a = -W / 2 + 2 + k * (W - 4) / 17
		-- (Clear of the back door and the windows.)
		if math.abs(a + 18) > 3 and math.abs(math.abs(a - 6) - 9) > 4 then
			box(out, "WallRib", "Block", a, (H + 1.8) / 2, B + 0.08, 0.35, H - 2.2, 0.3, "#dccfb2", "Metal", { lod = "fine" })
		end
	end
	-- The front: brick piers either side of the bays, a header over them.
	for _, p in { { -28.25, 3.5 }, { 0, 7 }, { 28.25, 3.5 } } do
		box(out, "HqPier", "Block", p[1], DOOR_H / 2, F + 0.6, p[2], DOOR_H, 1.6, "#a5523a", "Brick", { lod = "both", solid = true })
		box(out, "PierCap", "Block", p[1], 1, F + 0.6, p[2] + 0.4, 2, 2, CONCRETE, "Concrete", { lod = "near", solid = true })
	end
	box(out, "HqHeader", "Block", 0, (DOOR_H + H) / 2, F + 0.6, W, H - DOOR_H, 1.4, CREAM, "Metal", { lod = "both" })
	-- The bays: steel jambs, hazard strips, the roller door wound up in its box.
	for _, bay in BAYS do
		for _, s in { -1, 1 } do
			box(out, "BayJamb", "Block", bay.a + s * (bay.half - 0.2), DOOR_H / 2, F + 0.5, 0.5, DOOR_H, 2, STEEL_DARK, "Metal", { lod = "near" })
			for q = 0, 5 do
				box(out, "HazardStrip", "Block", bay.a + s * (bay.half - 0.2), 0.7 + q, F - 0.56, 0.56, 0.5, 0.1, if q % 2 == 0 then GOLD else "#17191c", "SmoothPlastic", { lod = "fine" })
			end
		end
		box(out, "RollerBox", "Block", bay.a, DOOR_H + 0.9, F + 2.2, bay.half * 2, 1.8, 1.8, STEEL, "Metal", { lod = "near" })
		for q = 0, 1 do
			box(out, "RollerSlat", "Block", bay.a, DOOR_H - 0.35 - q * 0.62, F + 0.9, bay.half * 2 - 1, 0.56, 0.24, if q == 0 then STEEL else "#b5babd", "Metal", { lod = "near" })
		end
		box(out, "RollerBar", "Block", bay.a, DOOR_H - 1.45, F + 0.9, bay.half * 2 - 1, 0.24, 0.4, "#17191c", "Rubber", { lod = "near" })
	end
	-- The roof: a deck, a parapet round it, ribs, two vents and a tank.
	box(out, "HqRoof", "Block", 0, H + 0.3, 0, W + 1, 0.6, D + 1, "#8b8f92", "Metal", { lod = "both", solid = true })
	for _, s in { -1, 1 } do
		box(out, "Parapet", "Block", s * (W / 2 + 0.2), H + 1.3, 0, 0.6, 1.4, D + 1, RUST, "CorrodedMetal", { lod = "near" })
	end
	box(out, "Parapet", "Block", 0, H + 1.3, B + 0.2, W - 0.2, 1.4, 0.6, RUST, "CorrodedMetal", { lod = "near" })
	for k = 0, 8 do
		box(out, "RoofRib", "Block", -W / 2 + 4 + k * 6.5, H + 0.72, 1, 0.4, 0.26, D - 4, "#7b7f82", "Metal", { lod = "fine" })
	end
	for _, a in { -20, 21 } do
		post(out, "VentPipe", a, H + 0.6, 6, 2.6, 1.6, STEEL, "Metal", { lod = "near" })
		box(out, "VentCap", "Ball", a, H + 3.5, 6, 2.6, 1.8, 2.6, STEEL, "Metal", { lod = "near" })
	end
	box(out, "RoofCooler", "Block", 8, H + 2.1, 8, 5, 3, 4, "#d8dcdf", "Metal", { lod = "near" })
	for q = 0, 3 do
		box(out, "CoolerLouvre", "Block", 8, H + 1.2 + q * 0.6, 5.94, 4.2, 0.2, 0.16, STEEL_DARK, "Metal", { lod = "fine" })
	end
end

-- The big sign over the front, chequers either end, spot lamps over it, flags at the corners.
local function front(out: { Piece })
	local y = H + 3.4
	box(out, "SignBack", "Block", 0, y, F + 0.6, 44, 6.4, 0.8, DARK, "Metal", { lod = "both", noFrame = true })
	box(out, "HqSign", "Block", 0, y, F + 0.05, 30, 5.2, 0.4, RED, "Metal", { lod = "both", text = "RALLY HQ", font = "LuckiestGuy", tc = "#ffffff" })
	for _, s in { -1, 1 } do
		for row = 0, 3 do
			for col = 0, 3 do
				box(out, "SignChequer", "Block", s * (16.3 + col * 1.3), y - 1.95 + row * 1.3, F + 0.14, 1.3, 1.3, 0.14, if (row + col) % 2 == 0 then "#15181c" else "#f6f3ec", "SmoothPlastic", { lod = "near" })
			end
		end
		span(out, "SignStay", "Block", { s * 18, H + 0.6, F + 5 }, { s * 18, y + 1.5, F + 1 }, 0.35, 0.35, STEEL_DARK, "Metal", { lod = "near" })
		-- A flag at each corner.
		local a = s * (W / 2 - 1)
		post(out, "FlagPole", a, H + 0.6, F + 2.4, 10, 0.3, "#e9ecee", "Metal", { lod = "near" })
		box(out, "FlagBall", "Ball", a, H + 10.8, F + 2.4, 0.6, 0.6, 0.6, GOLD, "Metal", { lod = "fine" })
		for q = 0, 2 do
			box(out, "Flag", "Block", a + s * (0.95 + q * 1.5), H + 9 - q * 0.12, F + 2.4 + (q % 2) * 0.12, 1.55, 2.6, 0.08, ({ RED, "#f6f3ec", RED })[q + 1], "Fabric", { lod = "near" })
		end
	end
	for _, a in { -10, 0, 10 } do
		span(out, "SignLampArm", "Block", { a, y + 3.1, F + 0.6 }, { a, y + 4.2, F - 2 }, 0.16, 0.16, "#17191c", "Metal", { lod = "fine" })
		box(out, "SignLamp", "Cylinder", a, y + 4, F - 2.1, 0.6, 1.4, 1.4, "#17191c", "Metal", { lod = "near", rz = HALF_PI })
		box(out, "SignLampGlass", "Cylinder", a, y + 3.68, F - 2.1, 0.1, 1.1, 1.1, "#ffe7b0", "SmoothPlastic", { lod = "fine", rz = HALF_PI, lamp = "#ffe7b0" })
	end
	-- What the bays are, on boards hung over them.
	for i, bay in BAYS do
		box(out, "BaySign", "Block", bay.a, H - 1.9, F - 0.28, 17, 2.4, 0.3, DARK, "Metal", {
			lod = "near",
			text = if i == 1 then "WORKSHOP" else "WIN THIS CAR",
			font = "LuckiestGuy",
			tc = if i == 1 then "#ffffff" else GOLD,
		})
	end
	-- On the middle pier: a spare wheel over crossed spanners' board.
	box(out, "PierTyre", "Cylinder", 0, 8.2, F - 0.75, 1.1, 5, 5, "#1c1d1f", "Rubber", { lod = "near", ry = HALF_PI })
	box(out, "PierRim", "Cylinder", 0, 8.2, F - 0.85, 1.1, 2.9, 2.9, "#d8dcdf", "Metal", { lod = "near", ry = HALF_PI })
	for q = 0, 4 do
		local t = q / 5 * math.pi * 2
		box(out, "PierSpoke", "Block", math.sin(t) * 0.75, 8.2 + math.cos(t) * 0.75, F - 1.44, 0.45, 1.3, 0.14, "#8b9499", "Metal", { lod = "fine", rz = -t })
	end
	box(out, "PierHub", "Cylinder", 0, 8.2, F - 1.5, 0.3, 0.8, 0.8, RED, "Metal", { lod = "fine", ry = HALF_PI })
	box(out, "PierStart", "Block", 0, 3.7, F - 0.33, 6, 2, 0.24, "#14202c", "Metal", { lod = "near", text = "STAGE 1 STARTS HERE", font = "LuckiestGuy", tc = "#ffffff" })
end

-- The workshop: a bench with its pegboard, tool chests, a tyre rack, an engine on a hoist, oil and
-- fuel, a creeper, strip lights, and the course map on the back wall.
local function workshop(out: { Piece })
	local wallB = B - 0.8 -- the back wall's face
	-- The map: a framed sand-coloured board with each stage drawn in its colour, start to finish.
	local MA, MY, MW, MH = -15, 8.6, 17, 9
	box(out, "MapBoard", "Block", MA, MY, wallB - 0.15, MW, MH, 0.3, "#e9cf9f", "SmoothPlastic", { lod = "near" })
	for _, s in { -1, 1 } do
		box(out, "MapFrame", "Block", MA + s * (MW / 2 + 0.2), MY, wallB - 0.2, 0.4, MH + 0.8, 0.44, WOOD, "Wood", { lod = "near" })
		box(out, "MapFrame", "Block", MA, MY + s * (MH / 2 + 0.2), wallB - 0.2, MW, 0.4, 0.44, WOOD, "Wood", { lod = "near" })
	end
	local lo, hi = { math.huge, math.huge }, { -math.huge, -math.huge }
	local lines = {}
	for i, id in { "mesa", "rattle", "hoodoo" } do
		local race = Rally.get(id)
		local path = Rally.path(race)
		local pts = {}
		local N = 30
		for k = 0, N do
			local q = path[1 + math.floor(k / N * (#path - 1) + 0.5)]
			local u, v = Desert.frame(q[1], q[3])
			table.insert(pts, { u, v })
			lo = { math.min(lo[1], u), math.min(lo[2], v) }
			hi = { math.max(hi[1], u), math.max(hi[2], v) }
		end
		lines[i] = { race = race, pts = pts }
	end
	local k = math.min((MW - 1.8) / (hi[2] - lo[2]), (MH - 4) / (hi[1] - lo[1]))
	local mu, mv = (lo[1] + hi[1]) / 2, (lo[2] + hi[2]) / 2
	-- (Looking at the wall, +a is on the left: +v, away from town, drawn to the right, +u up.)
	local function on(p: { number }): (number, number)
		return MA - (p[2] - mv) * k, MY - 0.35 + (p[1] - mu) * k
	end
	-- The buttes it winds between, and a compass.
	for i, m in Desert.MESAS do
		local a, y = on({ m.u, m.v })
		local size = math.clamp(m.r * k * 1.7, 0.7, 2.6)
		if math.abs(a - MA) < MW / 2 - 1.5 and y < MY + MH / 2 - 2.4 and y > MY - MH / 2 + 2 then
			box(out, "MapMesa", "Cylinder", a, y, wallB - 0.29 - i * 0.004, 0.06, size, size, "#c98a55", "SmoothPlastic", { lod = "fine", ry = HALF_PI })
			box(out, "MapMesa", "Cylinder", a, y, wallB - 0.33 - i * 0.004, 0.06, size * 0.6, size * 0.6, "#a8643a", "SmoothPlastic", { lod = "fine", ry = HALF_PI })
		end
	end
	local CA, CY = MA - MW / 2 + 1.6, MY + MH / 2 - 1.7
	box(out, "MapCompass", "Cylinder", CA, CY, wallB - 0.32, 0.06, 1.7, 1.7, "#f6ead0", "SmoothPlastic", { lod = "fine", ry = HALF_PI })
	for q = 0, 1 do
		-- (North is up and to the left on this map: the red end.)
		local e = if q == 0 then 1 else -1
		box(out, "MapNeedle", "Block", CA + e * 0.24, CY + e * 0.24, wallB - 0.38, 0.68, 0.22, 0.06, if q == 0 then RED else DARK, "SmoothPlastic", { lod = "fine", rz = 0.785 })
	end
	for i, line in lines do
		for q = 1, #line.pts - 1 do
			local a0, y0 = on(line.pts[q])
			local a1, y1 = on(line.pts[q + 1])
			local len = math.sqrt((a1 - a0) ^ 2 + (y1 - y0) ^ 2)
			box(out, "MapRoute", "Block", (a0 + a1) / 2, (y0 + y1) / 2, wallB - 0.38 - i * 0.012, len + 0.2, 0.3, 0.06, line.race.color, "SmoothPlastic", { lod = "fine", rz = math.atan2(y1 - y0, a1 - a0) })
		end
		local a0, y0 = on(line.pts[1])
		box(out, "MapStart", "Cylinder", a0, y0, wallB - 0.45, 0.1, 0.8, 0.62, "#ffffff", "SmoothPlastic", { lod = "fine", ry = HALF_PI })
		box(out, "MapStart", "Cylinder", a0, y0, wallB - 0.49, 0.1, 0.52, 0.52, line.race.color, "SmoothPlastic", { lod = "fine", ry = HALF_PI })
	end
	box(out, "MapTitle", "Block", MA, MY + MH / 2 - 0.95, wallB - 0.4, 11, 1.3, 0.16, RUST, "Wood", { lod = "near", text = "CANYON RALLY", font = "LuckiestGuy", tc = "#ffffff", noFrame = true })
	for i, line in lines do
		box(out, "MapKey", "Block", MA + (2 - i) * 5.5, MY - MH / 2 + 0.72, wallB - 0.4, 5.2, 0.95, 0.12, DARK, "SmoothPlastic", { lod = "near", text = string.upper(line.race.name), font = "LuckiestGuy", tc = line.race.color, noFrame = true })
	end
	-- The bench down the side wall, its vice, drawers, pegboard and tools.
	local SA = -W / 2 + 0.8 -- the side wall's face
	box(out, "BenchTop", "Block", SA + 1.6, 3.2, 3, 3, 0.35, 15, WOOD, "WoodPlanks", { lod = "near", solid = true })
	for _, b in { -4, 3, 10 } do
		box(out, "BenchLeg", "Block", SA + 1.6, 1.5, b, 2.6, 3.05, 0.4, STEEL_DARK, "Metal", { lod = "near" })
	end
	box(out, "BenchShelf", "Block", SA + 1.6, 0.9, 3, 2.5, 0.2, 13.4, STEEL, "Metal", { lod = "fine" })
	box(out, "ViceBase", "Block", SA + 2.5, 3.65, -2.6, 0.9, 0.55, 1.1, "#2f6fb0", "Metal", { lod = "fine" })
	box(out, "ViceJaw", "Block", SA + 2.6, 4.15, -2.6, 1.1, 0.5, 0.7, "#2f6fb0", "Metal", { lod = "fine" })
	box(out, "Pegboard", "Block", SA + 0.12, 7, 3, 0.24, 5, 13, "#c79a5b", "Wood", { lod = "near" })
	for q = 0, 7 do
		local b = -2.4 + q * 1.5
		local long = 1.5 + (q * 5 % 4) * 0.35
		box(out, "ToolHandle", "Block", SA + 0.36, 8.2 - long / 2, b, 0.2, long, 0.26, ({ RED, "#2a7de1", GOLD, "#2f8f3a" })[q % 4 + 1], "SmoothPlastic", { lod = "fine" })
		box(out, "ToolHead", "Block", SA + 0.38, 8.5, b, 0.24, 0.62, 0.75, "#c9ced2", "Metal", { lod = "fine" })
	end
	for q = 0, 3 do
		box(out, "OilCan", "Cylinder", SA + 1.3, 3.93, 6 + q * 1.1, 1.1, 0.8, 0.8, ({ RED, GOLD, "#2a7de1", "#e9ecee" })[q + 1], "Metal", { lod = "fine", rz = HALF_PI })
	end
	-- Two tool chests on castors by the back wall.
	for i, a in { -25.2, -4.5 } do
		local cb = wallB - 1.5
		box(out, "ToolChest", "Block", a, 2.4, cb, 4, 4, 2.4, if i == 1 then RED else "#2a7de1", "Metal", { lod = "near", solid = true })
		for q = 0, 4 do
			box(out, "Drawer", "Block", a, 1 + q * 0.74, cb - 1.23, 3.6, 0.62, 0.1, if i == 1 then "#a82d18" else "#2162b3", "Metal", { lod = "fine" })
			box(out, "DrawerPull", "Block", a, 1.18 + q * 0.74, cb - 1.33, 2.2, 0.14, 0.14, "#d8dcdf", "Metal", { lod = "fine" })
		end
		for _, s in { -1, 1 } do
			box(out, "Castor", "Cylinder", a + s * 1.6, 0.3, cb - 0.8, 0.3, 0.5, 0.5, "#17191c", "Rubber", { lod = "fine" })
		end
	end
	-- An engine hanging from its hoist, a drip tray under it.
	local HA, HB = -6.4, -1
	for _, s in { -1, 1 } do
		box(out, "HoistFoot", "Block", HA + s * 1.5, 0.3, HB, 0.35, 0.4, 6, GOLD, "Metal", { lod = "near" })
	end
	box(out, "HoistMast", "Block", HA, 3.6, HB + 2.6, 0.55, 6.8, 0.55, GOLD, "Metal", { lod = "near", solid = true })
	box(out, "HoistCross", "Block", HA, 0.35, HB + 2.6, 3.3, 0.35, 0.5, GOLD, "Metal", { lod = "near" })
	span(out, "HoistArm", "Block", { HA, 6.9, HB + 2.7 }, { HA, 7.7, HB - 1.9 }, 0.45, 0.5, GOLD, "Metal", { lod = "near" })
	span(out, "HoistRam", "Block", { HA, 4, HB + 2.4 }, { HA, 7.1, HB + 0.9 }, 0.28, 0.28, "#d8dcdf", "Metal", { lod = "fine" })
	box(out, "HoistChain", "Block", HA, 6.4, HB - 1.7, 0.14, 2.4, 0.14, STEEL_DARK, "Metal", { lod = "fine" })
	box(out, "EngineBlock", "Block", HA, 4.2, HB - 1.7, 2, 1.9, 2.6, "#7d848a", "Metal", { lod = "near" })
	for _, s in { -1, 1 } do
		box(out, "EngineCover", "Block", HA + s * 0.72, 5.3, HB - 1.7, 0.6, 0.5, 2.4, RED, "Metal", { lod = "fine", rz = -s * 0.35 })
		for q = 0, 2 do
			span(out, "Header", "Block", { HA + s * 1, 4.5, HB - 2.5 + q * 0.8 }, { HA + s * 1.6, 3.5, HB - 2.2 + q * 0.6 }, 0.24, 0.24, "#c9ced2", "Metal", { lod = "fine" })
		end
	end
	box(out, "EnginePulley", "Cylinder", HA, 4, HB - 3.1, 0.3, 1, 1, "#17191c", "Metal", { lod = "fine", ry = HALF_PI })
	box(out, "DripTray", "Block", HA, 0.18, HB - 1.7, 2.5, 0.16, 3, "#3a3f44", "Metal", { lod = "fine" })
	-- Strip lights under the roof, both bays.
	for _, bay in BAYS do
		for _, b in { -7, 6 } do
			box(out, "StripCase", "Block", bay.a, H - 0.17, b, 13, 0.35, 1.1, "#e9ecee", "Metal", { lod = "near" })
			box(out, "StripLight", "Block", bay.a, H - 0.4, b, 12.4, 0.14, 0.7, "#fff6e0", "Neon", { lod = "near" })
		end
	end
	-- The walls inside, painted red to the waist under a gold line.
	for _, w in { { 0, B - 0.86, W - 1.7, 0.12 }, { -W / 2 + 0.86, 0, 0.12, D - 2 }, { W / 2 - 0.86, 0, 0.12, D - 2 } } do
		box(out, "Wainscot", "Block", w[1], 1.35, w[2], w[3], 2.6, w[4], "#a5412c", "SmoothPlastic", { lod = "near" })
		box(out, "WainscotLine", "Block", w[1], 2.76, w[2], w[3], 0.22, w[4] + 0.06, GOLD, "SmoothPlastic", { lod = "fine" })
	end
	for _, b in { -10, 0, 10 } do
		box(out, "RoofBeam", "Block", 0, H - 0.35, b, W - 1.8, 0.7, 0.6, RUST, "Metal", { lod = "fine" })
	end
end

-- The prize bay: the round plinth, rope posts round it, the words on the wall and the four medals.
local function prize(out: { Piece })
	local P = HQ.PLINTH
	box(out, "Plinth", "Cylinder", P.a, P.top / 2 - 0.05, P.b, P.top - 0.1, P.r * 2, P.r * 2, DARK, "SmoothPlastic", { lod = "near", rz = HALF_PI, solid = true })
	box(out, "PlinthTop", "Cylinder", P.a, P.top - 0.06, P.b, 0.12, P.r * 2 - 0.8, P.r * 2 - 0.8, "#d8b98a", "Sand", { lod = "near", rz = HALF_PI })
	box(out, "PlinthGlow", "Cylinder", P.a, 0.42, P.b, 0.16, P.r * 2 + 0.16, P.r * 2 + 0.16, GOLD, "Neon", { lod = "near", rz = HALF_PI })
	local wallB = B - 0.8
	box(out, "PrizeBoard", "Block", P.a, 11, wallB - 0.2, 24, 3.4, 0.4, RED, "Metal", { lod = "near", text = "GOLD ON EVERY STAGE", font = "LuckiestGuy", tc = "#ffffff" })
	box(out, "PrizeBoard", "Block", P.a, 7.9, wallB - 0.2, 24, 2.2, 0.4, DARK, "Metal", { lod = "near", text = "WINS THE DUST DEVIL + 50,000 COINS", font = "LuckiestGuy", tc = GOLD })
	-- The tyre rack down the side wall: two rails of gravel tyres, a number board over it.
	local SW = W / 2 - 0.8
	for _, y in { 4.4, 8 } do
		for _, d in { 0.7, 1.9 } do
			box(out, "RackRail", "Block", SW - d, y, 1, 0.25, 0.25, 18, STEEL, "Metal", { lod = "near" })
		end
		for q = 0, 5 do
			local b = -6.5 + q * 3
			box(out, "RackTyre", "Cylinder", SW - 1.3, y + 1.38, b, 1.1, 2.9, 2.9, "#1c1d1f", "Rubber", { lod = "near" })
			box(out, "RackRim", "Cylinder", SW - 1.36, y + 1.38, b, 1.1, 1.7, 1.7, if (q + y) % 2 < 1 then "#d8dcdf" else GOLD, "Metal", { lod = "fine" })
			box(out, "RackHub", "Cylinder", SW - 1.42, y + 1.38, b, 1.1, 0.6, 0.6, DARK, "Metal", { lod = "fine" })
		end
	end
	for _, b in { -7.9, 1, 9.9 } do
		box(out, "RackPost", "Block", SW - 0.3, 5.8, b, 0.4, 7, 0.4, STEEL_DARK, "Metal", { lod = "near" })
		for _, y in { 4.4, 8 } do
			box(out, "RackArm", "Block", SW - 1.1, y - 0.22, b, 1.8, 0.24, 0.3, STEEL_DARK, "Metal", { lod = "fine" })
		end
	end
	-- The four races, a gold medal by each.
	for i, race in Rally.LIST do
		local a = P.a + (2.5 - i) * 5.9
		box(out, "StagePlate", "Block", a, 5.7, wallB - 0.15, 5.6, 1.5, 0.3, race.color, "Metal", { lod = "near", text = string.upper(race.name), font = "LuckiestGuy", tc = "#ffffff" })
		box(out, "MedalDisc", "Cylinder", a, 4, wallB - 0.2, 0.3, 1.5, 1.5, "#d99a1c", "Metal", { lod = "near", ry = HALF_PI })
		box(out, "MedalFace", "Cylinder", a, 4, wallB - 0.3, 0.3, 1.15, 1.15, GOLD, "Metal", { lod = "fine", ry = HALF_PI })
	end
end

-- Round the outside: tyre stacks and drums by the front, a bench, an air line, the back door with
-- its lamp and step, windows, a gas bottle rack, a downpipe.
local function outside(out: { Piece })
	for _, s in { -1, 1 } do
		for q = 0, 2 do
			local a, b = s * (W / 2 + 2.2), F + 3 + q * 3.1
			for lvl = 0, 2 - q do
				box(out, "TyreStack", "Cylinder", a, 0.6 + lvl * 1.15, b, 1.15, 2.9, 2.9, "#1c1d1f", "Rubber", { lod = "near", rz = HALF_PI, solid = lvl == 0 })
				box(out, "TyreHole", "Cylinder", a, 0.6 + lvl * 1.15, b, 1.19, 1.6, 1.6, "#3a3f44", "SmoothPlastic", { lod = "fine", rz = HALF_PI })
			end
		end
		post(out, "Downpipe", s * (W / 2 + 0.5), 0.2, B - 1.4, H - 0.4, 0.5, STEEL_DARK, "Metal", { lod = "fine" })
	end
	Kit.bench(out, -33.6, 0, -4, -HALF_PI)
	-- Fuel drums and a jerry can on the prize bay's side.
	for q, p in { { 33, -2 }, { 33.2, 0.6 } } do
		local c = if q == 1 then RED else "#2a7de1"
		box(out, "FuelDrum", "Cylinder", p[1], 1.6, p[2], 3.2, 2.2, 2.2, c, "Metal", { lod = "near", rz = HALF_PI, solid = true })
		for _, h in { 0.14, 1.1, 2.1, 3.08 } do
			box(out, "DrumRing", "Cylinder", p[1], h, p[2], 0.16, 2.34, 2.34, Kit.shade(c, 0.75), "Metal", { lod = "fine", rz = HALF_PI })
		end
	end
	-- The back: a door on a step under a lamp, two high windows, the electric box.
	box(out, "BackStep", "Block", -18, 0.2, B + 1.6, 5, 0.6, 2.8, CONCRETE, "Concrete", { lod = "near", solid = true })
	box(out, "BackDoorFrame", "Block", -18, 4.1, B + 0.12, 4.6, 7.8, 0.4, DARK, "Metal", { lod = "near" })
	box(out, "BackDoor", "Block", -18, 4, B + 0.28, 3.8, 7, 0.3, RED, "Metal", { lod = "near" })
	box(out, "DoorPush", "Block", -18, 3.8, B + 0.5, 3, 0.3, 0.22, "#d8dcdf", "Metal", { lod = "fine" })
	box(out, "BackLamp", "Block", -18, 9, B + 0.5, 1.6, 0.6, 0.8, "#fff4d6", "SmoothPlastic", { lod = "near", lamp = "#ffe7b0" })
	for _, a in { -3, 15 } do
		box(out, "WindowFrame", "Block", a, 8.4, B + 0.12, 7, 3.6, 0.4, DARK, "Metal", { lod = "near" })
		box(out, "WindowGlass", "Block", a, 8.4, B + 0.26, 6.3, 2.9, 0.24, "#8fb7c9", "Glass", { lod = "near" })
		box(out, "WindowBar", "Block", a, 8.4, B + 0.4, 0.25, 2.9, 0.14, DARK, "Metal", { lod = "fine" })
		box(out, "WindowSill", "Block", a, 6.45, B + 0.4, 7.6, 0.3, 0.9, CONCRETE, "Concrete", { lod = "fine" })
	end
	box(out, "FuseBox", "Block", 25, 5, B + 0.45, 2, 2.8, 0.8, "#8b9499", "Metal", { lod = "near" })
	post(out, "Conduit", 25, 6.4, B + 0.45, H - 6.4, 0.24, "#8b9499", "Metal", { lod = "fine" })
	Kit.crates(out, 6.5, 0, B + 3.2, 3, 5)
	-- Bunting from the sign's ends out to two poles on the forecourt.
	for _, s in { -1, 1 } do
		local a, b = s * 32, F - 17
		post(out, "YardPole", a, 0, b, 11, 0.4, "#e9ecee", "Metal", { lod = "near", solid = true })
		box(out, "YardPoleFoot", "Block", a, 0.3, b, 1.8, 0.7, 1.8, STEEL_DARK, "Metal", { lod = "fine" })
		Kit.bunting(out, { a, 10.8, b }, { s * 29.5, H - 0.6, F - 0.2 }, 0.9, 2 + s)
	end
end

local function hqPieces(): { Piece }
	local out: { Piece } = {}
	shell(out)
	front(out)
	workshop(out)
	prize(out)
	outside(out)
	return Kit.dressSigns(out)
end

function HQ.spots(_season: string?): { { [string]: any } }
	local x, _, z = HQ.world(0, 0, 0)
	return { { x = x, y = FLOOR + 0.6, z = z, yaw = HQ.YAW, kind = "rallyhq", city = true, make = hqPieces } }
end

return HQ
