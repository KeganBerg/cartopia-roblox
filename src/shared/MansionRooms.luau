--!strict
-- Grimsworth Manor's rooms (shared/Mansion is the frame, the grounds and the house's outside;
-- shared/MansionPuzzles the answers and rules). The order they're met:
--
--   Foyer (ground floor, the middle, two storeys high with a gallery)  ->  Library (north wing, two
--   storeys of shelves)  ->  the servants' passage (behind the walls)  ->  Dining Hall (south wing)
--   ->  Greenhouse (out back)  ->  Kitchen  ->  Wine Cellar (deep under the house, a dark maze)  ->
--   the servants' stair up to the gallery  ->  Music Room (over the dining hall)  ->  Nursery (the
--   square tower)  ->  Attic (under the roof, rotten rafters)  ->  Seance room (the round tower)  ->
--   the Vanishing Cabinet  ->  the hidden garage (deep under the grounds).
--
-- Doors inside the main block are walked through; where a way crosses an outer wall or a floor it's
-- a door, hatch or stair with a prompt that steps you through (a short fade: client/Mansion MOVES).
-- Everything is pieces as shared/Mansion's, in its local frame (x east toward the drive, y up from
-- the pad, z north), group "in" (the rooms, built while inside the fence) or "deep" (the cellar and
-- the garage, built while down there).

local function shared(name: string): any
	local env = (getfenv(1) :: any)
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end

local Mansion = shared("Mansion")
local P = shared("MansionPuzzles")

local Rooms = {}

type V3 = { number }
type Box = { x0: number, x1: number, z0: number, z1: number, y0: number, y1: number }

local H = Mansion._helpers
local part, block, wall, beam, bar, disc, ball, wedge, sign = H.part, H.block, H.wall, H.beam, H.bar, H.disc, H.ball, H.wedge, H.sign
local candle = H.candle
local C = Mansion.C
local PL = Mansion.PLAN
local FL0, FL1, EAVE = PL.FL0, PL.FL1, PL.EAVE
local hash = Mansion.hash
local ry, rz, rx, mul = Mansion.ry, Mansion.rz, Mansion.rx, Mansion.mul
local facing = Mansion.facing
local at = Mansion.at
local HALF_PI = math.pi / 2

-- ---------------------------------------------------------------------------------------------
-- The rooms' insides (local, the inner faces of their walls).

local ATTIC_Y = EAVE + 6 -- the attic's boards (the rooms' ceilings are at EAVE, lath and joists between)
Rooms.FOYER = { x0 = -24, x1 = 24, z0 = -12, z1 = 12, y0 = FL0, y1 = EAVE } :: Box
Rooms.GALLERY = { x0 = -24, x1 = -14, z0 = -12, z1 = 12, y0 = FL1, y1 = EAVE } :: Box
Rooms.LIBRARY = { x0 = -24, x1 = 14, z0 = 13, z1 = 47, y0 = FL0, y1 = EAVE } :: Box
Rooms.DINING = { x0 = -24, x1 = 14, z0 = -47, z1 = -13, y0 = FL0, y1 = FL1 - 0.8 } :: Box
Rooms.MUSIC = { x0 = -24, x1 = 14, z0 = -47, z1 = -13, y0 = FL1, y1 = EAVE } :: Box
Rooms.PASSAGE = { x0 = -30, x1 = -26, z0 = -20, z1 = 20, y0 = FL0, y1 = FL1 - 3 } :: Box
Rooms.GREENHOUSE = { x0 = -55.5, x1 = -25, z0 = -45.5, z1 = -22.5, y0 = FL0, y1 = FL0 + 16 } :: Box
Rooms.KITCHEN = { x0 = -49, x1 = -32, z0 = -15, z1 = 11, y0 = FL0, y1 = FL1 } :: Box
Rooms.NURSERY = { x0 = -3, x1 = 15, z0 = -67, z1 = -49, y0 = FL1, y1 = EAVE } :: Box
Rooms.ATTIC = { x0 = -24, x1 = 14, z0 = -47, z1 = 47, y0 = ATTIC_Y, y1 = PL.TOP } :: Box
Rooms.SEANCE = { x0 = PL.RT.x - 9, x1 = PL.RT.x + 9, z0 = PL.RT.z - 9, z1 = PL.RT.z + 9, y0 = EAVE, y1 = EAVE + 14 } :: Box
-- Deep under the hill (under the Terrain's shell): the cellar under the house, the garage under the
-- east lawn.
local DEEP = -60
Rooms.DEEP = DEEP
Rooms.CELLAR = { x0 = -40, x1 = 24, z0 = -32, z1 = 32, y0 = DEEP, y1 = DEEP + 11 } :: Box
Rooms.GARAGE = { x0 = 36, x1 = 92, z0 = -44, z1 = -4, y0 = DEEP, y1 = DEEP + 16 } :: Box

local function inBox(b: Box, x: number, y: number, z: number, m: number?): boolean
	local e = m or 0
	return x > b.x0 - e and x < b.x1 + e and z > b.z0 - e and z < b.z1 + e and y > b.y0 - 4 - e and y < b.y1 + e
end
-- Which room (world x, y, z) is in, or nil: its key in Rooms ("FOYER", "CELLAR"...).
local ROOM_KEYS = { "GALLERY", "FOYER", "LIBRARY", "DINING", "MUSIC", "PASSAGE", "GREENHOUSE", "KITCHEN", "NURSERY", "ATTIC", "SEANCE", "CELLAR", "GARAGE" }
function Rooms.roomAt(x: number, y: number, z: number): string?
	local lx, ly, lz = Mansion.toLocal(x, y, z)
	for _, k in ROOM_KEYS do
		local b = (Rooms :: any)[k] :: Box
		if k == "SEANCE" then
			local dx, dz = lx - PL.RT.x, lz - PL.RT.z
			if dx * dx + dz * dz < 10 * 10 and ly > b.y0 - 4 and ly < b.y1 then
				return k
			end
		elseif inBox(b, lx, ly, lz) then
			return k
		end
	end
	return nil
end
-- Inside the house (any room above ground) or down in the deep rooms.
function Rooms.indoors(x: number, y: number, z: number): boolean
	return Rooms.roomAt(x, y, z) ~= nil
end
function Rooms.deep(x: number, y: number, z: number): boolean
	local _, ly = Mansion.toLocal(x, y, z)
	return ly < DEEP + 30 and Mansion.inside(x, z, 10)
end

-- ---------------------------------------------------------------------------------------------
-- Furniture and fittings (local frame). (fx, fz): the way a thing faces (its front).

local OAK, OAK_L, OAK_D = C.oak, C.oakLight, C.oakDark
local function along(fx: number, fz: number): (number, number)
	return -fz, fx
end
-- A point a along a face, up, out from (x, y, z) facing (fx, fz).
local function off(x: number, y: number, z: number, fx: number, fz: number, a: number, up: number, o: number): (number, number, number)
	local ax, az = along(fx, fz)
	return x + ax * a + fx * o, y + up, z + az * a + fz * o
end

-- A turned leg: a block with a ball foot.
local function leg(x: number, y: number, z: number, h: number, s: number, c: string)
	block("Leg", x, y + h / 2, z, s, h, s, c, "Wood")
	ball("LegFoot", x, y + 0.12, z, s * 1.3, 0.25, s * 1.3, c, "Wood", nil, { fine = true })
end

-- A dining chair at (x, y, z) facing (fx, fz) (the way a sitter looks).
local function chair(x: number, y: number, z: number, fx0: number, fz0: number, c: string?, seat: string?)
	local l = math.sqrt(fx0 * fx0 + fz0 * fz0)
	local fx, fz = fx0 / l, fz0 / l
	local col = c or OAK
	local yaw = facing(fx, fz)
	for _, a in { -0.85, 0.85 } do
		for _, o in { -0.85, 0.85 } do
			local lx, _, lz = off(x, y, z, fx, fz, a, 0, o)
			block("ChairLeg", lx, y + 1.1, lz, 0.28, 2.2, 0.28, col, "Wood", yaw)
		end
	end
	local sx, _, sz = off(x, y, z, fx, fz, 0, 0, 0)
	block("ChairSeat", sx, y + 2.3, sz, 2.1, 0.3, 2.1, col, "Wood", yaw)
	block("ChairCushion", sx, y + 2.55, sz, 1.8, 0.22, 1.8, seat or C.velvet, "Fabric", yaw)
	-- The back: two posts, a carved top rail, a splat.
	for _, a in { -0.85, 0.85 } do
		local bx, _, bz = off(x, y, z, fx, fz, a, 0, -0.9)
		block("ChairPost", bx, y + 3.8, bz, 0.28, 2.8, 0.28, col, "Wood", yaw)
		ball("ChairFinial", bx, y + 5.3, bz, 0.36, 0.4, 0.36, col, "Wood", nil, { fine = true })
	end
	local tx, _, tz = off(x, y, z, fx, fz, 0, 0, -0.9)
	block("ChairRail", tx, y + 4.9, tz, 1.9, 0.5, 0.22, col, "Wood", yaw)
	block("ChairSplat", tx, y + 3.6, tz, 0.7, 2, 0.16, col, "Wood", yaw, { fine = true })
end

-- An armchair (wing-backed, button velvet).
local function armchair(x: number, y: number, z: number, fx0: number, fz0: number, c: string)
	local l = math.sqrt(fx0 * fx0 + fz0 * fz0)
	local fx, fz = fx0 / l, fz0 / l
	local yaw = facing(fx, fz)
	local function o(a: number, up: number, out: number): (number, number, number)
		return off(x, y, z, fx, fz, a, up, out)
	end
	local bx, by, bz = o(0, 1.1, 0)
	block("ArmchairBase", bx, by, bz, 3.4, 1.4, 3.2, c, "Fabric", yaw)
	local cx, cy, cz = o(0, 2.0, 0.2)
	block("ArmchairCushion", cx, cy, cz, 2.4, 0.5, 2.6, c, "Fabric", yaw)
	local kx, ky, kz = o(0, 3.4, -1.35)
	block("ArmchairBack", kx, ky, kz, 3.2, 3.6, 0.6, c, "Fabric", yaw)
	for _, a in { -1.5, 1.5 } do
		local ax, ay, az = o(a, 2.3, 0)
		block("ArmchairArm", ax, ay, az, 0.5, 1.2, 3.2, c, "Fabric", yaw)
		local wx, wy, wz = o(a * 1.02, 4, -0.9)
		block("ArmchairWing", wx, wy, wz, 0.4, 2, 1.4, c, "Fabric", yaw, { fine = true })
		local fx2, fy2, fz2 = o(a * 0.9, 0.2, 1.3)
		ball("ArmchairFoot", fx2, fy2, fz2, 0.4, 0.4, 0.4, OAK_D, "Wood", nil, { fine = true })
		local bx2, by2, bz2 = o(a * 0.9, 0.2, -1.3)
		ball("ArmchairFoot", bx2, by2, bz2, 0.4, 0.4, 0.4, OAK_D, "Wood", nil, { fine = true })
	end
	for _, a in { -0.8, 0, 0.8 } do
		local ux, uy, uz = o(a, 4.2, -1.02)
		ball("Button", ux, uy, uz, 0.18, 0.18, 0.1, C.brass, "Metal", nil, { fine = true })
	end
end

-- A table w (along) by d (deep) by h tall, its top's middle at (x, y + h, z), long side along x if
-- alongX, with turned legs, an apron and a cloth if cloth.
local function tableAt(x: number, y: number, z: number, w: number, d: number, h: number, c: string, cloth: string?)
	block("TableTop", x, y + h - 0.2, z, w, 0.4, d, c, "Wood", nil, { solid = true })
	block("TableApron", x, y + h - 0.7, z, w - 0.6, 0.6, d - 0.6, OAK_D, "Wood")
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			leg(x + sx * (w / 2 - 0.6), y, z + sz * (d / 2 - 0.6), h - 0.6, 0.5, c)
		end
	end
	if cloth then
		block("TableCloth", x, y + h + 0.02, z, w * 0.9, 0.06, d + 0.6, cloth, "Fabric")
		block("ClothHang", x, y + h - 0.5, z + d / 2 + 0.31, w * 0.9, 1.1, 0.06, cloth, "Fabric", nil, { fine = true })
		block("ClothHang", x, y + h - 0.5, z - d / 2 - 0.31, w * 0.9, 1.1, 0.06, cloth, "Fabric", nil, { fine = true })
	end
end

-- A candelabra: base, stem, arms, n candles (lit).
local function candelabra(x: number, y: number, z: number, s: number, arms: number, lamp: boolean?)
	disc("CandelabraFoot", x, y + 0.12 * s, z, 0.55 * s, 0.24 * s, C.brass, "Metal")
	bar("CandelabraStem", { x, y, z }, { x, y + 1.6 * s, z }, 0.1 * s, C.brass, "Metal")
	ball("CandelabraKnop", x, y + 0.8 * s, z, 0.3 * s, 0.3 * s, 0.3 * s, C.brass, "Metal", nil, { fine = true })
	for k = 0, arms - 1 do
		local a = k / arms * math.pi * 2
		local ex, ez = x + math.cos(a) * 0.7 * s, z + math.sin(a) * 0.7 * s
		bar("CandelabraArm", { x, y + 1.4 * s, z }, { ex, y + 1.7 * s, ez }, 0.06 * s, C.brass, "Metal", { fine = true })
		disc("CandelabraCup", ex, y + 1.75 * s, ez, 0.16 * s, 0.1 * s, C.brass, "Metal", { fine = true })
		candle(ex, y + 1.8 * s, ez, 0.7 * s)
	end
	candle(x, y + 1.65 * s, z, 0.85 * s)
	if lamp then
		part("CandelabraGlow", "Block", x, y + 2.6 * s, z, 0.2, 0.2, 0.2, C.flame, "Neon", nil, { t = 1, light = { range = 16, brightness = 0.7, colour = C.flame } })
	end
end

-- A chandelier hung from a ceiling at y: chain, a brass ring of n candles, crystal drops.
local function chandelier(x: number, y: number, z: number, r: number, n: number, drop: number)
	bar("ChandelierChain", { x, y, z }, { x, y - drop, z }, 0.1, C.brass, "Metal")
	disc("ChandelierRose", x, y - 0.2, z, 0.9, 0.4, C.brass, "Metal")
	local cy = y - drop
	ball("ChandelierBowl", x, cy - 0.8, z, 1.6, 1.4, 1.6, C.brass, "Metal")
	ball("ChandelierDrop", x, cy - 1.8, z, 0.5, 0.8, 0.5, "#e8f0ff", "Glass", nil, { t = 0.3 })
	for k = 0, n - 1 do
		local a = k / n * math.pi * 2
		local ex, ez = x + math.cos(a) * r, z + math.sin(a) * r
		bar("ChandelierArm", { x, cy - 0.6, z }, { ex, cy, ez }, 0.09, C.brass, "Metal")
		disc("ChandelierCup", ex, cy + 0.05, ez, 0.22, 0.12, C.brass, "Metal")
		candle(ex, cy + 0.1, ez, 0.9)
		ball("Crystal", ex, cy - 0.5, ez, 0.25, 0.5, 0.25, "#e8f0ff", "Glass", nil, { t = 0.3, fine = true })
	end
	-- A ring of crystal swags between the arms.
	for k = 0, n * 2 - 1 do
		local a = (k + 0.5) / (n * 2) * math.pi * 2
		ball("Crystal", x + math.cos(a) * r * 0.75, cy - 0.35, z + math.sin(a) * r * 0.75, 0.2, 0.35, 0.2, "#e8f0ff", "Glass", nil, { t = 0.3, fine = true })
	end
	part("ChandelierLight", "Block", x, cy + 0.6, z, 0.2, 0.2, 0.2, C.flame, "Neon", nil, { t = 1, light = { range = 30, brightness = 0.8, colour = C.glow } })
end

-- A wall sconce on a wall facing (fx, fz) at (x, y, z) (on the wall's face): a brass plate, a curl
-- of an arm and a candle in a glass chimney.
local function sconce(x: number, y: number, z: number, fx: number, fz: number, lamp: boolean?)
	local yaw = facing(fx, fz)
	block("SconcePlate", x + fx * 0.1, y, z + fz * 0.1, 0.8, 1.4, 0.2, C.brass, "Metal", yaw)
	local ex, ey, ez = off(x, y, z, fx, fz, 0, 0.3, 0.9)
	bar("SconceArm", { x + fx * 0.2, y - 0.2, z + fz * 0.2 }, { ex, ey, ez }, 0.08, C.brass, "Metal")
	disc("SconceCup", ex, ey + 0.05, ez, 0.25, 0.15, C.brass, "Metal")
	candle(ex, ey + 0.1, ez, 0.8)
	part("SconceChimney", "Cylinder", ex, ey + 0.6, ez, 1.1, 0.55, 0.55, "#f0e8d8", "Glass", rz(HALF_PI), { t = 0.6, fine = true })
	if lamp ~= false then
		part("SconceLight", "Block", ex, ey + 0.8, ez, 0.2, 0.2, 0.2, C.flame, "Neon", nil, { t = 1, light = { range = 13, brightness = 0.6, colour = C.flame } })
	end
end

-- A rug (layered: border, field, a medallion).
local function rug(x: number, y: number, z: number, w: number, d: number, c1: string, c2: string, yaw: number?)
	block("Rug", x, y + 0.11, z, w, 0.06, d, c1, "Fabric", yaw)
	block("RugField", x, y + 0.15, z, w - 1.4, 0.04, d - 1.4, c2, "Fabric", yaw)
	block("RugBand", x, y + 0.18, z, w - 2.2, 0.03, d - 2.2, c1, "Fabric", yaw, { fine = true })
	block("RugField", x, y + 0.21, z, w - 2.6, 0.03, d - 2.6, c2, "Fabric", yaw, { fine = true })
	part("RugMedallion", "Cylinder", x, y + 0.24, z, 0.03, math.min(w, d) * 0.4, math.min(w, d) * 0.4, c1, "Fabric", rz(HALF_PI), { fine = true })
end

-- A fireplace in a wall facing (fx, fz): marble surround, mantel, a black firebox, a fire (or cold
-- ash if cold), andirons, a fender, a mirror or painting above.
local function fireplace(x: number, y: number, z: number, fx: number, fz: number, w: number, cold: boolean?, colour: string?)
	local yaw = facing(fx, fz)
	local c = colour or "#d8d2c8"
	local function o(a: number, up: number, out: number): (number, number, number)
		return off(x, y, z, fx, fz, a, up, out)
	end
	local bx, by, bz = o(0, 2.6, 0.5)
	block("FireBack", bx, by, bz, w * 0.6, 5.2, 0.4, C.black, "Slate", yaw)
	for _, a in { -1, 1 } do
		local jx, jy, jz = o(a * (w * 0.3 + 0.6), 2.8, 0.7)
		block("FireJamb", jx, jy, jz, 1.2, 5.6, 1.4, c, "Marble", yaw)
		local px, py, pz = o(a * (w * 0.3 + 0.6), 0.3, 0.8)
		block("FireJambFoot", px, py, pz, 1.5, 0.6, 1.7, c, "Marble", yaw, { fine = true })
	end
	local lx, ly, lz = o(0, 5.9, 0.7)
	block("FireLintel", lx, ly, lz, w * 0.6 + 2.4, 1, 1.4, c, "Marble", yaw)
	local mx, my, mz = o(0, 6.6, 0.95)
	block("Mantel", mx, my, mz, w * 0.6 + 3.2, 0.4, 1.9, c, "Marble", yaw, { solid = true })
	local hx, hy, hz = o(0, 0.1, 1.6)
	block("Hearth", hx, hy, hz, w * 0.6 + 3, 0.2, 2, C.stoneDark, "Slate", yaw)
	-- Inside: cold ash, or a fire with logs and a warm glow.
	local fx2, fy2, fz2 = o(0, 0.6, 0.9)
	for _, a in { -0.5, 0.5 } do
		local ax, ay, az = o(a, 0.5, 1.1)
		bar("Log", { ax - fx * 0.6, ay, az - fz * 0.6 }, { ax + fx * 0.4, ay + 0.2, az + fz * 0.4 }, 0.3, C.bark, "Wood")
	end
	if cold then
		block("Ash", fx2, fy2 - 0.4, fz2, w * 0.4, 0.2, 1, "#5a5560", "Slate", yaw)
	else
		for k = -1, 1 do
			local qx, qy, qz = o(k * 0.5, 1.1, 1)
			part("Fire", "Ball", qx, qy, qz, 0.5, 1.2 - math.abs(k) * 0.3, 0.5, C.flame, "Neon", nil, { t = 0.2, tag = "flame" })
		end
		local gx, gy, gz = o(0, 1.6, 1.5)
		part("FireLight", "Block", gx, gy, gz, 0.2, 0.2, 0.2, C.flame, "Neon", nil, { t = 1, light = { range = 20, brightness = 1, colour = "#ff9a3a" }, tag = "flicker" })
	end
	-- Andirons and a brass fender.
	for _, a in { -1, 1 } do
		local ax, ay, az = o(a * 1.1, 0.7, 1.7)
		bar("Andiron", { ax, y + 0.2, az }, { ax, ay + 0.4, az }, 0.1, C.iron, "Metal", { fine = true })
		ball("AndironTop", ax, ay + 0.6, az, 0.3, 0.3, 0.3, C.brass, "Metal", nil, { fine = true })
	end
	local fex, fey, fez = o(0, 0.45, 2.45)
	block("Fender", fex, fey, fez, w * 0.6 + 1.6, 0.5, 0.15, C.brass, "Metal", yaw, { fine = true })
	-- Candlesticks and a clock on the mantel.
	for _, a in { -1, 1 } do
		local cx, cy, cz = o(a * (w * 0.3 + 0.8), 6.8, 1.1)
		disc("Candlestick", cx, cy + 0.6, cz, 0.15, 1.2, C.brass, "Metal")
		disc("CandlestickFoot", cx, cy + 0.06, cz, 0.35, 0.12, C.brass, "Metal", { fine = true })
		candle(cx, cy + 1.2, cz, 0.9)
	end
end

-- A door (shut) in a wall facing (fx, fz) at (x, y, z) (its foot's middle, on the wall's face):
-- panelled oak, a frame and architrave, a brass knob and key plate. tag: for the ones that open.
local function door(x: number, y: number, z: number, fx: number, fz: number, w: number, h: number, tag: string?, solid: boolean?)
	local yaw = facing(fx, fz)
	local function o(a: number, up: number, out: number): (number, number, number)
		return off(x, y, z, fx, fz, a, up, out)
	end
	local e = { tag = tag, solid = solid }
	local dx, dy, dz = o(0, h / 2, 0.1)
	part("Door", "Block", dx, dy, dz, w, h, 0.35, OAK, "Wood", ry(yaw), e)
	for _, up in { h * 0.27, h * 0.72 } do
		for _, a in { -w / 4, w / 4 } do
			local px, py, pz = o(a, up, 0.3)
			part("DoorPanel", "Block", px, py, pz, w / 2 - 0.5, h * 0.36, 0.08, OAK_L, "Wood", ry(yaw), { tag = tag, fine = true })
		end
	end
	local kx, ky, kz = o(w / 2 - 0.5, h * 0.48, 0.35)
	ball("DoorKnob", kx, ky, kz, 0.35, 0.35, 0.35, C.brass, "Metal", nil, { tag = tag })
	local lx, ly, lz = o(w / 2 - 0.5, h * 0.42, 0.3)
	part("KeyPlate", "Block", lx, ly, lz, 0.3, 0.6, 0.06, C.brass, "Metal", ry(yaw), { tag = tag, fine = true })
	-- The frame stays when the door's gone.
	for _, a in { -1, 1 } do
		local fx2, fy2, fz2 = o(a * (w / 2 + 0.3), h / 2 + 0.2, 0.15)
		part("DoorFrame", "Block", fx2, fy2, fz2, 0.6, h + 0.4, 0.5, C.cream, "Wood", ry(yaw))
	end
	local tx, ty, tz = o(0, h + 0.55, 0.18)
	part("DoorFrame", "Block", tx, ty, tz, w + 1.6, 0.7, 0.56, C.cream, "Wood", ry(yaw))
	local cx2, cy2, cz2 = o(0, h + 1.05, 0.25)
	part("DoorCornice", "Block", cx2, cy2, cz2, w + 2, 0.3, 0.7, C.cream, "Wood", ry(yaw), { fine = true })
end

-- Wall dressing for a room's wall from (x0, z0) to (x1, z1) on its inner face, facing (fx, fz) into
-- the room, from y0 to y1: oak wainscot with panels to chest height, a dado rail, wallpaper with a
-- stripe, a picture rail, a cornice at the top and a skirting at the foot. skip: openings along it
-- ({ a0, a1, ytop } in studs along from (x0, z0)).
local function dress(x0: number, z0: number, x1: number, z1: number, fx: number, fz: number, y0: number, y1: number, paper: string, stripe: string?, skip: { { number } }?)
	local len = math.sqrt((x1 - x0) ^ 2 + (z1 - z0) ^ 2)
	local ux, uz = (x1 - x0) / len, (z1 - z0) / len
	local yaw = facing(fx, fz)
	-- Runs between the openings.
	local runs: { { number } } = {}
	local cuts = table.clone(skip or {})
	table.sort(cuts, function(a: { number }, b: { number }): boolean
		return a[1] < b[1]
	end)
	local a = 0
	for _, s in cuts do
		if s[1] > a then
			table.insert(runs, { a, s[1], y1 })
		end
		-- (Over the opening: wallpaper and cornice from its top.)
		table.insert(runs, { s[1], s[2], y1, s[3] })
		a = s[2]
	end
	if a < len then
		table.insert(runs, { a, len, y1 })
	end
	local wain = math.min(4.2, (y1 - y0) * 0.33)
	for _, r in runs do
		local a0, a1 = r[1], r[2]
		local lo = r[4] or y0
		local w = a1 - a0
		if w < 0.05 then
			continue
		end
		local mx, mz = x0 + ux * (a0 + a1) / 2, z0 + uz * (a0 + a1) / 2
		local function face(n: string, ya: number, yb: number, depth: number, c: string, m: string, extra: { [string]: any }?)
			if yb - ya < 0.02 then
				return
			end
			part(n, "Block", mx + fx * depth / 2, (ya + yb) / 2, mz + fz * depth / 2, w, yb - ya, depth, c, m, ry(yaw), extra)
		end
		if not r[4] then
			face("Wainscot", y0, y0 + wain, 0.3, OAK_D, "Wood")
			face("Skirting", y0, y0 + 0.6, 0.45, OAK_D, "Wood")
			face("DadoRail", y0 + wain - 0.15, y0 + wain + 0.15, 0.45, OAK, "Wood")
			-- Raised panels.
			local np = math.max(1, math.floor(w / 3))
			for i = 0, np - 1 do
				local pa = a0 + (i + 0.5) * w / np
				local px, pz = x0 + ux * pa, z0 + uz * pa
				part("WainPanel", "Block", px + fx * 0.32, y0 + 0.6 + (wain - 0.9) / 2 + 0.15, pz + fz * 0.32, w / np - 0.7, wain - 1.4, 0.06, OAK, "Wood", ry(yaw), { fine = true })
			end
			face("Paper", y0 + wain, y1, 0.12, paper, "Fabric")
		else
			face("Paper", lo, y1, 0.12, paper, "Fabric")
		end
		if stripe then
			local ns = math.floor(w / 2.2)
			for i = 0, ns - 1 do
				local pa = a0 + (i + 0.5) * w / ns
				local px, pz = x0 + ux * pa, z0 + uz * pa
				local ya = if r[4] then lo else y0 + wain + 0.2
				part("PaperStripe", "Block", px + fx * 0.14, (ya + y1 - 1.6) / 2, pz + fz * 0.14, 0.35, y1 - 1.6 - ya, 0.03, stripe, "Fabric", ry(yaw), { fine = true })
			end
		end
		face("PictureRail", y1 - 1.6, y1 - 1.4, 0.3, OAK, "Wood", { fine = true })
		face("Cornice", y1 - 0.8, y1, 0.6, C.cream, "Wood")
		face("Cornice", y1 - 1.1, y1 - 0.8, 0.35, C.cream, "Wood", { fine = true })
	end
end

-- A room's floor (boards in a herringbone-ish run of planks), its ceiling (plaster with beams).
local function floorBoards(b: Box, c: string, cAlt: string)
	local w, d = b.x1 - b.x0, b.z1 - b.z0
	part("Floor", "Block", (b.x0 + b.x1) / 2, b.y0 - 0.25, (b.z0 + b.z1) / 2, w, 0.5, d, c, "WoodPlanks", nil, { solid = true })
	-- Darker boards every few, for grain.
	local n = math.floor(d / 2.4)
	for i = 0, n - 1 do
		if hash(i, b.x0, 3) > 0.55 then
			part("FloorBoard", "Block", (b.x0 + b.x1) / 2, b.y0 + 0.005, b.z0 + (i + 0.5) * d / n, w, 0.02, d / n - 0.15, cAlt, "WoodPlanks", nil, { fine = true })
		end
	end
end
local function ceiling(b: Box, y: number, c: string, beams: boolean, alongX: boolean?)
	local w, d = b.x1 - b.x0, b.z1 - b.z0
	part("Ceiling", "Block", (b.x0 + b.x1) / 2, y + 0.3, (b.z0 + b.z1) / 2, w, 0.6, d, c, "Plaster", nil, { solid = true })
	if beams then
		if alongX then
			local n = math.floor(d / 6)
			for i = 1, n - 1 do
				block("CeilingBeam", (b.x0 + b.x1) / 2, y - 0.4, b.z0 + i * d / n, w, 0.9, 0.9, OAK_D, "Wood")
			end
		else
			local n = math.floor(w / 6)
			for i = 1, n - 1 do
				block("CeilingBeam", b.x0 + i * w / n, y - 0.4, (b.z0 + b.z1) / 2, 0.9, 0.9, d, OAK_D, "Wood")
			end
		end
	end
end

-- The inner side of an outer window (on the wall's inner face): a moonlit pane in a frame, curtains.
local function innerWindow(x: number, y: number, z: number, fx: number, fz: number, w: number, h: number, curtain: string, top: number?)
	-- (x, y, z) on the outer face; the inner face is 1 stud in, the window looks back out.
	local ix, iz = x - fx * 1.0, z - fz * 1.0
	local yaw = facing(-fx, -fz)
	local ax, az = along(-fx, -fz)
	local function o(a: number, up: number, out: number): (number, number, number)
		return ix + ax * a - fx * (out + 0.35), y + up, iz + az * a - fz * (out + 0.35)
	end
	local gx, gy, gz = o(0, 0, 0.04)
	part("InnerPane", "Block", gx, gy, gz, w, h, 0.06, "#46587a", "Neon", ry(yaw), { t = 0.55 })
	local agx, agy, agz = o(0, h / 2, 0.04)
	part("InnerPane", "Cylinder", agx, agy, agz, 0.06, w, w, "#46587a", "Neon", mul(ry(yaw), ry(HALF_PI)), { t = 0.55 })
	local mx, my, mz = o(0, w / 8, 0.1)
	part("InnerSash", "Block", mx, my, mz, 0.2, h + w / 4, 0.1, C.oakDark, "Wood", ry(yaw), { fine = true })
	for _, k in { -0.18, 0.2 } do
		local sx, sy, sz = o(0, h * k, 0.1)
		part("InnerSash", "Block", sx, sy, sz, w, 0.2, 0.1, C.oakDark, "Wood", ry(yaw), { fine = true })
	end
	for _, sgn in { -1, 1 } do
		local jx, jy, jz = o(sgn * (w / 2 + 0.25), 0, 0.22)
		part("InnerFrame", "Block", jx, jy, jz, 0.5, h + 0.3, 0.4, C.cream, "Wood", ry(yaw))
		-- Heavy curtains tied back.
		local cx, cy, cz = o(sgn * (w / 2 + 0.9), 0.4, 0.5)
		part("Curtain", "Block", cx, cy, cz, 1.3, h + w / 2 + 0.6, 0.35, curtain, "Fabric", ry(yaw))
		local tx, ty, tz = o(sgn * (w / 2 + 0.9), -h / 4, 0.75)
		part("CurtainTie", "Block", tx, ty, tz, 1.4, 0.25, 0.15, C.gold, "Fabric", ry(yaw), { fine = true })
	end
	local sx, sy, sz = o(0, -h / 2 - 0.25, 0.45)
	part("InnerSill", "Block", sx, sy, sz, w + 1.2, 0.3, 0.9, C.cream, "Wood", ry(yaw))
	-- (The pole rides over the arch, but stays under a low ceiling.)
	local poleUp = math.min(h / 2 + w / 2 + 0.9, (top or math.huge) - y - 0.75)
	local px, py, pz = o(0, poleUp, 0.35)
	part("CurtainPole", "Cylinder", px, py, pz, w + 3.2, 0.25, 0.25, C.brass, "Metal", ry(yaw), { fine = true })
	for _, sgn in { -1, 1 } do
		-- (Brass brackets from the wall to the pole's ends.)
		local b0x, b0y, b0z = o(sgn * (w / 2 + 1.3), poleUp, -0.35)
		local b1x, b1y, b1z = o(sgn * (w / 2 + 1.3), poleUp, 0.4)
		bar("CurtainBracket", { b0x, b0y, b0z }, { b1x, b1y, b1z }, 0.08, C.brass, "Metal")
	end
	local vx, vy, vz = o(0, poleUp - 0.3, 0.55)
	part("Pelmet", "Block", vx, vy, vz, w + 3, 0.9, 0.2, curtain, "Fabric", ry(yaw))
end

-- Every outer window on a room's walls, from the inside.
local function windowsIn(b: Box, curtain: string)
	for _, wn in Mansion.WINDOWS do
		local x, y, z, fx, fz, w, h = wn[1], wn[2], wn[3], wn[4], wn[5], wn[6], wn[7]
		local ix, iz = x - fx, z - fz
		if y > b.y0 + 1 and y < b.y1 - 1 and ix >= b.x0 - 0.1 and ix <= b.x1 + 0.1 and iz >= b.z0 - 0.1 and iz <= b.z1 + 0.1 then
			-- (Only windows on this box's own sides: a straight wall.)
			if math.abs(fx) > 0.99 or math.abs(fz) > 0.99 then
				local onSide = (fx > 0.9 and math.abs(ix - b.x1) < 0.2) or (fx < -0.9 and math.abs(ix - b.x0) < 0.2) or (fz > 0.9 and math.abs(iz - b.z1) < 0.2) or (fz < -0.9 and math.abs(iz - b.z0) < 0.2)
				if onSide then
					innerWindow(x, y, z, fx, fz, w, h, curtain, b.y1)
				end
			end
		end
	end
end

-- A portrait in a gilt frame on a wall facing (fx, fz): a painted figure (dress colour, hair) in
-- front of a dark ground, with a little clock painted beside them showing (h, m), and a brass plate.
local function portrait(x: number, y: number, z: number, fx: number, fz: number, sitter: { [string]: any }, plate: string, clock: { number }?, scratched: boolean?)
	local yaw = facing(fx, fz)
	local function o(a: number, up: number, out: number): (number, number, number)
		return off(x, y, z, fx, fz, a, up, out)
	end
	local W, Hh = 4.4, 5.6
	local fxx, fy, fzz = o(0, 0, 0.15)
	part("PortraitFrame", "Block", fxx, fy, fzz, W + 0.9, Hh + 0.9, 0.3, C.gold, "Metal", ry(yaw))
	local ix, iy, iz = o(0, 0, 0.32)
	part("PortraitInner", "Block", ix, iy, iz, W + 0.3, Hh + 0.3, 0.06, "#8a6a2a", "Metal", ry(yaw), { fine = true })
	local cx, cy, cz = o(0, 0, 0.36)
	part("Canvas", "Block", cx, cy, cz, W, Hh, 0.05, "#463a2c", "SmoothPlastic", ry(yaw))
	-- (Painted in layers: a warm glow behind the head, a red wingback chair, a drape in the corner.)
	local gx2, gy2, gz2 = o(-0.3, 0.5, 0.39)
	part("PaintGlow", "Ball", gx2, gy2, gz2, 3.4, 3.8, 0.02, "#7a6248", "SmoothPlastic", ry(yaw), { fine = true })
	local chx, chy, chz = o(-0.3, -0.5, 0.415)
	part("PaintChair", "Block", chx, chy, chz, 3.2, 2.6, 0.02, "#5e3a2a", "SmoothPlastic", ry(yaw))
	local cbx, cby, cbz = o(-0.3, 0.8, 0.415)
	part("PaintChair", "Cylinder", cbx, cby, cbz, 0.02, 3.2, 3.2, "#5e3a2a", "SmoothPlastic", mul(ry(yaw), ry(HALF_PI)), { fine = true })
	local drx, dry, drz = o(-1.75, 1.6, 0.39)
	part("PaintDrape", "Block", drx, dry, drz, 1.2, 2.6, 0.02, "#6a2a1e", "SmoothPlastic", mul(ry(yaw), rz(0.25)), { fine = true })
	-- The sitter: shoulders, neck, head, hair.
	local bx, by, bz = o(-0.3, -1.6, 0.4)
	part("Sitter", "Ball", bx, by, bz, 3, 2.6, 0.08, sitter.dress, "SmoothPlastic", ry(yaw))
	local nx, ny, nz = o(-0.3, -0.25, 0.42)
	part("Sitter", "Block", nx, ny, nz, 0.55, 0.7, 0.06, sitter.skin, "SmoothPlastic", ry(yaw))
	local hx, hy, hz = o(-0.3, 0.6, 0.44)
	part("SitterFace", "Ball", hx, hy, hz, 1.3, 1.6, 0.06, sitter.skin, "SmoothPlastic", ry(yaw))
	local hrx, hry, hrz = o(-0.3, 1.0, 0.43)
	part("SitterHair", "Ball", hrx, hry, hrz, 1.6, 1.3, 0.05, sitter.hair, "SmoothPlastic", ry(yaw))
	if sitter.hat then
		local tx, ty, tz = o(-0.3, 1.75, 0.45)
		part("SitterHat", "Block", tx, ty, tz, 1.1, 1, 0.05, sitter.hat, "SmoothPlastic", ry(yaw))
		local bx2, by2, bz2 = o(-0.3, 1.25, 0.45)
		part("SitterHat", "Block", bx2, by2, bz2, 1.7, 0.15, 0.05, sitter.hat, "SmoothPlastic", ry(yaw))
	end
	-- Eyes, a nose, a mouth; a white collar and dark lapels at the throat.
	for _, a in { -0.25, 0.25 } do
		local ex, ey, ez = o(-0.3 + a, 0.7, 0.48)
		part("SitterEye", "Block", ex, ey, ez, 0.16, 0.1, 0.03, "#1a1418", "SmoothPlastic", ry(yaw), { fine = true })
		local wx, wy, wz = o(-0.3 + a, 0.86, 0.48)
		part("SitterBrow", "Block", wx, wy, wz, 0.24, 0.05, 0.03, sitter.hair, "SmoothPlastic", ry(yaw), { fine = true })
		local lx, ly, lz = o(-0.3 + a * 1.4, -0.95, 0.46)
		part(if sitter.lapels == false then "SitterSash" else "SitterLapel", "Block", lx, ly, lz, 0.4, 1.3, 0.02, if sitter.lapels == false then "#c86a8a" else "#1e1a20", "SmoothPlastic", mul(ry(yaw), rz(a * 1.3)), { fine = true })
		local qx, qy, qz = o(-0.3 + a * 0.6, -0.5, 0.465)
		part("SitterCollar", "Block", qx, qy, qz, 0.22, 0.5, 0.02, "#efe8da", "SmoothPlastic", mul(ry(yaw), rz(-a * 2)), { fine = true })
	end
	local nx2, ny2, nz2 = o(-0.3, 0.48, 0.475)
	part("SitterNose", "Block", nx2, ny2, nz2, 0.1, 0.28, 0.02, "#b8866a", "SmoothPlastic", ry(yaw), { fine = true })
	local mx2, my2, mz2 = o(-0.3, 0.2, 0.475)
	part("SitterMouth", "Block", mx2, my2, mz2, 0.36, 0.06, 0.02, "#8a3a3a", "SmoothPlastic", ry(yaw), { fine = true })
	if scratched then
		-- The face scratched out: three gouges across it.
		for k = -1, 1 do
			local sx, sy, sz = o(-0.3 + k * 0.2, 0.6, 0.5)
			part("Scratch", "Block", sx, sy, sz, 0.12, 1.8, 0.03, "#c8c0b0", "SmoothPlastic", mul(ry(yaw), rz(0.5 + k * 0.1)))
		end
	end
	-- The painted clock behind their shoulder (on a mantel), hands at (h, m).
	if clock then
		local kx, ky, kz = o(1.35, 0.9, 0.42)
		part("PaintedClock", "Cylinder", kx, ky, kz, 0.05, 1.3, 1.3, "#efe6cf", "SmoothPlastic", mul(ry(yaw), ry(HALF_PI)))
		part("PaintedClockRim", "Cylinder", kx - fx * 0.01, ky, kz - fz * 0.01, 0.04, 1.5, 1.5, "#7a5a2a", "SmoothPlastic", mul(ry(yaw), ry(HALF_PI)))
		local hA = ((clock[1] % 12) + clock[2] / 60) / 12 * math.pi * 2
		local mA = clock[2] / 60 * math.pi * 2
		for _, hand in { { hA, 0.32, 0.08 }, { mA, 0.5, 0.05 } } do
			local a, len, th = hand[1], hand[2], hand[3]
			-- (Clockwise from 12 as seen from the front: along is the viewer's left for a face
			-- looking at them, so +a on the face is to the viewer's right... the along direction for a
			-- wall facing (fx, fz) runs to the viewer's left; hands go right for 3 o'clock.)
			local hx2, hy2, hz2 = o(1.35 - math.sin(a) * len / 2, 0.9 + math.cos(a) * len / 2, 0.46)
			part("PaintedHand", "Block", hx2, hy2, hz2, th, len, 0.02, "#1a1418", "SmoothPlastic", mul(ry(yaw), rz(a)))
		end
		local ksx, ksy, ksz = o(1.35, 0.1, 0.42)
		part("PaintedMantel", "Block", ksx, ksy, ksz, 1.8, 0.25, 0.04, "#5a3a22", "SmoothPlastic", ry(yaw), { fine = true })
	end
	-- Gilt rosettes at the frame's corners, a brass picture lamp over it.
	for _, sx in { -1, 1 } do
		for _, sy in { -1, 1 } do
			local rx2, ry2, rz2 = o(sx * (W / 2 + 0.45), sy * (Hh / 2 + 0.45), 0.32)
			part("FrameRosette", "Ball", rx2, ry2, rz2, 0.55, 0.55, 0.3, C.gold, "Metal", ry(yaw), { fine = true })
		end
	end
	local lmx, lmy, lmz = o(0, Hh / 2 + 0.75, 0.6)
	part("PictureLamp", "Cylinder", lmx, lmy, lmz, 2.6, 0.32, 0.32, C.brass, "Metal", ry(yaw))
	local lgx, lgy, lgz = o(0, Hh / 2 + 0.6, 0.66)
	part("PictureLampGlow", "Block", lgx, lgy, lgz, 2.3, 0.08, 0.1, "#fff0c8", "Neon", ry(yaw), { t = 0.2, light = { range = 9, brightness = 0.7, colour = "#fff0c8" } })
	local lax, lay, laz = o(0, Hh / 2 + 0.75, 0.3)
	part("PictureLampArm", "Block", lax, lay, laz, 0.12, 0.12, 0.6, C.brass, "Metal", ry(yaw), { fine = true })
	-- The brass plate under it.
	local px, py, pz = o(0, -Hh / 2 - 1.1, 0.32)
	part("PortraitPlate", "Block", px, py, pz, 4.6, 1.1, 0.12, C.brass, "Metal", ry(yaw), { text = plate, textFace = "Front", tc = C.ink, font = "serif" })
end

-- A tall bookcase against a wall facing (fx, fz), its foot's middle at (x, y, z) (on the wall's
-- face), w wide, h tall, rows of books (each shelf one row block on phones, single spines on top).
local BOOK_COLOURS = { "#6b2a2a", "#2a3f5f", "#3f5a2e", "#5a4022", "#2c2c34", "#7a5a2a", "#4a2a4a", "#6a6a5a" }
local function bookcase(x: number, y: number, z: number, fx: number, fz: number, w: number, h: number, seed: number, gap: { [number]: boolean }?)
	local yaw = facing(fx, fz)
	local d = 1.6
	local function o(a: number, up: number, out: number): (number, number, number)
		return off(x, y, z, fx, fz, a, up, out)
	end
	local bx, by, bz = o(0, h / 2, 0.17)
	part("CaseBack", "Block", bx, by, bz, w, h, 0.3, OAK_D, "Wood", ry(yaw))
	for _, a in { -1, 1 } do
		local sx, sy, sz = o(a * (w / 2 - 0.2), h / 2, d / 2)
		part("CaseSide", "Block", sx, sy, sz, 0.4, h, d, OAK, "Wood", ry(yaw), { solid = true })
	end
	local tx, ty, tz = o(0, h + 0.35, d / 2 + 0.1)
	part("CaseCrown", "Block", tx, ty, tz, w + 0.8, 0.7, d + 0.4, OAK, "Wood", ry(yaw))
	local px, py, pz = o(0, 0.4, d / 2 + 0.05)
	part("CasePlinth", "Block", px, py, pz, w + 0.4, 0.8, d + 0.2, OAK_D, "Wood", ry(yaw))
	local shelves = math.floor((h - 1) / 2.3)
	local sh = (h - 1) / shelves
	for i = 0, shelves - 1 do
		local y0 = 0.8 + i * sh
		local sx, sy, sz = o(0, y0, d / 2)
		part("Shelf", "Block", sx, sy, sz, w - 0.8, 0.18, d, OAK, "Wood", ry(yaw))
		if gap and gap[i] then
			continue
		end
		-- The row of books (one block on phones; spines over it).
		local rx2, ry2, rz2 = o(0, y0 + sh * 0.38 + 0.09, d * 0.45)
		part("BookRow", "Block", rx2, ry2, rz2, w - 1, sh * 0.76, d * 0.8, BOOK_COLOURS[(i + seed) % #BOOK_COLOURS + 1], "Fabric", ry(yaw))
		local a = -(w - 1) / 2
		local k = 0
		while a < (w - 1) / 2 - 0.3 do
			local bw = 0.25 + hash(seed, i * 31 + k, 1) * 0.3
			local bh = sh * (0.6 + hash(seed, i * 17 + k, 2) * 0.28)
			if a + bw > (w - 1) / 2 then
				break
			end
			local col = BOOK_COLOURS[math.floor(hash(seed, i * 7 + k, 3) * #BOOK_COLOURS) + 1]
			local qx, qy, qz = o(a + bw / 2, y0 + 0.09 + bh / 2, d * 0.86)
			part("Book", "Block", qx, qy, qz, bw - 0.03, bh, 0.12, col, "Fabric", ry(yaw), { fine = true })
			if hash(seed, i * 5 + k, 4) > 0.6 then
				local gx, gy, gz = o(a + bw / 2, y0 + 0.09 + bh * 0.75, d * 0.86 + 0.07)
				part("BookBand", "Block", gx, gy, gz, bw - 0.05, 0.08, 0.02, C.gold, "Metal", ry(yaw), { fine = true })
			end
			a += bw
			k += 1
		end
	end
end

-- A grandfather clock against a wall facing (fx, fz): case, hood with a painted dial, hands at
-- (h, m) (tag "clockHand" so the client can turn them), a pendulum behind glass.
local function grandfatherClock(x: number, y: number, z: number, fx: number, fz: number)
	local yaw = facing(fx, fz)
	local function o(a: number, up: number, out: number): (number, number, number)
		return off(x, y, z, fx, fz, a, up, out)
	end
	local px, py, pz = o(0, 1.2, 1)
	part("ClockPlinth", "Block", px, py, pz, 3.2, 2.4, 2, OAK_D, "Wood", ry(yaw), { solid = true })
	local tx, ty, tz = o(0, 5.4, 0.9)
	part("ClockTrunk", "Block", tx, ty, tz, 2.4, 6, 1.6, OAK, "Wood", ry(yaw), { solid = true })
	local gx, gy, gz = o(0, 5.2, 1.72)
	part("ClockDoorGlass", "Block", gx, gy, gz, 1.4, 4.4, 0.05, "#2c3446", "Glass", ry(yaw), { t = 0.4 })
	local qx, qy, qz = o(0, 4.4, 1.5)
	part("Pendulum", "Cylinder", qx, qy, qz, 0.12, 1.2, 1.2, C.brass, "Metal", mul(ry(yaw), ry(HALF_PI)), { tag = "pendulum" })
	local rx3, ry3, rz3 = o(0, 6.0, 1.5)
	part("PendulumRod", "Block", rx3, ry3, rz3, 0.1, 3.2, 0.05, C.brass, "Metal", ry(yaw), { tag = "pendulum" })
	local hx, hy, hz = o(0, 10.2, 1.0)
	part("ClockHood", "Block", hx, hy, hz, 3, 3.6, 2, OAK, "Wood", ry(yaw), { solid = true })
	local cx, cy, cz = o(0, 12.3, 1.0)
	part("ClockCrest", "Block", cx, cy, cz, 3.4, 0.6, 2.2, OAK_D, "Wood", ry(yaw))
	for _, a in { -1.2, 0, 1.2 } do
		local fx2, fy2, fz2 = o(a, 13, 1.4)
		ball("ClockFinial", fx2, fy2, fz2, 0.4, 0.7, 0.4, C.brass, "Metal", nil, { fine = true })
	end
	for _, a in { -1.3, 1.3 } do
		local cx2, cy2, cz2 = o(a, 10.2, 2.05)
		part("ClockColumn", "Cylinder", cx2, cy2, cz2, 3.4, 0.35, 0.35, C.brass, "Metal", mul(ry(yaw), rz(HALF_PI)), { fine = true })
	end
	local dx, dy, dz = o(0, 10.2, 2.02)
	part("ClockDial", "Cylinder", dx, dy, dz, 0.06, 2.4, 2.4, C.cream, "SmoothPlastic", mul(ry(yaw), ry(HALF_PI)))
	part("ClockDialRim", "Cylinder", dx - fx * 0.02, dy, dz - fz * 0.02, 0.05, 2.7, 2.7, C.brass, "Metal", mul(ry(yaw), ry(HALF_PI)))
	-- Hour marks.
	for k = 0, 11 do
		local a = k / 12 * math.pi * 2
		local mx, my, mz = o(-math.sin(a) * 1.0, 10.2 + math.cos(a) * 1.0, 2.06)
		part("ClockMark", "Block", mx, my, mz, 0.08, if k % 3 == 0 then 0.3 else 0.18, 0.02, C.ink, "SmoothPlastic", mul(ry(yaw), rz(a)), { fine = k % 3 ~= 0 })
	end
	-- Hands (shown at 12:00: the client turns them to the time set; the pieces mark their pivot).
	local hx2, hy2, hz2 = o(0, 10.2 + 0.32, 2.09)
	part("ClockHour", "Block", hx2, hy2, hz2, 0.14, 0.64, 0.03, C.black, "Metal", ry(yaw), { tag = "clockHour" })
	local mx2, my2, mz2 = o(0, 10.2 + 0.45, 2.11)
	part("ClockMinute", "Block", mx2, my2, mz2, 0.09, 0.9, 0.03, C.black, "Metal", ry(yaw), { tag = "clockMinute" })
	local bx2, by2, bz2 = o(0, 10.2, 2.13)
	part("ClockBoss", "Cylinder", bx2, by2, bz2, 0.05, 0.25, 0.25, C.brass, "Metal", mul(ry(yaw), ry(HALF_PI)), { fine = true })
end

-- A sheet thrown over a piece of furniture (w by h by d), as a ghostly lump.
local function sheeted(x: number, y: number, z: number, w: number, h: number, d: number, yaw: number?)
	block("SheetBody", x, y + h / 2, z, w, h, d, C.white, "Fabric", yaw)
	ball("SheetTop", x, y + h, z, w * 0.9, h * 0.3, d * 0.9, C.white, "Fabric", yaw)
	for k = 0, 3 do
		local a = k / 4 * math.pi * 2 + (yaw or 0)
		block("SheetFold", x + math.cos(a) * w * 0.48, y + h * 0.3, z + math.sin(a) * d * 0.48, 0.2, h * 0.6, 0.6, "#d8d3c6", "Fabric", -a, { fine = true })
	end
end

-- A motor car under a dust sheet, nose toward (fx, fz): the sheet takes the car's shape (bonnet,
-- cabin, tail, the bulge of each wing over a wheel), hangs in folds to a ragged hem, and the
-- bottoms of the tyres show under it. tag: every piece's (the prize car's sheet comes off).
local function sheetedCar(x: number, y: number, z: number, fx: number, fz: number, tag: string?)
	local yaw = facing(fx, fz)
	local white, shade = "#ece8dc", "#d6d0c2"
	local ex = { tag = tag }
	local function at(a: number, up: number, o: number): (number, number, number)
		return off(x, y, z, fx, fz, a, up, o)
	end
	-- The tyres (only their feet show), the body, the hem.
	for _, a in { -2.35, 2.35 } do
		for _, o in { -3.9, 3.9 } do
			local tx, ty, tz = at(a, 0.95, o)
			part("SheetTyre", "Cylinder", tx, ty, tz, 0.9, 1.9, 1.9, "#1e1c20", "Rubber", ry(yaw), ex)
		end
	end
	local bx, by, bz = at(0, 1.75, 0)
	block("SheetBody", bx, by, bz, 5.2, 1.9, 11.2, white, "Fabric", yaw, ex)
	local hx, hy, hz = at(0, 0.95, 0)
	block("SheetHem", hx, hy, hz, 5.5, 0.7, 11.6, shade, "Fabric", yaw, ex)
	-- The bonnet, the cabin, the tail, the wings over the wheels.
	local px, py, pz = at(0, 2.6, 3.4)
	ball("SheetBonnet", px, py, pz, 4.8, 1.5, 5.2, white, "Fabric", yaw, ex)
	local cx, cy, cz = at(0, 3.4, -0.9)
	ball("SheetCabin", cx, cy, cz, 4.4, 2.8, 5.4, white, "Fabric", yaw, ex)
	local tx, ty, tz = at(0, 2.5, -4.1)
	ball("SheetTail", tx, ty, tz, 4.8, 1.4, 3.8, white, "Fabric", yaw, ex)
	for _, a in { -2.4, 2.4 } do
		for _, o in { -3.9, 3.9 } do
			local wx, wy, wz = at(a, 2.0, o)
			ball("SheetWing", wx, wy, wz, 1.3, 2.0, 3.6, white, "Fabric", yaw, ex)
		end
	end
	-- Folds down the sides and ends, a crease over the roof, a lamp's bump at the nose.
	for k = 0, 5 do
		local o = -4.8 + k * 1.9 + hash(k, x, 4) * 0.5
		for _, a in { -2.72, 2.72 } do
			local fx2, fy2, fz2 = at(a, 1.3, o)
			block("SheetFold", fx2, fy2, fz2, 0.18, 1.4 + hash(k, a, 5) * 0.4, 0.5, shade, "Fabric", yaw, { tag = tag, fine = true })
		end
	end
	for _, a in { -1.6, 0, 1.6 } do
		local fx2, fy2, fz2 = at(a, 1.3, 5.75)
		block("SheetFold", fx2, fy2, fz2, 0.5, 1.4, 0.18, shade, "Fabric", yaw, { tag = tag, fine = true })
		local gx, gy, gz = at(a, 1.3, -5.75)
		block("SheetFold", gx, gy, gz, 0.5, 1.4, 0.18, shade, "Fabric", yaw, { tag = tag, fine = true })
	end
	local rx2, ry2, rz2 = at(0, 4.75, -0.9)
	block("SheetCrease", rx2, ry2, rz2, 0.25, 0.08, 3.6, shade, "Fabric", yaw, { tag = tag, fine = true })
	for _, a in { -1.7, 1.7 } do
		local lx, ly, lz = at(a, 2.7, 5.7)
		ball("SheetLamp", lx, ly, lz, 0.9, 0.9, 0.7, white, "Fabric", yaw, { tag = tag, fine = true })
	end
end

-- A cobweb strung across a corner at (x, y, z) (where the walls facing (ax, az) and up meet).
local function cobweb(x: number, y: number, z: number, yaw: number, s: number)
	part("Cobweb", "Block", x, y, z, 0.05, s, s, C.white, "SmoothPlastic", mul(ry(yaw), rx(math.pi / 4)), { t = 0.8, fine = true })
	for k = 0, 2 do
		part("CobwebStrand", "Block", x, y, z, 0.03, s * (0.4 + k * 0.25), 0.03, C.white, "SmoothPlastic", mul(ry(yaw), rx(k * 0.5)), { t = 0.6, fine = true })
	end
end

-- A suit of armour on a plinth, facing (fx, fz).
local function armour(x: number, y: number, z: number, fx: number, fz: number)
	local yaw = facing(fx, fz)
	block("ArmourPlinth", x, y + 0.5, z, 2.4, 1, 2.4, C.stoneDark, "Marble", yaw, { solid = true })
	local steel, dark = "#9aa0aa", "#5a606a"
	for _, a in { -0.45, 0.45 } do
		local lx, _, lz = off(x, y, z, fx, fz, a, 0, 0)
		block("ArmourLeg", lx, y + 2.5, lz, 0.6, 3, 0.7, steel, "Metal", yaw)
		block("ArmourKnee", lx, y + 2.6, lz + 0, 0.7, 0.4, 0.8, dark, "Metal", yaw, { fine = true })
		block("ArmourBoot", lx + fx * 0.15, y + 1.2, lz + fz * 0.15, 0.7, 0.4, 1.1, dark, "Metal", yaw)
	end
	block("ArmourHips", x, y + 4.3, z, 1.6, 0.8, 0.9, dark, "Metal", yaw)
	ball("ArmourChest", x, y + 5.6, z, 1.9, 2.2, 1.2, steel, "Metal", yaw)
	for _, a in { -1.1, 1.1 } do
		local sx, _, sz = off(x, y, z, fx, fz, a, 0, 0)
		ball("ArmourPauldron", sx, y + 6.4, sz, 0.9, 0.7, 1, dark, "Metal", yaw)
		block("ArmourArm", sx, y + 5.2, sz, 0.5, 2, 0.55, steel, "Metal", yaw)
		ball("ArmourGauntlet", sx, y + 4, sz, 0.55, 0.6, 0.6, dark, "Metal", yaw, { fine = true })
	end
	ball("ArmourHelm", x, y + 7.4, z, 1, 1.3, 1.1, steel, "Metal", yaw)
	local vx, _, vz = off(x, y, z, fx, fz, 0, 0, 0.5)
	block("ArmourVisor", vx, y + 7.4, vz, 0.8, 0.12, 0.1, C.black, "Metal", yaw, { fine = true })
	block("ArmourPlume", x - fx * 0.2, y + 8.3, z - fz * 0.2, 0.2, 0.8, 1, C.red, "Fabric", yaw, { fine = true })
	-- A halberd held up beside it.
	local hx, _, hz = off(x, y, z, fx, fz, 1.5, 0, 0.3)
	bar("Halberd", { hx, y + 1, hz }, { hx, y + 10, hz }, 0.09, OAK_D, "Wood")
	block("HalberdHead", hx, y + 9.6, hz, 0.1, 1.2, 0.9, steel, "Metal", yaw)
end

-- A ghost: a pale see-through figure (head, shoulders, a body trailing to a wisp), facing (fx, fz).
-- sitting: on a chair. tag: shown when the room says (client/Mansion).
local function ghost(x: number, y: number, z: number, fx: number, fz: number, sitting: boolean?, tag: string?, colour: string?)
	local yaw = facing(fx, fz)
	local c = colour or C.ghost
	local e = { t = 0.55, tag = tag }
	local base = if sitting then y + 2.6 else y + 0.6
	ball("GhostHead", x, base + 3.8, z, 1.3, 1.5, 1.3, c, "Neon", yaw, e)
	ball("GhostBody", x, base + 2.2, z, 2, 2.6, 1.4, c, "Neon", yaw, e)
	ball("GhostTrail", x - fx * 0.3, base + 0.6, z - fz * 0.3, 1.4, 1.8, 1, c, "Neon", yaw, e)
	for _, a in { -0.9, 0.9 } do
		local ax, _, az = off(x, y, z, fx, fz, a, 0, 0.4)
		part("GhostArm", "Ball", ax, base + 2.2, az, 0.5, 1.8, 0.5, c, "Neon", mul(ry(yaw), rx(0.6)), e)
	end
	for _, a in { -0.25, 0.25 } do
		local ex, _, ez = off(x, y, z, fx, fz, a, 0, 0.62)
		ball("GhostEye", ex, base + 3.9, ez, 0.22, 0.3, 0.08, "#1a2430", "SmoothPlastic", yaw, { tag = tag })
	end
end
Rooms._ghost = ghost

-- ---------------------------------------------------------------------------------------------
-- Interaction spots (world), filled in as the rooms are laid out below (the server checks the
-- player's near the right one: MansionPuzzles' rules, server/Mansion).

export type Spot = { x: number, y: number, z: number, yaw: number? }
local function spot(x: number, y: number, z: number, yaw: number?): Spot
	local s: any = at(x, y, z)
	s.yaw = yaw
	return s
end
Rooms.SPOT = {} :: { [string]: Spot }
local S = Rooms.SPOT
-- The front door (on the porch, before it), the crypt's candles (shared/Mansion candleAt).
S.door = spot(PL.BAY.x1 + 3, FL0, 0, -HALF_PI)
-- Foyer.
S.clock = spot(-19, FL0, 0)
-- Library: each book on the shelves (BOOKS, laid out below), the bookcase door.
Rooms.BOOK_AT = {} :: { [string]: Spot }
S.bookcase = spot(-21.4, FL0, 21.6)
-- Dining: the table (seating card), the doors.
S.dinner = spot(-5, FL0, -24.4)
-- Greenhouse: each seed, the sundial.
Rooms.SEED_AT = {} :: { [string]: Spot }
S.sundial = spot(-40, FL0, -34)
-- Wine cellar: each bottle, the rack.
Rooms.BOTTLE_AT = {} :: { [string]: Spot }
-- Music room: the box, the organ, the four sheet pieces.
S.musicbox = spot(4, FL1, -21)
S.organ = spot(-7, FL1, -20.5)
Rooms.SHEET_AT = {} :: { Spot }
-- Nursery: the photo.
S.photo = spot(11, FL1, -64.5)
-- The seance table, the cabinet.
S.seance = spot(PL.RT.x + 3, EAVE, PL.RT.z)
S.cabinet = spot(PL.RT.x - 5.5, EAVE, PL.RT.z)
-- The garage: the car, the way out.
S.car = spot(64, DEEP, -24)

-- Ways through (a prompt at from steps you to "to", if needs is done): client/Mansion MOVES. id ->
-- { from, to, needs (a MansionPuzzles id or nil), action words, object words, locked words }.
export type Move = { from: Spot, to: Spot, needs: string?, action: string, object: string, locked: string?, words: string? }
Rooms.MOVES = {} :: { [string]: Move }
local function move(id: string, from: Spot, to: Spot, needs: string?, action: string, object: string, locked: string?, words: string?)
	Rooms.MOVES[id] = { from = from, to = to, needs = needs, action = action, object = object, locked = locked, words = words }
end

-- ---------------------------------------------------------------------------------------------
-- The Foyer.

local SITTERS = {
	isadora = { dress = "#8a3a6a", skin = "#efd4bc", hair = "#3a2418", hat = "#2a1a2a" },
	edgar = { dress = "#3e6a4a", skin = "#e6c8aa", hair = "#8a8a8a" },
	rose = { dress = "#e8c8d8", skin = "#f4dcc8", hair = "#c89a4a", lapels = false },
	cornelius = { dress = "#3a3060", skin = "#ecd0b4", hair = "#1a1418", hat = "#141418" },
}

local function foyer()
	local F = Rooms.FOYER
	-- The floor: black and white marble squares.
	part("Floor", "Block", (F.x0 + F.x1) / 2, F.y0 - 0.25, 0, F.x1 - F.x0, 0.5, F.z1 - F.z0, "#e8e3d8", "Marble", nil, { solid = true })
	for i = 0, 11 do
		for j = 0, 5 do
			if (i + j) % 2 == 0 then
				block("FloorTile", F.x0 + 2 + i * 4, F.y0 + 0.04, F.z0 + 2 + j * 4, 3.98, 0.06, 3.98, "#24222a", "Marble")
			end
		end
	end
	-- The walls between it and the wings (with their doors), dressed on the foyer's side.
	local LD = { x0 = 10.5, x1 = 13.5 } -- the library door's opening (north wall)
	local DD = { x0 = 10.5, x1 = 13.5 } -- the dining door's (south wall)
	local GD = { x0 = -21, x1 = -17 } -- the gallery's door into the music room (south wall, upstairs)
	local DOOR_H = 10
	-- North wall (z 12..13).
	wall("Partition", (F.x0 + LD.x0) / 2, (FL0 + EAVE) / 2, 12.5, LD.x0 - F.x0, EAVE - FL0, 1, C.stone, "Plaster")
	wall("Partition", (LD.x1 + 14) / 2, (FL0 + EAVE) / 2, 12.5, 14 - LD.x1, EAVE - FL0, 1, C.stone, "Plaster")
	wall("Partition", (LD.x0 + LD.x1) / 2, (FL0 + DOOR_H + EAVE) / 2, 12.5, LD.x1 - LD.x0, EAVE - FL0 - DOOR_H, 1, C.stone, "Plaster")
	-- South wall (z -13..-12): the dining door below, the gallery's door above.
	wall("Partition", (F.x0 + GD.x0) / 2, (FL0 + EAVE) / 2, -12.5, GD.x0 - F.x0, EAVE - FL0, 1, C.stone, "Plaster")
	wall("Partition", (GD.x0 + GD.x1) / 2, (FL0 + FL1) / 2, -12.5, GD.x1 - GD.x0, FL1 - FL0, 1, C.stone, "Plaster")
	wall("Partition", (GD.x0 + GD.x1) / 2, (FL1 + 9 + EAVE) / 2, -12.5, GD.x1 - GD.x0, EAVE - FL1 - 9, 1, C.stone, "Plaster")
	wall("Partition", (GD.x1 + DD.x0) / 2, (FL0 + EAVE) / 2, -12.5, DD.x0 - GD.x1, EAVE - FL0, 1, C.stone, "Plaster")
	wall("Partition", (DD.x1 + 14) / 2, (FL0 + EAVE) / 2, -12.5, 14 - DD.x1, EAVE - FL0, 1, C.stone, "Plaster")
	wall("Partition", (DD.x0 + DD.x1) / 2, (FL0 + DOOR_H + EAVE) / 2, -12.5, DD.x1 - DD.x0, EAVE - FL0 - DOOR_H, 1, C.stone, "Plaster")
	-- Dressing: deep red damask with a gold stripe; the openings left clear.
	local paper, stripe = "#5e1f2a", "#8a6a32"
	dress(F.x0, 12, 14, 12, 0, -1, FL0, EAVE, paper, stripe, { { LD.x0 - F.x0, LD.x1 - F.x0, FL0 + DOOR_H } })
	dress(14, -12, F.x0, -12, 0, 1, FL0, EAVE, paper, stripe, { { 14 - DD.x1, 14 - DD.x0, FL0 + DOOR_H }, { 14 - GD.x1, 14 - GD.x0, FL1 + 9 } })
	dress(F.x0, -12, F.x0, 12, 1, 0, FL0, EAVE, paper, stripe)
	-- The bay's sides and its front (round the front door).
	dress(14, 12, 24, 12, 0, -1, FL0, EAVE, paper, stripe)
	dress(24, -12, 14, -12, 0, 1, FL0, EAVE, paper, stripe)
	dress(24, 12, 24, -12, -1, 0, FL0, EAVE, paper, stripe, { { 6.5, 17.5, FL0 + 15 } })
	windowsIn(F, C.velvet)
	ceiling(F, EAVE, C.cream, false)
	-- Coffers in the ceiling.
	for i = 0, 7 do
		block("Coffer", F.x0 + 3 + i * 6, EAVE - 0.35, 0, 0.5, 0.7, F.z1 - F.z0, C.cream, "Plaster", nil, { fine = true })
	end
	for j = 0, 3 do
		block("Coffer", (F.x0 + F.x1) / 2, EAVE - 0.35, F.z0 + 3 + j * 6, F.x1 - F.x0, 0.7, 0.5, C.cream, "Plaster", nil, { fine = true })
	end
	chandelier(4, EAVE, 0, 3.2, 10, 7)
	-- The gallery over the west end: its floor, joists' fascia, the balustrade, the stair up.
	local G = Rooms.GALLERY
	part("GalleryFloor", "Block", (G.x0 + G.x1) / 2, FL1 - 0.4, 0, G.x1 - G.x0, 0.8, G.z1 - G.z0, OAK, "WoodPlanks", nil, { solid = true })
	block("GalleryFascia", G.x1 + 0.2, FL1 - 0.9, 0, 0.6, 1.6, G.z1 - G.z0, OAK_D, "Wood")
	for zz = G.z0 + 1, G.z1 - 1, 2 do
		block("GalleryBracket", G.x1 - 0.3, FL1 - 2, zz, 0.6, 1.2, 0.4, OAK_D, "Wood", nil, { fine = true })
	end
	local railTo = 8 -- (the stair arrives between z 8 and 12)
	for zz = G.z0 + 0.5, railTo - 0.5, 0.9 do
		bar("Baluster", { G.x1 - 0.2, FL1, zz }, { G.x1 - 0.2, FL1 + 3.2, zz }, 0.12, C.cream, "Wood", { fine = math.floor(zz) % 2 == 1 })
	end
	block("Handrail", G.x1 - 0.2, FL1 + 3.4, (G.z0 + railTo) / 2, 0.5, 0.35, railTo - G.z0, OAK, "Wood", nil, { solid = true })
	part("RailStop", "Block", G.x1 - 0.2, FL1 + 2, (G.z0 + railTo) / 2, 0.4, 4, railTo - G.z0, C.cream, "Wood", nil, { solid = true, t = 1 })
	for _, zz in { G.z0 + 0.3, railTo } do
		block("Newel", G.x1 - 0.2, FL1 + 2, zz, 0.8, 4, 0.8, OAK, "Wood")
		ball("NewelCap", G.x1 - 0.2, FL1 + 4.3, zz, 0.9, 0.7, 0.9, OAK_L, "Wood")
	end
	-- The stair: from the floor by the library door, up along the north wall to the gallery.
	local steps = 28
	local x0, x1 = 10, G.x1
	local run = (x0 - x1) / steps
	for i = 1, steps do
		local top = FL0 + i * (FL1 - FL0) / steps
		local sx = x0 - (i - 0.5) * run
		part("Stair", "Block", sx, (FL0 + top) / 2, 10, run + 0.02, top - FL0, 4, OAK, "Wood", nil, { solid = true })
		block("StairNosing", sx - run / 2 + 0.1, top + 0.05, 10, 0.3, 0.12, 4.1, OAK_L, "Wood", nil, { fine = true })
		block("StairRunner", sx, top + 0.03, 10, run + 0.04, 0.06, 2.4, C.red, "Fabric")
		bar("Baluster", { sx, top, 8.2 }, { sx, top + 3.2, 8.2 }, 0.1, C.cream, "Wood", { fine = i % 2 == 0 })
	end
	-- (A smooth ramp under the steps: Roblox steps catch feet.)
	local len = math.sqrt((x0 - x1) ^ 2 + (FL1 - FL0) ^ 2)
	part("StairRamp", "Block", (x0 + x1) / 2, (FL0 + FL1) / 2 + 0.1, 10, len, 0.4, 4, OAK, "Wood", rz(-math.atan2(FL1 - FL0, x0 - x1)), { solid = true, t = 1 })
	-- The handrail up the open side, and its newel at the foot.
	beam("StairRail", { x0, FL0 + 3.4, 8.2 }, { x1, FL1 + 3.4, 8.2 }, 0.5, 0.35, OAK, "Wood")
	beam("StairString", { x0, FL0 - 0.2, 7.9 }, { x1, FL1 - 0.2, 7.9 }, 0.4, 1.4, OAK_D, "Wood")
	block("Newel", x0 + 0.4, FL0 + 2.2, 8.2, 1, 4.4, 1, OAK, "Wood", nil, { solid = true })
	ball("NewelCap", x0 + 0.4, FL0 + 4.7, 8.2, 1.1, 0.9, 1.1, OAK_L, "Wood")
	candelabra(x0 + 0.4, FL0 + 5.1, 8.2, 0.8, 3)
	-- The gate across the top (locked till the cellar's done: tag "galleryGate").
	for k = 0, 5 do
		bar("GateBar", { G.x1 - 0.2, FL1 + 0.2, railTo + 0.4 + k * 0.6 }, { G.x1 - 0.2, FL1 + 3.4, railTo + 0.4 + k * 0.6 }, 0.08, C.iron, "Metal", { tag = "galleryGate" })
	end
	block("GateRail", G.x1 - 0.2, FL1 + 3.5, 10, 0.2, 0.2, 3.8, C.iron, "Metal", nil, { tag = "galleryGate" })
	block("GateRail", G.x1 - 0.2, FL1 + 0.5, 10, 0.2, 0.2, 3.8, C.iron, "Metal", nil, { tag = "galleryGate" })
	block("GatePadlock", G.x1 + 0.1, FL1 + 2, 10, 0.3, 0.8, 0.6, C.brass, "Metal", nil, { tag = "galleryGate" })
	part("GateBlock", "Block", G.x1 - 0.2, FL1 + 3, 10, 0.6, 6, 4, C.iron, "Metal", nil, { tag = "galleryGate", solid = true, t = 1 })
	-- Under the gallery: the grandfather clock on the west wall, a bench, the plaque.
	grandfatherClock(F.x0, FL0, 0, 1, 0)
	sign("ClockPlaque", F.x0 + 0.2, FL0 + 8.4, 5.4, 4.6, 2.2, 1, 0, P.CLOCK_PLAQUE, C.brass, C.ink, { m = "Metal" })
	-- (Either side of the clock and its plaque: the second one used to hang on the plaque's words.)
	for _, zz in { -6, 9.4 } do
		sconce(F.x0 + 0.4, FL0 + 7.5, zz, 1, 0)
	end
	-- The portraits along the south wall, in a row (Lord Cornelius last, his face scratched out).
	local sit = { "isadora", "edgar", "rose", "cornelius" }
	for k, id in sit do
		local x = -10 + (k - 1) * 6
		local pr = P.PORTRAITS[k]
		portrait(x, FL0 + 8.2, F.z0 + 0.12, 0, 1, SITTERS[id], pr.plate, pr.shows, id == "cornelius")
		sconce(x + 3, FL0 + 10.2, F.z0 + 0.12, 0, 1, k % 2 == 0)
	end
	-- Suits of armour by the front, a console table with a page of the diary, a hat stand.
	armour(20, FL0, 9.5, 0, -1)
	armour(20, FL0, -9.5, 0, 1)
	tableAt(17, FL0, 10.4, 5, 1.8, 3.2, OAK)
	candelabra(15.6, FL0 + 3.2, 10.4, 0.7, 3)
	block("Vase", 18.6, FL0 + 4, 10.4, 0.8, 1.6, 0.8, "#2a4a6a", "Glass")
	-- The rug down the middle, from the door to the clock.
	rug(2, FL0, 0, 34, 9, "#4a1a24", "#7a3a2a")
	-- Cobwebs high in the corners.
	cobweb(F.x0 + 0.6, EAVE - 1.2, F.z0 + 0.6, math.pi / 4, 3)
	cobweb(F.x1 - 0.6, EAVE - 1.2, F.z1 - 0.6, -math.pi * 0.75, 3)
	cobweb(F.x0 + 0.6, FL1 - 1.4, F.z1 - 0.6, -math.pi / 4, 2.4)
	-- The library's door (open: the clock lets it), the dining's (locked till the guests are seated).
	door(12, FL0, 12.05, 0, -1, LD.x1 - LD.x0, DOOR_H - 0.6, "libraryDoor", true)
	door(12, FL0, -12.05, 0, 1, DD.x1 - DD.x0, DOOR_H - 0.6, "diningDoor", true)
	-- Upstairs, the gallery's door into the music room is open (an empty frame), with a sconce.
	sconce(-14.5, FL1 + 6.5, -12 + 0.12, 0, 1)
end

-- ---------------------------------------------------------------------------------------------
-- The Library.

local function library()
	local L = Rooms.LIBRARY
	floorBoards(L, "#5a3c26", "#4a301e")
	local paper = "#24402e"
	-- (Its south wall is the foyer's north partition: dressed on this side too.)
	dress(14, 13, L.x0, 13, 0, 1, FL0, EAVE, paper, nil, { { 0.5, 3.5, FL0 + 10 } })
	dress(L.x0, 47, 14, 47, 0, -1, FL0, EAVE, paper)
	dress(14, 47, 14, 13, -1, 0, FL0, EAVE, paper)
	windowsIn(L, "#2a4a34")
	ceiling(L, EAVE, "#d8ccb0", true, true)
	chandelier(-5, EAVE, 30, 2.8, 8, 6)
	-- Bookcases two storeys high along the west wall (the secret one among them) and the north wall
	-- either side of the fireplace; a rolling ladder on a brass rail.
	-- (The two under the upper windows stop at the gallery's height, so the windows show over them.)
	local cases = { 16, 21.6, 27.2, 32.8, 38.4, 44 }
	for k, cz in cases do
		local low = cz == 27.2 or cz == 38.4
		bookcase(L.x0, FL0, cz, 1, 0, 5.6, if low then FL1 - FL0 - 0.6 else EAVE - FL0 - 2, k * 3)
	end
	for k, xx in { -21, 0.5, 11 } do
		bookcase(xx, FL0, L.z1, 0, -1, 4.6, EAVE - FL0 - 2, 20 + k)
	end
	bar("LadderRail", { L.x0 + 2.2, FL0 + 17, 14 }, { L.x0 + 2.2, FL0 + 17, 46 }, 0.12, C.brass, "Metal")
	do
		local lz = 30
		for _, a in { -0.8, 0.8 } do
			beam("LadderSide", { L.x0 + 4.2, FL0, lz + a }, { L.x0 + 2.3, FL0 + 17, lz + a }, 0.25, 0.25, OAK, "Wood")
		end
		for k = 1, 15 do
			local t = k / 16
			bar("LadderRung", { L.x0 + 4.2 - 1.9 * t, FL0 + 17 * t, lz - 0.8 }, { L.x0 + 4.2 - 1.9 * t, FL0 + 17 * t, lz + 0.8 }, 0.08, OAK, "Wood", { fine = k % 2 == 0 })
		end
	end
	-- The fireplace on the north wall with the poem over it.
	-- (Between the two west windows; the poem hangs above the windows' heads, below the upper row.)
	fireplace(-10.5, FL0, L.z1, 0, -1, 5)
	sign("Poem", -10.5, FL0 + 14, L.z1 - 0.25, 8, 4.2, 0, -1, table.concat(P.POEM, "\n"), "#e6dcc2", C.ink, { font = "hand" })
	block("PoemFrame", -10.5, FL0 + 14, L.z1 - 0.12, 8.8, 5, 0.15, C.gold, "Metal")
	-- Armchairs by the fire, a reading table, a globe, the desk with a page of the diary.
	armchair(-14.5, FL0, 40.5, 0.5, 1, C.velvet)
	armchair(-6.5, FL0, 40.5, -0.5, 1, C.velvet)
	tableAt(-10.5, FL0, 38.5, 3, 2, 2.4, OAK_D)
	candelabra(-10.5, FL0 + 2.4, 38.5, 0.6, 3, true)
	-- The globe.
	disc("GlobeStand", 6, FL0 + 0.2, 20, 1.1, 0.4, OAK_D, "Wood")
	bar("GlobeLeg", { 6, FL0, 20 }, { 6, FL0 + 2.4, 20 }, 0.2, OAK_D, "Wood")
	part("GlobeRing", "Cylinder", 6, FL0 + 3.5, 20, 0.15, 2.6, 2.6, C.brass, "Metal", ry(0.4))
	ball("Globe", 6, FL0 + 3.5, 20, 2.2, 2.2, 2.2, "#c8b48a", "SmoothPlastic")
	ball("GlobeSea", 6, FL0 + 3.5, 20, 2.24, 1.2, 2.24, "#3a5a6a", "SmoothPlastic", 0.6, { fine = true })
	-- The desk.
	tableAt(-4, FL0, 42, 6, 3, 3, OAK_D)
	block("DeskBlotter", -4, FL0 + 3.02, 42, 3, 0.05, 1.8, "#2a4a34", "Fabric")
	block("Inkwell", -2, FL0 + 3.3, 42.6, 0.4, 0.5, 0.4, "#1a2a3a", "Glass")
	bar("Quill", { -2, FL0 + 3.5, 42.6 }, { -1.4, FL0 + 4.6, 42.2 }, 0.05, C.white, "SmoothPlastic", { fine = true })
	chair(-4, FL0, 44.6, 0, -1, OAK_D, "#2a4a34")
	-- Two freestanding bookcases back to back across the room, with the poem's books among them.
	for _, zz in { 24, 34 } do
		bookcase(-16, FL0, zz, 0, -1, 9, 11, zz)
		bookcase(-16, FL0, zz, 0, 1, 9, 11, zz + 5)
		bookcase(-4, FL0, zz, 0, -1, 9, 11, zz + 9)
		bookcase(-4, FL0, zz, 0, 1, 9, 11, zz + 2)
	end
	-- The prompt books (stand proud of their shelves a little, each its title on its spine): the
	-- poem's five and the decoys, scattered.
	local spots = {
		{ L.x0, 16, 3.1, 1, 0 }, { L.x0, 22.4, 5.4, 1, 0 }, { L.x0, 32, 3.1, 1, 0 }, { L.x0, 38.4, 7.7, 1, 0 }, { L.x0, 44.6, 5.4, 1, 0 },
		{ -21.8, L.z1, 5.4, 0, -1 }, { 1.5, L.z1, 3.1, 0, -1 }, { 12, L.z1, 7.7, 0, -1 },
		{ -18, 24, 3.1, 0, -1 }, { -14, 24, 5.4, 0, 1 }, { -6, 24, 7.7, 0, -1 }, { -2, 24, 3.1, 0, 1 },
		{ -18.5, 34, 5.4, 0, 1 }, { -13.5, 34, 3.1, 0, -1 }, { -6.5, 34, 5.4, 0, 1 }, { -1.5, 34, 7.7, 0, -1 },
		{ L.x0, 27.2, 7.7, 1, 0 }, { 11.5, L.z1, 5.4, 0, -1 },
	}
	-- (Shuffled, the same every time: the poem's books aren't together.)
	local order = { 7, 2, 15, 4, 11, 1, 18, 9, 5, 13, 3, 16, 8, 12, 6, 17, 10, 14 }
	for k, b in P.BOOKS do
		local sp = spots[order[k]]
		local x, z, up, fx, fz = sp[1], sp[2], sp[3], sp[4], sp[5]
		local d = if math.abs(z - 24) < 0.1 or math.abs(z - 34) < 0.1 then 0.3 else 0
		local bx, by, bz = off(x, FL0, z, fx, fz, 0, up + 0.9, 1.75 + d)
		local yaw = facing(fx, fz)
		part("PromptBook", "Block", bx, by, bz, 0.5, 1.7, 1.3, BOOK_COLOURS[k % #BOOK_COLOURS + 1], "Fabric", ry(yaw), { tag = `book:{b.id}` })
		local gx, gy, gz = off(x, FL0, z, fx, fz, 0, up + 1.35, 2.42 + d)
		part("PromptBookBand", "Block", gx, gy, gz, 0.46, 0.1, 0.03, C.gold, "Metal", ry(yaw), { tag = `book:{b.id}` })
		local wx, wy, wz = Mansion.W(bx, by, bz)
		Rooms.BOOK_AT[b.id] = { x = wx, y = wy, z = wz }
	end
	-- The secret bookcase (the westmost case at z 18): swung open once the books are done (tag
	-- "secretShut" / "secretOpen").
	part("SecretGap", "Block", L.x0 + 0.35, FL0 + 5, 21.6, 0.2, 10, 4.6, "#0d0b10", "SmoothPlastic", nil, { tag = "secretOpen" })
	cobweb(L.x0 + 0.6, EAVE - 1, L.z1 - 0.6, -math.pi / 4, 3)
	cobweb(13.4, EAVE - 1, L.z1 - 0.6, -math.pi * 0.75, 2.6)
end

-- ---------------------------------------------------------------------------------------------
-- The servants' passage (behind the library and foyer, to the dining hall).

local function passage()
	local Pp = Rooms.PASSAGE
	part("Floor", "Block", (Pp.x0 + Pp.x1) / 2, FL0 - 0.25, 0, Pp.x1 - Pp.x0, 0.5, Pp.z1 - Pp.z0, "#4a4048", "Slate", nil, { solid = true })
	part("Ceiling", "Block", (Pp.x0 + Pp.x1) / 2, Pp.y1 + 0.3, 0, Pp.x1 - Pp.x0, 0.6, Pp.z1 - Pp.z0, "#5a5058", "Plaster", nil, { solid = true })
	-- Bare boards on the walls, peeling, a row of servants' bells on a board, candles in niches.
	for _, sx in { Pp.x0, Pp.x1 } do
		local fx = if sx == Pp.x0 then 1 else -1
		block("PassageBoard", sx + fx * 0.15, (FL0 + Pp.y1) / 2, 0, 0.3, Pp.y1 - FL0, Pp.z1 - Pp.z0, "#4a3a30", "WoodPlanks")
		for zz = Pp.z0 + 3, Pp.z1 - 3, 8 do
			block("PassageBatten", sx + fx * 0.35, (FL0 + Pp.y1) / 2, zz, 0.2, Pp.y1 - FL0, 0.6, OAK_D, "Wood", nil, { fine = true })
		end
	end
	-- The bell board, its bells marked by room.
	block("BellBoard", Pp.x1 - 0.4, FL0 + 9, 4, 0.2, 2.2, 7, OAK, "Wood")
	local rooms = { "FOYER", "LIBRARY", "DINING", "NURSERY", "MUSIC" }
	for k, n in rooms do
		local z = 1 + (k - 1) * 1.5
		ball("Bell", Pp.x1 - 0.8, FL0 + 8.6, z, 0.6, 0.6, 0.6, C.brass, "Metal", nil, { tag = if n == "NURSERY" then "bellSwing" else nil })
		sign("BellLabel", Pp.x1 - 0.55, FL0 + 9.7, z, 1.3, 0.4, -1, 0, n, C.cream, C.ink, { fine = true })
	end
	for _, zz in { -14, -2, 10 } do
		sconce(Pp.x0 + 0.3, FL0 + 7, zz, 1, 0)
	end
	-- Spy holes: a painting's back with two eye holes peeking into the foyer.
	block("SpyFrame", Pp.x1 - 0.3, FL0 + 8, -6, 0.2, 3, 2.4, OAK_D, "Wood")
	for _, dz in { -0.4, 0.4 } do
		part("SpyHole", "Cylinder", Pp.x1 - 0.42, FL0 + 8.6, -6 + dz, 0.05, 0.3, 0.3, "#ffd8a0", "Neon", nil, { t = 0.2 })
	end
	cobweb(Pp.x0 + 0.5, Pp.y1 - 0.8, Pp.z1 - 0.5, -math.pi / 4, 2.4)
	cobweb(Pp.x1 - 0.5, Pp.y1 - 0.8, Pp.z0 + 0.5, math.pi * 0.75, 2.4)
	-- A broom, a bucket.
	bar("Broom", { Pp.x0 + 0.5, FL0, 15 }, { Pp.x0 + 0.6, FL0 + 5, 15.4 }, 0.1, OAK_L, "Wood")
	part("BroomHead", "Wedge", Pp.x0 + 0.5, FL0 + 0.6, 15, 0.8, 1.2, 0.6, "#a08a5a", "Fabric")
	disc("Bucket", Pp.x0 + 1.5, FL0 + 0.6, 13, 0.6, 1.2, "#6a6a72", "Metal")
	-- The doors at both ends (the bookcase's back, and the one into the dining hall).
	door(-28, FL0, Pp.z1 - 0.05, 0, -1, 3, 8)
	door(-28, FL0, Pp.z0 + 0.05, 0, 1, 3, 8)
	move("passageIn", S.bookcase, spot(-28, FL0, 17.5, 0), "books", "Step through", "The hidden shelf", "The shelf won't budge... the poem by the fire might know why", "The servants' passage, hidden in the walls...")
	move("passageBack", spot(-28, FL0, 18.5), spot(-20, FL0, 18, -HALF_PI), nil, "Step through", "Library")
	move("diningIn", spot(-28, FL0, -18.5), spot(-20.5, FL0, -17, -HALF_PI), "books", "Open", "Dining Hall door")
	move("diningBack", spot(-22.5, FL0, -17), spot(-28, FL0, -17.5, 0), nil, "Open", "Servants' passage")
end

-- ---------------------------------------------------------------------------------------------
-- The Dining Hall.

Rooms.SEAT_AT = {} :: { [string]: { x: number, z: number, fx: number, fz: number } }
local function dining()
	local D = Rooms.DINING
	floorBoards(D, "#5a3a24", "#4a2e1c")
	local paper = "#3a2a4a"
	dress(D.x0, -13, 14, -13, 0, -1, FL0, D.y1, paper, "#5a4a2a", { { 34.5, 37.5, FL0 + 10 } })
	dress(14, D.z0, D.x0, D.z0, 0, 1, FL0, D.y1, paper, "#5a4a2a")
	dress(D.x0, D.z0, D.x0, -13, 1, 0, FL0, D.y1, paper, "#5a4a2a", { { 5, 9, FL0 + 8.6 }, { 28.5, 31.5, FL0 + 8.6 } })
	dress(14, -13, 14, D.z0, -1, 0, FL0, D.y1, paper, "#5a4a2a")
	windowsIn(D, "#4a2a4a")
	ceiling(D, D.y1, "#d8ccb0", true)
	-- The long table and its six chairs, the place cards' clues by each.
	local cz = -30
	tableAt(-5, FL0, cz, 26, 6, 3.2, OAK_D, "#e8e0cc")
	local seats = {
		head = { -19.8, cz, 1, 0 },
		foot = { 10.2, cz, -1, 0 },
		n1 = { -11, cz + 4.4, 0, -1 },
		n2 = { 1, cz + 4.4, 0, -1 },
		s1 = { -11, cz - 4.4, 0, 1 },
		s2 = { 1, cz - 4.4, 0, 1 },
	}
	for i, seat in P.SEATS do
		local s = seats[seat]
		chair(s[1], FL0, s[2], s[3], s[4], OAK_D, C.velvet)
		Rooms.SEAT_AT[seat] = { x = s[1], z = s[2], fx = s[3], fz = s[4] }
		-- The place setting: plate, cutlery, a glass, the card.
		local px, pz = s[1] + s[3] * 2.4, s[2] + s[4] * 2.4
		disc("Plate", px, FL0 + 3.27, pz, 0.8, 0.08, C.white, "SmoothPlastic")
		disc("PlateRim", px, FL0 + 3.3, pz, 0.85, 0.03, C.gold, "Metal", { fine = true })
		local ax, az = -s[4], s[3]
		block("Fork", px + ax * 1.1, FL0 + 3.27, pz + az * 1.1, 0.12 + math.abs(s[4]) * 0.6, 0.04, 0.12 + math.abs(s[3]) * 0.6, "#c8c8d0", "Metal", nil, { fine = true })
		block("Knife", px - ax * 1.1, FL0 + 3.27, pz - az * 1.1, 0.12 + math.abs(s[4]) * 0.6, 0.04, 0.12 + math.abs(s[3]) * 0.6, "#c8c8d0", "Metal", nil, { fine = true })
		disc("Goblet", px - ax * 1.2 + s[3] * 0.8, FL0 + 3.6, pz - az * 1.2 + s[4] * 0.8, 0.2, 0.7, "#c8d8e8", "Glass", { t = 0.4 })
		-- The place card (a clue, in the host's hand), folded, facing the seat.
		local cx2, cz2 = s[1] + s[3] * 1.4, s[2] + s[4] * 1.4
		sign("PlaceCard", cx2, FL0 + 3.75, cz2, 1.8, 0.9, -s[3], -s[4], P.DINNER_CLUES[i], C.paper, C.ink, { font = "hand" })
	end
	-- The six ghosts at table once they're seated (tag "ghostsSeated"), the empty chairs before.
	for _, seat in P.SEATS do
		local s = seats[seat]
		ghost(s[1] - s[3] * 0.2, FL0, s[2] - s[4] * 0.2, s[3], s[4], true, "ghostsSeated")
	end
	-- Candelabras and a centrepiece down the table, a fireplace at the head's end.
	for _, xx in { -13, -5, 3 } do
		candelabra(xx, FL0 + 3.25, cz, 0.9, 4, xx == -5)
	end
	block("Centrepiece", -9, FL0 + 3.6, cz, 1.6, 0.7, 1, C.brass, "Metal", nil, { fine = true })
	for k = 0, 4 do
		ball("Fruit", -9.5 + k * 0.25, FL0 + 4.1, cz + (k % 2) * 0.3 - 0.15, 0.5, 0.5, 0.5, if k % 2 == 0 then "#7a1a2a" else "#4a6a2a", "SmoothPlastic", nil, { fine = true })
	end
	fireplace(D.x0, FL0, cz, 1, 0, 6)
	-- The host's letter on the mantel.
	sign("HostLetter", D.x0 + 1.3, FL0 + 7.6, cz + 3.4, 2.2, 1.4, 1, 0, "Seat my guests as their cards ask. - I.G.", C.paper, C.ink, { font = "hand" })
	-- A sideboard with a page of the diary, a mirror over it, chandeliers.
	-- (Between the south windows.)
	tableAt(-10.5, FL0, D.z0 + 1.6, 6, 2.2, 3.4, OAK_D)
	block("Mirror", -10.5, FL0 + 8.5, D.z0 + 0.25, 5, 4, 0.1, "#9aa6b4", "Glass", nil, { refl = 0.4 })
	block("MirrorFrame", -10.5, FL0 + 8.5, D.z0 + 0.15, 5.8, 4.8, 0.15, C.gold, "Metal")
	-- (A crack across it: the house doesn't like being looked at.)
	part("MirrorCrack", "Block", -10.5, FL0 + 8.5, D.z0 + 0.32, 0.06, 4.4, 0.02, C.white, "SmoothPlastic", rz(0.6), { fine = true })
	for _, xx in { -14, 2 } do
		chandelier(xx, D.y1, cz, 2.2, 6, 3)
	end
	rug(-6, FL0, cz, 32, 13, "#3a1a2a", "#5a2a3a")
	-- The doors: the passage's (in its west wall), the greenhouse's, the foyer's (locked).
	door(D.x0 + 0.05, FL0, -17, 1, 0, 3, 8)
	door(D.x0 + 0.05, FL0, -40, 1, 0, 3, 8, "greenDoor")
	cobweb(13.4, D.y1 - 0.8, D.z0 + 0.6, math.pi * 0.75, 2.4)
	move("greenIn", spot(-21.5, FL0, -40), spot(-29, FL0, -40, HALF_PI), "dinner", "Open", "Greenhouse door", "Locked. Seat the guests first...", "The Greenhouse. Mind the plants: they bite.")
	move("greenBack", spot(-27.5, FL0, -40), spot(-21, FL0, -40, -HALF_PI), nil, "Open", "Dining Hall")
end

-- ---------------------------------------------------------------------------------------------
-- The Greenhouse: overgrown beds, four seeds guarded by snapping plants, the sundial.

-- The snapping plants (local): where their pot stands, which way they lunge (toward the aisle), and
-- the seed each guards.
Rooms.SNAPPERS = {
	{ x = -50, z = -29, fx = 0, fz = -1, seed = "red" },
	{ x = -50, z = -39, fx = 0, fz = 1, seed = "blue" },
	{ x = -33, z = -29, fx = 0, fz = -1, seed = "gold" },
	{ x = -42, z = -39, fx = 0, fz = 1, seed = "white" },
}
Rooms.SNAP_REACH = 4.2 -- studs from a plant's head that a lunge catches
-- The underside of the glasshouse's barrel roof at a z (local), where the ribs are.
function Rooms.glassRoofAt(z: number): number
	local GH = Mansion.PLAN.GLASSHOUSE
	local R = (GH.z1 - GH.z0) / 2
	local t = math.clamp((z - (GH.z0 + GH.z1) / 2) / R, -1, 1)
	return FL0 + 12 + math.sqrt(1 - t * t) * R * 0.6
end

local function greenhouse()
	local G = Rooms.GREENHOUSE
	part("Floor", "Block", (G.x0 + G.x1) / 2, FL0 - 0.25, (G.z0 + G.z1) / 2, G.x1 - G.x0, 0.5, G.z1 - G.z0, "#7a6a5a", "Brick", nil, { solid = true })
	-- The aisle of tiles down the middle, beds of earth either side with low brick kerbs.
	block("Aisle", (G.x0 + G.x1) / 2, FL0 + 0.02, -34, G.x1 - G.x0 - 2, 0.04, 5, "#a89078", "Slate")
	-- (The north bed leaves a way through to the kitchen door; both stop short of the bench.)
	for _, side in { { -26.5, -23, G.x0 + 1, -42.5 }, { -26.5, -23, -37.5, -28 }, { -45, -41.5, G.x0 + 1, -28 } } do
		local z0, z1, x0, x1 = side[1], side[2], side[3], side[4]
		block("BedKerb", (x0 + x1) / 2, FL0 + 0.5, (z0 + z1) / 2, x1 - x0, 1, z1 - z0, "#7a4a3a", "Brick", nil, { solid = true })
		block("BedEarth", (x0 + x1) / 2, FL0 + 1.02, (z0 + z1) / 2, x1 - x0 - 0.4, 0.06, z1 - z0 - 0.4, "#3a2a1e", "Ground")
	end
	-- Ferns, palms, vines: a jungle gone wild.
	for k = 0, 22 do
		local x = G.x0 + 2 + hash(k, 1, 6) * (-29 - G.x0 - 2)
		local z = if k % 2 == 0 then -25.5 + hash(k, 2, 6) * 1.5 else -44 + hash(k, 2, 6) * 1.5
		if k % 2 == 0 and x > -43.5 and x < -36.5 then
			x -= 7
		end
		local s = 0.8 + hash(k, 3, 6) * 0.8
		for j = 0, 4 do
			local a = j / 5 * math.pi * 2 + k
			part("Frond", "Wedge", x + math.cos(a) * s, FL0 + 1.6 + s * 0.6, z + math.sin(a) * s, 0.15, s * 1.2, s * 2.2, if j % 2 == 0 then C.leaf else C.leafDark, "Grass", mul(ry(-a + HALF_PI), rx(-0.6)), { fine = j > 2 })
		end
		ball("Bush", x, FL0 + 1.4, z, s * 1.6, s * 1.2, s * 1.6, C.leafDark, "Grass")
	end
	-- Two palms reaching the glass.
	for _, p in { { -52, -24.5 }, { -28, -43.5 } } do
		bar("PalmTrunk", { p[1], FL0 + 1, p[2] }, { p[1] + 0.8, FL0 + 12, p[2] + 0.4 }, 0.5, "#6a5a3a", "Wood")
		for j = 0, 6 do
			local a = j / 7 * math.pi * 2
			beam("PalmLeaf", { p[1] + 0.8, FL0 + 12, p[2] + 0.4 }, { p[1] + 0.8 + math.cos(a) * 5, FL0 + 10, p[2] + 0.4 + math.sin(a) * 5 }, 1.4, 0.15, C.leaf, "Grass")
		end
	end
	-- Vines hanging from the ribs.
	for k = 0, 10 do
		-- (From a rib: the ribs stand every eighth of the glasshouse's length.)
		local GH = Mansion.PLAN.GLASSHOUSE
		local x = GH.x0 + (1 + k % 7) * (GH.x1 - GH.x0) / 8
		local z = -34 + (hash(k, 9, 6) - 0.5) * 16
		local len = 3 + hash(k, 8, 6) * 5
		local top = Rooms.glassRoofAt(z) - 0.1
		bar("Vine", { x, top, z }, { x + 0.3, top - len, z + 0.2 }, 0.08, C.leafDark, "Grass", { fine = k % 2 == 1 })
		ball("VineLeaf", x + 0.3, top - len, z + 0.2, 0.6, 0.4, 0.6, C.leaf, "Grass", nil, { fine = true })
	end
	-- The snapping plants (their heads move: tag "snap:<k>"; the stems and pots stay) and the seed
	-- in a little pot behind each (tag "seed:<colour>").
	for k, sn in Rooms.SNAPPERS do
		local x, z = sn.x, sn.z
		disc("SnapPot", x, FL0 + 1.4, z, 1.4, 2.8, "#8a4a32", "Brick", { solid = true })
		disc("SnapPotRim", x, FL0 + 2.9, z, 1.55, 0.3, "#9a5a3e", "Brick")
		disc("SnapEarth", x, FL0 + 2.85, z, 1.3, 0.1, "#3a2a1e", "Ground")
		bar("SnapStem", { x, FL0 + 2.8, z }, { x + sn.fx * 0.1, FL0 + 6.6, z + sn.fz * 0.1 }, 0.3, "#3a6a2a", "Grass")
		for j = 0, 3 do
			local a = j / 4 * math.pi * 2
			part("SnapLeaf", "Wedge", x + math.cos(a) * 1.1, FL0 + 3.4, z + math.sin(a) * 1.1, 0.12, 0.9, 1.8, C.leaf, "Grass", mul(ry(-a + HALF_PI), rx(-0.9)), { fine = j > 1 })
		end
		-- The head: a trap of two lobes hinged at the back, open toward the aisle (green out, red
		-- inside, a fringe of white spines round each rim that the other's spines close between).
		local tag = `snap:{k}`
		local fx, fz = sn.fx, sn.fz
		local ax, az = along(fx, fz)
		local hx, hy, hz = x + fx * 0.2, FL0 + 7, z + fz * 0.2
		for _, sign in { 1, -1 } do
			local th = 0.42 * sign
			local c, sn2 = math.cos(th), math.sin(th)
			-- (The lobe's own axes: forward tipped up or down, its up square to that, across it.)
			local Fx, Fy, Fz = fx * c, sn2, fz * c
			local Ux, Uy, Uz = -fx * sn2, c, -fz * sn2
			local Bx, By, Bz = -Fx, -Fy, -Fz
			local Rx, Ry, Rz = Uy * Bz - Uz * By, Uz * Bx - Ux * Bz, Ux * By - Uy * Bx
			local rot = { Rx, Ux, Bx, Ry, Uy, By, Rz, Uz, Bz }
			local cx, cy, cz = hx + Fx * 1.05, hy + Fy * 1.05 + sign * 0.15, hz + Fz * 1.05
			part("SnapJaw", "Ball", cx, cy, cz, 2.5, 0.7, 2.6, "#4a8a2a", "Grass", rot, { tag = tag })
			part("SnapJawBlush", "Ball", cx - Ux * sign * 0.06, cy - Uy * sign * 0.06, cz - Uz * sign * 0.06, 2.3, 0.62, 2.4, "#7a9a2a", "Grass", rot, { tag = tag, fine = true })
			part("SnapMouth", "Ball", cx - Ux * sign * 0.2, cy - Uy * sign * 0.2, cz - Uz * sign * 0.2, 2.1, 0.4, 2.2, "#a8202a", "SmoothPlastic", rot, { tag = tag })
			for t = -3, 3 do
				local phi = t / 3 * 1.35
				local ox, oz = math.sin(phi) * 1.2, math.cos(phi) * 1.25
				local px, py, pz = cx + ax * ox + Fx * oz, cy + Fy * oz, cz + az * ox + Fz * oz
				local dx, dy, dz = ax * math.sin(phi) + Fx * math.cos(phi), Fy * math.cos(phi), az * math.sin(phi) + Fz * math.cos(phi)
				local ex, ey, ez = px + dx * 0.3 - Ux * sign * 0.6, py + dy * 0.3 - Uy * sign * 0.6, pz + dz * 0.3 - Uz * sign * 0.6
				bar("SnapTooth", { px, py, pz }, { ex, ey, ez }, 0.09, "#f0ecd8", "SmoothPlastic", { tag = tag, fine = math.abs(t) == 3 })
			end
		end
		-- A collar where the trap meets its stalk.
		ball("SnapCollar", hx - fx * 0.1, hy, hz - fz * 0.1, 0.8, 0.9, 0.8, "#3a6a2a", "Grass", nil, { tag = tag })
		-- The seed's pot, tucked behind the plant against the glass.
		local px, pz = x - sn.fx * 2.6, z - sn.fz * 2.6
		disc("SeedPot", px, FL0 + 1.5, pz, 0.55, 1, "#9a5a3e", "Brick")
		disc("SeedEarth", px, FL0 + 2.02, pz, 0.48, 0.05, "#3a2a1e", "Ground")
		ball("Seed", px, FL0 + 2.4, pz, 0.6, 0.75, 0.6, P.SEED_COLOURS[sn.seed], "Neon", nil, { tag = `seed:{sn.seed}`, t = 0.1, light = { range = 6, brightness = 0.5, colour = P.SEED_COLOURS[sn.seed] } })
		local wx, wy, wz = Mansion.W(px, FL0, pz)
		Rooms.SEED_AT[sn.seed] = { x = wx, y = wy, z = wz }
	end
	-- The sundial in the middle of the aisle: a stone pillar, a bronze dial with four empty
	-- planting cups at its compass points (each shows its seed once planted: tag "dial:<dir>").
	local sx, sz = -40, -34
	disc("SundialBase", sx, FL0 + 0.3, sz, 2, 0.6, C.stoneLight, "Limestone", { solid = true })
	disc("SundialPillar", sx, FL0 + 2, sz, 0.9, 3, C.stoneLight, "Limestone", { solid = true })
	disc("SundialDial", sx, FL0 + 3.65, sz, 1.8, 0.3, "#8a6a3a", "Metal")
	part("Gnomon", "Wedge", sx, FL0 + 4.3, sz - 0.4, 0.15, 1.0, 1.4, "#8a6a3a", "Metal", ry(math.pi))
	local dirs: { [string]: { number } } = { north = { 0, 1 }, east = { 1, 0 }, south = { 0, -1 }, west = { -1, 0 } }
	local letters = { north = "N", east = "E", south = "S", west = "W" }
	for d, v in dirs do
		local cx, cz = sx + v[1] * 1.4, sz + v[2] * 1.4
		disc("DialCup", cx, FL0 + 3.9, cz, 0.3, 0.2, "#6a4a2a", "Metal")
		for _, col in P.SEEDS do
			ball("DialSeed", cx, FL0 + 4.15, cz, 0.4, 0.45, 0.4, P.SEED_COLOURS[col], "Neon", nil, { tag = `dial:{d}:{col}`, t = 0.1 })
		end
		sign("DialLetter", sx + v[1] * 2.15, FL0 + 3.65, sz + v[2] * 2.15, 0.5, 0.3, v[1], v[2], letters[d], "#8a6a3a", C.cream, { m = "Metal" })
	end
	-- The flowers that bloom once the seeds are planted (tag "bloom").
	for k = 0, 11 do
		local a = k / 12 * math.pi * 2
		local bx, bz = sx + math.cos(a) * 2.6, sz + math.sin(a) * 2.6
		bar("BloomStem", { bx, FL0, bz }, { bx, FL0 + 1.4, bz }, 0.06, C.leaf, "Grass", { tag = "bloom" })
		ball("Bloom", bx, FL0 + 1.5, bz, 0.6, 0.4, 0.6, P.SEED_COLOURS[P.SEEDS[k % 4 + 1]], "Neon", nil, { tag = "bloom", t = 0.2 })
	end
	-- The potting bench with the gardener's note and a page of the diary.
	block("Bench", -26.6, FL0 + 2.6, -29.5, 1.6, 0.3, 6, "#6a5a3a", "Wood", nil, { solid = true })
	for _, bz in { -32.1, -26.9 } do
		block("BenchLeg", -26.6, FL0 + 1.3, bz, 1.4, 2.6, 0.3, "#6a5a3a", "Wood")
	end
	block("BenchShelf", -26.6, FL0 + 0.8, -29.5, 1.4, 0.2, 5.4, "#6a5a3a", "Wood", nil, { fine = true })
	sign("GardenNote", -26.3, FL0 + 3.75, -30.4, 2.6, 1.6, -1, 0, P.GARDEN_NOTE, C.paper, C.ink, { font = "hand" })
	disc("Watercan", -26.6, FL0 + 3.3, -32, 0.5, 1, "#5a7a6a", "Metal")
	for k = 0, 2 do
		disc("EmptyPot", -26.6, FL0 + 1.25, -31.4 + k * 1.6, 0.45, 0.7, "#9a5a3e", "Brick", { fine = k > 0 })
	end
	-- The doors: back into the dining hall, on into the kitchen (locked till the seeds are in).
	door(G.x1 - 0.05, FL0, -40, -1, 0, 3, 8)
	door(-40, FL0, G.z1 - 0.05, 0, -1, 3, 8, "kitchenDoor")
	move("kitchenIn", spot(-40, FL0, -24.5), spot(-40, FL0, -12.5, math.pi), "seeds", "Open", "Kitchen door", "Locked. The sundial wants its seeds first...", "The Kitchen. Something stirs in the cellar below...")
	move("kitchenBack", spot(-40, FL0, -14), spot(-40, FL0, -26, 0), nil, "Open", "Greenhouse")
end

-- ---------------------------------------------------------------------------------------------
-- The Kitchen.

local function kitchen()
	local K = Rooms.KITCHEN
	part("Floor", "Block", (K.x0 + K.x1) / 2, FL0 - 0.25, (K.z0 + K.z1) / 2, K.x1 - K.x0, 0.5, K.z1 - K.z0, "#8a6a5a", "Slate", nil, { solid = true })
	for i = 0, 7 do
		for j = 0, 12 do
			if (i + j) % 2 == 0 then
				block("FloorTile", K.x0 + 1 + i * 2.1, FL0 + 0.01, K.z0 + 1 + j * 2, 2, 0.02, 1.95, "#6a4a3a", "Slate", nil, { fine = true })
			end
		end
	end
	-- Whitewashed walls with a tiled splashback, beams overhead.
	for _, w in { { K.x0, K.z0, K.x0, K.z1, 1, 0 }, { K.x0, K.z1, K.x1, K.z1, 0, -1 }, { K.x1, K.z1, K.x1, K.z0, -1, 0 }, { K.x1, K.z0, K.x0, K.z0, 0, 1 } } do
		local x0, z0, x1, z1, fx, fz = w[1], w[2], w[3], w[4], w[5], w[6]
		local len = math.sqrt((x1 - x0) ^ 2 + (z1 - z0) ^ 2)
		part("KitchenWall", "Block", (x0 + x1) / 2 + fx * 0.1, (FL0 + FL1) / 2, (z0 + z1) / 2 + fz * 0.1, len, FL1 - FL0, 0.2, "#d8d0bc", "Plaster", ry(facing(fx, fz)))
		part("Splashback", "Block", (x0 + x1) / 2 + fx * 0.22, FL0 + 4.5, (z0 + z1) / 2 + fz * 0.22, len, 3, 0.06, "#e8e8e0", "Marble", ry(facing(fx, fz)), { fine = true })
	end
	windowsIn(K, "#6a8a6a")
	ceiling(K, FL1, "#c8c0ac", true)
	-- The range: a great black iron stove in the chimney breast (west wall), pots on it.
	local rx0 = K.x0 + 1.6
	block("Range", rx0, FL0 + 2, -2, 3, 4, 7, C.iron, "Metal", nil, { solid = true })
	block("RangeTop", rx0 + 0.2, FL0 + 4.1, -2, 3.2, 0.2, 7.2, "#3a3a42", "Metal")
	for _, dz in { -2, 2 } do
		block("OvenDoor", rx0 + 1.52, FL0 + 1.8, -2 + dz, 0.1, 2, 2.4, "#2a2a32", "Metal")
		bar("OvenHandle", { rx0 + 1.7, FL0 + 2.9, -2 + dz - 0.8 }, { rx0 + 1.7, FL0 + 2.9, -2 + dz + 0.8 }, 0.08, C.brass, "Metal", { fine = true })
	end
	block("ChimneyHood", rx0 + 0.3, FL0 + 9, -2, 3.4, 6, 8, "#c8c0ac", "Plaster")
	block("HoodShelf", rx0 + 2.1, FL0 + 6.2, -2, 0.8, 0.3, 8.4, OAK, "Wood")
	for k = 0, 3 do
		local z = -5 + k * 2
		disc("Pot", rx0 + 0.4, FL0 + 4.8, z, 0.7 - k * 0.08, 1.2, "#b06a3a", "Metal")
		disc("PotLid", rx0 + 0.4, FL0 + 5.45, z, 0.72 - k * 0.08, 0.1, "#c07a4a", "Metal", { fine = true })
	end
	-- Copper pans on hooks, herbs drying from a beam.
	for k = 0, 5 do
		local z = K.z0 + 3 + k * 2.2
		bar("PanHook", { K.x1 - 0.4, FL0 + 9.2, z }, { K.x1 - 0.4, FL0 + 8.4, z }, 0.05, C.iron, "Metal", { fine = true })
		part("Pan", "Cylinder", K.x1 - 0.5, FL0 + 7.4, z, 0.15, 1.6 - k * 0.1, 1.6 - k * 0.1, "#b06a3a", "Metal", nil, nil)
		bar("PanHandle", { K.x1 - 0.5, FL0 + 8.2, z }, { K.x1 - 0.5, FL0 + 9.0, z }, 0.08, "#8a4a2a", "Metal", { fine = true })
	end
	-- (Bunches of herbs drying from a rail on two iron hangers off the ceiling.)
	block("HerbRail", K.x0 + 9.6, FL1 - 0.95, -6, 13.6, 0.18, 0.18, C.iron, "Metal")
	for _, hx in { K.x0 + 3.2, K.x0 + 16 } do
		bar("HerbHanger", { hx, FL1, -6 }, { hx, FL1 - 1, -6 }, 0.06, C.iron, "Metal")
	end
	for k = 0, 7 do
		local x = K.x0 + 4 + k * 1.6
		bar("Herb", { x, FL1 - 1, -6 }, { x, FL1 - 2.6, -6 }, 0.04, "#7a6a3a", "Grass", { fine = true })
		ball("HerbBunch", x, FL1 - 2.8, -6, 0.6, 0.9, 0.6, if k % 2 == 0 then "#6f8a3e" else "#9a8a52", "Grass")
		-- (Sprigs fanning out of each bunch.)
		for j = -1, 1 do
			bar("HerbSprig", { x, FL1 - 2.6, -6 }, { x + j * 0.35, FL1 - 3.5, -6 + (j == 0 and 0.25 or 0) }, 0.07, if k % 2 == 0 then "#5e7a34" else "#8a7a44", "Grass", { fine = j ~= 0 })
		end
	end
	-- The big scrubbed table with a page of the diary, stools, a dresser of plates, a sink.
	tableAt(-40, FL0, 0, 8, 3.6, 3.2, "#b8a080")
	for _, dz in { -2.6, 2.6 } do
		for _, dx in { -2.5, 2.5 } do
			disc("Stool", -40 + dx, FL0 + 1.1, dz, 0.7, 0.2, OAK, "Wood")
			for k = 0, 2 do
				local a = k / 3 * math.pi * 2
				bar("StoolLeg", { -40 + dx + math.cos(a) * 0.5, FL0, dz + math.sin(a) * 0.5 }, { -40 + dx + math.cos(a) * 0.3, FL0 + 1, dz + math.sin(a) * 0.3 }, 0.08, OAK, "Wood", { fine = true })
			end
		end
	end
	block("Bread", -41.5, FL0 + 3.5, 0.5, 1.2, 0.6, 0.8, "#c8904a", "SmoothPlastic", nil, { fine = true })
	block("Cleaver", -38.5, FL0 + 3.24, -0.8, 1.2, 0.05, 0.5, "#a8a8b0", "Metal", nil, { fine = true })
	-- The dresser on the north wall (east of its window).
	local drx = -35.4
	block("Dresser", drx, FL0 + 1.8, K.z1 - 1, 6, 3.6, 2, OAK, "Wood", nil, { solid = true })
	block("DresserTop", drx, FL0 + 6.5, K.z1 - 0.4, 6, 5.8, 0.6, OAK, "Wood")
	for row = 0, 2 do
		block("DresserShelf", drx, FL0 + 4.6 + row * 1.8, K.z1 - 0.8, 6, 0.15, 0.9, OAK, "Wood")
		for k = 0, 4 do
			part("Plate", "Cylinder", drx - 2.3 + k * 1.15, FL0 + 5.3 + row * 1.8, K.z1 - 0.76, 0.1, 1.05, 1.05, if row == 1 then "#3a5a8a" else C.white, "SmoothPlastic", ry(HALF_PI), { fine = k % 2 == 1 })
		end
	end
	-- The sink against the east wall.
	block("Sink", K.x1 - 1.2, FL0 + 2.6, 4, 2.2, 1.2, 4, "#e8e8e0", "Marble", nil, { solid = true })
	block("SinkStand", K.x1 - 1.2, FL0 + 1, 4, 2, 2, 3.6, OAK_D, "Wood")
	bar("Pump", { K.x1 - 0.5, FL0 + 3.2, 4 }, { K.x1 - 0.5, FL0 + 5, 4 }, 0.2, C.iron, "Metal")
	beam("PumpHandle", { K.x1 - 0.5, FL0 + 5, 4 }, { K.x1 - 1.6, FL0 + 5.8, 4 }, 0.15, 0.15, C.iron, "Metal")
	-- (A cast-iron hand pump: its foot, cap, spout over the basin, a wooden grip on the handle.)
	disc("PumpFoot", K.x1 - 0.5, FL0 + 3.3, 4, 0.4, 0.2, C.iron, "Metal")
	ball("PumpCap", K.x1 - 0.5, FL0 + 5.05, 4, 0.36, 0.3, 0.36, C.iron, "Metal")
	bar("PumpSpout", { K.x1 - 0.5, FL0 + 4.3, 4 }, { K.x1 - 1.35, FL0 + 4.05, 4 }, 0.11, C.iron, "Metal")
	ball("PumpGrip", K.x1 - 1.6, FL0 + 5.8, 4, 0.26, 0.26, 0.5, OAK_D, "Wood")
	-- Barrels, sacks of flour.
	for k, p in ipairs({ { -47.5, -13 }, { -45.4, -13.6 }, { -47.6, -10.8 } }) do
		disc("Barrel", p[1], FL0 + 1.6, p[2], 1, 3.2, OAK, "Wood")
		for _, hy in { 0.5, 2.7 } do
			disc("BarrelHoop", p[1], FL0 + hy, p[2], 1.05, 0.2, C.iron, "Metal", { fine = k > 1 })
		end
	end
	ball("Sack", -34, FL0 + 1, -13, 1.8, 2, 1.6, "#c8b890", "Fabric")
	ball("Sack", -35.5, FL0 + 0.9, -13.4, 1.6, 1.8, 1.4, "#c8b890", "Fabric", nil, { fine = true })
	-- The cellar door: a trapdoor in the floor with stone steps going down into the dark.
	local tx, tz = -43, -8
	block("TrapFrame", tx, FL0 + 0.05, tz, 4.4, 0.1, 4.4, OAK_D, "Wood")
	block("TrapHole", tx, FL0 + 0.06, tz, 3.6, 0.04, 3.6, "#08070a", "SmoothPlastic")
	block("TrapLid", tx + 1.8, FL0 + 1.8, tz, 0.3, 3.6, 3.6, OAK, "Wood", nil, nil)
	bar("TrapRing", { tx + 2.0, FL0 + 2.6, tz - 0.4 }, { tx + 2.0, FL0 + 2.6, tz + 0.4 }, 0.08, C.iron, "Metal", { fine = true })
	for k = 1, 3 do
		block("CellarStep", tx, FL0 - k * 0.6, tz - 1.4 + k * 0.9, 3.4, 0.3, 0.9, C.stoneDark, "Slate")
	end
	move("cellarIn", spot(tx, FL0, tz - 2.6), spot(-36, DEEP, -28, math.pi), "seeds", "Climb down", "Wine Cellar", nil, "The Wine Cellar. Dark... and something is down here with you.")
	cobweb(K.x0 + 0.5, FL1 - 0.8, K.z1 - 0.5, -math.pi / 4, 2.4)
end

-- ---------------------------------------------------------------------------------------------
-- The Music Room (over the dining hall).

Rooms.SHEET_SPOTS = {} :: { { number } }
local function music()
	local M = Rooms.MUSIC
	part("Floor", "Block", (M.x0 + M.x1) / 2, FL1 - 0.25, (M.z0 + M.z1) / 2, M.x1 - M.x0, 0.5, M.z1 - M.z0, "#6a4a2e", "WoodPlanks", nil, { solid = true })
	-- Parquet squares.
	for i = 0, 8 do
		for j = 0, 7 do
			if (i + j) % 2 == 0 then
				block("Parquet", M.x0 + 2.1 + i * 4.2, FL1 + 0.01, M.z0 + 2.1 + j * 4.25, 4.1, 0.02, 4.15, "#7a5a3a", "WoodPlanks", nil, { fine = true })
			end
		end
	end
	local paper, stripe = "#2a3a5a", "#7a6a3a"
	dress(M.x0, -13, 14, -13, 0, -1, FL1, EAVE, paper, stripe, { { 3, 7, FL1 + 9 } })
	dress(14, M.z0, M.x0, M.z0, 0, 1, FL1, EAVE, paper, stripe)
	dress(M.x0, M.z0, M.x0, -13, 1, 0, FL1, EAVE, paper, stripe)
	dress(14, -13, 14, M.z0, -1, 0, FL1, EAVE, paper, stripe)
	windowsIn(M, "#3a4a6a")
	ceiling(M, EAVE, "#e0d8c4", false)
	-- A painted ceiling medallion and two chandeliers.
	part("CeilingRose", "Cylinder", -5, EAVE - 0.05, -30, 0.1, 9, 9, "#c8b894", "Plaster", rz(HALF_PI))
	for _, zz in { -38, -22 } do
		chandelier(-5, EAVE, zz, 2.6, 8, 5)
	end
	-- The organ on the north wall (it has no windows): a console with keys and stops, pipes up the
	-- wall to the ceiling. (Laid out by distance out from the wall and offset along it.)
	local ocx = -7
	local function oblock(n: string, d: number, y: number, a: number, dw: number, h: number, aw: number, c: string, m: string, extra: { [string]: any }?)
		block(n, ocx + a, y, M.z1 - d, aw, h, dw, c, m, nil, extra)
	end
	oblock("OrganCase", 1.6, FL1 + 2.6, 0, 3.2, 5.2, 9, OAK_D, "Wood", { solid = true })
	oblock("OrganKeys", 3.6, FL1 + 3.4, 0, 1.4, 0.3, 6, C.white, "SmoothPlastic")
	for k = 0, 13 do
		oblock("OrganBlack", 3.75, FL1 + 3.62, -2.8 + k * 0.42, 0.7, 0.15, 0.2, C.black, "SmoothPlastic", { fine = true })
	end
	oblock("OrganKeys", 3.4, FL1 + 3.9, 0, 1.1, 0.25, 6, C.white, "SmoothPlastic", { fine = true })
	oblock("OrganMusicDesk", 3.15, FL1 + 5, 0, 0.2, 1.4, 3, OAK, "Wood")
	for k = 0, 7 do
		disc("OrganStop", ocx - 3 + k * 0.85, FL1 + 4.6 + (k % 2) * 0.5, M.z1 - 3.25, 0.18, 0.4, C.cream, "SmoothPlastic", { fine = true })
	end
	oblock("OrganPedals", 4.6, FL1 + 0.15, 0, 2, 0.3, 6, OAK_D, "Wood")
	oblock("OrganBench", 5.6, FL1 + 1.4, 0, 1.6, 0.4, 5, OAK, "Wood")
	for _, dz in { -2, 2 } do
		oblock("OrganBenchLeg", 5.6, FL1 + 0.6, dz, 1.4, 1.2, 0.3, OAK, "Wood")
	end
	-- Pipes: tall to short to tall, a fan of gilt and tin.
	for k = -7, 7 do
		local h = 8 + math.abs(k) * 0.55
		disc("OrganPipe", ocx + k * 0.85, FL1 + 5.2 + h / 2, M.z1 - 0.9, 0.36, h, if k % 3 == 0 then C.gold else "#b8b8c0", "Metal")
		oblock("OrganMouth", 1.28, FL1 + 6.2, k * 0.85, 0.05, 0.5, 0.35, C.black, "SmoothPlastic", { fine = true })
	end
	oblock("OrganCrown", 1.2, FL1 + 18.8, 0, 1.6, 1, 13.4, OAK_D, "Wood")
	for _, a in { -6.2, 6.2 } do
		oblock("OrganTower", 1.2, FL1 + 12, a, 1.8, 13.6, 0.9, OAK_D, "Wood")
		oblock("OrganFinial", 1.2, FL1 + 19.6, a, 0.7, 0.8, 0.7, C.gold, "Metal", { fine = true })
	end
	-- The music box on a little table (its lid open, a dancer on top, the symbols round its drum).
	local mbx, mbz = 4, -19
	tableAt(mbx, FL1, mbz, 3, 2.2, 2.8, OAK_D)
	block("MusicBox", mbx, FL1 + 3.3, mbz, 1.8, 0.9, 1.2, "#5a2a3a", "Wood")
	block("MusicBoxLid", mbx, FL1 + 4.2, mbz + 0.55, 1.8, 0.9, 0.1, "#5a2a3a", "Wood", nil, nil)
	block("MusicBoxMirror", mbx, FL1 + 4.2, mbz + 0.5, 1.5, 0.7, 0.03, "#c8d0d8", "Glass", nil, { refl = 0.3, fine = true })
	disc("MusicDancerBase", mbx, FL1 + 3.8, mbz - 0.1, 0.25, 0.1, C.gold, "Metal")
	ball("MusicDancer", mbx, FL1 + 4.3, mbz - 0.1, 0.35, 0.8, 0.35, "#f0d8e0", "SmoothPlastic", nil, { tag = "dancer" })
	ball("MusicDancerSkirt", mbx, FL1 + 4.1, mbz - 0.1, 0.7, 0.25, 0.7, "#e8a8c0", "SmoothPlastic", nil, { tag = "dancer" })
	-- The symbols on its front (each lights as the tune plays: tag "box:<symbol>").
	for k, sym in P.SYMBOLS do
		local x = mbx - 0.79 + (k - 1) * 0.225
		part("BoxSymbol", "Block", x, FL1 + 3.3, mbz - 0.62, 0.2, 0.2, 0.04, "#2a1a24", "SmoothPlastic", nil, { text = P.SYMBOL_ICONS[sym], textFace = "Front", tc = C.cream })
		part("BoxLamp", "Block", x, FL1 + 3.3, mbz - 0.6, 0.22, 0.22, 0.03, C.gold, "Neon", nil, { tag = `box:{sym}`, t = 0.3 })
	end
	-- The grand piano, a harp, music stands, chairs in a little circle as if for a recital.
	local px, pz = 2, -38
	block("PianoBody", px, FL1 + 3.4, pz, 4.4, 1.2, 6.4, C.black, "SmoothPlastic", nil, { solid = true })
	ball("PianoCurve", px, FL1 + 3.4, pz + 2.2, 4.4, 1.2, 4, C.black, "SmoothPlastic")
	part("PianoLid", "Block", px - 1, FL1 + 5.6, pz + 0.6, 0.2, 4.6, 6, C.black, "SmoothPlastic", rz(0.55), { refl = 0.1 })
	part("PianoProp", "Block", px + 0.4, FL1 + 4.8, pz + 0.6, 0.12, 2.2, 0.12, C.black, "SmoothPlastic", rz(0.4), { fine = true })
	block("PianoKeys", px, FL1 + 3.3, pz - 3.4, 4, 0.25, 0.9, C.white, "SmoothPlastic")
	for k = 0, 11 do
		block("PianoBlack", px - 1.8 + k * 0.33, FL1 + 3.48, pz - 3.2, 0.15, 0.12, 0.5, C.black, "SmoothPlastic", nil, { fine = true })
	end
	for _, l in { { -1.8, -2.6 }, { 1.8, -2.6 }, { 0, 3.4 } } do
		leg(px + l[1], FL1, pz + l[2], 2.8, 0.5, C.black)
	end
	block("PianoStool", px, FL1 + 1.4, pz - 5, 2, 0.5, 1.2, C.black, "SmoothPlastic")
	for _, l in { { -0.8, -0.4 }, { 0.8, -0.4 }, { -0.8, 0.4 }, { 0.8, 0.4 } } do
		leg(px + l[1], FL1, pz - 5 + l[2], 1.15, 0.2, C.black)
	end
	-- The harp.
	local hx, hz = -19, -43
	bar("HarpPillar", { hx, FL1, hz }, { hx, FL1 + 6.5, hz }, 0.25, C.gold, "Metal")
	beam("HarpNeck", { hx, FL1 + 6.5, hz }, { hx + 3, FL1 + 5.4, hz }, 0.4, 0.5, C.gold, "Metal")
	beam("HarpBody", { hx + 3, FL1 + 5.4, hz }, { hx + 0.4, FL1 + 0.4, hz }, 0.9, 0.6, OAK, "Wood")
	for k = 1, 9 do
		local t = k / 10
		bar("HarpString", { hx + t * 3, FL1 + 6.4 - t * 1.0, hz }, { hx + 0.4 + t * 2.6, FL1 + 0.4 + (1 - t) * 0.1 + t * 5, hz }, 0.02, "#e8e0c8", "SmoothPlastic", { fine = true })
	end
	block("HarpBase", hx + 0.4, FL1 + 0.25, hz, 1.6, 0.5, 1.2, C.gold, "Metal")
	-- Chairs about.
	chair(-6, FL1, -24, 0, -1, OAK_D, "#2a3a5a")
	chair(-10, FL1, -26, 0.7, -0.7, OAK_D, "#2a3a5a")
	chair(8, FL1, -28, -1, 0, OAK_D, "#2a3a5a")
	for _, ms in { { -4, -34 }, { 6, -32 } } do
		bar("StandPole", { ms[1], FL1, ms[2] }, { ms[1], FL1 + 4.38, ms[2] }, 0.06, C.black, "Metal")
		part("StandBoard", "Block", ms[1], FL1 + 4.4, ms[2], 1.6, 1.2, 0.08, C.black, "Metal", rx(-0.4))
		-- (A lip to hold the music, and a page of it, yellowed.)
		part("StandLip", "Block", ms[1], FL1 + 3.86, ms[2] + 0.28, 1.6, 0.1, 0.2, C.black, "Metal", rx(-0.4), { fine = true })
		part("StandSheet", "Block", ms[1], FL1 + 4.44, ms[2] + 0.05, 1.1, 0.95, 0.02, "#e8dcc0", "SmoothPlastic", rx(-0.4))
		for k = 0, 2 do
			local a = k / 3 * math.pi * 2
			bar("StandFoot", { ms[1], FL1 + 0.6, ms[2] }, { ms[1] + math.cos(a) * 0.8, FL1, ms[2] + math.sin(a) * 0.8 }, 0.05, C.black, "Metal", { fine = true })
		end
	end
	-- The four torn pieces of the sheet music (each tells two symbols' keys).
	local spots = { { px + 1.6, FL1 + 3.95, pz - 1.5 }, { hx + 1.2, FL1 + 0.55, hz - 0.8 }, { 8, FL1 + 2.7, -28 }, { -4, FL1 + 4.5, -34 + 0.1 } }
	for k, sp in spots do
		local pair = P.SHEET_PIECES[k]
		local text = `{P.SYMBOL_ICONS[pair[1]]} = {P.NOTE_NAMES[P.SHEET[pair[1]]]}\n{P.SYMBOL_ICONS[pair[2]]} = {P.NOTE_NAMES[P.SHEET[pair[2]]]}`
		part("SheetPiece", "Block", sp[1], sp[2], sp[3], 1.4, 0.05, 1.1, C.paper, "SmoothPlastic", ry(0.3 * k), { text = text, textFace = "Top", tc = C.ink, font = "hand" })
		local wx, wy, wz = Mansion.W(sp[1], sp[2], sp[3])
		table.insert(Rooms.SHEET_AT, { x = wx, y = wy, z = wz })
	end
	-- Rose's portrait over the fireplace on the south wall, and sofas.
	fireplace(-10.5, FL1, M.z0, 0, 1, 5, true)
	portrait(-10.5, FL1 + 11.8, M.z0 + 0.12, 0, 1, SITTERS.rose, "LITTLE ROSE\nShe knew every tune by heart", nil)
	rug(-5, FL1, -30, 22, 14, "#2a2a4a", "#3a4a6a")
	-- The door to the nursery (south wall), the gallery's doorway (north wall, an open frame).
	door(0.5, FL1, M.z0 + 0.05, 0, 1, 3, 8, "nurseryDoor")
	move("nurseryIn", spot(0.5, FL1, -45.5), spot(0.5, FL1, -51, math.pi), "organ", "Open", "Nursery door", "Locked tight. Somewhere a music box is waiting to be played...", "The Nursery. Little Rose's room, kept just as it was.")
	move("nurseryBack", spot(0.5, FL1, -50.5), spot(0.5, FL1, -45, 0), nil, "Open", "Music Room")
	sheeted(10, FL1, -44, 4, 3, 2.4, 0)
	cobweb(13.4, EAVE - 1, -13.6, -math.pi * 0.75, 2.6)
end

-- ---------------------------------------------------------------------------------------------
-- The Nursery (the square tower, first floor).

local function nursery()
	local N = Rooms.NURSERY
	part("Floor", "Block", (N.x0 + N.x1) / 2, FL1 - 0.25, (N.z0 + N.z1) / 2, N.x1 - N.x0, 0.5, N.z1 - N.z0, "#8a6a4a", "WoodPlanks", nil, { solid = true })
	local paper, stripe = "#c8a8b8", "#e8d8e0"
	dress(N.x0, N.z1, N.x1, N.z1, 0, -1, FL1, EAVE, paper, stripe)
	dress(N.x1, N.z1, N.x1, N.z0, -1, 0, FL1, EAVE, paper, stripe)
	dress(N.x1, N.z0, N.x0, N.z0, 0, 1, FL1, EAVE, paper, stripe)
	dress(N.x0, N.z0, N.x0, N.z1, 1, 0, FL1, EAVE, paper, stripe)
	windowsIn(N, "#e8c8d8")
	-- The door back to the Music Room (this side of it).
	door(0.5, FL1, N.z1 - 0.05, 0, -1, 3, 8)
	ceiling(N, EAVE, "#f0e8e0", false)
	-- Painted stars on the ceiling.
	for k = 0, 14 do
		local x, z = N.x0 + 2 + hash(k, 1, 11) * 14, N.z0 + 2 + hash(k, 2, 11) * 14
		part("CeilingStar", "Block", x, EAVE - 0.03, z, 0.5, 0.04, 0.5, C.gold, "Neon", ry(k), { t = 0.3, fine = true })
	end
	-- The cradle, rocking (tag "cradle").
	local cx, cz = -0.5, -56.5
	for _, dz in { -1.4, 1.4 } do
		part("Rocker", "Cylinder", cx, FL1 + 0.3, cz + dz, 0.25, 3, 3, OAK_L, "Wood", nil, { tag = "cradle" })
	end
	block("Cradle", cx, FL1 + 2, cz, 2.6, 1.4, 3.8, "#f0e8d8", "Wood", nil, { tag = "cradle" })
	block("CradleBlanket", cx, FL1 + 2.75, cz, 2.2, 0.2, 3.2, "#e8b8c8", "Fabric", nil, { tag = "cradle" })
	block("CradleHood", cx, FL1 + 3.6, cz - 1.5, 2.6, 2, 0.8, "#f0e8d8", "Wood", nil, { tag = "cradle" })
	-- The rocking horse, the dollhouse, toy soldiers, building blocks, a jack-in-the-box.
	local rhx, rhz = 10, -55
	for _, dx in { -0.7, 0.7 } do
		part("HorseRocker", "Cylinder", rhx + dx, FL1 + 0.4, rhz, 0.2, 4.4, 4.4, "#8a2a2a", "Wood", ry(HALF_PI), { tag = "horse" })
	end
	ball("HorseBody", rhx, FL1 + 2.8, rhz, 1.4, 1.4, 3, C.white, "SmoothPlastic", nil, { tag = "horse" })
	ball("HorseHead", rhx, FL1 + 4.2, rhz - 1.6, 0.9, 1.6, 1.1, C.white, "SmoothPlastic", nil, { tag = "horse" })
	block("HorseMane", rhx, FL1 + 4.4, rhz - 1.1, 0.3, 1.4, 0.8, "#3a2a1a", "Fabric", nil, { tag = "horse" })
	block("HorseSaddle", rhx, FL1 + 3.45, rhz, 1.5, 0.2, 1.2, C.red, "Fabric", nil, { tag = "horse" })
	for _, l in { { -0.5, -1 }, { 0.5, -1 }, { -0.5, 1 }, { 0.5, 1 } } do
		block("HorseLeg", rhx + l[1], FL1 + 1.5, rhz + l[2], 0.3, 1.8, 0.3, C.white, "SmoothPlastic", nil, { tag = "horse" })
	end
	-- The dollhouse: a little Grimsworth Manor of its own.
	local dhx, dhz = 12.5, -51.8
	block("DollhouseBase", dhx, FL1 + 1.2, dhz, 2.6, 2.4, 5, OAK, "Wood", nil, { solid = true })
	block("Dollhouse", dhx, FL1 + 3.6, dhz, 2.4, 2.4, 4.6, C.stone, "Brick")
	wedge("DollhouseRoof", dhx + 0.6, FL1 + 5.4, dhz, 4.8, 1.2, 1.2, C.slate, "Slate", -HALF_PI)
	wedge("DollhouseRoof", dhx - 0.6, FL1 + 5.4, dhz, 4.8, 1.2, 1.2, C.slate, "Slate", HALF_PI)
	for k = 0, 3 do
		block("DollWindow", dhx - 1.22, FL1 + 3 + (k % 2) * 1.2, dhz - 1.4 + (k // 2) * 2.8, 0.04, 0.6, 0.5, C.glassLit, "Neon", nil, { t = 0.2 })
	end
	block("DollTower", dhx - 0.4, FL1 + 5, dhz + 2.6, 1, 2.6, 1, C.stone, "Brick")
	-- Building blocks spelled out on the floor (R O S E).
	for k, ch in { "R", "O", "S", "E" } do
		part("ToyBlock", "Block", 4 + k * 1.1, FL1 + 0.5, -60, 1, 1, 1, ({ "#c84a3a", "#3a7ac8", "#e8b83a", "#4aa84a" })[k], "SmoothPlastic", ry(k * 0.2), { text = ch, textFace = "Back", tc = C.white })
	end
	-- Toy soldiers in a row on the window seat.
	for k = 0, 5 do
		local z = N.z0 + 5 + k * 0.8
		block("SoldierBody", N.x1 - 0.8, FL1 + 3.6, z, 0.3, 0.8, 0.3, C.red, "SmoothPlastic", nil, { tag = "soldiers", fine = k > 3 })
		block("SoldierHat", N.x1 - 0.8, FL1 + 4.25, z, 0.3, 0.5, 0.3, C.black, "SmoothPlastic", nil, { tag = "soldiers", fine = k > 3 })
	end
	block("WindowSeat", N.x1 - 1, FL1 + 1.6, N.z0 + 7, 2, 3.2, 8, "#e8d8e0", "Fabric", nil, { solid = true })
	-- The jack-in-the-box (springs up when the lights flicker: tag "jack").
	block("JackBox", 5, FL1 + 0.8, -65.5, 1.6, 1.6, 1.6, "#3a7ac8", "SmoothPlastic", nil, { text = "?", textFace = "Back", tc = C.gold })
	ball("JackHead", 5, FL1 + 2.4, -65.5, 1, 1, 1, "#f0e0d0", "SmoothPlastic", nil, { tag = "jack" })
	part("JackHat", "Wedge", 5, FL1 + 3.2, -65.5, 0.8, 0.8, 0.8, C.red, "SmoothPlastic", nil, { tag = "jack" })
	-- A bed with a canopy, a wardrobe, a little table set for tea with a page of the diary.
	local bx, bz = 1, -63.6
	block("Bed", bx, FL1 + 1.2, bz, 4, 1.4, 6, "#f0e8e0", "Fabric", nil, { solid = true })
	block("BedQuilt", bx, FL1 + 2, bz + 0.5, 4.2, 0.3, 5, "#e8b8c8", "Fabric")
	block("Pillow", bx, FL1 + 2.3, bz - 2.3, 3, 0.6, 1.2, C.white, "Fabric")
	for _, sx in { -1.8, 1.8 } do
		for _, sz in { -2.8, 2.8 } do
			bar("BedPost", { bx + sx, FL1, bz + sz }, { bx + sx, FL1 + 7, bz + sz }, 0.18, C.white, "Wood")
		end
	end
	block("Canopy", bx, FL1 + 7.1, bz, 4, 0.2, 6, "#f0d8e0", "Fabric")
	for _, sx in { -1.9, 1.9 } do
		block("CanopyDrape", bx + sx, FL1 + 5.6, bz, 0.1, 3, 6, "#f0d8e0", "Fabric", nil, { t = 0.3, fine = true })
	end
	block("Teddy", bx, FL1 + 2.8, bz - 1.4, 0.8, 1, 0.6, "#a8784a", "Fabric")
	ball("TeddyHead", bx, FL1 + 3.6, bz - 1.4, 0.7, 0.7, 0.6, "#a8784a", "Fabric")
	tableAt(8, FL1, -64, 2.6, 2.6, 1.8, C.white)
	for k = 0, 2 do
		local a = k / 3 * math.pi * 2
		disc("TeaCup", 8 + math.cos(a) * 0.8, FL1 + 1.95, -64 + math.sin(a) * 0.8, 0.22, 0.3, C.white, "SmoothPlastic", { fine = true })
	end
	disc("TeaPot", 8, FL1 + 2.2, -64, 0.4, 0.7, "#e8b8c8", "SmoothPlastic")
	-- The torn photograph in its frame on the north wall (the board: client/Popups/Mansion), and
	-- the hatch up to the attic with its ladder (tag "hatchOpen" once the photo's done).
	block("PhotoFrame", 11.7, FL1 + 7, N.z0 + 0.2, 5, 4, 0.3, C.gold, "Metal")
	block("Photo", 11.7, FL1 + 7, N.z0 + 0.38, 4.2, 3.2, 0.05, "#c8b89a", "SmoothPlastic")
	-- The family in the picture (its strips muddled until the board's solved): Isadora, Edgar, Rose
	-- and, at the end, a man whose face is torn away.
	for k = 0, 3 do
		local fx2 = 10.1 + k * 1.1
		local hgt = if k == 2 then 1.2 else 1.9
		block("PhotoFigure", fx2, FL1 + 6.1 + hgt / 2, N.z0 + 0.42, 0.7, hgt, 0.02, "#5a4634", "SmoothPlastic")
		ball("PhotoHead", fx2, FL1 + 6.35 + hgt, N.z0 + 0.43, 0.5, 0.55, 0.02, if k == 3 then "#c8b89a" else "#7a6450", "SmoothPlastic")
	end
	for k = 0, 2 do
		part("PhotoTear", "Block", 10.3 + k * 1.4, FL1 + 7, N.z0 + 0.42, 0.04, 3.2, 0.02, "#6a5a4a", "SmoothPlastic", rz(0.1 * (k - 1)), { fine = true })
	end
	local hx2, hz2 = 7, -58
	block("HatchFrame", hx2, EAVE - 0.05, hz2, 3.4, 0.2, 3.4, OAK_D, "Wood")
	block("HatchShut", hx2, EAVE - 0.15, hz2, 2.8, 0.1, 2.8, OAK, "Wood", nil, { tag = "hatchShut" })
	block("HatchHole", hx2, EAVE - 0.12, hz2, 2.8, 0.05, 2.8, "#08070a", "SmoothPlastic", nil, { tag = "hatchOpen" })
	for _, dx in { -0.9, 0.9 } do
		beam("HatchLadder", { hx2 + dx, FL1, hz2 + 2.5 }, { hx2 + dx, EAVE - 0.3, hz2 + 0.4 }, 0.25, 0.25, OAK, "Wood", { tag = "hatchOpen" })
	end
	for k = 1, 9 do
		local t = k / 10
		bar("HatchRung", { hx2 - 0.9, FL1 + t * (EAVE - FL1), hz2 + 2.5 - t * 2.1 }, { hx2 + 0.9, FL1 + t * (EAVE - FL1), hz2 + 2.5 - t * 2.1 }, 0.08, OAK, "Wood", { tag = "hatchOpen" })
	end
	move("atticIn", spot(hx2, FL1, hz2 + 3.4), spot(-5, ATTIC_Y, -44.5, math.pi), "photo", "Climb up", "Attic hatch", "The hatch is shut fast. The torn photograph on the wall...", "The Attic. The boards are rotten: watch your step!")
	cobweb(N.x0 + 0.5, EAVE - 0.8, N.z1 - 0.5, -math.pi / 4, 2.2)
end

-- ---------------------------------------------------------------------------------------------
-- The Attic: a walk over the joists under the roof, rotten boards that give way.

-- The course (local): each piece is a board { x, z, w (across x), d (along z), kind }: "solid"
-- (sound floor), "rot" (gives way a moment after you stand on it, back after a while), "beam" (a
-- narrow joist to balance along), "check" (a sound landing: start again here after a fall).
Rooms.ATTIC_COURSE = {
	{ x = -5, z = -44, w = 12, d = 6, kind = "solid" },
	{ x = -5, z = -38.5, w = 3, d = 3, kind = "rot" },
	{ x = -2, z = -35, w = 3, d = 3, kind = "rot" },
	{ x = -6, z = -31.5, w = 3, d = 3, kind = "solid" },
	{ x = -6, z = -26, w = 1.2, d = 7, kind = "beam" },
	{ x = -6, z = -20.5, w = 3, d = 3, kind = "rot" },
	{ x = -9.5, z = -17.5, w = 3, d = 3, kind = "rot" },
	{ x = -9.5, z = -13, w = 4, d = 4, kind = "solid" },
	{ x = -5, z = -10, w = 3, d = 2.6, kind = "rot" },
	{ x = -1, z = -7, w = 3, d = 2.6, kind = "rot" },
	{ x = -3, z = -1, w = 10, d = 7, kind = "check" },
	{ x = -3, z = 5, w = 1.2, d = 5, kind = "beam" },
	{ x = 0, z = 8.5, w = 1.2, d = 1.2, kind = "solid" },
	{ x = 0, z = 12.5, w = 1.2, d = 6, kind = "beam" },
	{ x = -4, z = 17, w = 3, d = 3, kind = "rot" },
	{ x = -8, z = 20.5, w = 3, d = 3, kind = "rot" },
	{ x = -12, z = 24, w = 3, d = 3, kind = "rot" },
	{ x = -9, z = 28, w = 3, d = 3, kind = "solid" },
	{ x = -5, z = 31.5, w = 2.6, d = 2.6, kind = "rot" },
	{ x = -1.5, z = 34.5, w = 2.6, d = 2.6, kind = "rot" },
	{ x = -5, z = 42, w = 12, d = 8, kind = "solid" },
}
Rooms.ATTIC_FALL = ATTIC_Y - 2.5 -- below this in the attic is a fall
local function attic()
	local A = Rooms.ATTIC
	-- The lath and plaster of the rooms' ceilings down below, between the joists (a soft landing:
	-- client/Mansion takes you back to the last landing).
	part("AtticLath", "Block", (A.x0 + A.x1) / 2, EAVE + 0.7, 0, A.x1 - A.x0, 0.6, A.z1 - A.z0, "#8a7a68", "WoodPlanks", nil, { solid = true })
	-- Joists across every 3 studs (the old floor's bones), dust on them.
	for z = A.z0 + 1.5, A.z1 - 1, 3 do
		block("Joist", (A.x0 + A.x1) / 2, EAVE + 2.6, z, A.x1 - A.x0 - 1, 3.2, 0.7, "#4a3a2e", "Wood")
	end
	-- Two long beams down the length (ridge purlins high up), king posts, rafters on the slopes.
	for _, side in { -1, 1 } do
		local cx = -5 + side * 10
		local rise = (PL.TOP - EAVE) * (1 - math.abs(cx + 5) / 21.6)
		block("Purlin", cx, EAVE + rise - 0.8, 0, 0.8, 0.8, A.z1 - A.z0, "#3a2c22", "Wood")
	end
	block("RidgeBeam", -5, PL.TOP - 1.2, 0, 1, 1.2, A.z1 - A.z0, "#3a2c22", "Wood")
	for z = A.z0 + 3, A.z1 - 3, 6 do
		-- (Not where the boards' course passes: a post through the path read as a rope through
		-- you, Studio check 2026-12-25. Each stands down on its joist below the boards.)
		local inPath = false
		for _, b in Rooms.ATTIC_COURSE do
			if math.abs(b.x + 5) < b.w / 2 + 1.5 and math.abs(b.z - z) < b.d / 2 + 1.5 then
				inPath = true
			end
		end
		if not inPath then
			bar("KingPost", { -5, EAVE + 1, z }, { -5, PL.TOP - 1.4, z }, 0.4, "#3a2c22", "Wood", { fine = math.floor(z) % 12 ~= 3 })
		end
		for _, side in { -1, 1 } do
			beam("Rafter", { -5 + side * 21.4, EAVE + 0.4, z }, { -5, PL.TOP - 0.8, z }, 0.6, 0.8, "#3a2c22", "Wood")
		end
	end
	-- (Unseen walls along the sides and ends: the roof's slates aren't solid.)
	for _, bx in { -16, 6 } do
		part("Blocker", "Block", bx, ATTIC_Y + 6, 0, 1, 14, A.z1 - A.z0, C.iron, "SmoothPlastic", nil, { solid = true, t = 1 })
	end
	for _, bz in { A.z0 - 0.5, A.z1 + 0.5 } do
		part("Blocker", "Block", -5, ATTIC_Y + 6, bz, 23, 14, 1, C.iron, "SmoothPlastic", nil, { solid = true, t = 1 })
	end
	-- The course.
	for i, b in Rooms.ATTIC_COURSE do
		local tag = if b.kind == "rot" then `rot:{i}` else nil
		local c = if b.kind == "rot" then "#5a4a3a" elseif b.kind == "beam" then "#4a3a2e" else "#6a5440"
		block("Board", b.x, ATTIC_Y - 0.2, b.z, b.w, 0.4, b.d, c, "WoodPlanks", nil, { solid = true, tag = tag })
		-- (An old post under each end, down to the lath: it stays when a rotten board goes.)
		for _, e in { -1, 1 } do
			block("Cleat", b.x, EAVE + 3.3, b.z + e * (b.d / 2 - 0.35), 0.6, 4.6, 0.6, "#3a2c22", "Wood")
		end
		if b.kind == "rot" then
			-- Cracks and a mouldy stain: these look bad (fair warning).
			part("BoardCrack", "Block", b.x, ATTIC_Y + 0.01, b.z, 0.12, 0.02, b.d * 0.8, "#2a2018", "SmoothPlastic", ry(0.4 + i), { tag = tag })
			ball("Mould", b.x + 0.4, ATTIC_Y + 0.01, b.z - 0.3, 1, 0.03, 0.8, "#4a5a3a", "SmoothPlastic", nil, { tag = tag, fine = true })
		elseif b.kind ~= "beam" then
			-- Planks.
			local n = math.max(1, math.floor(b.w / 1))
			for k = 1, n - 1 do
				block("PlankLine", b.x - b.w / 2 + k * b.w / n, ATTIC_Y + 0.005, b.z, 0.06, 0.02, b.d, "#3a2e24", "SmoothPlastic", nil, { fine = true })
			end
		end
	end
	-- Clutter on the landings: trunks, a dress form, a sheeted mirror, a rocking chair, old
	-- portraits leaning, a lantern on each landing.
	block("Trunk", -9, ATTIC_Y + 0.9, -45.5, 3, 1.8, 1.8, "#5a3a22", "Wood", nil, { solid = true })
	block("TrunkBand", -9, ATTIC_Y + 1.3, -45.5, 3.1, 0.2, 1.9, C.brass, "Metal", nil, { fine = true })
	block("TrunkLid", -9, ATTIC_Y + 1.95, -45.5, 3.1, 0.3, 1.9, "#6a4a2a", "Wood")
	sheeted(-1, ATTIC_Y, -45, 2, 4.5, 0.8, 0)
	ball("DressForm", 0.5, ATTIC_Y + 4, -42, 1.4, 2, 1, "#c8b8a0", "Fabric")
	bar("DressFormPole", { 0.5, ATTIC_Y, -42 }, { 0.5, ATTIC_Y + 3.6, -42 }, 0.1, OAK_D, "Wood")
	for k, p in ipairs({ { -5, -40.5 }, { -5, 1.5 }, { -5, 37 } }) do
		-- (On a chain from the ridge beam, hung well over head height.)
		bar("LanternHook", { p[1], PL.TOP - 1.7, p[2] }, { p[1], ATTIC_Y + 8.6, p[2] }, 0.05, C.iron, "Metal")
		-- (A hurricane lantern: base, glass, a small flame inside, iron guard wires, a cap and ring.)
		local lx, lz = p[1], p[2]
		disc("LanternBase", lx, ATTIC_Y + 7.45, lz, 0.45, 0.3, C.iron, "Metal")
		ball("LanternGlass", lx, ATTIC_Y + 8, lz, 0.75, 0.95, 0.75, "#f6e2b0", "Glass", nil, { t = 0.45 })
		ball("LanternFlame", lx, ATTIC_Y + 7.95, lz, 0.22, 0.42, 0.22, C.glow, "Neon", nil, { tag = if k == 2 then "flicker" else nil, light = { range = 18, brightness = 0.8, colour = C.glow } })
		for j = 0, 3 do
			local a = j / 4 * math.pi * 2 + 0.4
			bar("LanternGuard", { lx + math.cos(a) * 0.42, ATTIC_Y + 7.55, lz + math.sin(a) * 0.42 }, { lx + math.cos(a) * 0.42, ATTIC_Y + 8.45, lz + math.sin(a) * 0.42 }, 0.03, C.iron, "Metal", { fine = true })
		end
		disc("LanternCap", lx, ATTIC_Y + 8.55, lz, 0.4, 0.25, C.iron, "Metal")
		part("LanternRing", "Cylinder", lx, ATTIC_Y + 8.85, lz, 0.05, 0.4, 0.4, C.iron, "Metal", nil, { fine = true })
	end
	-- The checkpoint landing's rocking chair and a portrait facing the wall.
	chair(1, ATTIC_Y, 0, -0.7, -0.7, OAK_D, "#4a3a3a")
	block("LeaningPortrait", -7.5, ATTIC_Y + 2.2, 2, 0.3, 4.2, 3.2, C.gold, "Metal", nil, nil)
	-- The far landing: a little door in the north gable into the round tower.
	door(-5, ATTIC_Y, A.z1 - 0.1, 0, -1, 3, 6)
	cobweb(-5, ATTIC_Y + 7, A.z1 - 0.8, math.pi, 3)
	move("seanceIn", spot(-5, ATTIC_Y, 45), spot(PL.RT.x + 4.5, EAVE, PL.RT.z - 4.5, math.pi * 0.75), nil, "Open", "Tower door", nil, "The tower room. Candles burn round a table... someone is waiting.")
	move("atticBack", spot(-5, ATTIC_Y, -46), spot(7, FL1, -54, 0), nil, "Climb down", "Nursery")
end

-- ---------------------------------------------------------------------------------------------
-- The Seance room (the round tower, second floor).

local function seance()
	local cx, cz = PL.RT.x, PL.RT.z
	local y = EAVE
	disc("Floor", cx, y - 0.3, cz, 9.6, 0.6, "#3a2a22", "WoodPlanks", { solid = true })
	disc("Ceiling", cx, y + 14.3, cz, 9.6, 0.6, "#2a2430", "Plaster", { solid = true })
	-- Dark velvet drapes round the walls between the windows.
	for k = 0, 15 do
		local a = (k + 0.5) / 16 * math.pi * 2
		local r = 8.8
		part("Drape", "Block", cx + math.cos(a) * r, y + 7, cz + math.sin(a) * r, 0.3, 14, 3.6, if k % 2 == 0 then "#3a1a3a" else "#2a1028" , "Fabric", ry(-a), { fine = k % 2 == 1 })
	end
	-- The round table with its cloth, the talking board, a crystal ball, candles; chairs round.
	disc("SeanceTable", cx, y + 2.9, cz, 3, 0.3, OAK_D, "Wood", { solid = true })
	disc("SeanceCloth", cx, y + 3.08, cz, 3.2, 0.06, "#3a1a3a", "Fabric")
	disc("SeancePedestal", cx, y + 1.4, cz, 0.6, 2.8, OAK_D, "Wood")
	disc("SeanceFoot", cx, y + 0.2, cz, 1.6, 0.4, OAK_D, "Wood")
	-- The talking board (its letters: the popup's), the planchette (tag "planchette").
	block("TalkingBoard", cx, y + 3.16, cz, 3, 0.08, 2, "#c8a870", "Wood", nil, { text = "A B C D E F G H I J K L M\nN O P Q R S T U V W X Y Z\n1 2 3 4 5 6 7 8 9 0", textFace = "Top", tc = "#2a1a10", font = "serif" })
	part("Planchette", "Wedge", cx, y + 3.3, cz - 0.4, 0.7, 0.15, 0.9, "#f0e0c0", "Wood", nil, { tag = "planchette" })
	ball("CrystalBall", cx + 1.8, y + 3.9, cz + 1.2, 1.2, 1.2, 1.2, "#b8d8ff", "Glass", nil, { t = 0.25, refl = 0.2 })
	part("CrystalGlow", "Ball", cx + 1.8, y + 3.9, cz + 1.2, 0.6, 0.6, 0.6, C.ghost, "Neon", nil, { t = 0.3, light = { range = 12, brightness = 0.7, colour = C.ghost } })
	disc("CrystalStand", cx + 1.8, y + 3.3, cz + 1.2, 0.45, 0.3, C.brass, "Metal")
	for k = 0, 4 do
		local a = k / 5 * math.pi * 2
		candle(cx + math.cos(a) * 2.4, y + 3.1, cz + math.sin(a) * 2.4, 1 + (k % 2) * 0.4)
	end
	for k = 0, 3 do
		local a = k / 4 * math.pi * 2 + math.pi / 4
		chair(cx + math.cos(a) * 4.6, y, cz + math.sin(a) * 4.6, -math.cos(a), -math.sin(a), OAK_D, "#3a1a3a")
	end
	part("SeanceLight", "Block", cx, y + 6, cz, 0.2, 0.2, 0.2, C.flame, "Neon", nil, { t = 1, light = { range = 20, brightness = 0.7, colour = C.flame }, tag = "flicker" })
	-- The Lord's ghost over the table once the seance begins (tag "lordGhost").
	ghost(cx - 2.6, y, cz, 1, 0, false, "lordGhost", "#cfe8ff")
	-- The Vanishing Cabinet against the west side: a tall lacquered box with stars, its doors shut
	-- (tag "cabinetShut") or open on a swirl of dark (tag "cabinetOpen").
	local kx = cx - 7.2
	block("Cabinet", kx, y + 5, cz, 2.6, 10, 4.6, "#1a1a3a", "SmoothPlastic", nil, { solid = true })
	block("CabinetCrown", kx + 0.2, y + 10.3, cz, 3.2, 0.6, 5.2, C.gold, "Metal")
	block("CabinetPlinth", kx + 0.1, y + 0.3, cz, 3, 0.6, 5, C.gold, "Metal")
	for k = 0, 9 do
		part("CabinetStar", "Block", kx + 1.32, y + 1.5 + hash(k, 1, 13) * 8, cz - 2 + hash(k, 2, 13) * 4, 0.04, 0.4, 0.4, C.gold, "Neon", rx(math.pi / 4), { t = 0.2, tag = "cabinetShut", fine = k > 5 })
	end
	for _, dz in { -1.1, 1.1 } do
		block("CabinetDoor", kx + 1.35, y + 5, cz + dz, 0.1, 9, 2.1, "#22224a", "SmoothPlastic", nil, { tag = "cabinetShut" })
		block("CabinetDoor", kx + 2.4, y + 5, cz + dz * 2.1, 2.1, 9, 0.1, "#22224a", "SmoothPlastic", nil, { tag = "cabinetOpen" })
		ball("CabinetKnob", kx + 1.45, y + 5, cz + dz * 0.2, 0.3, 0.3, 0.3, C.gold, "Metal", nil, { tag = "cabinetShut" })
	end
	part("CabinetSwirl", "Cylinder", kx + 1.3, y + 5, cz, 0.05, 4, 4, "#6a3aff", "Neon", nil, { tag = "cabinetOpen", t = 0.2, light = { range = 14, brightness = 1, colour = "#8a5aff" } })
	sign("CabinetName", kx + 1.42, y + 9.4, cz, 4, 0.8, 1, 0, "THE VANISHING CABINET", "#1a1a3a", C.gold)
	move("garageIn", S.cabinet, spot(42, DEEP, -10, -HALF_PI), "seance", "Step inside", "The Vanishing Cabinet", "Its doors won't open. Not until the Lord has his answers.", "...and out somewhere deep under the hill.")
	move("seanceBack", spot(PL.RT.x + 6, EAVE, PL.RT.z), spot(-5, ATTIC_Y, 43, math.pi), nil, "Open", "Attic door")
end

-- ---------------------------------------------------------------------------------------------
-- The Wine Cellar: a maze of brick and racks, 8 by 8 rooms of 8 studs, in the dark.

Rooms.MAZE_N = 8
Rooms.MAZE_CELL = 8
-- The maze (a fixed one, carved by a seeded walk so it's the same every time): walls[i] for cell i
-- (row-major from the south-west corner, 1-based) = { n, e } open flags; cell (c, r) is at
-- x0 + (c - 0.5) * CELL, z0 + (r - 0.5) * CELL.
local function carveMaze(): { { n: boolean, e: boolean } }
	local N = Rooms.MAZE_N
	local cells = {}
	for i = 1, N * N do
		cells[i] = { n = false, e = false }
	end
	local seen = {}
	local seed = 7
	local function rnd(): number
		seed = (seed * 1103515245 + 12345) % 2147483648
		return seed / 2147483648
	end
	local stack = { 1 }
	seen[1] = true
	while #stack > 0 do
		local i = stack[#stack]
		local c, r = (i - 1) % N, (i - 1) // N
		local opts: { { any } } = {}
		if r < N - 1 and not seen[i + N] then
			table.insert(opts, { i + N, "n", i } :: { any })
		end
		if c < N - 1 and not seen[i + 1] then
			table.insert(opts, { i + 1, "e", i } :: { any })
		end
		if r > 0 and not seen[i - N] then
			table.insert(opts, { i - N, "n", i - N } :: { any })
		end
		if c > 0 and not seen[i - 1] then
			table.insert(opts, { i - 1, "e", i - 1 } :: { any })
		end
		if #opts == 0 then
			table.remove(stack)
		else
			local o = opts[math.floor(rnd() * #opts) + 1]
			cells[o[3]][o[2]] = true
			seen[o[1]] = true
			table.insert(stack, o[1])
		end
	end
	-- (A few extra openings so it has loops: the ghost can be dodged round a block.)
	for _, i in { 19, 28, 42, 45, 53 } do
		if (i - 1) % N < N - 1 then
			cells[i].e = true
		end
	end
	return cells
end
Rooms.MAZE = carveMaze()
function Rooms.cellAt(i: number): (number, number)
	local N, CELL = Rooms.MAZE_N, Rooms.MAZE_CELL
	local c, r = (i - 1) % N, (i - 1) // N
	return Rooms.CELLAR.x0 + (c + 0.5) * CELL, Rooms.CELLAR.z0 + (r + 0.5) * CELL
end
-- The cells next to i that its walls let you into.
function Rooms.mazeNext(i: number): { number }
	local N = Rooms.MAZE_N
	local M = Rooms.MAZE
	local c, r = (i - 1) % N, (i - 1) // N
	local out = {}
	if r < N - 1 and M[i].n then
		table.insert(out, i + N)
	end
	if c < N - 1 and M[i].e then
		table.insert(out, i + 1)
	end
	if r > 0 and M[i - N].n then
		table.insert(out, i - N)
	end
	if c > 0 and M[i - 1].e then
		table.insert(out, i - 1)
	end
	return out
end
-- The way (cells) from a to b through the maze.
function Rooms.mazePath(a: number, b: number): { number }
	local prev: { [number]: number } = { [a] = 0 }
	local queue = { a }
	local head = 1
	while head <= #queue do
		local i = queue[head]
		head += 1
		if i == b then
			break
		end
		for _, j in Rooms.mazeNext(i) do
			if prev[j] == nil then
				prev[j] = i
				table.insert(queue, j)
			end
		end
	end
	local path = {}
	local i = b
	while i and i ~= 0 do
		table.insert(path, 1, i)
		i = prev[i]
	end
	return path
end
-- Which cell (x, z) (local) is in.
function Rooms.cellOf(lx: number, lz: number): number?
	local N, CELL = Rooms.MAZE_N, Rooms.MAZE_CELL
	local c = math.floor((lx - Rooms.CELLAR.x0) / CELL)
	local r = math.floor((lz - Rooms.CELLAR.z0) / CELL)
	if c < 0 or c >= N or r < 0 or r >= N then
		return nil
	end
	return r * N + c + 1
end
Rooms.MAZE_START = 1 -- the stairs down (south-west)
Rooms.MAZE_RACK = 64 -- the rack with its lock (north-east)
Rooms.MAZE_BOTTLES = { 42, 8, 25 } -- (dead ends of the carved maze: tests/mansion checks)
-- The cook's ghost walks a loop through these cells (client/Mansion; she chases you if close).
Rooms.COOK_ROUTE = { 10, 13, 29, 45, 47, 31, 27, 20 }

local function cellar()
	local B = Rooms.CELLAR
	local N, CELL = Rooms.MAZE_N, Rooms.MAZE_CELL
	local y = DEEP
	local h = B.y1 - B.y0
	part("Floor", "Block", (B.x0 + B.x1) / 2, y - 0.5, (B.z0 + B.z1) / 2, B.x1 - B.x0 + 2, 1, B.z1 - B.z0 + 2, "#4a4038", "Cobblestone", nil, { solid = true })
	part("Ceiling", "Block", (B.x0 + B.x1) / 2, y + h + 0.5, (B.z0 + B.z1) / 2, B.x1 - B.x0 + 2, 1, B.z1 - B.z0 + 2, "#3a302a", "Brick", nil, { solid = true })
	-- The outer walls.
	for _, w in { { (B.x0 + B.x1) / 2, B.z0 - 0.5, B.x1 - B.x0 + 2, 1 }, { (B.x0 + B.x1) / 2, B.z1 + 0.5, B.x1 - B.x0 + 2, 1 }, { B.x0 - 0.5, (B.z0 + B.z1) / 2, 1, B.z1 - B.z0 }, { B.x1 + 0.5, (B.z0 + B.z1) / 2, 1, B.z1 - B.z0 } } do
		part("CellarWall", "Block", w[1], y + h / 2, w[2], w[3], h, w[4], "#5a4a3e", "Brick", nil, { solid = true })
	end
	-- Brick vaulting: arches over every cell row.
	for r = 0, N do
		block("VaultRib", (B.x0 + B.x1) / 2, y + h - 0.4, B.z0 + r * CELL, B.x1 - B.x0, 0.8, 0.8, "#4a3a30", "Brick", nil, { fine = r % 2 == 1 })
	end
	-- The maze's inner walls: wine racks full of dusty bottles on brick.
	local function rack(x: number, z: number, alongX: boolean, len: number)
		local w, d = if alongX then len else 1.2, if alongX then 1.2 else len
		part("MazeWall", "Block", x, y + h / 2, z, w, h, d, "#5a4a3e", "Brick", nil, { solid = true })
		-- Rack faces on both sides (diamond bins of bottles: a dark band + necks).
		for _, side in { -1, 1 } do
			local ox, oz = if alongX then 0 else side * 0.65, if alongX then side * 0.65 else 0
			part("RackFace", "Block", x + ox, y + 3.6, z + oz, if alongX then len - 0.6 else 0.12, 6, if alongX then 0.12 else len - 0.6, "#3a2a20", "Wood")
			for row = 0, 4 do
				-- (Clear of the rack's ends, where a crossing wall meets it.)
				local n = math.floor((len - 2.2) / 0.9)
				for k = 0, n - 1 do
					if hash(x + k, z + row, side) > 0.25 then
						local a = -(len - 2.2) / 2 + (k + 0.5) * (len - 2.2) / n
						local bx, bz = x + ox * 1.08 + (if alongX then a else 0), z + oz * 1.08 + (if alongX then 0 else a)
						part("BottleEnd", "Cylinder", bx, y + 1.2 + row * 1.15, bz, 0.1, 0.5, 0.5, if hash(k, row, x) > 0.5 then "#2a3a22" else "#3a1a1e", "Glass", if alongX then ry(HALF_PI) else nil, { fine = true })
					end
				end
			end
		end
	end
	for i, cell in Rooms.MAZE do
		local c, r = (i - 1) % N, (i - 1) // N
		local x0, z0 = B.x0 + c * CELL, B.z0 + r * CELL
		if r < N - 1 and not cell.n then
			rack(x0 + CELL / 2, z0 + CELL, true, CELL + 1.2)
		end
		if c < N - 1 and not cell.e then
			rack(x0 + CELL, z0 + CELL / 2, false, CELL + 1.2)
		end
	end
	-- Barrels, cobwebs, puddles about; a candle stub here and there (dim).
	for k = 0, 9 do
		local i = 2 + (k * 7) % 62
		local x, z = Rooms.cellAt(i)
		local ox, oz = (hash(k, 1, 15) - 0.5) * 4, (hash(k, 2, 15) - 0.5) * 4
		if k % 3 == 0 then
			disc("Barrel", x + ox, y + 1.6, z + oz, 1, 3.2, OAK, "Wood")
			disc("BarrelHoop", x + ox, y + 2.7, z + oz, 1.05, 0.2, C.iron, "Metal", { fine = true })
		elseif k % 3 == 1 then
			block("Puddle", x + ox, y + 0.02, z + oz, 2.6, 0.04, 1.8, "#1a2028", "Glass", nil, { t = 0.2, refl = 0.3 })
		else
			candle(x + ox, y, z + oz, 0.7)
		end
	end
	-- The stairs down from the kitchen (in the start cell), the way you came.
	local sx, sz = Rooms.cellAt(Rooms.MAZE_START)
	for k = 1, 5 do
		block("CellarStair", sx - 1, y + k * 0.8 - 0.4, sz - 4 + k * 0.6, 4, 0.8, 1.2, C.stoneDark, "Slate", nil, { solid = true })
	end
	move("cellarBack", spot(sx - 1, y, sz - 1), spot(-40, FL0, -4.5, 0), nil, "Climb up", "Kitchen")
	-- The bottles to find (each its label on it: tag "bottle:<id>").
	for k, b in P.BOTTLES do
		local x, z = Rooms.cellAt(Rooms.MAZE_BOTTLES[k])
		block("BottleTable", x, y + 1.4, z, 1.8, 2.8, 1.8, "#4a3a2a", "Wood", nil, { solid = true })
		disc("Bottle", x, y + 3.6, z, 0.4, 1.6, if k == 2 then "#c8c070" else "#5a1a24", "Glass", { tag = `bottle:{b.id}` })
		disc("BottleNeck", x, y + 4.8, z, 0.15, 0.9, if k == 2 then "#c8c070" else "#5a1a24", "Glass", { tag = `bottle:{b.id}` })
		part("BottleLabel", "Block", x, y + 3.6, z - 0.42, 0.75, 0.75, 0.04, C.paper, "SmoothPlastic", nil, { text = b.label, textFace = "Front", tc = C.ink, font = "serif" })
		part("BottleGlint", "Ball", x, y + 4.4, z, 0.3, 0.3, 0.3, C.glassLit, "Neon", nil, { t = 0.4, light = { range = 5, brightness = 0.4, colour = C.glow } })
		local wx, wy, wz = Mansion.W(x, y, z)
		Rooms.BOTTLE_AT[b.id] = { x = wx, y = wy, z = wz }
	end
	-- The great rack with the three-dial lock (in the far cell's north wall), the servants' stair
	-- behind it once it swings (tag "rackShut" / "rackOpen").
	local rx3, rz3 = Rooms.cellAt(Rooms.MAZE_RACK)
	block("LockRack", rx3, y + h / 2, B.z1 - 0.8, 6, h, 1, "#3a2a20", "Wood", nil, { tag = "rackShut", solid = true })
	for k = 0, 2 do
		part("LockDial", "Cylinder", rx3 - 1.2 + k * 1.2, y + 4, B.z1 - 1.4, 0.3, 0.9, 0.9, C.brass, "Metal", ry(HALF_PI), { tag = "rackShut" })
	end
	sign("RackNote", rx3, y + 6.2, B.z1 - 1.35, 4, 1.6, 0, -1, P.RACK_NOTE, C.paper, C.ink, { font = "hand", tag = "rackShut" })
	block("StairDark", rx3, y + h / 2, B.z1 - 0.45, 4.4, h - 1, 0.2, "#08070a", "SmoothPlastic", nil, { tag = "rackOpen" })
	S.rack = spot(rx3, y, rz3 + 2)
	move("galleryUp", spot(rx3, y, rz3 + 2.5), spot(-19, FL1, 0, HALF_PI), "cellar", "Climb the stair", "Servants' stair", "A great rack of wine blocks the way. Three dials on it...", "Up the servants' stair... onto the gallery over the Foyer.")
end

-- ---------------------------------------------------------------------------------------------
-- The hidden garage under the east lawn: the Lord's last car under a sheet on a turntable.

local function garage()
	local Gb = Rooms.GARAGE
	local y = DEEP
	local h = Gb.y1 - Gb.y0
	local cx, cz = (Gb.x0 + Gb.x1) / 2, (Gb.z0 + Gb.z1) / 2
	part("Floor", "Block", cx, y - 0.5, cz, Gb.x1 - Gb.x0 + 2, 1, Gb.z1 - Gb.z0 + 2, "#5a5458", "Slate", nil, { solid = true })
	part("Ceiling", "Block", cx, y + h + 0.5, cz, Gb.x1 - Gb.x0 + 2, 1, Gb.z1 - Gb.z0 + 2, "#3a3438", "Brick", nil, { solid = true })
	for _, w in { { cx, Gb.z0 - 0.5, Gb.x1 - Gb.x0 + 2, 1 }, { cx, Gb.z1 + 0.5, Gb.x1 - Gb.x0 + 2, 1 }, { Gb.x0 - 0.5, cz, 1, Gb.z1 - Gb.z0 }, { Gb.x1 + 0.5, cz, 1, Gb.z1 - Gb.z0 } } do
		part("GarageWall", "Block", w[1], y + h / 2, w[2], w[3], h, w[4], "#6a5a50", "Brick", nil, { solid = true })
	end
	-- Iron columns and arches, gas lamps on the walls.
	for _, x in { 50, 64, 78 } do
		for _, z in { Gb.z0 + 4, Gb.z1 - 4 } do
			disc("Column", x, y + h / 2, z, 0.6, h, C.ironLight, "Metal")
			disc("ColumnCap", x, y + h - 0.4, z, 1, 0.8, C.ironLight, "Metal")
		end
		block("Girder", x, y + h - 1, cz, 0.8, 1.2, Gb.z1 - Gb.z0, C.ironLight, "Metal")
	end
	-- (On the north wall between his posters, on the south wall clear of the tool board: two of
	-- them used to hang in front of a poster and of the tools.)
	for _, x in { 44, 57, 71, 80.5 } do
		sconce(x, y + 8, Gb.z0 + 0.1, 0, 1)
	end
	for _, x in { 54, 70, 85 } do
		sconce(x, y + 8, Gb.z1 - 0.1, 0, -1)
	end
	-- The turntable with the car on it (client/Mansion draws the car), its sheet drawn back once
	-- the quest's done (tag "carSheet").
	disc("TurntablePit", 64, y + 0.05, -24, 11, 0.1, "#3a3438", "Metal")
	disc("Turntable", 64, y + 0.25, -24, 10, 0.3, "#8a7a6a", "DiamondPlate", { tag = "turntable", solid = true })
	disc("TurntableRing", 64, y + 0.42, -24, 10.2, 0.05, C.brass, "Metal", { tag = "turntable" })
	sheetedCar(64, y + 0.45, -24, 0, 1, "carSheet")
	-- Spotlights on the car.
	for _, z in { -32, -16 } do
		part("Spot", "Block", 64, y + h - 1.8, z, 1.2, 1.2, 1.2, C.iron, "Metal")
		part("SpotGlow", "Block", 64, y + h - 2.5, z, 0.8, 0.2, 0.8, "#fff2d0", "Neon", nil, { light = { range = 26, brightness = 1.2, colour = "#fff2d0" } })
	end
	-- The posters of his show, a workbench and tools, a fuel pump, trophies, old cars under sheets.
	local posters = { "THE GREAT\nGRIMSWORTH\nTONIGHT ONLY", "THE VANISHING\nCABINET\nSEE A MAN\nDISAPPEAR", "MOTOR TRIALS\n1890\nWINNER" }
	for k, t in posters do
		local x = 46 + (k - 1) * 16
		sign("Poster", x, y + 7, Gb.z1 - 0.2, 6, 8, 0, -1, t, if k == 2 then "#3a1a4a" else "#6a1a1a", C.gold)
		block("PosterFrame", x, y + 7, Gb.z1 - 0.1, 6.6, 8.6, 0.1, C.gold, "Metal")
	end
	tableAt(86, y, -40, 8, 3, 3.4, OAK_D)
	block("Vice", 83.5, y + 3.8, -40, 0.8, 0.8, 1.2, C.iron, "Metal")
	for k = 0, 5 do
		-- (Hammers and spanners by turns: a wooden handle under a head, or a steel shank with jaws.)
		local tx = 83.6 + k * 0.96
		if k % 2 == 0 then
			block("Tool", tx, y + 6.2, Gb.z0 + 0.28, 0.16, 1.7, 0.12, "#5a3a22", "Wood", nil, { fine = true })
			block("ToolHead", tx, y + 7.15, Gb.z0 + 0.3, 0.72, 0.3, 0.2, "#6f757d", "Metal", nil, { fine = true })
		else
			block("Tool", tx, y + 6.2, Gb.z0 + 0.27, 0.18, 1.7, 0.1, "#9aa0aa", "Metal", nil, { fine = true })
			for _, e in { -1, 1 } do
				block("ToolJaw", tx + e * 0.17, y + 7.2, Gb.z0 + 0.27, 0.14, 0.4, 0.12, "#9aa0aa", "Metal", nil, { fine = true })
			end
			block("ToolHead", tx, y + 6.98, Gb.z0 + 0.27, 0.48, 0.16, 0.12, "#9aa0aa", "Metal", nil, { fine = true })
		end
	end
	block("Pegboard", 86, y + 6.4, Gb.z0 + 0.15, 7, 3, 0.1, "#8a6a4a", "Wood")
	-- A fuel pump.
	block("FuelPump", 90, y + 3, -14, 1.6, 6, 1.6, C.red, "SmoothPlastic", nil, { solid = true })
	ball("FuelGlobe", 90, y + 6.6, -14, 1.4, 1.4, 1.4, C.glassLit, "Neon", nil, { t = 0.3 })
	bar("FuelHose", { 90.8, y + 4, -14 }, { 91.6, y + 1, -12.6 }, 0.12, C.black, "Rubber")
	-- Trophies on a shelf.
	block("TrophyShelf", Gb.x0 + 0.6, y + 5, -40, 1.2, 0.3, 6, OAK, "Wood")
	for _, bz in { -42.4, -37.6 } do
		part("ShelfBracket", "Wedge", Gb.x0 + 0.45, y + 4.45, bz, 0.15, 0.8, 0.8, C.iron, "Metal", ry(-HALF_PI), { fine = true })
	end
	for k = 0, 2 do
		disc("Trophy", Gb.x0 + 0.6, y + 5.9 + k * 0.1, -42 + k * 2, 0.4, 1.4 + k * 0.2, C.gold, "Metal")
	end
	-- Two older cars under sheets.
	sheetedCar(47, y, -34, 1, 0)
	sheetedCar(81, y, -14, -1, 0)
	-- The way out: a stair with a door to the porch (stepped through).
	for k = 1, 4 do
		block("GarageStair", 39 + k, y + k * 0.6 - 0.3, -8, 1, 0.6, 4, C.stoneDark, "Slate", nil, { solid = true })
	end
	door(Gb.x0 + 0.05, y, -8, 1, 0, 3.4, 8)
	S.garageOut = spot(39, y, -8)
	move("garageOut", spot(39.5, y, -8), spot(PL.PORCH.x1 + 4, FL0, 0, -HALF_PI), nil, "Climb out", "Up to the house")
end

-- ---------------------------------------------------------------------------------------------
-- The diary's thirteen pages, about the house (each a parchment page on a table or ledge: read
-- with E, client/Popups/Mansion). Where (local) and what they say (the seance's answers are in them).

Rooms.DIARY = {
	{ at = { 46 - 1.7, 3.62, 90 + 2.5 }, text = "My little Rose sleeps out among the flowers now. I had our raven carved on every stone of this house, so she would know her way home. The front door will open for no one but at midnight." },
	{ at = { 17.8, FL0 + 3.25, 10.4 }, text = "Isadora, my wife, says I love my motor cars more than I love her. She sat for her portrait tonight and checked her clock the whole time: it runs ten minutes fast, the silly thing." },
	{ at = { -5, FL0 + 3.08, 41.4 }, text = "Edgar came begging again. My brother trampled Rose's garden the summer she died, and I shall never forgive him. Let him sit in the library with his slow old clock." },
	{ at = { -9, FL0 + 3.45, -45.4 }, text = "Dinner for six on Friday: Isadora, Edgar, the Professor, the Duchess, Captain Barrow and that medium, Madame Volta. Isadora will not speak to the Captain, and the Duchess will not sit near the medium." },
	{ at = { -26.6, FL0 + 2.77, -27.6 }, text = "Old Silas planted strange things in the glasshouse before he died. They have teeth now. Wait until their jaws close, and walk past quickly." },
	{ at = { -41, FL0 + 3.25, 1 }, text = "Cook swears she still walks the cellar at night, counting the bottles. If you see her lantern coming, run the other way." },
	{ at = { 0, 0, 0 }, text = "Mortimer, my gatekeeper, keeps the only key to the gates. A loyal old soul. He will wait there long after I am gone." },
	{ at = { 3.2, FL1 + 2.85, -19.6 }, text = "The music box was Rose's. Wind it, and it plays a new tune every time. She would play each one straight back on the organ, reading the notes off my old sheet music." },
	{ at = { 8.4, FL1 + 1.85, -63.4 }, text = "I keep her room as it was. The toys move about when the lights flicker. I tell myself it is the wind." },
	{ at = { -9, ATTIC_Y + 2.15, -45.5 }, text = "My new car arrived today: pearl white, coach lamps, a ghostly silver line along her sides. I shall call her the Phantasm." },
	{ at = { 1.5, ATTIC_Y + 0.05, 2.4 }, text = "My greatest trick: I step into the Vanishing Cabinet, the doors close, and the audience never sees me again. Not even Isadora knows how it is done." },
	{ at = { -2, ATTIC_Y + 0.05, 40 }, text = "Midsummer, 1891. Tonight I vanish for good, with my Phantasm. They will search for years. They will never think to look under the hill." },
	{ at = { PL.RT.x - 1.5, EAVE + 3.12, PL.RT.z - 1.6 }, text = "If you have found your way this far, sit at my table. Answer my three questions truly, and the cabinet will open for you." },
}
-- (Page 7 lies in the cellar, on a barrel in a dead end; set once the maze is laid out.)
do
	local x, z = Rooms.cellAt(Rooms.MAZE_BOTTLES[2])
	Rooms.DIARY[7].at = { x + 1.4, DEEP + 2.82, z + 0.6 }
end
function Rooms.diaryAt(k: number): Spot
	local a = Rooms.DIARY[k].at
	local wx, wy, wz = Mansion.W(a[1], a[2], a[3])
	return { x = wx, y = wy, z = wz }
end
local function diaryPages()
	for k, pg in Rooms.DIARY do
		local a = pg.at
		part("DiaryPage", "Block", a[1], a[2], a[3], 1.1, 0.04, 1.5, C.paper, "SmoothPlastic", ry(0.3 + k), { tag = `page:{k}` })
		part("DiaryInk", "Block", a[1], a[2] + 0.025, a[3], 0.8, 0.01, 1.1, "#b8ac90", "SmoothPlastic", ry(0.3 + k), { tag = `page:{k}`, fine = true })
	end
end

-- ---------------------------------------------------------------------------------------------
-- Building.

-- The rooms above ground (group "in").
function Rooms.pieces(): { any }
	if #Mansion.WINDOWS == 0 then
		Mansion.outside() -- (records the windows the rooms' inner sides need)
	end
	return Mansion.collect("in", function()
		foyer()
		library()
		passage()
		dining()
		greenhouse()
		kitchen()
		music()
		nursery()
		attic()
		seance()
		diaryPages()
	end)
end
-- The cellar and the garage (group "deep").
function Rooms.deepPieces(): { any }
	Mansion.outside()
	return Mansion.collect("deep", function()
		cellar()
		garage()
	end)
end
-- (The moves and spots are filled in as the rooms are laid out: lay them out once at require, and
-- let the pieces go, so the server and tests have them without keeping any parts' lists.)
Rooms.pieces()
Rooms.deepPieces()

return Rooms
