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
	-- (The giant gate figures' trimmings.)
	Brace = true, Tie = true, TowerRail = true, RailPost = true, LegFoot = true, Spike = true, Finial = true,
	Toe = true, EyeRing = true, WingTip = true, Windfall = true, TankBand = true, PlinthFoot = true,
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

-- Each farm is its own place (Kegan, 2026-12-18: "some of these quests feel impossible to complete
-- since all the farms are the same"): a name no other farm has, its barn (or windmill) painted a
-- colour of its own, and a giant figure by its gate. Round the Farm Loop, farm i takes paint
-- (i - 1) % 9 and figure (i - 1) % 7, so no two farms share both and neighbours differ in each.
-- Quest words name the farm and its look (FarmProps.describe), the Warp map marks each one with
-- its figure, and its name rises on screen as you drive in (shared/Places).
--
-- More names, for farms whose old name another farm had already taken (the first keeps it). No
-- two farms share a first word.
local EXTRA = {
	"AMBER FIELDS", "APPLEWOOD", "BARLEY BROOK", "BIRCHWOOD", "CEDAR GROVE", "CHERRY LANE",
	"CORNFLOWER", "COTTONWOOD", "DAISY CHAIN", "DRIFTWOOD", "ELDERBERRY", "FERNDALE", "HAWTHORN",
	"HICKORY", "HOLLYHOCK", "IVY BANK", "JUNIPER", "KESTREL", "LAVENDER", "LILAC", "MARIGOLD",
	"MEADOWLARK", "MULBERRY", "PEBBLE CREEK", "PINECONE", "POPPY FIELD", "QUAIL RUN", "RIVERBEND",
	"SAGEBRUSH", "SILVER BIRCH", "STRAWBERRY", "SWEETBRIAR", "THISTLEDOWN", "TIMBERLINE", "VIOLET",
	"WHISTLE STOP", "WILDFLOWER", "YARROW", "ACORN", "BEECHWOOD", "DANDELION", "GOOSEBERRY",
	"SPARROW HILL", "PUMPKIN PATCH", "SNOWDROP", "OLD ORCHARD", "CRICKET",
}

export type Paint = { word: string, c: string, trim: string, board: string, ink: string }
-- The barn's (or windmill's) colour, its trim, and the name board on its front (board, letters).
local PAINTS: { Paint } = {
	{ word = "red", c = "#b23a2e", trim = TRIM, board = TRIM, ink = "#8e2a21" },
	{ word = "blue", c = "#2f5f9e", trim = TRIM, board = TRIM, ink = "#244a7c" },
	{ word = "green", c = "#2f7a45", trim = TRIM, board = TRIM, ink = "#235c34" },
	{ word = "yellow", c = "#e2b53b", trim = TRIM, board = "#5d4037", ink = "#ffe082" },
	{ word = "white", c = "#ece6d8", trim = "#b23a2e", board = "#b23a2e", ink = "#ffffff" },
	{ word = "black", c = "#2e2c2b", trim = TRIM, board = TRIM, ink = "#2e2c2b" },
	{ word = "orange", c = "#d8762c", trim = TRIM, board = TRIM, ink = "#a8571c" },
	{ word = "teal", c = "#1f8580", trim = TRIM, board = TRIM, ink = "#17625e" },
	{ word = "purple", c = "#7a4a9c", trim = TRIM, board = TRIM, ink = "#5c3778" },
}
FarmProps.PAINTS = PAINTS

export type Figure = { id: string, word: string, icon: string }
-- The giant figure by each farm's gate, what the quests call it, and its mark on the Warp map.
local FIGURES: { Figure } = {
	{ id = "cow", word = "giant cow", icon = "🐄" },
	{ id = "rooster", word = "giant rooster", icon = "🐓" },
	{ id = "tractor", word = "giant tractor", icon = "🚜" },
	{ id = "apple", word = "giant apple", icon = "🍎" },
	{ id = "sheep", word = "giant sheep", icon = "🐑" },
	{ id = "tower", word = "water tower", icon = "💧" },
	{ id = "horse", word = "giant horse", icon = "🐴" },
}
FarmProps.FIGURES = FIGURES

local function oldName(kind: string, seed: number): string
	return NAMES[1 + (seed * 7 + 3) % #NAMES] .. " " .. (KEEPS[kind] or "FARM")
end

-- Landscape (read once, when a farm's look is first asked for: Landscape itself never needs us).
local function landscape(): any
	local env = (getfenv(1) :: any)
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Landscape")) :: any
	end
	return (require :: any)("./Landscape")
end

export type Look = { name: string, paint: Paint, figure: Figure, index: number }
local looks: { [number]: Look }? = nil
-- Every farm's look, by its seed (a seed that's no farm's, in the tests' and galleries' farms,
-- gets one from the seed itself).
local function lookOf(kind: string, seed: number): Look
	if not looks then
		local all: { [number]: Look } = {}
		local taken: { [string]: boolean } = {}
		local extra = 0
		-- (Each farm's first word is its own too: no "Quill Field Farm" beside "Quill Field Dairy".)
		for i, f in landscape().FARMS do
			local base = NAMES[1 + (f.seed * 7 + 3) % #NAMES]
			while taken[base] do
				extra += 1
				base = EXTRA[(extra - 1) % #EXTRA + 1] or "MEADOW"
				if extra > #EXTRA then
					base = `{base} {extra // #EXTRA + 1}`
				end
			end
			taken[base] = true
			local name = base .. " " .. (KEEPS[f.kind] or "FARM")
			all[f.seed] = { name = name, paint = PAINTS[(i - 1) % #PAINTS + 1], figure = FIGURES[(i - 1) % #FIGURES + 1], index = i }
		end
		looks = all
	end
	local got = (looks :: { [number]: Look })[seed]
	if got then
		return got
	end
	return { name = oldName(kind, seed), paint = PAINTS[(seed - 1) % #PAINTS + 1], figure = FIGURES[(seed - 1) % #FIGURES + 1], index = 0 }
end
FarmProps.look = lookOf

-- The name on farm seed's gate (and its barn).
function FarmProps.name(kind: string, seed: number): string
	return lookOf(kind, seed).name
end

-- A farm's name as the quests write it: "Quill Field Dairy".
function FarmProps.title(kind: string, seed: number): string
	local words = string.split(string.lower(lookOf(kind, seed).name), " ")
	for i, w in words do
		words[i] = string.upper(string.sub(w, 1, 1)) .. string.sub(w, 2)
	end
	return table.concat(words, " ")
end

-- How to know it from the road: "red barn, giant cow at the gate" (a windmill farm has no barn).
function FarmProps.describe(kind: string, seed: number): string
	local l = lookOf(kind, seed)
	local what = if kind == "windmill" then "windmill" else "barn"
	local by = if l.figure.id == "tower" then "by the gate" else "at the gate"
	return `{l.paint.word} {what}, {l.figure.word} {by}`
end

-- "Quill Field Dairy (blue barn, giant cow at the gate)": a farm in quest words.
function FarmProps.words(kind: string, seed: number): string
	return `{FarmProps.title(kind, seed)} ({FarmProps.describe(kind, seed)})`
end

-- Adds a gable roof over a box w (along u) by d (along v) whose top is at y, ridge along u.
local function gable(out: { Piece }, name: string, u: number, y: number, v: number, w: number, d: number, rise: number, c: string, lod: string)
	local over = 1.5
	table.insert(out, { n = name, s = "Wedge", u = u, y = y + rise / 2, v = v - d / 4 - over / 2, w = w + over * 2, h = rise, d = d / 2 + over, c = c, lod = lod, solid = true, shadow = true })
	table.insert(out, { n = name, s = "Wedge", u = u, y = y + rise / 2, v = v + d / 4 + over / 2, w = w + over * 2, h = rise, d = d / 2 + over, ry = math.pi, c = c, lod = lod, solid = true, shadow = true })
end

-- A window on a wall facing -v (turned ry to face elsewhere): white frame, glass, cross bars.
-- open: the wall behind has a hole and a room (the farmhouse's upstairs), so the glass is clear
-- and the frame is a ring round it, not a board behind it.
local function window(out: { Piece }, u: number, y: number, v: number, w: number, h: number, ry: number?, open: boolean?)
	local m: { Piece } = {}
	if open then
		for _, side in { -1, 1 } do
			add(m, "Frame", "Block", side * (w / 2 + 0.2), 0, 0, 0.4, h + 0.8, 0.25, TRIM)
			add(m, "Frame", "Block", 0, side * (h / 2 + 0.2), 0, w, 0.4, 0.25, TRIM)
		end
		add(m, "Window", "Block", 0, 0, -0.1, w, h, 0.2, GLASS, { m = "Glass", t = 0.78 })
	else
		add(m, "Frame", "Block", 0, 0, 0, w + 0.8, h + 0.8, 0.25, TRIM)
		add(m, "Window", "Block", 0, 0, -0.1, w, h, 0.2, GLASS, { m = "Glass" })
	end
	add(m, "Bar", "Block", 0, 0, -0.22, 0.22, h, 0.12, TRIM)
	add(m, "Bar", "Block", 0, 0, -0.22, w, 0.22, 0.12, TRIM)
	add(m, "Sill", "Block", 0, -h / 2 - 0.45, -0.25, w + 1.2, 0.3, 0.6, TRIM)
	put(out, m, u, y, v, ry or 0)
end

-- A building's walls as a hollow shell (near): four walls with doorways cut in them, a floor at
-- floor and a ceiling under the roof. fronts/backs: doorways in the -v / +v wall, { u, w, h } each
-- (h measured from the ground). Inside walls are lining.
-- A front doorway with a bottom, { u, w, top, bottom }, is a window hole. upper: the front wall
-- above split has window holes, { u, w, low, high } each (the farmhouse's upstairs rooms); the
-- doorways stop at split. sides: window holes in both end walls, { v, w, low, high } each.
local SHELL_T = 0.6
type Upper = { split: number, holes: { { number } } }
local function shell(out: { Piece }, u: number, v: number, W: number, H: number, D: number, wall: string, fronts: { { number } }, backs: { { number } }, floor: number, lining: string, upper: Upper?, sides: { { number } }?)
	local T = SHELL_T
	-- The lining inside a front or back wall piece, from the floor up (without it the room showed the
	-- outside's boards on two of its four walls). Doorway and window edges keep the wall's own colour.
	local function lined(l: number, r: number, b: number, t: number, vv: number)
		b, t = math.max(b, floor), math.min(t, H - 0.4)
		l, r = math.max(l, u - W / 2 + T + 0.1), math.min(r, u + W / 2 - T - 0.1)
		if r - l > 0.05 and t - b > 0.05 then
			local inward = if vv < v then 1 else -1
			table.insert(out, { n = "Lining", s = "Block", u = (l + r) / 2, y = (b + t) / 2, v = vv + inward * (T / 2 + 0.03), w = r - l, h = t - b, d = 0.06, c = lining, lod = "fine" })
		end
	end
	local function band(vv: number, holes: { { number } }, bottom: number, top: number)
		-- A wall along u at vv from bottom to top, with window holes left open.
		local at = u - W / 2
		local function piece(l: number, r: number, b: number, t: number)
			if r - l > 0.05 and t - b > 0.05 then
				table.insert(out, { n = "Wall", s = "Block", u = (l + r) / 2, y = (b + t) / 2, v = vv, w = r - l, h = t - b, d = T, c = wall, m = "WoodPlanks", lod = "near", solid = true })
			end
		end
		for _, c in holes do
			local l, r = c[1] - c[2] / 2, c[1] + c[2] / 2
			piece(at, l, bottom, top)
			piece(l, r, bottom, c[3])
			piece(l, r, c[4], top)
			at = r
		end
		piece(at, u + W / 2, bottom, top)
	end
	local function wallWithDoors(vv: number, doors: { { number } }, H: number)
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
				lined(at, l, 0, H, vv)
			end
			if H - c[3] > 0.05 then
				table.insert(out, { n = "Wall", s = "Block", u = c[1], y = (c[3] + H) / 2, v = vv, w = c[2], h = H - c[3], d = T, c = wall, m = "WoodPlanks", lod = "near", solid = true })
				lined(l, r, c[3], H, vv)
			end
			if c[4] then
				table.insert(out, { n = "Wall", s = "Block", u = c[1], y = c[4] / 2, v = vv, w = c[2], h = c[4], d = T, c = wall, m = "WoodPlanks", lod = "near", solid = true })
				lined(l, r, 0, c[4], vv)
			end
			at = r
		end
		if u + W / 2 - at > 0.05 then
			table.insert(out, { n = "Wall", s = "Block", u = (at + u + W / 2) / 2, y = H / 2, v = vv, w = u + W / 2 - at, h = H, d = T, c = wall, m = "WoodPlanks", lod = "near", solid = true })
			lined(at, u + W / 2, 0, H, vv)
		end
	end
	if upper then
		wallWithDoors(v - D / 2 + T / 2, fronts, upper.split)
		local holes = table.clone(upper.holes)
		table.sort(holes, function(a, b)
			return a[1] < b[1]
		end)
		band(v - D / 2 + T / 2, holes, upper.split, H)
	else
		wallWithDoors(v - D / 2 + T / 2, fronts, H)
	end
	wallWithDoors(v + D / 2 - T / 2, backs, H)
	for _, side in { -1, 1 } do
		-- (Each end wall in pieces round its windows; the lining just inside it likewise.)
		local function piece(v0: number, v1: number, b: number, t: number)
			if v1 - v0 < 0.05 or t - b < 0.05 then
				return
			end
			table.insert(out, { n = "Wall", s = "Block", u = u + side * (W / 2 - T / 2), y = (b + t) / 2, v = (v0 + v1) / 2, w = T, h = t - b, d = v1 - v0, c = wall, m = "WoodPlanks", lod = "near", solid = true })
			local lb = math.max(b, floor)
			table.insert(out, { n = "Lining", s = "Block", u = u + side * (W / 2 - T - 0.05), y = (lb + t) / 2, v = (v0 + v1) / 2, w = 0.1, h = t - lb, d = v1 - v0, c = lining, lod = "fine" })
		end
		local from = v - D / 2 + T
		for _, c in sides or {} do
			local l, r = c[1] - c[2] / 2, c[1] + c[2] / 2
			piece(from, l, 0, H)
			piece(l, r, 0, c[3])
			piece(l, r, c[4], H)
			from = r
		end
		piece(from, v + D / 2 - T, 0, H)
	end
	table.insert(out, { n = "Floor", s = "Block", u = u, y = floor - 0.3, v = v, w = W - 2 * T, h = 0.6, d = D - 2 * T, c = "#8d6e63", m = "WoodPlanks", lod = "near", solid = true })
	table.insert(out, { n = "Ceiling", s = "Block", u = u, y = H - 0.2, v = v, w = W - 2 * T, h = 0.4, d = D - 2 * T, c = lining, lod = "near" })
end

-- The farmhouse's upstairs, seen through its three front windows (no stairs up: players can't go
-- there): a row of rooms along the front, UP_DEPTH deep, over a floor white underneath (the
-- downstairs ceiling at 8.4); the rest of the upstairs stays solid. Window holes in the front wall
-- (UP_HOLES, shell's upper) let you see in. Over the hall a sewing room; a bedroom either side.
-- The walls, floor, beds, wardrobes and desks are near (seen as soon as the house is), the small
-- things in them fine. Ceiling lamps light at night (client/WindowLights "Lantern").
local UP_FLOOR, UP_TOP, UP_DEPTH = 9.0, 14.4, 6.5
local UP_PAPER = { "#e9dcc3", "#d9e4d2", "#e8d3cf", "#d6dde8", "#efe3c8" }
local QUILT = { "#8e3b2f", "#3f6e9e", "#5c7f4e", "#b5654a", "#7a5c8e" }
-- The upstairs windows' u (from the house's middle) and holes, { u, w, low, high } as shell's upper.
local UP_WINDOWS = { -11.5, -3, 8 }
local function upHoles(u: number): { { number } }
	local holes = {}
	for _, wu in UP_WINDOWS do
		table.insert(holes, { u + wu, 3.4, 11 - 1.7, 11 + 1.7 })
	end
	return holes
end
local function upstairs(out: { Piece }, u: number, v: number, W: number, D: number, seed: number)
	local T = SHELL_T
	local x0, x1, z0, z1 = u - W / 2 + T, u + W / 2 - T, v - D / 2 + T, v + D / 2 - T
	local zb = z0 + UP_DEPTH
	local mid = (z0 + zb) / 2
	local H = UP_TOP - UP_FLOOR
	local function n(name: string, s: string, a: number, y: number, b: number, w: number, h: number, d: number, c: string, o: { [string]: any }?)
		local q: { [string]: any } = { lod = "near" }
		if o then
			for k, x in o do
				q[k] = x
			end
		end
		add(out, name, s, a, UP_FLOOR + y, b, w, h, d, c, q)
	end
	local function f(name: string, s: string, a: number, y: number, b: number, w: number, h: number, d: number, c: string, o: { [string]: any }?)
		local q: { [string]: any } = { lod = "fine" }
		if o then
			for k, x in o do
				q[k] = x
			end
		end
		add(out, name, s, a, UP_FLOOR + y, b, w, h, d, c, q)
	end
	local function pick(list: { string }, k: number): string
		return list[1 + math.floor(hash(seed, k) * #list)]
	end
	-- The solid back of the upstairs, the floor (white under, boards on top) and the ceiling.
	table.insert(out, { n = "Upstairs", s = "Block", u = u, y = (8.4 + 15) / 2, v = (zb + z1) / 2, w = W - 2 * T, h = 15 - 8.4, d = z1 - zb, c = "#f5f2ea", lod = "near", solid = true })
	table.insert(out, { n = "Upstairs", s = "Block", u = u, y = (8.4 + UP_FLOOR - 0.1) / 2, v = mid, w = W - 2 * T, h = UP_FLOOR - 0.1 - 8.4, d = UP_DEPTH, c = "#f5f2ea", lod = "near", solid = true })
	n("Boards", "Block", u, -0.05, mid, W - 2 * T, 0.1, UP_DEPTH, "#9c7a5b", { m = "WoodPlanks" })
	table.insert(out, { n = "UpCeiling", s = "Block", u = u, y = (UP_TOP + 15) / 2, v = mid, w = W - 2 * T, h = 15 - UP_TOP, d = UP_DEPTH, c = "#f5f2ea", lod = "near" })
	-- Three rooms: walls between them, wallpaper on the back and end walls, a
	-- ceiling lamp each.
	local cuts = { x0, u - 7.5, u + 2, x1 }
	for k = 2, 3 do
		n("Partition", "Block", cuts[k], H / 2, mid, 0.3, H, UP_DEPTH, "#efe6d6")
	end
	for k = 1, 3 do
		local l, r = cuts[k] + (if k > 1 then 0.15 else 0), cuts[k + 1] - (if k < 3 then 0.15 else 0)
		local paper = pick(UP_PAPER, 40 + k)
		n("Paper", "Block", (l + r) / 2, H / 2, zb - 0.05, r - l, H, 0.1, paper)
		if k ~= 2 then
			-- (Just inside the shell's own lining, which runs up here too.)
			local e = if k == 1 then l + 0.15 else r - 0.15
			n("Paper", "Block", e, H / 2, mid, 0.1, H, UP_DEPTH, paper)
		end
		n("RoomLamp", "Cylinder", (l + r) / 2, H - 0.2, mid + 0.5, 0.35, 1.3, 1.3, "#fff3c4", { rz = HALF_PI, m = "Glass", lamp = "#ffd59a", light = { range = 9, brightness = 1.1, colour = "#ffd59a" } })
	end
	-- West bedroom (window at u - 11.5): a single bed along the end wall, a nightstand with a lamp,
	-- a rag rug, a picture over the bed.
	local quilt = pick(QUILT, 50)
	local bu = x0 + 1.95
	n("Bed", "Block", bu, 0.7, zb - 2.9, 3.6, 0.8, 5.4, "#6d4c41", { m = "Wood" })
	n("Quilt", "Block", bu + 0.1, 1.25, zb - 3.4, 3.6, 0.3, 4.4, quilt, { m = "Fabric" })
	n("Headboard", "Block", bu, 1.6, zb - 0.35, 3.8, 3.2, 0.3, "#5d4037", { m = "Wood" })
	f("Pillow", "Block", bu, 1.45, zb - 1.1, 2.6, 0.45, 1.1, "#f5f2ea", { m = "Fabric" })
	n("Nightstand", "Block", bu + 3, 1.1, zb - 0.8, 1.5, 2.2, 1.3, "#6d4c41", { m = "Wood" })
	f("LampBase", "Cylinder", bu + 3, 2.6, zb - 0.8, 0.8, 0.3, 0.3, "#3e3a36", { rz = HALF_PI, m = "Metal" })
	f("LampShade", "Cylinder", bu + 3, 3.3, zb - 0.8, 0.8, 0.9, 0.9, "#fff3c4", { rz = HALF_PI, lamp = "#ffcc80" })
	f("Rug", "Cylinder", bu + 2.6, 0.03, mid - 0.5, 0.06, 3, 3, pick(QUILT, 51), { rz = HALF_PI, m = "Fabric" })
	f("Picture", "Block", bu, 4.1, zb - 0.14, 2.6, 1.8, 0.1, "#c9a227")
	f("Painting", "Block", bu, 4.1, zb - 0.2, 2.2, 1.4, 0.05, "#7fb069")
	-- The sewing room over the hall (window at u - 3): a sewing table with its machine, a
	-- chair, a dress form, a bookcase.
	local su = u - 3
	n("SewTable", "Block", su, 2.4, zb - 0.9, 4, 0.25, 1.6, "#8d6e63", { m = "Wood" })
	n("TableLegs", "Block", su, 1.15, zb - 0.9, 3.7, 2.3, 1.3, "#6d4c41", { m = "Wood", t = 0.5 })
	f("Machine", "Block", su - 0.4, 3, zb - 0.9, 1.6, 1, 0.6, "#263238", { m = "Metal" })
	n("Chair", "Block", su, 1.5, zb - 2.5, 1.5, 0.25, 1.5, "#a1887f", { m = "Wood" })
	n("ChairBack", "Block", su, 2.6, zb - 3.2, 1.5, 2, 0.2, "#a1887f", { m = "Wood" })
	f("ChairLegs", "Block", su, 0.7, zb - 2.5, 1.3, 1.4, 1.3, "#6d4c41", { m = "Wood", t = 0.4 })
	n("DressForm", "Block", u - 6.2, 3.1, zb - 1.3, 1.3, 2, 0.9, pick(QUILT, 53), { m = "Fabric" })
	f("FormStand", "Cylinder", u - 6.2, 1.1, zb - 1.3, 2.2, 0.2, 0.2, "#3e3a36", { rz = HALF_PI, m = "Metal" })
	n("Bookcase", "Block", u + 0.4, 2.6, zb - 0.6, 2.4, 5.2, 1, "#5d4037", { m = "Wood" })
	for r = 0, 2 do
		for k = 0, 1 do
			f("Books", "Block", u - 0.15 + k * 1.05, 0.95 + r * 1.65, zb - 1.05, 0.95, 1.2 - k * 0.2, 0.1, ({ "#c62828", "#1565c0", "#2e7d32", "#f9a825", "#6a1b9a", "#ef6c00" })[1 + (k + r * 2 + seed) % 6])
		end
	end
	-- The main bedroom (window at u + 8): a double bed along the back wall, a nightstand, a
	-- dresser with a mirror, a wardrobe by the end wall, a rug.
	local mu = u + 5.6
	n("Bed", "Block", mu, 0.7, zb - 2.3, 6, 0.8, 4.4, "#5d4037", { m = "Wood" })
	n("Quilt", "Block", mu + 0.5, 1.25, zb - 2.3, 5, 0.3, 4.4, pick(QUILT, 54), { m = "Fabric" })
	n("Headboard", "Block", u + 2.4, 1.8, zb - 2.3, 0.3, 3.6, 4.6, "#4e342e", { m = "Wood" })
	f("Pillow", "Block", u + 3.2, 1.45, zb - 1.3, 1.1, 0.45, 1.6, "#f5f2ea", { m = "Fabric" })
	f("Pillow", "Block", u + 3.2, 1.45, zb - 3.3, 1.1, 0.45, 1.6, "#f5f2ea", { m = "Fabric" })
	n("Nightstand", "Block", u + 3, 1.1, zb - 5.3, 1.3, 2.2, 1.4, "#6d4c41", { m = "Wood" })
	f("LampBase", "Cylinder", u + 3, 2.6, zb - 5.3, 0.8, 0.3, 0.3, "#3e3a36", { rz = HALF_PI, m = "Metal" })
	f("LampShade", "Cylinder", u + 3, 3.3, zb - 5.3, 0.8, 0.9, 0.9, "#fff3c4", { rz = HALF_PI, lamp = "#ffcc80" })
	n("Dresser", "Block", u + 10.4, 1.5, zb - 0.9, 3.4, 3, 1.6, "#8d6e63", { m = "Wood" })
	f("Drawer", "Block", u + 10.4, 1.5, zb - 1.72, 3, 0.08, 0.06, "#4e342e")
	n("Mirror", "Block", u + 10.4, 4.3, zb - 0.25, 2.2, 2.4, 0.15, "#cfe0ea", { m = "Glass" })
	n("Wardrobe", "Block", x1 - 1, 2.6, zb - 3.6, 1.8, 5.2, 3, "#6d4c41", { m = "Wood" })
	f("WardrobeSplit", "Block", x1 - 1.92, 2.6, zb - 3.6, 0.05, 4.8, 0.08, "#3e2723")
	f("Rug", "Block", u + 8, 0.03, mid - 0.4, 4.6, 0.06, 2.6, pick(QUILT, 55), { m = "Fabric" })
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
	upstairs(out, u, v, W, D, seed)
	-- (The downstairs windows are real: holes in the walls, clear glass.) Their inside sills.
	for _, wu in { u - 11.5, u + 8 } do
		f("Sill", "Block", wu, 1.95, z0 + 0.3, 4, 0.25, 0.6, "#f5f2ea")
	end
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
	f("LampShade", "Cylinder", x1 - 1.2, 5.3, v - 4.5, 1.2, 1.4, 1.4, "#fff3c4", { rz = HALF_PI, m = "Neon", light = { range = 8, brightness = 0.8, colour = "#ffd9a0" } })
	f("Bookcase", "Block", u + 2, 2.8, z1 - 0.7, 5, 5.6, 1.2, "#5d4037", { m = "Wood", solid = true })
	for r = 0, 2 do
		for k = 0, 5 do
			f("Books", "Block", u + 0.1 + k * 0.75, 0.9 + r * 1.75, z1 - 1, 0.6, 1.2, 0.8, ({ "#c62828", "#1565c0", "#2e7d32", "#f9a825", "#6a1b9a", "#ef6c00" })[1 + (k + r + seed) % 6])
		end
	end
	f("Picture", "Block", x1 - 0.12, 4.2, v + 5.2, 0.1, 2.4, 3.2, "#c9a227")
	f("Painting", "Block", x1 - 0.18, 4.2, v + 5.2, 0.05, 1.9, 2.7, "#6f9fd8")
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
	f("Shelf", "Block", x0 + 0.5, 5.2, v + 4.2, 1, 0.2, 4, "#5d4037", { m = "Wood" })
	for k = 0, 4 do
		f("Jar", "Cylinder", x0 + 0.5, 5.65, v + 2.6 + k * 0.8, 0.7, 0.6, 0.6, ({ "#e57373", "#ffd54f", "#aed581", "#ba68c8", "#ff8a65" })[k + 1], { rz = HALF_PI, m = "Glass" })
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
	-- (The rooms' own soft light: short enough to stay between the walls, which it can shine through.)
	f("Light", "Block", u, 6.95, v, 3, 0.15, 3, "#fff6dc", { m = "Neon", light = { range = 15, brightness = 1.2, colour = "#ffdfae" } })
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
		f("Lantern", "Block", lu2, H - FL - 3.3, v - 4, 0.8, 1, 0.8, "#ffcf70", { m = "Neon", light = { range = 13, brightness = 1, colour = "#ffcf8a" } })
	end
end

local function house(out: { Piece }, u: number, v: number, seed: number, winter: boolean)
	local wall = WALL[1 + math.floor(hash(seed, 1) * #WALL)]
	local roof = if winter then SNOW else ROOF[1 + math.floor(hash(seed, 2) * #ROOF)]
	local W, H, D = 30, 15, 22
	local f = v - D / 2
	-- From far off one solid block; near, a hollow shell you can walk into (farmInside).
	table.insert(out, { n = "House", s = "Block", u = u, y = H / 2, v = v, w = W, h = H, d = D, c = wall, m = "WoodPlanks", lod = "mid", solid = true, shadow = true })
	shell(out, u, v, W, H, D, wall, { { u - 3, 4.4, 8.4 }, { u - 11.5, 3.4, 6.7, 3.3 }, { u + 8, 3.4, 6.7, 3.3 } }, {}, 1.2, "#f1e6d2", { split = 8.4, holes = upHoles(u) }, { { v, 3.4, 4.8, 8.2 } })
	gable(out, "Roof", u, H, v, W, D, 9, roof, "both")
	-- A stone footing, white corner boards and eaves.
	-- (Its top a touch under the floor inside, so the two never flicker.)
	add(out, "Footing", "Block", u, 0.55, v, W + 0.5, 1.1, D + 0.5, "#9e9890", { m = "Cobblestone" })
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
		window(out, wy[1], wy[2], f - 0.15, 3.4, 3.4, nil, true)
		for _, side in { -1, 1 } do
			add(out, "Shutter", "Block", wy[1] + side * 2.75, wy[2], f - 0.2, 1.3, 4.2, 0.3, shutter, { m = "WoodPlanks" })
		end
	end
	window(out, u - W / 2 - 0.15, 6.5, v, 3.4, 3.4, HALF_PI, true)
	window(out, u + W / 2 + 0.15, 6.5, v, 3.4, 3.4, -HALF_PI, true)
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

local function barn(out: { Piece }, u: number, v: number, seed: number, winter: boolean, paint: Paint, name: string?)
	local red, trim = paint.c, paint.trim
	local W, H, D = 38, 20, 30
	-- From far off one solid block; near, a hollow shell you can walk into (barnInside).
	table.insert(out, { n = "Barn", s = "Block", u = u, y = H / 2, v = v, w = W, h = H, d = D, c = red, m = "WoodPlanks", lod = "mid", solid = true, shadow = true })
	shell(out, u, v, W, H, D, red, { { u, 14, 14 } }, { { u + 8, 5, 8 } }, 1.8, "#a1745a", nil, { { v - 7, 3.2, 12.8, 16 }, { v + 7, 3.2, 12.8, 16 } })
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
	add(out, "Footing", "Block", u, 0.85, v, W + 0.6, 1.7, D + 0.6, "#8f8a84", { m = "Cobblestone" })
	add(out, "Apron", "Block", u, 0.5, v - D / 2 - 3.5, 18, 1, 7, "#a9a59c", { m = "Concrete" })
	-- The big doors with white trim and an X brace, a hay-loft door above, trim at the corners.
	local f = v - D / 2 - 0.2
	-- The big doors, slid open along their track to either side: white trim and an X brace each.
	for _, side in { -1, 1 } do
		local du = u + side * 10.6
		table.insert(out, { n = "Door", s = "Block", u = du, y = 7, v = f - 0.55, w = 7.2, h = 14, d = 0.4, c = red, m = "WoodPlanks", lod = "near" })
		for _, t in { { 0, 13.75, 7.4, 0.6 }, { 0, 0.3, 7.4, 0.6 }, { -3.3, 7, 0.7, 14 }, { 3.3, 7, 0.7, 14 } } do
			table.insert(out, { n = "Trim", s = "Block", u = du + t[1], y = t[2], v = f - 0.8, w = t[3], h = t[4], d = 0.2, c = trim, lod = "near" })
		end
		local diag = math.sqrt(6.6 ^ 2 + 13.4 ^ 2)
		local a = math.atan2(13.4, 6.6)
		for _, sgn in { 1, -1 } do
			table.insert(out, { n = "Brace", s = "Block", u = du, y = 7, v = f - 0.85, w = diag - 0.6, h = 0.6, d = 0.2, rz = sgn * a, c = trim, lod = "near" })
		end
	end
	-- The doorway's white frame.
	for _, t in { { 0, 14.3, 15, 0.9 }, { -7.2, 7, 0.9, 14.6 }, { 7.2, 7, 0.9, 14.6 } } do
		table.insert(out, { n = "Trim", s = "Block", u = u + t[1], y = t[2], v = f - 0.1, w = t[3], h = t[4], d = 0.3, c = trim, lod = "near" })
	end
	add(out, "Track", "Block", u, 14.9, f - 0.35, 30, 0.4, 0.3, "#3e3a36", { m = "Metal" })
	-- The farm's name on a board across the front, over the doors (under the loft door).
	if name then
		table.insert(out, { n = "NameBoard", s = "Block", u = u, y = 16.75, v = f - 0.15, w = 26, h = 3, d = 0.3, c = paint.board, m = "WoodPlanks", lod = "near", text = name, tc = paint.ink, ts = "none" })
	end
	table.insert(out, { n = "Loft", s = "Block", u = u, y = H + 1.5, v = f - 0.1, w = 6, h = 6, d = 0.3, c = trim, lod = "near" })
	table.insert(out, { n = "Loft", s = "Block", u = u, y = H + 1.5, v = f - 0.2, w = 4.6, h = 4.6, d = 0.3, c = DARK, lod = "near" })
	-- A hay hood over the loft door, its pulley beam reaching out.
	add(out, "Hood", "Block", u, H + 5.6, f - 1.4, 7, 0.5, 3, roof, { rx = -0.25 })
	add(out, "Beam", "Block", u, H + 5, f - 1.6, 0.6, 0.6, 3.6, "#5d4037", { m = "Wood" })
	add(out, "Pulley", "Cylinder", u, H + 4.3, f - 3, 0.4, 0.9, 0.9, "#3e3a36", { m = "Metal" })
	-- White corner boards all round, a white band at the eaves.
	for _, cu in { -W / 2, W / 2 } do
		for _, cv in { -D / 2, D / 2 } do
			add(out, "Trim", "Block", u + cu, H / 2, v + cv, 0.9, H, 0.9, trim)
		end
	end
	for _, side in { -1, 1 } do
		add(out, "Trim", "Block", u, H - 0.3, v + side * (D / 2 + 0.2), W, 0.6, 0.3, trim)
	end
	-- Two windows down each side (over the loft's floor inside, seen through), a small door at the back.
	for _, side in { -1, 1 } do
		for _, wv in { -7, 7 } do
			window(out, u + side * (W / 2 + 0.15), 14.4, v + wv, 3.2, 3.2, -side * HALF_PI, true)
		end
	end
	-- The back door, open: its frame round the doorway, the door swung out against the wall.
	for _, side in { -1, 1 } do
		add(out, "Trim", "Block", u + 8 + side * 2.75, 5.2, v + D / 2 + 0.25, 0.5, 7.4, 0.4, trim)
	end
	add(out, "Trim", "Block", u + 8, 9.95, v + D / 2 + 0.25, 6, 0.5, 0.4, trim)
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

FarmProps.cowPieces = cowModel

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
local function windmill(out: { Piece }, u: number, v: number, seed: number, paint: Paint?)
	local coat = if paint then paint.c else "#b23a2e"
	local H = 42
	table.insert(out, { n = "Tower", s = "Block", u = u, y = 7, v = v, w = 10, h = 14, d = 10, c = "#eceff1", m = "Plaster", lod = "both", solid = true, shadow = true })
	table.insert(out, { n = "Tower", s = "Block", u = u, y = 21, v = v, w = 8.8, h = 14, d = 8.8, c = "#eceff1", m = "Plaster", lod = "both", solid = true, shadow = true })
	table.insert(out, { n = "Tower", s = "Block", u = u, y = 35, v = v, w = 7.6, h = 14, d = 7.6, c = "#eceff1", m = "Plaster", lod = "both", solid = true, shadow = true })
	add(out, "Footing", "Block", u, 1.2, v, 10.8, 2.4, 10.8, "#8f8a84", { m = "Cobblestone" })
	-- Bands where the tower steps in, the gallery and its rail.
	for _, b in { { 14, 10.4 }, { 28, 9.2 } } do
		add(out, "Band", "Block", u, b[1], v, b[2], 0.6, b[2], coat)
	end
	add(out, "Gallery", "Block", u, 27.6, v, 13, 0.5, 13, "#6d4c41", { m = "WoodPlanks" })
	for _, side in { -1, 1 } do
		add(out, "Rail", "Block", u, 29.4, v + side * 6.3, 13, 0.3, 0.3, "#5d4037", { m = "Wood" })
		add(out, "Rail", "Block", u + side * 6.3, 29.4, v, 0.3, 0.3, 13, "#5d4037", { m = "Wood" })
		for _, k in { -1, 1 } do
			add(out, "Post", "Block", u + side * 6.3, 28.6, v + k * 6.3, 0.35, 1.8, 0.35, "#5d4037", { m = "Wood" })
		end
	end
	table.insert(out, { n = "Cap", s = "Wedge", u = u, y = H + 2.5, v = v - 2, w = 9, h = 5, d = 4, c = coat, m = "WoodPlanks", lod = "both" })
	table.insert(out, { n = "Cap", s = "Wedge", u = u, y = H + 2.5, v = v + 2, w = 9, h = 5, d = 4, ry = math.pi, c = coat, m = "WoodPlanks", lod = "both" })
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

-- A pine as the camps' own (one of the towns' pine trees), for shared/QuestProps.
function FarmProps.pine(out: { Piece }, u: number, y: number, v: number, size: number, winter: boolean)
	pineAt(out, u, y, v, size, winter, "both")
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

-- A shrub at (u, v), its foot y (the ground's lowest point under it, so no side floats over a slope):
-- three leafy lumps of greens, or in winter a dark evergreen with a cap of snow on top (one white
-- ball on the snow read as a stray snowball). Land: shared/Landscape, to bed it on its slope.
local function shrub(out: { Piece }, Land: any, u: number, y: number, v: number, size: number, salt: number, winter: boolean, lod: string)
	for _, o in { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } do
		y = math.min(y, Land.sample(u + o[1] * size * 0.5, v + o[2] * size * 0.5).h)
	end
	local turn = hash(salt, 21) * math.pi * 2
	local greens = if winter then { "#4d6a45", "#56744c", "#45603f" } else { "#4a7f2e", "#5b8f37", "#3f7228" }
	-- The main lump, and two smaller ones leaning out of it either side.
	table.insert(out, { n = "Bush", s = "Egg", u = u, y = y + size * 0.32, v = v, w = size, h = size * 0.78, d = size * 0.9, ry = turn, c = greens[1], m = "Grass", lod = lod })
	for k = 0, 1 do
		local a = turn + (k - 0.5) * 2.4
		local r = size * 0.32
		local sz = size * (0.6 + 0.12 * hash(salt, 22 + k))
		table.insert(out, { n = "Bush", s = "Egg", u = u + math.cos(a) * r, y = y + sz * 0.3, v = v - math.sin(a) * r, w = sz, h = sz * 0.8, d = sz, ry = a, c = greens[2 + k], m = "Grass", lod = lod })
	end
	if winter then
		-- Snow lying on its top, a little smaller than the lump and flattened, and a dab on each
		-- side lump.
		for k = 0, 1 do
			local a = turn + (k - 0.5) * 2.4
			local sz = size * (0.6 + 0.12 * hash(salt, 22 + k))
			table.insert(out, { n = "BushSnow", s = "Egg", u = u + math.cos(a) * size * 0.36, y = y + sz * 0.62, v = v - math.sin(a) * size * 0.36, w = sz * 0.62, h = sz * 0.26, d = sz * 0.58, ry = a, c = SNOW, m = "Snow", lod = lod })
		end
		table.insert(out, { n = "BushSnow", s = "Egg", u = u, y = y + size * 0.62, v = v, w = size * 0.76, h = size * 0.32, d = size * 0.68, ry = turn, c = SNOW, m = "Snow", lod = lod })
	end
end

-- Telephone poles along the Farm Loop's inner side (away from most farms), one every POLE_EVERY
-- studs: { x, y (the ground), z, yaw (the road's way: a part turned yaw runs its X along it), next
-- (a wire runs on to the next pole) }. None where another road, a farm's drive or downtown is.
local POLE_EVERY, POLE_OFF = 80, 21
-- How far a wire sags mid-span.
local WIRE_SAG = 2.4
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
				-- (None on the Storm Center's lot, where one stood in front of its board.)
				if ok and Land.stormLot then
					ok = Land.stormLot(px, pz) > 4
				end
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
		shrub(out, Land, x, y, z, size, math.floor(x * 7 + z * 13), winter, "near")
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
	-- The boulders put down in this cell so far ({ x, z, reach }): shrubs keep out of them.
	local rocks: { { number } } = {}
	local function clearOfRocks(x: number, z: number, r: number): boolean
		for _, b in rocks do
			if (x - b[1]) ^ 2 + (z - b[2]) ^ 2 < (b[3] + r) ^ 2 then
				return false
			end
		end
		return true
	end
	local function boulder(x: number, z: number, size: number, salt: number)
		local y = wild(x, z, size, 0.9)
		if not y then
			return
		end
		table.insert(rocks, { x, z, size * 1.2 })
		-- Bedded on the lowest ground under it, so no edge stands clear of a slope.
		for _, o in { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } do
			y = math.min(y, Land.sample(x + o[1] * size * 0.7, z + o[2] * size * 0.7).h)
		end
		-- A craggy boulder: two near-cubes tipped well over (35 to 50 degrees two ways) and half
		-- sunk, so edges and corners break the top and no flat box face shows; a third, smaller one
		-- at their foot. (Upright slabs read as dropped paving.)
		local grey = if hash(salt, 1) < 0.5 then "#8a8580" else "#9b958c"
		local other = if grey == "#8a8580" then "#9b958c" else "#8a8580"
		local turn = hash(salt, 2) * math.pi
		local rz1 = 0.6 + 0.25 * hash(salt, 3)
		local rx1 = 0.45 + 0.3 * hash(salt, 7)
		table.insert(out, { n = "Rock", s = "Block", u = x, y = y + size * 0.12, v = z, w = size, h = size * 0.85, d = size * 0.9, ry = turn, rz = rz1, rx = rx1, c = grey, m = "Slate", lod = "both", solid = true })
		local sa = turn + 2.1
		local ou, ov = math.cos(sa) * size * 0.45, -math.sin(sa) * size * 0.45
		table.insert(out, { n = "Rock", s = "Block", u = x + ou, y = y + size * 0.02, v = z + ov, w = size * 0.75, h = size * 0.7, d = size * 0.7, ry = turn + 0.9, rz = -0.55, rx = 0.7, c = other, m = "Slate", lod = "both", solid = true })
		local fa = turn - 1.7
		table.insert(out, { n = "Rock", s = "Block", u = x + math.cos(fa) * size * 0.72, y = y - size * 0.05, v = z - math.sin(fa) * size * 0.72, w = size * 0.42, h = size * 0.4, d = size * 0.42, ry = fa, rz = 0.7, rx = 0.5, c = grey, m = "Slate", lod = "both", solid = true })
		if winter then
			-- Snow lying over its top (a bare grey rock on the white land looked out of place): a
			-- low mound the rock's upper corners poke through.
			table.insert(out, { n = "Snowcap", s = "Egg", u = x, y = y + size * 0.5, v = z, w = size * 0.95, h = size * 0.32, d = size * 0.9, ry = turn, c = SNOW, m = "Snow", lod = "both" })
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
			local size = 4 + 4 * hash(seed, 840 + k)
			if y and y < snow and clearOfRocks(x, z, size * 0.7) then
				shrub(out, Land, x, y, z, size, seed + k, winter, "near")
			end
		end
		-- An old split-rail fence wandering across the slopes now and then (snow along its rails in
		-- winter), a post leaning or a rail down here and there; it stops short of roads and steep
		-- ground.
		if hash(seed, 1500) < 0.55 then
			local fx, fz = x0 + 60 + hash(seed, 1501) * (C - 120), z0 + 60 + hash(seed, 1502) * (C - 120)
			local dir = hash(seed, 1503) * math.pi * 2
			local posts: { { number } } = {}
			for k = 0, 9 do
				local a = dir + (hash(seed, 1510 + k) - 0.5) * 0.25
				if k > 0 then
					fx += math.cos(a) * 9
					fz -= math.sin(a) * 9
				end
				local gy = wild(fx, fz, 2, 0.45)
				if not gy or not clearOfRocks(fx, fz, 1.5) then
					break
				end
				table.insert(posts, { fx, gy, fz })
			end
			for k, p in posts do
				local lean = if hash(seed, 1530 + k) < 0.15 then 0.25 else 0
				table.insert(out, { n = "FencePost", s = "Block", u = p[1], y = p[2] + 1.6, v = p[3], w = 0.55, h = 4, d = 0.55, ry = dir, rz = lean, c = WOOD, m = "Wood", lod = "near", solid = true })
				if winter then
					-- (On the post's top, 2.0 up its own axis from its middle.)
					local off = -math.sin(lean) * 2.0
					table.insert(out, { n = "PostSnow", s = "Block", u = p[1] + off * math.cos(dir), y = p[2] + 1.6 + math.cos(lean) * 2.0 + 0.08, v = p[3] - off * math.sin(dir), w = 0.62, h = 0.18, d = 0.62, ry = dir, rz = lean, c = SNOW, m = "Snow", lod = "near" })
				end
				local q = posts[k + 1]
				if q and lean == 0 then
					local dx, dz, dy = q[1] - p[1], q[3] - p[3], q[2] - p[2]
					local flat = math.sqrt(dx * dx + dz * dz)
					local len = math.sqrt(flat * flat + dy * dy)
					for r, hgt in { 1.4, 2.9 } do
						-- (Now and then the lower rail is down, lying in the snow by the posts.)
						local down = r == 1 and hash(seed, 1550 + k) < 0.12
						local ry, rz = math.atan2(-dz, dx), math.atan2(dy, flat)
						local u, v, y = (p[1] + q[1]) / 2, (p[3] + q[3]) / 2, (p[2] + q[2]) / 2 + hgt
						if down then
							u -= math.sin(ry) * 0.9
							v -= math.cos(ry) * 0.9
							y = (p[2] + q[2]) / 2 + 0.15
						end
						table.insert(out, { n = "FenceRail", s = "Block", u = u, y = y, v = v, w = len - 0.2, h = 0.32, d = 0.26, ry = ry, rz = rz, c = WOOD, m = "Wood", lod = "near" })
						if winter and r == 2 then
							table.insert(out, { n = "RailSnow", s = "Block", u = u, y = y + 0.24, v = v, w = len - 0.4, h = 0.16, d = 0.34, ry = ry, rz = rz, c = SNOW, m = "Snow", lod = "near" })
						end
					end
				end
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
		local acrossX, acrossZ = math.cos(p.yaw + HALF_PI), -math.sin(p.yaw + HALF_PI)
		-- Glass insulators on the crossarm, the wires tied on their tips; a brace under the arm.
		for _, side in { -3, 3 } do
			table.insert(out, { n = "Insulator", s = "Cylinder", u = p.x + acrossX * side, y = top - 0.65, v = p.z + acrossZ * side, w = 0.6, h = 0.38, d = 0.38, rz = HALF_PI, c = "#6fae8f", m = "Glass", lod = "near" })
		end
		table.insert(out, { n = "ArmBrace", s = "Block", u = p.x + acrossX * 1.1, y = top - 2.2, v = p.z + acrossZ * 1.1, w = 0.25, h = 2.4, d = 0.25, ry = p.yaw + HALF_PI, rz = -0.75, c = "#5a4a3d", m = "Metal", lod = "near" })
		local q = poles[i % #poles + 1]
		if p.next and q then
			local qtop = q.y + 22
			for _, side in { -3, 3 } do
				local ax, az = p.x + acrossX * side, p.z + acrossZ * side
				local bx, bz = q.x + acrossX * side, q.z + acrossZ * side
				-- Sagging between the poles (a straight wire read as a line ruled across the view): one
				-- smooth Beam from an invisible anchor (shared/Wires; straight part bits looked like a
				-- jagged chain from afar).
				table.insert(out, {
					n = "Wire",
					s = "Block",
					u = ax,
					y = top - 0.35,
					v = az,
					w = 0.2,
					h = 0.2,
					d = 0.2,
					t = 1,
					c = "#24282b",
					lod = "near",
					wire = { u = bx, y = qtop - 0.35, v = bz, sag = WIRE_SAG },
				})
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

-- ---------------------------------------------------------------------------------------------
-- The giant figures by the farms' gates (FarmProps.look): each farm's landmark, seen from down the
-- road and named in the quests. Built round the origin facing -v, standing on y = 0. The animals
-- and the tractor are the yard's own models made big; the rooster, the apple and the water tower
-- are their own.

-- A model made k times bigger: its body seen from mid range, the rest from near, only bits still
-- small (under 1.6 studs) from close up.
local GIANT_NEAR = { Leg = true, Ear = true, Horn = true, Tail = true, Hoof = true, Muzzle = true, Udder = true, Tuft = true, Patch = true, Frame = true, Topknot = true, Forelock = true, Rim = true, Hub = true, Axle = true, Snout = true }
local function giant(list: { Piece }, k: number, body: { [string]: boolean }): { Piece }
	local o: { Piece } = {}
	for _, p in list do
		local q: any = table.clone(p)
		q.u, q.y, q.v = p.u * k, p.y * k, p.v * k
		q.w, q.h, q.d = p.w * k, p.h * k, p.d * k
		if p.su then
			q.su = p.su * k
		end
		if p.sy then
			q.sy = p.sy * k
		end
		-- (Only the giant's small bits wait for close up: its legs and horns are big now.)
		q.lod = if body[p.n] then "both" elseif math.max(q.w, q.h, q.d) < 1.6 or (FINE[p.n] and not GIANT_NEAR[p.n]) then "fine" else "near"
		q.solid = nil
		q.n = "Giant" .. p.n
		table.insert(o, q)
	end
	return o
end

-- The painted plinth a figure stands on: w by d, h high, with a trim band round its top.
local function plinth(out: { Piece }, w: number, d: number, h: number, paint: Paint)
	table.insert(out, { n = "Plinth", s = "Block", u = 0, y = h / 2, v = 0, w = w, h = h, d = d, c = paint.c, m = "WoodPlanks", lod = "both", solid = true, shadow = true })
	add(out, "PlinthCap", "Block", 0, h + 0.2, 0, w + 0.6, 0.4, d + 0.6, paint.trim)
	add(out, "PlinthFoot", "Block", 0, 0.3, 0, w + 0.8, 0.6, d + 0.8, "#8f8a84", { m = "Cobblestone" })
end

-- A rooster: a round body and breast, golden hackles, a fan of dark tail feathers, wings, a big red
-- comb and wattle, a yellow beak, scaly legs and toes. About 15 studs tall.
local function roosterModel(): { Piece }
	local o: { Piece } = {}
	local BODY, NECK, TAIL, TAIL2, RED, BEAK = "#a8432a", "#e0a63a", "#1f3b2c", "#2c2a26", "#d32f2f", "#f2b632"
	-- Legs and toes (three forward, one back).
	for _, side in { -1, 1 } do
		add(o, "Shank", "Block", side * 1.3, 1.9, 0.4, 0.7, 3.8, 0.7, BEAK)
		add(o, "Thigh", "Ball", side * 1.3, 4.3, 0.4, 2.2, 2.2, 2.2, BODY)
		for _, t in { -0.5, 0, 0.5 } do
			add(o, "Toe", "Block", side * 1.3 + t * 1.6, 0.25, -0.7, 0.45, 0.5, 2.4, BEAK, { ry = t })
		end
		add(o, "Toe", "Block", side * 1.3, 0.25, 1.3, 0.45, 0.5, 1.4, BEAK)
	end
	-- Body, breast and the back sloping up to the tail.
	add(o, "Body", "Ball", 0, 7, 0.6, 7, 7, 7, BODY, { solid = true })
	add(o, "Breast", "Ball", 0, 7.6, -1.6, 5.4, 5.4, 5.4, BODY)
	-- Wings folded along each side, their flight feathers darker at the tips.
	for _, side in { -1, 1 } do
		add(o, "Wing", "Block", side * 2.95, 7.2, 1, 0.9, 3.6, 5.6, "#8d3622", { rx = -0.25 })
		add(o, "WingTip", "Block", side * 3.05, 6.3, 3.6, 0.7, 1.6, 1.8, TAIL, { rx = -0.25 })
	end
	-- The tail: sickle feathers fanned up and back, each a stalk and a hook curling over.
	for k = -2, 2 do
		local c = if k % 2 == 0 then TAIL else TAIL2
		local lean = k * 0.28
		local up = 6 - math.abs(k) * 0.7
		-- (The stalk leans back from the rump; the hook at its top curls further back and down.)
		local bu, by, bv = k * 0.6, 9.2, 3.4
		local ty, tv = by + up * math.cos(0.5) / 2, bv + up * math.sin(0.5) / 2
		add(o, "TailFeather", "Block", bu + math.sin(lean) * up / 2, ty, tv, 0.5, up, 1.3, c, { rx = 0.5, rz = -lean })
		local hy, hv = by + up * math.cos(0.5), bv + up * math.sin(0.5)
		add(o, "TailHook", "Block", bu + math.sin(lean) * up, hy - 0.4, hv + 1.1, 0.5, 2.6, 1.1, c, { rx = 1.7, rz = -lean })
	end
	-- Neck hackles, the head.
	add(o, "Neck", "Ball", 0, 10.6, -2.1, 3.6, 3.6, 3.6, NECK)
	add(o, "Head", "Ball", 0, 12.6, -2.6, 3, 3, 3, BODY)
	-- The comb: three red lobes along the crown.
	for k, at in { { -3.4, 14.4, 1.2 }, { -2.6, 14.8, 1.5 }, { -1.8, 14.4, 1.2 } } do
		add(o, "Comb", "Block", 0, at[2], at[1], 0.6, at[3] * 1.2, at[3], RED, { rx = (k - 2) * 0.35 })
	end
	add(o, "Beak", "Wedge", 0, 12.4, -4.6, 0.9, 0.8, 1.6, BEAK)
	add(o, "Wattle", "Block", 0, 11.2, -3.9, 0.6, 1.4, 0.7, RED)
	for _, side in { -1, 1 } do
		add(o, "Eye", "Block", side * 1.35, 13.0, -3.2, 0.12, 0.55, 0.55, "#1a1a1a")
		add(o, "EyeRing", "Block", side * 1.32, 13.0, -3.2, 0.1, 0.9, 0.9, "#f5f2ea")
	end
	return o
end

-- A giant apple in a wooden crate: the fruit with its stalk and two leaves, the crate's slats, a
-- few ordinary apples spilled round its foot.
local function appleModel(): { Piece }
	local o: { Piece } = {}
	local W, H = 9, 3.6
	-- The crate: corner posts, three slats a side, a plank floor.
	for _, cu in { -W / 2, W / 2 } do
		for _, cv in { -W / 2, W / 2 } do
			add(o, "CratePost", "Block", cu, H / 2, cv, 0.7, H, 0.7, "#8a6446", { m = "Wood" })
		end
	end
	for k = 0, 2 do
		local y = 0.6 + k * 1.2
		for _, side in { -1, 1 } do
			add(o, "Slat", "Block", 0, y, side * W / 2, W, 0.8, 0.3, "#b08a5e", { m = "WoodPlanks" })
			add(o, "Slat", "Block", side * W / 2, y, 0, 0.3, 0.8, W, "#b08a5e", { m = "WoodPlanks" })
		end
	end
	add(o, "CrateFloor", "Block", 0, 0.3, 0, W, 0.6, W, "#9c7550", { m = "WoodPlanks" })
	-- The apple, sat down in the crate.
	add(o, "Apple", "Ball", 0, 7.6, 0, 11, 11, 11, "#c62828", { solid = true })
	add(o, "Blush", "Ball", -1.6, 8.6, -2.2, 6.6, 6.6, 6.6, "#d84335")
	add(o, "Dimple", "Cylinder", 0, 13.05, 0, 0.3, 3, 3, "#8e1c1c", { rz = HALF_PI })
	add(o, "Stalk", "Block", 0.2, 14.3, 0, 0.6, 2.6, 0.6, "#5d4037", { rz = -0.2, m = "Wood" })
	add(o, "Leaf", "Block", 1.6, 14.4, 0, 2.6, 0.25, 1.4, "#4f9a3a", { rz = 0.35, ry = 0.4 })
	add(o, "Leaf", "Block", -1.1, 14.6, 0.5, 2, 0.25, 1.1, "#5fae46", { rz = -0.45, ry = -0.6 })
	-- A few windfalls round the crate.
	for k, at in { { -6, -3.4 }, { 5.8, -4.6 }, { 6.4, 3 } } do
		add(o, "Windfall", "Ball", at[1], 0.6, at[2], 1.2, 1.2, 1.2, if k == 2 then "#e0b030" else "#c62828")
	end
	return o
end

-- A water tower on four legs: braced legs, a balcony and rail round the tank's foot, the tank in
-- the farm's paint with its name on the front, a stepped cone roof and finial, a ladder up.
local function towerModel(paint: Paint, name: string): { Piece }
	local o: { Piece } = {}
	local L, T, R = 24, 12, 7 -- legs' height, the tank's height, its radius
	local STEELC = "#6e7478"
	for _, cu in { -5, 5 } do
		for _, cv in { -5, 5 } do
			table.insert(o, { n = "TowerLeg", s = "Block", u = cu, y = L / 2, v = cv, w = 0.9, h = L, d = 0.9, c = STEELC, m = "Metal", lod = "both", solid = true })
			add(o, "LegFoot", "Block", cu, 0.5, cv, 2, 1, 2, "#9e9a92", { m = "Concrete" })
		end
	end
	-- Cross braces on each side, two tiers.
	local span = math.sqrt(10 ^ 2 + 10 ^ 2)
	local a = math.atan2(10, 10)
	for _, y in { 6, 16 } do
		for _, side in { -1, 1 } do
			for _, sgn in { -1, 1 } do
				add(o, "Brace", "Block", 0, y, side * 5, span, 0.35, 0.35, STEELC, { rz = sgn * a, m = "Metal" })
				add(o, "Brace", "Block", side * 5, y, 0, 0.35, 0.35, span, STEELC, { rx = sgn * a, m = "Metal" })
			end
		end
		for _, side in { -1, 1 } do
			add(o, "Tie", "Block", 0, y + 5, side * 5, 10, 0.4, 0.4, STEELC, { m = "Metal" })
			add(o, "Tie", "Block", side * 5, y + 5, 0, 0.4, 0.4, 10, STEELC, { m = "Metal" })
		end
	end
	-- The balcony round the tank's foot, its rail and posts.
	local B = R + 1.6
	add(o, "Deck", "Block", 0, L + 0.2, 0, B * 2, 0.4, B * 2, "#585e62", { m = "DiamondPlate" })
	for _, side in { -1, 1 } do
		add(o, "TowerRail", "Block", 0, L + 3, side * B, B * 2, 0.3, 0.3, STEELC, { m = "Metal" })
		add(o, "TowerRail", "Block", side * B, L + 3, 0, 0.3, 0.3, B * 2, STEELC, { m = "Metal" })
		for _, k in { -1, 0, 1 } do
			add(o, "RailPost", "Block", k * B, L + 1.7, side * B, 0.3, 2.6, 0.3, STEELC, { m = "Metal" })
			add(o, "RailPost", "Block", side * B, L + 1.7, k * B, 0.3, 2.6, 0.3, STEELC, { m = "Metal" })
		end
	end
	-- The tank: banded, in the farm's paint, its name across the front.
	table.insert(o, { n = "Tank", s = "Cylinder", u = 0, y = L + 0.4 + T / 2, v = 0, w = T, h = R * 2, d = R * 2, rz = HALF_PI, c = paint.c, m = "Metal", lod = "both", solid = true, shadow = true })
	for _, y in { L + 1, L + 0.4 + T - 0.6 } do
		add(o, "TankBand", "Cylinder", 0, y, 0, 0.6, R * 2 + 0.3, R * 2 + 0.3, paint.trim, { rz = HALF_PI, m = "Metal" })
	end
	table.insert(o, { n = "TankName", s = "Block", u = 0, y = L + 0.4 + T / 2, v = -R + 0.05, w = 9.2, h = 3.6, d = 0.3, c = paint.c, m = "Metal", lod = "near", text = name, tc = if paint.word == "white" or paint.word == "yellow" then "#3b2a20" else "#ffffff", ts = "none" })
	-- The roof: a stepped cone to a ball on a spike.
	local top = L + 0.4 + T
	for k, r in { R + 0.4, R * 0.72, R * 0.45, R * 0.2 } do
		table.insert(o, { n = "TankRoof", s = "Cylinder", u = 0, y = top + (k - 0.5) * 1.1, v = 0, w = 1.1, h = r * 2, d = r * 2, rz = HALF_PI, c = "#585e62", m = "Metal", lod = if k == 1 then "both" else "near" })
	end
	add(o, "Spike", "Block", 0, top + 5.2, 0, 0.25, 1.6, 0.25, STEELC, { m = "Metal" })
	add(o, "Finial", "Ball", 0, top + 6.1, 0, 0.8, 0.8, 0.8, paint.trim, { m = "Metal" })
	-- A ladder up the back leg's face to the balcony.
	for _, side in { -0.6, 0.6 } do
		add(o, "Ladder", "Block", 5 + side, L / 2, 5.6, 0.2, L, 0.2, STEELC, { m = "Metal" })
	end
	for y = 1.5, L - 0.5, 2 do
		add(o, "Rung", "Block", 5, y, 5.6, 1.2, 0.15, 0.15, STEELC, { m = "Metal" })
	end
	return o
end

-- Each giant's few pieces also drawn from mid range, so its figure shows from down the road:
-- its body and what holds it up (never a body hanging over nothing at mid range).
local MID_COW = { Cow = true, Leg = true }
local MID_HORSE = { Body = true, Leg = true }
local MID_SHEEP = { Sheep = true, Leg = true }
local MID_TRACTOR = { Bonnet = true, Tyre = true }
local MID_ROOSTER = { Body = true, Shank = true }
local MID_APPLE = { Apple = true, CratePost = true }

-- Farm seed's giant figure on its plinth, at the front corner of the yard on its house's side
-- (u = FIGURE_U times the farm's flip, v = FIGURE_V), clear of the yard's pens, bales and tractor.
FarmProps.FIGURE_U, FarmProps.FIGURE_V = 56, -46
local function figure(out: { Piece }, kind: string, seed: number, winter: boolean)
	local look = lookOf(kind, seed)
	local paint, id = look.paint, look.figure.id
	local model: { Piece }
	local yaw = HALF_PI -- side on to the road (its -v front looking along it)
	if id == "cow" then
		model = giant(cowModel("#fafafa", "#1f1f1f"), 3.3, MID_COW)
	elseif id == "horse" then
		model = giant(horseModel("#8a5a3c", "#2b1d17", false), 2.5, MID_HORSE)
	elseif id == "sheep" then
		model = giant(sheepModel(winter), 3.8, MID_SHEEP)
	elseif id == "tractor" then
		model = giant(tractorModel(seed), 1.7, MID_TRACTOR)
	elseif id == "rooster" then
		model = giant(roosterModel(), 1.6, MID_ROOSTER)
	elseif id == "apple" then
		model = giant(appleModel(), 1.4, MID_APPLE)
		yaw = 0
	else
		model = towerModel(paint, look.name)
		yaw = 0
	end
	local m: { Piece } = {}
	if id == "tower" then
		m = model
	else
		-- A plinth round the model's footprint, the model stood on it in the middle.
		local u0, u1, v0, v1 = math.huge, -math.huge, math.huge, -math.huge
		for _, p in model do
			if p.y - p.h / 2 < 1.5 then
				u0, u1 = math.min(u0, p.u - p.w / 2), math.max(u1, p.u + p.w / 2)
				v0, v1 = math.min(v0, p.v - p.d / 2), math.max(v1, p.v + p.d / 2)
			end
		end
		local H = if id == "tractor" then 3 else 2
		plinth(m, u1 - u0 + 3, v1 - v0 + 3, H, paint)
		put(m, model, -(u0 + u1) / 2, H + 0.4, -(v0 + v1) / 2, 0)
	end
	local placed: { Piece } = {}
	put(placed, m, FarmProps.FIGURE_U * FarmProps.flip(seed), 0, FarmProps.FIGURE_V, yaw)
	for _, p in placed do
		(p :: any).figure = true
		table.insert(out, p)
	end
end

-- The pieces of one farm. farm: a Landscape.FARMS entry (kind, seed); season: Catalog.SEASON.
-- Which side of a farm's yard its house stands (1: +u), the barn and pens the other way.
function FarmProps.flip(seed: number): number
	return if hash(seed, 50) < 0.5 then 1 else -1
end

function FarmProps.pieces(kind: string, seed: number, season: string?): { Piece }
	local out: { Piece } = {}
	local winter = season == "winter"
	local flip = FarmProps.flip(seed) -- which side the house stands
	house(out, 44 * flip, 18, seed, winter)
	mailbox(out, 13, -64)
	local look = lookOf(kind, seed)
	gate(out, look.name, winter)
	figure(out, kind, seed, winter)
	garden(out, 40 * flip, 46, seed, season)
	coop(out, 64 * flip, 44, seed, winter)
	woodpile(out, 60.7 * flip, 18, flip, winter)
	tree(out, 66 * flip, -10, 16, winter, false, seed)
	tree(out, 22 * flip, 50, 14, winter, false, seed + 1)
	if kind == "windmill" then
		windmill(out, -36 * flip, 10, seed, look.paint)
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
		barn(out, -38 * flip, 42, seed, winter, look.paint, look.name)
		vane(out, -38 * flip, 39.8, 42, seed)
		tractor(out, 4 * flip, -36, seed, HALF_PI * flip)
	else
		barn(out, -22 * flip, 10, seed, winter, look.paint, look.name)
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
			add(m, "TableLeg", "Block", e, 1.3, side * 1.2, 0.3, 2.6, 0.3, DARK, { m = "Wood", rx = side * 0.45 })
		end
	end
	if winter then
		add(m, "TableSnow", "Block", 0, 2.85, 0, 6.6, 0.2, 2.2, SNOW, { m = "Snow" })
	end
	put(out, m, u, 0, v, ry)
end

-- A name on two lines, split at the space nearest its middle, so every camp's board letters its
-- name the same size and big for the board (one long line ran small, wrapping left it crowded).
local function twoLines(name: string): string
	local mid, best = #name / 2, nil
	for i = 1, #name do
		if string.sub(name, i, i) == " " and (best == nil or math.abs(i - mid) < math.abs(best - mid)) then
			best = i
		end
	end
	if best == nil then
		return name
	end
	return string.sub(name, 1, best - 1) .. "\n" .. string.sub(name, best + 1)
end

-- A camp's name board: two posts, a carved board with its name (facing -v), a little roof.
local function campSign(out: { Piece }, u: number, v: number, name: string, winter: boolean)
	for _, side in { -1, 1 } do
		add(out, "SignPost", "Block", u + side * 7, 4, v, 0.9, 8, 0.9, LOG_DARK, { m = "Wood", solid = true })
	end
	table.insert(out, { n = "CampSign", s = "Block", u = u, y = 5.4, v = v - 0.1, w = 13, h = 3.4, d = 0.5, c = "#5d4037", m = "WoodPlanks", lod = "near", text = twoLines(name), both = true, pad = 0.06 })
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
	add(out, "PorchBench", "Block", -7, 1.8, cv - D / 2 - 1.2, 6, 0.4, 1.4, WOOD, { m = "WoodPlanks" })
	add(out, "PorchBenchBack", "Block", -7, 2.9, cv - D / 2 - 0.5, 6, 1.6, 0.3, WOOD, { m = "WoodPlanks" })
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
	stores(out, W / 2 + 3, cv - 10, seed)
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
	put(out, jeep, -20, FarmProps.SINK, cv - 15, 0.5)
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
	-- Legs from FOOT out at the ground to HEAD out at the top.
	local spread = (FOOT - HEAD) / TOP
	for _, su in { -1, 1 } do
		for _, sv in { -1, 1 } do
			local a = math.atan(spread * math.sqrt(2))
			local mu, mv = su * (FOOT + HEAD) / 2, sv * (FOOT + HEAD) / 2
			local leg = math.sqrt(TOP * TOP + 2 * (FOOT - HEAD) ^ 2)
			-- (Leaning in toward the middle: tilted about the diagonal.)
			add(out, "Leg", "Block", mu, TOP / 2, cv + mv, 1.1, leg, 1.1, LOG, { m = "Wood", solid = true, ry = math.atan2(-su, -sv), rx = a })
			add(out, "LegFoot", "Block", su * FOOT, 0.6, cv + sv * FOOT, 2.4, 1.2, 2.4, STONE, { m = "Concrete", solid = true })
		end
	end
	-- Cross braces round each side at three heights.
	for k, y in { 8, 18, 27 } do
		local half = FOOT - (FOOT - HEAD) * y / TOP
		for _, side in { -1, 1 } do
			add(out, "Brace", "Block", 0, y, cv + side * half, half * 2, 0.5, 0.5, LOG_DARK, { m = "Wood" })
			add(out, "Brace", "Block", side * half, y, cv, 0.5, 0.5, half * 2, LOG_DARK, { m = "Wood" })
			add(out, "Beam", "Block", 0, y + 4.5, cv + side * half, half * 2.2, 0.4, 0.4, LOG_DARK, { m = "Wood", rz = side * 0.55 * (if k % 2 == 0 then 1 else -1) })
		end
	end
	-- Stairs: flights up the front between landings.
	local flights = 4
	for f = 0, flights - 1 do
		local y0, y1 = f * TOP / flights, (f + 1) * TOP / flights
		local dir = if f % 2 == 0 then 1 else -1
		-- (Each flight climbs 8.5 along u, turning back at a landing at its top.)
		add(out, "Stairs", "Wedge", 0, (y0 + y1) / 2, cv - FOOT - 1.6, 2.4, y1 - y0, 8.5, "#9c7b5b", { m = "WoodPlanks", ry = dir * HALF_PI, solid = true })
		local last = f == flights - 1
		add(out, "Landing", "Block", dir * 5.75, y1 - 0.2, cv - FOOT - (if last then 1.1 else 1.6), 3, 0.4, if last then 4 else 3, "#9c7b5b", { m = "WoodPlanks", solid = true })
		add(out, "StairRail", "Block", 0, (y0 + y1) / 2 + 2.6, cv - FOOT - 2.9, 12, 0.3, 0.3, LOG_DARK, { m = "Wood", rz = dir * math.atan((y1 - y0) / 8.5) })
	end
	-- The cab: a deck, a catwalk with a rail, glass all round, a pyramid roof.
	add(out, "Deck", "Block", 0, TOP, cv, 16, 0.8, 16, "#9c7b5b", { m = "WoodPlanks", solid = true })
	for _, side in { -1, 1 } do
		add(out, "Rail", "Block", 0, TOP + 3, cv + side * 7.8, 16, 0.4, 0.4, LOG_DARK, { m = "Wood" })
		add(out, "Rail", "Block", side * 7.8, TOP + 3, cv, 0.4, 0.4, 16, LOG_DARK, { m = "Wood" })
		for k = -3, 3 do
			add(out, "Baluster", "Block", k * 2.4, TOP + 1.6, cv + side * 7.8, 0.25, 2.8, 0.25, LOG_DARK)
			add(out, "Baluster", "Block", side * 7.8, TOP + 1.6, cv + k * 2.4, 0.25, 2.8, 0.25, LOG_DARK)
		end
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
	for k = 0, 3 do
		local a = k * HALF_PI
		add(out, "CabRoof", "Wedge", math.sin(a) * 3.5, TOP + 8.5, cv + math.cos(a) * -3.5 * -1, 13, 3, 7, roof, { m = "WoodPlanks", ry = a + math.pi, shadow = true })
	end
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
	stores(out, 14, cv + 4, seed)
	campfire(out, -18, cv - 4, winter)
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

-- The old quarry: benches cut back up into the cliff's own rock (the terrain: Landscape.quarryCut),
-- a mine's mouth (a timber frame, boarded up) in the bottom bench's face, rails out of it with a
-- tipped ore cart, a tool shed, piles of cut stone, a crane's mast and boom, a ladder up to the
-- first bench, blocks left on the benches.
-- (Kegan, 2026-12-18: "I dont see a quarry", then "Quarry is broken" at a first try built of
-- parts: the cut is now the cliff itself, so it wears its rock on every face.)
-- The cut's numbers (shared/Landscape): FRONT, STEP, RISE, HALF, MOUTH.
FarmProps.QUARRY = { front = 57, step = 12, rise = 24, half = 48, mouth = 6.4, slot = 11 }
local function quarry(out: { Piece }, seed: number, winter: boolean)
	local back = 60 -- Landscape.CAMP_BACK: the cliff's foot
	local mv = back - 2 -- where the rails, fire and stores are laid out from
	local Q = FarmProps.QUARRY
	local mf = Q.front -- the mine's frame: on the bottom bench's face
	-- Rock over the mine's slot (the terrain can't roof it): the bottom bench's face closed over
	-- the lintel, in the cliff's own slate.
	table.insert(out, { n = "MouthRock", s = "Block", u = 0, y = (14.4 + Q.rise) / 2, v = mf + Q.slot / 2, w = Q.mouth * 2 + 2, h = Q.rise - 14.4, d = Q.slot, c = "#6e6b68", m = "Slate", lod = "both", solid = true })
	-- Blocks of cut granite left lying on the benches, and a wooden crane's skid on the first.
	for k = 0, 3 do
		local top = Q.rise * (k + 1)
		local half = Q.half - 3 * k
		for j = 0, 2 do
			local bu = (hash(seed, 1300 + k * 7 + j) - 0.5) * (half * 1.4)
			-- (Clear of both faces wherever their blocks stand: Landscape.quarryJag.)
			local bv = Q.front + k * Q.step + 4 + hash(seed, 1310 + k * 7 + j) * 1.5
			local size = 2.2 + hash(seed, 1320 + k * 7 + j) * 1.6
			add(out, "BenchStone", "Block", bu, top + size * 0.35, bv, size * 1.3, size * 0.8, size, if j % 2 == 0 then "#9e9890" else "#8a8580", { m = "Slate", ry = hash(seed, 1340 + k * 7 + j) * 0.6, solid = true })
		end
	end
	-- A ladder up the bottom bench's face to its top, left of the mouth.
	local lu = -20
	for _, side in { -1, 1 } do
		add(out, "LadderRail", "Block", lu + side * 1.1, Q.rise / 2 + 1, mf - 0.6, 0.3, Q.rise + 2, 0.3, "#6d4c41", { m = "Wood" })
	end
	for y = 1, Q.rise, 1.6 do
		add(out, "Rung", "Block", lu, y, mf - 0.6, 2.2, 0.2, 0.2, "#6d4c41", { m = "Wood" })
	end
	-- The mouth: a tunnel into the bench, timber sets holding its roof, dark at its end; posts and
	-- lintel at the face, boards nailed across.
	local mend = mf + Q.slot -- the tunnel's end
	add(out, "MineDark", "Block", 0, 7.2, mend - 0.5, Q.mouth * 2, 14.4, 1, "#050505")
	table.insert(out, { n = "MineDark", s = "Block", u = 0, y = 7.2, v = mend - 0.5, w = Q.mouth * 2, h = 14.4, d = 1, c = "#0b0b0b", lod = "mid" })
	-- Shadow deepening toward the end: dark panels down the walls and roof.
	for _, side in { -1, 1 } do
		add(out, "MineShade", "Block", side * (Q.mouth - 0.3), 7.2, mf + Q.slot * 0.6, 0.4, 14.4, Q.slot * 0.8, "#141414", { t = 0.25 })
	end
	add(out, "MineShade", "Block", 0, 14.1, mf + Q.slot * 0.6, Q.mouth * 2, 0.4, Q.slot * 0.8, "#141414", { t = 0.25 })
	for _, sv in { mf + 3.5, mf + 7.5 } do
		for _, side in { -1, 1 } do
			add(out, "MineSet", "Block", side * (Q.mouth - 1.2), 6.5, sv, 1.2, 13, 1.2, "#5d4037", { m = "Wood" })
		end
		add(out, "MineCap", "Block", 0, 13.5, sv, Q.mouth * 2 - 0.8, 1.2, 1.2, "#5d4037", { m = "Wood" })
	end
	for _, side in { -1, 1 } do
		add(out, "MinePost", "Block", side * 5.6, 6.5, mf, 1.6, 13, 1.6, LOG, { m = "Wood", solid = true })
	end
	add(out, "Lintel", "Block", 0, 13.6, mf, 14, 1.8, 1.8, LOG, { m = "Wood", solid = true })
	for k, y in { 3, 6.5, 10 } do
		add(out, "Board", "Block", 0, y, mf - 1.1, 11, 1, 0.3, if k % 2 == 0 then "#a1764a" else "#8d6748", { m = "WoodPlanks", rz = (hash(seed, 970 + k) - 0.5) * 0.3, solid = true })
	end
	table.insert(out, { n = "MineSign", s = "Block", u = 0, y = 17, v = mf - 0.6, w = 9, h = 2, d = 0.4, c = "#6d4c41", m = "WoodPlanks", lod = "near", text = "KEEP OUT" })
	-- Rails out of the mouth (stopping short of the fire's log seats), the cart tipped off their end.
	for k = 0, 10 do
		local rv = mend - 1.5 - k * 4
		add(out, "Sleeper", "Block", 0, 0.2, rv, 5, 0.4, 1, "#5d4037", { m = "Wood" })
	end
	for _, side in { -1, 1 } do
		add(out, "Rail", "Block", side * 1.6, 0.55, (mend - 1 + mv - 31) / 2, 0.3, 0.35, mend - 1 - (mv - 31), "#78909c", { m = "Metal" })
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

-- The pieces of one camp: kind ("ranger" | "lookout" | "stargazer" | "quarry"), its name (on the
-- board by the way in, at v = -38), seed; season: Catalog.SEASON.
function FarmProps.camp(kind: string, name: string, seed: number, season: string?): { Piece }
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

-- A tractor on its own, facing -v, wheels on y = 0 (the race venues drive one across a far field).
FarmProps.tractorPieces = tractorModel

return FarmProps
