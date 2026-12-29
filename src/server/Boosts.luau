--!strict
-- Robux boosts on the server (items and rules in shared/BoostShop): 2x Coins and 2x XP.
--
-- Timed boosts are seconds left per player ({ coins, xp }), counted down only while the player is
-- here (tick), and kept in their save record next to the Robux receipts (Saves.write boosts), so a
-- paid boost and its receipt are written in the same DataStore update: in both or in neither.
-- Forever boosts are Game Passes, owned per Roblox (setForever, checked on join and on a buy).
--
-- install() wraps the web store's earning actions (EARN): while one runs for a boosted player, the
-- XP it pays goes through data.xpGain times the XP boost (so levels come as play gives them), and
-- the coins it added are added again for each x2 (with a toast). The owner's 2x Coins hour
-- (self.hour) is one more x2 for everyone, on top of a boost they bought. Nothing else is boosted: selling,
-- refunds, gifts, codes and purchases go through other actions.

local roblox: any = (getfenv(1) :: any).game
local BoostShop = (
	if roblox then require(roblox:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("BoostShop")) else (require :: any)("../shared/BoostShop")
) :: any

local Boosts = {}
Boosts.__index = Boosts

-- The web store's actions that pay for play: jobs, and every race mode's and game's prize.
Boosts.EARN = {
	"tapBuilding",
	"collectAll",
	"finishRace",
	"finishArcade",
	"campaignResult",
	"cupResult",
	"dailyResult",
	"eventResult",
	"gpResult",
	"masteryRace",
	"rivalResult",
	"rowResult",
	"tourResult",
	"tunerResult",
	"worldTourResult",
	"crewRace",
	"claimTrialPrize",
	"visitorPrize",
}

-- potions: every luck-pack potion ever bought, by potion id (only goes up). The Lucky Roll's own
-- record keeps how many of those it has handed out (Rolls.claimPaid), so each is given once.
export type State = { coins: number, xp: number, coinsForever: boolean, xpForever: boolean, potions: { [string]: number } }

export type Boosts = typeof(setmetatable(
	{} :: {
		states: { [number]: State },
		-- The player whose earning action is running now (install), and the depth of nested ones.
		current: number?,
		depth: number,
		-- Whether the owner's 2x Coins hour is on (set by init.server: shared/HostEvents).
		hour: (() -> boolean)?,
	},
	Boosts
))

function Boosts.new(): Boosts
	return setmetatable({ states = {}, current = nil, depth = 0, hour = nil }, Boosts)
end

local function seconds(v: any): number
	if type(v) ~= "number" or v ~= v or v <= 0 then
		return 0
	end
	return math.min(math.floor(v), BoostShop.MAX_SECONDS)
end

-- A player's timed boosts as saved with their town (nil for none yet). The passes keep what this
-- server already found (a pass check can finish before the save loads).
function Boosts.load(self: Boosts, userId: number, saved: any)
	local was = self.states[userId]
	local t = if type(saved) == "table" then saved else {}
	local potions = {}
	if type(t.potions) == "table" then
		for id, n in t.potions do
			if type(id) == "string" and type(n) == "number" and n == n and n > 0 then
				potions[id] = math.floor(n)
			end
		end
	end
	self.states[userId] = {
		coins = seconds(t.coins),
		xp = seconds(t.xp),
		coinsForever = was ~= nil and was.coinsForever,
		xpForever = was ~= nil and was.xpForever,
		potions = potions,
	}
end

function Boosts.forget(self: Boosts, userId: number)
	self.states[userId] = nil
end

function Boosts.state(self: Boosts, userId: number): State
	local st = self.states[userId]
	if not st then
		st = { coins = 0, xp = 0, coinsForever = false, xpForever = false, potions = {} }
		self.states[userId] = st
	end
	return st
end

-- The parts of the saved boosts this version knows (Saves.carry): what toSave writes. home is server/Homes', added in init.
Boosts.KNOWS = { coins = true, xp = true, potions = true } :: { [string]: any }

-- What to write with the save: the seconds left (nil when nothing's loaded for them).
function Boosts.toSave(self: Boosts, userId: number): { coins: number, xp: number, potions: { [string]: number } }?
	local st = self.states[userId]
	if not st then
		return nil
	end
	return { coins = st.coins, xp = st.xp, potions = table.clone(st.potions) }
end

-- One timed boost bought: adds its seconds.
function Boosts.add(self: Boosts, userId: number, item: any)
	local st = self:state(userId)
	st.coins = math.min(st.coins + seconds(item.coins), BoostShop.MAX_SECONDS)
	st.xp = math.min(st.xp + seconds(item.xp), BoostShop.MAX_SECONDS)
	for id, n in item.potions or {} do
		st.potions[id] = (st.potions[id] or 0) + n
	end
end

function Boosts.setForever(self: Boosts, userId: number, kind: string, on: boolean)
	local st = self:state(userId)
	if kind == "coins" then
		st.coinsForever = on
	elseif kind == "xp" then
		st.xpForever = on
	end
end

-- dt seconds of play went by for this player.
function Boosts.tick(self: Boosts, userId: number, dt: number)
	local st = self.states[userId]
	if st and dt > 0 then
		st.coins = math.max(0, st.coins - dt)
		st.xp = math.max(0, st.xp - dt)
	end
end

-- The boosts they bought, without the owner's hour.
function Boosts.bought(self: Boosts, userId: number, kind: "coins" | "xp"): number
	local st = self.states[userId]
	if not st then
		return 1
	end
	if kind == "coins" then
		return BoostShop.mult(st.coins, st.coinsForever)
	end
	return BoostShop.mult(st.xp, st.xpForever)
end

-- All of it: what an earning action's pay is multiplied by.
function Boosts.mult(self: Boosts, userId: number, kind: "coins" | "xp"): number
	local hour = if kind == "coins" and self.hour and self.hour() then BoostShop.MULT else 1
	return self:bought(userId, kind) * hour
end

-- The "Boosts" attribute text for the player's HUD and Store.
function Boosts.attribute(self: Boosts, userId: number): string
	return BoostShop.encode(self:state(userId))
end

-- Wraps the earning actions of the store's starting state (towns.base, which every town is made
-- from) and data.xpGain. towns: the Towns (turnUser says whose turn is running). Call once, before
-- any town opens.
function Boosts.install(self: Boosts, towns: any, store: any, data: any)
	local base = table.clone(towns.base)
	local game = store.useGame
	for _, name in Boosts.EARN do
		local orig = base[name]
		if type(orig) == "function" then
			base[name] = function(...: any): ...any
				local userId = towns.turnUser
				if self.depth > 0 or type(userId) ~= "number" then
					return orig(...)
				end
				local before = game.getState().coins
				self.depth += 1
				self.current = userId
				local result = table.pack(pcall(orig, ...))
				self.depth -= 1
				self.current = nil
				if not result[1] then
					error(result[2], 0)
				end
				local m = self:mult(userId, "coins")
				local after = game.getState().coins
				if m > 1 and type(before) == "number" and type(after) == "number" and after > before then
					local extra = math.floor((after - before) * (m - 1) + 0.5)
					game.setState({ coins = after + extra })
					local toast = game.getState().toast
					if type(toast) == "function" then
						toast(`{m}x Coins +{extra}`)
					end
				end
				return table.unpack(result, 2, result.n)
			end
		end
	end
	towns.base = base
	local xpGain = data.xpGain
	data.xpGain = function(level: any, amount: any, ...: any): any
		local got = xpGain(level, amount, ...)
		local userId = self.current
		if userId and type(got) == "number" then
			local m = self:mult(userId, "xp")
			if m > 1 then
				return math.floor(got * m + 0.5)
			end
		end
		return got
	end
end

return Boosts
