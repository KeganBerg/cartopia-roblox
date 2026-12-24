--!strict
-- The Endless Depths' own worlds, past the Catacombs' four looks (floors 21 on): what each one puts
-- on its walls, ceiling, corners, pits and walkways. shared/DepthsLook builds the rooms, traps and
-- puzzles, and calls the hooks of the floor's world (by its theme's key) where it would otherwise
-- dress them like the Catacombs.
--
-- A world: { level (the Catacombs level whose light rules it follows),
--   deck, deckM (its walkways' slab), beam, beamM (its ceiling's beams), fill (its rooms' soft light)
--   sconce(out, f, a, y)            the light on each wall (and either side of a stair's arch)
--   pilaster(out, th, f, a, foot, top, r)
--   wall(out, th, f, a, r, pit, seed, quiet)   one bay of a wall (quiet: only its plain rock, so
--                                   the biggest floors stay light on phones)
--   ceiling(out, th, rm, seed, H, Y, full)   full: 1, less on a floor of many rooms
--   corner(out, th, x, z, ix, iz, r, seed, tight)   (ix, iz) the way into the room;
--                                   tight: an urn or chest stands beside it
--   pit(out, th, x0, x1, z0, z1, seed, floorY)
--   walk(out, th, f, len, width, pitY, plain)   a walkway's looks under and on its solid slab
--   stone(out, th, f, w, crumble) }  a stepping stone's
-- Crystal Hollows: violet rock grown through with glowing crystals, split geodes in the walls,
-- bridges of crystal over chasms full of them, and what the miners left.

local function shared(name: string): any
	local env = (getfenv(1) :: any)
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end

local Cata = shared("Catacombs")
local put, frame, hash, shade, ypr = Cata.put, Cata.frame, Cata.hash, Cata.shade, Cata.ypr

type Piece = { [string]: any }
type Frame = { x: number, y: number, z: number, yaw: number }
type Mat = { number }

local HALF_PI = math.pi / 2
local IRON = "#2c2a28"

local Worlds: { [string]: any } = {}

-- a * b for two turns (row by row, like shared/Catacombs).
local function mul(a: Mat, b: Mat): Mat
	local m = {}
	for i = 0, 2 do
		for j = 1, 3 do
			m[i * 3 + j] = a[i * 3 + 1] * b[j] + a[i * 3 + 2] * b[3 + j] + a[i * 3 + 3] * b[6 + j]
		end
	end
	return m
end

-- A piece in a turned frame: at (lx, ly, lz) from the point (x, y, z) in the frame turned by m,
-- itself turned by yaw about the frame's own upright.
local function putIn(out: { Piece }, x: number, y: number, z: number, m: Mat, n: string, s: string, lx: number, ly: number, lz: number, w: number, h: number, d: number, c: string, mat: string, o: any, yaw: number?): Piece
	local p = put(out, frame(x + m[1] * lx + m[2] * ly + m[3] * lz, y + m[4] * lx + m[5] * ly + m[6] * lz, z + m[7] * lx + m[8] * ly + m[9] * lz, 0), n, s, 0, 0, 0, w, h, d, c, mat, o)
	p.r = if yaw and yaw ~= 0 then mul(m, ypr(yaw, 0, 0)) else m
	return p
end

-- ---------------------------------------------------------------------------------------------
-- Crystal Hollows.

-- The crystals' colours: a body, a paler edge catching the light, a glowing heart.
local HUES = {
	{ c = "#8a63d8", edge = "#c3a6ff", glow = "#a070ff" },
	{ c = "#3f9fd0", edge = "#a4e4ff", glow = "#4fc4ff" },
	{ c = "#cf5fb4", edge = "#ffb4ea", glow = "#ff78d8" },
}
local function hueOf(r: number): any
	return HUES[if r < 0.5 then 1 elseif r < 0.8 then 2 else 3]
end
local ROCK, ROCK_DARK = "#4d4768", "#38334e"

-- One crystal growing from (x, y, z) along m's upright. "great": a six-sided shaft of three crossed
-- slabs, each a shade apart so its faces read, lit by a heart inside; "mid": two crossed; both with
-- a point of four corner wedges. "slim": the same with a ridge for a point. "small": one shaft, cut across at a slant like a chipped quartz.
local function crystal(out: { Piece }, x: number, y: number, z: number, m: Mat, h: number, w: number, hue: any, kind: string, fine: boolean?)
	local body = h * 0.7
	local tip = h - body
	if kind == "small" then
		putIn(out, x, y, z, m, "Crystal", "Block", 0, body / 2, 0, w * 0.8, body, w * 0.8, hue.c, "Glass", { t = 0.1, fine = fine })
		putIn(out, x, y, z, m, "CrystalTip", "Wedge", 0, body + tip / 2, 0, w * 0.8, tip, w * 0.8, hue.edge, "Glass", { t = 0.1, fine = fine })
		return
	end
	local sides = if kind == "great" then 3 else 2
	for k = 0, sides - 1 do
		putIn(out, x, y, z, m, "Crystal", "Block", 0, body / 2, 0, w, body, w * 0.577, if k == 0 then hue.c elseif k == 1 then shade(hue.c, 1.16) else hue.edge, "Glass", { t = if sides == 3 then 0.2 else 0.08, fine = fine or (sides == 2 and k == 1) }, k * math.pi / sides)
	end
	if sides == 3 then
		putIn(out, x, y, z, m, "CrystalHeart", "Block", 0, h * 0.36, 0, w * 0.34, h * 0.6, w * 0.34, hue.glow, "Neon", { t = 0.1, fine = fine }, 0.5)
	end
	if kind == "slim" then
		for _, e in { 0, math.pi } do
			putIn(out, x, y, z, m, "CrystalTip", "Wedge", -math.sin(e) * w * 0.144, body + tip / 2, -math.cos(e) * w * 0.144, w, tip, w * 0.288, if e == 0 then hue.edge else shade(hue.c, 1.16), "Glass", { t = 0.1, fine = fine }, e)
		end
		return
	end
	local half = if sides == 3 then 0.43 else 0.4
	for k = 0, 3 do
		local a = k * HALF_PI + 0.26
		local cx, cz = -w * half / 2, w * half / 2
		putIn(out, x, y, z, m, "CrystalTip", "Corner", cx * math.cos(a) + cz * math.sin(a), body + tip / 2, -cx * math.sin(a) + cz * math.cos(a), w * half, tip, w * half, if k % 2 == 0 then hue.edge else shade(hue.c, 1.16), "Glass", { t = 0.1, fine = fine }, a)
	end
end

-- A cluster growing from a point: a rock knuckle, one tall crystal and smaller ones fanned round
-- it. base: the way it grows (its upright); size 1 is about 5 studs tall.
local function cluster(out: { Piece }, x: number, y: number, z: number, base: Mat, size: number, hue: any, seed: number, n: number, light: any?)
	putIn(out, x, y, z, base, "CrystalRock", "Ball", 0, 0.05 * size, 0, 2.7 * size, 1.0 * size, 2.4 * size, ROCK, "Slate", {})
	putIn(out, x, y, z, base, "CrystalRock", "Ball", 0.8 * size, 0, 0.5 * size, 1.7 * size, 0.8 * size, 1.5 * size, ROCK_DARK, "Slate", { fine = true })
	crystal(out, x, y, z, mul(base, ypr(hash(seed, 1, 3) * 6, 0.1 + hash(seed, 1, 4) * 0.12, 0)), 4.8 * size, 1.25 * size, hue, if size > 1 then "great" elseif size > 0.72 then "mid" else "slim")
	for k = 1, n do
		local a = k * math.pi * 2 / n + hash(seed, k, 5) * 0.8
		local r = (0.55 + 0.3 * hash(seed, k, 6)) * size
		local lx, lz = math.sin(a) * r, math.cos(a) * r
		local h = (1.6 + 1.7 * hash(seed, k, 7)) * size
		crystal(out, x + base[1] * lx + base[3] * lz, y + base[4] * lx + base[6] * lz, z + base[7] * lx + base[9] * lz, mul(base, ypr(a, 0.42 + 0.4 * hash(seed, k, 8), 0)), h, (0.5 + 0.3 * hash(seed, k, 9)) * size, hue, "small", k > 1)
	end
	if light then
		putIn(out, x, y, z, base, "CrystalGlow", "Block", 0, 2.6 * size, 0, 0.2, 0.2, 0.2, "#000000", "SmoothPlastic", { t = 1, light = { colour = hue.glow, range = light, brightness = 0.9 } })
	end
end

-- The way "up" is for something growing out of a wall's frame: leaning out of it and up by `lift`.
local function outOf(f: Frame, lift: number, turn: number): Mat
	return mul(ypr(f.yaw, 0, turn), ypr(0, HALF_PI - lift, 0))
end
-- A point of a wall's frame in the world.
local function spot(f: Frame, a: number, y: number, l: number): (number, number, number)
	local cy, sy = math.cos(f.yaw), math.sin(f.yaw)
	return f.x + a * cy + l * sy, f.y + y, f.z - a * sy + l * cy
end

-- A geode split open in the wall: a rough rim of rock, never quite round, its pale banded shell, and
-- crystals crowding in from it round a hollow lit from inside.
local function geode(out: { Piece }, f: Frame, a: number, y: number, R: number, hue: any, seed: number)
	local ph = hash(seed, 1, 9) * 6
	local function rad(t: number): number
		return R * (1 + 0.16 * math.sin(2 * t + ph) + 0.07 * math.sin(3 * t + ph * 2))
	end
	-- (Discs flat on the wall: a cylinder's axis turned out of it.)
	put(out, f, "GeodeBack", "Cylinder", a, y, 0.1, 0.2, R * 1.9, R * 1.9, shade(hue.glow, 0.62), "Neon", { ry = HALF_PI, t = 0.3, light = { colour = hue.glow, range = 13, brightness = 0.8 } })
	local n = 7
	for k = 0, n - 1 do
		local t = k * math.pi * 2 / n + (hash(seed, k, 1) - 0.5) * 0.3
		local q = rad(t)
		put(out, f, "GeodeRim", "Block", a + math.cos(t) * q * 1.16, y + math.sin(t) * q * 1.16, 0.4, R * (0.9 + 0.3 * hash(seed, k, 2)), R * (0.36 + 0.2 * hash(seed, k, 3)), 0.9 + 0.7 * hash(seed, k, 4), shade(ROCK, 0.84 + 0.3 * hash(seed, k, 7)), "Slate", { rz = t + HALF_PI + (hash(seed, k, 5) - 0.5) * 0.7, ry = (hash(seed, k, 6) - 0.5) * 0.4 })
		put(out, f, "GeodeShell", "Block", a + math.cos(t) * q * 0.93, y + math.sin(t) * q * 0.93, 0.32, R * 0.86, R * 0.13, 0.62, if k % 3 == 0 then "#b9aede" else "#d9d0ea", "Marble", { rz = t + HALF_PI, fine = k % 2 == 1 })
		-- Crystals from the shell, long and short, thick and thin, leaning in and out of the wall.
		local x, wy, z = spot(f, a + math.cos(t) * q * 0.98, y + math.sin(t) * q * 0.98, 0.15)
		local long = hash(seed, k, 8)
		crystal(out, x, wy, z, mul(ypr(f.yaw, 0, t + HALF_PI + (hash(seed, k, 10) - 0.5) * 0.7), ypr(0, 0.3 + 0.3 * hash(seed, k, 11), 0)), R * (0.55 + 0.4 * long), R * (0.3 + 0.16 * hash(seed, k, 12)), if long > 0.75 then HUES[1] else hue, "small", k % 2 == 1)
	end
	-- And from the back of the hollow, straight out at you.
	for k = 0, 3 do
		local t = k * 1.7 + ph
		local x, wy, z = spot(f, a + math.cos(t) * R * 0.26, y + math.sin(t) * R * 0.26, -0.1)
		crystal(out, x, wy, z, mul(outOf(f, 0.1, 0), ypr(HALF_PI - t, 0.35 + 0.3 * hash(seed, k, 13), 0)), R * (0.5 + 0.35 * hash(seed, k, 14)), R * 0.36, if k == 0 then { c = hue.edge, edge = "#ffffff" } else hue, if k < 2 then "mid" else "small", k > 1)
	end
end

-- A miner's pickaxe leaning on the wall.
local function pickaxe(out: { Piece }, f: Frame, a: number)
	put(out, f, "PickHaft", "Block", a, 2.1, 0.75, 0.24, 4.3, 0.26, "#6a4a2c", "Wood", { rx = -0.22 })
	put(out, f, "PickSocket", "Block", a, 4.05, 0.33, 0.4, 0.42, 0.42, IRON, "Metal", { rx = -0.22 })
	for _, e in { -1, 1 } do
		put(out, f, "PickArm", "Block", a + e * 0.62, 3.98, 0.34, 0.95, 0.26, 0.28, "#7c7a80", "Metal", { rz = -e * 0.18 })
		put(out, f, "PickPoint", "Wedge", a + e * 1.32, 3.8, 0.35, 0.26, 0.55, 0.24, "#9a98a0", "Metal", { rz = e * (HALF_PI + 0.35) })
	end
end

local Crystal: { [string]: any } = { level = 2, deck = "#7268b4", deckM = "Glass", beam = "#4e3a28", beamM = "WoodPlanks", fill = 1.15 }

-- A lamp: an iron claw on the wall holding a glowing crystal.
function Crystal.sconce(out: { Piece }, f: Frame, a: number, y: number)
	local hue = HUES[2]
	put(out, f, "SconcePlate", "Block", a, y - 0.5, 0.1, 0.7, 1.5, 0.2, IRON, "Metal", {})
	put(out, f, "SconceArm", "Block", a, y - 0.8, 0.6, 0.22, 0.24, 1, IRON, "Metal", {})
	put(out, f, "SconceCup", "Cylinder", a, y - 0.6, 1.05, 0.3, 0.9, 0.9, "#3a3734", "Metal", { rz = HALF_PI })
	for k = 0, 1 do
		local t = k * math.pi
		put(out, f, "SconceClaw", "Block", a + math.cos(t) * 0.42, y - 0.15, 1.05 + math.sin(t) * 0.42, 0.12, 0.8, 0.12, IRON, "Metal", { fine = true })
	end
	local x, wy, z = spot(f, a, y - 0.5, 1.05)
	crystal(out, x, wy, z, ypr(f.yaw + 0.4, 0, 0), 1.9, 0.62, { c = hue.glow, edge = hue.edge }, "small")
	put(out, f, "SconceGlow", "Block", a, y + 0.6, 1.4, 0.2, 0.2, 0.2, "#000000", "SmoothPlastic", { t = 1, light = { colour = "#9fd8ff", range = 15, brightness = 0.95 } })
end

-- A rib of rough rock up the wall in place of a dressed pilaster, crystals budding from it.
function Crystal.pilaster(out: { Piece }, th: any, f: Frame, a: number, foot: number, top: number, r: number)
	put(out, f, "Pilaster", "Block", a, (foot + top) / 2, 0.3, 1.9, top - foot, 0.6, th.trim, th.wallM, { solid = true })
	local seed = math.floor(r * 9973)
	local n = math.floor((top - foot) / 4.6)
	for k = 0, n do
		local y = foot + 0.9 + k * (top - foot - 1.8) / n
		local w = if k == 0 or k == n then 3 else 2.2 + 0.5 * hash(seed, k, 1)
		put(out, f, "RibRock", "Block", a + (hash(seed, k, 2) - 0.5) * 0.4, y, 0.45, w, 3 + hash(seed, k, 3), 0.9 + 0.4 * hash(seed, k, 4), shade(th.trim, 0.88 + 0.26 * hash(seed, k, 5)), th.wallM, { rz = (hash(seed, k, 6) - 0.5) * 0.34, ry = (hash(seed, k, 7) - 0.5) * 0.3, fine = k % 2 == 1 })
	end
	if r < 0.6 then
		local hue = hueOf(hash(seed, 3, 11))
		local x, y, z = spot(f, a, 8.4 + r * 3, 0.8)
		for k = 0, 1 do
			crystal(out, x, y + (k - 1) * 0.5, z, outOf(f, 0.5 + k * 0.3, (k - 0.5) * 0.9), 1.8 + 0.7 * hash(seed, k, 12), 0.5, hue, "small", k == 1)
		end
	end
end

function Crystal.wall(out: { Piece }, th: any, f: Frame, a: number, r: number, pit: boolean, seed: number, quiet: boolean)
	-- The rock itself: rough faces standing out of the wall, boulders along its foot.
	local open = r < 0.24 and not quiet -- (a geode here: no rock across it)
	for k = if open then 2 else 0, 2 do
		local w, h = 3.8 + 2.2 * hash(seed, k, 31), 2.4 + 2 * hash(seed, k, 32)
		put(out, f, "RockFace", "Block", a + (k % 2 - 0.5) * 4.4 + (hash(seed, k, 33) - 0.5) * 1.6, 2.6 + k * 4.4 + hash(seed, k, 34) * 1.4, 0.02, w, h, 0.36 + 0.5 * hash(seed, k, 35), shade(th.wall, 0.86 + 0.32 * hash(seed, k, 36)), th.wallM, { rz = (hash(seed, k, 37) - 0.5) * 0.9, ry = (hash(seed, k, 38) - 0.5) * 0.12, rx = (hash(seed, k, 39) - 0.5) * 0.1, fine = k ~= 1 })
	end
	if not pit then
		for k = 0, 1 do
			local s = 1.2 + 0.9 * hash(seed, k, 41)
			put(out, f, "FootRock", "Block", a + (k - 0.5) * 3.6 + (hash(seed, k, 42) - 0.5), s * 0.26, 0.45, s * 1.4, s * 0.8, s, shade(th.wall, 0.8 + 0.3 * hash(seed, k, 43)), th.wallM, { ry = hash(seed, k, 44) * 3, rz = (hash(seed, k, 45) - 0.5) * 0.5, fine = k == 1 })
		end
	end
	local hue = hueOf(hash(seed, 7, 21))
	if quiet then
		return
	end
	if r < 0.24 then
		geode(out, f, a, 6.2 + r * 2, 2.1 + r * 1.8, hue, seed)
	elseif r < 0.76 or pit then
		-- A cluster high on the wall, growing out and up.
		local x, y, z = spot(f, a, 5.4 + r * 2.4, 0.1)
		cluster(out, x, y, z, outOf(f, 0.75, (r - 0.6) * 0.8), 0.62 + r * 0.25, hue, seed, 3, if r < 0.45 then 12 else nil)
	else
		-- Where the miners stopped: a pickaxe against the wall, chips of crystal at its foot.
		pickaxe(out, f, a)
		for k = 0, 4 do
			local x, y, z = spot(f, a + (hash(seed, k, 2) - 0.5) * 3, 0.12, 0.6 + hash(seed, k, 3) * 1.2)
			crystal(out, x, y, z, ypr(hash(seed, k, 4) * 6, HALF_PI - 0.12, 0), 0.7 + 0.5 * hash(seed, k, 5), 0.3, hue, "small", k > 1)
		end
		local x, y, z = spot(f, a, 9.2, 0.1)
		cluster(out, x, y, z, outOf(f, 0.5, 0), 0.5, hue, seed + 3, 3)
	end
end

-- Crystals hanging from the ceiling, close in to the walls (clear of anything that swings).
function Crystal.ceiling(out: { Piece }, th: any, rm: any, seed: number, H: number, Y: number, full: number)
	local w, d = rm.x1 - rm.x0, rm.z1 - rm.z0
	local n = math.clamp(math.floor((w + d) / 20 * full), 2, 5)
	for k = 1, n do
		local side = k % 4
		local t = 0.15 + 0.7 * hash(seed, k, 41)
		local inn = 2.4 + hash(seed, k, 42) * 1.2
		local x = if side == 0 then rm.x0 + inn elseif side == 1 then rm.x1 - inn else rm.x0 + t * w
		local z = if side == 2 then rm.z0 + inn elseif side == 3 then rm.z1 - inn else rm.z0 + t * d
		cluster(out, x, Y + H, z, ypr(hash(seed, k, 43) * 6, math.pi, 0), 0.45 + 0.25 * hash(seed, k, 44), hueOf(hash(seed, k, 45)), seed + k * 7, 2)
	end
end

function Crystal.corner(out: { Piece }, th: any, x: number, y: number, z: number, ix: number, iz: number, r: number, seed: number, tight: boolean)
	local hue = hueOf(hash(seed, 1, 51))
	local f = frame(x, y, z, math.atan2(ix, iz))
	if tight then
		-- (An urn stands here: a slighter cluster, right back in the corner.)
		cluster(out, x - ix * 2, y, z - iz * 2, ypr(math.atan2(ix, iz), 0.08, 0), 0.8, hue, seed, 2, 12)
	elseif r < 0.6 then
		-- A great cluster leaning out of the corner, stones round its foot.
		cluster(out, x - ix * 0.6, y, z - iz * 0.6, ypr(math.atan2(ix, iz), 0.22, 0), 1.25 + r * 0.5, hue, seed, 4, 14)
		Cata.rubble(out, f, 0.4, 1.6, seed, 3, ROCK)
	elseif r < 0.8 then
		-- A crate of cut crystals, ready to carry out, and a pail.
		Cata.crate(out, f, 0, 0, 0, 2.4, 0.3)
		for k = 0, 4 do
			crystal(out, x + (hash(seed, k, 2) - 0.5) * 1.2, y + 2.35, z + (hash(seed, k, 3) - 0.5) * 1.2, ypr(hash(seed, k, 4) * 6, 0.3 + hash(seed, k, 5) * 0.5, 0), 1 + 0.5 * hash(seed, k, 6), 0.42, HUES[k % 3 + 1], "small", k > 2)
		end
		put(out, f, "Pail", "Cylinder", 2.1, 0.55, 0.6, 1.1, 1.1, 1.1, "#5a5650", "Metal", { rz = HALF_PI })
		put(out, f, "PailRim", "Cylinder", 2.1, 1.1, 0.6, 0.1, 1.24, 1.24, "#7a756c", "Metal", { rz = HALF_PI, fine = true })
		crystal(out, x + math.cos(f.yaw) * 2.1 + math.sin(f.yaw) * 0.6, y + 0.9, z - math.sin(f.yaw) * 2.1 + math.cos(f.yaw) * 0.6, ypr(1, 0.3, 0), 0.9, 0.4, hue, "small")
	else
		-- A split geode boulder: the rough half shell on its back, crystals inside.
		put(out, f, "GeodeBoulder", "Ball", 0, 0.9, -0.3, 4, 3.4, 3.4, ROCK, "Slate", { solid = true })
		put(out, f, "GeodeBoulder", "Ball", 0.9, 0.5, -0.8, 2.6, 2.2, 2.6, ROCK_DARK, "Slate", {})
		put(out, f, "GeodeShell", "Cylinder", 0, 1.52, 1.12, 0.24, 2.7, 2.7, "#d9d0ea", "Marble", { ry = -HALF_PI, rz = 0.6 })
		put(out, f, "GeodeHeart", "Cylinder", 0, 1.6, 1.25, 0.24, 2.1, 2.1, hue.glow, "Neon", { ry = -HALF_PI, rz = 0.6, t = 0.15, light = { colour = hue.glow, range = 12, brightness = 0.8 } })
		for k = 0, 6 do
			local t = k * math.pi * 2 / 7
			local wx, wy, wz = spot(f, math.cos(t) * 0.8, 1.6 + math.sin(t) * 0.65, 1.1 - math.sin(t) * 0.45)
			crystal(out, wx, wy, wz, mul(ypr(f.yaw, 0.97, 0), ypr(t, 0.3, 0)), 1 + 0.5 * hash(seed, k, 8), 0.42, hue, "small", k % 2 == 1)
		end
		for k = 0, 2 do
			local wx, wy, wz = spot(f, (k - 1) * 0.4, 1.6, 1.1)
			crystal(out, wx, wy, wz, mul(ypr(f.yaw, 0.97, 0), ypr(k * 2.1, 0.25, 0)), 1.5 - k * 0.25, 0.55, hue, "small")
		end
		Cata.rubble(out, f, 2.2, 1, seed, 2, ROCK)
	end
end

-- The chasm under the bridges: rock, and crystals standing up out of it like teeth.
function Crystal.pit(out: { Piece }, th: any, x0: number, x1: number, z0: number, z1: number, seed: number, floorY: number)
	local w, d = x1 - x0, z1 - z0
	local n = math.clamp(math.floor(w * d / 150), 4, 8)
	for k = 1, n do
		-- (Spread by a low-discrepancy walk, so they fill the pit evenly.)
		local px, pz = x0 + 2.5 + ((k * 0.7549 + hash(seed, 1, 1)) % 1) * (w - 5), z0 + 2.5 + ((k * 0.5698 + hash(seed, 2, 1)) % 1) * (d - 5)
		cluster(out, px, floorY, pz, ypr(hash(seed, k, 2) * 6, 0.1, 0), 0.75 + 0.3 * hash(seed, k, 3), hueOf(hash(seed, k, 4)), seed + k * 11, 3, if k % 3 == 1 then 18 else nil)
	end
	put(out, frame(0, 0, 0, 0), "PitMurk", "Block", (x0 + x1) / 2, floorY + 0.05, (z0 + z1) / 2, w, 0.1, d, "#2b2540", "Slate", { fine = true })
end

-- A bridge of crystal: clear facets laid over the slab, a glowing spine under it, and prisms
-- standing under it in place of stone piers.
function Crystal.walk(out: { Piece }, th: any, f: Frame, len: number, W: number, pitY: number, L: number)
	for _, e in { -1, 1 } do
		put(out, f, "BridgeEdge", "Block", e * (W / 2 - 0.15), 0.1, 0, 0.36, 0.24, L - 0.3, "#c3a6ff", "Glass", { t = 0.05 })
		put(out, f, "BridgeBevel", "Wedge", e * (W / 2 - 0.45), -1.6, 0, L - 0.6, 0.8, 0.9, "#6a4fb0", "Glass", { ry = -e * HALF_PI, rz = math.pi, fine = true })
	end
	local np = math.max(1, math.floor(len / 9))
	for k = 0, np do
		local l = -len / 2 + k * len / np
		local x, _, z = spot(f, 0, 0, l)
		for q = 0, 2 do
			put(out, f, "BridgePrism", "Block", 0, (pitY - 1.2) / 2, l, 2.3, -pitY - 1.2, 1.33, if q == 0 then "#6f52b8" elseif q == 1 then "#8a63d8" else "#5a4396", "Glass", { t = 0.08, ry = q * math.pi / 3 })
		end
		for q = 0, 2 do
			local a = q * 2.1 + k
			crystal(out, x + math.sin(a) * 1.1, f.y + pitY, z + math.cos(a) * 1.1, ypr(a, 0.35, 0), 2 + 0.8 * hash(k, q, 5), 0.7, HUES[q % 2 + 1], "small", q == 2)
		end
	end
	-- Facets: long clear planes in the deck at angles, a shade apart.
	for k = 0, math.max(1, math.floor(L / 4)) - 1 do
		local l = -L / 2 + (k + 0.5) * L / math.max(1, math.floor(L / 4))
		put(out, f, "BridgeFacet", "Block", (k % 2 - 0.5) * 1.2, 0.012, l, 2.6, 0.024, 2.1, if k % 2 == 0 then "#b79cf5" else "#7fb8e8", "SmoothPlastic", { t = 0.55, ry = 0.4 + k * 1.1, fine = k % 2 == 1 })
	end
end

function Crystal.stone(out: { Piece }, th: any, f: Frame, w: number, pitY: number, seed: number)
	-- Small crystals growing up round the stone's column, below its top.
	for k = 0, 2 do
		local a = k * 2.1 + 0.6 + hash(seed, k, 1)
		crystal(out, f.x + math.sin(a) * (w / 2 - 0.7), f.y + pitY + 1, f.z + math.cos(a) * (w / 2 - 0.7), ypr(a, 0.3, 0), 2.6 + hash(seed, k, 2), 0.7, HUES[k % 3 + 1], "small", k > 1)
	end
end

Worlds.crystal = Crystal
Worlds.kit = { crystal = crystal, cluster = cluster, geode = geode }

return Worlds
