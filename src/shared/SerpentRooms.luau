--!strict
-- Inside the Temple of the Stone Serpent (shared/Serpent has the rules): its rooms, each a
-- hollow of its own far under the Lost Valley, stepped into behind a fade (client/Serpent builds a
-- room as you're about to go in and clears it once you've gone). A room is a frame { x, y, z } whose z
-- runs from the way in to the way out; everything's a list of pieces in shared/IslandKit's shape
-- (u = x, v = z). What moves (slabs, stones, the balance, the boulder, water, doors) is a list of its
-- own, round its own middle.
--
--   walls     a hall of six pairs of serpent blocks that slam out of the walls
--   idol      the idol on its altar, nine stones on stands, a bronze balance between them
--   boulder   a run downhill with four forks, half of the branches walled up
--   cisterns  three great stone cisterns at the foot of a shaft, the way out high above
--   (the last three are drawn in shared/SerpentDeep, the drive out in shared/SerpentCoil)

local function shared(name: string): any
	local env = (getfenv(1) :: any)
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end
local Kit = shared("IslandKit")
local Temple = shared("ValleyTemple")
local Serpent = shared("Serpent")

local Rooms = {}

type Piece = { [string]: any }
type Out = { Piece }
export type Room = { x: number, y: number, z: number, half: number, z0: number, z1: number, low: number, high: number }

local box, post, rod, hash = Kit.box, Kit.post, Kit.rod, Kit.hash
local HALF_PI = math.pi / 2
local STONE, DARK, JADE, GOLD, MOSS = Temple.STONE, Temple.DARK, Temple.JADE, Temple.GOLD, Temple.MOSS
local GROUT = "#57523f"
local BRONZE, BRONZE_D = "#8a6a34", "#6b5128"
local ROOT = { "#6a5238", "#5b4630" }
local CLAY = { "#a8623c", "#94532f", "#b9744a" }
local WATER = "#3fc7ba"
Rooms.WATER = WATER
Rooms.DOOR_W, Rooms.DOOR_H = 10, 14

-- ---- Where each room is ------------------------------------------------------------------------------

Rooms.ROOMS = {} :: { [string]: Room }
do
	local function room(id: string, x: number, y: number, z: number, half: number, z0: number, z1: number, low: number, high: number)
		Rooms.ROOMS[id] = { x = x, y = y, z = z, half = half, z0 = z0, z1 = z1, low = low, high = high }
	end
	room("walls", -6300, -110, 6400, 42, -8, 156, -8, 34)
	room("idol", -6420, -110, 6400, 42, -8, 96, -8, 46)
	room("boulder", -6540, -90, 6300, 38, -8, 470, -56, 30)
	room("cisterns", -6660, -190, 6400, 40, -8, 86, -12, 84)
	room("watchers", -6780, -110, 6400, 42, -8, 170, -8, 42)
	room("halls", -6940, -110, 6400, 106, -8, 148, -8, 40)
	room("heart", -7110, -110, 6400, 52, -8, 138, -8, 46)
	-- (The way out, with the Basilisk: shared/SerpentCoil.)
	room("coil", -6700, -290, 7000, 78, -8, 151, -12, 186)
end
function Rooms.where(x: number, y: number, z: number): string?
	if y > -40 then
		return nil
	end
	for id, r in Rooms.ROOMS do
		if math.abs(x - r.x) <= r.half and z >= r.z + r.z0 and z <= r.z + r.z1 and y >= r.y + r.low and y <= r.y + r.high then
			return id
		end
	end
	return nil
end
function Rooms.at(id: string, u: number, y: number, v: number): { x: number, y: number, z: number }
	local r = Rooms.ROOMS[id]
	return { x = r.x + u, y = r.y + y, z = r.z + v }
end
function Rooms.into(id: string, x: number, y: number, z: number): (number, number, number)
	local r = Rooms.ROOMS[id]
	return x - r.x, y - r.y, z - r.z
end

-- ---- Building blocks ---------------------------------------------------------------------------------

local function pick(list: { string }, a: number, b: number): string
	return list[math.floor(hash(a, b) * #list) + 1]
end
local function flat(_v: number): number
	return 0
end

-- A floor of worn flagstones over dark grout, its tops at y (fall: how it drops with v).
local function floor(out: Out, u0: number, u1: number, v0: number, v1: number, y: number, seed: number, size: number?)
	local S = size or 8
	box(out, "FloorBed", "Block", (u0 + u1) / 2, y - 2.1, (v0 + v1) / 2, u1 - u0, 4, v1 - v0, GROUT, "Slate", { lod = "near", solid = true })
	local nu, nv = math.max(1, math.floor((u1 - u0) / S + 0.5)), math.max(1, math.floor((v1 - v0) / S + 0.5))
	local du, dv = (u1 - u0) / nu, (v1 - v0) / nv
	for i = 0, nu - 1 do
		for j = 0, nv - 1 do
			local r = hash(seed + i * 7, j * 13 + 5)
			local u, v = u0 + (i + 0.5) * du, v0 + (j + 0.5) * dv
			box(out, "Flagstone", "Block", u, y - 0.3 + r * 0.06, v, du - 0.35, 0.6, dv - 0.35, pick(STONE, seed + i, j), "Limestone", { lod = "near", solid = true })
			if r < 0.12 then
				box(out, "FloorMoss", "Egg", u + du * 0.4, y - 0.05, v + dv * (r * 6 - 0.4), 3 + r * 14, 0.35, 2 + r * 9, pick(MOSS, i, j), "Grass", { lod = "fine" })
			end
		end
	end
end

-- A root or vine hanging from (u, y, v), len long, its leaves in pairs.
local function hanging(out: Out, u: number, y: number, v: number, len: number, seed: number, leafy: boolean)
	local n = math.max(2, math.floor(len / 3.4))
	local pu, pv = u, v
	for k = 1, n do
		local qu, qv = u + (hash(seed, k) - 0.5) * 1.3, v + (hash(k, seed) - 0.5) * 1.3
		rod(out, "HangingRoot", { pu, y - (k - 1) * len / n, pv }, { qu, y - k * len / n, qv }, 0.42 - 0.2 * k / n, if leafy then "#4a7d31" else pick(ROOT, seed, k), "Wood", { lod = if k <= 2 then "near" else "fine" })
		if leafy then
			for _, s in { -1, 1 } do
				box(out, "RootLeaf", "Egg", qu + s * 0.6, y - k * len / n + 0.5, qv, 1.3, 0.3, 0.8, pick(MOSS, seed + s, k), "Grass", { lod = "fine", rz = s * -0.6, ry = hash(seed, k + 9) * 3 })
			end
		end
		pu, pv = qu, qv
	end
end

-- A wall from a to b ({ u, v } each) with the room on `to`'s side of it: courses of big worn stones, a
-- plinth, a painted frieze and a cornice. H tall over the ground (g: its height at v).
type WallOpts = { g: ((number) -> number)?, frieze: boolean?, thick: number?, foot: number?, plain: boolean? }
local function wall(out: Out, a: { number }, b: { number }, H: number, to: { number }, seed: number, opts: WallOpts?)
	local o: WallOpts = opts or {}
	local g: (number) -> number = if o.g then o.g else flat
	local du, dv = b[1] - a[1], b[2] - a[2]
	local len = math.sqrt(du * du + dv * dv)
	if len < 0.5 then
		return
	end
	du, dv = du / len, dv / len
	local nu, nv = dv, -du
	if (to[1] - a[1]) * nu + (to[2] - a[2]) * nv < 0 then
		nu, nv = -nu, -nv
	end
	local ry = math.atan2(-dv, du)
	local T = o.thick or 4
	local drop = math.abs(g(a[2]) - g(b[2]))
	-- (at: along the wall; off: out from its face into the room.)
	local function put(n: string, s: string, at: number, y: number, off: number, w: number, h: number, d: number, c: string, m: string, lod: string, extra: any?): Piece
		local v = a[2] + dv * at + nv * off
		local e = extra or {}
		e.lod = lod
		local p = box(out, n, s, a[1] + du * at + nu * off, g(a[2] + dv * at) + y, v, w, h, d, c, m, e)
		p.ry = (p.ry or 0) + ry
		return p
	end
	local foot = o.foot or 0
	put("WallCore", "Block", len / 2, (H + foot) / 2 - 1 - drop / 2 + drop / 2, -T / 2, len + 0.2, H - foot + 2 + drop, T, "#8b8468", "Cobblestone", "near", { solid = true })
	if o.plain then
		return
	end
	-- Bays of about 13 studs: a pilaster at each end, big stones between.
	local bays = math.max(1, math.floor(len / 13 + 0.5))
	local W = len / bays
	for i = 0, bays - 1 do
		local mid = (i + 0.5) * W
		put("WallPlinth", "Block", mid, foot + 1, 0.55, W + 0.1, 2.4, 1.3, STONE[4], "Limestone", "near", { solid = true })
		put("WallCornice", "Block", mid, H - 1, 0.7, W + 0.1, 2, 1.7, STONE[3], "Limestone", "near")
		if o.frieze ~= false then
			put("WallFrieze", "Block", mid, H - 4.4, 0.2, W + 0.1, 3.6, 0.7, DARK, "Slate", "near")
			-- (A stepped key pattern in jade and gold.)
			local n = math.max(2, math.floor(W / 4.4))
			for k = 0, n - 1 do
				local at = i * W + (k + 0.5) * W / n
				local c = if (i * n + k) % 2 == 0 then JADE[1] else GOLD
				put("FriezeKey", "Block", at - 0.7, H - 4.4, 0.55, 0.8, 2.6, 0.4, c, "Slate", "near")
				put("FriezeKey", "Block", at + 0.3, H - 5.3, 0.55, 1.4, 0.8, 0.4, c, "Slate", "fine")
				put("FriezeKey", "Block", at + 0.6, H - 4.1, 0.55, 0.8, 1.6, 0.4, c, "Slate", "fine")
			end
		end
		local top = H - (if o.frieze ~= false then 6.6 else 2.2)
		local tall = top - foot - 2.4
		local rows = if tall < 1 then 0 else math.max(1, math.floor(tall / 4.2))
		for r = 0, rows - 1 do
			local h = tall / rows
			local cut = 0.3 + 0.4 * hash(seed + i * 3, r)
			for q = 0, 1 do
				local w = W * (if q == 0 then cut else 1 - cut)
				local at = i * W + (if q == 0 then w / 2 else W * cut + w / 2)
				local out_ = 0.15 + 0.5 * hash(seed + i, r * 5 + q)
				put("WallStone", "Block", at, foot + 2.4 + (r + 0.5) * h, out_ / 2, w - 0.35, h - 0.35 - seed % 7 * 0.031, out_ + 0.5, pick(STONE, seed + i * 5 + q, r), "Limestone", "near")
			end
		end
		local r = hash(seed + i, 77)
		if r < 0.55 then
			for q = 0, 2 do
				local z = hash(seed + q, i * 3)
				put("WallMoss", "Egg", mid + (r - 0.27) * W + (q - 1) * 1.7, foot + 2.25 + (z - 0.5) * 0.3, 0.95, 2 + z * 1.6, 0.6 + z * 0.5, 1.5, pick(MOSS, seed + q, i), "Grass", if q == 1 then "near" else "fine")
			end
		end
		if r > 0.35 then
			local at = mid + (r - 0.7) * W
			hanging(out, a[1] + du * at + nu * 1.6, g(a[2] + dv * at) + H - 1.6, a[2] + dv * at + nv * 1.6, 4 + r * H * 0.4, seed + i, r > 0.6)
		end
	end
end

-- A ceiling of stone beams under dark slabs, its underside at y.
local function ceiling(out: Out, u0: number, u1: number, v0: number, v1: number, y: number, seed: number, step: number?)
	box(out, "CeilingSlab", "Block", (u0 + u1) / 2, y + 2, (v0 + v1) / 2, u1 - u0 + 6, 4, v1 - v0 + 6, "#6f6a53", "Slate", { lod = "near", solid = true })
	local S = step or 13
	local n = math.max(1, math.floor((v1 - v0) / S + 0.5))
	for k = 0, n do
		local v = v0 + (v1 - v0) * k / n
		box(out, "CeilingBeam", "Block", (u0 + u1) / 2, y - 0.9, v, u1 - u0, 2, 2.6, STONE[4], "Limestone", { lod = "near" })
		if k < n then
			local r = hash(seed, k)
			hanging(out, u0 + (u1 - u0) * (0.2 + 0.6 * r), y, v + S * 0.5, 3 + r * 5, seed + k * 3, r > 0.4)
		end
	end
end

-- A torch on a wall: a bronze serpent bracket and its flame. (nu, nv): out from the wall.
local function torch(out: Out, u: number, y: number, v: number, nu: number, nv: number, bright: number?)
	local ry = math.atan2(nu, nv)
	box(out, "TorchPlate", "Block", u + nu * 0.7, y, v + nv * 0.7, 1.5, 3, 0.5, BRONZE_D, "Metal", { lod = "near", ry = ry })
	rod(out, "TorchArm", { u + nu * 0.7, y - 0.9, v + nv * 0.7 }, { u + nu * 2.4, y + 0.2, v + nv * 2.4 }, 0.5, BRONZE, "Metal", { lod = "near" })
	post(out, "TorchCup", u + nu * 2.4, y, v + nv * 2.4, 1.1, 1.7, BRONZE, "Metal", { lod = "near" })
	post(out, "TorchEmbers", u + nu * 2.4, y + 0.9, v + nv * 2.4, 0.4, 1.4, "#ff9b3d", "Neon", { lod = "near", fire = true, light = { range = 34, brightness = bright or 1.3, colour = "#ffbd70" } })
end

-- A column with a jade serpent wound up it.
local function column(out: Out, u: number, v: number, h: number, y: number?, dia: number?)
	local g = y or 0
	local D = dia or 4.4
	box(out, "ColumnFoot", "Block", u, g + 1, v, D + 2, 2, D + 2, STONE[2], "Limestone", { lod = "near", solid = true })
	post(out, "ColumnShaft", u, g + 2, v, h - 4.4, D, STONE[1], "Cobblestone", { lod = "near", solid = true })
	box(out, "ColumnCap", "Block", u, g + h - 1.6, v, D + 2.2, 1.6, D + 2.2, STONE[3], "Limestone", { lod = "near" })
	box(out, "ColumnBand", "Block", u, g + h - 2.8, v, D + 1, 0.9, D + 1, GOLD, "Slate", { lod = "near" })
	for t = 0, math.floor((h - 6) / 1.25) do
		local a = t * 0.62
		box(out, "ColumnSnake", "Egg", u + math.sin(a) * D * 0.52, g + 2.7 + t * 1.15, v + math.cos(a) * D * 0.52, 2.4, 1.5, 2.4, JADE[t % 3 + 1], "Marble", { lod = if t % 2 == 0 then "near" else "fine" })
	end
end

-- Clay pots by a wall; one of them broken.
local function pots(out: Out, u: number, v: number, seed: number, y: number?)
	local g = y or 0
	for k = 0, 2 do
		local a = seed + k * 2.1
		local s = 1 - 0.18 * k
		local pu, pv = u + math.sin(a) * 1.7, v + math.cos(a) * 1.7
		box(out, "ClayPot", "Egg", pu, g + 1.3 * s, pv, 2.4 * s, 2.7 * s, 2.4 * s, CLAY[k + 1], "Slate", { lod = "near" })
		post(out, "PotNeck", pu, g + 2.4 * s, pv, 0.7 * s, 1.3 * s, CLAY[k + 1], "Slate", { lod = "near" })
		post(out, "PotLip", pu, g + 3 * s, pv, 0.25 * s, 1.7 * s, CLAY[(k + 1) % 3 + 1], "Slate", { lod = "fine" })
		post(out, "PotBand", pu, g + 1.25 * s, pv, 0.4 * s, 2.45 * s, JADE[k + 1], "Slate", { lod = "fine" })
	end
end

-- Fallen stones.
local function rubble(out: Out, u: number, v: number, seed: number, y: number?)
	for k = 0, 4 do
		local r = hash(seed, k)
		local s = 1 + r * 1.9
		box(out, "Rubble", "Block", u + (hash(k, seed) - 0.5) * 6, (y or 0) + s * 0.35, v + (hash(seed + 3, k) - 0.5) * 5, s * 1.4, s, s, pick(STONE, seed, k), "Limestone", { lod = "near", ry = r * 3, rz = (r - 0.5) * 0.7 })
	end
end

-- A doorway in the end wall at v (facing the room: s = 1 looks toward +v, -1 toward -v), its floor at y:
-- jambs, a stepped lintel and a serpent's head over it. The leaf's Rooms.door.
local function doorway(out: Out, u: number, y: number, v: number, s: number)
	local W, H = Rooms.DOOR_W, Rooms.DOOR_H
	for _, e in { -1, 1 } do
		box(out, "DoorJamb", "Block", u + e * (W / 2 + 1.5), y + H / 2, v + s * 0.8, 3, H, 2.6, STONE[3], "Limestone", { lod = "near", solid = true })
		for k = 0, 2 do
			box(out, "JambInlay", "Block", u + e * (W / 2 + 1.5), y + 2.8 + k * 4.2, v + s * 2.15, 1.5, 2.8, 0.3, if k % 2 == 0 then JADE[1] else GOLD, "Slate", { lod = "near" })
		end
	end
	box(out, "DoorLintel", "Block", u, y + H + 1.3, v + s * 0.9, W + 8, 2.8, 3, STONE[1], "Limestone", { lod = "near" })
	box(out, "DoorLintelBand", "Block", u, y + H + 1.3, v + s * 2.5, W + 6, 1, 0.3, GOLD, "Slate", { lod = "near" })
	box(out, "DoorStep", "Block", u, y + H + 3.3, v + s * 0.8, W + 3, 1.4, 2.6, STONE[4], "Limestone", { lod = "near" })
	Temple.mask(out, u, y + H + 2.6, v - s * 1.2, if s > 0 then 0 else math.pi, 0.24, 0.3, "near")
end
-- The door's leaf, round the middle of its foot, its carving on +v's side (s = 1) or -v's.
function Rooms.door(s: number): Out
	local out: Out = {}
	local W, H = Rooms.DOOR_W, Rooms.DOOR_H
	box(out, "DoorLeaf", "Block", 0, H / 2, 0, W + 0.6, H + 0.6, 1.6, STONE[2], "Limestone", { lod = "near", solid = true })
	local f = s * 0.85
	-- A coiled serpent, ring in ring, with a gold eye.
	for k, r in { 4.1, 2.9, 1.7 } do
		for j = 0, 13 do
			local a = j / 14 * math.pi * 2
			box(out, "DoorCoil", "Block", math.sin(a) * r, H / 2 + math.cos(a) * r, f, r * 0.47, 0.75, 0.5, JADE[(j + k) % 3 + 1], "Marble", { lod = "near", rz = -a })
		end
	end
	box(out, "DoorEye", "Cylinder", 0, H / 2, f, 0.7, 1.7, 1.7, GOLD, "Metal", { lod = "near", ry = HALF_PI })
	for _, e in { -1, 1 } do
		box(out, "DoorBand", "Block", 0, H / 2 + e * 5.6, f, W - 1, 0.8, 0.4, GOLD, "Slate", { lod = "near" })
	end
	return out
end

-- An end wall across the room at v with its doorway: the wall in three parts.
local function endWall(out: Out, u0: number, u1: number, v: number, H: number, s: number, seed: number, y: number?, base: number?)
	local W, D = Rooms.DOOR_W, Rooms.DOOR_H
	local floorY = y or 0
	local foot = base or 0
	local inside = { 0, v + s * 10 }
	wall(out, { u0, v }, { -W / 2 - 1, v }, H, inside, seed, { foot = foot })
	wall(out, { W / 2 + 1, v }, { u1, v }, H, inside, seed + 5, { foot = foot })
	wall(out, { -W / 2 - 1, v }, { W / 2 + 1, v }, H, inside, seed + 9, { foot = floorY + D + 0.5 })
	if floorY - foot > 1 then
		box(out, "DoorSill", "Block", 0, (floorY + foot) / 2, v - s * 2, W + 2.2, floorY - foot, 4, "#8b8468", "Cobblestone", { lod = "near", solid = true })
	end
	doorway(out, 0, floorY, v, s)
end

-- A brazier standing on the floor (the temple's own, smaller).
local function brazier(out: Out, u: number, v: number, y: number?)
	local g = y or 0
	post(out, "BrazierFoot", u, g, v, 0.7, 3.4, STONE[4], "Limestone", { lod = "near", solid = true })
	post(out, "BrazierStem", u, g + 0.7, v, 3.2, 1.3, BRONZE_D, "Metal", { lod = "near", solid = true })
	post(out, "BrazierBowl", u, g + 3.9, v, 1.2, 3.6, BRONZE, "Metal", { lod = "near" })
	post(out, "BrazierEmbers", u, g + 4.9, v, 0.4, 3, "#ff9b3d", "Neon", { lod = "near", fire = true, light = { range = 40, brightness = 1.5, colour = "#ffbd70" } })
end

-- ---- 1. The Breathing Walls ----------------------------------------------------------------------------

local WH = { half = 14, len = 148, high = 24 }
Rooms.SLABS = { 34, 48, 62, 90, 104, 118 } -- each pair's middle, along the hall
Rooms.SLAB = { deep = 9, high = 13, long = 24, travel = 15.5, half = WH.half }
Rooms.WALL_CHECK = 76 -- the safe stretch half way
local function walls(): Out
	local out: Out = {}
	local U, L, H = WH.half, WH.len, WH.high
	floor(out, -U, U, 0, L, 0, 11, 7)
	ceiling(out, -U, U, 0, L, H, 21, 14)
	endWall(out, -U, U, 0, H, 1, 31)
	endWall(out, -U, U, L, H, -1, 41)
	local S = Rooms.SLAB
	for _, s in { -1, 1 } do
		local from = 0
		for i, v in Rooms.SLABS do
			wall(out, { s * U, from }, { s * U, v - S.deep / 2 }, H, { 0, v }, 50 + i * 7 + s)
			-- Over the block's mouth, and the dark round it.
			wall(out, { s * U, v - S.deep / 2 }, { s * U, v + S.deep / 2 }, H, { 0, v }, 90 + i + s, { foot = S.high + 0.4 })
			for _, e in { -1, 1 } do
				box(out, "SlabPocket", "Block", s * (U + 13), S.high / 2, v + e * (S.deep / 2 + 0.7), 26, S.high + 1, 1, "#3b3729", "Slate", { lod = "near", solid = true })
			end
			box(out, "SlabPocket", "Block", s * (U + 26), S.high / 2, v, 1, S.high + 1, S.deep + 2, "#2b281e", "Slate", { lod = "near" })
			-- The groove it runs in, across the floor.
			box(out, "SlabGroove", "Block", s * (U - S.travel / 2), 0.03, v, S.travel, 0.12, S.deep - 1.4, GROUT, "Slate", { lod = "near" })
			for q = 0, 3 do
				box(out, "SlabScrape", "Block", s * (U - 2.5 - q * 4.4), 0.08, v + (hash(i, q) - 0.5) * 5, 3.6, 0.06, 0.25, STONE[3], "Limestone", { lod = "fine" })
			end
			from = v + S.deep / 2
		end
		wall(out, { s * U, from }, { s * U, L }, H, { 0, L }, 140 + s)
		torch(out, s * U, 11, 18, -s, 0)
		torch(out, s * U, 11, 76, -s, 0)
		torch(out, s * U, 11, 134, -s, 0)
	end
	for i, v in { 41, 55, 97, 111 } do
		torch(out, (if i % 2 == 0 then 1 else -1) * U, 16.4, v, if i % 2 == 0 then -1 else 1, 0, 0.9)
	end
	pots(out, -10.5, 8, 3)
	pots(out, 10.8, 141, 6)
	rubble(out, 10, 9, 4)
	-- The safe stretch: a jade ring let into the floor.
	for k = 0, 15 do
		local a = k / 16 * math.pi * 2
		box(out, "CheckRing", "Block", math.sin(a) * 4.4, 0.1, Rooms.WALL_CHECK + math.cos(a) * 4.4, 1.8, 0.14, 0.7, JADE[k % 3 + 1], "Marble", { lod = "near", ry = a })
	end
	return out
end
-- One serpent block, its face at u = 0 looking along +u, its foot on the floor. (Its eyes, named
-- SerpentEye, are lit by client/Serpent.)
function Rooms.slab(): Out
	local out: Out = {}
	local S = Rooms.SLAB
	box(out, "SlabStone", "Block", -S.long / 2, S.high / 2, 0, S.long, S.high - 0.1, S.deep - 0.4, STONE[4], "Cobblestone", { lod = "near", solid = true })
	for k = 0, 2 do
		for _, e in { -1, 1 } do
			box(out, "SlabCourse", "Block", -S.long / 2 + 0.1, 2.2 + k * 4.3, e * (S.deep / 2 - 0.25), S.long - 0.2, 3.9, 0.36, STONE[k % 3 + 1], "Limestone", { lod = "near" })
		end
	end
	box(out, "SlabFace", "Block", 0, S.high / 2, 0, 0.7, S.high - 0.2, S.deep - 0.5, STONE[2], "Limestone", { lod = "near", solid = true })
	for _, e in { -1, 1 } do
		box(out, "SlabEdge", "Block", 0.3, S.high / 2, e * 3.75, 0.6, S.high - 0.6, 0.7, GOLD, "Slate", { lod = "near" })
	end
	box(out, "SlabEdge", "Block", 0.3, 0.7, 0, 0.6, 0.7, S.deep - 1, GOLD, "Slate", { lod = "near" })
	local head: Out = {}
	Temple.head(head, -1.5, 2, 0, HALF_PI, 0.4, 0.32, "near")
	for f = -2, 2 do
		-- (Its crest of plumes, flat on the block's face over it.)
		box(out, "SlabPlume", "Block", 0.55, 10.4 - math.abs(f) * 0.55, f * 1.35, 0.5, 3, 0.95, if f % 2 == 0 then GOLD else JADE[3], "Slate", { lod = "near", rx = f * 0.3 })
	end
	for _, p in head do
		if p.n == "SerpentPlume" or p.n == "SerpentCrest" or p.n == "SerpentMoss" then
			continue
		end
		if p.n == "SerpentEye" then
			p.c, p.m, p.t = "#4a3c22", "Slate", 0
		end
		table.insert(out, p)
	end
	return out
end

-- ---- 2. The Golden Idol ---------------------------------------------------------------------------------

local ID = { half = 36, len = 88, high = 38 }
Rooms.ALTAR = { u = 0, y = 7.6, v = 66 } -- the plate the idol stands on
Rooms.SCALE = { u = 0, y = 0, v = 26 }
Rooms.STANDS = {} :: { { u: number, y: number, v: number } }
for k = 1, Serpent.STONES do
	local a = math.rad(-72 + (k - 1) * 18)
	Rooms.STANDS[k] = { u = math.sin(a) * 27, y = 4, v = 20 + math.cos(a) * 25 }
end
local function idolRoom(): Out
	local out: Out = {}
	local U, L, H = ID.half, ID.len, ID.high
	floor(out, -U, U, 0, L, 0, 12, 9)
	ceiling(out, -U, U, 0, L, H, 22, 15)
	endWall(out, -U, U, 0, H, 1, 32)
	endWall(out, -U, U, L, H, -1, 42)
	for _, s in { -1, 1 } do
		wall(out, { s * U, 0 }, { s * U, L }, H, { 0, 30 }, 60 + s * 9)
		for _, v in { 12, 36, 60 } do
			column(out, s * 30, v, H, 0, 4.8)
		end
		torch(out, s * U, 13, 24, -s, 0, 1.6)
		torch(out, s * U, 13, 48, -s, 0, 1.6)
		-- The darts' mouths: little serpents' heads along the walls.
		for k = 0, 4 do
			Temple.mask(out, s * (U - 0.2), 7.5, 17 + k * 15, -s * HALF_PI, 0.13, 0.55, "near")
		end
		brazier(out, s * 15, 60)
		pots(out, s * 32, 78, s + 4)
	end
	rubble(out, -24, 6, 9)
	-- The altar: three steps up, a pillar, and light falling on it from a hole in the roof.
	for k = 0, 2 do
		local w = 26 - k * 5
		box(out, "AltarStep", "Block", 0, 0.6 + k * 1.2, 66, w, 1.2, w * 0.8, STONE[k % 3 + 1], "Limestone", { lod = "near", solid = true })
		box(out, "AltarStepLine", "Block", 0, 0.95 + k * 1.2, 66 - w * 0.4 - 0.05, w - 2, 0.35, 0.2, if k == 1 then GOLD else JADE[1], "Slate", { lod = "near" })
	end
	box(out, "Altar", "Block", 0, 5.3, 66, 5.4, 3.4, 5.4, STONE[4], "Limestone", { lod = "near", solid = true })
	box(out, "AltarTop", "Block", 0, 7.2, 66, 6.6, 0.6, 6.6, STONE[3], "Limestone", { lod = "near", solid = true })
	post(out, "AltarPlate", 0, 7.4, 66, 0.25, 4.2, GOLD, "Metal", { lod = "near" })
	for _, s in { -1, 1 } do
		box(out, "AltarSnake", "Egg", s * 2.8, 5.2, 63.2, 1, 2.6, 0.8, JADE[1], "Marble", { lod = "near" })
	end
	box(out, "LightShaft", "Cylinder", 0, 23, 66, 31, 7, 7, "#fff3cf", "Neon", { lod = "near", rz = HALF_PI, t = 0.9, light = { range = 30, brightness = 1.4, colour = "#fff0c4" } })
	post(out, "RoofHole", 0, H - 0.4, 66, 0.5, 8, "#fff6dc", "Neon", { lod = "near" })
	-- The nine stands, each with its number in the old way: a dot for one, a bar for five.
	for k, q in Rooms.STANDS do
		local face = math.atan2(q.u, q.v - 20)
		box(out, "StandFoot", "Block", q.u, 0.5, q.v, 4.6, 1, 4.6, STONE[2], "Limestone", { lod = "near", solid = true, ry = face })
		box(out, "Stand", "Block", q.u, 2.2, q.v, 3.4, 2.6, 3.4, STONE[4], "Cobblestone", { lod = "near", solid = true, ry = face })
		box(out, "StandTop", "Block", q.u, 3.7, q.v, 4.4, 0.6, 4.4, STONE[3], "Limestone", { lod = "near", solid = true, ry = face })
		local iu, iv = -math.sin(face), -math.cos(face)
		local su, sv = math.cos(face), -math.sin(face)
		local dots = k % 5
		for d = 1, dots do
			local off = (d - (dots + 1) / 2) * 0.75
			box(out, "StandDot", "Ball", q.u + iu * 1.75 + su * off, if k >= 5 then 2.7 else 2.3, q.v + iv * 1.75 + sv * off, 0.55, 0.55, 0.55, GOLD, "Slate", { lod = "near" })
		end
		if k >= 5 then
			box(out, "StandBar", "Block", q.u + iu * 1.75, 1.9, q.v + iv * 1.75, 2.6, 0.5, 0.4, GOLD, "Slate", { lod = "near", ry = face })
		end
	end
	-- The balance's foot, on a round of jade.
	for k = 0, 19 do
		local a = k / 20 * math.pi * 2
		box(out, "ScaleRound", "Block", math.sin(a) * 9, 0.1, 26 + math.cos(a) * 9, 2.9, 0.16, 0.9, JADE[k % 3 + 1], "Marble", { lod = "near", ry = a })
	end
	post(out, "ScaleFoot", 0, 0, 26, 0.9, 6, STONE[3], "Limestone", { lod = "near", solid = true })
	post(out, "ScaleFoot", 0, 0.9, 26, 0.7, 4.2, BRONZE_D, "Metal", { lod = "near", solid = true })
	post(out, "ScalePost", 0, 1.6, 26, 10, 1.2, BRONZE, "Metal", { lod = "near", solid = true })
	for t = 0, 9 do
		local a = t * 0.9
		box(out, "ScaleSnake", "Egg", math.sin(a) * 0.75, 2.1 + t * 0.9, 26 + math.cos(a) * 0.75, 1, 0.8, 1, JADE[t % 3 + 1], "Marble", { lod = "near" })
	end
	return out
end
-- The balance's beam (round its pivot, the pans hanging clear of it), and one pan (round its hook).
Rooms.PIVOT = { u = 0, y = 11.8, v = 26 }
Rooms.ARM = 7.5
function Rooms.beam(): Out
	local out: Out = {}
	box(out, "ScaleBeam", "Block", 0, 0, 0, Rooms.ARM * 2 + 0.8, 0.8, 0.8, BRONZE, "Metal", { lod = "near" })
	box(out, "ScalePivot", "Cylinder", 0, 0, 0, 1.4, 1.9, 1.9, GOLD, "Metal", { lod = "near", ry = HALF_PI })
	for _, s in { -1, 1 } do
		box(out, "ScaleTip", "Egg", s * (Rooms.ARM + 0.4), 0.15, 0, 1.8, 1.2, 1.2, JADE[1], "Marble", { lod = "near" })
		box(out, "ScaleTipEye", "Ball", s * (Rooms.ARM + 0.7), 0.5, -0.45, 0.35, 0.35, 0.35, GOLD, "Metal", { lod = "near" })
	end
	return out
end
function Rooms.pan(): Out
	local out: Out = {}
	for k = 0, 2 do
		local a = k / 3 * math.pi * 2
		rod(out, "PanChain", { 0, -0.2, 0 }, { math.sin(a) * 2.7, -5.6, math.cos(a) * 2.7 }, 0.18, GOLD, "Metal", { lod = "near" })
	end
	post(out, "Pan", 0, -6.1, 0, 0.45, 6.2, BRONZE, "Metal", { lod = "near" })
	post(out, "PanRim", 0, -5.75, 0, 0.2, 6.5, GOLD, "Metal", { lod = "near" })
	return out
end
-- A river stone, carved with the temple's coil (round the middle of its foot).
function Rooms.stone(k: number): Out
	local out: Out = {}
	box(out, "RiverStone", "Egg", 0, 1.1, 0, 3, 2.3, 2.7, ({ "#8f8a78", "#847f6e", "#9a9482" })[k % 3 + 1], "Slate", { lod = "near" })
	for j = 0, 7 do
		local a = j / 8 * math.pi * 1.6 + k
		box(out, "StoneCoil", "Ball", math.sin(a) * 0.85, 2.08 - 0.1, math.cos(a) * 0.75, 0.42, 0.42, 0.42, JADE[1], "Marble", { lod = "fine" })
	end
	return out
end
-- The idol: a fat little gold serpent sitting on its own coils (round the middle of its foot).
function Rooms.idol(): Out
	local out: Out = {}
	for k, r in { 1.7, 1.45, 1.15 } do
		for j = 0, 9 do
			local a = j / 10 * math.pi * 2 + k * 0.3
			box(out, "IdolCoil", "Egg", math.sin(a) * r * 0.72, 0.5 + (k - 1) * 0.75, math.cos(a) * r * 0.72, 1.2, 0.95, 1.2, if (j + k) % 2 == 0 then "#ffd24d" else "#f0b62f", "Metal", { lod = "near" })
		end
	end
	box(out, "IdolNeck", "Egg", 0, 2.9, 0.1, 1.2, 2, 1.1, "#ffd24d", "Metal", { lod = "near" })
	box(out, "IdolHead", "Egg", 0, 4, -0.35, 1.7, 1.25, 2.1, "#ffd24d", "Metal", { lod = "near" })
	box(out, "IdolLip", "Egg", 0, 3.72, -0.65, 1.45, 0.5, 1.7, "#e0a324", "Metal", { lod = "near" })
	for _, s in { -1, 1 } do
		box(out, "IdolEye", "Ball", s * 0.6, 4.25, -0.85, 0.5, 0.5, 0.5, "#4dffb0", "Neon", { lod = "near" })
		for f = 0, 2 do
			box(out, "IdolPlume", "Block", s * (0.8 + f * 0.12), 4.6 - f * 0.4, 0.55, 1.3, 0.3, 0.2, if f == 1 then JADE[1] else "#e0a324", "Metal", { lod = "near", rz = s * (0.8 - f * 0.5) })
		end
	end
	box(out, "IdolCrest", "Block", 0, 4.85, 0.2, 0.25, 0.8, 0.9, "#e0a324", "Metal", { lod = "near", rx = -0.3 })
	return out
end

-- ---- 3. The Boulder Run ----------------------------------------------------------------------------------

local BR = { half = 10, wide = 29, high = 22, slope = 0.085, start = 52, unit = 94, len = 462 }
Rooms.RUN = BR
Rooms.BOULDER = 13 -- its width
function Rooms.runY(v: number): number
	return -BR.slope * math.max(0, v - BR.start)
end
-- Where fork k's split starts, along the run.
function Rooms.forkAt(k: number): number
	return BR.start + 14 + (k - 1) * BR.unit
end
-- The middle of the way at v on side s (-1, 1): how far across.
function Rooms.runU(v: number, s: number): number
	for k = 1, Serpent.FORKS do
		local d = v - Rooms.forkAt(k)
		if d >= 0 and d <= 86 then
			return s * math.clamp(math.min(d, 86 - d), 0, 22)
		end
	end
	return 0
end
-- The fork v's in (nil between them), and whether it's past where a wrong branch is walled up.
Rooms.PLUG = 50
function Rooms.forkOf(v: number): (number?, number)
	for k = 1, Serpent.FORKS do
		local d = v - Rooms.forkAt(k)
		if d >= 0 and d <= 86 then
			return k, d
		end
	end
	return nil, 0
end
local function run(): Out
	local out: Out = {}
	local H, g = BR.high, Rooms.runY
	local U, X = BR.half, BR.wide
	-- The floor: a level stretch by the mural, then downhill.
	floor(out, -U, U, 0, BR.start, 0, 13, 7)
	local tilt = math.atan(BR.slope)
	local function slope(v0: number, v1: number, half: number, seed: number)
		local len = (v1 - v0) / math.cos(tilt)
		local mid = (v0 + v1) / 2
		box(out, "RunBed", "Block", 0, g(mid) - 2.1, mid, half * 2, 4, len + 0.6, GROUT, "Slate", { lod = "near", solid = true, rx = tilt })
		local nu, nv = math.floor(half * 2 / 10 + 0.5), math.max(1, math.floor((v1 - v0) / 9 + 0.5))
		for i = 0, nu - 1 do
			for j = 0, nv - 1 do
				local v = v0 + (j + 0.5) * (v1 - v0) / nv
				local r = hash(seed + i, j)
				box(out, "RunSlab", "Block", -half + (i + 0.5) * half * 2 / nu, g(v) - 0.28 + r * 0.05, v, half * 2 / nu - 0.35, 0.6, (v1 - v0) / nv - 0.35, pick(STONE, seed + i, j), "Limestone", { lod = "near", solid = true, rx = tilt })
			end
		end
		box(out, "RunRoof", "Block", 0, g(mid) + H + 2, mid, half * 2 + 6, 4, len + 1, "#6f6a53", "Slate", { lod = "near", solid = true, rx = tilt })
	end
	box(out, "RunRoof", "Block", 0, H + 2, BR.start / 2, U * 2 + 6, 4, BR.start + 4, "#6f6a53", "Slate", { lod = "near", solid = true })
	-- (The hole the boulder drops from.)
	box(out, "BoulderHole", "Cylinder", 0, H - 0.05, 16, 0.4, 15, 15, "#1a1712", "Slate", { lod = "near", rz = HALF_PI })
	for k = 0, 15 do
		local a = k / 16 * math.pi * 2
		box(out, "HoleRim", "Block", math.sin(a) * 7.9, H - 0.3, 16 + math.cos(a) * 7.9, 3.2, 1, 1.2, if k % 2 == 0 then GOLD else JADE[1], "Slate", { lod = "near", ry = a })
	end
	endWall(out, -U, U, 0, H, 1, 33)
	for _, s in { -1, 1 } do
		wall(out, { s * U, 0 }, { s * U, BR.start + 14 }, H, { 0, 20 }, 70 + s * 3, { g = g })
		torch(out, s * U, 11, 10, -s, 0)
		torch(out, s * U, 11, 40, -s, 0)
	end
	for k = 1, Serpent.FORKS do
		local a = Rooms.forkAt(k)
		slope(if k == 1 then BR.start else a - 8, a, U, k * 40)
		slope(a, a + 86, X, k * 40 + 9)
		for _, s in { -1, 1 } do
			local seed = k * 31 + s * 5
			local inside = { 0, a + 43 }
			if k > 1 then
				wall(out, { s * U, a - 8 }, { s * U, a }, H, { 0, a }, seed, { g = g, frieze = false })
			end
			wall(out, { s * U, a }, { s * X, a + 19 }, H, inside, seed + 1, { g = g })
			wall(out, { s * X, a + 19 }, { s * X, a + 67 }, H, inside, seed + 2, { g = g })
			wall(out, { s * X, a + 67 }, { s * U, a + 86 }, H, inside, seed + 3, { g = g })
			-- The rock between the branches.
			local away = { s * 24, a + 43 }
			wall(out, { 0, a + 10 }, { s * 15, a + 25 }, H, { s * 24, a + 10 }, seed + 11, { g = g, thick = 5 })
			wall(out, { s * 15, a + 25 }, { s * 15, a + 61 }, H, away, seed + 12, { g = g, thick = 5 })
			wall(out, { s * 15, a + 61 }, { 0, a + 76 }, H, { s * 24, a + 76 }, seed + 13, { g = g, thick = 5 })
			torch(out, s * X, g(a + 36) + 11, a + 36, -s, 0, 1.5)
			torch(out, s * X, g(a + 62) + 11, a + 62, -s, 0, 1.5)
		end
		-- Its prow, with a brazier burning high on it.
		box(out, "ForkProw", "Block", 0, g(a + 10) + H / 2 - 1, a + 11.4, 3.4, H + 2, 3.4, STONE[3], "Limestone", { lod = "near", solid = true, ry = math.pi / 4 })
		torch(out, 0, g(a + 9) + 12, a + 9.4, 0, -1, 1.6)
	end
	local last = Rooms.forkAt(Serpent.FORKS) + 86
	slope(last, BR.len, U, 400)
	for _, s in { -1, 1 } do
		wall(out, { s * U, last }, { s * U, BR.len }, H, { 0, last + 10 }, 300 + s, { g = g })
		torch(out, s * U, g(last + 12) + 11, last + 12, -s, 0)
	end
	-- The end: a pit the boulder drops into, crossed by the last flagstones, and the door.
	local list: Out = {}
	endWall(list, -U, U, BR.len, H, -1, 43)
	for _, p in list do
		p.y += g(BR.len)
		table.insert(out, p)
	end
	return out
end
-- A wrong branch's dead end: solid rock with a laughing serpent on it, and what's left of the last ones
-- who ran this way (round the middle of its foot, facing -v).
function Rooms.plug(): Out
	local out: Out = {}
	box(out, "PlugRock", "Block", 0, 10, 3, 15, 24, 6, "#7d775d", "Cobblestone", { lod = "near", solid = true })
	for r = 0, 4 do
		for q = 0, 1 do
			local cut = 0.35 + 0.3 * hash(r, 4)
			local w = 14 * (if q == 0 then cut else 1 - cut)
			box(out, "PlugStone", "Block", if q == 0 then -7 + w / 2 else 7 - w / 2, 2 + r * 4.2, -0.2, w - 0.3, 3.9, 0.9 + hash(r, q), pick(STONE, r, q), "Limestone", { lod = "near" })
		end
	end
	Temple.head(out, 0, 5, 3.2, math.pi, 0.42, 0.75, "near")
	pots(out, -4.8, -2.4, 2)
	rubble(out, 4.4, -2.6, 8)
	return out
end
-- The signs: each a carving about 6 across, round its middle, facing -v.
function Rooms.sign(id: string): Out
	local out: Out = {}
	local function b(s: string, u: number, y: number, w: number, h: number, d: number, c: string, extra: any?)
		local e = extra or {}
		e.lod = "near"
		box(out, "Sign", s, u, y, -0.75, w, h, d, c, "Metal", e)
	end
	box(out, "SignStone", "Block", 0, 0, 0, 8, 8, 1, "#4c4735", "Slate", { lod = "near" })
	for _, e in { -1, 1 } do
		box(out, "SignEdge", "Block", e * 3.8, 0, -0.3, 0.6, 8.2, 1, STONE[3], "Limestone", { lod = "near" })
		box(out, "SignEdge", "Block", 0, e * 3.8, -0.3, 8.2, 0.6, 1, STONE[3], "Limestone", { lod = "near" })
	end
	local Y, G = "#ffcf45", "#6fe0a2"
	if id == "sun" then
		b("Cylinder", 0, 0, 0.6, 3, 3, Y, { ry = HALF_PI })
		for k = 0, 7 do
			local a = k / 8 * math.pi * 2
			b("Block", math.sin(a) * 2.45, math.cos(a) * 2.45, 0.75, 1.3, 0.5, Y, { rz = -a })
		end
	elseif id == "moon" then
		-- (A crescent: blocks round two thirds of a ring, fattest in the middle.)
		for k = -5, 5 do
			local a = k * 0.27 - HALF_PI
			b("Block", math.cos(a + HALF_PI) * -1.9 + 0.7, math.sin(a + HALF_PI) * 2.3, 1.75 - math.abs(k) * 0.27, 0.95, 0.5, "#cfe6ff", { rz = -(a + HALF_PI) })
		end
	elseif id == "frog" then
		b("Egg", 0, -0.5, 3.4, 2.8, 0.8, G)
		b("Egg", 0, 1, 2.6, 1.6, 0.9, G)
		for _, s in { -1, 1 } do
			b("Ball", s * 0.95, 1.9, 1, 1, 1, G)
			box(out, "Sign", "Ball", s * 0.95, 1.95, -1.25, 0.45, 0.45, 0.45, "#1f2a20", "SmoothPlastic", { lod = "near" })
			b("Egg", s * 2, -1.2, 1.4, 2.6, 0.7, G, { rz = s * -0.5 })
			b("Egg", s * 2.4, -2.4, 1.7, 0.6, 0.6, G)
			b("Egg", s * 1.5, 0.2, 0.7, 1.8, 0.6, G, { rz = s * 0.7 })
		end
	else
		local R = "#ff8f5a"
		b("Egg", 0.1, 0, 3.4, 1.7, 0.8, R, { rz = 0.35 })
		b("Ball", 1.75, 1.2, 1.4, 1.4, 1.4, R)
		b("Wedge", 2.75, 1.2, 0.5, 0.7, 0.9, Y, { ry = HALF_PI })
		box(out, "Sign", "Ball", 1.95, 1.45, -1.4, 0.35, 0.35, 0.35, "#1f2a20", "SmoothPlastic", { lod = "near" })
		b("Block", -0.4, 1.3, 1, 2.9, 0.5, R, { rz = 0.75 })
		b("Block", -1, 0.9, 0.8, 2.3, 0.5, Y, { rz = 0.95 })
		for f = -1, 1 do
			b("Block", -2.2, -0.9 + f * 0.35, 1.9, 0.4, 0.5, if f == 0 then Y else R, { rz = 0.45 + f * 0.25 })
		end
	end
	return out
end
-- Where a fork's two signs hang: { u, y, v, yaw } for side s.
function Rooms.signAt(k: number, s: number): { u: number, y: number, v: number, yaw: number }
	local a = Rooms.forkAt(k)
	return { u = s * 9.2, y = Rooms.runY(a + 9) + 15.4, v = a + 11, yaw = 0 }
end
-- The mural by the door: the four signs in order, left to right, a dot for each under them.
Rooms.MURAL = { u = -9.2, y = 8.4, v = 27, yaw = -HALF_PI, k = 0.62, gap = 5.6 }
function Rooms.mural(forks: { any }): Out
	local out: Out = {}
	local n = #forks
	local W = n * 5.6 + 1.6
	box(out, "MuralSlab", "Block", 0, -0.4, 0.4, W, 8.6, 0.8, STONE[3], "Limestone", { lod = "near" })
	box(out, "MuralBand", "Block", 0, 3.5, -0.1, W - 0.6, 0.6, 0.4, JADE[1], "Slate", { lod = "near" })
	box(out, "MuralBand", "Block", 0, -4.3, -0.1, W - 0.6, 0.6, 0.4, JADE[1], "Slate", { lod = "near" })
	for i, f in forks do
		-- (The reader faces it from -v, so the first is on their left: +u.)
		local u = ((n + 1) / 2 - i) * 5.6
		for _, p in Rooms.sign(f.sign) do
			for _, key in { "u", "y", "v", "w", "h", "d" } do
				p[key] *= 0.62
			end
			p.u += u
			p.y += 0.6
			table.insert(out, p)
		end
		for d = 1, i do
			box(out, "MuralDot", "Ball", u + (d - (i + 1) / 2) * 0.85, -3.1, -0.15, 0.6, 0.6, 0.6, GOLD, "Metal", { lod = "near" })
		end
	end
	return out
end
-- The boulder, round its middle: carved bands so its rolling shows, moss in its hollows.
function Rooms.boulder(): Out
	local out: Out = {}
	local D = Rooms.BOULDER
	box(out, "Boulder", "Ball", 0, 0, 0, D, D, D, "#8f886c", "Cobblestone", { lod = "near" })
	for q = 0, 1 do
		for k = 0, 17 do
			local a = k / 18 * math.pi * 2
			local s, c = math.sin(a) * D * 0.495, math.cos(a) * D * 0.495
			box(out, "BoulderBand", "Block", if q == 0 then 0 else s, c, if q == 0 then s else 0, if q == 0 then 1.5 else 1.9, 0.5, if q == 0 then 1.9 else 1.5, if k % 3 == 0 then JADE[1] else DARK, "Slate", { lod = "near", rx = if q == 0 then a else nil, rz = if q == 0 then nil else -a })
		end
	end
	for k = 0, 9 do
		local a, e = k * 2.4, math.asin(1 - (k + 0.5) / 5)
		box(out, "BoulderMoss", "Ball", math.cos(e) * math.sin(a) * D * 0.42, math.sin(e) * D * 0.42, math.cos(e) * math.cos(a) * D * 0.42, 2.6, 2.6, 2.6, pick(MOSS, k, 2), "Grass", { lod = "near" })
	end
	return out
end

-- ---- 4. The Three Cisterns ---------------------------------------------------------------------------------

local CI = { half = 32, len = 74, high = 74, ledge = 48, ledgeV = 60 }
Rooms.SHAFT = CI
Rooms.TANK = { dia = 13, step = 2.2, floor = 1.4, v = 42, gap = 20 }
-- Tank slot k's middle (1 left, 2 middle, 3 right).
function Rooms.tankAt(k: number): (number, number)
	return (k - 2) * Rooms.TANK.gap, Rooms.TANK.v - (if k == 2 then 0 else 5)
end
local function cisterns(): Out
	local out: Out = {}
	local U, L, H = CI.half, CI.len, CI.high
	floor(out, -U, U, 0, L, 0, 14, 8)
	ceiling(out, -U, U, 0, L, H, 24, 15)
	endWall(out, -U, U, 0, H, 1, 34)
	endWall(out, -U, U, L, H, -1, 44, CI.ledge)
	for _, s in { -1, 1 } do
		wall(out, { s * U, 0 }, { s * U, L }, H, { 0, 30 }, 80 + s * 9)
		torch(out, s * U, 13, 16, -s, 0, 1.6)
		torch(out, s * U, 13, 44, -s, 0, 1.6)
		torch(out, s * U, 40, 30, -s, 0, 1.6)
		torch(out, s * U, 62, 60, -s, 0, 1.6)
		pots(out, s * 27, 7, s * 2 + 5)
		-- Water marks round the shaft, from the times it's flooded.
		for k = 0, 3 do
			box(out, "TideLine", "Block", s * (U - 0.9), 12 + k * 11, L / 2, 0.3, 0.5, L, if k == 3 then GOLD else JADE[2], "Slate", { lod = "near" })
		end
		-- The great spouts the flood comes from.
		Temple.mask(out, s * (U - 1), 24, 30, -s * HALF_PI, 0.4, 0.7, "near")
	end
	-- The ledge high up, before the way out.
	box(out, "LedgeSlab", "Block", 0, CI.ledge - 1.5, (CI.ledgeV + L) / 2, U * 2, 3, L - CI.ledgeV, STONE[4], "Cobblestone", { lod = "near", solid = true })
	box(out, "LedgeTop", "Block", 0, CI.ledge - 0.1, (CI.ledgeV + L) / 2 - 0.3, U * 2, 0.4, L - CI.ledgeV + 0.8, STONE[1], "Limestone", { lod = "near", solid = true })
	box(out, "LedgeBand", "Block", 0, CI.ledge - 1.7, CI.ledgeV - 0.1, U * 2, 0.9, 0.4, GOLD, "Slate", { lod = "near" })
	for k = -3, 3 do
		box(out, "LedgeCorbel", "Wedge", k * 9.4, CI.ledge - 5, CI.ledgeV + 2.5, 2.6, 4, 5, STONE[2], "Limestone", { lod = "near", rx = math.pi })
		if k % 2 ~= 0 then
			hanging(out, k * 8, CI.ledge - 2, CI.ledgeV - 0.4, 12 + 3 * hash(k + 9, 2), k + 40, true)
		end
	end
	brazier(out, -12, L - 5, CI.ledge)
	brazier(out, 12, L - 5, CI.ledge)
	-- What to make: two bowls of four, carved over the tanks on the back wall.
	box(out, "GoalSlab", "Block", 0, 27, L - 1.6, 26, 12, 1.6, STONE[3], "Limestone", { lod = "near" })
	box(out, "GoalField", "Block", 0, 27, L - 2.5, 24, 10, 0.4, "#4c4735", "Slate", { lod = "near" })
	for _, s in { -1, 1 } do
		-- (Each a tank's outline with four measures of water in it.)
		for _, e in { -1, 1 } do
			box(out, "GoalBowl", "Block", s * 6 + e * 3.6, 27, L - 2.9, 0.8, 8.4, 0.6, GOLD, "Metal", { lod = "near" })
		end
		box(out, "GoalBowl", "Block", s * 6, 23, L - 2.9, 8, 0.8, 0.6, GOLD, "Metal", { lod = "near" })
		for m = 0, 3 do
			box(out, "GoalWater", "Block", s * 6, 24.3 + m * 1.6, L - 2.9, 6, 1.25, 0.5, WATER, "Neon", { lod = "near" })
		end
	end
	-- The round the raft waits on, and the runnel from the tanks to the drain in the middle.
	for k = 0, 19 do
		local a = k / 20 * math.pi * 2
		box(out, "RaftRing", "Block", math.sin(a) * 7.4, 0.1, 18 + math.cos(a) * 7.4, 2.4, 0.16, 0.8, JADE[k % 3 + 1], "Marble", { lod = "near", ry = a })
	end
	return out
end
-- A cistern `size` measures deep, round the middle of its foot: a ring of staves, open at the front with a
-- pane of crystal so the water shows, a gold notch for every measure. (Its front is -v. The pane isn't
-- the Glass material: Roblox draws nothing see-through behind that, and the water is.)
function Rooms.tank(size: number): Out
	local out: Out = {}
	local T = Rooms.TANK
	local R = T.dia / 2
	local h = T.floor + size * T.step + 1.2
	post(out, "TankFoot", 0, 0, 0, T.floor, T.dia + 2.4, STONE[4], "Limestone", { lod = "near", solid = true })
	local N = 16
	for k = 0, N - 1 do
		local a = (k + 0.5) / N * math.pi * 2 + math.pi
		local front = k == 0 or k == N - 1 or k == 1 or k == N - 2
		if not front then
			box(out, "TankStave", "Block", math.sin(a) * R, h / 2 + 0.2, math.cos(a) * R, 2.75, h - 0.4, 1.4, STONE[k % 3 + 1], "Limestone", { lod = "near", solid = true, ry = a })
		end
		box(out, "TankRim", "Block", math.sin(a) * R, h + 0.3, math.cos(a) * R, 2.95, 1, 2, if k % 2 == 0 then JADE[1] else JADE[2], "Marble", { lod = "near", ry = a })
	end
	box(out, "TankPane", "Block", 0, h / 2 + 0.6, -R * 0.86, 9, h - 1.2, 0.3, "#cfeee6", "SmoothPlastic", { lod = "near", t = 0.86, solid = true })
	for _, s in { -1, 1 } do
		box(out, "TankPost", "Block", s * 4.9, h / 2 + 0.3, -R * 0.82, 1.2, h, 1.6, STONE[3], "Limestone", { lod = "near", solid = true })
	end
	for m = 1, size do
		local y = T.floor + m * T.step
		box(out, "TankNotch", "Block", 3.6, y, -R * 0.86 - 0.25, if m == 4 then 3.2 else 1.7, 0.28, 0.25, if m == 4 then "#ffe27a" else GOLD, if m == 4 then "Neon" else "Metal", { lod = "near" })
	end
	return out
end
-- The raft: a reed mat on crossed logs, round its middle (its top at y = 0).
function Rooms.raft(): Out
	local out: Out = {}
	for k = -4, 4 do
		local w = math.sqrt(1 - (k / 5.4) ^ 2) * 11
		box(out, "RaftLog", "Cylinder", 0, -0.7, k * 1.25, w, 1.3, 1.3, if k % 2 == 0 then "#8a6a42" else "#7a5c38", "Wood", { lod = "near", solid = true })
	end
	for _, s in { -1, 1 } do
		box(out, "RaftBeam", "Block", s * 3, -0.1, 0, 0.8, 0.35, 10.4, "#6d5232", "Wood", { lod = "near", solid = true })
		for k = -3, 3 do
			box(out, "RaftLash", "Block", s * 3, -0.05, k * 1.25, 1.1, 0.42, 0.35, "#c9b27a", "Fabric", { lod = "fine" })
		end
	end
	return out
end

-- ---- All of them ---------------------------------------------------------------------------------------------

local MAKE = { walls = walls, idol = idolRoom, boulder = run, cisterns = cisterns } :: { [string]: () -> Out }
local HANDED = {
	Serpent = Serpent,
	Temple = Temple,
	box = box,
	post = post,
	rod = rod,
	hash = hash,
	pick = pick,
	floor = floor,
	wall = wall,
	ceiling = ceiling,
	torch = torch,
	column = column,
	pots = pots,
	rubble = rubble,
	endWall = endWall,
	brazier = brazier,
	hanging = hanging,
	doorway = doorway,
}
for _, file in { "SerpentDeep", "SerpentCoil" } do
	for id, make in shared(file)(Rooms, HANDED) do
		MAKE[id] = make
	end
end
function Rooms.pieces(id: string): Out
	return MAKE[id]()
end
-- Each room's way in (feet, facing its way out), its way on, and the spot half way where there is one.
Rooms.IN = {
	walls = { u = 0, y = 0, v = 8 },
	idol = { u = 0, y = 0, v = 8 },
	boulder = { u = 0, y = 0, v = 8 },
	cisterns = { u = 0, y = 0, v = 8 },
	watchers = { u = 0, y = 0, v = 8 },
	halls = { u = 0, y = 0, v = 8 },
	heart = { u = 0, y = 0, v = 8 },
	coil = { u = 0, y = 0, v = 9 },
} :: { [string]: { u: number, y: number, v: number } }
Rooms.OUT = {
	walls = { u = 0, y = 0, v = WH.len, s = -1 },
	idol = { u = 0, y = 0, v = ID.len, s = -1 },
	boulder = { u = 0, y = Rooms.runY(BR.len), v = BR.len, s = -1 },
	cisterns = { u = 0, y = CI.ledge, v = CI.len, s = -1 },
	watchers = { u = 0, y = 0, v = Serpent.WATCH.len, s = -1 },
	halls = { u = 0, y = 0, v = Rooms.HALL.len, s = -1 },
	heart = { u = 0, y = 0, v = Rooms.HEART.len, s = -1 },
} :: { [string]: { u: number, y: number, v: number, s: number } }

return Rooms
