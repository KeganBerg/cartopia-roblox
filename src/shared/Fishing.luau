--!strict
-- Fishing (Roblox only; Kegan approved the plan, odds and prizes on 2026-12-24: "Build it as
-- planned"). Players fish from glowing marks at real places in the world with one button: hold to
-- cast, tap when the bobber dunks, then hold to keep the fish inside the green zone of the reel
-- bar until the catch ring is full. Every catch pays coins, XP (and gems from Epic up); each spot
-- has one fish of each rarity, and the Fish Book (a chapter of the Explorer's Book) keeps every
-- fish caught and its biggest weight. Mythic fish only bite at night.
--
-- Plain arithmetic, so the tests, the server and the client share it: server/Fishing runs every
-- cast (the bite, the fish, the pay, the record); client/Fishing draws the line, the bobber, the
-- cast and reel bars and Old Pete; client/Popups/Fishing the catch card; shared/FishModels the
-- fish, rods and bobber; shared/FishingDeck the Lakeside deck on the bridge.
--
-- Spots ship in steps (the plan's build steps): 1 Lakeside Bridge; 2 Seaport Quay and Snapper
-- Bay, the rods for sale, the Biggest Catch board; 3 Frostfall Pool and the full-book prizes. A spot
-- with `open = false` has its fish in the book (as silhouettes) but no marks yet.
--
-- Every number here was shown to Kegan first: ask him before changing any.

local roblox: any = (getfenv(1) :: any).game
local function shared(name: string): any
	return if roblox
		then require(roblox:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name))
		else (require :: any)("./" .. name)
end

local Landscape = shared("Landscape")
local Metro = shared("Metro")
local Harbour = shared("Harbour")
local IslandSpots = shared("IslandSpots")
local IceCave = shared("IceCave")

local Fishing = {}

Fishing.STORE = "Fishing_v1"

-- ---- Rarities (Kegan's table, 2026-12-24) ----------------------------------------------------------
-- odds: out of 100 with the free rod by day (Mythic only bites at night, its share going to the
-- rest). coins: before the spot's bonus. reel: how the fish swims on the reel bar (speed: bar widths
-- a second; turn: direction changes a second; gain: catch ring filled a second while inside the
-- zone; zone: the green zone's width, before the rod's bonus).
export type Rarity = {
	id: string,
	name: string,
	odds: number,
	coins: number,
	xp: number,
	gems: number,
	color: string,
	dark: string,
	reel: { speed: number, turn: number, gain: number, zone: number },
}
Fishing.RARITIES = {
	{ id = "junk", name = "Junk", odds = 10, coins = 10, xp = 0, gems = 0, color = "#9aa5ad", dark = "#5c666e", reel = { speed = 0.16, turn = 0.5, gain = 0.34, zone = 0.34 } },
	{ id = "common", name = "Common", odds = 45, coins = 40, xp = 5, gems = 0, color = "#cfd8dc", dark = "#78909c", reel = { speed = 0.24, turn = 0.7, gain = 0.28, zone = 0.32 } },
	{ id = "uncommon", name = "Uncommon", odds = 25, coins = 100, xp = 10, gems = 0, color = "#66e07a", dark = "#2e9e45", reel = { speed = 0.3, turn = 0.85, gain = 0.25, zone = 0.3 } },
	{ id = "rare", name = "Rare", odds = 13, coins = 250, xp = 20, gems = 0, color = "#4fb3ff", dark = "#1f6fd1", reel = { speed = 0.36, turn = 1.0, gain = 0.22, zone = 0.28 } },
	{ id = "epic", name = "Epic", odds = 5, coins = 800, xp = 40, gems = 2, color = "#c07bff", dark = "#7a35d6", reel = { speed = 0.44, turn = 1.25, gain = 0.2, zone = 0.26 } },
	{ id = "legendary", name = "Legendary", odds = 1.8, coins = 3000, xp = 100, gems = 10, color = "#ffc93a", dark = "#d68a00", reel = { speed = 0.52, turn = 1.5, gain = 0.18, zone = 0.24 } },
	{ id = "mythic", name = "Mythic", odds = 0.2, coins = 15000, xp = 250, gems = 50, color = "#ff4f8a", dark = "#c2185b", reel = { speed = 0.6, turn = 1.8, gain = 0.16, zone = 0.22 } },
} :: { Rarity }
local rarityById: { [string]: Rarity } = {}
for _, r in Fishing.RARITIES do
	rarityById[r.id] = r
end
function Fishing.rarity(id: string): Rarity
	return rarityById[id] or Fishing.RARITIES[2]
end
-- The tiers the rod's luck (and a Perfect Cast, and a Lucky Potion) multiply.
local LUCKY = { rare = true, epic = true, legendary = true, mythic = true }
-- All the luck together never goes past this (a Golden Rod with a Lucky Potion).
Fishing.MAX_LUCK = 3
-- A Perfect Cast (let go inside PERFECT on the power arc) adds this much luck.
Fishing.PERFECT_LUCK = 1.1
Fishing.PERFECT = { 0.78, 0.94 }

-- ---- Spots -----------------------------------------------------------------------------------------
-- bonus: on each catch's coins. open: has marks in this build.
export type Mark = { x: number, y: number, z: number, yaw: number } -- yaw: the way the player faces (to the water)
export type Spot = { id: string, name: string, icon: string, bonus: number, open: boolean, marks: { Mark }, title: string, water: number }
Fishing.SPOTS = {
	{ id = "lake", name = "Lakeside Bridge", icon = "🌉", bonus = 1, open = true, marks = {}, title = "Lake Angler", water = Landscape.WATER },
	{ id = "seaport", name = "Seaport Quay", icon = "⚓", bonus = 1, open = true, marks = {}, title = "Harbour Hand", water = 0 },
	{ id = "snapper", name = "Snapper Bay", icon = "🏝️", bonus = 1.25, open = true, marks = {}, title = "Reef Ranger", water = 0 },
	{ id = "frostfall", name = "Frostfall Pool", icon = "❄️", bonus = 1.5, open = true, marks = {}, title = "Ice Fisher", water = 0 },
} :: { Spot }
local spotById: { [string]: Spot } = {}
for _, s in Fishing.SPOTS do
	spotById[s.id] = s
end
function Fishing.spot(id: string): Spot?
	return spotById[id]
end

-- The Lakeside deck (shared/FishingDeck builds it): a timber deck off the bridge's west walkway
-- (the bridge runs along z at x = Landscape.BRIDGE.x), level with it. Its back edge is the bridge's
-- rail line, where an opening in the rail lets you walk on; it reaches OUT studs west over the
-- lake, LEN long, centred on z.
local B = Landscape.BRIDGE
Fishing.DECK = {
	x = B.x - (Landscape.ROAD_HALF + 4.5), -- the rail line (the deck's back edge)
	z = -650, -- the middle of the lake, between the towers' cables (feet at -595 and -705)
	top = -0.6 + Landscape.DECK, -- the bridge's road and walkway top
	out = 16,
	len = 40,
	gap = 12, -- the opening in the bridge's rail
}
local D = Fishing.DECK
-- The marks: four along the deck's outer rail, facing west (-x) over the lake.
do
	local lake = Fishing.SPOTS[1]
	for _, dz in { -13.5, -4.5, 4.5, 13.5 } do
		table.insert(lake.marks, { x = D.x - D.out + 2.6, y = D.top, z = D.z + dz, yaw = math.pi / 2 })
	end
end
-- Old Pete stands by the deck's opening; the free rod comes from him.
Fishing.PETE = { x = D.x - 3.2, y = D.top, z = D.z + D.gap / 2 + 3.5, yaw = math.pi / 2 + 0.6 }
Fishing.PETE_NAME = "Old Pete"
-- His look (client/QuestFolk): a bucket hat, a fishing vest over a checked shirt, waders, a white
-- beard; a rod in his hand.
Fishing.PETE_LOOK = { skin = "#e0ac69", shirt = "#b23a2e", pants = "#4a5d3a", top = "jacket", coat = "#6b7f4a", hair = "short", hairColour = "#d9d9d9", hat = "bucket", hatColour = "#8a9a6a", beard = "#eeeeee", hold = "rod", pose = "wave" }
Fishing.PETE_REACH = 14

-- Seaport Quay: the west quay of Meridian's harbour (shared/Harbour, in its block's frame), on the
-- open stretch between the fish market hall and the moored boat, facing out over the basin (+u)
-- behind the quay's rail; mooring bollards at v 18, 36 and 54 stand between the marks.
do
	local sea = spotById.seaport
	local hu, hv = Metro.harbourBlock()
	local top = Metro.Y - 0.6 + Harbour.G -- the quay's top (the block's frame sits 0.6 under the street)
	sea.water = Metro.Y - 0.6 + Harbour.WATER
	local ex, ez = Metro.toWorld(1, 0)
	local ox, oz = Metro.toWorld(0, 0)
	local dx, dz = ex - ox, ez - oz -- +u in the world: out over the basin
	local yaw = math.atan2(-dx, -dz)
	for _, v in { 24, 30, 42, 48 } do
		local x, z = Metro.toWorld(hu + Harbour.BASIN.u0 - 4, hv + v)
		table.insert(sea.marks, { x = x, y = top, z = z, yaw = yaw })
	end
	-- Where its sign stands: on the quay behind the marks, between the pairs.
	local sx, sz = Metro.toWorld(hu + Harbour.BASIN.u0 - 9, hv + 36)
	Fishing.SEAPORT_SIGN = { x = sx, y = top, z = sz, yaw = yaw }
	-- The week's Biggest Catch board: by the fish market hall's open quay side (the hall spans u
	-- -131..-91, v 20..84), facing the quay and the water like the sign.
	local bx, bz = Metro.toWorld(hu + Harbour.BASIN.u0 - 29, hv + 58)
	Fishing.CATCH_BOARD = { x = bx, y = top, z = bz, yaw = yaw }
end
-- Rows on the Biggest Catch board (bragging only: no prize).
Fishing.BOARD_TOP = 5
-- Rarities that count for the "Catch a Rare or better" goal.
Fishing.RARE_UP = { rare = true, epic = true, legendary = true, mythic = true }

-- Snapper Bay: Mango Key's fishing village (shared/IslandSpots "snapperbay", in its own frame: u
-- across, v out to sea). Its jetty's two cross walks (v 186 and 226, u -58 to 58, open-sided)
-- each end over open water past the huts: a mark at each end, facing out along the walk.
local SNAPPER_JETTY = 2.4 -- over the sea's top (IslandSpots' JETTY)
do
	local sb = spotById.snapper
	local F = IslandSpots.frame("snapperbay")
	sb.water = 0 -- the sea's top (shared/Island.WATER)
	for _, m in { { -55.5, 186, -1 }, { 55.5, 186, 1 }, { -55.5, 226, -1 }, { 55.5, 226, 1 } } do
		local x, z = IslandSpots.toWorld(F, m[1], m[2])
		local x2, z2 = IslandSpots.toWorld(F, m[1] + m[3], m[2])
		local dx, dz = x2 - x, z2 - z
		table.insert(sb.marks, { x = x, y = sb.water + SNAPPER_JETTY, z = z, yaw = math.atan2(-dx, -dz) })
	end
	-- Its sign: on pilings in the water beside the main walk, just short of the first cross walk,
	-- facing back up the jetty (-v) to the players walking out.
	local sx, sz = IslandSpots.toWorld(F, 9, 180)
	local fx, fz = IslandSpots.toWorld(F, 9, 179)
	Fishing.SNAPPER_SIGN = { x = sx, y = sb.water + SNAPPER_JETTY, z = sz, yaw = math.atan2(-(fx - sx), -(fz - sz)) }
end
-- Frostfall Pool: the Frozen Lake in the secret ice cave (shared/IceCave's lake room). Four holes
-- cut in its ice by the old ice-fishing camp, a mark behind each facing the lake's middle; the
-- bobber drops into the hole (HOLE_FROST ahead), its dark water drawn just over the ice's top (the
-- lake's ice is one solid piece, so the hole is a dark disc on it, as the old camp's).
Fishing.HOLE_FROST = 5
do
	local fr = spotById.frostfall
	local l = IceCave.ROOMS.lake
	local O = IceCave.ORIGIN
	local cx, cz = O.x + l.x, O.z + l.z
	local top = O.y + 1.2 -- the lake ice's top
	fr.water = top + 0.05
	local r = IceCave.LAKE_R - 13
	for _, da in { -0.62, -0.36, 0.36, 0.62 } do
		local a = math.pi * 0.25 + da
		local x, z = cx + math.cos(a) * r, cz + math.sin(a) * r
		-- Facing the lake's middle (a mark looks along -z of its yaw).
		table.insert(fr.marks, { x = x, y = top, z = z, yaw = math.atan2(-(cx - x), -(cz - z)) })
	end
	-- Its sign: on the snowy shore behind the marks, by the old camp, facing the lake.
	local sa = math.pi * 0.25
	local sr = IceCave.LAKE_R + 3.5
	local sx, sz = cx + math.cos(sa) * sr, cz + math.sin(sa) * sr
	Fishing.FROSTFALL_SIGN = { x = sx, y = O.y, z = sz, yaw = math.atan2(-(cx - sx), -(cz - sz)) }
end
-- How close (flat studs) your feet must be to a mark to fish from it, and how far you can wander
-- off it before fishing stops.
Fishing.MARK_REACH = 5
Fishing.LEAVE = 7

-- Where the bobber lands from mark m with power p (0..1): straight out the way the mark faces,
-- on the water (or, in winter at the lake, in the hole cut in the ice under the mark).
Fishing.WATER_Y = Landscape.WATER
-- The water's top at a spot (world y).
function Fishing.water(spotId: string): number
	local s = spotById[spotId]
	return if s then s.water else Fishing.WATER_Y
end
function Fishing.landing(spotId: string, m: Mark, power: number, winter: boolean): (number, number, number)
	local dist = if spotId == "frostfall" then Fishing.HOLE_FROST elseif winter and spotId == "lake" then Fishing.HOLE_OUT else 9 + 13 * math.clamp(power, 0, 1)
	local fx, fz = -math.sin(m.yaw), -math.cos(m.yaw)
	return m.x + fx * dist, Fishing.water(spotId), m.z + fz * dist
end
-- (Winter: the lake is ice; each mark has its hole this far out.)
Fishing.HOLE_OUT = 12

-- ---- Fish ------------------------------------------------------------------------------------------
-- One of each rarity at each spot. kg: the weight a catch can have. look: how shared/FishModels
-- draws it (kind: fish, flat, pike, carp, eel, bill, squid, monk; len: studs long at card size;
-- h / w: height and width against its length; colours top to belly, fins; marks: bars, spots,
-- stripe; glow: a soft light of its own).
export type Fish = { id: string, name: string, spot: string?, rarity: string, kg: { number }, look: { [string]: any } }
Fishing.FISH = {
	-- Lakeside Bridge
	{ id = "perch", name = "Perch", spot = "lake", rarity = "common", kg = { 0.2, 1.4 }, look = { kind = "fish", len = 3.4, h = 0.3, w = 0.17, top = "#4f6b2a", side = "#b9b44a", belly = "#f3ecc8", fin = "#ff7b2e", marks = "bars", markColor = "#2f3f18", tail = "fork" } },
	{ id = "bluegill", name = "Bluegill", spot = "lake", rarity = "uncommon", kg = { 0.2, 1.2 }, look = { kind = "flat", len = 3.0, h = 0.52, w = 0.14, top = "#2f5560", side = "#6f8f6a", belly = "#ff9a3c", fin = "#3c5a66", marks = "bars", markColor = "#3b5550", ear = "#141c2c", tail = "round" } },
	{ id = "rainbowtrout", name = "Rainbow Trout", spot = "lake", rarity = "rare", kg = { 0.8, 4.5 }, look = { kind = "fish", len = 3.8, h = 0.24, w = 0.15, top = "#4e6a3c", side = "#c9d3b0", belly = "#f6f1e4", fin = "#8a9a6a", marks = "spots", markColor = "#1d2415", stripe = "#ff6f91", tail = "fork" } },
	{ id = "pike", name = "Pike", spot = "lake", rarity = "epic", kg = { 3, 16 }, look = { kind = "pike", len = 4.6, h = 0.2, w = 0.14, top = "#3a5a2c", side = "#7ea05a", belly = "#e8edc8", fin = "#9a6a3a", marks = "spots", markColor = "#d8e6a6", tail = "fork" } },
	{ id = "goldencarp", name = "Golden Carp", spot = "lake", rarity = "legendary", kg = { 4, 22 }, look = { kind = "carp", len = 4.2, h = 0.32, w = 0.19, top = "#d08a10", side = "#ffcb3a", belly = "#fff1b8", fin = "#ff9f1a", marks = "scales", markColor = "#e9a71c", tail = "fork", glow = "#ffd060" } },
	{ id = "lakeghost", name = "Lake Ghost", spot = "lake", rarity = "mythic", kg = { 6, 30 }, look = { kind = "fish", len = 4.4, h = 0.28, w = 0.16, top = "#bfe8ff", side = "#e8f8ff", belly = "#ffffff", fin = "#9fd8ff", marks = "none", tail = "veil", ghost = true, glow = "#9fe0ff" } },
	-- Seaport Quay (step 2)
	{ id = "herring", name = "Herring", spot = "seaport", rarity = "common", kg = { 0.1, 0.6 }, look = { kind = "fish", len = 3.0, h = 0.22, w = 0.12, top = "#3d6c8c", side = "#c9d7e0", belly = "#f4f7f9", fin = "#9fb3c0", marks = "none", tail = "fork" } },
	{ id = "mackerel", name = "Mackerel", spot = "seaport", rarity = "uncommon", kg = { 0.3, 2 }, look = { kind = "fish", len = 3.4, h = 0.2, w = 0.14, top = "#1e6f6a", side = "#b8d2d6", belly = "#f3f6f7", fin = "#5f8a8c", marks = "waves", markColor = "#0f3b3d", tail = "fork" } },
	{ id = "seabass", name = "Sea Bass", spot = "seaport", rarity = "rare", kg = { 1, 9 }, look = { kind = "fish", len = 3.8, h = 0.28, w = 0.16, top = "#4f5f6c", side = "#b8c2ca", belly = "#eef1f3", fin = "#6d7a85", marks = "stripes", markColor = "#7d8a96", tail = "fork" } },
	{ id = "monkfish", name = "Monkfish", spot = "seaport", rarity = "epic", kg = { 4, 40 }, look = { kind = "monk", len = 4.0, h = 0.22, w = 0.42, top = "#6a5440", side = "#8c7358", belly = "#d9c6a8", fin = "#5a4634", marks = "spots", markColor = "#4a3a2a", tail = "round" } },
	{ id = "bluefintuna", name = "Bluefin Tuna", spot = "seaport", rarity = "legendary", kg = { 60, 400 }, look = { kind = "fish", len = 5.0, h = 0.3, w = 0.22, top = "#13305e", side = "#8aa6c0", belly = "#eef3f7", fin = "#ffd23a", marks = "finlets", markColor = "#ffd23a", tail = "moon", glow = "#7fb8ff" } },
	{ id = "harbourkraken", name = "Harbour Kraken", spot = "seaport", rarity = "mythic", kg = { 50, 300 }, look = { kind = "squid", len = 4.6, h = 0.26, w = 0.26, top = "#7a1840", side = "#b8306a", belly = "#ffb3cf", fin = "#5a0f30", marks = "spots", markColor = "#ffd1e2", glow = "#ff5fa2" } },
	-- Snapper Bay (step 2)
	{ id = "yellowsnapper", name = "Yellow Snapper", spot = "snapper", rarity = "common", kg = { 0.3, 2.5 }, look = { kind = "fish", len = 3.2, h = 0.3, w = 0.15, top = "#d65a4a", side = "#ff9e8a", belly = "#ffe6dc", fin = "#ffd23a", marks = "stripe", stripe = "#ffd23a", tail = "fork" } },
	{ id = "parrotfish", name = "Parrotfish", spot = "snapper", rarity = "uncommon", kg = { 0.5, 4 }, look = { kind = "fish", len = 3.4, h = 0.32, w = 0.17, top = "#1fa59a", side = "#4fd6c6", belly = "#ff9ecb", fin = "#ff6fb2", marks = "scales", markColor = "#159085", beak = "#e8f5f2", tail = "moon" } },
	{ id = "mahimahi", name = "Mahi-Mahi", spot = "snapper", rarity = "rare", kg = { 3, 18 }, look = { kind = "mahi", len = 4.2, h = 0.3, w = 0.14, top = "#1f8f5a", side = "#d9d23a", belly = "#fff4a8", fin = "#2fa0d8", marks = "spots", markColor = "#2a7fc4", tail = "fork" } },
	{ id = "swordfish", name = "Swordfish", spot = "snapper", rarity = "epic", kg = { 40, 300 }, look = { kind = "bill", len = 5.0, h = 0.2, w = 0.16, top = "#2b3a52", side = "#8a96a8", belly = "#e6ebf0", fin = "#33435c", marks = "none", tail = "moon", sail = false } },
	{ id = "bluemarlin", name = "Blue Marlin", spot = "snapper", rarity = "legendary", kg = { 80, 500 }, look = { kind = "bill", len = 5.2, h = 0.22, w = 0.16, top = "#0f3e8a", side = "#6aa8e8", belly = "#f0f5fa", fin = "#1a5fbf", marks = "bars", markColor = "#9fd0ff", tail = "moon", sail = true, glow = "#7fb8ff" } },
	{ id = "sunfinmarlin", name = "Sunfin Marlin", spot = "snapper", rarity = "mythic", kg = { 100, 600 }, look = { kind = "bill", len = 5.4, h = 0.22, w = 0.16, top = "#e06a00", side = "#ffc23a", belly = "#fff3c8", fin = "#ff7a1a", marks = "bars", markColor = "#fff0a0", tail = "moon", sail = true, glow = "#ffb84a" } },
	-- Frostfall Pool (step 3)
	{ id = "iceminnow", name = "Ice Minnow", spot = "frostfall", rarity = "common", kg = { 0.05, 0.3 }, look = { kind = "fish", len = 2.8, h = 0.2, w = 0.12, top = "#7fb2cf", side = "#d6ecf7", belly = "#ffffff", fin = "#b6dcef", marks = "stripe", stripe = "#9fd0e8", tail = "fork" } },
	{ id = "arcticchar", name = "Arctic Char", spot = "frostfall", rarity = "uncommon", kg = { 0.5, 5 }, look = { kind = "fish", len = 3.6, h = 0.24, w = 0.15, top = "#3e5568", side = "#9fb4c2", belly = "#ff6a4a", fin = "#ff8a5a", marks = "spots", markColor = "#ffd6c8", tail = "fork" } },
	{ id = "frostcod", name = "Frost Cod", spot = "frostfall", rarity = "rare", kg = { 2, 20 }, look = { kind = "fish", len = 4.0, h = 0.26, w = 0.18, top = "#5d7a8a", side = "#a9c2cf", belly = "#eef6fa", fin = "#7f9aa8", marks = "spots", markColor = "#3f5866", barbel = true, tail = "round" } },
	{ id = "glaciereel", name = "Glacier Eel", spot = "frostfall", rarity = "epic", kg = { 2, 12 }, look = { kind = "eel", len = 5.0, h = 0.1, w = 0.1, top = "#3f7fb0", side = "#8fd0f5", belly = "#e8f7ff", fin = "#6fb8e8", marks = "none", glow = "#8fe0ff" } },
	{ id = "crystalpike", name = "Crystal Pike", spot = "frostfall", rarity = "legendary", kg = { 5, 25 }, look = { kind = "pike", len = 4.8, h = 0.2, w = 0.14, top = "#7fd8ff", side = "#c8f2ff", belly = "#ffffff", fin = "#9fe6ff", marks = "spots", markColor = "#ffffff", tail = "fork", crystal = true, glow = "#a8ecff" } },
	{ id = "frostfallleviathan", name = "Frostfall Leviathan", spot = "frostfall", rarity = "mythic", kg = { 200, 900 }, look = { kind = "eel", len = 5.6, h = 0.13, w = 0.12, top = "#e8f4ff", side = "#ffffff", belly = "#cfe9ff", fin = "#5fc8ff", marks = "spines", markColor = "#5fc8ff", crystal = true, glow = "#6fd4ff" } },
} :: { Fish }
-- Junk (about 1 cast in 10): no book page, a laugh and a few coins.
Fishing.JUNK = {
	{ id = "boot", name = "Old Boot", rarity = "junk", kg = { 0.4, 1.2 }, look = { kind = "boot" } },
	{ id = "can", name = "Tin Can", rarity = "junk", kg = { 0.05, 0.2 }, look = { kind = "can" } },
	{ id = "weed", name = "Clump of Weed", rarity = "junk", kg = { 0.1, 0.6 }, look = { kind = "weed" } },
	{ id = "bottle", name = "Message in a Bottle", rarity = "junk", kg = { 0.3, 0.8 }, look = { kind = "bottle" } },
} :: { Fish }
local fishById: { [string]: Fish } = {}
for _, f in Fishing.FISH do
	fishById[f.id] = f
end
for _, f in Fishing.JUNK do
	fishById[f.id] = f
end
function Fishing.fish(id: string): Fish?
	return fishById[id]
end
-- A spot's fish, rarest last (the book's order).
function Fishing.fishAt(spotId: string): { Fish }
	local out = {}
	for _, f in Fishing.FISH do
		if f.spot == spotId then
			table.insert(out, f)
		end
	end
	return out
end
local function fishOf(spotId: string, rarity: string): Fish?
	for _, f in Fishing.FISH do
		if f.spot == spotId and f.rarity == rarity then
			return f
		end
	end
	return nil
end
Fishing.fishOf = fishOf

-- ---- Rods (Kegan's prices, 2026-12-24; on sale from step 2) ------------------------------------------
-- luck: on Rare and up. zone: added to the reel bar's green zone (share of its width). wait: the
-- bite comes this many seconds after the bobber lands.
export type Rod = { id: string, name: string, price: number, luck: number, zone: number, wait: { number }, colors: { string } }
Fishing.RODS = {
	{ id = "starter", name = "Starter Rod", price = 0, luck = 1, zone = 0, wait = { 3, 10 }, colors = { "#8d5a2b", "#e0c08a", "#c62828" } },
	{ id = "carbon", name = "Carbon Rod", price = 25000, luck = 1.25, zone = 0.032, wait = { 3, 9 }, colors = { "#22262e", "#5f6b7a", "#2f8bff" } },
	{ id = "pro", name = "Pro Rod", price = 120000, luck = 1.5, zone = 0.064, wait = { 2, 8 }, colors = { "#0f3e8a", "#c9d6e6", "#ff7a1a" } },
	{ id = "golden", name = "Golden Rod", price = 500000, luck = 2, zone = 0.096, wait = { 2, 6 }, colors = { "#c98a12", "#ffe28a", "#7a35d6" } },
} :: { Rod }
local rodById: { [string]: Rod } = {}
for _, r in Fishing.RODS do
	rodById[r.id] = r
end
function Fishing.rod(id: string?): Rod
	return rodById[id or ""] or Fishing.RODS[1]
end
-- Whether rods are for sale in this build (the plan's step 2).
Fishing.SHOP = false

-- ---- Milestones (once each) -----------------------------------------------------------------------
-- Every fish at a spot: its title, 15,000 coins and 25 gems. 100 fish: HOOKED and 50 gems. All 24
-- fish: MASTER ANGLER (its aura and the Reel Rover come with the last spot, step 3).
export type Milestone = { key: string, spot: string?, at: number?, all: boolean?, title: string, coins: number, gems: number, aura: string?, car: string? }
Fishing.MILESTONES = {
	{ key = "spot:lake", spot = "lake", title = "Lake Angler", coins = 15000, gems = 25 },
	{ key = "spot:seaport", spot = "seaport", title = "Harbour Hand", coins = 15000, gems = 25 },
	{ key = "spot:snapper", spot = "snapper", title = "Reef Ranger", coins = 15000, gems = 25 },
	{ key = "spot:frostfall", spot = "frostfall", title = "Ice Fisher", coins = 15000, gems = 25 },
	{ key = "hooked", at = 100, title = "Hooked", coins = 0, gems = 50 },
	-- MASTER ANGLER: the Undertow aura and the Reel Rover pickup (Kegan OK'd its model 2026-12-24;
	-- tools/rollcars). Until a publish puts the car in the game data, catch-up gives it later.
	{ key = "master", all = true, title = "Master Angler", coins = 0, gems = 0, aura = "undertow", car = "reelrover" },
} :: { Milestone }

-- ---- Timings -------------------------------------------------------------------------------------
Fishing.HOOK_WINDOW = 1.2 -- seconds to tap once the bobber dunks
Fishing.HOOK_SLACK = 0.8 -- the server's allowance on top (the tap's trip to the server)
Fishing.FLY = 0.75 -- the bobber's flight out
Fishing.REEL_START = 0.3 -- the catch ring's fill when reeling starts
Fishing.REEL_LOSE = 0.2 -- emptied a second while the fish is outside the zone
Fishing.REEL_MAX = 60 -- the longest a fight can go before it counts as lost
-- The shortest a fight can take (perfect play), less the trip to the server: a landing sooner than
-- this didn't happen.
function Fishing.reelMin(rarity: string): number
	local r = Fishing.rarity(rarity).reel
	return math.max(1, (1 - Fishing.REEL_START) / r.gain * 0.8 - 0.4)
end

-- ---- The roll -------------------------------------------------------------------------------------
-- The chances of each rarity (out of 100) for this luck, by night or day. Luck multiplies Rare and
-- up (to MAX_LUCK); Junk, Common and Uncommon share what's left in their own proportions.
function Fishing.odds(luck: number, night: boolean): { [string]: number }
	luck = math.clamp(luck, 1, Fishing.MAX_LUCK)
	local out: { [string]: number } = {}
	local lucky, low = 0, 0
	for _, r in Fishing.RARITIES do
		if LUCKY[r.id] then
			local w = if r.id == "mythic" and not night then 0 else r.odds * luck
			out[r.id] = w
			lucky += w
		else
			low += r.odds
		end
	end
	local left = math.max(0, 100 - lucky)
	for _, r in Fishing.RARITIES do
		if not LUCKY[r.id] then
			out[r.id] = r.odds * left / low
		end
	end
	return out
end

-- The luck of a cast: the rod's, a Perfect Cast's and a potion's (its luck, or 1), capped.
function Fishing.luck(rodId: string?, perfect: boolean, potion: number?): number
	local l = Fishing.rod(rodId).luck * (if perfect then Fishing.PERFECT_LUCK else 1) * math.max(1, potion or 1)
	return math.min(l, Fishing.MAX_LUCK)
end

-- A cast's catch from three random numbers in 0..1: { fish = id, rarity, kg }.
function Fishing.roll(spotId: string, luck: number, night: boolean, r1: number, r2: number, r3: number): { fish: string, rarity: string, kg: number }
	local odds = Fishing.odds(luck, night)
	local pick = Fishing.RARITIES[2]
	local acc, at = 0, r1 * 100
	for _, r in Fishing.RARITIES do
		acc += odds[r.id]
		if at < acc and odds[r.id] > 0 then
			pick = r
			break
		end
	end
	local f: Fish?
	if pick.id == "junk" then
		f = Fishing.JUNK[math.clamp(math.floor(r2 * #Fishing.JUNK) + 1, 1, #Fishing.JUNK)]
	else
		f = fishOf(spotId, pick.id) or fishOf(spotId, "common")
	end
	local fish = f :: Fish
	-- Most catches are on the small side; a few are whoppers.
	local kg = fish.kg[1] + (fish.kg[2] - fish.kg[1]) * r3 * r3
	kg = math.floor(kg * 100 + 0.5) / 100
	return { fish = fish.id, rarity = fish.rarity, kg = kg }
end

-- What a catch pays at a spot: { coins, xp, gems }.
function Fishing.pay(fishId: string, spotId: string): { coins: number, xp: number, gems: number }
	local f = fishById[fishId]
	local r = Fishing.rarity(if f then f.rarity else "common")
	local s = spotById[spotId]
	return { coins = math.floor(r.coins * (if s then s.bonus else 1) + 0.5), xp = r.xp, gems = r.gems }
end

-- A weight in words: "0.45 kg", "12.3 kg", "250 kg".
function Fishing.kgText(kg: number): string
	if kg < 10 then
		return string.format("%.2f kg", kg)
	elseif kg < 100 then
		return string.format("%.1f kg", kg)
	end
	return string.format("%d kg", math.floor(kg + 0.5))
end

-- ---- The record ----------------------------------------------------------------------------------
-- Kept per player in the Fishing_v1 DataStore: n = { [fish id] = times caught }, kg = { [fish id] =
-- biggest weight in hundredths }, total = every catch (junk too), junk, rods = { [rod id] = true },
-- rod = the one in hand, ms = { [milestone key] = true }.
export type Record = { v: number, n: { [string]: number }, kg: { [string]: number }, total: number, junk: number, rods: { [string]: boolean }, rod: string, ms: { [string]: boolean } }

function Fishing.clean(raw: any): Record
	local r: any = if type(raw) == "table" then raw else {}
	local out: Record = { v = 1, n = {}, kg = {}, total = 0, junk = 0, rods = {}, rod = "starter", ms = {} }
	if type(r.n) == "table" then
		for id, c in r.n do
			if type(id) == "string" and fishById[id] and type(c) == "number" and c > 0 then
				out.n[id] = math.floor(c)
			end
		end
	end
	if type(r.kg) == "table" then
		for id, c in r.kg do
			if type(id) == "string" and fishById[id] and type(c) == "number" and c > 0 then
				out.kg[id] = math.floor(c)
			end
		end
	end
	out.total = if type(r.total) == "number" then math.max(0, math.floor(r.total)) else 0
	out.junk = if type(r.junk) == "number" then math.max(0, math.floor(r.junk)) else 0
	if type(r.rods) == "table" then
		for id, v in r.rods do
			if type(id) == "string" and rodById[id] and v == true then
				out.rods[id] = true
			end
		end
	end
	out.rod = if type(r.rod) == "string" and out.rods[r.rod] then r.rod else "starter"
	if type(r.ms) == "table" then
		for k, v in r.ms do
			if type(k) == "string" and v == true then
				out.ms[k] = true
			end
		end
	end
	return out
end

-- Adds one catch to a record (in place): returns whether it's the first of that fish and whether
-- it's a new biggest.
function Fishing.add(rec: Record, fishId: string, kg: number): (boolean, boolean)
	rec.total += 1
	local f = fishById[fishId]
	if f and f.rarity == "junk" then
		rec.junk += 1
		return false, false
	end
	local first = (rec.n[fishId] or 0) == 0
	rec.n[fishId] = (rec.n[fishId] or 0) + 1
	local h = math.floor(kg * 100 + 0.5)
	local best = h > (rec.kg[fishId] or 0)
	if best then
		rec.kg[fishId] = h
	end
	return first, best and not first
end

-- Every fish at a spot caught at least once.
function Fishing.spotDone(rec: Record, spotId: string): boolean
	for _, f in Fishing.fishAt(spotId) do
		if (rec.n[f.id] or 0) == 0 then
			return false
		end
	end
	return true
end

-- Kinds of fish caught, out of how many.
function Fishing.caught(rec: Record): (number, number)
	local got = 0
	for _, f in Fishing.FISH do
		if (rec.n[f.id] or 0) > 0 then
			got += 1
		end
	end
	return got, #Fishing.FISH
end

-- Milestones this record has reached and not been given (their indexes in MILESTONES).
function Fishing.due(rec: Record): { number }
	local out = {}
	for i, m in Fishing.MILESTONES do
		if rec.ms[m.key] then
			continue
		end
		local ok = false
		if m.spot then
			ok = Fishing.spotDone(rec, m.spot)
		elseif m.at then
			ok = rec.total >= m.at
		elseif m.all then
			local got, all = Fishing.caught(rec)
			ok = got >= all
		end
		if ok then
			table.insert(out, i)
		end
	end
	return out
end

-- The record as the player's "Fish" attribute (and back).
function Fishing.encode(rec: Record): string
	local parts = { `t{rec.total}`, `j{rec.junk}`, `r{rec.rod}` }
	local ids = {}
	for id in rec.n do
		table.insert(ids, id)
	end
	table.sort(ids)
	for _, id in ids do
		table.insert(parts, `f{id}:{rec.n[id]}:{rec.kg[id] or 0}`)
	end
	local rods = {}
	for id in rec.rods do
		table.insert(rods, id)
	end
	table.sort(rods)
	for _, id in rods do
		table.insert(parts, `o{id}`)
	end
	local ms = {}
	for k in rec.ms do
		table.insert(ms, k)
	end
	table.sort(ms)
	for _, k in ms do
		table.insert(parts, `m{k}`)
	end
	return table.concat(parts, ";")
end

function Fishing.decode(text: any): Record?
	if type(text) ~= "string" then
		return nil
	end
	local raw: any = { n = {}, kg = {}, rods = {}, ms = {} }
	for piece in string.gmatch(text, "[^;]+") do
		local k, v = string.sub(piece, 1, 1), string.sub(piece, 2)
		if k == "t" then
			raw.total = tonumber(v)
		elseif k == "j" then
			raw.junk = tonumber(v)
		elseif k == "r" then
			raw.rod = v
		elseif k == "f" then
			local id, n, kg = string.match(v, "^([^:]+):(%d+):(%d+)$")
			if id then
				raw.n[id] = tonumber(n)
				raw.kg[id] = tonumber(kg)
			end
		elseif k == "o" then
			raw.rods[v] = true
		elseif k == "m" then
			raw.ms[v] = true
		end
	end
	return Fishing.clean(raw)
end

-- The Explorer's Book flag for a fish (server/ExplorerBook.mark): its page is "fish:<id>".
function Fishing.flag(fishId: string): string
	return "fish." .. fishId
end

return Fishing
