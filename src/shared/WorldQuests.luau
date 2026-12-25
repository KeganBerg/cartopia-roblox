--!strict
-- World quests (Roblox only): Daily and Weekly Goals that send players out to the shared world's
-- features (Lucky Roll, time trials, the stunt park, Car Soccer, the weekly boss, Golden Keys,
-- the hourly Hub events, taxi and courier shifts: plan approved 2026-12-23; fishing: plan approved
-- 2026-12-24, "Catch 5 fish" daily and "Catch a Rare or better" weekly; businesses: plan approved
-- 2026-12-25, "Earn 10,000 coins at your business" daily and "Do 3 supply runs" weekly). Kegan's pick (2026-12-09, "Mix them in, same pay"):
--
--   * Each day's 3 goals are 2 town goals (the web game's pool) + 1 world quest; each week's are
--     1 town goal + 2 world quests. Pay, chests and stars are the same as any goal
--     (Generous.QUEST_PAY). Ask Kegan before changing the list or the numbers.
--   * Progress is a stat in the town's save (s.stats), counted by the server as it happens
--     (server/init's questStat), so a goal works like the web's: stat now minus stat at the roll.
--   * The Golden Key quest is only drawn while a player has keys left to find
--     (stats.goldenKeysAll, kept in step by the server).
--
-- apply(data, store) is called from Generous.apply: it adds these to the web's task pools (so
-- taskDef/taskText/taskProgress find them) and wraps drawTasks to mix them in.

local WorldQuests = {}

export type Def = { id: string, icon: string, stat: string, text: string, n: (number) -> number, world: boolean, go: string }

local function fixed(v: number): (number) -> number
	return function()
		return v
	end
end

-- go: where the Goals menu's "Go" button sends you (client/Goals).
WorldQuests.DAILY = {
	{ id = "w_roll", icon = "🎰", stat = "luckyRolls", text = "Do # Lucky Rolls", n = fixed(25), world = true, go = "roll" },
	{ id = "w_trial", icon = "⏱", stat = "trialsDone", text = "Finish # time trials", n = fixed(2), world = true, go = "trial" },
	{ id = "w_stunt", icon = "🛹", stat = "bigStunts", text = "Land a 2,500+ stunt run", n = fixed(1), world = true, go = "stunt" },
	{ id = "w_soccer", icon = "⚽", stat = "soccerGoals", text = "Score # Car Soccer goals", n = fixed(2), world = true, go = "soccer" },
	{ id = "w_bossrace", icon = "👹", stat = "bossRaces", text = "Race the boss # times", n = fixed(2), world = true, go = "boss" },
	{ id = "w_taxi", icon = "🚕", stat = "taxiFares", text = "Finish # taxi fares", n = fixed(3), world = true, go = "taxi" },
	{ id = "w_courier", icon = "📦", stat = "deliveries", text = "Make # deliveries", n = fixed(3), world = true, go = "parcel" },
	{ id = "w_fish", icon = "🎣", stat = "fishCaught", text = "Catch # fish", n = fixed(5), world = true, go = "fishing" },
	{ id = "w_biz", icon = "💰", stat = "bizCoins", text = "Earn # coins at your business", n = fixed(10000), world = true, go = "business" },
} :: { Def }

WorldQuests.WEEKLY = {
	{ id = "w_roll", icon = "🎰", stat = "luckyRolls", text = "Do # Lucky Rolls", n = fixed(250), world = true, go = "roll" },
	{ id = "w_trial", icon = "⏱", stat = "trialsDone", text = "Finish # time trials", n = fixed(8), world = true, go = "trial" },
	{ id = "w_stunt", icon = "🛹", stat = "bigStunts", text = "Land # stunt runs of 2,500+", n = fixed(5), world = true, go = "stunt" },
	{ id = "w_soccer", icon = "⚽", stat = "soccerGoals", text = "Score # Car Soccer goals", n = fixed(15), world = true, go = "soccer" },
	{ id = "w_boss", icon = "👹", stat = "bossWins", text = "Beat the weekly boss", n = fixed(1), world = true, go = "boss" },
	{ id = "w_key", icon = "🔑", stat = "goldenKeys", text = "Find a Golden Key", n = fixed(1), world = true, go = "keys" },
	{ id = "w_events", icon = "🎉", stat = "hubEvents", text = "Join # hourly Hub events", n = fixed(2), world = true, go = "events" },
	{ id = "w_taxi", icon = "🚕", stat = "taxiFares", text = "Finish # taxi fares", n = fixed(15), world = true, go = "taxi" },
	{ id = "w_courier", icon = "📦", stat = "deliveries", text = "Make # deliveries", n = fixed(15), world = true, go = "parcel" },
	{ id = "w_fishrare", icon = "🎣", stat = "fishRare", text = "Catch a Rare or better fish", n = fixed(1), world = true, go = "fishing" },
	{ id = "w_supply", icon = "🚚", stat = "supplyRuns", text = "Do # supply runs", n = fixed(3), world = true, go = "business" },
} :: { Def }

-- How many of each period's goals are world quests (of data.TASKS_PER_PERIOD).
WorldQuests.SLOTS = { daily = 1, weekly = 2 }
-- A stunt run worth at least this counts for the stunt quests.
WorldQuests.BIG_STUNT = 2500
-- Golden Keys in the world (shared/GoldenKeys.TOTAL; set by apply's caller where it can be read).
WorldQuests.KEYS_TOTAL = 20
-- Bumped when the mix changes: a town whose quests were rolled before gets today's / this week's
-- goals drawn again (only where nothing has been claimed yet).
WorldQuests.VERSION = 1

-- The town being rolled for (set by the wrapped rolledQuests, read by the wrapped drawTasks).
local rolling: any = nil

function WorldQuests.isWorld(id: string?): boolean
	return type(id) == "string" and string.sub(id, 1, 2) == "w_"
end

function WorldQuests.def(id: string): Def?
	for _, list in { WorldQuests.DAILY, WorldQuests.WEEKLY } do
		for _, d in list do
			if d.id == id then
				return d
			end
		end
	end
	return nil
end

-- Whether a player can still do a quest (the key quest needs keys left to find; the business ones
-- a business: stats.bizOwned, kept in step by server/Business).
function WorldQuests.open(d: Def, s: any): boolean
	local stats = s and s.stats or {}
	if d.id == "w_key" then
		return (tonumber(stats.goldenKeysAll) or 0) < WorldQuests.KEYS_TOTAL
	elseif d.id == "w_biz" or d.id == "w_supply" then
		return (tonumber(stats.bizOwned) or 0) > 0
	end
	return true
end

local applied = false

function WorldQuests.apply(data: any, store: any)
	if applied then
		return
	end
	applied = true
	for _, d in WorldQuests.DAILY do
		table.insert(data.DAILY_TASKS, d)
	end
	for _, d in WorldQuests.WEEKLY do
		table.insert(data.WEEKLY_TASKS, d)
	end
	local webDraw = data.drawTasks
	data.drawTasks = function(pool: { any }, key: string, level: number, owned: any): { any }
		local period = if pool == data.DAILY_TASKS then "daily" elseif pool == data.WEEKLY_TASKS then "weekly" else nil
		if not period then
			return webDraw(pool, key, level, owned)
		end
		local town, world = {}, {}
		for _, t in pool do
			if t.world then
				if WorldQuests.open(t, rolling) then
					table.insert(world, t)
				end
			else
				table.insert(town, t)
			end
		end
		local per = data.TASKS_PER_PERIOD
		local nWorld = math.min(WorldQuests.SLOTS[period], #world)
		local out = {}
		for i, t in webDraw(town, key, level, owned) do
			if i <= per - nWorld then
				table.insert(out, t)
			end
		end
		-- The web's pool may have too few open town goals for a low level: world quests fill in.
		local want = per - #out
		for i, t in webDraw(world, key .. ":world", level, owned) do
			if i <= want then
				table.insert(out, t)
			end
		end
		return out
	end
	local webRolled = store.rolledQuests
	store.rolledQuests = function(s: any, now: number?): any
		rolling = s
		local ok, q = pcall(webRolled, s, now)
		rolling = nil
		if not ok then
			error(q, 0)
		end
		if q ~= nil then
			q = table.clone(q)
			q.wq = WorldQuests.VERSION
			return q
		end
		-- Quests rolled before world quests came: draw again what nothing's been claimed from yet.
		local old = s.quests
		if type(old) ~= "table" or old.wq == WorldQuests.VERSION then
			return nil
		end
		local owned = function(def: string): boolean
			for _, b in s.buildings or {} do
				if b.def == def then
					return true
				end
			end
			return false
		end
		rolling = s
		local fresh = table.clone(old)
		fresh.wq = WorldQuests.VERSION
		local ok2, err = pcall(function()
			if #(old.dayDone or {}) == 0 and not old.dayChest and type(old.day) == "string" and old.day ~= "" then
				fresh.daily = data.drawTasks(data.DAILY_TASKS, old.day, s.level, owned)
			end
			if #(old.weekDone or {}) == 0 and not old.weekChest and type(old.week) == "string" and old.week ~= "" then
				fresh.weekly = data.drawTasks(data.WEEKLY_TASKS, old.week, s.level, owned)
			end
		end)
		rolling = nil
		if not ok2 then
			error(err, 0)
		end
		return fresh
	end
end

return WorldQuests
