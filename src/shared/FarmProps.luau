--!strict
-- What stands on each farmstead in the farmland (shared/Landscape.FARMS): a farmhouse, a red barn,
-- silos, fences, hay bales, a tractor, cows, a windmill or an orchard, by the farm's kind. Plain
-- arithmetic (no Roblox calls) so the tests and preview tools can use it; client/Farmland turns
-- the pieces into parts.
--
-- Each piece is in the yard's own frame: u along the road, y up from the yard's level, v away from
-- the road (the yard's middle is 0, 0; the road's middle is at v = -(YARD_GAP + YARD_D / 2)).
-- Everything faces the road. A piece is "near" (only drawn close up), "mid" (only drawn from
-- further off: a farm's simple shape) or "both".
--
-- Wedges are Roblox's: the slope runs down towards -Z (v) from the top of the +Z side.

local FarmProps = {}

export type Piece = {
	n: string, -- name
	s: string, -- "Block" | "Wedge" | "Cylinder" (axis along u, as Roblox's) | "Ball"
	u: number,
	y: number,
	v: number,
	w: number, -- size along u
	h: number, -- size up
	d: number, -- size along v
	ry: number?, -- turn about up (radians)
	rz: number?, -- turn about v (radians), after ry
	rx: number?, -- tilt about u (radians), after rz: positive lifts the -v end
	t: number?, -- transparency (glass)
	c: string, -- colour, hex
	m: string?, -- material (Enum.Material name), SmoothPlastic if nil
	solid: boolean?, -- cars and players bump into it
	lod: string, -- "near" | "mid" | "both" | "fine" (near, but only right up close)
	spin: number?, -- windmill blades: turns per second about the v axis through (u, y)
	su: number?, -- a sail's offset from the hub, across and up in the turning sails' plane
	sy: number?,
	shadow: boolean?,
	a: number?, -- an animal's piece: its index in FarmProps.cell's animals
	flap: number?, -- a bird's wing: which side
	-- s = "Model": one of the towns' own trees (client/TownTrees builds it), "pine" or "oak", sc
	-- times the towns' size, its foot at (u, y, v) turned ry; w, h, d are about its size.
	tree: string?,
	sc: number?,
}

local function hash(a: number, b: number): number
	local n = bit32.bxor(a * 73856093 % 4294967296, b * 19349663 % 4294967296)
	n = bit32.bxor(n, bit32.rshift(n, 13))
	n = (n * 1103515) % 4294967296
	n = bit32.bxor(n, bit32.rshift(n, 16))
	return n / 4294967296
end

local HALF_PI = math.pi / 2

-- How far client/Farmland sinks a farm's yard frame into the ground (so no gap shows under a
-- wall). Things on wheels or legs are lifted by it, so they stand on the ground, not in it.
FarmProps.SINK = 0.6

-- Small trimmings only drawn right up close ("fine": tyre lugs, eyes, window bars, flowers,
-- ladder rungs...), so a farm a few hundred studs off costs a good deal fewer parts. On a moving
-- animal they move with it all the same.
local FINE = {
	Lug = true, Eye = true, Nostril = true, Twine = true, BaleCore = true, Baluster = true, Bar = true,
	Sill = true, Knob = true, DoorGlass = true, Flowers = true, Plant = true, Apple = true, Rung = true,
	Louvre = true, Pulley = true, Beam = true, Track = true, Lath = true, Beacon = true, Lamp = true,
	Column = true, Wheel = true, Seat = true, Intake = true, Muffler = true, Hitch = true, Stripe = true,
	Flag = true, Mouth = true, Straw = true, Band = true, Edging = true, Cane = true, Stalk = true,
	RunRail = true, Comb = true, Beak = true, Wattle = true, Leg = true, Tine = true, Tuft = true,
	Hoof = true, Ear = true, Muzzle = true, Horn = true, Udder = true, Forelock = true, Ladder = true,
	Vent = true, Shutter = true, Fascia = true, Footing = true, Rim = true, Hub = true, Axle = true,
	NestLid = true, Water = true, Corner = true, Eave = true, Ridge = true, Topknot = true, Scut = true,
	Belly = true, Snout = true, Patch = true, Tail = true, Wattles = true, Frame = true,
}

-- Adds a near piece (fine if its name is in FINE): name, shape, where, size, colour, then any
-- other fields.
local function add(out: { Piece }, n: string, s: string, u: number, y: number, v: number, w: number, h: number, d: number, c: string, o: { [string]: any }?)
	local p: any = { n = n, s = s, u = u, y = y, v = v, w = w, h = h, d = d, c = c, lod = if FINE[n] then "fine" else "near" }
	if o then
		for k, x in o do
			p[k] = x
		end
	end
	table.insert(out, p)
end

-- Sets a model built round the origin (facing -v, standing on y = 0) down at u, y, v, turned yaw
-- about up (a turn of yaw takes the model's -v front round as CFrame.Angles(0, yaw, 0) does).
local function put(out: { Piece }, list: { Piece }, u: number, y: number, v: number, yaw: number)
	local c, s = math.cos(yaw), math.sin(yaw)
	for _, p in list do
		local q = table.clone(p)
		q.u = u + p.u * c + p.v * s
		q.v = v - p.u * s + p.v * c
		q.y = y + p.y
		q.ry = yaw + (p.ry or 0)
		table.insert(out, q)
	end
end

-- Colours. Roofs wear snow in winter.
local WALL = { "#f3ead8", "#e8d9b5", "#dfe7ea", "#f0e0d0" }
local ROOF = { "#6d4c41", "#455a64", "#7b5e57", "#5d4037" }
local BARN = { "#b23a2e", "#a5332a", "#9c3b2f" }
local TRIM = "#f5f2ea"
local SNOW = "#f2f5f8"
local GLASS = "#9fc6dc"
local DARK = "#4e342e"
local WOOD = "#8d6e63"
local HAY = "#d9b44a"
local SHUTTER = { "#2e5d4b", "#33506e", "#6d2e2e", "#3e4a3d" }
local FLOWERS = { "#e57373", "#f06292", "#ffd54f", "#ba68c8", "#ffffff", "#ff8a65" }
local PINE = "#2f5d3a"

-- Farm names for the gate signs (invented), with what the farm keeps.
local NAMES = {
	"SUNNY ACRES", "CLOVER CREEK", "WILLOW BEND", "MAPLE HOLLOW", "RED GATE", "BRAMBLE HILL",
	"HONEY MEADOW", "OAK RIDGE", "LARKSPUR", "COBBLE HILL", "BLUEBELL", "FOXGLOVE", "GOLDEN MILE",
	"HAZEL DOWN", "MOSSY BROOK", "PEPPER LANE", "QUILL FIELD", "TUMBLEWEED", "ROSEHIP", "BUTTERCUP",
	"STONY BROOK", "BRIGHTWATER", "WREN HOLLOW", "TWIN ELMS", "HARVEST MOON", "LITTLE PINES",
}
local KEEPS = { barn = "FARM", dairy = "DAIRY", windmill = "MILL", orchard = "ORCHARD", hay = "FARM" }

-- The name on farm seed's gate.
function FarmProps.name(kind: string, seed: number): string
	return NAMES[1 + (seed * 7 + 3) % #NAMES] .. " " .. (KEEPS[kind] or "FARM")
end

-- Adds a gable roof over a box w (along u) by d (along v) whose top is at y, ridge along u.
local function gable(out: { Piece }, name: string, u: number, y: number, v: number, w: number, d: number, rise: number, c: string, lod: string)
	local over = 1.5
	table.insert(out, { n = name, s = "Wedge", u = u, y = y + rise / 2, v = v - d / 4 - over / 2, w = w + over * 2, h = rise, d = d / 2 + over, c = c, lod = lod, solid = true, shadow = true })
	table.insert(out, { n = name, s = "Wedge", u = u, y = y + rise / 2, v = v + d / 4 + over / 2, w = w + over * 2, h = rise, d = d / 2 + over, ry = math.pi, c = c, lod = lod, solid = true, shadow = true })
end

-- A window on a wall facing -v (turned ry to face elsewhere): white frame, glass, cross bars.
local function window(out: { Piece }, u: number, y: number, v: number, w: number, h: number, ry: number?)
	local m: { Piece } = {}
	add(m, "Frame", "Block", 0, 0, 0, w + 0.8, h + 0.8, 0.25, TRIM)
	add(m, "Window", "Block", 0, 0, -0.1, w, h, 0.2, GLASS, { m = "Glass" })
	add(m, "Bar", "Block", 0, 0, -0.22, 0.22, h, 0.12, TRIM)
	add(m, "Bar", "Block", 0, 0, -0.22, w, 0.22, 0.12, TRIM)
	add(m, "Sill", "Block", 0, -h / 2 - 0.45, -0.25, w + 1.2, 0.3, 0.6, TRIM)
	put(out, m, u, y, v, ry or 0)
end

-- A building's walls as a hollow shell (near): four walls with doorways cut in them, a floor at
-- floor and a ceiling under the roof. fronts/backs: doorways in the -v / +v wall, { u, w, h } each
-- (h measured from the ground). Inside walls are lining.
local SHELL_T = 0.6
local function shell(out: { Piece }, u: number, v: number, W: number, H: number, D: number, wall: string, fronts: { { number } }, backs: { { number } }, floor: number, lining: string)
	local T = SHELL_T
	local function wallWithDoors(vv: number, doors: { { number } })
		-- Pieces of a wall along u at vv, with its doorways left open.
		local cuts = table.clone(doors)
		table.sort(cuts, function(a, b)
			return a[1] < b[1]
		end)
		local at = u - W / 2
		for _, c in cuts do
			local l, r = c[1] - c[2] / 2, c[1] + c[2] / 2
			if l - at > 0.05 then
				table.insert(out, { n = "Wall", s = "Block", u = (at + l) / 2, y = H / 2, v = vv, w = l - at, h = H, d = T, c = wall, m = "WoodPlanks", lod = "near", solid = true })
			end
			table.insert(out, { n = "Wall", s = "Block", u = c[1], y = (c[3] + H) / 2, v = vv, w = c[2], h = H - c[3], d = T, c = wall, m = "WoodPlanks", lod = "near", solid = true })
			at = r
		end
		if u + W / 2 - at > 0.05 then
			table.insert(out, { n = "Wall", s = "Block", u = (at + u + W / 2) / 2, y = H / 2, v = vv, w = u + W / 2 - at, h = H, d = T, c = wall, m = "WoodPlanks", lod = "near", solid = true })
		end
	end
	wallWithDoors(v - D / 2 + T / 2, fronts)
	wallWithDoors(v + D / 2 - T / 2, backs)
	for _, side in { -1, 1 } do
		table.insert(out, { n = "Wall", s = "Block", u = u + side * (W / 2 - T / 2), y = H / 2, v = v, w = T, h = H, d = D - 2 * T, c = wall, m = "WoodPlanks", lod = "near", solid = true })
		-- The lining just inside it.
		table.insert(out, { n = "Lining", s = "Block", u = u + side * (W / 2 - T - 0.05), y = (floor + H) / 2, v = v, w = 0.1, h = H - floor, d = D - 2 * T, c = lining, lod = "fine" })
	end
	table.insert(out, { n = "Floor", s = "Block", u = u, y = floor - 0.3, v = v, w = W - 2 * T, h = 0.6, d = D - 2 * T, c = "#8d6e63", m = "WoodPlanks", lod = "near", solid = true })
	table.insert(out, { n = "Ceiling", s = "Block", u = u, y = H - 0.2, v = v, w = W - 2 * T, h = 0.4, d = D - 2 * T, c = lining, lod = "near" })
end

-- The farmhouse's downstairs (fine: built only close up), in the yard's frame: the house's middle
-- (u, v), its size W by D, its front (the door) at v - D / 2. Floor at 1.2, its ceiling at 8.4
-- (upstairs is solid), a hall by the door, the sitting room by the fireplace, the kitchen and table.
local function farmhouse(out: { Piece }, u: number, v: number, W: number, D: number, seed: number)
	local T, FL = SHELL_T, 1.2
	local x0, x1, z0, z1 = u - W / 2 + T, u + W / 2 - T, v - D / 2 + T, v + D / 2 - T
	local function f(n: string, s: string, a: number, y: number, b: number, w: number, h: number, d: number, c: string, o: { [string]: any }?)
		local q: { [string]: any } = { lod = "fine" }
		if o then
			for k, x in o do
				q[k] = x
			end
		end
		add(out, n, s, a, FL + y, b, w, h, d, c, q)
	end
	-- Upstairs: the floor above, white underneath.
	table.insert(out, { n = "Upstairs", s = "Block", u = u, y = (8.4 + 15) / 2, v = v, w = W - 2 * T, h = 15 - 8.4, d = D - 2 * T, c = "#f5f2ea", lod = "near", solid = true })
	-- Inside window panes where the outside windows are (downstairs), so the walls aren't blank.
	for _, wu in { u - 11.5, u + 8 } do
		f("Pane", "Block", wu, 3.8, z0 + 0.06, 3.4, 3.4, 0.1, "#cfe6f2", { m = "Glass" })
		f("Sill", "Block", wu, 1.95, z0 + 0.3, 4, 0.25, 0.6, "#f5f2ea")
	end
	f("Pane", "Block", x0 + 0.06, 6.8 - FL, v, 0.1, 3.4, 3.4, "#cfe6f2", { m = "Glass" })
	f("Pane", "Block", x1 - 0.06, 6.8 - FL, v, 0.1, 3.4, 3.4, "#cfe6f2", { m = "Glass" })
	-- The sitting room (+u half, by the chimney): fireplace on the back wall, a rug, a sofa, a
	-- coffee table, an armchair, a floor lamp, a bookcase and a picture.
	local fu = u + W / 2 - 5
	f("Hearth", "Block", fu, 0.15, z1 - 1.4, 6, 0.3, 2.4, "#8d5b4c", { m = "Brick" })
	f("Fireplace", "Block", fu, 2.6, z1 - 0.6, 5.6, 5.2, 1.2, "#8d5b4c", { m = "Brick", solid = true })
	f("Firebox", "Block", fu, 1.4, z1 - 1.25, 3, 2.4, 0.2, "#1b1b1b")
	f("Embers", "Block", fu, 0.6, z1 - 1.2, 2.2, 0.5, 0.3, "#ff7a1a", { m = "Neon" })
	f("Mantel", "Block", fu, 5.3, z1 - 1.3, 6.6, 0.35, 1.2, "#5d4037", { m = "Wood" })
	f("Clock", "Block", fu, 6, z1 - 1.3, 1, 1.2, 0.6, "#3e2723", { m = "Wood" })
	for k, c in { "#c9a227", "#e0e0e0" } do
		f("Candle", "Cylinder", fu + (k == 1 and -2 or 2), 5.9, z1 - 1.3, 0.9, 0.35, 0.35, c, { rz = HALF_PI })
	end
	f("Rug", "Block", fu - 2, 0.03, v + 1, 10, 0.06, 7, "#8e3b2f", { m = "Fabric" })
	f("Sofa", "Block", fu - 2, 0.9, v - 2.6, 7, 1.8, 2.6, "#5c6b4e", { m = "Fabric", solid = true })
	f("SofaBack", "Block", fu - 2, 2.2, v - 3.7, 7, 1.6, 0.8, "#5c6b4e", { m = "Fabric" })
	for _, s in { -1, 1 } do
		f("SofaArm", "Block", fu - 2 + s * 3.7, 1.5, v - 2.6, 0.7, 1.4, 2.6, "#4f5d42", { m = "Fabric" })
	end
	f("Cushion", "Block", fu - 4, 2.1, v - 3.1, 1.4, 1.2, 0.4, "#e8c07a", { m = "Fabric", ry = 0.2 })
	f("CoffeeTable", "Block", fu - 2, 0.75, v + 1, 4, 0.3, 2.2, "#6d4c41", { m = "Wood", solid = true })
	f("TableLegs", "Block", fu - 2, 0.3, v + 1, 3.6, 0.6, 1.8, "#4e342e", { m = "Wood" })
	f("Mug", "Cylinder", fu - 2.8, 1.15, v + 0.8, 0.5, 0.4, 0.4, "#f5f2ea", { rz = HALF_PI })
	f("Book", "Block", fu - 1.2, 0.95, v + 1.2, 1.2, 0.2, 0.9, "#1565c0")
	f("Armchair", "Block", x1 - 2, 0.9, v + 3.5, 2.8, 1.8, 2.8, "#8e5b3c", { m = "Fabric", solid = true, ry = -0.6 })
	f("ArmBack", "Block", x1 - 1.1, 2.3, v + 4.2, 2.8, 1.8, 0.7, "#8e5b3c", { m = "Fabric", ry = -0.6 })
	f("LampStand", "Cylinder", x1 - 1.2, 2.5, v - 4.5, 5, 0.25, 0.25, "#3e3a36", { rz = HALF_PI, m = "Metal" })
	f("LampShade", "Cylinder", x1 - 1.2, 5.3, v - 4.5, 1.2, 1.4, 1.4, "#fff3c4", { rz = HALF_PI, m = "Neon" })
	f("Bookcase", "Block", u + 2, 2.8, z1 - 0.7, 5, 5.6, 1.2, "#5d4037", { m = "Wood", solid = true })
	for r = 0, 2 do
		for k = 0, 5 do
			f("Books", "Block", u + 0.1 + k * 0.75, 0.9 + r * 1.75, z1 - 1, 0.6, 1.2, 0.8, ({ "#c62828", "#1565c0", "#2e7d32", "#f9a825", "#6a1b9a", "#ef6c00" })[1 + (k + r + seed) % 6])
		end
	end
	f("Picture", "Block", x1 - 0.12, 4.2, v - 1, 0.1, 2.4, 3.2, "#c9a227")
	f("Painting", "Block", x1 - 0.18, 4.2, v - 1, 0.05, 1.9, 2.7, "#6f9fd8")
	-- The kitchen (-u back corner): counters with a sink, a stove, a fridge, shelves over them.
	local kx = x0 + 1
	f("Counter", "Block", kx, 1.5, v + 1.5, 2, 3, 8, "#e8dcc4", { solid = true })
	f("Worktop", "Block", kx, 3.1, v + 1.5, 2.3, 0.2, 8.2, "#5d4037", { m = "Wood" })
	f("Sink", "Block", kx + 0.1, 3.05, v + 3, 1.4, 0.15, 2, "#b0bec5", { m = "Metal" })
	f("Tap", "Cylinder", kx - 0.6, 3.7, v + 3, 1, 0.2, 0.2, "#b0bec5", { rz = HALF_PI, m = "Metal" })
	f("Stove", "Block", kx, 1.55, v - 3.6, 2, 3.1, 2.4, "#37474f", { m = "Metal", solid = true })
	for k = 0, 1 do
		f("Burner", "Cylinder", kx, 3.15, v - 4.1 + k * 1.1, 0.1, 0.8, 0.8, "#1b1b1b", { rz = HALF_PI })
	end
	f("Pot", "Cylinder", kx, 3.55, v - 3, 0.7, 0.9, 0.9, "#b0bec5", { rz = HALF_PI, m = "Metal" })
	f("Fridge", "Block", x0 + 1.2, 2.8, z1 - 1.3, 2.4, 5.6, 2.4, "#eceff1", { solid = true })
	f("Handle", "Block", x0 + 2.45, 3.6, z1 - 0.6, 0.15, 1.6, 0.15, "#90a4ae", { m = "Metal" })
	f("Shelf", "Block", x0 + 0.5, 5.2, v + 1.5, 1, 0.2, 7, "#5d4037", { m = "Wood" })
	for k = 0, 4 do
		f("Jar", "Cylinder", x0 + 0.5, 5.65, v - 1.5 + k * 1.5, 0.7, 0.6, 0.6, ({ "#e57373", "#ffd54f", "#aed581", "#ba68c8", "#ff8a65" })[k + 1], { rz = HALF_PI, m = "Glass" })
	end
	-- The table and four chairs, a fruit bowl and a hanging lamp.
	local tu, tv = u - 6, v - 1
	f("Table", "Block", tu, 2.5, tv, 4.4, 0.3, 3, "#8d6e63", { m = "Wood", solid = true })
	for _, c in { { -1.9, -1.2 }, { 1.9, -1.2 }, { -1.9, 1.2 }, { 1.9, 1.2 } } do
		f("TableLeg", "Block", tu + c[1], 1.2, tv + c[2], 0.3, 2.4, 0.3, "#6d4c41", { m = "Wood" })
	end
	for _, c in { { -1.2, -2.3, 0 }, { 1.2, -2.3, 0 }, { -1.2, 2.3, math.pi }, { 1.2, 2.3, math.pi } } do
		f("Chair", "Block", tu + c[1], 1.5, tv + c[2], 1.4, 0.25, 1.4, "#a1887f", { m = "Wood" })
		f("ChairBack", "Block", tu + c[1], 2.6, tv + c[2] + (if c[2] < 0 then -0.6 else 0.6), 1.4, 2, 0.2, "#a1887f", { m = "Wood" })
		f("ChairLegs", "Block", tu + c[1], 0.7, tv + c[2], 1.2, 1.4, 1.2, "#6d4c41", { m = "Wood", t = 0.4 })
	end
	f("Bowl", "Cylinder", tu, 2.85, tv, 0.4, 1.4, 1.4, "#f5f2ea", { rz = HALF_PI })
	for k = 0, 2 do
		f("Fruit", "Ball", tu - 0.35 + k * 0.35, 3.15, tv + (k % 2) * 0.3 - 0.15, 0.5, 0.5, 0.5, ({ "#e53935", "#fdd835", "#43a047" })[k + 1])
	end
	f("Cord", "Cylinder", tu, 6.2, tv, 0.05, 0.08, 0.08, "#212121")
	f("Pendant", "Cylinder", tu, 5.6, tv, 0.7, 1.4, 1.4, "#fff3c4", { rz = HALF_PI, m = "Neon" })
	-- The hall by the door: a coat rack with coats, boots on a mat, a hall table with a vase.
	local du = u - 3
	f("CoatRack", "Cylinder", du + 3.5, 2.6, z0 + 1.2, 5.2, 0.25, 0.25, "#5d4037", { rz = HALF_PI, m = "Wood" })
	f("Coat", "Block", du + 3.5, 3.8, z0 + 1.5, 1, 2, 0.5, "#8e3b2f", { m = "Fabric" })
	f("Hat", "Cylinder", du + 3.5, 5.3, z0 + 1.2, 0.5, 0.9, 0.9, "#6d4c41", { m = "Fabric", rz = HALF_PI })
	f("Mat", "Block", du, 0.03, z0 + 1.4, 3.6, 0.06, 2.2, "#4e342e", { m = "Fabric" })
	for k = 0, 1 do
		f("Boot", "Block", du + 1.2 + k * 0.6, 0.45, z0 + 1.2, 0.5, 0.9, 0.9, "#3e2723")
	end
	f("Light", "Block", u, 6.95, v, 3, 0.15, 3, "#fff6dc", { m = "Neon" })
end

-- The barn's inside (fine: built only close up): stalls with gates down the -u side, hay bales
-- stacked by the back, a hay loft over the back half with a ladder up, a workbench, tools on the
-- wall, buckets, a wheelbarrow, milk cans and lanterns. Floor at 1.8.
local function barnInside(out: { Piece }, u: number, v: number, W: number, H: number, D: number, seed: number)
	local T, FL = SHELL_T, 1.8
	local x0, x1, z0, z1 = u - W / 2 + T, u + W / 2 - T, v - D / 2 + T, v + D / 2 - T
	local function f(n: string, s: string, a: number, y: number, b: number, w: number, h: number, d: number, c: string, o: { [string]: any }?)
		local q: { [string]: any } = { lod = "fine" }
		if o then
			for k, x in o do
				q[k] = x
			end
		end
		add(out, n, s, a, FL + y, b, w, h, d, c, q)
	end
	-- Straw on the floor, posts holding up the loft beam.
	f("Straw", "Block", u, 0.04, v, W - 4, 0.08, D - 4, "#d9c27a", { m = "Grass" })
	for _, pu in { u - 7.5, u + 7.5 } do
		f("Post", "Block", pu, (H - FL) / 2, v + 1, 1, H - FL, 1, "#6d4c41", { m = "Wood", solid = true })
	end
	-- Stalls: three down the -u wall, each with a gate, a trough and a name board.
	for k = 0, 2 do
		local sv = z0 + 4 + k * 7
		f("Divider", "Block", x0 + 4, 2.5, sv - 3.5, 8, 5, 0.4, "#8d6e63", { m = "WoodPlanks", solid = true })
		f("Gate", "Block", x0 + 8, 1.9, sv, 0.3, 3.8, 6, "#a1887f", { m = "WoodPlanks", solid = true })
		f("GateRail", "Block", x0 + 8.05, 3.9, sv, 0.4, 0.3, 6.4, "#5d4037", { m = "Wood" })
		f("Trough", "Block", x0 + 0.9, 1.1, sv, 1.6, 1, 4, "#6d4c41", { m = "Wood", solid = true })
		f("Feed", "Block", x0 + 0.9, 1.55, sv, 1.2, 0.2, 3.6, "#d9b44a", { m = "Grass" })
		f("Board", "Block", x0 + 8.25, 4.6, sv, 0.1, 0.9, 2.6, "#f5f2ea")
		f("Hay", "Block", x0 + 3, 0.4, sv + 1, 4, 0.8, 3, "#d9b44a", { m = "Grass" })
	end
	f("Divider", "Block", x0 + 4, 2.5, z0 + 4 + 2 * 7 + 3.5, 8, 5, 0.4, "#8d6e63", { m = "WoodPlanks", solid = true })
	-- The loft over the back half, its edge rail, bales up there, a ladder up to it.
	local loftY = 10
	local lz0 = v + 1.5
	f("Loft", "Block", u, loftY, (lz0 + z1) / 2, W - 2 * T, 0.6, z1 - lz0, "#8d6e63", { m = "WoodPlanks", solid = true })
	f("LoftRail", "Block", u + 4, loftY + 1.8, lz0 + 0.2, W - 16, 0.25, 0.25, "#5d4037", { m = "Wood" })
	for k = 0, 6 do
		f("LoftPost", "Block", u - 3 + k * 2.4, loftY + 1, lz0 + 0.2, 0.25, 1.6, 0.25, "#5d4037", { m = "Wood" })
	end
	for k = 0, 5 do
		local bu = u + 1 + (k % 3) * 3.6
		f("Bale", "Block", bu, loftY + 0.3 + 0.75 + math.floor(k / 3) * 1.5, z1 - 2.2, 3.4, 1.5, 2, "#d9b44a", { m = "Grass" })
	end
	-- (The ladder leans on the loft's edge, by the stalls.)
	local lu = u - 5
	for _, s in { -0.9, 0.9 } do
		f("Ladder", "Block", lu + s, (loftY + 0.6) / 2 + 0.3, lz0 - 1.6, 0.25, loftY + 1.2, 0.25, "#a1887f", { m = "Wood", rx = 0.18 })
	end
	for k = 0, 7 do
		f("Rung", "Block", lu, 0.8 + k * 1.3, lz0 - 2.6 + k * 0.23, 1.8, 0.2, 0.2, "#a1887f", { m = "Wood" })
	end
	-- Hay bales stacked by the back door's side, a pitchfork leaning on them.
	for k = 0, 5 do
		local bu = x1 - 2.2
		f("Bale", "Block", bu, 0.75 + math.floor(k / 2) * 1.5, z1 - 3 - (k % 2) * 3.4, 2, 1.5, 3.2, "#d9b44a", { m = "Grass" })
	end
	f("Handle", "Block", x1 - 4, 2.6, z1 - 8, 0.2, 5.2, 0.2, "#8d6e63", { m = "Wood", rz = 0.2 })
	for k = -1, 1 do
		f("Tine", "Block", x1 - 3.45 + k * 0.05, 5.4, z1 - 8 + k * 0.3, 0.08, 1, 0.08, "#9e9e9e", { m = "Metal", rz = 0.2 })
	end
	-- The workbench on the +u wall by the front, a vice, tools on a board above it.
	f("Bench", "Block", x1 - 1.3, 1.6, z0 + 5, 2.4, 0.3, 6, "#8d6e63", { m = "Wood", solid = true })
	f("BenchLegs", "Block", x1 - 1.3, 0.75, z0 + 5, 2.2, 1.5, 5.6, "#5d4037", { m = "Wood", t = 0.3 })
	f("Vice", "Block", x1 - 2.3, 2, z0 + 3, 0.6, 0.6, 0.8, "#455a64", { m = "Metal" })
	f("ToolBoard", "Block", x1 - 0.1, 4.6, z0 + 5, 0.15, 3, 6, "#a1887f", { m = "WoodPlanks" })
	local toolLen = { 2.2, 1.6, 2.4, 1.2 }
	local toolCol = { "#9e9e9e", "#5d4037", "#9e9e9e", "#c62828" }
	for k = 1, 4 do
		f("Tool", "Block", x1 - 0.25, 4.6, z0 + 2.8 + k * 1.2, 0.15, toolLen[k], 0.25, toolCol[k], { m = "Metal" })
	end
	-- Buckets, a wheelbarrow, milk cans, a saddle on a rail.
	for k = 0, 1 do
		f("Bucket", "Cylinder", x1 - 1.5 - k * 1.3, 0.6, z0 + 10, 1.2, 1, 1, "#90a4ae", { rz = HALF_PI, m = "Metal" })
	end
	f("Barrow", "Block", u + 3, 1.2, z0 + 6, 2.4, 1, 3.4, "#2e7d32", { m = "Metal", rx = 0.15 })
	f("BarrowWheel", "Cylinder", u + 3, 0.6, z0 + 4.2, 0.4, 1.2, 1.2, "#212121", { ry = HALF_PI })
	for _, s in { -0.8, 0.8 } do
		f("BarrowHandle", "Block", u + 3 + s, 1, z0 + 8.4, 0.2, 0.2, 2.6, "#8d6e63", { m = "Wood" })
	end
	for k = 0, 2 do
		f("MilkCan", "Cylinder", x0 + 10 + k * 1.3, 1.1, z1 - 1.5, 2.2, 1.1, 1.1, "#cfd8dc", { rz = HALF_PI, m = "Metal" })
	end
	f("SaddleRail", "Block", x0 + 10, 3.6, z1 - 0.5, 4, 0.3, 0.3, "#5d4037", { m = "Wood" })
	f("Saddle", "Block", x0 + 10, 3.9, z1 - 0.7, 1.8, 0.9, 1.4, "#6d3a20", { m = "Fabric" })
	-- Lanterns hanging from the loft beam and over the stalls.
	for _, lu2 in { u - 7.5, u + 7.5, x0 + 5 } do
		f("LanternHook", "Block", lu2, H - FL - 2.3, v - 4, 0.1, 1.2, 0.1, "#212121")
		f("Lantern", "Block", lu2, H - FL - 3.3, v - 4, 0.8, 1, 0.8, "#ffcf70", { m = "Neon" })
	end
end

local function house(out: { Piece }, u: number, v: number, seed: number, winter: boolean)
	local wall = WALL[1 + math.floor(hash(seed, 1) * #WALL)]
	local roof = if winter then SNOW else ROOF[1 + math.floor(hash(seed, 2) * #ROOF)]
	local W, H, D = 30, 15, 22
	local f = v - D / 2
	-- From far off one solid block; near, a hollow shell you can walk into (farmInside).
	table.insert(out, { n = "House", s = "Block", u = u, y = H / 2, v = v, w = W, h = H, d = D, c = wall, m = "WoodPlanks", lod = "mid", solid = true, shadow = true })
	shell(out, u, v, W, H, D, wall, { { u - 3, 4.4, 8.4 } }, {}, 1.2, "#f1e6d2")
	gable(out, "Roof", u, H, v, W, D, 9, roof, "both")
	-- A stone footing, white corner boards and eaves.
	add(out, "Footing", "Block", u, 0.6, v, W + 0.5, 1.2, D + 0.5, "#9e9890", { m = "Cobblestone" })
	for _, cu in { -W / 2, W / 2 } do
		for _, cv in { -D / 2, D / 2 } do
			add(out, "Corner", "Block", u + cu, H / 2, v + cv, 0.9, H, 0.9, TRIM)
		end
	end
	for _, side in { -1, 1 } do
		add(out, "Eave", "Block", u, H + 0.1, v + side * (D / 2 + 1.1), W + 3, 0.5, 0.4, TRIM)
	end
	-- Chimney with a cap.
	add(out, "Chimney", "Block", u + W / 2 - 5, H + 7, v + 4, 3, 10, 3, "#8d5b4c", { m = "Brick" })
	add(out, "ChimneyCap", "Block", u + W / 2 - 5, H + 12.2, v + 4, 3.8, 0.5, 3.8, "#6d4c41")
	-- Front door in a frame, with a knob and a little window.
	local du = u - 3
	-- The doorway's white frame, and the door standing open into the hall.
	for _, side in { -1, 1 } do
		add(out, "DoorFrame", "Block", du + side * 2.45, 4.8, f - 0.1, 0.5, 7.2, 0.5, TRIM)
	end
	add(out, "DoorFrame", "Block", du, 8.65, f - 0.1, 5.4, 0.5, 0.5, TRIM)
	add(out, "Door", "Block", du - 2.05, 4.8, f + 2.2, 0.3, 7, 4, DARK, { m = "WoodPlanks" })
	add(out, "DoorGlass", "Block", du - 2.25, 6.6, f + 2.2, 0.1, 1.4, 2, GLASS, { m = "Glass" })
	add(out, "Knob", "Ball", du - 1.75, 4.6, f + 3.8, 0.4, 0.4, 0.4, "#d4a73c", { m = "Metal" })
	farmhouse(out, u, v, W, D, seed)
	-- Windows with shutters (two down, three up: one over the door); one on each end wall.
	local shutter = SHUTTER[1 + math.floor(hash(seed, 4) * #SHUTTER)]
	for _, wy in { { u - 11.5, 5 }, { u + 8, 5 }, { u - 11.5, 11 }, { du, 11 }, { u + 8, 11 } } do
		window(out, wy[1], wy[2], f - 0.15, 3.4, 3.4)
		for _, side in { -1, 1 } do
			add(out, "Shutter", "Block", wy[1] + side * 2.75, wy[2], f - 0.2, 1.3, 4.2, 0.3, shutter, { m = "WoodPlanks" })
		end
	end
	window(out, u - W / 2 - 0.15, 8, v, 3.4, 3.4, -HALF_PI)
	window(out, u + W / 2 + 0.15, 8, v, 3.4, 3.4, HALF_PI)
	-- The porch: floor, steps, posts, rails, a roof with a white fascia.
	add(out, "Porch", "Block", du, 8, f - 3, 10.6, 0.6, 6, roof, { m = "RoofShingles" })
	add(out, "Fascia", "Block", du, 7.75, f - 6.05, 10.8, 0.5, 0.2, TRIM)
	add(out, "Step", "Block", du, 0.5, f - 3, 10, 1, 6, "#bcaaa4", { m = "WoodPlanks", solid = true })
	add(out, "Step", "Block", du, 0.3, f - 6.6, 3.6, 0.6, 1.2, "#a89890", { m = "WoodPlanks" })
	for _, side in { -1, 1 } do
		add(out, "Post", "Block", du + side * 4.6, 4.5, f - 5.6, 0.7, 7, 0.7, TRIM)
		add(out, "Rail", "Block", du + side * 3.2, 3.2, f - 5.6, 2.4, 0.3, 0.3, TRIM)
		add(out, "Rail", "Block", du + side * 4.6, 3.2, f - 3, 0.3, 0.3, 5, TRIM)
		for k = 0, 1 do
			add(out, "Baluster", "Block", du + side * (2.6 + k * 1.2), 2.1, f - 5.6, 0.2, 2.2, 0.2, TRIM)
		end
	end
	-- Flower beds under the downstairs windows.
	for _, b in { { u - 11.5, 6 }, { u + 8, 10 } } do
		add(out, "Bed", "Block", b[1], 0.55, f - 1.6, b[2], 1.1, 3, "#5d4037", { m = "Ground" })
		add(out, "Edging", "Block", b[1], 0.7, f - 3.15, b[2] + 0.4, 0.9, 0.3, TRIM)
		if not winter then
			for k = 0, math.floor(b[2] / 2.4) - 1 do
				local bloom = FLOWERS[1 + math.floor(hash(seed, 90 + k + math.floor(b[1])) * #FLOWERS)]
				local fu = b[1] - b[2] / 2 + 1.2 + k * 2.4
				add(out, "Plant", "Ball", fu, 1.4, f - 1.5, 1.6, 1.6, 1.6, "#4f8a33", { m = "Grass" })
				add(out, "Flowers", "Ball", fu + 0.2, 2.0, f - 1.9, 0.9, 0.9, 0.9, bloom)
			end
		end
	end
end

local function barn(out: { Piece }, u: number, v: number, seed: number, winter: boolean)
	local red = BARN[1 + math.floor(hash(seed, 3) * #BARN)]
	local W, H, D = 38, 20, 30
	-- From far off one solid block; near, a hollow shell you can walk into (barnInside).
	table.insert(out, { n = "Barn", s = "Block", u = u, y = H / 2, v = v, w = W, h = H, d = D, c = red, m = "WoodPlanks", lod = "mid", solid = true, shadow = true })
	shell(out, u, v, W, H, D, red, { { u, 14, 14 } }, { { u + 8, 5, 8 } }, 1.8, "#a1745a")
	-- A gambrel roof: steep lower slopes, then a shallow top.
	local roof = if winter then SNOW else "#57514c"
	local roofM = if winter then "Snow" else "CorrodedMetal"
	local lower = 7
	for _, side in { -1, 1 } do
		table.insert(out, { n = "Roof", s = "Wedge", u = u, y = H + lower / 2, v = v + side * (D / 2 - 2.5), w = W + 2, h = lower, d = 5 + 1, ry = if side > 0 then math.pi else 0, c = roof, m = roofM, lod = "near", solid = true, shadow = true })
	end
	gable(out, "Roof", u, H + lower, v, W, D - 10, 7, roof, "near")
	add(out, "Ridge", "Block", u, H + lower + 7.1, v, W + 3, 0.6, 1.2, "#3e3a36")
	table.insert(out, { n = "Roof", s = "Block", u = u, y = H + lower / 2, v = v, w = W + 0.5, h = lower, d = D - 11, c = red, m = "WoodPlanks", lod = "near", solid = true })
	gable(out, "Roof", u, H, v, W, D, 14, roof, "mid")
	-- Stone footing, a concrete apron at the doors.
	add(out, "Footing", "Block", u, 0.9, v, W + 0.6, 1.8, D + 0.6, "#8f8a84", { m = "Cobblestone" })
	add(out, "Apron", "Block", u, 0.5, v - D / 2 - 3.5, 18, 1, 7, "#a9a59c", { m = "Concrete" })
	-- The big doors with white trim and an X brace, a hay-loft door above, trim at the corners.
	local f = v - D / 2 - 0.2
	-- The big doors, slid open along their track to either side: white trim and an X brace each.
	for _, side in { -1, 1 } do
		local du = u + side * 10.6
		table.insert(out, { n = "Door", s = "Block", u = du, y = 7, v = f - 0.55, w = 7.2, h = 14, d = 0.4, c = red, m = "WoodPlanks", lod = "near" })
		for _, t in { { 0, 13.75, 7.2, 0.6 }, { 0, 0.3, 7.2, 0.6 }, { -3.3, 7, 0.6, 14 }, { 3.3, 7, 0.6, 14 } } do
			table.insert(out, { n = "Trim", s = "Block", u = du + t[1], y = t[2], v = f - 0.8, w = t[3], h = t[4], d = 0.2, c = TRIM, lod = "near" })
		end
		local diag = math.sqrt(6.6 ^ 2 + 13.4 ^ 2)
		local a = math.atan2(13.4, 6.6)
		for _, sgn in { 1, -1 } do
			table.insert(out, { n = "Brace", s = "Block", u = du, y = 7, v = f - 0.85, w = diag - 0.6, h = 0.6, d = 0.2, rz = sgn * a, c = TRIM, lod = "near" })
		end
	end
	-- The doorway's white frame.
	for _, t in { { 0, 14.3, 15, 0.9 }, { -7.2, 7, 0.9, 14.6 }, { 7.2, 7, 0.9, 14.6 } } do
		table.insert(out, { n = "Trim", s = "Block", u = u + t[1], y = t[2], v = f - 0.1, w = t[3], h = t[4], d = 0.3, c = TRIM, lod = "near" })
	end
	add(out, "Track", "Block", u, 14.9, f - 0.35, 30, 0.4, 0.3, "#3e3a36", { m = "Metal" })
	table.insert(out, { n = "Loft", s = "Block", u = u, y = H + 1.5, v = f - 0.1, w = 6, h = 6, d = 0.3, c = TRIM, lod = "near" })
	table.insert(out, { n = "Loft", s = "Block", u = u, y = H + 1.5, v = f - 0.2, w = 4.6, h = 4.6, d = 0.3, c = DARK, lod = "near" })
	-- A hay hood over the loft door, its pulley beam reaching out.
	add(out, "Hood", "Block", u, H + 5.6, f - 1.4, 7, 0.5, 3, roof, { rx = -0.25 })
	add(out, "Beam", "Block", u, H + 5, f - 1.6, 0.6, 0.6, 3.6, "#5d4037", { m = "Wood" })
	add(out, "Pulley", "Cylinder", u, H + 4.3, f - 3, 0.4, 0.9, 0.9, "#3e3a36", { m = "Metal" })
	-- White corner boards all round, a white band at the eaves.
	for _, cu in { -W / 2, W / 2 } do
		for _, cv in { -D / 2, D / 2 } do
			add(out, "Trim", "Block", u + cu, H / 2, v + cv, 0.9, H, 0.9, TRIM)
		end
	end
	for _, side in { -1, 1 } do
		add(out, "Trim", "Block", u, H - 0.3, v + side * (D / 2 + 0.2), W, 0.6, 0.3, TRIM)
	end
	-- Two windows down each side, a small door at the back.
	for _, side in { -1, 1 } do
		for _, wv in { -7, 7 } do
			window(out, u + side * (W / 2 + 0.15), 11, v + wv, 3.2, 3.2, side * HALF_PI)
		end
	end
	-- The back door, open: its frame round the doorway, the door swung out against the wall.
	for _, side in { -1, 1 } do
		add(out, "Trim", "Block", u + 8 + side * 2.75, 5.2, v + D / 2 + 0.25, 0.5, 7.4, 0.4, TRIM)
	end
	add(out, "Trim", "Block", u + 8, 9.95, v + D / 2 + 0.25, 6, 0.5, 0.4, TRIM)
	add(out, "BackDoor", "Block", u + 8 + 5.3, 5.8, v + D / 2 + 0.45, 5, 8, 0.3, DARK, { m = "WoodPlanks" })
	barnInside(out, u, v, W, H, D, seed)
	-- A louvred cupola on the ridge.
	local top = H + lower + 7
	add(out, "Cupola", "Block", u, top + 1.6, v, 5, 4, 5, red, { m = "WoodPlanks" })
	for _, side in { -1, 1 } do
		add(out, "Louvre", "Block", u, top + 1.8, v + side * 2.55, 3.2, 2.4, 0.15, "#f5f2ea")
		add(out, "Louvre", "Block", u + side * 2.55, top + 1.8, v, 0.15, 2.4, 3.2, "#f5f2ea")
	end
	gable(out, "CupolaRoof", u, top + 3.6, v, 5, 5, 2.4, roof, "near")
end

-- A grain silo: banded steel on a concrete base, a domed cap with a vent, a ladder up its front.
local function silo(out: { Piece }, u: number, v: number, h: number, dia: number)
	table.insert(out, { n = "Silo", s = "Cylinder", u = u, y = h / 2, v = v, w = h, h = dia, d = dia, rz = HALF_PI, c = "#b0bec5", m = "DiamondPlate", lod = "both", solid = true, shadow = true })
	table.insert(out, { n = "Dome", s = "Ball", u = u, y = h, v = v, w = dia, h = dia, d = dia, c = "#78909c", m = "Metal", lod = "both", shadow = true })
	add(out, "Base", "Cylinder", u, 0.7, v, 1.4, dia + 1.2, dia + 1.2, "#9e9a92", { rz = HALF_PI, m = "Concrete" })
	add(out, "Vent", "Cylinder", u, h + dia / 2 + 0.4, v, 1.2, 1.4, 1.4, "#90a4ae", { rz = HALF_PI, m = "Metal" })
	add(out, "Vent", "Ball", u, h + dia / 2 + 1.1, v, 1.6, 1.6, 1.6, "#78909c", { m = "Metal" })
	for k = 1, 4 do
		table.insert(out, { n = "Band", s = "Cylinder", u = u, y = h * k / 5, v = v, w = 0.6, h = dia + 0.3, d = dia + 0.3, rz = HALF_PI, c = "#90a4ae", m = "Metal", lod = "near" })
	end
	local lv = v - dia / 2 - 0.45
	for _, side in { -0.7, 0.7 } do
		add(out, "Ladder", "Block", u + side, h / 2 + 0.5, lv, 0.22, h - 1, 0.22, "#5f6b70", { m = "Metal" })
	end
	for y = 2, h - 1, 2.5 do
		add(out, "Rung", "Block", u, y, lv, 1.4, 0.18, 0.18, "#5f6b70", { m = "Metal" })
	end
end

-- A wooden fence round a rectangle u0..u1, v0..v1 (a gap for a gate on the road side).
local function fence(out: { Piece }, u0: number, u1: number, v0: number, v1: number)
	local function run(a: number, b: number, fixed: number, alongU: boolean, gap: boolean)
		local len = b - a
		local mid = (a + b) / 2
		local function rail(y: number, from: number, to: number)
			local l, m = to - from, (from + to) / 2
			if alongU then
				table.insert(out, { n = "Rail", s = "Block", u = m, y = y, v = fixed, w = l, h = 0.5, d = 0.4, c = WOOD, lod = "near", solid = y < 2 })
			else
				table.insert(out, { n = "Rail", s = "Block", u = fixed, y = y, v = m, w = 0.4, h = 0.5, d = l, c = WOOD, lod = "near", solid = y < 2 })
			end
		end
		if gap then
			rail(1.6, a, mid - 6)
			rail(3.2, a, mid - 6)
			rail(1.6, mid + 6, b)
			rail(3.2, mid + 6, b)
		else
			rail(1.6, a, b)
			rail(3.2, a, b)
		end
		local n = math.max(1, math.floor(len / 12))
		for k = 0, n do
			local at = a + len * k / n
			if gap and math.abs(at - mid) < 6 then
				continue
			end
			if alongU then
				table.insert(out, { n = "Post", s = "Block", u = at, y = 2, v = fixed, w = 0.8, h = 4, d = 0.8, c = WOOD, lod = "near" })
			else
				table.insert(out, { n = "Post", s = "Block", u = fixed, y = 2, v = at, w = 0.8, h = 4, d = 0.8, c = WOOD, lod = "near" })
			end
		end
	end
	run(u0, u1, v0, true, true)
	run(u0, u1, v1, true, false)
	run(v0, v1, u0, false, false)
	run(v0, v1, u1, false, false)
end

-- A round bale lying along u (turn: about up), with its rolled ends and twine.
local function roundBale(out: { Piece }, u: number, y: number, v: number, turn: number)
	local m: { Piece } = {}
	add(m, "Bale", "Cylinder", 0, 2.4, 0, 4.5, 4.8, 4.8, HAY, { m = "Fabric", solid = true })
	for _, e in { -2.27, 2.27 } do
		add(m, "BaleEnd", "Cylinder", e, 2.4, 0, 0.08, 4.1, 4.1, "#c79b38", { m = "Fabric" })
		add(m, "BaleCore", "Cylinder", e * 1.01, 2.4, 0, 0.08, 1.6, 1.6, "#b0862c", { m = "Fabric" })
	end
	for _, t in { -1.2, 1.2 } do
		add(m, "Twine", "Cylinder", t, 2.4, 0, 0.12, 4.86, 4.86, "#e9d9a6", { m = "Fabric" })
	end
	put(out, m, u, y, v, turn)
end

-- Round bales in rows of three along u (n of them), a little turned each.
local function bales(out: { Piece }, u: number, v: number, n: number, seed: number)
	for k = 1, n do
		roundBale(out, u + (k - 1) % 3 * 6.2, 0, v + math.floor((k - 1) / 3) * 6.6, (hash(seed, 10 + k) - 0.5) * 0.3)
	end
end

-- A square bale (along v) with its two twine bands.
local function squareBale(out: { Piece }, u: number, y: number, v: number, turn: number)
	local m: { Piece } = {}
	add(m, "Bale", "Block", 0, 0.8, 0, 2.4, 1.6, 3.6, "#dcbc5a", { m = "Fabric", solid = true })
	for _, t in { -0.8, 0.8 } do
		add(m, "Twine", "Block", 0, 0.8, t, 2.46, 1.66, 0.12, "#b8963c", { m = "Fabric" })
	end
	put(out, m, u, y, v, turn)
end

-- A stack of square bales: four, three on them, one on top.
local function baleStack(out: { Piece }, u: number, v: number, seed: number)
	for k = 0, 3 do
		squareBale(out, u + (k - 1.5) * 2.5, 0, v, (hash(seed, 170 + k) - 0.5) * 0.06)
	end
	for k = 0, 2 do
		squareBale(out, u + (k - 1) * 2.5, 1.6, v + 0.1, (hash(seed, 180 + k) - 0.5) * 0.08)
	end
	squareBale(out, u + 0.6, 3.2, v - 0.1, 0.12)
end

local TRACTORS = { { "#c62828", "#efe6d2" }, { "#2f6db5", "#dfe3e6" }, { "#e8711a", "#3d3d3d" }, { "#3d8b3d", "#e6e2d3" } }
local TYRE, STEEL, BLACK = "#1e1e1e", "#3b3f42", "#262626"

-- A farm tractor, facing -v, its tyres on y = 0: big lugged back wheels, a rounded bonnet with a
-- grille and lamps, an exhaust stack, mudguards and a glazed cab with a seat and steering wheel.
local function tractorModel(seed: number): { Piece }
	local o: { Piece } = {}
	local pick = TRACTORS[1 + math.floor(hash(seed, 30) * #TRACTORS)]
	local body, rim = pick[1], pick[2]
	-- Back wheels: tyre, chevron lugs round it, rim and hub.
	local RY, RV, R = 3.55, 2.6, 3.3
	for _, side in { -1, 1 } do
		local wu = side * 3.45
		add(o, "Tyre", "Cylinder", wu, RY, RV, 2.2, R * 2, R * 2, TYRE, { m = "Rubber", solid = true })
		for k = 0, 9 do
			local a = k * math.pi / 5
			add(o, "Lug", "Block", wu + (if k % 2 == 0 then 0.42 else -0.42) * side, RY + math.cos(a) * R, RV + math.sin(a) * R, 1.35, 0.55, 1.1, TYRE, { rx = a, m = "Rubber" })
		end
		add(o, "Rim", "Cylinder", wu + side * 0.06, RY, RV, 2.2, 4, 4, rim)
		add(o, "Hub", "Cylinder", wu + side * 0.2, RY, RV, 2.2, 1.5, 1.5, STEEL, { m = "Metal" })
	end
	add(o, "Axle", "Block", 0, RY, RV, 4.6, 1, 1, STEEL, { m = "Metal" })
	-- Front wheels on their axle.
	for _, side in { -1, 1 } do
		add(o, "Tyre", "Cylinder", side * 2.75, 1.85, -4.7, 1.3, 3.7, 3.7, TYRE, { m = "Rubber", solid = true })
		add(o, "Rim", "Cylinder", side * 2.8, 1.85, -4.7, 1.32, 2.1, 2.1, rim)
	end
	add(o, "Axle", "Block", 0, 1.85, -4.7, 4.4, 0.5, 0.6, STEEL, { m = "Metal" })
	-- Frame, engine and the rounded bonnet with a stripe down each side.
	add(o, "Frame", "Block", 0, 2.7, -1.4, 2.2, 1.3, 9.8, STEEL, { m = "Metal", solid = true })
	add(o, "Engine", "Block", 0, 3.5, -3.4, 2.1, 1.3, 4.8, BLACK, { m = "Metal" })
	add(o, "Bonnet", "Block", 0, 4.9, -3.4, 2.6, 1.6, 6.2, body, { solid = true })
	add(o, "Bonnet", "Cylinder", 0, 5.7, -3.4, 6.2, 2.6, 2.6, body, { ry = HALF_PI })
	add(o, "Stripe", "Block", 0, 4.55, -3.4, 2.66, 0.3, 6.0, rim)
	-- Grille in a bright surround, lamps either side, a weight block up front.
	add(o, "Surround", "Block", 0, 5.05, -6.5, 2.75, 3.1, 0.2, "#d4d8db", { m = "Metal" })
	add(o, "Grille", "Block", 0, 5.0, -6.6, 2.2, 2.5, 0.2, BLACK, { m = "DiamondPlate" })
	for _, side in { -1, 1 } do
		add(o, "Lamp", "Cylinder", side * 1.35, 5.6, -5.9, 0.35, 0.85, 0.85, "#fff3c4", { ry = HALF_PI, m = "Glass" })
	end
	add(o, "Weights", "Block", 0, 2.7, -7.0, 3.2, 1.3, 0.9, STEEL, { m = "DiamondPlate" })
	-- Exhaust stack and air intake on the bonnet.
	add(o, "Exhaust", "Cylinder", 0.75, 8.1, -4.8, 3.6, 0.5, 0.5, BLACK, { rz = HALF_PI, m = "Metal" })
	add(o, "Muffler", "Cylinder", 0.75, 7.3, -4.8, 1.4, 0.8, 0.8, BLACK, { rz = HALF_PI, m = "Metal" })
	add(o, "Intake", "Cylinder", -0.75, 7.4, -4.2, 2, 0.45, 0.45, BLACK, { rz = HALF_PI, m = "Metal" })
	add(o, "Intake", "Ball", -0.75, 8.5, -4.2, 0.75, 0.75, 0.75, BLACK, { m = "Metal" })
	-- Cowl and the cab's floor between the back wheels.
	add(o, "Cowl", "Block", 0, 5.9, -0.4, 2.5, 1.6, 1.4, body)
	add(o, "Floor", "Block", 0, 5.5, 2.4, 4.5, 0.4, 4.4, STEEL, { m = "DiamondPlate" })
	-- Mudguards over the back wheels: a top and a slope down at each end.
	for _, side in { -1, 1 } do
		local wu = side * 3.45
		add(o, "Guard", "Block", wu, 7.55, RV, 2.6, 0.35, 3.4, body)
		add(o, "Guard", "Block", wu, 6.85, RV - 2.6, 2.6, 0.35, 2.2, body, { rx = -0.75 })
		add(o, "Guard", "Block", wu, 6.85, RV + 2.6, 2.6, 0.35, 2.2, body, { rx = 0.75 })
	end
	-- The cab: four posts, a two-tone roof with a beacon, glass all round.
	for _, cu in { -2.15, 2.15 } do
		for _, cv in { 0.5, 4.3 } do
			add(o, "Post", "Block", cu, 8.1, cv, 0.3, 4.8, 0.3, BLACK, { m = "Metal" })
		end
	end
	add(o, "Roof", "Block", 0, 10.65, 2.4, 5.3, 0.45, 4.9, body, { solid = true })
	add(o, "Roof", "Block", 0, 11, 2.4, 4.7, 0.3, 4.3, rim)
	add(o, "Beacon", "Cylinder", 1.8, 11.4, 3.9, 0.5, 0.6, 0.6, "#ffb300", { rz = HALF_PI, m = "Glass" })
	add(o, "Glass", "Block", 0, 8.1, 0.5, 4.0, 4.5, 0.1, GLASS, { m = "Glass", t = 0.55 })
	add(o, "Glass", "Block", 0, 8.1, 4.3, 4.0, 4.5, 0.1, GLASS, { m = "Glass", t = 0.55 })
	for _, cu in { -2.15, 2.15 } do
		add(o, "Glass", "Block", cu, 8.9, 2.4, 0.1, 2.9, 3.5, GLASS, { m = "Glass", t = 0.55 })
	end
	-- Seat and steering wheel.
	add(o, "Seat", "Block", 0, 6.0, 3.0, 1.8, 0.5, 1.6, BLACK, { m = "Leather" })
	add(o, "Seat", "Block", 0, 7.0, 3.75, 1.8, 1.8, 0.4, BLACK, { m = "Leather", rx = 0.15 })
	add(o, "Column", "Block", 0, 6.7, 1.0, 0.25, 1.9, 0.25, BLACK, { rx = 0.5 })
	add(o, "Wheel", "Cylinder", 0, 7.6, 1.45, 0.15, 1.6, 1.6, BLACK, { ry = HALF_PI, rz = -1.0 })
	-- Hitch at the back, on a drawbar from the frame's end.
	add(o, "Drawbar", "Block", 0, 2.7, 4.3, 0.6, 0.45, 1.8, STEEL, { m = "Metal" })
	add(o, "Hitch", "Block", 0, 2.7, 5.8, 1.6, 0.6, 1.4, STEEL, { m = "Metal" })
	return o
end

local function tractor(out: { Piece }, u: number, v: number, seed: number, yaw: number?)
	put(out, tractorModel(seed), u, FarmProps.SINK, v, yaw or 0)
end

-- A hay wagon (front at -v, its drawbar reaching to v = -9.5): a plank bed on four wheels, a rack
-- at the front, low sides, two round bales aboard.
local function wagonModel(): { Piece }
	local o: { Piece } = {}
	for _, wv in { -3.1, 3.1 } do
		for _, side in { -1, 1 } do
			add(o, "Tyre", "Cylinder", side * 2.75, 1.45, wv, 1, 2.9, 2.9, TYRE, { m = "Rubber", solid = true })
			add(o, "Rim", "Cylinder", side * 2.78, 1.45, wv, 1.02, 1.5, 1.5, "#c9c9c9", { m = "Metal" })
		end
		add(o, "Axle", "Block", 0, 1.45, wv, 5.2, 0.45, 0.45, STEEL, { m = "Metal" })
	end
	add(o, "Frame", "Block", 0, 2.45, 0, 4.6, 0.6, 9.6, STEEL, { m = "Metal" })
	add(o, "Bed", "Block", 0, 3.0, 0, 6.2, 0.5, 10.2, "#a1795a", { m = "WoodPlanks", solid = true })
	for _, side in { -1, 1 } do
		add(o, "Side", "Block", side * 2.95, 3.85, 0, 0.3, 1.2, 10.2, "#8a6446", { m = "WoodPlanks" })
	end
	for _, ru in { -2.8, 2.8 } do
		add(o, "RackPost", "Block", ru, 5.2, -4.95, 0.4, 4.4, 0.4, "#8a6446", { m = "Wood" })
	end
	for _, ry in { 4.6, 5.8, 7.0 } do
		add(o, "Rack", "Block", 0, ry, -4.95, 6, 0.4, 0.3, "#8a6446", { m = "Wood" })
	end
	add(o, "Drawbar", "Block", 0, 2.3, -7.2, 0.45, 0.45, 4.6, STEEL, { m = "Metal" })
	roundBale(o, 0, 3.25, -2.3, 0)
	roundBale(o, 0, 3.25, 2.4, 0.05)
	return o
end

-- A cow, facing -v, hooves on y = 0: patched hide, pink muzzle, horns, ears, udder, a tufted tail.
local function cowModel(hide: string, patch: string): { Piece }
	local o: { Piece } = {}
	add(o, "Cow", "Block", 0, 3.6, 0, 2.8, 2.6, 5.4, hide, { solid = true })
	add(o, "Patch", "Block", 0, 3.9, 0.9, 2.86, 1.5, 1.8, patch)
	add(o, "Patch", "Block", 0, 3.1, -1.4, 2.86, 1.1, 1.3, patch)
	add(o, "Patch", "Block", 0.5, 4.3, 2.0, 1.6, 0.9, 1.2, patch)
	add(o, "Neck", "Block", 0, 4.1, -3.0, 1.7, 1.9, 1.3, hide)
	add(o, "Head", "Block", 0, 4.5, -3.95, 1.6, 1.7, 1.9, hide)
	add(o, "Muzzle", "Block", 0, 4.0, -5.05, 1.5, 1.0, 0.7, "#eeb3a3")
	for _, side in { -1, 1 } do
		add(o, "Nostril", "Block", side * 0.35, 4.15, -5.42, 0.25, 0.25, 0.06, "#7a4a40")
		add(o, "Eye", "Block", side * 0.82, 4.85, -4.45, 0.06, 0.32, 0.32, "#1a1a1a")
		add(o, "Horn", "Block", side * 0.95, 5.45, -3.6, 0.8, 0.26, 0.26, "#efe6d2", { rz = side * 0.55 })
		add(o, "Ear", "Block", side * 1.15, 4.95, -3.3, 0.8, 0.32, 0.55, patch, { rz = side * -0.25 })
	end
	for _, l in { { -0.85, -1.95 }, { 0.85, -1.95 }, { -0.85, 1.95 }, { 0.85, 1.95 } } do
		add(o, "Leg", "Block", l[1], 1.4, l[2], 0.72, 1.9, 0.72, hide)
		add(o, "Hoof", "Block", l[1], 0.22, l[2], 0.78, 0.44, 0.8, "#3a2e28")
	end
	add(o, "Udder", "Block", 0, 2.1, 1.3, 1.1, 0.65, 1.1, "#eeb3a3")
	add(o, "Tail", "Block", 0, 3.4, 2.78, 0.22, 2.4, 0.22, hide, { rx = 0.12 })
	add(o, "Tuft", "Ball", 0, 2.15, 2.92, 0.6, 0.6, 0.6, patch)
	return o
end

local COWS = { { "#fafafa", "#1f1f1f" }, { "#8a5a3c", "#f3ece2" }, { "#f3ece2", "#7a4b2e" } }

local function cow(out: { Piece }, u: number, v: number, turn: number, seed: number?)
	local pick = COWS[1 + math.floor(hash(seed or 1, 77) * #COWS)]
	put(out, cowModel(pick[1], pick[2]), u, FarmProps.SINK, v, -turn)
end

-- A pig, facing -v: pink body, snout, floppy ears, curly tail.
local function pigModel(): { Piece }
	local o: { Piece } = {}
	local PINK = "#f2a7a0"
	add(o, "Pig", "Block", 0, 1.85, 0, 2.3, 2.0, 3.8, PINK, { solid = true })
	add(o, "Head", "Block", 0, 2.1, -2.35, 1.7, 1.6, 1.1, PINK)
	add(o, "Snout", "Cylinder", 0, 1.85, -3.0, 0.45, 0.95, 0.95, "#e58f88", { ry = HALF_PI })
	for _, side in { -1, 1 } do
		add(o, "Nostril", "Block", side * 0.18, 1.85, -3.24, 0.14, 0.2, 0.04, "#8a4b46")
		add(o, "Eye", "Block", side * 0.45, 2.5, -2.91, 0.22, 0.22, 0.04, "#1a1a1a")
		add(o, "Ear", "Block", side * 0.6, 2.95, -2.25, 0.6, 0.15, 0.6, "#e58f88", { rx = -0.6, rz = side * -0.3 })
	end
	for _, l in { { -0.7, -1.3 }, { 0.7, -1.3 }, { -0.7, 1.3 }, { 0.7, 1.3 } } do
		add(o, "Leg", "Block", l[1], 0.45, l[2], 0.55, 0.9, 0.55, "#e58f88")
	end
	add(o, "Tail", "Block", 0, 2.4, 2.0, 0.15, 0.5, 0.15, "#e58f88", { rx = 0.6 })
	add(o, "Tail", "Block", 0.15, 2.7, 2.15, 0.35, 0.15, 0.15, "#e58f88")
	return o
end

-- A pig pen: a fenced mud patch, a trough, a little shelter, pigs.
local function pigPen(out: { Piece }, u: number, v: number, seed: number, winter: boolean)
	local W, D = 16, 12
	add(out, "Mud", "Block", u, 0.45, v, W - 1, 0.5, D - 1, if winter then "#d9dde0" else "#6b4a33", { m = if winter then "Snow" else "Mud" })
	for _, side in { -1, 1 } do
		for _, ry in { 1.4, 2.8 } do
			add(out, "Rail", "Block", u, ry, v + side * D / 2, W, 0.4, 0.3, WOOD, { m = "Wood", solid = ry < 2 })
			add(out, "Rail", "Block", u + side * W / 2, ry, v, 0.3, 0.4, D, WOOD, { m = "Wood", solid = ry < 2 })
		end
		for k = -2, 2 do
			add(out, "Post", "Block", u + k * W / 4, 1.7, v + side * D / 2, 0.5, 3.4, 0.5, WOOD, { m = "Wood" })
		end
		add(out, "Post", "Block", u + side * W / 2, 1.7, v, 0.5, 3.4, 0.5, WOOD, { m = "Wood" })
	end
	-- Shelter at the back corner and a trough by the front rail.
	add(out, "Shelter", "Block", u + W / 2 - 3, 1.8, v + D / 2 - 2.5, 5, 3.6, 4, "#9c6b4a", { m = "WoodPlanks", solid = true })
	add(out, "ShelterRoof", "Block", u + W / 2 - 3, 3.9, v + D / 2 - 2.5, 5.6, 0.4, 4.8, if winter then SNOW else "#5d4037", { rx = 0.18 })
	add(out, "Trough", "Block", u - 3, 1.0, v - D / 2 + 1.4, 5, 0.9, 1.4, "#7d5a42", { m = "WoodPlanks" })
	add(out, "Water", "Block", u - 3, 1.36, v - D / 2 + 1.4, 4.4, 0.2, 0.9, "#6fa8c8", { m = "Glass" })
	for k, at in { { -5, -0.5 }, { -0.5, 2 }, { 4, -2 } } do
		put(out, pigModel(), u + at[1], FarmProps.SINK, v + at[2], hash(seed, 190 + k) * math.pi * 2)
	end
end

-- A sheep, facing -v: a woolly body of puffs, dark face and legs.
local function sheepModel(winter: boolean): { Piece }
	local o: { Piece } = {}
	local wool = if winter then "#ece7dc" else "#f5f1e8"
	local face = "#3e3a36"
	add(o, "Sheep", "Block", 0, 2.5, 0, 2.2, 1.7, 3.2, wool, { m = "Fabric" })
	for _, b in { { 0, 2.6, 0.9, 2.8 }, { 0, 2.6, -0.8, 2.7 }, { 0, 3.3, 0.1, 2.3 }, { 0.6, 2.9, 1.5, 1.9 }, { -0.6, 2.9, 1.5, 1.9 } } do
		add(o, "Wool", "Ball", b[1], b[2], b[3], b[4], b[4], b[4], wool, { m = "Fabric" })
	end
	add(o, "Head", "Block", 0, 3.0, -2.4, 1.1, 1.3, 1.3, face, { rx = -0.3 })
	add(o, "Topknot", "Ball", 0, 3.75, -2.15, 1.05, 1.05, 1.05, wool, { m = "Fabric" })
	for _, side in { -1, 1 } do
		add(o, "Ear", "Block", side * 0.8, 3.35, -2.15, 0.75, 0.25, 0.4, face, { rz = side * -0.3 })
		add(o, "Eye", "Block", side * 0.56, 3.25, -2.7, 0.05, 0.22, 0.22, "#f0e6c8")
	end
	for _, l in { { -0.7, -1.1 }, { 0.7, -1.1 }, { -0.7, 1.1 }, { 0.7, 1.1 } } do
		add(o, "Leg", "Block", l[1], 0.8, l[2], 0.42, 1.6, 0.42, face)
	end
	return o
end

-- A horse (deer: smaller, with antlers and a white scut), facing -v.
local function horseModel(coat: string, mane: string, deer: boolean): { Piece }
	local o: { Piece } = {}
	local k = if deer then 0.78 else 1
	local function a(n: string, s: string, u: number, y: number, v: number, w: number, h: number, d: number, c: string, extra: { [string]: any }?)
		add(o, n, s, u * k, y * k, v * k, w * k, h * k, d * k, c, extra)
	end
	a("Body", "Block", 0, 5.0, 0, 2.4, 2.6, 6.2, coat, { solid = true })
	a("Chest", "Ball", 0, 5.0, -2.4, 2.38, 2.38, 2.38, coat)
	a("Rump", "Ball", 0, 5.2, 2.3, 2.38, 2.38, 2.38, coat)
	a("Neck", "Block", 0, 6.9, -3.3, 1.3, 3.4, 1.7, coat, { rx = -0.5 })
	a("Head", "Block", 0, 8.3, -4.6, 1.2, 1.3, 2.8, coat, { rx = -0.4 })
	a("Muzzle", "Block", 0, 7.75, -5.75, 1.05, 1.0, 0.8, if deer then "#2b2420" else "#4a3a32", { rx = -0.4 })
	for _, side in { -1, 1 } do
		a("Eye", "Block", side * 0.61, 8.55, -4.75, 0.05, 0.3, 0.3, "#151515")
		if deer then
			a("Ear", "Block", side * 0.85, 9.1, -3.75, 1.0, 0.4, 0.2, coat, { rz = side * 0.35 })
			a("Antler", "Block", side * 0.5, 10.2, -3.55, 0.22, 2.2, 0.22, "#d7ccc8", { rz = side * -0.35 })
			a("Tine", "Block", side * 0.95, 10.6, -3.9, 0.2, 1.1, 0.2, "#d7ccc8", { rz = side * -0.6, rx = -0.5 })
			a("Tine", "Block", side * 0.7, 9.8, -3.95, 0.2, 0.9, 0.2, "#d7ccc8", { rx = -0.7 })
		else
			a("Ear", "Block", side * 0.38, 9.25, -3.55, 0.3, 0.75, 0.3, coat, { rz = side * -0.15 })
		end
	end
	if deer then
		a("Belly", "Block", 0, 3.85, 0, 2.0, 0.5, 4.6, "#efe6da")
		a("Scut", "Block", 0, 5.5, 3.75, 0.7, 1.0, 0.4, "#f5f0e8", { rx = 0.4 })
	else
		a("Mane", "Block", 0, 7.3, -2.6, 0.45, 3.4, 0.6, mane, { rx = -0.5 })
		a("Forelock", "Block", 0, 9.0, -4.1, 0.5, 0.5, 0.7, mane)
		a("Tail", "Block", 0, 4.6, 3.45, 0.6, 3.2, 0.7, mane, { rx = 0.3 })
	end
	for _, l in { { -0.75, -2.4 }, { 0.75, -2.4 }, { -0.75, 2.3 }, { 0.75, 2.3 } } do
		a("Leg", "Block", l[1], 2.1, l[2], 0.6, 3.4, 0.62, coat)
		a("Hoof", "Block", l[1], 0.2, l[2], 0.68, 0.4, 0.7, "#2a2420")
	end
	return o
end

-- A hen, facing -v: round body, tail feathers, comb, beak, wattle, legs.
local function henModel(feather: string): { Piece }
	local o: { Piece } = {}
	add(o, "Hen", "Ball", 0, 1.15, 0, 1.5, 1.5, 1.5, feather)
	add(o, "Tail", "Wedge", 0, 1.6, 0.75, 0.45, 1.0, 0.8, feather)
	add(o, "Head", "Ball", 0, 2.0, -0.6, 0.85, 0.85, 0.85, feather)
	add(o, "Comb", "Block", 0, 2.5, -0.6, 0.15, 0.4, 0.55, "#d32f2f")
	add(o, "Beak", "Block", 0, 1.95, -1.08, 0.25, 0.22, 0.35, "#f9a825")
	add(o, "Wattle", "Block", 0, 1.62, -0.95, 0.15, 0.35, 0.2, "#d32f2f")
	for _, side in { -1, 1 } do
		add(o, "Leg", "Block", side * 0.3, 0.25, 0, 0.12, 0.5, 0.12, "#f9a825")
	end
	return o
end

-- A bird in flight, facing -v (its wings carry flap = side, so client/Farmland beats them).
local function birdModel(): { Piece }
	local o: { Piece } = {}
	add(o, "Bird", "Block", 0, 0, 0, 0.6, 0.6, 1.6, "#37474f")
	add(o, "Head", "Ball", 0, 0.2, -0.9, 0.55, 0.55, 0.55, "#2b3539")
	add(o, "Beak", "Block", 0, 0.15, -1.25, 0.15, 0.15, 0.3, "#f9a825")
	add(o, "Tail", "Block", 0, 0.05, 1.05, 0.8, 0.1, 0.6, "#2b3539")
	for _, side in { -1, 1 } do
		add(o, "Wing", "Block", side * 1.4, 0.1, 0.1, 2.4, 0.12, 1, "#455a64", { flap = side })
	end
	return o
end

-- One of the towns' own trees (client/TownTrees: the pine's layered boughs or the oak's, round a
-- real trunk, snow on the branches in winter), height studs tall, its foot at (u, y, v). It was a
-- ball on a stick or a stack of flat discs, which read as placeholders beside the towns' trees.
local TREE_H = { pine = 17.5, oak = 17.6 }
local function townTree(out: { Piece }, kind: string, u: number, y: number, v: number, height: number, turn: number, lod: string)
	local sc = height / TREE_H[kind]
	table.insert(out, { n = "Tree", s = "Model", tree = kind, u = u, y = y, v = v, sc = sc, ry = turn, w = 13 * sc, h = height, d = 13 * sc, c = if kind == "pine" then PINE else "#4f8a33", lod = lod, solid = true })
end

-- A leafy tree, about 1.5 size tall (fruit dotted round an orchard's crown, but not in winter).
local function tree(out: { Piece }, u: number, v: number, size: number, winter: boolean, fruit: boolean, seed: number?)
	local turn = hash(seed or math.floor(u * 7 + v), 3) * math.pi * 2
	local height = size * 1.5
	townTree(out, "oak", u, 0, v, height, turn, "near")
	if fruit and not winter then
		-- (On the crown's surface: tree@1's leaves are a ball about 0.35 its height across, its
		-- middle about 0.62 its height up.)
		for k = 0, 3 do
			local a = turn + k * 1.6
			add(out, "Apple", "Ball", u + math.cos(a) * height * 0.3, height * (0.58 + (k % 2) * 0.08), v + math.sin(a) * height * 0.3, 0.9, 0.9, 0.9, "#d32f2f")
		end
	end
end

-- A windmill: a tapering white tower on a stone base, a gallery round it, a red cap, and four
-- latticed sails that turn (spars show from afar, the sail cloth up close).
local function windmill(out: { Piece }, u: number, v: number, seed: number)
	local H = 42
	table.insert(out, { n = "Tower", s = "Block", u = u, y = 7, v = v, w = 10, h = 14, d = 10, c = "#eceff1", m = "Plaster", lod = "both", solid = true, shadow = true })
	table.insert(out, { n = "Tower", s = "Block", u = u, y = 21, v = v, w = 8.8, h = 14, d = 8.8, c = "#eceff1", m = "Plaster", lod = "both", solid = true, shadow = true })
	table.insert(out, { n = "Tower", s = "Block", u = u, y = 35, v = v, w = 7.6, h = 14, d = 7.6, c = "#eceff1", m = "Plaster", lod = "both", solid = true, shadow = true })
	add(out, "Footing", "Block", u, 1.2, v, 10.8, 2.4, 10.8, "#8f8a84", { m = "Cobblestone" })
	-- Bands where the tower steps in, the gallery and its rail.
	for _, b in { { 14, 10.4 }, { 28, 9.2 } } do
		add(out, "Band", "Block", u, b[1], v, b[2], 0.6, b[2], "#b23a2e")
	end
	add(out, "Gallery", "Block", u, 27.6, v, 13, 0.5, 13, "#6d4c41", { m = "WoodPlanks" })
	for _, side in { -1, 1 } do
		add(out, "Rail", "Block", u, 29.4, v + side * 6.3, 13, 0.3, 0.3, "#5d4037", { m = "Wood" })
		add(out, "Rail", "Block", u + side * 6.3, 29.4, v, 0.3, 0.3, 13, "#5d4037", { m = "Wood" })
		for _, k in { -1, 1 } do
			add(out, "Post", "Block", u + side * 6.3, 28.6, v + k * 6.3, 0.35, 1.8, 0.35, "#5d4037", { m = "Wood" })
		end
	end
	table.insert(out, { n = "Cap", s = "Wedge", u = u, y = H + 2.5, v = v - 2, w = 9, h = 5, d = 4, c = "#b23a2e", m = "WoodPlanks", lod = "both" })
	table.insert(out, { n = "Cap", s = "Wedge", u = u, y = H + 2.5, v = v + 2, w = 9, h = 5, d = 4, ry = math.pi, c = "#b23a2e", m = "WoodPlanks", lod = "both" })
	-- (Axle, hub and sail cloth show from mid range too: spars alone read as a bare X floating
	-- in front of the tower.)
	add(out, "Axle", "Cylinder", u, H - 3, v - 5.4, 3.8, 1.2, 1.2, "#424242", { ry = HALF_PI, m = "Metal", lod = "both" })
	add(out, "Hub", "Ball", u, H - 3, v - 7.3, 2.4, 2.4, 2.4, "#424242", { m = "Metal", lod = "both" })
	-- The sails: each a spar from the hub with a latticed sail along one side of it.
	local speed = 0.12 + 0.1 * hash(seed, 40)
	for k = 0, 3 do
		local rz = k * HALF_PI
		table.insert(out, { n = "Spar", s = "Block", u = u, y = H - 3, v = v - 7.2, w = 0.8, h = 18, d = 0.5, rz = rz, su = 0, sy = 9, c = "#5d4037", m = "Wood", lod = "both", spin = speed })
		table.insert(out, { n = "Sail", s = "Block", u = u, y = H - 3, v = v - 7.4, w = 3.4, h = 14, d = 0.15, rz = rz, su = 2.1, sy = 10.5, c = "#f3ead8", m = "Fabric", lod = "both", spin = speed })
		for _, sy in { 6, 10.5, 15 } do
			table.insert(out, { n = "Lath", s = "Block", u = u, y = H - 3, v = v - 7.52, w = 3.6, h = 0.25, d = 0.12, rz = rz, su = 2.1, sy = sy, c = "#5d4037", m = "Wood", lod = "near", spin = speed })
		end
	end
	add(out, "DoorFrame", "Block", u, 3.9, v - 5.1, 4.4, 7.8, 0.3, "#5d4037", { m = "Wood" })
	add(out, "Door", "Block", u, 3.5, v - 5.2, 3.6, 7, 0.3, DARK, { m = "WoodPlanks" })
	for _, wy in { 11, 21, 34 } do
		local half = if wy < 14 then 5 elseif wy < 28 then 4.4 else 3.8
		window(out, u, wy, v - half - 0.15, 2.2, 2.6)
	end
end

-- A scarecrow: a post and crossbar in patched overalls and a shirt, straw at the cuffs, a stitched
-- sack face under a banded straw hat.
local function scarecrowAt(out: { Piece }, u: number, v: number, shirt: string, y0: number?)
	local y = y0 or 0
	local m: { Piece } = {}
	add(m, "Post", "Block", 0, 3.5, 0.3, 0.5, 7, 0.5, WOOD, { m = "Wood" })
	add(m, "Arms", "Block", 0, 5.6, 0.3, 6.4, 0.45, 0.45, WOOD, { m = "Wood" })
	for _, side in { -1, 1 } do
		add(m, "Leg", "Block", side * 0.55, 2.6, 0, 0.9, 2.6, 0.9, "#3d5a80", { m = "Fabric" })
		add(m, "Straw", "Block", side * 0.55, 1.15, 0, 0.7, 0.5, 0.7, HAY, { m = "Fabric", rz = side * 0.2 })
		add(m, "Sleeve", "Block", side * 1.9, 5.6, 0, 2.2, 0.95, 0.95, shirt, { m = "Fabric" })
		add(m, "Straw", "Block", side * 3.25, 5.45, 0, 0.6, 0.8, 0.6, HAY, { m = "Fabric", rz = side * -0.3 })
		add(m, "Eye", "Block", side * 0.35, 7.45, -0.86, 0.3, 0.3, 0.1, "#2b2420")
	end
	add(m, "Shirt", "Block", 0, 4.9, 0, 2.4, 2.6, 1.1, shirt, { m = "Fabric" })
	add(m, "Bib", "Block", 0, 4.6, -0.58, 1.4, 1.4, 0.1, "#3d5a80", { m = "Fabric" })
	add(m, "Patch", "Block", 0.6, 2.2, -0.47, 0.5, 0.5, 0.06, "#c0703a", { m = "Fabric" })
	add(m, "Head", "Ball", 0, 7.3, 0, 1.8, 1.8, 1.8, "#d7c29e", { m = "Fabric" })
	add(m, "Mouth", "Block", 0, 6.85, -0.82, 0.8, 0.1, 0.1, "#2b2420")
	add(m, "Straw", "Block", 0, 6.25, 0, 1.2, 0.4, 1.2, HAY, { m = "Fabric" })
	add(m, "Brim", "Cylinder", 0, 8.1, 0, 0.2, 3.4, 3.4, HAY, { rz = HALF_PI, m = "Fabric" })
	add(m, "Crown", "Cylinder", 0, 8.65, 0, 1.1, 1.7, 1.7, HAY, { rz = HALF_PI, m = "Fabric" })
	add(m, "Band", "Cylinder", 0, 8.35, 0, 0.3, 1.76, 1.76, "#b23a2e", { rz = HALF_PI, m = "Fabric" })
	put(out, m, u, y, v, 0)
end

-- A pine, about 1.2 size tall, its foot at (u, y, v). lodCrown: how far off it shows ("both":
-- from mid range too, as a lite copy).
local function pineAt(out: { Piece }, u: number, y: number, v: number, size: number, winter: boolean, lodCrown: string)
	townTree(out, "pine", u, y, v, size * 1.2, hash(math.floor(u * 7 + v * 3), 9) * math.pi * 2, if lodCrown == "both" then "both" else "near")
end

-- A sign arch over the drive where it meets the yard (v = -60), the farm's name on it.
local function gate(out: { Piece }, name: string, winter: boolean)
	local v = -62
	for _, side in { -1, 1 } do
		table.insert(out, { n = "GatePost", s = "Block", u = side * 9, y = 7, v = v, w = 1.4, h = 14, d = 1.4, c = WOOD, m = "Wood", lod = "near", solid = true })
	end
	table.insert(out, { n = "GateBeam", s = "Block", u = 0, y = 14.3, v = v, w = 21, h = 1.2, d = 1.4, c = WOOD, m = "Wood", lod = "near" })
	table.insert(out, { n = "GateSign", s = "Block", u = 0, y = 11.4, v = v - 0.2, w = 16, h = 3.6, d = 0.5, c = "#5d4037", m = "WoodPlanks", lod = "near", text = name })
	if winter then
		table.insert(out, { n = "Snow", s = "Block", u = 0, y = 15.05, v = v, w = 21, h = 0.3, d = 1.6, c = SNOW, m = "Snow", lod = "near" })
	end
end

-- A chicken coop on legs with a ramp, a nest box, a wire run, and hens pecking round it.
local function coop(out: { Piece }, u: number, v: number, seed: number, winter: boolean)
	table.insert(out, { n = "Coop", s = "Block", u = u, y = 4.5, v = v, w = 9, h = 5, d = 6, c = "#c9a26b", m = "WoodPlanks", lod = "near", solid = true, shadow = true })
	gable(out, "CoopRoof", u, 7, v, 9, 6, 3, if winter then SNOW else "#7b5e57", "near")
	for _, l in { { -4, -2.5 }, { 4, -2.5 }, { -4, 2.5 }, { 4, 2.5 } } do
		table.insert(out, { n = "Leg", s = "Block", u = u + l[1], y = 1, v = v + l[2], w = 0.6, h = 2, d = 0.6, c = WOOD, lod = "near" })
	end
	for _, cu in { -4.5, 4.5 } do
		add(out, "Trim", "Block", u + cu, 4.5, v - 3, 0.5, 5, 0.5, TRIM)
	end
	add(out, "Hatch", "Block", u - 2, 3.6, v - 3.1, 2, 2.2, 0.3, DARK)
	window(out, u + 2, 5, v - 3.15, 1.6, 1.6)
	table.insert(out, { n = "Ramp", s = "Wedge", u = u - 2, y = 1, v = v - 5.25, w = 2, h = 2, d = 4.5, c = WOOD, lod = "near" })
	add(out, "NestBox", "Block", u + 5.6, 4, v, 2.2, 2.4, 4, "#b48c5a", { m = "WoodPlanks" })
	add(out, "NestLid", "Block", u + 5.8, 5.3, v, 2.8, 0.3, 4.4, if winter then SNOW else "#7b5e57", { rz = -0.3 })
	-- The run: a wire pen in front, open towards the coop.
	local ru, rv, RW, RD = u - 2, v - 8.5, 12, 5
	for _, cu in { -RW / 2, RW / 2 } do
		for _, cv in { -RD / 2, RD / 2 } do
			add(out, "RunPost", "Block", ru + cu, 1.6, rv + cv, 0.35, 3.2, 0.35, WOOD, { m = "Wood" })
		end
		add(out, "Wire", "Block", ru + cu, 1.5, rv, 0.08, 2.8, RD, "#c9ced1", { m = "Metal", t = 0.65 })
	end
	add(out, "Wire", "Block", ru, 1.5, rv - RD / 2, RW, 2.8, 0.08, "#c9ced1", { m = "Metal", t = 0.65 })
	add(out, "RunRail", "Block", ru, 3.15, rv - RD / 2, RW, 0.25, 0.25, WOOD, { m = "Wood" })
	for k = 1, 4 do
		local a = hash(seed, 120 + k) * math.pi * 2
		local hen = if hash(seed, 130 + k) < 0.6 then "#fafafa" else "#a1683a"
		put(out, henModel(hen), ru - RW / 2 + k * 2.4, FarmProps.SINK, rv + (hash(seed, 135 + k) - 0.5) * 2.5, a)
	end
end

-- A kitchen garden: dark soil in a timber edge, rows of cabbages (pumpkins in autumn), bean
-- canes, a scarecrow keeping watch.
local function garden(out: { Piece }, u: number, v: number, seed: number, season: string?)
	local W, D = 18, 12
	add(out, "Soil", "Block", u, 0.6, v, W, 1.2, D, "#4e342e", { m = "Ground" })
	for _, side in { -1, 1 } do
		add(out, "Edge", "Block", u, 0.8, v + side * (D / 2 + 0.2), W + 0.8, 1, 0.4, WOOD, { m = "Wood" })
		add(out, "Edge", "Block", u + side * (W / 2 + 0.2), 0.8, v, 0.4, 1, D, WOOD, { m = "Wood" })
	end
	if season ~= "winter" then
		for r = 0, 3 do
			local rv = v - D / 2 + 1.8 + r * 2.8
			for k = 0, 4 do
				local pu = u - W / 2 + 2.2 + k * 3.2 + hash(seed, 140 + r * 5 + k) * 0.6
				if season == "fall" and r % 2 == 0 then
					add(out, "Pumpkin", "Ball", pu, 1.9, rv, 1.9, 1.9, 1.9, "#ef6c00")
					add(out, "Stalk", "Block", pu, 2.95, rv, 0.25, 0.5, 0.25, "#5d4037")
				elseif r == 3 then
					-- Bean canes: a little tepee of sticks wound in greens.
					add(out, "Cane", "Block", pu, 3.2, rv, 0.2, 4.4, 0.2, WOOD, { rz = 0.15 })
					add(out, "Beans", "Block", pu, 2.6, rv, 0.9, 3.0, 0.9, "#4f8a33", { m = "Grass" })
				else
					add(out, "Cabbage", "Ball", pu, 1.75, rv, 1.6, 1.6, 1.6, if season == "spring" then "#8bc34a" else "#6a9c3a", { m = "Grass" })
				end
			end
		end
	end
	scarecrowAt(out, u + W / 2 - 2, v + D / 2 - 2, if hash(seed, 150) < 0.5 then "#3f6ea8" else "#a83f3f", 1.2)
end

-- A woodpile under a little lean-to roof against the house's side wall.
local function woodpile(out: { Piece }, u: number, v: number, out_: number, winter: boolean)
	table.insert(out, { n = "Logs", s = "Block", u = u, y = 2, v = v, w = 3, h = 4, d = 10, c = "#8d6e63", m = "WoodPlanks", lod = "near", solid = true })
	-- Sloping down away from the wall (out_: which way is away, +1 or -1 along u).
	table.insert(out, { n = "LeanTo", s = "Block", u = u, y = 4.6, v = v, w = 4, h = 0.4, d = 11, rz = -0.25 * out_, c = if winter then SNOW else "#5d4037", lod = "near" })
end

-- A weathervane on a roof's ridge (y), a rooster on an arrow.
local function vane(out: { Piece }, u: number, y: number, v: number, seed: number)
	local a = hash(seed, 160) * math.pi * 2
	table.insert(out, { n = "VanePole", s = "Block", u = u, y = y + 2.5, v = v, w = 0.3, h = 5, d = 0.3, c = "#37474f", m = "Metal", lod = "near" })
	table.insert(out, { n = "Arrow", s = "Block", u = u, y = y + 4.2, v = v, w = 4, h = 0.25, d = 0.25, ry = a, c = "#37474f", m = "Metal", lod = "near" })
	table.insert(out, { n = "Rooster", s = "Block", u = u, y = y + 5.3, v = v, w = 1.8, h = 1.6, d = 0.2, ry = a, c = "#263238", m = "Metal", lod = "near" })
end

-- ---------------------------------------------------------------------------------------------
-- Life in the fields: hedgerow trees and bushes along the field margins, copses, and animals
-- (sheep, cows and horses grazing in pastures, deer by the copses, birds circling), cell by cell.
-- Static pieces are in the world's frame (u = x, v = z, y the ground's height); an animal's pieces
-- carry a = its index in the animals list and are in its own frame (facing -v, feet at y = 0).

FarmProps.CELL = 400

export type Animal = { kind: string, x: number, y: number, z: number, r: number, speed: number, phase: number }

-- Telephone poles along the Farm Loop's inner side (away from most farms), one every POLE_EVERY
-- studs: { x, y (the ground), z, yaw (the road's way: a part turned yaw runs its X along it), next
-- (a wire runs on to the next pole) }. None where another road, a farm's drive or downtown is.
local POLE_EVERY, POLE_OFF = 80, 21
-- How far a wire sags mid-span, and how many straight bits draw the sag.
local WIRE_SAG, WIRE_BITS = 2.4, 4
local poleCache: { any }? = nil
function FarmProps.poles(Land: any): { any }
	if poleCache then
		return poleCache
	end
	local road = Land.ROADS[Land.FARM_ROAD]
	local out = {}
	local s, nextAt = 0, 0
	for i = 2, #road do
		local a, b = road[i - 1], road[i]
		local seg = math.sqrt((b[1] - a[1]) ^ 2 + (b[2] - a[2]) ^ 2)
		while nextAt <= s + seg and seg > 0 do
			local f = (nextAt - s) / seg
			local x, z = a[1] + (b[1] - a[1]) * f, a[2] + (b[2] - a[2]) * f
			local tx, tz = (b[1] - a[1]) / seg, (b[2] - a[2]) / seg
			local nx, nz = tz, -tx
			if nx * x + nz * z > 0 then
				nx, nz = -nx, -nz
			end
			local px, pz = x + nx * POLE_OFF, z + nz * POLE_OFF
			local ok = Land.cityDistance(px, pz) > 60
			local h = 0
			if ok then
				local sm = Land.sample(px, pz)
				-- Its own road is POLE_OFF away; any nearer road is another one crossing.
				ok = sm.road > POLE_OFF - 3 and (sm.yard or 1000) > 6
				h = sm.h
			end
			table.insert(out, { x = px, y = h, z = pz, yaw = math.atan2(-tz, tx), ok = ok })
			nextAt += POLE_EVERY
		end
		s += seg
	end
	-- Keep the good ones; a wire runs on only between neighbours that both stand.
	local kept = {}
	for i, p in out do
		if p.ok then
			local q = out[i % #out + 1]
			table.insert(kept, { x = p.x, y = p.y, z = p.z, yaw = p.yaw, next = q.ok })
		end
	end
	poleCache = kept
	return kept
end

-- The pieces and animals of farmland cell (ix, iz) (CELL studs square from ix * CELL, iz * CELL).
-- Land: shared/Landscape.
function FarmProps.cell(Land: any, ix: number, iz: number, season: string?): ({ Piece }, { Animal })
	local out: { Piece } = {}
	local animals: { Animal } = {}
	local winter = season == "winter"
	local C = FarmProps.CELL
	local x0, z0 = ix * C, iz * C
	local function ground(x: number, z: number, clear: number): number?
		local m = math.max(math.abs(x), math.abs(z))
		if m < Land.COUNTRY + 120 or m > Land.REACH - 50 or Land.cityDistance(x, z) < 40 or Land.inRock(x, z, 10) or Land.clearing(x, z, clear) then
			return nil
		end
		local s = Land.sample(x, z)
		if s.road < 26 + clear or (s.yard or 1000) < 10 + clear or Land.camp(x, z) < 10 + clear or Land.campTrack(x, z) < Land.TRACK_HALF + 3 + clear then
			return nil
		end
		return s.h
	end
	local function oak(x: number, z: number, size: number, salt: number)
		local y = ground(x, z, size * 0.5)
		if not y then
			return
		end
		townTree(out, "oak", x, y, z, size * 1.45, hash(salt, 6) * math.pi * 2, "both")
	end
	local function bush(x: number, z: number, size: number)
		local y = ground(x, z, 2)
		if not y then
			return
		end
		table.insert(out, { n = "Bush", s = "Ball", u = x, y = y + size * 0.3, v = z, w = size, h = size, d = size, c = if winter then "#dfe6e9" else "#4a7f2e", m = if winter then "Snow" else "Grass", lod = "near" })
	end
	local seed = ix * 7919 + iz * 104729
	-- Anywhere in the countryside or the farmland (not only the fields): off roads, water, yards and
	-- downtown, on ground no steeper than steep (rise over run). The ground's height, or nil.
	local function wild(x: number, z: number, clear: number, steep: number): number?
		local m = math.max(math.abs(x), math.abs(z))
		if m < Land.INNER + 70 or m > Land.REACH - 50 or Land.cityDistance(x, z) < 40 or Land.underBridge(x, z) or Land.inRock(x, z, 10) or Land.clearing(x, z, clear) then
			return nil
		end
		local s = Land.sample(x, z)
		if s.road < Land.SHOULDER + 8 + clear or (s.yard or 1000) < 10 + clear or s.lake < 1.4 or (m > Land.REACH - Land.RIM and Land.camp(x, z) < 10 + clear) or Land.campTrack(x, z) < Land.TRACK_HALF + 3 + clear then
			return nil
		end
		local dx = Land.sample(x + 4, z).h - s.h
		local dz = Land.sample(x, z + 4).h - s.h
		if math.sqrt(dx * dx + dz * dz) / 4 > steep then
			return nil
		end
		return s.h
	end
	local snow = Land.snowLine(season)
	local function boulder(x: number, z: number, size: number, salt: number)
		local y = wild(x, z, size, 0.9)
		if not y then
			return
		end
		-- Bedded on the lowest ground under it, so no edge stands clear of a slope.
		for _, o in { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } do
			y = math.min(y, Land.sample(x + o[1] * size * 0.7, z + o[2] * size * 0.7).h)
		end
		local grey = if hash(salt, 1) < 0.5 then "#8a8580" else "#9b958c"
		local turn = hash(salt, 2) * math.pi
		local tilt = (hash(salt, 3) - 0.5) * 0.5
		table.insert(out, { n = "Rock", s = "Block", u = x, y = y + size * 0.12, v = z, w = size * 1.3, h = size * 0.8, d = size, ry = turn, rz = tilt, c = grey, m = "Slate", lod = "both", solid = true })
		-- A second, smaller stone leaning on it: a lumpy boulder rather than a box.
		local ox, oz = math.cos(turn) * size * 0.45, -math.sin(turn) * size * 0.45
		table.insert(out, { n = "Rock", s = "Block", u = x + ox, y = y + size * 0.05, v = z + oz, w = size * 0.8, h = size * 0.6, d = size * 0.75, ry = turn + 0.7, rz = -tilt - 0.15, c = if grey == "#8a8580" then "#9b958c" else "#8a8580", m = "Slate", lod = "both", solid = true })
		if winter and y < snow then
			-- Snow on top from any distance (a bare grey box on the white land looked out of place).
			-- (On the tilted top: its middle 0.42 size up the rock's own up, from the rock's middle.)
			local up = size * 0.42
			local side = -math.sin(tilt) * up
			table.insert(out, { n = "Snowcap", s = "Block", u = x + side * math.cos(turn), y = y + size * 0.12 + math.cos(tilt) * up, v = z - side * math.sin(turn), w = size * 1.1, h = size * 0.12, d = size * 0.8, ry = turn, rz = tilt, c = SNOW, m = "Snow", lod = "both" })
		end
	end
	local function wildTree(x: number, z: number, size: number, salt: number)
		local y = wild(x, z, size * 0.6, 0.55)
		if not y or y > snow - 25 then
			return
		end
		if hash(salt, 4) < 0.55 then
			pineAt(out, x, y, z, size * 1.5, winter, "both")
		else
			townTree(out, "oak", x, y, z, size * 1.45, hash(salt, 6) * math.pi * 2, "both")
		end
	end
	local midM = math.max(math.abs(x0 + C / 2), math.abs(z0 + C / 2))
	if midM < Land.COUNTRY + C / 2 then
		-- The countryside between the ring road and the farmland: rocks in clusters on the slopes,
		-- bushes and small stands of trees, so the hills aren't bare between the big trees.
		for k = 1, 4 do
			if hash(seed, 700 + k) < 0.75 then
				local cx, cz = x0 + 30 + hash(seed, 710 + k) * (C - 60), z0 + 30 + hash(seed, 720 + k) * (C - 60)
				for r = 1, 2 + math.floor(hash(seed, 730 + k) * 3) do
					local a = hash(seed, 740 + k * 8 + r) * math.pi * 2
					boulder(cx + math.cos(a) * r * 6, cz + math.sin(a) * r * 6, 4 + 7 * hash(seed, 760 + k * 8 + r), seed + k * 31 + r)
				end
			end
		end
		for k = 1, 16 do
			local x, z = x0 + hash(seed, 800 + k) * C, z0 + hash(seed, 820 + k) * C
			local y = wild(x, z, 3, 0.6)
			if y and y < snow then
				local size = 4 + 4 * hash(seed, 840 + k)
				table.insert(out, { n = "Bush", s = "Ball", u = x, y = y + size * 0.3, v = z, w = size, h = size, d = size, c = if winter then "#dfe6e9" else (if k % 2 == 0 then "#4a7f2e" else "#5b8f37"), m = if winter then "Snow" else "Grass", lod = "near" })
			end
		end
		for st = 0, 1 do
			local o = st * 50
			if hash(seed, 860 + o) < 0.7 then
				local cx, cz = x0 + 60 + hash(seed, 861 + o) * (C - 120), z0 + 60 + hash(seed, 862 + o) * (C - 120)
				for k = 1, 4 + math.floor(hash(seed, 863 + o) * 5) do
					local a, r = hash(seed, 870 + o + k) * math.pi * 2, 6 + hash(seed, 880 + o + k) * 30
					wildTree(cx + math.cos(a) * r, cz + math.sin(a) * r, 9 + 7 * hash(seed, 890 + o + k), seed + 900 + o + k)
				end
			end
		end
		return out, animals
	end
	-- The scree at the foot of the rim's cliffs (Landscape.rim): boulders fallen from the cliffs in
	-- heaps, stands of pines, the odd lone rock out in front.
	if midM > Land.REACH - Land.RIM - C then
		local function onScree(x: number, z: number): boolean
			return Land.rim(x, z) > 1
		end
		for k = 1, 6 do
			if hash(seed, 1300 + k) < 0.8 then
				local cx, cz = x0 + 20 + hash(seed, 1310 + k) * (C - 40), z0 + 20 + hash(seed, 1320 + k) * (C - 40)
				if onScree(cx, cz) then
					for r = 0, 2 + math.floor(hash(seed, 1330 + k) * 4) do
						local a = hash(seed, 1340 + k * 8 + r) * math.pi * 2
						local size = 3 + 9 * hash(seed, 1360 + k * 8 + r) ^ 1.5
						boulder(cx + math.cos(a) * r * 7, cz + math.sin(a) * r * 7, size, seed + 1380 + k * 8 + r)
					end
				end
			end
		end
		for st = 0, 2 do
			local o = st * 40
			if hash(seed, 1400 + o) < 0.65 then
				local cx, cz = x0 + 40 + hash(seed, 1401 + o) * (C - 80), z0 + 40 + hash(seed, 1402 + o) * (C - 80)
				if onScree(cx, cz) then
					for k = 1, 5 + math.floor(hash(seed, 1403 + o) * 6) do
						local a, r = hash(seed, 1410 + o + k) * math.pi * 2, 8 + hash(seed, 1420 + o + k) * 34
						local x, z = cx + math.cos(a) * r, cz + math.sin(a) * r
						local y = wild(x, z, 6, 0.7)
						if y then
							pineAt(out, x, y, z, 12 + 10 * hash(seed, 1430 + o + k), winter, "both")
						end
					end
				end
			end
		end
	end
	-- Woods and rocks on the farmland's knolls (Landscape.knoll): the higher, the thicker.
	for k = 1, 14 do
		local x, z = x0 + hash(seed, 1000 + k) * C, z0 + hash(seed, 1020 + k) * C
		local w = Land.knoll(x, z)
		if w > 0.35 and hash(seed, 1040 + k) < w then
			wildTree(x, z, 11 + 9 * hash(seed, 1060 + k), seed + 1080 + k)
		elseif w > 0.5 and hash(seed, 1100 + k) < 0.35 then
			boulder(x, z, 4 + 6 * hash(seed, 1120 + k), seed + 1140 + k)
		end
	end
	-- A post-and-rail fence round part of a pasture, following the ground.
	if hash(seed, 1200) < 0.6 then
		local FZr = Land.FIELD_Z
		local row = math.floor((z0 + 20 + hash(seed, 1201) * (C - 40)) / FZr)
		local z = row * FZr + Land.FIELD_MARGIN + 1
		if z > z0 and z < z0 + C then
			local x = x0 + 4
			local prev: { number }? = nil
			while x < x0 + C - 4 do
				local y = ground(x, z, 2)
				local pasture = Land.fieldKind(x, z + 8) == "pasture"
				if y and pasture then
					table.insert(out, { n = "Post", s = "Block", u = x, y = y + 2, v = z, w = 0.8, h = 4, d = 0.8, c = WOOD, lod = "near" })
					if prev then
						local dx, dy = x - prev[1], y - prev[2]
						local len = math.sqrt(dx * dx + dy * dy)
						for _, ry in { 1.6, 3.2 } do
							table.insert(out, { n = "Rail", s = "Block", u = (x + prev[1]) / 2, y = (y + prev[2]) / 2 + ry, v = z, w = len, h = 0.5, d = 0.4, rz = math.atan2(dy, dx), c = WOOD, lod = "near" })
						end
					end
					prev = { x, y }
				else
					prev = nil
				end
				x += 12
			end
		end
	end
	-- Hedgerows: along each field row's margin that crosses the cell.
	local FZ = Land.FIELD_Z
	for row = math.ceil(z0 / FZ), math.floor((z0 + C - 1) / FZ) do
		local z = row * FZ + 2.5
		local x = x0 + 13
		local k = 0
		while x < x0 + C do
			k += 1
			local h = hash(seed + row, k)
			if h < 0.2 then
				oak(x + h * 20, z, 11 + 7 * hash(seed, k + 50), seed + k)
			elseif h < 0.42 then
				bush(x + h * 10, z, 4 + 3 * hash(seed, k + 70))
			end
			x += 26
		end
	end
	-- A copse now and then, and deer by it.
	local copse: { number }? = nil
	if hash(seed, 1) < 0.55 then
		local cx, cz = x0 + 80 + hash(seed, 2) * (C - 160), z0 + 80 + hash(seed, 3) * (C - 160)
		local n = 6 + math.floor(hash(seed, 4) * 6)
		-- Some copses are a stand of pines, most a mix.
		local pines = if hash(seed, 5) < 0.25 then 0.9 else 0.3
		for k = 1, n do
			local a, r = hash(seed, 10 + k) * math.pi * 2, 8 + hash(seed, 20 + k) * 38
			local x, z, size = cx + math.cos(a) * r, cz + math.sin(a) * r, 12 + 8 * hash(seed, 30 + k)
			if hash(seed, 40 + k) < pines then
				local y = ground(x, z, size * 0.5)
				if y then
					pineAt(out, x, y, z, size * 1.5, winter, "both")
				end
			else
				oak(x, z, size, seed + 100 + k)
			end
		end
		copse = { cx, cz }
	end
	local function herd(kind: string, cx: number, cz: number, n: number, spread: number)
		for k = 1, n do
			local x = cx + (hash(seed, 200 + k) - 0.5) * spread
			local z = cz + (hash(seed, 220 + k) - 0.5) * spread
			local y = ground(x, z, 12)
			if not y then
				continue
			end
			local a = #animals + 1
			local first = #out + 1
			if kind == "sheep" then
				put(out, sheepModel(winter), 0, 0, 0, 0)
			elseif kind == "cow" then
				local pick = COWS[1 + math.floor(hash(seed, 230 + k) * #COWS)]
				put(out, cowModel(pick[1], pick[2]), 0, 0, 0, 0)
			elseif kind == "horse" then
				local coats = { { "#6d4c41", "#2b1d17" }, { "#3e2723", "#1a1210" }, { "#bcaaa4", "#f0ebe6" }, { "#8d6e63", "#3e2723" } }
				local coat = coats[1 + math.floor(hash(seed, 240 + k) * #coats)]
				put(out, horseModel(coat[1], coat[2], false), 0, 0, 0, 0)
			elseif kind == "deer" then
				put(out, horseModel("#a1887f", "#a1887f", true), 0, 0, 0, 0)
			else
				put(out, birdModel(), 0, 0, 0, 0)
			end
			for q = first, #out do
				out[q].a = a
			end
			local isBird = kind == "bird"
			table.insert(animals, {
				kind = kind,
				x = x,
				y = if isBird then y + 38 + hash(seed, 260 + k) * 14 else y,
				z = z,
				r = if isBird then 40 + hash(seed, 280 + k) * 40 else 3 + hash(seed, 280 + k) * 8,
				speed = (if hash(seed, 300 + k) < 0.5 then -1 else 1) * (if isBird then 0.22 + 0.1 * hash(seed, 320 + k) else 0.03 + 0.05 * hash(seed, 320 + k)),
				phase = hash(seed, 340 + k) * math.pi * 2,
			})
		end
	end
	-- Grazing: a herd in a pasture, if the cell has one.
	for k = 1, 4 do
		local x, z = x0 + 40 + hash(seed, 400 + k) * (C - 80), z0 + 40 + hash(seed, 420 + k) * (C - 80)
		if Land.fieldKind(x, z) == "pasture" and ground(x, z, 20) then
			local h = hash(seed, 440)
			if h < 0.45 then
				herd("sheep", x, z, 5 + math.floor(hash(seed, 441) * 4), 40)
			elseif h < 0.72 then
				herd("cow", x, z, 3 + math.floor(hash(seed, 442) * 2), 50)
			else
				herd("horse", x, z, 2 + math.floor(hash(seed, 443) * 2), 50)
			end
			break
		end
	end
	if copse and hash(seed, 450) < 0.6 then
		herd("deer", copse[1] + 55, copse[2], 2 + math.floor(hash(seed, 451) * 2), 30)
	end
	if hash(seed, 460) < 0.3 then
		herd("bird", x0 + C / 2, z0 + C / 2, 4 + math.floor(hash(seed, 461) * 3), 30)
	end
	-- A scarecrow on the soil between a row field's crops; round bales left on a mown meadow in
	-- summer and autumn.
	for k = 1, 3 do
		local x, z = x0 + 40 + hash(seed, 500 + k) * (C - 80), z0 + 40 + hash(seed, 520 + k) * (C - 80)
		local kind, fx, fz = Land.fieldKind(x, z)
		if kind == "rows" and hash(seed, 540) < 0.6 then
			-- Onto the middle of the nearest bare stripe.
			local S = Land.STRIPE
			if Land.rowsAcross(fx, fz) then
				x = (math.floor(x / (2 * S)) * 2 + 1.5) * S
			else
				z = (math.floor(z / (2 * S)) * 2 + 1.5) * S
			end
			local y = ground(x, z, 6)
			if y and Land.fieldKind(x, z) == "rows" then
				scarecrowAt(out, x, z, if hash(seed, 541 + k) < 0.5 then "#3f6ea8" else "#a83f3f", y - 0.4)
			end
			break
		elseif kind == "crop" and (season == "summer" or season == "fall") then
			for b = 1, 3 + math.floor(hash(seed, 560 + k) * 3) do
				local bx, bz = x + (hash(seed, 570 + b) - 0.5) * 60, z + (hash(seed, 590 + b) - 0.5) * 60
				local y = ground(bx, bz, 4)
				if y and Land.fieldKind(bx, bz) == "crop" then
					roundBale(out, bx, y - 0.2, bz, hash(seed, 610 + b) * math.pi)
				end
			end
			break
		end
	end
	-- Telephone poles along the Farm Loop, wires to the next pole.
	local poles = FarmProps.poles(Land)
	for i, p in poles do
		if p.x < x0 or p.x >= x0 + C or p.z < z0 or p.z >= z0 + C then
			continue
		end
		local top = p.y + 22
		table.insert(out, { n = "Pole", s = "Cylinder", u = p.x, y = p.y + 11, v = p.z, w = 22.6, h = 1, d = 1, rz = HALF_PI, c = "#6d5a4b", m = "Wood", lod = "near", solid = true })
		-- The crossarm runs across the road (the wires run along it).
		table.insert(out, { n = "Crossarm", s = "Block", u = p.x, y = top - 1.2, v = p.z, w = 7, h = 0.5, d = 0.5, ry = p.yaw + HALF_PI, c = "#6d5a4b", m = "Wood", lod = "near" })
		local q = poles[i % #poles + 1]
		if p.next and q then
			local acrossX, acrossZ = math.cos(p.yaw + HALF_PI), -math.sin(p.yaw + HALF_PI)
			local qtop = q.y + 22
			for _, side in { -3, 3 } do
				local ax, az = p.x + acrossX * side, p.z + acrossZ * side
				local bx, bz = q.x + acrossX * side, q.z + acrossZ * side
				-- Sagging between the poles (a straight wire read as a line ruled across the view):
				-- WIRE_BITS straight bits along a curve SAG studs low in the middle.
				local function at(t: number): (number, number, number)
					return ax + (bx - ax) * t, top - 0.9 + (qtop - top) * t - WIRE_SAG * 4 * t * (1 - t), az + (bz - az) * t
				end
				for k = 0, WIRE_BITS - 1 do
					local x1, y1, z1 = at(k / WIRE_BITS)
					local x2, y2, z2 = at((k + 1) / WIRE_BITS)
					local dx, dz, dy = x2 - x1, z2 - z1, y2 - y1
					local flat = math.sqrt(dx * dx + dz * dz)
					table.insert(out, {
						n = "Wire",
						s = "Block",
						u = (x1 + x2) / 2,
						y = (y1 + y2) / 2,
						v = (z1 + z2) / 2,
						-- (A touch longer, so the bits meet without a gap at each bend.)
						w = math.sqrt(flat * flat + dy * dy) + 0.15,
						h = 0.12,
						d = 0.12,
						ry = math.atan2(-dz, dx),
						rz = math.atan2(dy, flat),
						c = "#263238",
						lod = "near",
					})
				end
			end
		end
	end
	return out, animals
end

-- A mailbox on a post by the drive, its flag up.
local function mailbox(out: { Piece }, u: number, v: number)
	add(out, "MailPost", "Block", u, 1.6, v, 0.45, 3.2, 0.45, WOOD, { m = "Wood" })
	add(out, "Mailbox", "Block", u, 3.55, v, 1.4, 0.8, 2.2, "#9aa3a8", { m = "Metal" })
	add(out, "Mailbox", "Cylinder", u, 3.95, v, 2.2, 1.4, 1.4, "#9aa3a8", { ry = HALF_PI, m = "Metal" })
	add(out, "Flag", "Block", u + 0.75, 4.3, v + 0.5, 0.1, 1.0, 0.3, "#c62828")
	add(out, "Flag", "Block", u + 0.75, 4.65, v + 0.25, 0.1, 0.3, 0.6, "#c62828")
end

-- The pieces of one farm. farm: a Landscape.FARMS entry (kind, seed); season: Catalog.SEASON.
function FarmProps.pieces(kind: string, seed: number, season: string?): { Piece }
	local out: { Piece } = {}
	local winter = season == "winter"
	local flip = if hash(seed, 50) < 0.5 then 1 else -1 -- which side the house stands
	house(out, 44 * flip, 18, seed, winter)
	mailbox(out, 13, -64)
	gate(out, FarmProps.name(kind, seed), winter)
	garden(out, 40 * flip, 46, seed, season)
	coop(out, 64 * flip, 44, seed, winter)
	woodpile(out, 60.7 * flip, 18, flip, winter)
	tree(out, 66 * flip, -10, 16, winter, false, seed)
	tree(out, 22 * flip, 50, 14, winter, false, seed + 1)
	if kind == "windmill" then
		windmill(out, -36 * flip, 10, seed)
		bales(out, -20 * flip, -40, 3, seed)
		baleStack(out, -50 * flip, -36, seed)
		fence(out, math.min(-72 * flip, -50 * flip), math.max(-72 * flip, -50 * flip), 30, 58)
		for k = 1, 3 do
			put(out, sheepModel(winter), (-61 + (k - 2) * 5) * flip, FarmProps.SINK, 40 + (k % 2) * 6, hash(seed, 80 + k) * math.pi * 2)
		end
	elseif kind == "orchard" then
		for r = 0, 2 do
			for c = 0, 3 do
				tree(out, (-66 + c * 13) * flip, -36 + r * 15, 9, winter, true, seed + r * 4 + c)
			end
		end
		barn(out, -38 * flip, 42, seed, winter)
		vane(out, -38 * flip, 39.8, 42, seed)
		tractor(out, 4 * flip, -36, seed, HALF_PI * flip)
	else
		barn(out, -22 * flip, 10, seed, winter)
		vane(out, -22 * flip, 39.8, 10, seed)
		if kind ~= "hay" then
			silo(out, -50 * flip, 20, 34 + 8 * hash(seed, 60), 11)
		end
		if kind == "dairy" then
			silo(out, -50 * flip, 4, 28, 9)
			local u0, u1 = math.min(4 * flip, 30 * flip), math.max(4 * flip, 30 * flip)
			fence(out, u0, u1, -54, -26)
			for k = 1, 3 do
				cow(out, (u0 + u1) / 2 + (k - 2) * 7.5, -40 + (k % 2) * 5, hash(seed, 70 + k) * math.pi * 2, seed + k)
			end
			pigPen(out, -56 * flip, -30, seed, winter)
		elseif kind == "hay" then
			bales(out, -60 * flip, -38, 9, seed)
			baleStack(out, -40 * flip, -44, seed)
			-- The tractor hitched to a loaded wagon.
			tractor(out, 12 * flip, -40, seed)
			put(out, wagonModel(), 12 * flip, FarmProps.SINK, -40 + 5.8 + 9.6, 0)
		else
			tractor(out, 6 * flip, -34, seed, (hash(seed, 31) - 0.5) * 0.6)
			bales(out, -58 * flip, -40, 4, seed)
			pigPen(out, 28 * flip, -40, seed, winter)
		end
	end
	return out
end

-- The animals in a farmstead's yard (FarmProps.pieces places them), as client/PlaceSounds hears
-- them: { kind, u, v } in the yard's frame. Hens in the coop's run, pigs in their pen, the dairy's
-- cows and the windmill farm's sheep.
function FarmProps.voices(kind: string, seed: number): { { kind: string, u: number, v: number } }
	local flip = if hash(seed, 50) < 0.5 then 1 else -1
	local out = { { kind = "hen", u = 64 * flip - 2, v = 44 - 8.5 } }
	if kind == "windmill" then
		table.insert(out, { kind = "sheep", u = -61 * flip, v = 43 })
	elseif kind == "dairy" then
		table.insert(out, { kind = "cow", u = 17 * flip, v = -40 })
		table.insert(out, { kind = "pig", u = -56 * flip, v = -30 })
	elseif kind ~= "orchard" and kind ~= "hay" then
		table.insert(out, { kind = "pig", u = 28 * flip, v = -40 })
	end
	return out
end

-- The crops standing in the row fields' green stripes (Landscape.field "rows"), close round the
-- player: in summer tall maize with its golden tassels, in autumn ripe wheat, in spring young
-- shoots, in winter nothing (snow). One cell of CROP_CELL studs: each stripe in it is laid in
-- CROP_RUN-stud lengths that follow the ground's rise. World frame (u = x, v = z).
FarmProps.CROP_CELL = 100
local CROP_RUN = 12.5
local CROPS = {
	-- Maize: thin stalks, a band of broad leaves round their middle, tassels on top up close.
	summer = { h = 5.6, w = 1.2, c = "#477f30", clump = { y = 3.3, s = 2.5, c = { "#5b9a3a", "#4f8f35", "#66a540" } }, tassel = "#e0c66a" },
	-- Ripe wheat: a golden row, its fuller ears along the top.
	fall = { h = 3.2, w = 5.6, c = "#c9a243", leaf = { y = 2.7, h = 1.1, w = 6.2, c = "#e0bd5c" } },
	-- Young shoots.
	spring = { h = 1.3, w = 4.2, c = "#7cc04a" },
}
function FarmProps.crops(Land: any, ix: number, iz: number, season: string?): { Piece }
	local out: { Piece } = {}
	local look = CROPS[season or "summer"]
	if not look then
		return out
	end
	local C, S = FarmProps.CROP_CELL, Land.STRIPE
	local x0, z0 = ix * C, iz * C
	local m = math.max(math.abs(x0 + C / 2), math.abs(z0 + C / 2))
	if m < Land.COUNTRY + 60 - C or m > Land.REACH then
		return out
	end
	-- Whether a run's two ends and middle are all on the same row field's crop.
	local function onField(x: number, z: number): (boolean, number?)
		local kind, fx, fz = Land.fieldKind(x, z)
		if kind ~= "rows" then
			return false, nil
		end
		local mm = math.max(math.abs(x), math.abs(z))
		if mm < Land.COUNTRY + 60 or mm > Land.REACH - 30 or Land.cityDistance(x, z) < 20 or (mm > Land.REACH - Land.RIM and Land.rim(x, z) > 0.5) or Land.campTrack(x, z) < Land.TRACK_HALF + 2 then
			return false, nil
		end
		local s = Land.sample(x, z)
		if s.road < Land.SHOULDER + 4 or (s.yard or 1000) < 6 then
			return false, nil
		end
		return true, fx * 100003 + fz
	end
	for _, across in { true, false } do
		-- Stripes along z, one every 2 S in x (across), or along x, one every 2 S in z.
		local lo = math.floor((if across then x0 else z0) / (2 * S))
		local hi = math.floor(((if across then x0 else z0) + C - 1) / (2 * S))
		for k = lo, hi do
			local mid = (k * 2 + 0.5) * S
			if mid < (if across then x0 else z0) or mid >= (if across then x0 else z0) + C then
				continue
			end
			local a = if across then z0 else x0
			while a < (if across then z0 else x0) + C - 2 do
				local b = math.min(a + CROP_RUN, (if across then z0 else x0) + C)
				local ax, az = if across then mid else a, if across then a else mid
				local bx, bz = if across then mid else b, if across then b else mid
				local okA, fa = onField(ax + (bx - ax) * 0.05, az + (bz - az) * 0.05)
				local okB, fb = onField(bx - (bx - ax) * 0.05, bz - (bz - az) * 0.05)
				if okA and okB and fa == fb then
					local _, fx, fz = Land.fieldKind(ax, az)
					if Land.rowsAcross(fx, fz) == across then
						local ha, hb = Land.sample(ax, az).h, Land.sample(bx, bz).h
						local len = b - a
						local tilt = math.atan2(hb - ha, len)
						local run = math.sqrt(len * len + (hb - ha) ^ 2)
						local cx, cz, cy = (ax + bx) / 2, (az + bz) / 2, (ha + hb) / 2
						-- along: how far along the run from its middle (-0.5 .. 0.5); long: the run's length or not.
						local function row(n: string, h: number, w: number, c: string, lift: number, along: number?, long: number?, lod: string?)
							local f = along or 0
							local px, pz = cx + (bx - ax) * f, cz + (bz - az) * f
							local py = cy + (hb - ha) * f + lift
							local l = long or (run + 0.4)
							if across then
								-- Along z: rx lifts the -z end, so tilt the other way.
								table.insert(out, { n = n, s = "Block", u = px, y = py, v = pz, w = w, h = h, d = l, rx = -tilt, c = c, m = "Grass", lod = lod or "near" })
							else
								table.insert(out, { n = n, s = "Block", u = px, y = py, v = pz, w = l, h = h, d = w, rz = tilt, c = c, m = "Grass", lod = lod or "near" })
							end
						end
						row("Crop", look.h, look.w, look.c, look.h / 2 - 0.4)
						if look.leaf then
							row("CropLeaves", look.leaf.h, look.leaf.w, look.leaf.c, look.leaf.y + look.leaf.h / 2 - 0.4)
						end
						if look.clump then
							-- Each plant a turned clump of broad leaves on the stalks, a tassel on top up close.
							for t = -1, 1 do
								local salt = math.floor(a) * 7 + k * 13 + t
								local f = t / 3 + (hash(salt, 1) - 0.5) * 0.08
								local px, pz = cx + (bx - ax) * f, cz + (bz - az) * f
								local py = cy + (hb - ha) * f
								local sz = look.clump.s * (0.85 + 0.3 * hash(salt, 2))
								local lift = look.clump.y + (hash(salt, 3) - 0.5) * 0.8
								local shade = look.clump.c[1 + math.floor(hash(salt, 4) * #look.clump.c)]
								table.insert(out, { n = "CropLeaves", s = "Block", u = px, y = py + lift, v = pz, w = sz, h = sz * 1.7, d = sz, ry = math.pi / 4 + (hash(salt, 5) - 0.5) * 0.5, c = shade, m = "Grass", lod = "near" })
								table.insert(out, { n = "Tassel", s = "Block", u = px, y = py + look.h + 0.3, v = pz, w = 0.35, h = 1.5, d = 0.35, ry = hash(salt, 6), rz = (hash(salt, 7) - 0.5) * 0.4, c = look.tassel, m = "Fabric", lod = "fine" })
							end
						end
					end
				end
				a = b
			end
		end
	end
	return out
end


-- ---------------------------------------------------------------------------------------------
-- Camps at the foot of the rim's cliffs (shared/Landscape.CAMPS): landmarks out at the world's
-- edge for players to find and for missions to use. Each stands on a level pad in its own frame:
-- u along the cliff, v toward it (the cliff's foot is at v = Landscape.CAMP_BACK), y up from the
-- pad; fronts face -v, toward the fields players come from.

local LOG = "#7a5236"
local LOG_DARK = "#5e3d27"
local STONE = "#8f8a83"

-- A wall of stacked logs along u (turned ry to run elsewhere), len long, n logs high, its foot on
-- y = 0, with a gap (doorway or window) left by cut = { from, to, low, high } along it.
local function logWall(out: { Piece }, u: number, v: number, len: number, n: number, ry: number, cuts: { { number } }?)
	local m: { Piece } = {}
	local D = 1.5
	for k = 0, n - 1 do
		local y = D / 2 + k * D * 0.92
		local c = if k % 2 == 0 then LOG else "#83593b"
		-- Cut round any opening this log crosses.
		local pieces = { { -len / 2 - 0.9, len / 2 + 0.9 } }
		for _, cut in cuts or {} do
			if y > cut[3] and y < cut[4] then
				local nextP = {}
				for _, pc in pieces do
					if cut[2] <= pc[1] or cut[1] >= pc[2] then
						table.insert(nextP, pc)
					else
						if cut[1] > pc[1] then
							table.insert(nextP, { pc[1], cut[1] })
						end
						if cut[2] < pc[2] then
							table.insert(nextP, { cut[2], pc[2] })
						end
					end
				end
				pieces = nextP
			end
		end
		for _, pc in pieces do
			local l = pc[2] - pc[1]
			if l > 0.3 then
				table.insert(m, { n = "Log", s = "Cylinder", u = (pc[1] + pc[2]) / 2, y = y, v = 0, w = l, h = D, d = D, c = c, m = "Wood", lod = "near", solid = true, shadow = true })
			end
		end
	end
	put(out, m, u, 0, v, ry)
end

-- A lantern on a post: a dark post, a cross arm, a glass lamp that lights at night.
local function lanternPost(out: { Piece }, u: number, v: number, h: number?)
	local H = h or 7
	add(out, "LampPost", "Block", u, H / 2, v, 0.5, H, 0.5, LOG_DARK, { m = "Wood", solid = true })
	add(out, "LampArm", "Block", u + 0.9, H - 0.4, v, 2.2, 0.35, 0.35, LOG_DARK, { m = "Wood" })
	add(out, "LampCap", "Block", u + 1.8, H - 0.85, v, 1.1, 0.3, 1.1, "#263238", { m = "Metal" })
	add(out, "Lantern", "Block", u + 1.8, H - 1.6, v, 0.8, 1.2, 0.8, "#ffe0a3", { m = "Neon", t = 0.15, lamp = "#ffcc80" })
end

-- A stone ring with logs crossed in it and embers (no flame: it's a camp's, banked down).
local function campfire(out: { Piece }, u: number, v: number, winter: boolean)
	for k = 0, 9 do
		local a = k / 10 * math.pi * 2
		add(out, "FireStone", "Block", u + math.cos(a) * 3, 0.45, v + math.sin(a) * 3, 1.4, 0.9, 1.1, if k % 2 == 0 then STONE else "#a19a90", { m = "Slate", ry = a })
	end
	for k = 0, 2 do
		local a = k / 3 * math.pi
		add(out, "FireLog", "Cylinder", u, 0.5 + k * 0.25, v, 4, 0.7, 0.7, LOG_DARK, { m = "Wood", ry = a })
	end
	add(out, "Embers", "Block", u, 0.25, v, 2.2, 0.3, 2.2, "#ff7043", { m = "Neon", t = 0.25 })
	-- Log seats round it.
	for k, a in { 0.4, 2.2, 4.1 } do
		local su, sv = u + math.cos(a) * 7, v + math.sin(a) * 7
		add(out, "Seat", "Cylinder", su, 0.7, sv, 4.2, 1.4, 1.4, if winter then "#6d4c41" else LOG, { m = "Wood", ry = a + HALF_PI, solid = true })
		if winter then
			add(out, "SeatSnow", "Block", su, 1.45, sv, 3.6, 0.15, 0.8, SNOW, { m = "Snow", ry = a + HALF_PI })
		end
		local _ = k
	end
end

-- A picnic table (long along u), benches each side.
local function picnic(out: { Piece }, u: number, v: number, ry: number, winter: boolean)
	local m: { Piece } = {}
	add(m, "Table", "Block", 0, 2.6, 0, 7, 0.3, 2.6, WOOD, { m = "WoodPlanks", solid = true })
	for _, side in { -1, 1 } do
		add(m, "Bench", "Block", 0, 1.5, side * 2.7, 7, 0.25, 1.1, WOOD, { m = "WoodPlanks" })
		for _, e in { -2.8, 2.8 } do
			add(m, "BenchLeg", "Block", e, 0.75, side * 2.7, 0.3, 1.3, 0.9, DARK, { m = "Wood" })
		end
		for _, e in { -2.8, 2.8 } do
			add(m, "TableLeg", "Block", e, 1.3, side * 1.2, 0.3, 2.6, 0.3, DARK, { m = "Wood", rx = side * 0.45 })
		end
	end
	if winter then
		add(m, "TableSnow", "Block", 0, 2.85, 0, 6.6, 0.2, 2.2, SNOW, { m = "Snow" })
	end
	put(out, m, u, 0, v, ry)
end

-- A camp's name board: two posts, a carved board with its name (facing -v), a little roof.
local function campSign(out: { Piece }, u: number, v: number, name: string, winter: boolean)
	for _, side in { -1, 1 } do
		add(out, "SignPost", "Block", u + side * 7, 4, v, 0.9, 8, 0.9, LOG_DARK, { m = "Wood", solid = true })
	end
	table.insert(out, { n = "CampSign", s = "Block", u = u, y = 5.4, v = v - 0.1, w = 13, h = 3.4, d = 0.5, c = "#5d4037", m = "WoodPlanks", lod = "near", text = name, both = true })
	add(out, "SignRoof", "Block", u, 7.9, v, 15.6, 0.4, 2.2, if winter then SNOW else "#4e342e", { m = if winter then "Snow" else "WoodPlanks" })
end

-- A crate and a barrel or two, for a camp's stores.
local function stores(out: { Piece }, u: number, v: number, seed: number)
	for k = 0, 2 do
		local du, dv = (k - 1) * 2.8, hash(seed, 900 + k) * 1.5
		if hash(seed, 910 + k) < 0.5 then
			add(out, "Crate", "Block", u + du, 1.2, v + dv, 2.4, 2.4, 2.4, "#a1764a", { m = "WoodPlanks", ry = hash(seed, 920 + k) * 0.6, solid = true })
		else
			add(out, "Barrel", "Cylinder", u + du, 1.4, v + dv, 2.8, 2.2, 2.2, "#6d4c41", { m = "Wood", rz = HALF_PI, solid = true })
			add(out, "Hoop", "Cylinder", u + du, 2.2, v + dv, 0.2, 2.3, 2.3, "#455a64", { m = "Metal", rz = HALF_PI })
		end
	end
end

-- The ranger station: a log cabin with a porch, stone chimney, flagpole, a jeep, woodpile.
local function rangerStation(out: { Piece }, seed: number, winter: boolean)
	local W, D, N = 24, 16, 8
	local cv = 18
	local H = 1.5 / 2 + (N - 1) * 1.5 * 0.92 + 0.75
	table.insert(out, { n = "Cabin", s = "Block", u = 0, y = H / 2, v = cv, w = W, h = H, d = D, c = LOG, m = "Wood", lod = "mid", solid = true })
	-- Front wall with a door and two windows; back and sides with a window each.
	logWall(out, 0, cv - D / 2, W, N, 0, { { -2, 2, 0, 7.4 }, { -9, -5, 3.2, 6.8 }, { 5, 9, 3.2, 6.8 } })
	logWall(out, 0, cv + D / 2, W, N, 0, { { -2, 2, 3.2, 6.8 } })
	for _, side in { -1, 1 } do
		logWall(out, side * W / 2, cv, D, N, HALF_PI, { { -2, 2, 3.2, 6.8 } })
	end
	add(out, "Floor", "Block", 0, 0.3, cv, W - 1, 0.6, D - 1, "#8d6e63", { m = "WoodPlanks", solid = true })
	add(out, "Door", "Block", 0, 3.7, cv - D / 2 - 0.1, 3.6, 7.2, 0.3, "#4e342e", { m = "WoodPlanks", solid = true })
	add(out, "Knob", "Ball", 1.2, 3.6, cv - D / 2 - 0.35, 0.35, 0.35, 0.35, "#d4af37", { m = "Metal" })
	for _, wu in { -7, 7 } do
		add(out, "Window", "Block", wu, 5, cv - D / 2, 3.6, 3.2, 0.3, GLASS, { m = "Glass", t = 0.2, solid = true })
		add(out, "Bar", "Block", wu, 5, cv - D / 2 - 0.2, 0.2, 3.2, 0.1, TRIM)
		add(out, "Shutter", "Block", wu - 2.4, 5, cv - D / 2 - 0.6, 1.2, 3.6, 0.2, "#2e5d4b", { m = "WoodPlanks" })
		add(out, "Shutter", "Block", wu + 2.4, 5, cv - D / 2 - 0.6, 1.2, 3.6, 0.2, "#2e5d4b", { m = "WoodPlanks" })
	end
	-- Glass in the back and side windows too.
	add(out, "Window", "Block", 0, 5, cv + D / 2, 3.6, 3.2, 0.3, GLASS, { m = "Glass", t = 0.2, solid = true })
	for _, side in { -1, 1 } do
		add(out, "Window", "Block", side * W / 2, 5, cv, 0.3, 3.2, 3.6, GLASS, { m = "Glass", t = 0.2, solid = true })
	end
	-- Inside (seen through the glass): a bunk, a desk with a radio and a map on the wall, a stove.
	local function fine(n: string, s: string, a: number, y: number, b: number, w: number, h: number, d: number, c: string, o: { [string]: any }?)
		add(out, n, s, a, y, b, w, h, d, c, o)
		out[#out].lod = "fine"
	end
	fine("Bunk", "Block", -8.5, 1.8, cv + 4, 5, 1, 6.5, "#6d4c41", { m = "Wood" })
	fine("Mattress", "Block", -8.5, 2.5, cv + 4, 4.6, 0.5, 6.1, "#5c6bc0", { m = "Fabric" })
	fine("Bunk", "Block", -8.5, 5.6, cv + 4, 5, 0.6, 6.5, "#6d4c41", { m = "Wood" })
	fine("Mattress", "Block", -8.5, 6.1, cv + 4, 4.6, 0.5, 6.1, "#8d6e63", { m = "Fabric" })
	fine("Desk", "Block", 7, 3, cv + 5.6, 6, 0.4, 3, "#8d6748", { m = "WoodPlanks" })
	fine("DeskLeg", "Block", 7, 1.5, cv + 5.6, 5.6, 2.8, 2.6, "#6d4c41", { m = "Wood" })
	fine("Radio", "Block", 6, 3.8, cv + 6.2, 2.2, 1.2, 1.2, "#37474f", { m = "Metal" })
	fine("RadioDial", "Block", 6, 3.8, cv + 5.55, 1.6, 0.6, 0.1, "#a5d6a7", { m = "Neon" })
	fine("Map", "Block", 8.5, 6.2, cv + D / 2 - 1.1, 4.4, 3, 0.1, "#d7ccc8")
	fine("MapLake", "Block", 9.2, 6.4, cv + D / 2 - 1.2, 1.2, 0.8, 0.05, "#4fc3f7")
	fine("MapRidge", "Block", 7.6, 5.6, cv + D / 2 - 1.2, 2, 0.3, 0.05, "#6d4c41")
	fine("Stove", "Block", 9.5, 1.9, cv - 3, 2.6, 3, 2.6, "#263238", { m = "Metal" })
	fine("StovePipe", "Cylinder", 9.5, 7.2, cv - 3, 7.6, 0.8, 0.8, "#263238", { m = "Metal", rz = HALF_PI })
	fine("Rug", "Block", 0, 0.65, cv, 7, 0.1, 5, "#b71c1c", { m = "Fabric" })
	gable(out, "Roof", 0, H, cv, W + 1.5, D + 1.5, 6.5, if winter then SNOW else "#3e4a3d", "both")
	-- The porch: a deck along the front, posts, a rail, a lean-to roof.
	add(out, "Porch", "Block", 0, 0.5, cv - D / 2 - 3.5, W, 1, 7, "#9c7b5b", { m = "WoodPlanks", solid = true })
	for _, pu in { -W / 2 + 0.6, -4, 4, W / 2 - 0.6 } do
		add(out, "PorchPost", "Cylinder", pu, 4.6, cv - D / 2 - 6.6, 8.2, 0.8, 0.8, LOG, { m = "Wood", rz = HALF_PI, solid = true })
	end
	for _, side in { -1, 1 } do
		add(out, "PorchRail", "Block", side * (W / 4 + 2), 3, cv - D / 2 - 6.6, W / 2 - 4, 0.4, 0.4, LOG_DARK, { m = "Wood" })
	end
	add(out, "PorchRoof", "Wedge", 0, 9.4, cv - D / 2 - 3.6, W + 1, 1.4, 8, if winter then SNOW else "#3e4a3d", { m = "WoodPlanks", shadow = true })
	add(out, "Step", "Block", 0, 0.25, cv - D / 2 - 7.8, 4, 0.5, 1.6, "#9c7b5b", { m = "WoodPlanks" })
	-- The chimney up the side.
	add(out, "Chimney", "Block", W / 2 + 1.4, (H + 9) / 2, cv + 3, 2.8, H + 9, 3.2, STONE, { m = "Cobblestone", solid = true })
	table.insert(out, { n = "Chimney", s = "Block", u = W / 2 + 1.4, y = (H + 9) / 2, v = cv + 3, w = 2.8, h = H + 9, d = 3.2, c = STONE, m = "Cobblestone", lod = "mid" })
	add(out, "ChimneyCap", "Block", W / 2 + 1.4, H + 9.2, cv + 3, 3.4, 0.5, 3.8, "#6d6862", { m = "Slate" })
	-- A bench and a lantern on the porch, a notice board by the steps.
	add(out, "PorchBench", "Block", -7, 1.8, cv - D / 2 - 1.75, 6, 0.4, 1.4, WOOD, { m = "WoodPlanks" })
	add(out, "PorchBenchBack", "Block", -7, 2.9, cv - D / 2 - 1.05, 6, 1.6, 0.3, WOOD, { m = "WoodPlanks" })
	add(out, "Lantern", "Block", 3.2, 6.6, cv - D / 2 - 0.4, 0.8, 1.2, 0.8, "#ffe0a3", { m = "Neon", t = 0.15, lamp = "#ffcc80" })
	add(out, "Board", "Block", -10, 3.6, cv - D / 2 - 9, 5, 3.4, 0.3, "#a1764a", { m = "WoodPlanks" })
	for k = 0, 2 do
		add(out, "Notice", "Block", -11.4 + k * 1.5, 3.9 - (k % 2) * 0.6, cv - D / 2 - 9.2, 1.1, 1.4, 0.05, if k == 1 then "#fff3c4" else "#f5f5f5")
	end
	for _, side in { -1, 1 } do
		add(out, "BoardPost", "Block", -10 + side * 2.3, 2.2, cv - D / 2 - 9, 0.4, 4.4, 0.4, LOG_DARK, { m = "Wood" })
	end
	-- The flagpole, its flag.
	add(out, "Pole", "Cylinder", 16, 11, cv - 14, 22, 0.5, 0.5, "#cfd8dc", { m = "Metal", rz = HALF_PI, solid = true })
	add(out, "Flag", "Block", 18, 19.6, cv - 14, 4, 2.6, 0.1, "#2e7d32")
	add(out, "Flag", "Block", 18, 19.6, cv - 14.06, 1.4, 1.4, 0.05, "#fdd835")
	-- A woodpile against the side, an axe in a chopping block.
	for r = 0, 2 do
		for k = 0, 4 - r do
			add(out, "Firewood", "Cylinder", -W / 2 - 1.6, 0.5 + r * 0.9, cv - 4 + k * 1 + r * 0.5, 3, 0.9, 0.9, if (k + r) % 2 == 0 then "#a1764a" else "#8d6748", { m = "Wood", ry = HALF_PI })
		end
	end
	add(out, "Chopping", "Cylinder", -W / 2 - 5, 0.8, cv - 10, 1.6, 2.2, 2.2, "#8d6748", { m = "Wood", rz = HALF_PI, solid = true })
	add(out, "Axe", "Block", -W / 2 - 5, 2.6, cv - 10, 0.25, 2.6, 0.25, "#8d6e63", { m = "Wood", rz = 0.35 })
	add(out, "AxeHead", "Block", -W / 2 - 5.45, 3.7, cv - 10, 0.9, 0.6, 0.2, "#90a4ae", { m = "Metal", rz = 0.35 })
	stores(out, W / 2 + 6, cv - 9, seed)
	-- The rangers' jeep, parked by the cabin.
	local jeep: { Piece } = {}
	add(jeep, "JeepBody", "Block", 0, 2.6, 0, 6, 2.2, 11, "#556b2f", { m = "SmoothPlastic", solid = true })
	table.insert(jeep, { n = "Jeep", s = "Block", u = 0, y = 2.8, v = 0, w = 6, h = 3.4, d = 11, c = "#556b2f", lod = "mid" })
	add(jeep, "Hood", "Block", 0, 3.85, -3.3, 5.6, 0.3, 4.2, "#4b5e28")
	add(jeep, "Windscreen", "Block", 0, 4.9, -1.1, 5.4, 2, 0.2, GLASS, { m = "Glass", t = 0.3, rx = -0.15 })
	add(jeep, "Frame", "Block", 0, 6, -1.0, 5.6, 0.25, 0.3, "#2f3a1a")
	add(jeep, "RollBar", "Block", 0, 5.9, 2.6, 5.6, 0.35, 0.35, "#263238", { m = "Metal" })
	for _, side in { -1, 1 } do
		add(jeep, "RollBar", "Block", side * 2.7, 4.75, 2.6, 0.35, 2.6, 0.35, "#263238", { m = "Metal" })
		add(jeep, "Seat", "Block", side * 1.3, 4, 0.8, 1.8, 1.6, 1.6, "#3e2723")
		for _, wv in { -3.4, 3.4 } do
			add(jeep, "Tyre", "Cylinder", side * 3.1, 1.4, wv, 1.6, 2.8, 2.8, "#212121", { solid = true })
			add(jeep, "Hub", "Cylinder", side * 3.95, 1.4, wv, 0.2, 1.4, 1.4, "#9e9e9e", { m = "Metal" })
		end
	end
	add(jeep, "Grille", "Block", 0, 2.8, -5.55, 4.4, 1.6, 0.15, "#263238", { m = "Metal" })
	for _, side in { -1, 1 } do
		add(jeep, "Lamp", "Cylinder", side * 1.8, 3.2, -5.6, 0.2, 0.9, 0.9, "#fff8e1", { m = "Neon", ry = HALF_PI })
	end
	add(jeep, "Spare", "Cylinder", 0, 3, 5.7, 1.2, 2.6, 2.6, "#212121", { ry = HALF_PI })
	add(jeep, "Stripe", "Block", 0, 2.6, 0, 6.05, 0.5, 6, "#f5f5f5")
	if winter then
		add(jeep, "HoodSnow", "Block", 0, 4.05, -3.3, 5.2, 0.12, 3.8, SNOW, { m = "Snow" })
	end
	put(out, jeep, -27, FarmProps.SINK, cv - 17, 0.5)
	-- Lanterns along the path in, a campfire, a picnic table.
	for _, lu in { -6, 6 } do
		lanternPost(out, lu, cv - 26)
	end
	campfire(out, 20, cv - 26, winter)
	picnic(out, -24, cv - 30, 0.3, winter)
end

-- The lookout: a timber fire-lookout tower on four splayed legs, cross-braced, stairs zig-zagging
-- up to a glazed cab with a catwalk; coin binoculars and a bench at its foot.
local function lookoutTower(out: { Piece }, seed: number, winter: boolean)
	local cv, TOP, FOOT, HEAD = 22, 34, 9, 6
	table.insert(out, { n = "Tower", s = "Block", u = 0, y = TOP / 2, v = cv, w = 8, h = TOP, d = 8, c = LOG_DARK, lod = "mid", solid = true })
	table.insert(out, { n = "Cab", s = "Block", u = 0, y = TOP + 4, v = cv, w = 12, h = 8, d = 12, c = "#c9b38f", lod = "mid" })
	-- A timber from point a to point b (u, y, v; v from the camp's frame), thick square.
	local function strut(n: string, a: { number }, b: { number }, thick: number, c: string, o: { [string]: any }?)
		local du, dy, dv = b[1] - a[1], b[2] - a[2], b[3] - a[3]
		local len = math.sqrt(du * du + dy * dy + dv * dv)
		local opts: { [string]: any } = { m = "Wood", ry = math.atan2(-dv, du), rz = math.asin(dy / len) }
		for k, x in o or {} do
			opts[k] = x
		end
		add(out, n, "Block", (a[1] + b[1]) / 2, (a[2] + b[2]) / 2, (a[3] + b[3]) / 2, len, thick, thick, c, opts)
	end
	local function half(y: number): number
		return FOOT - (FOOT - HEAD) * y / TOP
	end
	-- Legs from FOOT out at the ground to HEAD out at the top, each on a concrete footing.
	for _, su in { -1, 1 } do
		for _, sv in { -1, 1 } do
			strut("Leg", { su * FOOT, 0.4, cv + sv * FOOT }, { su * HEAD, TOP - 0.2, cv + sv * HEAD }, 1.1, LOG, { solid = true })
			add(out, "LegFoot", "Block", su * FOOT, 0.6, cv + sv * FOOT, 2.4, 1.2, 2.4, STONE, { m = "Concrete", solid = true })
		end
	end
	-- Girts round all four sides at each level, and one diagonal across each bay between them,
	-- leg to leg, leaning the other way on the next bay up.
	local LEVELS = { 1.2, 9, 18, 26.5, TOP - 0.6 }
	for k = 2, #LEVELS - 1 do
		local y, h = LEVELS[k], half(LEVELS[k])
		for _, side in { -1, 1 } do
			add(out, "Brace", "Block", 0, y, cv + side * h, h * 2 + 0.6, 0.5, 0.5, LOG_DARK, { m = "Wood" })
			add(out, "Brace", "Block", side * h, y, cv, 0.5, 0.5, h * 2 + 0.6, LOG_DARK, { m = "Wood" })
		end
	end
	for k = 1, #LEVELS - 1 do
		local ya, yb = LEVELS[k], LEVELS[k + 1]
		local ha, hb = half(ya), half(yb)
		local lean = if k % 2 == 0 then 1 else -1
		for _, side in { -1, 1 } do
			-- (Front and back faces, then the two sides.)
			strut("Beam", { -lean * ha, ya, cv + side * ha }, { lean * hb, yb, cv + side * hb }, 0.4, LOG_DARK)
			strut("Beam", { side * ha, ya, cv - lean * ha }, { side * hb, yb, cv + lean * hb }, 0.4, LOG_DARK)
		end
	end
	-- Stairs: a timber stair wrapping round the outside of the legs, one flight up each face
	-- (front, right, back, left) between square corner landings, then a walkway and a gangway in
	-- to the deck. Every flight has open treads on two stringers, rails both sides and posts down
	-- to the ground; landings are tied back to the legs. Players walk an invisible ramp under the
	-- treads (no snagging on each step); the rails keep them on it.
	local R, SW = 12.5, 3 -- the stair's path out from the tower's axis, its width
	local LAND = SW + 0.4 -- a corner landing's side
	local RISE = (TOP + 0.4) / 4 -- the deck's top is TOP + 0.4
	local RUN = 2 * R - LAND -- one flight, landing to landing
	local STEPS = 12
	local PLANK, STRINGER = "#9c7b5b", "#6d4c2f"
	local slopeA = math.atan(RISE / RUN)
	local slopeL = math.sqrt(RUN * RUN + RISE * RISE)
	-- One flight in its own frame: climbing +u from (u = -RUN/2, y = 0) to (RUN/2, RISE), the
	-- tower on its +v side.
	local function flight(): { Piece }
		local m: { Piece } = {}
		for k = 0, STEPS - 1 do
			local f = (k + 0.5) / STEPS
			add(m, "Tread", "Block", -RUN / 2 + RUN * f, RISE * (k + 1) / STEPS - 0.15, 0, RUN / STEPS + 0.25, 0.3, SW - 0.5, if k % 2 == 0 then PLANK else "#a88664", { m = "WoodPlanks" })
		end
		for _, side in { -1, 1 } do
			-- Stringers under the treads' ends, then a rail on posts each side.
			add(m, "Stringer", "Block", 0, RISE / 2 - 0.35, side * (SW / 2 - 0.1), slopeL, 0.9, 0.35, STRINGER, { m = "Wood", rz = slopeA })
			add(m, "StairRail", "Block", 0, RISE / 2 + 3.1, side * (SW / 2 - 0.1), slopeL, 0.35, 0.35, LOG_DARK, { m = "Wood", rz = slopeA, solid = true })
			for k = 0, 3 do
				local pu = -RUN / 2 + 1 + (RUN - 2) * k / 3
				local py = RISE * (pu + RUN / 2) / RUN
				add(m, "RailPost", "Block", pu, py + 1.45, side * (SW / 2 - 0.1), 0.35, 3.3, 0.35, LOG_DARK, { m = "Wood" })
			end
		end
		-- The ramp players walk on: just under the treads' noses.
		table.insert(m, { n = "StairRamp", s = "Block", u = 0, y = RISE / 2 - 0.3, v = 0, w = slopeL + 0.6, h = 0.4, d = SW - 0.6, rz = slopeA, c = PLANK, t = 1, lod = "near", solid = true })
		return m
	end
	-- Faces in climbing order: where the flight's middle is, its turn, and its corner landing.
	local FACES = {
		{ 0, -R, 0, R, -R },
		{ R, 0, -HALF_PI, R, R },
		{ 0, R, math.pi, -R, R },
		{ -R, 0, HALF_PI, -R, -R },
	}
	for f, face in FACES do
		local y0 = (f - 1) * RISE
		local y1 = f * RISE
		put(out, flight(), face[1], y0, cv + face[2], face[3])
		-- Posts from the ground up under the flight's outer stringer, at its middle.
		local ox, oz = math.sign(face[1]), math.sign(face[2])
		local pu, pv = face[1] + ox * (SW / 2 - 0.1), face[2] + oz * (SW / 2 - 0.1)
		add(out, "StairPost", "Block", pu, (y0 + RISE / 2 - 0.8) / 2, cv + pv, 0.7, y0 + RISE / 2 - 0.8, 0.7, STRINGER, { m = "Wood", solid = true })
		-- The landing at its top: planks on joists, a post at its outer corner to the ground, a
		-- rail round its two outer sides, a beam back to the leg.
		local lu, lv = face[4], face[5]
		local su, sv = math.sign(lu), math.sign(lv)
		add(out, "Landing", "Block", lu, y1 - 0.2, cv + lv, LAND, 0.4, LAND, PLANK, { m = "WoodPlanks", solid = true })
		add(out, "Joist", "Block", lu, y1 - 0.75, cv + lv, LAND, 0.7, 0.5, STRINGER, { m = "Wood" })
		add(out, "Joist", "Block", lu, y1 - 0.75, cv + lv, 0.5, 0.7, LAND, STRINGER, { m = "Wood" })
		add(out, "LandingPost", "Block", lu + su * (LAND / 2 - 0.35), (y1 + 3.2) / 2, cv + lv + sv * (LAND / 2 - 0.35), 0.7, y1 + 3.2, 0.7, STRINGER, { m = "Wood", solid = true })
		local last = f == #FACES
		add(out, "LandingRail", "Block", lu, y1 + 3, cv + lv + sv * (LAND / 2 - 0.1), LAND, 0.35, 0.35, LOG_DARK, { m = "Wood", solid = true })
		if not last then
			add(out, "LandingRail", "Block", lu + su * (LAND / 2 - 0.1), y1 + 3, cv + lv, 0.35, 0.35, LAND, LOG_DARK, { m = "Wood", solid = true })
		end
		local h = half(y1 - 0.75)
		local fu, fv = su * (R - LAND / 2), sv * (R - LAND / 2)
		local tu, tv = su * (h + 0.4), sv * (h + 0.4)
		local du, dv = tu - fu, tv - fv
		add(out, "Tie", "Block", (fu + tu) / 2, y1 - 0.75, cv + (fv + tv) / 2, math.sqrt(du * du + dv * dv) + 0.6, 0.6, 0.6, STRINGER, { m = "Wood", ry = math.atan2(-dv, du) })
	end
	-- A stone pad where the stair leaves the ground.
	add(out, "StairPad", "Block", -R + LAND / 2 + 1, 0.7, cv - R, 3, 0.3, SW + 1, STONE, { m = "Concrete" })
	-- At the top (front-left landing): a walkway along the front, a gangway in to the deck
	-- through a gap in its rail.
	local TY = TOP + 0.4
	local GAP0, GAP1 = -6.4, -2.6 -- the gangway's sides along u
	local wu0, wu1 = -R + LAND / 2, GAP1
	add(out, "Walkway", "Block", (wu0 + wu1) / 2, TY - 0.2, cv - R, wu1 - wu0, 0.4, LAND, PLANK, { m = "WoodPlanks", solid = true })
	add(out, "Joist", "Block", (wu0 + wu1) / 2, TY - 0.75, cv - R - LAND / 2 + 0.3, wu1 - wu0, 0.7, 0.5, STRINGER, { m = "Wood" })
	add(out, "WalkRail", "Block", (wu0 + wu1) / 2, TY + 3, cv - R - LAND / 2 + 0.1, wu1 - wu0, 0.35, 0.35, LOG_DARK, { m = "Wood", solid = true })
	add(out, "WalkRail", "Block", wu1 - 0.1, TY + 3, cv - R, 0.35, 0.35, LAND, LOG_DARK, { m = "Wood", solid = true })
	local gv0, gv1 = -R + LAND / 2, -8
	add(out, "Gangway", "Block", (GAP0 + GAP1) / 2, TY - 0.2, cv + (gv0 + gv1) / 2, GAP1 - GAP0, 0.4, gv1 - gv0 + 0.2, PLANK, { m = "WoodPlanks", solid = true })
	for _, gu in { GAP0 + 0.1, GAP1 - 0.1 } do
		add(out, "WalkRail", "Block", gu, TY + 3, cv + (gv0 + gv1) / 2, 0.35, 0.35, gv1 - gv0, LOG_DARK, { m = "Wood", solid = true })
		add(out, "RailPost", "Block", gu, TY + 1.4, cv + gv0 + 0.2, 0.35, 3.2, 0.35, LOG_DARK, { m = "Wood" })
	end
	for _, wu in { wu0 + 1.6, (wu0 + wu1) / 2, wu1 - 0.2 } do
		add(out, "RailPost", "Block", wu, TY + 1.4, cv - R - LAND / 2 + 0.1, 0.35, 3.2, 0.35, LOG_DARK, { m = "Wood" })
	end
	-- (Hung off the front legs: a beam under the walkway's inner edge.)
	add(out, "Joist", "Block", (wu0 + wu1) / 2, TY - 0.75, cv - R + LAND / 2 - 0.3, wu1 - wu0, 0.7, 0.5, STRINGER, { m = "Wood" })
	add(out, "Joist", "Block", (GAP0 + GAP1) / 2, TY - 0.75, cv + (gv0 + gv1) / 2, 0.5, 0.7, gv1 - gv0 + 0.6, STRINGER, { m = "Wood" })
	-- The cab: a deck, a catwalk with a rail, glass all round, a pyramid roof.
	add(out, "Deck", "Block", 0, TOP, cv, 16, 0.8, 16, "#9c7b5b", { m = "WoodPlanks", solid = true })
	for _, side in { -1, 1 } do
		if side == -1 then
			-- (The front rail opens where the gangway comes in.)
			add(out, "Rail", "Block", (-8 + GAP0) / 2, TOP + 3, cv - 7.8, GAP0 + 8, 0.4, 0.4, LOG_DARK, { m = "Wood", solid = true })
			add(out, "Rail", "Block", (GAP1 + 8) / 2, TOP + 3, cv - 7.8, 8 - GAP1, 0.4, 0.4, LOG_DARK, { m = "Wood", solid = true })
		else
			add(out, "Rail", "Block", 0, TOP + 3, cv + 7.8, 16, 0.4, 0.4, LOG_DARK, { m = "Wood", solid = true })
		end
		add(out, "Rail", "Block", side * 7.8, TOP + 3, cv, 0.4, 0.4, 16, LOG_DARK, { m = "Wood", solid = true })
		for k = -3, 3 do
			local bu = k * 2.4
			if side == 1 or bu < GAP0 - 0.2 or bu > GAP1 + 0.2 then
				add(out, "Baluster", "Block", bu, TOP + 1.6, cv + side * 7.8, 0.25, 2.8, 0.25, LOG_DARK)
			end
			add(out, "Baluster", "Block", side * 7.8, TOP + 1.6, cv + k * 2.4, 0.25, 2.8, 0.25, LOG_DARK)
		end
		for _, k in { -1, 1 } do
			add(out, "RailPost", "Block", k * 7.8, TOP + 1.6, cv + side * 7.8, 0.4, 3, 0.4, LOG_DARK, { m = "Wood" })
		end
	end
	for _, gu in { GAP0, GAP1 } do
		add(out, "RailPost", "Block", gu, TOP + 1.6, cv - 7.8, 0.4, 3, 0.4, LOG_DARK, { m = "Wood" })
	end
	add(out, "CabBase", "Block", 0, TOP + 1.6, cv, 11, 2.4, 11, "#c9b38f", { m = "WoodPlanks", solid = true })
	for _, side in { -1, 1 } do
		add(out, "CabGlass", "Block", 0, TOP + 4.8, cv + side * 5.4, 10.6, 4, 0.2, GLASS, { m = "Glass", t = 0.35 })
		add(out, "CabGlass", "Block", side * 5.4, TOP + 4.8, cv, 0.2, 4, 10.6, GLASS, { m = "Glass", t = 0.35 })
	end
	for _, su in { -1, 1 } do
		for _, sv in { -1, 1 } do
			add(out, "Corner", "Block", su * 5.4, TOP + 4.8, cv + sv * 5.4, 0.6, 4.2, 0.6, "#c9b38f")
		end
	end
	local roof = if winter then SNOW else "#5d4037"
	-- (A gable along u, its eaves out over the catwalk a little; a top plate on the glass under it.)
	add(out, "CabPlate", "Block", 0, TOP + 7.05, cv, 11.4, 0.5, 11.4, "#c9b38f", { m = "WoodPlanks" })
	gable(out, "CabRoof", 0, TOP + 7.3, cv, 11, 11, 3, roof, "near")
	table.insert(out, { n = "CabRoof", s = "Block", u = 0, y = TOP + 9, v = cv, w = 13, h = 2, d = 13, c = roof, lod = "mid" })
	add(out, "Beacon", "Ball", 0, TOP + 10.6, cv, 1, 1, 1, "#ff5252", { m = "Neon", lamp = "#ff5252" })
	-- At the foot: coin binoculars on a post, a bench, the name board, lanterns.
	add(out, "ScopePost", "Cylinder", -10, 1.8, cv - 18, 3.6, 0.6, 0.6, "#455a64", { m = "Metal", rz = HALF_PI, solid = true })
	add(out, "Scope", "Block", -10, 4, cv - 18, 1.8, 1.2, 1.4, "#37474f", { m = "Metal", rx = -0.25 })
	for _, side in { -1, 1 } do
		add(out, "ScopeEye", "Cylinder", -10 + side * 0.45, 4.1, cv - 18.9, 0.8, 0.5, 0.5, "#263238", { m = "Metal", ry = HALF_PI })
	end
	add(out, "Bench", "Block", 6, 1.6, cv - 18, 6, 0.35, 1.4, WOOD, { m = "WoodPlanks", solid = true })
	add(out, "BenchBack", "Block", 6, 2.6, cv - 17.4, 6, 1.4, 0.3, WOOD, { m = "WoodPlanks" })
	for _, e in { 3.6, 8.4 } do
		add(out, "BenchLeg", "Block", e, 0.8, cv - 18, 0.35, 1.6, 1.2, "#37474f", { m = "Metal" })
	end
	for _, lu in { -6, 6 } do
		lanternPost(out, lu, cv - 26)
	end
	stores(out, 23, cv + 2, seed)
	campfire(out, -29, cv - 6, winter)
end

-- Stargazer Point: a little white observatory (a drum under a dome with its slit open), a big
-- telescope on a tripod outside, benches round a campfire, lanterns.
local function stargazer(out: { Piece }, seed: number, winter: boolean)
	local cv, R, H = 20, 8, 9
	table.insert(out, { n = "Drum", s = "Cylinder", u = 0, y = H / 2, v = cv, w = H, h = R * 2, d = R * 2, rz = HALF_PI, c = "#eceff1", m = "Concrete", lod = "both", solid = true, shadow = true })
	table.insert(out, { n = "Dome", s = "Ball", u = 0, y = H, v = cv, w = R * 2 - 0.4, h = R * 2 - 0.4, d = R * 2 - 0.4, c = "#cfd8dc", m = "Metal", lod = "both", shadow = true })
	add(out, "DomeRing", "Cylinder", 0, H + 0.1, cv, 0.5, R * 2 + 0.4, R * 2 + 0.4, "#90a4ae", { m = "Metal", rz = HALF_PI })
	-- The slit: a dark band over the dome, opened toward the sky.
	for k, a in { 0.45, 0.95, 1.4 } do
		-- (Thin plates lying on the dome's front, up over its top.)
		local r = R - 0.1
		add(out, "Slit", "Block", 0, H + math.sin(a) * r, cv - math.cos(a) * r, 2.6, 0.2, 3.6, "#1a237e", { rx = a - HALF_PI })
		local _ = k
	end
	add(out, "Door", "Block", 0, 3.6, cv - R + 0.15, 3.4, 7, 0.4, "#455a64", { m = "Metal" })
	add(out, "DoorLamp", "Block", 0, 7.8, cv - R - 0.1, 1, 0.6, 0.5, "#ffe0a3", { m = "Neon", lamp = "#ffcc80" })
	add(out, "Step", "Block", 0, 0.3, cv - R - 1.2, 5, 0.6, 2.4, STONE, { m = "Concrete" })
	-- The telescope: a tripod, a white tube pointed up at the sky.
	local tu, tv = 16, cv - 10
	for k = 0, 2 do
		local a = k / 3 * math.pi * 2
		add(out, "Tripod", "Block", tu + math.cos(a) * 1.4, 2.4, tv + math.sin(a) * 1.4, 0.35, 5.2, 0.35, "#37474f", { m = "Metal", ry = -a, rz = 0.28 })
	end
	add(out, "Mount", "Block", tu, 5, tv, 1.4, 1, 1.4, "#263238", { m = "Metal" })
	-- (Its axis turned to run along +v, then tipped up toward the sky.)
	add(out, "Tube", "Cylinder", tu, 7, tv + 1.2, 7, 1.6, 1.6, "#fafafa", { m = "SmoothPlastic", ry = -HALF_PI, rz = 0.9, solid = true })
	add(out, "Lens", "Cylinder", tu, 7 + 3.55 * math.sin(0.9), tv + 1.2 + 3.55 * math.cos(0.9), 0.2, 1.7, 1.7, "#1a237e", { m = "Glass", ry = -HALF_PI, rz = 0.9 })
	add(out, "Eyepiece", "Cylinder", tu, 4.7, tv - 0.6, 0.8, 0.5, 0.5, "#212121", { ry = -HALF_PI, rz = 0.9 })
	-- A star chart on an easel.
	add(out, "Easel", "Block", -14, 2.6, cv - 12, 0.3, 5.2, 0.3, WOOD, { m = "Wood", rx = 0.15 })
	add(out, "Chart", "Block", -14, 3.8, cv - 12.3, 4, 3, 0.15, "#0d1b4a", { rx = 0.15 })
	for k = 0, 6 do
		add(out, "Star", "Block", -15.5 + hash(seed, 950 + k) * 3, 2.8 + hash(seed, 960 + k) * 2, cv - 12.45 + hash(seed, 960 + k) * 0.3, 0.2, 0.2, 0.05, "#fff59d", { m = "Neon", rx = 0.15 })
	end
	campfire(out, 0, cv - 22, winter)
	for _, lu in { -12, 12 } do
		lanternPost(out, lu, cv - 26)
	end
	stores(out, -12, cv + 2, seed)
end

-- The old quarry: a big terraced cut of pale granite in the cliff's foot (benches stepping up and
-- back, the way a real quarry is worked), so it shows from the Farm Loop; a mine's mouth (a timber
-- frame, boarded up) in its bottom face, rails out of it with a tipped ore cart, a tool shed, piles
-- of cut stone, a crane's mast and boom, a ladder up to the first ledge.
-- (Kegan, 2026-12-18: "I don't see a quarry in the game": the mine alone was a speck under the
-- cliff, so the cut makes it a landmark.)
-- The benches: { bottom, top, front v, half width, back v }. Fronts sit a few studs in front of the
-- cliff's face at their bottom (the face rises about 7 for each stud back: v 64 at y 14, 70 at 56,
-- 76 at 98, 82 at 139 under the camp's middle), backs well into it; they narrow as they climb, so
-- their ends run into the rock where the cliff comes forward either side.
FarmProps.QUARRY_BENCHES = {
	{ 0, 26, 54, 48, 72 },
	{ 26, 58, 62, 40, 80 },
	{ 58, 92, 67, 32, 86 },
	{ 92, 128, 72, 25, 92 },
	{ 128, 166, 77, 18, 98 },
}
FarmProps.QUARRY_MOUTH = 6.4 -- the mine's half width in the bottom bench's face (its posts' outer edge)
local GRANITE = { "#c4bbb0", "#b7ada1" }
local function quarry(out: { Piece }, seed: number, winter: boolean)
	local back = 60 -- Landscape.CAMP_BACK: the cliff's foot
	local mv = back - 2 -- where the rails, fire and stores are laid out from
	local B = FarmProps.QUARRY_BENCHES
	local mf = B[1][3] -- the mine's frame: flush with the bottom bench's face
	local gap = FarmProps.QUARRY_MOUTH
	-- The benches: a block each (seen from far: "both"), the bottom one parted round the mouth and
	-- closed over it above the lintel; a darker lip along each ledge's edge, snow on it in winter,
	-- and the drill marks down each face (near only).
	for k, b in B do
		local y0, y1, fv, hw, bv = b[1], b[2], b[3], b[4], b[5]
		local h, d = y1 - y0, bv - fv
		local col = GRANITE[(k - 1) % 2 + 1]
		if k == 1 then
			for _, side in { -1, 1 } do
				local w = hw - gap
				table.insert(out, { n = "QuarryFace", s = "Block", u = side * (gap + w / 2), y = y0 + h / 2 - 1, v = fv + d / 2, w = w, h = h + 2, d = d, c = col, m = "Slate", lod = "both", solid = true })
			end
			table.insert(out, { n = "QuarryFace", s = "Block", u = 0, y = (14.5 + y1) / 2, v = fv + d / 2, w = gap * 2, h = y1 - 14.5, d = d, c = col, m = "Slate", lod = "both", solid = true })
		else
			table.insert(out, { n = "QuarryFace", s = "Block", u = 0, y = y0 + h / 2 - 1, v = fv + d / 2, w = hw * 2, h = h + 2, d = d, c = col, m = "Slate", lod = "both", solid = true })
		end
		add(out, "QuarryLip", "Block", 0, y1 + 0.3, fv + 1.2, hw * 2 - 1, 0.6, 2.4, if winter then SNOW else "#9a9187", { m = if winter then "Snow" else "Slate" })
		-- Its ends: scree slopes of broken stone down from the bench's top out to the cliff, so
		-- the cut runs off into the rock rather than ending in a sheer box side. (A wedge's slope
		-- faces its -v; turned a quarter round, it falls away outward along u.)
		local run = h * 0.9
		for _, side in { -1, 1 } do
			table.insert(out, { n = "QuarryScree", s = "Wedge", u = side * (hw + run / 2 - 0.5), y = y0 + h / 2 - 1, v = fv + d / 2, w = d, h = h + 2, d = run, ry = -side * math.pi / 2, c = "#8f877d", m = "Slate", lod = "both", solid = true })
		end
		-- Drill marks: thin darker grooves down the face, every 5 studs (not across the mouth).
		for u = -hw + 4, hw - 4, 5 do
			if k == 1 and math.abs(u) < gap + 1.5 then
				continue
			end
			local hh = h * (0.55 + 0.35 * hash(seed, 1200 + k * 40 + math.floor(u)))
			add(out, "Groove", "Block", u, y1 - hh / 2 - 0.4, fv - 0.05, 0.35, hh, 0.2, "#968d83", { m = "Slate" })
		end
		-- Blocks left lying on the ledge above this bench (the next one's foot).
		local nb = B[k + 1]
		if nb then
			for j = 0, 2 do
				local lu = (hash(seed, 1300 + k * 7 + j) - 0.5) * nb[4]
				local size = 2.2 + hash(seed, 1320 + k * 7 + j) * 1.6
				add(out, "LedgeStone", "Block", lu, y1 + size * 0.4, (fv + nb[3]) / 2 + 0.6, size * 1.3, size * 0.8, size, GRANITE[j % 2 + 1], { m = "Slate", ry = hash(seed, 1340 + k * 7 + j) * 0.6 })
			end
		end
	end
	-- A ladder up the bottom face to the first ledge, left of the mouth.
	local lu = -20
	for _, side in { -1, 1 } do
		add(out, "LadderRail", "Block", lu + side * 1.1, B[1][2] / 2 + 1, mf - 0.9, 0.3, B[1][2] + 2, 0.3, "#6d4c41", { m = "Wood" })
	end
	for y = 1, B[1][2], 1.6 do
		add(out, "Rung", "Block", lu, y, mf - 0.9, 2.2, 0.2, 0.2, "#6d4c41", { m = "Wood" })
	end
	-- The mouth: dark inside, timber posts and lintel, boards nailed across.
	add(out, "MineDark", "Block", 0, 6, mf + 4, 9.6, 12, 8, "#0b0b0b")
	table.insert(out, { n = "MineDark", s = "Block", u = 0, y = 6, v = mf + 4, w = 9.6, h = 12, d = 8, c = "#111111", lod = "mid" })
	for _, side in { -1, 1 } do
		add(out, "MinePost", "Block", side * 5.6, 6.5, mf, 1.6, 13, 1.6, LOG, { m = "Wood", solid = true })
	end
	add(out, "Lintel", "Block", 0, 13.6, mf, 14, 1.8, 1.8, LOG, { m = "Wood", solid = true })
	for k, y in { 3, 6.5, 10 } do
		add(out, "Board", "Block", 0, y, mf - 1.1, 11, 1, 0.3, if k % 2 == 0 then "#a1764a" else "#8d6748", { m = "WoodPlanks", rz = (hash(seed, 970 + k) - 0.5) * 0.3, solid = true })
	end
	table.insert(out, { n = "MineSign", s = "Block", u = 0, y = 17, v = mf - 0.4, w = 9, h = 2, d = 0.4, c = "#6d4c41", m = "WoodPlanks", lod = "near", text = "KEEP OUT" })
	-- Rails out of the mouth (stopping short of the fire's log seats), the cart tipped off their end.
	for k = 0, 7 do
		local rv = mv - 3 - k * 4
		add(out, "Sleeper", "Block", 0, 0.2, rv, 5, 0.4, 1, "#5d4037", { m = "Wood" })
	end
	for _, side in { -1, 1 } do
		add(out, "Rail", "Block", side * 1.6, 0.55, mv - 16, 0.3, 0.35, 30, "#78909c", { m = "Metal" })
	end
	-- The ore cart, tipped off the end of the rails.
	local cart: { Piece } = {}
	add(cart, "Cart", "Block", 0, 2.4, 0, 4, 2.4, 5.4, "#5d4037", { m = "Metal", solid = true })
	add(cart, "CartRim", "Block", 0, 3.7, 0, 4.4, 0.3, 5.8, "#455a64", { m = "Metal" })
	add(cart, "Ore", "Block", 0, 3.6, 0, 3.4, 0.6, 4.8, "#616161", { m = "Slate" })
	for _, side in { -1, 1 } do
		for _, wv in { -1.6, 1.6 } do
			add(cart, "Wheel", "Cylinder", side * 2.1, 0.8, wv, 0.4, 1.6, 1.6, "#37474f", { m = "Metal" })
		end
	end
	put(out, cart, 2.5, FarmProps.SINK, mv - 36, 0.4)
	-- Cut stone: stacks of blocks, a heap of rubble.
	for k = 0, 5 do
		local su = -18 + (k % 3) * 3.2
		local sy = 1.2 + math.floor(k / 3) * 2.4
		add(out, "Stone", "Block", su, sy, mv - 30, 3, 2.4, 2.4, if k % 2 == 0 then "#9e9890" else "#8a8580", { m = "Slate", solid = true })
	end
	for k = 0, 7 do
		local a = hash(seed, 980 + k) * math.pi * 2
		local r = hash(seed, 990 + k) * 5
		local size = 1.5 + hash(seed, 1000 + k) * 2.5
		add(out, "Rubble", "Block", 18 + math.cos(a) * r, size * 0.3, mv - 26 + math.sin(a) * r, size * 1.2, size * 0.8, size, "#8a8580", { m = "Slate", ry = a, rz = (hash(seed, 1010 + k) - 0.5) * 0.6 })
	end
	-- The crane: a lattice mast, a boom out over the stones, a hook on a cable.
	table.insert(out, { n = "Mast", s = "Block", u = -26, y = 13, v = mv - 18, w = 2, h = 26, d = 2, c = "#f9a825", lod = "both", solid = true })
	for k = 0, 4 do
		add(out, "Lattice", "Block", -26, 2.5 + k * 5, mv - 18, 2.3, 0.3, 2.3, "#f57f17", { m = "Metal" })
	end
	add(out, "Boom", "Block", -20.5, 25.6, mv - 18, 23, 1.2, 1.2, "#f9a825", { m = "Metal" })
	add(out, "Cable", "Block", -11, 17.7, mv - 18, 0.15, 14.6, 0.15, "#212121")
	add(out, "Hook", "Block", -11, 10.3, mv - 18, 1, 1.2, 0.3, "#37474f", { m = "Metal" })
	add(out, "Counter", "Block", -30.5, 23.5, mv - 18, 3, 3, 3, "#616161", { m = "Concrete" })
	-- The tool shed: plank walls, a tin roof, a door ajar.
	local su, sv = 22, mv - 10
	table.insert(out, { n = "Shed", s = "Block", u = su, y = 4.5, v = sv, w = 12, h = 9, d = 10, c = "#8d6748", m = "WoodPlanks", lod = "both", solid = true, shadow = true })
	add(out, "ShedDoor", "Block", su - 1.6, 3.6, sv - 5.15, 3.4, 7, 0.3, "#5d4037", { m = "WoodPlanks" })
	gable(out, "ShedRoof", su, 9, sv, 12, 10, 3, if winter then SNOW else "#90a4ae", "near")
	add(out, "Pick", "Block", su + 6.3, 3, sv - 3, 0.25, 4.2, 0.25, "#8d6e63", { m = "Wood", rz = 0.25 })
	add(out, "PickHead", "Block", su + 6.8, 4.9, sv - 3, 2.4, 0.35, 0.3, "#78909c", { m = "Metal", rz = 0.25 })
	stores(out, su - 10, sv - 2, seed)
	for _, lu in { -6, 6 } do
		lanternPost(out, lu, mv - 48)
	end
	campfire(out, -8, mv - 40, winter)
end

-- The signpost where a camp's track leaves the Farm Loop: in its own frame (v along the track,
-- toward the camp), a post and the camp's name on a board facing the road, an arrow-shaped end
-- pointing up the track.
function FarmProps.campPost(name: string, season: string?): { Piece }
	local out: { Piece } = {}
	local winter = season == "winter"
	add(out, "SignPost", "Block", 0, 5, 0, 0.9, 10, 0.9, LOG_DARK, { m = "Wood", solid = true })
	table.insert(out, { n = "PostSign", s = "Block", u = 0, y = 8, v = -0.6, w = 13, h = 2.6, d = 0.4, c = "#5d4037", m = "WoodPlanks", lod = "near", text = name, both = true })
	add(out, "PostCap", "Block", 0, 10.15, 0, 1.4, 0.3, 1.4, if winter then SNOW else LOG_DARK, { m = if winter then "Snow" else "Wood" })
	-- An arrow on top of the post pointing along the track.
	add(out, "Arrow", "Block", 0, 10.9, 1, 0.8, 0.5, 3, "#fdd835", { m = "SmoothPlastic" })
	add(out, "Arrow", "Wedge", 0, 10.9, 3.3, 2.2, 0.5, 1.6, "#fdd835", { rx = -HALF_PI, rz = 0 })
	add(out, "Lantern", "Block", 0.9, 6.2, -0.4, 0.6, 0.9, 0.6, "#ffe0a3", { m = "Neon", t = 0.15, lamp = "#ffcc80" })
	return out
end

-- The cliff behind a camp, dressed: buttresses of layered rock standing out of the face along
-- its foot (leaning back into it), ledges on them, fallen boulders in front, snow on their tops
-- in winter. at: the camp (Landscape.CAMPS) to find the cliff's foot from; skip(u): leave that
-- stretch bare (the quarry's own cut).
local CRAG = { "#6e6b68", "#7a7672", "#837f79", "#696561" }
local function cliffFoot(out: { Piece }, Land: any, at: any, seed: number, winter: boolean, skip: ((number) -> boolean)?)
	-- (u, v in the camp's frame to the ground's height over the pad, the pad's y = 0.)
	local function ground(u: number, v: number): number
		return Land.sample(at.x + at.ax * u + at.ox * v, at.z + at.az * u + at.oz * v).h - at.y
	end
	-- Where the cliff starts to rise behind the pad at u (nil: no cliff found).
	local function foot(u: number): number?
		for v = 24, 170, 2 do
			if ground(u, v) > 6 then
				return v
			end
		end
		return nil
	end
	local function onTop(c: { [string]: any }, up: number): (number, number, number)
		-- A point up the piece's own y axis from its middle (turned rz then rx, in its ry frame).
		local a, b = c.rz or 0, c.rx or 0
		local x, y, z = -math.sin(a) * up * math.cos(b), math.cos(a) * up * math.cos(b), up * math.sin(b)
		local cr, sr = math.cos(c.ry or 0), math.sin(c.ry or 0)
		return c.u + x * cr + z * sr, c.y + y, c.v - x * sr + z * cr
	end
	local u = -78
	local k = 0
	while u < 78 do
		k += 1
		local w = 9 + 7 * hash(seed, 1500 + k)
		local mid = u + w / 2
		local fv = foot(mid)
		if fv and not (skip and skip(mid)) then
			-- A buttress: tall, its back well into the rock, leaning in; a second, lower one in
			-- front of it, turned a little the other way, so the face reads as broken stone.
			local edge = 1 - 0.55 * (mid / 78) ^ 2
			local h = (16 + 22 * hash(seed, 1510 + k)) * edge
			local d = 10 + 4 * hash(seed, 1520 + k)
			local c1 = { n = "Crag", s = "Block", u = mid, y = h / 2 - 2, v = fv + d / 2 - 2, w = w + 2, h = h, d = d, ry = (hash(seed, 1530 + k) - 0.5) * 0.5, rx = 0.14 + 0.16 * hash(seed, 1540 + k), rz = (hash(seed, 1550 + k) - 0.5) * 0.3, c = CRAG[1 + math.floor(hash(seed, 1560 + k) * #CRAG)], m = "Slate", lod = "both", solid = true }
			table.insert(out, c1)
			-- Its top broken off in a slope down toward the camp.
			local sh = 3 + 5 * hash(seed, 1545 + k)
			local tu, ty, tv = onTop(c1, h / 2 + sh / 2 - 0.05)
			local cap = { n = "Crag", s = "Wedge", u = tu, y = ty, v = tv, w = c1.w, h = sh, d = d, ry = c1.ry, rz = c1.rz, rx = c1.rx, c = c1.c, m = "Slate", lod = "both", solid = true }
			table.insert(out, cap)
			local h2 = h * (0.3 + 0.25 * hash(seed, 1570 + k))
			local c2 = { n = "Crag", s = "Block", u = mid + (hash(seed, 1580 + k) - 0.5) * w * 0.6, y = h2 / 2 - 1.5, v = fv - 2, w = w * 0.75, h = h2, d = 7, ry = -c1.ry * 1.4 + 0.15, rx = 0.2, rz = (hash(seed, 1590 + k) - 0.5) * 0.4, c = CRAG[1 + math.floor(hash(seed, 1600 + k) * #CRAG)], m = "Slate", lod = "both", solid = true }
			table.insert(out, c2)
			-- A ledge jutting from the tall one partway up.
			local lu, ly, lv = onTop(c1, -h * 0.05)
			table.insert(out, { n = "CragLedge", s = "Block", u = lu, y = ly, v = lv - d / 2 + 0.8, w = w * 0.7, h = 2.2, d = 5, ry = c1.ry + 0.25, rz = c1.rz * 0.5, c = "#8a8580", m = "Slate", lod = "near" })
			if winter then
				local su, sy, sv = onTop(cap, 0.4)
				table.insert(out, { n = "CragSnow", s = "Wedge", u = su, y = sy, v = sv, w = cap.w - 0.5, h = cap.h, d = cap.d - 0.4, ry = cap.ry, rz = cap.rz, rx = cap.rx, c = SNOW, m = "Snow", lod = "both" })
				su, sy, sv = onTop(c2, c2.h / 2 + 0.3)
				table.insert(out, { n = "CragSnow", s = "Block", u = su, y = sy, v = sv, w = c2.w - 0.6, h = 0.7, d = c2.d - 0.6, ry = c2.ry, rz = c2.rz, rx = c2.rx, c = SNOW, m = "Snow", lod = "both" })
				table.insert(out, { n = "CragSnow", s = "Block", u = lu, y = ly + 1.4, v = lv - d / 2 + 0.8, w = w * 0.7 - 0.6, h = 0.6, d = 4.4, ry = c1.ry + 0.25, rz = c1.rz * 0.5, c = SNOW, m = "Snow", lod = "near" })
			end
			-- Boulders fallen from it, out on the pad's back edge.
			for r = 1, 1 + math.floor(hash(seed, 1610 + k) * 2) do
				local size = 2.5 + 4 * hash(seed, 1620 + k * 4 + r)
				local bu = mid + (hash(seed, 1630 + k * 4 + r) - 0.5) * w
				local bv = fv - 5 - hash(seed, 1640 + k * 4 + r) * 7
				local gy = math.min(0, ground(bu, bv))
				local turn = hash(seed, 1650 + k * 4 + r) * math.pi
				local tilt = (hash(seed, 1660 + k * 4 + r) - 0.5) * 0.5
				local b = { n = "Boulder", s = "Block", u = bu, y = gy + size * 0.3, v = bv, w = size * 1.3, h = size * 0.8, d = size, ry = turn, rz = tilt, c = CRAG[1 + (k + r) % #CRAG], m = "Slate", lod = "near", solid = true }
				table.insert(out, b)
				table.insert(out, { n = "Boulder", s = "Block", u = bu + math.cos(turn) * size * 0.45, y = gy + size * 0.2, v = bv - math.sin(turn) * size * 0.45, w = size * 0.8, h = size * 0.6, d = size * 0.75, ry = turn + 0.7, rz = -tilt - 0.15, c = "#8a8580", m = "Slate", lod = "near", solid = true })
				if winter then
					local su, sy, sv = onTop(b, b.h / 2 + 0.15)
					table.insert(out, { n = "BoulderSnow", s = "Block", u = su, y = sy, v = sv, w = b.w * 0.85, h = 0.3, d = b.d * 0.8, ry = b.ry, rz = b.rz, c = SNOW, m = "Snow", lod = "near" })
				end
			end
		end
		u += w * (0.75 + 0.2 * hash(seed, 1670 + k))
	end
end

-- The pieces of one camp: kind ("ranger" | "lookout" | "stargazer" | "quarry"), its name (on the
-- board by the way in, at v = -38), seed; season: Catalog.SEASON; at: the camp itself
-- (Landscape.CAMPS) and Land (shared/Landscape), to dress the cliff behind it (left bare without).
function FarmProps.camp(kind: string, name: string, seed: number, season: string?, at: any?, Land: any?): { Piece }
	local out: { Piece } = {}
	local winter = season == "winter"
	if kind == "ranger" then
		rangerStation(out, seed, winter)
	elseif kind == "lookout" then
		lookoutTower(out, seed, winter)
	elseif kind == "stargazer" then
		stargazer(out, seed, winter)
	else
		quarry(out, seed, winter)
	end
	campSign(out, 0, -38, name, winter)
	if at and Land then
		-- (The quarry's middle is its own cut face round the mine.)
		cliffFoot(out, Land, at, seed, winter, if kind == "quarry" then function(u: number): boolean
			return math.abs(u) < 34
		end else nil)
	end
	-- Pines either side, standing back toward the cliff.
	for k, at in { { -40, 30 }, { -34, 44 }, { 40, 34 }, { 46, 18 }, { -44, 8 } } do
		pineAt(out, at[1], 0, at[2], 16 + 6 * hash(seed, 1100 + k), winter, "both")
	end
	return out
end

-- Every model on its own at the origin, for the preview tools and tests.
FarmProps.GALLERY = { "tractor", "wagon", "cow", "sheep", "horse", "deer", "pig", "hen", "bird", "scarecrow", "bale", "bales", "mailbox", "silo", "tree" }
function FarmProps.gallery(kind: string, season: string?): { Piece }
	local out: { Piece } = {}
	local winter = season == "winter"
	if kind == "tractor" then
		put(out, tractorModel(7), 0, 0, 0, 0)
	elseif kind == "wagon" then
		put(out, wagonModel(), 0, 0, 0, 0)
	elseif kind == "cow" then
		put(out, cowModel(COWS[1][1], COWS[1][2]), 0, 0, 0, 0)
	elseif kind == "sheep" then
		put(out, sheepModel(winter), 0, 0, 0, 0)
	elseif kind == "horse" then
		put(out, horseModel("#6d4c41", "#2b1d17", false), 0, 0, 0, 0)
	elseif kind == "deer" then
		put(out, horseModel("#a1887f", "#a1887f", true), 0, 0, 0, 0)
	elseif kind == "pig" then
		put(out, pigModel(), 0, 0, 0, 0)
	elseif kind == "hen" then
		put(out, henModel("#a1683a"), 0, 0, 0, 0)
	elseif kind == "bird" then
		put(out, birdModel(), 0, 4, 0, 0)
	elseif kind == "scarecrow" then
		scarecrowAt(out, 0, 0, "#a83f3f", 0)
	elseif kind == "bale" then
		roundBale(out, 0, 0, 0, 0)
	elseif kind == "bales" then
		baleStack(out, 0, 0, 1)
	elseif kind == "mailbox" then
		mailbox(out, 0, 0)
	elseif kind == "silo" then
		silo(out, 0, 0, 20, 8)
	elseif kind == "tree" then
		tree(out, 0, 0, 9, winter, true, 3)
	end
	return out
end

return FarmProps
