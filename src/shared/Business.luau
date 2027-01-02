--!strict
-- Run your own business (Roblox only; Kegan approved the plan, prices, pay and prizes on
-- 2026-12-25: "Build it as planned"). Six businesses on a ladder, each unlocked by level: buy one,
-- name it, open a shift and serve the customers who queue up, tap by tap. Each order pays coins and
-- XP, more for a fast and right one (the tip); good service earns stars, and stars bring more
-- customers. Upgrades make orders quicker (KITCHEN), dearer (MENU) and the place busier (DECOR);
-- a manager keeps the till ticking over while you're away.
--
-- Plain arithmetic, so the tests, the server and the client share it: server/Business runs every
-- shift (the queue, each order, the pay, the save); client/Business draws the FOR LEASE hoops, the
-- carts, the queue and the shift bar; client/Panels/Business the BUSINESSES menu; shared/BizSpots
-- where each business stands.
--
-- Businesses ship in parts (the plan's build order): 1 the Hot Dog Cart and the Corner Cafe; 2 the
-- Car Wash and the Diner (with stock and supply runs, friends on shift, visitor treats); 3 the
-- Tuning Garage, the Dealership and the milestones. A kind with `open = false` isn't sold yet.
--
-- Every number here was shown to Kegan first: ask him before changing any.

local env = (getfenv(1) :: any)
local function shared(name: string): any
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end
local ShopSigns = shared("ShopSigns")

local Business = {}

Business.STORE = "Business_v1"

-- ---- The ladder (Kegan's table, 2026-12-25; the last four's pay raised 2026-12-28) --------------------------------------------------------
-- level: the player level it unlocks at. price: coins (gems: the other way to pay, the Dealership).
-- pay / xp: per order, before upgrades and the tip. hourly: coins an hour at a steady pace with no
-- upgrades (customers come one every 3600 * pay / hourly seconds). stock: orders a full load makes
-- (part 2). items: the order tiles, as { id, emoji, name }.
export type Item = { id: string, icon: string, name: string, grill: boolean?, bolt: boolean?, art: string?, tint: string?, mod: string?, car: string?, paint: string?, price: number?, clues: { string }? }
-- grill: cooked on the grill first (the diner's patty). bolt: bolted on with timed taps first (the
-- tuning garage's parts). art: a drawn icon (client/GarageKit) for its tile instead of the emoji.
-- mod: the car mod it fits (shared/Game/data's mods), shown on the customer's car once it's done.
-- car, paint, clues: a dealership's showroom car (its game car id, its paint, and what a buyer who
-- wants it asks for).
export type Kind = {
	id: string,
	name: string,
	short: string,
	level: number,
	price: number,
	gems: number?,
	pay: number,
	xp: number,
	hourly: number,
	stock: number,
	open: boolean,
	place: string, -- "pitch" (a park), "shop" (a city shop), "row" (Auto Row)
	shops: { string }?, -- the shop kinds it can take (shared/Interiors)
	items: { Item },
	most: number, -- the most items in one order
	least: number?, -- its own shortest honest order (seconds), for a mini-game
	slack: number?, -- seconds more of the whole tip than the usual
	icon: string,
	color: string,
	dark: string,
}

Business.KINDS = {
	{
		id = "cart",
		name = "Hot Dog Cart",
		short = "CART",
		level = 1,
		price = 10000,
		pay = 60,
		xp = 8,
		hourly = 8000,
		stock = 30,
		open = true,
		place = "pitch",
		items = {
			{ id = "hotdog", icon = "🌭", name = "Hot Dog" },
			{ id = "pretzel", icon = "🥨", name = "Pretzel" },
			{ id = "soda", icon = "🥤", name = "Soda" },
			{ id = "fries", icon = "🍟", name = "Fries" },
		},
		most = 2,
		icon = "🌭",
		color = "#ff7043",
		dark = "#c63f17",
	},
	{
		id = "cafe",
		name = "Corner Cafe",
		short = "CAFE",
		level = 5,
		price = 60000,
		pay = 100,
		xp = 12,
		hourly = 12000,
		stock = 40,
		open = true,
		place = "shop",
		shops = { "bagels", "juice", "tea" },
		items = {
			{ id = "coffee", icon = "☕", name = "Coffee" },
			{ id = "boba", icon = "🥤", name = "Bubble Tea" },
			{ id = "croissant", icon = "🥐", name = "Croissant" },
			{ id = "cookie", icon = "🍪", name = "Cookie" },
		},
		most = 3,
		icon = "☕",
		color = "#8d6e63",
		dark = "#4e342e",
	},
	{
		id = "wash",
		name = "Car Wash",
		short = "WASH",
		level = 10,
		price = 150000,
		pay = 650,
		xp = 60,
		hourly = 19500,
		stock = 20,
		open = true,
		place = "row",
		-- (One job a car: rub the dirt off, RINSE, hold DRY: client/BizWash. Its shortest honest
		-- run and the extra seconds of whole tip that longer game needs.)
		items = { { id = "wash", icon = "🧽", name = "Wash" } },
		least = 4,
		slack = 8,
		most = 1,
		icon = "🧽",
		color = "#29b6f6",
		dark = "#0277bd",
	},
	{
		id = "diner",
		name = "Diner",
		short = "DINER",
		level = 15,
		price = 350000,
		pay = 310,
		xp = 25,
		hourly = 27900,
		stock = 40,
		open = true,
		place = "shop",
		shops = { "burgers", "deli", "ramen", "sushi", "bistro", "dimsum", "chowder" },
		items = {
			{ id = "burger", icon = "🍔", name = "Burger", grill = true },
			{ id = "chips", icon = "🍟", name = "Fries" },
			{ id = "salad", icon = "🥗", name = "Salad" },
			{ id = "shake", icon = "🥤", name = "Milkshake" },
		},
		most = 3,
		icon = "🍔",
		color = "#ef5350",
		dark = "#b71c1c",
	},
	{
		id = "garage",
		name = "Tuning Garage",
		short = "GARAGE",
		level = 22,
		price = 800000,
		pay = 1900,
		xp = 140,
		hourly = 38000,
		stock = 20,
		open = true,
		place = "row",
		-- (One car a job: its ticket names a part; pick it off the rack, then tighten its four
		-- bolts with taps in the green (client/Business). Its shortest honest run and the extra
		-- seconds of whole tip the bolts need.)
		items = {
			{ id = "wing", icon = "🔧", name = "GT Wing", bolt = true, art = "mods", mod = "gtwing" },
			{ id = "rims", icon = "🔧", name = "Gold Rims", bolt = true, art = "rims", tint = "#ffd54f", mod = "goldmesh" },
			{ id = "pipes", icon = "🔧", name = "Twin Pipes", bolt = true, art = "exhaust", mod = "twintips" },
			{ id = "lamps", icon = "🔧", name = "Fog Lamps", bolt = true, art = "lights", mod = "foglamps" },
		},
		least = 3,
		slack = 6,
		most = 1,
		icon = "🔧",
		color = "#7e57c2",
		dark = "#4527a0",
	},
	{
		id = "dealer",
		name = "Car Dealership",
		short = "DEALER",
		level = 30,
		price = 1500000,
		gems = 6000,
		pay = 8400,
		xp = 550,
		hourly = 49600,
		stock = 20,
		open = true,
		place = "row",
		-- (The four cars on the showroom floor, real game cars in their showroom paint. A buyer asks
		-- for one by its kind, colour and price; walk to it, press E and take them on the test drive
		-- (server/Business). Its shortest honest drive and the extra seconds of whole tip it takes.)
		items = {
			{ id = "vette", icon = "🚗", name = "Liberty Sidewinder", car = "vette", price = 44000, paint = "#d32f2f", clues = { "🏁 Sporty", "🎨 Red", "💰 Under 50K" } },
			{ id = "hellcat", icon = "🚗", name = "Liberty Hellhound 707", car = "hellcat", price = 68000, paint = "#2e7d32", clues = { "💪 Muscle", "🎨 Green", "💰 Under 100K" } },
			{ id = "gtr", icon = "🚗", name = "Kazumi Ronin GT", car = "gtr", price = 110000, paint = "#1e5bd8", clues = { "⚡ Fast", "🎨 Blue", "💰 Under 150K" } },
			{ id = "hyper", icon = "🚗", name = "Veloce Hyperion", car = "hyper", price = 250000, paint = "#ffc107", clues = { "🚀 Fastest", "🎨 Yellow", "💰 Under 300K" } },
		},
		least = 25,
		slack = 40,
		most = 1,
		icon = "🚗",
		color = "#ffca28",
		dark = "#c79100",
	},
} :: { Kind }

Business.BY_ID = {} :: { [string]: Kind }
for _, k in Business.KINDS do
	Business.BY_ID[k.id] = k
end

function Business.kind(id: any): Kind?
	return if type(id) == "string" then Business.BY_ID[id] else nil
end

-- ---- Shifts ------------------------------------------------------------------------------------
Business.QUEUE = 4 -- customers waiting at most (no more come while it's full)
Business.TIP = 0.5 -- the most a tip adds (+50% for a quick, right order)
Business.TIP_FULL = 4 -- seconds past the least time: still the whole tip
Business.TIP_NONE = 14 -- ... and by this many seconds, none
Business.RUSH = 2 -- customers come this many times as often in a rush hour
-- The rush hours, on the game's clock (shared/Game/clock townHour): morning, lunch, evening.
Business.RUSH_HOURS = { { 7, 9 }, { 12, 14 }, { 17, 19 } }
Business.AWAY = 80 -- studs from your business ...
Business.AWAY_FOR = 30 -- ... for this many seconds, and the shift closes itself

-- Friends on shift (part 2): up to HELPERS other players join an open shift at the counter. Each
-- order pays whoever served it; the owner gets HELP_BONUS of a helper's coins on top, from the game.
-- More hands bring more customers: CREW[n] times as many with n working.
Business.HELPERS = 2
Business.HELP_BONUS = 0.1
Business.CREW = { 1, 1.6, 2 }
Business.HELP_REACH = 26 -- studs from the counter a helper must stand to join (and stays within AWAY)
function Business.crew(n: number): number
	return Business.CREW[math.clamp(n, 1, #Business.CREW)]
end

-- Visitor treats (part 2): anyone may buy a treat at an open business that isn't theirs. The owner
-- is paid the same from the game, for up to TREATS_DAY a day; no coins pass between players.
Business.TREAT = 250
Business.TREATS_DAY = 20
Business.TREAT_REACH = 30 -- studs from the counter to buy one
-- What each business's treat is: its icon, what the card says, the effect and how long (seconds).
Business.TREATS = {
	cart = { icon = "🌭", name = "Snack", line = "+10% sprint for 10 minutes", effect = "Snack", time = 600 },
	cafe = { icon = "🥐", name = "Snack", line = "+10% sprint for 10 minutes", effect = "Snack", time = 600 },
	diner = { icon = "🍔", name = "Snack", line = "+10% sprint for 10 minutes", effect = "Snack", time = 600 },
	wash = { icon = "✨", name = "Shine", line = "Your car sparkles for 30 minutes", effect = "Shine", time = 1800 },
	-- (Kept till it's used: server/Business fixes their next flat tyre in My Town for free.)
	garage = { icon = "🔧", name = "Tire Fix", line = "Your next flat tire in My Town is fixed free", effect = "TyreFix", time = 0 },
	-- (A spin in one of the showroom's cars, down Auto Row and back: server/Business.)
	dealer = { icon = "🚗", name = "Test Drive", line = "Take a showroom car down the street and back", effect = "TestDrive", time = 0 },
} :: { [string]: { icon: string, name: string, line: string, effect: string, time: number } }
Business.SNACK = 1.1 -- sprint speed while a Snack lasts

-- Is it a rush hour at this hour of the game's day (0 to 24)?
function Business.rush(hour: number): boolean
	for _, r in Business.RUSH_HOURS do
		if hour >= r[1] and hour < r[2] then
			return true
		end
	end
	return false
end

-- The least time an order of n items can be served in (a screen can't serve faster than this),
-- less 8% for each KITCHEN level.
-- (A kind with its own `least`: its mini-game's shortest honest run, as at the car wash.)
function Business.least(n: number, kitchen: number, kind: any?): number
	local base = if kind and kind.least then kind.least else 0.6 + 0.35 * n
	return base * (1 - 0.08 * math.clamp(kitchen, 0, 5))
end

-- How much of the tip an order earns, served `took` seconds after it was given.
-- (A kind's `slack`: seconds more of the whole tip, for a longer mini-game.)
function Business.tipShare(took: number, n: number, kitchen: number, right: boolean, kind: any?): number
	if not right then
		return 0
	end
	local slack = if kind and kind.slack then kind.slack else 0
	local over = took - Business.least(n, kitchen, kind)
	if over <= Business.TIP_FULL + slack then
		return 1
	end
	if over >= Business.TIP_NONE + slack then
		return 0
	end
	return 1 - (over - Business.TIP_FULL - slack) / (Business.TIP_NONE - Business.TIP_FULL)
end

-- One order's pay: coins (base pay, +10% a MENU level, plus the tip) and XP.
function Business.pay(kind: Kind, menu: number, share: number, fresh: boolean?): (number, number)
	local base = kind.pay * (1 + 0.1 * math.clamp(menu, 0, 5) + (if fresh then Business.FRESH_PAY else 0))
	local coins = math.floor(base * (1 + Business.TIP * math.clamp(share, 0, 1)) + 0.5)
	return coins, kind.xp
end

-- ---- Stock (part 2) ------------------------------------------------------------------------------
-- Every order uses one unit; with none left no one new comes in. A full load: kind.stock. Refill
-- by a supply run (free: drive to the depot, load, drive back; + SUPPLY_XP and FRESH STOCK, +10% pay
-- on the next FRESH orders) or a delivery (DELIVER_SHARE of what the load sells for, there in
-- DELIVER_TIME seconds).
Business.FRESH = 20
Business.FRESH_PAY = 0.1
Business.SUPPLY_XP = 25
Business.DELIVER_SHARE = 0.15
Business.DELIVER_TIME = 90
Business.LOW = 0.2 -- the stock bar turns red under this share of a load

function Business.deliverCost(kind: Kind): number
	return math.floor(kind.stock * kind.pay * Business.DELIVER_SHARE + 0.5)
end

-- An order's stars for the record (5 quick and right, down to 1 wrong).
function Business.rate(share: number, right: boolean): number
	if not right then
		return 1
	end
	-- (A right order is never under 3 stars, however slow: only wrong ones pull the rating down.)
	if share >= 0.7 then
		return 5
	elseif share >= 0.3 then
		return 4
	end
	return 3
end

-- ---- Stars -------------------------------------------------------------------------------------
Business.RECENT = 50 -- the orders the stars go by
-- Customers by stars (1 star 60%, 3 stars 100%, 5 stars 130%).
Business.STAR_PULL = { 0.6, 0.8, 1, 1.15, 1.3 }

-- The most stars DECOR allows: 3 at first, 4 at level 1, 5 from level 2.
function Business.starCap(decor: number): number
	return math.min(5, 3 + math.max(0, decor))
end

-- The stars shown: the last orders' average (3 before any), rounded, within the DECOR cap.
function Business.stars(recent: string, decor: number): number
	local n, sum = 0, 0
	for d in string.gmatch(recent or "", "%d") do
		n += 1
		sum += tonumber(d) :: number
	end
	local s = if n == 0 then 3 else math.floor(sum / n + 0.5)
	return math.clamp(s, 1, Business.starCap(decor))
end

-- The record with one more order's stars (the newest last, the oldest dropped past RECENT).
function Business.remember(recent: string, stars: number): string
	local s = (recent or "") .. tostring(math.clamp(math.floor(stars), 1, 5))
	if #s > Business.RECENT then
		s = string.sub(s, #s - Business.RECENT + 1)
	end
	return s
end

-- Seconds between customers: from the kind's steady pace, quicker with DECOR (+6% a level), stars
-- and a rush.
function Business.gap(kind: Kind, decor: number, stars: number, rush: boolean): number
	local rate = kind.hourly / kind.pay / 3600 -- customers a second
	rate *= 1 + 0.06 * math.clamp(decor, 0, 5)
	rate *= Business.STAR_PULL[math.clamp(stars, 1, 5)]
	if rush then
		rate *= Business.RUSH
	end
	return 1 / rate
end

-- An order: 1 to `most` items, picked from the kind's tiles (dice: () -> 0..1).
-- A kind with a grill item (the diner): every order is one off the grill and 1 to most - 1 sides.
function Business.order(kind: Kind, dice: () -> number): { string }
	local grill, sides = nil, {}
	for _, it in kind.items do
		if it.grill then
			grill = grill or it
		else
			table.insert(sides, it)
		end
	end
	local out = {}
	if grill and #sides > 0 then
		table.insert(out, grill.id)
		local n = math.clamp(1 + math.floor(dice() * (kind.most - 1)), 1, kind.most - 1)
		for _ = 1, n do
			table.insert(out, sides[1 + math.floor(dice() * #sides) % #sides].id)
		end
	else
		local n = math.clamp(1 + math.floor(dice() * kind.most), 1, kind.most)
		for _ = 1, n do
			table.insert(out, kind.items[1 + math.floor(dice() * #kind.items) % #kind.items].id)
		end
	end
	table.sort(out)
	return out
end

-- The grill's timing bar (client/Business: the diner's patty): it fills over GRILL_TIME seconds and
-- the patty's done when tapped with the bar in GRILL_GREEN (shares of the bar). Off the green it's
-- served anyway but the tip's lost (the server only hears whether it was done).
Business.GRILL_TIME = 2.4
Business.GRILL_GREEN = { 0.62, 0.86 }
function Business.grillDone(t: number): boolean
	local f = t / Business.GRILL_TIME
	return f >= Business.GRILL_GREEN[1] and f <= Business.GRILL_GREEN[2]
end

-- The tuning garage's bolts (client/Business): a mark sweeps to and fro across a gauge, once each
-- way in BOLT_SWEEP seconds; each tap in BOLT_GREEN (shares of the gauge) tightens one bolt. All
-- BOLTS tight in the green: the whole tip (the server only hears whether they all were).
Business.BOLTS = 4
Business.BOLT_SWEEP = 0.9
Business.BOLT_GREEN = { 0.38, 0.62 }
function Business.boltAt(t: number): number
	local f = (t / Business.BOLT_SWEEP) % 2
	return if f <= 1 then f else 2 - f
end
function Business.boltTight(t: number): boolean
	local f = Business.boltAt(t)
	return f >= Business.BOLT_GREEN[1] and f <= Business.BOLT_GREEN[2]
end

-- The dealership's test drive (server/Business): out of the showroom's forecourt, down the street to
-- the far marker DRIVE_FAR studs along it, and back onto the forecourt, within DRIVE_TIME seconds.
-- A drive with no bumps on the way (the screen tells) is the whole tip.
Business.DRIVE_FAR = 200
Business.DRIVE_REACH = 30 -- studs from a marker that counts as there
Business.DRIVE_TIME = 180

-- Do these picks match the order (the same items, any order)?
function Business.matches(order: { string }, picks: any): boolean
	if type(picks) ~= "table" or #picks ~= #order or #picks > 6 then
		return false
	end
	local a = table.clone(order)
	local b = {}
	for _, p in picks do
		if type(p) ~= "string" then
			return false
		end
		table.insert(b, p)
	end
	table.sort(a)
	table.sort(b)
	for i = 1, #a do
		if a[i] ~= b[i] then
			return false
		end
	end
	return true
end

-- ---- Upgrades ----------------------------------------------------------------------------------
Business.TRACKS = {
	{ id = "kitchen", name = "KITCHEN", icon = "⚡", color = "#ffb300" },
	{ id = "menu", name = "MENU", icon = "💰", color = "#43a047" },
	{ id = "decor", name = "DECOR", icon = "⭐", color = "#8e24aa" },
}
-- (A car business's upgrades by their own names: its name and what it does, in place of KITCHEN's.)
Business.TRACK_NAMES = {
	wash = { kitchen = { "EQUIPMENT", "FASTER WASHES" }, menu = { "PRICES" } },
	garage = { kitchen = { "TOOLS", "FASTER JOBS" }, menu = { "PRICES" } },
	dealer = { kitchen = { "STAFF", "FASTER SALES" }, menu = { "PRICES" }, decor = { "SHOWROOM", "MORE BUYERS" } },
}
Business.LEVELS = 5
-- Each level's cost, a share of the business's price (5%, 10%, 15%, 25%, 40%).
Business.LEVEL_COST = { 0.05, 0.1, 0.15, 0.25, 0.4 }

-- What the next level of a track costs (nil at the top).
function Business.upgradeCost(kind: Kind, level: number): number?
	local share = Business.LEVEL_COST[level + 1]
	return if share then math.floor(kind.price * share + 0.5) else nil
end

-- ---- Staff -------------------------------------------------------------------------------------
Business.MANAGER = 0.2 -- a manager costs 20% of the price
Business.TILL = 0.15 -- the till fills at 15% of the steady hourly pay ...
Business.TILL_HOURS = 8 -- ... for at most 8 hours

function Business.managerCost(kind: Kind): number
	return math.floor(kind.price * Business.MANAGER + 0.5)
end

-- Coins in the till `since` seconds after it was last emptied.
function Business.till(kind: Kind, since: number): number
	local h = math.clamp(since / 3600, 0, Business.TILL_HOURS)
	return math.floor(kind.hourly * Business.TILL * h)
end

-- The till's most.
function Business.tillMost(kind: Kind): number
	return math.floor(kind.hourly * Business.TILL * Business.TILL_HOURS)
end

-- ---- Names -------------------------------------------------------------------------------------
Business.NAME_MAX = 18
Business.RENAME = 5000 -- coins for a new name or colour after the first (free with the business)
-- The sign colours: words, outline, and the board behind (a cart's sign).
Business.COLORS = {
	{ id = "red", tc = "#ffd54f", ts = "#5a0f0f", bg = "#c62828" },
	{ id = "blue", tc = "#ffffff", ts = "#0d2b5c", bg = "#1e5bd8" },
	{ id = "green", tc = "#fff8e1", ts = "#123d1a", bg = "#2e7d32" },
	{ id = "gold", tc = "#3e2723", ts = "#fff3c4", bg = "#ffc107" },
	{ id = "pink", tc = "#ffffff", ts = "#6a0f3d", bg = "#e5398a" },
	{ id = "purple", tc = "#ffe082", ts = "#2a0f4a", bg = "#7b3fd1" },
	{ id = "teal", tc = "#ffffff", ts = "#063b3a", bg = "#00897b" },
	{ id = "black", tc = "#ffd54f", ts = "#000000", bg = "#212121" },
}

-- A name tidied for a sign (nil if it won't do): letters, digits, spaces and & ' - ! . only,
-- 1 to NAME_MAX of them, spaces squeezed.
function Business.cleanName(s: any): string?
	if type(s) ~= "string" then
		return nil
	end
	s = string.gsub(s, "%s+", " ")
	s = string.gsub(s, "^ ", "")
	s = string.gsub(s, " $", "")
	if #s < 1 or #s > Business.NAME_MAX then
		return nil
	end
	if string.find(s, "[^%w &'%-!%.]") then
		return nil
	end
	if not string.find(s, "%w") then
		return nil
	end
	return s
end

-- The name a business gets before you name it.
function Business.defaultName(kind: Kind, player: string): string
	local who = string.gsub(player or "", "[^%w]", "")
	local word = if kind.id == "cart" then "DOGS" elseif kind.id == "cafe" then "CAFE" else string.upper(kind.short)
	local s = string.upper(string.sub(who, 1, Business.NAME_MAX - 3 - #word)) .. "'S " .. word
	return Business.cleanName(s) or string.upper(kind.name)
end

-- ---- The record ----------------------------------------------------------------------------------
-- One player's businesses, as saved: { owned = { [kind] = Shop }, taken (coins over all), served }.
export type Shop = {
	name: string,
	color: number,
	design: string?, -- its sign's style and hanging symbol (shared/ShopSigns; nil: its front's own)
	symbol: string?,
	kitchen: number,
	menu: number,
	decor: number,
	manager: boolean,
	till: number, -- when the till was last emptied (seconds)
	recent: string,
	served: number,
	taken: number,
	named: boolean, -- given its name yet (the first is free)
	stock: number, -- orders left in the load
	fresh: number, -- FRESH STOCK orders left (+10% pay)
	due: number?, -- when an ordered delivery arrives (seconds)
}
export type Record = {
	owned: { [string]: Shop },
	served: number,
	taken: number,
	treatDay: number?, -- the day (since 1970) visitors' treats were last counted for
	treats: number?, -- visitors' treats paid for that day
	tyre: boolean?, -- a Tyre Fix bought at a tuning garage, not used yet
	ms: number, -- the milestones given (MILESTONES[i].bit)
	week: string?, -- the week weekTaken counts for (the TOP BUSINESS board)
	weekTaken: number?, -- coins taken at all their businesses that week
}

function Business.fresh(): Record
	return { owned = {}, served = 0, taken = 0, ms = 0 }
end

function Business.newShop(kind: Kind, player: string, now: number): Shop
	return { name = Business.defaultName(kind, player), color = 1, kitchen = 0, menu = 0, decor = 0, manager = false, till = now, recent = "", served = 0, taken = 0, named = false, stock = kind.stock, fresh = 0, due = nil }
end

local function num(x: any, lo: number, hi: number, def: number): number
	if type(x) ~= "number" or x ~= x then
		return def
	end
	return math.clamp(math.floor(x), lo, hi)
end

-- A saved record made safe to use (anything missing or broken back to its start).
function Business.decode(raw: any, now: number): Record
	local r = Business.fresh()
	if type(raw) ~= "table" then
		return r
	end
	r.served = num(raw.served, 0, 1e12, 0)
	r.taken = num(raw.taken, 0, 1e15, 0)
	if type(raw.treatDay) == "number" then
		r.treatDay = math.floor(raw.treatDay)
		r.treats = num(raw.treats, 0, Business.TREATS_DAY, 0)
	end
	if raw.tyre == true then
		r.tyre = true
	end
	r.ms = num(raw.ms, 0, 1023, 0)
	if type(raw.week) == "string" then
		r.week = raw.week
		r.weekTaken = num(raw.weekTaken, 0, 1e15, 0)
	end
	if type(raw.owned) == "table" then
		for id, s in raw.owned do
			local kind = Business.kind(id)
			if kind and type(s) == "table" then
				local design, symbol = ShopSigns.cleanLook(s.design, s.symbol)
				r.owned[id] = {
					name = Business.cleanName(s.name) or Business.defaultName(kind, ""),
					color = num(s.color, 1, #Business.COLORS, 1),
					design = design,
					symbol = symbol,
					kitchen = num(s.kitchen, 0, Business.LEVELS, 0),
					menu = num(s.menu, 0, Business.LEVELS, 0),
					decor = num(s.decor, 0, Business.LEVELS, 0),
					manager = s.manager == true,
					till = if type(s.till) == "number" then math.min(s.till, now) else now,
					recent = if type(s.recent) == "string" then string.sub(string.gsub(s.recent, "[^1-5]", ""), -Business.RECENT) else "",
					served = num(s.served, 0, 1e12, 0),
					taken = num(s.taken, 0, 1e15, 0),
					named = s.named == true,
					-- (Shops bought before stock came in start with a full load.)
					stock = num(s.stock, 0, kind.stock, kind.stock),
					fresh = num(s.fresh, 0, Business.FRESH, 0),
					due = if type(s.due) == "number" then s.due else nil,
				}
			end
		end
	end
	return r
end

-- ---- Milestones (by coins taken at all their businesses; plan approved 2026-12-25) ----------------

export type Milestone = { key: string, bit: number, icon: string, words: string, served: number?, taken: number?, fiveStar: boolean?, all: boolean?, title: string?, coins: number, gems: number, aura: string?, car: string? }

Business.MILESTONES = {
	{ key = "first", bit = 1, icon = "🛎️", words = "Serve a customer", served = 1, title = "Shopkeeper", coins = 0, gems = 0 },
	{ key = "taken250", bit = 2, icon = "💰", words = "Take 250K coins", taken = 250000, coins = 25000, gems = 50 },
	{ key = "fivestar", bit = 4, icon = "⭐", words = "Get 5 stars", fiveStar = true, title = "Five Star", coins = 0, gems = 100 },
	{ key = "taken1m", bit = 8, icon = "💰", words = "Take 1M coins", taken = 1000000, coins = 100000, gems = 150 },
	{ key = "tycoon", bit = 16, icon = "🏙️", words = "Own all six", all = true, title = "Tycoon", aura = "midas", coins = 0, gems = 300 },
	{ key = "magnate", bit = 32, icon = "🏆", words = "Take 2.5M coins", taken = 2500000, title = "Magnate", car = "magnate", coins = 0, gems = 500 },
} :: { Milestone }

-- The best stars any of their businesses shows now.
function Business.bestStars(r: Record): number
	local best = 0
	for _, s in r.owned do
		best = math.max(best, Business.stars(s.recent, s.decor))
	end
	return best
end

-- How far a record is toward a milestone: (have, need).
function Business.goal(r: Record, m: Milestone): (number, number)
	if m.served then
		return math.min(r.served, m.served), m.served
	elseif m.taken then
		return math.min(r.taken, m.taken), m.taken
	elseif m.fiveStar then
		return math.min(Business.bestStars(r), 5), 5
	elseif m.all then
		return math.min(Business.count(r), #Business.KINDS), #Business.KINDS
	end
	return 0, 1
end

-- The milestones a record has reached (bits), given or not.
function Business.reached(r: Record): number
	local bits = 0
	for _, m in Business.MILESTONES do
		local have, need = Business.goal(r, m)
		if have >= need then
			bits = bit32.bor(bits, m.bit)
		end
	end
	return bits
end

-- The TOP BUSINESS board by the Market Street depot (bragging only, no prize): coins taken this week.
Business.BOARD_TOP = 6
Business.BOARD_ATTR = "BizBoard" -- the rows, as JSON, on the remotes folder (server/Business)

-- How many businesses a record owns.
function Business.count(r: Record): number
	local n = 0
	for _ in r.owned do
		n += 1
	end
	return n
end

return Business
