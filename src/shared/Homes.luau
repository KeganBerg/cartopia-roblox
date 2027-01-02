--!strict
-- Players' homes in the city (Kegan's pick, 2026-12-14, "Build as shown"): Shop Lofts on the first
-- storeys over the shops, City Apartments over them and the Sky Penthouse on top of each home tower
-- (shared/HomeBand, shared/HomeTowers). Rent one for 7 days or buy it for good, then furnish it.
--
-- Prices, levels and item counts are Kegan's: ask before changing any. Plain arithmetic on a
-- player's home state, so the server (server/Homes) and the tests share the rules.
--
-- A home state (saved with the town's record, server/Homes):
--   tier      the home they live in (a Homes.ORDER id), or nil
--   owned     { [tier] = true }: bought for good
--   rent      { tier, untilT }: rented until os.time() untilT
--   pref      { [tier] = flat id }: the flat they picked (shared/HomeTowers), kept on every server
--             when it's free there
--   items     { [item id] = count }: furniture they own (placed or not)
--   layouts   { [tier] = { { i = item id, x, z, r, c } } }: what stands where in that home's flat
--             (x across, z in from the glass; r quarter turns; c paint number)
--   starter   { [tier] = true }: the free starter set was given for that tier
--   door      "friends" (default), "open" or "locked": who else may come in

local Homes = {}

Homes.RENT_DAYS = 7
Homes.RENT_SECONDS = Homes.RENT_DAYS * 24 * 3600
-- Rent can be paid up to this many weeks ahead.
Homes.RENT_AHEAD = 4
-- Selling furniture gives back this share of its price.
Homes.SELL_BACK = 0.5

export type Tier = {
	id: string,
	name: string,
	rent: number, -- coins for RENT_DAYS
	buy: number, -- coins to own it
	gems: number?, -- or gems to own it
	level: number,
	items: number, -- furniture pieces at most in its flat
	w: number, -- a flat's room across (the penthouse: its whole floor)
	d: number, -- and deep, glass to corridor
	order: number,
	street: boolean?, -- only over shops (shared/HomeStreet), never in a tower
	floors: number?, -- storeys (the ground one furnished, the ones over it built in)
	title: string?, -- the title over the head of anyone who owns one
}

Homes.TIERS = {
	loft = { id = "loft", name = "SHOP LOFT", rent = 2000, buy = 25000, level = 1, items = 40, w = 40, d = 26, order = 1 },
	-- The flats over particular shops (shared/Businesses.flats, shared/HomeStreet; Kegan's 10-home
	-- ladder, 2026-12-15): a cafe's studio, a market's warehouse loft, a neon studio over a diner or
	-- an arcade, a boutique's two-storey duplex and an Old Town shop's three-storey townhouse.
	cafe = { id = "cafe", name = "CAFE STUDIO", rent = 3000, buy = 35000, level = 3, items = 50, w = 40, d = 26, order = 2, street = true },
	market = { id = "market", name = "MARKET WAREHOUSE", rent = 5000, buy = 60000, level = 5, items = 60, w = 44, d = 26, order = 3, street = true },
	neon = { id = "neon", name = "NEON STUDIO", rent = 7500, buy = 90000, level = 8, items = 70, w = 40, d = 26, order = 4, street = true },
	apartment = { id = "apartment", name = "CITY APARTMENT", rent = 10000, buy = 120000, level = 10, items = 90, w = 56, d = 34, order = 5 },
	duplex = { id = "duplex", name = "BOUTIQUE DUPLEX", rent = 18000, buy = 220000, level = 15, items = 110, w = 56, d = 26, order = 6, street = true, floors = 2 },
	townhouse = { id = "townhouse", name = "OLD TOWN TOWNHOUSE", rent = 25000, buy = 320000, level = 20, items = 130, w = 60, d = 26, order = 7, street = true, floors = 3 },
	penthouse = { id = "penthouse", name = "SKY PENTHOUSE", rent = 45000, buy = 600000, gems = 2500, level = 25, items = 160, w = 0, d = 0, order = 8, title = "Penthouse Club" },
	-- The tops of the tallest home towers (shared/HomeBand): a penthouse with an indoor pool, and
	-- one with a car showroom, a car lift and a helipad on its roof.
	villa = { id = "villa", name = "SKY VILLA", rent = 70000, buy = 1000000, gems = 4000, level = 30, items = 200, w = 0, d = 0, order = 9, title = "Penthouse Club" },
	crown = { id = "crown", name = "CROWN SUITE", rent = 120000, buy = 2000000, gems = 8000, level = 40, items = 250, w = 0, d = 0, order = 10, title = "Penthouse Club" },
} :: { [string]: Tier }
Homes.ORDER = { "loft", "cafe", "market", "neon", "apartment", "duplex", "townhouse", "penthouse", "villa", "crown" }
-- The whole-floor homes on top of a home tower (one flat, its own roof terrace).
Homes.TOP = { penthouse = true, villa = true, crown = true } :: { [string]: boolean }
-- The title for owning any home (a penthouse's is better).
Homes.TITLE = "Homeowner"

-- ---- Furniture ----------------------------------------------------------------------------------

export type Item = {
	id: string,
	name: string,
	cat: string,
	coins: number?,
	gems: number?,
	w: number, -- footprint across (r = 0)
	d: number, -- and deep
	rug: boolean?, -- lies flat: other things may stand on it
	tint: boolean?, -- takes a paint colour
	home: string?, -- the cheapest home tier it can go in (nil: every home)
	wall: boolean?, -- hangs on a wall (shared/HomeWalls), over whatever low things stand there
	earn: string?, -- never sold: what earns it (server/Homes.earn gives it)
}

Homes.CATS = {
	{ id = "seats", name = "SEATS", icon = "🛋️" },
	{ id = "beds", name = "BEDS", icon = "🛏️" },
	{ id = "tables", name = "TABLES", icon = "🪑" },
	{ id = "kitchen", name = "KITCHEN", icon = "🍳" },
	{ id = "lights", name = "LIGHTS", icon = "💡" },
	{ id = "decor", name = "DECOR", icon = "🖼️" },
	{ id = "fun", name = "FUN", icon = "🎮" },
}

-- Ids are saved: never rename one. (Their 3D looks: shared/HomeFurniture.)
local ITEMS: { Item } = {
	-- Seats
	{ id = "armchair", name = "Armchair", cat = "seats", coins = 900, w = 4, d = 4, tint = true },
	{ id = "sofa", name = "Sofa", cat = "seats", coins = 1200, w = 9, d = 4, tint = true },
	{ id = "corner-sofa", name = "Corner Sofa", cat = "seats", coins = 3500, w = 10, d = 8, tint = true, home = "apartment" },
	{ id = "beanbag", name = "Bean Bag", cat = "seats", coins = 400, w = 3, d = 3, tint = true },
	{ id = "dining-chair", name = "Dining Chair", cat = "seats", coins = 250, w = 2, d = 2, tint = true },
	{ id = "bar-stool", name = "Bar Stool", cat = "seats", coins = 300, w = 2, d = 2, tint = true },
	{ id = "gaming-chair", name = "Gaming Chair", cat = "seats", coins = 2200, w = 3, d = 3, tint = true },
	{ id = "cinema-seats", name = "Cinema Recliners", cat = "seats", coins = 11000, w = 10, d = 5, tint = true, home = "villa" },
	{ id = "throne", name = "Crown Throne", cat = "seats", coins = 12000, w = 5, d = 4, tint = true, home = "crown" },
	-- Beds
	{ id = "single-bed", name = "Single Bed", cat = "beds", coins = 800, w = 4, d = 8, tint = true },
	{ id = "double-bed", name = "Double Bed", cat = "beds", coins = 2000, w = 7, d = 8, tint = true },
	{ id = "king-bed", name = "King Bed", cat = "beds", coins = 6000, w = 9, d = 9, tint = true, home = "apartment" },
	{ id = "bunk-bed", name = "Bunk Bed", cat = "beds", coins = 2500, w = 4, d = 8, tint = true },
	{ id = "nightstand", name = "Nightstand", cat = "beds", coins = 350, w = 2, d = 2 },
	{ id = "wardrobe", name = "Wardrobe", cat = "beds", coins = 1500, w = 5, d = 2 },
	{ id = "dresser", name = "Dresser", cat = "beds", coins = 1200, w = 5, d = 2 },
	{ id = "vanity", name = "Dressing Table", cat = "beds", coins = 1500, w = 4, d = 2, home = "market" },
	{ id = "canopy-bed", name = "Canopy Bed", cat = "beds", coins = 9000, w = 9, d = 10, tint = true, home = "duplex" },
	-- Tables
	{ id = "coffee-table", name = "Coffee Table", cat = "tables", coins = 500, w = 4, d = 2 },
	{ id = "dining-table", name = "Dining Table", cat = "tables", coins = 1400, w = 7, d = 4 },
	{ id = "desk", name = "Desk", cat = "tables", coins = 1100, w = 5, d = 3 },
	{ id = "side-table", name = "Side Table", cat = "tables", coins = 300, w = 2, d = 2 },
	{ id = "bookcase", name = "Bookcase", cat = "tables", coins = 1300, w = 5, d = 2 },
	{ id = "tv-unit", name = "TV and Stand", cat = "tables", coins = 2400, w = 7, d = 2 },
	{ id = "console-table", name = "Console Table", cat = "tables", coins = 700, w = 5, d = 2 },
	{ id = "round-table", name = "Round Table", cat = "tables", coins = 1600, w = 5, d = 5 },
	{ id = "media-wall", name = "Big TV Wall", cat = "tables", coins = 6000, w = 12, d = 2, home = "apartment" },
	-- Kitchen
	{ id = "counter", name = "Kitchen Counter", cat = "kitchen", coins = 1600, w = 8, d = 3 },
	{ id = "fridge", name = "Fridge", cat = "kitchen", coins = 1800, w = 3, d = 3 },
	{ id = "oven", name = "Oven", cat = "kitchen", coins = 1500, w = 3, d = 3 },
	{ id = "island", name = "Kitchen Island", cat = "kitchen", coins = 2600, w = 7, d = 4, home = "apartment" },
	{ id = "coffee-machine", name = "Coffee Bar", cat = "kitchen", coins = 1200, w = 4, d = 2 },
	{ id = "sink-unit", name = "Sink Unit", cat = "kitchen", coins = 1400, w = 5, d = 3 },
	{ id = "bar-cart", name = "Bar Cart", cat = "kitchen", coins = 900, w = 3, d = 2 },
	{ id = "breakfast-bar", name = "Breakfast Bar", cat = "kitchen", coins = 1800, w = 6, d = 3, home = "cafe" },
	{ id = "wine-fridge", name = "Wine Fridge", cat = "kitchen", coins = 2200, w = 3, d = 3, home = "neon" },
	{ id = "home-bar", name = "Home Bar", cat = "kitchen", coins = 10000, w = 10, d = 4, home = "penthouse" },
	-- Lights
	{ id = "floor-lamp", name = "Floor Lamp", cat = "lights", coins = 400, w = 2, d = 2, tint = true },
	{ id = "arc-lamp", name = "Arc Lamp", cat = "lights", coins = 900, w = 3, d = 4, home = "cafe" },
	{ id = "lava-lamp", name = "Lava Lamp", cat = "lights", coins = 600, w = 1, d = 1, tint = true },
	{ id = "fairy-lights", name = "Fairy Light Tree", cat = "lights", coins = 1000, w = 2, d = 2 },
	{ id = "lamp-table", name = "Lamp Table", cat = "lights", coins = 600, w = 2, d = 2, tint = true },
	{ id = "globe-lamp", name = "Globe Lamp", cat = "lights", coins = 500, w = 2, d = 2 },
	{ id = "paper-lantern", name = "Paper Lantern", cat = "lights", coins = 400, w = 2, d = 2, tint = true, home = "cafe" },
	{ id = "tripod-lamp", name = "Tripod Lamp", cat = "lights", coins = 800, w = 3, d = 3, home = "market" },
	{ id = "bottled-ember", name = "Bottled Ember", cat = "lights", w = 2, d = 2, earn = "Win Gold in the Lava Run" },
	{ id = "fireplace", name = "Fireplace", cat = "lights", coins = 5000, w = 7, d = 2, home = "duplex" },
	-- Decor
	{ id = "rug", name = "Rug", cat = "decor", coins = 350, w = 8, d = 6, rug = true, tint = true },
	{ id = "round-rug", name = "Round Rug", cat = "decor", coins = 450, w = 6, d = 6, rug = true, tint = true },
	{ id = "plant", name = "House Plant", cat = "decor", coins = 300, w = 2, d = 2 },
	{ id = "palm", name = "Palm Tree", cat = "decor", coins = 1200, w = 3, d = 3, home = "cafe" },
	{ id = "painting", name = "Painting Easel", cat = "decor", coins = 800, w = 3, d = 2 },
	{ id = "trophy-case", name = "Trophy Case", cat = "decor", coins = 3000, w = 4, d = 2, home = "market" },
	{ id = "blinds", name = "Blinds", cat = "decor", coins = 500, w = 6, d = 1 },
	{ id = "ride-photo", name = "Ride Photo", cat = "decor", w = 5, d = 1, wall = true, earn = "Ride out of Canary Deep" },
	{ id = "gold-canary", name = "Gold Canary", cat = "decor", w = 4, d = 1, wall = true, earn = "Win Gold in Gem Rush" },
	{ id = "neon-sign", name = "Neon Sign", cat = "decor", gems = 60, w = 5, d = 1, tint = true },
	{ id = "aquarium", name = "Fish Tank", cat = "decor", gems = 120, w = 6, d = 2, home = "apartment" },
	{ id = "statue", name = "Marble Statue", cat = "decor", coins = 6000, w = 3, d = 3, home = "penthouse" },
	{ id = "sculpture", name = "Gold Sculpture", cat = "decor", coins = 8000, w = 3, d = 3, home = "villa" },
	{ id = "koi-pond", name = "Koi Pond", cat = "decor", coins = 9000, w = 9, d = 7, home = "villa" },
	{ id = "trophy-wall", name = "Champion Trophy Wall", cat = "decor", coins = 12000, w = 12, d = 2, home = "crown" },
	{ id = "fountain", name = "Marble Fountain", cat = "decor", coins = 12000, w = 8, d = 8, home = "crown" },
	-- Fun
	{ id = "game-console", name = "Gaming Setup", cat = "fun", coins = 6000, w = 6, d = 3 },
	{ id = "pool-table", name = "Pool Table", cat = "fun", coins = 9000, w = 8, d = 5, home = "duplex" },
	{ id = "piano", name = "Grand Piano", cat = "fun", coins = 12000, w = 6, d = 8, home = "penthouse" },
	{ id = "treadmill", name = "Treadmill", cat = "fun", coins = 2800, w = 3, d = 7, home = "apartment" },
	{ id = "arcade-machine", name = "Arcade Machine", cat = "fun", gems = 80, w = 3, d = 3, home = "neon" },
	{ id = "dj-booth", name = "DJ Booth", cat = "fun", gems = 150, w = 7, d = 3, home = "duplex" },
	{ id = "hot-tub", name = "Hot Tub", cat = "fun", gems = 250, w = 9, d = 9, home = "penthouse" },
	{ id = "car-stand", name = "Car Display Stand", cat = "fun", gems = 300, w = 12, d = 18, home = "penthouse" },
}
Homes.ITEMS = ITEMS
local BY_ID: { [string]: Item } = {}
for _, it in ITEMS do
	BY_ID[it.id] = it
end

function Homes.item(id: any): Item?
	return if type(id) == "string" then BY_ID[id] else nil
end

-- Dearer homes take more kinds of furniture: whether an item can go in a tier's home.
function Homes.itemOpen(id: string, tier: string?): boolean
	local it = BY_ID[id]
	if not it then
		return false
	end
	if not it.home then
		return true
	end
	local need, have = Homes.TIERS[it.home], tier and Homes.TIERS[tier]
	return need ~= nil and have ~= nil and have.order >= need.order
end

-- "Needs a CITY APARTMENT" for an item a tier's home can't take, else nil.
function Homes.itemNeeds(id: string, tier: string?): string?
	if Homes.itemOpen(id, tier) then
		return nil
	end
	local it = BY_ID[id]
	local need = it and it.home and Homes.TIERS[it.home]
	return if need then `Needs a {need.name}` else "unknown"
end

function Homes.tier(id: any): Tier?
	return if type(id) == "string" then Homes.TIERS[id] else nil
end

-- Paint colours (an item's c: 1..#PAINT).
Homes.PAINT = {
	"#eceff1", "#455a64", "#212121", "#8d6e63", "#5d4037", "#c62828", "#ef6c00",
	"#fdd835", "#43a047", "#00897b", "#1e88e5", "#3949ab", "#8e24aa", "#ec407a",
}

-- Room looks (FURNISH > ROOM): the wall paint and the floor of each home, free to change. Entry 1
-- is the home as built; finer ones open with dearer homes (.home, as items). Saved per home as
-- looks[tier] = { w = wall, f = floor } (indexes: never reorder, only add at the end).
export type Look = { name: string, hex: string?, m: string?, home: string? }
Homes.WALLS = {
	{ name = "As Built" },
	{ name = "Chalk", hex = "#f4f1ea" },
	{ name = "Sand", hex = "#e8dcc4" },
	{ name = "Sage", hex = "#b8c4a8" },
	{ name = "Sky", hex = "#bcd4e6" },
	{ name = "Blush", hex = "#ecc9c4" },
	{ name = "Butter", hex = "#f3e3a6", home = "cafe" },
	{ name = "Terracotta", hex = "#c9805f", home = "market" },
	{ name = "Midnight", hex = "#2b2d42", home = "neon" },
	{ name = "Forest", hex = "#3f5a45", home = "apartment" },
	{ name = "Navy", hex = "#24364f", home = "duplex" },
	{ name = "Oxblood", hex = "#6b2c2c", home = "townhouse" },
	{ name = "Charcoal", hex = "#3a3d42", home = "penthouse" },
	{ name = "Gold Leaf", hex = "#c9a227", m = "Foil", home = "villa" },
	{ name = "Onyx", hex = "#1f1f24", m = "Marble", home = "crown" },
} :: { Look }
Homes.FLOORS = {
	{ name = "As Built" },
	{ name = "Oak", hex = "#b07d4f", m = "WoodPlanks" },
	{ name = "Pale Ash", hex = "#d9c3a0", m = "WoodPlanks" },
	{ name = "Cream Carpet", hex = "#e6dccb", m = "SmoothPlastic" },
	{ name = "Grey Carpet", hex = "#9ea3a8", m = "SmoothPlastic" },
	{ name = "Walnut", hex = "#6b4529", m = "WoodPlanks", home = "cafe" },
	{ name = "Concrete", hex = "#9a9b9c", m = "Concrete", home = "market" },
	{ name = "Slate", hex = "#4b5258", m = "Slate", home = "neon" },
	{ name = "White Marble", hex = "#ece9e4", m = "Marble", home = "apartment" },
	{ name = "Red Oak", hex = "#8a4b32", m = "WoodPlanks", home = "duplex" },
	{ name = "Stone Tile", hex = "#c8bfae", m = "Slate", home = "townhouse" },
	{ name = "Black Marble", hex = "#2a2a2e", m = "Marble", home = "penthouse" },
	{ name = "Green Marble", hex = "#3d5c4e", m = "Marble", home = "villa" },
	{ name = "Gold Marble", hex = "#e8d9b0", m = "Marble", home = "crown" },
} :: { Look }

-- Whether a home of this tier may use a wall/floor look ("Needs a ..." if not, else nil).
function Homes.lookNeeds(look: Look?, tier: string?): string?
	if not look then
		return "unknown"
	end
	if not look.home then
		return nil
	end
	local need, have = Homes.TIERS[look.home], tier and Homes.TIERS[tier]
	if need and have and have.order >= need.order then
		return nil
	end
	return if need then `Needs a {need.name}` else "unknown"
end

-- Pieces a room look repaints (shared/HomeRooms names): walls, and floors.
local WALL_PIECES = { WallPaint = true, BedroomWall = true, KitchenWall = true }
local FLOOR_PIECES = { FlatFloor = true, FloorFinish = true }
-- Repaints list[from..] (one home's pieces) with a look { w, f } (nil / 1: as built).
function Homes.restyle(list: { any }, look: any, from: number?)
	if type(look) ~= "table" then
		return
	end
	local wall = Homes.WALLS[look.w or 1]
	local floor = Homes.FLOORS[look.f or 1]
	wall = if wall and wall.hex then wall else nil
	floor = if floor and floor.hex then floor else nil
	if not wall and not floor then
		return
	end
	for i = from or 1, #list do
		local p = list[i]
		if wall and WALL_PIECES[p.n] then
			p.c = wall.hex
			if wall.m then
				p.m = wall.m
			end
		elseif floor and FLOOR_PIECES[p.n] then
			p.c = floor.hex
			p.m = floor.m
		end
	end
end

-- Every new home's free starter set, where it stands in the flat (x across, z in from the glass).
Homes.STARTER = {
	-- (The sofa faces the left wall, about 8 studs off it: room for a TV there at a real
	-- viewing distance, as Kegan asked; the rug between them.)
	{ i = "double-bed", x = 9, z = 12, r = 0, c = 11 },
	{ i = "sofa", x = -2, z = 7, r = 1, c = 2 },
	{ i = "floor-lamp", x = 1.5, z = 11, r = 0, c = 1 },
	{ i = "rug", x = -7, z = 7, r = 1, c = 10 },
}

-- (Every set has a TV on the wall the sofa faces, the rug between them; dearer homes start
-- fuller: a table by the window, a plant, a coffee table, and on the top floors a dining set and
-- an armchair.)
local function with(base: { Placed }, more: { Placed }): { Placed }
	local out = table.clone(base)
	for _, p in more do
		table.insert(out, p)
	end
	return out
end
-- (Shop Lofts and City Apartments, twice their old size since 2026-12-21: the bed in the bedroom
-- past the inner wall, the sofa facing the TV across the living room.)
local LOFT = {
	{ i = "double-bed", x = 15, z = 11, r = 0, c = 11 },
	{ i = "sofa", x = -4, z = 8, r = 1, c = 2 },
	{ i = "floor-lamp", x = -0.5, z = 12, r = 0, c = 1 },
	{ i = "rug", x = -9, z = 8, r = 1, c = 10 },
	{ i = "tv-unit", x = -15.5, z = 8, r = 3, c = 1 },
	{ i = "plant", x = 7, z = 3, r = 0, c = 1 },
}
local APARTMENT = {
	{ i = "double-bed", x = 18.5, z = 14, r = 0, c = 11 },
	{ i = "sofa", x = -8, z = 10, r = 1, c = 2 },
	{ i = "floor-lamp", x = -4.5, z = 14, r = 0, c = 1 },
	{ i = "rug", x = -13, z = 10, r = 1, c = 10 },
	{ i = "tv-unit", x = -20.5, z = 10, r = 3, c = 1 },
	{ i = "coffee-table", x = -12.5, z = 10, r = 1, c = 1 },
	{ i = "desk", x = 20, z = 2.5, r = 2, c = 1 },
	{ i = "plant", x = 26, z = 3, r = 0, c = 1 },
}
-- (The top floors keep the set they had, laid out for their own plan.)
local TOP = with(with(Homes.STARTER, {
	{ i = "tv-unit", x = -12.5, z = 7, r = 3, c = 1 },
	{ i = "coffee-table", x = -6.5, z = 7, r = 1, c = 1 },
	{ i = "desk", x = 13, z = 2.5, r = 2, c = 1 },
	{ i = "plant", x = 18.5, z = 3, r = 0, c = 1 },
}), {
	{ i = "side-table", x = 2, z = 4, r = 0, c = 1 },
	{ i = "dining-table", x = -14, z = 14, r = 0, c = 1 },
	{ i = "dining-chair", x = -19, z = 14, r = 1, c = 4 },
	{ i = "dining-chair", x = -9, z = 14, r = 3, c = 4 },
})
-- (The flats over shops, about twice their old sizes since 2026-12-21: a bed in each one's
-- bedroom, the sofa facing the TV across the living room; the townhouse a dining table too.)
local CAFE = {
	{ i = "double-bed", x = -14.5, z = 9, r = 0, c = 11 },
	{ i = "sofa", x = 6.5, z = 8, r = 3, c = 2 },
	{ i = "floor-lamp", x = 3, z = 12, r = 0, c = 1 },
	{ i = "rug", x = 12, z = 8, r = 1, c = 10 },
	{ i = "tv-unit", x = 18, z = 8, r = 1, c = 1 },
	{ i = "coffee-table", x = 12, z = 8, r = 1, c = 1 },
	{ i = "plant", x = -6, z = 3, r = 0, c = 1 },
}
local NEON = {
	{ i = "double-bed", x = 15.5, z = 10, r = 0, c = 11 },
	{ i = "sofa", x = -6.5, z = 9, r = 1, c = 2 },
	{ i = "floor-lamp", x = -3, z = 13, r = 0, c = 1 },
	{ i = "rug", x = -12, z = 9, r = 1, c = 10 },
	{ i = "tv-unit", x = -18, z = 9, r = 3, c = 1 },
	{ i = "coffee-table", x = -12, z = 9, r = 1, c = 1 },
	{ i = "plant", x = 7, z = 3, r = 0, c = 1 },
}
local MARKET = {
	{ i = "double-bed", x = 17.5, z = 10, r = 0, c = 11 },
	{ i = "sofa", x = -8.5, z = 9, r = 1, c = 2 },
	{ i = "floor-lamp", x = -5, z = 13, r = 0, c = 1 },
	{ i = "rug", x = -14, z = 9, r = 1, c = 10 },
	{ i = "tv-unit", x = -20, z = 9, r = 3, c = 1 },
	{ i = "coffee-table", x = -14, z = 9, r = 1, c = 1 },
	{ i = "plant", x = 10, z = 3, r = 0, c = 1 },
}
local DUPLEX = {
	{ i = "double-bed", x = -20, z = 9, r = 0, c = 11 },
	{ i = "sofa", x = 9, z = 9, r = 3, c = 2 },
	{ i = "floor-lamp", x = 5.5, z = 13, r = 0, c = 1 },
	{ i = "rug", x = 15, z = 9, r = 1, c = 10 },
	{ i = "tv-unit", x = 20.5, z = 9, r = 1, c = 1 },
	{ i = "coffee-table", x = 15, z = 9, r = 1, c = 1 },
	{ i = "plant", x = -10, z = 3, r = 0, c = 1 },
}
local TOWNHOUSE = {
	{ i = "double-bed", x = -22, z = 9, r = 0, c = 11 },
	{ i = "sofa", x = 11, z = 9, r = 3, c = 2 },
	{ i = "floor-lamp", x = 7.5, z = 13, r = 0, c = 1 },
	{ i = "rug", x = 17, z = 9, r = 1, c = 10 },
	{ i = "tv-unit", x = 22.5, z = 9, r = 1, c = 1 },
	{ i = "coffee-table", x = 17, z = 9, r = 1, c = 1 },
	{ i = "plant", x = -12, z = 3, r = 0, c = 1 },
	{ i = "dining-table", x = -2, z = 15, r = 0, c = 1 },
	{ i = "dining-chair", x = -7, z = 15, r = 1, c = 4 },
	{ i = "dining-chair", x = 3, z = 15, r = 3, c = 4 },
}
Homes.STARTERS = {
	loft = LOFT,
	cafe = CAFE,
	market = MARKET,
	neon = NEON,
	apartment = APARTMENT,
	duplex = DUPLEX,
	townhouse = TOWNHOUSE,
	penthouse = TOP,
	villa = TOP,
	crown = TOP,
} :: { [string]: { Placed } }

-- A tier's starter set and where it stands.
function Homes.starterFor(tier: string): { Placed }
	return Homes.STARTERS[tier] or Homes.STARTER
end

-- ---- The home state -----------------------------------------------------------------------------

export type Placed = { i: string, x: number, z: number, r: number, c: number }

-- Tiers whose flat was made bigger, and the size their saved layouts were laid out for: a save
-- without .sized[tier] (or with an older width) has its pieces stretched to the new room so they
-- keep their places relative to its walls. (Twice the size, Kegan's pick, 2026-12-21.)
-- How long after knocking from the HOMES menu's VISIT tab being let in still takes you there
-- (client/HomeFurnish.visit; server/Homes.KNOCK_OPEN is how long a knock can be answered).
Homes.KNOCK_WAIT = 120
Homes.OLD_SIZES = {
	loft = { 28, 18 },
	apartment = { 40, 22 },
	cafe = { 24, 22 },
	market = { 24, 24 },
	neon = { 24, 22 },
	duplex = { 30, 24 },
	townhouse = { 32, 24 },
} :: { [string]: { number } }
export type State = {
	tier: string?,
	owned: { [string]: boolean },
	rent: { tier: string, untilT: number }?,
	pref: { [string]: string },
	items: { [string]: number },
	layouts: { [string]: { Placed } },
	stretched: { [string]: boolean }?, -- (layouts just stretched to a bigger room; never saved)
	starter: { [string]: boolean },
	door: string,
	looks: { [string]: { w: number, f: number } },
}

function Homes.new(): State
	return { tier = nil, owned = {}, rent = nil, pref = {}, items = {}, layouts = {}, starter = {}, door = "friends", looks = {} }
end

local function num(v: any): number?
	return if type(v) == "number" and v == v and math.abs(v) < 1e12 then v else nil
end

-- A saved state, checked: anything malformed is dropped (never errors).
function Homes.load(saved: any): State
	local s = Homes.new()
	if type(saved) ~= "table" then
		return s
	end
	if type(saved.owned) == "table" then
		for id, on in saved.owned do
			if Homes.TIERS[id] and on == true then
				s.owned[id] = true
			end
		end
	end
	if type(saved.rent) == "table" and Homes.TIERS[saved.rent.tier] and num(saved.rent.untilT) then
		s.rent = { tier = saved.rent.tier, untilT = saved.rent.untilT }
	end
	if type(saved.pref) == "table" then
		for id, flat in saved.pref do
			if Homes.TIERS[id] and type(flat) == "string" and #flat < 64 then
				s.pref[id] = flat
			end
		end
	end
	if type(saved.items) == "table" then
		for id, n in saved.items do
			local c = num(n)
			if BY_ID[id] and c and c >= 1 then
				s.items[id] = math.min(math.floor(c), 999)
			end
		end
	end
	if type(saved.layouts) == "table" then
		for tid, list in saved.layouts do
			local t = Homes.TIERS[tid]
			if t and type(list) == "table" then
				local out = {}
				for _, p in list do
					if type(p) == "table" and BY_ID[p.i] and num(p.x) and num(p.z) and #out < t.items then
						table.insert(out, { i = p.i, x = p.x, z = p.z, r = math.floor(num(p.r) or 0) % 4, c = math.clamp(math.floor(num(p.c) or 1), 1, #Homes.PAINT) })
					end
				end
				-- (Laid out for an older, smaller room: stretched to this one.)
				local was = Homes.OLD_SIZES[tid]
				local sized = type(saved.sized) == "table" and num(saved.sized[tid]) or nil
				-- (Unless something already stands past the old room's walls: then it was laid out in
				-- the new room by a server that didn't write .sized.)
				local inOld = was ~= nil
				if was then
					for _, p in out do
						if math.abs(p.x) > was[1] / 2 + 0.5 or p.z > was[2] + 0.5 then
							inOld = false
						end
					end
				end
				if was and inOld and sized ~= t.w and (sized == nil or sized == was[1]) then
					local sx, sz = t.w / was[1], t.d / was[2]
					for _, p in out do
						p.x = math.floor(p.x * sx * 2 + 0.5) / 2
						p.z = math.floor(p.z * sz * 2 + 0.5) / 2
					end
					-- (The new room has walls the old one hadn't: server/Homes.load settles them.)
					s.stretched = s.stretched or {}
					;(s.stretched :: any)[tid] = true
				end
				s.layouts[tid] = out
			end
		end
	end
	if type(saved.starter) == "table" then
		for id, on in saved.starter do
			if Homes.TIERS[id] and on == true then
				s.starter[id] = true
			end
		end
	end
	if saved.door == "open" or saved.door == "locked" or saved.door == "friends" then
		s.door = saved.door
	end
	if type(saved.looks) == "table" then
		for tid, l in saved.looks do
			if Homes.TIERS[tid] and type(l) == "table" then
				local w, f = math.floor(num(l.w) or 1), math.floor(num(l.f) or 1)
				s.looks[tid] = { w = if Homes.WALLS[w] then w else 1, f = if Homes.FLOORS[f] then f else 1 }
			end
		end
	end
	if Homes.TIERS[saved.tier] then
		s.tier = saved.tier
	end
	-- Never more placed than owned.
	Homes.trim(s)
	return s
end

-- Whether they may live in a tier's home now (bought, or rent paid till after now).
function Homes.has(s: State, tier: string, now: number): boolean
	if s.owned[tier] then
		return true
	end
	local r = s.rent
	return r ~= nil and r.tier == tier and r.untilT > now
end

-- The home they live in now, or nil (none, or the rent ran out).
function Homes.live(s: State, now: number): string?
	if s.tier and Homes.has(s, s.tier, now) then
		return s.tier
	end
	-- (Their pick ran out, but they still have another: that one.)
	for i = #Homes.ORDER, 1, -1 do
		local id = Homes.ORDER[i]
		if Homes.has(s, id, now) then
			return id
		end
	end
	return nil
end

-- The title over their head: a penthouse owner's, or any owner's.
function Homes.title(s: State): string?
	for _, id in { "crown", "villa", "penthouse" } do
		if s.owned[id] then
			return Homes.TIERS[id].title
		end
	end
	for _ in s.owned do
		return Homes.TITLE
	end
	return nil
end

-- ---- Where it is --------------------------------------------------------------------------------

-- A home's price goes by where it is (Kegan 2026-12-15: starter areas cheaper, late-game areas
-- dearer). Highvale is the city by the towns, the first one players reach; Velora is the late
-- game, and its districts climb from Old Town to the Financial District. A tier's TIERS prices are
-- the 1.0 (Market) price. Gem prices don't change with the area.
Homes.AREAS = {
	highvale = 0.75,
	old = 0.9,
	chinatown = 1.0,
	market = 1.0,
	mixed = 1.1,
	seaport = 1.15,
	downtown = 1.35,
	financial = 1.5,
} :: { [string]: number }
Homes.AREA_NAMES = {
	highvale = "HIGHVALE",
	old = "OLD TOWN",
	chinatown = "CHINATOWN",
	market = "MARKET",
	mixed = "MIDTOWN",
	seaport = "SEAPORT",
	downtown = "DOWNTOWN",
	financial = "FINANCIAL",
} :: { [string]: string }

local function round(n: number, step: number): number
	return math.floor(n / step + 0.5) * step
end

-- A tier's coin prices in an area: rent (a week, to the 100) and buy (to the 1,000).
function Homes.priceOf(tier: string, area: string?): (number, number)
	local t = Homes.TIERS[tier]
	local f = Homes.AREAS[area or "market"] or 1
	return round(t.rent * f, 100), round(t.buy * f, 1000)
end

-- ---- Paying ------------------------------------------------------------------------------------

export type Purse = { coins: number, gems: number, level: number }
export type Paid = { coins: number, gems: number }

-- What renting a tier for RENT_DAYS more costs now, or nil and why not.
-- (area: where the flat is, shared/HomeTowers' tower.area.)
function Homes.rentCost(s: State, tier: string, purse: Purse, now: number, area: string?): (Paid?, string?)
	local t = Homes.TIERS[tier]
	if not t then
		return nil, "unknown"
	end
	if purse.level < t.level then
		return nil, `Reach level {t.level} first`
	end
	if s.owned[tier] then
		return nil, "You own this home"
	end
	local r = s.rent
	if r and r.tier ~= tier and r.untilT > now then
		return nil, "You're renting another home"
	end
	local from = if r and r.tier == tier and r.untilT > now then r.untilT else now
	if from + Homes.RENT_SECONDS > now + Homes.RENT_AHEAD * Homes.RENT_SECONDS then
		return nil, `Paid up {Homes.RENT_AHEAD} weeks ahead`
	end
	local rent = Homes.priceOf(tier, area)
	if purse.coins < rent then
		return nil, "Not enough coins"
	end
	return { coins = rent, gems = 0 }, nil
end

-- Pays a week's rent (after rentCost said yes): the rent runs 7 more days, they live there.
function Homes.rent(s: State, tier: string, now: number)
	local r = s.rent
	local from = if r and r.tier == tier and r.untilT > now then r.untilT else now
	s.rent = { tier = tier, untilT = from + Homes.RENT_SECONDS }
	s.tier = tier
	Homes.giveStarter(s, tier)
end

-- What buying a tier costs ("coins" or "gems"), or nil and why not.
function Homes.buyCost(s: State, tier: string, with: string, purse: Purse, area: string?): (Paid?, string?)
	local t = Homes.TIERS[tier]
	if not t then
		return nil, "unknown"
	end
	if purse.level < t.level then
		return nil, `Reach level {t.level} first`
	end
	if s.owned[tier] then
		return nil, "You own this home"
	end
	if with == "gems" then
		if not t.gems then
			return nil, "unknown"
		end
		if purse.gems < t.gems then
			return nil, "Not enough gems"
		end
		return { coins = 0, gems = t.gems }, nil
	end
	local _, buy = Homes.priceOf(tier, area)
	if purse.coins < buy then
		return nil, "Not enough coins"
	end
	return { coins = buy, gems = 0 }, nil
end

-- Owns it for good (after buyCost said yes). Rent already paid on it just ends.
function Homes.buy(s: State, tier: string)
	s.owned[tier] = true
	if s.rent and s.rent.tier == tier then
		s.rent = nil
	end
	s.tier = tier
	Homes.giveStarter(s, tier)
end

-- Moves into another of their homes.
function Homes.moveTo(s: State, tier: string, now: number): (boolean, string?)
	if not Homes.has(s, tier, now) then
		return false, "Not your home"
	end
	s.tier = tier
	return true, nil
end

-- The free starter set, the first time they get a tier's home.
function Homes.giveStarter(s: State, tier: string)
	if s.starter[tier] then
		return
	end
	s.starter[tier] = true
	local list = s.layouts[tier] or {}
	s.layouts[tier] = list
	for _, p in Homes.starterFor(tier) do
		s.items[p.i] = (s.items[p.i] or 0) + 1
		table.insert(list, { i = p.i, x = p.x, z = p.z, r = p.r, c = p.c })
	end
end

-- ---- Furniture ---------------------------------------------------------------------------------

-- How many of an item stand in a home (tier; their current home when nil). What they own can stand
-- in each of their homes: they only live in one at a time, and their things go with them.
function Homes.placed(s: State, id: string, tier: string?): number
	local n = 0
	local list = s.layouts[tier or s.tier or ""]
	if list then
		for _, p in list do
			if p.i == id then
				n += 1
			end
		end
	end
	return n
end

-- Copies of an item they own that aren't standing in their current home (tier).
function Homes.spare(s: State, id: string, tier: string?): number
	return (s.items[id] or 0) - Homes.placed(s, id, tier)
end

-- Never more of an item placed in a home than they own (drops the extra, last placed first).
function Homes.trim(s: State)
	for _, tid in Homes.ORDER do
		local list = s.layouts[tid]
		if list then
			for k = #list, 1, -1 do
				if Homes.spare(s, list[k].i, tid) < 0 then
					table.remove(list, k)
				end
			end
		end
	end
end

function Homes.buyItemCost(id: string, purse: Purse): (Paid?, string?)
	local it = BY_ID[id]
	if not it then
		return nil, "unknown"
	end
	if it.earn then
		return nil, it.earn
	end
	if it.gems then
		if purse.gems < it.gems then
			return nil, "Not enough gems"
		end
		return { coins = 0, gems = it.gems }, nil
	end
	local c = it.coins or 0
	if purse.coins < c then
		return nil, "Not enough coins"
	end
	return { coins = c, gems = 0 }, nil
end

-- What selling one spare copy gives back.
function Homes.sellValue(id: string): Paid
	local it = BY_ID[id]
	if not it then
		return { coins = 0, gems = 0 }
	end
	return { coins = math.floor((it.coins or 0) * Homes.SELL_BACK), gems = math.floor((it.gems or 0) * Homes.SELL_BACK) }
end

-- An item's footprint turned r quarter turns: (across, deep).
function Homes.size(it: Item, r: number): (number, number)
	if r % 2 == 1 then
		return it.d, it.w
	end
	return it.w, it.d
end

export type Rect = { x0: number, x1: number, z0: number, z1: number }
-- A flat's plan for placing furniture: its room (x across -w/2..w/2, z in from the glass 0..d)
-- and the rectangles nothing may stand on (inner walls, the bathroom, door ways, the lift core).
-- items: the pieces there are, by id (nil: these).
-- hang: whether a wall item lies flat on a wall there (shared/HomeWalls.on; nil: not asked).
export type Plan = { w: number, d: number, blocked: { Rect }, hang: ((list: { any }, it: any, x: number, z: number, r: number) -> number?)?, items: { [string]: Item }? }

local function overlap(a: Rect, b: Rect): boolean
	return a.x0 < b.x1 - 1e-6 and b.x0 < a.x1 - 1e-6 and a.z0 < b.z1 - 1e-6 and b.z0 < a.z1 - 1e-6
end

function Homes.rect(it: Item, x: number, z: number, r: number): Rect
	local w, d = Homes.size(it, r)
	return { x0 = x - w / 2, x1 = x + w / 2, z0 = z - d / 2, z1 = z + d / 2 }
end

-- Whether an item fits at (x, z) turned r in a plan beside the others already there (skip: the
-- index in list of the one being moved). Positions snap to half studs.
function Homes.fits(plan: Plan, list: { Placed }, it: Item, x: number, z: number, r: number, skip: number?, rough: boolean?): (boolean, string?)
	if x * 2 ~= math.floor(x * 2) or z * 2 ~= math.floor(z * 2) then
		return false, "off grid"
	end
	local known = plan.items or BY_ID -- (a crew's headquarters has its own pieces too, shared/CrewDecor)
	local box = Homes.rect(it, x, z, r)
	if it.wall then
		-- (On the wall: the walls, doors and furniture say where, shared/HomeWalls; rough leaves
		-- that to the asker. Only other hung things are in its way here.)
		if math.abs(x) > plan.w / 2 + 2 or z < -2 or z > plan.d + 2 then
			return false, "Doesn't fit here"
		end
		for k, p in list do
			local other = known[p.i]
			if k ~= skip and other and other.wall then
				local b = Homes.rect(other, p.x, p.z, p.r)
				-- (Two on one wall slide flat onto it from up to HomeWalls.REACH off, so one half a step
				-- further out than the other is still in its place.)
				if p.r == r then
					if r % 2 == 1 then
						b.x0, b.x1 = b.x0 - 2, b.x1 + 2
					else
						b.z0, b.z1 = b.z0 - 2, b.z1 + 2
					end
				end
				if overlap(box, b) then
					return false, "Something's there"
				end
			end
		end
		if not rough and plan.hang and not plan.hang(list, it, x, z, r) then
			return false, "Hang it on a bare wall"
		end
		return true, nil
	end
	if box.x0 < -plan.w / 2 + 0.5 or box.x1 > plan.w / 2 - 0.5 or box.z0 < 0.5 or box.z1 > plan.d - 0.5 then
		return false, "Doesn't fit here"
	end
	for _, b in plan.blocked do
		if overlap(box, b) then
			return false, "In the way"
		end
	end
	if it.rug then
		return true, nil
	end
	for k, p in list do
		local other = known[p.i]
		if k ~= skip and other and not other.rug and not other.wall and overlap(box, Homes.rect(other, p.x, p.z, p.r)) then
			return false, "Something's there"
		end
	end
	return true, nil
end

-- A layout stretched to a bigger room (Homes.OLD_SIZES) settled into its plan: a piece that
-- landed in a new wall, a doorway or another piece moves to the nearest free spot within 8 studs;
-- one with none is put away (back to spare). Returns the new list and how many were put away.
local NEAR: { { number } } = {} -- (half-stud steps within 8 studs, nearest first)
for dx = -16, 16 do
	for dz = -16, 16 do
		if dx * dx + dz * dz <= 256 then
			table.insert(NEAR, { dx / 2, dz / 2, dx * dx + dz * dz })
		end
	end
end
table.sort(NEAR, function(a, b)
	return a[3] < b[3]
end)
function Homes.settle(plan: Plan, list: { Placed }): ({ Placed }, number)
	local kept: { Placed } = {}
	local away = 0
	for _, p in list do
		local it = BY_ID[p.i]
		if not it then
			continue
		end
		local bx, bz = nil, nil
		if Homes.fits(plan, kept, it, p.x, p.z, p.r) then
			bx, bz = p.x, p.z
		else
			for _, o in NEAR do
				if Homes.fits(plan, kept, it, p.x + o[1], p.z + o[2], p.r) then
					bx, bz = p.x + o[1], p.z + o[2]
					break
				end
			end
		end
		if bx then
			table.insert(kept, { i = p.i, x = bx, z = bz :: number, r = p.r, c = p.c })
		else
			away += 1
		end
	end
	return kept, away
end

-- Their layout for a tier's flat with whatever no longer fits (another flat's plan) put away.
-- Returns the kept list (a new table) and how many were put away.
function Homes.fitAll(plan: Plan, list: { Placed }): ({ Placed }, number)
	local kept: { Placed } = {}
	local away = 0
	for _, p in list do
		local it = BY_ID[p.i]
		if it and Homes.fits(plan, kept, it, p.x, p.z, p.r) then
			table.insert(kept, p)
		else
			away += 1
		end
	end
	return kept, away
end

return Homes
