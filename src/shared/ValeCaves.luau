--!strict
-- Under Snowcrest Peaks: the rooms the Comet Vault secret (shared/Vale) goes through, each its own
-- hollow well below the valley's ground (the Terrain there is a crust about 12 studs thick, never
-- under y 40), reached by stepping through a door (client/Vale). Each room is a frame { x, y, z }
-- whose z runs from the way in to the way out:
--
--   steam   Steamvale's cave: a causeway of flat rocks over scalding pools, five rows of vents that
--           blow on a timer, the Steamvale Pin at the far end
--   ball    the lodge's east wing, shut since New Year's Eve 1931 (shared/ValeWing)
--   cellar  the wine cellar under it and its cage lift (shared/ValeWing)
--   crev    the crevasses: 14 jumps, three checkpoints, two slabs that crack, one bridge in the wind
--   vault   the Comet in its block of ice, the lever, Holt's sled
--   tunnel  the way out, a switchback climb on bare ice with the roof coming down
--
-- Plain arithmetic and piece lists in shared/IslandKit's shape (u = x, v = z in the room's frame),
-- so the tests and the preview tools use them as the game does. client/Vale builds a room when
-- you're about to step into it and clears it after you've left.

local function shared(name: string): any
	local env = (getfenv(1) :: any)
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end

local Kit = shared("IslandKit")
local Places = shared("ValePlaces")

local Caves = {}

type Piece = { [string]: any }
type Out = { Piece }
export type Room = { x: number, y: number, z: number, half: number, z0: number, z1: number, low: number, high: number }

local HALF_PI = math.pi / 2
local hash = Kit.hash
local box, post, rod = Kit.box, Kit.post, Kit.rod

local ICE_DEEP = { "#5f9fc6", "#74b3d6", "#8cc6e6", "#4f8cb4" }
local ICE_PALE = { "#a9d8ee", "#c3e8f7" }
local ROCK = { "#4a5866", "#55636f", "#3f4c59", "#606d78" }
local WARM_ROCK = { "#6b5a4d", "#7a6757", "#5d4e44", "#84705d" }
local SNOW = "#e8f1f8"
local GLOW = "#7fdcff"
local GOLD, BRASS = "#ffcf5e", "#b98a3c"
local IRON = "#33383e"
local WOOD, WOOD_DARK = "#7a5634", "#4d3221"

local function pick(list: { string }, a: number, b: number): string
	return list[math.floor(hash(a, b) * #list) + 1]
end

-- ---- Where each room is ------------------------------------------------------------------------------

Caves.ROOMS = {} :: { [string]: Room }
do
	local function room(id: string, x: number, y: number, z: number, half: number, z0: number, z1: number, low: number, high: number)
		Caves.ROOMS[id] = { x = x, y = y, z = z, half = half, z0 = z0, z1 = z1, low = low, high = high }
	end
	room("steam", Places.CAVE.x, 8, Places.CAVE.z, 26, -12, 134, -14, 30)
	room("crev", 6900, -30, -7760, 52, -16, 268, -110, 52)
	room("vault", 6830, -78, -7330, 46, -46, 46, -6, 44)
	room("tunnel", 6900, -78, -7330, 480, -120, 480, -8, 130)
	-- (The lodge's bench stands 150 up: its crust is far over these.)
	room("ball", 7480, 30, -8330, 44, -10, 74, -6, 34)
	room("cellar", 7480, -20, -8330, 24, -8, 44, -6, 20)
end
-- Which room (x, y, z) is in, nil anywhere else.
function Caves.where(x: number, y: number, z: number): string?
	if y > 66 then
		return nil
	end
	for _, id in { "steam", "ball", "cellar", "crev", "vault", "tunnel" } do
		local r = Caves.ROOMS[id]
		if math.abs(x - r.x) <= r.half and z >= r.z + r.z0 and z <= r.z + r.z1 and y >= r.y + r.low and y <= r.y + r.high then
			return id
		end
	end
	return nil
end
function Caves.inside(x: number, y: number, z: number): boolean
	return Caves.where(x, y, z) ~= nil
end
-- A point of a room in the world, and one of the world in a room.
function Caves.at(id: string, u: number, y: number, v: number): { x: number, y: number, z: number }
	local r = Caves.ROOMS[id]
	return { x = r.x + u, y = r.y + y, z = r.z + v }
end
function Caves.into(id: string, x: number, y: number, z: number): (number, number, number)
	local r = Caves.ROOMS[id]
	return x - r.x, y - r.y, z - r.z
end

-- ---- Building blocks ---------------------------------------------------------------------------------

-- An icicle hanging from (u, y, v), or a spike standing on it: thin wedges back to back, a big one
-- crossed by a second pair, so it comes to a point whichever side you see it from.
local function spike(out: Out, n: string, u: number, y: number, v: number, len: number, w: number, up: boolean?, c: string?, lod: string?, m: string?)
	local sy = if up then y + len / 2 else y - len / 2
	local flip = if up then 0 else math.pi
	for q = 0, (if w >= 1.1 then 1 else 0) do
		local turn = q * HALF_PI + 0.4
		local l = len * (1 - 0.12 * q)
		for _, e in { -1, 1 } do
			local face = turn + (if (e > 0) == (up == true) then math.pi else 0)
			box(out, n, "Wedge", u + math.sin(turn) * e * w * 0.24, sy + (if up then -1 else 1) * (len - l) / 2, v + math.cos(turn) * e * w * 0.24, w * 0.42, l, w * 0.48, c or ICE_PALE[1], m or "Glass", { lod = if q == 0 then lod or "fine" else "fine", t = if m then nil else 0.15, ry = face, rx = flip })
		end
	end
end

-- Crystals fanning out of a rock, the middle one glowing.
local function crystals(out: Out, u: number, y: number, v: number, size: number, seed: number, light: boolean?, c: string?)
	local col = c or GLOW
	box(out, "CrystalRock", "Ball", u, y, v, 3 * size, 1.5 * size, 2.6 * size, if c then WARM_ROCK[3] else "#22384c", "Slate", { lod = "near" })
	for k = 0, 3 do
		local h = size * ({ 4.6, 3.2, 2.7, 2 })[k + 1] * (0.85 + 0.3 * hash(seed, k + 3))
		local w = size * ({ 0.95, 0.75, 0.65, 0.5 })[k + 1]
		local rz = ({ 0.05, 0.55, -0.5, 0.2 })[k + 1]
		local ry = hash(seed, 9) * 6.28 + k * 0.7
		-- (Its foot in the rock, leaning out.)
		local lu, lv = -math.sin(rz) * h * 0.45 * math.cos(ry), math.sin(rz) * h * 0.45 * math.sin(ry)
		for j = 0, 1 do
			box(out, "Crystal", "Block", u + lu, y + math.cos(rz) * h * 0.45, v + lv, w, h, w * 0.62, if k == 0 then "#d8f4ff" else col, "Glass", { lod = if k < 2 then "near" else "fine", t = 0.25, ry = ry + j * HALF_PI, rz = if j == 0 then rz else 0, rx = if j == 0 then 0 else rz })
		end
		if k == 0 then
			box(out, "CrystalCore", "Block", u + lu, y + h * 0.42, v + lv, w * 0.45, h * 0.7, w * 0.4, col, "Neon", { lod = "near", ry = ry, rz = rz, t = 0.1, light = if light then { range = 24, brightness = 1.5, colour = col } else nil })
		end
	end
end

-- An old brass-and-glass lantern, its flame lit: standing on (u, y, v), or hanging from it.
local function lantern(out: Out, u: number, y: number, v: number, size: number, hang: boolean?, light: any?)
	local y0 = if hang then y - 2.1 * size else y
	post(out, "LanternBase", u, y0, v, 0.22 * size, 1.1 * size, BRASS, "Metal", { lod = "near" })
	post(out, "LanternGlass", u, y0 + 0.22 * size, v, 1 * size, 0.8 * size, "#fff0c8", "Glass", { lod = "near", t = 0.55 })
	box(out, "LanternFlame", "Ball", u, y0 + 0.62 * size, v, 0.3 * size, 0.6 * size, 0.3 * size, "#ffb04a", "Neon", { lod = "near", light = light })
	post(out, "LanternCap", u, y0 + 1.22 * size, v, 0.2 * size, 1.1 * size, BRASS, "Metal", { lod = "near" })
	post(out, "LanternHood", u, y0 + 1.42 * size, v, 0.24 * size, 0.6 * size, BRASS, "Metal", { lod = "fine" })
	for k = 0, 3 do
		local a = k * HALF_PI + 0.78
		post(out, "LanternPost", u + math.cos(a) * 0.46 * size, y0 + 0.2 * size, v + math.sin(a) * 0.46 * size, 1.05 * size, 0.09 * size, BRASS, "Metal", { lod = "fine" })
	end
	if hang then
		post(out, "LanternHook", u, y0 + 1.6 * size, v, 0.5 * size, 0.1, IRON, "Metal", { lod = "near" })
	end
end
Caves.lantern = lantern
Caves.crystals = crystals
Caves.spike = spike

-- A page of Vale's journal, pinned to a slate leaning in the snow, a lantern by it. It faces -v.
local function page(out: Out, u: number, y: number, v: number, ry: number, text: string)
	local c, s = math.cos(ry), math.sin(ry)
	local function at(a: number, b: number): (number, number)
		return u + a * c + b * s, v - a * s + b * c
	end
	local bu, bv = at(0, 0.25)
	box(out, "PageSlate", "Block", bu, y + 2, bv, 5.4, 4.6, 0.4, "#39434c", "Slate", { lod = "near", ry = ry, rx = 0.12, solid = true })
	local pu, pv = at(0, -0.04)
	box(out, "JournalPage", "Block", pu, y + 2.1, pv, 4.6, 3.6, 0.08, "#e9dcb9", "SmoothPlastic", { lod = "near", ry = ry, rx = 0.12, text = text, tc = "#3a2a1a", ts = "none", font = "PermanentMarker", dressed = true, noFrame = true })
	local nu, nv = at(0, -0.2)
	box(out, "PagePin", "Ball", nu, y + 3.7, nv + 0.05, 0.3, 0.3, 0.3, BRASS, "Metal", { lod = "fine" })
	for _, e in { -1, 1 } do
		local su, sv = at(e * 2.2, 0.2)
		box(out, "PageSnow", "Ball", su, y, sv, 2.6, 1, 1.8, SNOW, "Snow", { lod = "near", ry = ry })
	end
	local lu, lv = at(3.2, -0.3)
	lantern(out, lu, y, lv, 0.9, false, { range = 16, brightness = 1.2, colour = "#ffc27a" })
end
Caves.page = page

-- ---- Steamvale's cave --------------------------------------------------------------------------------

local ST = { half = 17, high = 20, path = 5.2 }
Caves.STEAM_IN = Caves.at("steam", 0, 3, 3)
Caves.STEAM_YAW = math.pi -- (a character faces -z)
Caves.STEAM_EXIT = Caves.at("steam", 0, 3.4, -3.5)
Caves.STEAM_PIN = Caves.at("steam", 0, 4.2, 113)
-- The vents: rows across the way. Each blows for BLOW of every EVERY seconds, hissing WARN before.
Caves.VENT_EVERY, Caves.VENT_BLOW, Caves.VENT_WARN = 5, 1.9, 0.8
Caves.VENT_HALF = 3.2 -- studs along the way a row's steam reaches either side
Caves.VENTS = {} :: { { z: number, at: number } }
for k = 0, 4 do
	table.insert(Caves.VENTS, { z = 22 + k * 18, at = ({ 0, 2.4, 0.9, 3.4, 1.7 })[k + 1] })
end
-- Row k at time t: how hard it's blowing, 0 .. 1, and how much it's hissing before that.
function Caves.vent(k: number, t: number): (number, number)
	local E, B, W = Caves.VENT_EVERY, Caves.VENT_BLOW, Caves.VENT_WARN
	local p = (t + Caves.VENTS[k].at) % E
	if p < B then
		return math.min(1, p / 0.2, (B - p) / 0.35), 1
	elseif p > E - W then
		return 0, (p - (E - W)) / W
	end
	return 0, 0
end
-- Whether standing at (x, y, z) at time t gets you scalded: in a row that's blowing, or in a pool.
function Caves.scalded(x: number, y: number, z: number, t: number): boolean
	local u, h, v = Caves.into("steam", x, y, z)
	if Caves.where(x, y, z) ~= "steam" then
		return false
	end
	if h < 0.6 and v > 8 then
		return true
	end
	for k, q in Caves.VENTS do
		if math.abs(v - q.z) < Caves.VENT_HALF and math.abs(u) < ST.path + 1.5 and h < 14 and (Caves.vent(k, t)) > 0.6 then
			return true
		end
	end
	return false
end

local function steam(): Out
	local out: Out = {}
	local L = 124
	-- The pools' beds, their water and the glow up through it.
	box(out, "PoolBed", "Block", 0, -4.5, L / 2, ST.half * 2 + 8, 1, L + 12, "#3f6f74", "Slate", { lod = "both", solid = true })
	box(out, "PoolGlow", "Block", 0, -2.6, L / 2 + 5, ST.half * 2, 0.4, L - 14, "#58e0d2", "Neon", { lod = "both", t = 0.55 })
	for k = 0, 3 do
		box(out, "PoolLight", "Ball", (if k % 2 == 0 then -1 else 1) * 10, 1.4, 24 + k * 24, 0.4, 0.4, 0.4, "#58e0d2", "Neon", { lod = "near", t = 1, light = { range = 28, brightness = 1.3, colour = "#7fe3d8" } })
	end
	box(out, "PoolWater", "Block", 0, -1.6, L / 2 + 5, ST.half * 2 + 1, 0.6, L - 14, "#6fd6cf", "Glass", { lod = "both", t = 0.35 })
	-- Walls and roof: leaning slabs of warm rock, streaked where minerals have run down them.
	for k = 0, 12 do
		local v = -6 + k * 10.8
		for _, e in { -1, 1 } do
			local bulge = 2.4 * hash(k, 3 + e)
			box(out, "SteamWall", "Block", e * (ST.half + 2 - bulge * 0.5), 4, v, 6 + bulge, 18, 12.6, pick(WARM_ROCK, k, 5 + e), "Slate", { lod = "both", solid = true, ry = (hash(k, 7 + e) - 0.5) * 0.36, rz = e * (0.08 + 0.1 * hash(k, 9 + e)) })
			box(out, "SteamWallTop", "Block", e * (ST.half - 4), 15.4, v + 2, 6, 14, 12.8, pick(WARM_ROCK, k, 15 + e), "Slate", { lod = "both", ry = (hash(k, 17 + e) - 0.5) * 0.3, rz = e * (0.75 + 0.15 * hash(k, 19 + e)) })
			-- Terraces the minerals have built up out of the water, a pool in the top of each.
			local size = 0.8 + 0.5 * hash(k, 21 + e)
			local tu, tv = e * (ST.half - 3.4), v + 3 + 3 * hash(k, 23 + e)
			for q, d in { 9, 6.8, 4.4 } do
				local y0 = -1.8 + (q - 1) * 0.95 * size
				post(out, "Terrace", tu + e * (q - 1) * 0.8, y0, tv, 1.1 * size, d * size, ({ "#d98f4a", "#e6bd76", "#f2dfb4" })[(q + k) % 3 + 1], "Slate", { lod = "near" })
				post(out, "TerraceRim", tu + e * (q - 1) * 0.8, y0 + 1.1 * size, tv, 0.16, d * size * 1.03, "#f6e8c8", "Slate", { lod = "near" })
				post(out, "TerracePool", tu + e * (q - 1) * 0.8, y0 + 1.1 * size + 0.1, tv, 0.1, d * size * 0.86, "#7fe3d8", "Neon", { lod = "near", t = 0.35 })
			end
			-- Boulders at the wall's foot, and a few ember-coloured crystals.
			box(out, "SteamBoulder", "Ball", e * (ST.half - 0.8), 1 + hash(k, 25), v - 3, 5, 4.6, 6, pick(WARM_ROCK, k, 26 + e), "Slate", { lod = "near", ry = k })
			if (k + (if e > 0 then 1 else 0)) % 4 == 1 then
				crystals(out, e * (ST.half - 2.6), 3.4, v - 3, 0.8, k * 3 + e, true, "#ffab5e")
			end
		end
		box(out, "SteamRoof", "Block", (hash(k, 25) - 0.5) * 4, 20.4 + hash(k, 27), v, 20, 5, 13, pick(WARM_ROCK, k, 29), "Slate", { lod = "both", rz = (hash(k, 31) - 0.5) * 0.2, ry = (hash(k, 33) - 0.5) * 0.3 })
		for q = 0, 2 do
			local h = 2.4 + 3 * hash(k, 35 + q)
			spike(out, "Stalactite", (hash(k, 41 + q) - 0.5) * 18, 18.8, v + q * 3 - 3, h, 1.4 + 0.8 * hash(k, 45 + q), false, pick(WARM_ROCK, k, 47 + q), if q == 0 then "near" else "fine", "Slate")
		end
	end
	for _, e in { 0, 1 } do
		box(out, "SteamEnd", "Block", 0, 8, if e == 0 then -9 else L + 5, 46, 34, 6, WARM_ROCK[3], "Slate", { lod = "both", solid = true })
	end
	-- The way in: a landing of rock, the cold daylight behind you.
	box(out, "Landing", "Block", 0, -2, 1, 24, 4, 18, WARM_ROCK[1], "Slate", { lod = "both", solid = true })
	box(out, "DayGlow", "Ball", 0, 5, -6.4, 9, 11, 1.4, "#dff1fb", "Neon", { lod = "near", t = 0.12, light = { range = 26, brightness = 1.4, colour = "#cfe8f7" } })
	for k = 0, 6 do
		local a = math.pi * k / 6
		box(out, "MouthRock", "Ball", math.cos(a) * 6.6, 1 + math.sin(a) * 9.4, -5.6, 5, 5, 4, pick(WARM_ROCK, k, 51), "Slate", { lod = "near", ry = k })
	end
	-- The causeway: flat rocks, worn smooth, vent grates of cracked stone where the steam comes up.
	local z = 14
	local k = 0
	while z < 104 do
		k += 1
		local d = 7.4
		box(out, "Causeway", "Block", (hash(k, 53) - 0.5) * 1.2, -1, z, ST.path * 2 + 1.4 * hash(k, 55), 2, d + 0.9, pick(WARM_ROCK, k, 57), "Slate", { lod = "both", solid = true, ry = (hash(k, 59) - 0.5) * 0.12 })
		for _, e in { -1, 1 } do
			box(out, "CausewayFoot", "Ball", e * (ST.path + 0.4), -1.3, z + 1, 3.2, 2, 5, "#e6bd76", "Slate", { lod = "near", ry = k })
		end
		z += d
	end
	for r, q in Caves.VENTS do
		box(out, "VentCrack", "Block", 0, 0.05, q.z, ST.path * 1.8, 0.12, 2.4, "#2a1c16", "Slate", { lod = "near", ry = 0.05 })
		for j = -2, 2 do
			box(out, "VentGlow", "Ball", j * 2, 0.08, q.z + (hash(r, 61 + j) - 0.5) * 0.8, 1.3, 0.24, 1.1, "#ff9a4a", "Neon", { lod = "near", t = 0.2 })
			box(out, "VentLip", "Ball", j * 2 + 0.9, 0.05, q.z - 1.1, 1.2, 0.7, 0.9, "#c96f3a", "Slate", { lod = "fine", ry = j })
		end
	end
	-- The far end: a dry shelf, an old bath-house lantern, a towel somebody left in 1931, the pin's stone.
	box(out, "FarShelf", "Block", 0, -1.6, 112, 28, 3.2, 17, WARM_ROCK[2], "Slate", { lod = "both", solid = true })
	post(out, "PinStone", 0, 0, 113, 2.4, 3.4, "#8d7a68", "Slate", { lod = "both", solid = true })
	post(out, "PinStoneTop", 0, 2.4, 113, 0.3, 2.8, BRASS, "Metal", { lod = "near" })
	lantern(out, -5, 0, 113, 1.3, false, { range = 24, brightness = 1.6, colour = "#ffb870" })
	lantern(out, 7, 0, 7, 1.2, false, { range = 20, brightness = 1.3, colour = "#ffb870" })
	box(out, "OldBench", "Block", 7.4, 1.3, 114, 2.2, 0.4, 7, WOOD, "WoodPlanks", { lod = "near", solid = true })
	for _, e in { -1, 1 } do
		box(out, "BenchLeg", "Block", 7.4, 0.55, 114 + e * 2.6, 1.8, 1.1, 0.5, WOOD_DARK, "Wood", { lod = "near" })
	end
	box(out, "OldTowel", "Block", 7.2, 1.55, 112.6, 2.4, 0.14, 1.8, "#c9b48f", "Fabric", { lod = "near" })
	box(out, "TowelFold", "Block", 6, 0.95, 112.6, 0.14, 1.3, 1.8, "#c9b48f", "Fabric", { lod = "fine" })
	-- The warning, in the bath-house's own hand.
	box(out, "SteamSign", "Block", -8.2, 4.4, 8, 6.4, 3.2, 0.3, "#6e2323", "Wood", { lod = "near", ry = 0.35, text = "WAIT FOR THE STEAM", tc = "#ffe9b0", font = "LuckiestGuy" })
	post(out, "SignPost", -8.1, 0, 8.3, 3.4, 0.4, WOOD_DARK, "Wood", { lod = "near" })
	return out
end

-- ---- The crevasses -----------------------------------------------------------------------------------

export type Hop = { kind: string, x: number, y: number, z: number, w: number, d: number }
Caves.COURSE = {} :: { Hop }
do
	-- kind, width, length along, sideways place, rise from the last, gap from its edge.
	local spec: { { any } } = {
		{ "start", 18, 14, 0, 0, 0 },
		{ "slab", 9, 8, 4, 0.6, 3.6 },
		{ "slab", 8, 7, -4, 1.2, 4 },
		{ "bridge", 4, 20, -2, 0.4, 3.6 },
		{ "slab", 7.5, 7, 3.6, 1.4, 3.8 },
		{ "check", 15, 13, 2, 0.6, 4 },
		{ "slab", 7, 7, -5, 1.4, 4.6 },
		{ "crack", 7.5, 7.5, 2, 1, 4.4 },
		{ "slab", 6.5, 6.5, 8, 1.6, 4.4 },
		{ "check", 15, 13, 3, 0.4, 4.4 },
		{ "wind", 5, 34, 2, 0, -0.4 }, -- (joined to the checkpoint: a walk, not a jump)
		{ "slab", 7, 7, -5, 0.8, 4.4 },
		{ "crack", 7, 7, 2, 1.4, 4.6 },
		{ "bridge", 3.4, 18, 5, 0.6, 4.2 },
		{ "check", 14, 12, 0, 1, 4.6 },
		{ "end", 20, 18, 0, 1.6, 5.2 },
	}
	local r = Caves.ROOMS.crev
	local z, y = -7, 0
	for _, s in spec do
		y += s[5]
		z += s[6] + s[3] / 2
		table.insert(Caves.COURSE, { kind = s[1], x = r.x + s[4], y = r.y + y, z = r.z + z, w = s[2], d = s[3] })
		z += s[3] / 2
	end
end
-- Where you come back to after a fall past checkpoint n (0: the start), looking along the way.
function Caves.backTo(n: number): { x: number, y: number, z: number, yaw: number }
	local seen = 0
	local h = Caves.COURSE[1]
	for _, q in Caves.COURSE do
		if q.kind == "check" then
			seen += 1
			if seen <= n then
				h = q
			end
		end
	end
	return { x = h.x, y = h.y + 3, z = h.z - h.d * 0.18, yaw = math.pi }
end
Caves.CREV_IN = Caves.backTo(0)
do
	local e = Caves.COURSE[#Caves.COURSE]
	Caves.CREV_OUT = { x = e.x, y = e.y + 3.4, z = e.z + 7 } -- the crack in the ice to the vault
	Caves.CREV_BACK = { x = Caves.COURSE[1].x - 4, y = Caves.COURSE[1].y + 3.4, z = Caves.COURSE[1].z - 4 } -- the cage lift back up
end
-- Which hop (x, y, z) stands on (its number), nil if none.
function Caves.standing(x: number, y: number, z: number): number?
	for i, h in Caves.COURSE do
		if math.abs(x - h.x) < h.w / 2 + 0.6 and math.abs(z - h.z) < h.d / 2 + 0.6 and y > h.y and y < h.y + 6 then
			return i
		end
	end
	return nil
end
-- Whether they've fallen past the way, down into the dark.
function Caves.fell(x: number, y: number, z: number): boolean
	if Caves.where(x, y, z) ~= "crev" then
		return false
	end
	local near = Caves.COURSE[1]
	for _, h in Caves.COURSE do
		if math.abs(z - h.z) - h.d / 2 < math.abs(z - near.z) - near.d / 2 then
			near = h
		end
	end
	return y < near.y - 14
end
-- The wind down the third stretch: its push (studs a second, sideways) at time t for someone on the
-- wind's bridge, and how much it's whipping up to one (as the summit ridge's).
function Caves.wind(t: number): (number, number)
	return Places.wind(t)
end

Caves.PAGES = {
	{ hop = 1, text = "DAY 1\nThe expedition left at dawn.\nHolt waved from the ridge." },
	{ hop = 6, text = "DAY 4\nNo word from Holt.\nThe snow has not stopped." },
	{ hop = 10, text = "DAY 9\nI will bring them home\nin the Comet." },
	{ hop = 15, text = "The mountain\nkeeps what\nit loves." },
}

-- One hop's pieces round (0, 0, 0) (its top there): a crust of snow over blue ice, ice hanging under it.
function Caves.hopPieces(out: Out, h: Hop, i: number, u: number, y: number, v: number)
	local w, d = h.w, h.d
	local crack = h.kind == "crack"
	if h.kind == "bridge" or h.kind == "wind" then
		-- An ice bridge: a long slab, thicker toward its ends, icicles all along its underside.
		box(out, "BridgeTop", "Block", u, y - 0.3, v, w, 0.6, d, "#cfeaf6", "Snow", { lod = "both", solid = true })
		box(out, "BridgeIce", "Block", u, y - 1.5, v, w - 0.5, 1.8, d - 0.6, ICE_DEEP[2], "Ice", { lod = "both", solid = true })
		for _, e in { -1, 1 } do
			box(out, "BridgeRoot", "Wedge", u, y - 4.2, v + e * (d / 2 - 3), w - 0.8, 4, 5.4, ICE_DEEP[1], "Ice", { lod = "near", ry = if e < 0 then 0 else math.pi, rx = math.pi })
		end
		for k = 0, math.floor(d / 2.2) - 1 do
			for _, e in { -1, 1 } do
				spike(out, "BridgeIcicle", u + e * (w / 2 - 0.4), y - 1.8, v - d / 2 + 1.6 + k * 2.2, 1.6 + 2.6 * hash(k + i * 9, 61 + e), 0.6, false, nil, if k % 2 == 0 then "near" else "fine")
			end
		end
		if h.kind == "wind" then
			-- Poles with torn red flags along the lee side: they whip before a gust (client/Vale).
			for k = 0, 2 do
				post(out, "WindPole", u + w / 2 - 0.3, y - 0.3, v - d / 2 + 5 + k * 12, 5.4, 0.22, WOOD_DARK, "Wood", { lod = "near" })
			end
		end
		return
	end
	local big = h.kind == "start" or h.kind == "check" or h.kind == "end"
	box(out, if crack then "CrackTop" else "ShelfTop", "Block", u, y - 0.35, v, w, 0.7, d, if crack then "#bfe6f7" else SNOW, if crack then "Ice" else "Snow", { lod = "both", solid = true })
	box(out, "ShelfIce", "Block", u, y - 2, v, w - 0.6, 2.8, d - 0.6, if crack then "#8fd0ec" else pick(ICE_DEEP, i, 63), if crack then "Ice" else "Glacier", { lod = "both", solid = true })
	if crack then
		-- (Cracked right through: dark splits across the top.)
		for k = 0, 3 do
			local a = k * 0.9 + 0.3
			box(out, "CrackSplit", "Block", u + math.sin(a * 3) * 0.8, y + 0.02, v + math.cos(a * 5) * 0.8, 0.22, 0.08, d * (0.72 - k * 0.08), "#2c5f7d", "SmoothPlastic", { lod = "near", ry = a })
		end
		for k = 0, 5 do
			spike(out, "ShelfIcicle", u + (hash(i, 65 + k) - 0.5) * (w - 1.6), y - 3.3, v + (hash(i, 75 + k) - 0.5) * (d - 1.6), 1.6 + 2 * hash(i, 85 + k), 0.8, false, nil, "near")
		end
		return
	end
	-- The pillar it stands on, stepping in as it goes down into the dark.
	local yy, pw = y - 3.2, 0.86
	for k = 0, 3 do
		local t = ({ 7, 12, 20, 30 })[k + 1]
		box(out, "ShelfPillar", "Block", u + (hash(i, 95 + k) - 0.5) * 1.4, yy - t / 2, v + (hash(i, 99 + k) - 0.5) * 1.4, w * pw, t + 1, d * pw, pick(ICE_DEEP, i, 103 + k), "Glacier", { lod = "both", ry = (hash(i, 107 + k) - 0.5) * 0.5, solid = k == 0 })
		yy -= t
		pw *= 0.84
	end
	for k = 0, (if big then 11 else 6) do
		local a = k / (if big then 12 else 7) * 6.28
		local eu, ev = math.clamp(math.cos(a) * w * 0.75, -w / 2 + 0.2, w / 2 - 0.2), math.clamp(math.sin(a) * d * 0.75, -d / 2 + 0.2, d / 2 - 0.2)
		spike(out, "ShelfIcicle", u + eu, y - 0.6, v + ev, 2 + 3 * hash(i, 111 + k), 0.9, false, nil, if k % 2 == 0 then "near" else "fine")
	end
	for k = 0, 2 do
		box(out, "ShelfDrift", "Ball", u + (hash(i, 125 + k) - 0.5) * w * 0.7, y - 0.05, v + (hash(i, 129 + k) - 0.5) * d * 0.7, 3 + 2 * hash(i, 133 + k), 0.5, 2.4, "#f4f9fc", "Snow", { lod = "fine", ry = k })
	end
end

local function crevasse(): Out
	local out: Out = {}
	local r = Caves.ROOMS.crev
	local L = r.z1
	-- The dark below, a cold glow down in it.
	box(out, "Deep", "Block", 0, -92, L / 2 - 8, 110, 4, L + 30, "#071520", "SmoothPlastic", { lod = "both" })
	box(out, "DeepGlow", "Block", 0, -78, L / 2 - 8, 96, 0.5, L + 10, "#1c5f8c", "Neon", { lod = "both", t = 0.78 })
	box(out, "DeepMist", "Block", 0, -56, L / 2 - 8, 96, 0.5, L + 10, "#2f7fae", "Neon", { lod = "both", t = 0.9 })
	-- The walls: great leaning slabs of blue ice, darker the further down, and the roof they close to.
	local n = 15
	for k = 0, n do
		local v = -14 + k * 18.6
		for _, e in { -1, 1 } do
			local out1 = 34 + 5 * hash(k, 3 + e)
			box(out, "IceWall", "Block", e * (out1 + 5), 18, v, 16, 58, 21, pick(ICE_DEEP, k, 5 + e), "Glacier", { lod = "both", solid = true, ry = (hash(k, 7 + e) - 0.5) * 0.5, rz = e * (0.12 + 0.12 * hash(k, 9 + e)) })
			box(out, "IceWallLow", "Block", e * (out1 + 1), -38, v + 6, 18, 66, 22, pick({ "#2f6a90", "#3a7aa3", "#28587a" }, k, 11 + e), "Glacier", { lod = "both", ry = (hash(k, 13 + e) - 0.5) * 0.5, rz = -e * 0.1 * hash(k, 15 + e) })
			box(out, "IceRib", "Block", e * (out1 - 3), 2 - 14 * hash(k, 17 + e), v + 9, 7, 34, 8, pick(ICE_PALE, k, 19 + e), "Ice", { lod = "both", ry = 0.7 + hash(k, 21 + e), rz = e * 0.16, t = 0.08 })
			-- Ledges of snow and a drip of ice along them.
			box(out, "WallLedge", "Block", e * (out1 - 3), 14 + 10 * hash(k, 23 + e), v - 3, 9, 2, 12, SNOW, "Snow", { lod = "near", ry = (hash(k, 25 + e) - 0.5) * 0.6, rz = e * 0.06 })
			for q = 0, 2 do
				spike(out, "WallIcicle", e * (out1 - 6.6), 13 + 10 * hash(k, 23 + e), v - 6 + q * 3, 4 + 6 * hash(k, 27 + q), 1.2, false, nil, "near")
			end
		end
		box(out, "IceRoof", "Block", (hash(k, 31) - 0.5) * 8, 45 + 3 * hash(k, 33), v, 74, 12, 21, if k % 3 == 0 then ICE_DEEP[4] else ICE_DEEP[k % 3 + 1], "Glacier", { lod = "both", rz = (hash(k, 35) - 0.5) * 0.24, rx = (hash(k, 37) - 0.5) * 0.2 })
		for q = 0, 4 do
			spike(out, "RoofIcicle", (hash(k, 41 + q) - 0.5) * 54, 40, v + (q - 2) * 3.6, 8 + 15 * hash(k, 47 + q), 1.6 + 1.6 * hash(k, 53 + q), false, if q % 2 == 0 then ICE_PALE[1] else ICE_PALE[2], "near")
		end
		-- Glowing crystals growing off the ledges, one side then the other.
		local e = if k % 2 == 0 then -1 else 1
		crystals(out, e * (30 + 5 * hash(k, 3 + e)), 15.2 + 10 * hash(k, 23 + e), v - 3, 1.7 + hash(k, 61) * 0.8, k, true)
	end
	for _, e in { 0, 1 } do
		local v = if e == 0 then -19 else L + 2
		for k = -3, 3 do
			box(out, "IceEnd", "Block", k * 13, -14, v + math.abs(k) * (if e == 0 then 1.6 else -1.6), 15, 124, 10, pick(ICE_DEEP, k + 5, 67 + e), "Glacier", { lod = "both", solid = true, ry = -k * 0.12 * (if e == 0 then 1 else -1) })
		end
	end
	-- The way itself (the cracking slabs are client/Vale's: they move).
	for i, h in Caves.COURSE do
		if h.kind ~= "crack" then
			Caves.hopPieces(out, h, i, h.x - r.x, h.y - r.y, h.z - r.z)
		end
		if h.kind == "check" then
			-- A checkpoint: an old expedition flag and a lantern on a cairn.
			local u, y, v = h.x - r.x - h.w / 2 + 2, h.y - r.y, h.z - r.z + h.d / 2 - 2.4
			for q = 0, 2 do
				box(out, "Cairn", "Ball", u, y + 0.3 + q * 0.7, v, 2.8 - q * 0.7, 1.1, 2.4 - q * 0.6, ROCK[q + 1], "Slate", { lod = "near", ry = q })
			end
			lantern(out, u, y + 2, v, 1.1, false, { range = 22, brightness = 1.5, colour = "#ffc27a" })
			post(out, "FlagPole", u + 1.8, y - 0.3, v + 0.8, 7, 0.25, WOOD_DARK, "Wood", { lod = "near" })
			box(out, "CheckFlag", "Wedge", u + 1.8, y + 5.6, v - 0.7, 0.12, 1.8, 2.8, "#c8372d", "Fabric", { lod = "near", shade = true })
		end
	end
	-- The cage lift you came down in, at the start.
	local s = Caves.COURSE[1]
	Caves.cage(out, s.x - r.x - 4, 0, s.z - r.z - 3.4)
	-- Vale's journal, a page at the start and each checkpoint.
	for _, p in Caves.PAGES do
		local h = Caves.COURSE[p.hop]
		-- (To one side, clear of the way on: the start's on the left, the first jump goes right.)
		page(out, h.x - r.x + (if p.hop == 1 then -h.w / 2 + 3.2 else h.w / 2 - 3.6), h.y - r.y, h.z - r.z + h.d / 2 - 1.6, 0.18, p.text)
	end
	-- The end: the crack in the ice through to the vault, gold light coming out of it.
	local e = Caves.COURSE[#Caves.COURSE]
	local eu, ey, ev = e.x - r.x, e.y - r.y, e.z - r.z + 8
	box(out, "VaultGap", "Block", eu, ey + 4.4, ev + 0.8, 4.4, 9, 0.6, "#ffd98a", "Neon", { lod = "near", t = 0.1, light = { range = 26, brightness = 2, colour = GOLD } })
	for _, q in { -1, 1 } do
		box(out, "GapJamb", "Block", eu + q * 4.2, ey + 5, ev + 0.6, 5, 13, 3, ICE_DEEP[2], "Glacier", { lod = "both", solid = true, rz = -q * 0.14, ry = q * 0.2 })
		box(out, "GapJamb", "Block", eu + q * 8, ey + 4, ev + 0.9, 6, 12, 3, ICE_DEEP[3], "Glacier", { lod = "both", solid = true, rz = q * 0.1 })
	end
	box(out, "GapLintel", "Block", eu, ey + 11.4, ev + 0.4, 12, 5, 3.4, ICE_DEEP[1], "Glacier", { lod = "both", rz = 0.08 })
	for k = -2, 2 do
		spike(out, "GapIcicle", eu + k * 1.1, ey + 9.4, ev - 0.9, 1.4 + math.abs(k) * 0.9, 0.7, false, nil, "near")
	end
	return out
end

-- The cage lift: riveted iron, a wooden floor, a gate folded back. It opens toward +v.
function Caves.cage(out: Out, u: number, y: number, v: number)
	box(out, "CageFloor", "Block", u, y + 0.15, v, 6, 0.3, 5, WOOD, "WoodPlanks", { lod = "both", solid = true })
	box(out, "CageRoof", "Block", u, y + 8.2, v, 6.4, 0.4, 5.4, IRON, "Metal", { lod = "both" })
	box(out, "CageSkirt", "Block", u, y + 0.2, v - 2.5, 6.3, 0.5, 0.3, "#7a3b2a", "CorrodedMetal", { lod = "near" })
	for _, a in { -1, 1 } do
		for _, b in { -1, 1 } do
			box(out, "CagePost", "Block", u + a * 2.95, y + 4.1, v + b * 2.45, 0.4, 8, 0.4, IRON, "Metal", { lod = "near" })
		end
		for k = 0, 5 do
			box(out, "CageBar", "Block", u + a * 2.95, y + 4.1, v - 2 + k * 0.8, 0.12, 7.8, 0.12, "#5a4a40", "CorrodedMetal", { lod = "near" })
		end
		for _, h in { 2.6, 5.4 } do
			box(out, "CageRail", "Block", u + a * 2.95, y + h, v, 0.2, 0.3, 4.8, IRON, "Metal", { lod = "near" })
		end
		-- (The folding gate, pushed open either side.)
		for k = 0, 2 do
			box(out, "CageGate", "Block", u + a * (2.6 - k * 0.3), y + 4, v + 2.5, 0.1, 7.4, 0.3, BRASS, "Metal", { lod = "near", ry = 0.5 * a })
		end
	end
	for k = 0, 6 do
		box(out, "CageBar", "Block", u - 2.7 + k * 0.9, y + 4.1, v - 2.45, 0.12, 7.8, 0.12, "#5a4a40", "CorrodedMetal", { lod = "near" })
	end
	-- Its rope and wheel on top, the lever inside, a lamp.
	post(out, "CageRope", u, y + 8.4, v, 24, 0.3, "#8a7a62", "Fabric", { lod = "both" })
	box(out, "CageWheel", "Cylinder", u, y + 9.3, v, 0.4, 1.8, 1.8, BRASS, "Metal", { lod = "near" })
	box(out, "CageLever", "Block", u + 2.3, y + 3, v - 1.6, 0.3, 1.8, 0.3, BRASS, "Metal", { lod = "near", rz = -0.4 })
	box(out, "CageKnob", "Ball", u + 2.65, y + 3.9, v - 1.6, 0.6, 0.6, 0.6, "#8c2f2a", "SmoothPlastic", { lod = "near" })
	lantern(out, u, y + 8, v, 0.9, true, { range = 16, brightness = 1.4, colour = "#ffc27a" })
end

-- ---- The vault ---------------------------------------------------------------------------------------

-- The Comet stands at the room's middle, nose toward the tunnel (+u); the way in is at -v.
Caves.VAULT_IN = { x = Caves.ROOMS.vault.x, y = Caves.ROOMS.vault.y + 3, z = Caves.ROOMS.vault.z - 31, yaw = math.pi }
-- Out of time: back on foot beside the lever, facing it.
Caves.VAULT_AGAIN = { x = Caves.ROOMS.vault.x - 17, y = Caves.ROOMS.vault.y + 3, z = Caves.ROOMS.vault.z - 19, yaw = math.atan2(-4, -4) }
Caves.VAULT_BACK = Caves.at("vault", 0, 3.4, -36)
Caves.LEVER = Caves.at("vault", -13, 3.4, -15)
Caves.CAR = Caves.at("vault", 2, 0, 0)
Caves.SLED = Caves.at("vault", 17, 0, -20)

local function sled(out: Out, u: number, y: number, v: number, ry: number)
	local c, s = math.cos(ry), math.sin(ry)
	local function at(a: number, b: number): (number, number)
		return u + a * c + b * s, v - a * s + b * c
	end
	local function b(n: string, sh: string, a: number, yy: number, q: number, w: number, h: number, d: number, col: string, m: string, extra: any?)
		local x, z = at(a, q)
		local p = box(out, n, sh, x, y + yy, z, w, h, d, col, m, extra)
		p.ry = ry + (p.ry or 0)
		p.lod = p.lod or "near"
		return p
	end
	for _, e in { -1, 1 } do
		b("SledRunner", "Block", e * 1.6, 0.25, 0, 0.3, 0.4, 10, WOOD, "Wood")
		b("SledCurl", "Block", e * 1.6, 0.85, 5.3, 0.3, 1.7, 0.35, WOOD, "Wood", { rx = 0.6 })
		for k = 0, 3 do
			b("SledStrut", "Block", e * 1.6, 0.9, -3.8 + k * 2.4, 0.25, 1.2, 0.3, WOOD_DARK, "Wood")
		end
		b("SledHandle", "Block", e * 1.4, 2.7, -4.9, 0.25, 3.4, 0.3, WOOD, "Wood", { rx = -0.25 })
	end
	for k = 0, 8 do
		b("SledSlat", "Block", 0, 1.55, -4 + k, 3.6, 0.16, 0.7, if k % 2 == 0 then WOOD else "#8a6440", "WoodPlanks")
	end
	b("SledBar", "Block", 0, 4.2, -5.3, 3.2, 0.25, 0.3, WOOD, "Wood")
	-- Its load, iced over: a crate with Holt's letters, bedrolls, a coil of rope, an axe.
	b("SledCrate", "Block", 0, 2.7, -2, 3, 2.1, 2.8, "#8a6a44", "WoodPlanks", { solid = true })
	b("SledCrateLid", "Block", 0, 3.85, -2, 3.2, 0.24, 3, WOOD_DARK, "Wood")
	b("SledInitials", "Block", -1.56, 2.7, -2, 2.3, 1.4, 0.08, "#4d3221", "Wood", { ry = HALF_PI, text = "E. HOLT", tc = "#ffe9b0", font = "LuckiestGuy" })
	b("SledInitials", "Block", 1.56, 2.7, -2, 2.3, 1.4, 0.08, "#4d3221", "Wood", { ry = -HALF_PI, text = "E. HOLT", tc = "#ffe9b0", font = "LuckiestGuy" })
	for k = 0, 2 do
		b("Bedroll", "Cylinder", (k - 1) * 0.02, 2.15 + (if k == 2 then 0.9 else 0), 0.6 + (k % 2) * 1.2 + (if k == 2 then 0.6 else 0), 3, 1.1, 1.1, ({ "#8c2f2a", "#4a5a3a", "#6f5a3e" })[k + 1], "Fabric")
	end
	b("SledRope", "Cylinder", 0.4, 1.85, 3.2, 0.5, 1.8, 1.8, "#c4a878", "Fabric", { rz = HALF_PI })
	b("SledRopeHole", "Cylinder", 0.4, 1.9, 3.2, 0.52, 0.8, 0.8, "#6f5a3e", "Fabric", { rz = HALF_PI, lod = "fine" })
	b("SledIce", "Block", 0, 2.4, -1.4, 3.9, 3.6, 6.4, "#bfe8fa", "Glass", { t = 0.66 })
	b("SledDrift", "Ball", -1.4, 0, 2, 7, 1.6, 9, SNOW, "Snow")
	for k = 0, 3 do
		local x, z = at(-1.9 + k * 1.25, -3.8 + (k % 2) * 4.4)
		spike(out, "SledIcicle", x, y + 1.45, z, 0.8 + 0.4 * hash(k, 3), 0.35, false, nil, "fine")
	end
end

local function vault(): Out
	local out: Out = {}
	local R = 38
	-- The floor: smooth old ice over rock, swept snow round its edge.
	box(out, "VaultFloor", "Cylinder", 0, -1, 0, 2, R * 2 + 12, R * 2 + 12, "#6d9fbd", "Ice", { lod = "both", rz = HALF_PI, solid = true })
	-- The dome: a ring of blue slabs, one leaning ring over it, a cap; the tunnel's mouth at +u, the
	-- crack you came through at -v.
	local n = 20
	for k = 0, n - 1 do
		local a = k / n * math.pi * 2
		local cu, cv = math.cos(a), math.sin(a)
		local yaw = math.atan2(cu, cv)
		local mouth = cu > 0.93
		if not mouth then
			box(out, "VaultWall", "Block", cu * (R + 4), 9, cv * (R + 4), 14.4, 24, 8, pick(ICE_DEEP, k, 3), "Glacier", { lod = "both", ry = yaw + (hash(k, 5) - 0.5) * 0.1, rx = -0.12 - 0.1 * hash(k, 7), solid = true })
			if k % 3 ~= 1 then
				box(out, "VaultRib", "Block", cu * (R - 0.5), 7, cv * (R - 0.5), 4, 20, 3.4, pick(ICE_PALE, k, 9), "Ice", { lod = "near", ry = yaw + 0.5, rx = -0.16, t = 0.06, solid = true })
			end
			box(out, "WallDrift", "Ball", cu * (R - 1.6), -0.2, cv * (R - 1.6), 13, 2.8, 6, SNOW, "Snow", { lod = "near", ry = yaw })
		end
		box(out, "VaultDome", "Block", cu * (R - 5), 25.5, cv * (R - 5), 14, 20, 7, pick(ICE_DEEP, k, 11), "Glacier", { lod = "both", ry = yaw, rx = -0.9, solid = false })
		if k % 2 == 0 then
			spike(out, "DomeIcicle", cu * 21, 31, cv * 21, 6 + 7 * hash(k, 13), 1.6, false, nil, "near")
			spike(out, "DomeIcicle", cu * 11, 33, cv * 11, 5 + 6 * hash(k, 15), 1.4, false, ICE_PALE[2], "near")
		end
	end
	box(out, "VaultCap", "Cylinder", 0, 36, 0, 5, 56, 56, ICE_DEEP[3], "Glacier", { lod = "both", rz = HALF_PI })
	for _, a in { 0.75, 2.2, 3.1, 4.2 } do
		crystals(out, math.cos(a) * 30, 0, math.sin(a) * 30, 1.9, math.floor(a * 10), true)
	end
	-- The tunnel's mouth: two leaning pillars and a lintel (its curtain of ice is client/Vale's).
	for _, e in { -1, 1 } do
		box(out, "MouthPillar", "Block", R + 2, 8.5, e * 17.6, 9, 21, 7, ICE_DEEP[2], "Glacier", { lod = "both", rx = -e * 0.1, solid = true })
	end
	box(out, "MouthLintel", "Block", R + 2, 21.5, 0, 9, 7, 40, ICE_DEEP[1], "Glacier", { lod = "both", rx = 0.05 })
	for k = -4, 4 do
		spike(out, "MouthIcicle", R - 2.6, 18.6, k * 3, 2 + 2.6 * hash(k + 9, 17), 1.1, false, nil, "near")
	end
	-- The crack back to the crevasses.
	box(out, "BackGap", "Block", 0, 4.4, -R + 0.6, 4.4, 9, 0.6, "#5fb8e6", "Neon", { lod = "near", t = 0.25, light = { range = 18, brightness = 1.2, colour = GLOW } })
	for _, e in { -1, 1 } do
		box(out, "BackJamb", "Block", e * 4, 5, -R + 0.4, 4.4, 12, 3, ICE_DEEP[3], "Glacier", { lod = "near", rz = -e * 0.13, solid = true })
	end
	box(out, "BackLintel", "Block", 0, 11, -R + 0.4, 11, 4, 3, ICE_DEEP[2], "Glacier", { lod = "near", rz = -0.07 })
	-- The Comet's stand: the garage he laid out down here in 1931. A round of timber decking, a brass rim.
	local C = { u = Caves.CAR.x - Caves.ROOMS.vault.x, v = 0 }
	box(out, "DeckRim", "Cylinder", C.u, 0.03, C.v, 0.1, 27, 27, BRASS, "Metal", { lod = "near", rz = HALF_PI })
	box(out, "Deck", "Cylinder", C.u, 0.06, C.v, 0.12, 26, 26, "#6b4a2e", "WoodPlanks", { lod = "near", rz = HALF_PI })
	-- The lever: an iron stand with a brass quadrant (its arm is client/Vale's).
	local lu, lv = Caves.LEVER.x - Caves.ROOMS.vault.x, Caves.LEVER.z - Caves.ROOMS.vault.z
	post(out, "LeverFoot", lu, 0, lv, 0.4, 3.4, IRON, "Metal", { lod = "near", solid = true })
	box(out, "LeverStand", "Block", lu, 1.7, lv, 1.4, 2.8, 1.8, "#7a3b2a", "CorrodedMetal", { lod = "near", solid = true })
	box(out, "LeverQuadrant", "Cylinder", lu, 3.1, lv, 0.3, 2.2, 2.2, BRASS, "Metal", { lod = "near" })
	box(out, "LeverPlate", "Block", lu - 0.72, 1.9, lv, 1.5, 0.9, 0.06, "#1f3a4d", "Metal", { lod = "near", ry = HALF_PI, text = "ICE GATE", tc = "#ffe9b0", font = "LuckiestGuy" })
	rod(out, "LeverPipe", { lu, 0.3, lv + 0.8 }, { lu + 6, 0.2, lv + 8.4 }, 0.4, "#7a3b2a", "CorrodedMetal", { lod = "near" })
	-- His workbench and tools, the Alpine Cup, fuel drums, crates, the workshop sign.
	local bu, bv = -22, 17
	box(out, "BenchTop", "Block", bu, 3.1, bv, 4, 0.4, 13, WOOD, "WoodPlanks", { lod = "near", ry = 0.7, solid = true })
	for _, e in { -1, 1 } do
		box(out, "BenchLeg", "Block", bu + math.sin(0.7) * e * 5.6, 1.45, bv + math.cos(0.7) * e * 5.6, 3.4, 2.9, 0.6, WOOD_DARK, "Wood", { lod = "near", ry = 0.7 })
	end
	local function onBench(k: number, side: number?): (number, number)
		return bu + math.sin(0.7) * k + (side or 0) * math.cos(0.7), bv + math.cos(0.7) * k - (side or 0) * math.sin(0.7)
	end
	do
		local cu, cv = onBench(-3.6)
		post(out, "CupBase", cu, 3.3, cv, 0.5, 1.5, "#2a1c16", "Wood", { lod = "near" })
		post(out, "CupStem", cu, 3.8, cv, 0.8, 0.4, GOLD, "Metal", { lod = "near" })
		box(out, "CupBowl", "Ball", cu, 5.4, cv, 1.8, 2.2, 1.8, GOLD, "Metal", { lod = "near", light = { range = 14, brightness = 1.2, colour = GOLD } })
		post(out, "CupLip", cu, 6, cv, 0.24, 1.9, "#ffe08a", "Metal", { lod = "near" })
		for _, e in { -1, 1 } do
			box(out, "CupHandle", "Cylinder", cu + e * 1.05 * math.cos(0.7), 5.3, cv - e * 1.05 * math.sin(0.7), 0.16, 1.2, 1.2, GOLD, "Metal", { lod = "fine", ry = 0.7 + HALF_PI })
		end
		local pu, pv = onBench(-3.6, 2.1)
		box(out, "CupPlate", "Block", pu, 2.5, pv, 3.6, 0.9, 0.1, BRASS, "Metal", { lod = "near", ry = 0.7 - HALF_PI, text = "ALPINE CUP 1931", tc = "#2a1c10", ts = "none", font = "LuckiestGuy" })
	end
	for k = 0, 4 do
		local tu, tv = onBench(-1 + k * 1.3, 0.3 * (k % 2))
		box(out, "Spanner", "Block", tu, 3.36, tv, 0.3, 0.12, 1.9 - k * 0.2, "#9aa4ad", "Metal", { lod = "fine", ry = 0.7 + HALF_PI + 0.15 * k })
	end
	do
		local tu, tv = onBench(4.8)
		box(out, "ToolChest", "Block", tu, 4, tv, 2, 1.4, 2.6, "#8c2f2a", "Metal", { lod = "near", ry = 0.7 })
		box(out, "ToolChestLid", "Block", tu, 4.8, tv, 2.1, 0.2, 2.7, "#6e2323", "Metal", { lod = "near", ry = 0.7 })
		box(out, "ToolChestLatch", "Block", tu + 1.03 * math.cos(0.7), 4.3, tv - 1.03 * math.sin(0.7), 0.08, 0.4, 0.5, BRASS, "Metal", { lod = "fine", ry = 0.7 })
	end
	for k, q in { { -27, 6 }, { -29.4, 8.4 }, { -28.8, 4 } } do
		local tall = 4.2
		post(out, "FuelDrum", q[1], 0, q[2], tall, 2.6, ({ "#2f5a4a", "#7a3b2a", "#2f5a4a" })[k], "CorrodedMetal", { lod = "near", solid = true })
		for _, h in { 0.1, tall / 2 - 0.1, tall - 0.3 } do
			post(out, "DrumHoop", q[1], h, q[2], 0.24, 2.78, "#4a4540", "CorrodedMetal", { lod = "near" })
		end
		box(out, "DrumSnow", "Ball", q[1], tall, q[2], 2.5, 0.6, 2.5, SNOW, "Snow", { lod = "fine" })
	end
	for k, q in { { 14, 24, 3.4, 0.2 }, { 18.6, 25.6, 2.8, 0.6 }, { 15.8, 24.6, 2.4, 0.9 } } do
		local y = if k == 3 then 3.4 else 0
		box(out, "SpareCrate", "Block", q[1], y + q[3] / 2, q[2], q[3], q[3], q[3], "#8a6a44", "WoodPlanks", { lod = "near", ry = q[4], solid = true })
		for _, h in { 0.18, q[3] - 0.18 } do
			box(out, "CrateBand", "Block", q[1], y + h, q[2], q[3] + 0.16, 0.34, q[3] + 0.16, WOOD_DARK, "Wood", { lod = "fine", ry = q[4] })
		end
	end
	-- (Spare tyres stacked by them.)
	for k = 0, 2 do
		post(out, "SpareTyre", 23, k * 0.95, 21, 0.9, 3.4, "#24272b", "Rubber", { lod = "near", solid = true })
		post(out, "SpareHub", 23, k * 0.95 + 0.03, 21, 0.92, 1.7, "#c5ccd2", "Metal", { lod = "fine" })
	end
	-- The banner over the back: his name, the year.
	for _, e in { -1, 1 } do
		post(out, "BannerPole", -26 - e * 2.85, 0, -18 + e * 4.1, 12, 0.4, WOOD_DARK, "Wood", { lod = "near" })
	end
	box(out, "Banner", "Block", -26, 9.2, -18, 9.6, 4.6, 0.2, "#1f3a4d", "Fabric", { lod = "near", shade = true, ry = math.pi + 0.963, text = "THE SILVER COMET", tc = "#ffe9b0", font = "LuckiestGuy" })
	-- Holt's sled, found and dragged this far.
	sled(out, Caves.SLED.x - Caves.ROOMS.vault.x, 0, Caves.SLED.z - Caves.ROOMS.vault.z, 0.7)
	-- Lanterns round the deck.
	for k = 0, 5 do
		local a = k / 6 * 6.28 + 0.5
		lantern(out, C.u + math.cos(a) * 15.4, 0, C.v + math.sin(a) * 15.4, 1.2, false, if k % 2 == 0 then { range = 22, brightness = 1.4, colour = "#ffc27a" } else nil)
	end
	return out
end

-- ---- The escape tunnel -------------------------------------------------------------------------------

-- (75, not 60: played in Studio 2026-12-26, one bad knock cost the whole minute.)
Caves.ESCAPE_TIME = 75
Caves.TUNNEL_HALF = 14
export type Step = { x: number, y: number, z: number, yaw: number, s: number, bend: number }
Caves.PATH = {} :: { Step }
do
	-- Switchbacks: five rows, each weaving a little its own way, joined by hairpins.
	local ROW, GAP, ROWS = 300, 92, 5
	local pts: { { number } } = {}
	for k = -4, -1 do
		table.insert(pts, { k * 7 - 6, 0 })
	end
	for r = 0, ROWS - 1 do
		local right = r % 2 == 0
		local amp, waves = ({ 14, -22, 20, -16, 12 })[r + 1], ({ 1, 1, 2, 1, 1 })[r + 1]
		for k = 0, 60 do
			local t = k / 60
			local u = if right then t * ROW else (1 - t) * ROW
			table.insert(pts, { u, r * GAP + amp * (1 - math.cos(t * waves * 2 * math.pi)) / 2 })
		end
		if r < ROWS - 1 then
			for k = 1, 23 do
				local a = k / 24 * math.pi
				local e = if right then 1 else -1
				table.insert(pts, { (if right then ROW else 0) + e * math.sin(a) * GAP / 2, r * GAP + GAP / 2 - math.cos(a) * GAP / 2 })
			end
		end
	end
	for k = 1, 5 do
		table.insert(pts, { ROW + k * 9, (ROWS - 1) * GAP })
	end
	-- Evenly spaced along it.
	local STEP = 10
	local r = Caves.ROOMS.tunnel
	local at, left = { pts[1][1], pts[1][2] }, STEP
	local flat: { { number } } = { { at[1], at[2] } }
	for i = 2, #pts do
		local b = pts[i]
		while true do
			local dx, dz = b[1] - at[1], b[2] - at[2]
			local d = math.sqrt(dx * dx + dz * dz)
			if d < left then
				left -= d
				at = { b[1], b[2] }
				break
			end
			at = { at[1] + dx / d * left, at[2] + dz / d * left }
			left = STEP
			table.insert(flat, { at[1], at[2] })
		end
	end
	local RISE = 84
	for i, p in flat do
		local a, b = flat[math.max(1, i - 1)], flat[math.min(#flat, i + 1)]
		-- (Level where it leaves the vault, then climbing all the way.)
		local t = math.clamp((i - 6) / (#flat - 6), 0, 1)
		table.insert(Caves.PATH, { x = r.x + p[1], y = r.y + t * RISE, z = r.z + p[2], yaw = math.atan2(b[1] - a[1], b[2] - a[2]), s = (i - 1) * STEP, bend = 0 })
	end
	for i = 2, #Caves.PATH - 1 do
		local d = Caves.PATH[i + 1].yaw - Caves.PATH[i - 1].yaw
		d = (d + math.pi) % (2 * math.pi) - math.pi
		Caves.PATH[i].bend = d / (2 * STEP)
	end
	Caves.TUNNEL_LENGTH = (#flat - 1) * STEP
end
Caves.TUNNEL_END = Caves.PATH[#Caves.PATH - 1]
-- The nearest step of the tunnel to (x, z) at about height y: its number.
function Caves.stepAt(x: number, y: number, z: number): number
	local best, d2 = 1, math.huge
	for i, p in Caves.PATH do
		local d = (x - p.x) ^ 2 + (z - p.z) ^ 2 + 9 * (y - p.y) ^ 2
		if d < d2 then
			best, d2 = i, d
		end
	end
	return best
end
-- The ice that comes down as you come up to it: which step, how far to the side (+: to the right of
-- the way out, i.e. toward -bend) and how big. Always on one side of the way, the other left clear.
Caves.FALLS = {} :: { { step: number, side: number, size: number } }
do
	local k = 0
	for i = 14, #Caves.PATH - 8, 11 do
		k += 1
		local b = Caves.PATH[i].bend
		-- (On a bend, the outside of it; on a straight, one side then the other.)
		local side = if math.abs(b) > 0.006 then (if b > 0 then -1 else 1) else (if k % 2 == 0 then 1 else -1)
		table.insert(Caves.FALLS, { step = i, side = side * 8, size = 7 + 1.5 * hash(k, 3) })
	end
end
-- A block of it lying in the tunnel, in the world.
function Caves.fallAt(k: number): { x: number, y: number, z: number, yaw: number, size: number }
	local f = Caves.FALLS[k]
	local p = Caves.PATH[f.step]
	-- (To the right of someone facing yaw: (-cos, sin) on (x, z) as z runs ahead at yaw 0.)
	return { x = p.x - math.cos(p.yaw) * f.side, y = p.y, z = p.z + math.sin(p.yaw) * f.side, yaw = p.yaw, size = f.size }
end

local function tunnel(): Out
	local out: Out = {}
	local r = Caves.ROOMS.tunnel
	local H = Caves.TUNNEL_HALF
	local n = #Caves.PATH
	for i, p in Caves.PATH do
		local u, y, v = p.x - r.x, p.y - r.y, p.z - r.z
		local c, s = math.cos(p.yaw), math.sin(p.yaw)
		local function at(a: number, b: number): (number, number) -- (a across, b along)
			return u + a * c + b * s, v - a * s + b * c
		end
		local nx = Caves.PATH[math.min(n, i + 1)]
		local pv = Caves.PATH[math.max(1, i - 1)]
		local pitch = -math.atan2(nx.y - pv.y, if i == 1 or i == n then 10 else 20)
		local wide = 10 * (1 + math.abs(p.bend) * (H + 4)) + 1.4
		-- (Every other slab a hair lower: where they overlap on a bend they'd flicker level.)
		box(out, "TunnelFloor", "Block", u, y - 1 - (i % 2) * 0.03, v, H * 2 + 8, 2, wide, "#9fcbe2", "Ice", { lod = "both", ry = p.yaw, rx = pitch, solid = true })
		for _, e in { -1, 1 } do
			local seed = i * 2 + (if e > 0 then 1 else 0)
			-- (The wall on the outside of a bend is longer.)
			local len = 10 * (1 - e * p.bend * (H + 5)) + 3.4
			len = math.clamp(len, 5, 26)
			local wu, wv = at(e * (H + 3.4), 0)
			box(out, "TunnelWall", "Block", wu, y + 7, wv, 6, 18, len, pick(ICE_DEEP, seed, 3), "Glacier", { lod = "both", ry = p.yaw + (hash(seed, 5) - 0.5) * 0.08, rz = e * (0.14 + 0.08 * hash(seed, 7)), solid = true })
			local ru, rv = at(e * (H - 4.6), 0)
			box(out, "TunnelShoulder", "Block", ru, y + 17.4, rv, 13, 5, len, pick(ICE_DEEP, seed, 9), "Glacier", { lod = "both", ry = p.yaw, rz = -e * 0.55 })
			if i % 2 == (if e > 0 then 0 else 1) then
				local bu, bv = at(e * (H - 0.6), 1)
				box(out, "TunnelBank", "Ball", bu, y - 0.1, bv, 4.4, 2.2, 14, SNOW, "Snow", { lod = "near", ry = p.yaw })
			end
			if hash(seed, 11) < 0.34 and i % 4 ~= 2 then
				local bu, bv = at(e * (H - 0.4), (hash(seed, 13) - 0.5) * 6)
				box(out, "TunnelRib", "Block", bu, y + 6, bv, 3, 15, 3, pick(ICE_PALE, seed, 15), "Ice", { lod = "near", ry = p.yaw + 0.6, rz = e * 0.18, t = 0.06 })
			end
		end
		box(out, "TunnelRoof", "Block", u, y + 21, v, 17, 4, wide, pick(ICE_DEEP, i, 17), "Glacier", { lod = "both", ry = p.yaw + (hash(i, 19) - 0.5) * 0.12, rz = (hash(i, 21) - 0.5) * 0.16 })
		for q = 0, 1 do
			local iu, iv = at((hash(i, 23 + q) - 0.5) * 17, (q - 0.5) * 5)
			spike(out, "TunnelIcicle", iu, y + 17.6, iv, 1.6 + 3 * hash(i, 27 + q), 0.9, false, nil, if q == 0 then "near" else "fine")
		end
		-- Vale's lanterns, hung along the outside of every bend and down one wall of each straight.
		if i % 4 == 2 then
			local e = if p.bend > 0.004 then -1 elseif p.bend < -0.004 then 1 else (if i % 8 == 2 then 1 else -1)
			-- (+a is to the left of the way at yaw 0: the outside of a left-hand bend is -a.)
			local lu, lv = at(-e * -(H - 1.4), 0)
			local hu, hv = at(-e * -(H + 1), 0)
			rod(out, "LanternArm", { hu, y + 9.4, hv }, { lu, y + 9.2, lv }, 0.24, IRON, "Metal", { lod = "near" })
			lantern(out, lu, y + 9.2, lv, 1.2, true, { range = 30, brightness = 1.7, colour = "#ffc27a" })
		elseif i % 8 == 4 then
			local cu, cv = at((if hash(i, 31) < 0.5 then -1 else 1) * (H - 0.6), 0)
			crystals(out, cu, y + 0.4, cv, 1.1, i, i % 16 == 4)
		end
	end
	-- Daylight at the end of it.
	local e = Caves.PATH[n]
	local eu, ey, ev = e.x - r.x, e.y - r.y, e.z - r.z
	local fu, fv = math.sin(e.yaw), math.cos(e.yaw)
	box(out, "DayLight", "Block", eu + fu * 7, ey + 10, ev + fv * 7, 34, 26, 1, "#f3fbff", "Neon", { lod = "both", ry = e.yaw, light = { range = 50, brightness = 3, colour = "#eaf6ff" } })
	return out
end

-- ---- All of it -----------------------------------------------------------------------------------------

-- A room's still pieces, round its frame.
Caves.MAKE = { steam = steam, crev = crevasse, vault = vault, tunnel = tunnel } :: { [string]: () -> Out }
local Wing: any = nil
function Caves.pieces(id: string): Out
	if id == "ball" or id == "cellar" then
		if Wing == nil then
			Wing = shared("ValeWing")
		end
		return Kit.dressSigns((Wing :: any)[id]())
	end
	return Kit.dressSigns(Caves.MAKE[id]())
end
-- The rooms as spots, for the preview and check tools.
function Caves.spots(): { any }
	local out = {}
	for id, r in Caves.ROOMS do
		table.insert(out, { x = r.x, z = r.z, y = r.y + 0.6, yaw = 0, kind = `vale{id}`, make = function()
			return Caves.pieces(id)
		end })
	end
	table.sort(out, function(a, b)
		return a.kind < b.kind
	end)
	return out
end

return Caves
