--!strict
-- A crew's headquarters on Crew Row in Velora (Kegan's pick, 2027-01-02, "Yes, build all of it").
-- The crew fills one shared fund, its Leader or a Co-Leader opens the next level with it, and every
-- level adds rooms, show car spaces and furniture.
--
-- Prices, prizes and counts are Kegan's: ask before changing any. Plain arithmetic on a saved
-- headquarters, so the server (server/CrewHQ) and the tests share the rules.
--
-- A saved headquarters (its own store, never in a town's save):
--   v        the shape of this record (CrewHQ.VERSION)
--   level    0 (not open yet) to 4
--   fund     coins in the crew's fund
--   xp       the crew's level grows with it (shared/CrewLevels): every bonus below adds some
--   gave     { [user id] = { t = all they've chipped in, ["1"].. = towards that level } }
--   ids      the last chip-ins' ids, newest last, so one that's tried again isn't counted twice
--   bonus    { ["goal:<week>"] | ["war:<week>"] | ["m1:<week>"] to m3 and "all" (missions), "top" (Top HQs) = true }: what the game has already added
--   cars     { [user id] = { car = the car's look, uid, name, at } }: the members' show cars
--   done     { goal, war, heist }: how many of each since the headquarters opened (its trophies)
--   items    { [furniture id] = how many the crew owns }, decor = where they stand (shared/CrewDecor)
--   photo    the crew photo over the door: { at, who = { { id, name, a?, t? } }, cars = { car look } }
--   door     "open" (default: anyone may look round) or "crew"

local roblox: any = (getfenv(1) :: any).game
local Shared: any = if roblox then roblox:GetService("ReplicatedStorage"):WaitForChild("Shared") else nil
local Levels = (if Shared then require(Shared:WaitForChild("CrewLevels")) else (require :: any)("./CrewLevels")) :: any

local CrewHQ = {}

CrewHQ.VERSION = 1

export type Level = {
	id: string,
	name: string,
	cost: number, -- coins out of the fund
	cars: number, -- show car spaces
	items: number, -- furniture pieces at most
	min: number, -- coins a member chips in towards it for its prize
	gems: number, -- the prize, once ever for each player
	title: string?,
	car: string?,
	adds: string, -- what opens with it, as the menu says it
}

CrewHQ.LEVELS = {
	{ id = "garage", name = "GARAGE", cost = 50000, cars = 6, items = 60, min = 5000, gems = 100, adds = "Show cars and the crew wall" },
	{ id = "workshop", name = "WORKSHOP", cost = 250000, cars = 10, items = 100, min = 10000, gems = 250, title = "House Crew", adds = "Heist table and war screen" },
	{ id = "clubhouse", name = "CLUBHOUSE", cost = 1000000, cars = 15, items = 160, min = 25000, gems = 750, adds = "Lounge and trophy hall" },
	{ id = "rooftop", name = "ROOFTOP", cost = 3000000, cars = 20, items = 250, min = 50000, gems = 2000, title = "Crew Legend", car = "flagship", adds = "Hot tub, fire pit and crew flag" },
} :: { Level }

-- What the game adds to the fund for each weekly goal reached and each crew war won.
CrewHQ.BONUS = 25000
-- Top HQs: what the week's three best liked get in their funds (server/TopHQs).
CrewHQ.TOP = { 50000, 30000, 15000 }
-- Hanging out: this many crewmates in their headquarters together for this long, once a day each.
CrewHQ.HANG = { mates = 3, secs = 300, coins = 5000, gems = 25 }
-- The amounts the CHIP IN card offers.
CrewHQ.CHIPS = { 1000, 5000, 25000, 100000 }
-- The crew photo: seconds from the button to the flash, before another can be taken, and how many
-- people and cars fit in it.
CrewHQ.PHOTO = { count = 5, again = 30, who = 8, cars = 2 }
-- How many chip-ins' ids are remembered.
CrewHQ.IDS = 40

function CrewHQ.new(): any
	return { v = CrewHQ.VERSION, level = 0, fund = 0, gave = {}, ids = {}, bonus = {}, cars = {}, done = { goal = 0, war = 0, heist = 0 }, items = {}, decor = {}, door = "open" }
end

local function whole(v: any): number
	return if type(v) == "number" and v == v and v > 0 and v < math.huge then math.floor(v) else 0
end

-- A saved headquarters as read from the store, with anything missing filled in. What this version
-- doesn't know stays in the table, so an older server never wipes a newer one's things.
function CrewHQ.load(saved: any): any
	local hq = if type(saved) == "table" then saved else CrewHQ.new()
	hq.v = math.max(whole(hq.v), 1)
	hq.level = math.min(whole(hq.level), #CrewHQ.LEVELS)
	hq.fund = whole(hq.fund)
	hq.xp = whole(hq.xp)
	for _, k in { "gave", "ids", "bonus", "cars", "done", "items", "decor" } do
		if type(hq[k]) ~= "table" then
			hq[k] = {}
		end
	end
	for _, k in { "goal", "war", "heist" } do
		hq.done[k] = whole(hq.done[k])
	end
	if hq.door ~= "crew" then
		hq.door = "open"
	end
	if type(hq.photo) ~= "table" or type(hq.photo.who) ~= "table" then
		hq.photo = nil
	end
	return hq
end

-- The next level to open, or nil when they're all open.
function CrewHQ.next(hq: any): Level?
	return CrewHQ.LEVELS[hq.level + 1]
end

-- Who may open levels, decorate and set the door and the sign.
function CrewHQ.officer(role: any): boolean
	return role == "leader" or role == "co_leader"
end

-- Puts a member's coins in the fund. False when this very chip-in is in already.
function CrewHQ.chip(hq: any, userId: number, amount: number, id: string): boolean
	if table.find(hq.ids, id) then
		return false
	end
	local key = tostring(userId)
	local g = hq.gave[key] or { t = 0 }
	g.t = whole(g.t) + amount
	-- Towards the level being saved for (past the last one it's for furniture).
	if CrewHQ.next(hq) then
		local k = tostring(hq.level + 1)
		g[k] = whole(g[k]) + amount
	end
	hq.gave[key] = g
	hq.fund += amount
	table.insert(hq.ids, id)
	while #hq.ids > CrewHQ.IDS do
		table.remove(hq.ids, 1)
	end
	return true
end

-- A gem piece a member gives the crew, into its storage. False when this very present is in already.
function CrewHQ.give(hq: any, item: string, id: string): boolean
	if table.find(hq.ids, id) then
		return false
	end
	hq.items[item] = whole(hq.items[item]) + 1
	table.insert(hq.ids, id)
	while #hq.ids > CrewHQ.IDS do
		table.remove(hq.ids, 1)
	end
	return true
end

-- Adds the game's bonus for a goal or a war, once for each. keep: the weeks whose keys are still
-- worth remembering (this one and the last). False when it's in already.
function CrewHQ.addBonus(hq: any, kind: string, week: string, keep: { string }, coins: number?): boolean
	local key = `{kind}:{week}`
	if hq.bonus[key] then
		return false
	end
	local kept: { [string]: boolean } = {}
	for k in hq.bonus do
		local wk = string.match(k, "([^:]+)$")
		if wk and table.find(keep, wk) then
			kept[k] = true
		end
	end
	kept[key] = true
	hq.bonus = kept
	if kind == "goal" or kind == "war" then
		hq.done[kind] += 1
	end
	hq.fund += coins or CrewHQ.BONUS
	hq.xp = whole(hq.xp) + Levels.worth(kind)
	return true
end

-- Opens the next level with the fund: the level, or nil and why not.
function CrewHQ.open(hq: any): (Level?, string?)
	local up = CrewHQ.next(hq)
	if not up then
		return nil, "hq top"
	end
	if hq.fund < up.cost then
		return nil, "hq fund"
	end
	hq.fund -= up.cost
	hq.level += 1
	return up, nil
end

-- The levels whose prize a member has earned here and never had ({ 1, 2 }). got: the prizes the
-- player has had in any crew ({ ["1"] = true }), saved with their town.
function CrewHQ.due(hq: any, userId: number, got: any): { number }
	local g = hq.gave[tostring(userId)]
	local out = {}
	if not g then
		return out
	end
	for n = 1, hq.level do
		local k = tostring(n)
		if whole(g[k]) >= CrewHQ.LEVELS[n].min and not (type(got) == "table" and got[k]) then
			table.insert(out, n)
		end
	end
	return out
end

-- A crew photo. there: { { id, name, x, a?, t? } } who's standing for it; parked: the show cars
-- ({ { id, car } }): those of the people in it first. Nil when there's nobody.
function CrewHQ.photo(there: { any }, parked: { any }, now: number): any?
	if #there == 0 then
		return nil
	end
	local P = CrewHQ.PHOTO
	local list = table.clone(there)
	table.sort(list, function(a, b)
		return if a.x ~= b.x then a.x < b.x else a.id < b.id
	end)
	local who, inIt = {}, {}
	for i = 1, math.min(#list, P.who) do
		local w = list[i]
		who[i] = { id = w.id, name = w.name, a = w.a, t = w.t }
		inIt[w.id] = true
	end
	local cars = {}
	for _, theirs in { true, false } do
		for _, c in parked do
			if #cars < P.cars and (inIt[c.id] == true) == theirs then
				table.insert(cars, c.car)
			end
		end
	end
	return { at = now, who = who, cars = cars }
end

-- Show car spaces open at the headquarters' level.
function CrewHQ.spaces(hq: any): number
	local l = CrewHQ.LEVELS[hq.level]
	return if l then l.cars else 0
end

-- Furniture that may stand there at its level.
function CrewHQ.room(hq: any): number
	local l = CrewHQ.LEVELS[hq.level]
	return if l then l.items else 0
end

-- The show cars in the order they stand: first come, first parked, members only.
function CrewHQ.parked(hq: any, members: { [string]: any }): { any }
	local out = {}
	for key, c in hq.cars do
		if members[key] and type(c) == "table" then
			table.insert(out, { id = tonumber(key), key = key, car = c.car, uid = c.uid, name = members[key].name or c.name, at = c.at or 0 })
		end
	end
	table.sort(out, function(a, b)
		if a.at ~= b.at then
			return a.at < b.at
		end
		return a.key < b.key
	end)
	for i = #out, CrewHQ.spaces(hq) + 1, -1 do
		out[i] = nil
	end
	return out
end

return CrewHQ
