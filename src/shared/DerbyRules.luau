--!strict
-- Scrapyard Bowl's rules (Kegan approved them on 2026-12-25 with the plan: "Build it as shown"):
-- the match's timings, how a hit's damage is worked out, the damage steps a car's looks go
-- through, the Scrap Crew's drivers and the pay. Plain arithmetic, so server/Derby, client/Derby,
-- client/DerbyCars and the tests all use the same numbers.

local Rules = {}

-- ── The match ──────────────────────────────────────────────────────────────────────────────────
Rules.CARS = 8 -- cars in a match: real players first, the Scrap Crew fill the rest
Rules.LOBBY = 30 -- seconds of countdown from the first player joining (at once with 8 players)
Rules.LIGHTS = 3 -- seconds of red, red, green before GO
Rules.MATCH = 180 -- the longest a match runs (then most health wins)
Rules.RESULTS = 9 -- seconds the result shows before the next lobby opens
Rules.GRACE = 2 -- seconds after GO when no hit does damage
Rules.QUIET = 30 -- seconds with no hit before a car starts smoking and losing health
Rules.DRAIN = 1.5 -- health lost a second while it's smoking from no hits
Rules.CREDIT = 5 -- seconds: the last car to damage you within this gets the wreck
Rules.REPAY = 600 -- seconds: wrecking the same player pays once in this long
Rules.CHASERS = 2 -- the most Scrap Crew cars chasing one car at once
Rules.PAIR_GAP = 0.35 -- seconds between two hits of the same two cars

-- ── Hits ───────────────────────────────────────────────────────────────────────────────────────
Rules.NUDGE = 12 -- closing speed (studs a second) under which a touch does no damage
Rules.PER = 0.62 -- health per stud a second of closing speed over the nudge
Rules.MAX_HIT = 40 -- the most one hit can take
Rules.TOP = 66 -- a derby car's top speed (studs a second, every car the same)
Rules.FAST = Rules.TOP * 2.4 -- a closing speed past this isn't believed (the server's check)
Rules.BIG = 22 -- damage from one hit at or over this: BIG HIT!
Rules.PI = 47 -- every derby car's PI: a top speed of about 66 (shared/CarFeel.tune)
-- How much each part of the car takes: the doors (sides) the most, the push bars the least.
Rules.ZONE = { front = 0.8, rear = 0.9, left = 1.25, right = 1.25 }

-- Where a hit lands on a car whose middle is (x, z), nose (fx, fz), half length hl and half width
-- hw, touched at (px, pz): "front", "rear", "left" or "right".
function Rules.zone(x: number, z: number, fx: number, fz: number, hl: number, hw: number, px: number, pz: number): string
	local dx, dz = px - x, pz - z
	local along = dx * fx + dz * fz
	-- Right of the nose (fx, fz) is (fz, -fx) (seen from above, +x right, +z down).
	local across = dx * fz - dz * fx
	if math.abs(along) / hl >= math.abs(across) / hw then
		return if along >= 0 then "front" else "rear"
	end
	return if across >= 0 then "right" else "left"
end

-- ── Where on the car a hit lands ───────────────────────────────────────────────────────────────
-- In the car's own frame (client/DerbyCars builds it this way): +z is the nose, +x the left side.
-- The point's put on the car's outline (a hit point can be a little inside the box).
function Rules.spot(x: number, z: number, fx: number, fz: number, hl: number, hw: number, px: number, pz: number): (number, number)
	local dx, dz = px - x, pz - z
	local along = dx * fx + dz * fz
	local across = dx * fz - dz * fx
	local lx, lz = -across, along
	local k = math.max(math.abs(lx) / hw, math.abs(lz) / hl, 1e-6)
	return lx / k, lz / k
end

Rules.DENTS = 12 -- the most dents a car keeps (then a new hit deepens the nearest)
Rules.DENT_JOIN = 2.5 -- studs: a hit this close to a dent deepens it instead of making a new one
Rules.DENT_REACH = 3.6 -- studs: how far round a dent the body's pushed in

-- Adds a hit of `dmg` health at (lx, lz) to a car's dents: { { x, z, amt } }, amt 0..1.
function Rules.addDent(dents: { { number } }, lx: number, lz: number, dmg: number)
	local amt = math.clamp(dmg / 28, 0.08, 1)
	local best, bestD = nil, math.huge
	for _, d in dents do
		local dist = math.sqrt((d[1] - lx) ^ 2 + (d[2] - lz) ^ 2)
		if dist < bestD then
			best, bestD = d, dist
		end
	end
	if best and (bestD <= Rules.DENT_JOIN or #dents >= Rules.DENTS) then
		local w = best[3] / (best[3] + amt)
		if bestD <= Rules.DENT_JOIN then
			best[1] = best[1] * w + lx * (1 - w)
			best[2] = best[2] * w + lz * (1 - w)
		end
		best[3] = math.min(1, best[3] + amt)
		return
	end
	table.insert(dents, { lx, lz, amt })
end

-- Dents to an attribute and back: "x,z,amt;x,z,amt".
function Rules.encodeDents(dents: { { number } }): string
	local parts = {}
	for _, d in dents do
		table.insert(parts, string.format("%.1f,%.1f,%.2f", d[1], d[2], d[3]))
	end
	return table.concat(parts, ";")
end

function Rules.decodeDents(s: any): { { number } }
	local out = {}
	if type(s) ~= "string" then
		return out
	end
	for x, z, a in string.gmatch(s, "([%-%d.]+),([%-%d.]+),([%-%d.]+)") do
		local nx, nz, na = tonumber(x), tonumber(z), tonumber(a)
		if nx and nz and na then
			table.insert(out, { nx, nz, math.clamp(na, 0, 1) })
		end
	end
	return out
end

-- How pushed in a piece of body is (0..1) from the dents near it: the piece's footprint seen from
-- above is the box x0..x1, z0..z1. Also says where along the piece the dents are (-1..1 of the
-- piece's long side), so it can lean in on that end.
function Rules.dentAt(dents: { { number } }, x0: number, x1: number, z0: number, z1: number): (number, number)
	local hurt, wsum, lean = 0, 0, 0
	local cx, cz = (x0 + x1) / 2, (z0 + z1) / 2
	local alongZ = (z1 - z0) >= (x1 - x0)
	local half = math.max(0.5, if alongZ then (z1 - z0) / 2 else (x1 - x0) / 2)
	for _, d in dents do
		local ex = math.max(x0 - d[1], 0, d[1] - x1)
		local ez = math.max(z0 - d[2], 0, d[2] - z1)
		local dist = math.sqrt(ex * ex + ez * ez)
		local f = d[3] * math.clamp(1 - dist / Rules.DENT_REACH, 0, 1)
		if f > 0 then
			hurt = 1 - (1 - hurt) * (1 - f)
			wsum += f
			lean += f * math.clamp(((if alongZ then d[2] - cz else d[1] - cx)) / half, -1, 1)
		end
	end
	return hurt, if wsum > 0 then lean / wsum else 0
end

-- The damage one hit does to a car hit in `zone` at closing speed `closing`.
function Rules.damage(closing: number, zone: string): number
	if closing <= Rules.NUDGE or closing > Rules.FAST then
		return 0
	end
	local d = (closing - Rules.NUDGE) * Rules.PER * (Rules.ZONE[zone] or 1)
	return math.min(Rules.MAX_HIT, d)
end

-- ── How the car drives as it's hurt ────────────────────────────────────────────────────────────
-- The engine's in the front: front damage (0..1) takes power; a crumpled front pulls the steering
-- toward the side that's hurt more.
function Rules.power(front: number): number
	return 1 - 0.35 * math.clamp(front, 0, 1)
end
function Rules.pull(front: number, left: number, right: number): number
	if front < 0.35 then
		return 0
	end
	local side = if left > right then -1 elseif right > left then 1 else 0
	return side * 0.18 * math.clamp((front - 0.35) / 0.65, 0, 1)
end

-- ── The damage steps (what the car looks like) ─────────────────────────────────────────────────
-- 0 fresh, 1 scratched (under 100), 2 dented (under 75), 3 crumpled (under 50), 4 burning (under
-- 20), 5 wrecked (0).
function Rules.stage(health: number): number
	if health <= 0 then
		return 5
	elseif health < 20 then
		return 4
	elseif health < 50 then
		return 3
	elseif health < 75 then
		return 2
	elseif health < 100 then
		return 1
	end
	return 0
end

-- ── The cars ───────────────────────────────────────────────────────────────────────────────────
Rules.KINDS = { "sedan", "wagon", "pickup", "hatch" }
Rules.KIND_NAMES = { sedan = "Sedan", wagon = "Wagon", pickup = "Pickup", hatch = "Hatchback" }
-- A player's number and car until they pick their own (Crash Callahan's card).
function Rules.defaultNumber(userId: number): number
	return (math.abs(userId) % 99) + 1
end
function Rules.defaultKind(userId: number): string
	return Rules.KINDS[(math.floor(math.abs(userId) / 7) % #Rules.KINDS) + 1]
end
function Rules.validNumber(n: any): boolean
	return type(n) == "number" and n == math.floor(n) and n >= 1 and n <= 99
end
function Rules.validKind(k: any): boolean
	return type(k) == "string" and table.find(Rules.KINDS, k) ~= nil
end

-- The Scrap Crew: the venue's own drivers who fill a match's empty spots. temper: how they drive
-- ("bully" goes for the healthiest car, "sneak" lines up rear hits, "wild" picks anyone and
-- swerves, "steady" picks the nearest).
Rules.CREW = {
	{ name = "Dizzy Dent", number = 7, kind = "sedan", color = "#e53935", temper = "wild" },
	{ name = "Mad Molly", number = 13, kind = "wagon", color = "#8e24aa", temper = "bully" },
	{ name = "Tin Can Tom", number = 22, kind = "hatch", color = "#43a047", temper = "steady" },
	{ name = "Crumple Kate", number = 31, kind = "pickup", color = "#fb8c00", temper = "sneak" },
	{ name = "Rivet Rhonda", number = 44, kind = "sedan", color = "#1e88e5", temper = "bully" },
	{ name = "Ruckus Ray", number = 58, kind = "pickup", color = "#fdd835", temper = "wild" },
	{ name = "Clanky Clive", number = 66, kind = "wagon", color = "#00acc1", temper = "steady" },
	{ name = "Gravel Gert", number = 89, kind = "hatch", color = "#6d4c41", temper = "sneak" },
}

-- ── Pay (Kegan's numbers, 2026-12-25) ──────────────────────────────────────────────────────────
Rules.PAY = {
	finish = { coins = 200, xp = 10, gems = 0 }, -- every player who finishes a match
	wreckPlayer = { coins = 400, xp = 20, gems = 0 }, -- each player you wreck (once a 10 min each)
	wreckCrew = { coins = 200, xp = 10, gems = 0 }, -- each Scrap Crew car you wreck
	win = { coins = 1600, xp = 80, gems = 5 }, -- the win, with another real player in the match
	winCrew = { coins = 800, xp = 40, gems = 0 }, -- the win against only the Scrap Crew
}

-- What a player's match pays: finished (they were in it at the end, wrecked or not), the players
-- and crew cars they wrecked (players already wrecked by them in the last 10 minutes left out by
-- the caller), whether they won, and whether another real player was in it.
function Rules.payFor(finished: boolean, players: number, crew: number, won: boolean, versusPlayers: boolean): { coins: number, xp: number, gems: number }
	local P = Rules.PAY
	local coins, xp, gems = 0, 0, 0
	local function add(p: { coins: number, xp: number, gems: number }, n: number)
		coins += p.coins * n
		xp += p.xp * n
		gems += p.gems * n
	end
	if finished then
		add(P.finish, 1)
	end
	add(P.wreckPlayer, players)
	add(P.wreckCrew, crew)
	if won then
		add(if versusPlayers then P.win else P.winCrew, 1)
	end
	return { coins = coins, xp = xp, gems = gems }
end

-- Who wins: the last car running; if time ran out, the most health (ties: the most wrecks, then
-- the most damage dealt). cars: { { id, health, wrecks, dealt, out (wrecked at, or nil) } }.
-- Returns the cars in finishing order (the winner first).
function Rules.order(cars: { any }): { any }
	local list = table.clone(cars)
	table.sort(list, function(a, b)
		local aIn, bIn = a.health > 0, b.health > 0
		if aIn ~= bIn then
			return aIn
		end
		if aIn then
			if a.health ~= b.health then
				return a.health > b.health
			end
		else
			-- Wrecked later finishes higher. (Two wrecked at once: the bigger last hit first.)
			if (a.out or 0) ~= (b.out or 0) then
				return (a.out or 0) > (b.out or 0)
			end
			if (a.lastHit or 0) ~= (b.lastHit or 0) then
				return (a.lastHit or 0) > (b.lastHit or 0)
			end
		end
		if a.wrecks ~= b.wrecks then
			return a.wrecks > b.wrecks
		end
		if a.dealt ~= b.dealt then
			return a.dealt > b.dealt
		end
		return tostring(a.id) < tostring(b.id)
	end)
	return list
end

-- ── Career milestones (once each; Kegan's approved plan, 2026-12-25) ──────────────────────────
-- 25 wrecks: DEMOLISHER and 50 gems. 10 wins: LAST ONE RUNNING and 100 gems. 50 wins: the Scrap
-- Sparks aura (x1.3 luck, shared/RollOdds) and 250 gems. 100 wins: the Ironjaw (tools/rollcars;
-- until a publish puts it in the game data, catch-up gives it later), DERBY LEGEND and 500 gems.
-- Wrecks are the ones that pay (Rules.REPAY: the same player once in 10 minutes), wins any match won.
export type Career = { wins: number, wrecks: number, ms: number }
export type Milestone = { key: string, bit: number, wins: number?, wrecks: number?, title: string?, gems: number, aura: string?, car: string?, icon: string, words: string }
Rules.MILESTONES = {
	{ key = "demolisher", bit = 1, wrecks = 25, title = "Demolisher", gems = 50, icon = "💥", words = "Wreck 25 cars" },
	{ key = "lastone", bit = 2, wins = 10, title = "Last One Running", gems = 100, icon = "🏁", words = "Win 10 derbies" },
	{ key = "sparks", bit = 4, wins = 50, aura = "scrapsparks", gems = 250, icon = "✨", words = "Win 50 derbies" },
	{ key = "legend", bit = 8, wins = 100, title = "Derby Legend", gems = 500, car = "ironjaw", icon = "🏆", words = "Win 100 derbies" },
} :: { Milestone }

function Rules.career(raw: any): Career
	local r = if type(raw) == "table" then raw else {}
	local function n(v: any): number
		return if type(v) == "number" and v == v and v >= 0 then math.floor(v) else 0
	end
	return { wins = n(r.wins), wrecks = n(r.wrecks), ms = n(r.ms) }
end

-- How far a career is toward a milestone: (have, need).
function Rules.goal(c: Career, m: Milestone): (number, number)
	if m.wins then
		return math.min(c.wins, m.wins), m.wins
	end
	local need = m.wrecks or 1
	return math.min(c.wrecks, need), need
end

-- Milestones this career has reached and not been given (their indexes in MILESTONES).
function Rules.due(c: Career): { number }
	local out = {}
	for i, m in Rules.MILESTONES do
		if bit32.band(c.ms, m.bit) == 0 then
			local have, need = Rules.goal(c, m)
			if have >= need then
				table.insert(out, i)
			end
		end
	end
	return out
end

-- The weekly Most Wrecks board at the pits (bragging only, no prize): each player's wrecks this
-- week (Monday to Monday, UTC), most first.
Rules.BOARD_TOP = 8
Rules.BOARD_ATTR = "DerbyBoard" -- the rows, as JSON, on the remotes folder (server/Derby)

return Rules
