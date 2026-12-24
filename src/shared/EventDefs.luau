--!strict
-- The weekly events and the monthly championship (Kegan's plan, approved 2026-12-14): the
-- schedule, each theme's objectives, how many points each step pays, and every reward. Pure rules,
-- shared by server/Events (counting, paying) and the client (client/Panels/Events, the Events tab
-- of Social > Leaderboards). Never change a number here without asking Kegan.
--
-- A week runs Monday 00:00 UTC to the next Monday; four themes take turns, the week of 14 Dec 2026
-- being Inferno Rush. A month runs from the 1st (UTC). Every point earned in a weekly event also
-- counts toward that month's championship.

local EventDefs = {}

EventDefs.WEEK = 7 * 86400
-- Monday 14 Dec 2026 00:00 UTC: the first Inferno Rush.
EventDefs.ANCHOR = 1797206400

export type Objective = { id: string, icon: string, text: string, stat: string, steps: { number } }
export type Theme = {
	id: string,
	name: string,
	trophy: string,
	title: string,
	aura: string,
	auraName: string,
	color: string,
	dark: string,
	blurb: string,
	objectives: { Objective },
}

-- Points for each step of a weekly objective, and for every one past the last step.
EventDefs.STEP_POINTS = { 10, 25, 50, 100, 200 }
EventDefs.EXTRA = 5
-- Points for each step of a monthly objective (no extra past the last step).
EventDefs.MONTH_STEP_POINTS = { 50, 100, 200, 400, 800 }

local function o(id: string, icon: string, text: string, stat: string, steps: { number }): Objective
	return { id = id, icon = icon, text = text, stat = stat, steps = steps }
end

-- "#" in an objective's text is the next step's target.
EventDefs.THEMES = {
	{
		id = "inferno",
		name = "Inferno Rush",
		trophy = "Inferno Cup",
		title = "Blaze",
		aura = "ev_inferno",
		auraName = "Inferno",
		color = "#ff7a1a",
		dark = "#6a1404",
		blurb = "Racing week",
		objectives = {
			o("wins", "🏁", "Win # race{s}", "wins", { 1, 5, 10, 25, 50 }),
			o("gp", "🏆", "Finish # Hub Grand Prix race{s}", "hubGP", { 1, 3, 5, 10, 20 }),
			o("trials", "⏱️", "Finish # time trial{s}", "trials", { 1, 3, 6, 10, 20 }),
			o("eventrace", "🔥", "Win # of the week's event race{s}", "eventWins", { 1, 2, 3, 4, 5 }),
			o("boss", "👹", "Race the weekly boss # time{s}", "bossRaces", { 1, 2, 3, 5, 8 }),
			o("cars", "🚗", "Win races in # different car{s}", "winCars", { 1, 2, 3, 5, 8 }),
		},
	},
	{
		id = "storm",
		name = "Storm Surge",
		trophy = "Stormcaller",
		title = "Thunderstruck",
		aura = "ev_storm",
		auraName = "Storm",
		color = "#4aa8ff",
		dark = "#0c1a4a",
		blurb = "Stunts and driving week",
		objectives = {
			o("stunts", "🛹", "Land # stunt run{s}", "stuntRuns", { 1, 5, 10, 25, 50 }),
			o("bigstunts", "💥", "Land # stunt run{s} of 2,500+", "bigStunts", { 1, 2, 5, 10, 20 }),
			o("drift", "💨", "Drift for # seconds", "driftSec", { 30, 120, 300, 600, 1200 }),
			o("soccer", "⚽", "Score # Car Soccer goal{s}", "soccerGoals", { 1, 3, 6, 10, 20 }),
			o("trials", "⏱️", "Finish # time trial{s}", "trials", { 1, 3, 6, 10, 20 }),
			o("miles", "🛣️", "Drive # mile{s}", "miles", { 1, 5, 10, 25, 50 }),
		},
	},
	{
		id = "frost",
		name = "Frostbite Frenzy",
		trophy = "Frostbite",
		title = "Frostbite",
		aura = "ev_frost",
		auraName = "Frostbite",
		color = "#5fd0ff",
		dark = "#0b2a48",
		blurb = "Hub fun and friends week",
		objectives = {
			o("hubevents", "🎉", "Join # hourly Hub event{s}", "hubEvents", { 1, 2, 4, 8, 12 }),
			o("hits", "☃️", "Hit players # time{s} in the Hub fight", "snowHits", { 5, 20, 50, 100, 200 }),
			o("votes", "⭐", "Vote # time{s} at the Car Meet", "meetVotes", { 1, 3, 6, 10, 20 }),
			o("visits", "🏠", "Visit # town{s}", "visits", { 1, 3, 6, 10, 20 }),
			o("ratings", "🌟", "Rate # town{s}", "ratings", { 1, 3, 6, 10, 20 }),
			o("collects", "💰", "Collect from businesses # time{s}", "collects", { 5, 20, 50, 100, 200 }),
		},
	},
	{
		id = "starfall",
		name = "Starfall Fortune",
		trophy = "Starfall",
		title = "Stargazer",
		aura = "ev_starfall",
		auraName = "Starfall",
		color = "#c77dff",
		dark = "#24104a",
		blurb = "Luck and your town week",
		objectives = {
			o("rolls", "🎲", "Do # Lucky Roll{s}", "luckyRolls", { 10, 50, 100, 250, 500 }),
			o("crates", "📦", "Open # crate{s}", "crates", { 1, 3, 6, 10, 20 }),
			o("upgrades", "🏗️", "Upgrade buildings # time{s}", "upgrades", { 1, 3, 6, 10, 20 }),
			o("collects", "💰", "Collect from businesses # time{s}", "collects", { 5, 20, 50, 100, 200 }),
			o("daily", "✅", "Finish # daily goal{s}", "dailyGoals", { 1, 3, 6, 10, 14 }),
			o("spins", "🎡", "Spin the Daily Spin # time{s}", "dailySpins", { 1, 2, 4, 6, 7 }),
		},
	},
} :: { Theme }

-- The monthly championship.
EventDefs.MONTH = {
	id = "void",
	-- The month's event car (tools/rollcars, Roblox only): 10,000 points; the month's #1 gets it
	-- in its champion paint.
	car = { id = "voidmonarch", name = "Void Monarch", champion = "#d4a017" },
	name = "Void Crown Championship",
	trophy = "Void Crown",
	color = "#b026ff",
	dark = "#150a26",
	objectives = {
		o("mwins", "🏁", "Win # race{s}", "wins", { 10, 25, 50, 100, 200 }),
		o("days", "📅", "Play on # different day{s}", "days", { 3, 7, 12, 20, 28 }),
		o("weeks", "🔥", "Reach 2,000 points in # weekly event{s}", "weeks2k", { 1, 2, 3, 4 }),
		o("bosswins", "👹", "Beat the weekly boss # time{s}", "bossWins", { 1, 2, 3, 4 }),
	},
}

-- Rewards everyone gets by reaching points. gift: paid like a Daily Rewards gift (bucks = gems,
-- rolls, crate, potion); title / aura: the week's own; car: the month's event car.
export type Milestone = { at: number, gift: { [string]: any }?, title: string?, aura: boolean?, car: boolean? }
EventDefs.WEEK_MILESTONES = {
	{ at = 100, gift = { rolls = 3 } },
	{ at = 250, gift = { bucks = 10 } },
	{ at = 500, title = "theme" },
	{ at = 1000, gift = { crate = "gold" } },
	{ at = 1500, aura = true },
	{ at = 2000, gift = { bucks = 40 } },
} :: { Milestone }
EventDefs.MONTH_MILESTONES = {
	{ at = 2500, gift = { bucks = 25 } },
	{ at = 5000, title = "Crown Chaser" },
	{ at = 7500, gift = { potion = "super" } },
	{ at = 10000, car = true },
} :: { Milestone }
-- Free crate source per crate (the prefix picks the crate, as Daily Rewards' CRATE_SOURCE).
EventDefs.CRATE_SOURCE = { gold = "arcade:event" }

-- Grades: 1 Bronze, 2 Silver, 3 Gold, 4 Mythic.
EventDefs.GRADES = { "Bronze", "Silver", "Gold", "Mythic" }
EventDefs.GRADE_COLORS = { "#e0995c", "#dfe8f5", "#ffd257", "#ff8a3a" }
export type RankPrize = { upTo: number, grade: number, bucks: number, title: string? }
EventDefs.WEEK_RANKS = {
	{ upTo = 1, grade = 4, bucks = 250, title = "Weekly Champion" },
	{ upTo = 3, grade = 3, bucks = 150 },
	{ upTo = 10, grade = 2, bucks = 75 },
	{ upTo = 100, grade = 1, bucks = 25 },
} :: { RankPrize }
EventDefs.MONTH_RANKS = {
	{ upTo = 1, grade = 4, bucks = 1000, title = "Monthly Champion" },
	{ upTo = 3, grade = 3, bucks = 500 },
	{ upTo = 10, grade = 2, bucks = 250 },
	{ upTo = 100, grade = 1, bucks = 100 },
} :: { RankPrize }
EventDefs.TOP = 100

-- ── Time ────────────────────────────────────────────────────────────────────────────────────────

-- The Monday 00:00 UTC that starts t's week.
function EventDefs.weekStart(t: number): number
	local n = math.floor((t - EventDefs.ANCHOR) / EventDefs.WEEK)
	return EventDefs.ANCHOR + n * EventDefs.WEEK
end

-- "2026-12-14": the week's key (its Monday).
function EventDefs.weekKey(t: number): string
	return os.date("!%Y-%m-%d", EventDefs.weekStart(t)) :: string
end

-- "2026-12": the month's key.
function EventDefs.monthKey(t: number): string
	return os.date("!%Y-%m", t) :: string
end

-- The key of the week (or month) before t's.
function EventDefs.lastWeekKey(t: number): string
	return EventDefs.weekKey(EventDefs.weekStart(t) - 1)
end
function EventDefs.lastMonthKey(t: number): string
	local d = os.date("!*t", t) :: any
	return os.date("!%Y-%m", os.time({ year = d.year, month = d.month, day = 1, hour = 0 }) - 86400) :: string
end

-- When t's month ends (the next 1st, 00:00 UTC).
function EventDefs.monthEnd(t: number): number
	local d = os.date("!*t", t) :: any
	local y, m = d.year, d.month + 1
	if m > 12 then
		y, m = y + 1, 1
	end
	-- (Luau's os.time reads the table as UTC.)
	return os.time({ year = y, month = m, day = 1, hour = 0, min = 0, sec = 0 })
end

-- The theme running in t's week.
function EventDefs.themeAt(t: number): Theme
	local n = math.floor((EventDefs.weekStart(t) - EventDefs.ANCHOR) / EventDefs.WEEK)
	return EventDefs.THEMES[n % #EventDefs.THEMES + 1]
end

function EventDefs.theme(id: string): Theme?
	for _, th in EventDefs.THEMES do
		if th.id == id then
			return th
		end
	end
	return nil
end

-- ── Points ──────────────────────────────────────────────────────────────────────────────────────

-- How far an objective is: steps done (0..#steps), the next target (nil once all are done), and
-- the points it has earned with counts[stat] = n.
function EventDefs.progress(obj: Objective, n: number, stepPoints: { number }, extra: number?): (number, number?, number)
	local done, pts = 0, 0
	for i, need in obj.steps do
		if n >= need then
			done = i
			pts += stepPoints[i] or 0
		end
	end
	if done == #obj.steps and extra then
		pts += math.floor(math.max(0, n - obj.steps[#obj.steps])) * extra
	end
	return done, obj.steps[done + 1], pts
end

-- A theme's (or the month's) points from its counts.
function EventDefs.points(objectives: { Objective }, counts: { [string]: number }, monthly: boolean?): number
	local total = 0
	for _, obj in objectives do
		local _, _, pts = EventDefs.progress(obj, counts[obj.stat] or 0, if monthly then EventDefs.MONTH_STEP_POINTS else EventDefs.STEP_POINTS, if monthly then nil else EventDefs.EXTRA)
		total += pts
	end
	return total
end

-- The prize for a place (1-based), or nil past the top 100.
function EventDefs.prizeFor(ranks: { RankPrize }, place: number): RankPrize?
	for _, r in ranks do
		if place <= r.upTo then
			return r
		end
	end
	return nil
end

-- The stats any theme (or the month) counts: the server only keeps these.
function EventDefs.stats(): { [string]: boolean }
	local out = {}
	for _, th in EventDefs.THEMES do
		for _, ob in th.objectives do
			out[ob.stat] = true
		end
	end
	for _, ob in EventDefs.MONTH.objectives do
		out[ob.stat] = true
	end
	return out
end

-- An objective's line with its next target filled in (or its last, once all are done).
function EventDefs.text(obj: Objective, n: number): string
	local _, nextAt = EventDefs.progress(obj, n, EventDefs.STEP_POINTS)
	local target = nextAt or obj.steps[#obj.steps]
	local s = tostring(target)
	if target >= 1000 then
		s = string.format("%d,%03d", target // 1000, target % 1000)
	end
	local out = string.gsub(obj.text, "#", s)
	-- "race{s}": one race, five races.
	out = string.gsub(out, "{s}", if target == 1 then "" else "s")
	return out
end

-- A trophy's id: "<theme or void>:<grade>".
function EventDefs.trophyId(kind: string, grade: number): string
	return `{kind}:{grade}`
end

-- Trophies won outside the events (one of each, always grade 4, no grade in the name): the
-- Catacombs' Iron Skull (level 3) and Hellfire (level 4), Kegan's prizes (shared/SideQuests cata3,
-- cata4), and the Top Town Trophy for a week at #1 in Top Towns (server/Ratings PRIZES[1]). at:
-- where it was won, on its card. Their animated pictures are baked with the rest (tools/trophies).
EventDefs.SPECIAL = {
	ironskull = { trophy = "Iron Skull", color = "#d6d0c4", dark = "#2b2724", at = "The Catacombs" },
	hellfire = { trophy = "Hellfire Trophy", color = "#ff5a1f", dark = "#3a0a06", at = "The Catacombs" },
	-- The Endless Depths' floors 50 and 100 (shared/Depths.MILESTONES; Kegan's OK 2026-12-23).
	abyss = { trophy = "Abyss Trophy", color = "#8f5bff", dark = "#160a2c", at = "The Endless Depths" },
	endless = { trophy = "Endless Trophy", color = "#ffb93f", dark = "#0b1024", at = "The Endless Depths" },
	toptown = { trophy = "Top Town Trophy", color = "#ffc93a", dark = "#14246b", at = "Top Towns" },
} :: { [string]: { trophy: string, color: string, dark: string, at: string } }

-- The name a trophy shows: "Gold Inferno Cup".
function EventDefs.trophyName(kind: string, grade: number): string
	local sp = EventDefs.SPECIAL[kind]
	if sp then
		return sp.trophy
	end
	local th = EventDefs.theme(kind)
	local name = if th then th.trophy elseif kind == "void" then EventDefs.MONTH.trophy else kind
	return `{EventDefs.GRADES[grade] or ""} {name}`
end

return EventDefs
