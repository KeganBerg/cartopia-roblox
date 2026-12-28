--!nocheck
-- Roblox-only town fuel rebalance (Kegan approved 2026-12-23, thread "Audit town gameplay and
-- progression"). Town income is fuel per minute x coins per fuel, and on the web fuel stays at
-- 1 a minute for levels 1-14, so a town earned the same for ~30 hours of play. Here:
--   * refills come a little faster at levels 5 and 10 (1.25 and 1.5 a minute; 2 at 15 as before),
--   * the best Gas Station adds +0.05 a minute per level (one station counts, so building many
--     doesn't stack),
--   * a bigger town refills faster still (Kegan, 2026-12-28; SHOPS_* below),
--   * the base tank is 30 + 3 per level (web: 15 + 2), so a break fills about an hour of jobs.
-- The web game's numbers (src/shared/Game, regenerated every publish) stay as they are; apply()
-- changes them in place, on the server and the client, before anything reads them.

local TownFuel = {}

-- { level, fuel per minute } from that level on.
TownFuel.STEPS = {
	{ level = 1, perMin = 1 },
	{ level = 5, perMin = 1.25 },
	{ level = 10, perMin = 1.5 },
	{ level = 15, perMin = 2 },
	{ level = 30, perMin = 3 },
	{ level = 50, perMin = 4 },
	{ level = 75, perMin = 5 },
}
TownFuel.CAP_BASE = 30
TownFuel.CAP_PER_LEVEL = 3
TownFuel.GAS_PER_LEVEL = 0.05
-- A bigger town refills faster (2026-12-28): every SHOPS_EVERY shops past the first SHOPS_FROM add
-- SHOPS_STEP a minute, up to SHOPS_MOST. SAME: how many of one kind count, so a field of the
-- cheapest shop isn't the way to do it.
TownFuel.SHOPS_FROM = 5
TownFuel.SHOPS_EVERY = 5
TownFuel.SHOPS_STEP = 0.1
TownFuel.SHOPS_MOST = 1
TownFuel.SHOPS_SAME = 3

local data: any = nil
-- The web game's data module: the one apply() was given, or (a client module that reads the rates
-- before apply ran, as in the emulator) Shared.Game.data, as Roblox finds it next to this module.
local function D(): any
	if data == nil then
		data = require((script :: any).Parent:WaitForChild("Game"):WaitForChild("data")) :: any
	end
	return data
end

-- The level of the town's best Gas Station (0 with none).
function TownFuel.gasLevel(s: any): number
	local best = 0
	for _, b in (s and s.buildings) or {} do
		if b.def == "gas" then
			best = math.max(best, D().buildingLevel(b))
		end
	end
	return best
end

-- The town's shops that count towards its refill: those that run jobs, up to SHOPS_SAME of a kind.
function TownFuel.shops(s: any): number
	local of: { [string]: number } = {}
	local n = 0
	for _, b in (s and s.buildings) or {} do
		local have = of[b.def] or 0
		if have < TownFuel.SHOPS_SAME then
			local d = D().buildingDef(b.def)
			if d and d.jobSeconds and (d.kind == "business" or d.kind == "parts") then
				of[b.def] = have + 1
				n += 1
			end
		end
	end
	return n
end

-- What `shops` shops add a minute.
function TownFuel.shopBonus(shops: number): number
	local steps = math.floor(math.max(0, shops - TownFuel.SHOPS_FROM) / TownFuel.SHOPS_EVERY)
	return math.min(TownFuel.SHOPS_MOST, steps * TownFuel.SHOPS_STEP)
end

-- Shops still to build for the next step (nil: it's all there).
function TownFuel.shopsToGo(shops: number): number?
	if TownFuel.shopBonus(shops) >= TownFuel.SHOPS_MOST then
		return nil
	end
	local over = shops - TownFuel.SHOPS_FROM
	return if over < 0 then TownFuel.SHOPS_EVERY - over else TownFuel.SHOPS_EVERY - over % TownFuel.SHOPS_EVERY
end

-- Fuel a minute for this town: the level's step plus the Gas Station's and the shops' shares.
function TownFuel.perMin(s: any): number
	return D().fuelPerMin(s.level or 1) + TownFuel.GAS_PER_LEVEL * TownFuel.gasLevel(s) + TownFuel.shopBonus(TownFuel.shops(s))
end

-- Seconds for one fuel to come back in this town.
-- (Whole milliseconds, so ten minutes at 1.4 a minute is 14 fuel, not 13.99.)
function TownFuel.regenSeconds(s: any): number
	return math.floor(60000 / TownFuel.perMin(s) + 0.5) / 1000
end

-- A rate for the screen: "1", "1.25", "1.3" (no trailing zeros).
function TownFuel.rateText(x: number): string
	local t = string.format("%.2f", x)
	t = string.gsub(t, "0+$", "")
	t = string.gsub(t, "%.$", "")
	return t
end

local applied = false
-- Changes the web game's data module in place. store: the server passes the store, so the
-- store's own fuel refill (tick, inside a player's turn) counts their Gas Station.
function TownFuel.apply(dataModule: any, store: any?)
	data = dataModule
	if applied then
		return
	end
	applied = true
	data.FUEL_RATE_STEPS = TownFuel.STEPS
	data.baseFuelCap = function(level)
		return TownFuel.CAP_BASE + TownFuel.CAP_PER_LEVEL * level
	end
	if store then
		data.fuelRegenSeconds = function(level)
			-- The store's tick asks with s.level of the town that is in the store this turn.
			local s = store.useGame.getState()
			if s and s.level == level and s.buildings then
				return TownFuel.regenSeconds(s)
			end
			return 60 / data.fuelPerMin(level)
		end
	end
end

-- For tests: takes the web numbers back.
function TownFuel._undo(saved: any)
	for k, v in saved do
		data[k] = v
	end
	applied = false
end

return TownFuel
