--!strict
-- Port Sol, Mango Key's harbour town (shared/Island lays its ground and the Coast Road through it):
-- a row of two-storey clapboard shops either side of the road, each with a walk-in shop on its
-- ground floor (shared/Interiors), a striped awning, its sign, a balcony with shuttered windows and
-- a tin roof; the town square on the sea side (the turtle fountain, the bandstand with its steel
-- drum player, the ice cream hut, benches, palms, bunting and party lights); the Harbour Lane down
-- through it to the timber pier and its T-head (rope railings, bollards, the harbour master's hut
-- and bell, a striped mini lighthouse, the ticket booth); the boardwalk promenade along the seawall.
--
-- Places are in the town's own frame: s along the road from the port's middle (shared/Island's
-- road point 1) and n out from the road's middle line (positive toward the sea). Spots are for
-- client/Farmland ({ x, y, z, yaw, make }); units for client/Interiors. Plain arithmetic, so the
-- tests and preview tools can use it.

local function shared(name: string): any
	local env = (getfenv(1) :: any)
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end

local Island = shared("Island")
local Kit = shared("IslandKit")
local Interiors = shared("Interiors")
local ShopSigns = shared("ShopSigns")

local Town = {}

type Piece = { [string]: any }
export type Spot = { x: number, y: number, z: number, yaw: number, make: () -> { Piece }, city: boolean?, kind: string }

local HALF_PI = math.pi / 2
local SINK = 0.6
local ROAD_TOP = Island.TOWN.y -- the road's top through town
local FLOOR = ROAD_TOP + 0.5 -- sidewalks, shop floors, the square, the promenade and the pier
Town.FLOOR = FLOOR
local HALF = Island.ROAD_HALF
local WALK = 10 -- the sidewalks' width
local FRONT = HALF + WALK + 1 -- the shops' glass, this far from the road's middle
local DEPTH = Interiors.DEPTH
local LANE = 10 -- Harbour Lane's half width (from the road down to the pier)
local SQUARE = 48 -- the square's half length along the road
local PROM0, PROM1 = 130, Island.PIER_N -- the promenade, out from the road's middle
local PIER_W = 12 -- the pier's half width
local PIER_END = 320 -- where its T-head starts (out from the road's middle)
local HEAD_W, HEAD_D = 64, 26 -- the T-head's half length and its depth
Town.PIER_END, Town.HEAD_D = PIER_END, HEAD_D
Town.RAMP = 22 -- (= -shared/Sunbird.RAMP_Z: tests/island checks)

-- ---- The town's frame ---------------------------------------------------------------------------

-- World x, z at (s, n), and the road's along and out directions there.
local function at(s: number, n: number): (number, number, number, number, number, number)
	local x, z, _, tx, tz, nx, nz = Island.alongRoad(s, n)
	return x, z, tx, tz, nx, nz
end
Town.at = at

-- The yaw for a frame whose +z (a shop's inside, the pier's outward run) points along (dx, dz).
local function yawOf(dx: number, dz: number): number
	return math.atan2(dx, dz)
end

-- ---- The shops ----------------------------------------------------------------------------------

export type Shop = { s: number, side: number, w: number, kind: string, name: string, wall: string, trim: string, roof: string, stripe: { string }, sign: string, tc: string, font: string, extra: string? }

-- side -1: inland of the road (its front faces the sea); 1: the sea side (front faces inland).
Town.SHOPS = {
	{ s = -144, side = -1, w = 28, kind = "surf", name = "BIG KAHUNA SURF CO.", wall = "#8fd3e8", trim = "#ffffff", roof = "#1f6f8b", stripe = { "#0097a7", "#ffffff" }, sign = "#0b4f6c", tc = "#ffd54f", font = "LuckiestGuy", extra = "boards" },
	{ s = -108, side = -1, w = 26, kind = "juice", name = "MANGO TANGO SMOOTHIES", wall = "#ffe082", trim = "#ffffff", roof = "#e8743b", stripe = { "#ff9800", "#fff3d6" }, sign = "#2e7d32", tc = "#ffe082", font = "LuckiestGuy", extra = "mango" },
	{ s = -72, side = -1, w = 26, kind = "deli", name = "COCONUT CORNER", wall = "#b9e4c9", trim = "#ffffff", roof = "#5b8c5a", stripe = { "#43a047", "#fff8e7" }, sign = "#5d4037", tc = "#fff3d6", font = "LuckiestGuy", extra = "fruit" },
	{ s = -36, side = -1, w = 26, kind = "souvenir", name = "SHELL SHACK", wall = "#f8bbd0", trim = "#ffffff", roof = "#7e57c2", stripe = { "#ec407a", "#ffffff" }, sign = "#ffffff", tc = "#c2185b", font = "LuckiestGuy", extra = "chimes" },
	{ s = 0, side = -1, w = 28, kind = "rentals", name = "ISLAND RENTALS", wall = "#ffcc80", trim = "#ffffff", roof = "#bf5b2c", stripe = { "#ef6c00", "#fff3e0" }, sign = "#1d3346", tc = "#ffb74d", font = "LuckiestGuy" },
	{ s = 36, side = -1, w = 26, kind = "bistro", name = "SUNNY SIDE CAFE", wall = "#fff59d", trim = "#ffffff", roof = "#2f7d8c", stripe = { "#fdd835", "#ffffff" }, sign = "#2f7d8c", tc = "#fff59d", font = "LuckiestGuy", extra = "tables" },
	{ s = 72, side = -1, w = 26, kind = "post", name = "PORT SOL POST", wall = "#bbdefb", trim = "#ffffff", roof = "#c62828", stripe = { "#c62828", "#ffffff" }, sign = "#c62828", tc = "#ffffff", font = "LuckiestGuy", extra = "postbox" },
	{ s = 108, side = -1, w = 26, kind = "books", name = "TIKI BOOKS", wall = "#d7ccc8", trim = "#ffffff", roof = "#4e7d3a", stripe = { "#6d4c41", "#f3e3c2" }, sign = "#4e342e", tc = "#ffe0b2", font = "LuckiestGuy" },
	{ s = 144, side = -1, w = 28, kind = "boutique", name = "HULA HATS", wall = "#e1bee7", trim = "#ffffff", roof = "#00897b", stripe = { "#8e24aa", "#ffffff" }, sign = "#ffffff", tc = "#6a1b9a", font = "LuckiestGuy" },
	{ s = -144, side = 1, w = 28, kind = "tackle", name = "REEL DEAL BAIT AND TACKLE", wall = "#c5e1a5", trim = "#ffffff", roof = "#33691e", stripe = { "#2e7d32", "#f1f8e9" }, sign = "#1b3a1d", tc = "#c5e1a5", font = "LuckiestGuy", extra = "nets" },
	{ s = -108, side = 1, w = 26, kind = "florist", name = "HIBISCUS FLOWERS", wall = "#ffccbc", trim = "#ffffff", roof = "#ad1457", stripe = { "#e91e63", "#ffffff" }, sign = "#ffffff", tc = "#ad1457", font = "LuckiestGuy", extra = "flowers" },
	{ s = -72, side = 1, w = 26, kind = "tea", name = "TRADE WINDS TEA", wall = "#b2dfdb", trim = "#ffffff", roof = "#8d4b2a", stripe = { "#00796b", "#e0f2f1" }, sign = "#004d40", tc = "#b2dfdb", font = "LuckiestGuy" },
	{ s = 72, side = 1, w = 28, kind = "chowder", name = "THE SALTY PELICAN", wall = "#90caf9", trim = "#ffffff", roof = "#b3261e", stripe = { "#1565c0", "#ffffff" }, sign = "#f4f1ea", tc = "#1565c0", font = "LuckiestGuy", extra = "pelican" },
	{ s = 108, side = 1, w = 26, kind = "burgers", name = "SURF AND TURF GRILL", wall = "#ffab91", trim = "#ffffff", roof = "#37474f", stripe = { "#d84315", "#fff3e0" }, sign = "#263238", tc = "#ffab91", font = "LuckiestGuy" },
	{ s = 144, side = 1, w = 26, kind = "gallery", name = "LAGOON GALLERY", wall = "#fff8e1", trim = "#5d8aa8", roof = "#5d8aa8", stripe = { "#5d8aa8", "#ffffff" }, sign = "#ffffff", tc = "#2c5d7c", font = "LuckiestGuy" },
} :: { Shop }

-- A shop's frame: its glass's middle on the sidewalk (y = the floor) and the yaw whose +z points
-- in from the glass.
local function shopFrame(shop: Shop): (number, number, number)
	local x, z, _, _, nx, nz = at(shop.s, shop.side * FRONT)
	-- (Inland shops look out toward the sea: their inside runs inland, -n.)
	return x, z, yawOf(nx * shop.side, nz * shop.side)
end
Town.shopFrame = shopFrame

-- client/Interiors' units: one per shop.
function Town.units(): { { [string]: any } }
	local out = {}
	for i, shop in Town.SHOPS do
		local x, z, yaw = shopFrame(shop)
		table.insert(out, { x = x, y = FLOOR, z = z, yaw = yaw, w = shop.w - 2, kind = shop.kind, seed = 91000 + i * 37, name = shop.name, city = true })
	end
	return out
end

-- Each shop's name on its surfboard: the name, what it sells under it, the symbol at its ends.
Town.SIGNS = {
	["BIG KAHUNA SURF CO."] = { "BIG KAHUNA", "SURF CO.", "surf" },
	["MANGO TANGO SMOOTHIES"] = { "MANGO TANGO", "SMOOTHIES", "juice" },
	["COCONUT CORNER"] = { "COCONUT CORNER", nil, "sun" },
	["SHELL SHACK"] = { "SHELL SHACK", nil, "souvenir" },
	["ISLAND RENTALS"] = { "ISLAND", "RENTALS", "rentals" },
	["SUNNY SIDE CAFE"] = { "SUNNY SIDE", "CAFE", "sun" },
	["PORT SOL POST"] = { "PORT SOL", "POST", "post" },
	["TIKI BOOKS"] = { "TIKI BOOKS", nil, "books" },
	["HULA HATS"] = { "HULA HATS", nil, "lotus" },
	["REEL DEAL BAIT AND TACKLE"] = { "REEL DEAL", "BAIT AND TACKLE", "tackle" },
	["HIBISCUS FLOWERS"] = { "HIBISCUS", "FLOWERS", "lotus" },
	["TRADE WINDS TEA"] = { "TRADE WINDS", "TEA", "tea" },
	["THE SALTY PELICAN"] = { "THE SALTY PELICAN", nil, "chowder" },
	["SURF AND TURF GRILL"] = { "SURF AND TURF", "GRILL", "burgers" },
	["LAGOON GALLERY"] = { "LAGOON", "GALLERY", "gallery" },
} :: { [string]: any }

local H1 = 16.4 -- the shop floor's storey (the room is 15.6 high, the upper floor's slab over it)
local H2 = 12 -- the upper storey
local EAVE = H1 + H2
local PITCH = 0.5

-- One clapboard shop house, in its own frame (a across, -W/2..W/2; b in from the glass; y up from
-- the sidewalk). The room inside (W - 2 wide) is shared/Interiors'.
local function shopHouse(out: { Piece }, shop: Shop, seed: number)
	local W = shop.w
	local D = DEPTH
	local wall, trim, roof = shop.wall, shop.trim, shop.roof
	local function put(n: string, s: string, a: number, y: number, b: number, w: number, h: number, d: number, c: string, m: string?, extra: { [string]: any }?): Piece
		return Kit.box(out, n, s, a, y, b, w, h, d, c, m, extra)
	end
	-- Side and back walls, the full height (painted planks).
	for _, sx in { -1, 1 } do
		put("ShopWall", "Block", sx * (W / 2 + 0.4), EAVE / 2, D / 2 + 0.2, 0.8, EAVE, D + 1.2, wall, "WoodPlanks", { lod = "both", solid = true })
		-- Corner boards.
		put("CornerBoard", "Block", sx * (W / 2 + 0.85), EAVE / 2, -0.15, 0.3, EAVE, 0.9, trim, "Wood", { lod = "near" })
		put("CornerBoard", "Block", sx * (W / 2 + 0.85), EAVE / 2, D + 0.6, 0.3, EAVE, 0.9, trim, "Wood", { lod = "near" })
	end
	put("ShopBack", "Block", 0, H1 / 2, D + 0.4, W + 1.6, H1, 0.8, wall, "WoodPlanks", { lod = "both", solid = true })
	-- The upper storey behind its front: one block, whose rooms client/WindowRooms cuts in behind
	-- the windows, front and back (nobody can go up there).
	put("UpperFloor", "Block", 0, (H1 + EAVE) / 2, (0.2 + D + 0.8) / 2, W, H2, D + 0.6, wall, "WoodPlanks", { lod = "both", solid = true })
	-- The shop floor's front: pilasters, a riser under each window, the glass (a mullion in each),
	-- the open doorway with its frame and transom, the fascia band carrying the sign.
	for _, sx in { -1, 1 } do
		put("Pilaster", "Block", sx * (W / 2 - 0.7), H1 / 2, -0.3, 1.4, H1, 1, trim, "Wood", { lod = "both", solid = true })
		local g0, g1 = 3.4, W / 2 - 1.4
		local gw = g1 - g0
		local ga = sx * (g0 + g1) / 2
		put("Riser", "Block", ga, 1.1, -0.2, gw, 2.2, 0.6, trim, "Wood", { lod = "near", solid = true })
		put("ShopGlass", "Block", ga, 2.2 + 5, -0.1, gw, 10, 0.3, "#a9d7e6", "Glass", { lod = "both", t = 0.55, solid = true })
		put("Mullion", "Block", ga, 7.2, -0.25, 0.35, 10, 0.4, trim, "Wood", { lod = "near" })
		put("GlassHead", "Block", ga, 12.35, -0.3, gw, 0.5, 0.6, trim, "Wood", { lod = "near" })
		put("DoorPost", "Block", sx * 3.2, 6, -0.3, 0.5, 12, 0.8, trim, "Wood", { lod = "near" })
	end
	put("Transom", "Block", 0, 11.2, -0.1, 6, 2, 0.3, "#a9d7e6", "Glass", { lod = "near", t = 0.5 })
	put("DoorHead", "Block", 0, 12.35, -0.3, 6.9, 0.5, 0.6, trim, "Wood", { lod = "near" })
	put("Fascia", "Block", 0, (12.6 + H1 - 0.05) / 2, -0.35, W - 0.1, H1 - 12.65, 0.8, wall, "WoodPlanks", { lod = "both", solid = true })
	local words = Town.SIGNS[shop.name] or { shop.name }
	ShopSigns.onto(out, ShopSigns.town("surf", { name = words[1], sub = words[2], icon = words[3], w = W - 2, h = 3, bg = shop.sign, tc = shop.tc }), 0, 14.25, -0.75)
	-- The striped awning over each window, sloping out over the sidewalk, a scalloped valance.
	local stripes = shop.stripe
	for _, sx in { -1, 1 } do
		local g0, g1 = 3.6, W / 2 - 1.2
		local n = math.max(3, math.floor((g1 - g0) / 1.6))
		local sw2 = (g1 - g0) / n
		for k = 0, n - 1 do
			local a = sx * (g0 + (k + 0.5) * sw2)
			local c = stripes[k % 2 + 1]
			-- (The odd stripes a touch thicker, so neighbours never share a face and flicker.)
			local odd = k % 2 == 1
			put("Awning", "Block", a, 11.45, -2.55, if odd then sw2 else sw2 + 0.04, if odd then 0.24 else 0.2, 5.3, c, "Fabric", { lod = if odd then "near" else "both", rx = -0.31 })
			put("Valance", "Block", a, 9.95, -5.05, if odd then sw2 else sw2 + 0.04, 0.8, if odd then 0.16 else 0.12, c, "Fabric", { lod = "fine" })
		end
		put("AwningArm", "Block", sx * (g1 - 0.2), 11.2, -2.6, 0.15, 0.15, 5.4, "#3a3a3a", "Metal", { lod = "fine", rx = 0.18 })
	end
	-- The upper storey's front: a wall with shuttered windows (a planter of flowers under each), a
	-- balcony across it on brackets, a railing with turned balusters.
	local nw = if W >= 28 then 3 else 2
	local winW, sill, head = 4.2, H1 + 2.6, H1 + 9
	local span = W / nw
	put("UpperBand", "Block", 0, (H1 + sill) / 2, -0.2, W, sill - H1, 0.8, wall, "WoodPlanks", { lod = "both", solid = true })
	put("UpperHead", "Block", 0, (head + EAVE) / 2, -0.2, W, EAVE - head, 0.8, wall, "WoodPlanks", { lod = "both", solid = true })
	local cols = { "#2f7d8c", "#3f6fb5", "#2e7d32", "#c0563b", "#6a4fa3" }
	local shutter = cols[seed % #cols + 1]
	for i = 0, nw - 1 do
		local a = -W / 2 + (i + 0.5) * span
		put("UpperGlass", "Block", a, (sill + head) / 2, -0.33, winW, head - sill, 0.3, "#5f8fa8", "Glass", { lod = "both", t = 0.15, room = "home" })
		put("WinFrame", "Block", a, (sill + head) / 2, -0.25, winW + 0.6, head - sill + 0.6, 0.2, trim, "Wood", { lod = "near" })
		put("WinBar", "Block", a, (sill + head) / 2, -0.5, 0.25, head - sill, 0.2, trim, "Wood", { lod = "fine" })
		put("WinBar", "Block", a, (sill + head) / 2 + 0.6, -0.5, winW, 0.25, 0.2, trim, "Wood", { lod = "fine" })
		for _, e in { -1, 1 } do
			put("Shutter", "Block", a + e * (winW / 2 + 1.25), (sill + head) / 2, -0.45, 2.1, head - sill, 0.25, shutter, "WoodPlanks", { lod = "near" })
		end
		put("FlowerBox", "Block", a, sill - 0.55, -0.85, winW + 0.4, 1, 1, "#8d6e63", "WoodPlanks", { lod = "near" })
		for f = 0, 3 do
			local bloom = ({ "#e53975", "#ff8a3d", "#f9d649", "#c04ad6", "#ff5252" })[(seed + i + f) % 5 + 1]
			put("Bloom", "Ball", a - 1.5 + f, sill + 0.15, -0.85, 0.75, 0.75, 0.75, bloom, "SmoothPlastic", { lod = "fine" })
		end
	end
	-- Wall between and beside the windows.
	for i = 0, nw do
		local a0 = if i == 0 then -W / 2 else -W / 2 + (i - 0.5) * span + winW / 2 + 0.3
		local a1 = if i == nw then W / 2 else -W / 2 + (i + 0.5) * span - winW / 2 - 0.3
		if a1 > a0 then
			put("UpperWall", "Block", (a0 + a1) / 2, (sill + head) / 2, -0.2, a1 - a0, head - sill, 0.8, wall, "WoodPlanks", { lod = "both", solid = true })
		end
	end
	put("Balcony", "Block", 0, H1 - 0.25, -2.3, W - 1, 0.6, 4.6, "#a77b4f", "WoodPlanks", { lod = "both", solid = true })
	put("BalconyRail", "Block", 0, H1 + 3.2, -4.45, W - 1, 0.3, 0.3, trim, "Wood", { lod = "near", solid = true })
	put("BalconyRail", "Block", 0, H1 + 0.6, -4.45, W - 1, 0.25, 0.25, trim, "Wood", { lod = "fine" })
	for _, sx in { -1, 1 } do
		put("BalconyRail", "Block", sx * (W / 2 - 0.65), H1 + 3.2, -2.3, 0.3, 0.3, 4.3, trim, "Wood", { lod = "near" })
		put("BalconyPost", "Block", sx * (W / 2 - 0.65), H1 + 1.6, -4.45, 0.45, 3.2, 0.45, trim, "Wood", { lod = "near" })
	end
	local nb = math.floor((W - 2) / 1.3)
	for k = 1, nb - 1 do
		put("Baluster", "Block", -W / 2 + 0.5 + k * (W - 1) / nb, H1 + 1.9, -4.45, 0.22, 2.6, 0.22, trim, "Wood", { lod = "fine" })
	end
	for _, a in { -W / 2 + 2.5, W / 2 - 2.5 } do
		Kit.span(out, "BalconyBrace", "Block", { a, H1 - 3.5, -0.3 }, { a, H1 - 0.6, -3.6 }, 0.4, 0.4, trim, "Wood", { lod = "near" })
	end
	-- The roof: two tin slopes over a ridge running front to back, gables in front and behind
	-- (a round vent in each), a ridge cap.
	local over = 1.2
	local run = W / 2 + over
	local rise = (W / 2 + 0.8) * math.tan(PITCH)
	local top = EAVE + rise
	for _, sx in { -1, 1 } do
		local len = run / math.cos(PITCH)
		put("Roof", "Block", sx * run / 2, top - run * math.tan(PITCH) / 2 + 0.25, D / 2, len + 0.3, 0.5, D + 3.2, roof, "CorrugatedPlate", { lod = "both", rz = -sx * PITCH, solid = true })
		put("Gable", "Wedge", sx * -(W / 4 + 0.2), EAVE + rise / 2, -0.2, 0.8, rise, W / 2 + 0.4, wall, "WoodPlanks", { lod = "both", ry = sx * HALF_PI })
		put("Gable", "Wedge", sx * -(W / 4 + 0.2), EAVE + rise / 2, D + 0.4, 0.8, rise, W / 2 + 0.4, wall, "WoodPlanks", { lod = "near", ry = sx * HALF_PI })
		put("Fascia", "Block", sx * run / 2, top - run * math.tan(PITCH) / 2 - 0.25, -1.4, len + 0.3, 0.6, 0.3, trim, "Wood", { lod = "near", rz = -sx * PITCH })
	end
	put("RidgeCap", "Block", 0, top + 0.45, D / 2, 0.9, 0.4, D + 3.4, roof, "Metal", { lod = "near" })
	put("GableVent", "Cylinder", 0, EAVE + rise * 0.42, -0.65, 0.2, 2.4, 2.4, trim, "Wood", { lod = "near", ry = HALF_PI })
	put("GableVentIn", "Cylinder", 0, EAVE + rise * 0.42, -0.72, 0.2, 1.8, 1.8, "#3d4a52", "Wood", { lod = "fine", ry = HALF_PI })
	-- Two windows in the back of the upper storey.
	for _, a in { -W / 4, W / 4 } do
		put("BackGlass", "Block", a, H1 + 5.5, D + 0.93, 3.6, 5.2, 0.2, "#5f8fa8", "Glass", { lod = "near", t = 0.15, room = "home" })
		put("BackFrame", "Block", a, H1 + 5.5, D + 0.9, 4.2, 5.8, 0.1, trim, "Wood", { lod = "near" })
	end
	-- The sides and the back, seen from the pier and the back lanes: a stone foot, a band between the
	-- storeys, shuttered windows upstairs, a downpipe, and the shop's back door with its lamp, step and
	-- bins.
	for _, sx in { -1, 1 } do
		local face = W / 2 + 0.8
		put("SideFoot", "Block", sx * (face + 0.08), 0.7, D / 2 + 0.2, 0.3, 1.4, D + 0.6, "#b9b0a0", "Limestone", { lod = "near" })
		put("SideBand", "Block", sx * (face + 0.05), H1 - 0.3, D / 2 + 0.2, 0.2, 0.7, D + 0.5, trim, "Wood", { lod = "near" })
		for _, b in { D * 0.27, D * 0.73 } do
			local y = H1 + 5.8
			put("SideGlass", "Block", sx * (face + 0.1), y, b, 0.2, 5.4, 3.4, "#5f8fa8", "Glass", { lod = "near", t = 0.15 })
			put("SideFrame", "Block", sx * (face + 0.05), y, b, 0.14, 6, 4, trim, "Wood", { lod = "near" })
			put("SideBar", "Block", sx * (face + 0.2), y + 0.5, b, 0.14, 0.22, 3.4, trim, "Wood", { lod = "fine" })
			put("SideBar", "Block", sx * (face + 0.21), y, b, 0.14, 5.4, 0.22, trim, "Wood", { lod = "fine" })
			put("SideSill", "Block", sx * (face + 0.3), y - 3.15, b, 0.6, 0.3, 4.4, trim, "Wood", { lod = "near" })
			for _, e in { -1, 1 } do
				put("SideShutter", "Block", sx * (face + 0.14), y, b + e * 2.85, 0.24, 5.7, 1.5, shutter, "WoodPlanks", { lod = "near" })
			end
		end
	end
	Kit.post(out, "Downpipe", W / 2 + 1.05, 0.3, D - 1.2, EAVE - 0.6, 0.4, "#8f979d", "Metal", { lod = "near" })
	local back = D + 0.8
	put("BackFoot", "Block", 0, 0.7, back + 0.08, W + 1.4, 1.4, 0.3, "#b9b0a0", "Limestone", { lod = "near" })
	put("BackBand", "Block", 0, H1 - 0.3, back + 0.05, W + 1.2, 0.7, 0.2, trim, "Wood", { lod = "near" })
	put("BackStep", "Block", 0, 0.35, back + 1.1, 5.4, 0.7, 2.2, "#a9a08f", "Concrete", { lod = "near", solid = true })
	put("BackDoor", "Block", 0, 4.6, back + 0.2, 3.6, 7.8, 0.35, shutter, "WoodPlanks", { lod = "near" })
	put("BackDoorFrame", "Block", 0, 4.8, back + 0.1, 4.4, 8.6, 0.3, trim, "Wood", { lod = "near" })
	put("BackKnob", "Ball", 1.35, 4.4, back + 0.48, 0.36, 0.36, 0.36, "#d4a72c", "Metal", { lod = "fine" })
	put("BackLampCap", "Cylinder", 0, 10.35, back + 0.55, 0.25, 1.3, 1.3, "#3a4046", "Metal", { lod = "near", rz = HALF_PI })
	for _, a in { -W / 4, W / 4 } do
		put("BackSill", "Block", a, H1 + 2.45, back + 0.35, 4.6, 0.3, 0.6, trim, "Wood", { lod = "near" })
	end
	put("BackLamp", "Ball", 0, 9.9, back + 0.55, 0.8, 0.8, 0.8, "#fff1c9", "Neon", { lod = "near", lamp = "#ffd27a" })
	for k = 0, 1 do
		Kit.post(out, "BackBin", -W / 2 + 2.6 + k * 2.4, 0, back + 1.5, 2.6, 1.8, if k == 0 then "#3f6b52" else "#4d6b8a", "Metal", { lod = "near", solid = true })
		Kit.post(out, "BackBinLid", -W / 2 + 2.6 + k * 2.4, 2.6, back + 1.5, 0.25, 2, "#2f3a40", "Metal", { lod = "near" })
	end
	-- Each shop's own touch out front or on top.
	local x = shop.extra
	if x == "mango" then
		-- The giant mango on the roof, on a little stand, a leaf on its stalk.
		local my = top + 4.6
		Kit.post(out, "MangoStand", 0, top - 0.4, 6, 2.6, 0.6, "#5d4037", "Wood", { lod = "near" })
		put("Mango", "Ball", 0, my, 6, 7, 7, 7, "#ffb300", "SmoothPlastic", { lod = "both" })
		put("MangoBlush", "Ball", 0.9, my + 0.9, 4.9, 5.6, 5.6, 5.6, "#ff7a1a", "SmoothPlastic", { lod = "near" })
		Kit.post(out, "MangoStalk", 0, my + 3.2, 6, 1.4, 0.4, "#5d4037", "Wood", { lod = "near" })
		Kit.blade(out, "MangoLeaf", { 0, my + 4.2, 6 }, { 2.6, my + 5.2, 6.6 }, 1.4, 0, 0, "#43a047", "Grass", { lod = "near" })
	elseif x == "pelican" then
		-- The pelican on a piling by the door.
		local pa = W / 2 - 1.5
		Kit.post(out, "Piling", pa, 0, -6.5, 4.4, 1.6, "#8a6a48", "Wood", { lod = "near", solid = true })
		put("PelicanBody", "Ball", pa, 5.6, -6.5, 2.4, 2.4, 2.4, "#f4f1ea", "SmoothPlastic", { lod = "near" })
		put("PelicanNeck", "Cylinder", pa, 7.3, -6.9, 1.8, 0.7, 0.7, "#f4f1ea", "SmoothPlastic", { lod = "near", rz = HALF_PI })
		put("PelicanHead", "Ball", pa, 8.3, -7, 1, 1, 1, "#f4f1ea", "SmoothPlastic", { lod = "near" })
		put("PelicanBeak", "Block", pa, 8.05, -8.2, 0.5, 0.45, 2.4, "#ffb300", "SmoothPlastic", { lod = "near" })
		put("PelicanPouch", "Wedge", pa, 7.65, -8, 0.45, 0.5, 2, "#f2c14e", "SmoothPlastic", { lod = "fine", rx = math.pi })
		for _, e in { -1, 1 } do
			put("PelicanWing", "Block", pa + e * 1.15, 5.7, -6.3, 0.3, 1.4, 2.4, "#cfd8dc", "SmoothPlastic", { lod = "fine" })
		end
	elseif x == "boards" then
		-- Surfboards stood against the front beside the door.
		for k = 0, 2 do
			local a = W / 2 - 3 - k * 2.2
			local c = ({ "#ff7043", "#29b6f6", "#ffca28" })[k + 1]
			put("Surfboard", "Block", a, 3.9, -1.2, 1.8, 6.2, 0.3, c, "SmoothPlastic", { lod = "near", rx = 0.12 })
			put("SurfboardNose", "Cylinder", a, 7.2, -0.8, 0.3, 1.8, 1.8, c, "SmoothPlastic", { lod = "fine", ry = HALF_PI, rx = 0.12 })
		end
	elseif x == "fruit" then
		-- Crates of fruit out under the awning.
		for k = 0, 2 do
			local a = W / 2 - 3.5 - k * 3.2
			put("FruitCrate", "Block", a, 1.3, -2.2, 2.8, 1.6, 2, "#b08a5a", "WoodPlanks", { lod = "near", solid = true })
			put("FruitPile", "Block", a, 2.25, -2.2, 2.5, 0.4, 1.7, ({ "#ff9800", "#fdd835", "#e53935" })[k + 1], "SmoothPlastic", { lod = "near" })
			for f = 0, 2 do
				put("Fruit", "Ball", a - 0.8 + f * 0.8, 2.75, -2.2, 0.8, 0.8, 0.8, ({ "#ff9800", "#fdd835", "#e53935" })[k + 1], "SmoothPlastic", { lod = "fine" })
			end
			Kit.post(out, "CrateLegs", a, 0, -2.2, 0.5, 2.4, "#6b4a2c", "Wood", { lod = "fine" })
		end
	elseif x == "chimes" then
		-- Shell wind chimes hung from the awning's arm.
		-- (A bar for the cords, on an arm out from the wall.)
		put("ChimeArm", "Block", -W / 2 + 4.05, 10.35, -2.2, 0.2, 0.2, 4.6, "#6b4a2c", "Wood", { lod = "fine" })
		put("ChimeBar", "Block", -W / 2 + 4.05, 10.35, -4.4, 2.8, 0.2, 0.2, "#6b4a2c", "Wood", { lod = "fine" })
		for k = 0, 3 do
			local a = -W / 2 + 3 + k * 0.7
			put("ChimeCord", "Block", a, 9.4, -4.4, 0.06, 1.6, 0.06, "#f4f1ea", "SmoothPlastic", { lod = "fine" })
			put("ChimeShell", "Ball", a, 8.5, -4.4, 0.5, 0.5, 0.5, ({ "#f6d7c3", "#f7c6d9", "#fff3e0" })[k % 3 + 1], "SmoothPlastic", { lod = "fine" })
		end
	elseif x == "tables" then
		-- Café tables with umbrellas out on the sidewalk.
		for _, a in { -W / 2 + 3, W / 2 - 3 } do
			Kit.post(out, "CafeTableLeg", a, 0, -6.4, 2.6, 0.3, "#3a3a3a", "Metal", { lod = "near" })
			put("CafeTable", "Cylinder", a, 2.7, -6.4, 0.2, 3, 3, "#f4f1ea", "SmoothPlastic", { lod = "near", rz = HALF_PI, solid = true })
			for _, e in { -1, 1 } do
				put("CafeChair", "Block", a + e * 2.2, 1.5, -6.4, 1.5, 0.25, 1.5, "#2f7d8c", "SmoothPlastic", { lod = "near" })
				put("CafeChairBack", "Block", a + e * 2.9, 2.5, -6.4, 0.2, 1.8, 1.5, "#2f7d8c", "SmoothPlastic", { lod = "fine" })
				for _, f in { -0.6, 0.6 } do
					for _, g in { -0.6, 0.6 } do
						Kit.post(out, "CafeChairLeg", a + e * 2.2 + f, 0, -6.4 + g, 1.4, 0.15, "#3a3a3a", "Metal", { lod = "fine" })
					end
				end
			end
		end
	elseif x == "postbox" then
		local a = W / 2 - 2.6
		put("PostBox", "Block", a, 2.2, -2.6, 1.8, 4.4, 1.8, "#c62828", "Metal", { lod = "near", solid = true })
		put("PostBoxTop", "Cylinder", a, 4.6, -2.6, 1.8, 1.8, 1.8, "#c62828", "Metal", { lod = "near" })
		put("PostSlot", "Block", a, 3.4, -3.55, 1.1, 0.22, 0.1, "#212121", "Metal", { lod = "fine" })
	elseif x == "nets" then
		-- A net hung on the front with floats, a lobster pot and buoys by the door.
		put("FrontNet", "Block", -W / 2 + 4.5, 7, -0.6, 5.5, 3.4, 0.1, "#6f9a7a", "Fabric", { lod = "near" })
		for k = 0, 2 do
			put("NetFloat", "Ball", -W / 2 + 2.5 + k * 2, 8.9, -0.75, 0.7, 0.7, 0.7, if k % 2 == 0 then "#f28c28" else "#f6c445", "SmoothPlastic", { lod = "fine" })
		end
		put("LobsterPot", "Block", W / 2 - 3, 1, -2.6, 2.6, 2, 1.8, "#a1887f", "WoodPlanks", { lod = "near", solid = true })
	elseif x == "flowers" then
		for k = 0, 2 do
			local a = W / 2 - 3 - k * 2.6
			Kit.post(out, "FlowerBucket", a, 0, -2.2, 1.6, 1.8, "#9e9e9e", "Metal", { lod = "near" })
			for f = 0, 3 do
				put("Bloom", "Ball", a - 0.5 + (f % 2), 2.1 + math.floor(f / 2) * 0.4, -2.2 + (f - 1.5) * 0.3, 0.8, 0.8, 0.8, ({ "#e53975", "#ff8a3d", "#f9d649", "#ffffff" })[(k + f) % 4 + 1], "SmoothPlastic", { lod = "fine" })
			end
		end
	end
end
Town.shopHouse = shopHouse

-- ---- Along the road: sidewalks, kerbs, lamps, palms ---------------------------------------------

-- A flat strip between n0 and n1 from s0 to s1, its top at `top`, `thick` deep, as 8-stud pieces in
-- a yaw-0 frame centred on (cx, cz). (Each piece a touch longer than its step: no gaps on bends.)
local function strip(out: { Piece }, cx: number, cz: number, s0: number, s1: number, n0: number, n1: number, top: number, thick: number, c: string, m: string, n: string, extra: { [string]: any }?)
	local steps = math.max(1, math.ceil((s1 - s0) / 8))
	local nm = (n0 + n1) / 2
	for k = 0, steps - 1 do
		local a = s0 + (s1 - s0) * k / steps
		local b = s0 + (s1 - s0) * (k + 1) / steps
		local ax, az = at(a, nm)
		local bx, bz = at(b, nm)
		local len = math.sqrt((bx - ax) ^ 2 + (bz - az) ^ 2)
		local p = Kit.box(out, n, "Block", (ax + bx) / 2 - cx, top - thick / 2, (az + bz) / 2 - cz, math.abs(n1 - n0), thick, len + 0.6, c, m, extra)
		p.ry = math.atan2(bx - ax, bz - az)
	end
end

local WALK_C = "#e2d8c3"
local KERB_C = "#c4baa6"

-- The road's sidewalk dressing from s0 to s1 (one spot's worth).
local function streetSpot(s0: number, s1: number): Spot
	local cs = (s0 + s1) / 2
	local cx, cz = at(cs, 0)
	return {
		x = cx,
		y = SINK,
		z = cz,
		yaw = 0,
		kind = "street",
		city = true,
		make = function()
			local out: { Piece } = {}
			for _, side in { -1, 1 } do
				-- (On the sea side the square's paving takes over between its ends; the lane crosses it.)
				local cuts: { { number } } = {}
				if side == 1 then
					table.insert(cuts, { -SQUARE, SQUARE })
				end
				local function pieces(a: number, b: number)
					if b - a < 0.5 then
						return
					end
					local n0, n1 = side * (HALF + 0.9), side * (HALF + WALK + 1)
					strip(out, cx, cz, a, b, math.min(n0, n1), math.max(n0, n1), FLOOR, 1.2, WALK_C, "Concrete", "Sidewalk", { lod = "both", solid = true })
					local k0, k1 = side * HALF, side * (HALF + 0.9)
					strip(out, cx, cz, a, b, math.min(k0, k1), math.max(k0, k1), FLOOR, 1.3, KERB_C, "Concrete", "Kerb", { lod = "near", solid = true })
				end
				local a = s0
				for _, cut in cuts do
					if cut[2] > s0 and cut[1] < s1 then
						pieces(a, math.max(s0, cut[1]))
						a = math.min(s1, cut[2])
					end
				end
				pieces(a, s1)
				-- Lamps every 24 studs at the kerb, a palm in a planter between each pair.
				local first = math.ceil(s0 / 24) * 24
				local ls = first
				while ls < s1 do
					local inSquare = side == 1 and math.abs(ls) < SQUARE
					-- (No lamp right in front of a shop's middle, where it would stand over its sign.)
					local overSign = false
					for _, shop in Town.SHOPS do
						if shop.side == side and math.abs(shop.s - ls) < 6 then
							overSign = true
						end
					end
					if not inSquare and math.abs(ls) <= 168 and not overSign then
						local lx, lz, _, _, nx, nz = at(ls, side * (HALF + 2))
						Kit.lamp(out, lx - cx, FLOOR, lz - cz, math.atan2(-nx * side, -nz * side))
						local px, pz = at(ls + 12, side * (HALF + 2.8))
						if math.abs(ls + 12) <= 160 and not (side == 1 and math.abs(ls + 12) < SQUARE + 2) then
							Kit.planter(out, px - cx, FLOOR, pz - cz, math.floor(ls / 24) + (if side > 0 then 1 else 0) + 40)
						end
					end
					ls += 24
				end
			end
			-- The zebra crossing at the square, across the road.
			if s0 <= 0 and s1 > 0 then
				local _, _, tx, tz = at(0, 0)
				for k = 0, 7 do
					local n = -HALF + 1.6 + k * ((HALF * 2 - 3.2) / 7)
					local zx, zz = at(SQUARE + 4, n)
					local p = Kit.box(out, "Zebra", "Block", zx - cx, ROAD_TOP + 0.03, zz - cz, 1.7, 0.06, 7, "#f2f2ee", "SmoothPlastic", { lod = "both" })
					p.ry = math.atan2(tx, tz)
					local zx2, zz2 = at(-SQUARE - 4, n)
					local q = Kit.box(out, "Zebra", "Block", zx2 - cx, ROAD_TOP + 0.03, zz2 - cz, 1.7, 0.06, 7, "#f2f2ee", "SmoothPlastic", { lod = "both" })
					q.ry = math.atan2(tx, tz)
				end
			end
			return out
		end,
	}
end

-- ---- The square, Harbour Lane and the promenade -------------------------------------------------

local function squarePieces(): { Piece }
	local out: { Piece } = {}
	local _, _, tx, tz, nx, nz = at(0, 0)
	-- (In this frame: (s, n) is at tx * s + nx * n, tz * s + nz * n: the square is short enough
	-- that the road's bend doesn't show.)
	local function sq(s: number, n: number): (number, number)
		return tx * s + nx * n, tz * s + nz * n
	end
	local alongY = math.atan2(tx, tz) -- a part's +z along the road
	local outY = math.atan2(nx, nz) -- ... out to sea
	local function slab(n: string, s0: number, s1: number, n0: number, n1: number, top: number, thick: number, c: string, m: string, extra: { [string]: any }?): Piece
		local u, v = sq((s0 + s1) / 2, (n0 + n1) / 2)
		local p = Kit.box(out, n, "Block", u, top - thick / 2, v, n1 - n0, thick, s1 - s0, c, m, extra)
		p.ry = alongY
		return p
	end
	-- The paving either side of the lane, a kerb along the road, a darker border.
	for _, side in { -1, 1 } do
		local s0, s1 = if side < 0 then -SQUARE else LANE, if side < 0 then -LANE else SQUARE
		slab("SquarePaving", s0, s1, HALF + 0.9, PROM0, FLOOR, 1.2, "#e8d8b8", "Cobblestone", { lod = "both", solid = true })
		slab("Kerb", s0, s1, HALF, HALF + 0.9, FLOOR, 1.3, KERB_C, "Concrete", { lod = "near", solid = true })
		slab("SquareBorder", s0, s1, PROM0 - 2, PROM0, FLOOR + 0.04, 0.1, "#b89f7a", "Cobblestone", { lod = "near" })
		-- The lane's low kerb on this side, and bollards along it.
		local ls = side * LANE
		slab("LaneKerb", math.min(ls, ls + side * 0.8), math.max(ls, ls + side * 0.8), HALF + 1, PROM0, FLOOR + 0.25, 0.4, "#d6ccb6", "Concrete", { lod = "near" })
		for k = 0, 8 do
			local n = HALF + 12 + k * 13
			local u, v = sq(side * (LANE + 0.4), n)
			Kit.post(out, "Bollard", u, FLOOR, v, 2.6, 0.8, "#2f4f4f", "Metal", { lod = "near", solid = true })
			Kit.box(out, "BollardCap", "Ball", u, FLOOR + 2.6, v, 0.9, 0.9, 0.9, "#c9a227", "Metal", { lod = "fine" })
		end
	end
	-- Harbour Lane: asphalt from the road to the pier, a ramp up the kerb at each end, a lamp each
	-- side at the top and bottom.
	slab("LaneAsphalt", -LANE, LANE, HALF - 0.5, PROM1, FLOOR, 1.2, "#4a4d52", "Asphalt", { lod = "both", solid = true, road = true })
	do
		local u, v = sq(0, HALF + 1)
		local ramp = Kit.box(out, "LaneRamp", "Wedge", u, ROAD_TOP + 0.25, v, LANE * 2, 0.5, 3, "#4a4d52", "Asphalt", { lod = "both", solid = true, road = true })
		ramp.ry = outY + math.pi
	end
	for _, side in { -1, 1 } do
		for _, n in { HALF + 4, PROM0 - 2 } do
			local u, v = sq(side * (LANE + 2.4), n)
			Kit.lamp(out, u, FLOOR, v, if side < 0 then alongY else alongY + math.pi)
		end
	end
	-- An arch over the lane's top: two posts, a board, PORT SOL HARBOUR, a lantern each end.
	do
		for _, side in { -1, 1 } do
			local u, v = sq(side * (LANE + 1.2), HALF + 8)
			Kit.post(out, "ArchPost", u, FLOOR, v, 16, 1.4, "#f4f1ea", "Wood", { lod = "both", solid = true })
			Kit.box(out, "ArchLantern", "Block", u, FLOOR + 16.6, v, 1.2, 1.4, 1.2, "#ffe7b0", "SmoothPlastic", { lod = "near", lamp = "#ffe7b0" })
		end
		local u, v = sq(0, HALF + 8)
		local b = Kit.box(out, "ArchBoard", "Block", u, FLOOR + 14, v, LANE * 2 + 2.4, 3, 0.5, "#1f6f8b", "Wood", { lod = "both", frameEnds = false })
		b.ry = outY
		b.text, b.tc, b.font, b.both = "PORT SOL HARBOUR", "#ffd54f", "LuckiestGuy", true
		local t = Kit.box(out, "ArchTrim", "Block", u, FLOOR + 15.8, v, LANE * 2 + 3.4, 0.6, 0.8, "#f4f1ea", "Wood", { lod = "near" })
		t.ry = outY
	end
	-- The turtle fountain (west half): a round stone basin, its water, a rock in the middle with a
	-- stone sea turtle on it spouting water, four jets round the rim.
	do
		local fs, fn = -30, 76
		local u, v = sq(fs, fn)
		Kit.box(out, "FountainBasin", "Cylinder", u, FLOOR + 1.1, v, 2.2, 26, 26, "#d9cdb4", "Slate", { lod = "both", solid = true, rz = HALF_PI })
		Kit.box(out, "FountainRim", "Cylinder", u, FLOOR + 2.3, v, 0.3, 26.6, 26.6, "#efe4cc", "Slate", { lod = "near", rz = HALF_PI })
		Kit.box(out, "FountainWater", "Cylinder", u, FLOOR + 2.35, v, 0.4, 23.4, 23.4, "#4fc3e8", "Glass", { lod = "both", rz = HALF_PI, t = 0.2 })
		Kit.box(out, "FountainRock", "Cylinder", u, FLOOR + 3, v, 3.6, 7, 7, "#8b8478", "Slate", { lod = "both", rz = HALF_PI })
		local ty = FLOOR + 4.8
		local tu, tv = sq(-1, 0)
		local face = math.atan2(-tu, -tv) -- the turtle faces along -s
		local fu, fv = math.sin(face), math.cos(face)
		local stone, dark = "#8fa37e", "#6f8360"
		Kit.box(out, "TurtleShell", "Cylinder", u, ty + 0.5, v, 1.6, 6.6, 6.6, stone, "Slate", { lod = "both", rz = HALF_PI })
		Kit.box(out, "TurtleShellTop", "Cylinder", u, ty + 1.5, v, 0.9, 5, 5, dark, "Slate", { lod = "near", rz = HALF_PI })
		Kit.box(out, "TurtleDome", "Ball", u, ty + 1.6, v, 3.6, 3.6, 3.6, stone, "Slate", { lod = "near" })
		for k = 0, 5 do
			local a = k / 6 * math.pi * 2
			Kit.box(out, "ShellPlate", "Cylinder", u + math.sin(a) * 1.9, ty + 2.05, v + math.cos(a) * 1.9, 0.2, 1.3, 1.3, dark, "Slate", { lod = "fine", rz = HALF_PI })
		end
		Kit.rod(out, "TurtleNeck", { u + fu * 2.6, ty + 0.6, v + fv * 2.6 }, { u + fu * 4, ty + 1.2, v + fv * 4 }, 1.2, stone, "Slate", { lod = "near" })
		Kit.box(out, "TurtleHead", "Ball", u + fu * 4.5, ty + 1.4, v + fv * 4.5, 1.8, 1.8, 1.8, stone, "Slate", { lod = "near" })
		local su, sv = fv, -fu
		for _, e in { -1, 1 } do
			Kit.box(out, "TurtleEye", "Ball", u + fu * 5.1 + su * e * 0.55, ty + 1.75, v + fv * 5.1 + sv * e * 0.55, 0.35, 0.35, 0.35, "#2b2b2b", "SmoothPlastic", { lod = "fine" })
			-- Front flippers swept back, back flippers small.
			Kit.blade(out, "TurtleFlipper", { u + fu * 1.8 + su * e * 2.8, ty + 0.4, v + fv * 1.8 + sv * e * 2.8 }, { u + fu * 0.4 + su * e * 5.4, ty - 0.1, v + fv * 0.4 + sv * e * 5.4 }, 1.6, 0, 0, stone, "Slate", { lod = "near" })
			Kit.blade(out, "TurtleFlipper", { u - fu * 2.2 + su * e * 2.2, ty + 0.3, v - fv * 2.2 + sv * e * 2.2 }, { u - fu * 3.6 + su * e * 3.2, ty, v - fv * 3.6 + sv * e * 3.2 }, 1.1, 0, 0, stone, "Slate", { lod = "near" })
		end
		-- Water from its mouth into the basin, and the rim's four jets.
		local spout = Kit.box(out, "Spout", "Block", u + fu * 5.4, ty + 1.2, v + fv * 5.4, 0.3, 0.3, 0.3, "#9fe3ff", "Glass", { lod = "near", t = 1 })
		spout.spray = { rate = 45, speed = 9, life = 0.9, size = 0.45, spread = 10 }
		spout.rx = -0.9
		spout.ry = face
		for k = 0, 3 do
			local a = k / 4 * math.pi * 2 + math.pi / 4
			local jet = Kit.box(out, "Jet", "Cylinder", u + math.sin(a) * 10.4, FLOOR + 2.6, v + math.cos(a) * 10.4, 0.4, 0.6, 0.6, "#b0b6bc", "Metal", { lod = "fine", rz = HALF_PI })
			jet.spray = { rate = 30, speed = 14, life = 1, size = 0.35, spread = 4 }
		end
		-- Benches round it, facing it.
		for k = 0, 3 do
			local a = k / 4 * math.pi * 2
			local bu, bv = u + math.sin(a) * 18, v + math.cos(a) * 18
			if math.abs(bu - u) < 30 then
				Kit.bench(out, bu, FLOOR, bv, math.atan2(u - bu, v - bv))
			end
		end
	end
	-- The bandstand (east half): a round stage with steps, eight white posts, a railing, a
	-- tiered roof with a finial, and the steel drum player.
	do
		local bs, bn = 29, 100
		local u, v = sq(bs, bn)
		local stage = FLOOR + 2.4
		Kit.box(out, "Stage", "Cylinder", u, FLOOR + 1.2, v, 2.4, 19, 19, "#f4f1ea", "Wood", { lod = "both", solid = true, rz = HALF_PI })
		Kit.box(out, "StageTop", "Cylinder", u, stage + 0.1, v, 0.2, 18.6, 18.6, "#a77b4f", "WoodPlanks", { lod = "near", rz = HALF_PI })
		Kit.box(out, "StageSkirt", "Cylinder", u, FLOOR + 1, v, 1.6, 19.4, 19.4, "#2f7d8c", "Wood", { lod = "near", rz = HALF_PI })
		-- Steps facing the lane (toward -s).
		local fu, fv = sq(-1, 0)
		for k = 0, 2 do
			local st = Kit.box(out, "StageStep", "Block", u + fu * (10 + k * 1.2), FLOOR + 0.4 + (2 - k) * 0.8 - 0.4, v + fv * (10 + k * 1.2), 6, 0.8 * (3 - k), 1.3, "#f4f1ea", "Wood", { lod = "near", solid = true })
			st.ry = alongY
			st.h, st.y = 0.8 * (3 - k), FLOOR + 0.4 * (3 - k)
		end
		local posts = 8
		for k = 0, posts - 1 do
			local a = (k + 0.5) / posts * math.pi * 2
			local pu, pv = u + math.sin(a) * 8.4, v + math.cos(a) * 8.4
			Kit.post(out, "BandPost", pu, stage, pv, 10, 0.8, "#f4f1ea", "Wood", { lod = "both", solid = true })
			local b = (k + 1.5) / posts * math.pi * 2
			local qu, qv = u + math.sin(b) * 8.4, v + math.cos(b) * 8.4
			-- (No railing across the steps.)
			local mid = (a + b) / 2
			local toSteps = math.abs(((mid - math.atan2(fu, fv)) + math.pi) % (2 * math.pi) - math.pi) < 0.45
			if not toSteps then
				Kit.span(out, "BandRail", "Block", { pu, stage + 3, pv }, { qu, stage + 3, qv }, 0.35, 0.35, "#f4f1ea", "Wood", { lod = "near", solid = true })
				Kit.span(out, "BandRail", "Block", { pu, stage + 1, pv }, { qu, stage + 1, qv }, 0.25, 0.25, "#f4f1ea", "Wood", { lod = "fine" })
			end
			Kit.span(out, "BandBeam", "Block", { pu, stage + 10, pv }, { qu, stage + 10, qv }, 0.5, 0.6, "#f4f1ea", "Wood", { lod = "near" })
		end
		local ry = stage + 10.3
		for k, t in { { 22, 1 }, { 17, 1.2 }, { 12, 1.3 }, { 7, 1.3 }, { 3, 1.2 } } do
			Kit.box(out, "BandRoof", "Cylinder", u, ry + t[2] / 2, v, t[2], t[1], t[1], if k % 2 == 1 then "#2f7d8c" else "#f4f1ea", "CorrugatedPlate", { lod = if k <= 3 then "both" else "near", rz = HALF_PI })
			ry += t[2]
		end
		Kit.post(out, "Finial", u, ry, v, 1.6, 0.3, "#c9a227", "Metal", { lod = "near" })
		Kit.box(out, "FinialBall", "Ball", u, ry + 1.8, v, 0.8, 0.8, 0.8, "#c9a227", "Metal", { lod = "fine" })
		-- The steel drum and its player.
		Kit.post(out, "DrumStand", u, stage, v + 1.2, 2.4, 0.2, "#3a3a3a", "Metal", { lod = "near" })
		Kit.box(out, "SteelDrum", "Cylinder", u, stage + 2.9, v + 1.2, 1.2, 2.4, 2.4, "#cfd6dc", "Metal", { lod = "near", rz = HALF_PI })
		Kit.box(out, "DrumFace", "Cylinder", u, stage + 3.52, v + 1.2, 0.05, 2.1, 2.1, "#a9b4bd", "Metal", { lod = "fine", rz = HALF_PI })
		local pu, pv = sq(0, -1)
		Kit.box(out, "Drummer", "Block", u - pu * 0.1 - pu * 0, stage, v - 0.3, 0, 0, 0, "#000000", nil, { who = "play", lod = "near", ry = math.atan2(-pu, -pv) })
	end
	-- The ice cream hut (east half, by the road): a round waffle-coloured hut, a serving hatch
	-- with a striped awning, a scoop roof (strawberry with drips) and a cherry on top, a menu board,
	-- a parasol table.
	do
		local hs, hn = 30, 46
		local u, v = sq(hs, hn)
		local face = math.atan2(-nx, -nz) -- the hatch looks at the road
		local fu, fv = math.sin(face), math.cos(face)
		Kit.box(out, "HutBody", "Cylinder", u, FLOOR + 4.5, v, 9, 11, 11, "#e0b070", "WoodPlanks", { lod = "both", solid = true, rz = HALF_PI })
		for k = 0, 3 do
			Kit.box(out, "WaffleBand", "Cylinder", u, FLOOR + 1.2 + k * 2.2, v, 0.25, 11.2, 11.2, "#b9844a", "WoodPlanks", { lod = "fine", rz = HALF_PI })
		end
		Kit.box(out, "Scoop", "Ball", u, FLOOR + 10.6, v, 12.4, 12.4, 12.4, "#f7a8c4", "SmoothPlastic", { lod = "both" })
		for k = 0, 7 do
			local a = k / 8 * math.pi * 2 + 0.2
			Kit.box(out, "Drip", "Ball", u + math.sin(a) * 5.4, FLOOR + 8.4 - (k % 3) * 0.5, v + math.cos(a) * 5.4, 1.6, 1.6, 1.6, "#f7a8c4", "SmoothPlastic", { lod = "near" })
		end
		for k = 0, 9 do
			local a = k * 2.39
			Kit.box(out, "Sprinkle", "Block", u + math.sin(a) * 4, FLOOR + 14 + (k % 3) * 0.6, v + math.cos(a) * 4, 0.25, 0.25, 0.9, ({ "#ffeb3b", "#4fc3f7", "#81c784", "#ffffff" })[k % 4 + 1], "SmoothPlastic", { lod = "fine", ry = a })
		end
		Kit.box(out, "Cherry", "Ball", u, FLOOR + 17.3, v, 2.2, 2.2, 2.2, "#d50000", "SmoothPlastic", { lod = "near" })
		Kit.span(out, "CherryStem", "Block", { u, FLOOR + 18.2, v }, { u + 0.6, FLOOR + 19.8, v + 0.3 }, 0.2, 0.2, "#5d4037", "Wood", { lod = "fine" })
		-- The hatch: a dark opening, a counter, a little awning, the server inside.
		local hu, hv = u + fu * 5.4, v + fv * 5.4
		Kit.box(out, "Hatch", "Block", hu, FLOOR + 4.8, hv, 4.6, 3.2, 0.3, "#3b2a1e", "SmoothPlastic", { lod = "both", ry = face })
		Kit.box(out, "HatchCounter", "Block", hu + fu * 0.5, FLOOR + 3.1, hv + fv * 0.5, 5.2, 0.3, 1.3, "#f4f1ea", "Wood", { lod = "near", ry = face })
		for k = 0, 3 do
			local su, sv = fv, -fu
			local o = -1.95 + k * 1.3
			Kit.box(out, "HatchAwning", "Block", hu + fu * 1.1 + su * o, FLOOR + 7.2, hv + fv * 1.1 + sv * o, 1.32, 0.15, 2.4, if k % 2 == 0 then "#f7a8c4" else "#ffffff", "Fabric", { lod = "near", ry = face, rx = -0.35 })
		end
		for k = 0, 2 do
			local su, sv = fv, -fu
			Kit.box(out, "Tub", "Cylinder", hu + fu * 0.5 + su * (-1.4 + k * 1.4), FLOOR + 3.5, hv + fv * 0.5 + sv * (-1.4 + k * 1.4), 0.5, 1, 1, ({ "#fff3c4", "#7b4a2a", "#f7a8c4" })[k + 1], "SmoothPlastic", { lod = "fine", rz = HALF_PI })
		end
		Kit.box(out, "Server", "Block", u + fu * 3.6, FLOOR, v + fv * 3.6, 0, 0, 0, "#000000", nil, { who = "staff", lod = "near", ry = face })
		Kit.box(out, "Customer", "Block", u + fu * 8.2, FLOOR, v + fv * 8.2, 0, 0, 0, "#000000", nil, { who = "shop", lod = "near", ry = face + math.pi })
		-- A giant cone sign on a post beside it, and its menu board.
		local su, sv = fv, -fu
		local cu, cv = u + su * 8, v + sv * 8
		Kit.post(out, "ConePost", cu, FLOOR, cv, 7, 0.5, "#f4f1ea", "Wood", { lod = "near", solid = true })
		for k = 0, 3 do
			Kit.box(out, "SignCone", "Cylinder", cu, FLOOR + 7.4 + k * 0.7, cv, 0.7, 0.8 + k * 0.6, 0.8 + k * 0.6, "#d9a45b", "WoodPlanks", { lod = "near", rz = HALF_PI })
		end
		Kit.box(out, "SignScoop", "Ball", cu, FLOOR + 11.4, cv, 3.2, 3.2, 3.2, "#fff3c4", "SmoothPlastic", { lod = "near" })
		local m = Kit.box(out, "IceMenu", "Block", hu + su * 4.2, FLOOR + 2.2, hv + sv * 4.2, 2.6, 3.2, 0.3, "#3b2a1e", "Wood", { lod = "near", ry = face + math.pi })
		m.text, m.tc, m.font = "SCOOPS", "#fff3c4", "LuckiestGuy"
		-- A parasol table for two.
		local tu, tv = u + fu * 9 - su * 7, v + fv * 9 - sv * 7
		Kit.post(out, "TableLeg", tu, FLOOR, tv, 2.6, 0.3, "#3a3a3a", "Metal", { lod = "near" })
		Kit.box(out, "IceTable", "Cylinder", tu, FLOOR + 2.7, tv, 0.2, 3, 3, "#f4f1ea", "SmoothPlastic", { lod = "near", rz = HALF_PI, solid = true })
		Kit.umbrella(out, tu, FLOOR, tv, face, 2)
	end
	-- Palms in big planters round the square's edges, a notice board by the road.
	for _, p in { { -44, 30 }, { -44, 122 }, { -14, 30 }, { -14, 122 }, { 14, 122 }, { 44, 122 }, { 44, 72 }, { -44, 76 } } do
		local u, v = sq(p[1], p[2])
		Kit.box(out, "BigPlanter", "Cylinder", u, FLOOR + 1.2, v, 2.4, 6, 6, "#d9c9a8", "Concrete", { lod = "near", solid = true, rz = HALF_PI })
		Kit.box(out, "PlanterSoil", "Cylinder", u, FLOOR + 2.45, v, 0.1, 5.4, 5.4, "#5a4330", "Ground", { lod = "fine", rz = HALF_PI })
		Kit.palm(out, u, FLOOR + 2.2, v, math.floor(p[1] * 13 + p[2] * 7 + 9000), nil, 0.85)
	end
	do
		local u, v = sq(-40, 46)
		local face = math.atan2(-nx, -nz)
		for _, e in { -1, 1 } do
			local su, sv = math.cos(face), -math.sin(face)
			Kit.post(out, "NoticePost", u + su * e * 3.4, FLOOR, v + sv * e * 3.4, 8, 0.5, "#6b4a2c", "Wood", { lod = "near", solid = true })
		end
		Kit.box(out, "NoticeBoard", "Block", u, FLOOR + 5.2, v, 7, 4.2, 0.4, "#8a6a48", "Wood", { lod = "near", ry = face })
		Kit.box(out, "NoticeRoof", "Block", u, FLOOR + 7.7, v, 7.8, 0.3, 1.6, "#5d4037", "Wood", { lod = "near", ry = face })
		local fu, fv = math.sin(face), math.cos(face)
		for k = 0, 4 do
			local su, sv = math.cos(face), -math.sin(face)
			local o = -2.4 + k * 1.2
			Kit.box(out, "Notice", "Block", u + su * o - fu * 0.25, FLOOR + 4.6 + (k % 2) * 1.4, v + sv * o - fv * 0.25, 1, 1.3, 0.05, ({ "#fff8e1", "#ffe0b2", "#e1f5fe", "#fce4ec", "#f1f8e9" })[k + 1], "SmoothPlastic", { lod = "fine", ry = face })
		end
	end
	-- Party lights strung across each half from the lamps, bunting over the lane.
	for _, side in { -1, 1 } do
		local a0, a1 = sq(side * (LANE + 2.4), HALF + 4)
		local b0, b1 = sq(side * SQUARE, PROM0 - 2)
		Kit.lights(out, { a0, FLOOR + 12.8, a1 }, { b0, FLOOR + 11, b1 }, 2.4, side + 5)
		local c0, c1 = sq(side * SQUARE, HALF + 4)
		local d0, d1 = sq(side * (LANE + 2.4), PROM0 - 2)
		Kit.lights(out, { c0, FLOOR + 11, c1 }, { d0, FLOOR + 12.8, d1 }, 2.4, side + 9)
	end
	for k = 0, 3 do
		local n = HALF + 24 + k * 26
		local a0, a1 = sq(-(LANE + 2.4), n)
		local b0, b1 = sq(LANE + 2.4, n)
		Kit.bunting(out, { a0, FLOOR + 11.5, a1 }, { b0, FLOOR + 11.5, b1 }, 1.2, k)
	end
	for _, side in { -1, 1 } do
		for _, n in { HALF + 30, HALF + 56, HALF + 82 } do
			local u, v = sq(side * (LANE + 2.4), n)
			Kit.post(out, "BuntingPole", u, FLOOR, v, 11.8, 0.35, "#f4f1ea", "Wood", { lod = "near" })
		end
	end
	return out
end

-- The promenade from s0 to s1: a boardwalk along the top of the seawall, its stone face down to the
-- sand, a white railing (gaps at the pier and two flights of steps), benches and palms.
local STEPS_AT = { -100, 100 }
local function promSpot(s0: number, s1: number): Spot
	local cs = (s0 + s1) / 2
	local cx, cz = at(cs, (PROM0 + PROM1) / 2)
	return {
		x = cx,
		y = SINK,
		z = cz,
		yaw = 0,
		kind = "promenade",
		city = true,
		make = function()
			local out: { Piece } = {}
			-- (A hair under the lane and pier it meets, so their tops never flicker against it.)
			strip(out, cx, cz, s0, s1, PROM0, PROM1, FLOOR - 0.04, 1.4, "#b5895a", "WoodPlanks", "Boardwalk", { lod = "both", solid = true })
			-- The seawall: from the boardwalk's edge down below the sand.
			strip(out, cx, cz, s0, s1, PROM1, PROM1 + 2.2, FLOOR + 0.3, 6.6, "#b9b0a2", "Slate", "Seawall", { lod = "both", solid = true })
			strip(out, cx, cz, s0, s1, PROM1 - 0.2, PROM1 + 2.4, FLOOR + 0.5, 0.4, "#d6cfc2", "Slate", "SeawallCap", { lod = "near" })
			-- Railing posts every 4 studs with two rails, skipping the gaps.
			local function gap(s: number): boolean
				if math.abs(s) < PIER_W + 1 then
					return true
				end
				for _, g in STEPS_AT do
					if math.abs(s - g) < 4 then
						return true
					end
				end
				return false
			end
			local s = math.ceil(s0 / 4) * 4
			while s <= s1 do
				if not gap(s) then
					local px, pz = at(s, PROM1 + 1.1)
					Kit.post(out, "RailPost", px - cx, FLOOR + 0.7, pz - cz, 3.95, 0.4, "#ffffff", "Wood", { lod = "near" })
					if not gap(s + 4) and s + 4 <= s1 then
						local qx, qz = at(s + 4, PROM1 + 1.1)
						for _, h in { 2.2, 4 } do
							Kit.span(out, "Rail", "Block", { px - cx, FLOOR + 0.7 + h, pz - cz }, { qx - cx, FLOOR + 0.7 + h, qz - cz }, 0.3, 0.3, "#ffffff", "Wood", { lod = if h > 3 then "near" else "fine", solid = h > 3 })
						end
					end
				end
				s += 4
			end
			-- Steps down to the beach.
			for _, g in STEPS_AT do
				if g >= s0 and g < s1 then
					for k = 0, 7 do
						local n = PROM1 + 2.6 + k * 1.6
						local sx, sz, tx, tz = at(g, n)
						local gy = Island.sample(sx, sz).h
						local top = FLOOR + 0.2 - (k + 1) * 0.6
						if top < gy - 0.3 then
							break
						end
						local p = Kit.box(out, "BeachStep", "Block", sx - cx, (top + gy - 1) / 2, sz - cz, 6, top - gy + 1, 1.7, "#cfc6b6", "Slate", { lod = "near", solid = true })
						p.ry = math.atan2(-tz, tx) + HALF_PI
					end
				end
			end
			-- Benches facing the sea and palms between them.
			local b = math.ceil(s0 / 32) * 32 + 16
			while b < s1 do
				if math.abs(b) > PIER_W + 10 then
					local bx, bz, _, _, nx, nz = at(b, PROM0 + 3)
					Kit.bench(out, bx - cx, FLOOR, bz - cz, math.atan2(nx, nz))
					local px, pz = at(b + 16, PROM0 - 4)
					if math.abs(b + 16) > PIER_W + 8 and math.abs(b + 16) < 170 then
						local gy = Island.sample(px, pz).h
						Kit.palm(out, px - cx, math.min(gy, FLOOR) - 0.6, pz - cz, math.floor(b * 3 + 777), math.atan2(nx, nz), 0.95)
					end
				end
				b += 32
			end
			return out
		end,
	}
end

-- ---- The pier ----------------------------------------------------------------------------------

local DECK_C = "#a77b4f"
local DECK_DARK = "#6f4f33"

-- The pier's frame: at the seawall on the lane's line, +z out to sea, +x along the road's -s...
local function pierFrame(): (number, number, number)
	local x, z, _, _, nx, nz = at(0, PROM1)
	return x, z, yawOf(nx, nz)
end
Town.pierFrame = pierFrame

-- A point in the pier's frame (u across, v out from the seawall) in the world.
local function pierWorld(u: number, v: number): (number, number)
	local x, z, yaw = pierFrame()
	local c, s = math.cos(yaw), math.sin(yaw)
	-- (A yaw frame: its x is (cos, -sin), its z (sin, cos).)
	return x + u * c + v * s, z - u * s + v * c
end
Town.pierWorld = pierWorld

local PIER_LEN = PIER_END - PROM1 -- the walkway, seawall to T-head
Town.PIER_LEN = PIER_LEN

local function pierPieces(): { Piece }
	local out: { Piece } = {}
	local L = PIER_LEN
	local top = FLOOR
	-- The deck: the walkway out, the T-head across its end, a darker edge board each side.
	Kit.box(out, "PierDeck", "Block", 0, top - 0.5, L / 2, PIER_W * 2, 1, L + 0.4, DECK_C, "WoodPlanks", { lod = "both", solid = true, road = true })
	Kit.box(out, "PierHead", "Block", 0, top - 0.5, L + HEAD_D / 2, HEAD_W * 2, 1, HEAD_D, DECK_C, "WoodPlanks", { lod = "both", solid = true, road = true })
	for _, e in { -1, 1 } do
		Kit.box(out, "PierEdge", "Block", e * (PIER_W - 0.4), top - 1.1, L / 2, 0.8, 1.4, L, DECK_DARK, "Wood", { lod = "near" })
	end
	Kit.box(out, "HeadEdge", "Block", 0, top - 1.1, L + HEAD_D - 0.4, HEAD_W * 2, 1.4, 0.8, DECK_DARK, "Wood", { lod = "near" })
	-- Pilings down to the sea floor: pairs along the walkway, rows under the T-head.
	local function piling(u: number, v: number, dia: number)
		local wx, wz = pierWorld(u, v)
		local g = Island.sample(wx, wz).h
		local len = top - 0.6 - (g - 2)
		if len > 0.5 then
			Kit.post(out, "Piling", u, g - 2, v, len, dia, DECK_DARK, "Wood", { lod = if dia > 1.6 then "both" else "near", solid = true })
		end
	end
	local v = 6
	while v < L do
		piling(-PIER_W + 1, v, 1.8)
		piling(PIER_W - 1, v, 1.8)
		v += 12
	end
	for k = 0, 10 do
		local u = -HEAD_W + 2 + k * (HEAD_W * 2 - 4) / 10
		piling(u, L + 2, 1.8)
		piling(u, L + HEAD_D - 2, 2.2)
	end
	-- Rope railings: thick posts every 8 with two hanging ropes, along both sides of the walkway and
	-- round the T-head's ends and shore side (its sea side is the ferry's berth: bollards there).
	local function ropePost(u: number, v2: number)
		Kit.post(out, "RopePost", u, top, v2, 3.8, 1, DECK_DARK, "Wood", { lod = "near", solid = true })
		Kit.box(out, "RopePostCap", "Cylinder", u, top + 3.9, v2, 0.25, 1.2, 1.2, "#5a3f28", "Wood", { lod = "fine", rz = HALF_PI })
	end
	local function rope(a: { number }, b: { number })
		for _, h in { 3.2, 1.8 } do
			local n = 4
			local prev = { a[1], top + h, a[2] }
			for k = 1, n do
				local t = k / n
				local q = { a[1] + (b[1] - a[1]) * t, top + h - 0.7 * 4 * t * (1 - t), a[2] + (b[2] - a[2]) * t }
				Kit.rod(out, "Rope", prev, q, 0.22, "#d8c08a", "Fabric", { lod = if h > 3 then "near" else "fine" })
				prev = q
			end
		end
	end
	for _, e in { -1, 1 } do
		local u = e * (PIER_W - 0.6)
		local v2 = 2
		while v2 + 8 <= L + 0.5 do
			ropePost(u, v2)
			rope({ u, v2 }, { u, v2 + 8 })
			v2 += 8
		end
		-- (The last, shorter span: its ropes used to stop in the air, posts short of the end.)
		if L - v2 > 1.5 then
			ropePost(u, v2)
			rope({ u, v2 }, { u, L })
		end
		ropePost(u, L)
		-- The T-head's shore side, from the walkway out to its end, then its end.
		local a = PIER_W + 0.6
		while a + 8 <= HEAD_W - 0.6 do
			ropePost(e * a, L + 0.6)
			rope({ e * a, L + 0.6 }, { e * (a + 8), L + 0.6 })
			a += 8
		end
		if HEAD_W - 0.6 - a > 1.5 then
			ropePost(e * a, L + 0.6)
			rope({ e * a, L + 0.6 }, { e * (HEAD_W - 0.6), L + 0.6 })
		end
		ropePost(e * (HEAD_W - 0.6), L + 0.6)
		local endU = e * (HEAD_W - 0.6)
		rope({ endU, L + 0.6 }, { endU, L + HEAD_D - 1 })
		ropePost(endU, L + HEAD_D - 1)
	end
	-- Bollards along the berth, coiled ropes by some.
	for k = 0, 8 do
		local u = -HEAD_W + 6 + k * (HEAD_W * 2 - 12) / 8
		local bv = L + HEAD_D - 1.6
		Kit.post(out, "Bollard", u, top, bv, 1.8, 1.4, "#2b2f33", "Metal", { lod = "near", solid = true })
		Kit.box(out, "BollardCap", "Cylinder", u, top + 1.9, bv, 0.5, 2, 2, "#2b2f33", "Metal", { lod = "near", rz = HALF_PI })
		if k % 3 == 1 then
			Kit.box(out, "RopeCoil", "Cylinder", u + 2.4, top + 0.25, bv - 1, 0.5, 2.2, 2.2, "#d8c08a", "Fabric", { lod = "fine", rz = HALF_PI })
		end
	end
	-- Lamps along the walkway.
	local lv = 24
	while lv < L do
		Kit.lamp(out, -(PIER_W - 1.6), top, lv, HALF_PI)
		Kit.lamp(out, PIER_W - 1.6, top, lv + 18, -HALF_PI)
		lv += 36
	end
	-- The harbour master's hut at the T-head's west end: a little blue clapboard hut with a tin
	-- roof, a door, a window either side, a life ring, crates and a net; its bell on a frame.
	do
		local hu, hv = -HEAD_W + 10, L + 9
		local W, D, H = 12, 10, 9
		Kit.box(out, "HutWalls", "Block", hu, top + H / 2, hv, W, H, D, "#7ab8d9", "WoodPlanks", { lod = "both", solid = true })
		Kit.box(out, "HutRoof", "Block", hu, top + H + 0.3, hv, W + 2, 0.6, D + 2, "#f4f1ea", "CorrugatedPlate", { lod = "both" })
		Kit.box(out, "HutRoofSlope", "Block", hu, top + H + 1.9, hv - 2.8, W + 2, 0.4, 6.4, "#c0563b", "CorrugatedPlate", { lod = "near", rx = -0.35 })
		Kit.box(out, "HutRoofSlope", "Block", hu, top + H + 1.9, hv + 2.8, W + 2, 0.4, 6.4, "#c0563b", "CorrugatedPlate", { lod = "near", rx = 0.35 })
		Kit.box(out, "HutRidge", "Block", hu, top + H + 3, hv, W + 2.2, 0.3, 0.9, "#a34630", "CorrugatedPlate", { lod = "near" })
		-- (The gables that close the ends under the two slopes.)
		for _, e in { -1, 1 } do
			Kit.box(out, "HutGable", "Wedge", hu, top + H + 1.6, hv + e * 2.7, W - 0.2, 2, 5.4, "#7ab8d9", "WoodPlanks", { lod = "near", ry = if e > 0 then math.pi else 0 })
		end
		-- (Its door faces the walkway: +u.)
		Kit.box(out, "HutDoor", "Block", hu + W / 2 + 0.05, top + 3.5, hv, 0.2, 7, 3.4, "#1f4f6b", "Wood", { lod = "near" })
		Kit.box(out, "HutKnob", "Ball", hu + W / 2 + 0.25, top + 3.4, hv - 1.2, 0.35, 0.35, 0.35, "#c9a227", "Metal", { lod = "fine" })
		for _, e in { -1, 1 } do
			Kit.box(out, "HutWindow", "Block", hu + W / 2 + 0.05, top + 5, hv + e * 3.4, 0.2, 2.6, 2, "#5f8fa8", "Glass", { lod = "near", t = 0.1, room = "office" })
			Kit.box(out, "HutWinFrame", "Block", hu + W / 2 + 0.02, top + 5, hv + e * 3.4, 0.15, 3.1, 2.5, "#f4f1ea", "Wood", { lod = "near" })
		end
		local sign = Kit.box(out, "HutSign", "Block", hu + W / 2 + 0.2, top + 8, hv, 0.25, 1.2, 8, "#f4f1ea", "Wood", { lod = "near", ry = -HALF_PI })
		sign.w, sign.d = 8, 0.25
		sign.text, sign.tc, sign.ts, sign.font = "HARBOUR MASTER", "#1f4f6b", "none", "LuckiestGuy"
		-- A life ring on the wall facing the sea.
		for k = 0, 7 do
			local a = k / 8 * math.pi * 2
			local seg = Kit.box(out, "LifeRing", "Block", hu + math.cos(a) * 1.1, top + 5 + math.sin(a) * 1.1, hv + D / 2 + 0.2, 0.9, 0.6, 0.3, if k % 2 == 0 then "#e53935" else "#f4f4f2", "SmoothPlastic", { lod = "near" })
			seg.rz = a + HALF_PI
		end
		Kit.crates(out, hu + 4, top, hv - D / 2 - 2.5, 3, 11)
		Kit.barrel(out, hu - 4, top, hv - D / 2 - 2)
		Kit.barrel(out, hu - 1.4, top, hv - D / 2 - 2, "#4f6f8f")
		-- The bell: two posts, a crossbar, the brass bell and its rope.
		local bu, bv2 = hu + W / 2 + 4, hv + 5
		for _, e in { -1, 1 } do
			Kit.post(out, "BellPost", bu, top, bv2 + e * 1.4, 7, 0.5, DECK_DARK, "Wood", { lod = "near", solid = true })
		end
		Kit.box(out, "BellBar", "Block", bu, top + 7.1, bv2, 0.5, 0.5, 3.6, DECK_DARK, "Wood", { lod = "near" })
		Kit.box(out, "Bell", "Cylinder", bu, top + 6, bv2, 1.6, 1.4, 1.4, "#c9a227", "Metal", { lod = "near", rz = HALF_PI })
		Kit.box(out, "BellLip", "Cylinder", bu, top + 5.1, bv2, 0.3, 1.9, 1.9, "#c9a227", "Metal", { lod = "fine", rz = HALF_PI })
		Kit.box(out, "BellRope", "Block", bu, top + 3.9, bv2, 0.15, 2.2, 0.15, "#d8c08a", "Fabric", { lod = "fine" })
	end
	-- Port Sol's lighthouse at the T-head's east end, the harbour's landmark (its light about 94
	-- studs over the T-head, seen from the ferry far out and over the town; door, windows and
	-- railings at the city's player sizes): a stone base with steps up to its door, eight red and white bands
	-- tapering up with little windows, a railed gallery, the watch room, the glazed lantern (lit at
	-- night) under a red dome with a ball and vane.
	do
		local lu, lv2 = HEAD_W - 10, L + HEAD_D / 2
		local STONE, STONE_D = "#a59d8f", "#8a8276"
		Kit.box(out, "LighthouseBase", "Cylinder", lu, top + 1.5, lv2, 3, 18, 18, STONE, "Slate", { lod = "both", rz = HALF_PI, solid = true })
		Kit.box(out, "LighthouseBaseLip", "Cylinder", lu, top + 3.1, lv2, 0.4, 18.6, 18.6, STONE_D, "Slate", { lod = "near", rz = HALF_PI })
		-- Steps up the base's shore side to the door.
		for k = 0, 2 do
			Kit.box(out, "LighthouseStep", "Block", lu, top + 0.5 + k, lv2 - 9.4 + k * 0.9, 5, 1, 1.4, STONE_D, "Slate", { lod = "near", solid = true })
		end
		local y = top + 3.3
		local BANDS, BH = 12, 7
		local dia0, dia1 = 15, 9.5
		local radiusAt = {}
		for k = 0, BANDS - 1 do
			local dia = dia0 + (dia1 - dia0) * k / (BANDS - 1)
			radiusAt[k] = dia / 2
			Kit.box(out, "LighthouseBand", "Cylinder", lu, y + BH / 2, lv2, BH, dia, dia, if k % 2 == 0 then "#e53935" else "#f4f4f2", "SmoothPlastic", { lod = "both", rz = HALF_PI, solid = true })
			-- A small window in every band above the door's, turning round the tower.
			if k >= 1 then
				local side = if k % 2 == 0 then 1 else -1
				local r = dia / 2
				Kit.box(out, "LighthouseWindow", "Block", lu + side * (r + 0.05), y + BH / 2 + 0.4, lv2, 0.3, 2.4, 1.4, "#1e2a33", "Glass", { lod = "near" })
				Kit.box(out, "LighthouseSill", "Block", lu + side * (r + 0.15), y + BH / 2 - 0.95, lv2, 0.4, 0.25, 1.9, "#f4f4f2", "SmoothPlastic", { lod = "fine" })
			end
			y += BH
		end
		-- The door (8 studs, the city's door height) with its frame and a little hood.
		local r0 = radiusAt[0]
		Kit.box(out, "LighthouseDoorFrame", "Block", lu, top + 3.3 + 4.3, lv2 - r0 - 0.05, 5, 8.6, 0.3, "#f4f4f2", "Wood", { lod = "near" })
		Kit.box(out, "LighthouseDoor", "Block", lu, top + 3.3 + 4, lv2 - r0 - 0.2, 4, 8, 0.3, "#1d3346", "WoodPlanks", { lod = "near" })
		Kit.box(out, "LighthouseDoorHood", "Block", lu, top + 3.3 + 8.9, lv2 - r0 - 0.7, 5.6, 0.4, 1.6, "#c62828", "Metal", { lod = "near" })
		-- The gallery: a dark deck wider than the tower's top, posts and a top rail round it.
		Kit.box(out, "Gallery", "Cylinder", lu, y + 0.4, lv2, 0.8, 14, 14, "#2b2f33", "Metal", { lod = "both", rz = HALF_PI, solid = true })
		local RAIL_R, POSTS = 6.6, 20
		local prev
		for k = 0, POSTS do
			local a = k / POSTS * math.pi * 2
			local pu, pv = lu + math.sin(a) * RAIL_R, lv2 + math.cos(a) * RAIL_R
			if k < POSTS then
				Kit.post(out, "GalleryRail", pu, y + 0.8, pv, 2.6, 0.2, "#2b2f33", "Metal", { lod = "fine" })
			end
			local q = { pu, y + 3.4, pv }
			if prev then
				Kit.rod(out, "GalleryRing", prev, q, 0.22, "#2b2f33", "Metal", { lod = "near" })
			end
			prev = q
		end
		-- The watch room, then the glazed lantern with its mullions and the lamp.
		local g = y + 0.8
		Kit.box(out, "WatchRoom", "Cylinder", lu, g + 1.6, lv2, 3.2, 8.8, 8.8, "#f4f4f2", "SmoothPlastic", { lod = "both", rz = HALF_PI })
		Kit.box(out, "WatchRoomDoor", "Block", lu + 4.45, g + 1.5, lv2, 0.2, 2.8, 1.4, "#1d3346", "WoodPlanks", { lod = "fine" })
		local l0 = g + 3.2
		Kit.box(out, "Lantern", "Cylinder", lu, l0 + 2.6, lv2, 5.2, 7.6, 7.6, "#fff2c2", "Glass", { lod = "both", rz = HALF_PI, lamp = "#ffe39a", t = 0.3 })
		Kit.box(out, "LanternLamp", "Ball", lu, l0 + 2.6, lv2, 3.2, 3.2, 3.2, "#fff1b8", "SmoothPlastic", { lod = "near" })
		for k = 0, 7 do
			local a = k / 8 * math.pi * 2
			Kit.post(out, "LanternMullion", lu + math.sin(a) * 3.8, l0, lv2 + math.cos(a) * 3.8, 5.2, 0.25, "#2b2f33", "Metal", { lod = "fine" })
		end
		-- The roof: a red rim, the dome, a ball on top and the vane.
		local rt = l0 + 5.2
		Kit.box(out, "LighthouseRim", "Cylinder", lu, rt + 0.3, lv2, 0.6, 9, 9, "#c62828", "Metal", { lod = "both", rz = HALF_PI })
		-- (The dome steps in over the rim so nothing of it hangs down inside the glass.)
		local dy = rt + 0.6
		for k, dia in { 8, 6.6, 5 } do
			Kit.box(out, "LighthouseDome", "Cylinder", lu, dy + 0.4, lv2, 0.8, dia, dia, "#c62828", "Metal", { lod = if k == 1 then "both" else "near", rz = HALF_PI })
			dy += 0.8
		end
		Kit.box(out, "LighthouseDomeTop", "Ball", lu, dy, lv2, 4.2, 2.8, 4.2, "#c62828", "Metal", { lod = "near" })
		Kit.box(out, "LighthouseFinial", "Ball", lu, dy + 1.6, lv2, 1, 1, 1, "#2b2f33", "Metal", { lod = "near" })
		Kit.post(out, "LighthouseVane", lu, dy + 2, lv2, 2.6, 0.2, "#2b2f33", "Metal", { lod = "fine" })
		Kit.box(out, "LighthouseVaneArrow", "Block", lu, dy + 4, lv2 + 0.4, 0.1, 0.5, 2.2, "#2b2f33", "Metal", { lod = "fine" })
	end
	-- The ticket booth on the T-head beside the gangway: a little striped kiosk, FERRY over its
	-- window, a departures board, the clerk inside.
	do
		local ku, kv = -20, L + 8
		Kit.box(out, "Booth", "Block", ku, top + 4, kv, 7, 8, 6, "#f4f1ea", "WoodPlanks", { lod = "both", solid = true })
		for k = 0, 4 do
			Kit.box(out, "BoothStripe", "Block", ku - 3.5 + 0.7 + k * 1.4, top + 9, kv, 1.4, 1.6, 6.8, if k % 2 == 0 then "#1f6f8b" else "#f4f1ea", "Fabric", { lod = "near" })
		end
		Kit.box(out, "BoothRoof", "Block", ku, top + 10, kv, 8.4, 0.5, 7.4, "#1f6f8b", "CorrugatedPlate", { lod = "both" })
		-- (The window looks out to sea, at the gangway: +v.)
		Kit.box(out, "BoothWindow", "Block", ku, top + 5, kv + 3.02, 4.4, 3, 0.1, "#3b2a1e", "SmoothPlastic", { lod = "near" })
		Kit.box(out, "BoothSill", "Block", ku, top + 3.4, kv + 3.4, 4.8, 0.25, 0.9, "#a77b4f", "Wood", { lod = "near" })
		local b = Kit.box(out, "BoothSign", "Block", ku, top + 7.2, kv + 3.15, 6, 1.4, 0.2, "#1f6f8b", "Wood", { lod = "near", ry = math.pi })
		b.text, b.tc, b.font, b.both = "FERRY", "#ffd54f", "LuckiestGuy", true
		Kit.box(out, "Clerk", "Block", ku, top, kv + 1.2, 0, 0, 0, "#000000", nil, { who = "staff", lod = "near" })
		-- The departures board on two legs by the booth.
		local du, dv = ku + 7, L + 6
		for _, e in { -1, 1 } do
			Kit.post(out, "BoardLeg", du + e * 2.4, top, dv, 6.6, 0.3, "#2b2f33", "Metal", { lod = "near" })
		end
		local d = Kit.box(out, "Departures", "Block", du, top + 5, dv, 5.6, 3, 0.3, "#1d2a33", "SmoothPlastic", { lod = "near", ry = math.pi })
		d.text, d.tc, d.font, d.both, d.glow = "SUNBIRD\nTO VELORA", "#ffd54f", "LuckiestGuy", true, true
	end
	-- A gangway arch over where the ferry's ramp lands, with its name board.
	do
		for _, e in { -1, 1 } do
			Kit.post(out, "GangPost", e * 8, top, L + HEAD_D - 3.2, 10, 0.8, "#f4f1ea", "Wood", { lod = "both", solid = true })
		end
		local g = Kit.box(out, "GangBoard", "Block", 0, top + 9.4, L + HEAD_D - 3.2, 17, 2, 0.4, "#1f6f8b", "Wood", { lod = "near" })
		g.text, g.tc, g.font, g.both = "FERRY TO VELORA", "#ffffff", "LuckiestGuy", true
	end
	return out
end

-- ---- Spots ---------------------------------------------------------------------------------------

-- Every Port Sol spot for client/Farmland. season is ignored (always summer on Mango Key).
function Town.spots(_season: string?): { Spot }
	local out: { Spot } = {}
	for i, shop in Town.SHOPS do
		local x, z, yaw = shopFrame(shop)
		table.insert(out, {
			x = x,
			y = FLOOR + SINK,
			z = z,
			yaw = yaw,
			kind = "shop",
			city = true,
			make = function()
				local pieces: { Piece } = {}
				shopHouse(pieces, shop, i)
				return pieces
			end,
		})
	end
	local T = Island.TOWN.half
	local s = -T
	while s < T do
		local s1 = math.min(T, s + 48)
		table.insert(out, streetSpot(s, s1))
		s = s1
	end
	local p0 = -T + 5
	while p0 < T - 5 do
		local p1 = math.min(T - 5, p0 + 60)
		table.insert(out, promSpot(p0, p1))
		p0 = p1
	end
	local qx, qz = at(0, 0)
	table.insert(out, { x = qx, y = SINK, z = qz, yaw = 0, kind = "square", city = true, make = squarePieces })
	local px, pz, pyaw = pierFrame()
	table.insert(out, { x = px, y = SINK, z = pz, yaw = pyaw, kind = "pier", make = pierPieces })
	return Kit.dressSpots(out)
end

-- ---- The ferry's berth --------------------------------------------------------------------------

-- Where the Sunbird lies at Port Sol: its middle out past the T-head's sea side, its length along
-- the T-head, and where its side ramp lands (the gangway's middle on the T-head).
function Town.berth(): { x: number, z: number, yaw: number, rampX: number, rampZ: number, outYaw: number }
	local _, _, pyaw = pierFrame()
	-- (Its middle RAMP studs along from the gangway: the ramp folds out of its side at
	-- shared/Sunbird.RAMP_Z, aft of midships, and lands under the gangway's arch.)
	local bx, bz = pierWorld(Town.RAMP, PIER_LEN + HEAD_D + 13.5)
	local rx, rz = pierWorld(0, PIER_LEN + HEAD_D - 4)
	-- (The ship's length runs across the pier's frame: its yaw turns a quarter from the pier's.)
	return { x = bx, z = bz, yaw = pyaw + HALF_PI, rampX = rx, rampZ = rz, outYaw = pyaw }
end

-- Where a player arrives off the ferry: on the walkway near its outer end, facing the town, a car's
-- length clear of the T-head's things.
-- (dx, dz: the way the car faces, in along the pier toward the town.)
function Town.arrival(): { x: number, y: number, z: number, dx: number, dz: number }
	local x, z = pierWorld(0, PIER_LEN - 18)
	local _, _, pyaw = pierFrame()
	return { x = x, y = FLOOR, z = z, dx = -math.sin(pyaw), dz = -math.cos(pyaw) }
end

-- The ticket booth's window (where you stand to buy a ticket home, E on foot) and the T-head's
-- middle by the gangway (F in your car), in the pier's frame.
Town.TICKET = { u = -20, v = PIER_LEN + 12 }
Town.GANGWAY = { u = 0, v = PIER_LEN + HEAD_D / 2 }

-- Is (x, z) on Port Sol's pier or T-head (for the server: the place is solid, no terrain under it)?
function Town.onPier(x: number, z: number): boolean
	local px, pz, yaw = pierFrame()
	local dx, dz = x - px, z - pz
	local c, s = math.cos(yaw), math.sin(yaw)
	local u = dx * c - dz * s
	local v = dx * s + dz * c
	if v >= -1 and v <= PIER_LEN and math.abs(u) <= PIER_W then
		return true
	end
	return v > PIER_LEN and v <= PIER_LEN + HEAD_D and math.abs(u) <= HEAD_W
end

return Town
