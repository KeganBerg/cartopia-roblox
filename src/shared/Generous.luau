--!nocheck
-- Roblox-only "shower players in gifts" boost (Kegan's ask, 2026-12-08): better crate odds, a
-- kinder Daily Spin, bigger daily/weekly chests, more gems per level and a free Street Crate on
-- every level up. The web game's own numbers (src/shared/Game, regenerated from the web repo on
-- every publish) are left as they are; apply() changes them in place, so every roll AND every odds
-- table shown to the player read the same boosted numbers (Roblox asks for accurate odds on paid
-- random items). Both the server and the client call apply() at start-up, before anything rolls
-- or draws. The web game is not touched.

local WorldQuests = require("./WorldQuests") :: any
local GemCrates = require("./GemCrates") :: any
local WheelPicks = require("./WheelPicks") :: any

local Generous = {}

-- Crate odds. Weights are the web's own (they need not sum to 100: crateOdds/crateOddsShown turn
-- them into %). Coins give up their share to cars, skins and jackpots. carShare raises the cap the
-- web puts on the car chance as cars get pricier with level (crateOdds).
Generous.CRATES = {
	street = { odds = { coins = 40, jackpot = 10, mod = 30, car = 20, skin = 0, piece = 0 }, carShare = 0.5 },
	garage = { odds = { coins = 25, jackpot = 10, mod = 30, car = 25, skin = 10, piece = 0.1 }, carShare = 0.5 },
	-- Gold and Diamond only roll these if every gem crate prize is already won (a free one then);
	-- their real prizes and pity are shared/GemCrates' (Kegan's table, 2026-12-10).
	gold = { odds = { coins = 20, jackpot = 8, mod = 26, car = 28, skin = 18, piece = 0.05 }, carShare = 0.5, pity = 6 },
	diamond = { odds = { coins = 14, jackpot = 8, mod = 20, car = 36, skin = 22, piece = 0.1 }, carShare = 0.6, pity = 11 },
}

-- Daily Spin slice weights (out of 100).
Generous.WHEEL = {
	["coins-s"] = 14,
	part = 14,
	["coins-m"] = 18,
	["gems-1"] = 14,
	["coins-l"] = 16,
	skin = 12,
	["gems-3"] = 10,
	jackpot = 2,
}

-- Gems for every new level (web: 15).
Generous.LEVEL_GEMS = 25

-- Daily and weekly goal pay (web numbers in comments).
Generous.QUEST_PAY = {
	daily = {
		task = { coins = 225, coinsPerLevel = 75 }, -- 150, 50
		chest = { coins = 600, coinsPerLevel = 200, parts = 10, bucks = 15 }, -- 300, 100, 5, 10
	},
	weekly = {
		task = { coins = 750, coinsPerLevel = 225 }, -- 500, 150
		chest = { coins = 2000, coinsPerLevel = 500, parts = 40, bucks = 60 }, -- 1000, 250, 20, 45
	},
}

-- Every level up drops a free Street Crate at the Crate Depot ("gift:lv<N>" in freeCrates).
Generous.GIFT_PREFIX = "gift:"
Generous.GIFT_CRATE = "street"
-- A free crate source starting with this opens a Diamond Crate (the Advent Calendar's day 25).
Generous.DIAMOND_PREFIX = "advent-diamond:"
-- A jump of more than this many levels at once (a web town brought over) gives no gift crates.
Generous.GIFT_MAX_JUMP = 5

local applied = false

-- Changes the web game's tables in place. On Roblox call it with no argument; the plain-Luau
-- tests pass a require for the Game modules.
function Generous.apply(req: ((string) -> any)?)
	if applied then
		return
	end
	applied = true
	local need = req
	if not need then
		local Game = script.Parent:WaitForChild("Game")
		need = function(name)
			return require(Game:WaitForChild(name))
		end
	end
	local crates = need("crates")
	for _, c in crates.CRATES do
		local b = Generous.CRATES[c.id]
		if b then
			c.odds = table.clone(b.odds)
			c.carShare = b.carShare
			if b.pity and c.pity then
				c.pity = table.clone(c.pity)
				c.pity.every = b.pity
			end
		end
	end
	local wheel = need("wheel")
	for _, s in wheel.WHEEL do
		local w = Generous.WHEEL[s.id]
		if w then
			s.weight = w
		end
	end
	local data = need("data")
	data.LEVEL_GEMS = Generous.LEVEL_GEMS
	for period, parts in Generous.QUEST_PAY do
		for part, pay in parts do
			local t = data.QUEST_PAY[period] and data.QUEST_PAY[period][part]
			if t then
				for k, v in pay do
					t[k] = v
				end
			end
		end
	end
	-- (Joining a crew needs no Crew House here, only starting one: server/Crews.)
	if data.FEATURES then
		data.FEATURES.crew = "start a crew"
	end
	-- World quests mixed into Daily and Weekly Goals (shared/WorldQuests).
	WorldQuests.apply(data, need("store"))
	local cups = need("cups")
	local webFreeCrateOf = cups.freeCrateOf
	cups.freeCrateOf = function(source)
		if type(source) == "string" and string.sub(source, 1, #Generous.GIFT_PREFIX) == Generous.GIFT_PREFIX then
			return Generous.GIFT_CRATE
		end
		-- The Advent Calendar's Christmas Diamond Crate (shared/Advent).
		if type(source) == "string" and string.sub(source, 1, #Generous.DIAMOND_PREFIX) == Generous.DIAMOND_PREFIX then
			return "diamond"
		end
		return webFreeCrateOf(source)
	end
	-- Gold and Diamond Crates hold only prizes the Lucky Roll never gives (shared/GemCrates).
	GemCrates.apply(need)
	-- The Daily Spin's Part and Paint are the day's exact pick, shown on the wheel (shared/WheelPicks).
	WheelPicks.apply(need)
end

-- The free crate sources a level up from `from` to `to` adds (none for a big jump).
function Generous.levelGifts(from: number, to: number): { string }
	local out = {}
	if to <= from or to - from > Generous.GIFT_MAX_JUMP then
		return out
	end
	for n = from + 1, to do
		table.insert(out, `{Generous.GIFT_PREFIX}lv{n}`)
	end
	return out
end

return Generous
