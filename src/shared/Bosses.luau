--!strict
-- The weekly boss race (Roblox only; the web game has none). Every Monday 00:00 UTC a new boss
-- rolls into town: an invented racer with a title, a signature car, a home venue and sky, and a
-- few lines for the dramatic intro. Beating them takes a best-of-three series (two wins before two
-- losses), and every race of it is against the hardest rival the fair-race rules allow: perfect
-- shifts (shift 1) and the car's own skill, eased only to what a perfect run in the player's race
-- car can just beat (fairPi.fairRivalPi). A boss is never unbeatable, but it never gives a race away.
--
-- The first series won each week pays PRIZE (Kegan approves these numbers: never change them
-- without asking) and the "Boss Slayer" title until the next boss arrives. Every race won goes on
-- the week's board of fastest boss beats (server/Boards "Boss").
--
-- Shared by server/Modes/Boss (the races), server/BossClaims (the weekly prize) and
-- client/RacePages/Boss (the page and intro), so all three agree on who the boss is.

local Bosses = {}

export type Boss = {
	id: string,
	name: string,
	title: string,
	car: string, -- a data.CARS id with a skill
	color: string,
	venue: string, -- scene_venues id
	sky: string, -- weather kind forced for the race
	night: boolean,
	dist: string, -- distance.DIST key
	icon: string,
	-- The intro's lines, the taunt after a race they win, and their words when beaten.
	intro: { string },
	taunt: string,
	beaten: string,
}

-- Races in a series, and wins needed.
Bosses.BEST_OF = 3
Bosses.WINS = 2

-- What the first series won each week pays. coins: times the weekly event's boss bonus at the
-- player's best car's PI (events.eventBonus); bucks are gems; crates are Gold Crates.
-- Kegan picked "Big" on 2026-12-09: never change these without asking him.
Bosses.PRIZE = { coinsX = 2, bucks = 25, crates = 1 }
Bosses.TITLE = "Boss Slayer"

Bosses.LIST = {
	{
		id = "nightfang",
		name = "Vexa Nightfang",
		title = "The Midnight Phantom",
		car = "vanta",
		color = "#7c4dff",
		venue = "vegas",
		sky = "clear",
		night = true,
		dist = "quarter",
		icon = "🦇",
		intro = { "Nobody has ever seen my taillights.", "Tonight, you won't see anything at all." },
		taunt = "Was that your top speed? Cute.",
		beaten = "Impossible... the night belonged to me!",
	},
	{
		id = "redline",
		name = "Baron Von Redline",
		title = "The Iron Baron",
		car = "revenant",
		color = "#d32f2f",
		venue = "moscow",
		sky = "snow",
		night = false,
		dist = "half",
		icon = "🎩",
		intro = { "My engine has never known mercy.", "Neither have I." },
		taunt = "Kneel before the Baron's exhaust.",
		beaten = "The Baron... bested? I demand a rematch next week!",
	},
	{
		id = "tempest",
		name = "Kaida Tempest",
		title = "Queen of the Storm",
		car = "fulmine",
		color = "#00b8d4",
		venue = "docks",
		sky = "storm",
		night = true,
		dist = "quarter",
		icon = "⚡",
		intro = { "The thunder is my starting gun.", "Try not to get struck." },
		taunt = "Lightning never waits for anyone.",
		beaten = "You rode the storm... and won.",
	},
	{
		id = "sandviper",
		name = "Sable Sandviper",
		title = "Terror of the Dunes",
		car = "hayate",
		color = "#ff8f00",
		venue = "desert",
		sky = "dust",
		night = false,
		dist = "mile",
		icon = "🐍",
		intro = { "A full mile of sand and sun.", "You'll be eating my dust the whole way." },
		taunt = "Ssssso slow.",
		beaten = "The desert... has a new ruler.",
	},
	{
		id = "frostjaw",
		name = "Grimm Frostjaw",
		title = "The Frozen King",
		car = "wraith",
		color = "#4fc3f7",
		venue = "snow",
		sky = "blizzard",
		night = false,
		dist = "half",
		icon = "🧊",
		intro = { "Cold hands. Colder heart.", "Your tires will freeze before you catch me." },
		taunt = "Chill out. You never stood a chance.",
		beaten = "You... thawed the Frozen King.",
	},
	{
		id = "overdrive",
		name = "Duchess Overdrive",
		title = "Empress of Rome",
		car = "pontone",
		color = "#ffd600",
		venue = "rome",
		sky = "clear",
		night = true,
		dist = "mile",
		icon = "👑",
		intro = { "Every road leads to my finish line.", "And I always get there first." },
		taunt = "Bow to your Empress.",
		beaten = "A new champion of Rome. How... irritating.",
	},
} :: { Boss }

-- Days since 1970-01-01 for a civil date (Howard Hinnant's days_from_civil).
local function days(y: number, m: number, d: number): number
	y -= if m <= 2 then 1 else 0
	local era = (if y >= 0 then y else y - 399) // 400
	local yoe = y - era * 400
	local mp = (m + 9) % 12
	local doy = (153 * mp + 2) // 5 + d - 1
	local doe = yoe * 365 + yoe // 4 - yoe // 100 + doy
	return era * 146097 + doe - 719468
end

-- The boss for a week, by its Monday ("2026-12-07", trial.trialWeek). The same everywhere.
function Bosses.forWeek(week: string): Boss
	local y, m, d = string.match(week, "^(%d+)-(%d+)-(%d+)")
	local n = if y then (days(tonumber(y) :: number, tonumber(m) :: number, tonumber(d) :: number) + 3) // 7 else 0
	return Bosses.LIST[n % #Bosses.LIST + 1]
end

function Bosses.byId(id: string): Boss?
	for _, b in Bosses.LIST do
		if b.id == id then
			return b
		end
	end
	return nil
end

-- The boss's rival card. `ladder` is where the boss would like to be (far above anything: the race
-- eases it to the perfect-run edge for the player's car).
function Bosses.rival(game: (string) -> any, b: Boss, race: number): any
	local data, race_ = game("data"), game("race")
	local car = data.carDef(b.car)
	return {
		id = `boss-{b.id}-{race}`,
		name = `{b.icon} {b.name}`,
		carName = car.name,
		model = car.id,
		color = b.color,
		pi = race_.MAX_RACE_PI,
		shift = 1,
		skill = car.skill,
		boss = true,
		prize = 0,
	}
end

-- The weekly prize at `base` (the player's best car's PI).
function Bosses.prize(game: (string) -> any, base: number): { coins: number, bucks: number, crates: number }
	local p = Bosses.PRIZE
	return { coins = game("events").eventBonus(base) * p.coinsX, bucks = p.bucks, crates = p.crates }
end

-- Where a series stands after a race: "won" (the series), "lost" (the series), or "on".
function Bosses.after(wins: number, losses: number): string
	if wins >= Bosses.WINS then
		return "won"
	end
	if losses > Bosses.BEST_OF - Bosses.WINS then
		return "lost"
	end
	return "on"
end

return Bosses
