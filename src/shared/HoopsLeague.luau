--!strict
-- The Town League: eight towns' basketball teams, and the Meridian Meteors' home games at Meridian
-- Arena (shared/Arena, client/Arena). Kegan, 2026-12-15: "a local team that plays a real schedule
-- against other Towns' local team, every in game day a team plays another town's team" (he picked
-- an invented eight-town league with Meridian at home).
--
--   - One in-game day is the town clock's 20 minutes (game/clock.ts DAY_MS), the same for every
--     player and server. Every day each team plays once (four games); the Meteors' game is played
--     live in the arena, the other three in their own towns (scores on the jumbotron).
--   - A season is a double round robin (14 days) then the top four's semi-finals and a final: 16
--     days. Then a new season starts, standings from nil.
--   - Every game is shared/HoopsSim run from the game's seed: every server (and every player's
--     screen) sees the same game, play by play, and the same result.
--
-- Plain arithmetic (no Roblox calls): server, client, tests and preview tools all use it.

local env = (getfenv(1) :: any)
local function shared(name: string): any
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end
local Sim = shared("HoopsSim")

local League = {}

League.DAY = 1200 -- seconds: the town clock's day (game/clock.ts DAY_MS)
League.SEASON_DAYS = 16 -- 14 league days, the semi-finals, the final
League.REGULAR_DAYS = 14

-- A day at the arena (seconds into the clock's day):
--   0 .. INTRO     doors open: the teams warm up (layup lines, shooting)
--   INTRO .. TIP   the starting fives are called out; the teams line up
--   TIP ..         the game (shared/HoopsSim: four 3-minute quarters, overtime if level)
--   after it       the winners celebrate, the handshake line, off to the locker rooms, the
--                  jumbotron counts down to tomorrow's game
League.INTRO = 120
League.TIP = 150

-- The teams. colour = home shirts, trim = numbers and stripes; abbr on the scoreboard.
export type Team = { id: number, town: string, name: string, abbr: string, colour: string, trim: string, roster: { any } }
local TEAMS: { { string } } = {
	{ "Meridian", "Meteors", "MER", "#14213d", "#ff8a00" },
	{ "Highvale", "Hawks", "HVL", "#1b5e20", "#f9c22e" },
	{ "Pinecrest", "Grizzlies", "PIN", "#5d4037", "#ffe0b2" },
	{ "Silverlake", "Sharks", "SLK", "#00838f", "#e0f7fa" },
	{ "Redrock", "Rattlers", "RRK", "#b71c1c", "#212121" },
	{ "Harbor Point", "Mariners", "HBR", "#1565c0", "#ffffff" },
	{ "Ironbridge", "Engines", "IRB", "#37474f", "#fdd835" },
	{ "Cedar Falls", "Owls", "CDF", "#5e35b1", "#b9f6ca" },
}
League.HOME = 1 -- the Meteors

-- Made-up names only (no real players).
local FIRST = { "Marcus", "Theo", "Andre", "Jalen", "Luca", "Dante", "Isaiah", "Kofi", "Mateo", "Rafael", "Nico", "Darius", "Elijah", "Malik", "Owen", "Tariq", "Caleb", "Jonah", "Kai", "Felix", "Omar", "Bruno", "Silas", "Ezra", "Reggie", "Tobias", "Quinn", "Hugo", "Desmond", "Rowan", "Amari", "Leon", "Cyrus", "Miles", "Victor", "Andres", "Kenji", "Sol", "Wes", "Idris" }
local LAST = { "Okafor", "Brennan", "Vasquez", "Holloway", "Achebe", "Lindqvist", "Marlowe", "Reyes", "Castellano", "Whitfield", "Adeyemi", "Kowalski", "Draper", "Fontaine", "Nakamura", "Pryor", "Sandoval", "Calloway", "Ibarra", "Thornbury", "Mensah", "Larkin", "Ferreira", "Ashby", "Delacroix", "Haverford", "Quarles", "Bianchi", "Sorensen", "Waverly", "Ellery", "Mbeki", "Rourke", "Tanaka", "Galloway", "Stroud", "Ruiz", "Abernathy", "Kessler", "Novak" }
local SKIN = { "#8d5524", "#c68642", "#e0ac69", "#f1c27d", "#ffdbac", "#5c3a21", "#a5714a", "#7a4b2a" }
local HAIR = { "#1b1b1b", "#2b1d14", "#4a3020", "#6b4a2b", "#1b1b1b", "#a0743b", "#d9b26a", "#1b1b1b" }

local function hash(a: number, b: number): number
	local n = bit32.bxor(a * 73856093 % 4294967296, b * 19349663 % 4294967296)
	n = bit32.bxor(n, bit32.rshift(n, 13))
	n = (n * 1103515) % 4294967296
	n = bit32.bxor(n, bit32.rshift(n, 16))
	return n / 4294967296
end

-- Each position's ratings (0..1, before each player's own spread) and height (metres).
--   shoot = threes, mid = pull-ups and hooks, finish = layups, dunk = how often they rise for
--   one, pass, def = on-ball defence and blocks, reb = rebounds, ft = free throws.
local ROLE = {
	{ shoot = 0.62, mid = 0.58, finish = 0.6, dunk = 0.15, pass = 0.85, def = 0.5, reb = 0.25, ft = 0.8, h = 1.88 },
	{ shoot = 0.68, mid = 0.6, finish = 0.58, dunk = 0.35, pass = 0.6, def = 0.52, reb = 0.32, ft = 0.78, h = 1.96 },
	{ shoot = 0.55, mid = 0.55, finish = 0.62, dunk = 0.55, pass = 0.5, def = 0.58, reb = 0.45, ft = 0.72, h = 2.01 },
	{ shoot = 0.4, mid = 0.52, finish = 0.62, dunk = 0.7, pass = 0.42, def = 0.6, reb = 0.68, ft = 0.66, h = 2.06 },
	{ shoot = 0.18, mid = 0.42, finish = 0.66, dunk = 0.9, pass = 0.35, def = 0.66, reb = 0.85, ft = 0.58, h = 2.13 },
}
-- Bench: a guard, a wing, a forward.
local BENCH_ROLE = { 1, 3, 4 }

local rosters: { [number]: { any } } = {}
local function rosterOf(t: number): { any }
	local have = rosters[t]
	if have then
		return have
	end
	local out: { any } = {}
	local used: { [number]: boolean } = {}
	for k = 1, 8 do
		local role = if k <= 5 then k else BENCH_ROLE[k - 5]
		local base = ROLE[role]
		-- Each a bit different from the role's, and starters a touch better than the bench.
		local function r(key: string, salt: number): number
			local spread = (hash(t * 100 + k, salt) - 0.5) * 0.3
			return math.clamp((base :: any)[key] + spread - (if k > 5 then 0.06 else 0), 0.05, 0.98)
		end
		local num = 0
		repeat
			num = math.floor(hash(t * 100 + k, 99 + num) * 55)
		until not used[num]
		used[num] = true
		local first = FIRST[math.floor(hash(t * 31 + k, 1) * #FIRST) + 1]
		local last = LAST[math.floor(hash(t * 37 + k * 7, 2) * #LAST) + 1]
		local h = base.h + (hash(t * 100 + k, 3) - 0.5) * 0.1
		table.insert(out, {
			name = `{first} {last}`,
			short = `{string.sub(first, 1, 1)}. {last}`,
			num = num,
			role = role,
			height = h,
			shoot = r("shoot", 11),
			mid = r("mid", 12),
			finish = r("finish", 13),
			dunk = r("dunk", 14),
			pass = r("pass", 15),
			def = r("def", 16),
			reb = r("reb", 17),
			ft = r("ft", 18),
			skin = SKIN[math.floor(hash(t * 100 + k, 4) * #SKIN) + 1],
			hair = HAIR[math.floor(hash(t * 100 + k, 5) * #HAIR) + 1],
		})
	end
	rosters[t] = out
	return out
end

local teams: { Team } = {}
for i, t in TEAMS do
	table.insert(teams, { id = i, town = t[1], name = t[2], abbr = t[3], colour = t[4], trim = t[5], roster = rosterOf(i) })
end
League.TEAMS = teams

function League.full(t: number): string
	return `{teams[t].town} {teams[t].name}`
end

-- ---- The schedule -------------------------------------------------------------------------------

-- The circle method: round r (1..7) of a single round robin of eight, as four pairs. Team 1 (the
-- Meteors) is the fixed one, so it plays every round.
local function round(r: number): { { number } }
	local others = {}
	for k = 2, 8 do
		table.insert(others, k)
	end
	-- Rotate the seven by r - 1.
	local rot = {}
	for k = 1, 7 do
		rot[k] = others[(k - 1 + (r - 1)) % 7 + 1]
	end
	local ring = { 1 }
	for _, v in rot do
		table.insert(ring, v)
	end
	local out = {}
	for k = 1, 4 do
		table.insert(out, { ring[k], ring[9 - k] })
	end
	return out
end

-- Which clock day it is, from server time in seconds (workspace:GetServerTimeNow() / os.time()).
function League.dayOf(now: number): number
	return math.floor(now / League.DAY)
end
-- Seconds into the day.
function League.into(now: number): number
	return now - League.dayOf(now) * League.DAY
end

export type Game = { day: number, season: number, index: number, home: number, away: number, seed: number, kind: string, featured: boolean }

local function seedOf(day: number, home: number, away: number): number
	return math.floor(hash(day, home * 16 + away) * 2147483647)
end

-- The regular season's games on season day `d` (0..13): { home, away } pairs. The Meteors are at
-- home in every one (the arena is theirs); in the others home and away swap in the second half.
local function regular(d: number): { { number } }
	local r = d % 7 + 1
	local second = d >= 7
	local out = {}
	for k, p in round(r) do
		local a, b = p[1], p[2]
		if a == 1 or b == 1 then
			table.insert(out, { 1, if a == 1 then b else a })
		elseif (k % 2 == 0) ~= second then
			table.insert(out, { a, b })
		else
			table.insert(out, { b, a })
		end
	end
	return out
end

export type Row = { team: number, w: number, l: number, pf: number, pa: number }

local results: { [string]: { number } } = {}
-- A game's final score { home, away } (worked out once: the whole game simulated).
function League.result(g: Game): { number }
	local key = `{g.seed}:{g.home}:{g.away}`
	local have = results[key]
	if have then
		return have
	end
	local s = Sim.play(teams[g.home], teams[g.away], g.seed, false)
	results[key] = s.final
	return s.final
end

-- The standings after the first `days` regular days of season `season`, best first: most wins,
-- then points for less against.
function League.standings(season: number, days: number): { Row }
	local rows: { [number]: Row } = {}
	for t = 1, #teams do
		rows[t] = { team = t, w = 0, l = 0, pf = 0, pa = 0 }
	end
	for d = 0, math.min(days, League.REGULAR_DAYS) - 1 do
		for _, g in League.gamesOn(season * League.SEASON_DAYS + d) do
			local f = League.result(g)
			local h, a = rows[g.home], rows[g.away]
			h.pf += f[1]
			h.pa += f[2]
			a.pf += f[2]
			a.pa += f[1]
			if f[1] > f[2] then
				h.w += 1
				a.l += 1
			else
				a.w += 1
				h.l += 1
			end
		end
	end
	local out = {}
	for t = 1, #teams do
		table.insert(out, rows[t])
	end
	table.sort(out, function(x: Row, y: Row): boolean
		if x.w ~= y.w then
			return x.w > y.w
		end
		local dx, dy = x.pf - x.pa, y.pf - y.pa
		if dx ~= dy then
			return dx > dy
		end
		return x.team < y.team
	end)
	return out
end

-- All of clock day `day`'s games; the first is the one played in the arena (featured).
function League.gamesOn(day: number): { Game }
	local season = math.floor(day / League.SEASON_DAYS)
	local d = day - season * League.SEASON_DAYS
	local pairs: { { number } } = {}
	local kind = "regular"
	if d < League.REGULAR_DAYS then
		pairs = regular(d)
	else
		local table_ = League.standings(season, League.REGULAR_DAYS)
		local top = { table_[1].team, table_[2].team, table_[3].team, table_[4].team }
		if d == League.REGULAR_DAYS then
			kind = "semi"
			pairs = { { top[1], top[4] }, { top[2], top[3] } }
		else
			kind = "final"
			local semis = League.gamesOn(day - 1)
			local w = {}
			for _, g in semis do
				local f = League.result(g)
				table.insert(w, if f[1] > f[2] then g.home else g.away)
			end
			pairs = { { w[1], w[2] } }
		end
		-- The higher seed is at home, except that a Meteors game is always in the arena.
		for _, p in pairs do
			if p[2] == League.HOME then
				p[1], p[2] = p[2], p[1]
			end
		end
		-- The arena's game: the Meteors' if they're in, else the first.
		table.sort(pairs, function(a: { number }, b: { number }): boolean
			return (a[1] == League.HOME) and b[1] ~= League.HOME
		end)
	end
	local out: { Game } = {}
	for k, p in pairs do
		table.insert(out, { day = day, season = season, index = d, home = p[1], away = p[2], seed = seedOf(day, p[1], p[2]), kind = kind, featured = k == 1 })
	end
	return out
end

-- The arena's game on day `day`.
function League.featured(day: number): Game
	return League.gamesOn(day)[1]
end

-- The season's champion, once its final is over (nil before).
function League.champion(season: number, now: number): number?
	local finalDay = season * League.SEASON_DAYS + League.SEASON_DAYS - 1
	local g = League.featured(finalDay)
	local game = Sim.play(teams[g.home], teams[g.away], g.seed, false)
	if now < finalDay * League.DAY + League.TIP + game.length then
		return nil
	end
	return if game.final[1] > game.final[2] then g.home else g.away
end

-- What the day's label says: "GAME 5 OF 14", "SEMI-FINAL", "THE FINAL".
function League.label(g: Game): string
	if g.kind == "semi" then
		return "SEMI-FINAL"
	elseif g.kind == "final" then
		return "THE FINAL"
	end
	return `GAME {g.index + 1} OF {League.REGULAR_DAYS}`
end

return League
