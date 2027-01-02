--!strict
-- Snowcrest Peaks' places round the valley (shared/Snowcrest levels their pads, Snowcrest.PADS):
--   Hollowmere Lodge, a grand 1920s hotel at the end of the Lodge Road: a gabled middle with the
--     lobby, the dining room and the library in long wings under dormered roofs, a corner tower,
--     the east wing boarded up since 1931, a cobbled court with a frozen fountain, a terrace;
--   Steamvale, hot spring pools among the rocks and a bathhouse at the end of the Steamvale Road;
--   the Glassmere Hut and four ice fishing huts on Lake Glassmere;
--   the Snowcat Depot by the lake road, its snowcats in their bays;
--   the Old Line, a cable car broken since 1931, up a flagged trail from the lodge;
--   Rescue Hut 7 on the east ridge, up a flagged trail from the lake.
-- The buildings you walk into share shared/SnowTown's chalets and shared/Interiors' rooms.
--
-- Everything stands in a place's own frame: x across, z in from its front, y up from its floor
-- (a building's glass faces -z). Spots are for client/Farmland, units for client/Interiors.
-- Plain arithmetic, so the tests and preview tools can use it.

local function shared(name: string): any
	local env = (getfenv(1) :: any)
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end

local Snow = shared("Snowcrest")
local Kit = shared("IslandKit")
local Interiors = shared("Interiors")
local Town = shared("SnowTown")
local Landscape = shared("Landscape")
local Rooms = shared("WindowRooms")

local Places = {}

type Piece = { [string]: any }
type Out = { Piece }
type Spot = { x: number, y: number, z: number, yaw: number, make: (() -> { Piece })?, city: boolean?, wide: boolean?, kind: string }
type Frame = { x: number, z: number, yaw: number, y: number }

local HALF_PI = math.pi / 2
local SINK = 0.6 -- (client/Farmland sets each spot this far into the ground: FarmProps.SINK)
local DEPTH = Interiors.DEPTH
local H1, H2 = Town.H1, Town.H2
local box, post, span, rod = Kit.box, Kit.post, Kit.span, Kit.rod
local hash = Kit.hash

local SNOW, ICICLE = "#f4f7fa", "#cfeaf7"
local STONE, STONE_DARK, IRON, BRASS = "#8d8f94", "#5b5d61", "#22262b", "#c9a227"
local BEAM = "#5a3a22"

-- ---- Frames --------------------------------------------------------------------------------------

-- The frame whose origin is resort (u, v), its +z running along (du, dv), its floor at y.
local function frameAt(u: number, v: number, du: number, dv: number, y: number): Frame
	local x, z = Snow.toWorld(u, v)
	return { x = x, z = z, yaw = Snow.yawOf(du, dv), y = y }
end
-- World x, z of (lx, lz) in a frame.
local function toWorld(f: Frame, lx: number, lz: number): (number, number)
	local c, s = math.cos(f.yaw), math.sin(f.yaw)
	return f.x + lx * c + lz * s, f.z - lx * s + lz * c
end
Places.toWorld = toWorld
-- A frame inside another: its origin at (lx, lz), turned by `turn`.
local function inside(f: Frame, lx: number, lz: number, turn: number, dy: number?): Frame
	local x, z = toWorld(f, lx, lz)
	return { x = x, z = z, yaw = f.yaw + turn, y = f.y + (dy or 0) }
end
local function spotIn(f: Frame, kind: string, make: () -> { Piece }, city: boolean?): Spot
	return { x = f.x, y = f.y + SINK, z = f.z, yaw = f.yaw, kind = kind, city = city, make = make }
end

-- (For the ski lifts' places, shared/SnowSlopes.)
Places.frameAt, Places.inside, Places.spotIn = frameAt, inside, spotIn

local PADS = Snow.PADS
-- Each place's frame, on its pad.
local LODGE = frameAt(PADS.lodge.u, PADS.lodge.v + 15, 0, 1, PADS.lodge.y + 0.6)
local STEAM = frameAt(PADS.steamvale.u, PADS.steamvale.v + 48, 0, 1, PADS.steamvale.y + 0.6)
local WARM = frameAt(PADS.glassmere.u, PADS.glassmere.v - 6, 0, 1, PADS.glassmere.y + 0.6)
local HUT = frameAt(PADS.hut.u, PADS.hut.v - 10, 0, 1, PADS.hut.y + 0.6)
local DEPOT = frameAt(PADS.depot.u, PADS.depot.v - 8, 0, 1, PADS.depot.y + 0.6)
local OLD = frameAt(PADS.oldline.u, PADS.oldline.v, 0, 1, PADS.oldline.y + 0.6)
Places.FRAMES = { lodge = LODGE, steamvale = STEAM, glassmere = WARM, hut = HUT, depot = DEPOT, oldline = OLD }

-- ---- The buildings you walk into ----------------------------------------------------------------

-- (As shared/SnowTown's shops: the frame each stands in, then its look.)
type Building = { at: Frame, seed: number, shop: any }
local function shop(key: string, w: number, kind: string, name: string, sub: string, storeys: number, look: { string }, bare: { [number]: string }?, back: string?): any
	return { key = key, a = 0, b = 0, ia = 0, ib = 1, w = w, kind = kind, name = name, sub = sub, storeys = storeys, wall = look[1], timber = look[2], trim = look[3], shutter = look[4], roof = look[5], sign = look[6], tc = look[7], bare = bare, back = back, porch = key == "lobby" }
end
local LODGE_LOOK = { "#ece2cf", "#5f3f28", "#f3ead8", "#23402f", "#3f4a45", "#23402f", "#ffe7a6" }
Places.shop = shop
Places.BUILDINGS = {
	lobby = { at = LODGE, seed = 2, shop = shop("lobby", 64, "lodgelobby", "HOLLOWMERE LODGE", "EST 1924", 2, LODGE_LOOK, { [-1] = "all", [1] = "all" }) },
	dining = { at = inside(LODGE, 58, 5, 0), seed = 3, shop = shop("dining", 48, "lodgedine", "THE DINING ROOM", "DINNER AT SEVEN", 1, LODGE_LOOK, { [-1] = "all", [1] = "windows" }) },
	library = { at = inside(LODGE, -58, 5, 0), seed = 4, shop = shop("library", 48, "lodgelibrary", "THE LIBRARY", "PLEASE WHISPER", 1, LODGE_LOOK, { [-1] = "all", [1] = "all" }) },
	bathhouse = { at = STEAM, seed = 5, shop = shop("bathhouse", 46, "bathhouse", "STEAMVALE SPRINGS", "BATHHOUSE", 1, { "#e6f0ef", "#6f4a30", "#f4f8f7", "#1f6f78", "#3f5558", "#1f5a62", "#ffffff" }) },
	warmhut = { at = WARM, seed = 6, shop = shop("warmhut", 36, "warmhut", "GLASSMERE HUT", "SOUP", 0, { "#dfe7ec", "#5d4430", "#f2f5f7", "#1f4e79", "#46505a", "#1f3b5a", "#ffe9b0" }) },
	rescue = { at = HUT, seed = 7, shop = shop("rescue", 38, "rescuehut", "RESCUE HUT 7", "PATROL", 0, { "#b3392f", "#7a2a22", "#fbf5ea", "#ffffff", "#4a3a36", "#1b6e43", "#ffffff" }, { [-1] = "windows", [1] = "windows" }) },
} :: { [string]: Building }

-- client/Interiors' units.
function Places.units(): { { [string]: any } }
	local out = {}
	local i = 0
	for _, key in { "lobby", "dining", "library", "bathhouse", "warmhut", "rescue" } do
		local b = Places.BUILDINGS[key]
		i += 1
		table.insert(out, { x = b.at.x, y = b.at.y, z = b.at.z, yaw = b.at.yaw, w = b.shop.w - 2, lit = true, kind = b.shop.kind, seed = 96500 + i * 43, name = b.shop.name, city = true })
	end
	return out
end

-- ---- Hollowmere Lodge ------------------------------------------------------------------------------

-- One of the lodge's wings, in its own frame (x across, z in from its glass): the chalets' ground
-- floor and timber storey under a long roof whose ridge runs along the front, dormers in it, a big
-- stone chimney up the end wall (chimneyEnd: -1 / 1, the wing's free end; 0: none), snow lying thick.
local function wing(out: Out, s: any, chimneyEnd: number)
	local W, D = s.w, DEPTH
	Town.groundFloor(out, s)
	Town.upperStoreys(out, s)
	local top = H1 + s.storeys * H2
	local fb, bb = -7.4, D + 2.6
	local half = (bb - fb) / 2
	local rise = half * 0.62
	local len = math.sqrt(half * half + rise * rise)
	local ang = math.atan2(rise, half)
	local rb = (fb + bb) / 2
	local RW = W + 4.9
	for _, e in { -1, 1 } do
		-- (e = -1: the slope over the front.)
		box(out, "Roof", "Block", 0, top + rise / 2 + 0.2, rb + e * half / 2, RW, 0.7, len + 0.3, s.roof, "WoodPlanks", { lod = "both", rx = e * ang, solid = true })
		local sn = box(out, "RoofSnow", "Block", 0, top + rise / 2 + 0.85, rb + e * (half / 2 - 0.2), RW - 0.5, 0.9, len - 0.2, SNOW, "Snow", { lod = "both", rx = e * ang })
		sn.shadow = true
		box(out, "EaveSnow", "Cylinder", 0, top + 0.55, rb + e * (half - 0.2), RW - 0.6, 1.1, 1.1, SNOW, "Snow", { lod = "near" })
		local n = math.floor(RW / 2.6)
		for k = 0, n - 1 do
			local ih = 0.8 + 1.7 * hash(s.w + k, e + 9)
			box(out, "Icicle", "Wedge", -RW / 2 + 1 + (k + 0.5) * (RW - 2) / n, top - ih / 2 + 0.1, rb + e * (half - 0.25), 0.35, ih, 0.35, ICICLE, "Ice", { lod = "fine", rx = math.pi, t = 0.2 })
		end
		-- The gable ends, a carved board along their edges.
		Town.gable(out, "Gable", "z", e * (W / 2 + 0.6), top, rb, half - 0.6, half, rise, 0.8, s.timber, "both")
		for _, f in { -1, 1 } do
			box(out, "Bargeboard", "Block", e * (RW / 2 - 0.2), top + rise / 2 - 0.25, rb + f * half / 2, 0.35, 0.9, len + 0.2, s.trim, "Wood", { lod = "near", rx = f * ang })
		end
	end
	box(out, "RidgeSnow", "Cylinder", 0, top + rise + 1, rb, RW - 0.4, 1.4, 1.4, SNOW, "Snow", { lod = "near" })
	-- The dormers in the front slope: a window in a little gabled house of its own.
	local dormers = math.max(2, math.floor(W / 15))
	for k = 0, dormers - 1 do
		local da = -W / 2 + (k + 0.5) * W / dormers
		local y0 = top + 2.2
		local dw, dh = 6.4, 5.2
		local db = -2.2 -- its face
		box(out, "Dormer", "Block", da, y0 + dh / 2, db + 5, dw, dh, 10, s.timber, "WoodPlanks", { lod = "both" })
		box(out, "DormerFrame", "Block", da, y0 + 2.9, db - 0.06, 4.2, 4.2, 0.12, s.trim, "Wood", { lod = "near" })
		box(out, "DormerGlass", "Block", da, y0 + 2.9, db - 0.16, 3.4, 3.4, 0.12, "#33505e", "Glass", { lod = "near", t = 0.15, lamp = "#ffcf8a" })
		box(out, "DormerBar", "Block", da, y0 + 2.9, db - 0.26, 0.24, 3.4, 0.1, s.trim, "Wood", { lod = "fine" })
		box(out, "DormerBar", "Block", da, y0 + 2.9, db - 0.26, 3.4, 0.24, 0.1, s.trim, "Wood", { lod = "fine" })
		box(out, "DormerSill", "Block", da, y0 + 0.6, db - 0.35, 4.8, 0.35, 0.8, s.trim, "Wood", { lod = "near" })
		local dhalf, drise = dw / 2 + 0.9, 2.9
		local dlen, dang = math.sqrt(dhalf * dhalf + drise * drise), math.atan2(drise, dhalf)
		for _, e in { -1, 1 } do
			box(out, "DormerRoof", "Block", da + e * dhalf / 2, y0 + dh + drise / 2 - 0.2, db + 4.6, dlen + 0.1, 0.4, 11, s.roof, "WoodPlanks", { lod = "near", rz = -e * dang })
			box(out, "DormerSnow", "Block", da + e * (dhalf / 2 - 0.1), y0 + dh + drise / 2 + 0.25, db + 4.6, dlen - 0.1, 0.55, 10.8, SNOW, "Snow", { lod = "both", rz = -e * dang })
			box(out, "DormerBarge", "Block", da + e * dhalf / 2, y0 + dh + drise / 2 - 0.45, db - 0.95, dlen, 0.55, 0.25, s.trim, "Wood", { lod = "near", rz = -e * dang })
		end
		Town.gable(out, "DormerGable", "x", da, y0 + dh - 0.2, db + 0.3, dw / 2 - 0.02, dhalf, drise, 0.6, s.timber, "near")
		box(out, "DormerRidge", "Cylinder", da, y0 + dh + drise + 0.3, db + 4.6, 10.8, 0.7, 0.7, SNOW, "Snow", { lod = "near", ry = HALF_PI })
	end
	if chimneyEnd == 0 then
		return
	end
	-- The big chimney up the free end, stepping in, two pots.
	local ca = chimneyEnd * (W / 2 + 3.4)
	box(out, "Chimney", "Block", ca, H1 / 2 - 0.8, rb, 4.8, H1 + 1.6, 9, STONE, "Cobblestone", { lod = "both", solid = true })
	box(out, "Chimney", "Block", ca, H1 + 7, rb, 4.2, 14, 6.4, STONE, "Cobblestone", { lod = "both", solid = true })
	box(out, "ChimneyShoulder", "Block", ca, H1 + 0.2, rb, 5.2, 0.6, 9.4, STONE_DARK, "Slate", { lod = "near" })
	box(out, "ChimneyShoulderSnow", "Block", ca, H1 + 0.65, rb, 5, 0.35, 9.2, SNOW, "Snow", { lod = "near" })
	local ch = top + rise + 7
	box(out, "Chimney", "Block", ca, (H1 + 14 + ch) / 2, rb, 3.8, ch - H1 - 14, 5.2, STONE, "Cobblestone", { lod = "both" })
	box(out, "ChimneyCap", "Block", ca, ch + 0.3, rb, 4.6, 0.6, 6, STONE_DARK, "Slate", { lod = "near" })
	box(out, "ChimneySnow", "Block", ca, ch + 0.75, rb, 4.2, 0.35, 5.6, SNOW, "Snow", { lod = "near" })
	for _, e in { -1.4, 1.4 } do
		post(out, "ChimneyPot", ca, ch + 0.6, rb + e, 1.8, 1.1, "#7a4a35", "Brick", { lod = "near" })
	end
end

-- What holds the east wing's doors shut: a chain across and a padlock. client/Vale draws it until the
-- player has opened them (shared/Vale).
function Places.eastChain(): { Piece }
	local out: Out = {}
	for _, e in { -1, 1 } do
		span(out, "DoorChain", "Block", { e * 2.9, 6.8, -0.8 }, { -e * 2.9, 3.6, -0.8 }, 0.3, 0.3, "#7d848c", "Metal", { lod = "near" })
	end
	box(out, "Padlock", "Block", 0, 5, -1.02, 1, 1.1, 0.4, BRASS, "Metal", { lod = "near" })
	box(out, "Keyhole", "Cylinder", 0, 5, -1.24, 0.06, 0.34, 0.34, "#1b1b1b", "SmoothPlastic", { lod = "fine", ry = HALF_PI })
	return out
end

-- The east wing, shut since 1931: the same wing gone dark, boards nailed over every window, the
-- door chained, snow drifted against it, a board that says so.
local EAST_AT = inside(LODGE, -93, -27, -HALF_PI)
local EAST_SHOP = shop("eastwing", 56, "", "THE EAST WING", "", 1, { "#cfc6b6", "#4d3728", "#b9ae9b", "#1c3226", "#39403d", "#2b2b2b", "#d8cfb8" }, { [-1] = "windows", [1] = "all" })
Places.FRAMES.eastwing = EAST_AT
local function eastWing(): { Piece }
	local all: Out = {}
	wing(all, EAST_SHOP, -1)
	local out: Out = {}
	local seed = 0
	for _, p in all do
		-- (No lights, no greenery, nothing welcoming; the glass behind its boards black.)
		local n = p.n
		if string.find(n, "^Lantern") or string.find(n, "^Box") or string.find(n, "^BackLog") or n == "DoorMat" or n == "WindowBox" then
			continue
		end
		p.lamp, p.room = nil, nil
		if n == "ShopGlass" or n == "Fanlight" or n == "UpperGlass" or n == "SideGlass" or n == "DormerGlass" or n == "BackGlass" or n == "BackDoorPane" then
			p.c, p.t, p.m = "#1a2024", nil, "SmoothPlastic"
			p.solid = n == "ShopGlass"
		end
		table.insert(out, p)
		if n == "BackGlass" then
			seed += 1
			for k = 0, 1 do
				box(out, "NailedBoard", "Block", p.u, p.y + (k - 0.5) * p.h * 0.5, p.v + 0.24 + k * 0.03, p.w + 1.6, 1.05, 0.2, if k == 0 then "#7d6a55" else "#8b7760", "WoodPlanks", { lod = "near", rz = (hash(seed, k) - 0.5) * 0.3 })
			end
		end
		-- (Boards across each window: two level, one slung crooked over them.)
		if n == "ShopGlass" or n == "UpperGlass" or n == "DormerGlass" then
			seed += 1
			local z = p.v - 0.55
			local count = if n == "ShopGlass" then 5 else 2
			for k = 0, count - 1 do
				local y = p.y - p.h / 2 + (k + 0.5) * p.h / count
				box(out, "NailedBoard", "Block", p.u, y, z + k * 0.03, p.w + 0.9, 1.05, 0.22, if (k + seed) % 3 == 0 then "#7d6a55" elseif (k + seed) % 3 == 1 then "#8b7760" else "#6e5c48", "WoodPlanks", { lod = "near", rz = (hash(seed, k) - 0.5) * 0.16 })
				for _, e in { -1, 1 } do
					box(out, "Nail", "Cylinder", p.u + e * p.w * 0.46, y + (hash(seed, k) - 0.5) * 0.16 * e * p.w * 0.46, z - 0.14, 0.08, 0.22, 0.22, "#3a3f45", "Metal", { lod = "fine", ry = HALF_PI })
				end
			end
			box(out, "NailedBoard", "Block", p.u, p.y, z - 0.25, math.sqrt(p.w ^ 2 + p.h ^ 2) * 0.86, 1, 0.22, "#94806a", "WoodPlanks", { lod = "near", rz = (if seed % 2 == 0 then 1 else -1) * math.atan2(p.h, p.w) * 0.8 })
		end
	end
	-- The doors, shut: two dark leaves with panels (their chain is Places.eastChain).
	for _, e in { -1, 1 } do
		box(out, "SealedDoor", "Block", e * 1.55, 5.05, -0.2, 3, 10.1, 0.5, "#2d221a", "Wood", { lod = "both", solid = true })
		for q = 0, 1 do
			box(out, "DoorPanel", "Block", e * 1.55, 2.7 + q * 4.6, -0.5, 2, 3.6, 0.12, "#3a2c21", "Wood", { lod = "near" })
		end
		post(out, "DoorPull", e * 0.45, 4.3, -0.75, 1.6, 0.24, BRASS, "Metal", { lod = "near" })
	end
	post(out, "ClosedPost", 7.5, 0, -7.6, 6.4, 0.45, BEAM, "Wood", { lod = "near", solid = true })
	post(out, "ClosedPost", 14.5, 0, -7.6, 6.4, 0.45, BEAM, "Wood", { lod = "near", solid = true })
	box(out, "ClosedBoard", "Block", 11, 5, -7.95, 9.4, 2.6, 0.3, "#6e2323", "Wood", { lod = "near", text = "CLOSED SINCE 1931", tc = "#ffe9b0", font = "LuckiestGuy" })
	box(out, "ClosedSnow", "Block", 11, 6.45, -7.85, 9.6, 0.3, 0.6, SNOW, "Snow", { lod = "fine" })
	-- Drifts against the wall, deep at the corners.
	for k = 0, 9 do
		local a = -26 + k * 5.8
		if math.abs(a) > 4.5 then
			local r = 5 + 3.4 * hash(k, 77)
			box(out, "Drift", "Ball", a, 0.1, -1.6, r * 1.6, r * 0.75, r * 1.1, SNOW, "Snow", { lod = "both" })
		end
	end
	return out
end

-- The corner tower between the library and the east wing: stone below, timber above with windows on
-- its open faces, a steep roof with a gable on each side, a brass weather vane.
local TOWER_AT = inside(LODGE, -93, 12, 0)
local TOWER_W = 19
local function tower(): { Piece }
	local out: Out = {}
	local W = TOWER_W
	local L = LODGE_LOOK
	local storeys = 3
	local top = H1 + storeys * H2 + 3
	box(out, "TowerBase", "Block", 0, H1 / 2 - 0.8, 0, W, H1 + 1.6, W, STONE, "Cobblestone", { lod = "both", solid = true })
	box(out, "TowerCourse", "Block", 0, H1 + 0.45, 0, W + 1, 0.84, W + 1, "#a7a9ad", "Slate", { lod = "near" })
	box(out, "TowerWall", "Block", 0, (H1 + top) / 2, 0, W - 0.6, top - H1, W - 0.6, L[2], "WoodPlanks", { lod = "both", solid = true })
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			box(out, "TowerPost", "Block", sx * (W / 2 - 0.4), (H1 + top) / 2, sz * (W / 2 - 0.4), 1.2, top - H1, 1.2, BEAM, "Wood", { lod = "both" })
			for k = 0, 5 do
				box(out, "TowerQuoin", "Block", sx * (W / 2 - 0.6), 1.6 + k * 2.6, sz * (W / 2 - 0.6), if k % 2 == 0 then 2.8 else 1.8, 2.3, if k % 2 == 0 then 1.8 else 2.8, "#a7a9ad", "Slate", { lod = "near" })
			end
		end
	end
	-- (Four faces, each turned a quarter from the last: windows with trim, the top row arched taller.)
	for f = 0, 3 do
		local ang = f * HALF_PI
		local nx, nz = math.sin(ang), math.cos(ang)
		local function face(n: string, s: string, a: number, y: number, outBy: number, w: number, h: number, d: number, c: string, m: string, extra: any)
			extra.ry = ang + (extra.ry or 0)
			box(out, n, s, nx * (W / 2 - 0.3 + outBy) + nz * a, y, nz * (W / 2 - 0.3 + outBy) - nx * a, w, h, d, c, m, extra)
		end
		for st = 0, storeys - 1 do
			local y = H1 + st * H2 + 6.2
			local tall = if st == storeys - 1 then 6.6 else 4.8
			for _, a in { -4, 4 } do
				face("TowerFrame", "Block", a, y, 0.06, 4.2, tall + 0.8, 0.12, L[3], "Wood", { lod = "near" })
				face("TowerGlass", "Block", a, y, 0.16, 3.4, tall, 0.12, "#33505e", "Glass", { lod = "near", t = 0.15, room = "hotel" })
				face("TowerBar", "Block", a, y, 0.26, 0.24, tall, 0.1, L[3], "Wood", { lod = "fine" })
				face("TowerBar", "Block", a, y, 0.26, 3.4, 0.24, 0.1, L[3], "Wood", { lod = "fine" })
				face("TowerSill", "Block", a, y - tall / 2 - 0.5, 0.35, 4.8, 0.35, 0.8, L[3], "Wood", { lod = "near" })
				face("TowerSillSnow", "Block", a, y - tall / 2 - 0.24, 0.4, 4.6, 0.2, 0.6, SNOW, "Snow", { lod = "fine" })
			end
			if st > 0 then
				face("TowerBand", "Block", 0, H1 + st * H2 + 0.5, 0.1, W - 0.4, 0.7, 0.5, L[3], "Wood", { lod = "near" })
			end
		end
	end
	-- The roof: two steep gables crossing, snow on each slope.
	local half = W / 2 + 1.8
	local rise = half * 1.15
	local len, ang = math.sqrt(half * half + rise * rise), math.atan2(rise, half)
	for turn = 0, 1 do
		local alongZ = turn == 0
		for _, e in { -1, 1 } do
			local function slab(n: string, up: number, th: number, wid: number, slope: number, c: string, m: string)
				if alongZ then
					box(out, n, "Block", e * half / 2, top + rise / 2 + up, 0, slope, th, wid, c, m, { lod = "both", rz = -e * ang })
				else
					box(out, n, "Block", 0, top + rise / 2 + up, e * half / 2, wid, th, slope, c, m, { lod = "both", rx = e * ang })
				end
			end
			slab("TowerRoof", 0.1, 0.6, W + 3, len + 0.2, L[5], "WoodPlanks")
			slab("TowerSnow", 0.75, 0.7, W + 2.7, len - 0.5, SNOW, "Snow")
			-- The four gables' boards and a round window in each.
			Town.gable(out, "TowerGable", if alongZ then "x" else "z", if alongZ then 0 else e * (W / 2 - 0.2), top, if alongZ then e * (W / 2 - 0.2) else 0, W / 2, half, rise, 0.7, L[2], "both")
			local wx, wz = if alongZ then 0 else e * (W / 2 + 0.3), if alongZ then e * (W / 2 + 0.3) else 0
			box(out, "TowerRound", "Cylinder", wx, top + rise * 0.3, wz, 0.2, 3.2, 3.2, "#33505e", "Glass", { lod = "near", ry = if alongZ then HALF_PI else 0, lamp = "#ffcf8a" })
			box(out, "TowerRoundRim", "Cylinder", wx * 0.99, top + rise * 0.3, wz * 0.99, 0.16, 4, 4, L[3], "Wood", { lod = "near", ry = if alongZ then HALF_PI else 0 })
			for _, q in { -1, 1 } do
				if alongZ then
					box(out, "TowerBarge", "Block", q * half / 2, top + rise / 2 - 0.4, e * (W / 2 + 1.5), len, 0.8, 0.3, L[3], "Wood", { lod = "near", rz = -q * ang })
				else
					box(out, "TowerBarge", "Block", e * (W / 2 + 1.5), top + rise / 2 - 0.4, q * half / 2, 0.3, 0.8, len, L[3], "Wood", { lod = "near", rx = q * ang })
				end
			end
		end
	end
	local peak = top + rise
	box(out, "TowerFinial", "Ball", 0, peak + 1.4, 0, 2, 2, 2, BRASS, "Metal", { lod = "near" })
	post(out, "VanePole", 0, peak + 1.4, 0, 6.5, 0.3, IRON, "Metal", { lod = "near" })
	rod(out, "VaneArm", { -2.6, peak + 6, 0 }, { 2.6, peak + 6, 0 }, 0.24, BRASS, "Metal", { lod = "near" })
	box(out, "VaneTip", "Block", 2.7, peak + 6, 0, 0.9, 0.9, 0.12, BRASS, "Metal", { lod = "near", rz = math.pi / 4 })
	box(out, "VaneTail", "Block", -2.7, peak + 6, 0, 1.3, 1.3, 0.12, BRASS, "Metal", { lod = "near" })
	return out
end

-- The court before the lodge: setts with a pale border round a turning circle, the frozen fountain
-- in its middle, lamps, banks of ploughed snow, a sleigh by the door, the lodge's board on the drive.
local COURT = { x0 = -84, x1 = 62, z0 = -74, z1 = -4 }
local FOUNTAIN = { x = 0, z = -40, r = 8.5 }
Places.FOUNTAIN = FOUNTAIN
local function court(): { Piece }
	local out: Out = {}
	local C = COURT
	local nx, nz = 5, 3
	local w, d = (C.x1 - C.x0) / nx, (C.z1 - C.z0) / nz
	for i = 0, nx - 1 do
		for j = 0, nz - 1 do
			box(out, "Court", "Block", C.x0 + (i + 0.5) * w, -0.6, C.z0 + (j + 0.5) * d, w + 0.02, 1.1, d + 0.02, "#a79f94", "Cobblestone", { lod = "both", solid = true })
		end
	end
	local cx, cz = (C.x0 + C.x1) / 2, (C.z0 + C.z1) / 2
	for _, e in { -1, 1 } do
		box(out, "CourtBorder", "Block", e * ((C.x1 - C.x0) / 2 - 1) + cx, -0.02, cz, 2, 0.06, C.z1 - C.z0, "#d9d2c5", "Pavement", { lod = "near" })
	end
	box(out, "CourtBorder", "Block", cx, -0.02, C.z1 - 1, C.x1 - C.x0 - 4, 0.06, 2, "#d9d2c5", "Pavement", { lod = "near" })
	for _, e in { -1, 1 } do
		-- (Open where the Lodge Road comes in.)
		local x0, x1 = if e < 0 then C.x0 + 2 else 15, if e < 0 then -15 else C.x1 - 2
		box(out, "CourtBorder", "Block", (x0 + x1) / 2, -0.02, C.z0 + 1, x1 - x0, 0.06, 2, "#d9d2c5", "Pavement", { lod = "near" })
		Town.snowBank(out, (x0 + x1) / 2, -0.4, C.z0 - 2.4, x1 - x0 - 6, HALF_PI, 21 + e)
	end
	-- A ring of pale setts round the fountain.
	for k = 0, 23 do
		local t = (k + 0.5) / 24 * math.pi * 2
		local r = FOUNTAIN.r + 2.6
		box(out, "FountainRing", "Block", FOUNTAIN.x + math.sin(t) * r, -0.02, FOUNTAIN.z + math.cos(t) * r, 2 * r * math.tan(math.pi / 24) + 0.35, 0.08, 1.8, "#d9d2c5", "Pavement", { lod = "near", ry = t })
	end
	for _, q in { { -24, -66 }, { 24, -66 }, { -24, -13 }, { 24, -13 }, { 56, -40 }, { -70, -66 } } do
		Town.plazaLamp(out, q[1], -0.05, q[2])
	end
	for _, e in { -1, 1 } do
		Town.bench(out, e * 40, -0.05, -9, math.pi)
	end
	Town.snowman(out, 49, -0.05, -62, math.pi * 0.2, 3)
	return out
end

local function fountain(): { Piece }
	local out: Out = {}
	local R = FOUNTAIN.r
	local n = 16
	for k = 0, n - 1 do
		local t = (k + 0.5) / n * math.pi * 2
		local seg = 2 * R * math.tan(math.pi / n) + 0.3
		box(out, "Basin", "Block", math.sin(t) * R, 1, math.cos(t) * R, seg, 2.2, 1.2, "#b7b2a8", "Limestone", { lod = "both", ry = t, solid = true })
		box(out, "BasinLip", "Block", math.sin(t) * R, 2.2, math.cos(t) * R, seg + 0.2, 0.4, 1.7, "#cfcabf", "Limestone", { lod = "near", ry = t })
		box(out, "BasinSnow", "Block", math.sin(t) * R, 2.48, math.cos(t) * R, seg, 0.24, 1.3, SNOW, "Snow", { lod = "near", ry = t })
	end
	post(out, "BasinIce", 0, 1.1, 0, 0.5, R * 2 - 0.8, "#bfe3f2", "Ice", { lod = "both" })
	post(out, "FountainStem", 0, 1, 0, 4.6, 2.4, "#b7b2a8", "Limestone", { lod = "near", solid = true })
	post(out, "FountainDish", 0, 5.4, 0, 0.8, 8, "#cfcabf", "Limestone", { lod = "both" })
	post(out, "DishIce", 0, 6.15, 0, 0.25, 7.2, "#d5eef8", "Ice", { lod = "near" })
	-- The water frozen as it fell: a curtain of icicles round the dish, thick stems to the basin.
	for k = 0, 17 do
		local t = k / 18 * math.pi * 2
		local ih = 1.6 + 2.8 * hash(k, 31)
		box(out, "FrozenFall", "Wedge", math.sin(t) * 3.9, 5.9 - ih / 2, math.cos(t) * 3.9, 0.8, ih, 0.6, ICICLE, "Ice", { lod = "near", rx = math.pi, ry = t, t = 0.15 })
		if k % 3 == 0 then
			post(out, "FrozenStream", math.sin(t) * 4, 1.4, math.cos(t) * 4, 4.4, 0.7, "#d5eef8", "Ice", { lod = "near", t = 0.15 })
			box(out, "FrozenSplash", "Ball", math.sin(t) * 4, 1.6, math.cos(t) * 4, 2, 0.8, 2, "#e6f5fb", "Ice", { lod = "fine" })
		end
	end
	-- Augustin Vale in bronze: racing coat and helmet, goggles, one arm up with a ski pin in it.
	local BR, BD = "#7a5a34", "#5f4527"
	box(out, "StatuePlinth", "Block", 0, 7.4, 0, 3.2, 2.2, 3.2, "#b7b2a8", "Limestone", { lod = "near" })
	for _, e in { -1, 1 } do
		box(out, "StatueBoot", "Block", e * 0.6, 8.9, -0.2, 0.9, 0.8, 1.6, BD, "Metal", { lod = "near" })
		post(out, "StatueLeg", e * 0.6, 9.1, 0, 2.7, 0.95, BR, "Metal", { lod = "near" })
	end
	box(out, "StatueCoat", "Block", 0, 12.4, 0, 2.5, 2.2, 1.5, BR, "Metal", { lod = "near" })
	box(out, "StatueChest", "Block", 0, 14.1, 0, 2.7, 1.9, 1.55, BR, "Metal", { lod = "near" })
	box(out, "StatueBelt", "Block", 0, 13.1, 0, 2.65, 0.4, 1.65, BD, "Metal", { lod = "fine" })
	box(out, "StatueScarf", "Block", 0, 15.2, 0, 1.6, 0.6, 1.6, BD, "Metal", { lod = "near" })
	box(out, "StatueScarfEnd", "Block", 0.9, 14.3, 1, 0.7, 2, 0.25, BD, "Metal", { lod = "fine", rx = -0.5 })
	box(out, "StatueHead", "Ball", 0, 16.4, 0, 1.8, 1.9, 1.8, BR, "Metal", { lod = "near" })
	box(out, "StatueHelmet", "Ball", 0, 16.75, 0.08, 1.95, 1.6, 1.95, BD, "Metal", { lod = "near" })
	for _, e in { -0.42, 0.42 } do
		box(out, "StatueGoggle", "Cylinder", e, 16.6, -0.9, 0.2, 0.7, 0.7, BRASS, "Metal", { lod = "fine", ry = HALF_PI })
	end
	span(out, "StatueArm", "Block", { 1.4, 14.8, 0 }, { 2.3, 17.6, -0.4 }, 0.75, 0.75, BR, "Metal", { lod = "near" })
	box(out, "StatueHand", "Ball", 2.4, 17.9, -0.45, 0.85, 0.85, 0.85, BR, "Metal", { lod = "fine" })
	box(out, "StatuePin", "Cylinder", 2.45, 18.9, -0.45, 0.2, 1.3, 1.3, "#e8c14a", "Metal", { lod = "near", ry = HALF_PI })
	span(out, "StatueArm", "Block", { -1.4, 14.8, 0 }, { -1.9, 12.6, -0.5 }, 0.75, 0.75, BR, "Metal", { lod = "near" })
	box(out, "StatueSnow", "Ball", 0, 17.6, 0.05, 1.5, 0.5, 1.5, SNOW, "Snow", { lod = "fine" })
	box(out, "StatueSnow", "Block", 0, 8.6, 0, 3.1, 0.25, 3.1, SNOW, "Snow", { lod = "fine" })
	-- The plaque on the basin, on the side you drive in from.
	box(out, "StatuePlaque", "Block", 0, 1.25, -R - 0.75, 6.4, 1.5, 0.2, "#4a3a1e", "Metal", { lod = "near", text = "AUGUSTIN VALE 1931", tc = "#ffe7a6", font = "LuckiestGuy", noFrame = true })
	return out
end

-- A horse-drawn sleigh, parked: curled runners, a deep red body with gold lines, a blanket, cases.
local function sleigh(out: Out, x: number, y: number, z: number)
	local RED = "#8e1f28"
	for _, e in { -1.7, 1.7 } do
		box(out, "SleighRunner", "Block", x + e, y + 0.4, z, 0.35, 0.35, 9, BRASS, "Metal", { lod = "near" })
		local last = { x + e, y + 0.4, z - 4.5 }
		for k = 1, 4 do
			local t = k / 4 * math.pi * 0.85
			local p = { x + e, y + 0.4 + 1.3 * (1 - math.cos(t)), z - 4.5 - 1.3 * math.sin(t) }
			span(out, "RunnerCurl", "Block", last, p, 0.35, 0.35, BRASS, "Metal", { lod = "near" })
			last = p
		end
		for _, f in { -2.4, 2.4 } do
			post(out, "SleighStrut", x + e, y + 0.5, z + f, 1.3, 0.26, BRASS, "Metal", { lod = "fine" })
		end
	end
	box(out, "SleighBed", "Block", x, y + 2, z, 4, 0.5, 7.6, RED, "Wood", { lod = "both", solid = true })
	for _, e in { -1, 1 } do
		box(out, "SleighSide", "Block", x + e * 2, y + 3.1, z + 0.6, 0.3, 2, 6.4, RED, "Wood", { lod = "near" })
		box(out, "SleighLine", "Block", x + e * 2.17, y + 3.5, z + 0.6, 0.06, 0.2, 6, BRASS, "Metal", { lod = "fine" })
		box(out, "SleighSwoop", "Wedge", x + e * 2, y + 4.6, z + 2.6, 0.3, 1.1, 2.4, RED, "Wood", { lod = "near" })
	end
	box(out, "SleighBack", "Block", x, y + 4, z + 3.9, 4.2, 4, 0.35, RED, "Wood", { lod = "near", rx = 0.12 })
	box(out, "SleighDash", "Block", x, y + 3, z - 3.5, 4.2, 2, 0.3, RED, "Wood", { lod = "near", rx = -0.35 })
	box(out, "SleighSeat", "Block", x, y + 3, z + 2.3, 3.6, 1, 2.2, "#3b2718", "Leather", { lod = "near" })
	box(out, "SleighRug", "Block", x, y + 3.6, z + 1.8, 3.4, 0.25, 2.6, "#23402f", "Fabric", { lod = "near" })
	box(out, "SleighRugBand", "Block", x, y + 3.75, z + 1.4, 3.42, 0.04, 0.5, "#e8dcc0", "Fabric", { lod = "fine" })
	box(out, "SleighCase", "Block", x - 0.8, y + 3, z - 1.6, 1.5, 1.6, 2.2, "#5a3a22", "Leather", { lod = "near" })
	box(out, "SleighCase", "Block", x + 0.9, y + 2.8, z - 1.4, 1.4, 1.2, 2, "#2f4f7a", "Leather", { lod = "near" })
	for _, e in { -1, 1 } do
		box(out, "SleighLantern", "Block", x + e * 2.3, y + 4.6, z - 3.2, 0.7, 1, 0.7, "#ffe9b8", "SmoothPlastic", { lod = "near", lamp = "#ffd890" })
		box(out, "SleighLanternCap", "Block", x + e * 2.3, y + 5.2, z - 3.2, 0.9, 0.2, 0.9, IRON, "Metal", { lod = "fine" })
	end
end

-- The terrace off the dining room's end: a timber deck round a fire bowl, deep wooden chairs with
-- blankets, a rail, strings of lights.
local TERRACE = { x = 108, z = 6 }
Places.TERRACE = TERRACE
local function terrace(): { Piece }
	local out: Out = {}
	local W, D = 34, 40
	for k = 0, 9 do
		box(out, "Deck", "Block", 0, -0.25, -D / 2 + (k + 0.5) * D / 10, W, 0.7, D / 10 - 0.06, if k % 2 == 0 then "#8a6242" else "#7d5839", "WoodPlanks", { lod = "both", solid = true })
	end
	local function rail(x0: number, z0: number, x1: number, z1: number)
		local n = math.max(2, math.floor(math.sqrt((x1 - x0) ^ 2 + (z1 - z0) ^ 2) / 5))
		for k = 0, n do
			post(out, "RailPost", x0 + (x1 - x0) * k / n, 0, z0 + (z1 - z0) * k / n, 3.4, 0.45, BEAM, "Wood", { lod = "near", solid = true })
		end
		for _, y in { 1.4, 2.4, 3.4 } do
			span(out, "Rail", "Block", { x0, y, z0 }, { x1, y, z1 }, 0.3, 0.3, "#7a4e2e", "Wood", { lod = "near" })
		end
		span(out, "RailSnow", "Block", { x0, 3.65, z0 }, { x1, 3.65, z1 }, 0.4, 0.22, SNOW, "Snow", { lod = "fine" })
	end
	rail(W / 2 - 0.4, -D / 2 + 0.4, W / 2 - 0.4, D / 2 - 0.4)
	rail(-W / 2 + 0.4, D / 2 - 0.4, W / 2 - 0.4, D / 2 - 0.4)
	-- The fire bowl.
	for k = 0, 9 do
		local t = (k + 0.5) / 10 * math.pi * 2
		box(out, "FireStone", "Block", math.sin(t) * 3, 0.9 + (k % 2) * 0.12, math.cos(t) * 3, 2, 1.7, 1.2, if k % 2 == 0 then STONE else "#7d7f84", "Cobblestone", { lod = "near", ry = t, solid = true })
	end
	post(out, "FireAsh", 0, 0.1, 0, 1, 5, "#2b2622", "Slate", { lod = "near" })
	for k = 0, 3 do
		box(out, "FireLog", "Cylinder", 0, 1.4 + (k % 2) * 0.4, 0, 4, 0.7, 0.7, "#5a3d26", "Wood", { lod = "near", ry = k * 0.8, rz = 0.12 })
	end
	for k = 0, 5 do
		local t = k / 6 * math.pi * 2
		local h = 1.4 + hash(k, 12)
		box(out, "Flame", "Ball", math.sin(t) * 0.9, 1.8 + h / 2, math.cos(t) * 0.9, 0.9, h * 1.5, 0.9, if k % 2 == 0 then "#ff9a3d" else "#ffcf5a", "Neon", { lod = "near", lamp = "#ffb067", t = 0.1 })
	end
	-- Deep chairs in a ring, sloping back, a blanket over every other one.
	for k = 0, 5 do
		local t = (k + 0.5) / 6 * math.pi * 2
		local r = 8.4
		local cx, cz = math.sin(t) * r, math.cos(t) * r
		local fx, fz = -math.sin(t), -math.cos(t)
		local ry = t
		local function part(n: string, f: number, s: number, y: number, w: number, h: number, d: number, c: string, m: string, rx: number?)
			box(out, n, "Block", cx + fx * f + fz * s, y, cz + fz * f - fx * s, w, h, d, c, m, { lod = "near", ry = ry, rx = rx })
		end
		part("LogChairSeat", 0, 0, 1.5, 2.6, 0.3, 2.6, "#9c6b40", "WoodPlanks", 0.14)
		part("LogChairBack", -1.5, 0, 3, 2.6, 3.4, 0.3, "#9c6b40", "WoodPlanks", 0.3)
		for _, e in { -1, 1 } do
			part("LogChairArm", 0.1, e * 1.5, 2.6, 0.7, 0.2, 3, "#8a5a33", "Wood")
			part("LogChairLeg", 1.2, e * 1.5, 1.3, 0.4, 2.5, 0.4, "#8a5a33", "Wood")
			part("LogChairLeg", -1.1, e * 1.3, 0.9, 0.4, 1.7, 0.4, "#8a5a33", "Wood")
		end
		if k % 2 == 0 then
			local c = ({ "#8e1f28", "#23402f", "#24405e" })[k / 2 + 1]
			part("ChairBlanket", -1.35, 0.3, 3.7, 2, 2.3, 0.4, c, "Fabric", 0.3)
			part("ChairBlanketStripe", -1.12, 0.3, 3.4, 2.02, 0.35, 0.42, "#f3ead6", "Fabric", 0.3)
		end
	end
	-- Lights strung over it on four posts.
	local P = { { -W / 2 + 1, -D / 2 + 1 }, { W / 2 - 1, -D / 2 + 1 }, { W / 2 - 1, D / 2 - 1 }, { -W / 2 + 1, D / 2 - 1 } }
	for i, p in P do
		post(out, "LightPost", p[1], 0, p[2], 10.5, 0.5, BEAM, "Wood", { lod = "both", solid = true })
		local q = P[i % 4 + 1]
		Kit.lights(out, { p[1], 10.2, p[2] }, { q[1], 10.2, q[2] }, 2, i)
	end
	return out
end

-- The lodge's board on the drive, before the court.
local function driveSign(): { Piece }
	local out: Out = {}
	for _, e in { -1, 1 } do
		box(out, "DriveFoot", "Block", e * 7.4, 1.4, 0, 2.6, 4, 2.6, STONE, "Cobblestone", { lod = "both", solid = true })
		box(out, "DriveFootSnow", "Block", e * 7.4, 3.5, 0, 2.8, 0.35, 2.8, SNOW, "Snow", { lod = "near" })
		post(out, "DrivePost", e * 7.4, 3, 0, 8, 1, "#6b4428", "Wood", { lod = "both", solid = true })
	end
	box(out, "DriveBeam", "Block", 0, 11.2, 0, 18, 0.9, 1, "#6b4428", "Wood", { lod = "both" })
	box(out, "DriveBeamSnow", "Block", 0, 11.8, 0, 17.8, 0.4, 1.1, SNOW, "Snow", { lod = "near" })
	box(out, "DriveSign", "Block", 0, 8.4, 0, 13, 3, 0.4, "#23402f", "Wood", { lod = "near", text = "HOLLOWMERE LODGE", tc = "#ffe7a6", font = "LuckiestGuy", both = true })
	box(out, "DriveSubSign", "Block", 0, 5.6, 0, 9, 1.7, 0.35, "#6e2323", "Wood", { lod = "near", text = "GUESTS WELCOME", tc = "#ffe9b0", font = "LuckiestGuy", both = true })
	for _, e in { -4.6, 4.6 } do
		span(out, "SignChain", "Block", { e, 10.8, 0 }, { e, 9.9, 0 }, 0.16, 0.16, IRON, "Metal", { lod = "fine" })
	end
	return out
end

-- ---- Steamvale ---------------------------------------------------------------------------------------

-- A hot pool, r across its middle: a rim of boulders with snow on the outer ones, milky blue water
-- deep enough to wade into, a stone step in, a low deck.
Places.POOLS = {
	{ x = -46, z = 4, r = 17, y = 2.3 },
	{ x = -80, z = -18, r = 12, y = 2.3 },
	{ x = 50, z = 2, r = 13, y = 2.3 },
	{ x = 72, z = -28, r = 9, y = 2.3 },
}
-- Steamvale's boardwalks { x0, z0, x1, z1 }, lamps and towel racks { x, z }: the pools' outer boulders
-- keep off them.
local WALKS = { { -52, -30, -80, -36 }, { -46, -17.4, -46, -23 }, { 39, -20, 50, -15 }, { 39, -27, 58, -44 }, { 56, -44, 75, -44 } }
local STEAM_LAMPS = { { -34, -74 }, { 34, -74 }, { -21, -10 }, { 28, -10 }, { -64, -40 }, { 61, -49 } }
local TOWELS = { { -31, -14 }, { 34, -14.5 } }
local function inTheWay(x: number, z: number, r: number): boolean
	for _, w in WALKS do
		local dx, dz = w[3] - w[1], w[4] - w[2]
		local t = math.clamp(((x - w[1]) * dx + (z - w[2]) * dz) / (dx * dx + dz * dz), 0, 1)
		if math.sqrt((x - w[1] - dx * t) ^ 2 + (z - w[2] - dz * t) ^ 2) < r + 3 then
			return true
		end
	end
	for _, l in STEAM_LAMPS do
		if math.sqrt((x - l[1]) ^ 2 + (z - l[2]) ^ 2) < r + 1.4 then
			return true
		end
	end
	for _, t in TOWELS do
		if math.sqrt((x - t[1]) ^ 2 + (z - t[2]) ^ 2) < r + 3.2 then
			return true
		end
	end
	return false
end

local function pool(q: { [string]: number }, seed: number): { Piece }
	local out: Out = {}
	local R = q.r
	local n = math.floor(R * 2 * math.pi / 3.4)
	local gap = math.pi -- (the step's side: towards the court, -z)
	for k = 0, n - 1 do
		local t = k / n * math.pi * 2
		local off = math.abs((t - gap + math.pi) % (math.pi * 2) - math.pi)
		if off * R < 3.4 then
			continue
		end
		local s = 3.6 + 1.7 * hash(seed, k)
		local rr = R + s * 0.22
		local c = ({ "#8a8178", "#7a736c", "#978d82" })[k % 3 + 1]
		box(out, "PoolRock", "Ball", math.sin(t) * rr, 0.9, math.cos(t) * rr, s * 1.25, s * 0.95, s, c, "Slate", { lod = "both", ry = t, solid = true })
		if k % 2 == 0 then
			-- (An outer boulder behind, snow on its top: the steam keeps the inner ones bare.)
			local s2 = 3 + 2.4 * hash(seed + 5, k)
			local r2 = R + s + s2 * 0.4
			if inTheWay(q.x + math.sin(t) * r2, q.z + math.cos(t) * r2, s2 * 0.7) then
				continue
			end
			box(out, "PoolBoulder", "Ball", math.sin(t) * r2, 0.5, math.cos(t) * r2, s2 * 1.4, s2, s2 * 1.2, "#6f6a66", "Slate", { lod = "near", ry = t * 2 })
			box(out, "BoulderSnow", "Ball", math.sin(t) * r2, 0.5 + s2 * 0.24, math.cos(t) * r2, s2 * 1.2, s2 * 0.62, s2 * 1.02, SNOW, "Snow", { lod = "near", ry = t * 2 })
		end
	end
	-- The water: a teal bed under a pale milky sheet.
	post(out, "PoolBed", 0, 0.1, 0, 0.3, R * 2, "#2f8f97", "Slate", { lod = "both" })
	post(out, "PoolWater", 0, q.y - 0.2, 0, 0.2, R * 2 - 0.6, "#7fd6d8", "Glass", { lod = "both", t = 0.3 })
	for k = 0, 2 do
		box(out, "PoolStep", "Block", 0, 0.35 + k * 0.72, -R - 3.4 + k * 1.5, 5.6, 0.75, 1.7, "#a39a8e", "Slate", { lod = "near", solid = true })
	end
	box(out, "PoolStep", "Block", 0, 0.6, -R + 0.8, 5.6, 1, 1.8, "#a39a8e", "Slate", { lod = "near", solid = true })
	for _, e in { -1, 1 } do
		post(out, "StepRailPost", e * 3.2, 0, -R - 3.2, 3.6, 0.3, BRASS, "Metal", { lod = "near" })
		post(out, "StepRailPost", e * 3.2, 1.8, -R + 0.8, 3.2, 0.3, BRASS, "Metal", { lod = "near" })
		span(out, "StepRail", "Block", { e * 3.2, 3.6, -R - 3.2 }, { e * 3.2, 5, -R + 0.8 }, 0.3, 0.3, BRASS, "Metal", { lod = "near" })
	end
	return out
end

-- What stands about Steamvale: the paved court at the road's end, a boardwalk to the pools, towel
-- racks, lanterns, a hot spring vent with coloured rings, its board.
local function steamCourt(): { Piece }
	local out: Out = {}
	-- (Its -x end meets the Steamvale Road's; past z -22 it narrows between the pools to the door, so
	-- no paving shows under the water.)
	local function pave(x0: number, x1: number, z0: number, z1: number, n: number, m: number)
		local w, d = (x1 - x0) / n, (z1 - z0) / m
		for i = 0, n - 1 do
			for j = 0, m - 1 do
				box(out, "SpringCourt", "Block", x0 + (i + 0.5) * w, -0.6, z0 + (j + 0.5) * d, w + 0.02, 1.1, d + 0.02, "#b0a89c", "Cobblestone", { lod = "both", solid = true })
			end
		end
	end
	pave(-53.5, 39.5, -78, -22, 3, 2)
	pave(-34, 38, -22, -12, 2, 1)
	pave(-23, 30, -12, -4, 2, 1)
	local lay = 0
	local function walk(x0: number, z0: number, x1: number, z1: number)
		lay += 0.03 -- (each a hair lower than the last where two meet)
		local l = math.sqrt((x1 - x0) ^ 2 + (z1 - z0) ^ 2)
		local ry = math.atan2(x1 - x0, z1 - z0)
		local n = math.floor(l / 1.7)
		for k = 0, n - 1 do
			local t = (k + 0.5) / n
			box(out, "WalkBoard", "Block", x0 + (x1 - x0) * t, -0.09 - lay, z0 + (z1 - z0) * t, 5.4, 0.35, l / n - 0.12, if k % 3 == 0 then "#8a6242" elseif k % 3 == 1 then "#7d5839" else "#94694a", "WoodPlanks", { lod = "near", ry = ry, solid = true })
		end
	end
	for _, w in WALKS do
		walk(w[1], w[2], w[3], w[4])
	end
	for _, q in STEAM_LAMPS do
		Town.plazaLamp(out, q[1], -0.05, q[2])
	end
	-- Towel racks by the pools: folded white and coral towels over rails.
	for i, q in TOWELS do
		for _, e in { -2.4, 2.4 } do
			post(out, "TowelPost", q[1] + e, 0, q[2], 4.4, 0.4, BEAM, "Wood", { lod = "near" })
		end
		for r = 0, 1 do
			rod(out, "TowelRail", { q[1] - 2.6, 2.4 + r * 1.8, q[2] }, { q[1] + 2.6, 2.4 + r * 1.8, q[2] }, 0.24, BRASS, "Metal", { lod = "near" })
			for k = 0, 2 do
				box(out, "Towel", "Block", q[1] - 1.5 + k * 1.5, 1.95 + r * 1.8, q[2], 1.2, 1.3, 0.45, if (k + r + i) % 3 == 0 then "#f3a8a0" elseif (k + r + i) % 3 == 1 then "#ffffff" else "#9fd6d2", "Fabric", { lod = "near" })
			end
		end
	end
	-- The vent: a small cone of mineral rings, orange to blue, that the steam comes from.
	for k, c in { "#c9763a", "#d9a35f", "#e6d8a8", "#7fc7b8", "#3fa7b5" } do
		post(out, "VentRing", 0, -0.2 + k * 0.32, 38, 0.45, 15 - k * 2.4, c, "Slate", { lod = "both", solid = k < 3 })
	end
	return out
end

-- The springs' board, by the road as it comes in.
local function springSign(): { Piece }
	local out: Out = {}
	for _, e in { -5.2, 5.2 } do
		post(out, "SpringPost", e, -0.6, 0, 9, 0.8, "#6b4428", "Wood", { lod = "both", solid = true })
	end
	box(out, "SpringSign", "Block", 0, 6.4, 0, 11, 2.7, 0.4, "#1f5a62", "Wood", { lod = "near", text = "STEAMVALE", tc = "#ffffff", font = "LuckiestGuy", both = true })
	box(out, "SpringRules", "Block", 0, 3.4, 0, 8.6, 1.7, 0.35, "#6b4428", "Wood", { lod = "near", text = "HOT SPRINGS", tc = "#fff4e0", font = "LuckiestGuy", both = true })
	box(out, "SpringSignSnow", "Block", 0, 8.3, 0, 12, 0.4, 0.9, SNOW, "Snow", { lod = "near" })
	return out
end

-- ---- Lake Glassmere --------------------------------------------------------------------------------

-- The four ice fishing huts: { u, v, way they face (turn), colour }.
Places.FISHING = {
	{ 1010, 9905, 0.35, "#b3392f", "FRESH FISH" },
	{ 1052, 9898, -0.3, "#1f6f8f" },
	{ 1090, 9908, 0.1, "#d99a2b" },
	{ 1040, 9868, 2.6, "#3f7a4f" },
} :: { { any } }
-- The frame of fishing hut i (its +z out of its back), on the ice.
function Places.fishingFrame(i: number): Frame
	local f = Places.FISHING[i]
	local turn = f[3] :: number
	return frameAt(f[1] :: number, f[2] :: number, math.sin(turn), math.cos(turn), Snow.LAKE.y)
end
-- A wall with real window openings: at `at` across its thickness, from a0 to a1 along it (along x, or
-- along z if `side`), floor to top y0 to y1. holes: { a, y, w, h }, each given a trimmed frame round it
-- and see-through glass in the wall's middle.
local function pierced(out: Out, n: string, side: boolean, at: number, a0: number, a1: number, y0: number, y1: number, thick: number, holes: { { number } }, c: string, trim: string, pane: string, extra: { [string]: any })
	local function put(name: string, u0: number, u1: number, v0: number, v1: number, d: number, col: string, m: string, e: { [string]: any })
		local a, y, w, h = (u0 + u1) / 2, (v0 + v1) / 2, u1 - u0, v1 - v0
		if side then
			box(out, name, "Block", at, y, a, d, h, w, col, m, e)
		else
			box(out, name, "Block", a, y, at, w, h, d, col, m, e)
		end
	end
	local cuts = {}
	for _, q in holes do
		table.insert(cuts, { q[1] - q[3] / 2, q[1] + q[3] / 2, q[2] - q[4] / 2, q[2] + q[4] / 2 })
	end
	for _, r in Rooms.around(a0, a1, y0, y1, cuts) do
		put(n, r[1], r[2], r[3], r[4], thick, c, "WoodPlanks", table.clone(extra))
	end
	for _, q in cuts do
		local t = 0.4
		-- (Its inner edge a hair inside the hole's, so the two never lie level.)
		local I = 0.04
		for _, r in Rooms.around(q[1] - t, q[2] + t, q[3] - t, q[4] + t, { { q[1] + I, q[2] - I, q[3] + I, q[4] - I } }) do
			put(pane .. "Frame", r[1], r[2], r[3], r[4], thick + 0.24, trim, "Wood", { lod = "near" })
		end
		put(pane, q[1], q[2], q[3], q[4], 0.14, "#a9d7e6", "Glass", { lod = "near", t = 0.6 })
	end
end

local function fishingHut(c: string, seed: number, words: string?): { Piece }
	local out: Out = {}
	-- On skids, so it can be towed off before the thaw.
	for _, e in { -3.4, 3.4 } do
		box(out, "HutSkid", "Block", e, 0.35, 0, 0.7, 0.7, 11.4, BEAM, "Wood", { lod = "near" })
		box(out, "SkidNose", "Wedge", e, 0.75, -6, 0.7, 0.8, 1, BEAM, "Wood", { lod = "fine", ry = math.pi })
	end
	local W, D, H = 8.6, 9, 8
	box(out, "HutFloor", "Block", 0, 0.9, 0, W, 0.4, D, "#7d5839", "WoodPlanks", { lod = "near", solid = true })
	box(out, "HutBack", "Block", 0, 1.1 + H / 2, D / 2 - 0.2, W, H, 0.4, c, "WoodPlanks", { lod = "both", solid = true })
	for _, e in { -1, 1 } do
		pierced(out, "HutSide", true, e * (W / 2 - 0.2), -D / 2, D / 2, 1.1, 1.1 + H, 0.4, { { 0.4, 5.8, 2.3, 2.3 } }, c, "#f4efe4", "HutWindow", { lod = "both", solid = true })
		box(out, "HutFront", "Block", e * (W / 2 - 1.2), 1.1 + H / 2, -D / 2 + 0.2, 2.4, H, 0.4, c, "WoodPlanks", { lod = "both", solid = true })
		box(out, "HutCorner", "Block", e * (W / 2), 1.1 + H / 2, -D / 2, 0.6, H, 0.6, "#f4efe4", "Wood", { lod = "near" })
		box(out, "HutCorner", "Block", e * (W / 2), 1.1 + H / 2, D / 2, 0.6, H, 0.6, "#f4efe4", "Wood", { lod = "near" })
		box(out, "HutWinBar", "Block", e * (W / 2 - 0.2), 5.8, 0.4, 0.3, 2.3, 0.2, "#f4efe4", "Wood", { lod = "fine" })
		-- The roof, snow on it.
		local half, rise = W / 2 + 1, 2.8
		local len, ang = math.sqrt(half * half + rise * rise), math.atan2(rise, half)
		box(out, "HutRoof", "Block", e * half / 2, 1.1 + H + rise / 2 - 0.4, 0, len + 0.1, 0.4, D + 2.4, "#4a4440", "WoodPlanks", { lod = "both", rz = -e * ang })
		box(out, "HutRoofSnow", "Block", e * (half / 2 - 0.1), 1.1 + H + rise / 2 + 0.1, 0, len - 0.2, 0.6, D + 2.1, SNOW, "Snow", { lod = "both", rz = -e * ang })
	end
	for _, e in { -1, 1 } do
		Town.gable(out, "HutGable", "x", 0, 0.7 + H, e * (D / 2 - 0.2), W / 2, W / 2 + 1, 2.8, 0.4, c, "near")
	end
	box(out, "HutLintel", "Block", 0, 8.5, -D / 2 + 0.2, 4, 1.2, 0.4, c, "WoodPlanks", { lod = "near" })
	-- The door open against its side, a stove inside with its pipe through the roof, a bench.
	box(out, "HutDoor", "Block", -3.9, 4.5, -D / 2 - 1.7, 0.3, 6.8, 3.4, "#f4efe4", "WoodPlanks", { lod = "near", ry = 0.15 })
	box(out, "HutStove", "Cylinder", 2.6, 2.4, 2.6, 2.4, 1.6, 1.6, "#2b2f33", "Metal", { lod = "near", rz = HALF_PI })
	box(out, "HutStoveFire", "Block", 2.6, 2.1, 1.78, 0.8, 0.7, 0.1, "#ff8f3a", "Neon", { lod = "fine", lamp = "#ffb067" })
	post(out, "HutPipe", 2.6, 3.4, 2.6, 9, 0.6, "#3a3f45", "Metal", { lod = "both" })
	post(out, "HutPipeCap", 2.6, 12.5, 2.6, 0.3, 1.1, "#3a3f45", "Metal", { lod = "near" })
	box(out, "HutBench", "Block", -1, 2.4, 3.4, 5.4, 0.3, 1.5, "#9c6b40", "WoodPlanks", { lod = "near" })
	box(out, "HutBenchLeg", "Block", -1, 1.7, 3.4, 4.6, 1.2, 0.3, BEAM, "Wood", { lod = "fine" })
	-- Out front: a hole cut in the ice, a rod on its rest with the line down it, a stool, a bucket
	-- of fish, a lantern, an auger stood in the ice.
	local hz = -D / 2 - 6
	post(out, "IceHole", 1.2, 0.02, hz, 0.1, 2.8, "#0f3c50", "SmoothPlastic", { lod = "near" })
	for k = 0, 8 do
		local t = k / 9 * math.pi * 2
		box(out, "IceChip", "Block", 1.2 + math.sin(t) * 1.75, 0.18, hz + math.cos(t) * 1.75, 0.9, 0.5, 0.7, "#dff2fa", "Ice", { lod = "fine", ry = t * 2.3, rz = 0.2 })
	end
	for _, e in { -0.35, 0.35 } do
		span(out, "RodRest", "Block", { 3.4 + e, 0, hz }, { 3.4 - e, 2, hz }, 0.16, 0.16, BEAM, "Wood", { lod = "fine" })
	end
	span(out, "FishRod", "Block", { 4.8, 1.2, hz }, { 1.4, 3, hz }, 0.14, 0.14, "#c98a4b", "Wood", { lod = "near" })
	span(out, "FishLine", "Block", { 1.4, 3, hz }, { 1.25, 0.1, hz }, 0.05, 0.05, "#f4f7fa", "SmoothPlastic", { lod = "fine" })
	box(out, "Reel", "Cylinder", 4.3, 1.4, hz - 0.25, 0.3, 0.6, 0.6, "#3a3f45", "Metal", { lod = "fine", ry = HALF_PI })
	post(out, "FishStool", 6, 0, hz + 0.4, 1.9, 1.7, "#7a4e2e", "Wood", { lod = "near" })
	post(out, "FishStoolTop", 6, 1.9, hz + 0.4, 0.3, 2, if seed % 2 == 0 then "#8e1f28" else "#23402f", "Fabric", { lod = "near" })
	post(out, "FishBucket", -1.8, 0, hz, 1.7, 1.6, "#7d848c", "Metal", { lod = "near" })
	for k = 0, 2 do
		box(out, "BucketFish", "Ball", -2.1 + k * 0.35, 2, hz - 0.1 + k * 0.1, 0.45, 1.6, 0.6, if k % 2 == 0 then "#8fa6b8" else "#a7b87f", "SmoothPlastic", { lod = "fine", rz = (k - 1) * 0.3 })
	end
	post(out, "AugerPole", -3.4, 0.1, hz + 1.6, 5.4, 0.22, "#fdd835", "Metal", { lod = "near" })
	for k = 0, 3 do
		box(out, "AugerFlight", "Cylinder", -3.4, 0.4 + k * 0.5, hz + 1.6, 0.1, 1, 1, "#9e9e9e", "Metal", { lod = "fine", rz = HALF_PI + 0.25 })
	end
	box(out, "AugerGrip", "Block", -3.4, 5.5, hz + 1.6, 1.6, 0.25, 0.25, IRON, "Metal", { lod = "fine" })
	if words then
		box(out, "FishSign", "Block", 0, 9.6, -D / 2 - 0.2, 6.4, 1.4, 0.2, "#1f3b5a", "Wood", { lod = "near", text = words, tc = "#ffe9b0", font = "LuckiestGuy" })
	end
	return out
end

-- Round the warm-up hut: skates on a rail, a rack of brooms, logs, a hot soup board, a lamp.
local function warmExtras(): { Piece }
	local out: Out = {}
	for _, e in { -1, 1 } do
		Town.bench(out, e * 12.5, -0.2, -4.4, math.pi)
	end
	Town.plazaLamp(out, -24, -0.4, -8)
	Town.plazaLamp(out, 24, -0.4, -8)
	-- Firewood in a rick against the side wall.
	for row = 0, 4 do
		for k = 0, 7 - (row % 2) do
			box(out, "Log", "Cylinder", 20.2, 0.5 + row * 0.86, 6 + (k + (row % 2) * 0.5) * 1, 3, 0.95, 0.95, if (k + row) % 3 == 0 then "#8d6e4f" else "#a0805e", "Wood", { lod = if row < 3 then "near" else "fine" })
		end
	end
	for _, z in { 5.2, 13.8 } do
		post(out, "RickPost", 19.2, 0, z, 5.4, 0.4, BEAM, "Wood", { lod = "near" })
		post(out, "RickPost", 21.4, 0, z, 5.4, 0.4, BEAM, "Wood", { lod = "near" })
	end
	box(out, "RickRoof", "Block", 20.4, 5.6, 9.5, 4.2, 0.3, 10, BEAM, "WoodPlanks", { lod = "near", rz = -0.15 })
	box(out, "RickSnow", "Block", 20.4, 5.95, 9.5, 4, 0.4, 9.8, SNOW, "Snow", { lod = "near", rz = -0.15 })
	return out
end

-- ---- The Snowcat Depot -------------------------------------------------------------------------------

-- A snowcat, its middle at (x, y, z), nose toward -z: broad tracks with grousers, a glazed cab,
-- a blade out front on its arms, a tiller behind, beacons and work lights.
local function snowcat(out: Out, x: number, y: number, z: number, c: string, num: string)
	local function at(n: string, s: string, a: number, up: number, b: number, w: number, h: number, d: number, col: string, m: string?, extra: any?): Piece
		return box(out, n, s, x + a, y + up, z + b, w, h, d, col, m, extra or { lod = "near" })
	end
	for _, e in { -1, 1 } do
		local tx = e * 5
		at("CatTrack", "Block", tx, 1.7, 0, 3.4, 3, 12, "#1d2023", "Rubber", { lod = "both", solid = true })
		for _, f in { -6, 6 } do
			at("CatTrackEnd", "Cylinder", tx, 1.7, f, 3.4, 3, 3, "#1d2023", "Rubber", { lod = "both" })
		end
		for k = 0, 9 do
			at("Grouser", "Block", tx, 3.28, -6 + k * 1.33, 3.6, 0.22, 0.35, "#b9c0c6", "Metal", { lod = "fine" })
			at("Grouser", "Block", tx, 0.14, -6 + k * 1.33, 3.6, 0.22, 0.35, "#b9c0c6", "Metal", { lod = "fine" })
		end
		for k = 0, 4 do
			at("CatWheel", "Cylinder", tx + e * 1.72, 1.6, -5.4 + k * 2.7, 0.24, 2.1, 2.1, "#e6e9eb", "Metal", { lod = "near" })
			at("CatHub", "Cylinder", tx + e * 1.86, 1.6, -5.4 + k * 2.7, 0.14, 0.8, 0.8, c, "Metal", { lod = "fine" })
		end
		at("CatFender", "Block", tx, 3.75, 0, 3.8, 0.35, 13.3, c, "SmoothPlastic")
		at("CatFenderSnow", "Block", tx, 4, 3, 3.2, 0.2, 5, SNOW, "Snow", { lod = "fine" })
	end
	at("CatBody", "Block", 0, 3.4, 0, 7, 2.6, 13, "#2b2f33", "Metal", { lod = "both", solid = true })
	at("CatHood", "Block", 0, 5.4, 4, 6.4, 2.2, 5.4, c, "SmoothPlastic", { lod = "both" })
	for k = 0, 3 do
		at("CatVent", "Block", 0, 4.8 + k * 0.4, 6.74, 4.8, 0.18, 0.08, "#1d2023", "Metal", { lod = "fine" })
	end
	-- The cab: a floor, roof and four posts round tinted glass, seats behind it.
	at("CatCabBase", "Block", 0, 5.2, -2, 6.8, 1.4, 6.6, c, "SmoothPlastic", { lod = "both" })
	at("CatGlass", "Block", 0, 7.8, -2, 6.3, 3.9, 6.1, "#27404d", "Glass", { lod = "both", t = 0.25 })
	for _, ex in { -1, 1 } do
		for _, ez in { -1, 1 } do
			at("CatPost", "Block", ex * 3.2, 7.8, -2 + ez * 3.1, 0.4, 4, 0.4, c, "SmoothPlastic")
		end
		at("CatDoorLine", "Block", ex * 3.2, 7.8, -1.4, 0.3, 4, 0.25, c, "SmoothPlastic", { lod = "fine" })
		at("CatMirror", "Block", ex * 4, 8.2, -5, 0.3, 1.5, 0.9, "#1d2023", "SmoothPlastic", { lod = "fine" })
		at("CatNumber", "Block", ex * 3.24, 5.6, 4, 0.08, 1.7, 3.4, c, "SmoothPlastic", { lod = "near", ry = 0 })
		box(out, "CatName", "Block", x + ex * 3.42, y + 5.2, z - 2, 4.6, 1.1, 0.08, c, "SmoothPlastic", { lod = "near", ry = ex * -HALF_PI, text = `SNOWCAT {num}`, tc = "#ffffff", font = "LuckiestGuy", noFrame = true })
	end
	at("CatSeat", "Block", 0, 6.8, -0.4, 2, 2.4, 0.6, "#1d2023", "Fabric", { lod = "fine" })
	at("CatRoof", "Block", 0, 9.95, -2, 7, 0.45, 6.9, c, "SmoothPlastic", { lod = "both" })
	at("CatRoofSnow", "Block", 0, 10.28, -1.4, 6.2, 0.25, 5, SNOW, "Snow", { lod = "fine" })
	at("CatLightBar", "Block", 0, 10.5, -5, 6, 0.5, 0.5, "#1d2023", "Metal")
	for k = 0, 3 do
		at("CatWorkLight", "Block", -2.3 + k * 1.53, 10.5, -5.3, 1, 0.7, 0.2, "#fff6dc", "SmoothPlastic", { lod = "near", lamp = "#fff3d0" })
	end
	post(out, "CatBeacon", x + 2.6, y + 10.2, z + 0.6, 0.9, 0.8, "#ff9a1a", "Glass", { lod = "near", lamp = "#ffab40" })
	post(out, "CatStack", x - 2.4, y + 6.4, z + 2.6, 4, 0.5, "#8d9399", "Metal", { lod = "near" })
	-- The blade: a curved face of three slabs, cutting edge, wings, its two arms.
	for k = 0, 2 do
		at("CatBlade", "Block", 0, 0.9 + k * 1.25, -9.7 - (if k == 1 then -0.35 else 0), 14.5, 1.4, 0.4, c, "Metal", { lod = "both", rx = (k - 1) * -0.4 })
	end
	at("CatBladeEdge", "Block", 0, 0.25, -9.95, 14.7, 0.4, 0.3, "#d8dee3", "Metal")
	for _, e in { -1, 1 } do
		at("CatBladeWing", "Block", e * 7.9, 2, -10.4, 2.2, 3.4, 0.35, c, "Metal", { lod = "near", ry = e * 0.6 })
		span(out, "CatBladeArm", "Block", { x + e * 2.4, y + 2.4, z - 6 }, { x + e * 2.4, y + 1.8, z - 9.3 }, 0.6, 0.6, "#1d2023", "Metal", { lod = "near" })
		span(out, "CatRam", "Block", { x + e * 1.2, y + 4, z - 6.2 }, { x + e * 1.2, y + 3, z - 9.2 }, 0.35, 0.35, "#d8dee3", "Metal", { lod = "fine" })
	end
	-- The tiller behind: a drum under a cover, its comb trailing.
	at("CatTillerArm", "Block", 0, 2.2, 7.6, 2, 0.6, 3, "#1d2023", "Metal")
	at("CatTiller", "Cylinder", 0, 1.1, 9.4, 13, 1.5, 1.5, "#3a3f45", "Metal", { lod = "both" })
	at("CatTillerCover", "Block", 0, 2, 9.4, 13.4, 0.3, 2.2, c, "Metal", { lod = "both", rx = 0.12 })
	at("CatComb", "Block", 0, 0.45, 10.9, 13.2, 0.25, 1.8, "#1d2023", "Rubber", { lod = "near", rx = -0.25 })
end
Places.snowcat = snowcat

-- The depot: a long timber garage with three open bays under a snowy roof (snowcats in two of
-- them, the workshop in the third), its name over them, a fuel tank and a snowcat out front.
local DEPOT_W, DEPOT_D, DEPOT_H = 84, 34, 17
local function depot(): { Piece }
	local out: Out = {}
	local W, D, H = DEPOT_W, DEPOT_D, DEPOT_H
	local WALL, TIM, TRIM, ORANGE = "#5d6f7d", "#6b4428", "#f2f4f6", "#e8641b"
	for i = 0, 2 do
		box(out, "DepotFloor", "Block", -W / 3 + i * W / 3, -0.3, D / 2, W / 3 + 0.02, 0.9, D + 2, "#9a9da1", "Concrete", { lod = "both", solid = true })
	end
	box(out, "DepotApron", "Block", 0, -0.45, -10, W + 6, 0.8, 18, "#8b8f94", "Concrete", { lod = "both", solid = true })
	do
		-- The way down to the lake road.
		local v0 = PADS.depot.v - 8
		local x1, z1 = Snow.toWorld(PADS.depot.u, v0 - 56)
		span(out, "DepotDrive", "Block", { 0, -0.45, -18.6 }, { 0, Snow.sample(x1, z1).h - DEPOT.y + 0.15, -56 }, 26, 0.9, "#8b8f94", "Concrete", { lod = "both", solid = true })
		local xm, zm = Snow.toWorld(PADS.depot.u, v0 - 50)
		for _, e in { -1, 1 } do
			Town.snowBank(out, e * 16, Snow.sample(xm, zm).h - DEPOT.y + 0.1, -50, 20, 0, 51 + e)
		end
		-- ... on over the last of the snow to the road's edge (it used to stop short in the drifts).
		local edge = 77.2 - Landscape.ROAD_HALF -- (the road's middle is 78 from the bays)
		local x2, z2 = Snow.toWorld(PADS.depot.u, v0 - edge - 0.5)
		span(out, "DepotDrive", "Block", { 0, Snow.sample(x1, z1).h - DEPOT.y + 0.15, -56 }, { 0, Snow.sample(x2, z2).h - DEPOT.y - 0.38, -edge - 0.5 }, 26, 0.9, "#8b8f94", "Concrete", { lod = "both", solid = true })
	end
	-- (The walls cast shadows: the low sun shone straight through them onto the workshop floor.)
	do
		local holes = {}
		for k = 0, 5 do
			table.insert(holes, { -W / 2 + 0.6 + (k + 0.5) * (W - 1.2) / 6, 10.6, 6.6, 3.4 })
		end
		pierced(out, "DepotBack", false, D, -W / 2, W / 2, 0, H, 0.8, holes, WALL, TRIM, "DepotWindow", { lod = "both", solid = true, shadow = true })
	end
	-- Its back, which the slopes look down on: posts, a row of high windows, a door under a lamp, tyres.
	local bf = D + 0.4
	box(out, "DepotPlinth", "Block", 0, 1.2, bf + 0.1, W + 1.4, 2.4, 0.8, STONE, "Cobblestone", { lod = "near" })
	for k = 0, 6 do
		box(out, "DepotBackPost", "Block", -W / 2 + 0.6 + k * (W - 1.2) / 6, H / 2 + 1, bf + 0.15, 1, H - 2.6, 0.5, TIM, "Wood", { lod = "near" })
	end
	for k = 0, 5 do
		local a = -W / 2 + 0.6 + (k + 0.5) * (W - 1.2) / 6
		for _, e in { -1.15, 1.15 } do
			box(out, "DepotWinBar", "Block", a + e, 10.6, D, 0.25, 3.4, 0.4, TRIM, "Wood", { lod = "fine" })
		end
		box(out, "DepotSillSnow", "Block", a, 8.4, bf + 0.35, 7.8, 0.25, 0.6, SNOW, "Snow", { lod = "fine" })
	end
	do
		local a = -W / 2 + 0.6 + (W - 1.2) / 4
		box(out, "DepotDoor", "Block", a, 4, bf + 0.6, 4.4, 7.4, 0.3, ORANGE, "WoodPlanks", { lod = "near" })
		box(out, "DepotDoorHead", "Block", a, 7.85, bf + 0.6, 5.6, 0.5, 0.6, TRIM, "Wood", { lod = "near" })
		for _, e in { -2.5, 2.5 } do
			box(out, "DepotDoorPost", "Block", a + e, 3.8, bf + 0.6, 0.6, 7.6, 0.6, TRIM, "Wood", { lod = "near" })
		end
		box(out, "DepotDoorPull", "Ball", a + 1.6, 4, bf + 0.85, 0.4, 0.4, 0.4, BRASS, "Metal", { lod = "fine" })
		box(out, "DepotStep", "Block", a, -0.1, bf + 1.9, 6.4, 0.4, 3, "#a3a5aa", "Slate", { lod = "near", solid = true })
		for k = 0, 2 do
			box(out, "DepotDrift", "Ball", 4 + k * 15, -0.2, bf + 0.9, 9 + 3 * hash(k, 63), 2.2 + hash(k, 64), 3.6, SNOW, "Snow", { lod = "near" })
		end
	end
	for _, e in { -1, 1 } do
		pierced(out, "DepotSide", true, e * W / 2, 0, D, 0, H, 0.8, { { 10, 9, 6.2, 4.2 }, { 24, 9, 6.2, 4.2 } }, WALL, TRIM, "DepotWindow", { lod = "both", solid = true, shadow = true })
		box(out, "DepotPlinth", "Block", e * (W / 2 + 0.2), 1.2, D / 2, 1, 2.4, D + 0.6, STONE, "Cobblestone", { lod = "near" })
		for k = 0, 1 do
			local z = 10 + k * 14
			box(out, "DepotWinBar", "Block", e * W / 2, 9, z, 0.4, 4.2, 0.25, TRIM, "Wood", { lod = "fine" })
		end
	end
	for k = 0, 3 do
		local a = -W / 2 + 0.6 + k * (W - 1.2) / 3
		box(out, "DepotPost", "Block", a, H / 2, 0, 1.4, H, 1.4, TIM, "Wood", { lod = "both", solid = true })
		box(out, "DepotPostGuard", "Block", a, 1.5, -0.1, 1.7, 3, 1.7, ORANGE, "SmoothPlastic", { lod = "near" })
	end
	box(out, "DepotHeader", "Block", 0, H - 1.75, 0, W, 3.4, 1, WALL, "WoodPlanks", { lod = "both" })
	-- (Its name hung from the eaves, clear of the icicles.)
	box(out, "DepotName", "Block", 0, H - 1.4, -4, 34, 3, 0.25, "#1f3b5a", "Wood", { lod = "near", text = "SNOWCAT DEPOT", tc = "#ffe9b0", font = "LuckiestGuy", glow = true })
	for k = 0, 2 do
		-- (A bay's rolled-up door, its number.)
		local a = -W / 3 + k * W / 3
		box(out, "BayDoorRoll", "Cylinder", a, H - 4.2, 1.6, W / 3 - 2.4, 2, 2, "#c9ced2", "Metal", { lod = "near" })
		if k ~= 1 then
			box(out, "BayNumber", "Block", a, H - 1.4, -4, 3, 2.4, 0.2, ORANGE, "SmoothPlastic", { lod = "near", text = tostring(if k == 0 then 3 else 1), tc = "#ffffff", font = "LuckiestGuy" })
		end
		box(out, "BayStrip", "Block", a, H - 0.9, D * 0.5, 3, 0.25, 16, "#fff8e1", "Neon", { lod = "near", lamp = "#fff3d0" })
	end
	-- The roof: a wide low gable along the front, thick snow, icicles.
	local half, rise = D / 2 + 3.4, 8
	local len, ang = math.sqrt(half * half + rise * rise), math.atan2(rise, half)
	for _, e in { -1, 1 } do
		box(out, "DepotRoof", "Block", 0, H + rise / 2, D / 2 + e * half / 2, W + 4, 0.7, len + 0.3, "#41474d", "Metal", { lod = "both", rx = e * ang, solid = true })
		local sn = box(out, "DepotRoofSnow", "Block", 0, H + rise / 2 + 0.7, D / 2 + e * (half / 2 - 0.2), W + 3.4, 1, len - 0.2, SNOW, "Snow", { lod = "both", rx = e * ang })
		sn.shadow = true
		box(out, "EaveSnow", "Cylinder", 0, H + 0.35, D / 2 + e * (half - 0.2), W + 3.2, 1.2, 1.2, SNOW, "Snow", { lod = "near" })
		for k = 0, 23 do
			local ih = 0.8 + 1.7 * hash(k, e + 60)
			box(out, "Icicle", "Wedge", -W / 2 + 1 + k * (W - 2) / 23, H - ih / 2 - 0.05, D / 2 + e * (half - 0.3), 0.35, ih, 0.35, ICICLE, "Ice", { lod = "fine", rx = math.pi, t = 0.2 })
		end
		-- The gable, up to the underside of the roof: a band, then a wedge each side of the ridge.
		local eave = rise * (1 - D / 2 / half)
		box(out, "DepotGable", "Block", e * W / 2, H + eave / 2, D / 2, 0.8, eave, D, WALL, "WoodPlanks", { lod = "both", shadow = true })
		for _, f in { -1, 1 } do
			box(out, "DepotGable", "Wedge", e * W / 2, H + (eave + rise) / 2, D / 2 + f * D / 4, 0.8, rise - eave, D / 2, WALL, "WoodPlanks", { lod = "both", shadow = true, ry = if f > 0 then math.pi else nil })
		end
	end
	box(out, "RidgeSnow", "Cylinder", 0, H + rise + 0.9, D / 2, W + 3, 1.5, 1.5, SNOW, "Snow", { lod = "near" })
	-- Snowcats 3 and 1 in their bays, 2 out front (by its own spot).
	snowcat(out, -W / 3, 0.15, 14, "#c62828", "3")
	-- The workshop: a bench with a vice, a board of tools, drums, a spare track, a cat's blade.
	local wa = 0
	box(out, "WorkBench", "Block", wa, 3.2, D - 3, 18, 0.5, 3.4, "#8a5a33", "Wood", { lod = "near", solid = true })
	for _, e in { -8, 0, 8 } do
		box(out, "WorkBenchLeg", "Block", wa + e, 1.6, D - 3, 0.8, 3, 3, BEAM, "Wood", { lod = "near" })
	end
	box(out, "Vice", "Block", wa - 6, 4, D - 4, 1.2, 1.1, 1.4, "#1e5aa8", "Metal", { lod = "near" })
	box(out, "ToolBoard", "Block", wa, 8, D - 0.6, 18, 5.4, 0.25, "#c9b48c", "WoodPlanks", { lod = "near" })
	for k = 0, 7 do
		local ta = wa - 7.6 + k * 2.15
		if k % 3 == 0 then
			box(out, "Spanner", "Block", ta, 8, D - 0.85, 0.4, 3.2, 0.15, "#c9ced2", "Metal", { lod = "fine" })
			box(out, "SpannerHead", "Cylinder", ta, 9.7, D - 0.85, 0.16, 1, 1, "#c9ced2", "Metal", { lod = "fine", ry = HALF_PI })
		elseif k % 3 == 1 then
			box(out, "HammerShaft", "Block", ta, 7.8, D - 0.85, 0.3, 3, 0.2, "#c98a4b", "Wood", { lod = "fine" })
			box(out, "HammerHead", "Block", ta, 9.3, D - 0.85, 1.4, 0.7, 0.4, "#3a3f45", "Metal", { lod = "fine" })
		else
			box(out, "SawBlade", "Wedge", ta, 8, D - 0.85, 0.1, 1.2, 3, "#d8dee3", "Metal", { lod = "fine", ry = HALF_PI })
			box(out, "SawGrip", "Block", ta - 1.2, 8.8, D - 0.85, 0.7, 1, 0.25, "#8a5a33", "Wood", { lod = "fine" })
		end
	end
	for k, c in { "#1e88e5", "#c62828", "#fdd835" } do
		post(out, "OilDrum", wa + 6 + (k % 2) * 2.6, 0.15, 10 + k * 2.4, 3.6, 2.3, c, "Metal", { lod = "near", solid = true })
		post(out, "OilDrumBand", wa + 6 + (k % 2) * 2.6, 1.8, 10 + k * 2.4, 0.2, 2.4, "#e6e9eb", "Metal", { lod = "fine" })
	end
	box(out, "TeaCrate", "Block", wa - 7, 1.3, 14, 3, 2.4, 3, "#a0784f", "WoodPlanks", { lod = "near", solid = true })
	post(out, "TeaMug", wa - 7.4, 2.5, 14, 0.8, 0.7, "#c62828", "SmoothPlastic", { lod = "fine" })
	box(out, "TrailMap", "Block", W / 3, 8.6, D - 0.55, 13, 6, 0.2, "#1f3b5a", "Wood", { lod = "near", text = "PLOUGH THE PASS BY 7", tc = "#ffffff", font = "LuckiestGuy" })
	snowcat(out, W / 3, 0.15, 14, "#e8641b", "1")
	-- The fuel tank on its cradle at the side, its board.
	local fx = W / 2 + 7
	box(out, "FuelTank", "Cylinder", fx, 5, 12, 15, 6, 6, "#e6e9eb", "Metal", { lod = "both", ry = HALF_PI, solid = true })
	for _, z in { 7.5, 16.5 } do
		box(out, "TankCradle", "Block", fx, 1.6, z, 6, 3.2, 1.2, "#5b5d61", "Metal", { lod = "near" })
		box(out, "TankBand", "Cylinder", fx, 5, z, 0.5, 6.15, 6.15, "#3a3f45", "Metal", { lod = "near", ry = HALF_PI })
	end
	box(out, "TankSnow", "Block", fx, 8.1, 12, 3, 0.5, 14, SNOW, "Snow", { lod = "near" })
	box(out, "TankSign", "Block", fx, 5, 4.35, 4.4, 1.5, 0.15, "#c62828", "SmoothPlastic", { lod = "near", text = "DIESEL", tc = "#ffffff", font = "LuckiestGuy" })
	Town.snowBank(out, -W / 2 - 5, -0.4, 10, 26, 0, 33)
	return out
end

-- ---- The Old Line ----------------------------------------------------------------------------------

-- The upper station of the cable car that snapped in 1931: a timber hall with its front fallen open
-- and half its roof gone, the great iron wheel rusting in it, a cabin hanging crooked off the edge.
local RUST, RUST_DARK, GREY_WOOD = "#8a4b2a", "#5f331d", "#7d7468"
Places.PYLONS = { { Snow.OLD_LINE.u, 10935, 46 }, { Snow.OLD_LINE.u, 10800, 52 }, { Snow.OLD_LINE.u, Snow.OLD_LINE.v0, 48 } }
-- (The bullwheel in the station's frame, out to the cable round its rim.)
Places.WHEEL = { x = 4, y = 8.6, z = 12, r = 8 }
local function oldStation(): { Piece }
	local out: Out = {}
	local W, D, H = 40, 26, 18
	for i = 0, 3 do
		box(out, "OldFloor", "Block", 0, -0.35, 1 + i * D / 4, W, 0.9, D / 4 - 0.05, if i % 2 == 0 then "#6f665b" else "#7a7064", "WoodPlanks", { lod = "both", solid = true })
	end
	box(out, "OldPlinth", "Block", 0, -1.6, D / 2 - 2, W + 2, 2, D + 2, STONE, "Cobblestone", { lod = "both", solid = true })
	-- The back wall whole, the left one half down, the right one ragged at the top.
	box(out, "OldBack", "Block", 0, H / 2, D - 2, W, H, 0.8, GREY_WOOD, "WoodPlanks", { lod = "both", solid = true })
	for k = 0, 9 do
		-- (Its boards from behind: some warped off the wall, one hanging by a nail, under two rails.)
		local bh = H * (0.9 + 0.1 * hash(k, 21))
		box(out, "OldBackBoard", "Block", -W / 2 + 2 + k * 4, bh / 2, D - 1.52, 3.7, bh, 0.2 + 0.24 * hash(k, 22), if k % 3 == 0 then "#6e665b" elseif k % 3 == 1 then "#857b6e" else "#756c60", "WoodPlanks", { lod = "near", rz = if k == 6 then 0.05 else nil })
	end
	for _, y in { 4.6, 13 } do
		box(out, "OldBackRail", "Block", 0, y, D - 1.05, W + 0.6, 0.9, 0.4, "#5c5349", "Wood", { lod = "near" })
	end
	for k = 0, 3 do
		box(out, "OldBackDrift", "Ball", -15 + k * 10, -0.2, D - 0.6, 10 + 4 * hash(k, 23), 3 + 1.6 * hash(k, 24), 4.6, SNOW, "Snow", { lod = "near" })
	end
	for k = 0, 5 do
		local z = -1 + k * D / 6.2
		local hl = H * ({ 0.22, 0.3, 0.55, 0.75, 0.95, 1 })[k + 1]
		local hr = H * ({ 0.9, 1, 1, 1, 1, 1 })[k + 1]
		-- (The last board runs on to the back wall.)
		local deep, zc = D / 6.2 - 0.1, z + 0.8
		if k == 5 then
			local z0 = zc - deep / 2
			deep, zc = D - 2 - z0, (D - 2 + z0) / 2
		end
		box(out, "OldSide", "Block", -W / 2, hl / 2, zc, 0.7, hl, deep, if k % 2 == 0 then GREY_WOOD else "#6e665b", "WoodPlanks", { lod = "both", solid = true })
		box(out, "OldSide", "Block", W / 2, hr / 2, zc, 0.7, hr, deep, if k % 2 == 0 then GREY_WOOD else "#6e665b", "WoodPlanks", { lod = "both", solid = true })
	end
	for _, e in { -1, 1 } do
		box(out, "OldPost", "Block", e * (W / 2 - 0.4), if e < 0 then 5 else H / 2, -2.6, 1.6, if e < 0 then 10 else H, 1.6, "#5c5349", "Wood", { lod = "both", solid = true, rz = if e < 0 then 0.09 else nil })
	end
	-- The roof: the right slope still up under its snow, bare rafters over the left.
	local half, rise = W / 2 + 2, 9
	local len, ang = math.sqrt(half * half + rise * rise), math.atan2(rise, half)
	box(out, "OldRoof", "Block", half / 2, H + rise / 2, D / 2 - 2, len, 0.6, D + 4, "#4b4640", "WoodPlanks", { lod = "both", rz = -ang })
	box(out, "OldRoofSnow", "Block", half / 2, H + rise / 2 + 0.75, D / 2 - 2, len - 0.4, 1.1, D + 3.6, SNOW, "Snow", { lod = "both", rz = -ang })
	for k = 0, 5 do
		local z = -2.6 + k * (D + 1) / 5
		local cut = ({ 0.35, 0.7, 0.5, 1, 0.85, 1 })[k + 1]
		span(out, "OldRafter", "Block", { 0, H + rise, z }, { -half * cut, H + rise * (1 - cut), z }, 0.7, 0.9, "#5c5349", "Wood", { lod = "both" })
	end
	span(out, "OldRidge", "Block", { 0, H + rise, -3.4 }, { 0, H + rise, D - 0.6 }, 0.9, 0.9, "#5c5349", "Wood", { lod = "both" })
	for k = 0, 4 do
		box(out, "OldGable", "Block", 0, H + (k + 0.5) * rise / 5, D - 2, W * (1 - (k + 0.5) / 5), rise / 5, 0.7, GREY_WOOD, "WoodPlanks", { lod = "both" })
	end
	-- Its name over the opening, one end dropped.
	box(out, "OldSign", "Block", 3, H - 2.6, -3.6, 25, 3.4, 0.4, "#4a2620", "Wood", { lod = "near", rz = 0.09, text = "HALVARD CABLE LINE 1931", tc = "#e6d3ac", font = "LuckiestGuy" })
	span(out, "OldSignChain", "Block", { 14.5, H + 1.6, -3.2 }, { 14.5, H + 0.2, -3.5 }, 0.2, 0.2, RUST, "Metal", { lod = "near" })
	-- The bullwheel: rim, spokes and hub, rusted, tilted on its shaft, its motor house.
	local bx, bz, by = Places.WHEEL.x, Places.WHEEL.z, Places.WHEEL.y - 0.2
	post(out, "WheelShaft", bx, 0, bz, by, 1.8, RUST_DARK, "CorrodedMetal", { lod = "both", solid = true })
	post(out, "WheelHub", bx, by - 0.6, bz, 1.6, 3.4, RUST, "CorrodedMetal", { lod = "near" })
	local R, n = 7.4, 18
	for k = 0, n - 1 do
		local t = (k + 0.5) / n * math.pi * 2
		box(out, "WheelRim", "Block", bx + math.sin(t) * R, by + 0.2, bz + math.cos(t) * R, 2 * R * math.tan(math.pi / n) + 0.3, 1.2, 0.9, RUST, "CorrodedMetal", { lod = "both", ry = t })
	end
	for k = 0, 5 do
		local t = k / 6 * math.pi * 2
		span(out, "WheelSpoke", "Block", { bx, by + 0.2, bz }, { bx + math.sin(t) * R, by + 0.2, bz + math.cos(t) * R }, 0.55, 0.7, RUST_DARK, "CorrodedMetal", { lod = "near" })
	end
	box(out, "MotorHouse", "Block", -11, 3, 18, 8, 6, 6, "#4f5b50", "CorrodedMetal", { lod = "both", solid = true })
	box(out, "MotorPanel", "Block", -11, 3.6, 14.9, 5.4, 3, 0.15, "#2f3a31", "Metal", { lod = "near" })
	for k = 0, 2 do
		box(out, "MotorDial", "Cylinder", -12.6 + k * 1.6, 4.1, 14.78, 0.12, 1.1, 1.1, "#e6d3ac", "SmoothPlastic", { lod = "near", ry = HALF_PI })
		box(out, "MotorNeedle", "Block", -12.6 + k * 1.6, 4.25, 14.68, 0.1, 0.5, 0.06, "#8e1f28", "Metal", { lod = "fine", rz = 0.5 * (k - 1) })
	end
	post(out, "BrakeLever", -8, 0.1, 13.4, 4.6, 0.35, RUST, "CorrodedMetal", { lod = "near" })
	box(out, "BrakeGrip", "Ball", -8, 4.9, 13.4, 0.9, 0.9, 0.9, "#8e1f28", "SmoothPlastic", { lod = "near" })
	-- Snow blown in over the floor, broken boards, a bench on its side, a board across the edge.
	for k, q in { { -15, 4, 9 }, { -9, 1, 6 }, { 14, 20, 7 }, { -16, 13, 6 } } do
		box(out, "BlownSnow", "Ball", q[1], 0, q[2], q[3] * 1.5, q[3] * 0.42, q[3], SNOW, "Snow", { lod = "near", ry = k })
	end
	for k = 0, 5 do
		box(out, "BrokenBoard", "Block", -13 + k * 2.6, 0.5 + (k % 3) * 0.4, 6 + (k % 2) * 3, 0.9, 0.25, 7, if k % 2 == 0 then GREY_WOOD else "#6e665b", "WoodPlanks", { lod = "near", ry = k * 0.7, rx = 0.08 * (k % 3) })
	end
	for _, e in { -13, 13 } do
		post(out, "EdgePost", e, 0, -5.4, 4, 0.5, "#c9a227", "Wood", { lod = "near", solid = true })
	end
	span(out, "EdgeBar", "Block", { -13, 3.4, -5.4 }, { 13, 3.4, -5.4 }, 0.6, 0.35, "#c9a227", "Wood", { lod = "near" })
	-- (To one side, clear of the cable running down past it.)
	box(out, "EdgeSign", "Block", 4.5, 3.4, -5.75, 12, 1.9, 0.2, "#c62828", "Wood", { lod = "near", text = "LINE DOWN KEEP BACK", tc = "#ffffff", font = "LuckiestGuy" })
	return out
end

-- A cable car's cabin, its hanger's top at (0, 0, 0), swinging down: faded red and cream, its
-- windows out, "1931" on its sides.
local function oldCabin(out: Out)
	local RED, CREAM = "#8e3b30", "#cdbd9a"
	span(out, "CabinHanger", "Block", { 0, 0, 0 }, { 0, -6, 0 }, 0.5, 0.5, RUST, "CorrodedMetal", { lod = "both" })
	box(out, "CabinCarriage", "Block", 0, 0.1, 0, 0.8, 0.9, 5, RUST_DARK, "CorrodedMetal", { lod = "near" })
	for _, e in { -1.8, 1.8 } do
		box(out, "CabinPulley", "Cylinder", 0, 0.7, e, 0.5, 1.5, 1.5, RUST, "CorrodedMetal", { lod = "near" })
	end
	box(out, "CabinRoof", "Block", 0, -6.2, 0, 7.6, 0.6, 11.6, RED, "WoodPlanks", { lod = "both" })
	box(out, "CabinRoofSnow", "Block", 0, -5.7, 0, 7.2, 0.6, 11.2, SNOW, "Snow", { lod = "both" })
	box(out, "CabinFloor", "Block", 0, -14, 0, 7, 0.5, 11, "#5c5349", "WoodPlanks", { lod = "both" })
	for _, e in { -1, 1 } do
		box(out, "CabinSide", "Block", e * 3.4, -12, 0, 0.35, 3.6, 11, RED, "WoodPlanks", { lod = "both" })
		box(out, "CabinBand", "Block", e * 3.45, -10, 0, 0.36, 0.6, 11.1, CREAM, "Wood", { lod = "near" })
		box(out, "CabinYear", "Block", e * 3.62, -12, 0, 5, 1.7, 0.1, RED, "WoodPlanks", { lod = "near", ry = -e * HALF_PI, text = "CABIN 2", tc = "#e6d3ac", font = "LuckiestGuy", noFrame = true })
		box(out, "CabinEnd", "Block", 0, -12, e * 5.4, 7, 3.6, 0.35, RED, "WoodPlanks", { lod = "both" })
		for k = 0, 3 do
			box(out, "CabinPost", "Block", e * 3.4, -8.1, -5.3 + k * 3.53, 0.4, 3.6, 0.4, RED, "Wood", { lod = "near" })
		end
		span(out, "CabinYoke", "Block", { 0, -2.4, 0 }, { 0, -6, e * 4.4 }, 0.35, 0.35, RUST, "CorrodedMetal", { lod = "near" })
	end
	box(out, "CabinBench", "Block", 2.4, -12.4, 0, 1.4, 0.3, 9, CREAM, "Wood", { lod = "fine" })
end

-- One of the line's pylons, h tall: four leaning legs, braces, a crosshead with rusted wheels.
local function pylon(h: number, broken: boolean): { Piece }
	local out: Out = {}
	local foot, head = 5.4, 1.7
	local legs = {}
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			table.insert(legs, { sx, sz })
			box(out, "PylonFoot", "Block", sx * foot, 0, sz * foot, 3, 4, 3, "#9a9da1", "Concrete", { lod = "both", solid = true })
			span(out, "PylonLeg", "Block", { sx * foot, 0, sz * foot }, { sx * head, h, sz * head }, 0.9, 0.9, RUST, "CorrodedMetal", { lod = "both", solid = true })
		end
	end
	local tiers = 5
	for k = 0, tiers - 1 do
		local y0, y1 = h * k / tiers + 1.5, h * (k + 1) / tiers
		local r0, r1 = foot + (head - foot) * y0 / h, foot + (head - foot) * y1 / h
		for f = 0, 3 do
			local t = f * HALF_PI
			local function p(s: number, r: number, y: number): { number }
				return { math.sin(t) * r + math.cos(t) * s * r, y, math.cos(t) * r - math.sin(t) * s * r }
			end
			span(out, "PylonBrace", "Block", p(-1, r0, y0), p(1, r1, y1), 0.4, 0.4, RUST_DARK, "CorrodedMetal", { lod = "near" })
			span(out, "PylonTie", "Block", p(-1, r1, y1), p(1, r1, y1), 0.45, 0.45, RUST_DARK, "CorrodedMetal", { lod = "near" })
		end
	end
	box(out, "PylonHead", "Block", 0, h + 0.4, 0, 17, 1.2, 1.6, RUST, "CorrodedMetal", { lod = "both", rz = if broken then 0.12 else nil })
	for _, e in { -1, 1 } do
		if broken and e > 0 then
			continue
		end
		for k = -1, 1 do
			box(out, "PylonSheave", "Cylinder", e * 7.2, h + 1.2, k * 2, 0.7, 1.8, 1.8, RUST_DARK, "CorrodedMetal", { lod = "near" })
		end
		box(out, "PylonShoe", "Block", e * 7.2, h + 0.2, 0, 1.1, 0.6, 6.4, RUST, "CorrodedMetal", { lod = "near" })
	end
	box(out, "PylonHeadSnow", "Block", 0, h + 1.2, 0, 12, 0.4, 1.7, SNOW, "Snow", { lod = "near" })
	return out
end

Places.oldCabin = oldCabin -- (the one still hanging: shared/ValePlaces)

-- ---- Rescue Hut 7 -----------------------------------------------------------------------------------

local function hutExtras(): { Piece }
	local out: Out = {}
	-- The green board with its white cross on the side wall.
	for _, e in { -1, 1 } do
		box(out, "CrossBoard", "Block", e * 20.15, 9.4, 14, 0.3, 7, 7, "#1b6e43", "SmoothPlastic", { lod = "near" })
		box(out, "CrossBar", "Block", e * 20.35, 9.4, 14, 0.2, 5, 1.7, "#ffffff", "SmoothPlastic", { lod = "near" })
		box(out, "CrossBar", "Block", e * 20.36, 9.4, 14, 0.2, 1.7, 5, "#ffffff", "SmoothPlastic", { lod = "near" })
	end
	-- The radio mast: a red and white lattice on three stays, a dish, a red light.
	local mx, mz, mh = -25, 22, 40
	for k = 0, 7 do
		local y0, y1 = k * mh / 8, (k + 1) * mh / 8
		local c = if k % 2 == 0 then "#d7263d" else "#f4f1ea"
		for _, s in { { -0.8, -0.8 }, { 0.8, -0.8 }, { 0, 0.9 } } do
			post(out, "MastLeg", mx + s[1], y0 - (if k == 0 then 1 else 0), mz + s[2], y1 - y0 + (if k == 0 then 1 else 0), 0.3, c, "Metal", { lod = "both" })
		end
		span(out, "MastBrace", "Block", { mx - 0.8, y0, mz - 0.8 }, { mx + 0.8, y1, mz - 0.8 }, 0.18, 0.18, c, "Metal", { lod = "near" })
		span(out, "MastBrace", "Block", { mx + 0.8, y0, mz - 0.8 }, { mx, y1, mz + 0.9 }, 0.18, 0.18, c, "Metal", { lod = "near" })
		span(out, "MastBrace", "Block", { mx, y0, mz + 0.9 }, { mx - 0.8, y1, mz - 0.8 }, 0.18, 0.18, c, "Metal", { lod = "near" })
	end
	box(out, "MastDish", "Cylinder", mx, 30, mz - 1.6, 0.8, 4, 4, "#e6e9eb", "Metal", { lod = "near", ry = HALF_PI + 0.3 })
	post(out, "MastWhip", mx, mh, mz, 6, 0.2, "#e6e9eb", "Metal", { lod = "near" })
	box(out, "MastLight", "Ball", mx, mh + 0.6, mz, 1.1, 1.1, 1.1, "#ff5252", "Neon", { lod = "both", lamp = "#ff5252" })
	for k, s in { { -9, -6 }, { 9, -8 }, { -2, 10 } } do
		span(out, "MastStay", "Block", { mx, 30, mz }, { mx + s[1], -0.4, mz + s[2] }, 0.12, 0.12, "#9aa1a8", "Metal", { lod = if k == 1 then "near" else "fine" })
	end
	-- The brass bell by the door, a rescue sled ready on its rack, flags, firewood.
	post(out, "BellPost", 12, -0.4, -6, 7, 0.5, BEAM, "Wood", { lod = "near", solid = true })
	box(out, "BellArm", "Block", 11, 6.2, -6, 2.6, 0.35, 0.35, BEAM, "Wood", { lod = "near" })
	post(out, "Bell", 10.2, 4.7, -6, 1.2, 1.3, BRASS, "Metal", { lod = "near" })
	post(out, "BellLip", 10.2, 4.55, -6, 0.3, 1.7, BRASS, "Metal", { lod = "near" })
	for _, e in { -0.9, 0.9 } do
		box(out, "SledRunner", "Block", -13 + e, 0.4, -7, 0.25, 0.4, 8.4, "#c98a4b", "Wood", { lod = "near" })
		span(out, "SledHandle", "Block", { -13 + e, 0.6, -2.9 }, { -13 + e * 0.8, 3, -1.8 }, 0.25, 0.25, "#c98a4b", "Wood", { lod = "near" })
	end
	box(out, "SledBed", "Block", -13, 0.9, -7, 2.4, 0.3, 7.4, "#d9562b", "SmoothPlastic", { lod = "near" })
	box(out, "SledPad", "Block", -13, 1.35, -7, 2, 0.6, 6.6, "#1b6e43", "Fabric", { lod = "near" })
	for _, z in { -9, -5 } do
		box(out, "SledStrap", "Block", -13, 1.4, z, 2.5, 0.66, 0.4, IRON, "Fabric", { lod = "fine" })
	end
	post(out, "HutFlagPole", 24, -0.6, -4, 20, 0.4, "#e6e9eb", "Metal", { lod = "both", solid = true })
	box(out, "HutFlag", "Block", 26.9, 16.9, -4, 6, 4, 0.12, "#22a35a", "Fabric", { lod = "both" })
	box(out, "HutFlagCross", "Block", 26.9, 16.9, -4, 3, 1, 0.2, "#ffffff", "SmoothPlastic", { lod = "both" })
	box(out, "HutFlagCross", "Block", 26.9, 16.9, -4, 1, 3, 0.24, "#ffffff", "SmoothPlastic", { lod = "both" })
	for row = 0, 3 do
		for k = 0, 7 do
			box(out, "Log", "Cylinder", 22, 0.4 + row * 0.9, 12 + k * 1, 2.8, 0.95, 0.95, if (k + row) % 3 == 0 then "#8d6e4f" else "#a0805e", "Wood", { lod = if row < 2 then "near" else "fine" })
		end
	end
	box(out, "LogSnow", "Block", 22, 3.9, 15.5, 2.9, 0.4, 8.4, SNOW, "Snow", { lod = "near" })
	return out
end

-- ---- The trails ----------------------------------------------------------------------------------------

-- The poles along a trail: every TRAIL_STEP studs, one side then the other, each with a pennant.
Places.TRAIL_STEP = 34
function Places.trailPoles(name: string): { { number } }
	local pts = Snow.TRAILS[name]
	local out = {}
	local carry, side = 0, 1
	for i = 1, #pts - 1 do
		local a, b = pts[i], pts[i + 1]
		local du, dv = b[1] - a[1], b[2] - a[2]
		local len = math.sqrt(du * du + dv * dv)
		while carry < len do
			local t = carry / len
			table.insert(out, { a[1] + du * t - dv / len * 9 * side, a[2] + dv * t + du / len * 9 * side, math.atan2(du, dv) })
			side = -side
			carry += Places.TRAIL_STEP
		end
		carry -= len
	end
	return out
end
local function trailPole(c: string): { Piece }
	local out: Out = {}
	post(out, "TrailPole", 0, -1, 0, 9, 0.34, "#e9dfc8", "Wood", { lod = "both" })
	post(out, "TrailBand", 0, 5.2, 0, 0.9, 0.4, c, "SmoothPlastic", { lod = "near" })
	for k = 0, 2 do
		box(out, "TrailFlag", "Block", 0.65 + k * 0.75, 7.1, 0, 0.8, 1.6 - k * 0.5, 0.1, c, "Fabric", { lod = if k == 0 then "both" else "near" })
	end
	box(out, "TrailReflector", "Block", 0, 4.4, 0, 0.42, 0.5, 0.42, "#fff3c4", "SmoothPlastic", { lod = "fine", lamp = "#ffe7a0" })
	box(out, "TrailSnow", "Ball", 0, -0.1, 0, 2.2, 0.9, 2.2, SNOW, "Snow", { lod = "near" })
	return out
end

-- ---- All of it -----------------------------------------------------------------------------------------

local function groundUV(u: number, v: number): number
	local x, z = Snow.toWorld(u, v)
	return Snow.sample(x, z).h
end

-- A fingerpost at resort (u, v) with arms { words, u, v } pointing at places.
local function signpost(u: number, v: number, arms: { { any } }): Spot
	local x, z = Snow.toWorld(u, v)
	local list = {}
	for _, a in arms do
		local tx, tz = Snow.toWorld(a[2], a[3])
		table.insert(list, { a[1], math.atan2(tx - x, tz - z) })
	end
	return { x = x, y = groundUV(u, v) + SINK, z = z, yaw = 0, kind = "fingerpost", make = function()
		return Town.fingerpost(list)
	end }
end

function Places.spots(): { Spot }
	local out: { Spot } = {}
	local function add(f: Frame, kind: string, make: () -> { Piece }, city: boolean?)
		table.insert(out, spotIn(f, kind, make, city))
	end
	-- Hollowmere Lodge.
	for _, key in { "lobby", "dining", "library", "bathhouse", "warmhut", "rescue" } do
		local b = Places.BUILDINGS[key]
		add(b.at, key, function()
			local pieces: Out = {}
			if key == "dining" then
				wing(pieces, b.shop, 1)
			elseif key == "library" then
				wing(pieces, b.shop, 0)
			else
				Town.chalet(pieces, b.shop, b.seed)
			end
			if key == "lobby" then
				Town.innExtras(pieces, b.shop, "WELCOME")
			end
			return pieces
		end, true)
	end
	add(EAST_AT, "eastwing", eastWing, true)
	add(TOWER_AT, "tower", tower, true)
	add(LODGE, "court", court, true)
	add(inside(LODGE, FOUNTAIN.x, FOUNTAIN.z, 0), "fountain", fountain, true)
	add(inside(LODGE, 30, -22, 0.5), "sleigh", function()
		local pieces: Out = {}
		sleigh(pieces, 0, 0, 0)
		return pieces
	end)
	add(inside(LODGE, TERRACE.x, TERRACE.z, 0), "terrace", terrace, true)
	add(inside(LODGE, 26, -96, 0, -0.6), "drivesign", driveSign)
	-- Steamvale.
	add(STEAM, "steamcourt", steamCourt, true)
	add(inside(STEAM, -66, -88, HALF_PI), "springsign", springSign)
	for i, q in Places.POOLS do
		add(inside(STEAM, q.x, q.z, 0, -0.6), "pool", function()
			return pool(q, 40 + i)
		end)
	end
	-- Lake Glassmere.
	add(WARM, "warmextras", warmExtras, true)
	for i, f in Places.FISHING do
		add(Places.fishingFrame(i), "fishinghut", function()
			return fishingHut(f[4] :: any, i, f[5] :: any)
		end)
	end
	-- The Snowcat Depot.
	add(DEPOT, "depot", depot, true)
	add(inside(DEPOT, 2, -9, 0.25, -0.05), "snowcat", function()
		local pieces: Out = {}
		snowcat(pieces, 0, 0, 0, "#1e88e5", "2")
		return pieces
	end)
	-- The Old Line: the station, the pylons down the slope, the cable slack between them, the cabin.
	add(OLD, "oldstation", oldStation, true)
	local heads: { { number } } = {}
	for i, p in Places.PYLONS do
		local y = groundUV(p[1], p[2])
		add(frameAt(p[1], p[2], 0, 1, y), "pylon", function()
			return pylon(p[3], i == #Places.PYLONS)
		end)
		table.insert(heads, { p[1], p[2], y + p[3] + 2.1 })
	end
	-- (In the station's frame, x across and z back up the hill: the cables' run down to pylon 1.)
	add(OLD, "oldcable", function()
		local pieces: Out = {}
		-- (Round the back of the great wheel, shared by both runs.)
		local W0 = Places.WHEEL
		local prevArc: { number }? = nil
		for k = 0, 12 do
			local t = -HALF_PI + k / 12 * math.pi
			local q = { W0.x + math.sin(t) * W0.r, W0.y, W0.z + math.cos(t) * W0.r }
			if prevArc then
				rod(pieces, "WheelCable", prevArc, q, 0.36, "#4a4038", "Metal", { lod = "near" })
			end
			prevArc = q
		end
		local last = { W0.x - W0.r, W0.y, W0.z }
		local list: { { number } } = {}
		for _, h in heads do
			table.insert(list, { -7.2, h[3] - OLD.y, h[2] - PADS.oldline.v })
		end
		-- The near cable, whole as far as the second pylon.
		for i = 1, 2 do
			local b = list[i]
			local a = last
			local n = 10
			local prev = a
			for k = 1, n do
				local t = k / n
				local sag = -9 * 4 * t * (1 - t) * (if i == 1 then 0.35 else 1)
				local q = { a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t + sag, a[3] + (b[3] - a[3]) * t }
				rod(pieces, "OldCable", prev, q, 0.36, "#4a4038", "Metal", { lod = "both" })
				prev = q
			end
			last = b
		end
		-- The far one, snapped: a tail hanging from the station's wheel over the edge.
		local tail = { { W0.x + W0.r, W0.y, W0.z }, { 13.6, 7.4, 1 }, { 15.4, 4.4, -4 }, { 16.4, 0.2, -10 }, { 17.4, -2.5, -18 }, { 15.6, -8, -30 } }
		for k = 1, #tail - 1 do
			rod(pieces, "SnappedCable", tail[k], tail[k + 1], 0.36, "#4a4038", "Metal", { lod = "near" })
		end
		return pieces
	end)
	do
		-- The cabin, stopped for good a third of the way to the first pylon.
		local h = heads[1]
		local t = 0.42
		local W0 = Places.WHEEL
		local x0 = W0.x - W0.r
		local z0, z1 = W0.z, h[2] - PADS.oldline.v
		local y0, y1 = W0.y, h[3] - OLD.y
		local f = inside(OLD, x0 + (-7.2 - x0) * t, z0 + (z1 - z0) * t, 0, y0 + (y1 - y0) * t - 9 * 4 * t * (1 - t) * 0.35)
		Places.CABIN = f
		add(f, "oldcabin", function()
			local pieces: Out = {}
			oldCabin(pieces)
			return pieces
		end)
	end
	-- Rescue Hut 7.
	add(HUT, "hutextras", hutExtras, true)
	-- The trails' poles, and the signposts that send you up them.
	for name, c in { hut = "#d9562b", oldline = "#8e1f28", leap = "#1f6fd1" } :: { [string]: string } do
		for _, p in Places.trailPoles(name) do
			local x, z = Snow.toWorld(p[1], p[2])
			table.insert(out, { x = x, y = Snow.sample(x, z).h + SINK, z = z, yaw = Snow.yawOf(math.sin(p[3]), math.cos(p[3])), kind = "trailpole", make = function()
				return trailPole(c)
			end })
		end
	end
	local T = Snow.TRAILS
	table.insert(out, signpost(866, 9972, { { "RESCUE HUT 7", T.hut[2][1], T.hut[2][2] }, { "GLASSMERE HUT", 900, 10000 }, { "ALPENGLOW VILLAGE", 600, 9905 } }))
	table.insert(out, signpost(-604, 10872, { { "OLD CABLE LINE", T.oldline[2][1], T.oldline[2][2] }, { "HOLLOWMERE LODGE", -500, 10880 } }))
	return Kit.dressSpots(out)
end

-- Where steam rises (client/SnowLife): { x, y, z, how wide }.
function Places.steam(): { { number } }
	local out = {}
	for _, q in Places.POOLS do
		local x, z = toWorld(STEAM, q.x, q.z)
		table.insert(out, { x, STEAM.y - 0.6 + q.y, z, q.r * 1.5 })
	end
	local x, z = toWorld(STEAM, 0, 38)
	table.insert(out, { x, STEAM.y + 1.6, z, 3 })
	return out
end

return Places
