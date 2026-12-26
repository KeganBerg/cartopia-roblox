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
--   wall(out, th, f, a, r, pit, seed, quiet, lamp)   one bay of a wall (lamp: how far along from
--                                   the bay's middle the wall's lamp hangs; quiet: only its plain rock, so
--                                   the biggest floors stay light on phones)
--   ceiling(out, th, rm, seed, H, Y, full)   full: 1, less on a floor of many rooms
--   corner(out, th, x, z, ix, iz, r, seed, tight)   (ix, iz) the way into the room;
--                                   tight: an urn or chest stands beside it
--   pit(out, th, x0, x1, z0, z1, seed, floorY, keep)   keep(x, z, r, walks): clear of what stands there
--   walk(out, th, f, len, width, pitY, L, joined)   a walkway's looks under and on its solid slab, L
--                                   long (joined: the piece before it stands on the first pier)
--   stone(out, th, f, w, crumble) }  a stepping stone's
-- Crystal Hollows: violet rock grown through with glowing crystals, split geodes in the walls,
-- bridges of crystal over chasms full of them, and what the miners left.
-- The Fungal Deep: earth and roots, giant glowing mushrooms, plank bridges over a mire, spores.
-- The Clockwork Vaults: brass and iron, gears that turn (a piece's `spin`: about which axle, how
-- fast), pipes, boilers and clocks, iron bridges over the works.
-- The Sunken Temple: pale stone gone green, carved gold, waterfalls, lotuses alight on the pools.
-- The Void: a ruined observatory adrift among the stars, open to them on every side.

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
		putIn(out, x, y, z, base, "CrystalGlow", "Block", 0, 2.6 * size, 0, 0.2, 0.2, 0.2, "#000000", "SmoothPlastic", { t = 1, light = { colour = hue.glow, range = light, brightness = hue.lit or 0.9 } })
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

local Crystal: { [string]: any } = { level = 2, deck = "#7268b4", deckM = "Glass", beam = "#4e3a28", beamM = "WoodPlanks", fill = 0.16 }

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
	put(out, f, "SconceGlow", "Block", a, y + 0.6, 1.4, 0.2, 0.2, 0.2, "#000000", "SmoothPlastic", { t = 1, light = { colour = "#9fd8ff", range = 15, brightness = 0.6 } })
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
function Crystal.pit(out: { Piece }, th: any, x0: number, x1: number, z0: number, z1: number, seed: number, floorY: number, keep: any)
	local w, d = x1 - x0, z1 - z0
	local n = math.clamp(math.floor(w * d / 150), 4, 8)
	for k = 1, n do
		-- (Spread by a low-discrepancy walk, so they fill the pit evenly.)
		local px, pz = x0 + 2.5 + ((k * 0.7549 + hash(seed, 1, 1)) % 1) * (w - 5), z0 + 2.5 + ((k * 0.5698 + hash(seed, 2, 1)) % 1) * (d - 5)
		if not keep(px, pz, 1) then
			continue
		end
		cluster(out, px, floorY, pz, ypr(hash(seed, k, 2) * 6, 0.1, 0), 0.75 + 0.3 * hash(seed, k, 3), hueOf(hash(seed, k, 4)), seed + k * 11, 3, if k % 3 == 1 then 18 else nil)
	end
	put(out, frame(0, 0, 0, 0), "PitMurk", "Block", (x0 + x1) / 2, floorY + 0.05, (z0 + z1) / 2, w, 0.1, d, "#2b2540", "Slate", { fine = true })
end

-- A bridge of crystal: clear facets laid over the slab, a glowing spine under it, and prisms
-- standing under it in place of stone piers.
function Crystal.walk(out: { Piece }, th: any, f: Frame, len: number, W: number, pitY: number, L: number, joined: boolean)
	for _, e in { -1, 1 } do
		put(out, f, "BridgeEdge", "Block", e * (W / 2 - 0.15), 0.1, 0, 0.36, 0.24, L - 0.3, "#c3a6ff", "Glass", { t = 0.05 })
		put(out, f, "BridgeBevel", "Wedge", e * (W / 2 - 0.45), -1.6, 0, L - 0.6, 0.8, 0.9, "#6a4fb0", "Glass", { ry = -e * HALF_PI, rz = math.pi, fine = true })
	end
	local np = math.max(1, math.floor(len / 9))
	for k = if joined then 1 else 0, np do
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

-- ---------------------------------------------------------------------------------------------
-- The Fungal Deep: damp earth and old roots, giant mushrooms glowing in the dark, shelves of fungus
-- up the walls, bridges of planks on mushroom stalks over a glowing mire, spores drifting.

-- A mushroom's colours: its cap, the cap's paler edge, its glowing gills and spots.
local CAPS = {
	{ c = "#1f6660", edge = "#3f9a8e", glow = "#6fffe0" },
	{ c = "#8a4fa8", edge = "#c084dc", glow = "#e79bff" },
	{ c = "#c4683a", edge = "#eba06a", glow = "#ffc27a" },
}
local function capOf(r: number): any
	return CAPS[if r < 0.5 then 1 elseif r < 0.8 then 2 else 3]
end
local EARTH, ROOT = "#54483a", "#5e4a34"
local STALK, STALK_DARK = "#6e5a42", "#5c4a36"

-- A mushroom standing at (x, y, z), growing along m's upright, h tall with a cap w wide. "giant":
-- a stalk with a bulb and a ring, a domed cap on a glowing underside, spots; "mid": the same
-- without the ring and with fewer spots; "small": a stalk and a cap.
local function mushroom(out: { Piece }, x: number, y: number, z: number, m: Mat, h: number, w: number, hue: any, kind: string, fine: boolean?, light: number?)
	local up = mul(m, ypr(0, 0, HALF_PI)) -- (cylinders lie along x: stood up)
	local ch = w * (if kind == "small" then 0.62 else 0.5)
	local sw = w * (if kind == "giant" then 0.2 else 0.24)
	local function disc(n: string, ly: number, tall: number, wide: number, c: string, mat: string, o: any)
		local p = putIn(out, x, y, z, m, n, "Cylinder", 0, ly, 0, tall, wide, wide, c, mat, o)
		p.r = up
		return p
	end
	disc("Stalk", h * 0.46, h * 0.92, sw, STALK, "SmoothPlastic", { fine = fine })
	putIn(out, x, y, z, m, "Cap", "Ball", 0, h * 0.92 + ch * 0.12, 0, w, ch, w, hue.c, "SmoothPlastic", { fine = fine })
	if kind == "small" then
		return
	end
	putIn(out, x, y, z, m, "StalkBulb", "Ball", 0, sw * 0.4, 0, sw * 1.9, sw * 1.6, sw * 1.9, STALK_DARK, "SmoothPlastic", { fine = kind ~= "giant" })
	-- The underside: a paler rim, the gills glowing under it.
	disc("CapRim", h * 0.92 - ch * 0.02, ch * 0.16, w * 0.93, hue.edge, "SmoothPlastic", {})
	disc("Gills", h * 0.92 - ch * 0.12, ch * 0.08, w * 0.8, hue.glow, "Neon", { t = 0.15, light = if light then { colour = hue.glow, range = light * 0.8, brightness = 0.27 } else nil })
	if kind == "giant" then
		for k = 0, 3 do
			putIn(out, x, y, z, m, "Gill", "Block", 0, h * 0.92 - ch * 0.19, 0, w * 0.76, ch * 0.08, w * 0.02, STALK, "SmoothPlastic", { fine = true }, k * math.pi / 4)
		end
		putIn(out, x, y, z, m, "StalkSkirt", "Ball", 0, h * 0.7, 0, sw * 2, sw * 0.7, sw * 2, STALK, "SmoothPlastic", { fine = true })
	end
	-- Spots sitting on the dome.
	local n = if kind == "giant" then 7 else 4
	for k = 0, n - 1 do
		local a = k * 2.4
		local r = 0.12 + 0.25 * k / n -- (of the cap's width, from its middle)
		local sy = h * 0.92 + ch * 0.12 + ch * 0.45 * math.sqrt(1 - (2 * r) ^ 2)
		local s = w * (0.17 - 0.012 * k)
		local tilt = math.atan2(ch * r, w * 0.5 * math.sqrt(1 - (2 * r) ^ 2) * 0.5) * 0.9
		local p = putIn(out, x, y, z, m, "CapSpot", "Ball", math.sin(a) * r * w, sy, math.cos(a) * r * w, s, s * 0.36, s, hue.edge, "SmoothPlastic", { fine = k > (if kind == "giant" then 3 else 1) })
		p.r = mul(m, ypr(a, tilt, 0))
	end
end

-- A family of them: one tall, smaller ones crowding its foot, a mossy mound under them all.
local function family(out: { Piece }, x: number, y: number, z: number, h: number, w: number, hue: any, seed: number, n: number, kind: string, light: number?, lean: Mat?)
	put(out, frame(x, y, z, hash(seed, 1, 1) * 6), "MossMound", "Ball", 0, 0.05, 0, w * 0.95, 0.9, w * 0.8, "#3f5a34", "Grass", {})
	mushroom(out, x, y, z, lean or ypr(hash(seed, 1, 2) * 6, 0.05 + 0.08 * hash(seed, 1, 3), 0), h, w, hue, kind, false, light)
	for k = 1, n do
		local a = k * math.pi * 2 / n + hash(seed, k, 5)
		local r = w * (0.28 + 0.16 * hash(seed, k, 6))
		mushroom(out, x + math.sin(a) * r, y, z + math.cos(a) * r, ypr(a, 0.12 + 0.2 * hash(seed, k, 7), 0), h * (0.2 + 0.24 * hash(seed, k, 8)), w * (0.2 + 0.14 * hash(seed, k, 9)), if hash(seed, k, 10) < 0.7 then hue else capOf(hash(seed, k, 11)), if k == 1 then "mid" else "small", k > 2)
	end
end

local Fungal: { [string]: any } = { level = 2, deck = "#6e5438", deckM = "WoodPlanks", beam = "#57432e", beamM = "Wood", fill = 0.73 }

-- A lamp: a jar of glowing caps hung from an iron hook.
function Fungal.sconce(out: { Piece }, f: Frame, a: number, y: number)
	put(out, f, "HookPlate", "Block", a, y + 0.4, 0.1, 0.5, 1, 0.2, IRON, "Metal", {})
	put(out, f, "HookArm", "Block", a, y + 0.66, 0.65, 0.16, 0.16, 1.2, IRON, "Metal", {})
	put(out, f, "JarLid", "Cylinder", a, y + 0.5, 1.15, 0.18, 0.9, 0.9, "#6a4a2c", "Wood", { rz = HALF_PI })
	put(out, f, "Jar", "Cylinder", a, y - 0.2, 1.15, 1.3, 1.1, 1.1, "#bfe8d8", "Glass", { rz = HALF_PI, t = 0.65 })
	put(out, f, "JarMoss", "Cylinder", a, y - 0.72, 1.15, 0.24, 1, 1, "#3f5a34", "Grass", { rz = HALF_PI, fine = true })
	put(out, f, "JarStalk", "Cylinder", a, y - 0.4, 1.15, 0.6, 0.16, 0.16, STALK, "SmoothPlastic", { rz = HALF_PI, fine = true })
	put(out, f, "JarCap", "Ball", a, y - 0.05, 1.15, 0.72, 0.46, 0.72, CAPS[1].glow, "Neon", { light = { colour = "#a8ffe4", range = 15, brightness = 0.63 } })
end

-- An old root up the wall in place of a dressed pilaster, twisting, with fungus on its bends.
function Fungal.pilaster(out: { Piece }, th: any, f: Frame, a: number, foot: number, top: number, r: number)
	put(out, f, "Pilaster", "Block", a, (foot + top) / 2, 0.2, 1.5, top - foot, 0.4, th.trim, th.wallM, { solid = true })
	local seed = math.floor(r * 9973)
	local n = math.floor((top - foot) / 4)
	local sh = (top - foot) / n
	for q = 0, 1 do
		local px = 0
		for k = 0, n - 1 do
			local nx = (hash(seed, k + q * 20, 1) - 0.5) * 1.5
			if k == n - 1 then
				nx = 0
			end
			local len = math.sqrt(sh * sh + (nx - px) ^ 2) + 0.35
			local w = (if q == 0 then 1.15 else 0.6) * (1 - 0.06 * k)
			put(out, f, "Root", "Cylinder", a + (px + nx) / 2 + q * 0.7, foot + (k + 0.5) * sh, 0.5 + q * 0.15, len, w, w, shade(ROOT, 0.85 + 0.3 * hash(seed, k, q + 3)), "Wood", { rz = HALF_PI - math.atan2(nx - px, sh), fine = q == 1 })
			px = nx
		end
	end
	if r < 0.65 then
		local hue = capOf(hash(seed, 3, 11))
		for k = 0, 1 do
			local x, y, z = spot(f, a + (k - 0.5) * 0.9, 5 + r * 5 + k * 1.1, 0.8)
			mushroom(out, x, y, z, outOf(f, 1.0, (k - 0.5) * 0.7), 1.3, 1.1, hue, "small", k == 1)
		end
	end
end

function Fungal.wall(out: { Piece }, th: any, f: Frame, a: number, r: number, pit: boolean, seed: number, quiet: boolean)
	-- (Moss climbing from the foot of the wall.)
	if not pit then
		put(out, f, "MossPatch", "Ball", a + (hash(seed, 1, 38) - 0.5) * 4, 0.4, 0, 3.4 + 2 * hash(seed, 1, 36), 4 + 4 * hash(seed, 1, 37), 0.4, "#3f5a34", "Grass", {})
	end
	if not pit then
		put(out, f, "MossBank", "Ball", a + (hash(seed, 1, 42) - 0.5) * 3, 0.1, 0.3, 4 + 2 * hash(seed, 1, 43), 1.3, 1.6, "#3f5a34", "Grass", {})
		put(out, f, "FootStone", "Ball", a + (hash(seed, 2, 42) - 0.5) * 5, 0.25, 0.7, 1.4, 1, 1.1, shade(th.trim, 1.1), "Slate", { fine = true })
	end
	if quiet then
		return
	end
	-- Fine roots feeling their way across the earth, moss hanging in patches.
	for q = 0, 1 do
		local ra, ry = a - 3.6 + q * 2.4 + hash(seed, q, 31) * 1.5, 13.2 - q * 4 + hash(seed, q, 32)
		local dir = if q == 0 then 1 else -1
		for k = 0, 2 do
			local len, tilt = 2.6 + 1.2 * hash(seed, k + q * 9, 33), 0.35 + 0.9 * hash(seed, k + q * 9, 34)
			local na, ny = ra + dir * math.cos(tilt) * len, ry - math.sin(tilt) * len
			local w = 0.5 - 0.12 * k
			put(out, f, "WallRoot", "Cylinder", (ra + na) / 2, (ry + ny) / 2, 0.08, len + 0.2, w, w, shade(ROOT, 0.95 + 0.25 * hash(seed, k, 35)), "Wood", { rz = -dir * tilt, fine = q == 1 or k == 2 })
			ra, ry = na, ny
		end
	end
	local hue = capOf(hash(seed, 7, 21))
	if r < 0.5 then
		-- Shelf fungus: broad half rounds stepping up the wall, pale edged, glowing underneath.
		local n = 4
		for k = 0, n - 1 do
			local w = 3.3 - k * 0.5 + hash(seed, k, 2) * 0.6
			local sx, y = a + (k % 2 - 0.5) * 1.9 + (hash(seed, k, 3) - 0.5) * 0.6, 4 + r * 2 + k * 1.45
			put(out, f, "Shelf", "Ball", sx, y + 0.06, 0.1, w, 0.95, w * 1.05, if k % 2 == 0 then hue.c else shade(hue.c, 1.14), "SmoothPlastic", { rx = 0.08 })
			put(out, f, "ShelfEdge", "Cylinder", sx, y - 0.06, 0.1, 0.16, w * 1.02, w * 1.07, hue.edge, "SmoothPlastic", { rz = HALF_PI, fine = true })
			put(out, f, "ShelfGlow", "Cylinder", sx, y - 0.2, 0.1, 0.1, w * 0.78, w * 0.8, hue.glow, "Neon", { rz = HALF_PI, t = 0.2, fine = k > 1, light = if k == 1 then { colour = hue.glow, range = 12, brightness = 0.6 } else nil })
		end
	elseif r < 0.8 or pit then
		-- A bunch growing out of the wall and turning up to the dark.
		local x, y, z = spot(f, a, 4.6 + r * 2, 0)
		put(out, f, "MossMound", "Ball", a, 4.4 + r * 2, 0.1, 3.2, 2, 1.1, "#3f5a34", "Grass", {})
		mushroom(out, x, y, z, outOf(f, 0.8, 0), 3.4, 2.7, hue, "mid", false, if seed % 2 == 0 then 11 else nil)
		mushroom(out, x, y, z, outOf(f, 0.55, 0.75), 2.4, 1.6, hue, "small")
		mushroom(out, x, y, z, outOf(f, 0.65, -0.7), 2.1, 1.4, capOf(hash(seed, 9, 2)), "small")
		mushroom(out, x, y - 0.4, z, outOf(f, 0.1, -0.15), 1.4, 1.1, hue, "small", true)
	else
		-- What the last explorers left: a lantern gone dark on a crate, a net, jars of samples.
		Cata.crate(out, f, a, 0, 1.5, 2, 0.2)
		for k = 0, 2 do
			local jx = a - 0.6 + k * 0.6
			local jh = 0.7 + 0.2 * (k % 2)
			put(out, f, "SampleJar", "Cylinder", jx, 2 + jh / 2, 1.5 + (k % 2) * 0.3, jh, 0.5, 0.5, "#cfeee2", "Glass", { rz = HALF_PI, t = 0.5 })
			put(out, f, "Sample", "Ball", jx, 2.3, 1.5 + (k % 2) * 0.3, 0.3, 0.3, 0.3, CAPS[k + 1].glow, "Neon", {})
			put(out, f, "SampleCork", "Cylinder", jx, 2 + jh + 0.06, 1.5 + (k % 2) * 0.3, 0.16, 0.36, 0.36, "#8a6a42", "Wood", { rz = HALF_PI, fine = true })
		end
		put(out, f, "NetPole", "Cylinder", a + 1.9, 2.8, 0.6, 5.6, 0.18, 0.18, "#6a4a2c", "Wood", { rz = HALF_PI, rx = 0 })
		put(out, f, "NetHoop", "Cylinder", a + 1.9, 6.1, 0.6, 0.12, 1.5, 1.5, IRON, "Metal", { ry = HALF_PI })
		put(out, f, "NetMesh", "Cylinder", a + 1.9, 6.1, 0.6, 0.14, 1.3, 1.3, "#cfc8b0", "Fabric", { ry = HALF_PI, t = 0.4 })
	end
end

-- Roots hanging from the ceiling near the walls, a glowing bulb at the end of each.
function Fungal.ceiling(out: { Piece }, th: any, rm: any, seed: number, H: number, Y: number, full: number)
	local w, d = rm.x1 - rm.x0, rm.z1 - rm.z0
	local n = math.clamp(math.floor((w + d) / 16 * full), 2, 6)
	for k = 1, n do
		local side = k % 4
		local t = 0.12 + 0.76 * hash(seed, k, 41)
		local inn = 1.8 + hash(seed, k, 42) * 1.4
		local x = if side == 0 then rm.x0 + inn elseif side == 1 then rm.x1 - inn else rm.x0 + t * w
		local z = if side == 2 then rm.z0 + inn elseif side == 3 then rm.z1 - inn else rm.z0 + t * d
		local f = frame(x, Y + H, z, hash(seed, k, 43) * 6)
		local hue = capOf(hash(seed, k, 44))
		put(out, f, "RootKnot", "Ball", 0, 0, 0, 2, 1, 1.7, shade(ROOT, 0.9), "Wood", {})
		for q = 0, 2 do
			local len = 1.8 + 2 * hash(seed, k * 5 + q, 45)
			local a, l = (q - 1) * 0.55, (q % 2) * 0.4
			put(out, f, "HangRoot", "Cylinder", a, -len / 2, l, len, 0.13, 0.13, shade(ROOT, 1.1), "Wood", { rz = HALF_PI, fine = q == 2 })
			put(out, f, "RootBulb", "Ball", a, -len - 0.1, l, 0.34, 0.5, 0.34, hue.glow, "Neon", { t = 0.1, fine = q == 2 })
		end
	end
	-- Spores drifting slowly through the whole room.
	put(out, frame((rm.x0 + rm.x1) / 2, Y + 6, (rm.z0 + rm.z1) / 2, 0), "Spores", "Block", 0, 0, 0, w - 4, 10, d - 4, "#a8ffe4", "SmoothPlastic", { t = 1, fx = "spores" })
end

function Fungal.corner(out: { Piece }, th: any, x: number, y: number, z: number, ix: number, iz: number, r: number, seed: number, tight: boolean)
	local hue = capOf(hash(seed, 1, 51))
	if tight then
		family(out, x - ix * 1.6, y, z - iz * 1.6, 3, 2.2, hue, seed, 2, "mid", 11)
	elseif r < 0.7 then
		-- A giant, leaning out over the room.
		family(out, x - ix * 0.4, y, z - iz * 0.4, 7 + 2.6 * r, 5.4 + 1.6 * r, hue, seed, 4, "giant", 15, ypr(math.atan2(ix, iz), 0.1, 0))
	else
		-- A fallen log, hollow, mushrooms along its back.
		local f = frame(x, y, z, math.atan2(ix, iz))
		put(out, f, "Log", "Cylinder", 0, 0.95, 0, 5, 1.9, 1.9, "#5a4630", "Wood", { solid = true })
		for _, e in { -1, 1 } do
			put(out, f, "LogEnd", "Cylinder", e * 2.46, 0.95, 0, 0.12, 1.5, 1.5, "#a88a5c", "Wood", {})
			put(out, f, "LogHollow", "Cylinder", e * 2.5, 0.95, 0, 0.1, 0.9, 0.9, "#17110b", "SmoothPlastic", {})
		end
		put(out, f, "LogMoss", "Ball", 0.5, 1.6, 0, 3, 0.9, 1.7, "#3f5a34", "Grass", {})
		for k = 0, 3 do
			local wx, wy, wz = spot(f, -1.7 + k * 1.1, 1.8, (k % 2 - 0.5) * 0.5)
			mushroom(out, wx, wy, wz, ypr(k * 1.9, 0.2, 0), 1 + 0.9 * hash(seed, k, 8), 0.9 + 0.6 * hash(seed, k, 9), hue, if k == 1 then "mid" else "small", k == 3, if k == 1 then 11 else nil)
		end
	end
end

-- The mire under the bridges: dark bog, pools glowing in it, mushrooms standing in the wet.
function Fungal.pit(out: { Piece }, th: any, x0: number, x1: number, z0: number, z1: number, seed: number, floorY: number, keep: any)
	local w, d = x1 - x0, z1 - z0
	put(out, frame(0, 0, 0, 0), "Mire", "Block", (x0 + x1) / 2, floorY + 0.6, (z0 + z1) / 2, w, 1.2, d, "#26392c", "SmoothPlastic", { t = 0.08 })
	local n = math.clamp(math.floor(w * d / 150), 4, 8)
	for k = 1, n do
		local px, pz = x0 + 3 + ((k * 0.7549 + hash(seed, 1, 1)) % 1) * (w - 6), z0 + 3 + ((k * 0.5698 + hash(seed, 2, 1)) % 1) * (d - 6)
		local hue = capOf(hash(seed, k, 4))
		if not keep(px, pz, 1.2) then
			continue
		end
		if k % 3 == 0 then
			local s = 2.4 + 1.6 * hash(seed, k, 5)
			put(out, frame(px, floorY + 1.22, pz, hash(seed, k, 6) * 3), "GlowPool", "Cylinder", 0, 0, 0, 0.06, s * 1.5, s, hue.c, "Neon", { rz = HALF_PI, t = 0.6, light = { colour = hue.glow, range = 14, brightness = 0.6 } })
		else
			family(out, px, floorY + 1, pz, 3 + 1.6 * hash(seed, k, 7), 2.8 + 1.3 * hash(seed, k, 8), hue, seed + k * 11, 2, "mid", if k % 3 == 1 then 15 else nil)
		end
	end
end

-- A bridge of planks: cross boards on the slab, root rails along it, giant mushrooms holding it up.
function Fungal.walk(out: { Piece }, th: any, f: Frame, len: number, W: number, pitY: number, L: number, joined: boolean)
	for _, e in { -1, 1 } do
		put(out, f, "RootRail", "Cylinder", e * (W / 2 - 0.15), 0.02, 0, L - 0.2, 0.42, 0.42, ROOT, "Wood", { ry = HALF_PI })
		put(out, f, "RootRail", "Cylinder", e * (W / 2 - 0.3), -0.95, 0, L - 0.6, 0.6, 0.6, shade(ROOT, 0.85), "Wood", { ry = HALF_PI, fine = true })
	end
	local nb = math.max(1, math.floor(L / 2.4))
	for k = 0, nb - 1 do
		put(out, f, "PlankGap", "Block", 0, 0.008, -L / 2 + (k + 0.5) * L / nb, W - 0.8, 0.016, 0.1, "#2e2317", "SmoothPlastic", { fine = true })
	end
	local np = math.max(1, math.floor(len / 9))
	for k = if joined then 1 else 0, np do
		local l = -len / 2 + k * len / np
		local x, _, z = spot(f, 0, 0, l)
		local hue = CAPS[k % 2 + 1]
		-- (Its cap comes up under the slab: 1.2 thick, its bottom at -1.2.)
		mushroom(out, x, f.y + pitY, z, ypr(k, 0, 0), -pitY - 2.3, 4.6, hue, "mid", false, if k == 1 then 13 else nil)
	end
end

-- A stepping stone: a mushroom's cap for its top, on its stalk.
function Fungal.stone(out: { Piece }, th: any, f: Frame, w: number, pitY: number, seed: number)
	local hue = CAPS[seed % 3 + 1]
	put(out, f, "StoneCap", "Ball", 0, -0.95, 0, w * 1.34, 1.8, w * 1.34, hue.c, "SmoothPlastic", {})
	put(out, f, "StoneRim", "Cylinder", 0, -1.2, 0, 0.3, w * 1.3, w * 1.3, hue.edge, "SmoothPlastic", { rz = HALF_PI, fine = true })
	put(out, f, "StoneGills", "Cylinder", 0, -1.42, 0, 0.12, w * 1.05, w * 1.05, hue.glow, "Neon", { rz = HALF_PI, t = 0.2 })
end

-- ---------------------------------------------------------------------------------------------
-- The Clockwork Vaults: brass and dark iron, gears turning in the walls, over the floors and down
-- in the pits, pipes with gauges and valve wheels, boilers breathing steam, clocks telling a time
-- of their own.

local BRASS, BRASS_PALE, BRASS_DARK = "#b98a3e", "#e0b863", "#7d5a28"
local COPPER, STEEL, SOOT = "#b9794f", "#7d7a74", "#211c17"
-- Each gear's metal: its teeth and spokes, its body.
local METALS = {
	{ c = BRASS, body = BRASS_DARK },
	{ c = "#8b8780", body = "#4e4a45" },
	{ c = COPPER, body = "#6e3f26" },
}
local MODULE = 0.52 -- studs of radius per pair of teeth: gears cut alike mesh

local function gearR(teeth: number): number
	return teeth * MODULE / 2
end

-- A gear lying across m's upright (its axle), centred on (x, y, z), `thick` through. `at` is where
-- one of its teeth points (radians from m's x, turning from x toward -z), `rate` how fast it turns
-- (radians a second; client/Depths turns the pieces with a `spin`). Its teeth are bars right across
-- it, so an even number of them.
local function gear(out: { Piece }, x: number, y: number, z: number, m: Mat, teeth: number, at: number, rate: number, thick: number, metal: any, o: any?)
	local R = gearR(teeth)
	local fine = o and o.fine
	local up = mul(m, ypr(0, 0, HALF_PI))
	local spin = if rate ~= 0 then { x = x, y = y, z = z, ax = m[2], ay = m[5], az = m[8], rate = rate } else nil
	local function disc(n: string, ly: number, tall: number, wide: number, c: string, mat: string)
		local p = putIn(out, x, y, z, m, n, "Cylinder", 0, ly, 0, tall, wide, wide, c, mat, { fine = fine })
		p.r = up
	end
	local n = teeth / 2
	local wide = R * math.pi / teeth * 0.92
	for k = 0, n - 1 do
		-- (Each bar a hair thinner than the last, so no two faces fight.)
		putIn(out, x, y, z, m, "GearTooth", "Block", 0, 0, 0, R * 2 + 0.36, thick * (0.8 - 0.012 * k), wide, metal.c, "Metal", { spin = spin, fine = fine }, at + k * math.pi / n)
	end
	disc("GearBody", 0, thick, R * 1.72, metal.c, "Metal")
	if teeth >= 14 then
		-- Its face cut back between a rim and spokes.
		disc("GearWell", 0, thick + 0.04, R * 1.4, shade(metal.body, 0.6), "Metal")
		local spokes = if teeth >= 20 then 3 else 2
		for k = 0, spokes - 1 do
			putIn(out, x, y, z, m, "GearSpoke", "Block", 0, 0, 0, R * 1.42, thick + 0.12 + 0.02 * k, R * 0.17, metal.c, "Metal", { spin = spin, fine = fine }, at + k * math.pi / spokes)
		end
	end
	fine = fine or teeth < 12
	disc("GearHub", 0, thick + 0.3, R * (if teeth >= 14 then 0.44 else 0.7), metal.body, "Metal")
	putIn(out, x, y, z, m, "GearNut", "Block", 0, 0, 0, R * 0.2 + 0.14, thick + 0.5, R * 0.2 + 0.14, BRASS_PALE, "Metal", { spin = spin, fine = true }, at)
end

-- A second gear meshed with the first, `dir` round from it: where its middle is, where its teeth
-- point and how fast it turns.
local function meshed(m: Mat, x: number, y: number, z: number, teeth: number, at: number, rate: number, teeth2: number, dir: number): (number, number, number, number, number)
	local d = gearR(teeth) + gearR(teeth2) + 0.02
	local lx, lz = math.cos(dir) * d, -math.sin(dir) * d
	local u = ((dir - at) / (2 * math.pi / teeth)) % 1
	return x + m[1] * lx + m[3] * lz, y + m[4] * lx + m[6] * lz, z + m[7] * lx + m[9] * lz, dir + math.pi - (0.5 - u) * 2 * math.pi / teeth2, -rate * teeth / teeth2
end

-- Steam breathing out of a spot.
local function steam(out: { Piece }, f: Frame, a: number, y: number, l: number)
	put(out, f, "Steam", "Block", a, y, l, 0.4, 0.2, 0.4, "#e8e2d6", "SmoothPlastic", { t = 1, fx = "steam" })
end

-- A pressure gauge on the wall: a brass case, a pale dial with its red mark, a needle.
local function gauge(out: { Piece }, f: Frame, a: number, y: number, l: number, w: number, turn: number)
	put(out, f, "GaugeCase", "Cylinder", a, y, l, 0.4, w, w, BRASS, "Metal", { ry = HALF_PI })
	put(out, f, "GaugeDial", "Cylinder", a, y, l + 0.19, 0.06, w * 0.8, w * 0.8, "#efe6cf", "SmoothPlastic", { ry = HALF_PI })
	put(out, f, "GaugeMark", "Block", a + w * 0.24, y + w * 0.16, l + 0.225, w * 0.08, w * 0.2, 0.02, "#c23a2a", "SmoothPlastic", { rz = -0.95, fine = true })
	put(out, f, "GaugeNeedle", "Block", a + math.sin(turn) * w * 0.12, y + math.cos(turn) * w * 0.12, l + 0.235, w * 0.06, w * 0.38, 0.03, "#1c1814", "SmoothPlastic", { rz = -turn })
	put(out, f, "GaugePin", "Cylinder", a, y, l + 0.24, 0.08, w * 0.13, w * 0.13, BRASS_DARK, "Metal", { ry = HALF_PI, fine = true })
end

-- A valve wheel facing out of the wall.
local function valve(out: { Piece }, f: Frame, a: number, y: number, l: number, w: number)
	put(out, f, "ValveStem", "Cylinder", a, y, l - 0.2, 0.7, 0.2, 0.2, STEEL, "Metal", { ry = HALF_PI })
	put(out, f, "ValveRim", "Cylinder", a, y, l + 0.1, 0.2, w, w, "#a8362a", "Metal", { ry = HALF_PI })
	put(out, f, "ValveWell", "Cylinder", a, y, l + 0.1, 0.22, w * 0.74, w * 0.74, SOOT, "Metal", { ry = HALF_PI })
	for k = 0, 1 do
		put(out, f, "ValveSpoke", "Block", a, y, l + 0.1, w * 0.9, w * 0.12, 0.26 + 0.01 * k, "#c2483a", "Metal", { rz = k * HALF_PI + 0.5 })
	end
	put(out, f, "ValveCap", "Ball", a, y, l + 0.14, 0.3, 0.3, 0.26, BRASS_PALE, "Metal", { fine = true })
end

-- A boiler standing on the floor: a banded copper drum on iron feet, a dome, a fire behind its door.
local function boiler(out: { Piece }, f: Frame, a: number, l: number, w: number, h: number, light: number)
	put(out, f, "BoilerBase", "Cylinder", a, 0.35, l, 0.7, w * 1.1, w * 1.1, SOOT, "Metal", { rz = HALF_PI })
	put(out, f, "Boiler", "Cylinder", a, 0.7 + h / 2, l, h, w, w, COPPER, "Metal", { rz = HALF_PI, solid = true })
	put(out, f, "BoilerDome", "Ball", a, 0.7 + h, l, w * 0.98, w * 0.7, w * 0.98, shade(COPPER, 1.14), "Metal", {})
	for k = 0, 2 do
		put(out, f, "BoilerBand", "Cylinder", a, 0.95 + k * (h - 0.5) / 2, l, 0.24, w * 1.05, w * 1.05, BRASS, "Metal", { rz = HALF_PI, fine = k == 1 })
	end
	-- The fire door, a grate glowing.
	local face = l + w / 2
	put(out, f, "FireDoor", "Block", a, 1.75, face - 0.08, w * 0.5, 1.3, 0.36, SOOT, "Metal", {})
	put(out, f, "FireGlow", "Block", a, 1.75, face + 0.06, w * 0.38, 0.95, 0.12, "#ff8a2e", "Neon", { t = 0.1, light = { colour = "#ff9a4a", range = light, brightness = 0.9 } })
	for k = -1, 1 do
		put(out, f, "FireBar", "Block", a + k * w * 0.11, 1.75, face + 0.13, 0.1, 1, 0.08, SOOT, "Metal", { fine = k ~= 0 })
	end
	gauge(out, f, a, 0.7 + h * 0.72, face - 0.06, w * 0.34, 0.6)
	put(out, f, "BoilerStack", "Cylinder", a, 0.7 + h + w * 0.35 + 0.7, l, 1.6, w * 0.26, w * 0.26, BRASS_DARK, "Metal", { rz = HALF_PI })
	put(out, f, "BoilerStackLip", "Cylinder", a, 0.7 + h + w * 0.35 + 1.5, l, 0.2, w * 0.36, w * 0.36, BRASS, "Metal", { rz = HALF_PI })
	steam(out, f, a, 0.7 + h + w * 0.35 + 1.7, l)
end

local Clockwork: { [string]: any } = { level = 3, deck = "#6d6256", deckM = "DiamondPlate", beam = "#3d342b", beamM = "Metal", fill = 1.2 }

-- A lamp: a glass globe caged in brass on a curling pipe.
function Clockwork.sconce(out: { Piece }, f: Frame, a: number, y: number)
	put(out, f, "LampPlate", "Cylinder", a, y - 0.7, 0.1, 0.2, 1.1, 1.1, BRASS_DARK, "Metal", { ry = HALF_PI, fine = true })
	put(out, f, "LampPipe", "Cylinder", a, y - 0.7, 0.6, 1.1, 0.26, 0.26, BRASS, "Metal", { ry = HALF_PI })
	put(out, f, "LampElbow", "Ball", a, y - 0.7, 1.15, 0.4, 0.4, 0.4, BRASS, "Metal", { fine = true })
	put(out, f, "LampCup", "Cylinder", a, y - 0.4, 1.15, 0.4, 0.8, 0.8, BRASS, "Metal", { rz = HALF_PI })
	put(out, f, "LampGlobe", "Ball", a, y + 0.2, 1.15, 1.1, 1.2, 1.1, "#ffe2a8", "Glass", { t = 0.45 })
	put(out, f, "LampCore", "Ball", a, y + 0.15, 1.15, 0.5, 0.66, 0.5, "#ffca70", "Neon", { light = { colour = "#ffd08a", range = 15, brightness = 0.95 } })
	for k = 0, 1 do
		put(out, f, "LampCage", "Block", a, y + 0.2, 1.15, 1.16, 1.26, 0.07, BRASS_DARK, "Metal", { ry = k * HALF_PI + 0.78, t = 0.72, fine = true })
	end
	put(out, f, "LampCap", "Cylinder", a, y + 0.8, 1.15, 0.16, 0.6, 0.6, BRASS, "Metal", { rz = HALF_PI })
	put(out, f, "LampTip", "Ball", a, y + 0.94, 1.15, 0.24, 0.3, 0.24, BRASS_PALE, "Metal", { fine = true })
end

-- Two pipes up an iron channel in place of a dressed pilaster, collars where they join.
function Clockwork.pilaster(out: { Piece }, th: any, f: Frame, a: number, foot: number, top: number, r: number)
	put(out, f, "Pilaster", "Block", a, (foot + top) / 2, 0.2, 2.2, top - foot, 0.4, th.trim, "Metal", { solid = true })
	local seed = math.floor(r * 9973)
	for q = 0, 1 do
		local pa, w = a - 0.45 + q * 1.05, if q == 0 then 0.85 else 0.55
		put(out, f, "Pipe", "Cylinder", pa, (foot + top) / 2, 0.75, top - foot, w, w, if q == 0 then COPPER else BRASS, "Metal", { rz = HALF_PI, fine = q == 1 })
		for k = 0, 2 do
			put(out, f, "PipeCollar", "Cylinder", pa, foot + 0.5 + k * (top - foot - 1) / 2 + q * (if k == 1 then 1.3 else 0), 0.75, 0.42, w + 0.36, w + 0.36, if q == 0 then BRASS else STEEL, "Metal", { rz = HALF_PI, fine = q == 1 or k == 1 })
		end
	end
	if r < 0.45 then
		valve(out, f, a - 0.45, 4.4 + r * 2, 1.4, 1.5)
	elseif r < 0.7 then
		gauge(out, f, a - 0.45, 5.4, 1.25, 1.3, (hash(seed, 1, 2) - 0.5) * 3)
	end
end

function Clockwork.wall(out: { Piece }, th: any, f: Frame, a: number, r: number, pit: boolean, seed: number, quiet: boolean, lamp: number)
	-- Riveted plate along the wall, a brass band over it.
	local y0 = if pit then 0.4 else 0
	put(out, f, "WallPlate", "Block", a, y0 + 1.6, 0.1, 8.6, 3.2, 0.2, shade(th.trim, 0.95 + 0.14 * hash(seed, 1, 1)), "Metal", {})
	put(out, f, "WallBand", "Block", a, y0 + 3.3, 0.16, 8.7, 0.28, 0.32, BRASS_DARK, "Metal", { fine = quiet })
	for k = 0, if quiet then 1 else 5 do
		put(out, f, "Rivet", "Ball", a - 3.9 + (k % 3) * 3.9, y0 + (if quiet then 1.6 elseif k < 3 then 0.4 else 2.8), 0.2, 0.26, 0.26, 0.16, BRASS, "Metal", { fine = true })
	end
	if quiet then
		return
	end
	local face = outOf(f, 0, 0)
	if r < 0.4 then
		-- A train of gears: a great one, and two it drives, turning on an iron back.
		local metal = 1 + seed % 3
		local rate = 0.35 * (if seed % 2 == 0 then 1 else -1)
		local n = 14
		-- (Its upper gear on the side away from the wall's lamp.)
		local e = if lamp > 0 then -1 else 1
		local x, y, z = spot(f, a - 0.7 * e, if math.abs(lamp) < 1.2 then 5.2 else 6.2, 0.55)
		put(out, f, "GearBack", "Block", a, 7.2, 0.08, 7.4, 8, 0.16, SOOT, "Metal", {})
		put(out, f, "GearBackRim", "Block", a, 11.2, 0.14, 7.7, 0.3, 0.28, BRASS_DARK, "Metal", {})
		gear(out, x, y, z, face, n, 0, rate, 0.55, METALS[metal])
		for k = 0, 1 do
			local up = if k == 0 then 1.05 else -0.6
			local teeth = if k == 0 then 8 else 6
			local x2, y2, z2, at2, r2 = meshed(face, x, y, z, n, 0, rate, teeth, if e > 0 then up else math.pi - up)
			gear(out, x2, y2, z2, face, teeth, at2, r2, 0.5, METALS[(metal + k) % 3 + 1])
		end
	elseif r < 0.62 then
		-- A clock taller than you, its pendulum long stopped, its hands not.
		a -= math.clamp(4.2 - math.abs(lamp), 0, 1.2) * math.sign(lamp)
		local x, y, z = spot(f, a, 8.6, 0.3)
		put(out, f, "ClockRim", "Cylinder", a, 8.6, 0.2, 0.4, 6.4, 6.4, BRASS, "Metal", { ry = HALF_PI })
		put(out, f, "ClockRimInner", "Cylinder", a, 8.6, 0.24, 0.42, 5.7, 5.7, BRASS_DARK, "Metal", { ry = HALF_PI, fine = true })
		put(out, f, "ClockFace", "Cylinder", a, 8.6, 0.27, 0.44, 5.4, 5.4, "#f3e3bb", "SmoothPlastic", { ry = HALF_PI, light = { colour = "#ffdca0", range = 11, brightness = 0.7 } })
		for k = 0, 11 do
			local t = k * math.pi / 6
			local long = k % 3 == 0
			put(out, f, "ClockMark", "Block", a + math.sin(t) * 2.25, 8.6 + math.cos(t) * 2.25, 0.5, if long then 0.28 else 0.14, if long then 0.75 else 0.5, 0.06, "#2a2018", "SmoothPlastic", { rz = -t, fine = not long })
		end
		local at = hash(seed, 3, 3) * 6
		for k = 0, 1 do
			local long = if k == 0 then 2.1 else 1.35
			local t = at + k * 2.3
			put(out, f, "ClockHand", "Block", a + math.sin(t) * long * 0.4, 8.6 + math.cos(t) * long * 0.4, 0.56 + 0.05 * k, 0.2 + 0.08 * k, long, 0.05, "#1c1510", "Metal", { rz = -t, spin = { x = x, y = y, z = z, ax = face[2], ay = face[5], az = face[8], rate = if k == 0 then -0.5 else -0.042 } })
		end
		put(out, f, "ClockBoss", "Cylinder", a, 8.6, 0.6, 0.2, 0.6, 0.6, BRASS_PALE, "Metal", { ry = HALF_PI })
	elseif r < 0.82 or pit then
		-- Pipes along the wall, a valve and gauges to watch them by, a joint that leaks steam.
		for k = 0, 2 do
			local y, w = 6.4 + k * 1.5, 0.75 - 0.14 * k
			put(out, f, "Pipe", "Cylinder", a, y, 0.6, 8.6, w, w, if k == 1 then BRASS else COPPER, "Metal", { fine = k == 2 })
			for q = 0, 1 do
				put(out, f, "PipeCollar", "Cylinder", a + (q - 0.5) * (5.4 - k), y, 0.6, 0.4, w + 0.32, w + 0.32, if k == 1 then STEEL else BRASS, "Metal", { fine = k == 2 })
			end
		end
		put(out, f, "PipeRiser", "Cylinder", a + 1.7, 10.4, 0.6, 2.2, 0.4, 0.4, BRASS, "Metal", { rz = HALF_PI })
		gauge(out, f, a + 1.7, 11.8, 0.75, 1.7, (hash(seed, 1, 2) - 0.5) * 3)
		gauge(out, f, a - 0.4, 10.9, 0.3, 1.2, (hash(seed, 2, 2) - 0.5) * 3)
		valve(out, f, a - 1.2, 6.4, 1.3, 1.7)
		steam(out, f, a + 2.7, 7.9, 0.9)
	else
		-- A boiler against the wall, piped into it.
		boiler(out, f, a, 1.7, 2.8, 4.4, 13)
		put(out, f, "BoilerPipe", "Cylinder", a + 1.9, 3.6, 0.9, 1.4, 0.5, 0.5, BRASS, "Metal", {})
		put(out, f, "BoilerPipe", "Cylinder", a + 2.5, 6.4, 0.9, 6, 0.5, 0.5, BRASS, "Metal", { rz = HALF_PI })
		put(out, f, "BoilerElbow", "Ball", a + 2.5, 3.6, 0.9, 0.66, 0.66, 0.66, BRASS_DARK, "Metal", {})
		put(out, f, "BoilerElbow", "Ball", a + 2.5, 9.4, 0.9, 0.66, 0.66, 0.66, BRASS_DARK, "Metal", {})
		put(out, f, "BoilerPipe", "Cylinder", a + 2.5, 9.4, 0.4, 1, 0.5, 0.5, BRASS, "Metal", { ry = HALF_PI })
	end
end

-- Gears lying flat under the ceiling on their shafts, close in to the walls.
function Clockwork.ceiling(out: { Piece }, th: any, rm: any, seed: number, H: number, Y: number, full: number)
	local w, d = rm.x1 - rm.x0, rm.z1 - rm.z0
	local n = math.clamp(math.floor((w + d) / 24 * full), 1, 3)
	local flat = ypr(0, 0, 0)
	for k = 1, n do
		local side = (k + seed) % 4
		local t = 0.2 + 0.6 * hash(seed, k, 41)
		local inn = 5
		local x = if side == 0 then rm.x0 + inn elseif side == 1 then rm.x1 - inn else rm.x0 + t * w
		local z = if side == 2 then rm.z0 + inn elseif side == 3 then rm.z1 - inn else rm.z0 + t * d
		local f = frame(x, Y, z, 0)
		local rate = 0.3 * (if k % 2 == 0 then 1 else -1)
		put(out, f, "CeilingShaft", "Cylinder", 0, H - 1.1, 0, 2.4, 0.5, 0.5, STEEL, "Metal", { rz = HALF_PI, fine = k > 1 or full < 0.6 })
		put(out, f, "CeilingBoss", "Cylinder", 0, H - 0.2, 0, 0.4, 1.8, 1.8, BRASS_DARK, "Metal", { rz = HALF_PI, fine = k > 1 or full < 0.6 })
		gear(out, x, Y + H - 2, z, flat, 14, 0, rate, 0.5, METALS[(seed + k) % 3 + 1], { fine = k > 1 or full < 0.6 })
	end
end

function Clockwork.corner(out: { Piece }, th: any, x: number, y: number, z: number, ix: number, iz: number, r: number, seed: number, tight: boolean)
	local f = frame(x, y, z, math.atan2(ix, iz))
	if tight then
		-- (An urn or a chest stands here: two spare gears leaning right back in the corner.)
		for k = 0, 1 do
			local wx, wy, wz = spot(f, (k - 0.5) * 1.3, gearR(10 - k * 2) + 0.05, -1.7 + k * 0.5)
			gear(out, wx, wy, wz, outOf(f, 0.2, 0), 10 - k * 2, k * 0.3, 0, 0.4, METALS[(seed + k) % 3 + 1], { fine = k == 0 })
		end
	elseif r < 0.5 then
		-- An engine: a flywheel between two iron stands, its piston in a brass cylinder.
		local m = mul(ypr(f.yaw, 0, 0), ypr(HALF_PI, HALF_PI, 0)) -- (its axle across the corner)
		f = frame(x + ix * 1.2, y, z + iz * 1.2, f.yaw)
		put(out, f, "EngineBed", "Block", 0, 0.3, 0, 3.4, 0.6, 5.2, SOOT, "Metal", { solid = true })
		put(out, f, "EngineBedTrim", "Block", 0, 0.62, 0, 3.5, 0.12, 5.3, BRASS_DARK, "Metal", {})
		for _, e in { -1, 1 } do
			for q = -1, 1, 2 do
				put(out, f, "EngineLeg", "Block", e * 0.9, 2.35, -0.3 + q * 0.7, 0.35, 3.7, 0.4, th.trim, "Metal", { rx = -q * 0.36 })
			end
			put(out, f, "EngineBearing", "Cylinder", e * 0.9, 4.1, -0.3, 0.5, 0.95, 0.95, BRASS, "Metal", {})
		end
		put(out, f, "EngineAxle", "Cylinder", 0, 4.1, -0.3, 2.7, 0.4, 0.4, STEEL, "Metal", {})
		local wx, wy, wz = spot(f, 0, 4.1, -0.3)
		gear(out, wx, wy, wz, m, 14, 0, 0.9, 0.6, METALS[1])
		put(out, f, "EngineCylinder", "Cylinder", 1.35, 1.5, 1.7, 2, 1.1, 1.1, COPPER, "Metal", { ry = HALF_PI })
		for _, e in { -1, 1 } do
			put(out, f, "EngineCylinderEnd", "Cylinder", 1.35, 1.5, 1.7 + e, 0.24, 1.4, 1.4, BRASS, "Metal", { ry = HALF_PI })
		end
		put(out, f, "EngineRod", "Cylinder", 1.35, 2.6, 0.3, 3, 0.22, 0.22, STEEL, "Metal", { ry = HALF_PI, rz = 0.72 })
		put(out, f, "EngineFoot", "Block", 1.35, 0.8, 1.7, 0.7, 0.5, 1.4, SOOT, "Metal", {})
		steam(out, f, 1.35, 2.2, 2.5)
	elseif r < 0.8 then
		boiler(out, f, 0, -0.6, 3.2, 4.8, 14)
	else
		-- Spare parts: a crate of small gears, a big one leaning on it, a coil of pipe.
		Cata.crate(out, f, 0, 0, -0.4, 2.6, 0.2)
		for k = 0, 2 do
			local wx, wy, wz = spot(f, -0.6 + k * 0.6, 2.7 + 0.12 * k, -0.4 + (k % 2) * 0.4)
			gear(out, wx, wy, wz, ypr(k * 1.3, 0.3 + 0.2 * k, 0), 6, k, 0, 0.3, METALS[k + 1])
		end
		local wx, wy, wz = spot(f, 0.6, gearR(14) + 0.1, 1.5)
		gear(out, wx, wy, wz, outOf(f, 0.24, 0), 14, 0.1, 0, 0.45, METALS[2])
		put(out, f, "SparePipe", "Cylinder", -2.2, 0.4, 0.2, 3.6, 0.6, 0.6, COPPER, "Metal", { ry = 1.2 })
		put(out, f, "SparePipe", "Cylinder", -2.7, 0.35, 0.4, 3, 0.5, 0.5, BRASS, "Metal", { ry = 1.35 })
	end
end

-- The works under the bridges: great gears turning flat in the dark, lamps burning low among them.
function Clockwork.pit(out: { Piece }, th: any, x0: number, x1: number, z0: number, z1: number, seed: number, floorY: number, keep: any)
	local w, d = x1 - x0, z1 - z0
	put(out, frame(0, 0, 0, 0), "PitOil", "Block", (x0 + x1) / 2, floorY + 0.05, (z0 + z1) / 2, w, 0.1, d, "#15110d", "SmoothPlastic", {})
	local flat = ypr(0, 0, 0)
	-- Trains of them: each drives the next, wandering across the pit at one height.
	-- (Wherever a wheel fits between the landings, the bridge's columns and the walls.)
	local laid: { { number } } = {}
	local function fits(px: number, pz: number, R: number): boolean
		if px < x0 + R or px > x1 - R or pz < z0 + R or pz > z1 - R or not keep(px, pz, R, true) then
			return false
		end
		for _, g in laid do
			if (g[1] - px) ^ 2 + (g[2] - pz) ^ 2 < (g[3] + R + 0.4) ^ 2 then
				return false
			end
		end
		return true
	end
	local n = 0
	for k = 1, 24 do
		local teeth = if k <= 10 then 18 elseif k <= 17 then 14 else 10
		local R = gearR(teeth) + 0.25
		local px, pz = x0 + ((k * 0.7549 + hash(seed, 1, 1)) % 1) * w, z0 + ((k * 0.5698 + hash(seed, 2, 1)) % 1) * d
		if n >= 4 or not fits(px, pz, R) then
			continue
		end
		n += 1
		table.insert(laid, { px, pz, R })
		local y = floorY + 1.2 + (n % 3) * 0.9
		local rate = 0.22 * (if n % 2 == 0 then 1 else -1)
		put(out, frame(px, floorY, pz, 0), "PitShaft", "Cylinder", 0, (y - floorY) / 2, 0, y - floorY, 1.2, 1.2, STEEL, "Metal", { rz = HALF_PI })
		gear(out, px, y, pz, flat, teeth, 0, rate, 0.8, METALS[(n + seed) % 3 + 1])
		-- One it drives, wherever round it there's room.
		for q = 0, 7 do
			local small = 10
			local dir = q * math.pi / 4 + hash(seed, k, 6)
			local qx, qy, qz, at, r2 = meshed(flat, px, y, pz, teeth, 0, rate, small, dir)
			laid[#laid] = nil
			local ok = fits(qx, qz, gearR(small) + 0.25)
			table.insert(laid, { px, pz, R })
			if ok then
				table.insert(laid, { qx, qz, gearR(small) + 0.25 })
				put(out, frame(qx, floorY, qz, 0), "PitShaft", "Cylinder", 0, (y - floorY) / 2, 0, y - floorY, 0.9, 0.9, STEEL, "Metal", { rz = HALF_PI, fine = true })
				gear(out, qx, qy, qz, flat, small, at, r2, 0.7, METALS[(n + seed + 1) % 3 + 1])
				break
			end
		end
	end
	for k = 0, 1 do
		local px, pz = x0 + (0.25 + 0.5 * k) * w, z0 + (0.3 + 0.4 * hash(seed, k, 9)) * d
		if not keep(px, pz, 1.4, true) then
			continue
		end
		local f = frame(px, floorY, pz, 0)
		put(out, f, "PitLamp", "Ball", 0, 0.9, 0, 1.1, 1.3, 1.1, "#ffb45a", "Neon", { t = 0.1, light = { colour = "#ff9a48", range = 20, brightness = 1 } })
		put(out, f, "PitLampFoot", "Cylinder", 0, 0.25, 0, 0.5, 1.5, 1.5, BRASS_DARK, "Metal", { rz = HALF_PI })
		steam(out, f, 1.5, 0.4, 1.5)
	end
end

-- A bridge of iron plate: brass girders along it, a lattice under it, standing on brass columns.
function Clockwork.walk(out: { Piece }, th: any, f: Frame, len: number, W: number, pitY: number, L: number, joined: boolean)
	for _, e in { -1, 1 } do
		put(out, f, "GirderTop", "Block", e * (W / 2 - 0.15), 0.06, 0, 0.42, 0.2, L - 0.3, BRASS, "Metal", {})
		put(out, f, "GirderFoot", "Block", e * (W / 2 - 0.4), -2.3, 0, 0.5, 0.3, L - 1.4, BRASS_DARK, "Metal", {})
		local nb = math.max(2, math.floor(L / 3.4))
		for k = 0, nb - 1 do
			put(out, f, "GirderBrace", "Block", e * (W / 2 - 0.4), -1.72, -L / 2 + (k + 0.5) * L / nb, 0.2, 0.22, L / nb * 0.98, th.trim, "Metal", { rx = if k % 2 == 0 then 0.42 else -0.42, fine = true })
		end
	end
	local np = math.max(1, math.floor(len / 9))
	for k = if joined then 1 else 0, np do
		local l = -len / 2 + k * len / np
		put(out, f, "Column", "Cylinder", 0, (pitY - 1.2) / 2, l, -pitY - 1.2, 1.7, 1.7, STEEL, "Metal", { rz = HALF_PI })
		put(out, f, "ColumnSleeve", "Cylinder", 0, pitY + 1.6, l, 3.2, 2.6, 2.6, COPPER, "Metal", { rz = HALF_PI })
		put(out, f, "ColumnCollar", "Cylinder", 0, pitY + 3.2, l, 0.4, 3, 3, BRASS, "Metal", { rz = HALF_PI })
		put(out, f, "ColumnHead", "Cylinder", 0, -1.5, l, 0.6, 3, 3, BRASS, "Metal", { rz = HALF_PI })
	end
end

-- A stepping stone: the head of a great piston, a gear round it under its lip.
function Clockwork.stone(out: { Piece }, th: any, f: Frame, w: number, pitY: number, seed: number)
	put(out, f, "PistonLip", "Cylinder", 0, -0.75, 0, 0.5, w * 1.36, w * 1.36, BRASS, "Metal", { rz = HALF_PI })
	put(out, f, "PistonRing", "Cylinder", 0, -1.6, 0, 0.35, w * 1.2, w * 1.2, COPPER, "Metal", { rz = HALF_PI, fine = true })
	put(out, f, "PistonSleeve", "Cylinder", 0, pitY + 1.45, 0, 2.9, w * 1.45, w * 1.45, BRASS_DARK, "Metal", { rz = HALF_PI })
end

-- ---------------------------------------------------------------------------------------------
-- The Sunken Temple: pale stone gone green, gold on everything worth carving, water falling down
-- the walls into carved basins, lotus flowers alight on dark pools.

local GOLD, GOLD_PALE, GOLD_DARK = "#d9a93c", "#ffd977", "#94701f"
local JADE, WATER, FOAM, LEAF = "#3f9c86", "#5fc4c0", "#d8f6f0", "#4c7a42"

-- Water coming down a wall: a sheet of it with paler strands, from y1 to y0, foam where it lands.
local function waterfall(out: { Piece }, f: Frame, a: number, l: number, y0: number, y1: number, w: number, seed: number)
	local h = y1 - y0
	put(out, f, "Fall", "Block", a, (y0 + y1) / 2, l, w, h, 0.3, WATER, "SmoothPlastic", { t = 0.35 })
	put(out, f, "FallLip", "Block", a, y1 - 0.2, l + 0.3, w * 0.8, 0.2, 0.3, FOAM, "SmoothPlastic", { t = 1, fx = "fall", drop = h })
	for k = 0, 2 do
		local sw = w * (0.12 + 0.1 * hash(seed, k, 1))
		put(out, f, "FallStrand", "Block", a + (k - 1) * w * 0.32, (y0 + y1) / 2, l + 0.13 + 0.02 * k, sw, h, 0.12, FOAM, "SmoothPlastic", { t = 0.45, fine = k ~= 1 })
	end
	for k = 0, 2 do
		put(out, f, "FallFoam", "Ball", a + (k - 1) * w * 0.36, y0 + 0.05, l + 0.25, w * 0.5, 0.5 + 0.2 * hash(seed, k, 2), 1.1, FOAM, "SmoothPlastic", { t = 0.35, fine = k == 1 })
	end
end

-- A sun of beaten gold, flat on the wall: rays long and short round a disc with a jewel in it.
local function sunDisc(out: { Piece }, f: Frame, a: number, y: number, R: number, gem: string, light: number?)
	for k = 0, 11 do
		local t = k * math.pi / 6
		local long = k % 2 == 0
		local r0, r1 = R * 0.62, if long then R * 1.18 else R * 0.96
		local p = put(out, f, "SunRay", "Wedge", a + math.cos(t) * (r0 + r1) / 2, y + math.sin(t) * (r0 + r1) / 2, 0.2, 0.24, r1 - r0, if long then R * 0.36 else R * 0.28, if long then GOLD else GOLD_DARK, "Metal", { fine = not long })
		p.r = mul(ypr(f.yaw, 0, t - HALF_PI), ypr(HALF_PI, 0, 0))
	end
	put(out, f, "SunDisc", "Cylinder", a, y, 0.22, 0.44, R * 1.4, R * 1.4, GOLD, "Metal", { ry = HALF_PI })
	put(out, f, "SunRing", "Cylinder", a, y, 0.26, 0.46, R * 1.12, R * 1.12, GOLD_DARK, "Metal", { ry = HALF_PI })
	put(out, f, "SunFace", "Cylinder", a, y, 0.3, 0.48, R * 0.94, R * 0.94, GOLD_PALE, "Metal", { ry = HALF_PI })
	for k = 0, 7 do
		local t = (k + 0.5) * math.pi / 4
		put(out, f, "SunStud", "Ball", a + math.cos(t) * R * 0.63, y + math.sin(t) * R * 0.63, 0.46, R * 0.11, R * 0.11, 0.14, GOLD_PALE, "Metal", { fine = true })
	end
	put(out, f, "SunGem", "Ball", a, y, 0.5, R * 0.46, R * 0.46, 0.4, gem, "Neon", { t = 0.1, light = if light then { colour = gem, range = light, brightness = 0.33 } else nil })
end

-- A lotus open on the water at (x, y, z), w across, its heart alight.
local function lotus(out: { Piece }, x: number, y: number, z: number, w: number, turn: number, c: string, light: number?)
	local f = frame(x, y, z, turn)
	put(out, f, "LilyPad", "Cylinder", w * 0.2, 0.03, w * 0.15, 0.08, w * 1.7, w * 1.6, LEAF, "SmoothPlastic", { rz = HALF_PI })
	for ring = 0, 1 do
		local n = if ring == 0 then 5 else 4
		for k = 0, n - 1 do
			local a = k * math.pi * 2 / n + ring * 0.5
			local r = w * (if ring == 0 then 0.32 else 0.18)
			local p = put(out, f, "LotusPetal", "Ball", math.sin(a) * r, w * (0.16 + 0.12 * ring), math.cos(a) * r, w * 0.26, w * (0.56 - 0.08 * ring), w * 0.12, if ring == 0 then c else shade(c, 1.15), "SmoothPlastic", { fine = ring == 1 })
			p.r = mul(ypr(turn + a, 0, 0), ypr(0, if ring == 0 then 0.95 else 0.5, 0))
		end
	end
	put(out, f, "LotusHeart", "Ball", 0, w * 0.24, 0, w * 0.24, w * 0.24, w * 0.24, "#ffe7a0", "Neon", { light = if light then { colour = "#ffe0a0", range = light, brightness = 0.47 } else nil })
end

-- A keeper of the temple standing against the wall: a robe of pale stone, folded arms, a tall gold
-- headdress, eyes still lit.
local function keeper(out: { Piece }, th: any, f: Frame, a: number, l: number)
	local stone = shade(th.trim, 1.14)
	put(out, f, "KeeperPlinth", "Block", a, 0.6, l, 3.2, 1.2, 2.2, th.trim, th.wallM, { solid = true })
	put(out, f, "KeeperPlinthBand", "Block", a, 1.12, l, 3.3, 0.24, 2.3, GOLD_DARK, "Metal", {})
	put(out, f, "KeeperRobe", "Block", a, 3, l, 1.9, 3.6, 1.2, stone, th.wallM, {})
	for _, e in { -1, 1 } do
		put(out, f, "KeeperRobeFold", "Wedge", a + e * 1.1, 2.6, l, 1.2, 2.8, 0.4, shade(stone, 0.92), th.wallM, { ry = -e * HALF_PI })
		put(out, f, "KeeperShoulder", "Ball", a + e * 1.05, 5.9, l, 1.1, 1, 1.15, GOLD, "Metal", {})
		put(out, f, "KeeperArm", "Cylinder", a + e * 0.62, 4.95, l + 0.62, 1.7, 0.55, 0.55, stone, th.wallM, { rz = e * 0.5 })
		put(out, f, "KeeperCuff", "Cylinder", a + e * 0.2, 4.72, l + 0.66, 0.3, 0.68, 0.68, GOLD, "Metal", { rz = e * 0.5, fine = true })
		put(out, f, "KeeperEye", "Block", a + e * 0.24, 7.05, l + 0.56, 0.24, 0.1, 0.08, "#8dfff0", "Neon", {})
		put(out, f, "KeeperLappet", "Block", a + e * 0.66, 6.5, l + 0.16, 0.34, 1.7, 0.7, JADE, th.wallM, {})
	end
	put(out, f, "KeeperChest", "Block", a, 5.2, l, 2, 1.7, 1.15, stone, th.wallM, {})
	put(out, f, "KeeperCollar", "Cylinder", a, 5.94, l + 0.05, 0.3, 1.7, 1.5, GOLD, "Metal", { rz = HALF_PI })
	put(out, f, "KeeperStaff", "Cylinder", a, 3.7, l + 0.82, 4.9, 0.22, 0.22, GOLD_DARK, "Metal", { rz = HALF_PI })
	put(out, f, "KeeperStaffHead", "Ball", a, 6.05, l + 0.82, 0.5, 0.5, 0.5, "#8dfff0", "Neon", { t = 0.1, light = { colour = "#8dfff0", range = 11, brightness = 0.8 } })
	put(out, f, "KeeperHead", "Block", a, 6.95, l, 1.05, 1.2, 1.05, stone, th.wallM, {})
	put(out, f, "KeeperNose", "Wedge", a, 6.85, l + 0.6, 0.2, 0.4, 0.2, shade(stone, 0.95), th.wallM, { fine = true })
	put(out, f, "KeeperMouth", "Block", a, 6.55, l + 0.53, 0.4, 0.07, 0.04, shade(stone, 0.6), "SmoothPlastic", { fine = true })
	put(out, f, "KeeperCrown", "Block", a, 7.65, l, 1.35, 0.4, 1.25, GOLD, "Metal", {})
	put(out, f, "KeeperCrownTop", "Block", a, 8.3, l - 0.1, 1, 1, 0.8, JADE, th.wallM, {})
	put(out, f, "KeeperCrownDisc", "Cylinder", a, 8.75, l + 0.2, 0.3, 1.1, 1.1, GOLD_PALE, "Metal", { ry = HALF_PI })
end

local Temple: { [string]: any } = { level = 2, deck = "#93a093", deckM = "Limestone", beam = "#66756a", beamM = "Limestone", fill = 0.235, fillRange = 19 }

-- A lamp: a gold shell on the wall, a great pearl glowing in it.
function Temple.sconce(out: { Piece }, f: Frame, a: number, y: number)
	put(out, f, "ShellRoot", "Ball", a, y - 0.75, 0.3, 0.8, 0.6, 0.6, GOLD_DARK, "Metal", { fine = true })
	for k = -2, 2 do
		local t = k * 0.42
		put(out, f, "ShellRib", "Ball", a + math.sin(t) * 0.75, y - 0.6 + math.cos(t) * 0.8, 0.22 + 0.05 * (2 - math.abs(k)), 0.5, 1.7, 0.36, if k % 2 == 0 then GOLD else GOLD_PALE, "Metal", { rz = -t, fine = math.abs(k) == 1 })
	end
	put(out, f, "ShellLip", "Ball", a, y - 0.6, 0.75, 1.5, 0.5, 1.1, GOLD, "Metal", {})
	put(out, f, "Pearl", "Ball", a, y - 0.1, 0.8, 0.78, 0.78, 0.78, "#fff6dc", "Glass", { t = 0.15, light = { colour = "#ffe6c4", range = 9.6, brightness = 0.33 } })
end

-- A half column of drums, gold bands and a lotus capital; ivy down some.
function Temple.pilaster(out: { Piece }, th: any, f: Frame, a: number, foot: number, top: number, r: number)
	put(out, f, "Pilaster", "Block", a, (foot + top) / 2, 0.2, 2.6, top - foot, 0.4, shade(th.trim, 0.86), th.wallM, { solid = true })
	put(out, f, "ColumnShaft", "Cylinder", a, (foot + top) / 2, 0.4, top - foot, 1.8, 1.8, th.trim, th.wallM, { rz = HALF_PI })
	put(out, f, "ColumnBase", "Cylinder", a, foot + 0.5, 0.4, 1, 2.5, 2.5, shade(th.trim, 1.1), th.wallM, { rz = HALF_PI })
	for k = 0, 1 do
		put(out, f, "ColumnBand", "Cylinder", a, foot + 1.2 + k * (top - foot - 3.6), 0.4, 0.34, 2, 2, GOLD, "Metal", { rz = HALF_PI, fine = k == 1 })
	end
	-- The capital: leaves of stone opening under the ceiling.
	put(out, f, "ColumnCapital", "Cylinder", a, top - 0.35, 0.4, 0.7, 2.9, 2.9, shade(th.trim, 1.12), th.wallM, { rz = HALF_PI })
	for k = -1, 1 do
		put(out, f, "CapitalLeaf", "Ball", a + k * 0.85, top - 1.35, 1.15 - math.abs(k) * 0.35, 0.85, 1.7, 0.5, if k == 0 then GOLD else JADE, if k == 0 then "Metal" else th.wallM, { rx = 0.35, rz = -k * 0.25, fine = k ~= 0 })
	end
	if r < 0.5 then
		local seed = math.floor(r * 9973)
		for k = 0, 4 do
			put(out, f, "Ivy", "Ball", a + math.sin(k * 1.7 + r * 6) * 0.7, top - 3 - k * 1.25, 1.2, 0.9 - 0.08 * k, 1.3, 0.35, shade(LEAF, 0.85 + 0.3 * hash(seed, k, 1)), "Grass", { rz = (hash(seed, k, 2) - 0.5) * 1.2, fine = k > 1 })
		end
	end
end

function Temple.wall(out: { Piece }, th: any, f: Frame, a: number, r: number, pit: boolean, seed: number, quiet: boolean, lamp: number)
	-- A frieze along the wall: a gold line over a band of jade, waves cut in it.
	put(out, f, "Frieze", "Block", a, 13.6, 0.1, 8.6, 1, 0.2, JADE, th.wallM, {})
	put(out, f, "FriezeLine", "Block", a, 13, 0.14, 8.7, 0.22, 0.28, GOLD_DARK, "Metal", { fine = true })
	for k = 0, if quiet then -1 else 3 do
		put(out, f, "FriezeWave", "Cylinder", a - 3.2 + k * 2.13, 13.6, 0.16, 0.16, 0.7, 0.7, GOLD, "Metal", { ry = HALF_PI, fine = true })
	end
	if not pit then
		put(out, f, "Moss", "Ball", a + (hash(seed, 1, 38) - 0.5) * 5, 0.3, 0, 3 + 2 * hash(seed, 1, 36), 2 + 3 * hash(seed, 1, 37), 0.36, LEAF, "Grass", { fine = quiet })
	end
	if quiet then
		return
	end
	-- (Clear of the wall's lamp, whatever stands high on the wall.)
	local off = -math.clamp(4 - math.abs(lamp), 0, 1.2) * (if lamp < 0 then -1 else 1)
	if r < 0.36 then
		-- Water pouring from a gold spout into a basin, or on down into the pit.
		a += off
		local top = if math.abs(lamp) < 2.4 then 8.6 else 10.4
		put(out, f, "SpoutNiche", "Block", a, top - 0.1, 0.14, 4, 2, 0.28, shade(th.trim, 1.1), th.wallM, {})
		put(out, f, "SpoutLip", "Block", a, top - 0.2, 0.7, 3.2, 0.5, 1.4, GOLD, "Metal", {})
		for _, e in { -1, 1 } do
			put(out, f, "SpoutScroll", "Cylinder", a + e * 1.75, top - 0.1, 0.65, 0.5, 1, 1, GOLD, "Metal", {})
		end
		put(out, f, "SpoutCrest", "Cylinder", a, top + 0.9, 0.24, 0.4, 2.2, 2.2, GOLD_DARK, "Metal", { ry = HALF_PI })
		put(out, f, "SpoutGem", "Ball", a, top + 1, 0.46, 0.7, 0.7, 0.3, "#8dfff0", "Neon", { t = 0.1 })
		if pit then
			waterfall(out, f, a, 1.3, -3.4, top - 0.2, 2.6, seed)
		else
			waterfall(out, f, a, 1.3, 1, top - 0.2, 2.6, seed)
			put(out, f, "BasinWater", "Block", a, 0.8, 1.35, 4.2, 0.5, 2.2, WATER, "SmoothPlastic", { t = 0.15, light = { colour = "#7ff0e4", range = 9.6, brightness = 0.3 } })
			put(out, f, "BasinBed", "Block", a, 0.3, 1.35, 4.6, 0.6, 2.6, shade(th.trim, 0.9), th.wallM, { solid = true })
			put(out, f, "BasinFront", "Block", a, 0.65, 2.7, 5.2, 1.3, 0.5, shade(th.trim, 1.08), th.wallM, {})
			put(out, f, "BasinGold", "Block", a, 1.23, 2.72, 5.3, 0.2, 0.6, GOLD, "Metal", {})
			for _, e in { -1, 1 } do
				put(out, f, "BasinSide", "Block", a + e * 2.4, 0.65, 1.3, 0.5, 1.3, 2.6, shade(th.trim, 1.08), th.wallM, {})
			end
		end
	elseif r < 0.66 or pit then
		-- A carved panel round a sun of gold.
		a += off
		local y = if math.abs(lamp) < 2.6 then 5.8 else 7.4
		put(out, f, "Panel", "Block", a, y, 0.06, 6.2, 6.6, 0.12, shade(th.wall, 0.82), th.wallM, {})
		for _, e in { -1, 1 } do
			put(out, f, "PanelSide", "Block", a + e * 3.1, y, 0.16, 0.4, 7, 0.32, shade(th.trim, 1.12), th.wallM, {})
			put(out, f, "PanelEnd", "Block", a, y + e * 3.3, 0.16, 6.2, 0.4, 0.32, shade(th.trim, 1.12), th.wallM, {})
		end
		sunDisc(out, f, a, y, 2.1, if seed % 2 == 0 then "#8dfff0" else "#ff9a5a", if seed % 2 == 0 then 8.8 else nil)
		for _, e in { -1, 1 } do
			for _, u in { -1, 1 } do
				put(out, f, "PanelGlyph", "Block", a + e * 2.5, y + u * 2.65, 0.14, 0.6, 0.6, 0.14, GOLD_DARK, "Metal", { rz = math.pi / 4, fine = true })
			end
		end
	else
		keeper(out, th, f, a, 1.3)
	end
end

-- Vines trailing from the ceiling close to the walls.
function Temple.ceiling(out: { Piece }, th: any, rm: any, seed: number, H: number, Y: number, full: number)
	local w, d = rm.x1 - rm.x0, rm.z1 - rm.z0
	local n = math.clamp(math.floor((w + d) / 18 * full), 2, 5)
	for k = 1, n do
		local side = (k + seed) % 4
		local t = 0.14 + 0.72 * hash(seed, k, 41)
		local inn = 1.8 + hash(seed, k, 42) * 1.2
		local x = if side == 0 then rm.x0 + inn elseif side == 1 then rm.x1 - inn else rm.x0 + t * w
		local z = if side == 2 then rm.z0 + inn elseif side == 3 then rm.z1 - inn else rm.z0 + t * d
		local f = frame(x, Y + H, z, hash(seed, k, 43) * 6)
		put(out, f, "VineRoot", "Ball", 0, -0.1, 0, 2.4, 0.9, 1.8, shade(LEAF, 0.8), "Grass", {})
		for q = 0, 2 do
			local len = 2 + 2.6 * hash(seed, k * 5 + q, 45)
			local a, l = (q - 1) * 0.7, (q % 2) * 0.5
			put(out, f, "Vine", "Cylinder", a, -len / 2, l, len, 0.12, 0.12, "#3a5a30", "SmoothPlastic", { rz = HALF_PI, fine = q == 2 })
			for u = 1, 3 do
				put(out, f, "VineLeaf", "Ball", a + (u % 2 - 0.5) * 0.34, -len * u / 3, l, 0.5, 0.6, 0.16, shade(LEAF, 0.95 + 0.1 * u), "SmoothPlastic", { rz = (u % 2 - 0.5) * 1.2, ry = u * 1.3, fine = q == 2 or u > 1 })
			end
		end
	end
end

function Temple.corner(out: { Piece }, th: any, x: number, y: number, z: number, ix: number, iz: number, r: number, seed: number, tight: boolean)
	local f = frame(x, y, z, math.atan2(ix, iz))
	local pale = shade(th.trim, 1.14)
	if tight then
		-- (An urn or a chest stands here: coral grown up in the corner behind it.)
		for k = 0, 4 do
			local a = (k - 2) * 0.34
			put(out, f, "Coral", "Ball", math.sin(a) * 1.5, 1 + 0.5 * math.cos(a) + 0.4 * (k % 2), -1.7, 0.55, 2.4, 0.55, if k % 2 == 0 then "#e08a78" else "#d96f86", "SmoothPlastic", { rz = -a * 1.3, fine = k % 2 == 1 })
		end
		put(out, f, "CoralRock", "Ball", 0, 0.2, -1.7, 2.6, 1.1, 1.6, shade(th.wall, 0.9), "Slate", {})
	elseif r < 0.45 then
		-- A great stone head, sunk to its chin, crowned in gold.
		f = frame(x - ix * 0.9, y, z - iz * 0.9, f.yaw)
		put(out, f, "ColossusBrow", "Block", 0, 4.5, 0.1, 3.7, 0.7, 3.2, shade(pale, 1.04), th.wallM, {})
		put(out, f, "ColossusHead", "Block", 0, 2.4, -0.1, 3.4, 4.8, 3, pale, th.wallM, { solid = true })
		put(out, f, "ColossusNose", "Wedge", 0, 3.1, 1.75, 0.8, 1.9, 0.8, shade(pale, 1.05), th.wallM, { ry = math.pi })
		put(out, f, "ColossusLip", "Block", 0, 1.55, 1.45, 1.7, 0.32, 0.36, shade(pale, 0.92), th.wallM, {})
		put(out, f, "ColossusLip", "Block", 0, 1.15, 1.42, 1.4, 0.32, 0.34, shade(pale, 0.98), th.wallM, {})
		put(out, f, "ColossusCrown", "Block", 0, 5.1, -0.1, 3.9, 0.6, 3.5, GOLD, "Metal", {})
		put(out, f, "ColossusCrownTop", "Block", 0, 5.8, -0.2, 3, 0.9, 2.6, JADE, th.wallM, {})
		put(out, f, "ColossusGem", "Ball", 0, 5.1, 1.7, 0.7, 0.7, 0.4, "#8dfff0", "Neon", { t = 0.1 })
		for _, e in { -1, 1 } do
			put(out, f, "ColossusSocket", "Block", e * 0.95, 3.75, 1.4, 0.95, 0.55, 0.06, shade(pale, 0.45), "SmoothPlastic", {})
			put(out, f, "ColossusEye", "Ball", e * 0.95, 3.75, 1.4, 0.6, 0.34, 0.24, "#8dfff0", "Neon", { t = 0.1, light = if e == 1 then { colour = "#8dfff0", range = 8.8, brightness = 0.33 } else nil })
			put(out, f, "ColossusEar", "Block", e * 1.85, 3, -0.1, 0.4, 1.5, 0.9, shade(pale, 0.95), th.wallM, {})
			put(out, f, "ColossusEarring", "Cylinder", e * 1.95, 2, -0.1, 0.24, 0.8, 0.8, GOLD, "Metal", {})
		end
		put(out, f, "ColossusMoss", "Ball", -1, 5.9, 0.4, 2.2, 1.1, 1.8, LEAF, "Grass", {})
		put(out, f, "ColossusMoss", "Ball", 1.2, 0.2, 1.3, 2.6, 1, 1.4, LEAF, "Grass", { fine = true })
	elseif r < 0.72 then
		-- A column come down: a stump still standing, its drums where they rolled.
		put(out, f, "ColumnStump", "Cylinder", -0.4, 1.5, -0.6, 3, 2.3, 2.3, th.trim, th.wallM, { rz = HALF_PI, solid = true })
		put(out, f, "ColumnBand", "Cylinder", -0.4, 0.9, -0.6, 0.34, 2.5, 2.5, GOLD, "Metal", { rz = HALF_PI })
		put(out, f, "ColumnBreak", "Wedge", -0.4, 3.2, -0.6, 1.5, 0.8, 1.5, shade(th.trim, 1.08), th.wallM, { ry = 0.6 })
		put(out, f, "ColumnDrum", "Cylinder", 1.8, 1.1, 0.7, 1.9, 2.2, 2.2, shade(th.trim, 1.05), th.wallM, { ry = 0.7 })
		put(out, f, "ColumnDrum", "Cylinder", -1.6, 0.9, 1.7, 1.4, 1.8, 1.8, shade(th.trim, 0.95), th.wallM, { ry = -0.5 })
		put(out, f, "DrumMoss", "Ball", 1.8, 2, 0.7, 1.7, 0.7, 1.7, LEAF, "Grass", {})
		for k = 0, 6 do
			put(out, f, "GoldCoin", "Cylinder", 0.2 + (hash(seed, k, 3) - 0.5) * 2.2, 0.05 + 0.03 * (k % 3), 1.7 + (hash(seed, k, 4) - 0.5) * 1.4, 0.08, 0.5, 0.5, GOLD_PALE, "Metal", { rz = HALF_PI + (hash(seed, k, 5) - 0.5) * 0.3, fine = k > 3 })
		end
	else
		-- A round pool with a stone lip, a lotus alight on it.
		put(out, f, "PoolLip", "Cylinder", 0, 0.45, 0, 0.9, 5, 5, shade(th.trim, 1.1), th.wallM, { rz = HALF_PI, solid = true })
		put(out, f, "PoolGold", "Cylinder", 0, 0.86, 0, 0.12, 4.7, 4.7, GOLD, "Metal", { rz = HALF_PI })
		put(out, f, "PoolWater", "Cylinder", 0, 0.9, 0, 0.1, 4.2, 4.2, "#2f8a86", "SmoothPlastic", { rz = HALF_PI })
		lotus(out, x - ix * 0.5, y + 0.95, z - iz * 0.5, 1.7, r * 6, "#ff9ecb", 9.6)
		lotus(out, x + ix * 1.1 + iz * 0.6, y + 0.95, z + iz * 1.1 - ix * 0.6, 0.9, r * 9, "#fff0f6")
	end
end

-- The drowned hall under the bridges: clear green water, broken columns standing in it, lotuses.
function Temple.pit(out: { Piece }, th: any, x0: number, x1: number, z0: number, z1: number, seed: number, floorY: number, keep: any)
	local w, d = x1 - x0, z1 - z0
	local top = 3.6 -- (the water's top over the pit's floor)
	put(out, frame(0, 0, 0, 0), "PoolWater", "Block", (x0 + x1) / 2, floorY + top / 2, (z0 + z1) / 2, w, top, d, "#2c8f8a", "SmoothPlastic", { t = 0.42 })
	put(out, frame(0, 0, 0, 0), "PoolBed", "Block", (x0 + x1) / 2, floorY + 0.05, (z0 + z1) / 2, w, 0.1, d, "#24504a", "Limestone", { fine = true })
	local n = math.clamp(math.floor(w * d / 150), 4, 8)
	for k = 1, n do
		local px, pz = x0 + 3 + ((k * 0.7549 + hash(seed, 1, 1)) % 1) * (w - 6), z0 + 3 + ((k * 0.5698 + hash(seed, 2, 1)) % 1) * (d - 6)
		if not keep(px, pz, 1.3, true) then
			continue
		end
		if k % 3 == 0 then
			-- A column broken off just over the water.
			local f = frame(px, floorY, pz, hash(seed, k, 6) * 3)
			local h = top + 0.5 + 1.1 * hash(seed, k, 7)
			put(out, f, "SunkColumn", "Cylinder", 0, h / 2, 0, h, 2.2, 2.2, th.trim, th.wallM, { rz = HALF_PI, ry = 0 })
			put(out, f, "SunkColumnBand", "Cylinder", 0, h - 0.5, 0, 0.36, 2.4, 2.4, GOLD, "Metal", { rz = HALF_PI })
			put(out, f, "SunkColumnMoss", "Ball", 0.2, h, 0.1, 2, 0.6, 1.8, LEAF, "Grass", {})
		else
			lotus(out, px, floorY + top + 0.02, pz, 1.9 + 0.9 * hash(seed, k, 8), hash(seed, k, 9) * 6, if k % 2 == 0 then "#ff9ecb" else "#fff0f6", if k % 3 == 1 then 10.5 else nil)
		end
	end
	for k = 0, 1 do
		put(out, frame(x0 + (0.28 + 0.44 * k) * w, floorY + 1.2, z0 + (0.35 + 0.3 * hash(seed, k, 11)) * d, 0), "PoolGlow", "Ball", 0, 0, 0, 1.4, 1.4, 1.4, "#8dfff0", "Neon", { t = 0.3, light = { colour = "#6fe8dc", range = 12.8, brightness = 0.43 } })
	end
end

-- A processional bridge: a gold line down each edge, sun tiles set in it, round arches under it.
function Temple.walk(out: { Piece }, th: any, f: Frame, len: number, W: number, pitY: number, L: number, joined: boolean)
	for _, e in { -1, 1 } do
		put(out, f, "BridgeCoping", "Block", e * (W / 2 - 0.2), 0.07, 0, 0.5, 0.2, L - 0.3, shade(th.trim, 1.18), th.wallM, {})
		put(out, f, "BridgeGold", "Block", e * (W / 2 - 0.62), 0.008, 0, 0.18, 0.016, L - 0.6, GOLD, "Metal", {})
		put(out, f, "BridgeCornice", "Block", e * (W / 2 - 0.05), -0.95, 0, 0.3, 0.3, L - 0.4, GOLD_DARK, "Metal", { fine = true })
	end
	local nt = math.max(1, math.floor(L / 5))
	for k = 0, nt - 1 do
		local l = -L / 2 + (k + 0.5) * L / nt
		put(out, f, "SunTile", "Cylinder", 0, 0.012, l, 0.024, 2.2, 2.2, JADE, "Limestone", { rz = HALF_PI })
		put(out, f, "SunTileGold", "Cylinder", 0, 0.024, l, 0.032, 1.1, 1.1, GOLD, "Metal", { rz = HALF_PI, fine = true })
	end
	local np = math.max(1, math.floor(len / 9))
	for k = if joined then 1 else 0, np do
		local l = -len / 2 + k * len / np
		put(out, f, "BridgePier", "Block", 0, (pitY - 1.2) / 2, l, 2.8, -pitY - 1.2, 2, th.trim, th.wallM, {})
		put(out, f, "BridgePierBand", "Block", 0, -2.5, l, 3, 0.34, 2.2, GOLD, "Metal", {})
		for _, e in { -1, 1 } do
			-- (The springing of an arch either way along the bridge.)
			put(out, f, "BridgeArch", "Wedge", 0, -1.85, l + e * 1.7, 2.6, 1.3, 1.4, shade(th.trim, 0.92), th.wallM, { ry = if e > 0 then 0 else math.pi, rz = math.pi, fine = true })
		end
	end
end

-- A stepping stone: a column's head, banded in gold, petals of stone opening under it.
function Temple.stone(out: { Piece }, th: any, f: Frame, w: number, pitY: number, seed: number)
	put(out, f, "StoneCapital", "Cylinder", 0, -0.75, 0, 0.5, w * 1.32, w * 1.32, shade(th.trim, 1.12), th.wallM, { rz = HALF_PI })
	put(out, f, "StoneGold", "Cylinder", 0, -1.2, 0, 0.36, w * 1.24, w * 1.24, GOLD, "Metal", { rz = HALF_PI })
	for k = 0, 5 do
		local a = k * math.pi / 3
		local p = put(out, f, "StonePetal", "Ball", math.sin(a) * w * 0.55, -1.9, math.cos(a) * w * 0.55, w * 0.42, 1.8, 0.5, JADE, th.wallM, { fine = k % 2 == 1 })
		p.r = mul(ypr(f.yaw + a, 0, 0), ypr(0, 0.35, 0))
	end
end

-- ---------------------------------------------------------------------------------------------
-- The Void: what's left of an old observatory adrift among the stars. No ceiling, the walls broken
-- off at head height, stars above, beyond and below; stone lit by star lamps, orreries still turning.
-- (`open`: shared/DepthsLook leaves the ceilings and the walls' tops to the sky; what stops you is
-- still there, unseen. Things adrift by design carry `hover`, for tools/check/assetfit.)

local STAR, STAR_PALE, RUNE, MOON = "#ffe6a8", "#fff8e6", "#a58bff", "#9fd4ff"
local ORB = "#c9a45a" -- the orreries' brass

-- A star: a bright heart and long thin rays.
local function star(out: { Piece }, x: number, y: number, z: number, s: number, c: string, o: any?)
	local f = frame(x, y, z, 0)
	local extra = o or {}
	put(out, f, "StarHeart", "Ball", 0, 0, 0, s, s, s, STAR_PALE, "Neon", { hover = extra.hover, light = if extra.light then { colour = c, range = extra.light, brightness = 0.57 } else nil })
	for k = 0, 2 do
		put(out, f, "StarRay", "Ball", 0, 0, 0, if k == 0 then s * 3.4 else s * 0.3, if k == 1 then s * 3.8 else s * 0.3, if k == 2 then s * 3.4 else s * 0.3, c, "Neon", { t = 0.25, hover = extra.hover, fine = extra.fine })
	end
end

-- A ring lying across m's upright, in straight brass lengths.
local function ring(out: { Piece }, x: number, y: number, z: number, m: Mat, R: number, w: number, c: string, spin: any, hover: boolean?, fine: boolean?)
	local n = 10
	for k = 0, n - 1 do
		local a = k * 2 * math.pi / n
		putIn(out, x, y, z, m, "OrreryRing", "Block", math.sin(a) * R, 0, math.cos(a) * R, 2 * R * math.tan(math.pi / n) + w * 0.4, w, w, c, "Metal", { spin = spin, hover = hover, fine = fine }, a)
	end
end

-- A rock adrift: three rough blocks through each other, turning slowly.
local function adrift(out: { Piece }, x: number, y: number, z: number, s: number, c: string, seed: number, fine: boolean?)
	local rate = (0.06 + 0.1 * hash(seed, 1, 1)) * (if seed % 2 == 0 then 1 else -1)
	local spin = { x = x, y = y, z = z, ax = 0.28, ay = 0.935, az = 0.218, rate = rate }
	for k = 0, 2 do
		local p = put(out, frame(x, y, z, 0), "DriftRock", "Block", 0, 0, 0, s * (1 - 0.14 * k), s * (0.62 + 0.1 * k), s * (0.7 + 0.12 * k), shade(c, 0.85 + 0.14 * k), "Slate", { hover = true, spin = spin, fine = fine or k == 2 })
		p.r = ypr(hash(seed, k, 2) * 6, hash(seed, k, 3) * 2, hash(seed, k, 4) * 2)
	end
end

-- An orrery: a small sun, worlds going round it on their rings.
local function orrery(out: { Piece }, x: number, y: number, z: number, s: number, seed: number, light: number?, hover: boolean?)
	star(out, x, y, z, 0.62 * s, STAR, { light = light, hover = hover })
	local WORLDS = { { c = MOON, w = 0.42 }, { c = "#e08a5a", w = 0.56 }, { c = "#8fd6a0", w = 0.36 } }
	for k = 1, 3 do
		local R = (0.75 + 0.62 * k) * s
		local tilt = ypr(k * 2.1 + seed, 0.16 + 0.1 * k, 0)
		local rate = 0.9 / k * (if k == 2 then -1 else 1)
		local spin = { x = x, y = y, z = z, ax = tilt[2], ay = tilt[5], az = tilt[8], rate = rate }
		ring(out, x, y, z, tilt, R, 0.09 * s, ORB, nil, hover, k == 2)
		local at = hash(seed, k, 5) * 6
		local w = WORLDS[k]
		putIn(out, x, y, z, tilt, "OrreryWorld", "Ball", math.sin(at) * R, 0, math.cos(at) * R, w.w * s, w.w * s, w.w * s, w.c, "SmoothPlastic", { spin = spin, hover = hover })
		-- (The arm that carries it round.)
		putIn(out, x, y, z, tilt, "OrreryArm", "Block", math.sin(at) * R / 2, 0, math.cos(at) * R / 2, 0.07 * s, 0.07 * s, R, ORB, "Metal", { spin = spin, hover = hover }, at)
	end
end

local Void: { [string]: any } = { level = 2, open = true, deck = "#4f4872", deckM = "Slate", beam = "#3a3456", beamM = "Slate", fill = 0.17 }

-- A lamp: a star caught in a brass claw on the broken wall.
function Void.sconce(out: { Piece }, f: Frame, a: number, y: number)
	put(out, f, "LampBack", "Block", a, 5.2, 0.1, 0.9, 2.6, 0.24, ORB, "Metal", {})
	put(out, f, "LampArm", "Cylinder", a, 6, 0.65, 1.1, 0.24, 0.24, ORB, "Metal", { ry = HALF_PI })
	put(out, f, "LampCup", "Ball", a, 6.1, 1.2, 0.8, 0.5, 0.8, ORB, "Metal", {})
	for _, e in { -1, 1 } do
		put(out, f, "LampClaw", "Block", a + e * 0.42, 6.7, 1.2, 0.1, 1.1, 0.16, ORB, "Metal", { rz = -e * 0.22, fine = true })
	end
	local x, wy, z = spot(f, a, 6.9, 1.2)
	star(out, x, wy, z, 0.56, STAR, { light = 16 })
end

-- A broken column, its upper drums still hanging over it.
function Void.pilaster(out: { Piece }, th: any, f: Frame, a: number, foot: number, top: number, r: number)
	local y0 = math.max(foot, -2.2)
	local h = 7.6 + r * 3.4
	local seed = math.floor(r * 9973)
	put(out, f, "ColumnShaft", "Cylinder", a, (y0 + h) / 2, 0.86, h - y0, 1.9, 1.9, th.trim, th.wallM, { rz = HALF_PI, solid = true })
	put(out, f, "ColumnBase", "Cylinder", a, y0 + 0.5, 0.86, 1, 2.7, 2.7, shade(th.trim, 1.12), th.wallM, { rz = HALF_PI })
	put(out, f, "ColumnRune", "Cylinder", a, h - 1.4, 0.86, 0.16, 1.98, 1.98, RUNE, "Neon", { rz = HALF_PI, t = 0.1 })
	put(out, f, "ColumnBreak", "Wedge", a, h + 0.3, 0.86, 1.3, 0.8, 1.25, shade(th.trim, 1.06), th.wallM, { ry = r * 6 })
	if r > 0.35 then
		for k = 0, 1 do
			local x, y, z = spot(f, a + (hash(seed, k, 3) - 0.5) * 0.5, h + 1.9 + k * 1.7, 0.86)
			local spin = { x = x, y = y, z = z, ax = 0, ay = 1, az = 0, rate = 0.22 * (if k == 0 then 1 else -1) }
			local p = put(out, frame(x, y, z, 0), "DrumAdrift", "Cylinder", 0, 0, 0, 1.1 - 0.2 * k, 1.8 - 0.3 * k, 1.8 - 0.3 * k, shade(th.trim, 1.05 - 0.1 * k), th.wallM, { hover = true, spin = spin, fine = k == 1 })
			p.r = mul(ypr(hash(seed, k, 4) * 6, 0.18 + 0.2 * k, 0), ypr(0, 0, HALF_PI))
		end
	end
end

-- The constellations on the star tables (points across a 5 x 3.4 slab, the lines between them).
local SKY = {
	{ { -1.8, -0.7 }, { -1.1, 0.3 }, { -0.2, 0.1 }, { 0.7, 0.8 }, { 1.7, 0.3 }, { 1.2, -0.8 } },
	{ { -1.7, 0.9 }, { -0.8, 0.5 }, { 0, -0.2 }, { 0.9, 0.2 }, { 1.8, -0.4 }, { 0.2, -1 } },
	{ { -1.5, -0.9 }, { -1.2, 0.6 }, { 0, 1 }, { 1.3, 0.6 }, { 1.4, -0.8 }, { 0, -0.3 } },
}

function Void.wall(out: { Piece }, th: any, f: Frame, a: number, r: number, pit: boolean, seed: number, quiet: boolean, lamp: number)
	if quiet then
		return
	end
	if r < 0.5 and math.abs(lamp) > 0.5 then
		-- A star map on the wall: a dark slab in a brass frame, a constellation shining on it.
		a -= math.clamp(4.2 - math.abs(lamp), 0, 1.4) * math.sign(lamp)
		put(out, f, "StarMap", "Block", a, 3.9, 0.17, 5, 3.6, 0.22, "#17122e", "SmoothPlastic", {})
		for _, e in { -1, 1 } do
			put(out, f, "StarMapSide", "Block", a + e * 2.55, 3.9, 0.2, 0.26, 4.1, 0.4, ORB, "Metal", {})
			put(out, f, "StarMapEnd", "Block", a, 3.9 + e * 1.92, 0.2, 5.3, 0.26, 0.38, ORB, "Metal", {})
		end
		local pts = SKY[seed % 3 + 1]
		for k, p in pts do
			local s = 0.2 + 0.16 * hash(seed, k, 3)
			put(out, f, "MapStar", "Ball", a + p[1], 3.9 + p[2], 0.3, s, s, 0.12, STAR_PALE, "Neon", { light = if k == 3 then { colour = RUNE, range = 9, brightness = 0.53 } else nil })
			local q = pts[k + 1]
			if q then
				local dx, dy = q[1] - p[1], q[2] - p[2]
				put(out, f, "MapLine", "Block", a + p[1] + dx / 2, 3.9 + p[2] + dy / 2, 0.29, math.sqrt(dx * dx + dy * dy), 0.05, 0.04, RUNE, "Neon", { rz = math.atan2(dy, dx), t = 0.2 })
			end
		end
	elseif r < 0.78 or pit then
		-- Pieces of the wall come loose, hanging in front of the gap they left.
		for k = 0, 2 do
			local x, y, z = spot(f, a + (k - 1) * 1.9, 8.6 + 1.5 * hash(seed, k, 5), 0.2 + 0.9 * hash(seed, k, 6))
			adrift(out, x, y, z, 1.1 + 0.8 * hash(seed, k, 7), th.wall, seed + k, k == 2)
		end
	else
		-- A great brass telescope on its stand, still watching.
		put(out, f, "ScopeFoot", "Cylinder", a, 0.25, 1.7, 0.5, 2.4, 2.4, shade(th.trim, 1.1), th.wallM, { rz = HALF_PI })
		put(out, f, "ScopePost", "Cylinder", a, 1.9, 1.7, 3, 0.5, 0.5, ORB, "Metal", { rz = HALF_PI })
		put(out, f, "ScopeFork", "Block", a, 3.5, 1.7, 1.3, 0.4, 0.6, ORB, "Metal", {})
		for _, e in { -1, 1 } do
			put(out, f, "ScopeFork", "Block", a + e * 0.6, 4, 1.7, 0.18, 1.2, 0.5, ORB, "Metal", {})
		end
		for k, c in { { -1.5, 2.2, 0.75 }, { 0.6, 2.4, 0.95 }, { 2.4, 1.5, 1.15 } } do
			put(out, f, "ScopeTube", "Cylinder", a, 4.3 + c[1] * 0.64, 1.7 - c[1] * 0.3 + 0.2, c[2], c[3], c[3], if k == 2 then "#3a3456" else ORB, "Metal", { ry = HALF_PI, rz = 1.13 })
		end
		local x, y, z = spot(f, a, 6.4, 0.9)
		star(out, x, y + 0.5, z - 0, 0.3, MOON, { fine = true, hover = true })
	end
end

-- Overhead: an orrery as wide as a cart turning slowly in the open air, near a corner.
function Void.ceiling(out: { Piece }, th: any, rm: any, seed: number, H: number, Y: number, full: number)
	if rm.kind == "trap" and rm.sub == "blades" then
		return -- (the blades swing there)
	end
	local w, d = rm.x1 - rm.x0, rm.z1 - rm.z0
	if full > 0.5 or seed % 3 == 0 then
		orrery(out, rm.x0 + w * (if seed % 2 == 0 then 0.24 else 0.76), Y + 13.6, rm.z0 + d * (if seed % 4 < 2 then 0.24 else 0.76), 1.5, seed, 18, true)
	end
	for k = 1, math.max(1, math.floor(3 * full)) do
		local t = hash(seed, k, 21)
		adrift(out, rm.x0 + (if k % 2 == 0 then 2.5 else w - 2.5), Y + 12 + 3 * hash(seed, k, 22), rm.z0 + (0.15 + 0.7 * t) * d, 1.6 + 1.2 * hash(seed, k, 23), th.wall, seed + k * 3)
	end
end

function Void.corner(out: { Piece }, th: any, x: number, y: number, z: number, ix: number, iz: number, r: number, seed: number, tight: boolean)
	local f = frame(x, y, z, math.atan2(ix, iz))
	local hue = { c = "#5a4a9a", edge = "#cbb8ff", glow = RUNE, lit = 0.53 }
	if tight then
		cluster(out, x - ix * 2, y, z - iz * 2, ypr(math.atan2(ix, iz), 0.08, 0), 0.75, hue, seed, 2, 11)
	elseif r < 0.4 then
		-- An orrery on its plinth.
		put(out, f, "PlinthFoot", "Cylinder", 0, 0.3, 0, 0.6, 3.6, 3.6, shade(th.trim, 1.1), th.wallM, { rz = HALF_PI, solid = true })
		put(out, f, "Plinth", "Cylinder", 0, 1.3, 0, 1.6, 2.2, 2.2, th.trim, th.wallM, { rz = HALF_PI })
		put(out, f, "PlinthRune", "Cylinder", 0, 1.5, 0, 0.14, 2.28, 2.28, RUNE, "Neon", { rz = HALF_PI, t = 0.1 })
		put(out, f, "PlinthTop", "Cylinder", 0, 2.25, 0, 0.36, 2.8, 2.8, ORB, "Metal", { rz = HALF_PI })
		put(out, f, "OrreryPost", "Cylinder", 0, 3.4, 0, 2.1, 0.24, 0.24, ORB, "Metal", { rz = HALF_PI })
		orrery(out, x, y + 4.6, z, 0.85, seed, 14)
	elseif r < 0.72 then
		-- Star crystal grown up through the floor, splinters of it hanging round it.
		cluster(out, x - ix * 0.6, y, z - iz * 0.6, ypr(math.atan2(ix, iz), 0.16, 0), 1.2, hue, seed, 3, 14)
		for k = 0, 2 do
			local a = k * 2.1 + r * 6
			crystal(out, x + math.sin(a) * 1.9, y + 4.6 + k * 0.8, z + math.cos(a) * 1.9, ypr(a, 0.4, 0), 1, 0.36, hue, "small", k == 2)
			out[#out].hover, out[#out - 1].hover = true, true
		end
	else
		-- A fallen moon: a pale cratered ball sunk in the broken flags.
		put(out, f, "Moon", "Ball", 0, 1.3, 0, 4, 4, 4, "#cfd3e6", "Slate", { solid = true })
		for k = 0, 4 do
			local a, b = -0.9 + k * 0.5, 0.15 + 0.5 * hash(seed, k, 3)
			local p = put(out, f, "Crater", "Ball", math.sin(a) * math.cos(b) * 1.93, 1.3 + math.sin(b) * 1.93, math.cos(a) * math.cos(b) * 1.93, 0.9 - 0.1 * k, 0.9 - 0.1 * k, 0.2, "#a4a9c4", "Slate", { fine = k > 2 })
			p.r = ypr(f.yaw + a, -b, 0)
		end
		put(out, f, "MoonGlow", "Block", 0, 2, 2.4, 0.2, 0.2, 0.2, "#000000", "SmoothPlastic", { t = 1, light = { colour = MOON, range = 13, brightness = 0.8 } })
		Cata.rubble(out, f, 1.4, 1.9, seed, 3, th.wall)
	end
end

-- Under the bridges: nothing but stars, rocks adrift in it.
function Void.pit(out: { Piece }, th: any, x0: number, x1: number, z0: number, z1: number, seed: number, floorY: number, keep: any)
	local w, d = x1 - x0, z1 - z0
	local n = math.clamp(math.floor(w * d / 170), 4, 7)
	for k = 1, n do
		local px, pz = x0 + 3 + ((k * 0.7549 + hash(seed, 1, 1)) % 1) * (w - 6), z0 + 3 + ((k * 0.5698 + hash(seed, 2, 1)) % 1) * (d - 6)
		if not keep(px, pz, 2, true) then
			continue
		end
		local y = floorY + 1 + 2 * hash(seed, k, 3)
		if k % 3 == 1 then
			star(out, px, y, pz, 0.6, if k % 2 == 0 then STAR else MOON, { light = 16, hover = true })
		else
			adrift(out, px, y, pz, 2.4 + 2.4 * hash(seed, k, 4), th.wall, seed + k * 5)
		end
	end
end

-- A bridge: dark stone, a line of light down each edge, the rock it broke from still under it.
function Void.walk(out: { Piece }, th: any, f: Frame, len: number, W: number, pitY: number, L: number, joined: boolean)
	for _, e in { -1, 1 } do
		put(out, f, "BridgeLight", "Block", e * (W / 2 - 0.3), 0.008, 0, 0.16, 0.016, L - 0.5, RUNE, "Neon", { t = 0.1 })
		put(out, f, "BridgeEdge", "Block", e * (W / 2 - 0.02), -0.62, 0, 0.24, 0.8, L - 0.4, shade(th.trim, 1.05), th.wallM, { fine = true })
	end
	local n = math.max(1, math.floor(L / 4.5))
	for k = 0, n - 1 do
		local l = -L / 2 + (k + 0.5) * L / n
		local h = 1.4 + 1.8 * hash(math.floor(f.x) + k, math.floor(f.z), 5)
		for _, e in { -1, 1 } do
			put(out, f, "BridgeKeel", "Wedge", 0, -1.2 - h / 2, l + e * L / n / 4, W * (0.62 + 0.2 * hash(k, 3, 7)), h, L / n / 2, shade(th.wall, 0.86 + 0.12 * (k % 2)), th.wallM, { rx = math.pi, ry = if e > 0 then math.pi else 0, fine = k % 2 == 1 })
		end
	end
end

-- A stepping stone: a ring of light under its lip.
function Void.stone(out: { Piece }, th: any, f: Frame, w: number, pitY: number, seed: number)
	put(out, f, "StoneLip", "Cylinder", 0, -0.75, 0, 0.45, w * 1.32, w * 1.32, th.trim, th.wallM, { rz = HALF_PI })
	put(out, f, "StoneCapital", "Cylinder", 0, -1.08, 0, 0.16, w * 1.2, w * 1.2, RUNE, "Neon", { rz = HALF_PI, t = 0.1 })
end

-- What's left of a wall (the run a0..a1 along it, from y0 up): courses broken off at different heights.
function Void.ruin(out: { Piece }, th: any, f: Frame, a0: number, a1: number, y0: number, seed: number, wide: number?)
	local n = math.max(1, math.floor((a1 - a0) / (wide or 5)))
	for k = 0, n - 1 do
		local a = a0 + (k + 0.5) * (a1 - a0) / n
		local h = 7.03 + 2.6 * hash(seed, k, 81)
		local w = (a1 - a0) / n
		put(out, f, "RuinWall", "Block", a, (y0 + h) / 2, -1, w, h - y0, 1.7 + 0.12 * (k % 3), shade(th.wall, 0.94 + 0.1 * hash(seed, k, 82)), th.wallM, {})
		put(out, f, "RuinTop", "Wedge", a + w * 0.12, h + 0.45, -1, 1.5, 0.9, w * 0.6, shade(th.wall, 1.08), th.wallM, { ry = if hash(seed, k, 83) < 0.5 then HALF_PI else -HALF_PI, fine = k % 2 == 1 or wide ~= nil })
	end
end

-- The sky all round a floor (its lane's box: x0..x1, z0..z1, y0..y1): black, stars near and far, a
-- ringed world, drifts of nebula.
function Void.sky(out: { Piece }, x0: number, x1: number, y0: number, y1: number, z0: number, z1: number, seed: number)
	local f0 = frame(0, 0, 0, 0)
	local cx, cy, cz = (x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2
	local w, h, d = x1 - x0, y1 - y0, z1 - z0
	local BLACK = "#06040f"
	for _, e in { -1, 1 } do
		put(out, f0, "SkyWall", "Block", cx + e * w / 2, cy, cz, 2, h, d, BLACK, "SmoothPlastic", { hover = true })
		put(out, f0, "SkyWall", "Block", cx, cy, cz + e * d / 2, w, h, 2, BLACK, "SmoothPlastic", { hover = true })
		put(out, f0, "SkyWall", "Block", cx, cy + e * h / 2, cz, w, 2, d, BLACK, "SmoothPlastic", { hover = true })
	end
	-- The stars: more below and beyond than above, a few of them bright and coloured.
	local n = 420
	for k = 1, n do
		local u, v = hash(seed, k, 91), hash(seed, k, 92)
		local face = k % 8
		local x, y, z
		if face < 2 then
			x, y, z = x0 + 3 + u * (w - 6), y1 - 3, z0 + 3 + v * (d - 6)
		elseif face < 4 then
			x, y, z = x0 + 3 + u * (w - 6), y0 + 3, z0 + 3 + v * (d - 6)
		elseif face < 6 then
			x, y, z = if face == 4 then x0 + 3 else x1 - 3, y0 + 4 + u * (h - 8), z0 + 3 + v * (d - 6)
		else
			x, y, z = x0 + 3 + v * (w - 6), y0 + 4 + u * (h - 8), if face == 6 then z0 + 3 else z1 - 3
		end
		local r = hash(seed, k, 93)
		local s = 0.5 + 1.1 * r * r
		put(out, f0, "Star", "Ball", x, y, z, s, s, s, if r > 0.86 then STAR elseif r > 0.72 then "#bcd8ff" else "#ffffff", "Neon", { hover = true, fine = k % 2 == 0 })
	end
	-- Two worlds far off, one with a ring.
	for k, p in { { 0.14, 0.62, 0.2, 26, "#6f7fd0" }, { 0.86, 0.4, 0.9, 16, "#d08a6a" } } do
		local px, py, pz = x0 + p[1] * w, y0 + p[2] * h, z0 + p[3] * d
		if seed % 2 == 0 then
			px = x0 + x1 - px
		end
		put(out, f0, "FarWorld", "Ball", px, py, pz, p[4], p[4], p[4], p[5], "SmoothPlastic", { hover = true })
		put(out, f0, "FarWorldGlow", "Ball", px, py, pz, p[4] * 1.12, p[4] * 1.12, p[4] * 1.12, shade(p[5], 1.3), "Neon", { t = 0.88, hover = true })
		if k == 1 then
			local q = put(out, f0, "FarWorldRing", "Cylinder", px, py, pz, 0.3, p[4] * 2, p[4] * 2, "#cfc2f0", "Neon", { t = 0.72, hover = true })
			q.r = mul(ypr(0.5, 0.35, 0), ypr(0, 0, HALF_PI))
		end
	end
	for k = 0, 5 do
		local a = k * math.pi / 3 + hash(seed, k, 95)
		put(out, f0, "Nebula", "Block", cx + math.cos(a) * w * 0.4, y0 + (0.3 + 0.35 * hash(seed, k, 96)) * h, cz + math.sin(a) * d * 0.4, 40, 14, 40, if k % 3 == 0 then "#6a4fd0" elseif k % 3 == 1 then "#3f7fc8" else "#b04f9a", "SmoothPlastic", { t = 1, fx = "nebula", hover = true })
	end
end

Worlds.crystal = Crystal
Worlds.fungal = Fungal
Worlds.clockwork = Clockwork
Worlds.temple = Temple
Worlds.void = Void
Worlds.kit = { crystal = crystal, cluster = cluster, geode = geode, mushroom = mushroom, gear = gear, meshed = meshed, gearR = gearR }

return Worlds
