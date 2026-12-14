--!strict
-- The Store's Gem Shop tab (Kegan's pick, 2026-12-13, "Build it as shown"): basic packs bought
-- with gems (the web game's "bucks") instead of Robux. Roblox only.
--
-- Coins grow with the player's level at the web game's own gem rate (bucksPacks.gemCoins: 30 + 10
-- per level coins a gem), with a bonus on the bigger bags. Boosts add the same time as the Robux
-- 30-minute boosts (server/Boosts), and potions go to the Lucky Roll the same way as the Robux luck
-- packs (Rolls.claimPaid). Odds never change. Prices are Kegan's call: ask before changing one.

local GemShop = {}

export type Item = {
	id: string,
	section: "coins" | "boosts" | "luck",
	gems: number,
	-- Coins: gems' worth of coins at the player's level, times this (1.2 = +20%).
	coinRate: number?,
	-- Boosts: seconds of 2x coins / 2x XP added.
	coins: number?,
	xp: number?,
	-- Luck: Lucky Roll potions, by potion id (shared/RollOdds.POTIONS).
	potions: { [string]: number }?,
	label: string,
	big: string,
	sub: string?,
	tag: string?,
	colors: { string },
}

local MIN = 60

local ITEMS: { Item } = {
	{ id = "gem-coins-25", section = "coins", gems = 25, coinRate = 1, label = "POUCH", big = "💰", colors = { "#ffe27a", "#f0a400" } },
	{ id = "gem-coins-100", section = "coins", gems = 100, coinRate = 1.1, label = "SACK", big = "💰💰", colors = { "#ffe27a", "#f0a400" } },
	{ id = "gem-coins-250", section = "coins", gems = 250, coinRate = 1.2, label = "CHEST", big = "💰💰💰", tag = "+20% BONUS", colors = { "#ffc46b", "#ff7a1a" } },
	{ id = "gem-boost-coins", section = "boosts", gems = 200, coins = 30 * MIN, label = "30 MIN", big = "2X", sub = "COINS", colors = { "#ffe27a", "#f0a400" } },
	{ id = "gem-boost-xp", section = "boosts", gems = 150, xp = 30 * MIN, label = "30 MIN", big = "2X", sub = "XP", colors = { "#9be8ff", "#1f8de0" } },
	{ id = "gem-luck-lucky", section = "luck", gems = 25, potions = { lucky = 1 }, label = "2X LUCK 5 MIN", big = "🧪", sub = "LUCKY", colors = { "#8ef05c", "#2fae35" } },
	{ id = "gem-luck-super", section = "luck", gems = 100, potions = { super = 1 }, label = "5X LUCK 3 MIN", big = "🧪", sub = "SUPER", colors = { "#9be8ff", "#2f8bff" } },
	{ id = "gem-luck-mega", section = "luck", gems = 400, potions = { mega = 1 }, label = "10X LUCK 2 MIN", big = "🧪", sub = "MEGA", colors = { "#e3a8ff", "#a64dff" } },
}
GemShop.ITEMS = ITEMS

GemShop.SECTIONS = {
	-- (icon: a drawn icon's name, client/Icons, or an emoji.)
	{ id = "coins", title = "COINS", color = "#d88a00", icon = "coin" },
	{ id = "boosts", title = "BOOSTS", color = "#2263d6", icon = "bolt" },
	{ id = "luck", title = "LUCK", color = "#2a9a30", icon = "🍀" },
}

-- The web game's coins per gem at a level (bucksPacks.GEM_COINS: 30 + 10 per level).
function GemShop.coinsPerGem(level: any): number
	local l = if type(level) == "number" then math.clamp(math.floor(level), 1, 99) else 1
	return 30 + 10 * l
end

-- To the nearest 100 (the prices Kegan saw: 3,300 / 14,300 / 39,000 at level 10).
local function tidy(n: number): number
	return math.floor(n / 100 + 0.5) * 100
end

-- The coins a Coins pack gives at a level (0 for any other item).
function GemShop.coinsFor(it: Item, level: any): number
	if not it.coinRate then
		return 0
	end
	return tidy(it.gems * GemShop.coinsPerGem(level) * it.coinRate)
end

-- 14300 -> "14,300".
function GemShop.commas(n: number): string
	local s = tostring(math.floor(n))
	while true do
		local nxt, k = string.gsub(s, "^(-?%d+)(%d%d%d)", "%1,%2")
		s = nxt
		if k == 0 then
			return s
		end
	end
end

function GemShop.item(id: any): Item?
	for _, it in ITEMS do
		if it.id == id then
			return it
		end
	end
	return nil
end

-- What a buy does to a town (pure, for the server and tests): nil and why when it can't.
-- Returns the gems left and the coins after.
function GemShop.pay(it: Item, bucks: any, coins: any, level: any): ({ bucks: number, coins: number }?, string?)
	if type(bucks) ~= "number" or bucks < it.gems then
		return nil, "gems"
	end
	return { bucks = bucks - it.gems, coins = (if type(coins) == "number" then coins else 0) + GemShop.coinsFor(it, level) }, nil
end

return GemShop
