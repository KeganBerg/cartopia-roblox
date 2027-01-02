--!strict
-- How a town's own roads age, and repaving them (Kegan, 2027-01-02). A stretch that's just been laid is
-- clean; after a few days its paint is a little worn; and about one stretch in three, each in its own
-- time, gets a crack, a patch or the like, which its owner can have repaved for free. It's only ever a
-- look: worn roads slow nobody down and cost nobody anything.
--
-- What's kept of a player (server/RoadCare, in a store of its own, never in the town's save):
--   since   the day the count began: every stretch not named in `laid` is from then
--   laid    "x,z" -> the day that stretch was laid, or its minus when it was repaved
-- Days are whole days since 1970 (UTC). Plain Luau, so tests/roadcare can run it.

local RoadCare = {}

export type Record = { since: number, laid: { [string]: number } }

-- How a stretch looks: just repaved (black, its paint bright), clean, used, worn.
RoadCare.FRESH, RoadCare.CLEAN, RoadCare.USED, RoadCare.WORN = 0, 1, 2, 3

RoadCare.FRESH_DAYS = 2 -- stays black
RoadCare.CLEAN_DAYS = 3 -- till the paint starts to wear
RoadCare.SOONEST, RoadCare.LATEST = 5, 20 -- days till a stretch that's going to crack does
RoadCare.SHARE = 1 / 3 -- of stretches ever crack (repaving one draws again)
-- A town that was there before this was: its roads count as this old.
RoadCare.OLD = 60
-- And one that's only starting out counts from today.
RoadCare.NEW_LEVEL = 5

function RoadCare.day(seconds: number): number
	return math.floor(seconds / 86400)
end

local function hash(a: number, b: number, c: number): number
	local n = bit32.bxor((a * 73856093) % 4294967296, (b * 19349663) % 4294967296, (c * 83492791) % 4294967296)
	n = bit32.bxor(n, bit32.rshift(n, 13))
	n = (n * 1103515 + 12345) % 4294967296
	n = bit32.bxor(n, bit32.rshift(n, 16))
	return n % 65536 / 65536
end

local function tileOf(key: string): (number?, number?)
	local x, z = string.match(key, "^(%-?%d+),(%-?%d+)$")
	return tonumber(x), tonumber(z)
end

function RoadCare.start(level: number, today: number): Record
	return { since = if level < RoadCare.NEW_LEVEL then today else today - RoadCare.OLD, laid = {} }
end

-- What came out of the store, made safe; nil when it's nothing of ours.
function RoadCare.clean(raw: any, today: number): Record?
	if type(raw) ~= "table" or type(raw.since) ~= "number" or raw.since ~= raw.since then
		return nil
	end
	local laid, n = {}, 0
	if type(raw.laid) == "table" then
		for k, v in raw.laid do
			if type(k) == "string" and tileOf(k) and type(v) == "number" and v == v and n < 4000 then
				n += 1
				local day = math.min(math.floor(math.abs(v)), today)
				laid[k] = if v < 0 then -day else day
			end
		end
	end
	return { since = math.min(math.floor(raw.since), today), laid = laid }
end

-- How a stretch looks today, and a number that stays with this laying of it (which crack it gets).
function RoadCare.look(r: Record?, key: string, today: number): (number, number)
	local x, z = tileOf(key)
	if not r or not x or not z then
		return RoadCare.USED, 0
	end
	local at = r.laid[key] or r.since
	local day = math.abs(at)
	local age = today - day
	local seed = day % 997
	if at < 0 and age < RoadCare.FRESH_DAYS then
		return RoadCare.FRESH, seed
	elseif age < RoadCare.CLEAN_DAYS then
		return RoadCare.CLEAN, seed
	end
	local cracks = hash(x, z, day) < RoadCare.SHARE
	if cracks and age >= RoadCare.SOONEST + hash(z, x, day + 7) * (RoadCare.LATEST - RoadCare.SOONEST) then
		return RoadCare.WORN, seed
	end
	return RoadCare.USED, seed
end

-- The town's roads are these now; `before` is what they were (nil: nothing known yet). Stretches laid
-- since are from today, and ones taken up are forgotten. Whether anything changed.
function RoadCare.sync(r: Record, roads: { string }, before: { [string]: boolean }?, today: number): (boolean, { [string]: boolean })
	local now: { [string]: boolean } = {}
	local changed = false
	for _, k in roads do
		now[k] = true
		if before and not before[k] then
			r.laid[k] = today
			changed = true
		end
	end
	for k in r.laid do
		if not now[k] then
			r.laid[k] = nil
			changed = true
		end
	end
	return changed, now
end

-- Repaves every worn stretch of `roads`, or only `key`. Which were.
function RoadCare.repave(r: Record, roads: { string }, key: string?, today: number): { string }
	local done = {}
	for _, k in roads do
		if (not key or k == key) and RoadCare.look(r, k, today) == RoadCare.WORN then
			r.laid[k] = -today
			table.insert(done, k)
		end
	end
	return done
end

return RoadCare
