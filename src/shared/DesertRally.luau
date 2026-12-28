--!strict
-- The Sundown Badlands' canyon rally (desert step 3 of Kegan's approved plan, 2026-12-25): solo
-- point-to-point stages against the clock on the rally's dirt track (shared/Desert.RALLY), each
-- with Bronze, Silver and Gold times, and three ghost rivals who drive it with you at those paces.
--
--   Mesa Sprint      from Rally HQ at the Mesa Road's end, round Eagle Mesa and back between the
--                    Redrock Mesas
--   Rattlesnake Run  on past Gulch City's back, round the hairpin and down Rattlesnake Canyon, over
--                    the old railway
--   Hoodoo Havoc     through Hoodoo Valley's spires and over the Dune Sea's crests to Bone Ridge
--   Championship     the whole track in one go, opened by Silver on all three stages
--
-- Prizes (approved): each first Gold pays 10,000 coins; Gold on all four gives the Dust Devil (a
-- rally car to keep, PI 114), 50,000 coins and the title Canyon Rally Champ.
--
-- The race itself runs as Mango Key's do (server/IslandRaces, client/IslandRaces build both from a
-- course module like this one): the start arch's prompt, the car put on the line, a countdown, the
-- server keeping time checkpoint by checkpoint; client/Trials draws the rings and the timer, and
-- client/IslandRaces the ghosts (DesertRally.ghostAt).
--
-- Plain arithmetic, so the tests and preview tools can use it.

local function shared(name: string): any
	local env = (getfenv(1) :: any)
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end

local Desert = shared("Desert")
local Kit = shared("IslandKit")
local CarFeel = shared("CarFeel")
local RivalDriver = shared("RivalDriver")

local Rally = {}

type Piece = { [string]: any }

local HALF_PI = math.pi / 2

-- What the race code and cards call it.
Rally.KIND = "desert"
Rally.WORD = "stages"

-- Medals, best first (the same as Mango Key's).
Rally.MEDALS = { "gold", "silver", "bronze" }
Rally.MEDAL_NAME = { gold = "GOLD", silver = "SILVER", bronze = "BRONZE" }
Rally.MEDAL_COLOR = { gold = "#ffd23f", silver = "#dfe6ee", bronze = "#e0915a" }
Rally.RANK = { gold = 3, silver = 2, bronze = 1 }

-- The prizes (Kegan's approved plan).
Rally.FIRST_GOLD = 10000
-- (color: the paint it comes in, its first colour in tools/rollcars, as the menus show it.)
Rally.ALL_GOLD = { car = "dustdevil", carName = "Dust Devil", coins = 50000, title = "Canyon Rally Champ", color = "#f2f2ee" }
Rally.ALL_HEAD = "Gold on every stage!"

Rally.COUNT = 3 -- seconds of countdown
Rally.LOST = 45 -- seconds without the next checkpoint: the run is called off
Rally.JUMP = 400 -- studs in one look: a warp, not driving
Rally.REACH = 40 -- how close to the start arch the race can be started
Rally.STEP = 220 -- the longest gap between checkpoints along a stage

-- The ghost rivals: who sets each medal's pace (invented names).
Rally.RIVALS = { gold = "Sidewinder Sal", silver = "Dusty Rhodes", bronze = "Cactus Carl" }

export type Race = {
	id: string,
	name: string,
	color: string,
	times: { gold: number, silver: number, bronze: number }, -- seconds
	radius: number,
	laps: number,
	rental: string?,
	needs: string?, -- "silver": opened by Silver (or better) on every stage
}
-- Keep ids stable: medals and best times are saved under them. The times come from a driving bot
-- (Rally.botTime: a PI 100 car flat out with boost, braking for each bend as hard as it can turn);
-- Gold is about 15% over it, Silver 20% over Gold, Bronze 55% over Gold (Mango Key's spacing).
Rally.LIST = {
	{ id = "mesa", name = "Mesa Sprint", color = "#ff9628", times = { gold = 28, silver = 34, bronze = 43 }, radius = 26, laps = 1 },
	{ id = "rattle", name = "Rattlesnake Run", color = "#ec4040", times = { gold = 22, silver = 26, bronze = 34 }, radius = 26, laps = 1 },
	{ id = "hoodoo", name = "Hoodoo Havoc", color = "#aa5ce8", times = { gold = 22, silver = 26, bronze = 34 }, radius = 26, laps = 1 },
	{ id = "champ", name = "Sundown Championship", color = "#ffd23f", times = { gold = 71, silver = 85, bronze = 110 }, radius = 26, laps = 1, needs = "silver" },
} :: { Race }

function Rally.get(id: any): Race?
	for _, r in Rally.LIST do
		if r.id == id then
			return r
		end
	end
	return nil
end

function Rally.medal(race: Race, secs: number): string?
	for _, m in Rally.MEDALS do
		if secs <= (race.times :: any)[m] then
			return m
		end
	end
	return nil
end

function Rally.medalKey(id: string): string
	return `desertRally.{id}`
end
function Rally.bestKey(id: string): string
	return `desertBest.{id}`
end
Rally.ALL_KEY = "desertRally.all"
Rally.CAR_KEY = "desertRally.car"

function Rally.clock(ms: number): string
	local secs = ms / 1000
	return string.format("%d:%05.2f", math.floor(secs / 60), secs % 60)
end

-- A player's DesertMedals attribute (server/IslandRaces medals for this course).
function Rally.decode(s: any): { [string]: { rank: number, best: number? } }
	local out = {}
	for _, r in Rally.LIST do
		out[r.id] = { rank = 0 }
	end
	if type(s) ~= "string" then
		return out
	end
	for id, rank, best in string.gmatch(s, "(%w+)=(%d+):(%d+)") do
		if out[id] then
			local b = tonumber(best) or 0
			out[id] = { rank = tonumber(rank) or 0, best = if b > 0 then b else nil }
		end
	end
	return out
end

function Rally.medalOf(rank: number): string?
	return if rank >= 3 then "gold" elseif rank == 2 then "silver" elseif rank == 1 then "bronze" else nil
end

-- Whether a race is still shut for these medals (Rally.decode's shape, or ranks by id): the
-- Championship until Silver on every stage. Returns the stages still short of it.
function Rally.locked(race: Race, medals: { [string]: any }): { string }?
	if race.needs ~= "silver" then
		return nil
	end
	local short = {}
	for _, r in Rally.LIST do
		if not r.needs then
			local m = medals[r.id]
			local rank = if type(m) == "table" then m.rank or 0 elseif type(m) == "number" then m else 0
			if rank < Rally.RANK.silver then
				table.insert(short, r.id)
			end
		end
	end
	return if #short > 0 then short else nil
end

-- ---- The stages along the track ----------------------------------------------------------------

-- Where each stage starts and ends along the track (studs), found once from these places on it:
-- Mesa Sprint's finish by the mesas' south end, Rattlesnake Run's past the railway crossing; each
-- next stage starts GAP after the last one's finish line, so their arches stand apart.
local MESA_END = { 1150, 10470 }
local RATTLE_END = { 530, 11305 }
local GAP = 70
-- (The Championship's own gold arch stands at the track's very start, Mesa Sprint's this far on.)
local CHAMP_LEAD = 80
local ranges: { [string]: { number } }? = nil
local function nearestS(u: number, v: number): number
	local pts = Desert.trackPoints()
	local best, s = math.huge, 0
	for _, p in pts do
		local d = (p[1] - u) ^ 2 + (p[2] - v) ^ 2
		if d < best then
			best, s = d, p[4]
		end
	end
	return s
end
function Rally.range(race: Race): (number, number)
	if not ranges then
		local _, len = Desert.trackPoints()
		local a, b = nearestS(MESA_END[1], MESA_END[2]), nearestS(RATTLE_END[1], RATTLE_END[2])
		ranges = { mesa = { CHAMP_LEAD, a }, rattle = { a + GAP, b }, hoodoo = { b + GAP, len }, champ = { 0, len } }
	end
	local r = (ranges :: any)[race.id]
	return r[1], r[2]
end

-- A stage's middle line: { x, y, z, dx, dz } every TRACK_STEP studs from its start line to its finish.
local paths: { [string]: { { number } } } = {}
function Rally.path(race: Race): { { number } }
	local cached = paths[race.id]
	if cached then
		return cached
	end
	local p: { { number } } = {}
	local s0, s1 = Rally.range(race)
	local R2 = math.sqrt(0.5)
	for _, q in Desert.trackPoints() do
		if q[4] >= s0 - 0.01 and q[4] <= s1 + 0.01 then
			local x, z = Desert.toWorld(q[1], q[2])
			-- (Its way, (tu, tv) in the desert's frame, as the world's.)
			table.insert(p, { x, q[3], z, (q[6] + q[5]) * R2, (q[6] - q[5]) * R2, q[4] })
		end
	end
	paths[race.id] = p
	return p
end

function Rally.length(race: Race): number
	local s0, s1 = Rally.range(race)
	return s1 - s0
end

-- How sharply the track bends at point i of a path: radius (studs, huge when straight) and which
-- way (1 right, -1 left), over a window of w points each side.
local function bendAt(p: { { number } }, i: number, w: number): (number, number)
	local a, b = p[math.max(1, i - w)], p[math.min(#p, i + w)]
	local cross = a[4] * b[5] - a[5] * b[4]
	local dot = a[4] * b[4] + a[5] * b[5]
	local turn = math.atan2(cross, dot)
	local span = (math.min(#p, i + w) - math.max(1, i - w)) * Desert.TRACK_STEP
	-- (Turning from +z toward -x, the driver's right, is a positive cross.)
	return span / math.max(math.abs(turn), 1e-6), if turn > 0 then 1 else -1
end
Rally.bendAt = bendAt

-- The checkpoints, in order (the last the finish): every STEP studs, and at each tight bend's
-- apex (so the hairpin can't be cut).
local cps: { [string]: { { number } } } = {}
function Rally.checkpoints(race: Race): { { number } }
	local cached = cps[race.id]
	if cached then
		return cached
	end
	local c: { { number } } = {}
	local p = Rally.path(race)
	local run = 0
	local apex: { [number]: boolean } = {}
	local i = 2
	while i < #p do
		local r = bendAt(p, i, 3)
		if r < 70 then
			local j, best, at = i, r, i
			while j < #p and bendAt(p, j, 3) < 70 do
				local rj = bendAt(p, j, 3)
				if rj < best then
					best, at = rj, j
				end
				j += 1
			end
			apex[at] = true
			i = j
		else
			i += 1
		end
	end
	for k = 2, #p - 1 do
		run += Desert.TRACK_STEP
		if run >= Rally.STEP or apex[k] then
			-- (An apex just after an ordinary checkpoint takes its place.)
			local last = c[#c]
			if apex[k] and last and run < 60 then
				c[#c] = p[k]
			else
				table.insert(c, p[k])
			end
			run = 0
		end
	end
	table.insert(c, p[#p])
	cps[race.id] = c
	return c
end

-- Where the car is put to start: on the middle line, 16 studs behind the start line, facing along.
function Rally.startSpot(race: Race): (number, number, number, number, number)
	local p = Rally.path(race)[1]
	local back = 16
	local x, z = p[1] - p[4] * back, p[3] - p[5] * back
	local u, v = Desert.frame(x, z)
	local _, y = Desert.track(u, v)
	return x, y, z, p[4], p[5]
end

function Rally.arch(race: Race): (number, number, number, number)
	local p = Rally.path(race)[1]
	return p[1], p[2], p[3], math.atan2(p[4], p[5])
end

function Rally.half(_race: Race): number
	return Desert.TRACK_HALF
end

-- The best-time board: beside the start line, its face toward the cars waiting on the line.
Rally.BOARD = { w = 13, h = 9.5, up = 7.2 }
function Rally.board(race: Race): (number, number, number, number)
	local p = Rally.path(race)[1]
	-- (On the line's left, the outside of the first bend where there is one.)
	local side = -1
	local q = Rally.path(race)
	local _, way = bendAt(q, math.min(#q, 12), 8)
	if way < 0 then
		side = 1
	end
	local rx, rz = p[5], -p[4]
	local off = Desert.TRACK_HALF + 14
	local x, z = p[1] + rx * side * off - p[4] * 8, p[3] + rz * side * off - p[5] * 8
	return x, Desert.sample(x, z).h + Rally.BOARD.up, z, math.atan2(p[4], p[5])
end

-- ---- The bot and the ghosts ---------------------------------------------------------------------

local BOT_PI = 100
local BOOST = CarFeel.BOOST
-- The fastest a car can take a bend of radius r (studs a second): where its turn rate at that
-- speed just keeps it on the line.
local function cornerSpeed(r: number, top: number): number
	local v = top
	while v > 12 and v / r > CarFeel.turnRate(v) do
		v -= 1
	end
	return v
end

-- A stage's speed all the way along (studs a second at each path point) for the bot, and the time
-- it reaches each point (seconds from the start line).
-- (order: what shared/RivalDriver needs to drive it.)
local profiles: { [string]: { t: { number }, v: { number }, order: any } } = {}
local function profile(race: Race): { t: { number }, v: { number }, order: any }
	local cached = profiles[race.id]
	if cached then
		return cached
	end
	local p = Rally.path(race)
	local tune = CarFeel.tune(BOT_PI)
	local top, accel, brake = tune.top * BOOST, tune.accel * CarFeel.BOOST_ACCEL, CarFeel.BRAKE
	local lim = {}
	for i = 1, #p do
		lim[i] = cornerSpeed(bendAt(p, i, 3), top)
	end
	local v = {}
	local ds = Desert.TRACK_STEP
	v[1] = 0
	for i = 2, #p do
		v[i] = math.min(lim[i], math.sqrt(v[i - 1] ^ 2 + 2 * accel * ds))
	end
	for i = #p - 1, 1, -1 do
		v[i] = math.min(v[i], math.sqrt(v[i + 1] ^ 2 + 2 * brake * ds))
	end
	v[1] = 0
	local t = { 0 }
	for i = 2, #p do
		local avg = math.max((v[i] + v[i - 1]) / 2, 1)
		t[i] = t[i - 1] + ds / avg
	end
	local along = table.create(#p, 0)
	for i = 2, #p do
		along[i] = along[i - 1] + ds
	end
	local pr = { t = t, v = v, order = { s = along, limit = lim, top = top, pull = accel, brake = brake } }
	profiles[race.id] = pr
	return pr
end

-- The bot's time over a stage (seconds).
function Rally.botTime(race: Race): number
	local pr = profile(race)
	return pr.t[#pr.t]
end

-- A ghost's own run, over the line after exactly `finish` seconds, the way they drive.
local runs: { [string]: any } = {}
local function runOf(race: Race, medal: string, finish: number): any
	local id = `{race.id}:{medal}`
	local run = runs[id]
	if not run then
		local o = table.clone(profile(race).order)
		o.target, o.style, o.seed = finish, RivalDriver.styleOf((Rally.RIVALS :: any)[medal]), #o.s
		run = RivalDriver.run(o)
		runs[id] = run
	end
	return run
end

-- Where the ghost setting a medal's pace is, secs after GO: x, y, z (its bed), its way (dx, dz),
-- and whether it has finished.
function Rally.ghostAt(race: Race, medal: string, secs: number): (number, number, number, number, number, boolean)
	local p = Rally.path(race)
	local finish = (race.times :: any)[medal]
	if secs >= finish then
		local q = p[#p]
		return q[1], q[2], q[3], q[4], q[5], true
	end
	if secs <= 0 then
		local q = p[1]
		return q[1], q[2], q[3], q[4], q[5], false
	end
	local _, _, _, lo, f = RivalDriver.at(runOf(race, medal, finish), secs)
	local a, b = p[lo], p[math.min(lo + 1, #p)]
	local dx, dz = a[4] + (b[4] - a[4]) * f, a[5] + (b[5] - a[5]) * f
	local l = math.sqrt(dx * dx + dz * dz)
	return a[1] + (b[1] - a[1]) * f, a[2] + (b[2] - a[2]) * f, a[3] + (b[3] - a[3]) * f, dx / l, dz / l, false
end

-- ---- Pace notes ----------------------------------------------------------------------------------

-- The bends worth a warning along the whole track: { s0, s1, way (1 right, -1 left), grade (1 the
-- tightest, a hairpin, to 4 a fast bend), apex s }.
local notes: { { number } }? = nil
function Rally.paceNotes(): { { number } }
	if notes then
		return notes
	end
	local out = {}
	local champ = assert(Rally.get("champ"))
	local p = Rally.path(champ)
	local i = 2
	while i < #p do
		local r, way = bendAt(p, i, 4)
		if r < 230 then
			local j, best, at = i, r, i
			while j < #p do
				local rj, wj = bendAt(p, j, 4)
				if rj >= 230 or wj ~= way then
					break
				end
				if rj < best then
					best, at = rj, j
				end
				j += 1
			end
			if j - i >= 3 then
				local grade = if best < 45 then 1 elseif best < 90 then 2 elseif best < 150 then 3 else 4
				table.insert(out, { p[i][6], p[j - 1][6], way, grade, p[at][6] })
			end
			i = j
		else
			i += 1
		end
	end
	notes = out
	return out
end

-- What the co-driver calls on a stage, in order: { s (where it's called for, studs along the whole
-- track), x, y, z, way (1 right, -1 left, 0 a jump), grade (as paceNotes; 0 a jump), word }. A bend
-- straight after a call for the same way is part of it.
Rally.GRADE_WORD = { "HAIRPIN %s", "SHARP %s", "%s", "EASY %s" }
Rally.GRADE_COLOR = { "#ff4a3d", "#ff8a2b", "#ffd23f", "#7ddc5a" }
local calls: { [string]: { any } } = {}
function Rally.calls(race: Race): { any }
	local cached = calls[race.id]
	if cached then
		return cached
	end
	local s0, s1 = Rally.range(race)
	local p = Rally.path(race)
	local list: { any } = {}
	local function add(s: number, way: number, grade: number, word: string)
		if s > s0 + 24 and s < s1 - 24 then
			local q = p[math.clamp(math.floor((s - p[1][6]) / Desert.TRACK_STEP + 1.5), 1, #p)]
			table.insert(list, { s = s, x = q[1], y = q[2], z = q[3], way = way, grade = grade, word = word })
		end
	end
	for _, n in Rally.paceNotes() do
		add(n[1], n[3], n[4], string.format(Rally.GRADE_WORD[n[4]], if n[3] > 0 then "RIGHT" else "LEFT"))
	end
	for _, s in Desert.JUMPS do
		add(s, 0, 0, "JUMP")
	end
	table.sort(list, function(a, b)
		return a.s < b.s
	end)
	calls[race.id] = list
	return list
end

-- ---- The arches, boards and signs -----------------------------------------------------------------

local STEEL, STEEL_DARK, RUST = "#5d646b", "#3e4449", "#8a4a2a"
local TYRE = "#1d1d1f"

-- A start (or finish) gantry over the track, in a frame at the line (+z along the track, u across,
-- y up from the bed there): two steel lattice towers on concrete feet with tyre stacks round them,
-- a truss across carrying the stage's name (or FINISH) between neon strips in its colour, a row of
-- five start lamps (red, the last green) over the start, chequered flags, the line painted across.
-- (Snowcrest Peaks' ice races stand these arches, boards and chevrons too, in their winter dress:
-- shared/IceRaces. half: their own track's half width.)
local function archPieces(race: any, span: number, feet: { number }, title: string?, finish: boolean, half: number?): { Piece }
	local HALF = half or Desert.TRACK_HALF
	local out: { Piece } = {}
	local box, post, span_ = Kit.box, Kit.post, Kit.span
	local H = 16 -- the truss's underside over the track
	local glow = race.color
	for i, sd in { -1, 1 } do
		local u = sd * span / 2
		local g = feet[i]
		box(out, "GantryFoot", "Block", u, g + 0.5, 0, 4.6, 1.6, 4.6, "#9c968c", "Concrete", { lod = "both", solid = true })
		-- The tower: four corner angles, battens and diagonals up its faces.
		for _, cu in { -1, 1 } do
			for _, cv in { -1, 1 } do
				box(out, "GantryLeg", "Block", u + cu * 1.3, (g + 1.3 + H + 3.4) / 2, cv * 1.3, 0.45, H + 3.4 - g - 1.3, 0.45, STEEL, "Metal", { lod = "both", solid = true })
			end
		end
		local y = g + 1.3
		local k = 0
		while y < H + 2.4 do
			local y1 = math.min(y + 3.2, H + 3.4)
			for _, cv in { -1, 1 } do
				span_(out, "GantryLace", "Block", { u - 1.3, y, cv * 1.3 }, { u + 1.3, y1, cv * 1.3 }, 0.22, 0.22, STEEL_DARK, "Metal", { lod = "fine" })
				box(out, "GantryBatten", "Block", u, y1, cv * 1.3, 2.6, 0.24, 0.24, STEEL_DARK, "Metal", { lod = "near" })
			end
			for _, cu in { -1, 1 } do
				span_(out, "GantryLace", "Block", { u + cu * 1.3, y, -1.3 }, { u + cu * 1.3, y1, 1.3 }, 0.22, 0.22, STEEL_DARK, "Metal", { lod = "fine" })
			end
			y = y1
			k += 1
		end
		-- Its neon strip toward the cars coming, and the back.
		for _, f in { -1, 1 } do
			box(out, "GantryGlow", "Block", u - sd * 1.55, (g + 2 + H) / 2, f * 1.55, 0.18, H - g - 2, 0.18, glow, "Neon", { lod = "both" })
		end
		-- Tyre stacks round its foot (on the track's side).
		for t = 0, 2 do
			local tu = u - sd * 3.6
			local tv = (t - 1) * 2.9
			for lvl = 0, 2 - (t % 2) do
				box(out, "TyreStack", "Cylinder", tu, g + 0.55 + lvl * 1.05, tv, 1.1, 2.7, 2.7, TYRE, "Rubber", { lod = if lvl == 0 then "both" else "near", rz = HALF_PI })
				box(out, "TyreRim", "Cylinder", tu, g + 0.55 + lvl * 1.05, tv, 1.14, 1.3, 1.3, if lvl % 2 == 0 then "#f2f2ee" else "#e8402a", "SmoothPlastic", { lod = "fine", rz = HALF_PI })
			end
		end
		-- A flag on a pole off the tower's top.
		post(out, "FlagPole", u, H + 3.4, 0, 6, 0.3, "#d9d9d6", "Metal", { lod = "near" })
		for row = 0, 2 do
			for col = 0, 3 do
				box(out, "Flag", "Block", u - sd * (0.55 + col * 0.8), H + 8.6 - row * 0.8, 0, 0.8, 0.8, 0.06, if (row + col) % 2 == 0 then "#111111" else "#f4f4f0", "Fabric", { lod = "fine" })
			end
		end
	end
	-- The truss across: top and bottom chords, its diagonals, the name board hung on its front.
	for _, y in { H, H + 3.4 } do
		for _, cv in { -1, 1 } do
			box(out, "TrussChord", "Block", 0, y, cv * 1.1, span + 2.6, 0.4, 0.4, STEEL, "Metal", { lod = "both" })
		end
	end
	local n = math.floor(span / 3.4)
	for q = 0, n - 1 do
		local u0 = -span / 2 + q * span / n
		local u1 = u0 + span / n
		for _, cv in { -1, 1 } do
			span_(out, "TrussLace", "Block", { u0, if q % 2 == 0 then H else H + 3.4, cv * 1.1 }, { u1, if q % 2 == 0 then H + 3.4 else H, cv * 1.1 }, 0.2, 0.2, STEEL_DARK, "Metal", { lod = "fine" })
		end
	end
	local words = string.upper(title or race.name)
	local bw = math.min(span - 6, #words * 1.15 + 5)
	box(out, "GantrySign", "Block", 0, H + 1.7, -1.45, bw, 2.6, 0.3, if finish then "#141414" else "#2a1a12", "Metal", {
		lod = "both",
		text = words,
		font = "LuckiestGuy",
		tc = "#ffffff",
		frameEnds = true,
	})
	box(out, "GantrySign", "Block", 0, H + 1.7, 1.45, bw, 2.6, 0.3, if finish then "#141414" else "#2a1a12", "Metal", {
		lod = "near",
		text = words,
		font = "LuckiestGuy",
		tc = "#ffffff",
		frameEnds = true,
		ry = math.pi,
	})
	box(out, "GantryGlowBeam", "Block", 0, H - 0.3, -1.3, span - 2, 0.16, 0.16, glow, "Neon", { lod = "both" })
	if finish then
		-- A chequered band along the truss, each side of the board.
		local cols = math.floor((span - 4) / 1.2)
		for row = 0, 1 do
			for col = 0, cols - 1 do
				local cu = -(span - 4) / 2 + (col + 0.5) * (span - 4) / cols
				-- (None behind the name board.)
				if math.abs(cu) + (span - 4) / cols / 2 > bw / 2 then
					box(out, "Chequer", "Block", cu, H + 0.35 + row * 0.6, -1.36, (span - 4) / cols, 0.6, 0.06, if (row + col) % 2 == 0 then "#111111" else "#f4f4f0", "SmoothPlastic", { lod = "near" })
				end
			end
		end
	else
		-- The start lamps: a black box with five lamps, the last one green (they count the start
		-- down, client/IslandRaces).
		box(out, "LampBox", "Block", 0, H - 1.1, -0.4, 9, 1.6, 1.2, "#151515", "Metal", { lod = "near" })
		for q = 1, 5 do
			local c = if q == 5 then "#3dff6a" else "#ff3b2f"
			box(out, "StartLamp", "Cylinder", -4.8 + q * 1.6, H - 1.1, -1.05, 0.2, 1.05, 1.05, c, "Neon", { lod = "near", ry = HALF_PI, t = 0.1 })
		end
	end
	-- The line across the dirt, two rows of squares.
	local cols = math.floor((HALF * 2 - 2) / 1.6)
	local w = (HALF * 2 - 2) / cols
	for row = 0, 1 do
		for k = 0, cols - 1 do
			local u = -(HALF * 2 - 2) / 2 + (k + 0.5) * w
			box(out, "StartLine", "Block", u, 0.05, 0.8 - row * 1.6, w, 0.1, 1.6, if (k + row) % 2 == 0 then "#111111" else "#f4f4f0", "SmoothPlastic", { lod = "near" })
		end
	end
	return Kit.dressSigns(out)
end

local function brace(out: { Piece }, n: string, a: { number }, b: { number }, c: string)
	Kit.span(out, n, "Block", a, b, 0.3, 0.3, c, "Metal", { lod = "fine" })
end

-- The best-time board on two steel legs (its face's middle at y = BOARD.up over the ground, the
-- face toward -z) under a rusty tin roof: a dark panel in a riveted frame under a header in the
-- stage's colour. The names and times are drawn on it by client/IslandRaces.
local function boardPieces(race: any): { Piece }
	local out: { Piece } = {}
	local box, post = Kit.box, Kit.post
	local B = Rally.BOARD
	local y = B.up
	for _, sd in { -1, 1 } do
		box(out, "BoardLeg", "Block", sd * (B.w / 2 - 1), (y + B.h / 2 + 4.6 - 1.2) / 2, 0.6, 0.7, y + B.h / 2 + 4.6 + 1.2, 0.7, STEEL, "Metal", { lod = "both", solid = true })
		box(out, "BoardFoot", "Block", sd * (B.w / 2 - 1), 0, 0.6, 2, 0.6, 2, "#9c968c", "Concrete", { lod = "near" })
		brace(out, "BoardBrace", { sd * (B.w / 2 - 1), 0.4, 2.4 }, { sd * (B.w / 2 - 1), y - B.h / 2, 0.8 }, STEEL_DARK)
	end
	box(out, "BoardPanel", "Block", 0, y, 0.2, B.w, B.h, 0.4, "#1b1612", "SmoothPlastic", { lod = "both", solid = true, noFrame = true })
	for _, sd in { -1, 1 } do
		box(out, "BoardFrame", "Block", sd * (B.w / 2 + 0.3), y, 0.2, 0.6, B.h + 1.2, 0.8, RUST, "Metal", { lod = "near" })
		box(out, "BoardFrame", "Block", 0, y + sd * (B.h / 2 + 0.3), 0.2, B.w, 0.6, 0.8, RUST, "Metal", { lod = "near" })
		for k = 0, 4 do
			box(out, "Rivet", "Ball", sd * (B.w / 2 + 0.3), y - B.h / 2 + k * B.h / 4, -0.22, 0.22, 0.22, 0.22, "#b8b2a6", "Metal", { lod = "fine" })
		end
	end
	box(out, "BoardHead", "Block", 0, y + B.h / 2 + 1.75, 0.2, B.w - 1, 2.3, 0.3, race.color, "Metal", {
		lod = "both",
		text = "BEST TIMES",
		font = "LuckiestGuy",
		tc = "#ffffff",
		both = true,
	})
	box(out, "BoardGlow", "Block", 0, y - B.h / 2 - 0.75, 0.0, B.w - 1, 0.25, 0.2, race.color, "Neon", { lod = "near" })
	-- The tin roof, corrugated (ribs), a little rust along its edge.
	local roofY = y + B.h / 2 + 4.0
	box(out, "BoardRoof", "Block", 0, roofY, 0.4, B.w + 2.4, 0.25, 4.4, "#9aa0a3", "CorrodedMetal", { lod = "near", rx = -0.12 })
	for k = -6, 6 do
		box(out, "RoofRib", "Block", k * (B.w + 2) / 13, roofY + 0.18, 0.4, 0.22, 0.14, 4.4, "#848a8d", "CorrodedMetal", { lod = "fine", rx = -0.12 })
	end
	post(out, "BoardLamp", 0, roofY - 1.2, -1.4, 0.9, 0.5, "#2e2e2e", "Metal", { lod = "fine" })
	return Kit.dressSigns(out)
end

-- A pace-note chevron board on its post (face toward -z, the cars coming): red, a white chevron
-- pointing the way the track turns (way 1 right: toward local -x), a reflector strip under it.
local function chevronPieces(way: number, big: boolean): { Piece }
	local out: { Piece } = {}
	local box, post = Kit.box, Kit.post
	local w, h = if big then 4.2 else 3.2, if big then 3.2 else 2.5
	local y = 3.4 + h / 2
	post(out, "ChevronPost", 0, -0.6, 0.35, y + h / 2 - 0.2, 0.32, "#8b8f92", "Metal", { lod = "both", solid = true })
	box(out, "ChevronBoard", "Block", 0, y, 0, w, h, 0.18, "#d8301f", "SmoothPlastic", { lod = "both", noFrame = true })
	box(out, "ChevronBack", "Block", 0, y, 0.14, w, h, 0.08, "#6a6e70", "Metal", { lod = "near" })
	-- (The chevron's two arms meet at its tip, toward the turn: -x for a right-hander.)
	local tip = -way * w * 0.2
	for _, sd in { -1, 1 } do
		local len = h * 0.62
		local ang = -sd * 0.72 * way
		box(out, "Chevron", "Block", tip + way * math.sin(0.72) * len / 2, y + sd * math.cos(0.72) * len / 2, -0.11, 0.42, len, 0.04, "#ffffff", "SmoothPlastic", { lod = "near", rz = ang })
	end
	box(out, "Reflector", "Block", 0, y - h / 2 - 0.35, -0.06, w * 0.7, 0.3, 0.06, "#ffd23f", "Neon", { lod = "fine" })
	return out
end

-- A railroad crossbuck on its post (face toward -z): two crossed white boards edged in red.
local function crossbuckPieces(): { Piece }
	local out: { Piece } = {}
	local box, post = Kit.box, Kit.post
	post(out, "CrossbuckPost", 0, -0.6, 0.3, 9.6, 0.4, "#d9d9d6", "Metal", { lod = "both", solid = true })
	for i, ang in { 0.785, -0.785 } do
		box(out, "CrossbuckEdge", "Block", 0, 7.6, 0.02 + i * 0.03, 7.2, 1.45, 0.1, "#c8231c", "SmoothPlastic", { lod = "near", rz = ang })
		box(out, "Crossbuck", "Block", 0, 7.6, -0.05 - i * 0.03, 7, 1.25, 0.06, "#f4f2ea", "SmoothPlastic", {
			lod = "near",
			rz = ang,
			text = if i == 1 then "RAILROAD" else "CROSSING",
			font = "BuilderSansBold",
			tc = "#1a1a1a",
			ts = "none",
		})
	end
	box(out, "TrackSign", "Block", 0, 4.6, -0.12, 2.6, 1.1, 0.08, "#f4f2ea", "SmoothPlastic", {
		lod = "near",
		text = "LOOK",
		font = "BuilderSansBold",
		tc = "#1a1a1a",
		ts = "none",
	})
	return out
end

Rally.pieces = { arch = archPieces, board = boardPieces, chevron = chevronPieces }

-- The arches (start and finish of every stage, the Championship sharing them), boards, pace-note
-- chevrons and the railway crossing's crossbucks, as spots for client/Farmland and the checks.
function Rally.spots(_season: string?): { { [string]: any } }
	local out = {}
	local function addArch(race: Race, p: { number }, title: string?, finish: boolean)
		local x, z = p[1], p[3]
		local yaw = math.atan2(p[4], p[5])
		local span = (Desert.TRACK_HALF + 6) * 2
		local u, v = Desert.frame(x, z)
		local _, y = Desert.track(u, v)
		local feet = {}
		for i, sd in { -1, 1 } do
			local fx, fz = x + math.cos(yaw) * sd * span / 2, z - math.sin(yaw) * sd * span / 2
			feet[i] = Desert.sample(fx, fz).h - y
		end
		table.insert(out, {
			x = x,
			y = y + 0.6,
			z = z,
			yaw = yaw,
			kind = "rallyarch",
			make = function()
				return archPieces(race, span, feet, title, finish)
			end,
		})
	end
	for _, race in Rally.LIST do
		local p = Rally.path(race)
		addArch(race, p[1], nil, false)
		-- (The Championship finishes under Hoodoo Havoc's finish arch.)
		if race.id ~= "champ" then
			addArch(race, p[#p], "FINISH", true)
		end
		local bx, by, bz, yaw = Rally.board(race)
		table.insert(out, {
			x = bx,
			y = by - Rally.BOARD.up + 0.6,
			z = bz,
			yaw = yaw,
			kind = "rallyboard",
			make = function()
				return boardPieces(race)
			end,
		})
	end
	-- Chevrons down the outside of every bend worth a note: more, and bigger, the tighter it is.
	local champ = assert(Rally.get("champ"))
	local p = Rally.path(champ)
	local function pointAt(s: number): { number }
		local i = math.clamp(math.floor(s / Desert.TRACK_STEP + 0.5) + 1, 1, #p)
		return p[i]
	end
	for _, n in Rally.paceNotes() do
		local s0, s1, way, grade = n[1], n[2], n[3], n[4]
		local count = ({ 5, 4, 3, 2 })[grade]
		for k = 0, count - 1 do
			local s = s0 + (s1 - s0) * (k + 0.5) / count
			local q = pointAt(s)
			-- (On the bend's outside: the driver's left for a right-hander.)
			local ox, oz = q[5] * way, -q[4] * way
			local off = Desert.TRACK_HALF + 6
			local x, z = q[1] + ox * off, q[3] + oz * off
			local big = grade <= 2
			table.insert(out, {
				x = x,
				y = Desert.sample(x, z).h + 0.6,
				z = z,
				yaw = math.atan2(q[4], q[5]),
				kind = "chevron",
				make = function()
					return chevronPieces(way, big)
				end,
			})
		end
	end
	-- Crossbucks where the track crosses the old railway: one each side, facing the cars coming.
	local Sites = shared("DesertSites")
	local seen = false
	for _, r in Sites.RAIL do
		local u, v = Desert.frame(r[1], r[2])
		local d, _, s = Desert.track(u, v)
		if d < 2 and not seen then
			seen = true
			for _, dir in { -1, 1 } do
				local q = pointAt(s - dir * 40)
				local tx, tz = q[4] * dir, q[5] * dir
				-- (On the right of the cars coming: across from their left, (tz, -tx) x -1.)
				local x, z = q[1] - tz * (Desert.TRACK_HALF + 4), q[3] + tx * (Desert.TRACK_HALF + 4)
				table.insert(out, {
					x = x,
					y = Desert.sample(x, z).h + 0.6,
					z = z,
					yaw = math.atan2(tx, tz),
					kind = "crossbuck",
					make = crossbuckPieces,
				})
			end
		end
	end
	return Kit.dressSpots(out)
end

return Rally
