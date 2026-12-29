--!strict
-- Gem Rush, the weekly score run through one of Canary Deep's galleries (shared/MineTrack), for whoever
-- has ridden out of the mine: loose gems along every track, a streak that makes each worth up to five
-- times as much, a new gallery and new gems every Monday, the same for everyone. The rules only, plain
-- arithmetic: client/GemRush draws and rides it, server/GemRush counts it again and pays.
--
-- A run is kept as what became of each gem in turn, track by track: "1" got, "0" missed. A miss takes
-- the streak down a step, a crash ends it. What was passed is passed, even after a crash, and once
-- you've taken one track of a fork the other's gems are gone, so the best score is one clean ride.

local function shared(name: string): any
	local env = (getfenv(1) :: any)
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end
local Track = shared("MineTrack")

local Rush = {}

Rush.NAME = "Gem Rush"
Rush.TITLE = "Gem Rush Champion"
-- Kegan's approved prizes (2026-12-28, "Build it as planned"), each once a week.
Rush.PAY = { { coins = 5000, gems = 0 }, { coins = 10000, gems = 0 }, { coins = 20000, gems = 100 } }
Rush.MEDALS = { "Bronze", "Silver", "Gold" }
Rush.HUES = { "#d08a4e", "#cfd8e2", "#ffcf3a" }

Rush.WORTH = { low = 10, high = 25, big = 100 }
Rush.STEP = 8 -- gems in a row for each step of the streak
Rush.TIMES = 5
Rush.REACH = 1.4 -- how high the cart has to hop for a gem in the air (and under it, for one on the rails)
Rush.HIGH = 5.4 -- how far over the rails one in the air hangs, and one on them
Rush.LOW = 2.2

-- ---- The week -------------------------------------------------------------------------------------------

local MONDAY, WEEK = 345600, 604800 -- the first Monday of all, 00:00 UTC
function Rush.week(unix: number): number
	return math.floor((unix - MONDAY) / WEEK)
end
function Rush.left(unix: number): number
	return WEEK - (unix - MONDAY) % WEEK
end
local ORDER = { "violet", "mill", "sump", "black" }
-- (Each of the four once in any four weeks, never one twice running.)
function Rush.gallery(week: number): string
	local turn = week % 8
	return if turn < 4 then ORDER[turn + 1] else ORDER[({ 3, 2, 1, 4 })[turn - 3]]
end

local function roll(seed: number): () -> number
	local x = math.floor(math.abs(seed)) % 2147483646 + 1
	return function(): number
		x = x * 48271 % 2147483647
		return x / 2147483647
	end
end

-- ---- Where the gems lie ------------------------------------------------------------------------------------

export type Gem = { s: number, k: string }
export type Layout = { week: number, gallery: string, g: any, gems: { [string]: { Gem } }, best: number, goals: { number }, many: number }

local ARC = { -4.6, 0, 4.6 } -- the three over a hop, about its middle
local CLEAR = 20 -- nothing on the rails this near a hop's middle

local function lay(e: any, r: () -> number, first: boolean): { Gem }
	local hops: { { s: number, gap: boolean } } = {}
	local shut: { { number } } = {} -- where nobody should have to hop
	-- (Setting off, before they've looked round: none to hop for.)
	if first then
		table.insert(shut, { 0, 62 })
	end
	for _, q in e.things do
		if q.k == "gap" then
			table.insert(hops, { s = (q.s + q.e) / 2, gap = true })
		elseif q.k == "hammer" or q.k == "wheel" then
			table.insert(shut, { q.s - 27, q.s + 27 })
		elseif q.k == "bend" then
			table.insert(shut, { q.s - 24, q.e + 12 })
		end
	end
	local function room(s: number, apart: number): boolean
		for _, h in hops do
			if math.abs(h.s - s) < apart then
				return false
			end
		end
		for _, q in shut do
			if s > q[1] and s < q[2] then
				return false
			end
		end
		return true
	end
	if e.stop ~= "fall" then
		local s = 32 + r() * 10
		while s < e.len - 26 do
			if room(s, 48) and r() < 0.75 then
				table.insert(hops, { s = s, gap = false })
				s += 48 + r() * 26
			else
				s += 9
			end
		end
	end
	local out: { Gem } = {}
	-- (One big one a track, over a hop that isn't a gap already.)
	local open = {}
	for i, h in hops do
		if not h.gap then
			table.insert(open, i)
		end
	end
	local big = if #open > 0 then open[math.floor(r() * #open) + 1] else 0
	for i, h in hops do
		for j, d in ARC do
			table.insert(out, { s = h.s + d, k = if i == big and j == 2 then "big" else "high" })
		end
	end
	-- (A short track starts sooner: Blackdamp has one of 36 studs.)
	local s = if e.len < 60 then 12 else 18 + r() * 4
	while s < e.len - 9 do
		for _ = 1, 4 + math.floor(r() * 3) do
			local free = s < e.len - 9
			for _, h in hops do
				free = free and math.abs(h.s - s) > CLEAR
			end
			if free then
				table.insert(out, { s = s, k = "low" })
			end
			s += 6.5
		end
		s += 8 + r() * 8
	end
	table.sort(out, function(a, b)
		return a.s < b.s
	end)
	return out
end

-- ---- Counting ------------------------------------------------------------------------------------------------

export type Run = {
	l: Layout, on: string, -- the track it's on
	past: { [string]: number }, -- how many of each track's gems are behind it
	got: { [string]: { [number]: boolean } },
	score: number, streak: number, taken: number, top: number, crashes: number,
}
function Rush.run(l: Layout): Run
	return { l = l, on = l.g.first, past = {}, got = {}, score = 0, streak = 0, taken = 0, top = 1, crashes = 0 }
end
function Rush.times(streak: number): number
	return math.min(Rush.TIMES, 1 + math.floor(streak / Rush.STEP))
end
-- The next gem of a track: got or missed. What it was worth.
function Rush.count(run: Run, edge: string, got: boolean): number
	local i = (run.past[edge] or 0) + 1
	local gem = run.l.gems[edge][i]
	if not gem then
		return 0
	end
	run.past[edge] = i
	if not got then
		run.streak = math.max(0, (Rush.times(run.streak) - 2) * Rush.STEP)
		return 0
	end
	local mine = run.got[edge] or {}
	run.got[edge] = mine
	mine[i] = true
	-- (The gem that takes the streak up a step is worth it already.)
	run.streak += 1
	run.taken += 1
	local times = Rush.times(run.streak)
	run.top = math.max(run.top, times)
	local worth = Rush.WORTH[gem.k] * times
	run.score += worth
	return worth
end
function Rush.crash(run: Run)
	run.streak = 0
	run.crashes += 1
end
-- Onto a track: past its fork, the other way's gems are gone (a dead end can still be backed out of).
function Rush.onto(run: Run, edge: string): string?
	run.on = edge
	local e = run.l.g.edges[edge]
	local from = if e.from then run.l.g.edges[e.from] else nil
	if e.stop == "dead" or e.stop == "fall" or not from or not from.L then
		return nil
	end
	local other = if from.L == edge then from.R else from.L
	if (run.past[other] or 0) >= #run.l.gems[other] then
		return nil
	end
	run.past[other] = #run.l.gems[other]
	return other
end

export type Took = { edge: string, i: number, got: boolean, worth: number, gem: Gem }
-- What the cart passed between two looks at the ride (shared/MineTrack): `edge`, `s` as it was before.
function Rush.pass(run: Run, ride: any, edge: string, s: number): { Took }
	local out: { Took } = {}
	if ride.mode == "winch" then
		return out
	end
	local function along(name: string, to: number)
		local gems = run.l.gems[name]
		while true do
			local i = (run.past[name] or 0) + 1
			local gem = gems[i]
			if not gem or gem.s > to then
				return
			end
			local got = if gem.k == "low" then ride.h < Rush.REACH + 0.6 else ride.h > Rush.REACH
			table.insert(out, { edge = name, i = i, got = got, gem = gem, worth = Rush.count(run, name, got) })
		end
	end
	if ride.edge == edge then
		if ride.s > s then
			along(edge, ride.s)
		end
	else
		along(edge, math.huge)
	end
	return out
end

-- ---- A week's layout -------------------------------------------------------------------------------------------

-- The most a clean ride can make: down every dead end and back, the better way at every fork.
local function best(l: Layout): number
	local g = l.g
	local function take(edge: string, streak: number): (number, number)
		local run = Rush.run(l)
		run.streak = streak
		for _ = 1, #l.gems[edge] do
			Rush.count(run, edge, true)
		end
		return run.score, run.streak
	end
	local function from(edge: string, streak: number): number
		local score, now = take(edge, streak)
		local e = g.edges[edge]
		if e.stop then
			return score
		elseif e.next then
			return score + from(e.next, now)
		end
		local most = 0
		for _, way in { { e.L, e.R }, { e.R, e.L } } do
			local a, b = g.edges[way[1]], way[2]
			if a.stop == "dead" then
				local more, after = take(a.id, now)
				most = math.max(most, more + from(b, after))
			elseif a.stop ~= "fall" then
				most = math.max(most, from(a.id, now))
			end
		end
		return score + most
	end
	return from(g.first, 0)
end

Rush.SHARES = { 0.2, 0.45, 0.72 } -- of the best there is, for each medal
local kept: { [number]: Layout } = {}
function Rush.layout(week: number): Layout
	if kept[week] then
		return kept[week]
	end
	local id = Rush.gallery(week)
	local g = Track.GALLERIES[id]
	local r = roll(week * 9176 + 41)
	r()
	r()
	local l: Layout = { week = week, gallery = id, g = g, gems = {}, best = 0, goals = {}, many = 0 }
	for _, name in g.order do
		l.gems[name] = lay(g.edges[name], r, g.edges[name].id == g.first)
		l.many += #l.gems[name]
	end
	l.best = best(l)
	for i, share in Rush.SHARES do
		l.goals[i] = math.floor(l.best * share / 100 + 0.5) * 100
	end
	kept[week] = l
	return l
end
function Rush.medal(l: Layout, score: number): number
	local m = 0
	for i, goal in l.goals do
		m = if score >= goal then i else m
	end
	return m
end

-- ---- What's kept ---------------------------------------------------------------------------------------------------

-- With the side quests, a key's highest value: this week's medal, the best score ever, the first gold.
Rush.MEDAL_KEY = "mine.rush_medal" -- week * 4 + medal
Rush.BEST_KEY = "mine.rush_best"
Rush.GOLD_KEY = "mine.rush_gold"
Rush.ATTR = "GemRush" -- on the player: "week|medal|best ever|gold"
function Rush.kept(st: { [string]: number }?, week: number): { medal: number, best: number, gold: boolean }
	local s = st or {}
	local m = s[Rush.MEDAL_KEY] or 0
	return { medal = if math.floor(m / 4) == week then m % 4 else 0, best = s[Rush.BEST_KEY] or 0, gold = (s[Rush.GOLD_KEY] or 0) > 0 }
end
function Rush.encode(k: { medal: number, best: number, gold: boolean }, week: number): string
	return `{week}|{k.medal}|{k.best}|{if k.gold then 1 else 0}`
end
function Rush.decode(text: any, week: number): { medal: number, best: number, gold: boolean }
	local w, m, b, g = string.match(if type(text) == "string" then text else "", "^(%d+)|(%d)|(%d+)|([01])$")
	return { medal = if tonumber(w) == week then tonumber(m) or 0 else 0, best = tonumber(b) or 0, gold = g == "1" }
end

return Rush
