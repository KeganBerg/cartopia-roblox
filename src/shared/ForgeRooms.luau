--!strict
-- Inside the Ember Forge under Mount Ember (shared/Forge has the rules): its rooms, each a hollow of its
-- own far underground, stepped into behind a fade (client/Forge builds a room as you're about to go in and
-- clears it once you've gone). A room is a frame { x, y, z } whose z runs from the way in to the way out;
-- everything's a list of pieces in shared/IslandKit's shape (u = x, v = z). What moves (valves, set lava,
-- gates, levers, bellows, the pot, doors) is a list of its own, round its own middle.
--
--   cooling   a long hall over three channels of lava, water pipes and sprinklers hung along it
--   furnaces  lava falling down the far wall through stone gates, three furnaces at its foot, the bellows
--   pour      the great pot in its gantry and the mould of a car beneath
--   splash    the Caldera on its cradle and the tunnel out (shared/ForgeTunnel)

local function shared(name: string): any
	local env = (getfenv(1) :: any)
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end
local Kit = shared("IslandKit")
local Forge = shared("Forge")

local Rooms = {}

type Piece = { [string]: any }
type Out = { Piece }
export type Room = { x: number, y: number, z: number, half: number, z0: number, z1: number, low: number, high: number }

local box, post, rod, hash = Kit.box, Kit.post, Kit.rod, Kit.hash
local HALF_PI = math.pi / 2
local ROCK = { "#3d3734", "#4a4440", "#2f2a28", "#453d38" }
local FLAG = { "#575049", "#4c4640", "#625950", "#514a44" }
local BRICK = { "#6e3b2c", "#7b4433", "#5f3226" }
local IRON, IRON_D, IRON_L = "#3a3d42", "#26282c", "#565b62"
local RUST, COPPER, BRASS = "#7a4a30", "#b5683c", "#c99a3e"
local LAVA, HOT = "#ff6a1f", "#ffb040"
Rooms.LAVA, Rooms.HOT, Rooms.IRON = LAVA, HOT, IRON
Rooms.DOOR_W, Rooms.DOOR_H = 10, 13

-- ---- Where each room is ------------------------------------------------------------------------------

Rooms.ROOMS = {
	cooling = { x = -7640, y = -110, z = 200, half = 26, z0 = -8, z1 = 186, low = -14, high = 44 },
	furnaces = { x = -7740, y = -110, z = 200, half = 48, z0 = -8, z1 = 96, low = -10, high = 48 },
	pour = { x = -7850, y = -110, z = 200, half = 44, z0 = -8, z1 = 112, low = -14, high = 50 },
	splash = { x = -8010, y = -200, z = 0, half = 84, z0 = -8, z1 = 1040, low = -20, high = 150 },
} :: { [string]: Room }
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
function Rooms.at(id: string, u: number, y: number, v: number): { x: number, y: number, z: number, yaw: number? }
	local r = Rooms.ROOMS[id]
	return { x = r.x + u, y = r.y + y, z = r.z + v }
end
function Rooms.into(id: string, x: number, y: number, z: number): (number, number, number)
	local r = Rooms.ROOMS[id]
	return x - r.x, y - r.y, z - r.z
end
-- Where they're set down in each, and its way on (s: which way it faces).
Rooms.IN = {
	cooling = { u = 0, y = 0, v = 8 },
	furnaces = { u = 0, y = 0, v = 8 },
	pour = { u = 0, y = 0, v = 8 },
	splash = { u = 0, y = 0, v = 8 },
} :: { [string]: { u: number, y: number, v: number } }
Rooms.OUT = {
	cooling = { u = 0, y = 0, v = Forge.HALL - 2, s = -1 },
	furnaces = { u = 0, y = 0, v = 88, s = -1 },
	pour = { u = 0, y = 0, v = 104, s = -1 },
} :: { [string]: { u: number, y: number, v: number, s: number } }

-- ---- Building blocks ---------------------------------------------------------------------------------

local function pick(list: { string }, a: number, b: number): string
	return list[math.floor(hash(a, b) * #list) + 1]
end

-- A floor of worn slabs over dark rock, an iron kerb along any edge that drops into lava (kerbs: the v's).
local function floor(out: Out, u0: number, u1: number, v0: number, v1: number, seed: number, kerbs: { number }?)
	box(out, "FloorBed", "Block", (u0 + u1) / 2, -4.1, (v0 + v1) / 2, u1 - u0, 7.4, v1 - v0, ROCK[3], "Basalt", { lod = "near", solid = true })
	local nu, nv = math.max(1, math.floor((u1 - u0) / 8 + 0.5)), math.max(1, math.floor((v1 - v0) / 8 + 0.5))
	local du, dv = (u1 - u0) / nu, (v1 - v0) / nv
	for i = 0, nu - 1 do
		for j = 0, nv - 1 do
			local r = hash(seed + i * 7, j * 13 + 5)
			box(out, "FloorSlab", "Block", u0 + (i + 0.5) * du, -0.3 + r * 0.05, v0 + (j + 0.5) * dv, du - 0.3, 0.6, dv - 0.3, pick(FLAG, seed + i, j), "Slate", { lod = "near", solid = true })
		end
	end
	for _, v in kerbs or {} do
		box(out, "FloorKerb", "Block", (u0 + u1) / 2, -0.35, v, u1 - u0, 1, 1.1, IRON, "DiamondPlate", { lod = "near", solid = true })
		for k = 0, math.floor((u1 - u0) / 5) do
			post(out, "KerbRivet", u0 + 1 + k * 5, 0.14, v, 0.14, 0.42, IRON_L, "Metal", { lod = "fine" })
		end
	end
end

-- An iron column up the wall: plates and rivets.
local function stanchion(out: Out, u: number, v: number, H: number, nu: number, nv: number)
	local ry = math.atan2(nu, nv)
	local function put(n: string, off: number, y: number, w: number, h: number, d: number, c: string, lod: string)
		box(out, n, "Block", u + nu * off, y, v + nv * off, w, h, d, c, "Metal", { lod = lod, ry = ry })
	end
	-- (Its flange stands clear of the hewn rock, whose faces reach 2.5 out.)
	put("Stanchion", 1.3, H / 2, 1, H - 0.1, 2.4, IRON, "near")
	put("StanchionFace", 2.7, H / 2, 2.4, H, 0.35, IRON_L, "near")
	put("StanchionFoot", 1.8, 0.7, 3.4, 1.4, 3.2, IRON_D, "near")
	put("StanchionCap", 1.9, H - 1, 3.2, 1.4, 3.2, IRON_D, "near")
	for k = 0, math.floor((H - 6) / 4) do
		for _, e in { -0.8, 0.8 } do
			box(out, "StanchionRivet", "Ball", u + nu * 2.9 + nv * e, 3.6 + k * 4, v + nv * 2.9 - nu * e, 0.42, 0.42, 0.42, IRON_D, "Metal", { lod = "fine" })
		end
	end
end

-- A wall from a to b ({ u, v } each), the room on `to`'s side: hewn rock over a brick footing, an iron
-- column at each bay, a run of pipe along it. foot: where it starts (over a doorway).
local function wall(out: Out, a: { number }, b: { number }, H: number, to: { number }, seed: number, foot: number?, bare: boolean?)
	local du, dv = b[1] - a[1], b[2] - a[2]
	local len = math.sqrt(du * du + dv * dv)
	du, dv = du / len, dv / len
	local nu, nv = dv, -du
	if (to[1] - a[1]) * nu + (to[2] - a[2]) * nv < 0 then
		nu, nv = -nu, -nv
	end
	local ry = math.atan2(-dv, du)
	local base = foot or 0
	local function put(n: string, at: number, y: number, off: number, w: number, h: number, d: number, c: string, m: string, lod: string, solid: boolean?): Piece
		return box(out, n, "Block", a[1] + du * at + nu * off, y, a[2] + dv * at + nv * off, w, h, d, c, m, { lod = lod, solid = solid, ry = ry })
	end
	put("WallRock", len / 2, (H + base) / 2 - (if foot then 0 else 3.5), -2, len + 0.2, H - base + (if foot then 0 else 7), 4, ROCK[3], "Basalt", "near", true)
	if not foot then
		-- The dark along the foot of it, over the slabs and up the bricks.
		put("FootShade", len / 2, 0.1, 1, len, 0.05, 9, ROCK[3], "Basalt", "near").soft = true
		out[#out].t = 1
	end
	local bays = math.max(1, math.floor(len / 14 + 0.5))
	local W = len / bays
	for i = 0, bays - 1 do
		local mid = (i + 0.5) * W
		local low = base
		if not foot then
			-- (Brick to the height of a man and a half, a course standing proud on top.)
			local rows = 5
			for r = 0, rows - 1 do
				local cut = if r % 2 == 0 then 0.5 else 0.32
				for q = 0, 1 do
					local w = W * (if q == 0 then cut else 1 - cut)
					put("WallBrick", i * W + (if q == 0 then w / 2 else W * cut + w / 2), 0.8 + r * 1.6, 0.35, w - 0.08, 1.52, 0.9, pick(BRICK, seed + i * 5 + q, r), "Brick", "near")
				end
			end
			put("WallCourse", mid, 8.4, 0.55, W + 0.05, 0.8, 1.5, BRICK[3], "Brick", "near")
			low = 8.8
		end
		-- Rock above, hacked out with picks: big tilted faces.
		local tall = H - low
		local rows = math.max(1, math.floor(tall / 7))
		for r = 0, rows - 1 do
			for q = 0, 1 do
				local z = hash(seed + i * 3 + q, r + 11)
				local p = put("WallHewn", (i + 0.25 + q * 0.5) * W + (z - 0.5) * 2, low + (r + 0.5) * tall / rows, -0.2 + z * 0.9, W * 0.56, tall / rows + 1.6, 2.6, pick(ROCK, seed + i + q * 3, r), "Basalt", "near")
				p.rz = (z - 0.5) * 0.34
				p.rx = (hash(r, seed + i + q) - 0.5) * 0.2
			end
		end
	end
	if not foot and not bare then
		for i = 0, bays do
			-- (The end ones clear of the next wall's rock.)
			local at = if len > 14 then math.clamp(i * W, 5.2, len - 5.2) else len / 2
			if len > 14 or i == 0 then
				stanchion(out, a[1] + du * at, a[2] + dv * at, H, nu, nv)
			end
		end
		for k, y in { 10.6, 11.9 } do
			local o = 1.9 + k * 0.1
			rod(out, "WallPipe", { a[1] + nu * o, y, a[2] + nv * o }, { b[1] + nu * o, y, b[2] + nv * o }, if k == 1 then 1 else 0.6, if k == 1 then COPPER else IRON_L, "Metal", { lod = "near" })
		end
		for i = 0, bays - 1 do
			put("PipeCollar", (i + 0.5) * W, 10.6, 2, 0.7, 1.4, 1.4, BRASS, "Metal", "fine")
		end
	end
end

-- An oil lamp in a cage, hung on a rod from (u, y, v).
local function lamp(out: Out, u: number, y: number, v: number, drop: number, bright: number?)
	rod(out, "LampRod", { u, y, v }, { u, y - drop, v }, 0.24, IRON_D, "Metal", { lod = "near" })
	post(out, "LampHood", u, y - drop - 0.5, v, 0.5, 3, IRON, "Metal", { lod = "near" })
	post(out, "LampTop", u, y - drop, v, 0.7, 1.4, IRON_D, "Metal", { lod = "near" })
	box(out, "LampGlass", "Egg", u, y - drop - 1.5, v, 1.5, 2, 1.5, "#ffd08a", "Neon", { lod = "near", light = { range = 38, brightness = bright or 1.2, colour = "#ffc27a" } })
	for k = 0, 3 do
		local a = k * HALF_PI + 0.4
		rod(out, "LampCage", { u + math.sin(a) * 1.1, y - drop - 0.5, v + math.cos(a) * 1.1 }, { u + math.sin(a) * 0.7, y - drop - 2.8, v + math.cos(a) * 0.7 }, 0.12, IRON_D, "Metal", { lod = "fine" })
	end
	post(out, "LampRing", u, y - drop - 2.9, v, 0.16, 1.6, IRON_D, "Metal", { lod = "fine" })
end

-- The roof: hewn rock over riveted trusses, a lamp under every other one.
local function roof(out: Out, u0: number, u1: number, v0: number, v1: number, H: number, seed: number, lamps: number?)
	local mid, wide = (u0 + u1) / 2, u1 - u0
	box(out, "RoofRock", "Block", mid, H + 3, (v0 + v1) / 2, wide + 8, 6, v1 - v0 + 8, ROCK[3], "Basalt", { lod = "near", solid = true })
	local n = math.max(1, math.floor((v1 - v0) / 16 + 0.5))
	for k = 0, n - 1 do
		local v = v0 + (k + 0.5) * (v1 - v0) / n
		for q = 0, 2 do
			local z = hash(seed + k, q)
			local p = box(out, "RoofHewn", "Block", u0 + (q + 0.5) * wide / 3, H - 0.2 - z, v + (z - 0.5) * 5, wide / 3 + 3, 3, 13, pick(ROCK, seed + k, q), "Basalt", { lod = "near" })
			p.rz, p.rx = (z - 0.5) * 0.3, (hash(q, seed + k) - 0.5) * 0.26
		end
		local y = H - 4.6
		box(out, "TrussTop", "Block", mid, y + 1.7, v, wide, 0.7, 1.2, IRON, "Metal", { lod = "near" })
		box(out, "TrussFoot", "Block", mid, y - 1.7, v, wide, 0.7, 1.2, IRON, "Metal", { lod = "near" })
		local bits = math.max(4, math.floor(wide / 5 / 2) * 2)
		for q = 0, bits - 1 do
			local a, b = u0 + q * wide / bits, u0 + (q + 1) * wide / bits
			local up = q % 2 == 0
			rod(out, "TrussWeb", { a, y + (if up then -1.6 else 1.6), v }, { b, y + (if up then 1.6 else -1.6), v }, 0.4, IRON_L, "Metal", { lod = "near" })
		end
		if k % 2 == 0 then
			lamp(out, mid + (if lamps then lamps * (if k % 4 == 0 then 1 else -1) else 0), y - 2, v, 3.4)
		end
	end
end

-- Bare rock behind it all, wall to roof: no daylight between the stones. gap: { half wide, high } left
-- open in the far end.
local function shell(out: Out, U: number, v0: number, v1: number, top: number, gap: { number }?)
	local function put(u: number, y: number, v: number, w: number, h: number, d: number)
		box(out, "RockShell", "Block", u, y, v, w, h, d, "#1a1514", "Basalt", { lod = "near" })
	end
	local tall = top + 10
	local mid = tall / 2 - 6
	for _, e in { -1, 1 } do
		put(e * (U + 5), mid, (v0 + v1) / 2, 4, tall, v1 - v0 + 14)
	end
	put(0, mid, v0 - 5, U * 2 + 14, tall, 4)
	if gap then
		for _, e in { -1, 1 } do
			put(e * (gap[1] + U + 7) / 2, mid, v1 + 5, U + 7 - gap[1], tall, 4)
		end
		put(0, (gap[2] + tall - 6) / 2, v1 + 5, gap[1] * 2, tall - 6 - gap[2], 4)
	else
		put(0, mid, v1 + 5, U * 2 + 14, tall, 4)
	end
end
-- Lava in a pit: the skin of it, and light off it.
local function lava(out: Out, u0: number, u1: number, v0: number, v1: number, y: number)
	box(out, "LavaBed", "Block", (u0 + u1) / 2, y - 1.3, (v0 + v1) / 2, u1 - u0, 2, v1 - v0, HOT, "Neon", { lod = "near" })
	box(out, "LavaSkin", "Block", (u0 + u1) / 2, y - 0.25, (v0 + v1) / 2, u1 - u0, 0.5, v1 - v0, LAVA, "CrackedLava", { lod = "near", t = 0.12, heat = true, flow = { way = "u", speed = 0.9, wide = v1 - v0 } })
	local n = math.max(1, math.floor((v1 - v0) / 16 + 0.5))
	for k = 0, n - 1 do
		for _, e in { -0.27, 0.27 } do
			local v = v0 + (k + 0.5) * (v1 - v0) / n
			box(out, "LavaSwell", "Egg", (u0 + u1) / 2 + e * (u1 - u0), y - 0.3, v + (hash(k, math.floor(u0)) - 0.5) * 6, 5, 1.1, 4, HOT, "Neon", { lod = "near", light = { range = 30, brightness = 1.6, colour = "#ff8a3a" } })
			box(out, "LavaCrust", "Egg", (u0 + u1) / 2 + e * (u1 - u0) + 3, y - 0.1, v - 2, 4.4, 0.7, 3.4, ROCK[3], "Basalt", { lod = "fine" })
		end
	end
end

-- A sign on iron straps: words facing -v (yaw turns it).
local function sign(out: Out, words: string, u: number, y: number, v: number, w: number, h: number, yaw: number?)
	local ry = yaw or 0
	box(out, "ForgeSign", "Block", u, y, v, w, h, 0.4, "#4a1c10", "Metal", { lod = "near", ry = ry, text = words, tc = "#ffc46a", ts = "#1d0a05", tw = 3, font = "LuckiestGuy", pad = 0.12 })
	box(out, "SignRim", "Block", u + math.sin(ry) * 0.14, y, v + math.cos(ry) * 0.14, w + 0.7, h + 0.7, 0.4, IRON_D, "Metal", { lod = "near", ry = ry })
	for _, ex in { -1, 1 } do
		for _, ey in { -1, 1 } do
			local o = ex * (w / 2 + 0.08)
			box(out, "SignBolt", "Ball", u + math.cos(ry) * o - math.sin(ry) * 0.12, y + ey * (h / 2 + 0.08), v - math.sin(ry) * o - math.cos(ry) * 0.12, 0.34, 0.34, 0.34, BRASS, "Metal", { lod = "fine" })
		end
	end
end

-- The frame of a doorway in an end wall at v (s = 1 looks toward +v, -1 toward -v).
local function doorway(out: Out, v: number, s: number, words: string?)
	local W, H = Rooms.DOOR_W, Rooms.DOOR_H
	for _, e in { -1, 1 } do
		box(out, "DoorJamb", "Block", e * (W / 2 + 1.2), H / 2, v + s * 1.2, 2.4, H, 3, IRON, "Metal", { lod = "near", solid = true })
		box(out, "DoorJambFace", "Block", e * (W / 2 + 1.2), H / 2, v + s * 2.8, 1.5, H, 0.3, IRON_L, "Metal", { lod = "near" })
		for k = 0, 4 do
			box(out, "JambRivet", "Ball", e * (W / 2 + 1.2), 1.4 + k * 2.6, v + s * 3, 0.5, 0.5, 0.5, IRON_D, "Metal", { lod = "fine" })
		end
	end
	box(out, "DoorHead", "Block", 0, H + 1.1, v + s * 1.3, W + 6.4, 2.4, 3.4, IRON, "Metal", { lod = "near" })
	-- A great gear over it, the works that lifted the door.
	local y = H + 4.4
	box(out, "DoorGear", "Cylinder", 0, y, v + s * 1.6, 1, 4.4, 4.4, BRASS, "Metal", { lod = "near", ry = HALF_PI })
	box(out, "DoorGearHub", "Cylinder", 0, y, v + s * 1.9, 1.2, 1.4, 1.4, IRON_D, "Metal", { lod = "near", ry = HALF_PI })
	for k = 0, 9 do
		local a = k / 10 * math.pi * 2
		box(out, "GearTooth", "Block", math.sin(a) * 2.5, y + math.cos(a) * 2.5, v + s * 1.6, 0.8, 1, 0.9, BRASS, "Metal", { lod = "near", rz = -a })
	end
	if words then
		sign(out, words, 0, H + 1.1, v + s * 3.3, W + 2, 1.9, if s < 0 then 0 else math.pi)
	end
end
-- The door's leaf, round the middle of its foot: riveted plate, bands and a wheel.
function Rooms.door(s: number): Out
	local out: Out = {}
	local W, H = Rooms.DOOR_W, Rooms.DOOR_H
	local f = s * 0.8
	box(out, "DoorLeaf", "Block", 0, H / 2, 0, W + 0.4, H + 0.4, 1.4, RUST, "CorrodedMetal", { lod = "near", solid = true })
	for _, y in { 1.2, H / 2, H - 1.2 } do
		box(out, "DoorBand", "Block", 0, y, f, W, 1.3, 0.4, IRON, "Metal", { lod = "near" })
		for k = 0, 5 do
			box(out, "DoorRivet", "Ball", -W / 2 + 0.9 + k * (W - 1.8) / 5, y, f + s * 0.2, 0.5, 0.5, 0.5, IRON_L, "Metal", { lod = "near" })
		end
	end
	box(out, "DoorWheel", "Cylinder", 0, H / 2, f + s * 0.5, 0.5, 4, 4, IRON_D, "Metal", { lod = "near", ry = HALF_PI })
	box(out, "DoorWheelFace", "Cylinder", 0, H / 2, f + s * 0.6, 0.5, 3, 3, RUST, "CorrodedMetal", { lod = "near", ry = HALF_PI })
	for k = 0, 2 do
		box(out, "DoorSpoke", "Block", 0, H / 2, f + s * 0.8, 3.6, 0.4, 0.3, IRON_L, "Metal", { lod = "near", rz = k * math.pi / 3 })
	end
	box(out, "DoorHub", "Ball", 0, H / 2, f + s * 0.95, 1, 1, 1, BRASS, "Metal", { lod = "near" })
	return out
end
-- An end wall with its doorway: in three parts.
local function endWall(out: Out, half: number, v: number, H: number, s: number, seed: number, words: string?)
	local W, D = Rooms.DOOR_W, Rooms.DOOR_H
	local inside = { 0, v + s * 10 }
	wall(out, { -half, v }, { -W / 2 - 1, v }, H, inside, seed)
	wall(out, { W / 2 + 1, v }, { half, v }, H, inside, seed + 5)
	wall(out, { -W / 2 - 1, v }, { W / 2 + 1, v }, H, inside, seed + 9, D + 0.4)
	doorway(out, v, s, words)
end

-- Things left lying about since 1931: a coal heap and shovel, a crate of moulds, an anvil.
local function coal(out: Out, u: number, v: number, seed: number)
	for k = 0, 9 do
		local a, d = k * 2.4, math.sqrt(k) * 1.1
		local z = 1 + hash(seed, k) * 1.1
		box(out, "CoalLump", "Block", u + math.sin(a) * d, 1.6 - d * 0.42, v + math.cos(a) * d, z * 1.6, z, z * 1.3, if k % 3 == 0 then "#1d1b1c" else "#29262a", "Slate", { lod = "near", ry = a, rz = z })
	end
	box(out, "CoalHeap", "Egg", u, 0.2, v, 8, 3.4, 7, "#1b191a", "Slate", { lod = "near" })
	rod(out, "ShovelShaft", { u + 3, 0.6, v - 2.4 }, { u + 1.2, 6, v + 0.4 }, 0.3, "#7a5a3a", "Wood", { lod = "near" })
	box(out, "ShovelBlade", "Block", u + 3.2, 0.7, v - 2.7, 1.6, 1.9, 0.2, IRON_L, "Metal", { lod = "near", rx = 0.5, ry = 0.6 })
end
local function anvil(out: Out, u: number, v: number, yaw: number)
	post(out, "AnvilBlock", u, 0, v, 2.2, 3.2, "#5a4030", "Wood", { lod = "near", solid = true })
	local c, s = math.cos(yaw), math.sin(yaw)
	box(out, "AnvilFoot", "Block", u, 2.5, v, 2.6, 0.6, 1.7, IRON_D, "Metal", { lod = "near", ry = yaw })
	box(out, "AnvilWaist", "Block", u, 3.1, v, 1.4, 0.9, 1, IRON_D, "Metal", { lod = "near", ry = yaw })
	box(out, "AnvilFace", "Block", u, 3.9, v, 3.4, 0.9, 1.4, IRON, "Metal", { lod = "near", ry = yaw })
	box(out, "AnvilHorn", "Egg", u + c * 2.2, 3.95, v - s * 2.2, 2.4, 0.8, 1, IRON, "Metal", { lod = "near", ry = yaw })
	rod(out, "HammerShaft", { u - c, 4.5, v + s }, { u + c * 0.8, 4.6, v - s * 0.8 + 0.8 }, 0.24, "#8a6a44", "Wood", { lod = "near" })
	box(out, "HammerHead", "Block", u + c * 0.8, 4.7, v - s * 0.8 + 0.8, 0.8, 0.7, 1.4, IRON_L, "Metal", { lod = "near", ry = yaw })
end

-- ---- 1. The Cooling Hall --------------------------------------------------------------------------------

local CO = { half = 20, high = 34, lava = -2.2 }
Rooms.COOLING = CO
-- Each valve's own metal, on its wheel, its pipe and its sprinklers.
Rooms.VALVES = { "#d0703a", "#e0b040", "#4fa58c" }
local PIPE_Y = 19
function Rooms.valveAt(c: any, k: number): (number, number)
	-- (On the near bank, spread across it.)
	return if #c.valves == 1 then 13 else (k - 2) * 12, c.v - 5
end
local function cooling(): Out
	local out: Out = {}
	local U, L, H = CO.half, Forge.HALL, CO.high
	local list = Forge.channels(1) -- (where the channels are is the same for everyone)
	local from = 0
	for n, c in list do
		local v1 = c.v + c.rows * Forge.PAD.d
		floor(out, -U, U, from, c.v, 10 + n, if n == 1 then { c.v } else { from, c.v })
		lava(out, -U, U, c.v, v1, CO.lava)
		-- Rock banked up in the corners, clear of the pads.
		for _, e in { -1, 1 } do
			for k = 0, c.rows - 1 do
				local z = hash(n * 7 + k, e + 3)
				box(out, "BankRock", "Block", e * (U - 1.6 - z), CO.lava, c.v + (k + 0.5) * Forge.PAD.d, 4 + z * 2, 3 + z * 3, 6 + z * 2, pick(ROCK, n, k + e), "Basalt", { lod = "near", ry = z * 2, rz = z - 0.5 })
			end
		end
		from = v1
	end
	floor(out, -U, U, from, L, 20, { from })
	for _, e in { -1, 1 } do
		wall(out, { e * U, 0 }, { e * U, L }, H, { 0, 0 }, if e < 0 then 30 else 44)
	end
	endWall(out, U, 0, H, 1, 60)
	endWall(out, U, L, H, -1, 70, "FURNACES")
	roof(out, -U, U, 0, L, H, 80, 14)
	shell(out, U, 0, L, H)
	-- The water tank the pipes come from, over the way in.
	for _, u in { -9, 9 } do
		box(out, "WaterTank", "Cylinder", u, 25, 5.2, 9, 7, 7, COPPER, "Metal", { lod = "near" })
		for _, o in { -3.4, 0, 3.4 } do
			box(out, "TankBand", "Cylinder", u + o, 25, 5.2, 0.6, 7.4, 7.4, BRASS, "Metal", { lod = "near" })
		end
		rod(out, "TankPipe", { u, 21.6, 5.2 }, { u, PIPE_Y, 10 }, 1, COPPER, "Metal", { lod = "near" })
	end
	coal(out, -14, 9, 3)
	anvil(out, 14, 11, 0.5)
	anvil(out, -14, L - 9, 1.2)
	sign(out, "TURN A VALVE, THEN CROSS QUICKLY", 0, 15.5, 21.8, 24, 2.6)
	for _, e in { -1, 1 } do
		rod(out, "SignChain", { e * 10, 16.8, 21.8 }, { e * 10, H - 6, 21.8 }, 0.24, IRON_L, "Metal", { lod = "near" })
	end
	return out
end
-- A player's own pipes: each valve's run along the roof with a sprinkler over every pad it wets. Where it
-- wets none the pipe has rusted through, its broken ends hanging.
function Rooms.pipes(c: any): Out
	local out: Out = {}
	for k, pads in c.valves do
		local hue = Rooms.VALVES[if #c.valves == 1 then 2 else k]
		local vu, vv = Rooms.valveAt(c, k)
		local off, y = (k - (#c.valves + 1) / 2) * 1.7, PIPE_Y - (k - 1) * 1.5
		-- Up from the wheel's stand and out over the lava.
		rod(out, "ValvePipe", { vu, 3, vv + 1 }, { vu, y, vv + 1 }, 0.9, hue, "Metal", { lod = "near" })
		box(out, "PipeElbow", "Ball", vu, y, vv + 1, 1.3, 1.3, 1.3, hue, "Metal", { lod = "near" })
		local pu, pv, last = vu, vv + 1, 0
		for i, p in pads do
			local u, v = Forge.pad(c, p)
			u += off
			if p.row > last + 1 then
				-- (Broken off: a stub hanging down, and it starts again further on, going nowhere.)
				if last > 0 then
					rod(out, "BrokenPipe", { pu, y, pv }, { pu + 0.8, y - 1.6, pv + 3.2 }, 0.8, hue, "CorrodedMetal", { lod = "near" })
				end
				rod(out, "BrokenPipe", { u, y, v - 3 }, { u, y, v }, 0.8, hue, "CorrodedMetal", { lod = "near" })
			else
				rod(out, "WaterPipe", { pu, y, pv }, { u, y, v }, 0.8, hue, "Metal", { lod = "near" })
			end
			box(out, "PipeJoint", "Ball", u, y, v, 1.2, 1.2, 1.2, hue, "Metal", { lod = "near" })
			rod(out, "SprinklerDrop", { u, y, v }, { u, y - 2.4, v }, 0.5, hue, "Metal", { lod = "near" })
			box(out, "Sprinkler", "Cylinder", u, y - 2.7, v, 0.7, 2.6, 2.6, hue, "Metal", { lod = "near", rz = HALF_PI, tag = `{k}.{i}` })
			pu, pv, last = u, v, p.row
		end
		-- Hung from the roof.
		rod(out, "PipeHanger", { pu, y, pv }, { pu, CO.high - 6, pv }, 0.2, IRON_L, "Metal", { lod = "fine" })
	end
	return out
end
-- A valve's stand (the pipe rises behind it) and its wheel, round its hub.
function Rooms.valveStand(hue: string): Out
	local out: Out = {}
	post(out, "ValveFoot", 0, 0, 0, 0.5, 3, IRON_D, "Metal", { lod = "near", solid = true })
	post(out, "ValveStem", 0, 0.5, 0, 3, 1.3, IRON, "Metal", { lod = "near", solid = true })
	box(out, "ValveBody", "Ball", 0, 3.9, 0.3, 2.2, 2.2, 2.2, hue, "Metal", { lod = "near" })
	rod(out, "ValveBack", { 0, 3.9, 0.3 }, { 0, 3.9, 1 }, 1.2, hue, "Metal", { lod = "near" })
	for k = 0, 5 do
		local a = k / 6 * math.pi * 2
		box(out, "ValveBolt", "Ball", math.sin(a) * 1.2, 0.6, math.cos(a) * 1.2, 0.36, 0.36, 0.36, IRON_L, "Metal", { lod = "fine" })
	end
	return out
end
function Rooms.valveWheel(hue: string): Out
	local out: Out = {}
	for k = 0, 11 do
		local a, b = k / 12 * math.pi * 2, (k + 1) / 12 * math.pi * 2
		rod(out, "ValveRim", { math.sin(a) * 1.7, math.cos(a) * 1.7, 0 }, { math.sin(b) * 1.7, math.cos(b) * 1.7, 0 }, 0.42, hue, "Metal", { lod = "near" })
	end
	for k = 0, 2 do
		box(out, "ValveSpoke", "Block", 0, 0, 0, 3.3, 0.3, 0.24, IRON_L, "Metal", { lod = "near", rz = k * math.pi / 3 })
	end
	box(out, "ValveHub", "Ball", 0, 0, -0.1, 0.9, 0.9, 0.9, BRASS, "Metal", { lod = "near" })
	return out
end
-- Lava set hard: one pad, round the middle of its top. Tag "crack": what glows through as it melts.
function Rooms.crust(seed: number): Out
	local out: Out = {}
	local P = Forge.PAD
	box(out, "SetLava", "Block", 0, -1.4, 0, P.w + 0.5, 2.8, P.d + 0.2, ROCK[1], "Basalt", { lod = "near", solid = true })
	for k = 0, 4 do
		local z = hash(seed, k)
		box(out, "SetLump", "Egg", ({ -3, 2.8, -0.4, 3.2, -2.7 })[k + 1], -0.05, ({ -2.4, -2.6, 0.5, 2.3, 2.5 })[k + 1], 3.2 + z * 1.6, 0.6, 2.8 + z, pick(ROCK, seed, k), "Basalt", { lod = "near", ry = z * 3 })
	end
	-- (A star of cracks from the middle.)
	local pu, pv = {}, {}
	for k = 0, 5 do
		local a = k / 6 * math.pi * 2 + hash(seed, k + 9) * 0.6
		pu[k], pv[k] = math.sin(a) * P.w * 0.5, math.cos(a) * P.d * 0.48
		local mu, mv = pu[k] * 0.5 + (hash(k, seed) - 0.5) * 1.6, pv[k] * 0.5 + (hash(seed, k + 20) - 0.5) * 1.6
		for _, q in { { 0.3, 0, mu, mv }, { mu, mv, pu[k], pv[k] } } do
			Kit.span(out, "SetCrack", "Block", { q[1], 0.05, q[2] }, { q[3], 0.05, q[4] }, 0.42, 0.1, LAVA, "Neon", { lod = "near", tag = "crack" })
		end
	end
	return out
end

-- ---- 2. The Furnaces ----------------------------------------------------------------------------------------

-- The far wall is at v = BACK. The trough runs along it at TOP, a chute falls from it to each furnace, and
-- the cross troughs join the chutes half way down.
local FU = { half = 42, high = 40, back = 88, top = 33, head = 28, cross = 21, foot = 12, wide = 5, cols = { -29, -13, 13, 29 } }
Rooms.FURNACE = FU
Rooms.LEVER_V = 41
function Rooms.leverAt(k: number): number
	return (3 - k) * 7 -- (+u is on your left, facing the wall)
end
-- The walk to the bellows is on the drain's side; a gutter crosses it.
FU.gutter = { v0 = 50, v1 = 59, inner = 21 }
function Rooms.bellowsAt(side: number, n: number): (number, number)
	-- (n: 1 small .. 3 big, side by side along the side wall.)
	return side * 33, 86 - n * 7.4 + 2
end
-- Everything that's the same for everyone; side: which end the bellows are at.
local function furnaces(uid: number?): Out
	local out: Out = {}
	local w = Forge.works(uid or 1)
	local side = if w.drain == 1 then -1 else 1
	local U, H, B = FU.half, FU.high, FU.back
	floor(out, -U, U, 0, FU.gutter.v0, 100)
	-- The floor past the levers, with the gutter cut across the bellows' side of it.
	local G = FU.gutter
	local a, b = if side < 0 then -G.inner else -U, if side < 0 then U else G.inner
	floor(out, a, b, G.v0, B, 120)
	local gu0, gu1 = math.min(side * G.inner, side * U), math.max(side * G.inner, side * U)
	floor(out, gu0, gu1, G.v1, B, 140, { G.v1 })
	box(out, "GutterBed", "Block", (gu0 + gu1) / 2, -2.2, (G.v0 + G.v1) / 2, gu1 - gu0, 2.6, G.v1 - G.v0, ROCK[1], "Basalt", { lod = "near", solid = true })
	box(out, "FloorKerb", "Block", (gu0 + gu1) / 2, -0.35, G.v0, gu1 - gu0, 1, 1.1, IRON, "DiamondPlate", { lod = "near", solid = true })
	-- A brick wall keeps the walk apart, so the gutter's the only way over.
	local wu = side * G.inner
	for r = 0, 5 do
		box(out, "WalkWall", "Block", wu, 0.8 + r * 1.6, (G.v0 + B) / 2, 2, 1.54, B - G.v0, BRICK[r % 3 + 1], "Brick", { lod = "near", solid = true })
	end
	box(out, "WalkWallCap", "Block", wu, 9.9, (G.v0 + B) / 2, 2.8, 0.7, B - G.v0 + 0.6, IRON, "Metal", { lod = "near", solid = true })
	for _, e in { -1, 1 } do
		wall(out, { e * U, 0 }, { e * U, B }, H, { 0, 0 }, if e < 0 then 150 else 163)
	end
	endWall(out, U, 0, H, 1, 170)
	endWall(out, U, B, H, -1, 180, "THE POUR")
	roof(out, -U, U, 0, B, H + 4, 190, 20)
	shell(out, U, 0, B, H + 4)

	-- The trough and its lava, brackets under it.
	local v = B - 4
	box(out, "TroughFloor", "Block", 0, FU.top - 2, v, U * 2 - 6, 1, 6, IRON, "Metal", { lod = "near" })
	box(out, "TroughLip", "Block", 0, FU.top - 0.9, v - 3.1, U * 2 - 5.9, 2.7, 0.8, RUST, "CorrodedMetal", { lod = "near" })
	for k = -1, 1 do
		box(out, "TroughLava", "Block", k * (U * 2 - 6.5) / 3, FU.top - 0.7, v, (U * 2 - 6.5) / 3, 1.6, 5.2, HOT, "Neon", { lod = "near", light = { range = 44, brightness = 1.8, colour = "#ff9a4a" } })
	end
	box(out, "TroughSkin", "Block", 0, FU.top + 0.15, v, U * 2 - 6.6, 0.3, 5.3, LAVA, "CrackedLava", { lod = "near", heat = true, flow = { way = "u", speed = 1.5 } })
	for k = 0, 6 do
		local u = -36 + k * 12
		box(out, "TroughBracket", "Block", u, FU.top - 3.4, v + 0.6, 1.2, 1.9, 5, IRON_D, "Metal", { lod = "near" })
	end
	-- The chutes: iron-shod stone channels down the wall.
	for c, u in FU.cols do
		for _, e in { -1, 1 } do
			box(out, "ChuteSide", "Block", u + e * (FU.wide / 2 + 0.7), (FU.top - 2 + FU.foot) / 2, v - 0.4, 1.4, FU.top - 2 - FU.foot, 4.4, FLAG[2], "Slate", { lod = "near" })
			for q = 0, 3 do
				box(out, "ChuteStrap", "Block", u + e * (FU.wide / 2 + 0.7), FU.foot + 2 + q * 5, v - 2.7, 1.7, 0.7, 0.3, IRON_L, "Metal", { lod = "near" })
			end
		end
		box(out, "ChuteBack", "Block", u, (FU.top - 2 + FU.foot) / 2, v + 1.4, FU.wide, FU.top - 2 - FU.foot, 0.6, "#231d1b", "Basalt", { lod = "near" })
		if c == w.jam then
			-- Under a rockfall for good.
			for k = 0, 8 do
				local z = hash(200, k)
				box(out, "RockFall", "Block", u + (hash(k, 201) - 0.5) * 6, FU.head - 2.6 + (k % 4) * 1.7, v - 1.8 - z, 2.6 + z * 2, 2.2 + z, 2.4, pick(ROCK, 202, k), "Basalt", { lod = "near", ry = z * 3, rz = z * 2 })
			end
		end
	end
	-- The cross troughs.
	for c = 1, Forge.COLS - 1 do
		local u0, u1 = FU.cols[c] + FU.wide / 2 + 1.4, FU.cols[c + 1] - FU.wide / 2 - 1.4
		box(out, "CrossFloor", "Block", (u0 + u1) / 2, FU.cross - 2, v - 0.6, u1 - u0, 1, 4, IRON, "Metal", { lod = "near" })
		box(out, "CrossLip", "Block", (u0 + u1) / 2, FU.cross - 1, v - 2.7, u1 - u0, 1.9, 0.5, RUST, "CorrodedMetal", { lod = "near" })
	end
	-- What each chute falls to.
	for c, u in FU.cols do
		if c == w.drain then
			-- The drain: a spout, and a stone basin that runs to the gutter.
			box(out, "SpoutLip", "Block", u, FU.foot - 0.4, v - 1.6, FU.wide + 3.1, 1, 5, IRON, "Metal", { lod = "near", rx = -0.3 })
		else
			local W = 11
			box(out, "FurnaceBody", "Block", u, FU.foot / 2, v - 3, W, FU.foot, 11, BRICK[2], "Brick", { lod = "near", solid = true })
			for r = 0, 4 do
				box(out, "FurnaceCourse", "Block", u, 1.2 + r * 2.5, v - 3, W + 0.3, 0.35, 11.3, BRICK[3], "Brick", { lod = "near" })
			end
			for _, e in { -1, 1 } do
				box(out, "FurnaceStrap", "Block", u + e * (W / 2 - 0.9), FU.foot / 2, v - 8.6, 1, FU.foot, 0.4, IRON, "Metal", { lod = "near" })
				for q = 0, 3 do
					box(out, "FurnaceRivet", "Ball", u + e * (W / 2 - 0.9), 1.6 + q * 3, v - 8.9, 0.5, 0.5, 0.5, IRON_L, "Metal", { lod = "fine" })
				end
			end
			box(out, "FurnaceTop", "Block", u, FU.foot + 0.3, v - 3, W + 1, 0.9, 11.8, IRON, "Metal", { lod = "near" })
			-- Its mouth: an iron arch round the dark (what glows in it is Rooms.furnaceMouth's).
			box(out, "MouthDark", "Block", u, 3.4, v - 8.55, 6, 5, 0.3, "#0d0a09", "SmoothPlastic", { lod = "near" })
			for k = 0, 8 do
				local q = k / 8 * math.pi
				box(out, "MouthArch", "Block", u + math.cos(q) * 3.5, 5 + math.sin(q) * 2.4, v - 8.8, 1.5, 1.2, 0.9, IRON_D, "Metal", { lod = "near", rz = q + HALF_PI })
			end
			for _, e in { -1, 1 } do
				box(out, "MouthPost", "Block", u + e * 3.5, 2.7, v - 8.8, 1.1, 4.6, 0.9, IRON_D, "Metal", { lod = "near" })
			end
			for k = 0, 4 do
				box(out, "FurnaceGrate", "Block", u - 2 + k, 1.4, v - 8.9, 0.24, 2, 0.24, IRON_L, "Metal", { lod = "near" })
			end
		end
	end
	-- Pipes from the bellows along the wall's foot to the furnaces.
	for _, e in { -1, 1 } do
		rod(out, "BlastPipe", { e * 9, 3, B - 1.6 }, { e * (U - 4), 3, B - 1.6 }, 1.8, COPPER, "Metal", { lod = "near" })
	end
	sign(out, "LIGHT ALL THREE FURNACES", 0, FU.top + 3.4, v - 3.4, 34, 4)
	for _, e in { -1, 1 } do
		box(out, "SignPost", "Block", e * 14, FU.top + 1.2, v - 3.1, 0.8, 5, 0.6, IRON_L, "Metal", { lod = "near" })
	end
	for _, e in { -1, 1 } do
		lamp(out, e * 25, H, 34, 16, 1.5)
	end
	coal(out, -side * 33, 60, 7)
	coal(out, -side * 35, 14, 8)
	anvil(out, side * 30, 16, 0.8)
	return out
end
-- Lava down the wall, tagged with what it is: "top.c" over the gate, "own.c" from an open gate to the cross
-- level, "low.c" from there to the furnace or spout, "left.c"/"right.c" each half of a cross trough, "gap.c"
-- under its gate, "gutter" over the walk, "basin" where the drain lands.
function Rooms.works(uid: number): Out
	local out: Out = {}
	local w = Forge.works(uid)
	local v = FU.back - 4
	local function fall(tag: string, u: number, y0: number, y1: number)
		box(out, "FallHot", "Block", u, (y0 + y1) / 2, v + 0.2, FU.wide - 0.4, y0 - y1, 1.4, HOT, "Neon", { lod = "near", tag = tag })
		box(out, "FallSkin", "Block", u, (y0 + y1) / 2, v - 0.6, FU.wide - 0.6, y0 - y1, 0.3, LAVA, "CrackedLava", { lod = "near", t = 0.25, tag = tag, flow = { way = "down", speed = 6, from = -y0 } })
	end
	for c, u in FU.cols do
		if c ~= w.jam then
			fall(`top.{c}`, u, FU.top - 1, FU.head + 1.6)
			fall(`own.{c}`, u, FU.head + 1.6, FU.cross)
		end
		fall(`low.{c}`, u, FU.cross, if c == w.drain then 1 else FU.foot)
	end
	for c = 1, Forge.COLS - 1 do
		local u0, u1 = FU.cols[c] + FU.wide / 2 - 0.2, FU.cols[c + 1] - FU.wide / 2 + 0.2
		local mid = (u0 + u1) / 2
		for _, q in { { `left.{c}`, u0, mid - 1.4 }, { `right.{c}`, mid + 1.4, u1 }, { `gap.{c}`, mid - 1.4, mid + 1.4 } } do
			box(out, "CrossHot", "Block", ((q[2] :: number) + (q[3] :: number)) / 2, FU.cross - 0.9, v - 0.6, (q[3] :: number) - (q[2] :: number), 1.3, 3.4, HOT, "Neon", { lod = "near", tag = q[1] })
			box(out, "CrossSkin", "Block", ((q[2] :: number) + (q[3] :: number)) / 2, FU.cross - 0.15, v - 0.6, (q[3] :: number) - (q[2] :: number), 0.3, 3.5, LAVA, "CrackedLava", { lod = "near", tag = q[1] })
		end
	end
	local side = if w.drain == 1 then -1 else 1
	local G = FU.gutter
	local u = FU.cols[w.drain]
	-- (Down the wall, along a runnel by the brick wall, over the gutter.)
	box(out, "RunHot", "Block", side * 24.4, 0.1, (G.v1 + v) / 2, 3.6, 0.5, v - G.v1 + 3, HOT, "Neon", { lod = "near", tag = "gutter" })
	box(out, "RunHot", "Block", (u + side * 24.4) / 2, 0.1, v - 0.4, math.abs(u - side * 24.4) + 5, 0.5, 3.6, HOT, "Neon", { lod = "near", tag = "gutter" })
	local gu0, gu1 = math.min(side * (G.inner + 1), side * FU.half), math.max(side * (G.inner + 1), side * FU.half)
	box(out, "GutterHot", "Block", (gu0 + gu1) / 2, -0.7, (G.v0 + G.v1) / 2, gu1 - gu0, 0.6, G.v1 - G.v0 - 0.8, HOT, "Neon", { lod = "near", tag = "gutter" })
	box(out, "GutterSkin", "Block", (gu0 + gu1) / 2, -0.3, (G.v0 + G.v1) / 2, gu1 - gu0, 0.3, G.v1 - G.v0 - 0.8, LAVA, "CrackedLava", { lod = "near", tag = "gutter", light = { range = 26, brightness = 1.6, colour = "#ff8a3a" } })
	return out
end
-- Where a gate stands shut, and how far it slides to open.
function Rooms.gateAt(g: number): (number, number, number)
	local v = FU.back - 7.1
	if g <= Forge.COLS then
		return FU.cols[g], FU.head, v
	end
	local c = g - Forge.COLS
	return (FU.cols[c] + FU.cols[c + 1]) / 2, FU.cross, v - 0.1
end
-- A gate, round its middle: a stone slab in an iron frame with the numbers of the levers that turn it.
function Rooms.gate(uid: number, g: number): Out
	local out: Out = {}
	local w = Forge.works(uid)
	local wide, tall = if g <= Forge.COLS then 7.4 else 6.4, if g <= Forge.COLS then 5 else 4.6
	box(out, "GateSlab", "Block", 0, 0, 0, wide, tall, 1.3, FLAG[1], "Slate", { lod = "near" })
	for _, e in { -1, 1 } do
		box(out, "GateIron", "Block", 0, e * (tall / 2 - 0.3), 0, wide + 0.4, 0.7, 1.6, IRON, "Metal", { lod = "near" })
	end
	local words = {}
	for k, turns in w.levers do
		if table.find(turns, g) then
			table.insert(words, tostring(k))
		end
	end
	box(out, "GatePlate", "Block", 0, 0, -0.8, math.min(wide - 0.3, #words * 1.9 + 1.2), 3, 0.2, "#4a1c10", "Metal", { lod = "near", text = if #words > 0 then table.concat(words, " ") else "Shut", tc = "#ffc46a", ts = "#1d0a05", tw = 3, font = "LuckiestGuy", pad = 0.08 })
	return out
end
-- What glows in a furnace's mouth once it's lit, round the mouth's middle.
function Rooms.furnaceMouth(): Out
	local out: Out = {}
	box(out, "MouthGlow", "Block", 0, 0, 0, 5.6, 4.6, 0.3, LAVA, "Neon", { lod = "near" })
	for k = 0, 4 do
		local z = hash(210, k)
		box(out, "MouthCoal", "Egg", -2.2 + k * 1.1, -1.8, -0.3, 1.5, 1 + z * 0.6, 0.8, HOT, "Neon", { lod = "near" })
	end
	return out
end
-- A lever's stand with its number, and its arm round the pivot.
function Rooms.leverStand(k: number): Out
	local out: Out = {}
	box(out, "LeverBase", "Block", 0, 0.5, 0, 3.4, 1, 3, IRON_D, "Metal", { lod = "near", solid = true })
	for _, e in { -1, 1 } do
		box(out, "LeverCheek", "Block", e * 0.7, 1.9, 0, 0.5, 2.6, 2.2, IRON, "Metal", { lod = "near", solid = true })
	end
	box(out, "LeverPlate", "Block", 0, 1.1, -1.7, 2.6, 1.9, 0.3, "#4a1c10", "Metal", { lod = "near", text = tostring(k), tc = "#ffc46a", ts = "#1d0a05", tw = 3, font = "LuckiestGuy", pad = 0.06 })
	return out
end
function Rooms.leverArm(): Out
	local out: Out = {}
	rod(out, "LeverArm", { 0, 0, 0 }, { 0, 4.6, 0 }, 0.42, IRON_L, "Metal", { lod = "near" })
	rod(out, "LeverGrip", { 0, 4.2, 0 }, { 0, 5.8, 0 }, 0.72, BRASS, "Metal", { lod = "near" })
	box(out, "LeverPin", "Cylinder", 0, 0, 0, 1.9, 0.8, 0.8, BRASS, "Metal", { lod = "near" })
	return out
end
-- The bellows, small (1) to big (3), lying along v with its nozzle at the wall: the still half and the half
-- that's pumped, hinged at its nozzle's end.
function Rooms.bellowsSize(n: number): number
	return 0.62 + n * 0.22
end
local function leather(out: Out, k: number, y: number, wide: number, c: string)
	box(out, "BellowsLeather", "Block", 0, y * k, -3.6 * k, wide * k, 0.45 * k, 6.6 * k, c, "Fabric", { lod = "near" })
	box(out, "BellowsLeatherEnd", "Cylinder", 0, y * k, -6.7 * k, 0.45 * k, wide * k, wide * k, c, "Fabric", { lod = "near", rz = HALF_PI })
end
function Rooms.bellows(n: number): Out
	local out: Out = {}
	local k = Rooms.bellowsSize(n)
	for _, e in { -1, 1 } do
		box(out, "BellowsLeg", "Block", e * 1.7 * k, 1.2 * k, -2 * k, 0.6 * k, 2.4 * k, 6 * k, "#5a4030", "Wood", { lod = "near", solid = true })
	end
	box(out, "BellowsBoard", "Block", 0, 2.6 * k, -3.6 * k, 4.6 * k, 0.5 * k, 6.8 * k, "#7a5636", "WoodPlanks", { lod = "near" })
	box(out, "BellowsBoardEnd", "Cylinder", 0, 2.6 * k, -7 * k, 0.5 * k, 4.6 * k, 4.6 * k, "#7a5636", "WoodPlanks", { lod = "near", rz = HALF_PI })
	leather(out, k, 3.1, 4.2, "#4d2f1f")
	rod(out, "BellowsNozzle", { 0, 3 * k, -0.4 * k }, { 0, 3, 5.4 - n * 0.6 }, 0.9 * k, BRASS, "Metal", { lod = "near" })
	box(out, "BellowsCollar", "Cylinder", 0, 3 * k, -0.2 * k, 1 * k, 1.8 * k, 1.8 * k, BRASS, "Metal", { lod = "near", ry = HALF_PI })
	return out
end
-- (Round its hinge, at (0, 3 * k, 0).)
function Rooms.bellowsTop(n: number): Out
	local out: Out = {}
	local k = Rooms.bellowsSize(n)
	for i = 0, 2 do
		leather(out, k, 0.55 + i * 0.55, 4.3 - (i % 2) * 0.5, if i % 2 == 0 then "#5b3825" else "#442a1c")
	end
	box(out, "BellowsBoard", "Block", 0, 2.3 * k, -3.6 * k, 4.6 * k, 0.5 * k, 6.8 * k, "#8a6340", "WoodPlanks", { lod = "near" })
	box(out, "BellowsBoardEnd", "Cylinder", 0, 2.3 * k, -7 * k, 0.5 * k, 4.6 * k, 4.6 * k, "#8a6340", "WoodPlanks", { lod = "near", rz = HALF_PI })
	for _, e in { -1, 1 } do
		box(out, "BellowsIron", "Block", e * 1.2 * k, 2.65 * k, -3.8 * k, 0.5 * k, 0.24 * k, 6.8 * k, IRON, "Metal", { lod = "near" })
	end
	rod(out, "BellowsHandle", { 0, 2.5 * k, -8.6 * k }, { 0, 2.5 * k, -11 * k }, 0.5 * k, "#6b4a2c", "Wood", { lod = "near" })
	return out
end

-- One of the row of lamps on the wall over the bellows, one for each pump of the beat (tag "bulb").
function Rooms.beatLamp(): Out
	local out: Out = {}
	box(out, "BeatPlate", "Block", 0, 0, 0, 0.4, 2.4, 2.2, IRON_D, "Metal", { lod = "near" })
	box(out, "BeatBulb", "Egg", 0.6, 0, 0, 1.2, 1.4, 1.4, "#3a1c12", "Glass", { lod = "near", tag = "bulb" })
	for k = -1, 1 do
		box(out, "BeatCage", "Block", 1.05, 0, k * 0.6, 0.3, 1.9, 0.14, IRON_L, "Metal", { lod = "near" })
	end
	return out
end
function Rooms.beatAt(side: number, k: number): (number, number, number)
	return side * (FU.half - 1.6), 16, 86 - k * 3.3
end

-- ---- 3. The Pour ---------------------------------------------------------------------------------------------

local PO = { half = 38, high = 44, long = 104, pot = { u = -7, y = 24, v = 62 }, mould = { u = 8.5, v = 62 }, wheel = { u = -8, v = 28 } }
Rooms.POUR = PO
local function pour(): Out
	local out: Out = {}
	local U, L, H = PO.half, PO.long, PO.high
	-- The casting pit: the floor's cut away round the mould, with an iron deck in it.
	local p0, p1 = 40, 84
	floor(out, -U, U, 0, p0, 220, { p0 })
	floor(out, -U, U, p1, L, 226, { p1 })
	for _, e in { -1, 1 } do
		floor(out, math.min(e * 27, e * U), math.max(e * 27, e * U), p0, p1, 230 + e)
		box(out, "PitKerb", "Block", e * 27, -0.35, (p0 + p1) / 2, 1.1, 1, p1 - p0, IRON, "DiamondPlate", { lod = "near", solid = true })
	end
	lava(out, -27, 27, p0, p1, -4.4)
	local m = PO.mould
	box(out, "PitDeck", "Block", m.u, -2.6, m.v, 15, 3, 27, IRON, "DiamondPlate", { lod = "near", solid = true })
	for _, e in { -1, 1 } do
		box(out, "PitBeam", "Block", 0, -2.2, m.v + e * 10, 54, 1.6, 1.6, IRON_D, "Metal", { lod = "near" })
	end
	for _, e in { -1, 1 } do
		wall(out, { e * U, 0 }, { e * U, L }, H, { 0, 0 }, if e < 0 then 240 else 255)
	end
	endWall(out, U, 0, H, 1, 270)
	endWall(out, U, L, H, -1, 280, "THE CALDERA")
	roof(out, -U, U, 0, L, H + 2, 290, 24)
	shell(out, U, 0, L, H + 2)
	-- The gantry the pot hangs in: two frames across, one each side of it.
	local P = PO.pot
	for _, e in { -1, 1 } do
		local v = P.v + e * 10
		for _, q in { -1, 1 } do
			box(out, "GantryLeg", "Block", P.u + q * 13, P.y / 2 + 1, v, 2.2, P.y + 6, 2.2, IRON, "Metal", { lod = "near", solid = true })
			box(out, "GantryFoot", "Block", P.u + q * 13, -2.2, v, 4, 3, 4, IRON_D, "Metal", { lod = "near" })
			rod(out, "GantryBrace", { P.u + q * 12.4, P.y - 6, v }, { P.u + q * 5, P.y + 3.6, v }, 0.8, IRON_L, "Metal", { lod = "near" })
			for k = 0, 4 do
				box(out, "GantryRivet", "Ball", P.u + q * 13, 3 + k * 5, v - 1.2, 0.6, 0.6, 0.6, IRON_L, "Metal", { lod = "fine" })
			end
		end
		box(out, "GantryBeam", "Block", P.u, P.y + 4.6, v, 30, 2.4, 2, IRON, "Metal", { lod = "near" })
		box(out, "GantryHanger", "Block", P.u, P.y + 1.4, v, 2.4, 5, 1.6, IRON_L, "Metal", { lod = "near" })
		box(out, "GantryBearing", "Cylinder", P.u, P.y, v, 2, 3.6, 3.6, BRASS, "Metal", { lod = "near", ry = HALF_PI })
	end
	box(out, "GantrySpine", "Block", P.u, P.y + 6.4, P.v, 2.4, 1.6, 24, IRON_D, "Metal", { lod = "near" })
	-- The shaft from the wheel up to the pot's trunnion.
	local w = PO.wheel
	rod(out, "TipShaft", { w.u, 4, w.v + 1.4 }, { P.u, P.y, P.v - 10 }, 0.7, IRON_L, "Metal", { lod = "near" })
	sign(out, "HOLD THE POUR STEADY", P.u, P.y + 8, P.v - 12.6, 27, 3.4)
	coal(out, 28, 14, 11)
	anvil(out, -26, 16, 0.3)
	anvil(out, 24, 26, 1)
	-- Iggy's drawing board, with the car on it.
	box(out, "BoardLeg", "Block", 18, 2.4, 9, 0.5, 5, 0.5, "#5a4030", "Wood", { lod = "near" })
	box(out, "BoardLeg", "Block", 25, 2.4, 9, 0.5, 5, 0.5, "#5a4030", "Wood", { lod = "near" })
	return out
end
-- The pot, round its trunnions: mouth up, its lip on +u's side, lava in it (tag "melt").
function Rooms.pot(): Out
	local out: Out = {}
	local R = 6
	for k = 0, 4 do
		local y, d = -7 + k * 2.4, (R - 1.6 + k * 0.36) * 2
		post(out, "PotShell", 0, y, 0, 2.5, d, if k % 2 == 0 then IRON else "#33363b", "Metal", { lod = "near" })
		post(out, "PotBand", 0, y + 2.1, 0, 0.5, d + 0.7, IRON_L, "Metal", { lod = "near" })
	end
	box(out, "PotFoot", "Egg", 0, -7, 0, 9, 3.4, 9, IRON_D, "Metal", { lod = "near" })
	post(out, "PotMelt", 0, 4.8, 0, 0.5, R * 2 - 1.2, HOT, "Neon", { lod = "near", tag = "melt", light = { range = 34, brightness = 2, colour = "#ff9a4a" } })
	for k = 0, 15 do
		local a = k / 16 * math.pi * 2
		box(out, "PotRim", "Block", math.cos(a) * R, 5.4, math.sin(a) * R, 1, 1.6, 2.5, RUST, "CorrodedMetal", { lod = "near", ry = -a })
	end
	-- The lip it pours over.
	box(out, "PotLip", "Block", R + 1, 5.3, 0, 3, 0.7, 3.4, RUST, "CorrodedMetal", { lod = "near", rz = 0.24 })
	for _, e in { -1, 1 } do
		box(out, "PotLipSide", "Block", R + 1, 5.9, e * 1.8, 3, 1.3, 0.6, IRON, "Metal", { lod = "near", rz = 0.24 })
		rod(out, "PotTrunnion", { 0, 0, e * 5 }, { 0, 0, e * 10 }, 2, IRON_L, "Metal", { lod = "near" })
		box(out, "PotPlate", "Block", 0, 0, e * 5.5, 5, 5, 1.4, IRON_D, "Metal", { lod = "near" })
	end
	return out
end
Rooms.POT_LIP = { u = 8.4, y = 5.2 } -- where the metal leaves it, from its trunnions, upright
-- The mould: a riveted iron box of black sand with the shape of a car pressed in it, and the metal rising in
-- that (tag "metal"). Round the middle of its foot.
function Rooms.mould(): Out
	local out: Out = {}
	local W, L = 11, 21
	for _, e in { -1, 1 } do
		box(out, "MouldSide", "Block", e * W / 2, 2, 0, 0.9, 5, L, RUST, "CorrodedMetal", { lod = "near", solid = true })
		box(out, "MouldEnd", "Block", 0, 2, e * L / 2, W + 0.9, 5, 0.9, RUST, "CorrodedMetal", { lod = "near", solid = true })
		for k = 0, 5 do
			box(out, "MouldRib", "Block", e * (W / 2 + 0.7), 2, -L / 2 + 1.6 + k * (L - 3.2) / 5, 0.7, 5, 0.8, IRON, "Metal", { lod = "near" })
		end
		box(out, "MouldClamp", "Block", e * (W / 2 + 0.2), 4.7, 0, 1.7, 0.7, L + 1, IRON, "Metal", { lod = "near" })
	end
	-- The sand: a bed, and what's left standing round the car's outline.
	box(out, "MouldSand", "Block", 0, 0.4, 0, W - 0.9, 1.6, L - 0.9, "#2a2523", "Sand", { lod = "near" })
	local shape = { 2.2, 3, 3.6, 3.7, 3.2, 3.1, 3.3, 3.8, 3.9, 3.7, 3.2 } -- (half its width along its length)
	local step = (L - 0.9) / #shape
	for i, half in shape do
		local v = -L / 2 + 0.45 + (i - 0.5) * step
		for _, e in { -1, 1 } do
			local gap = (W - 0.9) / 2 - half
			box(out, "MouldSandEdge", "Block", e * (half + gap / 2), 2.6, v, gap, 3.4, step + 0.02, if i % 2 == 0 then "#332d2a" else "#2d2725", "Sand", { lod = "near" })
		end
		box(out, "MouldMetal", "Block", 0, 1.4, v, half * 2, 0.4, step + 0.02, HOT, "Neon", { lod = "near", tag = "metal" })
	end
	return out
end
Rooms.MOULD_DEEP = 2.7 -- how far the metal rises in it
-- The wheel that tips the pot, round its hub, and its stand with a gauge.
function Rooms.tipStand(): Out
	local out: Out = {}
	box(out, "TipDeck", "Block", 0, 0.3, -1, 9, 0.6, 8, IRON, "DiamondPlate", { lod = "near", solid = true })
	for _, e in { -1, 1 } do
		box(out, "TipPost", "Block", e * 1.6, 2.6, 1.4, 0.9, 5, 1.2, IRON, "Metal", { lod = "near", solid = true })
		box(out, "TipRail", "Block", e * 4.3, 3.2, -1, 0.3, 0.4, 7.6, BRASS, "Metal", { lod = "near" })
		for _, q in { -4.4, 2.4 } do
			post(out, "TipRailPost", e * 4.3, 0.6, q, 2.8, 0.36, IRON_L, "Metal", { lod = "near" })
		end
	end
	box(out, "TipHousing", "Block", 0, 4.4, 1.4, 3, 2.6, 1.8, IRON_D, "Metal", { lod = "near" })
	return out
end
function Rooms.tipWheel(): Out
	local out: Out = {}
	for k = 0, 15 do
		local a, b = k / 16 * math.pi * 2, (k + 1) / 16 * math.pi * 2
		rod(out, "TipRim", { math.sin(a) * 2.5, math.cos(a) * 2.5, 0 }, { math.sin(b) * 2.5, math.cos(b) * 2.5, 0 }, 0.46, IRON_L, "Metal", { lod = "near" })
	end
	for k = 0, 7 do
		local a = k / 8 * math.pi * 2
		rod(out, "TipGrip", { math.sin(a) * 2.5, math.cos(a) * 2.5, 0 }, { math.sin(a) * 3.5, math.cos(a) * 3.5, 0 }, 0.42, "#7a5636", "Wood", { lod = "near" })
		if k < 4 then
			box(out, "TipSpoke", "Block", 0, 0, 0, 4.8, 0.36, 0.3, IRON, "Metal", { lod = "near", rz = a })
		end
	end
	box(out, "TipHub", "Ball", 0, 0, -0.2, 1.3, 1.3, 1.3, BRASS, "Metal", { lod = "near" })
	return out
end

-- ---- All of it --------------------------------------------------------------------------------------------------

local MAKE: { [string]: (number?) -> Out } = { cooling = cooling, furnaces = furnaces, pour = pour }
do
	local ok, tunnel = pcall(shared, "ForgeTunnel")
	if ok then
		for id, f in tunnel(Rooms, { Kit = Kit, Forge = Forge, pick = pick, wall = wall, floor = floor, roof = roof, shell = shell, lamp = lamp, endWall = endWall, sign = sign, coal = coal, anvil = anvil, lava = lava, stanchion = stanchion, ROCK = ROCK, FLAG = FLAG, BRICK = BRICK, IRON = IRON, IRON_D = IRON_D, IRON_L = IRON_L, RUST = RUST, COPPER = COPPER, BRASS = BRASS }) do
			MAKE[id] = f
		end
	end
end
-- A room's still pieces (uid: whose works, in the furnaces).
function Rooms.pieces(id: string, uid: number?): Out
	return MAKE[id](uid)
end

return Rooms
