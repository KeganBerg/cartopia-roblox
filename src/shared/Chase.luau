--!strict
-- Police chases in Velora City and Downtown Highvale (Kegan's pick and approved prizes,
-- 2026-12-23). Break the law where a police car can see it and you're wanted (as in GTA the police
-- let small stuff go: Chase.crime, Kegan 2026-12-28: "it's too easy to tip them off"): one star at
-- first, one more for every crime the police see after that, and one more for every STAR_EVERY seconds
-- the chase goes on, up to five. Each star sends another police car (and from three stars on,
-- roadblocks, spike strips and a helicopter). Out of every police car's sight they only know
-- where they last saw you and search round there: stay out of sight for loseTime seconds, or hide
-- in one of Velora's multi-storey car parks, and you win the bounty. Stop beside them, or run for
-- it on foot, and an officer gets out and comes for you (client/PoliceOfficers): held by one until
-- the bar fills, you're busted (the bounty's gone; your own coins never are). Drive off or outrun
-- them and it empties (Kegan, 2026-12-28: "got busted way too fast, make it like GTA").
--
--   client/Police      the chase on this player's screen (crimes, police cars, the HUD)
--   server/Chase       checks and pays the bounty, the titles, the weekly MOST WANTED board
--   client/Popups/ChasePrize  the ESCAPED card
--
-- Plain arithmetic (the rules, the prizes, the street grid's routes), so the tests can use it.

local env = (getfenv(1) :: any)
local function shared(name: string): any
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end
local CityStreets = shared("CityStreets")

local Chase = {}

Chase.MAX = 5
Chase.STAR_EVERY = 45 -- seconds of chase for each star past the crimes'
Chase.CRIME_GAP = 3 -- seconds: crimes closer together than this count once
Chase.SEE = 300 -- studs: how far a police car sees a crime (in its line of sight)
-- What it takes to be wanted in the first place. Knocks, scrapes, speeding and red lights are
-- nothing to them. Each thing that isn't adds to how fed up they are (0 to 1, Chase.crime), and
-- that wears off: at 1 you're wanted.
Chase.CALM = 0.02 -- a second: how fast it wears off
Chase.RAM = 50 -- studs a second: a city car hit slower than this is a knock...
Chase.RAM_HARD = 80 -- ...and at this, a wreck
Chase.RUN_OVER = 30 -- someone on foot hit slower than this was only bumped into
Chase.COP_BUMP = 20 -- a police car hit slower than this is let go...
Chase.COP_RAM = 45 -- ...and this hard, they're after you there and then
Chase.LOSE_TIME = 20 -- seconds out of every police car's sight to lose them at one star...
Chase.LOSE_MORE = 5 -- ...and this much longer for each star more (they search harder)
Chase.SEARCH_SEE = 170 -- studs: how far ahead a police car searching for you sees...
Chase.SEARCH_BACK = 45 -- ...and how far to its sides and behind
Chase.HIDE_TIME = 8 -- seconds in a car park, no police car near, to be clear
Chase.HIDE_CLEAR = 60 -- studs: no police car this near for the car park to hide you
Chase.BUST_GRACE = 6 -- seconds: nobody's arrested in a chase younger than this
Chase.PULL_UP = 26 -- studs: a police car this near a stopped (or running) you stops, its officer out
Chase.LEASH = 130 -- studs from their car an officer runs after you
Chase.DOOR = 9.5 -- studs: an officer this near your car's middle is at its door
Chase.GRAB = 5.5 -- studs: an officer this near has hold of you, on foot
Chase.BUST_SPEED = 10 -- studs a second: any faster in a car and nobody can hold you
Chase.BREAK_TIME = 1 -- seconds for a full bust bar to empty once you break free
-- A player on duty as police (server/Chase judges those): their car this near yours, you nearly
-- stopped, this long.
Chase.BUST_NEAR = 22
Chase.BUST_TIME = 5
Chase.SPIKE_TIME = 4 -- seconds a spike strip slows you
Chase.SPIKE_SLOW = 0.55 -- to this much of your speed
Chase.GIVE_UP = 450 -- studs past the city's outer streets: the police don't follow you further

-- Police cars after you at each star (a phone's game keeps to PHONE_MOST), and what's new.
Chase.COPS = { 1, 2, 3, 4, 5 }
Chase.PHONE_MOST = 3
Chase.PIT_FROM = 2 -- stars: they try to spin you out with a bump from the side
Chase.BLOCK_FROM = 3 -- roadblocks ahead
Chase.SPIKE_FROM = 4 -- spike strips
Chase.HELI_FROM = 5 -- the helicopter and its spotlight

-- The police cars' top speed: your car's own (without boost) times this, more with each star, so
-- a boost on a straight gets you away and a slow corner lets them catch up.
function Chase.copTop(yourTop: number, stars: number): number
	return yourTop * (1.02 + 0.05 * (math.clamp(stars, 1, Chase.MAX) - 1))
end

-- Seconds out of sight to lose them at `stars`.
function Chase.loseTime(stars: number): number
	return Chase.LOSE_TIME + Chase.LOSE_MORE * (math.clamp(stars, 1, Chase.MAX) - 1)
end

-- How fast an officer runs: always slower than you sprint (26 studs a second, client/GetIn),
-- always faster than you walk (16).
function Chase.officerSpeed(stars: number): number
	return 18 + (math.clamp(stars, 1, Chase.MAX) - 1)
end

-- Seconds an officer has to hold you: in your car, or (quicker) on foot.
function Chase.holdTime(stars: number, foot: boolean): number
	local more = math.clamp(stars, 1, Chase.MAX) - 1
	return if foot then 4 - 0.25 * more else 6 - 0.4 * more
end

-- The bust bar (0 to 1) after dt more seconds, `held` or free of them.
function Chase.bust(fill: number, held: boolean, stars: number, foot: boolean, dt: number): number
	if held then
		return math.min(1, fill + dt / Chase.holdTime(stars, foot))
	end
	return math.max(0, fill - dt / Chase.BREAK_TIME)
end

-- The player's own part of a bump `closing` studs a second hard: how fast they (going vx, vz) were
-- driving at what's (dx, dz) away. Someone driving into them is never their crime.
function Chase.own(vx: number, vz: number, dx: number, dz: number, closing: number): number
	local dist = math.sqrt(dx * dx + dz * dz)
	return if dist > 0.1 then math.clamp((vx * dx + vz * dz) / dist, 0, math.max(0, closing)) else 0
end

-- How much a crime adds to how fed up the police who see it are (1: wanted at once, 0: let go).
-- "ram" a city car, "walker" someone on foot, "cop" a police car, hit at `speed` studs a second.
function Chase.crime(kind: string, speed: number): number
	if kind == "cop" then
		return if speed >= Chase.COP_RAM then 1 elseif speed >= Chase.COP_BUMP then 0.5 else 0
	elseif kind == "walker" then
		return if speed >= Chase.RUN_OVER then 0.6 else 0
	elseif kind == "ram" then
		return if speed >= Chase.RAM_HARD then 0.55 elseif speed >= Chase.RAM then 0.4 else 0
	end
	return 0
end

-- Whether a police car heading (fx, fz) that's searching for you (or only passing by, not after
-- anyone) could spot you, or what you did, (dx, dz) away: far
-- ahead of it, but only close by to its sides and behind.
function Chase.spots(dx: number, dz: number, fx: number, fz: number): boolean
	local dist = math.sqrt(dx * dx + dz * dz)
	if dist <= Chase.SEARCH_BACK then
		return true
	end
	return dist <= Chase.SEARCH_SEE and (dx * fx + dz * fz) / dist > 0.6
end

function Chase.cops(stars: number, phone: boolean): number
	local n = Chase.COPS[math.clamp(stars, 1, Chase.MAX)]
	return if phone then math.min(n, Chase.PHONE_MOST) else n
end

---------------------------------------------------------------------------------------------------
-- Prizes (Kegan approved 2026-12-23): coins grow with the player's level like the side quests'
-- (400 a star-unit at level 10), XP as the table, gems at five stars, two titles, and the Vandal
-- getaway car for ten five-star escapes.

local MULT = { 1, 2.5, 4.5, 8, 15 }
local XP = { 30, 50, 90, 140, 220 }
Chase.GEMS_AT_5 = 15
Chase.CAR = "vandal"
Chase.CAR_AFTER = 10 -- five-star escapes for the Vandal

-- One star's worth of coins at this level: 150 + 25 a level (400 at level 10).
function Chase.unit(level: number): number
	return 150 + 25 * math.max(1, math.floor(level))
end

export type Pay = { coins: number, xp: number, gems: number }

function Chase.pay(stars: number, level: number): Pay
	local n = math.clamp(math.floor(stars), 1, Chase.MAX)
	return {
		coins = math.floor(Chase.unit(level) * MULT[n] + 0.5),
		xp = XP[n],
		gems = if n >= Chase.MAX then Chase.GEMS_AT_5 else 0,
	}
end

-- The titles, best last: the first three-star escape, the first five-star one.
Chase.TITLES = { "Getaway Driver", "Most Wanted" }
Chase.TITLE_AT = { 3, 5 }

-- The best title a record has earned (its index in TITLES), or 0.
function Chase.titleOf(rec: Record?): number
	return if rec then math.clamp(rec.title or 0, 0, #Chase.TITLES) else 0
end

---------------------------------------------------------------------------------------------------
-- Player cops (build 2, Kegan approved 2026-12-23): GO ON DUTY at Velora's police station and you
-- drive the city's police car; box in a wanted player until they stop and they're busted, and the
-- game (never the wanted player) pays you half their bounty. TOP COP after 10 busts, the Velora PD
-- Cruiser to keep after 25.

Chase.COP_TITLE = "Top Cop"
Chase.COP_TITLE_AT = 10 -- busts of wanted players for TOP COP
Chase.CRUISER = "pdcruiser"
Chase.CRUISER_AT = 25 -- busts for the Velora PD Cruiser
Chase.COP_PI = 100 -- the duty car's PI at least (or the cop's own best car's, if higher)
Chase.ARREST_MIN = 6 -- seconds: a chase this young can't be busted by a player cop yet
Chase.PAIR_GAP = 120 -- seconds: a cop is paid for busting the same player at most this often
Chase.ARREST_GAP = 20 -- seconds: and for any bust at most this often
Chase.DUTY_NEAR = 14 -- studs from the station's door to go on duty

-- What a player cop wins for busting a player wanted at `stars`: half the bounty's coins and XP
-- (at the cop's own level), no gems.
function Chase.copPay(stars: number, level: number): Pay
	local p = Chase.pay(stars, level)
	return { coins = math.floor(p.coins / 2), xp = math.floor(p.xp / 2), gems = 0 }
end

---------------------------------------------------------------------------------------------------
-- A player's chase record (server/Chase keeps it in the "Chase_v1" DataStore).

export type Record = {
	escapes: number, -- escapes, any stars
	fives: number, -- five-star escapes (the Vandal's count)
	busts: number, -- times busted
	title: number, -- best title earned (index in TITLES)
	best5: number, -- longest seconds survived at five stars in one chase
	car: boolean?, -- the Vandal's been given
	arrests: number, -- wanted players busted as a cop
	topCop: boolean?, -- TOP COP earned
	cruiser: boolean?, -- the Velora PD Cruiser's been given
}

function Chase.fresh(): Record
	return { escapes = 0, fives = 0, busts = 0, title = 0, best5 = 0, car = nil, arrests = 0, topCop = nil, cruiser = nil }
end

function Chase.clean(raw: any): Record
	local r = Chase.fresh()
	if type(raw) ~= "table" then
		return r
	end
	local function n(v: any, hi: number): number
		return if type(v) == "number" and v == v then math.clamp(math.floor(v), 0, hi) else 0
	end
	r.escapes = n(raw.escapes, 1e9)
	r.fives = n(raw.fives, 1e9)
	r.busts = n(raw.busts, 1e9)
	r.title = n(raw.title, #Chase.TITLES)
	r.best5 = n(raw.best5, 86400)
	r.car = if raw.car == true then true else nil
	r.arrests = n(raw.arrests, 1e9)
	r.topCop = if raw.topCop == true then true else nil
	r.cruiser = if raw.cruiser == true then true else nil
	return r
end

-- What an escape at `stars` (having lasted `five` seconds at five stars) changes in a record:
-- the new record, and the title earned by it (its index, or nil if none new).
function Chase.escape(rec: Record, stars: number, five: number): (Record, number?)
	local r = table.clone(rec)
	r.escapes += 1
	local n = math.clamp(math.floor(stars), 1, Chase.MAX)
	if n >= Chase.MAX then
		r.fives += 1
		r.best5 = math.max(r.best5, math.floor(five))
	end
	local got: number? = nil
	for i = #Chase.TITLES, 1, -1 do
		if n >= Chase.TITLE_AT[i] then
			if r.title < i then
				r.title = i
				got = i
			end
			break
		end
	end
	return r, got
end

-- What a cop's bust changes in their record: the new record, and whether it earned TOP COP.
function Chase.arrest(rec: Record): (Record, boolean)
	local r = table.clone(rec)
	r.arrests += 1
	if r.arrests >= Chase.COP_TITLE_AT and not r.topCop then
		r.topCop = true
		return r, true
	end
	return r, false
end

-- Whether a record's earned the Velora PD Cruiser and not had it yet.
function Chase.cruiserDue(rec: Record): boolean
	return rec.arrests >= Chase.CRUISER_AT and not rec.cruiser
end

-- Whether a record's earned the Vandal and not had it yet.
function Chase.carDue(rec: Record): boolean
	return rec.fives >= Chase.CAR_AFTER and not rec.car
end

---------------------------------------------------------------------------------------------------
-- The server's checks on what a client says happened (it can't see the chase: the police are
-- drawn on each player's own screen). A star can't come sooner than MIN_STAR seconds after the
-- last, nor an escape sooner than LOSE_TIME into the chase, and paid escapes are ESCAPE_GAP apart.

Chase.MIN_STAR = 2.5
Chase.ESCAPE_GAP = 25

-- The most stars a chase that started `age` seconds ago can have reached.
function Chase.mostStars(age: number): number
	return math.clamp(1 + math.floor(math.max(0, age) / Chase.MIN_STAR), 1, Chase.MAX)
end

---------------------------------------------------------------------------------------------------
-- The streets: where the police can drive (between the kerbs of a city's streets) and the way
-- along them from one place to another. In a district's own frame (shared/CityStreets: x across,
-- z along).

-- How far in from the kerbs the police keep (clear of the cars parked at Highvale's kerbs).
Chase.KERB_IN = 5

local function nearestIndex(list: { number }, v: number): number
	local best, bi = math.huge, 1
	for i, l in list do
		local d = math.abs(l - v)
		if d < best then
			best, bi = d, i
		end
	end
	return bi
end

local function halfOf(d: any, along: string, line: number, s: number): number
	return math.max(4, CityStreets.halfAt(d, along, line, s) - Chase.KERB_IN)
end

local function open(d: any, along: string, line: number, s: number): boolean
	local f = d.closed
	return not (f and f(along, line, s))
end

-- Whether local (x, z) is on one of the district's streets (between its kerbs, less KERB_IN).
function Chase.onStreet(d: any, x: number, z: number): boolean
	if x < d.xs[1] - 30 or x > d.xs[#d.xs] + 30 or z < d.zs[1] - 30 or z > d.zs[#d.zs] + 30 then
		return false
	end
	local xi = d.xs[nearestIndex(d.xs, x)]
	if math.abs(x - xi) <= halfOf(d, "z", xi, z) and z >= d.zs[1] - 20 and z <= d.zs[#d.zs] + 20 and open(d, "z", xi, z) then
		return true
	end
	local zj = d.zs[nearestIndex(d.zs, z)]
	return math.abs(z - zj) <= halfOf(d, "x", zj, x) and x >= d.xs[1] - 20 and x <= d.xs[#d.xs] + 20 and open(d, "x", zj, x)
end

-- The nearest point on a street to local (x, z) (itself if it's on one).
function Chase.toStreet(d: any, x: number, z: number): (number, number)
	if Chase.onStreet(d, x, z) then
		return x, z
	end
	local best, bx, bz = math.huge, x, z
	local cz = math.clamp(z, d.zs[1], d.zs[#d.zs])
	local cx = math.clamp(x, d.xs[1], d.xs[#d.xs])
	for _, xi in d.xs do
		local h = halfOf(d, "z", xi, cz)
		local px = math.clamp(x, xi - h, xi + h)
		local dist = math.abs(px - x) + math.abs(cz - z)
		if dist < best and open(d, "z", xi, cz) then
			best, bx, bz = dist, px, cz
		end
	end
	for _, zj in d.zs do
		local h = halfOf(d, "x", zj, cx)
		local pz = math.clamp(z, zj - h, zj + h)
		local dist = math.abs(cx - x) + math.abs(pz - z)
		if dist < best and open(d, "x", zj, cx) then
			best, bx, bz = dist, cx, pz
		end
	end
	return bx, bz
end

-- The crossing nearest local (x, z): its indices into xs and zs.
function Chase.crossing(d: any, x: number, z: number): (number, number)
	return nearestIndex(d.xs, x), nearestIndex(d.zs, z)
end

-- The key of the stretch of street between neighbouring crossings (i, j) and (i2, j2), either way
-- round. A district's `blocked` set (by these keys) closes stretches to the routes: the story's
-- Chrome Kings roadblocks (shared/Story, client/Story), while one of its fares is under way.
function Chase.stretch(i: number, j: number, i2: number, j2: number): string
	if i2 < i or j2 < j then
		i, j, i2, j2 = i2, j2, i, j
	end
	return `{i},{j},{i2},{j2}`
end

-- Whether the stretch of street between neighbouring crossings (i, j) and (i2, j2) is open.
local function link(d: any, i: number, j: number, i2: number, j2: number): boolean
	local blocked = d.blocked
	if blocked and blocked[Chase.stretch(i, j, i2, j2)] then
		return false
	end
	if i == i2 then
		local x = d.xs[i]
		return open(d, "z", x, (d.zs[j] + d.zs[j2]) / 2)
	end
	local z = d.zs[j]
	return open(d, "x", z, (d.xs[i] + d.xs[i2]) / 2)
end

-- The way along the streets from local (x0, z0) to (x1, z1): the crossings to drive through, in
-- order, as local { x, z } points, ending at (x1, z1) itself (put on its street). Shortest by
-- distance along the streets (Dijkstra over the grid's crossings; a few hundred of them).
function Chase.route(d: any, x0: number, z0: number, x1: number, z1: number): { { number } }
	local nx, nz = #d.xs, #d.zs
	local function id(i: number, j: number): number
		return (i - 1) * nz + j
	end
	local si, sj = Chase.crossing(d, x0, z0)
	local ti, tj = Chase.crossing(d, x1, z1)
	local dist: { [number]: number } = { [id(si, sj)] = 0 }
	local prev: { [number]: number } = {}
	local done: { [number]: boolean } = {}
	local goal = id(ti, tj)
	while true do
		local best, bn = math.huge, nil :: number?
		for n, dd in dist do
			if not done[n] and dd < best then
				best, bn = dd, n
			end
		end
		if not bn or bn == goal then
			break
		end
		local cur = bn :: number
		done[cur] = true
		local i, j = (cur - 1) // nz + 1, (cur - 1) % nz + 1
		for _, o in { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } do
			local i2, j2 = i + o[1], j + o[2]
			if i2 >= 1 and i2 <= nx and j2 >= 1 and j2 <= nz and link(d, i, j, i2, j2) then
				local n2 = id(i2, j2)
				local step = math.abs(d.xs[i2] - d.xs[i]) + math.abs(d.zs[j2] - d.zs[j])
				if not done[n2] and best + step < (dist[n2] or math.huge) then
					dist[n2] = best + step
					prev[n2] = cur
				end
			end
		end
	end
	local out: { { number } } = {}
	local ex, ez = Chase.toStreet(d, x1, z1)
	table.insert(out, { ex, ez })
	if dist[goal] == nil then
		return out
	end
	local n: number? = goal
	while n do
		local i, j = (n - 1) // nz + 1, (n - 1) % nz + 1
		table.insert(out, 1, { d.xs[i], d.zs[j] })
		n = prev[n]
	end
	-- (The first crossing is where it starts from: skipped when it's already there, or already on
	-- the street from it to the next one, past it. From a street across that one, it's kept: the
	-- way turns there.)
	if #out > 1 then
		local f, s = out[1], out[2]
		local ax, az = s[1] - f[1], s[2] - f[2]
		local bx, bz = x0 - f[1], z0 - f[2]
		local len = math.sqrt(ax * ax + az * az)
		local along = (ax * bx + az * bz) / math.max(1e-6, len)
		local off = math.abs(ax * bz - az * bx) / math.max(1e-6, len)
		if (bx * bx + bz * bz) < 30 * 30 or (along > 0 and off < 30) then
			table.remove(out, 1)
		end
	end
	return out
end

-- Seconds as "m:ss".
function Chase.clock(t: number): string
	local s = math.max(0, math.floor(t))
	return string.format("%d:%02d", s // 60, s % 60)
end

-- Thousands with commas: 12345 -> "12,345".
function Chase.commas(n: number): string
	local s = tostring(math.floor(n))
	local out = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
	if out:sub(1, 1) == "," then
		out = out:sub(2)
	end
	return out
end

return Chase
