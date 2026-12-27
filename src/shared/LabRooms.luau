--!strict
-- The cliff lab's five experiments, and the last run through all of them (shared/LabDrive has the
-- driving, client/CliffLab draws one while you're in it). Each is a room of its own deep in the
-- rock, in its own frame: u = world x, y over its floor, v = world z, driven toward +v (Magnet Mile
-- goes round and round, along v a lap at a time). Pieces in shared/IslandKit's shape, with
--   steel = true     magnet wheels hold to it
--   phase = "red"    a red car drives through it
--   tag              what the client moves or changes ("beat:A", "ring:2", "fan:4", "core"...)

local function shared(name: string): any
	local env = (getfenv(1) :: any)
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end

local Kit = shared("IslandKit")
local Hall = shared("CliffHall")

local Rooms = {}

type Out = { { [string]: any } }
type Spot = { u: number, y: number, v: number, yaw: number? } -- yaw: 0 looks along +v, + turns toward +u

local PI = math.pi
local HALF_PI = PI / 2
local box: (...any) -> any, post: (...any) -> any, rod: (...any) -> any = Kit.box, Kit.post, Kit.rod
local text: (...any) -> any = Hall.text
local SOLID = { solid = true }
local CONC, CONC_L, CONC_D = "#8d929a", "#9ba0a8", "#747a83"
local STEEL, STEEL_D, IRON, YELLOW = "#6d7683", "#414955", "#2a3039", "#f2c230"
local WARM = "#ffdca8"

Rooms.ORDER = { "feather", "magnet", "bounce", "phase", "flip" }
Rooms.COLOUR = { feather = "#58c8ff", magnet = "#ffd23f", bounce = "#5be584", phase = "#ff5d73", flip = "#b06bff", run = "#ff8a3c" } :: { [string]: string }

-- Where each stands (its frame's origin) and how far it reaches from there.
Rooms.ROOMS = {
	feather = { x = -3850, y = -150, z = 6080, u0 = -75, u1 = 75, y0 = -70, y1 = 95, v0 = -232, v1 = 315 },
	magnet = { x = -3550, y = -190, z = 5960, u0 = -110, u1 = 110, y0 = -50, y1 = 125, v0 = -45, v1 = 170 },
	bounce = { x = -4080, y = -240, z = 6000, u0 = -48, u1 = 48, y0 = -5, y1 = 154, v0 = -48, v1 = 48 },
	phase = { x = -4080, y = -300, z = 5900, u0 = -132, u1 = 132, y0 = -5, y1 = 36, v0 = -32, v1 = 152 },
	flip = { x = -3700, y = -330, z = 5870, u0 = -36, u1 = 176, y0 = -30, y1 = 78, v0 = -50, v1 = 680 },
	run = { x = -3850, y = -330, z = 5870, u0 = -36, u1 = 36, y0 = -45, y1 = 100, v0 = -50, v1 = 1090 },
} :: { [string]: any }

-- Which room (x, y, z) is in, nil for none.
function Rooms.where(x: number, y: number, z: number): string?
	for id, r in Rooms.ROOMS do
		if x >= r.x + r.u0 and x <= r.x + r.u1 and y >= r.y + r.y0 - 30 and y <= r.y + r.y1 and z >= r.z + r.v0 and z <= r.z + r.v1 then
			return id
		end
	end
	return nil
end
function Rooms.at(id: string, u: number, y: number, v: number): (number, number, number)
	local r = Rooms.ROOMS[id]
	return r.x + u, r.y + y, r.z + v
end

-- ---- What they're all built of ----------------------------------------------------------------------

local SKIN = 9 -- how far the rock stands inside a room's reach

-- Rock all round a room, its bottom far down and dark (or its own floor), lamps up the walls.
local function shell(out: Out, id: string, seed: number, bottom: string?)
	local r = Rooms.ROOMS[id]
	local c = Rooms.COLOUR[id]
	local u0, u1, v0, v1 = r.u0 + SKIN, r.u1 - SKIN, r.v0 + SKIN, r.v1 - SKIN
	local y0, y1 = r.y0, r.y1 - SKIN
	Hall.rockWall(out, "v", u1, v0, v1, y0, y1, 1, seed)
	Hall.rockWall(out, "v", u0, v0, v1, y0, y1, -1, seed + 7)
	Hall.rockWall(out, "u", v1, u0, u1, y0, y1, 1, seed + 13)
	Hall.rockWall(out, "u", v0, u0, u1, y0, y1, -1, seed + 19)
	Hall.rockRoof(out, y1, u0, u1, v0, v1, seed + 29)
	-- Solid dark behind the rocks, so no sky shows where they meet.
	local BACK, G, T = "#1b1d23", 17, 2
	local um, vm, ym = (u0 + u1) / 2, (v0 + v1) / 2, (y0 + y1 + G) / 2
	local uw, vw, yh = u1 - u0 + 2 * G, v1 - v0 + 2 * G, y1 - y0 + G
	for _, q in { -1, 1 } do
		box(out, "Backing", "Block", um + q * (uw + T) / 2, ym, vm, T, yh, vw, BACK, "Slate")
		box(out, "Backing", "Block", um, ym, vm + q * (vw + T) / 2, uw, yh, T, BACK, "Slate")
	end
	box(out, "Backing", "Block", um, y1 + G + T / 2, vm, uw, T, vw, BACK, "Slate")
	local n = math.ceil((v1 - v0) / 90)
	for i = 1, n do
		box(out, "PitFloor", "Block", (u0 + u1) / 2, y0 - 1, v0 + (i - 0.5) * (v1 - v0) / n, u1 - u0 + 14, 2, (v1 - v0) / n + 0.1, bottom or "#10141c", "Slate", SOLID)
	end
	-- Concrete ribs with a lamp on each, pair by pair down the room.
	local k = math.max(math.floor((v1 - v0) / 75 + 0.5), 1)
	for i = 1, k do
		local v = v0 + (i - 0.5) * (v1 - v0) / k
		for _, q in { u0 + 1.5, u1 - 1.5 } do
			local side = if q < (u0 + u1) / 2 then 1 else -1
			box(out, "Rib", "Block", q, (y0 + y1) / 2, v, 6, y1 - y0, 7, if i % 2 == 0 then CONC else CONC_D, "Concrete")
			for _, h in (if y1 - y0 > 90 then { 0.32, 0.72 } else { 0.62 }) :: { number } do
				local y = y0 + (y1 - y0) * h
				box(out, "LampPlate", "Block", q + side * 3.2, y, v, 0.5, 13, 2.6, IRON, "Metal")
				local t = post(out, "LampTube", q + side * 3.9, y - 5.6, v, 11.2, 1, if h > 0.5 then WARM else c, "Neon")
				if side > 0 or i % 2 == 0 then
					t.light = { range = 58, brightness = 1.5, colour = if h > 0.5 then WARM else c }
				end
			end
		end
	end
end

-- A deck to drive on: concrete slabs over a steel frame, its top at y, glowing edges.
local function deck(out: Out, u0: number, u1: number, y: number, v0: number, v1: number, c: string?, legs: number?)
	local n = math.max(math.round((v1 - v0) / 24), 1)
	local len = (v1 - v0) / n
	for i = 1, n do
		box(out, "DeckSlab", "Block", (u0 + u1) / 2, y - 1, v0 + (i - 0.5) * len, u1 - u0, 2, len - 0.12, if i % 2 == 0 then CONC else CONC_L, "Concrete", SOLID)
	end
	box(out, "DeckFrame", "Block", (u0 + u1) / 2, y - 2.8, (v0 + v1) / 2, u1 - u0 - 3, 1.6, v1 - v0 - 1, STEEL_D, "Metal", SOLID)
	for _, q in { u0, u1 } do
		box(out, "DeckEdge", "Block", q + (if q == u0 then 0.4 else -0.4), y + 0.06, (v0 + v1) / 2, 0.8, 0.12, v1 - v0, c or YELLOW, if c then "Neon" else "Metal")
	end
	if legs then
		local k = math.max(math.floor((v1 - v0) / 60), 1)
		for i = 1, k do
			local v = v0 + (i - 0.5) * (v1 - v0) / k
			for _, q in { u0 + 5, u1 - 5 } do
				box(out, "DeckLeg", "Block", q, (y - 3.6 + legs) / 2, v, 4, y - 3.6 - legs, 4, CONC_D, "Concrete")
			end
			box(out, "DeckBeam", "Block", (u0 + u1) / 2, y - 4.6, v, u1 - u0 - 4, 2, 4.6, CONC_D, "Concrete")
		end
	end
end

-- A gate to drive through: posts and a head in its colour, a film across it. Its middle at (u, v),
-- its foot at y; the way through is along v (ry turns it).
local function arch(out: Out, u: number, y: number, v: number, w: number, h: number, c: string, tag: string?, ry: number?)
	local a = ry or 0
	local cs, sn = math.cos(a), math.sin(a)
	local function at(n: string, du: number, dy: number, dv: number, pw: number, ph: number, pd: number, col: string, m: string, extra: { [string]: any }?)
		local e: { [string]: any } = extra or {}
		e.ry = a
		return box(out, n, "Block", u + du * cs + dv * sn, y + dy, v - du * sn + dv * cs, pw, ph, pd, col, m, e)
	end
	for _, q in { -1, 1 } do
		at("ArchPost", q * (w / 2 + 1.2), h / 2 + 0.6, 0, 2.4, h + 1.2, 3.2, STEEL_D, "Metal", { solid = true })
		at("ArchGlow", q * (w / 2 - 0.1), h / 2, 0, 0.5, h, 1.6, c, "Neon")
		at("ArchFoot", q * (w / 2 + 1.2), 0.5, 0, 3.6, 1, 4.6, IRON, "Metal")
	end
	at("ArchHead", 0, h + 1.8, 0, w + 6, 2.6, 3.8, STEEL_D, "Metal", { solid = true })
	at("ArchGlow", 0, h + 0.3, 0, w, 0.5, 1.6, c, "Neon")
	at("ArchFilm", 0, h / 2, 0, w - 0.6, h, 0.2, c, "ForceField", { t = 0.55, tag = tag })
end

-- The core on its stand (a glowing ball in a cage of rings: "core" is what's carried off).
local function core(out: Out, u: number, y: number, v: number, c: string)
	post(out, "CoreStand", u, y, v, 1, 9, IRON, "Metal")
	post(out, "CoreStandRing", u, y + 1, v, 0.25, 7.6, c, "Neon")
	-- (Nobody drives through it: they pull up beside it.)
	box(out, "CoreGuard", "Block", u, y + 2.5, v, 5.6, 5, 5.6, IRON, nil, { t = 1, solid = true })
	post(out, "CoreStem", u, y + 1.2, v, 2, 2.4, STEEL, "Metal")
	local b = box(out, "Core", "Ball", u, y + 6, v, 4, 4, 4, c, "Neon", { tag = "core" })
	b.light = { range = 34, brightness = 2, colour = c }
	for i = 0, 2 do
		local p = box(out, "CoreRing", "Block", u, y + 6, v, 0.4, 6.4, 0.4, STEEL, "Metal", { tag = "coreRing" })
		p.rz = i * PI / 3
	end
end

-- A checkpoint: a glowing line over the deck between two short posts.
local function check(out: Out, i: number, u: number, y: number, v: number, w: number)
	box(out, "CheckLine", "Block", u, y + 0.08, v, w, 0.14, 1.6, "#ffffff", "Neon", { tag = `check:{i}` })
	for _, q in { -1, 1 } do
		post(out, "CheckPost", u + q * (w / 2 - 0.6), y, v, 5, 0.9, STEEL_D, "Metal")
		box(out, "CheckLamp", "Ball", u + q * (w / 2 - 0.6), y + 5.4, v, 1.5, 1.5, 1.5, "#ffffff", "Neon", { tag = `check:{i}` })
	end
end

-- A stopped wall clock, its face looking along `ry` (0: -v), its hands left to the client: "hour"
-- and "minute" turn round its middle. mirrored: hung back to front, as in a mirror. upside: head down.
Rooms.CLOCKS = {
	feather = { u = 33, y = 52, v = 110, r = 7, ry = HALF_PI },
	magnet = { u = 0, y = 78, v = 159, r = 12, ry = 0, upside = true },
	bounce = { u = 0, y = 130, v = 37, r = 8, ry = 0 },
	phase = { u = -20, y = 8.5, v = 138.4, r = 5, ry = 0, mirrored = true },
	flip = { u = 23.8, y = 23, v = 330, r = 9, ry = HALF_PI, upside = true },
} :: { [string]: any }
local function clock(out: Out, id: string)
	local C = Rooms.CLOCKS[id]
	local cs, sn = math.cos(C.ry), math.sin(C.ry)
	local up = if C.upside then -1 else 1
	-- (Clock right, as its reader sees it: facing it from the front, right is -u for ry = 0.)
	local right = (if C.mirrored then 1 else -1) * up
	local function at(n: string, s: string, a: number, b: number, out_: number, w: number, h: number, d: number, col: string, m: string, extra: any?): any
		local du, dv = a, -out_
		local e: { [string]: any } = extra or {}
		e.ry = C.ry
		return box(out, n, s, C.u + du * cs + dv * sn, C.y + b, C.v - du * sn + dv * cs, w, h, d, col, m, e)
	end
	local R = C.r
	local rings: { { any } } = { { 2.2, IRON, 0 }, { 2, "#c9a85c", 0.15 }, { 1.78, "#f3ead6", 0.3 } }
	for i, q in rings do
		local p = at(if i == 3 then "ClockFace" else "ClockRim", "Cylinder", 0, 0, q[3], 0.6, R * q[1], R * q[1], q[2], if i == 3 then "SmoothPlastic" else "Metal")
		p.ry = C.ry + HALF_PI
	end
	for k = 1, 12 do
		local a = k / 12 * 2 * PI
		local x, y = right * R * 0.72 * math.sin(a), up * R * 0.72 * math.cos(a)
		if k % 3 == 0 then
			local t = at("ClockNumber", "Block", x, y, 0.68, R * 0.42, R * 0.3, 0.05, "#000000", "SmoothPlastic", { t = 1, text = tostring(k), tc = "#26303c", ts = "none", font = "LuckiestGuy" })
			t.rz = if C.upside then PI else 0
		else
			local m = at("ClockMark", "Block", x * 1.08, y * 1.08, 0.64, R * 0.05, R * 0.14, 0.08, "#26303c", "SmoothPlastic")
			m.rz = -a * right * up
		end
	end
	local pin = at("ClockPin", "Cylinder", 0, 0, 0.95, 0.4, R * 0.14, R * 0.14, "#26303c", "Metal")
	pin.ry = C.ry + HALF_PI
end
-- A clock hand's frame data for `minutes` past twelve: how far it leans clockwise as its reader
-- sees it on the wall (radians), hour and minute.
function Rooms.hands(minutes: number): (number, number)
	return (minutes / 720) * 2 * PI, (minutes % 60) / 60 * 2 * PI
end
-- One hand as a piece: `lean` clockwise on the clock's own face.
function Rooms.hand(id: string, which: string, lean: number): any
	local C = Rooms.CLOCKS[id]
	local up = if C.upside then -1 else 1
	local right = (if C.mirrored then 1 else -1) * up
	local long = C.r * (if which == "hour" then 0.44 else 0.68)
	local wide = C.r * (if which == "hour" then 0.1 else 0.065)
	local x, y = right * math.sin(lean), up * math.cos(lean)
	local cs, sn = math.cos(C.ry), math.sin(C.ry)
	local du, dv = x * long * 0.42, -(if which == "hour" then 0.72 else 0.84)
	local list: Out = {}
	local p = box(list, "ClockHand", "Block", C.u + du * cs + dv * sn, C.y + y * long * 0.42, C.v - du * sn + dv * cs, wide, long, 0.1, if which == "hour" then "#26303c" else "#c4322a", "SmoothPlastic", { ry = C.ry })
	p.rz = -math.atan2(x, y)
	return p
end

-- ---- 1. Feather Field -------------------------------------------------------------------------------

local RAMP = math.rad(35)
Rooms.PIT = { from = 30 * math.cos(RAMP), to = 30 * math.cos(RAMP) + 170, lip = 30 * math.sin(RAMP), far = 254, land = 16 }
-- The four rings' middles, on the flight of a car that leaves the ramp at 90,
-- a little across the pit: line up beside the ramp's middle.
Rooms.RINGS = {
	{ u = -10, y = 0, v = 0, r = 8, s = 0.5 },
	{ u = -7, y = 0, v = 0, r = 8, s = 1.05 },
	{ u = -4, y = 0, v = 0, r = 8, s = 1.6 },
	{ u = -1, y = 0, v = 0, r = 10.5, s = 2.15 },
}
for _, r in Rooms.RINGS do
	r.v = Rooms.PIT.from + 90 * math.cos(RAMP) * r.s
	r.y = Rooms.PIT.lip + 2.5 + 90 * math.sin(RAMP) * r.s - 0.5 * 196.2 * 0.2 * r.s * r.s
end
-- (The last a little high: a car that's gliding by then still goes through it.)
Rooms.RINGS[4].y += 2.8
-- Which ring a car's middle went through between two points, nil for none.
function Rooms.ringed(u0: number, y0: number, v0: number, u1: number, y1: number, v1: number): number?
	for i, r in Rooms.RINGS do
		if v0 < r.v and v1 >= r.v then
			local t = (r.v - v0) / (v1 - v0)
			local du, dy = u0 + (u1 - u0) * t - r.u, y0 + (y1 - y0) * t - r.y
			if du * du + dy * dy < r.r * r.r then
				return i
			end
		end
	end
	return nil
end
-- The slow way over, on the left: { v0, v1, y of its top }.
Rooms.SLABS = {
	{ 10, 40, -1.5 }, { 54, 84, 2.5 }, { 98, 128, 6.5 }, { 142, 172, 11 },
}
local SLAB_U = -44

local function feather(out: Out)
	local c = Rooms.COLOUR.feather
	shell(out, "feather", 101)
	deck(out, -30, 30, 0, -220, 0, c, -70)
	-- (The way round to the slabs.)
	deck(out, -56, -30, 0, -60, 0, c, -70)
	local r = box(out, "Ramp", "Block", 0, 15 * math.sin(RAMP) - math.cos(RAMP), 15 * math.cos(RAMP) + math.sin(RAMP), 34, 2, 30, YELLOW, "DiamondPlate", SOLID)
	r.rx = -RAMP
	for i = 0, 2 do
		local d = 6 + i * 9
		local p = box(out, "RampArrow", "Block", 0, d * math.sin(RAMP) + 0.05, d * math.cos(RAMP), 20, 0.12, 2, IRON)
		p.rx = -RAMP
	end
	for _, q in { -15.5, 15.5 } do
		box(out, "RampLeg", "Block", q, 6.6, 21, 2, 13.4, 2, STEEL_D, "Metal")
	end
	local P = Rooms.PIT
	deck(out, -56, 28, P.land, P.to, P.far, c, -70)
	-- Speed lines painted along the run-up.
	for i = 0, 8 do
		for _, q in { -12, 12 } do
			box(out, "RunLine", "Block", q, 0.05, -170 + i * 19, 1.2, 0.1, 9, YELLOW)
		end
	end
	for i, s in Rooms.SLABS do
		local mid = (s[1] + s[2]) / 2
		box(out, "Slab", "Block", SLAB_U, s[3] - 1.5, mid, 22, 3, s[2] - s[1], CONC_L, "Concrete", SOLID)
		box(out, "SlabGlow", "Block", SLAB_U, s[3] - 3.4, mid, 18, 0.8, s[2] - s[1] - 4, c, "Neon")
		local lip = box(out, "SlabLip", "Block", SLAB_U, s[3] + 3.5 * math.sin(0.35) - 0.5 * math.cos(0.35), s[2] - 3.5 * math.cos(0.35) + 0.5 * math.sin(0.35), 20, 1, 7, YELLOW, "DiamondPlate", SOLID)
		lip.rx = -0.35
		for j = 0, 2 do
			box(out, "SlabRock", "Block", SLAB_U + (j - 1) * 6, s[3] - 6 - (j % 2) * 1.5, mid + (i % 2 - 0.5) * 6, 7, 5, 9, "#64666f", "Slate").rz = 0.2 * (j - 1)
		end
	end
	for i, q in Rooms.RINGS do
		for k = 0, 23 do
			local a = k / 24 * 2 * PI
			local p = box(out, "Ring", "Block", q.u + q.r * math.sin(a), q.y + q.r * math.cos(a), q.v, 2 * q.r * math.tan(PI / 24) + 0.35, 1.1, 1.1, c, "Neon", { tag = `ring:{i}` })
			p.rz = -a
		end
	end
	clock(out, "feather")
	core(out, 0, P.land, P.far - 10, c)
	arch(out, 0, 0, -192, 24, 17, c)
end

-- ---- 2. Magnet Mile ---------------------------------------------------------------------------------

local MW, MH, MR, MHALF = 83, 100, 22, 12
Rooms.MAGNET = { W = MW, H = MH, R = MR, half = MHALF, laps = 3, shift = 20 }
Rooms.BEAT = 2.4 -- seconds between one plate coming on and the other
Rooms.BEAT_OVER = 1.1 -- and how long the old one stays on after that: time to change lanes
-- Whether plates "A" or "B" are on at server time t, and how long until they switch.
function Rooms.beat(kind: string, t: number): (boolean, number)
	local k = (t + (if kind == "A" then 0 else Rooms.BEAT)) % (2 * Rooms.BEAT)
	local stays = Rooms.BEAT + Rooms.BEAT_OVER
	return k < stays, if k < stays then stays - k else 2 * Rooms.BEAT - k
end

-- The way the lane runs under a car on its steel at (u, y, v), wheels away from (nu, ny): along u,
-- y and v. It bends back in for a car more than a few studs off the lane's middle.
function Rooms.lane(u: number, y: number, v: number, nu: number, ny: number): (number, number, number)
	local du, dy = ny, -nu
	local M = Rooms.MAGNET
	local span = M.W - M.R
	local t = math.clamp((du * u + span) / (2 * span), 0, 1)
	local flat = math.abs(du) > 0.9 and math.abs(u) < span
	local last = v > M.laps * 40 - 14 and du > 0.9
	local middle, dv = 0, 0
	if last then
		middle = M.laps * 40
	elseif flat then
		middle, dv = (if du > 0 then 0 else M.shift) + M.shift * t, M.shift / (2 * span)
	else
		middle = if u > 0 then M.shift else 0
	end
	local off = v - middle
	if not last then
		off = (off + M.shift) % (2 * M.shift) - M.shift
	end
	if math.abs(off) > 6 then
		dv -= math.clamp((off - 6 * math.sign(off)) * 0.06, -0.4, 0.4)
	end
	return du, dy, dv
end

local function magnet(out: Out)
	local c = Rooms.COLOUR.magnet
	shell(out, "magnet", 211)
	local BLUE = "#2f7fd0"
	local n = 0
	local function plate(x: number, y: number, v: number, len: number, a: number, slant: number, off: number?, wide: number?, beat: string?)
		n += 1
		local w = wide or 2 * MHALF
		local dv = (off or 0) * math.cos(slant)
		x += (off or 0) * math.sin(slant)
		local nx, ny = -math.sin(a), math.cos(a)
		local col = if beat then "#58d0ff" else if n % 2 == 0 then BLUE else "#2868b4"
		-- (Neighbours lap at their ends: each of three in turn is a hair thinner and narrower, and
		-- its face a hair lower, so nothing flickers. Far too little for a wheel to feel.)
		local thin = 2 - (n % 3) * 0.08 - (if beat then 0.3 else 0)
		local down = thin / 2 + 0.01 + (n % 3) * 0.015
		local p = box(out, if beat then "BeatPlate" else "SteelPlate", "Block", x - nx * down, y - ny * down, v + dv, len, thin, if beat then w + 0.1 else w - (n % 3) * 0.08, col, if beat then "SmoothPlastic" else "DiamondPlate", { solid = true, steel = true, tag = if beat then `beat:{beat}` else nil })
		p.rz, p.ry = a, slant
		if not beat then
			for _, q in { -1, 1 } do
				local e = box(out, "SteelEdge", "Block", x + nx * 0.04 + (if math.abs(math.cos(a)) > 0.9 then math.sin(slant) * q * (w / 2 - 0.5) else 0), y + ny * 0.04, v + dv + q * (w / 2 - 0.5), len, 0.1, 0.8, "#7fe0ff", "Neon")
				e.rz, e.ry = a, slant
			end
		end
	end
	local span = MW - MR
	-- A run of plates across the floor (dir 1) or the ceiling (dir -1), from v to v + 20.
	local function across(dir: number, v: number, lanes: string?)
		local y = if dir > 0 then 0 else MH
		local k = 10
		local len = 2 * span / k
		local slant = -math.atan2(Rooms.MAGNET.shift, 2 * span) * dir
		for i = 1, k do
			local t = (i - 0.5) / k
			local x, w = dir * (-span + 2 * span * t), v + Rooms.MAGNET.shift * t
			local a = if dir > 0 then 0 else PI
			if lanes and (if lanes == "swap" then i == 2 or i == 3 or i == 8 or i == 9 else i > 2 and i < 9) then
				-- (Two lanes, one of them always on; "swap": they trade places half way, with
				-- solid steel between to cross over on.)
				local first = if lanes == "swap" and i > 5 then "B" else "A"
				plate(x, y, w, len + 0.4, a, slant, -6, 12, first)
				plate(x, y, w, len + 0.4, a, slant, 6, 12, if first == "A" then "B" else "A")
			else
				plate(x, y, w, len / math.cos(slant) + 0.5, a, slant)
			end
		end
	end
	local function up(dir: number, v: number, beat: boolean?)
		local k = 6
		local len = (MH - 2 * MR) / k
		for i = 1, k do
			local y = if dir > 0 then MR + (i - 0.5) * len else MH - MR - (i - 0.5) * len
			plate(dir * MW, y, v, len + 0.02, dir * HALF_PI, 0, 0, nil, if beat and i > 2 and i < 5 then "A" else nil)
		end
	end
	local function bend(cx: number, cy: number, quarter: number, v: number)
		for i = 0, 11 do
			local a = (quarter + (i + 0.5) / 12) * HALF_PI
			plate(cx + MR * math.cos(a), cy + MR * math.sin(a), v, 2 * MR * math.tan(PI / 48) + 0.2, a + HALF_PI, 0)
		end
	end
	-- (Under each join of a slanting run and a bend, a square plate a hair lower fills the wedge.)
	local function join(q: number, y: number, v: number)
		box(out, "SteelJoin", "Block", q * span, if y > 0 then MH + 1.1 else -1.1, v, 9, 2, 2 * MHALF - 0.4, "#2868b4", "DiamondPlate", { solid = true, steel = true })
	end
	for lap = 0, 2 do
		local v = lap * 40
		join(1, 0, v + 20)
		join(1, 1, v + 20)
		join(-1, 1, v + 40)
		join(-1, 0, v + 40)
		across(1, v)
		bend(span, MR, 3, v + 20)
		up(1, v + 20, lap == 2)
		bend(span, MH - MR, 0, v + 20)
		across(-1, v + 20, if lap == 1 then "split" elseif lap == 2 then "swap" else nil)
		bend(-span, MH - MR, 1, v + 40)
		up(-1, v + 40)
		bend(-span, MR, 2, v + 40)
		-- What carries it: a beam under the floor run, hangers over the ceiling run.
		for _, u in { -40, 0, 40 } do
			box(out, "MileLeg", "Block", u, -26, v + 10 + u / 6, 4, 48, 6, CONC_D, "Concrete")
			for _, q in { -8, 8 } do
				rod(out, "MileHanger", { u, MH + 1.5, v + 30 - u / 6 + q }, { u, 118, v + 30 - u / 6 + q }, 1.2, STEEL_D, "Metal")
			end
		end
		for _, q in { -1, 1 } do
			for _, y in { 32, 68 } do
				rod(out, "MileBracket", { q * (MW + 2), y, v + (if q > 0 then 20 else 40) }, { q * 104, y + 4, v + (if q > 0 then 20 else 40) }, 2.2, STEEL_D, "Metal")
			end
		end
	end
	-- The way in at the start, and the last straight to the core.
	deck(out, -78, -61, 0, -14, 14, c, -50)
	for i = 0, 7 do
		plate(-span + (i + 0.5) * 11, 0, 120, 11.02, 0, 0)
	end
	for _, u in { -40, 10 } do
		box(out, "MileLeg", "Block", u, -26, 120, 4, 48, 6, CONC_D, "Concrete")
	end
	for i = 1, 2 do
		check(out, i, -40, 0, i * 40 + 3.4, 2 * MHALF)
		-- (Across the lane, which runs along u.)
		for j = #out - 4, #out do
			local p = out[j]
			local du, dv = p.u + 40, p.v - (i * 40 + 3.4)
			p.u, p.v = -40 + dv, i * 40 + 3.4 + du
			if p.n == "CheckLine" then
				p.w, p.d = p.d, p.w
			end
		end
	end
	clock(out, "magnet")
	core(out, 18, 0, 120, c)
end

-- ---- 3. Bounce Shaft --------------------------------------------------------------------------------

Rooms.LEDGE_UP = 12
Rooms.LEDGES = {} :: { { u: number, y: number, v: number, a: number, w: number } }
for i = 1, 9 do
	local a = (i - 1) * PI / 3 - PI / 6
	Rooms.LEDGES[i] = { u = 24 * math.cos(a), y = Rooms.LEDGE_UP * i, v = 24 * math.sin(a), a = a, w = if i == 5 or i == 8 then 15 else 18 }
end

local function bounce(out: Out)
	local c = Rooms.COLOUR.bounce
	shell(out, "bounce", 307, "#4a505a")
	for i = 0, 3 do
		for j = 0, 3 do
			box(out, "ShaftFloor", "Block", -30 + i * 20, -1, -30 + j * 20, 19.8, 2, 19.8, if (i + j) % 2 == 0 then CONC else CONC_L, "Concrete", SOLID)
		end
	end
	for i, l in Rooms.LEDGES do
		local mark = i % 3 == 0 and i < 9
		local top = box(out, "Ledge", "Block", l.u, l.y - 0.8, l.v, 20, 1.6, l.w, if mark then "#e9efe9" else "#2fae62", "SmoothPlastic", { solid = true, tag = `ledge:{i}` })
		top.ry = -l.a
		local rim = box(out, "LedgeRim", "Block", l.u, l.y - 1.05, l.v, 20.8, 1, l.w + 0.8, c, "Neon")
		rim.ry = -l.a
		-- Its spring, and an arm back to the shaft's wall.
		for k = 0, 3 do
			post(out, "LedgeSpring", l.u, l.y - 2.1 - k * 0.9, l.v, 0.45, 7 - k % 2 * 1.2, STEEL, "Metal", { lod = "fine" })
		end
		post(out, "LedgePin", l.u, l.y - 6, l.v, 4.4, 1.6, STEEL_D, "Metal", { lod = "fine" })
		post(out, "LedgeCup", l.u, l.y - 7, l.v, 1.2, 8, STEEL_D, "Metal")
		local wall = 46
		rod(out, "LedgeArm", { l.u, l.y - 6.4, l.v }, { wall * math.cos(l.a), l.y - 9, wall * math.sin(l.a) }, 2, STEEL_D, "Metal")
		if mark then
			local ring = post(out, "CheckRing", l.u, l.y, l.v, 0.12, 13, "#ffffff", "Neon", { tag = `check:{i // 3}` })
			ring.t = 0.25
		end
	end
	local L = Rooms.LEDGES[9]
	core(out, L.u, L.y, L.v, c)
	-- (Its clock's hood: from the ledge it hides the face, from the top of a bounce it doesn't.)
	clock(out, "bounce")
	box(out, "ClockHood", "Block", 0, 120.6, 34, 20, 1, 9, STEEL_D, "Metal")
end

-- ---- 4. Phase Maze ----------------------------------------------------------------------------------

local CELL = 40
Rooms.CELL = CELL
Rooms.PHASES = { R = "red", B = "blue", Y = "yellow" } :: { [string]: string }
Rooms.PHASE_COLOUR = { red = "#ff5d73", blue = "#3aa8ff", yellow = "#ffd23f" } :: { [string]: string }
-- Between each room and the next along (EAST) or up (NORTH): "." open, "#" solid, or a colour.
-- (Row 1 is where you come in, the core's in the last room; a solver found one shortest way of 20.)
Rooms.EAST = { "Y#B##", "..Y#.", "#B###", "RB.RY" }
Rooms.NORTH = { ".Y..Y#", ".BRR.R", "#.YR.." }
local ARCHES: { { any } } = { { 3, 3, "R" }, { 3, 1, "B" }, { 0, 2, "Y" }, { 3, 2, "R" }, { 1, 3, "B" } }
Rooms.ARCHES = ARCHES
Rooms.ARCH = 9 -- half an arch's width: it stands on four posts in the middle of its room

local function phase(out: Out)
	local c = Rooms.COLOUR.phase
	shell(out, "phase", 401, "#5c626c")
	local H = 14
	for r = 0, 3 do
		for q = 0, 5 do
			local u, v = (q - 2.5) * CELL, r * CELL
			box(out, "MazeFloor", "Block", u, -1, v, CELL - 0.2, 2, CELL - 0.2, if (q + r) % 2 == 0 then CONC else CONC_L, "Concrete", SOLID)
			if (q + r) % 2 == 0 then
				local l = box(out, "MazeLamp", "Block", u, 24, v, 9, 0.6, 9, WARM, "Neon")
				l.light = { range = 50, brightness = 1.3, colour = WARM }
				box(out, "MazeLampBox", "Block", u, 24.8, v, 10, 1, 10, IRON, "Metal")
				post(out, "MazeLampRod", u, 25.2, v, Rooms.ROOMS.phase.y1 - SKIN - 19, 0.5, IRON, "Metal", { lod = "fine" })
			end
		end
	end
	-- Pillars at every corner; between them a wall, a coloured wall, or an open way.
	for r = 0, 4 do
		for q = 0, 6 do
			box(out, "MazePillar", "Block", (q - 3) * CELL, H / 2 + 0.5, (r - 0.5) * CELL, 3.96, H + 1, 3.96, STEEL_D, "Metal", SOLID)
			box(out, "MazeCap", "Block", (q - 3) * CELL, H + 1.4, (r - 0.5) * CELL, 5, 0.8, 5, c, "Neon")
		end
	end
	local function between(u: number, v: number, along: boolean, kind: string)
		-- along: the wall runs along v.
		local long = CELL - 4
		local function b(n: string, y: number, thick: number, h: number, l: number, col: string, m: string, extra: any?): any
			return box(out, n, "Block", u, y, v, if along then thick else l, h, if along then l else thick, col, m, extra)
		end
		if kind == "#" then
			b("MazeWall", H / 2, 2, H, long, CONC_D, "Concrete", { solid = true })
			b("MazeWallBand", 3, 2.2, 1.2, long, IRON, "Metal")
			b("MazeWallTop", H + 0.3, 2.6, 0.6, long, STEEL_D, "Metal")
		elseif kind == "." then
			b("MazeSill", 0.06, 2.4, 0.12, long, IRON, "DiamondPlate")
			b("MazeLintel", H + 0.3, 2.6, 1, long, STEEL_D, "Metal")
		else
			local col = Rooms.PHASES[kind]
			local hex = Rooms.PHASE_COLOUR[col]
			b("PhaseWall", H / 2, 1.4, H, long, hex, "ForceField", { solid = true, t = 0.25, phase = col })
			b("PhaseCore", H / 2, 0.5, H - 0.3, long, hex, "SmoothPlastic", { t = 0.55 })
			for _, y in { 0.45, H - 0.1 } do
				b("PhaseRail", y, 2.2, 0.8, long, hex, "Neon")
			end
		end
	end
	for r = 1, 4 do
		for q = 1, 5 do
			between((q - 3) * CELL, (r - 1) * CELL, true, string.sub(Rooms.EAST[r], q, q))
		end
		between(-3 * CELL, (r - 1) * CELL, true, "#")
		between(3 * CELL, (r - 1) * CELL, true, "#")
	end
	for q = 1, 6 do
		for r = 1, 3 do
			between((q - 3.5) * CELL, (r - 0.5) * CELL, false, string.sub(Rooms.NORTH[r], q, q))
		end
		between((q - 3.5) * CELL, -0.5 * CELL, false, "#")
		between((q - 3.5) * CELL, 3.5 * CELL, false, "#")
	end
	for _, a in Rooms.ARCHES do
		local col = Rooms.PHASES[a[3]]
		local u, v = (a[1] - 2.5) * CELL, a[2] * CELL
		-- (Open on all four sides: drive in from any of the room's ways.)
		local hex = Rooms.PHASE_COLOUR[col]
		local A = Rooms.ARCH
		for _, p in { -1, 1 } do
			for _, q in { -1, 1 } do
				box(out, "ArchPost", "Block", u + p * A, 5.5, v + q * A, 1.6, 11, 1.6, STEEL_D, "Metal", SOLID)
				box(out, "ArchFoot", "Block", u + p * A, 0.4, v + q * A, 2.6, 0.8, 2.6, IRON, "Metal")
			end
			box(out, "ArchHead", "Block", u + p * A, 11.6, v, 2, 1.6, 2 * A + 2, STEEL_D, "Metal")
			box(out, "ArchHead", "Block", u, 11.6, v + p * A, 2 * A + 2, 1.6, 2, STEEL_D, "Metal")
			box(out, "ArchGlow", "Block", u + p * A, 10.6, v, 1, 0.4, 2 * A - 1.6, hex, "Neon")
			box(out, "ArchGlow", "Block", u, 10.6, v + p * A, 2 * A - 1.6, 0.4, 1, hex, "Neon")
			box(out, "ArchFilm", "Block", u + p * A, 5.3, v, 0.2, 10.4, 2 * A - 1.6, hex, "ForceField", { t = 0.6, tag = `arch:{col}` })
			box(out, "ArchFilm", "Block", u, 5.3, v + p * A, 2 * A - 1.6, 10.4, 0.2, hex, "ForceField", { t = 0.6, tag = `arch:{col}` })
		end
		post(out, "ArchRing", u, 0, v, 0.1, 2 * A - 3, hex, "Neon").t = 0.55
	end
	clock(out, "phase")
	core(out, 2.5 * CELL, 0, 3 * CELL, c)
end

-- ---- 5. Flip Tunnel ---------------------------------------------------------------------------------

Rooms.FLIP = {
	high = 46, half = 24, long = 600,
	lanes = {
		{ u = 0, top = 70, holes = {} :: { any }, fans = {} :: { any } },
		{ u = 70, top = 85, holes = {} :: { any }, fans = {} :: { any } },
		{ u = 140, top = 100, holes = {} :: { any }, fans = {} :: { any } },
	} :: { any },
}
-- Holes { v0, v1, "floor" | "roof" } and fans { v, "floor" | "roof" } take turns; you must be on
-- the other side of each. The faster the lane, the further apart (a flip takes .65 s).
do
	-- (Studs on to the next one's middle, then 0: a hole, 1: a fan.)
	local plans: { { number } } = {
		{ 120, 0, 120, 0, 115, 1, 115, 0 },
		{ 110, 0, 112, 1, 112, 0, 112, 1 },
		{ 118, 1, 118, 0, 118, 1, 118, 0 },
	}
	for i, plan in plans do
		local lane = Rooms.FLIP.lanes[i]
		local v: number, side = 0, "floor"
		for k = 1, #plan, 2 do
			v += plan[k]
			if plan[k + 1] == 0 then
				table.insert(lane.holes, { v - 16, v + 16, side } :: { any })
			else
				table.insert(lane.fans, { v, side } :: { any })
			end
			side = if side == "floor" then "roof" else "floor"
		end
	end
end
Rooms.FAN = { r = 15, thick = 3 } -- a fan's blades, turning flat over the deck: how far and how high

-- A stretch of tunnel from v0 to v1 at u: floor and ceiling to drive on, holes left out.
local function tunnel(out: Out, u: number, v0: number, v1: number, holes: { any }, fans: { any }, c: string, k0: number)
	local F = Rooms.FLIP
	local W, H = F.half, F.high
	for _, side in { "floor", "roof" } do
		local y, up = if side == "floor" then 0 else H, if side == "floor" then 1 else -1
		-- What's left between the holes, in plates.
		local cuts = { { v0, v0 } }
		for _, h in holes do
			if h[3] == side then
				table.insert(cuts, { h[1], h[2] })
			end
		end
		table.insert(cuts, { v1, v1 })
		for i = 1, #cuts - 1 do
			local a, b = cuts[i][2], cuts[i + 1][1]
			local n = math.max(math.round((b - a) / 30), 1)
			for j = 1, n do
				local len = (b - a) / n
				local v = a + (j - 0.5) * len
				box(out, "TunnelDeck", "Block", u, y - up, v, 2 * W, 2, len - 0.1, if j % 2 == 0 then "#6d5a9a" else "#7a68a8", "SmoothPlastic", SOLID)
				for _, q in { -1, 1 } do
					box(out, "TunnelEdge", "Block", u + q * (W - 1), y + up * 0.06, v, 0.9, 0.12, len, c, "Neon")
				end
				-- Arrows on the way.
				if j % 2 == 1 then
					for _, q in { -1, 1 } do
						local p = box(out, "TunnelArrow", "Block", u + q * 2.4, y + up * 0.06, v, 6.4, 0.1, 1.1, "#cbbcf0", "SmoothPlastic")
						p.ry = q * PI / 4
					end
				end
			end
		end
		for _, h in holes do
			if h[3] == side then
				for _, q in { h[1] - 1, h[2] + 1 } do
					box(out, "HoleEdge", "Block", u, y + up * 0.07, q, 2 * W - 0.2, 0.16, 2.1, YELLOW, "Neon")
				end
				box(out, "HoleGlow", "Block", u, y - up * 14, (h[1] + h[2]) / 2, 2 * W - 2, 0.4, h[2] - h[1] - 2, "#7a2bff", "Neon", { t = 0.55 })
			end
		end
	end
	local n = math.max(math.round((v1 - v0) / 60), 1)
	for j = 1, n do
		local len = (v1 - v0) / n
		local v = v0 + (j - 0.5) * len
		for _, q in { -1, 1 } do
			box(out, "TunnelSide", "Block", u + q * (W + 1.5), H / 2, v, 3, H + 4, len - 0.1, "#39435a", "Metal", SOLID)
			box(out, "TunnelStrip", "Block", u + q * (W - 0.1), H / 2, v, 0.3, 1.4, len - 8, c, "Neon")
			box(out, "TunnelRib", "Block", u + q * (W - 0.3), H / 2, v + len / 2 - 1.5, 1.4, H, 3, STEEL_D, "Metal")
		end
		local l = box(out, "TunnelLight", "Block", u, H / 2, v, 0.2, 0.2, 0.2, c, nil, { t = 1 })
		l.light = { range = 56, brightness = 1.6, colour = if (j + k0) % 2 == 0 then "#e2d6ff" else c }
	end
	for i, f in fans do
		local y, up = if f[2] == "floor" then 0 else H, if f[2] == "floor" then 1 else -1
		post(out, "FanHub", u, if up > 0 then 0 else H - 5, f[1], 5, 4, IRON, "Metal")
		for b = 0, 2 do
			local p = box(out, "FanBlade", "Block", u, y + up * (3.4 + b * 0.04), f[1], Rooms.FAN.r * 2 + 8, 0.7, 3.6, if b == 0 then YELLOW else "#e7e9ee", "Metal", { tag = `fan:{k0 + i}` })
			p.ry = b * PI / 3
		end
		post(out, "FanRing", u, y + up * 0.1 - 0.06, f[1], 0.14, Rooms.FAN.r * 2 + 10, YELLOW, "Neon").t = 0.35
	end
end

local function flip(out: Out)
	local c = Rooms.COLOUR.flip
	local L = Rooms.FLIP.long
	for i, lane in Rooms.FLIP.lanes do
		tunnel(out, lane.u, -40, L, lane.holes, lane.fans, c, i * 10)
		-- Its two ends: a wall behind the start, the way on (or the core) at the far one.
		for _, v in { -41, L + 1 } do
			box(out, "TunnelEnd", "Block", lane.u, Rooms.FLIP.high / 2, v, 2 * Rooms.FLIP.half + 6, Rooms.FLIP.high + 4, 2, "#2b3346", "Metal", SOLID)
		end
		if i > 1 then
			check(out, i - 1, lane.u, 0, 0, 2 * Rooms.FLIP.half - 4)
		end
		if i < 3 then
			arch(out, lane.u, 0, L - 14, 26, 18, c, `next:{i}`)
		end
		local t = text(out, "LaneNumber", lane.u, 24, -39.8, 16, 14, PI, `{i}`, "#ffffff", { glow = true })
		t.t = 1
	end
	clock(out, "flip")
	core(out, 140, 0, L - 16, c)
end

-- ---- The last run -----------------------------------------------------------------------------------

-- Through all five, one after another: { what the car is, from v on, the spot a fall puts you back }.
Rooms.LEGS = {
	{ id = "flip", v = 24, back = { u = 0, y = 0, v = 4 } },
	{ id = "bounce", v = 330, back = { u = 0, y = 0, v = 322 } },
	{ id = "feather", v = 432, back = { u = 0, y = 36, v = 440 } },
	{ id = "phase", v = 762, back = { u = 0, y = 36, v = 754 } },
	{ id = "magnet", v = 1040, back = { u = 0, y = 36, v = 1030 } },
} :: { any }
Rooms.RUN_LEDGES = { { 360, 12 }, { 384, 24 } } -- { v, y of its top }
Rooms.RUN_TOP = 36 -- how high the second half runs
Rooms.RUN_RAMP = 560
Rooms.RUN_LAND = { 720, 1052 }
-- Each pair: two arches side by side, then a wall right across that only one of them opens.
local PAIRS: { { any } } = { { 812, 836, "red", "blue", "blue" }, { 890, 914, "yellow", "red", "yellow" }, { 968, 992, "blue", "yellow", "yellow" } }
Rooms.RUN_PAIRS = PAIRS
local RUN_HOLES: { { any } } = { { 110, 142, "floor" }, { 226, 258, "roof" } }
Rooms.RUN_HOLES = RUN_HOLES

local function run(out: Out)
	shell(out, "run", 503)
	local T = Rooms.RUN_TOP
	-- The tunnel.
	tunnel(out, 0, -36, 316, Rooms.RUN_HOLES, {}, Rooms.COLOUR.flip, 1)
	box(out, "TunnelEnd", "Block", 0, Rooms.FLIP.high / 2, -37, 54, 50, 2, "#2b3346", "Metal", SOLID)
	arch(out, 0, 0, 24, 26, 18, Rooms.COLOUR.flip, "leg:1")
	-- The bounce: its floor, two ledges, up onto the high road.
	deck(out, -24, 24, 0, 316, 397, Rooms.COLOUR.bounce, -45)
	arch(out, 0, 0, 330, 26, 18, Rooms.COLOUR.bounce, "leg:2")
	for _, l in Rooms.RUN_LEDGES do
		box(out, "Ledge", "Block", 0, l[2] - 0.8, l[1], 34, 1.6, 18, "#2fae62", "SmoothPlastic", SOLID)
		box(out, "LedgeRim", "Block", 0, l[2] - 1.05, l[1], 34.8, 1, 18.8, Rooms.COLOUR.bounce, "Neon")
		for _, q in { -15, 15 } do
			box(out, "LedgeLeg", "Block", q, (l[2] - 2) / 2, l[1], 2, l[2] - 2, 3, STEEL_D, "Metal")
		end
	end
	-- The high road, the jump and the far side.
	deck(out, -24, 24, T, 399, Rooms.RUN_RAMP, Rooms.COLOUR.feather, -45)
	arch(out, 0, T, 432, 26, 18, Rooms.COLOUR.feather, "leg:3")
	local r = box(out, "Ramp", "Block", 0, T + 12 * math.sin(0.5) - math.cos(0.5), Rooms.RUN_RAMP + 12 * math.cos(0.5) + math.sin(0.5), 40, 2, 24, YELLOW, "DiamondPlate", SOLID)
	r.rx = -0.5
	deck(out, -24, 24, T, Rooms.RUN_LAND[1], Rooms.RUN_LAND[2], Rooms.COLOUR.phase, -45)
	arch(out, 0, T, 762, 26, 18, Rooms.COLOUR.phase, "leg:4")
	for _, q in { -1, 1 } do
		box(out, "RunWall", "Block", q * 25, T + 6, 906, 2, 16, 290, CONC_D, "Concrete", SOLID)
	end
	for _, p in Rooms.RUN_PAIRS do
		for k, u in { 11.5, -11.5 } do
			local hex = Rooms.PHASE_COLOUR[p[2 + k]]
			arch(out, u, T, p[1], 17, 11, hex, `arch:{p[2 + k]}`)
		end
		local hex = Rooms.PHASE_COLOUR[p[5]]
		box(out, "PhaseWall", "Block", 0, T + 7, p[2], 48, 14, 1.4, hex, "ForceField", { solid = true, t = 0.25, phase = p[5] })
		box(out, "PhaseCore", "Block", 0, T + 7, p[2], 48, 13.7, 0.5, hex, "SmoothPlastic", { t = 0.55 })
		for _, y in { 0.45, 13.8 } do
			box(out, "PhaseRail", "Block", 0, T + y, p[2], 48, 0.8, 2.2, hex, "Neon")
		end
	end
	arch(out, 0, T, 1040, 26, 18, Rooms.COLOUR.magnet, "leg:5")
end

-- ---- Asking for them --------------------------------------------------------------------------------

Rooms.STARTS = {
	feather = { u = 0, y = 0, v = -186 },
	magnet = { u = -68, y = 0, v = 0, yaw = HALF_PI },
	bounce = { u = -15, y = 0, v = -15, yaw = PI / 4 },
	phase = { u = -100, y = 0, v = 2 },
	flip = { u = 0, y = 0, v = -8 },
	run = { u = 0, y = 0, v = -4 },
} :: { [string]: Spot }
-- Where a fall puts you once you've passed each checkpoint.
Rooms.CHECKS = {
	feather = {},
	magnet = { { u = -40, y = 0, v = 43.4, yaw = HALF_PI }, { u = -40, y = 0, v = 83.4, yaw = HALF_PI } },
	bounce = {},
	phase = {},
	flip = { { u = 70, y = 0, v = -8 }, { u = 140, y = 0, v = -8 } },
} :: { [string]: { Spot } }
for _, i in { 3, 6 } do
	local l, n = Rooms.LEDGES[i], Rooms.LEDGES[i + 1]
	table.insert(Rooms.CHECKS.bounce, { u = l.u, y = l.y, v = l.v, yaw = math.atan2(n.u - l.u, n.v - l.v) })
end
-- The core's middle in each.
Rooms.CORES = {
	feather = { u = 0, y = 16, v = Rooms.PIT.far - 10 },
	magnet = { u = 18, y = 0, v = 120 },
	bounce = { u = Rooms.LEDGES[9].u, y = Rooms.LEDGES[9].y, v = Rooms.LEDGES[9].v },
	phase = { u = 2.5 * CELL, y = 0, v = 3 * CELL },
	flip = { u = 140, y = 0, v = Rooms.FLIP.long - 16 },
} :: { [string]: Spot }
Rooms.REACH = 10 -- how close (over the ground) takes it
function Rooms.atCore(id: string, u: number, y: number, v: number, slack: number?): boolean
	local c = Rooms.CORES[id]
	local r = Rooms.REACH + (slack or 0)
	return c ~= nil and (u - c.u) ^ 2 + (v - c.v) ^ 2 < r * r and y > c.y - 3 and y < c.y + 24 + (slack or 0)
end
-- Fallen for good, `check` checkpoints in.
function Rooms.fell(id: string, u: number, y: number, v: number, check: number): boolean
	if id == "feather" then
		return y < -38 or v > Rooms.PIT.far + 8 and y < 10
	elseif id == "magnet" then
		return y < -30
	elseif id == "bounce" then
		return check > 0 and y < Rooms.CHECKS.bounce[check].y - 18
	elseif id == "flip" then
		return y < -10 or y > Rooms.FLIP.high + 10
	elseif id == "run" then
		return y < -14 or v < 330 and y > Rooms.FLIP.high + 10 or v > 432 and y < Rooms.RUN_TOP - 26
	end
	return false
end
-- The next checkpoint passed at (u, y, v), given the last one. loose: as the server sees it, ten
-- times a second and from the driver's middle.
function Rooms.passed(id: string, u: number, y: number, v: number, check: number, loose: boolean?): number
	local n = Rooms.CHECKS[id] and Rooms.CHECKS[id][check + 1]
	if not n then
		return check
	end
	local hit = false
	if id == "magnet" then
		hit = math.abs(v - n.v) < 12 and u > n.u and u < n.u + 70 and y > -4 and y < (if loose then 14 else 4)
	elseif id == "bounce" then
		hit = y > n.y - 3 and y < n.y + (if loose then 26 else 3) and (u - n.u) ^ 2 + (v - n.v) ^ 2 < (if loose then 324 else 144)
	elseif id == "flip" then
		hit = math.abs(u - n.u) < 30
	end
	return if hit then check + 1 else check
end
-- A fan's blades round the car: `under` is the surface it's on.
function Rooms.fanned(lane: number, y: number, v: number): boolean
	local L = Rooms.FLIP.lanes[lane]
	for _, f in L.fans do
		local off = if f[2] == "floor" then y else Rooms.FLIP.high - y
		if math.abs(v - f[1]) < Rooms.FAN.r + 3 and off < 7 then
			return true
		end
	end
	return false
end

function Rooms.pieces(id: string): Out
	local out: Out = {}
	local make = ({ feather = feather, magnet = magnet, bounce = bounce, phase = phase, flip = flip, run = run } :: any)[id]
	make(out)
	return out
end

return Rooms
