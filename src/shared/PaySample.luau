--!strict
-- What players really earn, by level (server/PayStats keeps it): counting one change to a town,
-- and adding a server's counts to the day's. Plain Luau, so tests/paysample can run it. No names or
-- ids: only levels, seconds and coins.

local PaySample = {}

-- What's kept for each level: seconds in the game there and how many of them were busy (something
-- paid in the BUSY seconds before), the coins earned by town jobs, races and everything else
-- (businesses, taxi, heists, goals, gifts, sold cars), how many went on something, and jobs done.
PaySample.FIELDS = { "seconds", "busy", "jobs", "races", "other", "spent", "done" }
PaySample.BUSY = 180
PaySample.MAX = 1e12 -- a sum never goes past this, whatever a town says

export type Row = { [string]: number }
export type Rows = { [string]: Row } -- by "L<level>"

local function num(v: any): number
	return if type(v) == "number" and v == v and math.abs(v) < math.huge then v else 0
end

function PaySample.key(level: any): string?
	local n = math.floor(num(level))
	return if n >= 1 and n <= 1000 then `L{n}` else nil
end

-- Adds to a level's row.
function PaySample.put(rows: Rows, key: string, field: string, amount: number)
	local row = rows[key]
	if not row then
		row = {}
		rows[key] = row
	end
	row[field] = math.clamp((row[field] or 0) + amount, 0, PaySample.MAX)
end

-- One change to a town (its state before and after). True if it earned anything. What a level up's
-- own action paid counts for the level it was earned at.
function PaySample.change(rows: Rows, before: any, after: any): boolean
	local key = PaySample.key(before.level)
	local b, a = before.stats, after.stats
	if not key or type(b) ~= "table" or type(a) ~= "table" then
		return false
	end
	local delta = num(after.coins) - num(before.coins)
	local earned = math.max(0, num(a.coinsEarned) - num(b.coinsEarned))
	if delta == 0 and earned == 0 then
		return false
	end
	local done = math.max(0, num(a.jobs) - num(b.jobs))
	if done > 0 then
		PaySample.put(rows, key, "done", done)
	end
	if earned > 0 then
		local kind = if done > 0 then "jobs" elseif num(a.races) > num(b.races) then "races" else "other"
		PaySample.put(rows, key, kind, earned)
	end
	-- (Coins that came or went without being counted as earned.)
	local rest = delta - earned
	if rest > 0 then
		PaySample.put(rows, key, "other", rest)
	elseif rest < 0 then
		PaySample.put(rows, key, "spent", -rest)
	end
	return earned > 0 or rest > 0
end

-- The day's rows with a server's added (old may be nil or malformed).
function PaySample.merge(old: any, rows: Rows): Rows
	local out: Rows = {}
	for _, from in { old, rows } :: { any } do
		if type(from) == "table" then
			for key, row in from do
				if type(key) == "string" and string.match(key, "^L%d+$") and type(row) == "table" then
					for _, f in PaySample.FIELDS do
						local v = num(row[f])
						if v > 0 then
							PaySample.put(out, key, f, math.floor(v + 0.5))
						end
					end
				end
			end
		end
	end
	return out
end

-- Coins an hour of busy play at a level's row, or nil with too little of it to say.
function PaySample.hourly(row: any, field: string?): number?
	local busy = if type(row) == "table" then num(row.busy) else 0
	if busy < 600 then
		return nil
	end
	local coins = if field then num(row[field]) else num(row.jobs) + num(row.races) + num(row.other)
	return coins / busy * 3600
end

-- The DataStore key for a day ("2026-12-28", UTC).
function PaySample.day(unix: number): string
	return os.date("!%Y-%m-%d", unix) :: string
end

return PaySample
