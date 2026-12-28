--!strict
-- The Daily Treasure Hunt (Roblox only; Kegan picked "Build it as planned", 2026-12-23). Every
-- day at midnight UTC a new treasure map: the same chest, buried in the same spot, for everyone.
-- The map shows the area (a circle on the world map) and the first clue; driving into the circle
-- gives the second clue; on foot, a golden glint and sparkles rise from the ground near the spot,
-- and holding E (DIG on phones) for 3 seconds digs the chest up. After 10 minutes inside the
-- circle without finding it, the map shows a smaller circle. One chest per player per day.
--
-- Plain arithmetic, so the tests, the server and the client share it: server/TreasureHunt keeps
-- each player's hunt record, checks digs and pays; client/TreasureHunt draws the glint, the dig
-- prompt and the chest; client/Panels/Hunt is the map. The dig spots are in shared/TreasureSpots
-- (worked out from the world by tools/treasure/spots.luau). Prizes were shown to Kegan before
-- going in: ask him before changing any number here.

local roblox: any = (getfenv(1) :: any).game
local function shared(name: string): any
	return if roblox
		then require(roblox:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name))
		else (require :: any)("./" .. name)
end

local Hunt = {}

Hunt.DAY = 86400
-- How near (flat studs) your feet must be to the spot to dig, and how far above or below it.
Hunt.REACH = 8
Hunt.BAND = 8
-- The glint shows within this many studs (on foot).
Hunt.GLINT = 40
-- Seconds to hold E / DIG.
Hunt.HOLD = 3
-- The map's circle round the area (studs across the ground), out in the land and in a city.
Hunt.AREA = 230
Hunt.AREA_CITY = 130
-- After HINT_AFTER seconds inside the circle without digging, a smaller circle.
Hunt.SMALL = 60
Hunt.HINT_AFTER = 600
-- A dig spot is clear of anything standing this far round it.
Hunt.CLEAR = 4

-- The chests (Kegan's approved table, 2026-12-23). chance: out of 100. gift: the Advent gift
-- shape (shared/Advent: coins "s" small / "b" big grow with level, bucks = gems, crate, potion,
-- rolls = Lucky Rolls), paid by the server like a Daily Reward.
export type Tier = { id: string, name: string, chance: number, gift: { [string]: any }, colors: { string } }
Hunt.TIERS = {
	{ id = "wooden", name = "Wooden Chest", chance = 60, gift = { coins = "s", rolls = 3 }, colors = { "#a0642f", "#6b3d1a" } },
	{ id = "silver", name = "Silver Chest", chance = 28, gift = { coins = "b", rolls = 5, bucks = 10 }, colors = { "#e6edf5", "#8c9aad" } },
	{ id = "gold", name = "Gold Chest", chance = 10, gift = { crate = "garage", potion = "lucky", bucks = 25 }, colors = { "#ffd54a", "#c98a12" } },
	{ id = "diamond", name = "Diamond Chest", chance = 2, gift = { crate = "gold", potion = "super", rolls = 10, bucks = 75 }, colors = { "#8ff3ff", "#3a7bff" } },
} :: { Tier }
-- Finding the chest this many days in a row (and every time the run reaches a multiple of it)
-- makes that day's chest at least Gold.
Hunt.STREAK = 7
-- Free crate sources (the prefix picks the crate: game/cups.ts freeCrateOf, shared/Generous:
-- "arcade:" Gold, anything else Garage).
Hunt.CRATE_SOURCE = { garage = "hunt", gold = "arcade:hunt" }

-- Once-ever prizes for chests found in all (Kegan's approved list, 2026-12-23).
Hunt.MILESTONES = {
	{ at = 7, title = "Treasure Hunter" },
	{ at = 25, aura = "golddust" },
	{ at = 50, car = "goldrush", title = "Master Hunter" },
}
Hunt.AURA_NAME = "Gold Dust"
Hunt.CAR_NAME = "Gold Rush"

-- The Hub's Today's Fastest Finders board: the quickest from first opening today's map to digging.
Hunt.BOARD = 10

-- Captain Ivy's stand (shared/TreasureStand builds it) on the meadow by the Hub's east road: its
-- middle, the way its front (-Z) is turned, and the ground it covers (deck, step, lanterns, sign),
-- kept clear of the meadow's things by shared/RoadClear.
Hunt.STAND = { x = 214, z = 74, yaw = 0, halfW = 11, halfD = 8.5 }
function Hunt.standCovers(x: number, z: number, margin: number?): boolean
	local s = Hunt.STAND
	local m = margin or 0
	local dx, dz = x - s.x, z - s.z
	local c, n = math.cos(s.yaw), math.sin(s.yaw)
	local a, b = dx * c - dz * n, dx * n + dz * c
	return math.abs(a) <= s.halfW + m and math.abs(b) <= s.halfD + m
end

-- ---- Days and spots -----------------------------------------------------------------------------

function Hunt.dayOf(seconds: number): number
	return math.floor(seconds / Hunt.DAY)
end

function Hunt.untilNext(seconds: number): number
	return Hunt.DAY - (math.floor(seconds) % Hunt.DAY)
end

local spotsCache: { any }? = nil
function Hunt.spots(): { any }
	if not spotsCache then
		spotsCache = shared("TreasureSpots")
	end
	return spotsCache :: { any }
end

-- A small hash (the same on every server and screen).
local function hash(a: number, b: number): number
	local n = bit32.bxor((a * 73856093) % 4294967296, (b * 19349663) % 4294967296)
	n = bit32.bxor(n, bit32.rshift(n, 13))
	n = (n * 1103515) % 4294967296
	n = bit32.bxor(n, bit32.rshift(n, 16))
	return n / 4294967296
end
Hunt.hash = hash

-- The spots in their daily order: one fixed shuffle (spots interleaved, so the same spot comes
-- back exactly every #spots days, never sooner).
local orderCache: { number }? = nil
function Hunt.order(): { number }
	if orderCache then
		return orderCache
	end
	local n = #Hunt.spots()
	local list = {}
	for i = 1, n do
		list[i] = i
	end
	for i = n, 2, -1 do
		local j = math.floor(hash(i, 2026) * i) + 1
		list[i], list[j] = list[j], list[i]
	end
	orderCache = list
	return list
end

-- Today's spot: { id, kind, x, y, z, clue1, clue2, ... }.
function Hunt.spotFor(day: number): any
	local order = Hunt.order()
	return Hunt.spots()[order[day % #order + 1]]
end

-- The map's circle round today's spot: its middle (x, z) and radius. Not centred on the spot (that
-- would give it away): the spot is somewhere inside, well in from the edge.
function Hunt.area(day: number, small: boolean?): (number, number, number)
	local s = Hunt.spotFor(day)
	local r = if small then Hunt.SMALL elseif s.city then Hunt.AREA_CITY else Hunt.AREA
	local a = hash(day, if small then 7 else 3) * math.pi * 2
	local d = r * (0.25 + 0.35 * hash(day, if small then 8 else 4))
	return s.x + math.cos(a) * d, s.z + math.sin(a) * d, r
end

-- Whether flat (x, z) is inside today's circle.
function Hunt.inArea(day: number, x: number, z: number, small: boolean?): boolean
	local cx, cz, r = Hunt.area(day, small)
	return (x - cx) ^ 2 + (z - cz) ^ 2 <= r * r
end

-- Whether feet at (x, y, z) are close enough to dig today's chest.
function Hunt.canDig(day: number, x: number, y: number, z: number): boolean
	local s = Hunt.spotFor(day)
	return (x - s.x) ^ 2 + (z - s.z) ^ 2 <= Hunt.REACH * Hunt.REACH and math.abs(y - s.y) <= Hunt.BAND
end

-- "north" (-z), "east" (+x)... the way (dx, dz) points (the world map's compass: north is -z).
function Hunt.compass(dx: number, dz: number): string
	local a = math.deg(math.atan2(dx, -dz)) % 360
	local names = { "north", "north-east", "east", "south-east", "south", "south-west", "west", "north-west" }
	return names[math.floor((a + 22.5) / 45) % 8 + 1]
end

-- ---- Chests -------------------------------------------------------------------------------------

function Hunt.tier(id: string): Tier?
	for _, t in Hunt.TIERS do
		if t.id == id then
			return t
		end
	end
	return nil
end

-- The chest for a roll r (0 <= r < 1) on a day the run of days in a row is `run`.
function Hunt.rollTier(r: number, run: number): Tier
	local at = r * 100
	local got = Hunt.TIERS[1]
	for _, t in Hunt.TIERS do
		if at < t.chance then
			got = t
			break
		end
		at -= t.chance
	end
	if run > 0 and run % Hunt.STREAK == 0 and (got.id == "wooden" or got.id == "silver") then
		got = Hunt.TIERS[3]
	end
	return got
end

-- Whether a day's chest is a streak chest (at least Gold).
function Hunt.streakDay(run: number): boolean
	return run > 0 and run % Hunt.STREAK == 0
end

-- ---- Each player's record ------------------------------------------------------------------------
-- { day (last day dug, -1 never), run (days in a row up to it), best, total (chests found),
--   ms (milestones paid, a bit each), open (the day the map was first opened), openAt (when, s) }
export type Record = { day: number, run: number, best: number, total: number, ms: number, open: number, openAt: number }

local function num(v: any, d: number): number
	return if type(v) == "number" and v == v then v else d
end

function Hunt.clean(raw: any): Record
	local t = if type(raw) == "table" then raw else {}
	return {
		day = math.floor(num(t.day, -1)),
		run = math.max(0, math.floor(num(t.run, 0))),
		best = math.max(0, math.floor(num(t.best, 0))),
		total = math.max(0, math.floor(num(t.total, 0))),
		ms = math.max(0, math.floor(num(t.ms, 0))),
		open = math.floor(num(t.open, -1)),
		openAt = num(t.openAt, 0),
	}
end

-- Whether today's chest is still to dig.
function Hunt.canToday(rec: Record, today: number): boolean
	return rec.day ~= today
end

-- The run of days in a row once today's chest is dug (nil if it already is).
function Hunt.nextRun(rec: Record, today: number): number?
	if rec.day == today then
		return nil
	end
	return if rec.day == today - 1 then rec.run + 1 else 1
end

-- The milestones a total reaches that aren't paid yet: indexes into MILESTONES, and the new bits.
function Hunt.newMilestones(rec: Record, total: number): ({ number }, number)
	local won, ms = {}, rec.ms
	for i, m in Hunt.MILESTONES do
		local bit = bit32.lshift(1, i - 1)
		if total >= m.at and bit32.band(ms, bit) == 0 then
			table.insert(won, i)
			ms = bit32.bor(ms, bit)
		end
	end
	return won, ms
end

-- The titles a record has won (for the head and the map card).
function Hunt.titlesOf(rec: Record): { string }
	local out = {}
	for _, m in Hunt.MILESTONES do
		if m.title and rec.total >= m.at then
			table.insert(out, m.title)
		end
	end
	return out
end

-- The player's attribute "Hunt": "day,run,best,total,open,openAt".
function Hunt.encode(rec: Record): string
	return `{rec.day},{rec.run},{rec.best},{rec.total},{rec.open},{math.floor(rec.openAt)}`
end

function Hunt.decode(text: any): Record?
	if type(text) ~= "string" then
		return nil
	end
	local p = string.split(text, ",")
	if #p < 6 then
		return nil
	end
	return Hunt.clean({ day = tonumber(p[1]), run = tonumber(p[2]), best = tonumber(p[3]), total = tonumber(p[4]), open = tonumber(p[5]), openAt = tonumber(p[6]) })
end

-- "1:05", "12:40", "1:02:03": a board time.
function Hunt.clock(seconds: number): string
	local s = math.max(0, math.floor(seconds))
	local h, m, sec = math.floor(s / 3600), math.floor(s / 60) % 60, s % 60
	if h > 0 then
		return string.format("%d:%02d:%02d", h, m, sec)
	end
	return string.format("%d:%02d", m, sec)
end

-- ---- Open ground (the spots tool and tests/treasurehunt) -----------------------------------------
-- Out in the land: inside the playable band, not on a road, in rock, water, a farm's yard, a
-- clearing (Funland, the cove, the star crater), a camp, by a tree, or near a secret's entrance.
-- inYard: a spot in a farm's own yard (its pieces are checked by farmClear).
local SECRET_CLEAR = 200
function Hunt.openGround(x: number, z: number, inYard: boolean?): boolean
	local Landscape = shared("Landscape")
	if not Landscape.inside(x, z) then
		return false
	end
	local m = math.max(math.abs(x), math.abs(z))
	if m < Landscape.INNER + 80 or m > Landscape.REACH - 70 then
		return false
	end
	if Landscape.inRock(x, z, 10) or Landscape.clearing(x, z, 30) or Landscape.underBridge(x, z) or Landscape.cityDistance(x, z) < 80 then
		return false
	end
	local s = Landscape.sample(x, z)
	if s.road < 24 or s.lake < 1.15 then
		return false
	end
	if not inYard then
		if not shared("CampQuests").wildClear(x, z, Hunt.CLEAR) then
			return false
		end
	end
	if not Hunt.secretClear(x, z) then
		return false
	end
	if Landscape.camp(x, z) < 12 then
		return false
	end
	return true
end

-- Never by a secret's way in (so a hunt doesn't give a secret away): every spot, in the country
-- or in a city.
function Hunt.secretClear(x: number, z: number): boolean
	local Places = shared("Places")
	for _, sec in Places.SECRETS do
		-- (One far underground isn't given away by a chest up top, nor one that stands in plain sight
		-- at a camp the maps already show.)
		if sec.deep or sec.plain then
			continue
		end
		local ok, spot = pcall(Places.secretSpot, sec.id)
		if ok and spot and (spot.x - x) ^ 2 + (spot.z - z) ^ 2 < SECRET_CLEAR * SECRET_CLEAR then
			return false
		end
	end
	return true
end

-- Whether (u, v) in a farm's yard is clear of everything standing there.
function Hunt.farmClear(f: any, u: number, v: number): boolean
	local Landscape = shared("Landscape")
	local FarmProps = shared("FarmProps")
	for _, p in FarmProps.pieces(f.kind, f.seed, nil) do
		if p.y - p.h / 2 < 5 and p.y + p.h / 2 > 0.3 then
			local ry = p.ry or 0
			local c, s = math.cos(ry), math.sin(ry)
			local du, dv = u - p.u, v - p.v
			local a, b = du * c - dv * s, du * s + dv * c
			if math.abs(a) < p.w / 2 + Hunt.CLEAR and math.abs(b) < p.d / 2 + Hunt.CLEAR then
				return false
			end
		end
	end
	-- Inside the yard itself (its level ground), not out in the drive or the field.
	local x, z = f.x + f.ax * u + f.ox * v, f.z + f.az * u + f.oz * v
	local s = Landscape.sample(x, z)
	return (s.yard or 1000) <= 0 and s.road > 26
end

-- Whether (x, z) on the meadow round the Hub is open: on the meadow, off roads, paths and
-- every fun spot's own ground.
function Hunt.meadowClear(x: number, z: number): boolean
	local MeadowLand = shared("MeadowLand")
	if not MeadowLand.open(x, z, 12) then
		return false
	end
	if MeadowLand.pathDistance(x, z, 40) < MeadowLand.PATH_HALF + 6 then
		return false
	end
	-- Off the Hub's square (half 160) and its dressing.
	if math.max(math.abs(x), math.abs(z)) < 190 then
		return false
	end
	for _, s in MeadowLand.SPOTS do
		local r = if s.kind == "pond" then MeadowLand.POND_R + 3 elseif s.kind == "fire" then MeadowLand.FIRE_R + 3 else 0
		if r > 0 and (s.x - x) ^ 2 + (s.z - z) ^ 2 < r * r then
			return false
		end
		if s.kind == "hill" then
			-- Its whole run, top to run-out, 30 across.
			local dx, dz = x - s.x, z - s.z
			local a = dx * s.fx + dz * s.fz
			local b = dx * s.fz - dz * s.fx
			if a > -50 and a < 132 and math.abs(b) < 30 then
				return false
			end
		end
	end
	return true
end

return Hunt
