--!strict
-- The yards of the homes round Velora (shared/MetroEdge.lots). Each home's model is its house on a
-- small plot of its own; past that there used to be bare ground, so the houses stood in an open
-- field, their paths and driveways stopping short of the street. Here:
--
--   the front   the home's own driveway and front path carried on to the sidewalk,
--               a low hedge, picket fence or brick wall along it for the homes
--               that don't have one, beds and shrubs, snow shovelled aside in winter
--   the sides   a fence or hedge between neighbours, and a gate beside the house to the back
--   the back    what people keep there: a shed, swings, a trampoline, a grill and table, a wood
--               pile, a kennel, raised beds, a pool, a washing line, a snowman in winter
--   the end     a board fence along the backs of the outer row, just inside the suburbs' hidden
--               wall (MetroEdge.WALL), so they end at a fence and not at nothing
--
-- SuburbYards.spots(Edge, season): client/Farmland spots, one to a home and one to each stretch of
-- the end fence: { x, y, z, yaw, city, make() -> pieces }. Pieces in shared/FarmProps' shape, u to
-- the home's right as it looks at the street (its model's +x), v out to the street (+z).
-- Edge is shared/MetroEdge itself. Plain arithmetic, for the tests and preview tools too.

local function shared(name: string): any
	local env = (getfenv(1) :: any)
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end

local Metro = shared("Metro")
local Landscape = shared("Landscape")
local Route55 = shared("Route55")
local AutoRow = shared("AutoRow")
local Seasonal = shared("Seasonal")
local Streets = shared("SuburbStreets")

local SuburbYards = {}

type Piece = { [string]: any }
export type Spot = { x: number, y: number, z: number, yaw: number, city: boolean, close: number?, reach: number?, make: () -> { Piece } }
type Put = (Piece, number, number) -> ()

local hash = Landscape.hash
local HALF_PI = math.pi / 2
local SINK = 0.6 -- (client/Farmland sets each spot this far into the ground: FarmProps.SINK)

-- Where each design's own front path and driveway meet the front of its plot, in its model's studs:
-- walks and drives { middle, width }, the plot's front edge, and whether it has a front fence or
-- railing of its own. (tests/suburbyards.luau checks them against the models.)
export type Front = { walks: { { number } }, drives: { { number } }, edge: number, fenced: boolean }
local function front(edge: number, fenced: boolean, walks: { { number } }, drives: { { number } }?): Front
	return { walks = walks, drives = drives or {}, edge = edge, fenced = fenced }
end
local ROW = { { -7.1, 2.8 }, { -1.05, 2.8 }, { 5.15, 2.8 } } -- three doors, a railing between each
SuburbYards.FRONTS = {
	["house@1"] = front(9.5, true, { { 0, 3 } }),
	["house@3"] = front(9.5, true, { { 0, 3 } }),
	["cottage@1"] = front(9.5, true, { { 0, 2 } }),
	["cottage@5"] = front(9.5, true, { { -3.15, 2 } }),
	["cottage@7"] = front(9.5, false, { { 0, 3 } }),
	["cottage@10"] = front(9.5, false, { { 0, 3 } }),
	["bungalow@1"] = front(9.5, false, { { -4.5, 2.6 } }, { { 6.6, 5.6 } }),
	["bungalow@5"] = front(9.5, false, { { -5.1, 2.6 } }, { { 6.6, 5.6 } }),
	["bungalow@7"] = front(9.5, false, { { 0, 2.6 } }),
	["bungalow@10"] = front(9.5, false, { { 0, 2.6 } }),
	["duplex@1"] = front(9.8, false, { { -3, 1.8 }, { 3, 1.8 } }, { { -6.6, 5.2 }, { 6.6, 5.2 } }),
	["duplex@5"] = front(9.8, false, { { -3, 1.8 }, { 3, 1.8 } }, { { -6.6, 5.2 }, { 6.6, 5.2 } }),
	["duplex@7"] = front(10, false, { { -5.8, 2.4 } }, { { 4.7, 7 } }),
	["duplex@10"] = front(10, false, { { -5.8, 2.4 } }, { { 4.7, 7 } }),
	["townhouse@1"] = front(9.7, true, { { -7.2, 3.6 } }, { { 6.5, 5.8 } }),
	["townhouse@5"] = front(9.5, true, ROW),
	["townhouse@7"] = front(9.5, true, ROW),
	["townhouse@10"] = front(9.5, true, ROW),
	["victorian@1"] = front(9.5, true, { { 0.4, 3 } }),
	["victorian@5"] = front(9.5, true, { { 0.4, 3 } }),
	["victorian@7"] = front(9.5, false, { { 0, 3 } }),
	["victorian@10"] = front(9.5, false, { { 0, 3 } }),
	["cabin@1"] = front(9.5, false, { { -0.5, 2.6 } }),
	["cabin@5"] = front(9.5, false, { { -2.2, 3 } }, { { 6.8, 4.4 } }),
	["cabin@10"] = front(9.5, false, { { -2.7, 3.4 } }, { { 6.4, 4.2 } }),
	["mansion@1"] = front(19.5, true, {}, { { 0, 6.4 } }),
	["mansion@7"] = front(19.5, true, {}, { { 0, 6.4 } }),
	["villa@1"] = front(19.5, true, {}, { { -15, 5.8 } }),
	["villa@7"] = front(19.5, true, {}, { { -15, 5.8 } }),
} :: { [string]: Front }

-- Is (u, v), by the sidewalk, on (or within `by` of) the driveway or a front path of home l?
function SuburbYards.inWay(l: any, u: number, v: number, by: number): boolean
	local du, dv = u - l.u, v - l.v
	local a, b = du * l.fv - dv * l.fu, du * l.fu + dv * l.fv
	if l.shop or b < 0 or b > l.deep + 12 then
		return false
	end
	local f = SuburbYards.FRONTS[l.name]
	for _, list in { f.walks, f.drives } do
		for _, w in list do
			if math.abs(a - w[1] * l.scale) < w[2] * l.scale / 2 + by then
				return true
			end
		end
	end
	return false
end

SuburbYards.CLOSE = 150 -- a yard's posts, swings and shrubs show from this near (its fences and drive from further)
SuburbYards.REACH = 600 -- and those from this near: behind the houses, they're hardly seen beyond
SuburbYards.END = 238 -- the end fence's line, out from the city's ground (the hidden wall's face is 240)

-- Winter and the rest: what's green, what's paved.
type Look = { winter: boolean, season: string, hedge: string, stone: string, stoneM: string, drive: string, snow: string, ground: string, groundM: string }

local SNOW = "#f1f5f7"
local WOODS = { "#8a6240", "#9c7449", "#6f5138", "#a98a63" }

-- ---- Fences -----------------------------------------------------------------------------------

-- A run of fence from (a0, b0) to (a1, b1): "board" (a privacy fence, posts and a cap), "picket"
-- (white, open), "hedge" (clipped box), "brick" (a low wall with a coping). far: seen from further
-- off too. joins: it ends at another run's own post, so it has none there.
local function fence(put: Put, kind: string, a0: number, b0: number, a1: number, b1: number, k: Look, wood: string, far: boolean?, joins: boolean?)
	local da, db = a1 - a0, b1 - b0
	local len = math.sqrt(da * da + db * db)
	if len < 1 then
		return
	end
	local ry = math.atan2(-db, da) -- its length along its own x
	local ma, mb = (a0 + a1) / 2, (b0 + b1) / 2
	local lod = if far then "both" else "near"
	local function along(t: number): (number, number)
		return a0 + da * t / len, b0 + db * t / len
	end
	local function cap(y: number, wide: number)
		if k.winter then
			put({ n = "FenceSnow", s = "Block", y = y + 0.1, w = len, h = 0.24, d = wide, ry = ry, c = k.snow, m = "Snow" }, ma, mb)
		end
	end
	if kind == "hedge" then
		put({ n = "YardHedge", s = "Block", y = 1.45, w = len, h = 3.1, d = 2, ry = ry, c = k.hedge, m = "Grass", solid = true, lod = lod }, ma, mb)
		cap(3, 2.1)
	elseif kind == "low" then
		put({ n = "YardHedge", s = "Block", y = 0.85, w = len, h = 1.9, d = 1.5, ry = ry, c = k.hedge, m = "Grass", solid = true, lod = lod }, ma, mb)
		cap(1.8, 1.6)
	elseif kind == "brick" then
		put({ n = "YardWall", s = "Block", y = 0.75, w = len, h = 1.7, d = 0.9, ry = ry, c = "#9c5a45", m = "Brick", solid = true, lod = lod }, ma, mb)
		put({ n = "YardCoping", s = "Block", y = 1.7, w = len + 0.2, h = 0.24, d = 1.3, ry = ry, c = "#d3cec4", m = "Concrete" }, ma, mb)
		cap(1.82, 1.1)
	else
		local tall = if kind == "board" then 5 else 3
		local n = math.max(1, math.round(len / 10))
		for j = 0, if joins then n - 1 else n do
			local pa, pb = along(len * j / n)
			local thick = if kind == "board" then 0.55 else 0.45
			-- (In winter a board fence's posts end in the snow along its top, not out of it as loose caps.)
			local low = if k.winter and kind == "board" then 0.25 else 0
			put({ n = "FencePost", s = "Block", y = (tall - low) / 2, w = thick, h = tall + 0.6 - low, d = thick, ry = ry, c = wood, m = "Wood", lod = "fine" }, pa, pb)
		end
		if kind == "board" then
			put({ n = "FenceBoards", s = "Block", y = tall / 2, w = len, h = tall - 0.5, d = 0.22, ry = ry, c = wood, m = "WoodPlanks", solid = true, lod = lod }, ma, mb)
			if not k.winter then
				put({ n = "FenceRail", s = "Block", y = tall - 0.18, w = len, h = 0.2, d = 0.62, ry = ry, c = wood, m = "Wood" }, ma, mb)
			end
			cap(tall - 0.08, 0.66)
		else
			-- (One thin solid behind the pickets stops a car; the pickets themselves are drawn close up.)
			for _, y in { 0.95, 2.15 } do
				put({ n = "PicketRail", s = "Block", y = y, w = len, h = 0.28, d = 0.16, ry = ry, c = wood, m = "Wood", solid = true }, ma, mb)
			end
			local m = math.max(1, math.round(len / 1.4))
			for j = 0, m - 1 do
				local pa, pb = along(len * (j + 0.5) / m)
				put({ n = "Picket", s = "Block", y = 1.4, w = 0.7, h = 2.5, d = 0.24, ry = ry, c = wood, m = "Wood", lod = "fine" }, pa, pb)
			end
		end
	end
end

-- A shrub: a few leafy balls, snow on its top in winter.
local function shrub(put: Put, a: number, b: number, size: number, k: Look, bloom: string?)
	put({ n = "Shrub", s = "Egg", y = size * 0.42, w = size * 1.25, h = size, d = size * 1.15, c = k.hedge, m = "Grass" }, a, b)
	put({ n = "Shrub", s = "Egg", y = size * 0.32, w = size * 0.85, h = size * 0.75, d = size * 0.9, c = k.hedge, m = "Grass", lod = "fine" }, a + size * 0.55, b + size * 0.18)
	if k.winter then
		put({ n = "ShrubSnow", s = "Egg", y = size * 0.72, w = size, h = size * 0.5, d = size * 0.92, c = k.snow, m = "Snow", lod = "fine" }, a, b)
	elseif bloom then
		for j = 0, 4 do
			local f = j * 1.257 + size
			put({ n = "Bloom", s = "Ball", y = size * 0.72, w = 0.34, h = 0.34, d = 0.34, c = bloom, m = "SmoothPlastic", lod = "fine" }, a + math.cos(f) * size * 0.42, b + math.sin(f) * size * 0.4)
		end
	end
end

-- ---- What stands in the back ------------------------------------------------------------------

-- Each draws itself round (0, 0) through `put`, facing +b (the house), and says how far it reaches
-- from its middle: { along, deep, draw }.
type Thing = { along: number, deep: number, draw: (Put, Look, number) -> () }
local THINGS: { [string]: Thing } = {}
SuburbYards.THINGS = THINGS

THINGS.shed = {
	along = 5,
	deep = 4,
	draw = function(put, k, seed)
		local paint = ({ "#7f9a86", "#8fa7b8", "#a65f4b", "#c9b28a" })[seed % 4 + 1]
		put({ n = "ShedBase", s = "Block", y = 0.2, w = 8.6, h = 0.5, d = 6.6, c = "#a8a39b", m = "Concrete", solid = true }, 0, 0)
		put({ n = "ShedWalls", s = "Block", y = 3.2, w = 8, h = 5.6, d = 6, c = paint, m = "WoodPlanks", solid = true, lod = "both" }, 0, 0)
		-- The roof: two slopes over a gable at each end.
		for _, s in { -1, 1 } do
			put({ n = "ShedGable", s = "Wedge", y = 7, w = 7.9, h = 2, d = 3, ry = if s < 0 then 0 else math.pi, c = paint, m = "WoodPlanks" }, 0, s * 1.5)
			put({ n = "ShedRoof", s = "Block", y = 7.05, w = 8.9, h = 0.3, d = 4.35, rx = s * 0.588, c = if k.winter then k.snow else "#4e5a60", m = if k.winter then "Snow" else "Slate", solid = true, lod = "both" }, 0, s * 1.72)
		end
		put({ n = "ShedRidge", s = "Block", y = 8.12, w = 9.1, h = 0.34, d = 0.7, c = if k.winter then k.snow else "#3f4a50", m = if k.winter then "Snow" else "Slate" }, 0, 0)
		put({ n = "ShedTrim", s = "Block", y = 2.9, w = 4.3, h = 4.9, d = 0.16, c = "#f4f4f2", m = "Wood" }, 0, 3.04)
		for _, s in { -1, 1 } do
			put({ n = "ShedDoor", s = "Block", y = 2.8, w = 1.85, h = 4.4, d = 0.18, c = "#5d4a3a", m = "WoodPlanks" }, s * 0.95, 3.1)
			put({ n = "ShedHandle", s = "Block", y = 2.9, w = 0.12, h = 0.7, d = 0.16, c = "#2b2f33", m = "Metal", lod = "fine" }, s * 0.28, 3.26)
			put({ n = "ShedWindow", s = "Block", y = 3.9, w = 1.1, h = 1.3, d = 0.14, c = "#3f5866", m = "Glass", lod = "fine" }, s * 3.1, 3.04)
			put({ n = "ShedSill", s = "Block", y = 3.18, w = 1.4, h = 0.16, d = 0.34, c = "#f4f4f2", m = "Wood", lod = "fine" }, s * 3.1, 3.12)
		end
	end,
}
THINGS.swings = {
	along = 5.5,
	deep = 3,
	draw = function(put, k, seed)
		local c = ({ "#c0392b", "#2f6fb0", "#3a8f5a" })[seed % 3 + 1]
		put({ n = "SwingBeam", s = "Cylinder", y = 7, w = 10, h = 0.42, d = 0.42, c = c, m = "Metal" }, 0, 0)
		for _, s in { -1, 1 } do
			for _, t in { -1, 1 } do
				put({ n = "SwingLeg", s = "Block", y = 3.5, w = 0.36, h = 7.4, d = 0.36, rx = t * -0.33, c = c, m = "Metal", solid = true }, s * 4.8, t * 1.2)
			end
			put({ n = "SwingBrace", s = "Block", y = 2.6, w = 0.24, h = 0.24, d = 3.2, c = c, m = "Metal", lod = "fine" }, s * 4.8, 0)
			-- A seat on two chains.
			for _, t in { -1, 1 } do
				put({ n = "SwingChain", s = "Cylinder", y = 4.45, w = 5, h = 0.09, d = 0.09, rz = HALF_PI, c = "#8d959b", m = "Metal", lod = "fine" }, s * 2.2 + t * 0.72, 0)
			end
			put({ n = "SwingSeat", s = "Block", y = 1.95, w = 1.7, h = 0.18, d = 0.75, c = "#2b2f33", m = "SmoothPlastic" }, s * 2.2, 0)
			if k.winter then
				put({ n = "SwingSnow", s = "Block", y = 2.1, w = 1.4, h = 0.16, d = 0.6, c = k.snow, m = "Snow", lod = "fine" }, s * 2.2, 0)
			end
		end
	end,
}
THINGS.trampoline = {
	along = 5,
	deep = 5,
	draw = function(put, k)
		put({ n = "TrampolineRim", s = "Cylinder", y = 2.45, w = 0.4, h = 9, d = 9, rz = HALF_PI, c = "#2f6fb0", m = "Fabric", solid = true, lod = "both" }, 0, 0)
		put({ n = "TrampolineMat", s = "Cylinder", y = 2.52, w = 0.4, h = 7.4, d = 7.4, rz = HALF_PI, c = if k.winter then k.snow else "#24282b", m = if k.winter then "Snow" else "Fabric" }, 0, 0)
		for j = 0, 5 do
			local f = j / 6 * math.pi * 2
			local a, b = math.cos(f) * 4.3, math.sin(f) * 4.3
			put({ n = "TrampolineLeg", s = "Cylinder", y = 1.15, w = 2.5, h = 0.26, d = 0.26, rz = HALF_PI, c = "#9aa2a9", m = "Metal" }, a, b)
			put({ n = "TrampolinePole", s = "Cylinder", y = 5, w = 5.2, h = 0.22, d = 0.22, rz = HALF_PI, c = "#2b2f33", m = "Metal" }, a, b)
			-- (The net round it: six thin see-through sides.)
			local g = f + math.pi / 6
			put({ n = "TrampolineNet", s = "Block", y = 5, w = 0.06, h = 4.8, d = 4.3, ry = -g, c = "#30363b", m = "Fabric", t = 0.72, lod = "fine" }, math.cos(g) * 3.72, math.sin(g) * 3.72)
			put({ n = "TrampolineHoop", s = "Cylinder", y = 7.5, w = 4.4, h = 0.16, d = 0.16, ry = -g + HALF_PI, c = "#2b2f33", m = "Metal", lod = "fine" }, math.cos(g) * 3.72, math.sin(g) * 3.72)
		end
	end,
}
THINGS.patio = {
	along = 6,
	deep = 4.5,
	draw = function(put, k)
		put({ n = "PatioSlab", s = "Block", y = 0.1, w = 11.5, h = 0.4, d = 8.4, c = "#c2b8a8", m = "Cobblestone", solid = true }, 0, 0)
		-- A round table with four stools, and its parasol, folded away in winter.
		put({ n = "TableTop", s = "Cylinder", y = 2.95, w = 0.22, h = 3.8, d = 3.8, rz = HALF_PI, c = "#a57a4c", m = "Wood", solid = true }, -2, 0)
		put({ n = "TableLeg", s = "Cylinder", y = 1.6, w = 2.6, h = 0.4, d = 0.4, rz = HALF_PI, c = "#4a4038", m = "Wood" }, -2, 0)
		for j = 0, 3 do
			local f = j * HALF_PI + 0.78
			local a, b = -2 + math.cos(f) * 2.9, math.sin(f) * 2.9
			put({ n = "Stool", s = "Cylinder", y = 1.75, w = 0.24, h = 1.5, d = 1.5, rz = HALF_PI, c = "#a57a4c", m = "Wood" }, a, b)
			put({ n = "StoolLeg", s = "Cylinder", y = 0.95, w = 1.5, h = 0.5, d = 0.5, rz = HALF_PI, c = "#4a4038", m = "Wood", lod = "fine" }, a, b)
		end
		put({ n = "ParasolPole", s = "Cylinder", y = 4.6, w = 6, h = 0.2, d = 0.2, rz = HALF_PI, c = "#e8e4da", m = "Metal" }, -2, 0)
		if k.winter then
			put({ n = "ParasolFolded", s = "Egg", y = 6.1, w = 0.9, h = 3.6, d = 0.9, c = "#2f7d74", m = "Fabric" }, -2, 0)
			put({ n = "TableSnow", s = "Cylinder", y = 3.1, w = 0.24, h = 3.5, d = 3.5, rz = HALF_PI, c = k.snow, m = "Snow" }, -2, 0)
		else
			for j, w in { 7, 5.2, 3.2, 1.2 } do
				put({ n = "Parasol", s = "Cylinder", y = 6.4 + j * 0.3, w = 0.32, h = w, d = w, rz = HALF_PI, c = if j % 2 == 0 then "#f4f4f2" else "#2f7d74", m = "Fabric" }, -2, 0)
			end
		end
		-- The grill on its cart.
		put({ n = "GrillCart", s = "Block", y = 1.5, w = 2.2, h = 2.4, d = 1.5, c = "#3a4046", m = "Metal", solid = true }, 3.4, -1.6)
		put({ n = "GrillLid", s = "Cylinder", y = 2.8, w = 2.3, h = 1.5, d = 1.5, c = "#a83232", m = "Metal" }, 3.4, -1.6)
		put({ n = "GrillHandle", s = "Cylinder", y = 2.9, w = 1.5, h = 0.13, d = 0.13, c = "#d5dade", m = "Metal", lod = "fine" }, 3.4, -0.75)
		put({ n = "GrillShelf", s = "Block", y = 2.55, w = 1.2, h = 0.14, d = 1.3, c = "#a57a4c", m = "Wood", lod = "fine" }, 5.05, -1.6)
	end,
}
THINGS.wood = {
	along = 4,
	deep = 1.6,
	draw = function(put, k, seed)
		for _, s in { -1, 1 } do
			put({ n = "WoodPost", s = "Block", y = 1.8, w = 0.3, h = 3.8, d = 1.9, c = "#5d4a3a", m = "Wood", solid = true }, s * 3.5, 0)
		end
		for row = 0, 3 do
			for j = 0, 8 - row % 2 do
				local f = hash(seed, row, j)
				put({ n = "Log", s = "Cylinder", y = 0.42 + row * 0.68, w = 1.9 + f * 0.3, h = 0.76, d = 0.76, ry = HALF_PI, c = if f < 0.5 then "#8a6240" else "#a57a4c", m = "Wood", lod = if row == 3 then "near" else "fine" }, -3 + (j + (row % 2) * 0.5) * 0.75, 0)
			end
		end
		put({ n = "WoodStack", s = "Block", y = 1.35, w = 6.6, h = 2.3, d = 1.7, c = "#6f5138", m = "Wood", solid = true }, 0, 0)
		put({ n = "WoodRoof", s = "Block", y = 3.85, w = 7.8, h = 0.2, d = 2.8, rx = 0.12, c = if k.winter then k.snow else "#6b7278", m = if k.winter then "Snow" else "CorrodedMetal" }, 0, 0)
	end,
}
THINGS.kennel = {
	along = 2.6,
	deep = 2.8,
	draw = function(put, k, seed)
		local c = ({ "#a65f4b", "#8fa7b8", "#c9a05a" })[seed % 3 + 1]
		put({ n = "KennelWalls", s = "Block", y = 1.35, w = 3, h = 2.6, d = 3.6, c = c, m = "WoodPlanks", solid = true }, 0, 0)
		for _, s in { -1, 1 } do
			put({ n = "KennelGable", s = "Wedge", y = 3.2, w = 3.56, h = 1.1, d = 1.5, ry = s * HALF_PI, c = c, m = "WoodPlanks" }, s * -0.75, 0)
			put({ n = "KennelRoof", s = "Block", y = 3.3, w = 2.25, h = 0.2, d = 4.3, rz = s * -0.633, c = if k.winter then k.snow else "#4e5a60", m = if k.winter then "Snow" else "Slate" }, s * 0.92, 0)
		end
		put({ n = "KennelRidge", s = "Block", y = 3.98, w = 0.5, h = 0.26, d = 4.4, c = if k.winter then k.snow else "#3f4a50", m = if k.winter then "Snow" else "Slate" }, 0, 0)
		put({ n = "KennelDoor", s = "Block", y = 1, w = 1.3, h = 1.6, d = 0.08, c = "#1f1a17", m = "SmoothPlastic" }, 0, 1.81)
		put({ n = "KennelArch", s = "Cylinder", y = 1.8, w = 0.08, h = 1.3, d = 1.3, ry = HALF_PI, c = "#1f1a17", m = "SmoothPlastic" }, 0, 1.81)
		put({ n = "DogBowl", s = "Cylinder", y = 0.2, w = 0.36, h = 1, d = 1, rz = HALF_PI, c = "#c0392b", m = "SmoothPlastic", lod = "fine" }, 1.7, 2.3)
	end,
}
THINGS.beds = {
	along = 5,
	deep = 3.4,
	draw = function(put, k, seed)
		for _, s in { -1, 1 } do
			local a = s * 2.6
			for _, t in { -1, 1 } do
				put({ n = "BedSide", s = "Block", y = 0.6, w = 4.2, h = 1.2, d = 0.25, c = "#8a6240", m = "WoodPlanks" }, a, t * 2.9)
				put({ n = "BedEnd", s = "Block", y = 0.6, w = 0.25, h = 1.2, d = 5.6, c = "#8a6240", m = "WoodPlanks" }, a + t * 1.98, 0)
			end
			put({ n = "BedSoil", s = "Block", y = 0.5, w = 3.8, h = 1, d = 5.6, c = if k.winter then k.snow else "#4e3726", m = if k.winter then "Snow" else "Ground", solid = true }, a, 0)
			for j = 0, 5 do
				local pa, pb = a + (if j % 2 == 0 then -0.9 else 0.9), -1.9 + (j // 2) * 1.9
				if k.winter then
					-- (Last year's canes, tied to their stakes.)
					put({ n = "BedStake", s = "Block", y = 1.7, w = 0.14, h = 1.8, d = 0.14, rz = (hash(seed, j, 5) - 0.5) * 0.2, c = "#a98a63", m = "Wood", lod = "fine" }, pa, pb)
				else
					put({ n = "BedLeaf", s = "Egg", y = 1.35, w = 1.2, h = 0.9, d = 1.2, c = if (seed + j) % 3 == 0 then "#7fae3a" else "#4f8a33", m = "Grass", lod = "fine" }, pa, pb)
				end
			end
		end
	end,
}
THINGS.pool = {
	along = 6.4,
	deep = 6,
	draw = function(put, k)
		put({ n = "PoolWall", s = "Cylinder", y = 1.6, w = 3.2, h = 11, d = 11, rz = HALF_PI, c = "#dfe6ea", m = "Metal", solid = true, lod = "both" }, 0, 0)
		put({ n = "PoolRim", s = "Cylinder", y = 3.2, w = 0.24, h = 11.5, d = 11.5, rz = HALF_PI, c = "#5f7f93", m = "SmoothPlastic" }, 0, 0)
		put({ n = "PoolTop", s = "Cylinder", y = 3.26, w = 0.24, h = 10.3, d = 10.3, rz = HALF_PI, c = if k.winter then "#2c5c86" else "#39b6e6", m = if k.winter then "Fabric" else "Glass" }, 0, 0)
		if k.winter then
			-- Its cover's on, with the snow drifted over the middle.
			put({ n = "PoolSnow", s = "Egg", y = 3.3, w = 7.6, h = 0.8, d = 6.8, c = k.snow, m = "Snow" }, 0.5, -0.3)
		end
		for j = 0, 9 do
			local f = j / 10 * math.pi * 2
			put({ n = "PoolRib", s = "Block", y = 1.6, w = 0.2, h = 3.1, d = 0.5, ry = -f, c = "#5f7f93", m = "SmoothPlastic", lod = "fine" }, math.cos(f) * 5.55, math.sin(f) * 5.55)
		end
		-- The ladder over its side, toward the house.
		for _, s in { -1, 1 } do
			put({ n = "PoolRail", s = "Block", y = 2.2, w = 0.16, h = 4.4, d = 0.16, rx = -0.14, c = "#f4f4f2", m = "Metal" }, s * 0.8, 6.05)
		end
		for j = 0, 2 do
			put({ n = "PoolStep", s = "Block", y = 0.7 + j, w = 1.6, h = 0.14, d = 0.5, c = "#f4f4f2", m = "Metal", lod = "fine" }, 0, 6.25 - j * 0.13)
		end
	end,
}
THINGS.washing = {
	along = 5,
	deep = 1.6,
	draw = function(put, k, seed)
		for _, s in { -1, 1 } do
			put({ n = "LinePost", s = "Cylinder", y = 3.1, w = 6.4, h = 0.3, d = 0.3, rz = HALF_PI, c = "#e8e4da", m = "Metal", solid = true }, s * 4.6, 0)
			put({ n = "LineArm", s = "Block", y = 6.2, w = 0.22, h = 0.22, d = 2.4, c = "#e8e4da", m = "Metal" }, s * 4.6, 0)
			put({ n = "Line", s = "Cylinder", y = 6.2, w = 9.2, h = 0.06, d = 0.06, c = "#f4f4f2", m = "Fabric", lod = "fine" }, 0, s * 1)
		end
		if not k.winter then
			local colours = { "#f4f4f2", "#7fb2d9", "#e58a7b", "#f0d27a", "#9fc79a" }
			for j = 0, 4 do
				local h = 1.8 + hash(seed, j, 9) * 1.4
				put({ n = "Laundry", s = "Block", y = 6.15 - h / 2, w = 1.45, h = h, d = 0.08, c = colours[(seed + j) % 5 + 1], m = "Fabric" }, -3.2 + j * 1.6, if j % 2 == 0 then 1 else -1)
			end
		end
	end,
}
-- (In the order they're picked from: what fits a small yard as often as a big one.)
local PICK = { "shed", "swings", "patio", "trampoline", "wood", "kennel", "beds", "pool", "washing" }
SuburbYards.PICK = PICK

-- ---- A home's yard ----------------------------------------------------------------------------

-- The style of the fences round a home: { sides and gates, along the front }.
local SIDES = { "board", "board", "hedge", "picket" }
local FRONTS = { "low", "picket", "brick", "low", "none" }
local BLOOMS = { "#e2557a", "#f2c230", "#f4f4f2", "#a06bd1", "#ee7b38" }

local function lookOf(season: string?, meadow: string?): Look
	local winter = season == "winter"
	return {
		winter = winter,
		season = season or "summer",
		hedge = if winter then "#6f9a62" elseif season == "fall" then "#7f9a4a" else "#64a350",
		stone = if winter then "#cfcac0" else "#c6b99f",
		stoneM = "Concrete", -- (Pavement's sides look like dark brick)
		drive = if winter then "#c9c7c2" else "#c2bcb0",
		snow = SNOW,
		-- (The ground's own colour and material, as the Terrain's round it.)
		ground = if winter then "#f4f7fa" else (meadow or "#a9b793"),
		groundM = if winter then "Snow" else "Grass",
	}
end

SuburbYards.lookOf = lookOf

local function yard(Edge: any, l: any, k: Look): { Piece }
	local out: { Piece } = {}
	local function put(p: Piece, a: number, b: number)
		p.u, p.v = a, b
		p.y += SINK
		p.lod = p.lod or "near"
		table.insert(out, p)
	end
	local seed = l.seed
	local f = SuburbYards.FRONTS[l.name]
	local s = l.scale
	local plot = f.edge * s -- the plot's front (and back and sides, near enough: it's square)
	local half = (if f.edge > 15 then 19.5 else 9.5) * s
	local walk = l.deep + 5 -- the sidewalk's inner edge
	local wood = WOODS[seed % #WOODS + 1]
	local white = "#f4f4f2"

	-- The driveway and paths, out from the plot to the sidewalk.
	local gaps: { { number } } = {}
	local top = 0.47 -- (a hair over the sidewalk's)
	for _, w in f.drives do
		local a, wide = w[1] * s, w[2] * s
		put({ n = "Driveway", s = "Block", y = top - 0.5, w = wide, h = 1, d = walk - plot + 0.6, c = k.drive, m = "Concrete", solid = true, lod = "both" }, a, (plot + walk) / 2 - 0.2)
		-- Its joints.
		for j = 1, math.floor((walk - plot) / 5) do
			put({ n = "DriveJoint", s = "Block", y = top - 0.02, w = wide, h = 0.06, d = 0.12, c = "#8f8b84", m = "Concrete", lod = "fine" }, a, plot + j * 5)
		end
		table.insert(gaps, { a - wide / 2 - 0.5, a + wide / 2 + 0.5 })
		if k.winter then
			-- The snow shovelled off it, banked along both edges.
			for j = 0, 3 do
				local side = if j % 2 == 0 then -1 else 1
				local d = math.min(3 + hash(seed, j, 31) * 2.5, (walk - plot - 3) / 2)
				local at = plot + 1.5 + (j // 2 + 0.5) * (walk - plot - 3) / 2
				if walk - plot > 5 then
					put({ n = "SnowBank", s = "Egg", y = 0.15, w = 1.8, h = 1.2 + hash(seed, j, 32) * 0.7, d = d, c = k.snow, m = "Snow", lod = "fine" }, a + side * (wide / 2 + 0.6), at)
				end
			end
		end
	end
	for _, w in f.walks do
		local a, wide = w[1] * s, w[2] * s
		put({ n = "FrontPath", s = "Block", y = top - 0.52, w = wide, h = 1, d = walk - plot + 0.6, c = k.stone, m = k.stoneM, solid = true, lod = "both" }, a, (plot + walk) / 2 - 0.2)
		table.insert(gaps, { a - wide / 2 - 0.4, a + wide / 2 + 0.4 })
	end
	-- (And round its mailbox, just to the right of the first of them: MetroEdge.props.)
	local mail = f.walks[1] or f.drives[1]
	if not l.mail then
		local a = (mail[1] + mail[2] / 2) * s
		table.insert(gaps, { a, a + 3.6 })
	end
	table.sort(gaps, function(p, q)
		return p[1] < q[1]
	end)
	-- The ground banked up to the slab most homes stand on, which showed its side all round as a grey
	-- strip (Studio, 2026-12-29).
	if not string.find(l.name, "^house@") and not string.find(l.name, "^duplex@") and not string.find(l.name, "^townhouse@") then
		local rise = 0.4 * s
		-- (From (a0, b0) to (a1, b1), its high side turned `ry` to the slab.)
		local function bank(a: number, b: number, long: number, deep: number, ry: number)
			put({ n = "PlotBank", s = "Wedge", y = (rise - 0.01 - 0.12) / 2, w = long, h = rise - 0.01 + 0.12, d = deep, ry = ry, c = k.ground, m = k.groundM }, a, b)
		end
		local right, left = math.min(1.6, l.hi - half - 0.3), math.min(1.6, l.lo - half - 0.3)
		bank(half + right / 2, 0, half * 2, right, -HALF_PI)
		bank(-half - left / 2, 0, half * 2, left, HALF_PI)
		bank(0, -half - 0.8, half * 2, 1.6, 0)
		-- (In front, between the paths and the drive.)
		local ways: { { number } } = {}
		for _, list in { f.walks, f.drives } do
			for _, w in list do
				table.insert(ways, { (w[1] - w[2] / 2) * s, (w[1] + w[2] / 2) * s })
			end
		end
		table.sort(ways, function(p, q)
			return p[1] < q[1]
		end)
		local at = -half
		for i = 1, #ways + 1 do
			local to = if ways[i] then ways[i][1] else half
			if to - at > 0.3 then
				bank((at + to) / 2, half + 0.7, to - at, 1.4, math.pi)
			end
			at = if ways[i] then math.max(at, ways[i][2]) else at
		end
		-- (And round the corners.)
		for _, c in { { 1, 1, HALF_PI }, { 1, -1, math.pi }, { -1, -1, -HALF_PI }, { -1, 1, 0 } } do
			local wide, deep = if c[1] > 0 then right else left, if c[2] > 0 then 1.4 else 1.6
			local turned = c[1] == c[2]
			put({ n = "PlotBank", s = "CornerWedge", y = (rise - 0.01 - 0.12) / 2, w = if turned then deep else wide, h = rise - 0.01 + 0.12, d = if turned then wide else deep, ry = c[3], c = k.ground, m = k.groundM }, c[1] * (half + wide / 2), c[2] * (half + deep / 2))
		end
	end

	-- Along the front, for homes with nothing there of their own.
	local edging = if f.fenced then "none" else FRONTS[math.floor(hash(seed, 1, 21) * #FRONTS) + 1]
	local line = walk - 1.2
	if edging ~= "none" then
		local at = -l.lo + 1
		for i = 1, #gaps + 1 do
			local to = if gaps[i] then gaps[i][1] else l.hi - 1
			if to - at > 1.6 then
				fence(put, edging, at, line, to, line, k, if edging == "picket" then white else wood)
			end
			at = if gaps[i] then math.max(at, gaps[i][2]) else to
		end
	end
	local bloom = BLOOMS[seed % #BLOOMS + 1]
	local strip = line - plot
	-- A snowman out front of one home in five.
	local snowman: number? = nil
	if k.winter and hash(seed, 6, 21) < 0.2 and strip > 6 then
		for _, x in { -half + 3.5, half - 3.5, 0 } do
			local clear = true
			for _, g in gaps do
				if x > g[1] - 3 and x < g[2] + 3 then
					clear = false
				end
			end
			if clear then
				snowman = x
				break
			end
		end
		if snowman then
			local list: { Piece } = {}
			-- (Its front looks along -v at turn 0: turned to the street.)
			Seasonal.snowman(list, snowman, plot + strip / 2 + 0.4, SINK, math.pi, seed)
			for _, p in list do
				table.insert(out, p)
			end
		end
	end
	-- Shrubs in the strip before the plot, wherever no path runs nor a snowman stands.
	if strip > 3.2 then
		for j = 0, 4 do
			local a = -half + (j + 0.5) * half * 2 / 5 + (hash(seed, j, 22) - 0.5) * 2
			local clear = hash(seed, j, 23) < 0.62 and not (snowman and math.abs(a - snowman) < 4.5)
			for _, g in gaps do
				if a > g[1] - 2 and a < g[2] + 2 then
					clear = false
				end
			end
			if clear then
				shrub(put, a, plot + 1.6 + hash(seed, j, 24) * math.max(0, strip - 5), 1.7 + hash(seed, j, 25) * 0.9, k, bloom)
			end
		end
	end

	-- Its mailbox on a post by the sidewalk (for homes without one of their own), door to the street.
	if not l.mail then
		local a, b = (mail[1] + mail[2] / 2) * s + 1.7, l.deep + 4
		local paint = ({ "#2b2f33", "#f4f4f2", "#a83232", "#2f5d3a", "#33506e", "#c9a05a" })[math.floor(hash(seed, 7, 21) * 6) + 1]
		put({ n = "MailPost", s = "Block", y = 1.3, w = 0.36, h = 2.8, d = 0.36, c = if paint == "#f4f4f2" then white else wood, m = "Wood", solid = true }, a, b)
		put({ n = "MailShelf", s = "Block", y = 2.72, w = 0.9, h = 0.14, d = 2, c = if paint == "#f4f4f2" then white else wood, m = "Wood", lod = "fine" }, a, b + 0.2)
		put({ n = "MailBox", s = "Block", y = 3.12, w = 0.84, h = 0.7, d = 1.8, c = paint, m = "Metal" }, a, b + 0.2)
		put({ n = "MailBox", s = "Cylinder", y = 3.47, w = 1.8, h = 0.84, d = 0.84, ry = HALF_PI, c = paint, m = "Metal" }, a, b + 0.2)
		put({ n = "MailDoor", s = "Block", y = 3.2, w = 0.7, h = 0.7, d = 0.06, c = if paint == "#f4f4f2" then "#c9ced2" else "#e4e7ea", m = "Metal", lod = "fine" }, a, b + 1.12)
		-- (Its flag up on one in three: post to collect.)
		local up = hash(seed, 8, 21) < 0.33
		put({ n = "MailFlag", s = "Block", y = if up then 3.75 else 3.35, w = 0.07, h = if up then 0.9 else 0.14, d = if up then 0.14 else 0.9, c = "#e0452f", m = "SmoothPlastic", lod = "fine" }, a + 0.47, b + 0.1)
		if up then
			put({ n = "MailFlag", s = "Block", y = 4.1, w = 0.07, h = 0.3, d = 0.5, c = "#e0452f", m = "SmoothPlastic", lod = "fine" }, a + 0.47, b + 0.35)
		end
		if k.winter then
			put({ n = "MailSnow", s = "Egg", y = 3.92, w = 0.8, h = 0.34, d = 1.7, c = k.snow, m = "Snow", lod = "fine" }, a, b + 0.2)
		end
	end
	-- A basketball hoop beside the driveway now and then, over it.
	local drive = f.drives[#f.drives]
	if drive and f.edge < 15 and hash(seed, 9, 21) < 0.4 then
		local a = (drive[1] + drive[2] / 2) * s + 0.9
		local b = plot + 0.9
		put({ n = "HoopPole", s = "Cylinder", y = 4, w = 8, h = 0.4, d = 0.4, rz = HALF_PI, c = "#2b2f33", m = "Metal", solid = true }, a, b)
		put({ n = "HoopArm", s = "Block", y = 7.8, w = 1.2, h = 0.26, d = 0.26, c = "#2b2f33", m = "Metal" }, a - 0.5, b)
		put({ n = "HoopBoard", s = "Block", y = 8.2, w = 0.16, h = 2.4, d = 3.6, c = "#f4f4f2", m = "SmoothPlastic" }, a - 1.1, b)
		for _, y in { 7.65, 8.75 } do
			put({ n = "HoopMark", s = "Block", y = y, w = 0.05, h = 0.12, d = 1.4, c = "#d9482b", m = "SmoothPlastic", lod = "fine" }, a - 1.2, b)
		end
		for _, z in { -0.64, 0.64 } do
			put({ n = "HoopMark", s = "Block", y = 8.2, w = 0.05, h = 1.1, d = 0.12, c = "#d9482b", m = "SmoothPlastic", lod = "fine" }, a - 1.2, b + z)
		end
		for j = 0, 7 do
			-- (The ring in eight, the net's strings hung in from it.)
			local g = j / 8 * math.pi * 2
			local ra, rb = a - 2.05 + math.cos(g) * 0.8, b + math.sin(g) * 0.8
			put({ n = "HoopRing", s = "Block", y = 7.3, w = 0.68, h = 0.12, d = 0.12, ry = HALF_PI - g, c = "#e0602f", m = "Metal", lod = "fine" }, ra, rb)
			put({ n = "HoopNet", s = "Block", y = 6.75, w = 0.05, h = 1.1, d = 0.05, c = "#f4f4f2", m = "Fabric", lod = "fine" }, a - 2.05 + math.cos(g) * 0.66, b + math.sin(g) * 0.66)
		end
	end

	-- The sides: a fence on the far boundary (and on the near one where there's no neighbour to
	-- have drawn it), from beside the house to the back, and a stretch with a gate from the house to
	-- the fence.
	local kind = SIDES[math.floor(hash(seed, 2, 21) * #SIDES) + 1]
	local tint = if kind == "picket" then white else wood
	local from = -half * 0.1
	fence(put, kind, l.hi, from, l.hi, l.back, k, tint, true)
	if l.open then
		fence(put, kind, -l.lo, from, -l.lo, l.back, k, tint, true)
	end
	for _, side in { -1, 1 } do
		local bound = if side > 0 then l.hi else l.lo
		local gate = half + math.min(4, (bound - half) * 0.6)
		-- (The gate next to the house, the fence on from it.)
		fence(put, kind, side * gate, from, side * (bound - (if kind == "picket" then 0.55 else 0)), from, k, tint, false, kind == "board" and (side > 0 or l.open))
		if gate - half > 2.2 then
			local w = gate - half - 0.5
			local ga = side * (half + 0.25 + w / 2)
			put({ n = "YardGate", s = "Block", y = 2, w = w, h = 3.4, d = 0.24, c = if kind == "hedge" then white else tint, m = "WoodPlanks", solid = true }, ga, from)
			for _, y in { 0.9, 3.1 } do
				put({ n = "GateBrace", s = "Block", y = y, w = w - 0.2, h = 0.3, d = 0.4, c = if kind == "hedge" then white else tint, m = "Wood", lod = "fine" }, ga, from)
			end
			put({ n = "GateLatch", s = "Block", y = 2.2, w = 0.5, h = 0.18, d = 0.5, c = "#2b2f33", m = "Metal", lod = "fine" }, ga + side * (w / 2 - 0.4), from)
		end
	end
	-- Two wheelie bins inside the gate.
	do
		local side = if hash(seed, 3, 21) < 0.5 then -1 else 1
		local bound = if side > 0 then l.hi else l.lo
		if bound - half > 3.6 then
			for j, c in { "#2f5d3a", "#33506e" } do
				local a, b = side * (half + 1.5), from - 1.6 - j * 1.9
				put({ n = "Bin", s = "Block", y = 1.35, w = 1.4, h = 2.4, d = 1.5, c = c, m = "SmoothPlastic", solid = true }, a, b)
				put({ n = "BinLid", s = "Block", y = 2.65, w = 1.55, h = 0.2, d = 1.7, rz = 0.06, c = c, m = "SmoothPlastic" }, a, b)
				put({ n = "BinWheels", s = "Cylinder", y = 0.3, w = 1.5, h = 0.6, d = 0.6, c = "#1d1f21", m = "SmoothPlastic", lod = "fine" }, a, b - 0.6)
				if k.winter then
					put({ n = "BinSnow", s = "Egg", y = 2.78, w = 1.4, h = 0.5, d = 1.5, c = k.snow, m = "Snow", lod = "fine" }, a, b)
				end
			end
		end
	end

	-- The back: as many things as there's room for side by side, up to three, each somewhere in its
	-- share of the width.
	local b0, b1 = l.back + 1.6, -half - 1
	local room = b1 - b0
	-- (Clear of the tree in the corner: MetroEdge.treeSide.)
	local tree = Edge.treeSide(l)
	local left = -l.lo + 1.5 + (if tree < 0 then 8 else 0)
	local wide = l.hi - 1.5 - (if tree > 0 then 8 else 0) - left
	local n = math.min(3, math.floor(wide / 13))
	local start = math.floor(hash(seed, 4, 21) * #PICK)
	local step = ({ 1, 2, 4, 5, 7 })[math.floor(hash(seed, 5, 21) * 5) + 1] -- (none shares a factor with 9: no thing twice)
	local tried = 0
	for j = 0, n - 1 do
		local share = wide / n
		local mid = left + (j + 0.5) * share
		while tried < #PICK do
			local name = PICK[(start + tried * step) % #PICK + 1]
			tried += 1
			local t = THINGS[name]
			if t.along * 2 <= share - 0.6 and t.deep * 2 <= room then
				local slack, depth = share / 2 - t.along - 0.3, room - t.deep * 2
				local a = mid + (hash(seed, j, 26) * 2 - 1) * slack
				local b = b0 + t.deep + hash(seed, j, 27) * depth * 0.8
				t.draw(function(p, pa, pb)
					put(p, a + pa, b + pb)
				end, k, seed + j)
				break
			end
		end
	end
	return out
end
SuburbYards.yard = yard

-- ---- The greens by the gates -------------------------------------------------------------------

export type Green = { u: number, v: number, a0: number, a1: number, alongU: boolean, o: number, s: number, trees: { { number } } }
local greenList: { Green }? = nil

-- The open ground each side of a gate's street, between its sidewalk and the next home's yard:
-- (u, v) is its corner by both sidewalks, a0..a1 how far it runs along the side from the gate's
-- middle (on side s of it), o the way out of the city. Trees stand on them ({ u, v }, for
-- MetroEdge.props), a bench between flower beds near the street.
function SuburbYards.greens(Edge: any): { Green }
	if greenList then
		return greenList
	end
	local out: { Green } = {}
	local WALK = Edge.WALK
	for _, sd in Streets.sides(Edge) do
		local alongU, line, o, from, to = sd[1], sd[2], sd[3], sd[4], sd[5]
		for _, g in Streets.gatesOn(Edge, sd) do
			for _, s in { -1, 1 } do
				-- (No further than the next gate's, the side's end, nor a home's fence.)
				local far = math.min(110, (if s > 0 then to - g else g - from) - 30)
				for _, h in Streets.gatesOn(Edge, sd) do
					if (h - g) * s > 1 then
						far = math.min(far, (h - g) * s / 2 - 2)
					end
				end
				for _, l in Edge.lots() do
					local a, d = if alongU then l.u else l.v, if alongU then l.v else l.u
					if not l.shop and math.abs(d - line) < 70 and (d - line) * o < 0 and (a - g) * s > 0 then
						-- (Its right is on along +u or +v when its right axis (fv, -fu) points there.)
						local right = if alongU then l.fv else -l.fu
						far = math.min(far, (a - g) * s - (if right * s > 0 then l.lo else l.hi))
					end
				end
				if alongU and o < 0 and math.abs(g + s * far) < Edge.SOLID_U + 20 then
					continue
				end
				if far - WALK > 13 then
					local near = line - o * WALK
					local trees = {}
					local n = math.clamp(math.floor((far - WALK) / 15), 1, 4)
					for k = 1, n do
						local a = g + s * (WALK + (far - WALK) * (k - 0.5) / n)
						local d = near - o * (24 + (if k % 2 == 0 then 11 else 0))
						table.insert(trees, if alongU then { a, d } else { d, a })
					end
					table.insert(out, { u = if alongU then g + s * WALK else near, v = if alongU then near else g + s * WALK, a0 = WALK, a1 = far, alongU = alongU, o = o, s = s, trees = trees })
				end
			end
		end
	end
	greenList = out
	return out
end

-- A green's bench and beds, in a frame at its middle by the street's sidewalk, v out to the street.
local function green(wide: number, k: Look, seed: number): { Piece }
	local out: { Piece } = {}
	local function put(p: Piece, a: number, b: number)
		p.u, p.v = a, b
		p.y += SINK
		p.lod = p.lod or "near"
		table.insert(out, p)
	end
	local b = -4.5
	put({ n = "BenchPad", s = "Block", y = -0.06, w = 8, h = 1, d = 4.6, c = k.stone, m = k.stoneM, solid = true }, 0, b)
	put({ n = "BenchPath", s = "Block", y = -0.08, w = 4, h = 1, d = 2.6, c = k.stone, m = k.stoneM, solid = true }, 0, -1.1)
	for _, s in { -1, 1 } do
		put({ n = "BenchLeg", s = "Block", y = 1.1, w = 0.3, h = 1.5, d = 1.7, c = "#2b2f33", m = "Metal" }, s * 2.3, b)
		put({ n = "BenchBack", s = "Block", y = 2.6, w = 0.24, h = 1.9, d = 0.24, rx = -0.14, c = "#2b2f33", m = "Metal", lod = "fine" }, s * 2.3, b - 0.95)
		-- A bed each side, edged in stone.
		local a = s * math.min(8, wide / 2 - 2.6)
		if wide > 21 then
			put({ n = "GreenBed", s = "Block", y = 0.2, w = 5, h = 0.8, d = 4.2, c = "#a8a39b", m = "Cobblestone", solid = true }, a, b)
			put({ n = "GreenSoil", s = "Block", y = 0.24, w = 4.3, h = 0.8, d = 3.5, c = if k.winter then k.snow else "#4e3726", m = if k.winter then "Snow" else "Ground" }, a, b)
			shrub(function(p, pa, pb)
				p.y += 0.5
				put(p, pa, pb)
			end, a - 0.9, b, 1.9, k, BLOOMS[seed % #BLOOMS + 1])
			shrub(function(p, pa, pb)
				p.y += 0.5
				put(p, pa, pb)
			end, a + 1, b + 0.4, 1.3, k, BLOOMS[(seed + 2) % #BLOOMS + 1])
		end
	end
	for j = 0, 3 do
		put({ n = "BenchSlat", s = "Block", y = 1.9, w = 5.6, h = 0.16, d = 0.38, c = "#a57a4c", m = "Wood", solid = j == 1 }, 0, b - 0.62 + j * 0.45)
	end
	for j = 0, 2 do
		put({ n = "BenchSlat", s = "Block", y = 2.35 + j * 0.5, w = 5.6, h = 0.36, d = 0.14, rx = -0.14, c = "#a57a4c", m = "Wood" }, 0, b - 0.8 - j * 0.07)
	end
	if k.winter then
		put({ n = "BenchSnow", s = "Block", y = 2.05, w = 5, h = 0.18, d = 1.4, c = k.snow, m = "Snow", lod = "fine" }, 0, b + 0.05)
	end
	return out
end

-- ---- Paths and paving -------------------------------------------------------------------------

-- The corner parks' paths (MetroEdge.parks) and the ground round Auto Row's lots, laid as slabs: as
-- Terrain their edges ran ragged, a voxel being 4 studs across and the city turned 45 degrees to it.
function SuburbYards.paving(Edge: any, k: Look): { Spot }
	local out: { Spot } = {}
	local function spot(u: number, v: number, draw: (Put) -> ())
		local x, z = Metro.toWorld(u, v)
		table.insert(out, {
			x = x,
			y = Edge.Y,
			z = z,
			yaw = Metro.YAW,
			city = true,
			make = function()
				local pieces: { Piece } = {}
				draw(function(p, a, b)
					p.u, p.v = a - u, b - v
					p.y += SINK
					p.lod = "both"
					p.solid = true
					table.insert(pieces, p)
				end)
				return pieces
			end,
		})
	end
	local WIDE = 6.4
	for _, park in Edge.parks() do
		spot(park.u, park.v, function(put)
			local function slab(u0: number, v0: number, u1: number, v1: number, top: number)
				local du, dv = u1 - u0, v1 - v0
				local len = math.sqrt(du * du + dv * dv)
				put({ n = "ParkPath", s = "Block", y = top - 0.5, w = len, h = 1, d = WIDE, ry = math.atan2(-dv, du), c = k.stone, m = k.stoneM }, (u0 + u1) / 2, (v0 + v1) / 2)
			end
			local function round(u: number, v: number, top: number)
				put({ n = "ParkPath", s = "Cylinder", y = top - 0.5, w = 1, h = WIDE + 0.2, d = WIDE + 0.2, rz = HALF_PI, c = k.stone, m = k.stoneM }, u, v)
			end
			-- Two ways in off the sidewalk, one each side of the park's sign, meeting behind it.
			local first = park.paths[1]
			local fu, fv = park.cu / math.sqrt(2), park.cv / math.sqrt(2) -- out to the street
			local su, sv = first[1] - fu * 11, first[2] - fv * 11
			for i, s in { -1, 1 } do
				local a = s * 0.13 -- (round from the corner's middle)
				local r = Edge.STREET - Edge.WALK + 1
				local c, n = math.cos(a), math.sin(a)
				local cu, cv = first[1] - fu * (Edge.STREET - Edge.WALK - 9), first[2] - fv * (Edge.STREET - Edge.WALK - 9)
				slab(cu + (fu * c - fv * n) * r, cv + (fv * c + fu * n) * r, su, sv, 0.1 + i * 0.02)
			end
			round(su, sv, 0.16)
			slab(su, sv, first[3], first[4], 0.18)
			for i = 2, #park.paths do
				local ln = park.paths[i]
				slab(ln[1], ln[2], ln[3], ln[4], 0.08 + i * 0.02)
			end
			round(first[3], first[4], 0.2)
		end)
	end
	local lots = AutoRow.lots()
	local mu, mv = AutoRow.middle(lots[2])
	spot(mu, mv, function(put)
		local function slab(u0: number, u1: number, v0: number, v1: number)
			put({ n = "RowPaving", s = "Block", y = -0.4, w = u1 - u0, h = 1, d = v1 - v0, c = k.drive, m = "Concrete" }, (u0 + u1) / 2, (v0 + v1) / 2)
		end
		local a, b = lots[1], lots[#lots]
		local front = mv + a.deep
		slab(a.u - a.along - 6, b.u + b.along + 6, front, Edge.BOX.v0 - Edge.STREET - Edge.WALK + 0.2)
		slab(a.u - a.along - 6, a.u - a.along, mv - a.deep, front)
		slab(b.u + b.along, b.u + b.along + 6, mv - b.deep, front)
		for i = 1, #lots - 1 do
			slab(lots[i].u + lots[i].along, lots[i + 1].u - lots[i + 1].along, mv - a.deep, front)
		end
	end)
	return out
end

-- ---- The end fence ----------------------------------------------------------------------------

-- Stretches of the line END out from the city's ground: { u0, v0, u1, v1 }, in the city's frame, the
-- city on their left... round the corners too, broken in front for the roadside stop and where Route
-- 55 leaves.
function SuburbYards.ends(Edge: any): { { number } }
	local out = {}
	local B, D = Edge.BOX, SuburbYards.END
	local LONG = 64
	local function straight(ua: number, va: number, ub: number, vb: number)
		local len = math.sqrt((ub - ua) ^ 2 + (vb - va) ^ 2)
		local n = math.ceil(len / LONG)
		for k = 0, n - 1 do
			local f, g = k / n, (k + 1) / n
			local s = { ua + (ub - ua) * f, va + (vb - va) * f, ua + (ub - ua) * g, va + (vb - va) * g }
			-- (Left open across the old road out of the back of a yard there: shared/Route55.)
			local clear = true
			for q = 0, 8 do
				if Route55.inside(s[1] + (s[3] - s[1]) * q / 8, s[2] + (s[4] - s[2]) * q / 8, 10) then
					clear = false
				end
			end
			if clear then
				table.insert(out, s)
			end
		end
	end
	local function corner(cu: number, cv: number, a0: number)
		for k = 0, 7 do
			local a, b = a0 + HALF_PI * k / 8, a0 + HALF_PI * (k + 1) / 8
			table.insert(out, { cu + D * math.cos(a), cv + D * math.sin(a), cu + D * math.cos(b), cv + D * math.sin(b) })
		end
	end
	local open = Edge.SOLID_U
	straight(open, B.v0 - D, B.u1, B.v0 - D)
	corner(B.u1, B.v0, -HALF_PI)
	straight(B.u1 + D, B.v0, B.u1 + D, B.v1)
	corner(B.u1, B.v1, 0)
	straight(B.u1, B.v1 + D, B.u0, B.v1 + D)
	corner(B.u0, B.v1, HALF_PI)
	straight(B.u0 - D, B.v1, B.u0 - D, B.v0)
	corner(B.u0, B.v0, math.pi)
	straight(B.u0, B.v0 - D, -open, B.v0 - D)
	return out
end

function SuburbYards.spots(Edge: any, season: string?, meadow: string?): { Spot }
	local out: { Spot } = {}
	local k = lookOf(season, meadow)
	for _, l in Edge.lots() do
		if not l.shop then
			table.insert(out, {
				x = l.x,
				y = l.y,
				z = l.z,
				yaw = l.yaw,
				city = true,
				close = SuburbYards.CLOSE,
				reach = SuburbYards.REACH,
				make = function()
					return yard(Edge, l, k)
				end,
			})
		end
	end
	for _, p in SuburbYards.paving(Edge, k) do
		table.insert(out, p)
	end
	for i, g in SuburbYards.greens(Edge) do
		local wide = g.a1 - g.a0
		local mid = g.s * wide / 2
		local x, z = Metro.toWorld(if g.alongU then g.u + mid else g.u, if g.alongU then g.v else g.v + mid)
		table.insert(out, {
			x = x,
			y = Edge.Y,
			z = z,
			yaw = (if g.alongU then math.atan2(0, g.o) else math.atan2(g.o, 0)) + Metro.YAW,
			city = true,
			close = SuburbYards.CLOSE,
			make = function()
				return green(wide, k, i)
			end,
		})
	end
	for _, e in SuburbYards.ends(Edge) do
		local u, v = (e[1] + e[3]) / 2, (e[2] + e[4]) / 2
		local x, z = Metro.toWorld(u, v)
		local du, dv = e[3] - e[1], e[4] - e[2]
		local len = math.sqrt(du * du + dv * dv)
		table.insert(out, {
			x = x,
			y = Edge.sample(x, z).h,
			z = z,
			yaw = math.atan2(-dv, du) + Metro.YAW,
			city = true,
			make = function()
				local pieces: { Piece } = {}
				fence(function(p, a, b)
					p.u, p.v = a, b
					p.y += SINK
					p.lod = p.lod or "near"
					table.insert(pieces, p)
				end, "board", -len / 2, 0, len / 2, 0, k, "#7d5a3c", true)
				return pieces
			end,
		})
	end
	return out
end

return SuburbYards
