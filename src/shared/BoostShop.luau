--!strict
-- The Store's Boosts (Kegan's pick, 2026-12-11; Roblox only): 2x Coins and 2x XP for what you
-- earn by playing. Timed boosts are Developer Products: each buy adds its minutes, and the time
-- counts down only while the player is in the game. Forever boosts are Game Passes and are always
-- on. A forever boost and a timed one of the same kind stack (x4).
--
-- What "earned by playing" means (server/Boosts.EARN): jobs collected in town, and the prizes of
-- races, arcade games, tours, cups, events and the other race modes. Selling or scrapping a car,
-- refunds, gifts, codes and purchases are never boosted, so a boost can't be farmed. Gems, luck
-- and Lucky Rolls are never sold (paid random items need strict odds disclosure).
--
-- Each item's `name` is its Developer Product / Game Pass name on Roblox, exactly: the server finds
-- products by name, and tools/products/sync.mjs (the "Bank products" workflow) reads this file to
-- make them. Prices are Kegan's call: ask before changing one.

local BoostShop = {}

export type Item = {
	id: string,
	name: string,
	kind: "product" | "pass",
	robux: number,
	-- Timed: seconds of each boost one buy adds. Forever: which boost the pass keeps on.
	coins: number?,
	xp: number?,
	forever: ("coins" | "xp")?,
	-- A luck pack (the Luck tab): Lucky Roll potions it puts in the player's potions, by potion id
	-- (shared/RollOdds.POTIONS). Bought luck still counts to the x100 cap, and the machine shows
	-- "your odds now" (Roblox's rule for paying to change a random result).
	potions: { [string]: number }?,
	tag: string?,
	-- The card's colours (top, bottom of the stage gradient).
	colors: { string },
	description: string,
}

local MIN = 60

local ITEMS: { Item } = {
	{ id = "boost-coins-30", name = "2x Coins (30 min)", kind = "product", robux = 99, coins = 30 * MIN, colors = { "#ffe27a", "#f0a400" }, description = "Double coins from jobs and races for 30 minutes of play." },
	{ id = "boost-xp-30", name = "2x XP (30 min)", kind = "product", robux = 79, xp = 30 * MIN, colors = { "#9be8ff", "#1f8de0" }, description = "Double XP from jobs and races for 30 minutes of play." },
	{ id = "boost-coins-120", name = "2x Coins (2 hours)", kind = "product", robux = 299, coins = 120 * MIN, colors = { "#ffc46b", "#ff7a1a" }, description = "Double coins from jobs and races for 2 hours of play." },
	{ id = "boost-mega-120", name = "2x Coins + XP (2 hours)", kind = "product", robux = 399, coins = 120 * MIN, xp = 120 * MIN, tag = "BEST VALUE", colors = { "#e3a8ff", "#7a3cff" }, description = "Double coins and XP from jobs and races for 2 hours of play." },
	{ id = "pass-coins-forever", name = "2x Coins Forever", kind = "pass", robux = 499, forever = "coins", colors = { "#ffe27a", "#f0a400" }, description = "Double coins from jobs and races, forever." },
	{ id = "pass-xp-forever", name = "2x XP Forever", kind = "pass", robux = 349, forever = "xp", colors = { "#9be8ff", "#1f8de0" }, description = "Double XP from jobs and races, forever." },
	-- The Luck tab (Kegan, 2026-12-11: "start at 10 robux then the next option is 20 ... cap at
	-- 2000", "like double luck is 10"): the potions players already earn, from 10 to 2,000 Robux.
	{ id = "luck-10", name = "1 Lucky Potion", kind = "product", robux = 10, potions = { lucky = 1 }, colors = { "#8ef05c", "#2fae35" }, description = "One Lucky Potion: 2x luck for 5 minutes on the Lucky Roll." },
	{ id = "luck-20", name = "3 Lucky Potions", kind = "product", robux = 20, potions = { lucky = 3 }, colors = { "#8ef05c", "#2fae35" }, description = "Three Lucky Potions: 2x luck for 5 minutes each on the Lucky Roll." },
	{ id = "luck-50", name = "1 Super Lucky Potion", kind = "product", robux = 50, potions = { super = 1 }, colors = { "#9be8ff", "#2f8bff" }, description = "One Super Lucky Potion: 5x luck for 3 minutes on the Lucky Roll." },
	{ id = "luck-100", name = "3 Super Lucky Potions", kind = "product", robux = 100, potions = { super = 3 }, colors = { "#9be8ff", "#2f8bff" }, description = "Three Super Lucky Potions: 5x luck for 3 minutes each on the Lucky Roll." },
	{ id = "luck-200", name = "1 Mega Lucky Potion", kind = "product", robux = 200, potions = { mega = 1 }, colors = { "#e3a8ff", "#a64dff" }, description = "One Mega Lucky Potion: 10x luck for 2 minutes on the Lucky Roll." },
	{ id = "luck-500", name = "Mega Luck Pack", kind = "product", robux = 500, potions = { mega = 3, miracle = 1 }, colors = { "#e3a8ff", "#a64dff" }, description = "Three Mega Lucky Potions (10x luck, 2 minutes) and a Miracle Potion (25x luck, one roll)." },
	{ id = "luck-1000", name = "Miracle Luck Pack", kind = "product", robux = 1000, potions = { mega = 5, miracle = 3 }, colors = { "#ffe27a", "#ffb300" }, description = "Five Mega Lucky Potions (10x luck, 2 minutes) and three Miracle Potions (25x luck, one roll)." },
	{ id = "luck-2000", name = "Ultimate Luck Pack", kind = "product", robux = 2000, potions = { lucky = 10, super = 10, mega = 10, miracle = 5 }, tag = "BEST VALUE", colors = { "#ffd6ff", "#ff6b9a" }, description = "Ten Lucky, ten Super and ten Mega Lucky Potions, and five Miracle Potions." },
}
BoostShop.ITEMS = ITEMS

-- Each boost's multiplier: x2 for a timed boost running, x2 more for the forever pass.
BoostShop.MULT = 2

-- The most time of one boost that can be stocked up (a year of play is plenty).
BoostShop.MAX_SECONDS = 365 * 24 * 3600

-- Whether an item is a luck pack (Luck tab) rather than a 2x boost (Boosts tab).
function BoostShop.isLuck(it: Item): boolean
	return it.potions ~= nil
end

function BoostShop.item(id: any): Item?
	for _, it in BoostShop.ITEMS do
		if it.id == id then
			return it
		end
	end
	return nil
end

function BoostShop.byName(name: string): Item?
	for _, it in BoostShop.ITEMS do
		if it.name == name then
			return it
		end
	end
	return nil
end

-- The multiplier for one boost: timed seconds left and whether the forever pass is owned.
function BoostShop.mult(left: number?, forever: boolean?): number
	local m = 1
	if (left or 0) > 0 then
		m *= BoostShop.MULT
	end
	if forever then
		m *= BoostShop.MULT
	end
	return m
end

-- Seconds as a short clock: "1:05:09", "29:59", "0:42".
function BoostShop.clock(seconds: number): string
	local s = math.max(0, math.floor(seconds))
	local h, m = s // 3600, (s // 60) % 60
	if h > 0 then
		return string.format("%d:%02d:%02d", h, m, s % 60)
	end
	return string.format("%d:%02d", m, s % 60)
end

-- The player attribute the server keeps current ("Boosts"): "coinsLeft,xpLeft,coinsForever,xpForever"
-- (seconds; 1/0 for the passes), read by the HUD and the Store.
function BoostShop.encode(state: { coins: number, xp: number, coinsForever: boolean?, xpForever: boolean? }): string
	return `{math.floor(state.coins)},{math.floor(state.xp)},{if state.coinsForever then 1 else 0},{if state.xpForever then 1 else 0}`
end

function BoostShop.decode(text: any): { coins: number, xp: number, coinsForever: boolean, xpForever: boolean }
	local out = { coins = 0, xp = 0, coinsForever = false, xpForever = false }
	if type(text) ~= "string" then
		return out
	end
	local a, b, c, d = string.match(text, "^(%d+),(%d+),(%d),(%d)$")
	if a then
		out.coins, out.xp = tonumber(a) or 0, tonumber(b) or 0
		out.coinsForever, out.xpForever = c == "1", d == "1"
	end
	return out
end

return BoostShop
