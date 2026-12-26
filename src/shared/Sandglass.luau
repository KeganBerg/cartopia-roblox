--!strict
-- Sandglass City: the Sundown Badlands' secret (step 5 of the desert plan, Kegan's approved chain).
--
--   1. Dusty Mae, an old prospector on the Rusty Spur's boardwalk, tells of the city that sank under
--      the Dune Sea in a single night, and gives you her torn map (E at her again to look at it).
--   2. Five sun-glass shards, in any order:
--        safe  Gulch City's bank vault: three numbers painted round the ghost town dial its lock
--        mine  Lucky Strike Mine: ride the ore cart down, set the flooded shaft's water to its mark
--        mesa  Eagle Mesa: narrow ledges and crumbling rock up its side, on foot
--        salt  the salt flats' mirage: at midday only, and only if you drive through it flat out
--        slot  Rattlesnake Canyon by night: touch the six glowing marks in the old song's order
--   3. The great sun dial in Hoodoo Valley, at sunset: set the shards in it, and a beam of light
--      points out across the Dune Sea.
--   4. A sandstorm sweeps the desert every ten minutes. Only then do the dunes uncover the city's
--      gate: your shards glow toward it. (Once you've been through, it stays uncovered for you.)
--   5. The city itself, room by room: shared/SandglassCity.
--
-- Everything here is plain arithmetic, rules and piece lists (shared/IslandKit's shape), so the tests
-- and the preview tools use it as the game does. server/Sandglass keeps each player's progress with
-- their side quests (the flags in KEYS; shared/SideQuests "sandglass" needs them) and checks every
-- answer; client/Sandglass draws it.

local roblox: any = (getfenv(1) :: any).game
local function shared(name: string): any
	if roblox then
		return require(roblox:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)("./" .. name)
end

local Desert = shared("Desert")
local Places = shared("DesertPlaces")
local Sites = shared("DesertSites")
local Town = shared("DesertTown")
local CarFeel = shared("CarFeel")
local Kit = shared("IslandKit")

local Sand = {}

type Piece = { [string]: any }
export type Spot = { x: number, y: number, z: number, yaw: number? }

local HALF_PI = math.pi / 2
local box, post, span, rod = Kit.box, Kit.post, Kit.span, Kit.rod

Sand.QUEST = "sandglass"
Sand.NAME = "Sandglass City"
Sand.TITLE = "Keeper of the Sands"
Sand.REACH = 8 -- how close (studs, on the flat) counts as at a thing

-- The colours of the old city's things.
Sand.C = {
	stone = "#d9b27c",
	stoneDark = "#a97f4f",
	stoneDeep = "#7d5a38",
	pale = "#ecd3a4",
	gold = "#e8b84a",
	goldDark = "#a97a22",
	teal = "#4fb5ad",
	tealDark = "#2b6f70",
	glow = "#ffc873",
	sun = "#ffb347",
	sand = "#dcae74",
	sandDark = "#c4935a",
	dark = "#2e2118",
}
local C = Sand.C

-- ---- What's kept --------------------------------------------------------------------------------

-- The five shards (ids are saved: never rename), in the map's order.
Sand.SHARDS = { "safe", "mine", "mesa", "salt", "slot" }
Sand.SHARD = {
	safe = { name = "Bank Shard", icon = "🏦", where = "Gulch City", colour = "#ffb347", clue = "Locked in Gulch City's bank. The sun, the moon and the star know the way in: look on the old town's walls." },
	mine = { name = "Mine Shard", icon = "⛏️", where = "Lucky Strike Mine", colour = "#ffd84a", clue = "Down the Lucky Strike Mine. Ride the ore cart, then set the flooded shaft's water right on the red mark." },
	mesa = { name = "Mesa Shard", icon = "🦅", where = "Eagle Mesa", colour = "#ff8a5c", clue = "Up on Eagle Mesa. Ledges climb its cliff on foot. Loose rock drops from under you, so don't stand still." },
	salt = { name = "Mirage Shard", icon = "💧", where = "Bonewhite Salt Flats", map = "Salt Flats", colour = "#7fe3ff", clue = "It floats over the salt flats at midday. Go slow and it melts away: drive through it as fast as your car goes." },
	slot = { name = "Night Shard", icon = "🌙", where = "Rattlesnake Canyon", colour = "#b79bff", clue = "In Rattlesnake Canyon after dark. Six marks glow on the walls: touch them in the order of the canyon's song." },
} :: { [string]: any }

-- Every flag kept with the side quests, "sand.<id>": the shards, all five held, the dial, been in
-- by the gate, and the city's rooms.
Sand.KEYS = { "safe", "mine", "mesa", "salt", "slot", "shards", "dial", "gate", "hall", "court", "rings", "out" }
function Sand.key(id: string): string
	return `sand.{id}`
end
function Sand.has(st: { [string]: number }?, id: string): boolean
	return st ~= nil and (st[Sand.key(id)] or 0) > 0
end
function Sand.count(st: { [string]: number }?): number
	local n = 0
	for _, id in Sand.SHARDS do
		if Sand.has(st, id) then
			n += 1
		end
	end
	return n
end

-- The player's "Sandglass" attribute: the flags they have, and what they're part way through on
-- this server (canyon marks lit, the shaft's water, whether its cage is open, the escape's start in
-- server seconds or 0).
export type State = { have: { [string]: boolean }, glyphs: number, water: number, cage: boolean, run: number }
function Sand.encode(st: { [string]: number }?, mem: any?): string
	local flags = {}
	for _, id in Sand.KEYS do
		if Sand.has(st, id) then
			table.insert(flags, id)
		end
	end
	local m = mem or {}
	return `f={table.concat(flags, ",")};g={m.glyphs or 0};w={m.water or Sand.WATER_START};c={if m.cage then 1 else 0};r={m.run or 0}`
end
function Sand.decode(text: string?): State
	local s: State = { have = {}, glyphs = 0, water = Sand.WATER_START, cage = false, run = 0 }
	for k0, v0 in string.gmatch(text or "", "(%w)=([^;]*)") do
		local k, v = k0 :: string, v0 or ""
		if k == "f" then
			for id in string.gmatch(v, "%w+") do
				s.have[id] = true
			end
		elseif k == "g" then
			s.glyphs = tonumber(v) or 0
		elseif k == "w" then
			s.water = tonumber(v) or Sand.WATER_START
		elseif k == "c" then
			s.cage = v == "1"
		elseif k == "r" then
			s.run = tonumber(v) or 0
		end
	end
	return s
end
function Sand.shardsHeld(s: State): number
	local n = 0
	for _, id in Sand.SHARDS do
		if s.have[id] then
			n += 1
		end
	end
	return n
end

-- ---- The hours (game/clock dayPhase: 0 midday, 0.5 midnight, a day is 20 minutes) ------------------

function Sand.midday(phase: number): boolean
	return phase < 0.13 or phase > 0.87
end
function Sand.sunset(phase: number): boolean
	return phase >= 0.18 and phase <= 0.36
end
function Sand.night(phase: number): boolean
	return phase >= 0.3 and phase <= 0.7
end

-- The sandstorm: every PERIOD seconds of the shared clock, for LAST seconds, easing in and out.
Sand.STORM_PERIOD = 600
Sand.STORM_LAST = 180
local RAMP = 14
-- How hard it's blowing (0..1) at `now` (seconds since 1970), and the seconds left of it (or until
-- the next one, when it isn't).
function Sand.storm(now: number): (number, number)
	local t = now % Sand.STORM_PERIOD
	if t >= Sand.STORM_LAST then
		return 0, Sand.STORM_PERIOD - t
	end
	local k = math.clamp(math.min(t, Sand.STORM_LAST - t) / RAMP, 0, 1)
	return k * k * (3 - 2 * k), Sand.STORM_LAST - t
end
-- How much of it reaches (u, v): all of it out on the Dune Sea, a dusty haze over the rest.
function Sand.stormAt(u: number, v: number): number
	local k = math.clamp((v - (Desert.DUNES_V - 120)) / 260, 0, 1)
	return 0.22 + 0.78 * k * k * (3 - 2 * k)
end

-- ---- Where things are ----------------------------------------------------------------------------

local function stand(u: number, v: number, y: number?): Spot
	local x, z = Desert.toWorld(u, v)
	return { x = x, y = y or Desert.sample(x, z).h, z = z }
end
-- A yaw whose local +z looks along (du, dv) of the desert's frame.
local function yawTo(du: number, dv: number): number
	local dx, dz = Desert.toWorld(du, dv)
	return math.atan2(dx, dz)
end
-- A point (a, y, b) of a frame { x, y, z, yaw }, in the world.
local function inFrame(f: any, a: number, y: number, b: number): (number, number, number)
	local c, s = math.cos(f.yaw), math.sin(f.yaw)
	return f.x + a * c + b * s, f.y + y, f.z - a * s + b * c
end
Sand.inFrame = inFrame

-- Dusty Mae: in the shade of the Rusty Spur's boardwalk, looking out over the junction.
do
	local S = Town.SHOPS[1]
	local s = stand(S.u + 5, S.v + 6, Desert.JUNCTION.y + 0.6)
	s.yaw = yawTo(1, 0)
	Sand.MAE = s
end

-- The bank vault, in its doorway (shared/DesertPlaces draws the old round door).
Sand.BANK = Places.house(2)
do
	local x, y, z = inFrame(Sand.BANK, 0, 0, 1)
	Sand.SAFE = { x = x, y = y, z = z }
end
-- Its lock: the numbers of the sun, the moon and the star, each painted on a wall in the town
-- (house: Places.GULCH_HOUSES; side: which of its side walls).
Sand.CODE = { 7, 3, 9 }
Sand.CLUES = {
	{ sign = "sun", icon = "☀️", house = 6, side = -1 },
	{ sign = "moon", icon = "🌙", house = 4, side = -1 },
	{ sign = "star", icon = "⭐", house = 8, side = -1 },
}
function Sand.codeRight(text: string): boolean
	return text == table.concat(Sand.CODE, "")
end
-- A clue's middle on its wall: { x, y, z, yaw } (its front, local -z, facing out of the wall).
function Sand.clueAt(k: number): any
	local q = Sand.CLUES[k]
	local f = Places.house(q.house)
	local w = Places.GULCH_HOUSES[q.house].w
	local x, y, z = inFrame(f, q.side * (w / 2 + 0.38), 5.6, 17.4)
	return { x = x, y = y, z = z, yaw = f.yaw - q.side * HALF_PI }
end

-- ---- The mine -----------------------------------------------------------------------------------

-- E at the portal rides the cart down. The deep level lies under the mine's own hill, built only
-- while you're in it. Its frame: +v on down the tunnel, v 0 where the cart stops, y 0 its floor.
do
	local m = Sites.MINE
	Sand.MINE_IN = stand(m[1] - m[3] * 1.5, m[2] - m[4] * 1.5, Desert.PAD_Y)
	Sand.MINE_OUT = stand(m[1] - m[3] * 14, m[2] - m[4] * 14, Desert.PAD_Y)
	Sand.MINE_OUT.yaw = yawTo(m[3], m[4])
	local x, z = Desert.toWorld(m[1] + m[3] * 120, m[2] + m[4] * 120)
	Sand.DEEP = { x = x, y = -190, z = z, yaw = yawTo(m[3], m[4]), half = 30, v0 = -190, v1 = 92, low = -24, high = 60 }
end
-- The cart's way down: v from RIDE to 0, the rails' height there.
Sand.RIDE = -170
Sand.RIDE_TIME = 8
function Sand.railY(v: number): number
	local t = math.clamp(-v / -Sand.RIDE, 0, 1)
	return 30 * t * t * (3 - 2 * t) + (if v < -10 then math.sin(v * 0.09) * 1.1 * math.min(1, (-v - 10) / 30) else 0)
end
local function deep(a: number, y: number, b: number): Spot
	local x, yy, z = inFrame(Sand.DEEP, a, y, b)
	return { x = x, y = yy, z = z }
end
-- The flooded shaft: three levers move the water 0..10; the cage over the shard opens when the
-- float sits right on the mark. Pumps +5, a drain -3, and the sluice, which empties it.
Sand.WATER_START = 1
Sand.WATER_MARK = 7
Sand.LEVERS = {
	{ name = "Pump", words = "PUMP +5", add = 5 },
	{ name = "Drain", words = "DRAIN -3", add = -3 },
	{ name = "Sluice", words = "SLUICE", add = nil },
} :: { { [string]: any } }
-- The water after lever k: the new level and "moved" | "stuck" (it would overflow or run dry) | "mark".
function Sand.pull(level: number, k: number): (number, string)
	local l = Sand.LEVERS[k]
	local to = if l.add then level + l.add else 0
	if to < 0 or to > 10 or to == level then
		return level, "stuck"
	end
	return to, if to == Sand.WATER_MARK then "mark" else "moved"
end
Sand.LEVER_AT = { deep(-9, 0, 15), deep(-3, 0, 15), deep(3, 0, 15) }
Sand.MINE_SHARD = deep(0, 3.4, 72)
Sand.CART_STOP = deep(-13.5, 0, 2) -- you step off beside the cart
Sand.CART_STOP.yaw = Sand.DEEP.yaw + math.pi
Sand.CART_BACK = deep(-9, 0, -2)
-- The rafts across the shaft: { a, b } middles; they ride on the water.
Sand.RAFTS = { { -4, 25 }, { 4, 34 }, { -3, 43 }, { 3, 52 } }
function Sand.waterY(level: number): number
	return -13 + level * 1.2
end
function Sand.inDeep(x: number, y: number, z: number): boolean
	local D = Sand.DEEP
	if y < D.y + D.low - 10 or y > D.y + D.high + 10 then
		return false
	end
	local dx, dz = x - D.x, z - D.z
	local c, s = math.cos(D.yaw), math.sin(D.yaw)
	local a, b = dx * c - dz * s, dx * s + dz * c
	return math.abs(a) < D.half + 14 and b > D.v0 - 14 and b < D.v1 + 14
end

-- ---- Eagle Mesa -----------------------------------------------------------------------------------

-- Ledges round the mesa's side, up from the foot that faces the junction: { x, y (their top), z,
-- yaw (+z out from the rock), w, d, kind = "ledge" | "crumble" | "camp" }.
local MESA = Desert.MESAS[1]
local STEPS, RISE = 26, 4.5
Sand.CLIMB = {} :: { any }
do
	local ang = math.rad(196)
	local y = 0
	for i = 1, STEPS do
		local kind = if i % 9 == 0 then "camp" elseif i % 3 == 2 or (i > 18 and i % 3 == 1) then "crumble" else "ledge"
		-- In from outside to where the rock reaches this ledge's height.
		local r = MESA.r + 40
		local cu, cv = math.cos(ang), math.sin(ang)
		if i == 1 then
			while r > 150 do
				local x, z = Desert.toWorld(MESA.u + cu * r, MESA.v + cv * r)
				if Desert.sample(x, z).h > 15 then
					break
				end
				r -= 0.5
			end
			local x, z = Desert.toWorld(MESA.u + cu * (r + 6), MESA.v + cv * (r + 6))
			y = Desert.sample(x, z).h + 3.2
		else
			y += RISE
		end
		r = MESA.r + 40
		while r > 150 do
			local x, z = Desert.toWorld(MESA.u + cu * r, MESA.v + cv * r)
			if Desert.sample(x, z).h > y - 0.8 then
				break
			end
			r -= 0.5
		end
		local w = if kind == "camp" then 13 elseif kind == "crumble" then 5.6 else 6.6
		local out = if kind == "camp" then 8 else 5.9
		local x, z = Desert.toWorld(MESA.u + cu * (r + out - 3.5), MESA.v + cv * (r + out - 3.5))
		table.insert(Sand.CLIMB, { x = x, y = y, z = z, yaw = yawTo(cu, cv), w = w, d = if kind == "camp" then 12 else 8, kind = kind, r = r, a = ang })
		ang += (if kind == "camp" or (i + 1) % 9 == 0 then 12.5 else 10.2) / (r + 2)
	end
	-- The shard: on a leaning finger of rock at the brink, a few steps in from the last ledge.
	local L = Sand.CLIMB[STEPS]
	local cu, cv = math.cos(L.a), math.sin(L.a)
	Sand.MESA_SHARD = stand(MESA.u + cu * (L.r - 26), MESA.v + cv * (L.r - 26))
	Sand.MESA_SHARD.y += 3.4
	Sand.MESA_FOOT = stand(MESA.u + math.cos(math.rad(193)) * (MESA.r + 42), MESA.v + math.sin(math.rad(193)) * (MESA.r + 42))
end
-- Where each camp's rope puts you (camps in order), and the foot of the climb.
function Sand.camps(): { any }
	local out = {}
	for _, l in Sand.CLIMB do
		if l.kind == "camp" then
			table.insert(out, l)
		end
	end
	return out
end

-- ---- The mirage -----------------------------------------------------------------------------------

-- It floats over the pan at one of these, clear of the Speed Trap's lane, and shifts when it melts.
Sand.MIRAGES = { stand(-1120, 10620), stand(-800, 10365), stand(-1130, 10360), stand(-790, 10615) }
Sand.MIRAGE_SEEN = 520 -- studs you see it from
Sand.MIRAGE_NEAR = 95 -- closer than this and slower than it likes, it melts
Sand.MIRAGE_HIT = 16 -- how close you must drive to it
-- Out on the pan (or right by it).
function Sand.onPan(x: number, z: number): boolean
	local u, v = Desert.frame(x, z)
	local P = Desert.SALT
	return math.abs(u - P.u) < P.ru + 80 and math.abs(v - P.v) < P.rv + 80
end
-- How fast that is for a car of this PI: most of its flat-out speed, without the boost.
function Sand.mirageSpeed(pi: number?): number
	return CarFeel.tune(pi).top * 0.85
end

-- ---- The slot canyon --------------------------------------------------------------------------------

-- Six marks on Rattlesnake Canyon's walls, down its long west reach, and the song's order.
Sand.GLYPHS = {
	{ icon = "🌙", name = "Moon" },
	{ icon = "🦉", name = "Owl" },
	{ icon = "🐍", name = "Snake" },
	{ icon = "🐺", name = "Coyote" },
	{ icon = "⭐", name = "Star" },
	{ icon = "☀️", name = "Sun" },
} :: { { [string]: any } }
Sand.SONG = "The Moon climbs and wakes the Owl.\nThe Owl calls, and the Snake slides home.\nThe Coyote sings to one last Star,\nand the Star lets go to meet the Sun."
do
	local c = Desert.RATTLESNAKE
	local a, b = c[3], c[4]
	local du, dv = b[1] - a[1], b[2] - a[2]
	local l = math.sqrt(du * du + dv * dv)
	du, dv = du / l, dv / l
	-- On the wall `side` of the middle, t along: where the rock's `up` over the floor.
	local function wall(t: number, side: number, up: number): any
		local nu, nv = -dv * side, du * side
		local fx, fz = Desert.toWorld(a[1] + du * t, a[2] + dv * t)
		local floor = Desert.sample(fx, fz).h
		local o = Desert.CANYON_FLOOR - 12
		while o < Desert.CANYON_FLOOR + Desert.CANYON_WALL do
			local x, z = Desert.toWorld(a[1] + du * t + nu * o, a[2] + dv * t + nv * o)
			if Desert.sample(x, z).h > floor + up then
				break
			end
			o += 0.25
		end
		local x, z = Desert.toWorld(a[1] + du * t + nu * (o - 1.2), a[2] + dv * t + nv * (o - 1.2))
		-- (yaw: its front, local -z, out into the canyon.)
		return { x = x, y = floor + up + 1, z = z, yaw = yawTo(nu, nv), floor = floor }
	end
	-- (Not in the walls' order: the song's order runs you from side to side.)
	local at = { { 60, 1 }, { 205, -1 }, { 100, -1 }, { 245, 1 }, { 150, 1 }, { 290, -1 } }
	for k, g in Sand.GLYPHS do
		local w = wall(at[k][1], at[k][2], 4.4)
		g.x, g.y, g.z, g.yaw, g.floor = w.x, w.y, w.z, w.yaw, w.floor
	end
	-- The song, cut in a slab leaning on the wall where you come down the west ramp.
	local s = wall(330, 1, 2.6)
	Sand.SLAB = { x = s.x, y = s.floor, z = s.z, yaw = s.yaw }
	-- Little glowing stones along the floor's edges, from the ramp to the marks.
	Sand.PEBBLES = {}
	for k = 0, 21 do
		local t = 400 - k * 17
		local side = if k % 2 == 0 then 1 else -1
		local o = 27 + 3 * math.sin(k * 2.3)
		table.insert(Sand.PEBBLES, stand(a[1] + du * t - dv * side * o, a[2] + dv * t + du * side * o))
	end
end
-- Touching mark k with `lit` done: the new count and "lit" | "out" | "done" (they're in song order).
function Sand.touch(lit: number, k: number): (number, string)
	if k == lit + 1 then
		return if k >= #Sand.GLYPHS then 0 else k, if k >= #Sand.GLYPHS then "done" else "lit"
	end
	return 0, "out"
end

-- ---- The dial, the beam and the gate -----------------------------------------------------------------

do
	local D = Places.DIAL
	Sand.DIAL = stand(D.u, D.v, Desert.PAD_Y)
	Sand.BEAM_FROM = Places.dialTip()
	Sand.GATE_UV = { u = -440, v = 12140 }
	local g = stand(Sand.GATE_UV.u, Sand.GATE_UV.v)
	-- (It faces the dial: you come to it along the beam.)
	g.yaw = yawTo(D.u - Sand.GATE_UV.u, D.v - Sand.GATE_UV.v)
	Sand.GATE = g
	local ox, _, oz = inFrame(g, 0, 0, 17)
	Sand.GATE_OUT = { x = ox, y = Desert.sample(ox, oz).h, z = oz, yaw = (g.yaw :: number) + math.pi }
end
Sand.GATE_BURIED = 21 -- how far it's sunk when the dunes cover it

-- ---- Pieces ---------------------------------------------------------------------------------------
-- (Each in its own frame, y 0 the ground; client/Sandglass and the previews put them in place.)

-- A shard of sun-glass, about 3 tall, round (0, 0, 0): a long glowing splinter with facets off it.
function Sand.shardPieces(id: string, k: number?): { Piece }
	local out: { Piece } = {}
	local s = k or 1
	local c = Sand.SHARD[id].colour
	box(out, "ShardCore", "Block", 0, 0, 0, 0.5 * s, 2.6 * s, 0.5 * s, c, "Neon", { ry = math.pi / 4 })
	box(out, "ShardGlass", "Block", 0, 0.1 * s, 0, 0.95 * s, 3.2 * s, 0.7 * s, c, "Glass", { t = 0.45, ry = math.pi / 4, rz = 0.06 })
	box(out, "ShardFacet", "Wedge", 0.42 * s, 0.7 * s, 0, 0.4 * s, 1.5 * s, 0.5 * s, "#fff1cf", "Glass", { t = 0.35, rz = -0.22 })
	box(out, "ShardFacet", "Wedge", -0.4 * s, -0.5 * s, 0.1 * s, 0.4 * s, 1.7 * s, 0.5 * s, "#fff1cf", "Glass", { t = 0.35, rz = 0.2, ry = math.pi })
	box(out, "ShardTip", "Block", 0.04 * s, 1.75 * s, 0, 0.42 * s, 0.7 * s, 0.42 * s, c, "Neon", { rz = 0.5, ry = math.pi / 4 })
	return out
end

-- The sun, the moon or the star in faded paint, `s` across, its front toward local -z.
local function paintSign(out: { Piece }, sign: string, u: number, y: number, s: number, c: string, wall: string)
	if sign == "sun" then
		box(out, "PaintSun", "Cylinder", u, y, -0.06, 0.06, s * 0.6, s * 0.6, c, "SmoothPlastic", { ry = HALF_PI })
		for k = 0, 7 do
			local a = k * math.pi / 4
			box(out, "PaintRay", "Block", u + math.sin(a) * s * 0.43, y + math.cos(a) * s * 0.43, -0.06, s * 0.09, s * 0.2, 0.05, c, "SmoothPlastic", { rz = -a })
		end
	elseif sign == "moon" then
		-- (A crescent of short strokes, fat in the middle and fine at its horns, open to the right.)
		for k = 0, 15 do
			local a = math.rad(42 + (k + 0.5) * 276 / 16)
			local t = s * (0.03 + 0.21 * math.sin((k + 0.5) / 16 * math.pi))
			local r = s * 0.42 - t / 2
			box(out, "PaintMoon", "Block", u + math.cos(a) * r, y + math.sin(a) * r, -0.05 - (k % 2) * 0.004, t, s * 0.145, 0.05, c, "SmoothPlastic", { rz = a })
		end
	else
		-- (Five points round a middle, each a pair of wedges back to back.)
		box(out, "PaintStar", "Cylinder", u, y, -0.05, 0.05, s * 0.42, s * 0.42, c, "SmoothPlastic", { ry = HALF_PI })
		local bw, len, r0 = s * 0.15, s * 0.36, s * 0.15
		for k = 0, 4 do
			local a = k * math.pi * 2 / 5
			for _, sd in { -1, 1 } do
				-- (Its point out along the way a, its base bw to that side.)
				local ox, oy = math.sin(a), math.cos(a)
				local cu = u + ox * (r0 + len / 2) + sd * oy * bw / 2
				local cy = y + oy * (r0 + len / 2) - sd * ox * bw / 2
				local w = box(out, "PaintStar", "Wedge", cu, cy, -0.05, 0.05, len, bw, c, "SmoothPlastic")
				-- (A wedge is tall at its +z: that side to the middle line.)
				Kit.orient(w, { 0, 0, sd }, { ox, oy, 0 }, { -sd * oy, sd * ox, 0 })
			end
		end
	end
end
-- A clue on a wall of the ghost town: old boards, the sign and its number in the bank's red paint.
function Sand.cluePieces(k: number): { Piece }
	local out: { Piece } = {}
	local wall, paint = "#a08c74", "#b02a1a"
	for j = 0, 3 do
		box(out, "ClueBoard", "Block", 0, -1.8 + j * 1.2, 0.02 * (j % 2), 7, 1.14, 0.14, if j % 2 == 0 then wall else "#8a7762", "WoodPlanks")
	end
	for _, sx in { -1, 1 } do
		box(out, "ClueBatten", "Block", sx * 3.2, 0, -0.06, 0.4, 5, 0.12, "#6f5d4b", "Wood")
		for _, sy in { -1, 1 } do
			box(out, "ClueNail", "Cylinder", sx * 3.2, sy * 1.9, -0.15, 0.06, 0.2, 0.2, "#3a332c", "Metal", { ry = HALF_PI })
		end
	end
	local at = #out
	paintSign(out, Sand.CLUES[k].sign, -1.3, 0, 3, paint, wall)
	for i = at + 1, #out do
		out[i].v -= 0.05
	end
	box(out, "ClueNumber", "Block", 1.5, 0, -0.09, 2.2, 3.4, 0.05, wall, "WoodPlanks", { t = 1, text = tostring(Sand.CODE[k]), tc = paint, ts = "none", font = "LuckiestGuy", noFrame = true })
	-- (Paint run down from the sign.)
	for j, dx in { -0.8, 0.78 } do
		local l = 0.9 + (j % 2) * 0.45
		box(out, "PaintRun", "Block", -1.3 + dx, -0.85 - l / 2, -0.1, 0.13, l, 0.04, paint, "SmoothPlastic")
	end
	-- An old lantern on a bracket over it, so it can be read after dark too.
	box(out, "ClueBracket", "Block", 0, 3.5, -0.75, 0.16, 0.16, 1.7, "#3a332c", "Metal")
	box(out, "ClueStrut", "Block", 0, 3.12, -0.42, 0.12, 0.12, 1, "#3a332c", "Metal", { rx = 0.8 })
	box(out, "ClueHook", "Block", 0, 3.28, -1.45, 0.08, 0.4, 0.08, "#3a332c", "Metal")
	box(out, "ClueLampCap", "Cylinder", 0, 3.06, -1.45, 0.14, 0.7, 0.7, "#3a332c", "Metal", { rz = HALF_PI })
	box(out, "ClueLampGlass", "Cylinder", 0, 2.7, -1.45, 0.6, 0.46, 0.46, "#ffd27a", "Neon", { rz = HALF_PI, light = { range = 14, brightness = 0.9, colour = "#ffd9a0" } })
	for k2 = 0, 3 do
		local a = k2 * HALF_PI + math.pi / 4
		box(out, "ClueLampBar", "Block", math.sin(a) * 0.3, 2.7, -1.45 + math.cos(a) * 0.3, 0.06, 0.62, 0.06, "#3a332c", "Metal")
	end
	box(out, "ClueLampFoot", "Cylinder", 0, 2.36, -1.45, 0.12, 0.66, 0.66, "#3a332c", "Metal", { rz = HALF_PI })
	return out
end
-- The plate over the vault door: which sign goes on which dial.
function Sand.platePieces(): { Piece }
	local out: { Piece } = {}
	box(out, "VaultPlate", "Block", 0, 8.75, -0.62, 6.4, 1.9, 0.16, "#b08d3c", "Metal")
	box(out, "VaultPlateIn", "Block", 0, 8.75, -0.7, 6, 1.5, 0.06, "#3b2c1c", "Metal")
	for k, q in Sand.CLUES do
		paintSign(out, q.sign, (2 - k) * 1.8, 8.75, 1.2, "#f3d27a", "#3b2c1c")
	end
	-- (paintSign draws at z 0: brought out in front of the plate.)
	for i = 3, #out do
		out[i].v -= 0.72
	end
	for _, sx in { -1, 1 } do
		box(out, "PlateBolt", "Cylinder", sx * 2.85, 8.75, -0.74, 0.08, 0.3, 0.3, "#e8c66a", "Metal", { ry = HALF_PI })
	end
	return out
end

-- One ledge of the mesa climb (y 0 its top): a slab of red rock with a paler worn top, propped on
-- the cliff; a camp has a lantern, a bedroll and the rope's post.
function Sand.ledgePieces(l: any, i: number): { Piece }
	local out: { Piece } = {}
	local w, d = l.w, l.d
	local red, dark, pale = "#a4512f", "#7f3b23", "#c77a4c"
	if l.kind == "crumble" then
		box(out, "CrumbleTop", "Block", 0, -0.45, 0, w, 0.9, d, "#c99263", "Sandstone", { solid = true })
		box(out, "CrumbleUnder", "Block", 0.3, -1.25, -0.5, w * 0.7, 0.9, d * 0.7, "#a86f46", "Slate", { ry = 0.2 })
		for k = 0, 2 do
			span(out, "CrumbleCrack", "Block", { -w * 0.36 + k * w * 0.3, 0.02, -d * 0.35 + k }, { -w * 0.1 + k * w * 0.26, 0.02, d * 0.4 - k * 1.2 }, 0.16, 0.05, "#5a321f", "SmoothPlastic")
		end
		box(out, "LedgeChalk", "Block", 0, -0.45, d / 2 + 0.03, w - 0.4, 0.3, 0.08, "#f2a35a", "SmoothPlastic")
		box(out, "CrumbleChip", "Block", w * 0.42, -0.2, d * 0.4, 1.1, 0.8, 1, "#b87e52", "Slate", { ry = 0.6, rz = 0.3 })
		return out
	end
	box(out, "LedgeTop", "Block", 0, -0.3, 0, w, 0.6, d, pale, "Sandstone", { solid = true })
	box(out, "LedgeBody", "Block", 0, -1.3, -0.4, w + 0.7, 1.5, d - 0.4, red, "Slate", { solid = true, ry = 0.04 })
	box(out, "LedgeRoot", "Wedge", 0, -3.2, -d * 0.2, w * 0.8, 2.6, d * 0.7, dark, "Slate", { rx = math.pi, ry = math.pi })
	box(out, "LedgeLump", "Block", w * 0.42, -0.8, d * 0.3, 1.8, 1.7, 2, red, "Slate", { ry = 0.5, rz = 0.15 })
	box(out, "LedgeLump", "Block", -w * 0.45, -1, -d * 0.1, 1.6, 1.9, 2.6, dark, "Slate", { ry = -0.35 })
	if i % 2 == 1 and l.kind ~= "camp" then
		-- A tuft of dry brush in a crack.
		for k = 0, 3 do
			local a = k * 1.7 + i
			span(out, "LedgeBrush", "Block", { w * 0.32, 0, -d * 0.3 }, { w * 0.32 + math.cos(a) * 0.6, 0.9 + (k % 2) * 0.3, -d * 0.3 + math.sin(a) * 0.6 }, 0.1, 0.1, "#9a8a4a", "Grass")
		end
	end
	-- The way up shows from the ground: a chalked edge, a pennant on a cane.
	box(out, "LedgeChalk", "Block", 0, -0.3, d / 2 + 0.03, w - 0.4, 0.34, 0.08, "#f6ecd2", "SmoothPlastic")
	if l.kind ~= "camp" then
		post(out, "PennantPole", -w * 0.42, -0.2, d * 0.36, 4.2, 0.16, "#6f5640", "Wood")
		box(out, "Pennant", "Wedge", -w * 0.42, 3.4, d * 0.36 + 0.75, 0.08, 0.9, 1.5, if i % 2 == 0 then C.teal else "#e8553a", "Fabric", { rx = math.pi })
	end
	-- A dab of white paint on the way (an old climber's mark).
	box(out, "ClimbMark", "Block", 0, 0.02, d * 0.38, 1.1, 0.05, 0.35, "#f2ead8", "SmoothPlastic", { ry = 0.5 })
	if l.kind == "camp" then
		box(out, "Bedroll", "Cylinder", -4, 0.55, -2.6, 3.4, 1.1, 1.1, "#5c7c8a", "Fabric", { ry = 0.2 })
		for _, sx in { -1, 1 } do
			box(out, "BedrollStrap", "Cylinder", -4 + sx * 1, 0.55, -2.6 - sx * 0.2, 0.25, 1.18, 1.18, "#4a3020", "Fabric", { ry = 0.2 })
		end
		box(out, "CampPack", "Block", -1.4, 0.8, -3.2, 1.6, 1.6, 1.1, "#7a5230", "Fabric", { ry = -0.3 })
		box(out, "CampPackFlap", "Block", -1.4, 1.5, -3.3, 1.7, 0.35, 1.3, "#5f3f24", "Fabric", { ry = -0.3 })
		post(out, "RopePost", 4.4, -0.4, 3.6, 3.6, 0.6, "#6f5640", "Wood", { solid = true })
		for k = 0, 2 do
			box(out, "RopeCoil", "Cylinder", 4.4, 1.6 + k * 0.3, 3.6, 0.28, 1, 1, "#cdb07a", "Fabric", { rz = HALF_PI })
		end
		span(out, "RopeDown", "Block", { 4.4, 1.8, 3.9 }, { 4.4, -5, 6.4 }, 0.2, 0.2, "#cdb07a", "Fabric")
		post(out, "LanternPole", 5.2, -0.3, -2.4, 5, 0.3, "#4a3a2e", "Wood")
		box(out, "LanternArm", "Block", 4.6, 4.5, -2.4, 1.5, 0.2, 0.2, "#4a3a2e", "Wood")
		box(out, "LanternGlass", "Cylinder", 4, 3.8, -2.4, 0.9, 0.6, 0.6, C.glow, "Neon", { rz = HALF_PI, light = { range = 20, brightness = 1.4, colour = C.glow } })
		box(out, "LanternCap", "Block", 4, 4.35, -2.4, 0.8, 0.16, 0.8, "#3b2f26", "Metal")
	end
	return out
end
-- The finger of rock the mesa's shard stands on (y 0 the shard's middle).
function Sand.pedestalPieces(): { Piece }
	local out: { Piece } = {}
	box(out, "Finger", "Block", 0, -3.6, 0, 2.6, 3, 2.4, "#a4512f", "Slate", { ry = 0.3, solid = true })
	box(out, "Finger", "Block", 0.1, -2.3, 0, 1.8, 1.2, 1.7, "#c77a4c", "Sandstone", { ry = 0.7 })
	box(out, "FingerFoot", "Block", 0.8, -4.3, 0.6, 3, 1.6, 2.6, "#7f3b23", "Slate", { ry = -0.4 })
	for k = 0, 4 do
		local a = k * math.pi * 2 / 5
		box(out, "FingerStone", "Block", math.sin(a) * 3.2, -4.5, math.cos(a) * 3.2, 0.9, 0.7, 0.8, if k % 2 == 0 then "#8c4629" else "#b96a42", "Slate", { ry = a })
	end
	return out
end

-- A canyon mark: a round of smooth stone let into the wall, its picture cut in it (front local -z).
function Sand.glyphPieces(k: number): { Piece }
	local out: { Piece } = {}
	box(out, "GlyphStone", "Cylinder", 0, 0, 0.3, 1, 5, 5, "#7a4029", "Slate", { ry = HALF_PI })
	box(out, "GlyphRim", "Cylinder", 0, 0, 0.1, 0.9, 4.4, 4.4, "#b79bff", "Neon", { ry = HALF_PI, glow = true })
	box(out, "GlyphFace", "Cylinder", 0, 0, 0, 0.9, 3.9, 3.9, "#3c2b4d", "Slate", { ry = HALF_PI })
	box(out, "GlyphPicture", "Block", 0, 0, -0.47, 2.7, 2.7, 0.05, "#3c2b4d", "SmoothPlastic", { t = 1, text = Sand.GLYPHS[k].icon, tc = "#ffffff", ts = "none", noFrame = true })
	return out
end
-- The song's slab, leaning on the wall (y 0 the floor; its front local -z).
function Sand.slabPieces(): { Piece }
	local out: { Piece } = {}
	box(out, "SongSlab", "Block", 0, 3.4, 0, 7.4, 7, 1, "#8f4b30", "Slate", { rx = -0.12, solid = true })
	box(out, "SongFace", "Block", 0, 3.4, -0.52, 6.6, 6.2, 0.12, "#6b3622", "Slate", { rx = -0.12, text = "THE\nCANYON'S\nSONG", tc = "#e9c9a0", ts = "none", font = "LuckiestGuy", noFrame = true })
	box(out, "SongFoot", "Block", 0, 0.3, -0.9, 9, 1, 3, "#7f3b23", "Slate", { ry = 0.05 })
	for k = 0, 4 do
		box(out, "SongStone", "Block", -4 + k * 2, 0.4, -2.2 - (k % 2) * 0.7, 1.2, 0.8, 1, if k % 2 == 0 then "#a4512f" else "#8c4629", "Slate", { ry = k * 0.9 })
	end
	return out
end

-- The city's gate, standing on its frame (y 0 the sand when it's up): a round stone door between two
-- pylons, a sun over it with the five shards' sockets, steps down into the dark behind.
function Sand.gatePieces(): { Piece }
	local out: { Piece } = {}
	local S, D, E, G = C.stone, C.stoneDark, C.stoneDeep, C.gold
	-- The apron and its edge stones.
	box(out, "GateApron", "Block", 0, -0.6, 7, 24, 1.6, 14, D, "Sandstone", { solid = true })
	box(out, "GateApronIn", "Block", 0, -0.55, 7, 18, 1.62, 12.6, S, "Sandstone", {})
	for k = 0, 5 do
		box(out, "ApronInlay", "Block", 0, 0.28, 2 + k * 2, 5 - k * 0.6, 0.06, 0.4, G, "Metal")
	end
	-- The pylons: battered towers in three courses, banded, a cavetto cornice.
	for _, sx in { -1, 1 } do
		for k = 0, 2 do
			box(out, "GatePylon", "Block", sx * 9.6, 3 + k * 5.6, 0, 7.4 - k * 0.7, 5.7, 7 - k * 0.6, if k % 2 == 0 then S else C.pale, "Sandstone", { solid = true })
			box(out, "PylonBand", "Block", sx * 9.6, 5.6 + k * 5.6, 0, 7.7 - k * 0.7, 0.5, 7.3 - k * 0.6, if k == 1 then C.teal else G, if k == 1 then "SmoothPlastic" else "Metal")
		end
		box(out, "PylonCap", "Block", sx * 9.6, 17.6, 0, 7.6, 1, 7.4, D, "Sandstone")
		box(out, "PylonCap", "Block", sx * 9.6, 18.4, 0, 8.6, 0.8, 8.4, S, "Sandstone")
		-- An hourglass carved down each face.
		for q = 0, 3 do
			if q == 0 or q == 3 then
				box(out, "PylonHour", "Block", sx * 9.6, 7.6 + q * 1.5, 3.3, 2.8, 0.36, 0.5, G, "Metal")
			end
		end
		for _, sz in { -1, 1 } do
			span(out, "PylonHourSide", "Block", { sx * 9.6 - 1.2, 9.85 + sz * 2.1, 3.3 }, { sx * 9.6 + 1.2, 9.85 - sz * 2.1, 3.3 }, 0.4, 0.34, G, "Metal")
		end
		-- A brazier before each.
		post(out, "GateStem", sx * 8, 0.2, 10, 2.6, 0.8, D, "Sandstone", { solid = true })
		box(out, "GateBowl", "Cylinder", sx * 8, 3.1, 10, 0.9, 2.6, 2.6, C.goldDark, "Metal", { rz = HALF_PI })
		box(out, "GateFire", "Cylinder", sx * 8, 3.5, 10, 0.3, 2, 2, C.sun, "Neon", { rz = HALF_PI, fire = true, light = { range = 26, brightness = 2, colour = C.sun } })
	end
	-- The lintel and the sun over the door, five sockets in it.
	box(out, "GateLintel", "Block", 0, 13.8, -0.4, 13, 3.4, 5.4, S, "Sandstone", { solid = true })
	box(out, "GateLintelBand", "Block", 0, 12.3, -0.4, 13.2, 0.5, 5.7, G, "Metal")
	box(out, "GateSun", "Cylinder", 0, 17.4, 0.4, 1.2, 8.4, 8.4, G, "Metal", { ry = HALF_PI })
	box(out, "GateSunIn", "Cylinder", 0, 17.4, 0.9, 0.6, 6.4, 6.4, C.goldDark, "Metal", { ry = HALF_PI })
	box(out, "GateSunEye", "Cylinder", 0, 17.4, 1.2, 0.4, 2.4, 2.4, C.sun, "Neon", { ry = HALF_PI, light = { range = 30, brightness = 1.6, colour = C.sun } })
	for k = 0, 11 do
		local a = k * math.pi / 6
		box(out, "GateRay", "Block", math.sin(a) * 5, 17.4 + math.cos(a) * 5, 0.4, 0.9, 2.2, 0.7, if k % 2 == 0 then G else C.goldDark, "Metal", { rz = -a })
	end
	for k, id in Sand.SHARDS do
		local a = (k - 3) * 0.62
		box(out, "GateSocket", "Block", math.sin(a) * 2.3, 17.4 + math.cos(a) * 2.3, 1.35, 0.8, 1.2, 0.3, Sand.SHARD[id].colour, "Neon", { rz = -a, tag = "socket" })
	end
	-- The doorway: dark, a warm glow far down it, and the steps.
	box(out, "GateDark", "Block", 0, 6, -3.4, 12, 12.4, 0.4, C.dark, "Slate", { solid = true })
	for _, sx in { -1, 1 } do
		box(out, "GateJamb", "Block", sx * 5.4, 6, -0.6, 1.4, 12.4, 4.6, D, "Sandstone", { solid = true })
	end
	for k = 0, 3 do
		box(out, "GateStep", "Block", 0, -0.2 - k * 0.8, 0.6 - k * 1.1, 9.6, 1.2, 1.2, if k % 2 == 0 then S else C.pale, "Sandstone")
	end
	-- (Arches one inside the next, each lit a little warmer: a passage running down.)
	local lit = { "#3f2a1a", "#5a3a20", "#8a5828", "#c98236", "#ffc46a" }
	for k = 1, 5 do
		box(out, "GatePassage", "Block", 0, 5.4 - k * 0.55, -3.16 + k * 0.05, 9.4 - k * 1.45, 10.4 - k * 1.6, 0.06, lit[k], if k >= 4 then "Neon" else "SmoothPlastic", { tag = "open" })
	end
	for _, sx in { -1, 1 } do
		-- A tall needle of stone at each corner of the apron, gold at its tip.
		box(out, "GateNeedleFoot", "Block", sx * 14, 0.6, 9, 3.4, 1.6, 3.4, D, "Sandstone", { solid = true })
		for k = 0, 3 do
			box(out, "GateNeedle", "Block", sx * 14, 3 + k * 3.2, 9, 2.2 - k * 0.32, 3.3, 2.2 - k * 0.32, if k % 2 == 0 then S else C.pale, "Sandstone", { solid = k == 0 })
			box(out, "NeedleMark", "Block", sx * 14, 3 + k * 3.2, 9 + 1.12 - k * 0.16, 0.9 - k * 0.12, 1.5, 0.08, if k % 2 == 0 then C.teal else G, if k % 2 == 0 then "SmoothPlastic" else "Metal", { rz = if k % 2 == 0 then 0 else math.pi / 4 })
		end
		box(out, "NeedleTip", "Block", sx * 14, 14.7, 9, 0.9, 0.9, 0.9, G, "Metal", { ry = math.pi / 4, rz = math.pi / 4 })
	end
	-- The round door, rolled aside.
	box(out, "GateDoor", "Cylinder", 7.4, 5.4, 4.4, 1.3, 10.4, 10.4, E, "Sandstone", { ry = HALF_PI + 0.12, solid = true })
	box(out, "GateDoorRim", "Cylinder", 7.35, 5.4, 4.95, 0.5, 8.8, 8.8, D, "Sandstone", { ry = HALF_PI + 0.12 })
	box(out, "GateDoorBoss", "Cylinder", 7.3, 5.4, 5.25, 0.4, 3, 3, G, "Metal", { ry = HALF_PI + 0.12 })
	-- Sand still pouring off it, heaped at its feet.
	for k = 0, 6 do
		local a = k * 0.9
		box(out, "GateDrift", "Egg", math.sin(a) * 12.4, -0.5, 1 + math.cos(a) * 5.6, 8 + (k % 3) * 2, 2.6 + (k % 2), 6 + (k % 2) * 2, C.sand, "Sand")
	end
	return out
end

-- ---- The flooded mine -------------------------------------------------------------------------------

-- One ore cart (y 0 the rails' top, its nose toward +v).
function Sand.cartPieces(): { Piece }
	local out: { Piece } = {}
	local iron, rust, wood = "#4a4744", "#8a4a2c", "#6b4a30"
	box(out, "CartFloor", "Block", 0, 1.3, 0, 4.2, 0.4, 6, wood, "WoodPlanks")
	for _, sx in { -1, 1 } do
		box(out, "CartSide", "Block", sx * 2.2, 2.4, 0, 0.3, 2.4, 6.2, rust, "Metal", { rz = -sx * 0.12 })
		box(out, "CartRim", "Block", sx * 2.36, 3.6, 0, 0.4, 0.3, 6.6, iron, "Metal")
		for _, sz in { -1, 1 } do
			box(out, "CartWheel", "Cylinder", sx * 1.7, 0.75, sz * 1.8, 0.4, 1.5, 1.5, iron, "Metal")
			box(out, "CartHub", "Cylinder", sx * 1.95, 0.75, sz * 1.8, 0.2, 0.5, 0.5, rust, "Metal")
			box(out, "CartStrap", "Block", sx * 2.3, 2.4, sz * 1.9, 0.2, 2.5, 0.4, iron, "Metal", { rz = -sx * 0.12 })
		end
	end
	for _, sz in { -1, 1 } do
		box(out, "CartEnd", "Block", 0, 2.4, sz * 3, 4.2, 2.4, 0.3, rust, "Metal")
		box(out, "CartRim", "Block", 0, 3.6, sz * 3.1, 4.9, 0.3, 0.4, iron, "Metal")
		box(out, "CartBuffer", "Cylinder", 0, 1.3, sz * 3.5, 0.8, 0.9, 0.9, iron, "Metal", { ry = HALF_PI })
	end
	box(out, "CartSeat", "Block", 0, 1.9, -1.2, 3.6, 0.5, 1.4, wood, "WoodPlanks")
	post(out, "CartLampPole", 0, 3.5, 3, 1.3, 0.22, iron, "Metal")
	box(out, "CartLamp", "Cylinder", 0, 5.1, 3, 0.9, 0.8, 0.8, C.glow, "Neon", { rz = HALF_PI, light = { range = 46, brightness = 2.4, colour = "#ffd9a0" } })
	box(out, "CartLampCap", "Cylinder", 0, 5.65, 3, 0.2, 1.1, 1.1, iron, "Metal", { rz = HALF_PI })
	return out
end

-- The deep level's still pieces, in DEEP's frame (a across, y, b along).
function Sand.deepPieces(): { Piece }
	local out: { Piece } = {}
	local rock, rock2, rock3 = "#4d3a30", "#5f473a", "#3b2c25"
	local wood, wood2, iron = "#6f5640", "#4c3a2a", "#4a4744"
	local h = Kit.hash
	-- The way down: rails on sleepers, rock round, timber sets, a lantern on every other one.
	local SEG = 10
	for b = Sand.RIDE - 12, -SEG, SEG do
		local y0, y1 = Sand.railY(b), Sand.railY(b + SEG)
		local ym, tilt = (y0 + y1) / 2, -math.atan2(y1 - y0, SEG)
		local bm = b + SEG / 2
		local k = math.floor(b / SEG)
		box(out, "TunnelFloor", "Block", 0, ym - 1, bm, 15, 1.6, SEG + 1, rock3, "Slate", { rx = tilt })
		for _, sx in { -1, 1 } do
			box(out, "TunnelRail", "Block", sx * 1.7, ym - 0.12, bm, 0.3, 0.3, SEG + 0.3, "#8b8680", "Metal", { rx = tilt })
			box(out, "TunnelWall", "Block", sx * (7.6 + h(k, sx + 3) * 0.8), ym + 5, bm, 2.4, 14, SEG + 1, if k % 2 == 0 then rock else rock2, "Slate", { rx = tilt, ry = sx * 0.05 })
			box(out, "TunnelLump", "Block", sx * 6.6, ym + 1 + h(k, sx + 9) * 6, bm + h(k, sx + 5) * 4 - 2, 1.8, 2.6, 3.4, if h(k, sx) > 0.5 then rock2 else rock, "Slate", { ry = h(k, 7) * 2, rz = h(k, 8) })
		end
		box(out, "TunnelRoof", "Block", 0, ym + 12.2, bm, 16, 2, SEG + 1, rock, "Slate", { rx = tilt })
		for q = 0, 2 do
			box(out, "Sleeper", "Block", 0, ym - 0.36 + (y1 - y0) * (q - 1) / 3, b + 1.7 + q * 3.3, 5.4, 0.3, 0.9, wood2, "Wood", { rx = tilt, lod = "fine" })
		end
		if k % 2 == 0 then
			for _, sx in { -1, 1 } do
				box(out, "SetPost", "Block", sx * 5.4, ym + 4.6, bm, 1, 11, 1, wood, "Wood")
				span(out, "SetBrace", "Block", { sx * 5.4, ym + 7.4, bm }, { sx * 3.2, ym + 9.9, bm }, 0.6, 0.6, wood2, "Wood", { lod = "fine" })
			end
			box(out, "SetCap", "Block", 0, ym + 10.4, bm, 12.4, 1.1, 1.2, wood, "Wood")
			local s = if k % 4 == 0 then 1 else -1
			span(out, "LampChain", "Block", { s * 3.4, ym + 9.9, bm }, { s * 3.4, ym + 8.4, bm }, 0.1, 0.1, iron, "Metal", { lod = "fine" })
			box(out, "MineLamp", "Cylinder", s * 3.4, ym + 7.9, bm, 1, 0.8, 0.8, C.glow, "Neon", { rz = HALF_PI, light = { range = 26, brightness = 1.8, colour = "#ffcf8a" } })
			box(out, "MineLampCap", "Cylinder", s * 3.4, ym + 8.45, bm, 0.2, 1.1, 1.1, iron, "Metal", { rz = HALF_PI, lod = "fine" })
		elseif h(k, 31) > 0.4 then
			-- Seams of gold in the wall.
			for q = 0, 2 do
				box(out, "GoldSeam", "Block", 6.3, ym + 3 + q * 1.3, bm - 2 + q * 1.4, 0.5, 0.5, 1.6, C.gold, "Metal", { ry = 0.3 * q, rz = 0.5, lod = "fine" })
			end
		end
	end
	-- The landing: planks to the shaft's edge, the buffer stop, crates and a work bench of tools.
	local W = 26 -- its half width
	box(out, "LandingFloor", "Block", 0, -1, 4.5, W * 2, 2, 31, rock3, "Slate", { solid = true })
	for k = 0, 8 do
		box(out, "LandingPlank", "Block", -12 + k * 3, 0.06, 12, 2.9, 0.16, 13, if k % 2 == 0 then wood else "#7c6048", "WoodPlanks")
	end
	for b = -10, 4, 2.4 do
		box(out, "Sleeper", "Block", 0, 0.05, b, 5.4, 0.3, 0.9, wood2, "Wood")
	end
	for _, sx in { -1, 1 } do
		box(out, "TunnelRail", "Block", sx * 1.7, 0.3, -2.5, 0.3, 0.3, 16, "#8b8680", "Metal")
		span(out, "BufferLeg", "Block", { sx * 1.7, 0.2, 9 }, { sx * 1.7, 2.6, 6.4 }, 0.6, 0.6, iron, "Metal")
	end
	box(out, "BufferBeam", "Block", 0, 2.6, 6.2, 5.4, 1, 0.8, "#b8322a", "Wood", { solid = true })
	-- The cavern's rock: walls, a rough roof with hanging points, the back wall.
	for k = 0, 9 do
		local b = -7 + k * 10
		for _, sx in { -1, 1 } do
			box(out, "CavernWall", "Block", sx * (W + 2 + h(k, sx + 40) * 1.6), 9, b, 6, 66, 11, if k % 2 == 0 then rock else rock2, "Slate", { solid = true, ry = sx * (h(k, 41) - 0.5) * 0.2 })
			box(out, "CavernLump", "Block", sx * (W - 0.4), 1 + h(k, sx + 42) * 12, b + 3, 3.4, 5, 5, if h(k, sx) > 0.5 then rock else rock2, "Slate", { ry = (h(k, 43) - 0.5) * 0.7, rz = (h(k, 44) - 0.5) * 0.5 })
		end
		box(out, "CavernRoof", "Block", 0, 33 + h(k, 45) * 2, b, W * 2 + 6, 6, 11, if k % 2 == 0 then rock2 else rock, "Slate")
		for q = 0, 2 do
			local a, l = (h(k, 50 + q) - 0.5) * 44, 3 + h(k, 60 + q) * 6
			post(out, "Stalactite", a, 31 - l, b, l, 1.6, rock2, "Slate", { lod = "fine" })
			post(out, "Stalactite", a, 31 - l * 1.5, b, l, 1, rock, "Slate", { lod = "fine" })
			post(out, "Stalactite", a, 31 - l * 1.9, b, l, 0.45, rock2, "Slate", { lod = "fine" })
		end
	end
	for _, sx in { -1, 1 } do
		box(out, "CavernFront", "Block", sx * 18, 14, -11.5, 22, 42, 3, rock, "Slate", { solid = true })
	end
	box(out, "CavernFrontTop", "Block", 0, 24, -11.5, 16, 24, 3, rock2, "Slate")
	box(out, "TunnelStop", "Block", 0, 6, -13, 15, 13, 0.6, rock3, "Slate", { solid = true, t = 1 })
	box(out, "CavernBack", "Block", 0, 9, 87, W * 2 + 8, 66, 5, rock2, "Slate", { solid = true })
	-- The shaft: its timbered lip, the walls down to the water, planks pinned across.
	box(out, "ShaftLip", "Block", 0, 0.2, 19.6, W * 2, 0.9, 1.2, wood, "Wood", { solid = true })
	box(out, "ShaftNear", "Block", 0, -10, 19, W * 2, 18, 2, rock, "Slate", { solid = true })
	box(out, "ShaftFar", "Block", 0, -10, 60, W * 2, 18, 2, rock, "Slate", { solid = true })
	box(out, "ShaftBed", "Block", 0, -21, 39.5, W * 2, 2, 43, rock3, "Slate", { solid = true })
	for k = 0, 4 do
		local a = -22 + k * 11
		for _, b in { 20.3, 58.8 } do
			box(out, "ShaftPost", "Block", a, -9, b, 1, 18, 0.8, wood2, "Wood", { lod = "near" })
		end
	end
	-- The far side: the ledge, the cage's ring of stones, crystals of sun-glass growing in the rock.
	box(out, "FarLedge", "Block", 0, -1, 73, W * 2, 2, 25, rock3, "Slate", { solid = true })
	box(out, "FarLip", "Block", 0, 0.1, 60.8, W * 2, 0.6, 1, wood, "Wood", { solid = true })
	box(out, "ShardPlinth", "Cylinder", 0, 0.5, 72, 1, 7, 7, rock2, "Slate", { rz = HALF_PI, solid = true })
	box(out, "ShardPlinth", "Cylinder", 0, 1.2, 72, 0.6, 4.6, 4.6, "#8a7048", "Sandstone", { rz = HALF_PI, solid = true })
	for k = 0, 11 do
		local a = 0.4 + k * 0.52
		local r = 11 + h(k, 71) * 9
		local u, v = math.cos(a) * r * 1.4, 74 + math.abs(math.sin(a)) * r * 0.6
		local l = 2.4 + h(k, 72) * 4
		local c = if k % 3 == 0 then "#ffd84a" elseif k % 3 == 1 then "#ffb347" else "#fff1cf"
		local p = box(out, "SunCrystal", "Block", u, l * 0.35, v, 1, l, 1, c, if k % 4 == 0 then "Neon" else "Glass", { ry = a * 2, rz = (h(k, 73) - 0.5) * 0.9, rx = (h(k, 74) - 0.5) * 0.9, t = if k % 4 == 0 then 0 else 0.25 })
		if k % 4 == 0 then
			p.light = { range = 22, brightness = 1.4, colour = c }
		end
	end
	-- Lanterns round the landing and on the far ledge.
	for _, q in { { -15, 8 }, { 15, 8 }, { -17, 66 }, { 17, 66 } } do
		post(out, "LampPost", q[1], 0, q[2], 7, 0.6, wood2, "Wood", { solid = true })
		box(out, "LampArm", "Block", q[1] - math.sign(q[1]) * 0.9, 6.7, q[2], 2, 0.3, 0.3, wood2, "Wood")
		box(out, "MineLamp", "Cylinder", q[1] - math.sign(q[1]) * 1.7, 5.7, q[2], 1.1, 0.9, 0.9, C.glow, "Neon", { rz = HALF_PI, light = { range = 34, brightness = 2, colour = "#ffcf8a" } })
		box(out, "MineLampCap", "Cylinder", q[1] - math.sign(q[1]) * 1.7, 6.35, q[2], 0.2, 1.2, 1.2, iron, "Metal", { rz = HALF_PI })
	end
	-- The pump house's things: a riveted boiler, pipes down into the shaft, crates, picks, a barrel.
	box(out, "Boiler", "Cylinder", 17, 3.2, 14, 9, 5.4, 5.4, "#7a3f28", "Metal", { ry = HALF_PI, solid = true })
	for k = 0, 3 do
		box(out, "BoilerBand", "Cylinder", 17, 3.2, 10.6 + k * 2.3, 0.4, 5.7, 5.7, iron, "Metal", { ry = HALF_PI })
	end
	box(out, "BoilerDoor", "Cylinder", 17, 3, 9.4, 0.4, 2.6, 2.6, "#2f2b28", "Metal", { ry = HALF_PI })
	box(out, "BoilerFire", "Block", 17, 3, 9.15, 1.4, 0.8, 0.1, "#ff8a2f", "Neon", { light = { range = 14, brightness = 1.4, colour = "#ff8a2f" } })
	post(out, "BoilerStack", 17, 5.6, 15, 9, 1.3, iron, "Metal")
	for k = 0, 2 do
		local c = if k == 1 then "#b08d3c" else iron
		rod(out, "PumpPipe", { 15.4 + k * 1.6, 1.4 + k * 0.9, 18 }, { 15.4 + k * 1.6, 1.4 + k * 0.9, 21.2 }, 0.7, c, "Metal")
		rod(out, "PumpPipe", { 15.4 + k * 1.6, 1.6 + k * 0.9, 21.2 }, { 15.4 + k * 1.6, -19, 21.2 }, 0.7, c, "Metal")
		box(out, "PipeCollar", "Cylinder", 15.4 + k * 1.6, 0.6, 21.2, 0.4, 1.1, 1.1, iron, "Metal", { rz = HALF_PI })
	end
	for k, q in { { -18, 13, 3 }, { -21, 12, 2.4 }, { -18.4, 13, 2.2 } } do
		box(out, "Crate", "Block", q[1], (if k == 3 then 4.1 else q[3] / 2), q[2], q[3], q[3], q[3], "#8b7356", "WoodPlanks", { ry = k * 0.4, solid = k < 3 })
		box(out, "CrateEdge", "Block", q[1], (if k == 3 then 5.15 else q[3] - 0.1), q[2], q[3] + 0.1, 0.25, q[3] + 0.1, wood2, "Wood", { ry = k * 0.4 })
	end
	Kit.barrel(out, -21.5, 0, 5, "#6b543d")
	for k = 0, 2 do
		span(out, "PickHandle", "Block", { -23.2, 0.2, -2 + k * 2 }, { -23.8, 4.4, -2.4 + k * 2 }, 0.25, 0.25, "#8a7256", "Wood")
		box(out, "PickHead", "Block", -23.8, 4.4, -2.4 + k * 2, 0.4, 0.4, 2.6, iron, "Metal", { rx = 0.12 })
	end
	-- The gauge: a tall board by the levers, marks 0 to 10, red paint on the one it must sit at.
	box(out, "GaugeBoard", "Block", 11, 6, 18.4, 3, 12, 0.5, wood, "WoodPlanks", { solid = true })
	for k = 0, 10 do
		local y = 0.8 + k * 1.04
		box(out, "GaugeTick", "Block", 11.9, y, 18.1, 0.8, 0.14, 0.1, if k == Sand.WATER_MARK then "#e23b2e" else "#f2ead8", "SmoothPlastic")
		if k == Sand.WATER_MARK then
			box(out, "GaugePlate", "Block", 10.2, y, 18.13, 1.35, 1, 0.06, "#c9281c", "SmoothPlastic")
		end
		box(out, "GaugeNumber", "Block", 10.2, y, 18.08, 1.3, 0.95, 0.06, wood, "SmoothPlastic", { t = 1, text = tostring(k), tc = if k == Sand.WATER_MARK then "#ffffff" else "#f2ead8", ts = "none", font = "LuckiestGuy", noFrame = true })
	end
	box(out, "GaugeMark", "Block", 11.75, 0.8 + Sand.WATER_MARK * 1.04, 18.12, 1.5, 0.3, 0.06, "#e23b2e", "Neon")
	return out
end
-- The gauge's float for a water level: its height on the board (DEEP's frame, a 11, b 18).
function Sand.gaugeY(level: number): number
	return 0.8 + level * 1.04
end
-- A lever on its stand (y 0 the floor), its words on a plate; its handle apart (tag "handle").
function Sand.leverPieces(k: number): { Piece }
	local out: { Piece } = {}
	local colour = ({ "#3f7fbf", "#c98a2e", "#b8322a" })[k]
	box(out, "LeverBase", "Block", 0, 0.7, 0, 2.6, 1.4, 1.8, "#4a4744", "Metal", { solid = true })
	box(out, "LeverQuadrant", "Cylinder", 0, 1.5, 0.1, 0.5, 1.7, 1.7, "#6a6560", "Metal")
	box(out, "LeverPlate", "Block", 0, 0.75, -0.95, 2.5, 0.9, 0.1, colour, "Metal", { text = Sand.LEVERS[k].words, tc = "#ffffff", font = "LuckiestGuy", noFrame = true })
	span(out, "LeverHandle", "Block", { 0, 1.6, 0 }, { 0, 5, -1.2 }, 0.36, 0.36, "#9aa0a0", "Metal", { tag = "handle" })
	box(out, "LeverKnob", "Ball", 0, 5.1, -1.24, 0.9, 0.9, 0.9, colour, "SmoothPlastic", { tag = "handle" })
	return out
end
-- One raft (y 0 its deck's top).
function Sand.raftPieces(i: number): { Piece }
	local out: { Piece } = {}
	box(out, "RaftDeck", "Block", 0, -0.3, 0, 7.4, 0.6, 7, "#7c6048", "WoodPlanks", { solid = true })
	for k = 0, 3 do
		box(out, "RaftLog", "Cylinder", 0, -0.9, -2.6 + k * 1.75, 7.8, 1.1, 1.1, if (k + i) % 2 == 0 then "#6f5640" else "#5d4735", "Wood")
	end
	for _, sx in { -1, 1 } do
		box(out, "RaftLash", "Block", sx * 2.6, 0.03, 0, 0.35, 0.12, 7.1, "#cdb07a", "Fabric")
	end
	return out
end
-- The cage over the shard (y 0 the plinth's floor): it lifts when the water's right.
function Sand.cagePieces(): { Piece }
	local out: { Piece } = {}
	for k = 0, 9 do
		local a = k * math.pi / 5
		post(out, "CageBar", math.sin(a) * 2.6, 0.2, math.cos(a) * 2.6, 6, 0.3, "#3a3836", "Metal", { solid = true })
	end
	for _, y in { 0.5, 3.4, 6.2 } do
		for k = 0, 9 do
			local a, b = k * math.pi / 5, (k + 1) * math.pi / 5
			span(out, "CageHoop", "Block", { math.sin(a) * 2.6, y, math.cos(a) * 2.6 }, { math.sin(b) * 2.6, y, math.cos(b) * 2.6 }, 0.3, 0.3, "#4a4744", "Metal")
		end
	end
	span(out, "CageChain", "Block", { 0, 6.2, 0 }, { 0, 26, 0 }, 0.3, 0.3, "#4a4744", "Metal")
	return out
end

return Sand
