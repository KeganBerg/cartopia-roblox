--!strict
-- Crew missions: three jobs a week the whole crew does together (Kegan, 2027-01-02). Each one
-- finished puts 10,000 coins in the crew's headquarters fund, and all three in a week 20,000 more.
-- One of each kind a week (racing, playing, town), in turn, the same for every crew. A job is as big
-- as the crew: so much for each active driver (Crews.active), counted as at least three.
-- Never change a number here without asking Kegan.

local CrewMissions = {}

export type Mission = { id: string, stat: string, icon: string, name: string, each: number, unit: string? }

CrewMissions.COINS = 10000
CrewMissions.ALL = 20000
CrewMissions.MIN = 3

-- stat: what server/Events counts.
CrewMissions.KINDS = {
	{
		{ id = "wins", stat = "wins", icon = "🏁", name = "Win races", each = 12 },
		{ id = "miles", stat = "miles", icon = "🛣️", name = "Drive miles", each = 20 },
		{ id = "trials", stat = "trials", icon = "⏱️", name = "Finish time trials", each = 5 },
	},
	{
		{ id = "stunts", stat = "stuntRuns", icon = "🛹", name = "Land stunt runs", each = 10 },
		{ id = "soccer", stat = "soccerGoals", icon = "⚽", name = "Score Car Soccer goals", each = 5 },
		{ id = "drift", stat = "driftSec", icon = "💨", name = "Seconds of drifting", each = 300 },
		{ id = "hub", stat = "hubEvents", icon = "🎉", name = "Join Hub events", each = 4 },
	},
	{
		{ id = "collect", stat = "collects", icon = "💰", name = "Collect from businesses", each = 60 },
		{ id = "crates", stat = "crates", icon = "📦", name = "Open crates", each = 4 },
		{ id = "upgrade", stat = "upgrades", icon = "🏗️", name = "Upgrade buildings", each = 6 },
		{ id = "visit", stat = "visits", icon = "🏠", name = "Visit towns", each = 5 },
		{ id = "rate", stat = "ratings", icon = "🌟", name = "Rate towns", each = 4 },
	},
} :: { { Mission } }

local STATS: { [string]: boolean } = {}
for _, kind in CrewMissions.KINDS do
	for _, m in kind do
		STATS[m.stat] = true
	end
end
function CrewMissions.counts(stat: string): boolean
	return STATS[stat] == true
end

local IDS: { [string]: Mission } = {}
for _, kind in CrewMissions.KINDS do
	for _, m in kind do
		IDS[m.id] = m
	end
end
function CrewMissions.byId(): { [string]: Mission }
	return IDS
end

-- A week's three. week: its Monday, "2027-01-04" (CrewGoals.weeks).
function CrewMissions.of(week: string): { Mission }
	local y, m, d = string.match(week, "^(%d+)%-(%d+)%-(%d+)$")
	local n = 0
	if y then
		n = math.floor(os.time({ year = tonumber(y) :: number, month = tonumber(m) :: number, day = tonumber(d) :: number, hour = 12 }) / (7 * 86400))
	end
	local out = {}
	for i, kind in CrewMissions.KINDS do
		out[i] = kind[n % #kind + 1]
	end
	return out
end

-- How many a crew with this many active drivers needs.
function CrewMissions.target(m: Mission, active: number): number
	return m.each * math.max(math.floor(active), CrewMissions.MIN)
end

return CrewMissions
