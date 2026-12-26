--!strict
-- Votes for Sparkplug Customs builds (Kegan approved the plan 2026-12-25): the rules, shared by the
-- server (server/BuildVotes) and the tests.
--
-- A build's votes are the ❤ it gets at the Hub Car Meet and the 🔥 it gets at Car of the Night,
-- counted per week (Monday to Monday, UTC).
--   Build Wall          the three builds with the most votes this week on the server, on the lit
--                       turntables at Sparkplug Customs.
--   Build of the Week   the build with the most votes over last week across every server (at least
--                       MIN votes), on the podium outside every Sparkplug Customs all this week.

local BuildVotes = {}

BuildVotes.STORE = "BuildVotes_v1"
BuildVotes.MIN = 5 -- votes a build needs to be Build of the Week
BuildVotes.WALL = 3 -- turntables on the Build Wall
BuildVotes.KEEP = 100 -- builds kept in a week's record (the most voted)
local WEEK = 7 * 24 * 3600
local MONDAY = 4 * 24 * 3600 -- 1 Jan 1970 was a Thursday

-- The week (a whole number) a time falls in; weeks start Monday 00:00 UTC.
function BuildVotes.week(t: number): number
	return math.floor((t - MONDAY) / WEEK)
end

-- When week w ends (and the next one starts), as a time.
function BuildVotes.weekEnds(w: number): number
	return (w + 1) * WEEK + MONDAY
end

export type Entry = { n: number, owner: number, by: string, build: any? }

-- A week's builds, most votes first (ties: the lower car number, the older build, first).
-- Returns { { model, n, owner, by, build } }.
function BuildVotes.rank(cars: { [string]: Entry }): { any }
	local rows = {}
	for model, e in cars do
		if type(e) == "table" and type(e.n) == "number" and e.n > 0 then
			table.insert(rows, { model = model, n = e.n, owner = e.owner, by = e.by, build = e.build })
		end
	end
	table.sort(rows, function(a, b)
		if a.n ~= b.n then
			return a.n > b.n
		end
		local sa = tonumber(string.match(a.model, "%d+")) or 0
		local sb = tonumber(string.match(b.model, "%d+")) or 0
		return sa < sb
	end)
	return rows
end

-- Adds `n` votes for build `model` (owned by `owner`, called `by`) to a week's record (the
-- DataStore's, or a server's own), keeping only the KEEP most voted. Returns the record.
function BuildVotes.add(rec: any, model: string, n: number, owner: number, by: string, build: any?): any
	rec = if type(rec) == "table" then rec else {}
	rec.cars = if type(rec.cars) == "table" then rec.cars else {}
	local e = rec.cars[model]
	if type(e) ~= "table" then
		e = { n = 0, owner = owner, by = by }
		rec.cars[model] = e
	end
	e.n = (tonumber(e.n) or 0) + n
	e.owner, e.by = owner, by
	if build ~= nil then
		e.build = build
	end
	local count = 0
	for _ in rec.cars do
		count += 1
	end
	if count > BuildVotes.KEEP then
		local rows = BuildVotes.rank(rec.cars)
		local keep: { [string]: Entry } = {}
		for i = 1, BuildVotes.KEEP do
			local r = rows[i]
			if r then
				keep[r.model] = rec.cars[r.model]
			end
		end
		rec.cars = keep
	end
	return rec
end

-- Build of the Week from last week's record: its top build if it has MIN votes, else nil.
function BuildVotes.winner(rec: any): any?
	if type(rec) ~= "table" or type(rec.cars) ~= "table" then
		return nil
	end
	local top = BuildVotes.rank(rec.cars)[1]
	if top and top.n >= BuildVotes.MIN and type(top.build) == "table" then
		return top
	end
	return nil
end

return BuildVotes
