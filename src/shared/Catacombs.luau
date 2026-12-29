--!strict
-- The Catacombs: the secret under the secret sewer maze (Kegan, 2026-12-15). Paris-style bone
-- tunnels, four levels deep, each one deeper, darker and more dangerous than the last.
--
-- How you find them (shared/SideQuests "cata1".."cata4"):
--   1. Old Silas, a hermit at the Old Granite Quarry camp on the west cliffs, gives you a rusty key
--      and a riddle (a quest giver: walk up to him).
--   2. The riddle leads to a wooden shack in a hollow of the south-east woods, with no map pin: a dirt
--      track lined with skull lanterns leaves the Country Loop for it, and its chimney smokes over
--      the pines. Its chest (the rusty key fits) holds the Bone Key and a torn sewer map.
--   3. The map's X is the far corner of the sewer maze under Velora's square (shared/Sewer cell
--      SEALED), well away from Rat Joe: a bricked-up arch with an old iron ossuary gate. The Bone Key
--      opens it (E), and a long stair takes you down.
--   4. The levels (each a secret Side Quest of its own, paid once, Kegan's prizes):
--        1 Bone Halls      a big maze walled with skulls and bones; cracked floors give way.
--        2 Drowned Crypts  flooded crypts: stepping stones over black water, sinking slabs,
--                          swinging coffins on chains.
--        3 The Dungeons    prison cells round a guard hall: three levers lift the portcullis;
--                          timed spike floors, fire grates, a skeleton guard on patrol.
--        4 Inferno Gate    a lava cavern: the hardest jumps, flame jets, a crumbling bridge,
--                          and the Hell Gate's vault at the end.
--      Fall in, get hit or get caught and the screen drops to black and you're back at the last
--      checkpoint (no death, like the ice cave's void: Kegan's rule after "impossible to beat").
--
-- Everything is plain arithmetic, so the tests and the preview tools can use it; client/Catacombs
-- builds the pieces near the player (by chunks) and runs the traps from Catacombs.hazards(t), all
-- timed by the server's clock so every player sees the same swing.
--
-- A piece: { n, s ("Block" | "Wedge" | "Corner" (a corner wedge) | "Ball" | "Cylinder" (axis along X) | "Egg" (a sphere mesh
-- stretched to the size)), x, y, z, r (rotation, 9 numbers row by row as CFrame.new(x, y, z,
-- r...)), w, h, d, c (hex), m (Enum.Material name), t?, solid?, light? ({ colour, range,
-- brightness, flicker? }), fine? (left out on phones), fx? ("dust" | "embers" | "drip" | "mist" |
-- "flame"), text?, textFace?, tc?, font?, tag? ("crumble:<id>" | "lever:<id>" | "gate:<id>" |
-- "swing:<id>" | "spike:<id>" | "jet:<id>" | "guard" | "chest:<id>"), mesh? (s = "Mesh": a bone
-- model of shared/BoneShapes, drawn at the piece's place and size; until it has loaded, a plain
-- bone-coloured egg)}.

local function shared(name: string): any
	local env = (getfenv(1) :: any)
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end

local Sewer = shared("Sewer")
local Landscape = shared("Landscape")
local FarmProps = shared("FarmProps")
local Baked = shared("Baked")
-- The bone meshes' boxes (tools/models/props/bones.mjs): a piece with s = "Mesh" and mesh = one of
-- these draws that model stretched to its own size (client/BoneMeshes).
local BoneShapes = shared("BoneShapes")
local SHAPES = BoneShapes.SHAPES

local Catacombs = {}

export type Piece = { [string]: any }
type Mat = { number }

Catacombs.NAME = "THE CATACOMBS"
Catacombs.REACH = 9 -- studs (3D) from a lever, chest or checkpoint that count as at it
Catacombs.BUILD = 120 -- studs round the player inside which a level's chunks are built
Catacombs.CHUNK = 48 -- a build chunk's size (studs, flat)

-- ---------------------------------------------------------------------------------------------
-- Maths: rotations and a seeded hash.

local HALF_PI = math.pi / 2

local function rotY(a: number): Mat
	local c, s = math.cos(a), math.sin(a)
	return { c, 0, s, 0, 1, 0, -s, 0, c }
end
local function rotX(a: number): Mat
	local c, s = math.cos(a), math.sin(a)
	return { 1, 0, 0, 0, c, -s, 0, s, c }
end
local function rotZ(a: number): Mat
	local c, s = math.cos(a), math.sin(a)
	return { c, -s, 0, s, c, 0, 0, 0, 1 }
end
local function mul(a: Mat, b: Mat): Mat
	local o = table.create(9, 0)
	for i = 0, 2 do
		for j = 0, 2 do
			o[i * 3 + j + 1] = a[i * 3 + 1] * b[j + 1] + a[i * 3 + 2] * b[j + 4] + a[i * 3 + 3] * b[j + 7]
		end
	end
	return o
end
-- Yaw (about y), then pitch (about x), then roll (about z), as CFrame.Angles(0, yaw, 0) *
-- CFrame.Angles(pitch, 0, 0) * CFrame.Angles(0, 0, roll).
local function ypr(yaw: number?, pitch: number?, roll: number?): Mat
	local m = rotY(yaw or 0)
	if pitch and pitch ~= 0 then
		m = mul(m, rotX(pitch))
	end
	if roll and roll ~= 0 then
		m = mul(m, rotZ(roll))
	end
	return m
end
Catacombs.ypr = ypr

local function hash(a: number, b: number, c: number?): number
	local n = bit32.bxor((a * 73856093) % 4294967296, (b * 19349663) % 4294967296, ((c or 0) * 83492791) % 4294967296)
	n = bit32.bxor(n, bit32.rshift(n, 13))
	n = (n * 1103515) % 4294967296
	n = bit32.bxor(n, bit32.rshift(n, 16))
	return n / 4294967296
end
Catacombs.hash = hash

local function shade(hex: string, k: number): string
	local r, g, b = tonumber(string.sub(hex, 2, 3), 16) :: number, tonumber(string.sub(hex, 4, 5), 16) :: number, tonumber(string.sub(hex, 6, 7), 16) :: number
	return string.format("#%02x%02x%02x", math.clamp(math.floor(r * k), 0, 255), math.clamp(math.floor(g * k), 0, 255), math.clamp(math.floor(b * k), 0, 255))
end
Catacombs.shade = shade

-- A writer of pieces in a frame: origin (fx, fy, fz), turned `yaw` about y. put(list, n, s, a, y,
-- l, w, h, d, c, m, o): a along the frame's x, l along its z; o: more fields (ry, rx, rz turn the
-- piece itself, in the frame).
export type Frame = { x: number, y: number, z: number, yaw: number }
local function frame(x: number, y: number, z: number, yaw: number?): Frame
	return { x = x, y = y, z = z, yaw = yaw or 0 }
end
local function put(list: { Piece }, f: Frame, n: string, s: string, a: number, y: number, l: number, w: number, h: number, d: number, c: string, m: string, o: { [string]: any }?): Piece
	local cy, sy = math.cos(f.yaw), math.sin(f.yaw)
	-- (CFrame.Angles(0, yaw, 0) takes local (a, l) to world (a cos + l sin, -a sin + l cos).)
	local p: Piece = { n = n, s = s, x = f.x + a * cy + l * sy, y = f.y + y, z = f.z - a * sy + l * cy, w = w, h = h, d = d, c = c, m = m }
	local ry, rx, rz = 0, 0, 0
	if o then
		for k, v in o do
			if k == "ry" then
				ry = v
			elseif k == "rx" then
				rx = v
			elseif k == "rz" then
				rz = v
			else
				p[k] = v
			end
		end
	end
	p.r = ypr(f.yaw + ry, rx, rz)
	table.insert(list, p)
	return p
end
Catacombs.put = put
Catacombs.frame = frame

-- ---------------------------------------------------------------------------------------------
-- Where things are.

-- Old Silas: by the campfire at the Old Granite Quarry (shared/Landscape.CAMPS, FarmProps.quarry:
-- the fire at (-8, 18) in the camp's frame: u along the cliff, v toward it).
do
	local camp: any = nil
	for _, c in Landscape.CAMPS do
		if c.kind == "quarry" then
			camp = c
		end
	end
	local u, v = -15, 20
	local x, z = camp.x + u * camp.ax + v * camp.ox, camp.z + u * camp.az + v * camp.oz
	-- He faces the fire (+u), sitting on a log.
	local fx, fz = camp.x + -8 * camp.ax + 18 * camp.ox, camp.z + -8 * camp.az + 18 * camp.oz
	Catacombs.SILAS = { x = x, y = Landscape.sample(x, z).h, z = z, yaw = math.atan2(-(fx - x), -(fz - z)) }
	Catacombs.QUARRY = camp
end

-- The shack: in a hollow in the south-east woods, 500 studs from the nearest road behind a hill, its
-- ground flat to a stud and a half round it. Landscape.SHACK_TRACK is the way there.
-- (Its clearing, kept free of trees, bushes, rocks and grass, is shared/Landscape.CLEARINGS[1].)
local SX, SZ = Landscape.CLEARINGS[1].x, Landscape.CLEARINGS[1].z
Catacombs.SHACK = { x = SX, y = Landscape.sample(SX, SZ).h, z = SZ, yaw = 0.35 }
Catacombs.SHACK_CLEAR = Landscape.CLEARINGS[1].r -- studs round the shack kept free of trees and rocks
-- How to find it from the nearest farm, in words (Old Silas's hint and the Rusty Key's card):
-- "about 900 studs north of Quill Field Dairy (green barn, giant sheep at the gate)" (rounded to
-- 100; north = -z).
do
	local best, bestD = nil, math.huge
	for _, f in Landscape.FARMS do
		local d = math.sqrt((f.x - SX) ^ 2 + (f.z - SZ) ^ 2)
		if d < bestD then
			best, bestD = f, d
		end
	end
	local words = "in the woods"
	if best then
		local a = math.deg(math.atan2(SX - best.x, -(SZ - best.z))) % 360
		local DIRS = { "north", "north-east", "east", "south-east", "south", "south-west", "west", "north-west" }
		-- (The farm by its name and how to know it: shared/FarmProps.words.)
		words = `about {math.floor(bestD / 100 + 0.5) * 100} studs {DIRS[math.floor((a + 22.5) / 45) % 8 + 1]} of {FarmProps.words(best.kind, best.seed)}`
	end
	Catacombs.SHACK_WAY = words
end
-- The chest inside the shack, against its back wall (shack frame: a across, l toward the door at
-- -l... see shack()); the quest step and its E prompt.
do
	local s = Catacombs.SHACK
	local c, sn = math.cos(s.yaw), math.sin(s.yaw)
	local a, l = 0, 3.6
	Catacombs.CHEST = { x = s.x + a * c + l * sn, y = s.y + 0.4, z = s.z - a * sn + l * c }
	local da, dl = 0, -9
	-- The chest's hinge (its lid's back edge) and how far the lid tips back.
	local hl = 8.2
	Catacombs.CHEST_HINGE = { x = s.x + hl * sn, y = s.y + 2.7, z = s.z + hl * c, yaw = s.yaw, open = 1.1 }
	Catacombs.SHACK_DOOR = { x = s.x + da * c + dl * sn, y = s.y, z = s.z - da * sn + dl * c }
end
function Catacombs.nearShack(x: number, z: number, r: number?): boolean
	local s = Catacombs.SHACK
	local reach = r or 700
	return (x - s.x) ^ 2 + (z - s.z) ^ 2 < reach * reach
end
-- The overworld bits' build distance (client/Catacombs): Silas; the shack and its lanterns, which are
-- there to be seen from the road, 500 studs off.
Catacombs.NEAR = 600
Catacombs.SHACK_NEAR = 900

-- The sealed gate in the sewer maze: cell SEALED's +i wall (the maze's far corner, the most steps
-- from the way in but one, and five cells from Joe's heart). shared/Sewer builds the gate there.
local GATE = Sewer.SEALED
do
	local i, j = GATE[1], GATE[2]
	-- The middle of the gate's doorway (on the end wall's inner face) and a spot in front of it.
	local W = Sewer.HALF + 0.5
	local cu, cv = Sewer.cellCity(i, j)
	-- (grid +i is city -u: the +i wall lies at -u.)
	local gx, gz = Sewer.cityWorld(cu - (W + 0.5), cv)
	local fx, fz = Sewer.cityWorld(cu - (W - 4), cv)
	Catacombs.GATE = { x = gx, y = Sewer.FLOOR, z = gz }
	Catacombs.GATE_PROMPT = { x = fx, y = Sewer.FLOOR + 4, z = fz }
	-- Back out of the Catacombs: in front of the gate, facing back into the maze.
	local bx, bz = Sewer.cityWorld(cu - (W - 5), cv)
	local ox, oz = Sewer.cityWorld(cu, cv)
	Catacombs.SEWER_BACK = { x = bx, y = Sewer.FLOOR + 3, z = bz, yaw = math.atan2(-(ox - bx), -(oz - bz)) }
end

-- The levels: each a box of its own deep under the maze (straight down from the gate, deeper each
-- time), laid out in its own frame (x across, z along, from its origin).
local OX, OZ = Catacombs.GATE.x - 180, Catacombs.GATE.z - 180
Catacombs.ORIGIN = { x = OX, z = OZ }
export type Level = { id: number, name: string, short: string, y: number, x0: number, x1: number, z0: number, z1: number, top: number, bottom: number }
local LEVELS: { Level } = {
	{ id = 1, name = "BONE HALLS", short = "Bone Halls", y = -150, x0 = -38, x1 = 380, z0 = -20, z1 = 380, top = 16, bottom = -40 },
	{ id = 2, name = "DROWNED CRYPTS", short = "Drowned Crypts", y = -205, x0 = -20, x1 = 380, z0 = -20, z1 = 300, top = 30, bottom = -30 },
	{ id = 3, name = "THE DUNGEONS", short = "The Dungeons", y = -265, x0 = -20, x1 = 380, z0 = -20, z1 = 300, top = 26, bottom = -20 },
	{ id = 4, name = "INFERNO GATE", short = "Inferno Gate", y = -335, x0 = -40, x1 = 400, z0 = -40, z1 = 340, top = 60, bottom = -50 },
}
Catacombs.LEVELS = LEVELS

-- Which level (x, y, z) is in, or nil. `prefer`: the level you're on now, kept while you're
-- still in its box (so a jump never flips you to a level whose box overlaps yours).
-- (The levels' boxes overlap in height: the Bone Halls' pits reach down past the Drowned Crypts'
-- ceiling, the Dungeons' floor and the Inferno's high cavern too. Kegan, 2026-12-18: a jump on
-- the Crypts' stones counted as the Bone Halls, which dropped the Crypts and sent him to a Bone
-- Halls checkpoint. So where two boxes hold you, you're on the one whose floor is nearest under
-- your feet.)
function Catacombs.levelAt(x: number, y: number, z: number, prefer: number?): number?
	-- (The long stairs first: each a column round its spiral and the passage at its foot.)
	local inShaft: number? = nil
	for lv, sh in (Catacombs :: any).SHAFTS or {} do
		for _, r in sh.boxes do
			if x > r[1] and x < r[2] and z > r[3] and z < r[4] and y > r[5] and y < r[6] then
				if lv == prefer then
					return lv
				end
				inShaft = lv
			end
		end
	end
	if inShaft then
		return inShaft
	end
	local lx, lz = x - OX, z - OZ
	local best: number? = nil
	local first: number? = nil
	for _, L in LEVELS do
		if y < L.y + L.top + 4 and y > L.y + L.bottom - 4 and lx > L.x0 and lx < L.x1 and lz > L.z0 and lz < L.z1 then
			if L.id == prefer then
				return L.id
			end
			first = first or L.id
			if L.y <= y + 4 and (best == nil or L.y > LEVELS[best :: number].y) then
				best = L.id
			end
		end
	end
	return best or first
end
function Catacombs.inside(x: number, y: number, z: number): boolean
	return Catacombs.levelAt(x, y, z) ~= nil
end
-- How far inside (x, y, z) is: 1 well inside, easing to 0 at a level's edge (for sounds).
function Catacombs.depth(x: number, y: number, z: number): number
	local k = Catacombs.levelAt(x, y, z)
	if not k then
		return 0
	end
	local L = LEVELS[k]
	local lx, lz = x - OX, z - OZ
	local d = math.min(lx - L.x0, L.x1 - lx, lz - L.z0, L.z1 - lz)
	return math.clamp(d / 15, 0, 1)
end

local function W(level: number, lx: number, ly: number, lz: number): (number, number, number)
	return OX + lx, LEVELS[level].y + ly, OZ + lz
end
Catacombs.W = W

export type Spot = { x: number, y: number, z: number, yaw: number? }
local function spot(level: number, lx: number, ly: number, lz: number, yaw: number?): Spot
	local x, y, z = W(level, lx, ly, lz)
	return { x = x, y = y, z = z, yaw = yaw }
end

-- ---------------------------------------------------------------------------------------------
-- Looks.

local STONE = "#8f8571" -- the quarried limestone
local STONE_DARK = "#5e574a"
local BONE = "#d9cfb2"
local BONE_OLD = "#b8ab88"
local SOOT = "#2b2620"
local IRON = "#2c2a28"
local CANDLE = "#efe4c4"
local FLAME = "#ffb347"
local WOOD = "#5b3f28"
Catacombs.LOOK = { stone = STONE, bone = BONE, iron = IRON, flame = FLAME }

-- A candle (wax, wick, a little flame that lights) standing at (a, y, l): y its foot.
local function candle(list: { Piece }, f: Frame, a: number, y: number, l: number, h: number, lit: boolean, fine: boolean?)
	put(list, f, "Candle", "Cylinder", a, y + h / 2, l, h, 0.32, 0.32, CANDLE, "SmoothPlastic", { rz = HALF_PI, fine = fine })
	put(list, f, "Drip", "Ball", a + 0.1, y + h * 0.7, l, 0.16, 0.3, 0.16, CANDLE, "SmoothPlastic", { fine = true, s = "Egg" })
	if lit then
		-- A wick, a warm flame tapering up, its brighter heart low down.
		put(list, f, "Wick", "Block", a, y + h + 0.05, l, 0.04, 0.12, 0.04, "#1a1410", "SmoothPlastic", { fine = true })
		put(list, f, "Flame", "Egg", a, y + h + 0.26, l, 0.16, 0.42, 0.16, "#ffb046", "Neon", { t = 0.35, fine = fine })
		put(list, f, "FlameHeart", "Egg", a, y + h + 0.19, l, 0.08, 0.18, 0.08, "#fff3c8", "Neon", { fine = true })
	end
end
Catacombs.candle = candle

-- One bone model (shared/BoneShapes) in frame f, its origin at (a, y, l), scaled sx along a, sy up
-- and sz along l (each 1: as modelled), turned ry about y.
local function boneMesh(list: { Piece }, f: Frame, name: string, n: string, a: number, y: number, l: number, sx: number, sy: number, sz: number, c: string, o: { [string]: any }?): Piece
	local sh = SHAPES[name]
	local ry = o and o.ry or 0
	local cx, cy, cz = sh.centre.x * sx, sh.centre.y * sy, sh.centre.z * sz
	local cr, sr = math.cos(ry), math.sin(ry)
	local q: { [string]: any } = { mesh = name }
	for k, v in o or {} do
		q[k] = v
	end
	return put(list, f, n, "Mesh", a + cx * cr + cz * sr, y + cy, l - cx * sr + cz * cr, sh.size.x * sx, sh.size.y * sy, sh.size.z * sz, c, "SmoothPlastic", q)
end
Catacombs.boneMesh = boneMesh

-- A skull facing +l (the room) at (a, y, l), size k (1: a real skull's size, about a stud): one
-- modelled skull (tools/models/props/bones.mjs: the domed cranium, deep eye sockets, the nose,
-- cheekbones and their arches, teeth meeting at the bite, the jaw), turned yaw.
-- (Kegan, 2026-12-21: "They need to be 3-D", after skulls of nine eggs and blocks.)
local function skull(list: { Piece }, f: Frame, a: number, y: number, l: number, k: number, colour: string?, yaw: number?, fine: boolean?)
	boneMesh(list, f, "skull", "Skull", a, y, l, k, k, k, colour or BONE, { ry = yaw or 0, fine = fine })
end
Catacombs.skull = skull

-- A long bone lying along a (length len) at (a, y, l), turned yaw: a modelled femur (the round
-- head on its neck, two knuckles at the knee end), thinner when short. Every other one lies the
-- other way round, rolled a little, so a row of them isn't a copy.
local function bone(list: { Piece }, f: Frame, a: number, y: number, l: number, len: number, yaw: number?, colour: string?, fine: boolean?)
	local t = math.clamp(len / 2.2, 0.45, 1)
	local flip = hash(math.floor(a * 7.3 + l * 3.1), math.floor(y * 5.7), 41) < 0.5
	boneMesh(list, f, "femur", "Bone", a, y, l, len / 2.5, t, t, colour or BONE, { ry = (yaw or 0) + (if flip then math.pi else 0), rx = (hash(math.floor(a * 3.7), math.floor(l * 9.1), 42) - 0.5) * 1.4, fine = fine })
end
Catacombs.bone = bone

-- A bank of bones stacked end-on, the ossuary's way: a block (the stacked bones' picture on it,
-- tools/models/props: Catalog.TEXTURES.cata_boneends, the deep bones between and behind), and on
-- its face to the room, slabs of modelled bone ends standing a little proud of it
-- (shared/BoneShapes bankA/bankB, stretched a little to fill the face exactly). o.face: which face
-- shows ("front": +l, the default; "left": -a; "right": +a); o.noEnds: the picture only. The
-- slabs are fine detail: phones show the picture.
local function bank(list: { Piece }, f: Frame, a: number, y: number, l: number, w: number, h: number, d: number, o: { [string]: any }?)
	local q = { tex = "cata_boneends", solid = true }
	local face, noEnds = "front", false
	for key, v in o or {} do
		if key == "face" then
			face = v
		elseif key == "noEnds" then
			noEnds = v
		else
			q[key] = v
		end
	end
	local block = put(list, f, "BoneBank", "Block", a, y, l, w, h, d, "#5e533f", "SmoothPlastic", q)
	if noEnds then
		return block
	end
	-- The face: its middle (fa, fl), how wide, and which way it looks (fy: the slab's turn in f).
	local fa, fl, span, fy
	if face == "left" then
		fa, fl, span, fy = a - w / 2, l, d, -HALF_PI
	elseif face == "right" then
		fa, fl, span, fy = a + w / 2, l, d, HALF_PI
	else
		fa, fl, span, fy = a, l + d / 2, w, 0
	end
	local B = BoneShapes.BANK
	local nx, ny = math.max(1, math.floor(span / B.w + 0.5)), math.max(1, math.floor(h / B.h + 0.5))
	local tw, th = span / nx, h / ny
	local cr, sr = math.cos(fy), math.sin(fy)
	-- (Set into the block a little, so its ends stand about a quarter stud proud.)
	local out = -0.1
	for i = 0, nx - 1 do
		for j = 0, ny - 1 do
			local u = -span / 2 + (i + 0.5) * tw
			local v = -h / 2 + (j + 0.5) * th
			local pick = if hash(math.floor(f.x + fa * 3 + u * 5), math.floor(f.z + fl * 3 + v * 7), 43) < 0.5 then "bankA" else "bankB"
			-- (Its own colour a shade off its neighbours', as old bone is.)
			local c = shade(BONE_OLD, 0.9 + hash(i, j, math.floor(f.x + f.z + fa + fl)) * 0.14)
			boneMesh(list, f, pick, "BoneEnds", fa + u * cr + out * sr, y + v, fl - u * sr + out * cr, tw / B.w, th / B.h, 1, c, { ry = fy, fine = true })
		end
	end
	return block
end
Catacombs.bank = bank

-- A wall of bones in a frame whose +l points out of the wall into the room, its face at l = 0,
-- `len` along a, from the floor up `h`: Paris-style banks of bone ends, a stone ledge with a band
-- of skulls on it, the upper bank set back, a cornice of long bones laid along the top, and on
-- rich walls a cross of skulls set into the upper bank.
local function boneWall(list: { Piece }, f: Frame, len: number, h: number, seed: number, rich: boolean)
	local lower, upper = h * 0.5, h * 0.36
	bank(list, f, 0, lower / 2, 0.4, len, lower, 0.8)
	bank(list, f, 0, lower + 0.35 + upper / 2, 0.32, len, upper, 0.64)
	-- The ledge: a limestone shelf with a lip, the skulls sitting on it.
	put(list, f, "BoneLedge", "Block", 0, lower + 0.17, 0.62, len, 0.34, 1.24, "#857b66", "Limestone", { solid = true })
	put(list, f, "LedgeLip", "Block", 0, lower + 0.05, 1.27, len, 0.14, 0.08, "#6e6553", "Limestone", { fine = true })
	local n = math.max(2, math.floor(len / 1.9))
	for k = 0, n - 1 do
		local a = -len / 2 + (k + 0.5) * len / n
		if not rich and k % 3 == 2 then
			continue
		end
		skull(list, f, a, lower + 0.34 + 0.6, 0.85, 0.9 + hash(seed, k, 1) * 0.12, if hash(seed, k, 2) < 0.3 then BONE_OLD else BONE, (hash(seed, k, 3) - 0.5) * 0.35, k % 2 == 1)
	end
	-- Long bones laid along the top as a cornice, ends overlapping a little.
	for k = 0, math.floor(len / 2.8) - 1 do
		bone(list, f, -len / 2 + 1.45 + k * 2.8, lower + 0.35 + upper + 0.13, 0.3 + (k % 2) * 0.22, 2.5, (hash(seed, k, 4) - 0.5) * 0.08, if k % 3 == 0 then BONE_OLD else BONE, true)
	end
	-- And a cross of skulls set into the upper bank on rich walls (the ossuary's patterns).
	if rich then
		local a0 = (hash(seed, 9, 9) - 0.5) * math.max(0, len - 6)
		local yc = lower + 0.35 + upper * 0.55
		for _, dd in { { 0, 0 }, { -0.95, 0 }, { 0.95, 0 }, { 0, 0.95 }, { 0, -0.95 } } do
			skull(list, f, a0 + dd[1], yc + dd[2], 0.62, 0.72, BONE, 0, true)
		end
	end
end
Catacombs.boneWall = boneWall

-- A carved stone plaque on a wall (frame +l out of the wall): the words cut in, filled with soot.
local function plaque(list: { Piece }, f: Frame, a: number, y: number, text: string, w: number?, h: number?)
	local pw, ph = w or 7, h or 2.2
	put(list, f, "Plaque", "Block", a, y, 0.1, pw, ph, 0.25, "#a69c86", "Limestone", { text = text, textFace = "Back", tc = "#1e1a15", font = "serif" })
	put(list, f, "PlaqueRim", "Block", a, y - ph / 2 - 0.1, 0.15, pw + 0.4, 0.2, 0.35, "#7e7562", "Limestone", { fine = true })
	put(list, f, "PlaqueRim", "Block", a, y + ph / 2 + 0.1, 0.15, pw + 0.4, 0.2, 0.35, "#7e7562", "Limestone", { fine = true })
end
Catacombs.plaque = plaque

-- A page pinned or propped up (frame +l out of the wall), handwritten.
local function page(list: { Piece }, f: Frame, a: number, y: number, l: number, text: string, w: number?, h: number?, paper: { c: string, m: string }?)
	local pw, ph = w or 2.8, h or 2.1
	put(list, f, "Page", "Block", a, y, l, pw, ph, 0.05, if paper then paper.c else "#d9c9a1", if paper then paper.m else "Fabric", { rz = 0.05, text = text, textFace = "Back", tc = "#2a1d10", font = "hand" })
	put(list, f, "Pin", "Ball", a, y + ph / 2 - 0.15, l + 0.06, 0.18, 0.18, 0.18, "#7a1f1f", "SmoothPlastic", { fine = true })
end
Catacombs.page = page

-- An iron wall torch (frame +l out of the wall): an iron bracket out to a collar holding a wooden torch, its head wrapped in pitch-soaked rag, and a two-layer flame
-- (a bright core inside the outer flame) that lights.
local function torch(list: { Piece }, f: Frame, a: number, y: number, colour: string?, range: number?, corbel: { c: string, m: string }?)
	-- An iron wall plate and bracket arm, a wooden torch in its collar, a pitch-soaked head; the
	-- fire itself is real flame (client/Catacombs flame) round a small white-hot heart, not a
	-- solid shape. (Kegan, 2026-12-21: "random dark cubes", the flame "a yellow blob"; on phones
	-- the bracket and handle were left out, so the head floated.)
	if corbel then
		-- (On a curved or faceted wall: a stone corbel stepping out of it, the torch standing in
		-- a socket on its top, an iron hoop round the handle pinned back to the wall.)
		put(list, f, "Corbel", "Block", a, y - 1.75, 0.65, 1.2, 0.5, 1.3, corbel.c, corbel.m, {})
		put(list, f, "CorbelFoot", "Wedge", a, y - 2.25, 0.4, 0.9, 0.5, 0.8, corbel.c, corbel.m, { rx = math.pi })
		put(list, f, "TorchSocket", "Cylinder", a, y - 1.42, 0.95, 0.16, 0.42, 0.42, IRON, "Metal", { rz = HALF_PI })
		put(list, f, "Bracket", "Block", a, y - 0.62, 0.48, 0.16, 0.16, 0.8, IRON, "Metal", {})
	else
		put(list, f, "TorchPlate", "Block", a, y - 1.2, 0.06, 0.6, 0.9, 0.12, IRON, "Metal", {})
		put(list, f, "TorchPlateBolt", "Ball", a, y - 0.92, 0.14, 0.14, 0.14, 0.08, "#6a645c", "Metal", { fine = true })
		put(list, f, "TorchPlateBolt", "Ball", a, y - 1.48, 0.14, 0.14, 0.14, 0.08, "#6a645c", "Metal", { fine = true })
		put(list, f, "Bracket", "Block", a, y - 0.91, 0.53, 0.2, 0.2, 1.05, IRON, "Metal", { rx = -0.61 })
	end
	put(list, f, "TorchCollar", "Cylinder", a, y - 0.62, 0.95, 0.16, 0.46, 0.46, IRON, "Metal", { rz = HALF_PI })
	put(list, f, "TorchHandle", "Cylinder", a, y - 0.75, 0.95, 1.5, 0.24, 0.24, "#4a3220", "Wood", { rz = HALF_PI })
	-- The head: pitch-soaked rag wound in an iron basket (a ring at the top, one at the foot,
	-- four prongs flaring out between them), embers glowing in the rag.
	put(list, f, "TorchCup", "Cylinder", a, y + 0.02, 0.95, 0.5, 0.38, 0.38, "#2a1e14", "Fabric", { rz = HALF_PI })
	put(list, f, "TorchWrap", "Cylinder", a, y - 0.1, 0.95, 0.08, 0.42, 0.42, "#4a3a28", "Fabric", { rz = HALF_PI, fine = true })
	put(list, f, "BasketFoot", "Cylinder", a, y - 0.3, 0.95, 0.08, 0.34, 0.34, IRON, "Metal", { rz = HALF_PI })
	put(list, f, "BasketRim", "Cylinder", a, y + 0.3, 0.95, 0.07, 0.6, 0.6, IRON, "Metal", { rz = HALF_PI })
	for q = 0, 3 do
		local qa = q * HALF_PI + math.pi / 4
		put(list, f, "BasketProng", "Block", a + math.cos(qa) * 0.22, y, 0.95 + math.sin(qa) * 0.22, 0.05, 0.62, 0.05, IRON, "Metal", { ry = -qa, rz = -0.2, fine = q % 2 == 1 })
	end
	put(list, f, "TorchEmbers", "Cylinder", a, y + 0.36, 0.95, 0.04, 0.32, 0.32, "#ff7a2a", "Neon", { rz = HALF_PI, t = 0.2 })
	put(list, f, "TorchCore", "Egg", a, y + 0.46, 0.95, 0.18, 0.34, 0.18, "#ffe9b8", "Neon", { t = 0.35 })
	put(list, f, "TorchFlame", "Egg", a, y + 0.6, 0.95, 0.55, 1.1, 0.55, colour or FLAME, "SmoothPlastic", { t = 1, fx = "flame", light = { colour = colour or "#ff9a3c", range = range or 26, brightness = 1.6, flicker = true } })
end
Catacombs.torch = torch

-- Rubble: a few broken stones round (a, l).
local function rubble(list: { Piece }, f: Frame, a: number, l: number, seed: number, n: number, colour: string?)
	for k = 1, n do
		local ang = hash(seed, k, 11) * math.pi * 2
		local r = hash(seed, k, 12) * 2.4
		local s = 0.5 + hash(seed, k, 13) * 1.2
		put(list, f, "Rubble", "Block", a + math.cos(ang) * r, s * 0.35, l + math.sin(ang) * r, s * 1.3, s * 0.8, s, colour or STONE, "Limestone", { ry = ang, rz = (hash(seed, k, 14) - 0.5) * 0.5, fine = k > 2 })
	end
end
Catacombs.rubble = rubble

-- ---------------------------------------------------------------------------------------------
-- The lore: Silas's brother Elias went down with the Gravediggers' Guild and never came back up.
-- His journal pages lie through all four levels, in order; his last page is in the Hell Gate's
-- vault. (Kegan, 2026-12-15: secrets as detailed as possible for community lore.)

Catacombs.JOURNAL = {
	-- Bone Halls
	"ELIAS'S JOURNAL. The Guild went down at midnight. Six of us. The walls are made of people.",
	"Marked our way with chalk. This morning every mark was gone. The bones are moving, Silas.",
	-- Drowned Crypts
	"The water rose in the night. Brother Tom slipped. We heard him under the water for an hour.",
	"Something swims under the coffins. Do NOT stop on the sinking stones.",
	-- The Dungeons
	"Old jail under the crypts. A guard still walks it. He has been dead 300 years. He still walks.",
	"Three levers. Pulled them all and the iron door rose. Only two of us left.",
	-- Inferno Gate
	"Fire below. The stone is hot. The gate has horns. Wren says it's a door. It's a MOUTH.",
	"Silas. If you read this, don't come. Keep the key. Keep it far away. Elias.",
}
Catacombs.SIGNS = {
	"KINGDOM OF THE DEAD",
	"MEMENTO MORI",
	"AS YOU ARE, WE WERE. AS WE ARE, YOU WILL BE.",
	"QUIET. THEY ARE SLEEPING.",
	"GUILD OF GRAVEDIGGERS 1789",
	"NO TORCH, NO WAY BACK",
}

-- ---------------------------------------------------------------------------------------------
-- Level 1: the Bone Halls. A 15 x 15 maze of narrow limestone tunnels walled with bones.

local N1 = 15
local CELL1 = 24
local HALF1 = 5 -- a tunnel's half width
local H1 = 12 -- its height
Catacombs.N1, Catacombs.CELL1, Catacombs.HALF1, Catacombs.H1 = N1, CELL1, HALF1, H1
local DIRS = { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }

local function key(a: number, b: number, c: number, d: number): string
	if a < c or (a == c and b < d) then
		return `{a},{b}|{c},{d}`
	end
	return `{c},{d}|{a},{b}`
end

export type Maze = { open: { [string]: boolean }, dist: { [string]: number }, path: { { number } }, exit: { number }, cracks: { [string]: boolean }, shrines: { { number } } }
local MAZE1: Maze? = nil
-- The maze: a seeded depth-first maze with 16 loops; the way down is the farthest cell from the
-- way in. Cracked floors lie on some straights along the way (you have to run them), and three
-- candle shrines along it are checkpoints.
function Catacombs.maze(): Maze
	if MAZE1 then
		return MAZE1
	end
	local s = 1789
	local function rnd(): number
		s = (s * 1664525 + 1013904223) % 4294967296
		return s / 4294967296
	end
	local open: { [string]: boolean } = {}
	local seen: { [string]: boolean } = { ["0,0"] = true }
	local stack = { { 0, 0 } }
	while #stack > 0 do
		local top = stack[#stack]
		local i, j = top[1], top[2]
		local nb = {}
		for _, d in DIRS do
			local a, b = i + d[1], j + d[2]
			if a >= 0 and b >= 0 and a < N1 and b < N1 and not seen[`{a},{b}`] then
				table.insert(nb, { a, b })
			end
		end
		if #nb == 0 then
			table.remove(stack)
		else
			local pick = nb[math.floor(rnd() * #nb) + 1]
			open[key(i, j, pick[1], pick[2])] = true
			seen[`{pick[1]},{pick[2]}`] = true
			table.insert(stack, pick)
		end
	end
	local loops = 0
	while loops < 16 do
		local i, j = math.floor(rnd() * N1), math.floor(rnd() * N1)
		local d = DIRS[math.floor(rnd() * 4) + 1]
		local a, b = i + d[1], j + d[2]
		if a >= 0 and b >= 0 and a < N1 and b < N1 and not open[key(i, j, a, b)] then
			open[key(i, j, a, b)] = true
			loops += 1
		end
	end
	local dist: { [string]: number } = { ["0,0"] = 0 }
	local from: { [string]: { number } } = {}
	local queue = { { 0, 0 } }
	local head = 1
	local far = { 0, 0 }
	while head <= #queue do
		local c = queue[head]
		head += 1
		local dc = dist[`{c[1]},{c[2]}`]
		if dc > dist[`{far[1]},{far[2]}`] then
			far = c
		end
		for _, d in DIRS do
			local a, b = c[1] + d[1], c[2] + d[2]
			if open[key(c[1], c[2], a, b)] and dist[`{a},{b}`] == nil then
				dist[`{a},{b}`] = dc + 1
				from[`{a},{b}`] = c
				table.insert(queue, { a, b })
			end
		end
	end
	-- The way through, in to out.
	local path = { far }
	while true do
		local c = path[#path]
		local p = from[`{c[1]},{c[2]}`]
		if not p then
			break
		end
		table.insert(path, p)
	end
	local rev = {}
	for k = #path, 1, -1 do
		table.insert(rev, path[k])
	end
	-- Cracked floors: straight cells, every so often along the way and here and there off it.
	local cracks: { [string]: boolean } = {}
	local function straight(i: number, j: number): boolean
		local a = open[key(i, j, i + 1, j)] and open[key(i, j, i - 1, j)] and not open[key(i, j, i, j + 1)] and not open[key(i, j, i, j - 1)]
		local b = open[key(i, j, i, j + 1)] and open[key(i, j, i, j - 1)] and not open[key(i, j, i + 1, j)] and not open[key(i, j, i - 1, j)]
		return (a or b) == true
	end
	local lastCrack = -99
	for k, c in rev do
		if k > 4 and k < #rev - 2 and k - lastCrack > 6 and straight(c[1], c[2]) then
			cracks[`{c[1]},{c[2]}`] = true
			lastCrack = k
		end
	end
	for i = 0, N1 - 1 do
		for j = 0, N1 - 1 do
			if not cracks[`{i},{j}`] and straight(i, j) and hash(i, j, 77) < 0.12 and (i + j) > 3 then
				cracks[`{i},{j}`] = true
			end
		end
	end
	-- Shrines (checkpoints): along the way at a quarter, half and three quarters (not on a crack).
	local shrines = {}
	for _, q in { 0.25, 0.5, 0.75 } do
		local k = math.floor(#rev * q)
		while k < #rev and cracks[`{rev[k][1]},{rev[k][2]}`] do
			k += 1
		end
		table.insert(shrines, rev[k])
	end
	local m: Maze = { open = open, dist = dist, path = rev, exit = far, cracks = cracks, shrines = shrines }
	MAZE1 = m
	return m
end

function Catacombs.isOpen(i: number, j: number, di: number, dj: number): boolean
	return Catacombs.maze().open[key(i, j, i + di, j + dj)] == true
end

-- Level 1's frame position of cell (i, j)'s middle.
local function cell1(i: number, j: number): (number, number)
	return i * CELL1, j * CELL1
end
Catacombs.cell1 = cell1
-- The cell at level 1 world (x, z) (fractional).
function Catacombs.toCell1(x: number, z: number): (number, number)
	return (x - OX) / CELL1, (z - OZ) / CELL1
end

-- Which way a shrine's altar backs onto (a closed side of its cell: di, dj), so the tunnel stays
-- clear. (A crossroads has none: the altar then stands in the +i+j corner.)
function Catacombs.shrineSide(i: number, j: number): (number, number)
	for _, d in DIRS do
		if not Catacombs.isOpen(i, j, d[1], d[2]) then
			return d[1], d[2]
		end
	end
	return 0.7, 0.7
end

-- Where you arrive (the foot of the long stair, in cell (0, 0), looking along +x into the maze),
-- the way down (in the exit cell), and the checkpoints.
do
	Catacombs.L1_ARRIVE = spot(1, -CELL1 / 2 - 2, 3, 0, -HALF_PI)
	local m = Catacombs.maze()
	local ei, ej = cell1(m.exit[1], m.exit[2])
	Catacombs.L1_EXIT = spot(1, ei, 0, ej)
	local checks = { Catacombs.L1_ARRIVE }
	for _, c in m.shrines do
		local x, z = cell1(c[1], c[2])
		table.insert(checks, spot(1, x, 3, z, 0))
	end
	Catacombs.L1_CHECKS = checks
end

-- A level-1 cell's pieces. Each cell draws its floor, ceiling, its own corner piers at +i+j, the
-- walls on its +i and +j sides (and on -i / -j at the maze's edge), and dresses its own closed
-- sides' inner faces.
function Catacombs.cell1Pieces(i: number, j: number): { Piece }
	local out: { Piece } = {}
	local m = Catacombs.maze()
	local x, y, z = W(1, 0, 0, 0)
	local cx, cz = cell1(i, j)
	local f = frame(x + cx, y, z + cz, 0)
	local seed = i * 131 + j * 17 + 5
	local opens: { [string]: boolean } = {}
	for _, d in DIRS do
		opens[`{d[1]},{d[2]}`] = Catacombs.isOpen(i, j, d[1], d[2])
	end
	local crack = m.cracks[`{i},{j}`] == true
	-- The floor: worn flagstones; a cracked cell's middle is a slab that gives way over a pit.
	if crack then
		local alongX = opens["1,0"]
		local cw, cl = if alongX then 9 else HALF1 * 2, if alongX then HALF1 * 2 else 9
		-- The floor either side of the crack, and the pit's walls and bottom (dark, far down).
		local rest = (CELL1 - 9) / 2
		for _, e in { -1, 1 } do
			local oa, ol = if alongX then e * (4.5 + rest / 2) else 0, if alongX then 0 else e * (4.5 + rest / 2)
			put(out, f, "Floor", "Block", oa, -1, ol, if alongX then rest else CELL1, 2, if alongX then CELL1 else rest, "#6e6656", "Slate", { solid = true })
		end
		-- The pit under it (Kegan, 2026-12-18: a black void with bare grey sides): rough rock walls
		-- all round, a rubble floor with old bones and rusted spikes, lit faintly from below so you
		-- can see what you'd land in. (Falling in still catches you 4 studs down.)
		local function pit(n: string, s: string, pa: number, py: number, pl: number, sa: number, sh: number, sl: number, c: string, mat: string, o: { [string]: any }?)
			-- (pa/sa along the crack's length, pl/sl across the tunnel.)
			if alongX then
				return put(out, f, n, s, pa, py, pl, sa, sh, sl, c, mat, o)
			end
			return put(out, f, n, s, pl, py, pa, sl, sh, sa, c, mat, o)
		end
		local DEEP = 14
		pit("PitFloor", "Block", 0, -DEEP - 0.5, 0, 9.8, 1, HALF1 * 2 + 1, "#3b342b", "Slate", { solid = true })
		for _, e in { -1, 1 } do
			-- (Ends under the floor's edges; sides under the tunnel's walls, their tops just under the floor.)
			pit("PitWall", "Block", e * 4.75, -DEEP / 2 - 0.05, 0, 0.4, DEEP, HALF1 * 2 + 1, "#4a4237", "Slate", { solid = true })
			pit("PitWall", "Block", 0, -DEEP / 2 - 0.05, e * (HALF1 + 0.2), 9, DEEP, 0.4, "#4a4237", "Slate", { solid = true })
			-- Ledges of harder rock stepping down the sides, and seams of darker stone.
			for k = 0, 2 do
				local r = hash(seed, k * 2 + e, 80)
				pit("PitLedge", "Block", (r - 0.5) * 5, -2.5 - k * 3.6 - r, e * (HALF1 - 0.15), 2.2 + r * 2.4, 0.7 + r * 0.5, 0.5, shade("#4a4237", 0.85 + r * 0.25), "Slate", { fine = k == 2 })
			end
			pit("PitSeam", "Block", e * 4.45, -6 - hash(seed, e, 81) * 4, 0, 0.12, 1.2, HALF1 * 2, "#2a251f", "Slate", { fine = true })
		end
		-- The bottom: broken slabs that fell before, rubble, bones and a skull, rusted spikes.
		for k = 1, 3 do
			local r1, r2 = hash(seed, k, 82), hash(seed, k, 83)
			pit("FallenSlab", "Block", (r1 - 0.5) * 3, -DEEP + 0.25, (r2 - 0.5) * 4, 2.8, 0.5, 2.6, "#5c5446", "Slate", { ry = r1 * 2, rz = (r2 - 0.5) * 0.3 })
		end
		for k = 1, 7 do
			local r1, r2 = hash(seed, k, 84), hash(seed, k, 85)
			pit("Spike", "Wedge", (r1 - 0.5) * 7.4, -DEEP + 1.1, (r2 - 0.5) * 8.4, 0.35, 2.2, 0.35, "#4a3a2c", "CorrodedMetal", { ry = r1 * 6, fine = k > 4 })
		end
		-- (In the corners, clear of the fallen slabs.)
		local across = if alongX then HALF_PI else 0
		bone(out, f, if alongX then -3.7 else -1, -DEEP + 0.15, if alongX then -1 else -3.7, 2.2, across, BONE_OLD, true)
		bone(out, f, if alongX then 3.8 else -2, -DEEP + 0.15, if alongX then -2 else 3.8, 1.8, across + 0.2, BONE_OLD, true)
		skull(out, f, if alongX then 3.5 else 3.7, -DEEP + 0.5, if alongX then 3.7 else 3.5, 0.85, BONE_OLD, 0.6, true)
		pit("PitGlow", "Block", 0, -DEEP + 3, 0, 0.2, 0.2, 0.2, "#000000", "SmoothPlastic", { t = 1, light = { colour = "#c9772f", range = 16, brightness = 0.7 } })
		-- The slab, cut into three, cracked across (client/Catacombs drops it when stood on).
		for k = -1, 1 do
			local sa, sl = if alongX then k * 3 else 0, if alongX then 0 else k * 3
			put(out, f, "Crack", "Block", sa, -0.5, sl, if alongX then 3 else cw - 0.2, 1, if alongX then cl - 0.2 else 3, "#5c5446", "Slate", { solid = true, tag = `crumble:1:{i},{j}`, rz = (hash(seed, k, 5) - 0.5) * 0.03 })
		end
		for k = 1, 5 do
			put(out, f, "CrackLine", "Block", (hash(seed, k, 6) - 0.5) * cw * 0.8, 0.01, (hash(seed, k, 7) - 0.5) * cl * 0.8, 0.12, 0.02, 2 + hash(seed, k, 8) * 3, "#1a1612", "SmoothPlastic", { ry = hash(seed, k, 9) * 3, tag = `crumble:1:{i},{j}`, fine = true })
		end
		-- A warning: bones scattered at the edge, a skull on a stick.
		put(out, f, "Stick", "Block", if alongX then -6.5 else HALF1 - 1, 1.6, if alongX then HALF1 - 1 else -6.5, 0.2, 3.2, 0.2, WOOD, "Wood", {})
		skull(out, f, if alongX then -6.5 else HALF1 - 1, 3.5, if alongX then HALF1 - 1 else -6.5, 0.85, BONE, 0, false)
	else
		put(out, f, "Floor", "Block", 0, -1, 0, CELL1, 2, CELL1, "#6e6656", "Slate", { solid = true })
		-- Flagstone joints (fine).
		for k = -1, 1 do
			put(out, f, "Joint", "Block", k * 6, 0.005, (hash(seed, k, 30) - 0.5) * 4, 0.15, 0.02, CELL1 * 0.6, "#4b453a", "SmoothPlastic", { fine = true })
		end
	end
	-- The ceiling: low and soot-black from old torches, a rib across the middle.
	put(out, f, "Ceiling", "Block", 0, H1 + 1, 0, CELL1, 2, CELL1, "#3d382f", "Limestone", { solid = true })
	if i == 0 and j == 0 then
		-- (The way in: the rib stops short of the carved lintel over the long stair.)
		put(out, f, "Rib", "Block", 1.5, H1 - 0.5, 0, CELL1 - 3, 1, 1.6, STONE_DARK, "Limestone", { fine = true })
	else
		put(out, f, "Rib", "Block", 0, H1 - 0.5, 0, if opens["1,0"] or opens["-1,0"] then 1.6 else CELL1, 1, if opens["1,0"] or opens["-1,0"] then CELL1 else 1.6, STONE_DARK, "Limestone", { fine = true })
	end
	-- Piers at the cell's corners, drawn once (each cell its +i+j corner; the edges theirs).
	local corners = { { 1, 1 } }
	if i == 0 then
		table.insert(corners, { -1, 1 })
	end
	if j == 0 then
		table.insert(corners, { 1, -1 })
	end
	if i == 0 and j == 0 then
		table.insert(corners, { -1, -1 })
	end
	for _, c in corners do
		put(out, f, "Pier", "Block", c[1] * CELL1 / 2, H1 / 2, c[2] * CELL1 / 2, 3, H1, 3, STONE_DARK, "Limestone", { solid = true })
	end
	-- Walls: the solid stone between cells, on this cell's +i and +j sides (and the edges).
	local function wallBetween(di: number, dj: number)
		local wa, wl = di * CELL1 / 2, dj * CELL1 / 2
		local alongX = dj ~= 0
		put(out, f, "Wall", "Block", wa, H1 / 2, wl, if alongX then CELL1 - 3 else CELL1 - HALF1 * 2 - 1, H1, if alongX then CELL1 - HALF1 * 2 - 1 else CELL1 - 3, STONE, "Limestone", { solid = true })
	end
	local function narrows(di: number, dj: number)
		-- An open side: the tunnel is narrower than the cell, so stone fills either side of it.
		local alongX = di ~= 0
		for _, e in { -1, 1 } do
			local wa, wl = if alongX then di * CELL1 / 2 else e * (HALF1 + (CELL1 / 2 - HALF1) / 2), if alongX then e * (HALF1 + (CELL1 / 2 - HALF1) / 2) else dj * CELL1 / 2
			put(out, f, "Wall", "Block", wa, H1 / 2, wl, if alongX then 3 else CELL1 / 2 - HALF1, H1, if alongX then CELL1 / 2 - HALF1 else 3, STONE, "Limestone", { solid = true })
		end
	end
	-- (Cell (0, 0)'s -i side is where the long stair comes down: open.)
	local entry = i == 0 and j == 0
	if entry then
		opens["-1,0"] = true
	end
	for _, d in DIRS do
		local mine = d[1] == 1 or d[2] == 1 or (d[1] == -1 and i == 0) or (d[2] == -1 and j == 0)
		if mine then
			if opens[`{d[1]},{d[2]}`] then
				narrows(d[1], d[2])
			else
				wallBetween(d[1], d[2])
			end
		end
	end
	-- The tunnels' sides: low banks of stacked bones (courses of femurs, a line of skulls on a ledge
	-- above), as in the real ossuary; on most arms, both sides, never over a cracked floor.
	if not crack then
		for k, d in DIRS do
			if not opens[`{d[1]},{d[2]}`] or (entry and d[1] == -1) or hash(seed, k, 70) > 0.7 then
				continue
			end
			for _, e in { -1, 1 } do
				-- A frame on the side wall: a along the arm, +l back into the tunnel.
				local px, pz = -d[2] * e, d[1] * e -- the side's outward direction (perpendicular)
				local bx, bz = f.x + d[1] * (HALF1 + 3.5) + px * HALF1, f.z + d[2] * (HALF1 + 3.5) + pz * HALF1
				local bf = frame(bx, y, bz, math.atan2(-px, -pz))
				local len = CELL1 / 2 - HALF1
				local bh = 2.6 + hash(seed, k * 2 + e, 71) * 0.8
				bank(out, bf, 0, bh / 2, 0.3, len, bh, 0.6)
				-- A stone coping along its top, long bones laid on it.
				put(out, bf, "BoneLedge", "Block", 0, bh + 0.12, 0.33, len, 0.24, 0.72, "#857b66", "Limestone", { fine = true })
				for b = 0, math.floor(len / 2.6) - 1 do
					bone(out, bf, -len / 2 + 1.4 + b * 2.6, bh + 0.39, 0.3 + (b % 2) * 0.15, 2.4, (hash(seed, k * 8 + b, 77) - 0.5) * 0.1, if b % 2 == 0 then BONE else BONE_OLD, true)
				end
				if hash(seed, k * 2 + e, 72) < 0.4 then
					-- (At the bank's end, clear of the bones on its coping.)
					local sa = len / 2 - 0.75
					skull(out, bf, sa, bh + 0.8, 0.4, 0.78 + hash(seed, k * 4 + e, 73) * 0.1, if hash(seed, k + e, 74) < 0.4 then BONE_OLD else BONE, (hash(seed, k, 75) - 0.5) * 0.4, true)
				end
			end
		end
	end
	-- Inside the cell, the stone round the tunnel: the cell is a cross of tunnels HALF1 wide, so
	-- each corner quarter between two open or closed sides is solid stone (one block per corner).
	for _, c in { { 1, 1 }, { 1, -1 }, { -1, 1 }, { -1, -1 } } do
		local q = (CELL1 / 2 - HALF1 - 1.5)
		put(out, f, "Stone", "Block", c[1] * (HALF1 + q / 2), H1 / 2, c[2] * (HALF1 + q / 2), q, H1, q, STONE, "Limestone", { solid = true })
	end
	-- Dress each closed side's inner face (the tunnel's end or side), a frame with +l into the cell.
	local dressed = 0
	for k, d in DIRS do
		if opens[`{d[1]},{d[2]}`] then
			continue
		end
		-- The face is at HALF1 from the middle: the closed side's end of the tunnel cross.
		local yaw = math.atan2(-d[1], -d[2]) -- +l points from the wall back into the cell
		local fx, fz = f.x + d[1] * HALF1, f.z + d[2] * HALF1
		local wf = frame(fx, y, fz, yaw)
		put(out, wf, "Face", "Block", 0, H1 / 2, -0.5, HALF1 * 2, H1, 1, STONE, "Limestone", { solid = true })
		-- (The way down's cell: its -z face carries the DEEPER sign (level1Extras), kept clear.)
		if i == m.exit[1] and j == m.exit[2] and d[1] == 0 and d[2] == -1 then
			dressed += 1
			continue
		end
		local roll = hash(seed, k, 20)
		if roll < 0.62 then
			boneWall(out, wf, HALF1 * 2 - 0.4, 8.4, seed * 7 + k, roll < 0.25)
		elseif roll < 0.74 then
			-- A niche cut into the rock: a skull on a ledge and candles.
			put(out, wf, "Niche", "Block", 0, 4.6, -0.2, 3.4, 3.6, 0.6, "#1c1915", "Limestone", {})
			put(out, wf, "Ledge", "Block", 0, 2.9, 0.2, 3.8, 0.35, 0.9, STONE_DARK, "Limestone", {})
			skull(out, wf, 0, 3.6, 0.1, 1.0, BONE, 0, false)
			candle(out, wf, -1.2, 3.07, 0.3, 0.9, true, true)
			candle(out, wf, 1.3, 3.07, 0.25, 0.6, true, true)
			put(out, wf, "Glow", "Block", 0, 4, 0.6, 0.2, 0.2, 0.2, "#000000", "SmoothPlastic", { t = 1, light = { colour = "#ffb357", range = 14, brightness = 0.9, flicker = true } })
		elseif roll < 0.84 then
			plaque(out, wf, 0, 6.4, Catacombs.SIGNS[1 + math.floor(hash(seed, k, 21) * #Catacombs.SIGNS) % #Catacombs.SIGNS])
			boneWall(out, wf, HALF1 * 2 - 0.4, 4.2, seed * 7 + k, false)
		else
			-- A collapse: rubble against the wall and a timber prop.
			rubble(out, wf, 0, 1.4, seed + k, 6)
			put(out, wf, "Prop", "Block", -2.5, H1 / 2, 0.6, 0.8, H1, 0.8, WOOD, "Wood", { rz = 0.05, solid = true })
		end
		dressed += 1
		-- Soot streaks over a lit wall, drawn in.
		if hash(seed, k, 22) < 0.3 then
			put(out, wf, "Soot", "Block", (hash(seed, k, 23) - 0.5) * 5, H1 - 2, 0.02, 1.6, 4, 0.05, SOOT, "SmoothPlastic", { t = 0.35, fine = true })
		end
	end
	-- Light: a torch on about half the cells (pools of light with dark between); the rest a faint
	-- glow so it's never pitch black.
	local lit = hash(seed, 40, 1) < 0.5 or (i == 0 and j == 0)
	if lit and dressed > 0 then
		for _, d in DIRS do
			if not opens[`{d[1]},{d[2]}`] then
				local yaw = math.atan2(-d[1], -d[2])
				-- On whatever face is really there: a bone bank's, 0.6 out, where this wall has one
				-- behind the torch, else the wall's own (at 0.6 out everywhere, a third of them hung
				-- in the air; at the wall everywhere, the rest were buried in bones).
				local w0 = frame(f.x + d[1] * HALF1, y, f.z + d[2] * HALF1, yaw)
				local cy0, sy0 = math.cos(yaw), math.sin(yaw)
				-- Along the wall: its usual side, else the other, else further out, so it never
				-- hangs over a plaque or a collapse's prop.
				local s0 = if hash(seed, 41, 1) < 0.5 then -1 else 1
				local ta: number? = nil
				for _, try in { s0 * 3, -s0 * 3, s0 * 4.3, -s0 * 4.3 } do
					local tx, tz = w0.x + try * cy0 + 0.5 * sy0, w0.z - try * sy0 + 0.5 * cy0
					local blocked = false
					for _, q in out do
						if (q.n == "Plaque" or q.n == "PlaqueRim" or q.n == "Prop" or q.n == "Niche" or q.n == "Ledge") and math.abs(q.y - (y + 6.5)) < q.h / 2 + 1.6 and (tx - q.x) ^ 2 + (tz - q.z) ^ 2 < (math.max(q.w, q.d) / 2 + 0.8) ^ 2 then
							blocked = true
							break
						end
					end
					if not blocked then
						ta = try
						break
					end
				end
				if not ta then
					continue -- (a wall-wide plaque: the torch goes on the next wall round)
				end
				local px, pz = w0.x + ta * cy0 + 0.3 * sy0, w0.z - ta * sy0 + 0.3 * cy0
				local out0 = 0
				for _, q in out do
					if q.n == "BoneBank" and math.abs(q.y - (y + 6.2)) < q.h / 2 then
						local dx, dz = px - q.x, pz - q.z
						-- (In the bank's own axes: x is (r1, r7), z is (r3, r9) in world.)
						local u, v = dx * q.r[1] + dz * q.r[7], dx * q.r[3] + dz * q.r[9]
						if math.abs(u) < q.w / 2 and math.abs(v) < q.d / 2 + 0.05 then
							out0 = 0.6
							break
						end
					end
				end
				local wf = frame(f.x + d[1] * (HALF1 - out0), y, f.z + d[2] * (HALF1 - out0), yaw)
				torch(out, wf, ta, 7.4)
				break
			end
		end
	else
		put(out, f, "Fill", "Block", 0, H1 - 1, 0, 0.2, 0.2, 0.2, "#000000", "SmoothPlastic", { t = 1, light = { colour = "#8a7a5a", range = 24, brightness = 0.3 } })
	end
	-- Dust drifting down here and there.
	if hash(seed, 50, 1) < 0.35 then
		put(out, f, "Dust", "Block", 0, H1 - 0.5, 0, 6, 0.2, 6, "#000000", "SmoothPlastic", { t = 1, fx = "dust" })
	end
	-- Scattered bones on the floor (fine).
	if hash(seed, 60, 1) < 0.5 and not crack then
		for k = 1, 3 do
			bone(out, f, (hash(seed, k, 61) - 0.5) * 6, 0.15, (hash(seed, k, 62) - 0.5) * 6, 1.6 + hash(seed, k, 63), hash(seed, k, 64) * 3, BONE_OLD, true)
		end
	end
	-- A checkpoint shrine: a stone altar against a closed side (the tunnel stays clear to walk, and
	-- the checkpoint's spot in the middle is free floor), a half ring of candles in front, a skull in
	-- a crown of bones on top; Elias's first two pages lean on the first two altars.
	for n, c in m.shrines do
		if c[1] == i and c[2] == j then
			local di, dj = Catacombs.shrineSide(i, j)
			local g = frame(f.x + di * 3.2, f.y, f.z + dj * 3.2, math.atan2(-di, -dj))
			put(out, g, "Altar", "Block", 0, 1.1, 0, 3, 2.2, 2.2, "#9a907b", "Limestone", { solid = true })
			put(out, g, "AltarTop", "Block", 0, 2.35, 0, 3.4, 0.3, 2.6, "#7e7562", "Limestone", {})
			skull(out, g, 0, 3.05, 0, 1.1, BONE, 0, false)
			for k = 0, 6 do
				local ang = k * math.pi / 6
				candle(out, g, math.cos(ang) * 2.7, 0, math.sin(ang) * 2.2 + 0.2, 1.1 + (k % 3) * 0.3, true, k % 2 == 1)
			end
			put(out, g, "ShrineGlow", "Block", 0, 4, 1, 0.2, 0.2, 0.2, "#000000", "SmoothPlastic", { t = 1, light = { colour = "#ffc067", range = 20, brightness = 1.2, flicker = true } })
			put(out, f, "CheckRing", "Cylinder", 0, 0.03, 0, 0.06, 8.6, 8.6, "#e8c36a", "SmoothPlastic", { rz = HALF_PI, t = 0.45, tag = `check:1:{n + 1}` })
			if n <= 2 then
				page(out, g, 0, 1.1, 1.16, Catacombs.JOURNAL[n], 2.4, 1.6)
			end
		end
	end
	return out
end

-- Level 1's fixed pieces: the stair down from the gate at the way in, the way down at the exit.
-- A level's prize chest (Kegan, 2026-12-18: "No claim?"): an iron-bound chest beside the way
-- down, gold spilling at its foot and lit gold, and a stone tablet behind it naming exactly what
-- the level gives. Reaching it is reaching the way down (the quest's last step is within reach),
-- so walking up to it claims the prize; client/Catacombs opens its lid once the level is done.
-- f: on the floor at the chest's middle, +l toward the player.
local function prizeChest(out: { Piece }, f: Frame, level: number, prize: string)
	local tag = `chest:cata{level}`
	local wood, band, gold = "#5a2e1c", "#2c2a28", "#d9a93a"
	put(out, f, "ChestBase", "Block", 0, 0.8, 0, 3, 1.6, 1.8, wood, "WoodPlanks", { solid = true })
	put(out, f, "ChestTrim", "Block", 0, 0.08, 0, 3.15, 0.16, 1.95, band, "Metal", { fine = true })
	-- The lid: a rounded top (the part that swings open), banded like the base.
	put(out, f, "ChestLid", "Block", 0, 1.85, 0, 3.05, 0.5, 1.85, wood, "WoodPlanks", { tag = tag })
	put(out, f, "LidRound", "Cylinder", 0, 2.1, 0, 3.05, 0.9, 1.85, wood, "WoodPlanks", { tag = tag })
	for _, e in { -1.05, 1.05 } do
		put(out, f, "ChestBand", "Block", e, 0.8, 0, 0.26, 1.64, 1.86, band, "Metal", { fine = true })
		put(out, f, "LidBand", "Cylinder", e, 2.1, 0, 0.26, 0.96, 1.9, band, "Metal", { tag = tag, fine = true })
	end
	put(out, f, "Lock", "Block", 0, 1.45, 0.93, 0.6, 0.7, 0.1, gold, "Metal", { fine = true })
	put(out, f, "Keyhole", "Block", 0, 1.4, 0.99, 0.1, 0.26, 0.04, "#1a1208", "SmoothPlastic", { fine = true })
	-- Gold spilling out at its foot.
	for k = 0, 6 do
		local ang = hash(level, k, 61) * math.pi - HALF_PI
		local r = 0.3 + hash(level, k, 62) * 1.1
		put(out, f, "Coin", "Cylinder", math.sin(ang) * r * 1.4, 0.05 + (k % 3) * 0.08, 1.25 + math.cos(ang) * r * 0.5, 0.08, 0.5, 0.5, gold, "Metal", { rz = HALF_PI + (hash(level, k, 63) - 0.5) * 0.3, fine = true })
	end
	put(out, f, "ChestGlow", "Block", 0, 3.2, 0.6, 0.2, 0.2, 0.2, "#000000", "SmoothPlastic", { t = 1, light = { colour = "#ffc45a", range = 14, brightness = 1.2 } })
	-- The tablet behind it: what you win, carved and gilded.
	put(out, f, "PrizeStone", "Block", 0, 1.4, -1.55, 4.2, 2.8, 0.6, "#6e6656", "Limestone", { solid = true })
	put(out, f, "Prize", "Block", 0, 3.95, -1.55, 4.2, 2.3, 0.6, "#8f8571", "Limestone", { text = prize, textFace = "Back", tc = "#4a3208", font = "serif" })
	put(out, f, "PrizeCap", "Block", 0, 5.2, -1.55, 4.6, 0.25, 0.8, "#6e6656", "Limestone", { fine = true })
	put(out, f, "PrizeTitle", "Block", 0, 5.55, -1.55, 2.4, 0.45, 0.62, gold, "Metal", { text = "PRIZE", textFace = "Back", tc = "#3a2406", font = "serif", fine = true })
end

local function level1Extras(): { Piece }
	local out: { Piece } = {}
	local x, y, z = W(1, 0, 0, 0)
	-- The way in: a long stair coming down out of the rock past cell (0, 0)'s -x side (open), a
	-- carved lintel with the ossuary's warning where it meets the maze.
	local f = frame(x - CELL1 / 2, y, z, -HALF_PI) -- a across (toward -z... ), l along -x up the stair
	put(out, f, "Landing", "Block", 0, -1, 3, HALF1 * 2, 2, 6, "#6e6656", "Slate", { solid = true })
	for k = 0, 9 do
		put(out, f, "Step", "Block", 0, (1 + k) / 2, 6.8 + k * 1.6, HALF1 * 2, 1 + k, 1.6, "#6e6656", "Slate", { solid = true })
		put(out, f, "StepEdge", "Block", 0, 1.0 + k * 1.0 - 0.05, 6.1 + k * 1.6, HALF1 * 2 - 0.4, 0.12, 0.25, "#4b453a", "Slate", { fine = true })
	end
	for _, e in { -1, 1 } do
		-- (Its ends just inside the walls it meets, not flush with their faces.)
		-- (From the maze's wall's back face on, never along its face: the two fought, 2026-12-18.)
		put(out, f, "StairWall", "Block", e * (HALF1 + 0.5), 9, 11.725, 1, 22, 20.45, STONE_DARK, "Limestone", { solid = true })
		-- Bones stacked up the stair's sides, stepping up with it.
		for k = 0, 4 do
			bank(out, f, e * (HALF1 - 0.3), 1.2 + k * 2, 7.5 + k * 3.2, 0.6, 2.4, 3.2, { solid = false, face = if e == 1 then "left" else "right", texFaces = { if e == 1 then "Left" else "Right", "Top", "Front", "Back" } })
		end
	end
	put(out, f, "StairRoof", "Block", 0, 21, 11, HALF1 * 2 + 2, 1, 22, "#3d382f", "Limestone", { solid = true })
	put(out, f, "StairEnd", "Block", 0, 13, 22.5, HALF1 * 2 + 2, 26, 1, "#0d0b09", "Slate", { solid = true })
	put(out, f, "Lintel", "Block", 0, H1 - 1, -0.4, HALF1 * 2, 2, 1.2, "#9a907b", "Limestone", { text = Catacombs.SIGNS[1], textFace = "Front", tc = "#1e1a15", font = "serif" })
	torch(out, frame(x - CELL1 / 2 + 2, y, z - HALF1 + 0.6, 0), 0, 7)
	-- The way out: back up the stair (client/Catacombs: E at its foot).
	Catacombs.L1_OUT = spot(1, -CELL1 / 2 - 4, 3, 0)
	-- The way down at the exit: a round shaft with a spiral of steps going down into the dark, a
	-- ring of skulls round its rim and a carved sign.
	local m = Catacombs.maze()
	local ei, ej = cell1(m.exit[1], m.exit[2])
	local ef = frame(x + ei, y, z + ej, 0)
	put(out, ef, "ShaftRim", "Cylinder", 0, 0.3, 0, 0.6, 9, 9, "#9a907b", "Limestone", { rz = HALF_PI, solid = false })
	put(out, ef, "ShaftDark", "Cylinder", 0, 0.32, 0, 0.6, 7.6, 7.6, "#000000", "SmoothPlastic", { rz = HALF_PI })
	for k = 0, 9 do
		local ang = k * math.pi / 5
		-- (Not where the prize chest stands, on the rim's -z side.)
		if math.sin(ang) < -0.8 then
			continue
		end
		skull(out, ef, math.cos(ang) * 4.4, 0.95, math.sin(ang) * 4.4, 0.8, BONE, -ang + HALF_PI, k % 2 == 1)
	end
	for k = 0, 3 do
		local ang = k * HALF_PI + math.pi / 4
		candle(out, ef, math.cos(ang) * 5.6, 0, math.sin(ang) * 5.6, 1.4, true, false)
	end
	put(out, ef, "ShaftGlow", "Block", 0, -3, 0, 0.2, 0.2, 0.2, "#000000", "SmoothPlastic", { t = 1, light = { colour = "#3f6f8f", range = 14, brightness = 0.8 } })
	put(out, ef, "ShaftSign", "Block", 0, 8.4, -HALF1 + 0.15, 6, 1.6, 0.3, "#9a907b", "Limestone", { text = "DEEPER", textFace = "Back", tc = "#1e1a15", font = "serif" })
	-- (Standing on the rim's lip, its tablet against the end wall.)
	prizeChest(out, frame(x + ei, y + 0.6, z + ej - 3.3, 0), 1, "BONE COLLECTOR TITLE + COINS + 10 GEMS")
	Catacombs.L1_DOWN = spot(1, ei, 3, ej)
	Catacombs.L1_CHEST = { x = x + ei, y = y + 0.6, z = z + ej - 3.3 }
	return out
end

-- ---------------------------------------------------------------------------------------------
-- Shared builders for the deeper levels: rooms with doorways, hops (the parkour), chains.

-- A room: floor, ceiling, four walls with doorways cut in. In level `level`'s frame, x0..x1 by
-- z0..z1, h high. doors: { side ("x0" | "x1" | "z0" | "z1"), at (along the wall, frame coord),
-- width, height? }. look: { floor, floorM, wall, wallM, ceil }. noFloor: leave the floor out (a
-- flooded or lava room draws its own).
export type Door = { side: string, at: number, width: number, height: number? }
-- A chain hanging from y0 down to y1 at (x, z) in a frame: links as thin alternating blocks.
local function chain(out: { Piece }, f: Frame, a: number, l: number, y0: number, y1: number, fine: boolean?)
	local n = math.max(1, math.floor((y0 - y1) / 0.8))
	for k = 0, n - 1 do
		local y = y0 - (k + 0.5) * (y0 - y1) / n
		-- (Every link on every detail: phones kept one in three and the chain read as floating bits.)
		put(out, f, "Link", "Block", a, y, l, if k % 2 == 0 then 0.12 else 0.45, 0.85, if k % 2 == 0 then 0.45 else 0.12, IRON, "Metal", {})
	end
end
Catacombs.chain = chain

-- An iron lantern hanging on a chain from the ceiling (y0) to y: a cage with a candle-lit glass,
-- a cap and a ring, and the warm light it throws.
local function lantern(out: { Piece }, f: Frame, a: number, l: number, y0: number, y: number, colour: string?, range: number?)
	chain(out, f, a, l, y0, y + 0.9, true)
	put(out, f, "LanternRing", "Cylinder", a, y + 0.95, l, 0.12, 0.5, 0.5, IRON, "Metal", { fine = true })
	put(out, f, "LanternCap", "Wedge", a, y + 0.7, l, 0.9, 0.35, 0.9, IRON, "Metal", {})
	put(out, f, "LanternGlass", "Block", a, y, l, 0.72, 1, 0.72, colour or "#ffc46b", "Neon", { t = 0.15, light = { colour = colour or "#ffb357", range = range or 20, brightness = 1.1, flicker = true } })
	for _, c in { { 1, 1 }, { 1, -1 }, { -1, 1 }, { -1, -1 } } do
		put(out, f, "LanternBar", "Block", a + c[1] * 0.38, y, l + c[2] * 0.38, 0.1, 1.05, 0.1, IRON, "Metal", { fine = true })
	end
	put(out, f, "LanternBase", "Block", a, y - 0.55, l, 0.9, 0.12, 0.9, IRON, "Metal", {})
end
Catacombs.lantern = lantern


type Room = { level: number, x0: number, z0: number, x1: number, z1: number, h: number, doors: { Door }, look: { [string]: string }, water: boolean, trap: boolean?, y: number? }
local ROOMS: { Room } = {}
local function room(out: { Piece }, level: number, x0: number, z0: number, x1: number, z1: number, h: number, doors: { Door }, look: { [string]: string }, noFloor: boolean?, noCeil: boolean?)
	table.insert(ROOMS, { level = level, x0 = x0, z0 = z0, x1 = x1, z1 = z1, h = h, doors = doors, look = look, water = noFloor == true })
	local ox, oy, oz = W(level, 0, 0, 0)
	local f = frame(ox, oy, oz, 0)
	local cx, cz, w, d = (x0 + x1) / 2, (z0 + z1) / 2, x1 - x0, z1 - z0
	if not noFloor then
		put(out, f, "Floor", "Block", cx, -1, cz, w + 2, 2, d + 2, look.floor, look.floorM, { solid = true })
	end
	if not noCeil then
		put(out, f, "Ceiling", "Block", cx, h + 1, cz, w + 2, 2, d + 2, look.ceil, look.wallM, { solid = true })
	end
	-- (Below the Bone Halls) soft fill lights about every 28 studs, low enough (9 up) to reach the floor, so no floor
	-- between the torches goes black.
	if level >= 2 then
		local nx, nz = math.max(1, math.round(w / 28)), math.max(1, math.round(d / 28))
		local fill = if level == 2 then "#7fa89f" elseif level == 3 then "#b09070" else "#d07050"
		for i = 1, nx do
			for j = 1, nz do
				put(out, f, "RoomFill", "Block", x0 + (i - 0.5) * w / nx, math.min(h - 2.5, 9), z0 + (j - 0.5) * d / nz, 0.2, 0.2, 0.2, "#000000", "SmoothPlastic", { t = 1, light = { colour = fill, range = 24, brightness = 0.8 } })
			end
		end
	end
	local T = 2
	for _, side in { "x0", "x1", "z0", "z1" } do
		local alongX = side == "z0" or side == "z1"
		local lo, hi = if alongX then x0 - T else z0 - T, if alongX then x1 + T else z1 + T
		local fixed = if side == "x0" then x0 - T / 2 elseif side == "x1" then x1 + T / 2 elseif side == "z0" then z0 - T / 2 else z1 + T / 2
		-- The gaps on this side, sorted.
		local gaps = {}
		for _, dr in doors do
			if dr.side == side then
				table.insert(gaps, dr)
			end
		end
		table.sort(gaps, function(a, b)
			return a.at < b.at
		end)
		local function seg(a0: number, a1: number, y0: number, y1: number)
			if a1 - a0 < 0.05 or y1 - y0 < 0.05 then
				return
			end
			local mid = (a0 + a1) / 2
			if alongX then
				put(out, f, "Wall", "Block", mid, (y0 + y1) / 2, fixed, a1 - a0, y1 - y0, T, look.wall, look.wallM, { solid = true })
			else
				put(out, f, "Wall", "Block", fixed, (y0 + y1) / 2, mid, T, y1 - y0, a1 - a0, look.wall, look.wallM, { solid = true })
			end
		end
		local at = lo
		for _, g in gaps do
			local g0, g1 = g.at - g.width / 2, g.at + g.width / 2
			seg(at, g0, -2, h + 2)
			-- Over the doorway, and a stone frame round it.
			seg(g0, g1, g.height or 10, h + 2)
			at = g1
		end
		seg(at, hi, -2, h + 2)
	end
end
Catacombs.room = room

-- The detail pass over a level's rooms (after they're all drawn): every wall gets pilasters, a
-- plinth, damp streaks and (dungeon) manacles or (crypt) skull niches; the ceilings beams; the
-- floors flagstone seams, puddles, bones and rubble in the corners (not in trap rooms or over
-- water); cobwebs in the upper corners. All of it hugs the walls or lies flat, so no jump or trap
-- changes. kind: "dungeon" | "crypt" | "obsidian".
local WALL_ITEMS = { Bracket = true, TorchCup = true, Plaque = true, Page = true, LeverBase = true, Armour = true, Shields = true, Skull = true, IronMaiden = true, Rack = true, Bucket = true, Straw = true, Bar = true, PortBar = true, Table = true, Pillar = true, Coffin = true, CoffinHead = true, ChestBase = true, Dais = true, BoneBank = true, Island = true, Stone = true, Slab = true, TorchPlate = true, Bunk = true, WeaponRack = true, RackPost = true, Barrel = true, Crate = true, Brazier = true, Stocks = true }
local function dress(out: { Piece }, level: number, kind: string)
	-- What's already on the walls (torches, pages, levers...): nothing of the pass goes over them.
	local taken: { { number } } = {}
	for _, p in out do
		if WALL_ITEMS[p.n] then
			table.insert(taken, { p.x, p.z, math.max(p.w, p.d) / 2 })
		end
	end
	-- Rooms that share a side each build their own wall, so a neighbour's wall can stand in front
	-- of this room's wall face: things on a wall go on whichever face is really there.
	local walls: { Piece } = {}
	for _, p in out do
		if p.n == "Wall" and p.solid and math.abs(p.r[1]) > 0.999 and math.abs(p.r[9]) > 0.999 then
			table.insert(walls, p)
		end
	end
	local function inWall(x: number, y: number, z: number): boolean
		for _, p in walls do
			if math.abs(x - p.x) < p.w / 2 - 0.01 and math.abs(y - p.y) < p.h / 2 - 0.01 and math.abs(z - p.z) < p.d / 2 - 0.01 then
				return true
			end
		end
		return false
	end
	local function free(x: number, z: number, r: number): boolean
		for _, t in taken do
			local dx, dz = x - t[1], z - t[2]
			if dx * dx + dz * dz < (r + t[3] + 0.6) ^ 2 then
				return false
			end
		end
		return true
	end
	for ri, rm in ROOMS do
		if rm.level ~= level then
			continue
		end
		local ox, oy, oz = W(level, 0, 0, 0)
		oy += rm.y or 0
		local wall, ceil = rm.look.wall, rm.look.ceil
		local trim = shade(wall, if kind == "obsidian" then 1.6 else 0.82)
		local seed = level * 100 + ri
		local h = rm.h
		local sides = {
			{ side = "x0", x = rm.x0, z = (rm.z0 + rm.z1) / 2, yaw = HALF_PI, len = rm.z1 - rm.z0, sign = -1 },
			{ side = "x1", x = rm.x1, z = (rm.z0 + rm.z1) / 2, yaw = -HALF_PI, len = rm.z1 - rm.z0, sign = 1 },
			{ side = "z0", x = (rm.x0 + rm.x1) / 2, z = rm.z0, yaw = 0, len = rm.x1 - rm.x0, sign = 1 },
			{ side = "z1", x = (rm.x0 + rm.x1) / 2, z = rm.z1, yaw = math.pi, len = rm.x1 - rm.x0, sign = -1 },
		}
		for si, sd in sides do
			local f = frame(ox + sd.x, oy, oz + sd.z, sd.yaw)
			-- Door gaps, in this wall's a (along the wall, from its middle).
			local gaps = {}
			for _, dr in rm.doors do
				if dr.side == sd.side then
					local mid = if sd.side == "x0" or sd.side == "x1" then (rm.z0 + rm.z1) / 2 else (rm.x0 + rm.x1) / 2
					table.insert(gaps, { a = sd.sign * (dr.at - mid), half = dr.width / 2 + 1.2 })
				end
			end
			local cy, sy = math.cos(sd.yaw), math.sin(sd.yaw)
			-- How far in front of this side a neighbour's wall stands at a (0 when it doesn't).
			local function depth(a: number, y: number?): number
				local l = 0
				while l < 4 and inWall(f.x + a * cy + (l + 0.05) * sy, oy + (y or 2), f.z - a * sy + (l + 0.05) * cy) do
					l += 0.25
				end
				return l
			end
			local function push(a: number, y: number?): number
				local l = depth(a, y)
				return if l >= 4 then 0 else l
			end
			local function clear(a: number, half: number): boolean
				if math.abs(a) > sd.len / 2 - half then
					return false
				end
				-- (Not where the wall is a neighbour's side wall end on: solid right out into the room.)
				if depth(a - half) >= 4 or depth(a + half) >= 4 then
					return false
				end
				if not free(f.x + a * cy + 0.6 * sy, f.z - a * sy + 0.6 * cy, half) then
					return false
				end
				for _, g in gaps do
					if math.abs(a - g.a) < g.half + half then
						return false
					end
				end
				return true
			end
			-- Plinth along the foot, in runs between the doors.
			local step = 1
			local a = -sd.len / 2
			while a < sd.len / 2 do
				local b = a
				local pl = push(a + step / 2)
				while b < sd.len / 2 and clear(b + step / 2, step / 2) and push(b + step / 2) == pl do
					b += step
				end
				if b - a >= 2 then
					put(out, f, "Plinth", "Block", (a + b) / 2, 0.45, pl + 0.2, b - a, 0.9, 0.4, trim, rm.look.wallM, { fine = b - a < 8 })
					if kind ~= "obsidian" then
						put(out, f, "Damp", "Block", (a + b) / 2, 1.4, pl + 0.03, b - a, 1, 0.05, "#1d1b17", "SmoothPlastic", { t = 0.55, fine = true })
					end
					a = b
				else
					a = b + step
				end
			end
			-- Pilasters with a capital and a base, every ~11 studs.
			local n = math.floor(sd.len / 11)
			for k = 1, n - 1 do
				local pa = -sd.len / 2 + k * sd.len / n
				if not clear(pa, 1.3) then
					continue
				end
				local pp = push(pa, h / 2)
				put(out, f, "Pilaster", "Block", pa, h / 2, pp + 0.35, 1.8, h, 0.7, trim, rm.look.wallM, { solid = true })
				put(out, f, "PilasterCap", "Block", pa, h - 0.5, pp + 0.55, 2.4, 0.6, 1.1, shade(trim, 1.12), rm.look.wallM, { fine = true })
				put(out, f, "PilasterBase", "Block", pa, 0.6, pp + 0.55, 2.4, 1.2, 1.1, shade(trim, 0.9), rm.look.wallM, { fine = true })
				local r = hash(seed, si * 10 + k, 1)
				if kind == "obsidian" then
					-- A crack down the pilaster's face glowing from within: three short lengths
					-- zig-zagging, end to end, in the stone's face.
					local cy, cx = h * 0.8, pa + (r - 0.5) * 0.4
					for q = 1, 3 do
						local len = h * (0.14 + hash(seed, si * 10 + k, 20 + q) * 0.1)
						local ang = (if q % 2 == 0 then 1 else -1) * (0.25 + hash(seed, si * 10 + k, 30 + q) * 0.3)
						local dx, dy = -math.sin(ang) * len, -math.cos(ang) * len
						put(out, f, "Vein", "Block", cx + dx / 2, cy + dy / 2, pp + 0.71, 0.14, len + 0.1, 0.04, "#e8481a", "Neon", { t = 0.3, rz = ang, fine = q > 1 })
						cx += dx
						cy += dy
					end
				end
				-- Between this pilaster and the next: a feature, by turns.
				local ma = pa + sd.len / n / 2
				if not clear(ma, 2.4) then
					continue
				end
				local pm = push(ma, 6)
				if kind == "dungeon" then
					if r < 0.35 then
						-- Manacles: two short chains with cuffs.
						for _, e in { -0.8, 0.8 } do
							put(out, f, "Staple", "Block", ma + e, 6.6, pm + 0.15, 0.4, 0.4, 0.3, IRON, "Metal", { fine = true })
							chain(out, f, ma + e, pm + 0.3, 6.4, 4.6, true)
							put(out, f, "Cuff", "Cylinder", ma + e, 4.4, pm + 0.35, 0.3, 0.6, 0.6, IRON, "Metal", { fine = true })
						end
					elseif r < 0.6 then
						-- A barred window to nowhere: a stone frame (sill, lintel, jambs) standing out of
						-- the wall round a dark recess, iron bars across it. (Kegan, 2026-12-21: on
						-- phones the bars were left out and it read as a random dark cube.)
						put(out, f, "Slot", "Block", ma, 8.4, pm + 0.03, 2.4, 1.4, 0.06, "#120e0b", "SmoothPlastic", {})
						put(out, f, "SlotSill", "Block", ma, 7.55, pm + 0.25, 3, 0.3, 0.5, shade(trim, 1.1), rm.look.wallM, {})
						put(out, f, "SlotLintel", "Block", ma, 9.25, pm + 0.2, 3, 0.3, 0.4, shade(trim, 1.1), rm.look.wallM, {})
						for _, e in { -1, 1 } do
							put(out, f, "SlotJamb", "Block", ma + e * 1.3, 8.4, pm + 0.18, 0.4, 1.4, 0.36, trim, rm.look.wallM, {})
						end
						put(out, f, "SlotRail", "Block", ma, 8.4, pm + 0.12, 2.2, 0.14, 0.12, IRON, "Metal", {})
						for b = -1, 1 do
							put(out, f, "SlotBar", "Cylinder", ma + b * 0.55, 8.4, pm + 0.12, 1.4, 0.16, 0.16, IRON, "Metal", { rz = HALF_PI })
						end
					elseif r < 0.8 then
						-- Tally marks scratched by a prisoner.
						for t = 0, 4 do
							put(out, f, "Tally", "Block", ma - 0.8 + t * 0.32, 4.2, pm + 0.04, 0.08, 1, 0.04, "#8f877a", "SmoothPlastic", { rz = if t == 4 then 1.1 else 0.05, fine = true })
						end
						for t = 0, 2 do
							put(out, f, "Tally", "Block", ma + 0.9 + t * 0.32, 4.2, pm + 0.04, 0.08, 1, 0.04, "#8f877a", "SmoothPlastic", { rz = 0.05, fine = true })
						end
					end
				elseif kind == "crypt" then
					if r < 0.55 then
						-- A burial niche: dark recess, a skull and two crossed bones on its sill.
						put(out, f, "Niche", "Block", ma, 7.2, pm + 0.04, 2.8, 2.2, 0.06, "#0f0d0a", "SmoothPlastic", {})
						put(out, f, "NicheSill", "Block", ma, 6, pm + 0.3, 3.2, 0.25, 0.6, shade(trim, 1.15), rm.look.wallM, {})
						put(out, f, "NicheArch", "Block", ma, 8.45, pm + 0.3, 3.2, 0.3, 0.6, shade(trim, 1.15), rm.look.wallM, {})
						skull(out, f, ma, 6.55, pm + 0.4, 0.75, BONE_OLD, (r - 0.3) * 0.6, false)
					else
						put(out, f, "Moss", "Block", ma, 1.6 + r * 2, pm + 0.05, 2 + r * 3, 1.2 + r, 0.08, "#2c3f28", "Grass", { t = 0.15, fine = true })
					end
				else
					-- Obsidian: a skull sconce with a flame.
					if r < 0.5 then
						skull(out, f, ma, 7, pm + 0.5, 1, "#bfb294", 0, true)
						put(out, f, "SconceFlame", "Egg", ma, 7.95, pm + 0.6, 0.5, 0.9, 0.5, "#ff7a2a", "Neon", { fx = "flame", fine = true })
					end
				end
			end
			-- Cobwebs in this wall's upper left corner (each corner gets one from one wall).
			if kind ~= "obsidian" and hash(seed, si, 7) < 0.7 then
				put(out, f, "Cobweb", "Block", -sd.len / 2 + 1.1, h - 1.1, 1.1 + push(-sd.len / 2 + 1.1, h - 1.1), 3, 2.2, 0.04, "#d8d2c6", "SmoothPlastic", { ry = -math.pi / 4, t = 0.7, fine = true })
			end
		end
		-- Ceiling beams across the short way (dungeon timber, crypt and obsidian stone ribs).
		local alongX = (rm.x1 - rm.x0) < (rm.z1 - rm.z0)
		local span = if alongX then rm.x1 - rm.x0 else rm.z1 - rm.z0
		local run = if alongX then rm.z1 - rm.z0 else rm.x1 - rm.x0
		local nb = math.floor(run / 9)
		local f0 = frame(ox, oy, oz, 0)
		for k = 1, nb - 1 do
			local t = (if alongX then rm.z0 else rm.x0) + k * run / nb
			local bc = if kind == "dungeon" then "#3b2a1c" else shade(trim, 1.05)
			local bm = if kind == "dungeon" then "WoodPlanks" else rm.look.wallM
			if alongX then
				put(out, f0, "Beam", "Block", (rm.x0 + rm.x1) / 2, h - 0.6, t, span, 1.2, 1.2, bc, bm, {})
			else
				put(out, f0, "Beam", "Block", t, h - 0.6, (rm.z0 + rm.z1) / 2, 1.2, 1.2, span, bc, bm, {})
			end
		end
		-- The floor: flagstone seams, puddles, bones and rubble in the corners.
		if rm.water or rm.trap then
			continue
		end
		local w, d = rm.x1 - rm.x0, rm.z1 - rm.z0
		if kind ~= "obsidian" then
			for k = 1, math.floor(w / 4) - 1 do
				put(out, f0, "Seam", "Block", rm.x0 + k * w / math.floor(w / 4), 0.01, (rm.z0 + rm.z1) / 2, 0.12, 0.02, d, "#24211d", "SmoothPlastic", { fine = true })
			end
			for k = 1, math.floor(d / 4) - 1 do
				put(out, f0, "Seam", "Block", (rm.x0 + rm.x1) / 2, 0.01, rm.z0 + k * d / math.floor(d / 4), w, 0.02, 0.12, "#24211d", "SmoothPlastic", { fine = true })
			end
		end
		local area = w * d
		for k = 1, math.clamp(math.floor(area / 500), 1, 8) do
			local px, pz = rm.x0 + 4 + hash(seed, k, 21) * (w - 8), rm.z0 + 4 + hash(seed, k, 22) * (d - 8)
			local pw = 2 + hash(seed, k, 23) * 4
			put(out, f0, "Puddle", "Cylinder", px, 0.03, pz, 0.04, pw, pw * 0.7, if kind == "obsidian" then "#3a0a06" else "#14181a", if kind == "obsidian" then "Neon" else "Glass", { rz = HALF_PI, ry = hash(seed, k, 24) * 3, t = if kind == "obsidian" then 0.4 else 0.25, fine = true })
		end
		for c, cn in { { rm.x0 + 2.4, rm.z0 + 2.4 }, { rm.x1 - 2.4, rm.z0 + 2.4 }, { rm.x0 + 2.4, rm.z1 - 2.4 }, { rm.x1 - 2.4, rm.z1 - 2.4 } } do
			-- (Not in a doorway's way.)
			local blocked = false
			for _, dr in rm.doors do
				local along = if dr.side == "x0" or dr.side == "x1" then cn[2] else cn[1]
				if math.abs(along - dr.at) < dr.width / 2 + 3 then
					blocked = true
				end
			end
			-- (Nor where a neighbour's wall stands in the corner.)
			for _, o in { { 0, 0 }, { 1.8, 0 }, { -1.8, 0 }, { 0, 1.8 }, { 0, -1.8 } } do
				if inWall(ox + cn[1] + o[1], oy + 0.5, oz + cn[2] + o[2]) then
					blocked = true
				end
			end
			-- (Nor where furniture already stands.)
			if not free(ox + cn[1], oz + cn[2], 1.6) then
				blocked = true
			end
			if blocked then
				continue
			end
			local r = hash(seed, c, 31)
			if r < 0.5 then
				rubble(out, f0, cn[1], cn[2], seed * 7 + c, 4, shade(wall, 1.1))
			end
			if kind ~= "obsidian" and r > 0.25 then
				bone(out, f0, cn[1] + (r - 0.5) * 2, 0.15, cn[2], 2.2, r * 3, BONE_OLD, true)
				if r > 0.6 then
					skull(out, f0, cn[1] - 0.6, 0.45, cn[2] + 0.5, 0.8, BONE_OLD, r * 5, true)
				end
			end
		end
	end
end

-- A hop: a thing to jump onto, its top at y. kinds: "start", "stone", "pillar", "crumble",
-- "check", "beam", "finish". (In the level's frame here; world in the lists.)
export type Hop = { kind: string, level: number, id: string, x: number, y: number, z: number, w: number, d: number, yaw: number }
local HOPS: { [number]: { Hop } } = {}
Catacombs.HOPS = HOPS
local function hops(level: number, prefix: string, list: { { any } }): { Hop }
	local made: { Hop } = {}
	for k, h in list do
		local x, y, z = W(level, h[2], h[4], h[3])
		table.insert(made, { kind = h[1], level = level, id = `{prefix}{k}`, x = x, y = y, z = z, w = h[5], d = h[6], yaw = h[7] or 0 })
	end
	HOPS[level] = HOPS[level] or {}
	for _, h in made do
		table.insert(HOPS[level], h)
	end
	return made
end


-- A coffin: lid, box, handles; lying along a (frame), its middle at (a, y, l).
local function coffin(out: { Piece }, f: Frame, a: number, y: number, l: number, yaw: number, colour: string?, tag: string?, solid: boolean?)
	local c = colour or "#4a3020"
	local g = frame(0, 0, 0, 0)
	local cy, sy = math.cos(f.yaw), math.sin(f.yaw)
	g.x, g.z, g.y, g.yaw = f.x + a * cy + l * sy, f.z - a * sy + l * cy, f.y + y, f.yaw + yaw
	put(out, g, "Coffin", "Block", 0, 0, 0, 6, 1.4, 2.2, c, "WoodPlanks", { tag = tag, solid = solid })
	put(out, g, "CoffinHead", "Block", 2.2, 0, 0, 1.6, 1.4, 2.6, c, "WoodPlanks", { tag = tag, solid = solid })
	put(out, g, "Lid", "Block", 0.4, 0.8, 0, 6.6, 0.25, 2.5, shade(c, 1.2), "WoodPlanks", { tag = tag, solid = solid })
	put(out, g, "Cross", "Block", 1.6, 0.97, 0, 1.8, 0.08, 0.3, "#a08850", "Metal", { tag = tag, fine = true })
	put(out, g, "Cross", "Block", 1.9, 0.97, 0, 0.3, 0.08, 1.1, "#a08850", "Metal", { tag = tag, fine = true })
	for _, e in { -1, 1 } do
		put(out, g, "Handle", "Block", -1, 0, e * 1.2, 1.4, 0.2, 0.15, "#7a6a3a", "Metal", { tag = tag, fine = true })
	end
end
Catacombs.coffin = coffin

-- The hops' pieces, in each level's look.
local function hopPieces(out: { Piece }, list: { Hop }, look: string)
	for _, h in list do
		local f = frame(h.x, h.y, h.z, h.yaw)
		local tag = if h.kind == "crumble" then `crumble:{h.level}:{h.id}` else nil
		if look == "crypt" then
			if h.kind == "pillar" then
				put(out, f, "Pillar", "Cylinder", 0, -6, 0, 12, h.w, h.w, "#5f6a60", "Slate", { rz = HALF_PI, solid = true })
				-- (Its top a little over the pillar's, not flush: flush tops flicker.)
				put(out, f, "PillarCap", "Cylinder", 0, -0.2, 0, 0.5, h.w + 0.6, h.w + 0.6, "#6d7a6e", "Slate", { rz = HALF_PI, solid = true })
				put(out, f, "Moss", "Cylinder", 0, -3.2, 0, 0.8, h.w + 0.1, h.w + 0.1, "#2e4a2a", "Grass", { rz = HALF_PI, fine = true })
			elseif h.kind == "crumble" then
				-- A tomb slab on a sunken coffin: it sinks when stood on.
				put(out, f, "Slab", "Block", 0, -0.5, 0, h.w, 1, h.d, "#7c7464", "Slate", { solid = true, tag = tag })
				put(out, f, "SlabCrack", "Block", 0, 0.01, 0, 0.12, 0.02, h.d * 0.8, "#2a2620", "SmoothPlastic", { ry = 0.6, tag = tag, fine = true })
				put(out, f, "Bubbles", "Block", 0, -1.4, 0, h.w, 0.2, h.d, "#000000", "SmoothPlastic", { t = 1, fx = "mist", tag = tag })
			elseif h.kind == "check" or h.kind == "start" or h.kind == "finish" then
				put(out, f, "Island", "Block", 0, -4, 0, h.w, 8, h.d, "#5a5448", "Slate", { solid = true })
				put(out, f, "IslandTop", "Block", 0, -0.1, 0, h.w + 0.4, 0.3, h.d + 0.4, "#6e6656", "Slate", { solid = true })
				if h.kind == "check" then
					put(out, f, "CheckRing", "Cylinder", 0, 0.08, 0, 0.06, math.min(h.w, h.d) - 1, math.min(h.w, h.d) - 1, "#3b625e", "SmoothPlastic", { rz = HALF_PI, t = 0.72, tag = `check:{h.level}:{h.id}` })
					candle(out, f, h.w / 2 - 2, 0.05, h.d / 2 - 1, 1.2, true, false)
					candle(out, f, -h.w / 2 + 2, 0.05, h.d / 2 - 1, 0.9, true, true)
					put(out, f, "CheckGlow", "Block", 0, 3, 0, 0.2, 0.2, 0.2, "#000000", "SmoothPlastic", { t = 1, light = { colour = "#ffc067", range = 18, brightness = 1, flicker = true } })
				end
			else
				-- A stepping stone: a broken grave marker or a tomb lid, just over the water.
				put(out, f, "Stone", "Block", 0, -2.5, 0, h.w, 5, h.d, "#6a6356", "Slate", { solid = true })
				put(out, f, "StoneTop", "Block", 0, -0.1, 0, h.w - 0.3, 0.25, h.d - 0.3, "#7a7262", "Slate", { solid = true, fine = true })
				put(out, f, "Slime", "Block", 0, -2.1, 0, h.w + 0.1, 0.6, h.d + 0.1, "#23382a", "Grass", { fine = true })
			end
		elseif look == "inferno" then
			if h.kind == "crumble" then
				put(out, f, "Basalt", "Block", 0, -0.75, 0, h.w, 1.5, h.d, "#2e2422", "Basalt", { solid = true, tag = tag })
				put(out, f, "HotCrack", "Block", 0, 0.01, 0, 0.18, 0.02, h.d * 0.9, "#ff5a1a", "Neon", { ry = 0.5, tag = tag })
				put(out, f, "HotCrack", "Block", 0.6, 0.01, 0.4, 0.14, 0.02, h.d * 0.5, "#ff5a1a", "Neon", { ry = -0.9, tag = tag, fine = true })
			elseif h.kind == "check" or h.kind == "start" or h.kind == "finish" then
				put(out, f, "Island", "Block", 0, -10, 0, h.w, 20, h.d, "#2a201d", "Basalt", { solid = true })
				-- (Its top a little over the island's and the floors' round it: level, they flickered.)
				put(out, f, "IslandTop", "Block", 0, -0.05, 0, h.w + 0.6, 0.3, h.d + 0.6, "#3a2c27", "Basalt", { solid = true })
				if h.kind == "check" then
					put(out, f, "CheckRing", "Cylinder", 0, 0.18, 0, 0.06, math.min(h.w, h.d) - 1.4, math.min(h.w, h.d) - 1.4, "#7d6038", "SmoothPlastic", { rz = HALF_PI, t = 0.6, tag = `check:{h.level}:{h.id}` })
					skull(out, f, h.w / 2 - 1.5, 0.5, h.d / 2 - 1.5, 1, "#d6c7a2", 0.5, false)
					put(out, f, "Brazier", "Cylinder", -h.w / 2 + 1.6, 1, -h.d / 2 + 1.6, 2, 1.6, 1.6, IRON, "Metal", { rz = HALF_PI })
					put(out, f, "BrazierFire", "Egg", -h.w / 2 + 1.6, 2.6, -h.d / 2 + 1.6, 0.84, 1.35, 0.84, "#ff8a2a", "Neon", { t = 0.5, fx = "flame", light = { colour = "#ff7a2a", range = 22, brightness = 1.4, flicker = true } })
				end
			else
				-- A basalt column out of the lava, its top cooled (no glowing band round its foot: it read as a flat orange strip; the lava's own light does that).
				put(out, f, "Column", "Block", 0, -9, 0, h.w, 18, h.d, "#2a201d", "Basalt", { solid = true, ry = 0.1 })
				put(out, f, "ColumnTop", "Block", 0, -0.12, 0, h.w + 0.2, 0.25, h.d + 0.2, "#3b2d28", "Basalt", { solid = true, fine = true })
				-- Shorter columns grown against it (basalt cools in clusters), well under its top, and
				-- the cooling cracks across the top, faintly hot.
				local seed = math.floor(h.x * 7 + h.z * 13)
				for k = 0, 2 do
					local ang = k * 2.1 + hash(seed, k, 1)
					local sw = h.w * (0.4 + hash(seed, k, 2) * 0.15)
					local top = -1.6 - hash(seed, k, 3) * 2.5
					local rr = h.w / 2 + sw * 0.2
					put(out, f, "Column", "Block", math.cos(ang) * rr, top - 7, math.sin(ang) * rr, sw, 14, sw, if k % 2 == 0 then "#2f2421" else "#261d1a", "Basalt", { ry = ang, solid = true })
					put(out, f, "ColumnTop", "Block", math.cos(ang) * rr, top + 0.05, math.sin(ang) * rr, sw + 0.1, 0.2, sw + 0.1, "#3b2d28", "Basalt", { ry = ang, fine = true })
				end
				put(out, f, "HotCrack", "Block", 0, 0.02, 0, 0.1, 0.03, h.d * 0.7, "#ff5a1a", "Neon", { ry = 0.6 + hash(seed, 4, 1), t = 0.3, fine = true })
				put(out, f, "HotCrack", "Block", h.w * 0.15, 0.02, 0, 0.08, 0.03, h.d * 0.4, "#ff5a1a", "Neon", { ry = -0.5, t = 0.3, fine = true })
			end
		end
	end
end

-- ---------------------------------------------------------------------------------------------
-- The long stairs down (Kegan, 2026-12-15: "go deeper like the real Paris catacombs"). Each level
-- below the first is reached by a real walk: a spiral stair in a round stone shaft, from the
-- height of the level above down to this one's floor, then a passage into its first room. (The
-- way down from the level above fades you onto the stair's top landing; walk the rest.)
-- Each shaft stands west of its level, a little further out each level, so no two touch.

export type Shaft = { level: number, cx: number, cz: number, h: number, n: number, rise: number, a0: number, step: number, top: Spot, boxes: { { number } } }
Catacombs.SHAFTS = {} :: { [number]: Shaft }
local SHAFT_R = 9.6 -- the shaft's inner wall
local NEWEL = 2.4 -- the stone post up its middle
local STEP_A = math.rad(15)

-- How deep under the city's streets a height is, in metres (a stud is about 0.28 m).
local function metresDown(y: number): number
	return math.floor((21 - y) * 0.28 + 0.5)
end

local function shaft(out: { Piece }, level: number, look: { [string]: string })
	local L, above = LEVELS[level], LEVELS[level - 1]
	local H = above.y - L.y -- the stair climbs the whole way to the level above's floor
	local cx, cz = -34 - (level - 2) * 26, 150
	local ox, oy, oz = W(level, 0, 0, 0)
	local f = frame(ox, oy, oz, 0)
	local wall, wallM, floorC, floorM = look.wall, look.wallM, look.floor, look.floorM
	local trim = shade(wall, 0.8)
	-- The passage from the shaft's foot east into the level (its first room's west door at z 150).
	local x0 = cx + SHAFT_R - 0.4
	put(out, f, "PassFloor", "Block", x0 / 2, -1, cz, -x0 + 0.5, 2, 9, floorC, floorM, { solid = true })
	put(out, f, "PassRoof", "Block", x0 / 2, 10.5, cz, -x0 + 0.5, 1, 9.8, look.ceil, wallM, { solid = true })
	for _, e in { -1, 1 } do
		put(out, f, "PassWall", "Block", x0 / 2, 5, cz + e * 4.5, -x0, 12, 1, wall, wallM, { solid = true })
		put(out, f, "PassPlinth", "Block", x0 / 2, 0.4, cz + e * 3.85, -x0, 0.8, 0.3, trim, wallM, { fine = true })
	end
	-- (The shaft's doorway: a lintel over it.)
	put(out, f, "DoorLintel", "Block", x0 - 0.5, 9.6, cz, 1, 1, 8.4, trim, wallM, {})
	for k = 0, math.floor(-x0 / 8) - 1 do
		local px = -4 - k * 8
		put(out, f, "PassRib", "Block", px, 9.6, cz, 1, 1, 9, trim, wallM, {})
		for _, e in { -1, 1 } do
			put(out, f, "PassPier", "Block", px, 4.8, cz + e * 3.7, 1, 9.6, 0.6, trim, wallM, { solid = true })
		end
	end
	-- (Between two of the passage's piers, like the plaque opposite: on x0 / 2 it hit a pier.)
	torch(out, frame(ox - 8 - 8 * math.floor(-x0 / 16), oy, oz + cz - 4, 0), 0, 6.5)
	-- (Between two of the passage's piers, not across one.)
	plaque(out, frame(ox - 8 - 8 * math.floor(-x0 / 16), oy, oz + cz + 4, math.pi), 0, 6, `{metresDown(L.y)} M BELOW VELORA`, 6, 1.6)
	-- The shaft: floor, ceiling, the round wall (16 faces; the foot's three face the passage and
	-- start above its doorway), the newel up the middle.
	local top = H + 12
	put(out, f, "ShaftFloor", "Cylinder", cx, -1, cz, 2, SHAFT_R * 2 + 2, SHAFT_R * 2 + 2, floorC, floorM, { rz = HALF_PI, solid = true })
	put(out, f, "ShaftCap", "Cylinder", cx, top + 1, cz, 2, SHAFT_R * 2 + 2, SHAFT_R * 2 + 2, look.ceil, wallM, { rz = HALF_PI, solid = true })
	for k = 0, 15 do
		local a = k / 16 * math.pi * 2
		local y0 = if k == 0 then 10 else -1
		local wf = frame(ox + cx + math.cos(a) * (SHAFT_R + 0.6), oy, oz + cz + math.sin(a) * (SHAFT_R + 0.6), -a - HALF_PI)
		put(out, wf, "ShaftWall", "Block", 0, (y0 + top) / 2, 0, 4.1, top - y0, 1.2, wall, wallM, { solid = true })
	end
	put(out, f, "Newel", "Cylinder", cx, top / 2, cz, top, NEWEL * 2, NEWEL * 2, shade(wall, 1.1), wallM, { rz = HALF_PI, solid = true })
	-- The steps: up anticlockwise from just past the foot's doorway, a rise each, their tops
	-- flush with the next (each slab overlaps its neighbour so there's never a gap underfoot).
	local a0 = math.rad(30)
	local n = math.ceil((H - 0.5) / 0.9)
	local rise = H / n
	local mid = (NEWEL + SHAFT_R) / 2
	for i = 1, n do
		local a = a0 + (i - 1) * STEP_A
		local y = i * rise
		local sx, sz = cx + math.cos(a) * mid, cz + math.sin(a) * mid
		put(out, f, "Step", "Block", sx, y - 0.6, sz, SHAFT_R - NEWEL + 0.2, 1.2, 2.9, floorC, floorM, { ry = -a, solid = true })
		put(out, f, "StepEdge", "Block", cx + math.cos(a - STEP_A / 2) * mid, y + 0.01, cz + math.sin(a - STEP_A / 2) * mid, SHAFT_R - NEWEL - 0.4, 0.04, 0.2, shade(floorC, 0.7), "SmoothPlastic", { ry = -(a - STEP_A / 2), fine = true })
		-- (The wall behind this step: the shaft is 16 flat faces, so it's further off at a corner.)
		local FACE = math.pi / 8
		local fa = math.floor(a / FACE + 0.5) * FACE
		local wr = SHAFT_R / math.cos(a - fa) - 0.05
		-- The handrail: a rope, one length from this step's rail point to the next one's so it
		-- runs unbroken up the whole stair, held off the wall on an iron arm every other step.
		-- (Kegan, 2026-12-21: loose lengths, each its own slope, floated like sticks.)
		local RR = SHAFT_R - 0.6
		local px, pz, py = cx + math.cos(a) * RR, cz + math.sin(a) * RR, y + 3.2
		if i < n then
			local a2 = a + STEP_A
			local qx, qz, qy = cx + math.cos(a2) * RR, cz + math.sin(a2) * RR, py + rise
			local dx, dz, dy = qx - px, qz - pz, qy - py
			local hz = math.sqrt(dx * dx + dz * dz)
			put(out, f, "Rail", "Cylinder", (px + qx) / 2, (py + qy) / 2, (pz + qz) / 2, math.sqrt(hz * hz + dy * dy) + 0.12, 0.2, 0.2, "#6b5232", "Fabric", { ry = -math.atan2(dz, dx), rz = math.atan2(dy, hz) })
		end
		if i % 2 == 1 then
			local arm = wr + 0.05 - RR
			local mr = RR + arm / 2
			put(out, f, "RailArm", "Block", cx + math.cos(a) * mr, py - 0.12, cz + math.sin(a) * mr, arm, 0.12, 0.12, IRON, "Metal", { ry = -a })
			put(out, f, "RailHook", "Cylinder", px, py - 0.05, pz, 0.1, 0.3, 0.3, IRON, "Metal", { ry = -a + HALF_PI, fine = true })
		end
		local r = hash(level, i, 91)
		-- Bones dropped on a step now and then.
		if r < 0.12 then
			bone(out, f, sx, y + 0.15, sz, 1.6, -a + (r - 0.5) * 0.3, BONE_OLD, true)
		end
	end
	-- The wall's dressing, one thing to a face, each in the middle of its face (the wall is 16 flat
	-- faces: anything hung across a corner stuck through the next face; Kegan, 2026-12-21), at the
	-- stair's height there: torches on stone corbels, skull niches, once a turn a carved depth
	-- mark like the old quarrymen's, moss.
	local FACE = math.pi / 8
	local aEnd = a0 + (n - 1) * STEP_A
	for j = 1, math.ceil((aEnd - a0) / FACE) + 2 do
		local fa = math.ceil(a0 / FACE) * FACE + (j - 1) * FACE
		if fa > aEnd - STEP_A then
			break
		end
		local y = ((fa - a0) / STEP_A + 1) * rise
		local wf = frame(ox + cx + math.cos(fa) * (SHAFT_R - 0.05), oy, oz + cz + math.sin(fa) * (SHAFT_R - 0.05), -fa - HALF_PI)
		local r = hash(level, j, 93)
		if j % 4 == 2 then
			torch(out, wf, 0, y + 6.6, nil, 22, { c = trim, m = wallM }) -- (its corbel clear above the handrail)
		elseif j % 16 == 9 then
			plaque(out, wf, 0, y + 5, `{metresDown(L.y + y)} M`, 3, 1.4)
		elseif r < 0.7 then
			put(out, wf, "Niche", "Block", 0, y + 5.2, 0.04, 2.2, 1.8, 0.06, "#0f0d0a", "SmoothPlastic", {})
			-- (Sill and skull on phones too: without them the recess read as a dark panel.)
			put(out, wf, "NicheSill", "Block", 0, y + 4.25, 0.3, 2.6, 0.2, 0.6, trim, wallM, {})
			skull(out, wf, (r - 0.4) * 0.6, y + 4.8, 0.4, 0.7, if r < 0.3 then BONE_OLD else BONE, (r - 0.4) * 0.8, false)
		elseif r > 0.85 then
			put(out, wf, "Moss", "Block", 0, y + 2.5, 0.05, 2.2, 3, 0.08, "#2c3f28", "Grass", { t = 0.2, fine = true })
		end
	end
	-- The newel carved with a band of skulls each turn.
	for k = 0, math.floor(H / 21) do
		local by = 8 + k * 21
		put(out, f, "NewelBand", "Cylinder", cx, by, cz, 0.6, NEWEL * 2 + 0.4, NEWEL * 2 + 0.4, trim, wallM, { rz = HALF_PI, fine = true })
	end
	-- The top landing, past the last step (a third of a turn), with the way back up.
	local an = a0 + (n - 1) * STEP_A
	for k = 1, 8 do
		local a = an + k * STEP_A
		put(out, f, "Landing", "Block", cx + math.cos(a) * mid, H - 0.6, cz + math.sin(a) * mid, SHAFT_R - NEWEL + 0.2, 1.2, 2.9, floorC, floorM, { ry = -a, solid = true })
	end
	local ta = an + 4.5 * STEP_A
	local topSpot = spot(level, cx + math.cos(ta) * mid, H + 3, cz + math.sin(ta) * mid, -ta - HALF_PI)
	local lf = frame(ox + cx + math.cos(ta) * (SHAFT_R - 0.05), oy, oz + cz + math.sin(ta) * (SHAFT_R - 0.05), -ta - HALF_PI)
	plaque(out, lf, 0, H + 8.4, `{n} STEPS DOWN`, 5, 1.6)
	put(out, lf, "Hatch", "Block", 0, H + 3.4, 0.1, 4, 6.8, 0.3, "#2a1c12", "WoodPlanks", {})
	put(out, lf, "HatchBand", "Block", 0, H + 4.8, 0.3, 4.2, 0.3, 0.2, IRON, "Metal", { fine = true })
	put(out, lf, "HatchBand", "Block", 0, H + 1.8, 0.3, 4.2, 0.3, 0.2, IRON, "Metal", { fine = true })
	put(out, f, "ShaftLight", "Block", cx, H * 0.5, cz, 0.2, 0.2, 0.2, "#000000", "SmoothPlastic", { t = 1, light = { colour = "#ffb357", range = 30, brightness = 0.6 } })
	local wx0, wy0, wz0 = W(level, 0, 0, 0)
	Catacombs.SHAFTS[level] = {
		level = level, cx = wx0 + cx, cz = wz0 + cz, h = H, n = n, rise = rise, a0 = a0, step = STEP_A, top = topSpot,
		-- (Where it counts as this level: the column round the spiral, its whole height, and the
		-- passage at its foot, only as high as the passage: the level above's own passage runs
		-- past over it.)
		boxes = {
			{ wx0 + cx - SHAFT_R - 2, wx0 + cx + SHAFT_R + 2, wz0 + cz - SHAFT_R - 2, wz0 + cz + SHAFT_R + 2, wy0 - 4, wy0 + top + 4 },
			{ wx0 + cx + SHAFT_R, wx0 + L.x0 + 2, wz0 + cz - 6, wz0 + cz + 6, wy0 - 4, wy0 + 16 },
		},
	}
	return topSpot
end

-- The walk down a level's stair (for the tests): top landing, round the spiral, out the foot.
function Catacombs.shaftWalk(level: number): { { x: number, z: number } }
	local sh = Catacombs.SHAFTS[level]
	local mid = (NEWEL + SHAFT_R) / 2
	local pts = { { x = sh.top.x, z = sh.top.z } }
	for i = sh.n, 1, -1 do
		local a = sh.a0 + (i - 1) * sh.step
		table.insert(pts, { x = sh.cx + math.cos(a) * mid, z = sh.cz + math.sin(a) * mid })
	end
	table.insert(pts, { x = sh.cx + math.cos(0.15) * mid, z = sh.cz + math.sin(0.15) * mid })
	table.insert(pts, { x = sh.cx + SHAFT_R + 2, z = sh.cz })
	return pts
end

-- ---------------------------------------------------------------------------------------------
-- Level 2: the Drowned Crypts. Water at y = 0 (the walkways' tops are at 0.5 and up); fall in and
-- the water drags you back to the last checkpoint.

local WATER2 = -1.2 -- under this (the player's feet), you're in
Catacombs.WATER2 = WATER2
local CRYPT = { floor = "#5a5448", floorM = "Slate", wall = "#4d4a40", wallM = "Limestone", ceil = "#2e2c26" }
local SWINGS: { { id: string, x: number, y: number, z: number, len: number, amp: number, period: number, phase: number, level: number? } } = {}
Catacombs.SWINGS = SWINGS
-- The Inferno's falling rocks: each falls every DROP_CYCLE seconds on its own beat; its shadow
-- grows for the first 70% of the cycle, then it drops and lies there a moment.
Catacombs.DROPS = {} :: { { id: string, x: number, y: number, z: number, phase: number } }
Catacombs.DROP_CYCLE, Catacombs.DROP_R = 4.4, 2.6
-- How far through its cycle a rock is at t (0..1).
function Catacombs.dropAt(d: { phase: number }, t: number): number
	return ((t / Catacombs.DROP_CYCLE) + d.phase) % 1
end
-- How high over its spot the rock is at t (0 lying there; nil: not there at all).
function Catacombs.dropHeight(d: { phase: number }, t: number): number?
	local u = Catacombs.dropAt(d, t)
	if u < 0.7 then
		return nil
	elseif u < 0.8 then
		local q = (0.8 - u) / 0.1
		return 40 * q * q
	elseif u < 0.95 then
		return 0
	end
	return nil
end
-- Whether the rock is coming down on its spot right now (the last of its fall).
function Catacombs.dropHits(d: { phase: number }, t: number): boolean
	local u = Catacombs.dropAt(d, t)
	return u >= 0.76 and u < 0.83
end
-- The bridge's chasing fire: where its front is, started at t0, now t (nil: not started yet).
function Catacombs.chaseFront(t0: number, t: number): number?
	local c = Catacombs.CHASE
	if not c or t - t0 < c.delay then
		return nil
	end
	return c.x0 + (t - t0 - c.delay) * c.speed
end

-- A mourner: a hooded stone figure with bowed head and clasped hands on a plinth standing out
-- of the water (frame +l the way it faces), a candle burning at its feet.
local function mourner(out: { Piece }, f: Frame, seed: number)
	local stone, dark = "#8a8676", "#6e6a5c"
	local K = 1.45 -- (half again life size: a monument, seen across the hall)
	local function sput(list: { Piece }, g: Frame, n: string, sh: string, a: number, y: number, l: number, w: number, h: number, d: number, c: string, m: string, o: { [string]: any }?): Piece
		return put(list, g, n, sh, a * K, y * K, l * K, w * K, h * K, d * K, c, m, o)
	end
	sput(out, f, "Plinth", "Block", 0, -0.15, 0, 2.6, 2.7, 2.6, dark, "Limestone", { solid = true })
	sput(out, f, "PlinthCap", "Block", 0, 1.32, 0, 3, 0.3, 3, stone, "Limestone", { fine = true })
	sput(out, f, "PlinthMoss", "Block", 0, -0.55, 0, 2.66, 0.7, 2.66, "#2b4426", "Grass", { fine = true })
	sput(out, f, "RobeFoot", "Cylinder", 0, 1.75, 0, 0.5, 1.9, 1.9, stone, "Limestone", { rz = HALF_PI, fine = true })
	sput(out, f, "Robe", "Egg", 0, 3.9, 0, 1.8, 4.6, 1.5, stone, "Limestone", { solid = true })
	sput(out, f, "Shoulders", "Egg", 0, 5.4, -0.05, 2.1, 0.9, 1.35, stone, "Limestone", {})
	sput(out, f, "Hood", "Egg", 0, 6.2, 0.05, 1.15, 1.4, 1.25, stone, "Limestone", { rx = 0.3 })
	sput(out, f, "HoodShadow", "Ball", 0, 6.0, 0.5, 0.62, 0.75, 0.3, "#1c1b17", "SmoothPlastic", { rx = 0.3, fine = true })
	sput(out, f, "Hands", "Egg", 0, 4.7, 0.72, 0.62, 0.5, 0.42, stone, "Limestone", { fine = true })
	for _, e in { -1, 1 } do
		sput(out, f, "Sleeve", "Egg", e * 0.42, 4.85, 0.55, 0.55, 0.9, 0.5, stone, "Limestone", { rz = e * 0.5, rx = -0.4, fine = true })
	end
	sput(out, f, "Lichen", "Block", 0.3, 3.2, 0.62, 0.7, 1.4, 0.06, "#4a5a3a", "Grass", { rx = -0.12, t = 0.3, fine = true })
	candle(out, f, 0.95 * K, 1.47 * K, K, 0.7 + hash(seed, 1, 1) * 0.4, true, true)
end
Catacombs.mourner = mourner

-- A stone sarcophagus sunk askew in the water, its carved lid cracked.
local function sunkTomb(out: { Piece }, f: Frame, a: number, l: number, yaw: number, tilt: number)
	local g = frame(f.x + a, f.y, f.z + l, yaw)
	put(out, g, "Tomb", "Block", 0, -0.6, 0, 7, 2.2, 3, "#6a6458", "Limestone", { rz = tilt, solid = true })
	put(out, g, "TombLid", "Block", -1.2, 0.68, 0, 4.4, 0.4, 3.3, "#7c7464", "Limestone", { rz = tilt, fine = false })
	put(out, g, "TombLid", "Block", 2.4, 0.5 + tilt * 2.2, 0.2, 2.6, 0.4, 3.3, "#7c7464", "Limestone", { rz = tilt + 0.12, ry = 0.08, fine = true })
	put(out, g, "TombCross", "Block", -1.2, 0.93, 0, 2.6, 0.06, 0.4, "#5a5448", "Limestone", { rz = tilt, fine = true })
	put(out, g, "TombCross", "Block", -1.2, 0.935, 0, 0.4, 0.06, 1.8, "#5a5448", "Limestone", { rz = tilt, fine = true })
end
Catacombs.sunkTomb = sunkTomb

local function level2(): { Piece }
	local out: { Piece } = {}
	local ox, oy, oz = W(2, 0, 0, 0)
	local f = frame(ox, oy, oz, 0)
	-- Hall A, where you come down: a dry crypt (x 0..60, z 110..190), shelves of skulls.
	room(out, 2, 0, 110, 60, 190, 18, { { side = "x1", at = 150, width = 10 }, { side = "x0", at = 150, width = 8, height = 10 } }, CRYPT)
	-- The long stair down from level 1 comes in through its -x wall (shaft()).
	local top2 = shaft(out, 2, CRYPT)
	Catacombs.L2_ARRIVE = spot(2, 6, 3, 150, -HALF_PI)
	Catacombs.L2_OUT = top2
	-- Hall A's dressing: skull shelves on its long walls, sarcophagi down the middle, Elias's page.
	for _, zw in { { 110, 1 }, { 190, -1 } } do
		for k = 0, 4 do
			local wf = frame(ox + 6 + k * 12, oy, oz + zw[1], if zw[2] == 1 then 0 else math.pi)
			boneWall(out, wf, 10, 9, 200 + k * 3 + zw[2], k % 2 == 0)
			torch(out, wf, 5.6, 10.5, nil, 22)
		end
	end
	for k = 0, 2 do
		local sx = 18 + k * 14
		put(out, f, "Tomb", "Block", sx, 1.3, 150 - 9, 7, 2.6, 3.4, "#7c7464", "Limestone", { solid = true })
		put(out, f, "TombLid", "Block", sx, 2.8, 150 - 9, 7.6, 0.5, 3.9, "#8d8574", "Limestone", { solid = true })
		put(out, f, "Effigy", "Egg", sx - 2.4, 3.4, 150 - 9, 1.2, 0.9, 1.4, "#9c9381", "Limestone", { fine = true })
		put(out, f, "Effigy", "Block", sx + 0.6, 3.3, 150 - 9, 4.2, 0.7, 1.6, "#9c9381", "Limestone", { fine = true })
	end
	-- (Pinned to the tomb's side under its lid, not cut through by it.)
	page(out, frame(ox + 18, oy, oz + 150 - 9 + 1.73, 0), 0, 1.3, 0, Catacombs.JOURNAL[3], 2.4, 1.6)
	-- The floor's edge here is the water's: water fills the rest of the level (one sheet).
	put(out, f, "Water", "Block", 210, -1, 150, 420, 0.6, 330, "#0e1b17", "Glass", { t = 0.12 })
	put(out, f, "WaterBed", "Block", 210, -14, 150, 420, 2, 330, "#050807", "Slate", { solid = true })
	put(out, f, "Murk", "Block", 210, -1.6, 150, 420, 0.4, 330, "#060c0a", "SmoothPlastic", {})
	-- Passage 1 (x 60..140, z 140..160): a flooded tunnel, stepping stones across it.
	room(out, 2, 60, 138, 140, 162, 14, { { side = "x0", at = 150, width = 10 }, { side = "x1", at = 150, width = 10 } }, CRYPT, true)
	local p1 = hops(2, "p1-", {
		{ "start", 64, 150, 0.5, 8, 10, 0 },
		{ "stone", 72.5, 148.2, 0.5, 4.2, 4.2, 0.2 },
		{ "stone", 80.6, 151.5, 0.6, 4, 4, -0.3 },
		{ "stone", 88.6, 148.8, 0.7, 4, 4, 0.1 },
		{ "crumble", 96.8, 151.2, 0.7, 4.4, 4.4, 0 },
		{ "stone", 105, 149.3, 0.8, 4, 4, 0.4 },
		{ "stone", 113.2, 151.4, 0.9, 3.8, 3.8, -0.2 },
		{ "stone", 121.2, 148.9, 1, 3.8, 3.8, 0.3 },
		{ "stone", 129.2, 150.6, 1.1, 4, 4, 0 },
		{ "check", 140, 150, 1.2, 10, 12, 0 },
	})
	hopPieces(out, p1, "crypt")
	-- Its light (Kegan, 2026-12-18: lit so you can see every stone): torches down both walls,
	-- lanterns hung low over the way, and a cold glow under the water so the stones stand out.
	for k = 0, 3 do
		local tx = 70 + k * 20
		torch(out, frame(ox + tx, oy, oz + 138, 0), 0, 7, nil, 24)
		torch(out, frame(ox + tx + 10, oy, oz + 162, math.pi), 0, 7, nil, 24)
	end
	for _, lx in { 76.6, 100.9, 125.2 } do
		lantern(out, f, lx, 150, 14, 8.2)
	end
	for k = 0, 3 do
		put(out, f, "WaterGlow", "Block", 70 + k * 20, -3, 150, 0.2, 0.2, 0.2, "#000000", "SmoothPlastic", { t = 1, light = { colour = "#4fa89a", range = 18, brightness = 0.6 } })
	end
	for _, c in { { 61.5, 146.2, 0.5 }, { 61.5, 153.8, 0.5 }, { 136.5, 145.6, 1.2 }, { 136.5, 154.4, 1.2 } } do
		candle(out, f, c[1], c[3], c[2], 1.1, true, false)
		candle(out, f, c[1] + 0.5, c[3], c[2] + (if c[2] < 150 then 0.4 else -0.4), 0.7, true, true)
	end
	-- Hall B (x 140..220, z 100..200): a great flooded crypt; the way is across sinking tomb slabs
	-- between drowned coffins and columns.
	room(out, 2, 140, 100, 220, 200, 24, { { side = "x0", at = 150, width = 10 }, { side = "x1", at = 150, width = 8, height = 12 } }, CRYPT, true)
	local hb = hops(2, "hb-", {
		{ "stone", 149.6, 146.6, 1.3, 4, 4, 0 },
		{ "crumble", 157.8, 143.4, 1.4, 4.6, 4.6, 0.15 },
		{ "pillar", 165.8, 146.4, 1.6, 4, 4, 0 },
		{ "crumble", 173.6, 149.8, 1.7, 4.6, 4.6, -0.1 },
		{ "crumble", 181.6, 152.6, 1.8, 4.6, 4.6, 0.2 },
		{ "pillar", 189.4, 149.6, 2, 4, 4, 0 },
		{ "crumble", 197.4, 152.4, 2.1, 4.6, 4.6, 0 },
		{ "pillar", 205.3, 149.6, 2.3, 4, 4, 0 },
		{ "check", 215, 150, 2.4, 10, 12, 0 },
	})
	hopPieces(out, hb, "crypt")
	-- Its drowned dressing: columns rising out of the water to a ribbed vault, coffins half sunk,
	-- candles on floating lids, chains hanging, mist over the water.
	for _, c in { { 152, 115 }, { 152, 185 }, { 180, 115 }, { 180, 185 }, { 208, 115 }, { 208, 185 } } do
		put(out, f, "Column", "Cylinder", c[1], 10, c[2], 26, 4.4, 4.4, "#5f5a4c", "Limestone", { rz = HALF_PI, solid = true })
		put(out, f, "Capital", "Block", c[1], 22.5, c[2], 6, 1.4, 6, "#6b6555", "Limestone", { fine = true })
		put(out, f, "Moss", "Cylinder", c[1], 0.4, c[2], 1.6, 4.6, 4.6, "#2b4426", "Grass", { rz = HALF_PI, fine = true })
	end
	for k = 0, 3 do
		put(out, f, "VaultRib", "Block", 150 + k * 20, 23, 150, 1.6, 1.4, 100, "#3c3930", "Limestone", { fine = true })
	end
	for k = 1, 9 do
		local cx, cz = 146 + hash(k, 2, 1) * 70, 106 + hash(k, 2, 2) * 88
		if math.abs(cz - 150) > 9 then
			coffin(out, f, cx, -0.4 + hash(k, 2, 3) * 0.6, cz, hash(k, 2, 4) * 3, if k % 3 == 0 then "#3a2a1c" else nil)
			if k % 2 == 0 then
				candle(out, f, cx + 0.5, 0.95, cz, 0.8, true, false)
				put(out, f, "Glow", "Block", cx + 0.5, 2.4, cz, 0.2, 0.2, 0.2, "#000000", "SmoothPlastic", { t = 1, light = { colour = "#ffb357", range = 16, brightness = 0.9, flicker = true } })
			end
		end
	end
	for k = 1, 6 do
		chain(out, f, 150 + hash(k, 3, 1) * 64, 112 + hash(k, 3, 2) * 76, 24, 10 + hash(k, 3, 3) * 8, true)
	end
	put(out, f, "Mist", "Block", 180, 0.6, 150, 70, 0.2, 90, "#000000", "SmoothPlastic", { t = 1, fx = "mist" })
	-- Mourners keeping watch between the columns, lanterns hung over the crossing, and a cold
	-- glow down in the water so its depth can be seen (Kegan, 2026-12-18: the Crypts, detailed).
	for i, x in { 166, 194 } do
		mourner(out, frame(ox + x, oy, oz + 104, 0), i)
		mourner(out, frame(ox + x, oy, oz + 196, math.pi), i + 2)
	end
	for _, c in { { 166, 132 }, { 166, 168 }, { 194, 132 }, { 194, 168 } } do
		lantern(out, f, c[1], c[2], 24, 14.5, nil, 26)
	end
	for _, c in { { 160, 125 }, { 160, 175 }, { 200, 125 }, { 200, 175 } } do
		put(out, f, "WaterGlow", "Block", c[1], -3, c[2], 0.2, 0.2, 0.2, "#000000", "SmoothPlastic", { t = 1, light = { colour = "#4fa89a", range = 22, brightness = 0.6 } })
	end
	put(out, f, "Fill", "Block", 180, 18, 150, 0.2, 0.2, 0.2, "#000000", "SmoothPlastic", { t = 1, light = { colour = "#5f8f86", range = 60, brightness = 0.45 } })
	-- (Nailed to a stake on the checkpoint's island, clear of its slab.)
	put(out, f, "PageStake", "Block", 215 - 4, 2.4 + 2.1, 150 + 4.6, 0.35, 4.2, 0.35, WOOD, "Wood", {})
	page(out, frame(ox + 215 - 4, oy + 2.4, oz + 150 + 4.4, math.pi), 0, 2.3, 0, Catacombs.JOURNAL[4], 2.6, 1.7)
	-- Passage 2 (x 220..300, z 142..158): a narrow walkway over the water, three coffins swinging
	-- across it on chains. Get hit and you're in.
	room(out, 2, 220, 140, 300, 160, 22, { { side = "x0", at = 150, width = 8, height = 12 }, { side = "x1", at = 150, width = 10 } }, CRYPT, true)
	put(out, f, "Walk", "Block", 260, -0.25, 150, 80, 1.5, 4.2, "#6e6656", "Slate", { solid = true })
	for k = 0, 7 do
		put(out, f, "WalkPost", "Block", 222 + k * 11, -4, 150 + (if k % 2 == 0 then 2.4 else -2.4), 1, 7, 1, "#4a453a", "Slate", { fine = true })
	end
	for k, sx in { 240, 258, 276 } do
		local id = `sw{k}`
		table.insert(SWINGS, { id = id, x = ox + sx, y = oy + 21, z = oz + 150, len = 17, amp = 0.85, period = 3.4 - k * 0.2, phase = k * 1.3 })
		-- The coffin hangs at rest straight down (client/Catacombs swings it from the pivot).
		chain(out, f, sx, 150, 21, 6.2, false)
		for _, p in out do
			if p.n == "Link" and math.abs(p.x - (ox + sx)) < 0.01 and math.abs(p.z - (oz + 150)) < 0.01 and not p.tag then
				p.tag = `swing:{id}`
			end
		end
		coffin(out, f, sx, 4.6, 150, HALF_PI, "#3a2416", `swing:{id}`, false)
		put(out, f, "Pivot", "Block", sx, 21.5, 150, 2, 1, 2, IRON, "Metal", {})
	end
	put(out, f, "Fill", "Block", 260, 14, 150, 0.2, 0.2, 0.2, "#000000", "SmoothPlastic", { t = 1, light = { colour = "#6f8f86", range = 50, brightness = 0.5 } })
	for _, tx in { 226, 294 } do
		torch(out, frame(ox + tx, oy, oz + 140, 0), 0, 8)
		torch(out, frame(ox + tx, oy, oz + 160, math.pi), 0, 8)
	end
	-- Hall C (x 300..370, z 90..210): the last crypt; pillars rise out of the water to a ledge high
	-- on its far wall with the stair down.
	room(out, 2, 300, 90, 370, 210, 30, { { side = "x0", at = 150, width = 10 } }, CRYPT, true)
	local hc = hops(2, "hc-", {
		{ "check", 306, 150, 0.5, 10, 12, 0 },
		{ "pillar", 315, 146, 1.4, 4.4, 4.4, 0 },
		{ "pillar", 322.4, 141, 2.3, 4.4, 4.4, 0 },
		{ "pillar", 330, 137.6, 3.2, 4, 4, 0 },
		{ "crumble", 338.4, 135.4, 4.1, 4.4, 4.4, 0 },
		{ "pillar", 346.6, 138.4, 5, 4.2, 4.2, 0 },
		{ "pillar", 352.8, 144.6, 5.9, 4.2, 4.2, 0 },
		{ "pillar", 356.6, 152.6, 6.8, 4.2, 4.2, 0 },
		{ "finish", 362, 162, 7.4, 12, 10, 0 },
	})
	hopPieces(out, hc, "crypt")
	-- The way down off the ledge: a dark archway in the wall, steps going down, bones round it.
	local df = frame(ox + 369, oy + 7.4, oz + 162, -HALF_PI) -- +l into the room (-x)
	put(out, df, "DownDark", "Block", 0, 4, -0.6, 6, 8, 1, "#000000", "SmoothPlastic", {})
	put(out, df, "DownArch", "Block", 0, 8.6, -0.2, 8, 1.4, 1.2, "#7c7464", "Limestone", { text = "DEEPER", textFace = "Back", tc = "#1e1a15", font = "serif" })
	for _, e in { -1, 1 } do
		put(out, df, "DownJamb", "Block", e * 3.6, 4, -0.2, 1.2, 8, 1.2, "#7c7464", "Limestone", {})
		skull(out, df, e * 3.6, 9.8, -0.1, 1, BONE, 0, false)
	end
	-- (On the wall itself, a stud behind the jambs' faces: on df it hung in the air.)
	torch(out, frame(ox + 370, oy + 7.4, oz + 162, -HALF_PI), 5.5, 6)
	Catacombs.L2_DOWN = spot(2, 365, 10.4, 162)
	-- The prize chest on the ledge's north side, clear of the archway.
	prizeChest(out, frame(ox + 362, oy + 7.4, oz + 165.4, math.pi), 2, "BONECRUSHER HEARSE + COINS + 15 GEMS")
	Catacombs.L2_CHEST = { x = ox + 362, y = oy + 7.4, z = oz + 165.4 }
	for k = 0, 5 do
		local wf = frame(ox + 310 + k * 10, oy, oz + 90, 0)
		boneWall(out, wf, 8, 14, 300 + k, k % 2 == 1)
	end
	for k = 1, 5 do
		chain(out, f, 310 + hash(k, 5, 1) * 50, 100 + hash(k, 5, 2) * 100, 30, 14 + hash(k, 5, 3) * 10, true)
	end
	put(out, f, "Fill", "Block", 335, 22, 150, 0.2, 0.2, 0.2, "#000000", "SmoothPlastic", { t = 1, light = { colour = "#5f8f86", range = 70, brightness = 0.5 } })
	torch(out, frame(ox + 302, oy, oz + 140, HALF_PI), 0, 8)
	put(out, f, "Mist", "Block", 335, 0.6, 150, 60, 0.2, 110, "#000000", "SmoothPlastic", { t = 1, fx = "mist" })
	-- Mourners along its walls, sarcophagi sunk askew, lanterns high over the climb, the water lit.
	for i, x in { 320, 345 } do
		mourner(out, frame(ox + x, oy, oz + 95.5, 0), i + 10)
		mourner(out, frame(ox + x, oy, oz + 205, math.pi), i + 12)
	end
	sunkTomb(out, f, 326, 193, 0.3, 0.08)
	sunkTomb(out, f, 350, 104, -0.4, -0.06)
	sunkTomb(out, f, 360, 192, 1.3, 0.1)
	for _, c in { { 318, 122.3 }, { 318, 177.7 }, { 352, 122.3 }, { 352, 177.7 } } do
		lantern(out, f, c[1], c[2], 30, 18, nil, 30)
	end
	for _, c in { { 315, 115 }, { 315, 185 }, { 350, 120 }, { 350, 185 } } do
		put(out, f, "WaterGlow", "Block", c[1], -3, c[2], 0.2, 0.2, 0.2, "#000000", "SmoothPlastic", { t = 1, light = { colour = "#4fa89a", range = 22, brightness = 0.6 } })
	end
	-- Checkpoints (in order) and where each brings you back.
	dress(out, 2, "crypt")
	Catacombs.L2_CHECKS = { Catacombs.L2_ARRIVE, spot(2, 140, 4.2, 150, -HALF_PI), spot(2, 215, 5.4, 150, -HALF_PI), spot(2, 306, 3.5, 150, -HALF_PI) }
	return out
end

-- ---------------------------------------------------------------------------------------------
-- Level 3: the Dungeons. An old jail: a guard hall in the middle (a dead guard walks it), cell
-- blocks off it, three levers to find (one in the north cells, one past the spike corridor, one
-- past the fire grates); together they lift the portcullis to the way down.

local DUNGEON = { floor = "#4a4640", floorM = "Cobblestone", wall = "#55504a", wallM = "Brick", ceil = "#26231f" }
Catacombs.LEVERS = {} :: { { id: string, x: number, y: number, z: number } }
Catacombs.SPIKES = {} :: { { id: string, x: number, y: number, z: number, w: number, d: number, phase: number } }
Catacombs.JETS = {} :: { { id: string, x: number, y: number, z: number, phase: number, level: number } }
Catacombs.GUARD = { path = {} :: { { number } }, speed = 5, see = 9, cone = 0.95 }
-- Beds of fixed spikes along both walls of the Dungeons' blade passage (world boxes, feet height y).
Catacombs.SPIKE_BEDS = {} :: { { x0: number, x1: number, z0: number, z1: number, y: number } }
local BED_X0, BED_X1, BED_D = 6, 57, 5
Catacombs.SPIKE_CYCLE, Catacombs.SPIKE_UP = 3.2, 1.3 -- seconds: each strip is up for SPIKE_UP of every SPIKE_CYCLE
Catacombs.JET_CYCLE, Catacombs.JET_ON = 4, 1.6

local function lever(out: { Piece }, f: Frame, a: number, l: number, id: string)
	put(out, f, "LeverBase", "Block", a, 1.6, l, 1.6, 3.2, 1.2, "#3a3632", "Metal", { solid = true })
	put(out, f, "LeverPlate", "Block", a, 2.6, l + 0.62, 1.2, 1.6, 0.1, "#6b5a2c", "Metal", {})
	put(out, f, "LeverArm", "Block", a, 3.6, l + 0.3, 0.3, 2.6, 0.3, "#24211e", "Metal", { rx = 0.6, tag = `lever:{id}` })
	put(out, f, "LeverKnob", "Ball", a, 4.7, l + 1.0, 0.7, 0.7, 0.7, "#8a2a1a", "SmoothPlastic", { tag = `lever:{id}` })
	local cy, sy = math.cos(f.yaw), math.sin(f.yaw)
	table.insert(Catacombs.LEVERS, { id = id, x = f.x + a * cy + (l + 1.6) * sy, y = f.y, z = f.z - a * sy + (l + 1.6) * cy })
end

-- A skeleton (for the cells, chained to the wall, or the guard): in frame f, standing at (a, l)
-- facing +l, or slumped (sitting) against a wall. One modelled skeleton each way
-- (tools/models/props/bones.mjs): the skull, neck, spine, ribs round a breastbone, collarbones
-- and shoulder blades, pelvis, arms and legs with knobbed joints, finger and toe bones. Standing,
-- it's about avatar height (Kegan, 2026-12-18: the guard had no head and a boxy body); slumped,
-- the skull lolls, the knees are up and the arms rest on them.
local function skeleton(out: { Piece }, f: Frame, a: number, l: number, sitting: boolean, tag: string?, fine: boolean?)
	local cy, sy = math.cos(f.yaw), math.sin(f.yaw)
	local g = frame(f.x + a * cy + l * sy, f.y, f.z - a * sy + l * cy, f.yaw)
	boneMesh(out, g, if sitting then "sitting" else "standing", "Skeleton", 0, 0, 0, 1, 1, 1, BONE, { tag = tag, fine = fine })
end
Catacombs.skeleton = skeleton

-- ---------------------------------------------------------------------------------------------
-- Dungeon furniture (Kegan, 2026-12-18: the Dungeons and the Inferno up to the Bone Halls' detail).
-- Each in frame f, standing at (a, l) on the floor (y 0) unless given a y.

local WOOD, WOOD_DARK = "#5a3b24", "#3a2618"

-- A barrel: staved body, two iron hoops, a lid.
local function barrel(out: { Piece }, f: Frame, a: number, l: number, h: number, seed: number)
	local d = h * 0.72
	put(out, f, "Barrel", "Cylinder", a, h / 2, l, h, d, d, shade(WOOD, 0.9 + hash(seed, 1, 1) * 0.2), "WoodPlanks", { rz = HALF_PI, solid = true })
	put(out, f, "BarrelBelly", "Cylinder", a, h / 2, l, h * 0.5, d + 0.16, d + 0.16, shade(WOOD, 0.95), "WoodPlanks", { rz = HALF_PI, fine = true })
	for _, y in { h * 0.14, h * 0.86 } do
		put(out, f, "Hoop", "Cylinder", a, y, l, 0.16, d + 0.1, d + 0.1, IRON, "Metal", { rz = HALF_PI, fine = true })
	end
	put(out, f, "BarrelLid", "Cylinder", a, h + 0.02, l, 0.06, d - 0.2, d - 0.2, WOOD_DARK, "WoodPlanks", { rz = HALF_PI, fine = true })
end
Catacombs.barrel = barrel

-- A crate of rough planks: a box with corner posts and a cross brace on two sides.
local function crate(out: { Piece }, f: Frame, a: number, y: number, l: number, k: number, yaw: number)
	local cf = frame(f.x + a * math.cos(f.yaw) + l * math.sin(f.yaw), f.y + y, f.z - a * math.sin(f.yaw) + l * math.cos(f.yaw), f.yaw + yaw)
	put(out, cf, "Crate", "Block", 0, k / 2, 0, k, k, k, "#7a5a36", "WoodPlanks", { solid = true })
	for _, c in { { 1, 1 }, { 1, -1 }, { -1, 1 }, { -1, -1 } } do
		put(out, cf, "CratePost", "Block", c[1] * (k / 2 - 0.05), k / 2, c[2] * (k / 2 - 0.05), 0.3, k + 0.02, 0.3, "#5a3f24", "Wood", { fine = true })
	end
	for _, e in { -1, 1 } do
		put(out, cf, "CrateBrace", "Block", 0, k / 2, e * (k / 2 + 0.04), k * 1.25, 0.28, 0.08, "#5a3f24", "Wood", { rz = 0.785 * e, fine = true })
	end
end
Catacombs.crate = crate

-- A brazier on three legs: an iron bowl of glowing coals with a fire that lights the room.
local function brazier(out: { Piece }, f: Frame, a: number, l: number, colour: string?, range: number?)
	for k = 0, 2 do
		local ang = k * math.pi * 2 / 3
		put(out, f, "BrazierLeg", "Block", a + math.cos(ang) * 0.75, 1.3, l + math.sin(ang) * 0.75, 0.2, 2.7, 0.2, IRON, "Metal", { ry = -ang, rz = 0.22, fine = true })
		put(out, f, "BrazierFoot", "Ball", a + math.cos(ang) * 1.05, 0.12, l + math.sin(ang) * 1.05, 0.3, 0.24, 0.3, IRON, "Metal", { fine = true })
	end
	put(out, f, "Brazier", "Cylinder", a, 2.75, l, 0.7, 1.9, 1.9, IRON, "Metal", { rz = HALF_PI, solid = true })
	put(out, f, "BrazierRim", "Cylinder", a, 3.12, l, 0.14, 2.1, 2.1, "#3a3632", "Metal", { rz = HALF_PI, fine = true })
	for k = 1, 5 do
		local ang = k * 1.3
		put(out, f, "Coal", "Ball", a + math.cos(ang) * 0.45, 3.15, l + math.sin(ang) * 0.45, 0.5, 0.36, 0.5, if k % 2 == 0 then "#ff6a1f" else "#3a1a10", if k % 2 == 0 then "Neon" else "Slate", { fine = true })
	end
	put(out, f, "BrazierFire", "Egg", a, 3.95, l, 0.77, 1.27, 0.77, colour or "#ff8a2a", "Neon", { t = 0.5, fx = "flame", light = { colour = colour or "#ff9a3c", range = range or 30, brightness = 1.5, flicker = true } })
end
Catacombs.brazier = brazier

-- An iron ring chandelier hung on a chain from the ceiling (y0) at height y: spokes, eight
-- candles, and the warm light it throws over a room.
local function chandelier(out: { Piece }, f: Frame, a: number, l: number, y0: number, y: number, r: number)
	chain(out, f, a, l, y0, y + 1.4, true)
	put(out, f, "ChandHub", "Cylinder", a, y + 0.6, l, 1.4, 0.5, 0.5, IRON, "Metal", { rz = HALF_PI, fine = true })
	for k = 0, 11 do
		local ang = k * math.pi / 6
		put(out, f, "ChandRing", "Block", a + math.cos(ang) * r, y, l + math.sin(ang) * r, 0.3, 0.26, 2 * r * math.sin(math.pi / 12) + 0.06, IRON, "Metal", { ry = -ang })
	end
	for k = 0, 3 do
		local ang = k * math.pi / 2 + math.pi / 4
		put(out, f, "ChandSpoke", "Block", a + math.cos(ang) * r / 2, y + 0.3, l + math.sin(ang) * r / 2, r, 0.16, 0.16, IRON, "Metal", { ry = -ang, rz = -0.12, fine = true })
	end
	for k = 0, 7 do
		local ang = k * math.pi / 4 + 0.2
		put(out, f, "ChandCup", "Cylinder", a + math.cos(ang) * r, y + 0.2, l + math.sin(ang) * r, 0.14, 0.5, 0.5, IRON, "Metal", { rz = HALF_PI, fine = true })
		candle(out, f, a + math.cos(ang) * r, y + 0.27, l + math.sin(ang) * r, 0.7 + hash(k, 3, 9) * 0.4, true, true)
	end
	put(out, f, "ChandGlow", "Block", a, y - 0.5, l, 0.2, 0.2, 0.2, "#000000", "SmoothPlastic", { t = 1, light = { colour = "#ffb45a", range = 40, brightness = 1.3, flicker = true } })
end
Catacombs.chandelier = chandelier

-- A tattered banner hung from an iron rod (frame +l out of the wall), top at y: a gold-edged cloth
-- with the Guild's skull and crossed bones, its foot torn into uneven tails.
local function banner(out: { Piece }, f: Frame, a: number, y: number, w: number, len: number, colour: string, seed: number)
	put(out, f, "BannerRod", "Cylinder", a, y, 0.55, w + 0.9, 0.18, 0.18, IRON, "Metal", { fine = true })
	for _, e in { -1, 1 } do
		put(out, f, "BannerFinial", "Ball", a + e * (w / 2 + 0.5), y, 0.55, 0.32, 0.32, 0.32, IRON, "Metal", { fine = true })
		put(out, f, "BannerHook", "Block", a + e * (w / 2 + 0.1), y + 0.15, 0.28, 0.14, 0.14, 0.6, IRON, "Metal", { fine = true })
	end
	put(out, f, "Banner", "Block", a, y - len / 2 - 0.1, 0.55, w, len, 0.08, colour, "Fabric", {})
	local gold = "#9a7a34"
	for _, e in { -1, 1 } do
		put(out, f, "BannerEdge", "Block", a + e * (w / 2 - 0.25), y - len / 2 - 0.1, 0.6, 0.22, len, 0.04, gold, "Fabric", { fine = true })
	end
	put(out, f, "BannerEdge", "Block", a, y - 0.55, 0.6, w, 0.22, 0.04, gold, "Fabric", { fine = true })
	-- The tails, each its own length.
	local n = 4
	for k = 0, n - 1 do
		local tl = 0.5 + hash(seed, k, 5) * 1.4
		put(out, f, "BannerTail", "Block", a - w / 2 + (k + 0.5) * w / n, y - len - 0.1 - tl / 2, 0.55, w / n - 0.12, tl, 0.08, colour, "Fabric", { rz = (hash(seed, k, 6) - 0.5) * 0.12, fine = true })
	end
	-- The emblem: crossed bones behind a skull.
	local ey = y - len * 0.45
	for _, e in { -1, 1 } do
		put(out, f, "BannerBone", "Block", a, ey - 0.1, 0.61, w * 0.62, 0.22, 0.03, "#d8ccab", "Fabric", { rz = 0.7 * e, fine = true })
	end
	skull(out, f, a, ey, 0.5, 0.9, "#d8ccab", 0, true)
end
Catacombs.banner = banner

-- A weapon rack against a wall (frame +l out of it): a frame of posts and rails, spears, an axe
-- and a sword standing in it.
local function weaponRack(out: { Piece }, f: Frame, a: number, l: number)
	for _, e in { -1.6, 1.6 } do
		put(out, f, "RackPost", "Block", a + e, 2.4, l, 0.35, 4.8, 0.35, WOOD_DARK, "Wood", {})
		put(out, f, "RackFoot", "Block", a + e, 0.12, l + 0.2, 0.5, 0.24, 1.2, WOOD_DARK, "Wood", { fine = true })
	end
	put(out, f, "WeaponRack", "Block", a, 0.6, l, 3.6, 0.3, 0.8, WOOD_DARK, "Wood", { solid = true })
	put(out, f, "RackRail", "Block", a, 3.6, l, 3.6, 0.3, 0.3, WOOD_DARK, "Wood", { fine = true })
	for k = 0, 2 do
		local x = a - 1.05 + k * 1.05
		put(out, f, "Spear", "Cylinder", x, 3.1, l + 0.05, 5.6, 0.14, 0.14, "#4a3220", "Wood", { rz = HALF_PI, fine = true })
		put(out, f, "SpearTip", "Egg", x, 6.15, l + 0.05, 0.16, 0.7, 0.28, "#8a8a8e", "Metal", { fine = true })
	end
	-- A sword leaning at the end.
	put(out, f, "Blade", "Block", a + 2.15, 1.8, l + 0.3, 0.3, 3, 0.06, "#9a9ca0", "Metal", { rz = -0.12, fine = true })
	put(out, f, "Guard", "Block", a + 2.32, 3.35, l + 0.3, 1, 0.14, 0.16, "#6a5a3a", "Metal", { rz = -0.12, fine = true })
	put(out, f, "Grip", "Cylinder", a + 2.38, 3.85, l + 0.3, 0.9, 0.16, 0.16, "#3a2618", "Leather", { rz = HALF_PI - 0.12, fine = true })
end
Catacombs.weaponRack = weaponRack

-- A hanging cage on a chain (bottom at y): a ring top and bottom, bars round, a skull inside.
local function cage(out: { Piece }, f: Frame, a: number, l: number, y0: number, y: number)
	chain(out, f, a, l, y0, y + 4.4, true)
	put(out, f, "CageTop", "Cylinder", a, y + 4.1, l, 0.25, 2.8, 2.8, IRON, "Metal", { rz = HALF_PI })
	put(out, f, "CageCap", "Ball", a, y + 4.3, l, 1.6, 0.5, 1.6, IRON, "Metal", { fine = true })
	put(out, f, "CageFloor", "Cylinder", a, y + 0.1, l, 0.2, 2.8, 2.8, IRON, "Metal", { rz = HALF_PI })
	for k = 0, 9 do
		local ang = k * math.pi / 5
		put(out, f, "CageBar", "Cylinder", a + math.cos(ang) * 1.3, y + 2.1, l + math.sin(ang) * 1.3, 4, 0.14, 0.14, IRON, "Metal", { rz = HALF_PI, fine = k % 2 == 1 })
	end
	skull(out, f, a + 0.3, y + 0.55, l + 0.2, 0.8, BONE_OLD, 0.6, true)
	bone(out, f, a - 0.3, y + 0.32, l - 0.2, 1.8, 0.9, BONE_OLD, true)
end
Catacombs.cage = cage

local function level3(): { Piece }
	local out: { Piece } = {}
	local ox, oy, oz = W(3, 0, 0, 0)
	local f = frame(ox, oy, oz, 0)
	-- The way in: a stair down into the west passage (x 0..60, z 140..160).
	room(out, 3, 0, 140, 60, 160, 12, { { side = "x1", at = 150, width = 8, height = 10 }, { side = "x0", at = 150, width = 8, height = 10 } }, DUNGEON)
	local top3 = shaft(out, 3, DUNGEON)
	Catacombs.L3_ARRIVE = spot(3, 6, 3, 150, -HALF_PI)
	Catacombs.L3_OUT = top3
	for k = 0, 2 do
		torch(out, frame(ox + 12 + k * 18, oy, oz + 140, 0), 0, 7)
	end
	plaque(out, frame(ox + 30, oy, oz + 160, math.pi), 0, 6.5, "PRISON OF THE DEAD. NONE LEAVE.", 9, 1.8)
	-- The blade gauntlet: five pendulum blades, one under each of the passage's beams, sweeping
	-- across it on their own quick beats, and beds of fixed spikes along both walls, so the only
	-- way through is the middle lane under the blades (Kegan, 2026-12-18: more danger the deeper
	-- you go; 2026-12-21: "way to easy", you could walk round two blades by the walls).
	for _, e in { -1, 1 } do
		local z0 = if e < 0 then 140 else 160 - BED_D
		local wx0, wy, wz0 = W(3, BED_X0, 0, z0)
		table.insert(Catacombs.SPIKE_BEDS, { x0 = wx0, x1 = wx0 + BED_X1 - BED_X0, z0 = wz0, z1 = wz0 + BED_D, y = wy })
		local zc = z0 + BED_D / 2
		local len = BED_X1 - BED_X0
		-- A sunken iron bed, a stone kerb along the lane, rows of iron spikes standing in it.
		put(out, f, "SpikeBed", "Block", (BED_X0 + BED_X1) / 2, 0.045, zc, len, 0.07, BED_D, "#24211f", "Metal", {})
		put(out, f, "BedKerb", "Block", (BED_X0 + BED_X1) / 2, 0.21, zc - e * (BED_D / 2 - 0.2), len + 0.04, 0.38, 0.44, "#4a4440", "Slate", {})
		for _, endX in { BED_X0 + 0.2, BED_X1 - 0.2 } do
			put(out, f, "BedKerb", "Block", endX, 0.21, zc, 0.44, 0.38, BED_D - 0.06, "#4a4440", "Slate", { fine = true })
		end
		local n = math.floor(len / 1.8)
		for a = 0, n - 1 do
			for b = 0, 2 do
				local sx = BED_X0 + 0.9 + a * 1.8 + (if b == 1 then 0.9 else 0)
				if sx < BED_X1 - 0.5 then
					local sz = z0 + 0.9 + b * 1.35
					local tall = 1.5 + hash(a, b + (if e < 0 then 0 else 3), 91) * 0.7
					-- Two wedges back to back make a four-sided spike.
					put(out, f, "BedSpike", "Wedge", sx, 0.08 + tall / 2, sz - 0.13, 0.36, tall, 0.26, "#7a7a7e", "Metal", { fine = (a + b) % 2 == 1 })
					put(out, f, "BedSpike", "Wedge", sx, 0.08 + tall / 2, sz + 0.13, 0.36, tall, 0.26, "#6a6a6e", "Metal", { ry = math.pi, fine = true })
				end
			end
		end
		-- Those who tried the walls.
		for k, bxk in { 16, 37, 49 } do
			if (k + (if e < 0 then 0 else 1)) % 2 == 0 then
				skull(out, f, bxk, 0.55, zc, 0.85, BONE_OLD, 0.4 * e, true)
			else
				bone(out, f, bxk + 1, 0.3, zc - 0.4, 1.8, 0.4 * k, BONE_OLD, true)
			end
		end
	end
	for k, bx in { 10, 20, 30, 40, 50 } do
		local id = `bl{k}`
		table.insert(SWINGS, { id = id, x = ox + bx, y = oy + 10.8, z = oz + 150, len = 8.6, amp = 0.85, period = 2.1 + (k % 3) * 0.25, phase = k * 1.25, level = 3 })
		local tag = `swing:{id}`
		-- The mount: an iron bracket bolted under the beam, an axle through it, and the arm's ring
		-- on the axle (it all swings from that axle).
		put(out, f, "Pivot", "Block", bx, 11.25, 150, 1.6, 0.3, 1.6, IRON, "Metal", {})
		for _, e in { -1, 1 } do
			put(out, f, "PivotCheek", "Block", bx + e * 0.45, 10.75, 150, 0.16, 0.9, 1.1, IRON, "Metal", { fine = true })
			put(out, f, "PivotBolt", "Cylinder", bx + e * 0.6, 11.4, 150 + e * 0.55, 0.12, 0.22, 0.22, "#6a645c", "Metal", { rz = HALF_PI, fine = true })
		end
		put(out, f, "Axle", "Cylinder", bx, 10.8, 150, 1.3, 0.24, 0.24, "#6a645c", "Metal", { fine = true })
		put(out, f, "ArmRing", "Cylinder", bx, 10.8, 150, 0.5, 0.7, 0.7, IRON, "Metal", { tag = tag })
		-- The arm: a forged iron bar, banded twice, down to the blade's socket.
		put(out, f, "BladeArm", "Block", bx, 10.8 - 3.4, 150, 0.28, 6.4, 0.36, IRON, "Metal", { tag = tag })
		for _, by in { 10.8 - 1.4, 10.8 - 4.6 } do
			put(out, f, "ArmBand", "Block", bx, by, 150, 0.38, 0.22, 0.46, "#4a4440", "Metal", { tag = tag, fine = true })
		end
		put(out, f, "Socket", "Block", bx, 10.8 - 6.75, 150, 0.4, 0.9, 0.9, "#3a3632", "Metal", { tag = tag })
		for _, e in { -1, 1 } do
			put(out, f, "Rivet", "Ball", bx + e * 0.21, 10.8 - 6.75, 150 + e * 0.25, 0.14, 0.14, 0.14, "#8a847a", "Metal", { tag = tag, fine = true })
		end
		-- The blade: a curved crescent hung under the socket, from rusted back to a bright honed
		-- edge, in short pieces along the arc (round the point under the axle, 7.2..8.8 below).
		local R0, SEG = 8.6, 16
		for i = 0, SEG - 1 do
			local th = -0.36 + (i + 0.5) / SEG * 0.72 -- across the arc (as wide as its catch: caught())
			local dth = 0.72 / SEG
			local function along(r: number): (number, number)
				return 10.8 - r * math.cos(th), 150 + r * math.sin(th)
			end
			-- (Upright slices from a straight back down to the curved edge: deeper in the middle,
			-- a crescent; the honed edge strip, laid along the arc, smooths their feet.)
			local top = 10.8 - 7.1
			local chord = 2 * R0 * math.sin(dth / 2) + 0.03
			local yb, zb = along(R0 + 0.08)
			put(out, f, "Blade", "Block", bx, (top + yb) / 2, zb, 0.12, top - yb, chord, "#8e9096", "Metal", { tag = tag })
			local y2, z2 = along(R0 + 0.1)
			put(out, f, "BladeEdge", "Block", bx, y2, z2, 0.15, 0.24, chord, "#e2e4ea", "Metal", { rx = -th, tag = tag })
		end
		-- The tang: an iron plate from the socket into the blade's back, riveted.
		put(out, f, "Tang", "Block", bx, 10.8 - 7.4, 150, 0.2, 0.9, 1.6, "#3e3a36", "Metal", { tag = tag })
		put(out, f, "BladeBack", "Block", bx, 10.8 - 7.15, 150, 0.2, 0.16, 2 * R0 * math.sin(0.36) + 0.1, "#3e3a36", "Metal", { tag = tag })
	end
	-- The guard hall (x 60..180, z 90..210): pillars, a long table with a guard's last meal, the
	-- portcullis on its east side; the guard walks a loop round the pillars.
	room(out, 3, 60, 90, 180, 210, 20, {
		{ side = "x0", at = 150, width = 8, height = 10 },
		{ side = "z1", at = 120, width = 8, height = 10 },
		{ side = "z0", at = 120, width = 8, height = 10 },
		{ side = "x1", at = 150, width = 10, height = 12 },
	}, DUNGEON)
	for _, c in { { 90, 120 }, { 150, 120 }, { 90, 180 }, { 150, 180 } } do
		put(out, f, "Pillar", "Block", c[1], 10, c[2], 5, 20, 5, "#605a52", "Brick", { solid = true })
		put(out, f, "PillarBase", "Block", c[1], 0.6, c[2], 6, 1.2, 6, "#4f4a44", "Cobblestone", { fine = true })
		torch(out, frame(ox + c[1] + (if c[1] < 120 then 2.5 else -2.5), oy, oz + c[2], if c[1] < 120 then HALF_PI else -HALF_PI), 0, 8)
	end
	put(out, f, "Table", "Block", 120, 2.6, 150, 14, 0.5, 4, "#4a3020", "WoodPlanks", { solid = true })
	for _, e in { { -6, -1.6 }, { 6, -1.6 }, { -6, 1.6 }, { 6, 1.6 } } do
		put(out, f, "TableLeg", "Block", 120 + e[1], 1.2, 150 + e[2], 0.5, 2.4, 0.5, "#3a2418", "Wood", { fine = true })
	end
	put(out, f, "Plate", "Cylinder", 116, 2.9, 150, 0.1, 1.4, 1.4, "#7a7468", "Metal", { rz = HALF_PI, fine = true })
	put(out, f, "Mug", "Cylinder", 118, 3.25, 150.8, 0.7, 0.6, 0.6, "#5a4a3a", "Metal", { rz = HALF_PI, fine = true })
	put(out, f, "MugHandle", "Block", 118.38, 3.25, 150.8, 0.14, 0.45, 0.12, "#5a4a3a", "Metal", { fine = true })
	-- Benches either side of the table, candles and a candlestick on it, a chandelier over each end.
	for _, e in { -1, 1 } do
		put(out, f, "Bench", "Block", 120, 1.6, 150 + e * 3.7, 12, 0.35, 1.4, WOOD, "WoodPlanks", { solid = true })
		for _, bx in { -5, 5 } do
			put(out, f, "BenchLeg", "Block", 120 + bx, 0.72, 150 + e * 3.7, 0.3, 1.44, 1.1, WOOD_DARK, "Wood", { fine = true })
		end
		-- (Hung from the ceiling beams nearest the table's ends.)
		chandelier(out, f, 120 + e * 60 / 13, 150, 18.8, 12.5, 2.6)
	end
	put(out, f, "Candlestick", "Cylinder", 121.5, 3.1, 149.4, 0.5, 0.7, 0.7, "#6a5a3a", "Metal", { rz = HALF_PI, fine = true })
	candle(out, f, 121.5, 3.35, 149.4, 1.1, true, true)
	candle(out, f, 114.5, 2.85, 149.2, 0.6, true, true)
	candle(out, f, 125.5, 2.85, 151.1, 0.8, false, true)
	put(out, f, "Bread", "Egg", 116.6, 3.05, 151, 0.9, 0.45, 0.6, "#8a6a3a", "Sand", { ry = 0.4, fine = true })
	-- Braziers either side of the way in and of the portcullis.
	for _, b in { { 66, 142 }, { 66, 158 }, { 174, 142 }, { 174, 158 } } do
		brazier(out, f, b[1], b[2])
	end
	-- Banners of the Guild high on the walls, between the pilasters.
	for i, z in { 108, 132, 168, 192 } do
		banner(out, frame(ox + 60, oy, oz + z, HALF_PI), 0, 17, 4, 6.5, if i % 2 == 0 then "#5a1414" else "#3a1a12", i)
		-- (By the portcullis the gate room's own wall stands 2 in front of the hall's.)
		local wx = if z > 128 and z < 172 then 178 else 180
		banner(out, frame(ox + wx, oy, oz + z, -HALF_PI), 0, 17, 4, 6.5, if i % 2 == 0 then "#3a1a12" else "#5a1414", i + 10)
	end
	for i, x in { 90, 150 } do
		banner(out, frame(ox + x, oy, oz + 90, 0), 0, 17, 4, 6.5, "#5a1414", i + 20)
		-- (The cell blocks' corridor walls stand 2 in front of the hall's north wall.)
		banner(out, frame(ox + x, oy, oz + 208, math.pi), 0, 17, 4, 6.5, "#5a1414", i + 30)
	end
	-- The guards' stores: barrels and crates in two corners, weapon racks on the south wall.
	for k, b in { { 65, 204, 3.2 }, { 68.6, 205.6, 2.8 }, { 65.2, 200.4, 2.6 }, { 175, 96, 3.2 }, { 171.4, 94.4, 2.8 } } do
		barrel(out, f, b[1], b[2], b[3], k)
	end
	crate(out, f, 72.5, 0, 205.4, 3, 0.15)
	crate(out, f, 72.3, 3, 205.5, 2.2, -0.3)
	crate(out, f, 175.2, 0, 100.6, 2.6, 0.4)
	for _, x in { 102, 138 } do
		weaponRack(out, frame(ox + x, oy, oz + 90, 0), 0, 0.6)
	end
	skull(out, f, 124, 3.4, 149.5, 0.9, BONE, 0.5, true)
	put(out, f, "Keys", "Block", 126, 2.9, 150.6, 1, 0.1, 0.5, "#8a7a3a", "Metal", { fine = true })
	-- The guard's patrol: round the pillars, clockwise (frame).
	local path = { { 75, 105 }, { 165, 105 }, { 165, 195 }, { 75, 195 } }
	for _, pnt in path do
		local x, _, z = W(3, pnt[1], 0, pnt[2])
		table.insert(Catacombs.GUARD.path, { x, z })
	end
	-- The guard himself, at the path's start (client/Catacombs walks him): armour, a spear, a lantern.
	local gx, gy, gz = W(3, 75, 0, 105)
	local gf = frame(gx, gy, gz, 0)
	skeleton(out, gf, 0, 0, false, "guard", false)
	-- His kit (Kegan, 2026-12-18: rebuilt so he reads as an armoured skeleton): a rusted kettle
	-- helm with a brim over his skull, red eyes burning in the sockets, a breastplate over the
	-- ribs (the ribs showing under it), pauldrons, a belt with a tattered tabard, a spear with a
	-- leaf blade, and his lantern on a chain.
	local IRON2, RUST, CLOTH = "#55565a", "#6b4a35", "#5a1414"
	local function kit(n: string, s2: string, a: number, y: number, l: number, w: number, h: number, d: number, c: string, m: string, o: { [string]: any }?)
		local q: { [string]: any } = { tag = "guard" }
		for key, v in o or {} do
			q[key] = v
		end
		return put(out, gf, n, s2, a, y, l, w, h, d, c, m, q)
	end
	kit("Helm", "Egg", 0, 5.28, -0.04, 1.08, 0.78, 1.18, IRON2, "Metal")
	kit("HelmBrim", "Cylinder", 0, 5.02, -0.02, 0.08, 1.38, 1.4, shade(IRON2, 0.85), "Metal", { rz = HALF_PI })
	kit("HelmBand", "Cylinder", 0, 5.1, -0.04, 0.12, 1.12, 1.12, RUST, "CorrodedMetal", { rz = HALF_PI, fine = true })
	kit("HelmSpike", "Wedge", 0, 5.78, -0.04, 0.14, 0.3, 0.14, shade(IRON2, 1.1), "Metal", { fine = true })
	for _, e in { -1, 1 } do
		kit("EyeGlow", "Ball", e * 0.21, 4.75, 0.47, 0.13, 0.13, 0.13, "#ff3b20", "Neon")
		kit("Pauldron", "Egg", e * 0.86, 3.98, 0.02, 0.62, 0.4, 0.7, IRON2, "Metal", { rz = e * -0.35 })
		kit("PauldronRim", "Egg", e * 0.9, 3.86, 0.02, 0.66, 0.16, 0.74, RUST, "CorrodedMetal", { rz = e * -0.35, fine = true })
		kit("Greave", "Cylinder", e * 0.38, 0.55, 0.06, 0.55, 0.24, 0.26, IRON2, "Metal", { rz = HALF_PI, fine = true })
	end
	kit("Breastplate", "Egg", 0, 3.45, 0.2, 1.25, 1.05, 0.5, IRON2, "Metal")
	kit("PlateRidge", "Block", 0, 3.45, 0.45, 0.08, 0.85, 0.06, shade(IRON2, 1.15), "Metal", { fine = true })
	kit("Belt", "Cylinder", 0, 2.38, 0, 0.18, 1.0, 0.75, "#3a2a1a", "Leather", { rz = HALF_PI })
	kit("Buckle", "Block", 0, 2.38, 0.38, 0.22, 0.16, 0.05, "#9a8a4a", "Metal", { fine = true })
	kit("Tabard", "Block", 0, 1.75, 0.34, 0.75, 1.15, 0.05, CLOTH, "Fabric", { rx = 0.05 })
	kit("TabardTear", "Wedge", 0.18, 1.08, 0.34, 0.3, 0.25, 0.05, CLOTH, "Fabric", { rz = math.pi, fine = true })
	kit("TabardBack", "Block", 0, 1.85, -0.35, 0.8, 1.2, 0.05, shade(CLOTH, 0.85), "Fabric", { fine = true })
	-- The spear in his right hand, a leaf blade on a socket.
	kit("Spear", "Cylinder", 1.02, 3.1, 0.3, 6.2, 0.14, 0.14, "#3a2a1a", "Wood", { rz = HALF_PI })
	kit("SpearSocket", "Cylinder", 1.02, 6.25, 0.3, 0.35, 0.2, 0.2, IRON2, "Metal")
	kit("SpearHead", "Egg", 1.02, 6.8, 0.3, 0.1, 0.9, 0.32, shade(IRON2, 1.2), "Metal")
	-- The lantern in his left: a cage round a glowing glass, on a ring.
	kit("LanternRing", "Cylinder", -1.0, 2.0, 0.28, 0.06, 0.3, 0.3, IRON, "Metal", { fine = true })
	kit("LanternCap", "Wedge", -1.0, 1.75, 0.28, 0.5, 0.2, 0.5, IRON, "Metal")
	kit("Lantern", "Block", -1.0, 1.4, 0.28, 0.42, 0.55, 0.42, "#ffd27a", "Neon", { t = 0.2, light = { colour = "#ffcf7a", range = 18, brightness = 1.4 } })
	kit("LanternBase", "Block", -1.0, 1.08, 0.28, 0.5, 0.08, 0.5, IRON, "Metal")
	-- The north cells (x 60..180, z 210..250): a corridor along them, six cells with bars; lever 1
	-- in the far cell.
	room(out, 3, 100, 210, 140, 226, 12, { { side = "z0", at = 120, width = 8, height = 10 }, { side = "x0", at = 218, width = 6, height = 9 }, { side = "x1", at = 218, width = 6, height = 9 } }, DUNGEON)
	-- (The barred fronts need gaps in the cells' z0 walls: cells drawn with a door the cell's width.)
	local function barredCells(x0: number, x1: number, leverIn: boolean, seed: number)
		for k = 0, 2 do
			local c0 = x0 + k * (x1 - x0) / 3
			local c1 = c0 + (x1 - x0) / 3
			room(out, 3, c0, 226, c1, 244, 12, { { side = "z0", at = (c0 + c1) / 2, width = c1 - c0 - 1.5, height = 12 } }, DUNGEON)
			local open = leverIn and k == 2
			for b = 0, 9 do
				-- (The lever's cell: its barred door hangs open, bars 3..6 swung back into the cell.)
				if open and b >= 3 and b <= 6 then
					continue
				end
				put(out, f, "Bar", "Cylinder", c0 + 1.2 + b * (c1 - c0 - 2.4) / 9, 5.5, 226, 11, 0.32, 0.32, "#2a2826", "Metal", { rz = HALF_PI, solid = true })
			end
			if open then
				local dx = c0 + 1.2 + 3 * (c1 - c0 - 2.4) / 9
				for b = 0, 3 do
					put(out, f, "Bar", "Cylinder", dx - 0.2, 5.5, 226.6 + b * 1.05, 11, 0.32, 0.32, "#2a2826", "Metal", { rz = HALF_PI, solid = true })
				end
				put(out, f, "DoorFrame", "Block", dx - 0.2, 10.6, 228.2, 0.4, 0.4, 3.6, "#2a2826", "Metal", {})
				put(out, f, "Lock", "Block", dx - 0.2, 5.4, 229.9, 0.4, 0.8, 0.6, "#4a4038", "Metal", { fine = true })
			end
			put(out, f, "BarTop", "Block", (c0 + c1) / 2, 11, 226, c1 - c0, 0.4, 0.5, "#2a2826", "Metal", { fine = true })
			local cf = frame(ox + (c0 + c1) / 2, oy, oz + 243, math.pi)
			if leverIn and k == 2 then
				lever(out, frame(ox + (c0 + c1) / 2, oy, oz + 241.5, math.pi), 0, 0, "north")
				torch(out, frame(ox + c1, oy, oz + 235, -HALF_PI), 0, 7, "#ffb357", 16)
			else
				skeleton(out, cf, (hash(seed, k, 1) - 0.5) * 4, 1.2, true, nil, true)
				put(out, cf, "Staple", "Block", -1.2, 6.2, -0.85, 0.4, 0.4, 0.3, IRON, "Metal", { fine = true })
				chain(out, cf, -1.2, -0.7, 6, 3.6, true)
			end
			put(out, f, "Straw", "Block", (c0 + c1) / 2 + 2, 0.1, 238, 5, 0.2, 3, "#8a7a3a", "Grass", { fine = true })
			if not (leverIn and k == 2) then
				-- A plank bunk on two chains off the side wall, a blanket on it; a bowl by the bucket.
				-- (The next cell's wall stands in front of this one's side.)
				local bf = frame(ox + (if k < 2 then c1 - 2 else c1), oy, oz + 236, -HALF_PI)
				put(out, bf, "Bunk", "Block", 0, 2, 1.2, 6, 0.3, 2.3, WOOD, "WoodPlanks", { solid = true })
				put(out, bf, "Blanket", "Block", -0.8, 2.2, 1.25, 3.4, 0.12, 2.1, "#4a4436", "Fabric", { rz = 0.02, fine = true })
				for _, e in { -2.7, 2.7 } do
					put(out, bf, "Staple", "Block", e, 5.4, 0.15, 0.4, 0.4, 0.3, IRON, "Metal", { fine = true })
					for q = 0, 3 do
						local t = (q + 0.5) / 4
						put(out, bf, "Link", "Block", e, 5.3 - t * 3.1, 0.2 + t * 2, 0.12, 0.85, 0.45, IRON, "Metal", { rx = -0.57, fine = true })
					end
				end
				put(out, f, "Bowl", "Cylinder", c0 + 3.4, 0.2, 241.6, 0.4, 0.9, 0.9, "#5a5048", "Metal", { rz = HALF_PI, fine = true })
			end
			put(out, f, "Bucket", "Cylinder", c0 + 2, 0.6, 241, 1.2, 1, 1, "#4a4038", "Metal", { rz = HALF_PI, fine = true })
		end
	end
	-- (The cell blocks' corridors: a gap in their z1 wall for each cell's barred front.)
	local function fronts(x0: number, x1: number, extra: Door): { Door }
		local list = { extra }
		for k = 0, 2 do
			local c0 = x0 + k * (x1 - x0) / 3
			local c1 = c0 + (x1 - x0) / 3
			table.insert(list, { side = "z1", at = (c0 + c1) / 2, width = c1 - c0 - 1.5, height = 12 })
		end
		return list
	end
	room(out, 3, 64, 210, 100, 226, 12, fronts(64, 100, { side = "x1", at = 218, width = 6, height = 9 }), DUNGEON)
	room(out, 3, 140, 210, 176, 226, 12, fronts(140, 176, { side = "x0", at = 218, width = 6, height = 9 }), DUNGEON)
	barredCells(64, 100, false, 31)
	barredCells(140, 176, true, 37)
	for _, tx in { 82, 158 } do
		torch(out, frame(ox + tx, oy, oz + 212, 0), 0, 7)
	end
	page(out, frame(ox + 120, oy, oz + 226, math.pi), 0, 5, 0.03, Catacombs.JOURNAL[5], 2.8, 1.9)
	-- The spike corridor (south, x 100..140 then z 20..90): five strips of floor spikes, each up on
	-- its own beat; lever 2 in the torture room at its end.
	room(out, 3, 112, 30, 128, 90, 12, { { side = "z1", at = 120, width = 8, height = 10 }, { side = "z0", at = 120, width = 8, height = 10 }, { side = "x1", at = 60, width = 8, height = 10 } }, DUNGEON)
	for k = 0, 4 do
		local sz = 80 - k * 10
		local id = `sp{k + 1}`
		local x, y, z = W(3, 120, 0, sz)
		table.insert(Catacombs.SPIKES, { id = id, x = x, y = y, z = z, w = 15, d = 4.4, phase = k * 0.55 })
		put(out, f, "SpikePlate", "Block", 120, 0.02, sz, 15, 0.08, 4.4, "#2c2a28", "Metal", {})
		for a = 0, 6 do
			for b = 0, 1 do
				-- Spikes rest just under the plate (client/Catacombs raises them on their beat).
				put(out, f, "Spike", "Wedge", 113.6 + a * 2.1, -1, sz - 1 + b * 2, 0.5, 2.2, 0.6, "#8a8a8e", "Metal", { tag = `spike:{id}`, fine = a % 2 == 1 })
			end
		end
	end
	room(out, 3, 100, 6, 140, 30, 12, { { side = "z1", at = 120, width = 8, height = 10 } }, DUNGEON)
	lever(out, frame(ox + 120, oy, oz + 8, 0), 0, 0, "south")
	-- The rack: a plank bed on a frame, a roller at each end with its spokes, ropes to the middle.
	put(out, f, "Rack", "Block", 106, 2.2, 18, 2.4, 0.25, 8.4, "#4a3020", "WoodPlanks", { solid = true })
	for _, e in { -1, 1 } do
		put(out, f, "RackRail", "Block", 106 + e * 1.35, 2.1, 18, 0.45, 0.6, 9.6, WOOD_DARK, "Wood", {})
		for _, z in { 13.6, 22.4 } do
			put(out, f, "RackLeg", "Block", 106 + e * 1.35, 0.95, z, 0.45, 1.9, 0.45, WOOD_DARK, "Wood", { fine = true })
		end
	end
	for _, z in { 13.4, 22.6 } do
		put(out, f, "RackWheel", "Cylinder", 106, 2.6, z, 3.4, 0.7, 0.7, "#3a2418", "Wood", {})
		for q = 0, 1 do
			put(out, f, "RackSpoke", "Block", 107.85, 2.6, z, 0.2, 2.2, 0.2, "#3a2418", "Wood", { rx = q * HALF_PI + 0.4, fine = true })
		end
		put(out, f, "Rope", "Cylinder", 106, 2.45, z + (if z < 18 then 1.6 else -1.6), 3.2, 0.12, 0.12, "#8a6a3a", "Fabric", { ry = HALF_PI, fine = true })
	end
	-- The iron maiden, its door hanging open: bands, a face, spikes inside the door.
	do
		local mf = frame(ox + 135, oy, oz + 12, -0.3)
		put(out, mf, "IronMaiden", "Block", 0, 4, 0, 3.2, 8, 3, "#3a3836", "Metal", { solid = true })
		put(out, mf, "MaidenHead", "Egg", 0, 8.2, 0, 2.6, 1.4, 2.6, "#3a3836", "Metal", {})
		put(out, mf, "MaidenFace", "Egg", 0, 7, 1.4, 1.4, 1.8, 0.6, "#4a4846", "Metal", { fine = true })
		put(out, mf, "MaidenEyes", "Block", 0, 7.3, 1.7, 0.8, 0.12, 0.06, "#0a0808", "SmoothPlastic", { fine = true })
		for _, y in { 1, 3.4, 5.8 } do
			put(out, mf, "MaidenBand", "Block", 0, y, 0, 3.36, 0.3, 3.16, "#262422", "Metal", { fine = true })
		end
		put(out, mf, "MaidenDoor", "Block", 2.2, 4, 2.2, 0.25, 7.6, 2.8, "#34322f", "Metal", { ry = -0.9 })
		for q = 0, 5 do
			put(out, mf, "MaidenSpike", "Wedge", 2.0 + (q % 2) * 0.3, 1.6 + q * 1.1, 1.8 + (q % 2) * 0.5, 0.14, 0.5, 0.2, "#8a8a8e", "Metal", { ry = -0.9 - HALF_PI, rx = -HALF_PI, fine = true })
		end
	end
	-- A cage hung from the ceiling, a brazier by the lever, stocks by the door.
	cage(out, f, 128, 24, 12, 4.2)
	brazier(out, f, 112, 10, "#ff7a2a", 24)
	do
		local sf = frame(ox + 108, oy, oz + 27.2, math.pi)
		for _, e in { -1.6, 1.6 } do
			put(out, sf, "StocksPost", "Block", e, 1.6, 0, 0.5, 3.2, 0.5, WOOD_DARK, "Wood", {})
		end
		put(out, sf, "Stocks", "Block", 0, 2.4, 0, 3.8, 1.2, 0.45, WOOD, "WoodPlanks", { solid = true })
		put(out, sf, "StocksSplit", "Block", 0, 2.4, 0.24, 3.8, 0.05, 0.04, "#1e140c", "SmoothPlastic", { fine = true })
		for _, e in { -1.1, 0, 1.1 } do
			put(out, sf, "StocksHole", "Cylinder", e, 2.4, 0.24, 0.04, if e == 0 then 0.75 else 0.45, if e == 0 then 0.75 else 0.45, "#0c0806", "SmoothPlastic", { ry = HALF_PI, fine = true })
		end
	end
	torch(out, frame(ox + 100, oy, oz + 18, HALF_PI), 0, 7, "#ff8a4a", 20)
	torch(out, frame(ox + 140, oy, oz + 18, -HALF_PI), 0, 7, "#ff8a4a", 20)
	-- The fire grates (east of the north cells... the hall's x1 side is the portcullis; the fire
	-- corridor runs off the south door's other way: x 140..230, z 50..66), lever 3 at its end.
	room(out, 3, 128, 52, 228, 68, 12, { { side = "x0", at = 60, width = 8, height = 10 }, { side = "x1", at = 60, width = 8, height = 10 } }, DUNGEON)
	-- (A doorway from the spike corridor into it.)
	for k = 0, 5 do
		local jx = 140 + k * 15
		local id = `fj{k + 1}`
		local x, y, z = W(3, jx, 0, 60)
		table.insert(Catacombs.JETS, { id = id, x = x, y = y, z = z, phase = k * 0.7, level = 3 })
		-- The grate: an iron frame over a fire pit glowing between its bars.
		put(out, f, "GrateGlow", "Block", jx, 0.02, 60, 4.0, 0.06, 13.6, "#c2410f", "Neon", { t = 0.25 })
		for _, e in { -1, 1 } do
			put(out, f, "Grate", "Block", jx + e * 2.1, 0.08, 60, 0.3, 0.14, 14, "#1f1d1b", "Metal", {})
			put(out, f, "Grate", "Block", jx, 0.08, 60 + e * 6.85, 4.5, 0.14, 0.3, "#1f1d1b", "Metal", {})
		end
		for b = -2, 2 do
			put(out, f, "GrateBar", "Block", jx + b * 0.8, 0.12, 60, 0.25, 0.12, 13.6, "#3a3632", "Metal", { fine = true })
		end
		-- The fire: a wall of real flame roaring up out of the grate (particles through its
		-- whole box: client/Catacombs jetFire, with a white-hot inner flame). No solid core part:
		-- any solid shape read as a bar. (Kegan, 2026-12-21: blob, then "a cylinder, not a flame".)
		put(out, f, "Fire", "Block", jx, 4, 60, 3, 8, 12, "#ff7a1f", "SmoothPlastic", { t = 1, tag = `jet:{id}`, fx = "jet", light = { colour = "#ff7a2a", range = 20, brightness = 1.6 } })
		put(out, f, "Soot", "Block", jx, 11.9, 60, 6, 0.1, 15, SOOT, "SmoothPlastic", { fine = true })
	end
	room(out, 3, 228, 46, 252, 74, 12, { { side = "x0", at = 60, width = 8, height = 10 } }, DUNGEON)
	lever(out, frame(ox + 250, oy, oz + 60, -HALF_PI), 0, 0, "east")
	-- A suit of armour on a stand against the back wall, a halberd in its fist.
	do
		local af = frame(ox + 240, oy, oz + 46, 0)
		local steel, dark = "#6c6e73", "#3a3b3f"
		put(out, af, "Armour", "Block", 0, 0.3, 1.2, 2.4, 0.6, 1.8, "#3b3631", "Slate", { solid = true })
		for _, e in { -1, 1 } do
			put(out, af, "Sabaton", "Wedge", e * 0.4, 0.8, 1.45, 0.42, 0.4, 0.9, steel, "Metal", { fine = true })
			put(out, af, "Greave", "Cylinder", e * 0.4, 1.75, 1.2, 1.5, 0.46, 0.46, steel, "Metal", { rz = HALF_PI })
			put(out, af, "Knee", "Egg", e * 0.4, 2.55, 1.32, 0.5, 0.45, 0.5, steel, "Metal", { fine = true })
			put(out, af, "Cuisse", "Cylinder", e * 0.4, 3.2, 1.2, 1.1, 0.56, 0.56, steel, "Metal", { rz = HALF_PI })
			put(out, af, "Pauldron", "Egg", e * 0.95, 5.15, 1.2, 0.8, 0.6, 0.9, steel, "Metal", {})
			put(out, af, "Vambrace", "Cylinder", e * 1.05, 4.3, 1.25, 1.3, 0.36, 0.36, steel, "Metal", { rz = HALF_PI })
			put(out, af, "Gauntlet", "Block", e * 1.05, 3.5, 1.35, 0.38, 0.5, 0.42, dark, "Metal", { fine = true })
		end
		put(out, af, "Tasset", "Block", 0, 3.75, 1.3, 1.4, 0.6, 0.7, dark, "Metal", {})
		put(out, af, "Breastplate", "Egg", 0, 4.5, 1.3, 1.6, 1.7, 1, steel, "Metal", {})
		put(out, af, "Gorget", "Cylinder", 0, 5.45, 1.2, 0.3, 0.7, 0.7, dark, "Metal", { rz = HALF_PI })
		put(out, af, "Helm", "Cylinder", 0, 5.95, 1.2, 0.9, 0.86, 0.86, steel, "Metal", { rz = HALF_PI })
		put(out, af, "HelmTop", "Egg", 0, 6.45, 1.2, 0.86, 0.5, 0.86, steel, "Metal", {})
		put(out, af, "Visor", "Block", 0, 5.95, 1.64, 0.6, 0.1, 0.05, "#050505", "SmoothPlastic", { fine = true })
		put(out, af, "Plume", "Egg", 0, 6.85, 1.05, 0.25, 0.6, 0.8, "#7a1616", "Fabric", { rx = 0.4, fine = true })
		put(out, af, "Halberd", "Cylinder", 1.05, 4, 1.65, 7.6, 0.16, 0.16, "#3b2a1c", "Wood", { rz = HALF_PI })
		put(out, af, "HalberdHead", "Wedge", 1.05, 7.95, 1.65, 0.06, 0.9, 0.7, steel, "Metal", { fine = true })
		put(out, af, "HalberdAxe", "Block", 1.05, 7.3, 1.95, 0.06, 0.7, 0.55, steel, "Metal", { fine = true })
	end
	put(out, f, "Shields", "Cylinder", 244, 6, 46.2, 0.3, 2.6, 2.6, "#6a1414", "Metal", { rz = HALF_PI, ry = HALF_PI, fine = true })
	torch(out, frame(ox + 240, oy, oz + 74, math.pi), 0, 7)
	page(out, frame(ox + 236, oy, oz + 46, 0), 0, 5, 0.03, Catacombs.JOURNAL[6], 2.8, 1.9)
	weaponRack(out, frame(ox + 246.5, oy, oz + 74, math.pi), 0, 0.6)
	barrel(out, f, 233.6, 71.8, 3, 41)
	barrel(out, f, 236.4, 72.2, 2.6, 42)
	-- A doorway joins the spike corridor to the fire corridor: the spike corridor's x1 wall at z 60.
	-- (room() above drew the fire corridor's x0 door at z 60; the spike corridor needs one too.)
	-- The portcullis room (x 180..220, z 130..170): the stair down, behind the gate.
	room(out, 3, 180, 130, 220, 170, 16, { { side = "x0", at = 150, width = 10, height = 12 } }, DUNGEON)
	put(out, f, "Portcullis", "Block", 180, 6, 150, 0.6, 12, 10, "#2a2826", "Metal", { solid = true, tag = "gate:portcullis", t = 1 })
	for b = 0, 7 do
		put(out, f, "PortBar", "Block", 180, 6, 145.6 + b * 1.25, 0.3, 12, 0.3, "#2a2826", "Metal", { tag = "gate:portcullis" })
	end
	for b = 0, 4 do
		put(out, f, "PortCross", "Block", 180, 1.5 + b * 2.4, 150, 0.3, 0.3, 10, "#2a2826", "Metal", { tag = "gate:portcullis" })
	end
	for _, e in { -1, 1 } do
		skull(out, frame(ox + 179, oy, oz + 150 + e * 6.4, -HALF_PI), 0, 11, 0.6, 1.2, BONE, 0, false)
	end
	-- The way down: a pit with a spiral stair, red light coming up.
	put(out, f, "PitRim", "Cylinder", 205, 0.15, 150, 0.3, 10, 10, "#605a52", "Cobblestone", { rz = HALF_PI })
	put(out, f, "PitDark", "Cylinder", 205, 0.18, 150, 0.3, 8.4, 8.4, "#000000", "SmoothPlastic", { rz = HALF_PI })
	put(out, f, "HellGlow", "Block", 205, -2, 150, 0.2, 0.2, 0.2, "#000000", "SmoothPlastic", { t = 1, light = { colour = "#ff4a1a", range = 16, brightness = 1.6 } })
	plaque(out, frame(ox + 220, oy, oz + 150, -HALF_PI), 0, 7, "THE FIRE BELOW", 7, 1.8)
	for _, z in { 138, 162 } do
		brazier(out, f, 192, z, "#ff6a2a", 28)
	end
	for _, rm in ROOMS do
		if rm.level == 3 and ((rm.x0 == 112 and rm.z0 == 30) or (rm.x0 == 128 and rm.z0 == 52)) then
			rm.trap = true
		end
	end
	dress(out, 3, "dungeon")
	Catacombs.L3_DOWN = spot(3, 205, 3, 150)
	-- The prize chest past the pit, facing the gate you came through.
	prizeChest(out, frame(ox + 213, oy, oz + 141, -HALF_PI), 3, "IRON SKULL TROPHY + COINS + 25 GEMS")
	Catacombs.L3_CHEST = { x = ox + 213, y = oy, z = oz + 141 }
	Catacombs.L3_CHECKS = { Catacombs.L3_ARRIVE, spot(3, 66, 3, 150, -HALF_PI), spot(3, 120, 3, 94, 0), spot(3, 135, 3, 60, -HALF_PI) }
	return out
end

-- ---------------------------------------------------------------------------------------------
-- Level 4: Inferno Gate. A cavern over a lake of lava; basalt columns, flame jets, a crumbling
-- bridge, and the Hell Gate on its far shore: horns, teeth, a vault with the chest.

local LAVA4 = -2.5 -- feet under this over the lava: you're burnt (back to a checkpoint)
Catacombs.LAVA4 = LAVA4
local function level4(): { Piece }
	local out: { Piece } = {}
	local ox, oy, oz = W(4, 0, 0, 0)
	local f = frame(ox, oy, oz, 0)
	local ROCK, ROCK2 = "#2a201d", "#3a2c27"
	-- The lava: a glowing sheet, cooler crust floating on it.
	put(out, f, "Lava", "Block", 180, -4, 150, 440, 1, 380, "#ff4f12", "Neon", { t = 0, light = { colour = "#ff5a1a", range = 60, brightness = 2.5, surface = true } })
	put(out, f, "LavaGlow", "Block", 180, -3.2, 150, 440, 0.4, 380, "#ff7a1f", "CrackedLava", { t = 0.35 })
	for k = 1, 26 do
		local cx, cz = -20 + hash(k, 4, 1) * 400, -20 + hash(k, 4, 2) * 340
		put(out, f, "Crust", "Block", cx, -3.4, cz, 4 + hash(k, 4, 3) * 10, 0.5, 3 + hash(k, 4, 4) * 8, "#2a1a14", "Basalt", { ry = hash(k, 4, 5) * 3, fine = k % 2 == 0 })
	end
	put(out, f, "Embers", "Block", 180, 2, 150, 300, 0.2, 260, "#000000", "SmoothPlastic", { t = 1, fx = "embers" })
	-- The cavern: rough rock walls in great slabs, a ceiling far up with stalactites.
	for k = 0, 11 do
		local a = k / 12 * math.pi * 2
		local cx, cz = 180 + math.cos(a) * 215, 150 + math.sin(a) * 185
		if k == 6 then
			-- (The west wall: split round the passage from the long stair.)
			for _, e in { -1, 1 } do
				put(out, f, "CaveWall", "Block", cx, 25, cz + e * 34.5, 30, 90, 51, ROCK, "Basalt", { solid = true })
			end
			-- (Topped inside the cave's roof, not poking up through the floors over it.)
			put(out, f, "CaveWall", "Block", cx, 39.45, cz, 30, 50.9, 18, ROCK, "Basalt", { solid = true })
			continue
		end
		put(out, f, "CaveWall", "Block", cx, 25, cz, 120, 90, 30, if k % 2 == 0 then ROCK else ROCK2, "Basalt", { ry = -a + HALF_PI, solid = true })
	end
	put(out, f, "CaveRoof", "Block", 180.25, 62, 150, 459.5, 6, 400, ROCK, "Basalt", { solid = true })
	for k = 1, 22 do
		local cx, cz = hash(k, 6, 1) * 360, hash(k, 6, 2) * 300
		local len = 6 + hash(k, 6, 3) * 18
		put(out, f, "Stalactite", "Wedge", cx, 59 - len / 2, cz, 3 + hash(k, 6, 4) * 3, len, 3, "#241a17", "Basalt", { rz = math.pi, ry = hash(k, 6, 5) * 3, fine = k % 3 ~= 0 })
	end
	put(out, f, "Fill", "Block", 180, 30, 150, 0.2, 0.2, 0.2, "#000000", "SmoothPlastic", { t = 1, light = { colour = "#ff5a1f", range = 60, brightness = 0.6 } })
	for _, c in { { 60, 60 }, { 300, 60 }, { 60, 250 }, { 300, 250 }, { 180, 150 } } do
		put(out, f, "LavaLight", "Block", c[1], 2, c[2], 0.2, 0.2, 0.2, "#000000", "SmoothPlastic", { t = 1, light = { colour = "#ff4a12", range = 60, brightness = 0.9 } })
	end
	-- Basalt columns crowding the foot of each cavern wall, standing out of the lava at their own
	-- heights, glowing where the lava licks them (not by the way in, nor behind the gate).
	for k = 0, 11 do
		if k == 6 or k == 0 then
			continue
		end
		local a = k / 12 * math.pi * 2
		local cx, cz = 180 + math.cos(a) * 215, 150 + math.sin(a) * 185
		local nx, nz = -math.cos(a), -math.sin(a)
		for q = 0, 8 do
			local t = -48 + q * 12 + (hash(k, q, 41) - 0.5) * 5
			local inset = 16.5 + hash(k, q, 42) * 4
			local px, pz = cx + nx * inset - nz * t, cz + nz * inset + nx * t
			local cw = 4 + hash(k, q, 43) * 4
			-- (Not buried in the next wall round, where two slabs meet.)
			local buried = false
			for _, j in { k - 1, k + 1 } do
				local b = j / 12 * math.pi * 2
				local bx, bz = 180 + math.cos(b) * 215, 150 + math.sin(b) * 185
				local rx, rz = px - bx, pz - bz
				local along = math.abs(rx * math.cos(b) + rz * math.sin(b))
				local across = math.abs(-rx * math.sin(b) + rz * math.cos(b))
				if along < 15 + cw and across < 60 + cw then
					buried = true
				end
			end
			if buried then
				continue
			end
			local ch = 14 + hash(k, q, 44) * 34
			put(out, f, "WallColumn", "Block", px, -4 + ch / 2, pz, cw, ch, cw * 0.87, if q % 2 == 0 then ROCK else ROCK2, "Basalt", { ry = hash(k, q, 45) * 3, fine = q % 3 == 1 })
			put(out, f, "WallColumnTop", "Block", px, -4 + ch + 0.08, pz, cw + 0.2, 0.3, cw * 0.87 + 0.2, "#3b2d28", "Basalt", { ry = hash(k, q, 45) * 3, fine = true })
		end
	end
	-- (The run lit along its length, so every jump can be seen: a warm wash from the lava.)
	for k = 0, 6 do
		put(out, f, "RunLight", "Block", 30 + k * 40, 9, 150, 0.2, 0.2, 0.2, "#000000", "SmoothPlastic", { t = 1, light = { colour = "#ff8a3a", range = 34, brightness = 0.7 } })
	end
	-- Detail: lava falls pouring down the cavern walls, glowing veins in the rock, obsidian spires
	-- standing out of the lava, cages hung high on chains (all well clear of the run).
	for k, a in { 0.5, 1.6, 2.6, 3.9, 5.2 } do
		local cx, cz = 180 + math.cos(a) * 196, 150 + math.sin(a) * 168
		local ff = frame(ox + cx, oy, oz + cz, math.atan2(-math.cos(a), -math.sin(a)))
		-- A lava fall: a channel cut in the rock, the flow in strands of different heat (white-hot
		-- in its heart, dark crust curling at its edges), pouring into a churning pool. (Kegan,
		-- 2026-12-21: the Inferno's lava was flat blobs of orange.)
		put(out, ff, "FallChannel", "Block", 0, 26, -0.6, 9, 58, 1, "#1a110e", "Basalt", { fine = k % 2 == 0 })
		-- (The sheet itself glows, so the strands read as one pour, not bars with dark gaps
		-- between; Studio walk 2026-12-21.)
		put(out, ff, "LavaFall", "Block", 0, 26, 0, 6.4, 58, 0.5, "#d9461a", "Neon", { t = 0.1 })
		-- Strands of hotter flow over it: each one unbroken rope of lava from lip to pool, leaning a
		-- little. (Lengths of block read as stepped yellow strips in Studio, 2026-12-21.)
		for q, st in { { -1.9, 1.3, "#ff6418" }, { 0.2, 1.9, "#ff7f26" }, { 2.1, 1.0, "#ff6418" } } do
			local lean = (hash(k * 7 + q, 1, 63) - 0.5) * 0.02
			put(out, ff, "LavaStrand", "Cylinder", st[1], 26, 0.3, 58.4, st[2], st[2], st[3], "Neon", { t = 0.2, rz = HALF_PI + lean })
		end
		put(out, ff, "LavaFallCore", "Cylinder", 0.3, 26, 0.55, 58, 0.5, 0.5, "#ffc060", "Neon", { t = 0.35, rz = HALF_PI })
		-- (Molten licks pouring down its face from the lip: client/Catacombs pour.)
		put(out, ff, "LavaPour", "Block", 0, 54.5, 1.1, 5, 0.4, 0.4, "#ff8a2a", "SmoothPlastic", { t = 1, fx = "pour" })
		for _, e in { -1, 1 } do
			put(out, ff, "FallCrust", "Cylinder", e * 3.3, 26, 0.15, 58, 0.9, 0.9, "#3a1a10", "Rock", { rz = HALF_PI })
		end
		-- The pool it pours into: cracked, glowing lava with a brighter churn where the fall lands,
		-- lumps of crust riding on it, flames licking up all over it (client/Catacombs flame).
		put(out, ff, "Splash", "Cylinder", 0, -2.9, 3, 0.3, 11, 11, "#d24a1a", "CrackedLava", { rz = HALF_PI })
		put(out, ff, "SplashChurn", "Cylinder", 0, -2.72, 1.6, 0.1, 4.6, 4.6, "#ff9a3a", "Neon", { rz = HALF_PI, t = 0.25 })
		-- Where it lands: a heaped churn of lava thrown up round the foot of the fall.
		for q = 0, 3 do
			local qa = (q - 1.5) * 0.7
			put(out, ff, "SplashMound", "Egg", math.sin(qa) * 3.2, -2.3, 1.6 + math.cos(qa) * 1.6, 4.2, 2.2 + (q % 2) * 0.9, 3.4, if q % 2 == 0 then "#ff7a26" else "#e85a1c", "Neon", { t = 0.15, ry = qa })
		end
		for q = 0, 4 do
			-- (On the pool's open side: behind, the cavern's foot columns swallowed them.)
			local qa = (q + 0.5) / 5 * math.pi
			put(out, ff, "SplashCrust", "Ball", math.cos(qa) * 3.2, -2.7, 3 + math.sin(qa) * 2.6, 1.6, 0.5, 1.2, "#2a1410", "Rock", { ry = qa, fine = q % 2 == 1 })
		end
		put(out, ff, "SplashFire", "Block", 0, -1.6, 3, 6, 2, 4, "#ff8a2a", "SmoothPlastic", { t = 1, fx = "flame", light = { colour = "#ff6a1f", range = 40, brightness = 1.2, flicker = true } })
		put(out, ff, "FallLip", "Block", 0, 55.5, 1, 10, 2, 3, ROCK, "Basalt", { fine = k % 2 == 0 })
	end
	-- (No glowing veins on the cavern walls: the rock there is too uneven for a flat strip, and
	-- they stood off it like floating red sticks; Studio check 2026-12-21.)
	local spires = 0
	for k = 1, 60 do
		if spires >= 16 then
			break
		end
		local sx, sz = -10 + hash(k, 8, 1) * 360, -10 + hash(k, 8, 2) * 320
		-- (Off the run's band, and off the shore.)
		if math.abs(sz - 150) < 34 or sx > 290 or sx < 20 or ((sx - 180) / 188) ^ 2 + ((sz - 150) / 158) ^ 2 > 1 then
			continue
		end
		spires += 1
		local sh = 10 + hash(k, 8, 3) * 26
		local sw = 3 + hash(k, 8, 4) * 4
		put(out, f, "Spire", "Wedge", sx, -3 + sh / 2, sz, sw, sh, sw, "#120c0b", "Basalt", { ry = hash(k, 8, 5) * 6, solid = true })
		put(out, f, "SpireBack", "Wedge", sx, -3 + sh * 0.35, sz, sw, sh * 0.7, sw, "#1a1110", "Basalt", { ry = hash(k, 8, 5) * 6 + math.pi, fine = true })
		put(out, f, "SpireFoot", "Cylinder", sx, -3.1, sz, 0.4, sw * 1.8, sw * 1.8, "#ffb04a", "Neon", { rz = HALF_PI, t = 0.35, fine = true })
	end
	for k, c in { { 70, 118 }, { 150, 182 }, { 214, 120 } } do
		local cf = frame(ox + c[1], oy, oz + c[2], hash(k, 9, 1) * 3)
		chain(out, cf, 0, 0, 59, 36, false)
		put(out, cf, "CageTop", "Cylinder", 0, 35.6, 0, 0.5, 5, 5, IRON, "Metal", { rz = HALF_PI })
		put(out, cf, "CageFloor", "Cylinder", 0, 28.2, 0, 0.5, 5, 5, IRON, "Metal", { rz = HALF_PI })
		for b = 0, 9 do
			local ba = b / 10 * math.pi * 2
			-- (Upright: they lay on their sides, sticking out of the cage, audit 2026-12-21.)
			put(out, cf, "CageBar", "Cylinder", math.cos(ba) * 2.3, 31.9, math.sin(ba) * 2.3, 7.4, 0.22, 0.22, IRON, "Metal", { rz = HALF_PI, fine = b % 2 == 1 })
		end
		local inner = frame(cf.x, cf.y + 28.4, cf.z, cf.yaw)
		skeleton(out, inner, 0, -0.8, true, nil, true)
	end
	-- Bones and skulls on the ledge where you come in; Elias's rope and his guttered lantern.
	for k = 1, 6 do
		bone(out, f, 4 + hash(k, 10, 1) * 12, 0.15, 140 + hash(k, 10, 2) * 20, 2 + hash(k, 10, 3), hash(k, 10, 4) * 3, BONE_OLD, true)
	end
	skull(out, f, 15, 0.45, 160.5, 0.9, BONE_OLD, 2.4, true)
	skull(out, f, 16.2, 0.45, 159.4, 0.8, BONE_OLD, 0.9, true)
	put(out, f, "Rope", "Cylinder", 2.6, 0.3, 158.5, 0.6, 2.4, 2.4, "#8a6a3a", "Fabric", { rz = HALF_PI })
	put(out, f, "RopeHole", "Cylinder", 2.6, 0.62, 158.5, 0.05, 1, 1, "#3a2818", "Fabric", { rz = HALF_PI, fine = true })
	put(out, f, "Lantern", "Block", 3.2, 0.7, 142, 0.8, 1.2, 0.8, "#3a3632", "Metal", { rz = 1.4 })
	put(out, f, "LanternGlass", "Block", 3.2, 0.7, 142, 0.6, 0.9, 0.6, "#c9b98a", "Glass", { rz = 1.4, t = 0.4, fine = true })
	-- The way in: a ledge at the cavern's west end, the stair coming down onto it.
	local top4 = shaft(out, 4, { floor = "#3a2c27", floorM = "Basalt", wall = "#2a201d", wallM = "Basalt", ceil = "#1a1311" })
	Catacombs.L4_ARRIVE = spot(4, 6, 3, 150, -HALF_PI)
	Catacombs.L4_OUT = top4
	-- The run: columns, crumbling crust, a checkpoint island, flame jets between, the bridge.
	local run = hops(4, "r-", {
		{ "start", 10, 150, 0, 20, 24, 0 },
		{ "pillar", 23.6, 147, 0.5, 4, 4, 0.1 },
		{ "pillar", 31.4, 151.4, 1, 3.6, 3.6, 0 },
		{ "crumble", 39.4, 148, 1.4, 4.2, 4.2, 0.3 },
		{ "pillar", 47.2, 144.6, 1.8, 3.8, 3.8, 0 },
		{ "pillar", 54.6, 140.2, 2.3, 4, 4, 0.2 },
		{ "pillar", 62.4, 137.4, 2.8, 3.8, 3.8, 0 },
		{ "crumble", 70.6, 139.6, 3.2, 4, 4, 0 },
		{ "pillar", 78.6, 142.8, 3.6, 3.4, 3.4, 0.1 },
		{ "check", 91, 146, 4, 12, 12, 0 },
		{ "pillar", 103.4, 148.6, 4.5, 3.2, 3.2, 0 },
		{ "pillar", 110.8, 152.6, 5, 3.2, 3.2, 0.2 },
		{ "crumble", 118.6, 155.4, 5.4, 3.8, 3.8, 0 },
		{ "crumble", 126.6, 156.6, 5.8, 3.8, 3.8, 0 },
		{ "crumble", 134.6, 155.6, 6.2, 3.8, 3.8, 0 },
		{ "pillar", 142.2, 152.4, 6.7, 3.6, 3.6, 0 },
		{ "pillar", 149, 148, 7.2, 3.6, 3.6, 0 },
		{ "pillar", 155.6, 143.4, 7.7, 3, 3, 0.3 },
		{ "check", 167, 140, 8, 12, 12, 0 },
		{ "pillar", 179.2, 142.4, 8.5, 3.4, 3.4, 0 },
		{ "pillar", 186.4, 146.2, 9, 3.2, 3.2, 0 },
		{ "crumble", 193.6, 150.2, 9.4, 3.4, 3.4, 0.2 },
		{ "pillar", 200.6, 154.4, 9.9, 2.8, 2.8, 0 },
		{ "pillar", 207.8, 157.6, 10.4, 2.8, 2.8, 0 },
		{ "crumble", 215.4, 158.6, 10.8, 3.4, 3.4, 0 },
		{ "pillar", 222.8, 156.4, 11.3, 2.8, 2.8, 0 },
		{ "pillar", 229.6, 152.6, 11.8, 2.8, 2.8, 0 },
		{ "check", 241, 150, 12, 12, 12, 0 },
	})
	hopPieces(out, run, "inferno")
	-- Flame jets: vents on the checkpoint islands' far sides and between them, blasting up on a beat.
	for k, j in { { 85, 140 }, { 97, 152 }, { 161, 134 }, { 173, 146 }, { 235, 144 }, { 247, 156 } } do
		local id = `ij{k}`
		local x, y, z = W(4, j[1], 4 + (if k <= 2 then 0 elseif k <= 4 then 4 else 8), j[2])
		table.insert(Catacombs.JETS, { id = id, x = x, y = y, z = z, phase = k * 0.9, level = 4 })
		local jf = frame(x, y, z, 0)
		-- The vent: a cone of cooled basalt round a glowing throat, slag crusted on its lip.
		put(out, jf, "Vent", "Cylinder", 0, 0.25, 0, 0.5, 3.4, 3.4, "#1a120f", "Rock", { rz = HALF_PI })
		put(out, jf, "VentLip", "Cylinder", 0, 0.62, 0, 0.3, 2.4, 2.4, "#241914", "Rock", { rz = HALF_PI })
		for q = 0, 4 do
			local qa = q / 5 * math.pi * 2 + k
			put(out, jf, "Slag", "Ball", math.cos(qa) * 1.35, 0.6, math.sin(qa) * 1.35, 0.55, 0.4, 0.6, "#2e1f18", "Rock", { ry = qa, fine = true })
		end
		put(out, jf, "VentGlow", "Cylinder", 0, 0.8, 0, 0.1, 1.4, 1.4, "#ff6a1f", "Neon", { rz = HALF_PI })
		-- The jet: a column of real flame (client/Catacombs jetFire, white-hot inner flame). No
		-- solid core part. (Kegan, 2026-12-21: blobs of orange, then "a cylinder, not a flame".)
		put(out, jf, "Fire", "Block", 0, 5.8, 0, 2.4, 10, 2.4, "#ff8a2a", "SmoothPlastic", { t = 1, tag = `jet:{id}`, fx = "jet", light = { colour = "#ff7a2a", range = 22, brightness = 1.6 } })
	end
	-- The bridge to the gate: a narrow stone span (x 247..300) that cracks as you cross (crumbles
	-- in sections), chains for rails, bones underfoot.
	local bridge = hops(4, "b-", {
		{ "crumble", 251.6, 150, 12, 3.4, 5, 0 },
		{ "crumble", 255.2, 150, 12, 3.4, 5, 0 },
		{ "crumble", 258.8, 150, 12, 3.4, 5, 0 },
		{ "crumble", 262.4, 150, 12, 3.4, 5, 0 },
		{ "crumble", 266, 150, 12, 3.4, 5, 0 },
		{ "crumble", 269.6, 150, 12, 3.4, 5, 0 },
		{ "crumble", 273.2, 150, 12, 3.4, 5, 0 },
		{ "crumble", 276.8, 150, 12, 3.4, 5, 0 },
		{ "finish", 300, 150, 12, 36, 60, 0 },
	})
	for _, h in bridge do
		if h.kind == "crumble" then
			local bf = frame(h.x, h.y, h.z, 0)
			local tag = `crumble:4:{h.id}`
			put(out, bf, "Bridge", "Block", 0, -1, 0, h.w - 0.1, 2, h.d, "#4a3a33", "Cobblestone", { solid = true, tag = tag })
			put(out, bf, "BridgeUnder", "Wedge", 0, -3, 0, h.w - 0.2, 2, h.d - 0.6, "#2a201d", "Basalt", { rx = math.pi, tag = tag, fine = true })
		end
	end
	for _, e in { -1, 1 } do
		chain(out, f, 264, 150 + e * 2.6, 15.28, 13.4, true)
		put(out, f, "RailPost", "Block", 249.6, 14, 150 + e * 2.6, 0.6, 4, 0.6, IRON, "Metal", {})
		put(out, f, "RailPost", "Block", 279, 14, 150 + e * 2.6, 0.6, 4, 0.6, IRON, "Metal", {})
		put(out, f, "Rail", "Block", 264.3, 15.4, 150 + e * 2.6, 29.4, 0.25, 0.25, IRON, "Metal", { fine = true })
	end
	-- The fire behind you on the bridge: step onto it and a wall of flame comes along it after you
	-- (client/Catacombs runs it; Catacombs.chaseFront says where its front is).
	Catacombs.CHASE = { x0 = ox + 249.6, x1 = ox + 281, z = oz + 150, y = oy + 12, speed = 7.5, delay = 1.5 }
	-- Rocks falling from the cavern roof onto the shore before the gate: a shadow grows where one
	-- will land, then it drops (Catacombs.dropHits).
	for k, d in { { 287, 147 }, { 292, 154 }, { 297, 146 }, { 302, 153 } } do
		local id = `dr{k}`
		local x, y, z = W(4, d[1], 12, d[2])
		table.insert(Catacombs.DROPS, { id = id, x = x, y = y, z = z, phase = k * 0.27 })
		local df = frame(x, y, z, 0)
		put(out, df, "DropShadow", "Cylinder", 0, 0.17, 0, 0.04, Catacombs.DROP_R * 2, Catacombs.DROP_R * 2, "#0a0505", "SmoothPlastic", { rz = HALF_PI, t = 1, tag = `dropshadow:{id}` })
		-- A boulder of black basalt: one round mass with two lumps, lava glowing in its cracks.
		local rot = k * 0.7
		local function rp(name: string, shape: string, a: number, y: number, l: number, w: number, h: number, d: number, col: string, mat: string, fine: boolean, t: number?)
			local c, sn = math.cos(rot), math.sin(rot)
			put(out, df, name, shape, a * c + l * sn, y, -a * sn + l * c, w, h, d, col, mat, { ry = rot, tag = `drop:{id}`, fine = fine, t = t })
		end
		rp("Rock", "Egg", 0, 1.35, 0, 3.4, 2.7, 3.1, "#2a201d", "Basalt", false)
		rp("RockLump", "Egg", 0.9, 1.9, 0.6, 2.2, 1.8, 2, "#33271f", "Basalt", true)
		rp("RockLump", "Egg", -0.8, 1.1, -0.7, 2, 1.5, 1.8, "#241b18", "Basalt", true)
		rp("RockCrack", "Egg", 0, 1.5, 1.52, 2.2, 0.16, 0.16, "#ff6a22", "Neon", true, 0.15)
		rp("RockCrack", "Egg", -1.66, 1.3, 0.2, 0.16, 1.4, 0.16, "#ff6a22", "Neon", true, 0.15)
		rp("RockCrack", "Egg", 1.1, 2.6, -0.4, 0.9, 0.12, 0.12, "#ffb050", "Neon", true, 0.2)
		-- Scorched marks where they've landed before.
		put(out, df, "Scorch", "Cylinder", 0.4, 0.12, -0.3, 0.03, 3.6, 3.6, "#140c0a", "SmoothPlastic", { rz = HALF_PI, t = 0.4, fine = true })
	end
	local fin = bridge[#bridge]
	hopPieces(out, { fin }, "inferno")
	-- The Hell Gate: on the far shore, an arch of black rock carved as a horned skull, its mouth the
	-- doorway, teeth over it, runes glowing; the vault inside.
	local gx = 312
	local gf = frame(ox + gx, oy + 12, oz + 150, -HALF_PI) -- +l toward -x (the bridge), a toward -z
	-- The gate's rock, split round its mouth (the doorway through into the vault: 10 wide, 12 high).
	put(out, gf, "GateBlock", "Block", 0, 22, -2, 34, 20, 6, "#1b1312", "Basalt", { solid = true })
	for _, e in { -1, 1 } do
		put(out, gf, "GateBlock", "Block", e * 11, 6, -2, 12, 12, 6, "#1b1312", "Basalt", { solid = true })
		put(out, gf, "MouthLining", "Block", e * 4.9, 6, -2, 0.2, 12, 6, "#0c0807", "Basalt", { fine = true })
	end
	put(out, gf, "MouthLining", "Block", 0, 11.9, -2, 9.6, 0.2, 6, "#0c0807", "Basalt", { fine = true })
	put(out, gf, "MouthFloor", "Block", 0, 0.05, -2, 10, 0.2, 6, "#2a1d1b", "Basalt", { solid = true })
	-- The face: a demon's skull carved out of the rock, the doorway its open mouth. Built as a
	-- relief standing out of the gate block (front face at l 1): a domed brow, ridged brows over
	-- deep sockets with embers burning far back in them, cheekbones, a split nose cavity, a row of
	-- tapered fangs and two great canines, lower fangs rising either side of the door, curling
	-- horns in tapering lengths, and the runes cut into a raised
	-- arch band round it all. (Kegan, 2026-12-21: "this model is pretty rough": flat red eye discs,
	-- egg teeth, runes floating in a ring.)
	local ROCK, ROCK2, ROCK3 = "#1b1312", "#241a18", "#2e2220"
	local BONE_G, BONE_D = "#b5a684", "#8f8164"
	-- A fang seen from the front: two wedges back to back, so it tapers to a point (down from its
	-- root at y; up when `up`), the gum side broad. (Kegan's Studio look: blunt pegs.)
	local function fang(a: number, y: number, l: number, wid: number, len: number, dep: number, col: string, up: boolean?)
		local cy = if up then y + len / 2 else y - len / 2
		for _, side in { -1, 1 } do
			put(out, gf, "Fang", "Wedge", a + side * wid / 4, cy, l, dep, len, wid / 2, if side < 0 then col else BONE_D, "SmoothPlastic", { ry = side * HALF_PI, rx = if up then 0 else math.pi })
		end
	end
	-- Brow and cranium.
	put(out, gf, "Brow", "Egg", 0, 25.5, 0.9, 20, 9, 3.2, ROCK2, "Basalt", { solid = true })
	put(out, gf, "BrowMid", "Wedge", 0, 25.8, 2.2, 3, 4.5, 1.6, ROCK3, "Basalt", { rx = math.pi })
	for _, e in { -1, 1 } do
		-- A heavy brow ridge sloping down to the middle, over each socket.
		put(out, gf, "BrowRidge", "Block", e * 6.2, 25.2, 2.0, 8.4, 1.4, 1.8, ROCK3, "Basalt", { rz = e * 0.22 })
		put(out, gf, "BrowRidgeTop", "Wedge", e * 6.2, 26.3, 1.6, 8.4, 0.9, 1.2, ROCK2, "Basalt", { rz = e * 0.22, fine = true })
		-- The socket: a deep rim of rock, black depths, and an ember far back with a hot heart.
		put(out, gf, "SocketRim", "Cylinder", e * 6, 21.8, 1.25, 0.6, 5.4, 4.6, ROCK3, "Basalt", { ry = HALF_PI })
		put(out, gf, "EyeHole", "Egg", e * 6, 21.8, 1.45, 4.4, 3.6, 0.5, "#050302", "SmoothPlastic", {})
		put(out, gf, "EyeFire", "Egg", e * 6, 21.6, 1.55, 1.7, 1.2, 0.3, "#d8320c", "Neon", { t = 0.15, light = { colour = "#ff3a10", range = 24, brightness = 1.4, flicker = true } })
		put(out, gf, "EyePupil", "Egg", e * 6, 21.6, 1.66, 0.6, 0.9, 0.12, "#ffd890", "Neon", { t = 0.1 })
		-- Cheekbones under the sockets, and the hollow under each.
		put(out, gf, "CheekBone", "Egg", e * 8.4, 17.8, 1.15, 5.6, 2.6, 1.3, ROCK3, "Basalt", { rz = e * 0.35 })
		put(out, gf, "CheekHollow", "Egg", e * 5.4, 15.4, 1.35, 3.4, 2.6, 0.6, "#0e0908", "Basalt", { rz = e * -0.3, fine = true })
		-- The nose cavity: two dark lobes leaning together.
		put(out, gf, "Nose", "Egg", e * 0.75, 17.2, 1.4, 1.5, 3.2, 0.5, "#050302", "SmoothPlastic", { rz = e * -0.35 })
		-- The upper jaw's bone ridge the fangs grow from.
		put(out, gf, "Gum", "Block", e * 2.6, 12.55, 1.8, 5.4, 1.1, 1.6, ROCK3, "Basalt", {})
		-- A great canine each side of the door, then the lower fangs rising beside it.
		fang(e * 4.7, 12.1, 1.9, 1.3, 3.9, 0.9, BONE_G)
		put(out, gf, "Jaw", "Block", e * 10.5, 6, 0.8, 11, 12, 4, "#221817", "Basalt", { solid = true })
		put(out, gf, "JawRidge", "Block", e * 6.3, 5.4, 2.9, 2.6, 10.8, 0.5, ROCK3, "Basalt", {})
		for q = 0, 2 do
			local ty = 2 + q * 3
			put(out, gf, "LowerFang", "Wedge", e * 5.25, ty, 2.0, 0.5, 1.6, 0.8, BONE_D, "SmoothPlastic", { rz = e * HALF_PI })
		end
		-- The lower jaw's tusks, rising either side of the door from its foot.
		fang(e * 5.9, 0.1, 3.4, 1.1, 3.4, 0.7, BONE_G, true)
		fang(e * 7.2, 0.1, 3.3, 0.8, 2.2, 0.6, BONE_G, true)
		-- Horns: curling up and out from the temples in tapering lengths.
		local hx, hy, ang, w = e * 9.5, 30, e * -0.35, 3.6
		for q = 1, 6 do
			local len = 3.2 - q * 0.2
			local cx, cy = hx + math.sin(-ang) * len / 2, hy + math.cos(ang) * len / 2
			put(out, gf, "Horn", "Cylinder", cx, cy, 0.4, len + 0.3, w, w, if q < 4 then ROCK3 else "#4a3a33", "Basalt", { rz = HALF_PI + ang })
			put(out, gf, "HornRing", "Cylinder", hx, hy, 0.4, 0.25, w + 0.25, w + 0.25, ROCK2, "Basalt", { rz = HALF_PI + ang, fine = q > 3 })
			hx, hy = hx + math.sin(-ang) * len, hy + math.cos(ang) * len
			ang += e * -0.28
			w *= 0.78
		end
		put(out, gf, "HornTip", "Egg", hx, hy, 0.4, w * 1.1, 1.4, w * 1.1, "#5a4840", "Basalt", { rz = ang })
		-- (A tripod fire basket like the halls', not a plain drum with an egg on it.)
		brazier(out, gf, e * 20, 8, "#ff8a2a", 26)
	end
	-- The upper fangs over the door: tapered (two wedges back to back), long and short by turns.
	for k = 0, 6 do
		local long = k % 2 == 0
		local h = if long then 2.6 else 1.7
		local tx = -3.3 + k * 1.1
		fang(tx, 12, 1.85, 0.8, h, 0.6, BONE_G)
	end
	-- The rune arch: a raised band of carved stone round the face, the runes cut into it.
	for k = 0, 17 do
		local a0 = math.pi * (k / 17)
		put(out, gf, "RuneArch", "Block", math.cos(a0) * 14.6, 16 + math.sin(a0) * 13.4, 1.2, 1.2, 2.9, 0.5, ROCK3, "Basalt", { rz = a0 })
	end
	for k = 0, 9 do
		local ang = math.pi * (0.04 + 0.92 * k / 9)
		local rx, ry = math.cos(ang) * 14.6, 16 + math.sin(ang) * 13.4
		local function stroke(dx: number, dy: number, len: number, tilt: number)
			local c, sn = math.cos(ang), math.sin(ang)
			put(out, gf, "Rune", "Block", rx + dx * c - dy * sn, ry + dx * sn + dy * c, 1.48, 0.14, len, 0.08, "#ff5a1a", "Neon", { rz = ang + tilt })
		end
		stroke(-0.2, 0, 1.6, 0)
		stroke(0.15, 0.35, 0.7, if k % 2 == 0 then 0.8 else -0.8)
		stroke(0.15, -0.3, 0.6, if k % 3 == 0 then -0.8 else 0.8)
		if k % 2 == 1 then
			stroke(0.05, 0.05, 0.5, HALF_PI)
		end
	end
	-- Pikes with skulls along the shore before the gate, and spiked pillars flanking it.
	for _, e in { -1, 1 } do
		for k = 0, 2 do
			local pf = frame(ox + 286 + k * 7, oy + 12, oz + 150 + e * 15, 0)
			put(out, pf, "Pike", "Cylinder", 0, 3.5, 0, 7, 0.3, 0.3, "#2a1a12", "Wood", { rz = HALF_PI })
			put(out, pf, "PikeTip", "Wedge", 0, 7.4, 0, 0.12, 0.8, 0.3, "#5a5a5e", "Metal", {})
			skull(out, pf, 0, 6.5, 0, 0.9, "#c8b994", e * 0.4 + k * 0.2, false)
		end
		local sp = frame(ox + gx - 4, oy + 12, oz + 150 + e * 19.5, 0)
		put(out, sp, "GatePillar", "Block", 0, 13, 0, 4, 26, 4, "#1b1312", "Basalt", { solid = true })
		for k = 0, 4 do
			put(out, sp, "PillarSpike", "Wedge", -2.4, 4 + k * 4.6, 0, 1.8, 1.2, 1, "#2a1d1b", "Basalt", { rz = HALF_PI, fine = k % 2 == 1 })
		end
		put(out, sp, "PillarFlame", "Egg", 0, 27.4, 0, 1.68, 3.0, 1.68, "#ff7a2a", "Neon", { t = 0.5, fx = "flame", light = { colour = "#ff7a2a", range = 30, brightness = 1.4, flicker = true } })
	end
	-- The name on a carved lintel over the arch: a slab with a moulded rim, the words glowing.
	put(out, gf, "GateName", "Block", 0, 31.2, 1.3, 13, 2, 0.6, "#1b1312", "Basalt", { text = "ABANDON HOPE", textFace = "Back", tc = "#ff6a2a", font = "serif" })
	put(out, gf, "GateNameRim", "Block", 0, 32.35, 1.35, 14, 0.4, 0.8, ROCK3, "Basalt", {})
	put(out, gf, "GateNameRim", "Block", 0, 30.05, 1.35, 14, 0.4, 0.8, ROCK3, "Basalt", {})
	-- The vault (x 316..350, z 130..170): obsidian walls, the chest on a dais, the Hellhound on its
	-- plinth for show (client/Catacombs fits the real car), Elias's last page.
	room(out, 4, 316, 132, 350, 168, 18, { { side = "x0", at = 150, width = 10, height = 12 } }, { floor = "#1b1312", floorM = "Basalt", wall = "#160f0e", wallM = "Basalt", ceil = "#0f0a09" })
	-- (The room's floor is level 4 y 0: lift it onto the shore's level.)
	for _, p in out do
		if p.n == "Floor" or p.n == "Ceiling" or p.n == "Wall" then
			if p.x > ox + 314 and p.x < ox + 352 then
				p.y += 12
			end
		end
	end
	ROOMS[#ROOMS].y = 12
	dress(out, 4, "obsidian")
	local vf = frame(ox + 333, oy + 12, oz + 150, 0)
	put(out, vf, "Dais", "Cylinder", 0, 0.5, 8, 1, 10, 10, "#2a1d1b", "Basalt", { rz = HALF_PI, solid = true })
	put(out, vf, "DaisRing", "Cylinder", 0, 1.02, 8, 0.06, 9, 9, "#ff4a1a", "Neon", { rz = HALF_PI, t = 0.3 })
	Catacombs.HELL_CAR = { x = ox + 333, y = oy + 13, z = oz + 158, yaw = 0.6, model = "hellhound" }
	put(out, vf, "ChestBase", "Block", 0, 1.1, -9, 4.4, 2.2, 2.8, "#3a1414", "WoodPlanks", { solid = true, tag = "chest:hell" })
	put(out, vf, "ChestLid", "Block", 0, 2.6, -9, 4.6, 0.9, 3, "#4a1a1a", "WoodPlanks", { tag = "chest:hell" })
	put(out, vf, "ChestBand", "Block", 0, 1.7, -9, 4.7, 0.3, 3.1, "#c9a33a", "Metal", {})
	skull(out, vf, 0, 1.7, -7.4, 0.7, "#c9a33a", 0, false)
	put(out, vf, "ChestGlow", "Block", 0, 5, -9, 0.2, 0.2, 0.2, "#000000", "SmoothPlastic", { t = 1, light = { colour = "#ffb24a", range = 16, brightness = 1.2 } })
	Catacombs.HELL_CHEST = { x = ox + 333, y = oy + 12, z = oz + 141 }
	-- The last two pages, out in the open: each nailed to an iron stake driven into the rock
	-- (they hung in the air; Studio check 2026-12-21).
	for _, pg in { { frame(ox + 333 + 3.4, oy + 12, oz + 141, 0), 3.3, 8 }, { frame(ox + gx - 6, oy + 12, oz + 150 + 12, math.pi), 4, 7 } } do
		local pf, py = pg[1], pg[2]
		put(out, pf, "PageStake", "Block", 0, (py + 0.4) / 2, -0.13, 0.2, py + 0.4, 0.2, IRON, "Metal", {})
		put(out, pf, "PageStakeBar", "Block", 0, py + 0.98, -0.13, 1.6, 0.16, 0.16, IRON, "Metal", {})
		put(out, pf, "PageStakeFoot", "Cylinder", 0, 0.1, -0.13, 0.2, 0.8, 0.8, "#2a1d1b", "Basalt", { rz = HALF_PI })
		page(out, pf, 0, py, 0, Catacombs.JOURNAL[pg[3]], 2.6, 1.8)
	end
	for k = 0, 5 do
		local wf = frame(ox + 318 + k * 5.5, oy + 12, oz + 168, math.pi)
		skull(out, wf, 0, 6 + (k % 2) * 2, 0.5, 1.1, "#bfb294", 0, k % 2 == 1)
		torch(out, frame(ox + 318 + k * 5.5, oy + 12, oz + 132, 0), 0, 8, "#ff6a2a", 16)
	end
	Catacombs.L4_CHECKS = { Catacombs.L4_ARRIVE, spot(4, 91, 7, 146, -HALF_PI), spot(4, 167, 11, 140, -HALF_PI), spot(4, 241, 15, 150, -HALF_PI) }
	-- Back up from the vault when you're done: a rope of chain by the gate (E).
	Catacombs.L4_BACK = spot(4, 300, 15, 135)
	return out
end

-- ---------------------------------------------------------------------------------------------
-- Up top: Old Silas at the quarry, and the shack in the woods.

-- Old Silas: a hunched old man on a log by the quarry's fire, a lantern, a stick, a big grey beard.
function Catacombs.silasPieces(): { Piece }
	local out: { Piece } = {}
	local s = Catacombs.SILAS
	local f = frame(s.x, s.y, s.z, s.yaw)
	-- (+l: the way he faces.)
	put(out, f, "Log", "Cylinder", 0, 0.8, -0.6, 5, 1.6, 1.6, "#5d4037", "Wood", { solid = true })
	local coat, trousers, skin, beard = "#4e3b2a", "#3a3a40", "#d8b08c", "#cfcfcf"
	put(out, f, "Legs", "Block", 0, 1.8, 0.6, 1.6, 0.8, 2, trousers, "Fabric", {})
	for _, e in { -0.45, 0.45 } do
		put(out, f, "Shin", "Block", e, 0.9, 1.5, 0.7, 1.8, 0.7, trousers, "Fabric", {})
		put(out, f, "Boot", "Block", e, 0.25, 1.75, 0.8, 0.5, 1.2, "#2a1d14", "Leather", {})
	end
	put(out, f, "Coat", "Block", 0, 3.2, -0.3, 2, 2.4, 1.2, coat, "Fabric", { rx = 0.25 })
	put(out, f, "Patch", "Block", 0.5, 3, 0.32, 0.6, 0.6, 0.05, "#6d5a3a", "Fabric", { rx = 0.25, fine = true })
	put(out, f, "Scarf", "Block", 0, 4.25, 0, 1.7, 0.45, 1.1, "#7a2a20", "Fabric", { rx = 0.25 })
	put(out, f, "Head", "Egg", 0, 5, 0.25, 1.3, 1.4, 1.3, skin, "SmoothPlastic", {})
	put(out, f, "Beard", "Egg", 0, 4.45, 0.75, 1.2, 1.5, 0.7, beard, "Fabric", { rx = -0.3 })
	put(out, f, "Brows", "Block", 0, 5.35, 0.85, 1, 0.18, 0.2, beard, "Fabric", { fine = true })
	for _, e in { -0.28, 0.28 } do
		put(out, f, "Eye", "Ball", e, 5.15, 0.86, 0.16, 0.16, 0.16, "#1a1a1a", "SmoothPlastic", {})
	end
	put(out, f, "Nose", "Egg", 0, 4.95, 0.92, 0.3, 0.4, 0.35, "#c99a78", "SmoothPlastic", { fine = true })
	put(out, f, "Hat", "Cylinder", 0, 5.75, 0.2, 0.5, 1.5, 1.5, "#3a2f26", "Fabric", { rz = HALF_PI })
	put(out, f, "HatBrim", "Cylinder", 0, 5.55, 0.25, 0.12, 2.4, 2.4, "#3a2f26", "Fabric", { rz = HALF_PI })
	for _, e in { -1, 1 } do
		put(out, f, "Arm", "Block", e * 1.15, 3.1, 0.5, 0.6, 0.6, 2, coat, "Fabric", { rx = -0.3 })
		put(out, f, "Hand", "Ball", e * 1.15, 2.7, 1.45, 0.55, 0.55, 0.55, skin, "SmoothPlastic", {})
	end
	-- His stick, and the lantern at his feet.
	put(out, f, "Stick", "Block", 1.5, 2.6, 1.6, 0.25, 5.2, 0.25, "#6d4c33", "Wood", { rx = -0.15 })
	put(out, f, "LanternBase", "Block", -1.6, 0.15, 1.8, 0.9, 0.3, 0.9, IRON, "Metal", {})
	put(out, f, "Lantern", "Block", -1.6, 0.85, 1.8, 0.7, 1.1, 0.7, "#ffcf7a", "Neon", { t = 0.2, light = { colour = "#ffcf7a", range = 14, brightness = 0.8 } })
	put(out, f, "LanternTop", "Wedge", -1.6, 1.55, 1.8, 0.9, 0.3, 0.9, IRON, "Metal", {})
	-- A key ring on his belt (the rusty key's twin), a bone hung from it.
	put(out, f, "KeyRing", "Cylinder", -0.9, 2.3, 0.4, 0.08, 0.5, 0.5, "#8a6a2a", "Metal", { fine = true })
	bone(out, f, -0.9, 1.9, 0.45, 0.6, HALF_PI, BONE, true)
	return out
end

-- A hanging lantern (its glass's middle at y): a glowing pane in an iron cage, a stepped cap, a ring.
-- (A flame inside clear amber glass: one block of glowing yellow read as a flat panel by day, Studio
-- check 2026-12-29. `k`: its size, 1 the shack's; the ring it hangs by stays at y + 1.25 k.)
local function oilLamp(out: { Piece }, f: Frame, a: number, y: number, l: number, range: number, brightness: number, k: number?)
	local q = k or 1
	put(out, f, "LampGlass", "Block", a, y, l, 0.85 * q, 1.2 * q, 0.85 * q, "#ff9d2e", "SmoothPlastic", { t = 0.62, light = { colour = "#ffb357", range = range, brightness = brightness } })
	put(out, f, "LampFlame", "Egg", a, y - 0.26 * q, l, 0.68 * q, 0.62 * q, 0.68 * q, "#ff8a1c", "Neon", {})
	put(out, f, "LampHeart", "Egg", a, y + 0.02 * q, l, 0.5 * q, 1.04 * q, 0.5 * q, "#ffd98a", "Neon", {})
	for _, c in { { 1, 1 }, { 1, -1 }, { -1, 1 }, { -1, -1 } } do
		put(out, f, "LampBar", "Block", a + c[1] * 0.45 * q, y, l + c[2] * 0.45 * q, 0.12 * q, 1.3 * q, 0.12 * q, IRON, "Metal", { fine = true })
	end
	put(out, f, "LampBase", "Block", a, y - 0.7 * q, l, 1.15 * q, 0.2 * q, 1.15 * q, IRON, "Metal", {})
	put(out, f, "LampCap", "Block", a, y + 0.7 * q, l, 1.25 * q, 0.2 * q, 1.25 * q, IRON, "Metal", {})
	put(out, f, "LampHood", "Block", a, y + 0.92 * q, l, 0.75 * q, 0.28 * q, 0.75 * q, IRON, "Metal", {})
	put(out, f, "LampRing", "Cylinder", a, y + 1.25 * q, l, 0.1 * q, 0.5 * q, 0.5 * q, IRON, "Metal", {})
end

-- The way to the shack from the Country Loop: a gateway of two leaning timbers by the road, a great
-- skull lashed over it between two lanterns, then crooked posts along the dirt track
-- (Landscape.SHACK_TRACK), turn about on either side, each with a skull on top, a lantern on its arm
-- and a red rag tied round it.
function Catacombs.trailPieces(): { Piece }
	local out: { Piece } = {}
	local pts = Landscape.SHACK_TRACK
	local TIMBER, RAG = "#4a3423", "#a3231c"
	-- The spot `along` studs down the track, and the way it heads (yaw: +l onward).
	local function at(along: number): (number, number, number)
		for k = 2, #pts do
			local a, b = pts[k - 1], pts[k]
			local dx, dz = b[1] - a[1], b[2] - a[2]
			local len = math.sqrt(dx * dx + dz * dz)
			if along <= len or k == #pts then
				return a[1] + dx * along / len, a[2] + dz * along / len, math.atan2(dx, dz)
			end
			along -= len
		end
		return 0, 0, 0
	end
	local total = 0
	for k = 2, #pts do
		total += math.sqrt((pts[k][1] - pts[k - 1][1]) ^ 2 + (pts[k][2] - pts[k - 1][2]) ^ 2)
	end
	-- A post's foot: the frame there, on its own ground (sunk a little by the pieces).
	local function foot(along: number, side: number): Frame
		local x, z, yaw = at(along)
		local px, pz = x + side * math.cos(yaw), z - side * math.sin(yaw)
		return frame(px, Landscape.sample(px, pz).h, pz, yaw)
	end

	-- The gateway, square across the track where it leaves the road's verge: tall enough to see from
	-- a few hundred studs along the road, with a skull on each post for whoever's coming either way.
	local GATE_AT, HALF_W, TOP = 26, 10, 19
	local gx, gz, gyaw = at(GATE_AT)
	local ground = math.max(foot(GATE_AT, -HALF_W).y, foot(GATE_AT, HALF_W).y)
	local g = frame(gx, ground, gz, gyaw)
	for _, e in { -1, 1 } do
		local low = foot(GATE_AT, e * HALF_W).y - ground
		local h = TOP + 1.6 - low + 1.5
		put(out, g, "GatePost", "Cylinder", e * HALF_W, TOP + 1.6 - h / 2, 0, h, 1.7, 1.7, TIMBER, "Wood", { rz = HALF_PI + e * 0.03, solid = true })
		put(out, g, "GateBrace", "Cylinder", e * (HALF_W - 2), TOP - 2, 0, 5.4, 0.7, 0.7, "#3a281a", "Wood", { rz = e * -0.8, fine = true })
		for k = 0, 2 do
			put(out, g, "GateRope", "Cylinder", e * HALF_W, TOP - 0.4 + k * 0.4, 0, 0.36, 2.1, 2.1, "#a08a5a", "Fabric", { rz = HALF_PI, fine = true })
		end
		put(out, g, "GateRag", "Cylinder", e * HALF_W, 11, 0, 1.3, 2, 2, RAG, "Fabric", { rz = HALF_PI })
		put(out, g, "GateRagTail", "Block", e * HALF_W - 0.3, 8.9, -1.05, 0.9, 3.6, 0.1, RAG, "Fabric", { rx = 0.1, rz = 0.08 })
		put(out, g, "GateRagTail", "Block", e * HALF_W + 0.45, 9.4, -1.1, 0.7, 2.7, 0.1, "#8a1c17", "Fabric", { rx = 0.14, rz = -0.1, fine = true })
		skull(out, g, e * HALF_W, TOP + 2.8, 0, 2.6, BONE, e * HALF_PI)
		put(out, g, "LampHook", "Block", e * 6, TOP - 1.3, 0, 0.18, 1.6, 0.18, IRON, "Metal", {})
		oilLamp(out, g, e * 6, TOP - 2.15 - 1.25 * 1.7, 0, 30, 1.2, 1.7)
	end
	put(out, g, "GateBeam", "Cylinder", 0, TOP, 0, 25, 1.5, 1.5, TIMBER, "Wood", { rz = 0.02 })
	-- (The great skull faces the road, about seven studs tall, two long bones crossed behind it.)
	for _, e in { -1, 1 } do
		boneMesh(out, g, "femur", "Bone", 0, TOP, -1.1 + e * 0.35, 5, 4.4, 4.4, BONE, { rz = e * 0.55 })
	end
	skull(out, g, 0, TOP + 0.2, -3.6, 5.6, BONE, math.pi)

	-- The posts, from past the gateway to the shack's yard.
	local n = 11
	for k = 1, n do
		local along = GATE_AT + 34 + (k - 1) * (total - GATE_AT - 34 - 30) / (n - 1)
		local side = if k % 2 == 0 then 1 else -1
		local f = foot(along, side * 7.4)
		local lean = (hash(k, 3, 71) - 0.5) * 0.12
		put(out, f, "TrailPost", "Cylinder", 0, 3.6, 0, 9.6, 0.8, 0.8, TIMBER, "Wood", { rz = HALF_PI + lean, solid = true })
		local top = -side * 0.001 - math.sin(lean) * 4.8
		put(out, f, "TrailArm", "Block", top - side * 1.3, 7.7, 0, 3, 0.36, 0.36, TIMBER, "Wood", {})
		put(out, f, "TrailBrace", "Block", top - side * 0.85, 7, 0, 1.6, 0.24, 0.24, "#3a281a", "Wood", { rz = -side * 0.75, fine = true })
		put(out, f, "LampHook", "Block", top - side * 2.4, 7.3, 0, 0.12, 0.8, 0.12, IRON, "Metal", {})
		oilLamp(out, f, top - side * 2.4, 6.95 - 1.25 * 1.4, 0, 24, 1.3, 1.4)
		put(out, f, "TrailRag", "Cylinder", top * 0.3, 4.6, 0, 0.7, 1, 1, RAG, "Fabric", { rz = HALF_PI + lean })
		put(out, f, "TrailRagTail", "Block", top * 0.3, 3.5, -0.55, 0.5, 2, 0.08, RAG, "Fabric", { rx = 0.12, fine = true })
		-- (Each looks back down the track at whoever's coming.)
		skull(out, f, top, 9.1, 0, 1.5, BONE, math.pi + (hash(k, 5, 72) - 0.5) * 0.5)
	end
	return out
end

-- The shack: a leaning plank hut in a hollow, a tin roof, double doors standing open, a lit stove, a
-- cot, a table covered in maps of the sewer, and straight ahead from the doors, down a red runner
-- between candles, the bone chest against the back wall (shack frame: +l toward the back wall, the
-- doors at -l).
function Catacombs.shackPieces(): { Piece }
	local out: { Piece } = {}
	local s = Catacombs.SHACK
	local f = frame(s.x, s.y, s.z, s.yaw)
	local PLANK, PLANK2, PLANK3 = "#6b4a2f", "#5a3d26", "#7a5636"
	local Wd, Dd, Hh = 16, 18, 9
	put(out, f, "Floor", "Block", 0, 0.25, 0, Wd, 0.5, Dd, "#4e3622", "WoodPlanks", { solid = true })
	put(out, f, "Stilts", "Block", 0, -1, 0, Wd - 1, 2, Dd - 1, "#3a281a", "Wood", { solid = true })
	-- Plank walls: vertical boards, a little crooked, over a dark lining so no daylight shows between
	-- them (the ground and trees outside did, Kegan's picture of 2026-12-28); the front has the doorway.
	local DOOR = 3.08 -- half the doorway
	local LINING = "#33231a"
	local function wall(a0: number, a1: number, l: number, alongA: boolean, door: boolean)
		local n = math.floor(math.abs(a1 - a0) / 1.2)
		for k = 0, n - 1 do
			local a = a0 + (k + 0.5) * (a1 - a0) / n
			if door and math.abs(a) < DOOR then
				continue
			end
			local c = if k % 3 == 0 then PLANK else if k % 3 == 1 then PLANK2 else PLANK3
			local hh = Hh - (hash(k, math.floor(l), 4) * 0.6)
			-- (Every other board a finger proud of the next, so where they lap neither flickers.)
			local lt = l + (if k % 2 == 0 then 0.04 else -0.04) + (if alongA then 0.013 else 0)
			if alongA then
				put(out, f, "Board", "Block", a, 0.5 + hh / 2, lt, 1.2, hh, 0.3, c, "WoodPlanks", { solid = true, rz = (hash(k, 5, math.floor(l)) - 0.5) * 0.04 })
			else
				put(out, f, "Board", "Block", lt, 0.5 + hh / 2, a, 0.3, hh, 1.2, c, "WoodPlanks", { solid = true, rx = (hash(k, 6, math.floor(l)) - 0.5) * 0.04 })
			end
		end
	end
	wall(-Wd / 2, Wd / 2, Dd / 2, true, false)
	wall(-Wd / 2, Wd / 2, -Dd / 2, true, true)
	wall(-Dd / 2, Dd / 2, -Wd / 2, false, false)
	wall(-Dd / 2, Dd / 2, Wd / 2, false, false)
	-- (The lining, up to the tin; a beam under the eaves along each side.)
	local LH = 9.1
	put(out, f, "Lining", "Block", 0, 0.5 + LH / 2, Dd / 2, Wd - 0.2, LH, 0.12, LINING, "Wood", {})
	for _, e in { -1, 1 } do
		put(out, f, "Lining", "Block", e * Wd / 2, 0.5 + LH / 2, 0, 0.12, LH, Dd - 0.2, LINING, "Wood", {})
		put(out, f, "Lining", "Block", e * (Wd / 2 - 0.1 + DOOR) / 2, 0.5 + LH / 2, -Dd / 2, Wd / 2 - 0.1 - DOOR, LH, 0.12, LINING, "Wood", {})
		put(out, f, "EavesBeam", "Block", e * (Wd / 2 - 0.4), 9.3, 0, 0.5, 0.5, Dd - 0.4, "#3f2a1a", "Wood", {})
		put(out, f, "DoorPost", "Block", e * (DOOR + 0.1), 3.9, -Dd / 2, 0.4, 6.8, 0.6, "#3f2a1a", "Wood", { solid = true })
	end
	-- Over the doors, and battens across the walls.
	put(out, f, "Lintel", "Block", 0, 8.4, -Dd / 2, DOOR * 2 + 0.9, 2.2, 0.4, PLANK2, "WoodPlanks", { solid = true })
	for _, y in { 2, 7 } do
		put(out, f, "Batten", "Block", 0, y, Dd / 2 + 0.25, Wd, 0.4, 0.2, "#3f2a1a", "Wood", { fine = true })
		for _, e in { -1, 1 } do
			put(out, f, "Batten", "Block", e * (Wd / 2 + DOOR) / 2, y, -Dd / 2 - 0.25, Wd / 2 - DOOR, 0.4, 0.2, "#3f2a1a", "Wood", { fine = true })
		end
	end
	-- The doors, a leaf each side, swung right open.
	for _, e in { -1, 1 } do
		local turn = e * 1.2 -- (nearly back against the wall, out of the way)
		local da, dl = e * (DOOR + 0.25) + math.sin(turn) * 1.5, -Dd / 2 - 0.35 - math.cos(turn) * 1.5
		put(out, f, "Door", "Block", da, 4, dl, 0.25, 6.9, 3, PLANK3, "WoodPlanks", { ry = -turn, solid = true })
		for _, y in { 1.6, 6.3 } do
			put(out, f, "DoorBatten", "Block", da - e * 0.18 * math.cos(turn), y, dl - 0.18 * math.sin(math.abs(turn)), 0.12, 0.45, 2.7, "#3f2a1a", "Wood", { ry = -turn, fine = true })
			put(out, f, "Hinge", "Block", e * (DOOR + 0.25), y, -Dd / 2 - 0.35, 0.4, 0.35, 0.4, "#2a2622", "Metal", { fine = true })
		end
	end
	-- The roof: corrugated tin, rusted, pitched, sagging a little.
	for _, e in { -1, 1 } do
		put(out, f, "Roof", "Block", e * Wd / 4, Hh + 2.1, 0, Wd / 2 + 1.6, 0.3, Dd + 2, "#7a5a44", "CorrodedMetal", { rz = e * -0.32, solid = true })
		for k = 0, 7 do
			put(out, f, "Rib", "Block", e * Wd / 4, Hh + 2.3, -Dd / 2 + 1.2 + k * (Dd - 2.4) / 7, Wd / 2 + 1.6, 0.12, 0.15, "#5a4434", "CorrodedMetal", { rz = e * -0.32, fine = true })
		end
	end
	-- (Boarded inside: from below, the rusted tin's orange blotches drew the eye off the chest.)
	for _, e in { -1, 1 } do
		put(out, f, "Ceiling", "Block", e * (Wd / 4 - 0.07), Hh + 1.84, 0, Wd / 2 + 0.3, 0.1, Dd - 0.4, "#3f2c1e", "WoodPlanks", { rz = e * -0.32 })
	end
	put(out, f, "Ridge", "Block", 0, Hh + 3.5, 0, 0.6, 0.4, Dd + 2.2, "#4a3a2c", "Metal", {})
	for _, l in { -Dd / 2, Dd / 2 } do
		-- (Each half a wedge standing in the gable wall: thin across it, tall end at the ridge.)
		put(out, f, "Gable", "Wedge", -Wd / 4, Hh + 1.8, l, 0.3, 2.95, Wd / 2, PLANK2, "WoodPlanks", { ry = HALF_PI, solid = true })
		put(out, f, "Gable", "Wedge", Wd / 4, Hh + 1.8, l, 0.3, 2.95, Wd / 2, PLANK2, "WoodPlanks", { ry = -HALF_PI, solid = true })
		put(out, f, "Bargeboard", "Block", 0, Hh + 0.45, l + (if l > 0 then 0.25 else -0.25), Wd + 0.4, 0.3, 0.2, "#3f2a1a", "Wood", { fine = true })
	end
	-- The stovepipe through the roof, smoking (someone keeps it lit), an iron stove under it.
	put(out, f, "Stove", "Block", Wd / 2 - 2.2, 2, -3, 2.6, 3, 2.4, "#2a2826", "Metal", { solid = true })
	put(out, f, "StoveDoor", "Block", Wd / 2 - 2.2, 1.8, -1.75, 1.2, 1, 0.1, "#3a3632", "Metal", {})
	put(out, f, "StoveEmbers", "Block", Wd / 2 - 2.2, 1.8, -1.68, 0.8, 0.45, 0.06, "#ff7a2a", "Neon", {})
	for k = -1, 1 do
		put(out, f, "StoveGrate", "Block", Wd / 2 - 2.2 + k * 0.25, 1.8, -1.63, 0.08, 0.5, 0.06, "#1d1b19", "Metal", { fine = true })
	end
	put(out, f, "Pipe", "Cylinder", Wd / 2 - 2.2, 8.5, -3, 10, 0.8, 0.8, "#2a2826", "Metal", { rz = HALF_PI })
	put(out, f, "PipeCap", "Cylinder", Wd / 2 - 2.2, 13.65, -3, 0.3, 1.4, 1.4, "#2a2826", "Metal", { rz = HALF_PI, fine = true })
	put(out, f, "ChimneySmoke", "Block", Wd / 2 - 2.2, 14, -3, 0.6, 0.3, 0.6, "#4d4844", "SmoothPlastic", { t = 1, fx = "chimney" })
	-- A step up to the doors, a crooked KEEP OUT board on a stake beside the track.
	put(out, f, "DoorStep", "Block", 0, 0.1, -Dd / 2 - 1.2, 6.4, 0.5, 2, "#4e3622", "WoodPlanks", { solid = true })
	put(out, f, "KeepOutStake", "Block", -6.6, 2, -Dd / 2 - 6, 0.4, 5.6, 0.4, "#4a3423", "Wood", { rz = 0.06, solid = true })
	put(out, f, "KeepOut", "Block", -6.6, 3.9, -Dd / 2 - 6.28, 5.2, 1.5, 0.16, "#8a6a44", "WoodPlanks", { rz = 0.08, text = "KEEP OUT", textFace = "Front", tc = "#3a1a10", font = "hand" })
	-- A cot with a grey blanket, a table with maps and a candle, a chair, shelves of jars.
	put(out, f, "Cot", "Block", -Wd / 2 + 2, 1.6, -2, 3, 0.4, 7, "#3a281a", "Wood", { solid = true })
	for _, e in { { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } } do
		put(out, f, "CotLeg", "Block", -Wd / 2 + 2 + e[1] * 1.3, 0.95, -2 + e[2] * 3.2, 0.35, 0.9, 0.35, "#3a281a", "Wood", {})
	end
	put(out, f, "Blanket", "Block", -Wd / 2 + 2, 1.95, -1.5, 3.1, 0.3, 5.4, "#5a5a62", "Fabric", {})
	put(out, f, "Pillow", "Egg", -Wd / 2 + 2, 2.2, -4.6, 2, 0.6, 1.2, "#bfb8a8", "Fabric", { fine = true })
	-- (The table along the right wall under the shelf: it stood between the door and the chest.)
	local TA, TL = Wd / 2 - 1.9, 3.4
	put(out, f, "Table", "Block", TA, 3, TL, 3, 0.3, 5, "#5a3d26", "WoodPlanks", { solid = true })
	for _, e in { { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } } do
		put(out, f, "TableLeg", "Block", TA + e[1] * 1.2, 1.67, TL + e[2] * 2.2, 0.3, 2.36, 0.3, "#3f2a1a", "Wood", { fine = true })
	end
	put(out, f, "Map", "Block", TA - 0.1, 3.17, TL + 0.4, 2.6, 0.04, 1.8, "#d9c9a1", "Fabric", { ry = HALF_PI + 0.15, text = "VELORA DRAINS 1911", textFace = "Top", tc = "#4a3a20", font = "hand" })
	put(out, f, "MapX", "Block", TA + 0.3, 3.2, TL - 0.3, 0.5, 0.02, 0.5, "#a01818", "SmoothPlastic", { ry = 0.8, fine = true })
	candle(out, f, TA + 0.5, 3.15, TL - 1.8, 0.7, true, false)
	put(out, f, "CandleGlow", "Block", TA + 0.5, 4.6, TL - 1.8, 0.2, 0.2, 0.2, "#000000", "SmoothPlastic", { t = 1, light = { colour = "#ffb357", range = 14, brightness = 0.9, flicker = true } })
	local CA = TA - 2.4
	put(out, f, "Chair", "Block", CA, 1.8, TL, 1.6, 0.25, 1.6, "#4e3622", "Wood", { solid = true })
	-- (Its legs: it stood on nothing.)
	for _, e in { { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } } do
		put(out, f, "ChairLeg", "Block", CA + e[1] * 0.65, 1.0, TL + e[2] * 0.65, 0.2, 1.4, 0.2, "#3f2a1a", "Wood", { fine = true })
	end
	put(out, f, "ChairBack", "Block", CA - 0.8, 3, TL, 0.2, 2.2, 1.6, "#4e3622", "Wood", { fine = true })
	put(out, f, "Shelf", "Block", Wd / 2 - 0.6, 5.5, 4, 0.8, 0.2, 5, "#4e3622", "Wood", {})
	for k = 0, 3 do
		put(out, f, "Jar", "Cylinder", Wd / 2 - 0.6, 6.1, 2.2 + k * 1.2, 0.9, 0.6, 0.6, if k % 2 == 0 then "#6a7a4a" else "#7a5a3a", "Glass", { rz = HALF_PI, t = 0.2, fine = true })
	end
	-- Shovels and a pick against the wall (the Gravediggers' Guild's), a coil of rope, a skull.
	for k = 0, 2 do
		put(out, f, "Shovel", "Block", -Wd / 2 + 0.7, 3, 3 + k * 1.2, 0.2, 5, 0.2, "#6d4c33", "Wood", { rz = 0.15 })
		put(out, f, "Blade", "Block", -Wd / 2 + 0.95, 0.9, 3 + k * 1.2, 0.1, 1.4, 1, "#6a6a6e", "CorrodedMetal", { rz = 0.15, fine = true })
	end
	put(out, f, "Rope", "Cylinder", Wd / 2 - 1.6, 0.8, 6.5, 0.6, 2, 2, "#a08a5a", "Fabric", { rz = HALF_PI, fine = true })
	skull(out, f, Wd / 2 - 0.6, 6.4, 6.4, 0.8, BONE, -HALF_PI, true)
	-- A worn red runner from the doors to the chest.
	put(out, f, "Runner", "Block", 0, 0.54, -1.7, 3.6, 0.08, 12.6, "#7d1f1c", "Fabric", {})
	for _, e in { -1, 1 } do
		put(out, f, "RunnerEdge", "Block", e * 1.6, 0.56, -1.7, 0.22, 0.08, 12.6, "#c9a24a", "Fabric", { fine = true })
		put(out, f, "RunnerEnd", "Block", 0, 0.56, -1.7 + e * 6.05, 2.98, 0.08, 0.22, "#c9a24a", "Fabric", { fine = true })
	end
	-- The bone chest against the back wall (client/Catacombs: E). Dark boards bound in iron, long bones
	-- laid along its edges and up its corners, a skull on the lid over a brass padlock, and light
	-- getting out under the lid. "chest:lid": tips back on Catacombs.CHEST_HINGE once it's opened;
	-- "chest:shut": gone then.
	local CL = Dd / 2 - 2 -- its middle; 4.4 across, 2.4 deep, the lid's seam at 2.7
	local DARK, STRAP = "#3b2417", "#24211f"
	put(out, f, "ChestFloor", "Block", 0, 0.65, CL, 4.2, 0.3, 2.2, "#20140d", "WoodPlanks", { solid = true })
	for _, e in { -1, 1 } do
		put(out, f, "ChestSide", "Block", 0, 1.6, CL + e * 1.1, 4.4, 2.2, 0.2, DARK, "WoodPlanks", { solid = true })
		put(out, f, "ChestEnd", "Block", e * 2.1, 1.6, CL, 0.2, 2.2, 2, DARK, "WoodPlanks", { solid = true })
		put(out, f, "ChestStrap", "Block", e * 1.25, 1.6, CL - 1.22, 0.34, 2.2, 0.08, STRAP, "Metal", {})
		for _, y in { 0.9, 2.3 } do
			put(out, f, "ChestRivet", "Ball", e * 1.25, y, CL - 1.27, 0.16, 0.16, 0.12, "#8a8478", "Metal", { fine = true })
		end
		-- A bone up each front corner, one along the foot.
		boneMesh(out, f, "femur", "ChestBone", e * 2.15, 1.65, CL - 1.3, 0.86, 1.2, 1.2, BONE, { rz = HALF_PI })
		boneMesh(out, f, "femur", "ChestBone", e * 1.0, 0.72, CL - 1.34, 0.76, 0.95, 0.95, BONE, { ry = if e > 0 then 0 else math.pi, fine = true })
	end
	put(out, f, "ChestGlow", "Block", 0, 2.74, CL, 4.3, 0.1, 2.3, "#ffc861", "Neon", { tag = "chest:shut" })
	put(out, f, "ChestLight", "Block", 0, 3, CL - 2.2, 0.2, 0.2, 0.2, "#ffc861", "SmoothPlastic", { t = 1, tag = "chest:shut", light = { colour = "#ffc070", range = 15, brightness = 1.3 } })
	-- The lid: five boards bent over in a barrel, its ends boarded, straps over it.
	local LID = { tag = "chest:lid" }
	local function lid(n: string, s0: string, a: number, y: number, l: number, w: number, h: number, d: number, c: string, m: string, o: { [string]: any }?)
		local q: { [string]: any } = table.clone(LID)
		for k, v in o or {} do
			q[k] = v
		end
		put(out, f, n, s0, a, y, l, w, h, d, c, m, q)
	end
	for k = -2, 2 do
		local t = k * math.pi / 5
		local y, l = 2.8 + math.cos(t) * 1.1, CL + math.sin(t) * 1.1
		lid("ChestLid", "Block", 0, y, l, 4.4, 0.2, 0.8, if k % 2 == 0 then DARK else "#472d1d", "WoodPlanks", { rx = t })
		for _, e in { -1, 1 } do
			lid("LidStrap", "Block", e * 1.25, 2.8 + math.cos(t) * 1.22, CL + math.sin(t) * 1.22, 0.34, 0.08, 0.84, STRAP, "Metal", { rx = t })
		end
	end
	for _, e in { -1, 1 } do
		for k, w in { 2, 1.7, 1 } do
			lid("LidEnd", "Block", e * 2.08, 2.8 + (k - 0.5) * 0.34, CL, 0.16, 0.34, w, DARK, "WoodPlanks")
		end
		boneMesh(out, f, "femur", "ChestBone", e * 1.12, 2.98, CL - 1.3, 0.85, 1.15, 1.15, BONE, { ry = if e > 0 then 0 else math.pi, tag = "chest:lid" })
	end
	boneMesh(out, f, "skull", "Skull", 0, 3.95, CL - 1.3, 1.25, 1.25, 1.25, BONE, { ry = math.pi, tag = "chest:lid" })
	put(out, f, "Padlock", "Block", 0, 2.05, CL - 1.4, 0.8, 0.8, 0.32, "#c08a2c", "Metal", { tag = "chest:shut" })
	put(out, f, "PadlockHole", "Block", 0, 2, CL - 1.57, 0.14, 0.34, 0.04, "#1a1410", "SmoothPlastic", { tag = "chest:shut" })
	for _, e in { -1, 1 } do
		put(out, f, "PadlockBow", "Block", e * 0.24, 2.6, CL - 1.4, 0.12, 0.4, 0.14, "#8d8a92", "Metal", { tag = "chest:shut" })
		-- Candles burned down at each side of it, on the boards.
		for k, c in { { 3.1, 0, 1.5 }, { 3.5, -0.7, 0.9 }, { 2.95, -1, 0.6 } } do
			candle(out, f, e * c[1], 0.5, CL + c[2], c[3], true, k > 1)
		end
	end
	-- A note pinned over it, clear of the lid's skull when it's open: Silas's hand.
	page(out, frame(f.x, f.y, f.z, f.yaw + math.pi), 0, 7.65, -Dd / 2 + 0.33, "For the one who finds this. The key below opens the dead's door. Don't go alone. S.", 3.9, 2.5, { c = "#c9b27c", m = "SmoothPlastic" })
	-- Outside: a woodpile, a chopping block with an axe, a rain barrel, a lantern each side of the
	-- doors, a skull over them, and pines round the hollow (Catacombs.shackTrees).
	put(out, f, "Woodpile", "Block", -Wd / 2 - 1.5, 1.4, 4, 2, 2.8, 6, "#6d4c33", "Wood", { solid = true })
	for k = 0, 5 do
		put(out, f, "LogEnd", "Cylinder", -Wd / 2 - 2.55, 0.5 + (k % 3) * 0.9, 2 + math.floor(k / 3) * 3.6, 0.1, 0.9, 0.9, "#b08a5a", "Wood", { fine = true })
	end
	put(out, f, "Chopping", "Cylinder", 4, 0.8, -Dd / 2 - 4, 1.6, 2, 2, "#6d4c33", "Wood", { rz = HALF_PI, solid = true })
	put(out, f, "Axe", "Block", 4.3, 2.4, -Dd / 2 - 4, 0.2, 2.4, 0.2, "#8a6a4a", "Wood", { rz = 0.4 })
	put(out, f, "AxeHead", "Block", 3.9, 1.7, -Dd / 2 - 4, 0.9, 0.5, 0.1, "#6a6a6e", "Metal", { rz = 0.4 })
	put(out, f, "Barrel", "Cylinder", Wd / 2 + 1.4, 1.6, -Dd / 2 + 1.5, 3.2, 2.4, 2.4, "#5a3a22", "WoodPlanks", { rz = HALF_PI, solid = true })
	for _, e in { -1, 1 } do
		put(out, f, "LampBracket", "Block", e * 7.1, 8.3, -Dd / 2 - 0.8, 0.16, 0.16, 1.3, IRON, "Metal", {})
		oilLamp(out, f, e * 7.1, 6.95, -Dd / 2 - 1.3, 20, 1)
	end
	skull(out, f, 0, 8.5, -Dd / 2 - 0.6, 1.9, BONE, math.pi)
	return out
end

-- The pines round the hollow (x, z, height): client/Catacombs draws them as the towns' pines.
function Catacombs.shackTrees(): { { number } }
	local s = Catacombs.SHACK
	local out = {}
	for k = 0, 13 do
		local a = k / 14 * math.pi * 2 + hash(k, 8, 1) * 0.3
		local r = Catacombs.SHACK_CLEAR - 4 + hash(k, 8, 2) * 12
		-- (Leave the way in toward the doors clear, and the view of them down the track.)
		local x, z = s.x + math.cos(a) * r, s.z + math.sin(a) * r
		local dx, dz = Catacombs.SHACK_DOOR.x - s.x, Catacombs.SHACK_DOOR.z - s.z
		local dl = math.sqrt(dx * dx + dz * dz)
		local along = ((x - s.x) * dx + (z - s.z) * dz) / dl
		local across = math.abs(((x - s.x) * dz - (z - s.z) * dx) / dl)
		if along > 0 and across < 15 then
			continue
		end
		table.insert(out, { x, z, 24 + hash(k, 8, 3) * 14 })
	end
	return out
end

-- ---------------------------------------------------------------------------------------------
-- A level's pieces (cached while wanted), and its pieces in build chunks.
--
-- Building a level also fills its lists (rooms, hops, swings, levers, spikes, jets, drops, the
-- guard's path), which everything else reads; those stay for good. Its pieces (~45k tables for the
-- four levels, ~35 MB of Lua memory) are let go once the lists exist and again when the player
-- leaves a level (Catacombs.release, client/Catacombs), and made afresh when it's next built: the
-- same pieces every time, their lists not added to twice.

local CACHE: { [number]: { Piece } } = {}
-- Per level: how long each of its lists was just before its first build (a rebuild sees them so
-- again, so it makes the same pieces), and a print of what that first build made (tests compare).
local before: { [number]: { number } } = {}
Catacombs.PRINTS = {} :: { [number]: number }
-- The lists a level's build adds to.
local function lists(level: number): { { any } }
	HOPS[level] = HOPS[level] or {}
	return { ROOMS, HOPS[level], SWINGS, Catacombs.DROPS, Catacombs.LEVERS, Catacombs.SPIKES, Catacombs.SPIKE_BEDS, Catacombs.JETS, Catacombs.GUARD.path }
end
function Catacombs.print(pieces: { Piece }): number
	local sum = #pieces
	for i, p in pieces do
		sum = (sum + (p.x or 0) * 3.1 + (p.y or 0) * 5.3 + (p.z or 0) * 7.7 + (p.w or 0) + (p.h or 0) * 2 + (p.d or 0) * 4 + i % 97) % 1e9
	end
	return sum
end
local makeLevel: (number) -> { Piece }
-- (Studio walk, 2026-12-20: under Roblox's real lighting the deeper levels' floors read near black
-- and the torches lit only a small patch, while the Bone Halls looked right. Their lights shine
-- stronger and further, the Bone Halls' untouched.)
Catacombs.LIGHT_BOOST = { 1, 1.5, 1.3, 1.6 }
Catacombs.STONE_FLOOR = { 0, 0.28, 0.3, 0.3 }
-- What a phone must still get. Phones leave out `fine` pieces; these hold other pieces up or
-- finish their shape, and without them things floated or read as unfinished (audit 2026-12-21:
-- braziers with no legs, tables and benches with none, banners on no rod, manacles on no staple,
-- grates with no bars, mourners with no hands, chandeliers with no cups).
local PHONE_KEEPS = {
	GrateBar = true, Staple = true, Cuff = true, BannerRod = true, BannerHook = true,
	BrazierLeg = true, BrazierFoot = true, BrazierRim = true, BenchLeg = true, TableLeg = true,
	RackLeg = true, RackFoot = true, Axle = true, ChandSpoke = true, ChandCup = true, ChandHub = true,
	LanternBar = true, LanternRing = true, Hands = true, Sleeve = true, RobeFoot = true,
	WalkPost = true, CratePost = true, BarrelLid = true, Handle = true, Cross = true,
	PivotCheek = true, ArmBand = true, PillarBase = true, PlinthCap = true, Capital = true,
	SpireFoot = true, BridgeUnder = true, CageCap = true, HatchBand = true, Rope = true,
}
-- One pass over a level's pieces: keep the pieces above on phones, and make every flame that
-- particles draw (fx "flame") clear, a small white-hot heart in its place: a solid neon egg read as
-- a yellow blob (Kegan, 2026-12-21), the particles are the fire.
local function finishPieces(out: { Piece })
	local hearts = {}
	for _, p in out do
		local q = p :: any
		if PHONE_KEEPS[q.n] then
			q.fine = nil
		end
		if q.fx == "flame" and q.s == "Egg" and (q.t or 0) < 1 then
			q.t = 1
			q.m = "SmoothPlastic"
			table.insert(hearts, { n = "FlameHeart", s = "Egg", x = q.x, y = q.y - q.h * 0.2, z = q.z, w = q.w * 0.26, h = q.h * 0.32, d = q.d * 0.26, c = "#ff9a3a", m = "Neon", t = 0.45, r = q.r, fine = q.fine, tag = q.tag, cut = q.cut })
		end
	end
	for _, h in hearts do
		table.insert(out, h :: any)
	end
end
Catacombs.finishPieces = finishPieces

local function boostLights(level: number, out: { Piece })
	local k = Catacombs.LIGHT_BOOST[level] or 1
	if k == 1 then
		-- The Bone Halls: their 100-odd torches each at full reach stacked up into a flat, blown-
		-- out orange over every wall at computer detail (Studio walk 2026-12-21): softer and
		-- shorter, so each torch makes its own pool of light.
		for _, p in out do
			local l = (p :: any).light
			if l and l.flicker and l.range <= 30 then
				l.range = math.min(l.range, 18)
				l.brightness = math.min(l.brightness, 1.05)
			end
		end
		return
	end
	-- (Re-check, 2026-12-20: the light alone changed nothing, because the stone down here was
	-- coloured almost black (the Inferno's basalt about RGB 26-58), and black stays black under
	-- any light. Dark stone is lifted to a floor of brightness, keeping its hue; glowing things and
	-- the water stay as they are. The water and puddles stop being Glass, which mirrored the sky.)
	local floor = Catacombs.STONE_FLOOR[level] or 0
	for _, p in out do
		local q = p :: any
		if q.n == "Water" or q.n == "Puddle" then
			if q.m == "Glass" then
				q.m = "SmoothPlastic"
			end
		elseif q.m ~= "Neon" and (q.t or 0) < 0.9 and type(q.c) == "string" and #q.c == 7 then
			local r, g, b = tonumber(q.c:sub(2, 3), 16), tonumber(q.c:sub(4, 5), 16), tonumber(q.c:sub(6, 7), 16)
			if r and g and b then
				local lum = (0.2126 * r + 0.7152 * g + 0.0722 * b) / 255
				if lum < floor then
					local k = math.min(3, floor / math.max(lum, 0.02))
					local function ch(v: number): number
						return math.clamp(math.round(v * k + (if v * k < 6 then 6 else 0)), 0, 255)
					end
					q.c = string.format("#%02x%02x%02x", ch(r), ch(g), ch(b))
				end
			end
		end
	end
	for _, p in out do
		local q = p :: any
		-- (Audit 2026-12-20: Basalt and Cobblestone carry a near-black texture of their own, so
		-- the lifted colours still rendered black while plain pieces beside them lit fine.)
		if q.m == "Basalt" then
			q.m = "Rock"
		elseif q.m == "Cobblestone" then
			q.m = "Pavement"
		end
		if q.n == "Water" then
			q.c = "#24443d"
		end
	end
	for _, p in out do
		local l = (p :: any).light
		if l and not l.surface then
			if (l.flicker and l.range <= 30) or (p :: any).fx == "jet" or (p :: any).fx == "flame" then
				-- Fire (torches, candles, braziers): a warm pool close by, not a floodlight. Boosted,
				-- seven torches down a stair stacked on the player and washed skin out to flat
				-- yellow (Studio check, 2026-12-21: at about 1 bright and 14-16 reach skin read
				-- naturally lit, the stairs still clear). The rooms' own fill lights and the lava's big
				-- glows keep the boost.
				(p :: any).light = { colour = l.colour, range = math.min(l.range, 16), brightness = math.min(l.brightness, 1.1), flicker = true }
			else
				(p :: any).light = { colour = l.colour, range = math.min(60, l.range * (1 + (k - 1) * 0.5)), brightness = l.brightness * k, flicker = l.flicker }
			end
		end
	end
end
Catacombs.boostLights = boostLights

-- Walls of the level's fog colour round its whole footprint (always built, being big): past the
-- streamed chunks a long corridor showed the sky at its far end (audit, 2026-12-20).
Catacombs.FOG_COLOURS = { "#17120c", "#0e1a17", "#15110d", "#22100a" }
local function fogWalls(level: number, out: { Piece })
	local x0, x1, z0, z1 = math.huge, -math.huge, math.huge, -math.huge
	for _, p in out do
		if p.solid then
			x0, x1 = math.min(x0, p.x), math.max(x1, p.x)
			z0, z1 = math.min(z0, p.z), math.max(z1, p.z)
		end
	end
	if x0 > x1 then
		return
	end
	local L = LEVELS[level]
	local top = if level == 4 then 70 else 36
	-- (Down to 25 under the floor: from a long corridor a strip of sky showed under the far wall.)
	local y, h = L.y - 25 + (top + 25) / 2, top + 25
	local m = 40
	x0, x1, z0, z1 = x0 - m, x1 + m, z0 - m, z1 + m
	local cx, cz, w, d = (x0 + x1) / 2, (z0 + z1) / 2, x1 - x0, z1 - z0
	local f = frame(0, 0, 0, 0)
	local c = Catacombs.FOG_COLOURS[level]
	put(out, f, "FogWall", "Block", cx, y, z0, w, h, 2, c, "SmoothPlastic", {})
	put(out, f, "FogWall", "Block", cx, y, z1, w, h, 2, c, "SmoothPlastic", {})
	put(out, f, "FogWall", "Block", x0, y, cz, 2, h, d, c, "SmoothPlastic", {})
	put(out, f, "FogWall", "Block", x1, y, cz, 2, h, d, c, "SmoothPlastic", {})
end

function Catacombs.pieces(level: number): { Piece }
	local got = CACHE[level]
	if got then
		return got
	end
	local out: { Piece }
	local keep = lists(level)
	local sizes = before[level]
	if sizes then
		-- Made again: the lists as they were for its first build, then back as they are.
		local tails = {}
		for i, l in keep do
			local tail = {}
			for k = sizes[i] + 1, #l do
				table.insert(tail, l[k])
			end
			tails[i] = tail
			for k = #l, sizes[i] + 1, -1 do
				l[k] = nil
			end
		end
		out = makeLevel(level)
		finishPieces(out)
		boostLights(level, out)
		fogWalls(level, out)
		for i, l in keep do
			for k = #l, sizes[i] + 1, -1 do
				l[k] = nil
			end
			for _, v in tails[i] do
				table.insert(l, v)
			end
		end
	else
		local at = {}
		for i, l in keep do
			at[i] = #l
		end
		before[level] = at
		out = makeLevel(level)
		finishPieces(out)
		boostLights(level, out)
		fogWalls(level, out)
		Catacombs.PRINTS[level] = Catacombs.print(out)
	end
	CACHE[level] = out
	return out
end
function makeLevel(level: number): { Piece }
	local out: { Piece }
	if level == 1 then
		out = {}
		for i = 0, N1 - 1 do
			for j = 0, N1 - 1 do
				for _, p in Catacombs.cell1Pieces(i, j) do
					table.insert(out, p)
				end
			end
		end
		for _, p in level1Extras() do
			table.insert(out, p)
		end
	elseif level == 2 then
		out = level2()
	elseif level == 3 then
		out = level3()
	else
		out = level4()
	end
	return out
end

-- Pieces bucketed by chunk ("cx,cz" -> pieces): the client builds the chunks near the player.
local CHUNKS: { [number]: { [string]: { Piece } } } = {}
function Catacombs.chunks(level: number): { [string]: { Piece } }
	local got = CHUNKS[level]
	if got then
		return got
	end
	local out: { [string]: { Piece } } = {}
	local C = Catacombs.CHUNK
	for _, p in Catacombs.pieces(level) do
		-- (A big piece goes in the chunk of its middle; the client builds a margin round itself.)
		local k = `{math.floor(p.x / C)},{math.floor(p.z / C)}`
		out[k] = out[k] or {}
		table.insert(out[k], p)
	end
	CHUNKS[level] = out
	return out
end

-- Pieces too big for one chunk (walls of big rooms, the lava, the cavern): built with the level
-- whatever the player's chunk, so a far wall never pops in.
function Catacombs.isBig(p: Piece): boolean
	return math.max(p.w, p.d) > Catacombs.CHUNK * 1.5
end

-- Lets a level's pieces go (it's made again when next asked for: Catacombs.pieces).
function Catacombs.release(level: number)
	CACHE[level] = nil
	CHUNKS[level] = nil
end

-- Make sure the levels' lists (hops, levers, spikes, jets, swings, spots) exist; their pieces
-- wait till someone goes down.
-- (Worked out when the game is published: shared/Baked.)
do
	local all = { ROOMS, SWINGS, Catacombs.DROPS, Catacombs.LEVERS, Catacombs.SPIKES, Catacombs.SPIKE_BEDS, Catacombs.JETS, Catacombs.GUARD.path }
	local made = false
	local got = Baked.get("catacombs", function(): any
		made = true
		local had = table.clone(Catacombs :: any)
		for k = 1, 4 do
			Catacombs.pieces(k)
			Catacombs.release(k)
		end
		-- (And what building them sets: L1_ARRIVE, L2_CHECKS, CHASE and the like.)
		local set = {}
		for k, v in Catacombs :: any do
			if had[k] ~= v then
				set[k] = v
			end
		end
		return { lists = all, hops = HOPS, before = before, prints = Catacombs.PRINTS, shafts = Catacombs.SHAFTS, set = set }
	end)
	if not made then
		for i, l in all do
			table.clear(l :: any)
			table.move(got.lists[i], 1, #got.lists[i], 1, l :: any)
		end
		for k = 1, 4 do
			HOPS[k], before[k] = got.hops[k], got.before[k]
			Catacombs.PRINTS[k], Catacombs.SHAFTS[k] = got.prints[k], got.shafts[k]
		end
		for k, v in got.set do
			(Catacombs :: any)[k] = v
		end
	end
end

-- ---------------------------------------------------------------------------------------------
-- Traps: everything that can catch you, as plain shapes over time (client/Catacombs checks the
-- player against them; the tests run them).
--
-- A hazard: { kind, level, id?, x, y, z (world), r (radius) or w/h/d (box), active (true now?) }.
-- kinds: "pit"/"water"/"lava" (below a line: y is the line, box flat), "spikes", "fire" (a box,
-- on when active), "swing" (a ball moving on an arc), "guard" (a ball on a patrol).

export type Hazard = { kind: string, level: number, id: string?, x: number, y: number, z: number, w: number?, h: number?, d: number?, r: number?, active: boolean }

-- A spike strip is up at t (seconds on the server's clock)?
function Catacombs.spikeUp(sp: { phase: number }, t: number): boolean
	return (t + sp.phase) % Catacombs.SPIKE_CYCLE < Catacombs.SPIKE_UP
end
-- How far up a strip's spikes are (0 down .. 1 up), easing in and out (client/Catacombs draws it).
function Catacombs.spikeLift(sp: { phase: number }, t: number): number
	local c = (t + sp.phase) % Catacombs.SPIKE_CYCLE
	local up = Catacombs.SPIKE_UP
	if c < 0.12 then
		return c / 0.12
	elseif c < up then
		return 1
	elseif c < up + 0.4 then
		return 1 - (c - up) / 0.4
	end
	return 0
end
-- A flame jet is burning at t? (And how big, 0..1, for the flame.)
function Catacombs.jetOn(j: { phase: number }, t: number): boolean
	return (t + j.phase) % Catacombs.JET_CYCLE < Catacombs.JET_ON
end
function Catacombs.jetSize(j: { phase: number }, t: number): number
	local c = (t + j.phase) % Catacombs.JET_CYCLE
	local on = Catacombs.JET_ON
	if c < on then
		return math.min(1, c / 0.15)
	elseif c < on + 0.25 then
		return 1 - (c - on) / 0.25
	end
	-- (A warning flicker in the half second before it fires.)
	if c > Catacombs.JET_CYCLE - 0.5 then
		return 0.12
	end
	return 0
end
-- A swinging coffin's angle (about the x axis through its pivot) at t.
function Catacombs.swingAngle(sw: { amp: number, period: number, phase: number }, t: number): number
	return sw.amp * math.sin(2 * math.pi * t / sw.period + sw.phase)
end
-- Where its coffin's middle is at t.
function Catacombs.swingAt(sw: { x: number, y: number, z: number, len: number, amp: number, period: number, phase: number }, t: number): (number, number, number)
	local a = Catacombs.swingAngle(sw, t)
	-- (The coffin hangs len - 0.4 below the pivot.)
	local r = sw.len - 0.4
	return sw.x, sw.y - r * math.cos(a), sw.z - r * math.sin(a)
end
-- The guard on his round at t: where he is and which way he faces (world yaw, Roblox's: 0 looks
-- along -z).
function Catacombs.guardAt(t: number): (number, number, number)
	local path = Catacombs.GUARD.path
	local legs = {}
	local total = 0
	for k = 1, #path do
		local a, b = path[k], path[k % #path + 1]
		local len = math.sqrt((b[1] - a[1]) ^ 2 + (b[2] - a[2]) ^ 2)
		table.insert(legs, len)
		total += len
	end
	local s = (t * Catacombs.GUARD.speed) % total
	for k = 1, #path do
		if s <= legs[k] then
			local a, b = path[k], path[k % #path + 1]
			local q = s / legs[k]
			local dx, dz = b[1] - a[1], b[2] - a[2]
			return a[1] + dx * q, a[2] + dz * q, math.atan2(-dx, -dz)
		end
		s -= legs[k]
	end
	return path[1][1], path[1][2], 0
end

-- What catches a player whose feet are at (x, y, z) at time t, if anything: "fell", "water",
-- "swing", "spikes", "fire", "guard", "lava". (client/Catacombs fades them back to a checkpoint.)
function Catacombs.caught(x: number, y: number, z: number, t: number, prefer: number?): string?
	local level = Catacombs.levelAt(x, y + 3, z, prefer) or prefer
	if not level then
		return nil
	end
	local L = LEVELS[level]
	local up = y - L.y
	-- (Fallen out through the bottom of any level, somehow: back to the checkpoint.)
	if up < L.bottom + 2 then
		return "fell"
	end
	if level == 1 then
		return if up < -4 then "fell" else nil
	elseif level == 2 then
		if up < WATER2 then
			return "water"
		end
		for _, sw in SWINGS do
			if sw.level then
				continue
			end
			local cx, cy, cz = Catacombs.swingAt(sw, t)
			-- (The coffin: about 3 across the walkway, 1.4 tall, 7 long; the player's middle 3 up.)
			if math.abs(x - cx) < 4.2 and math.abs(z - cz) < 2.6 and math.abs(y + 2.5 - cy) < 3.4 then
				return "swing"
			end
		end
		return nil
	elseif level == 3 then
		for _, sw in SWINGS do
			if sw.level == 3 then
				local cx, cy, cz = Catacombs.swingAt(sw, t)
				-- (The blade: thin across the passage's length, 4.8 along its sweep.)
				if math.abs(x - cx) < 1.6 and math.abs(z - cz) < 3.2 and math.abs(y + 2.5 - cy) < 3.2 then
					return "blade"
				end
			end
		end
		for _, b in Catacombs.SPIKE_BEDS do
			-- (Feet anywhere over a bed, a little past its edge for the body's width.)
			if x > b.x0 - 0.5 and x < b.x1 + 0.5 and z > b.z0 - 0.8 and z < b.z1 + 0.8 and y - b.y < 2.5 then
				return "spikes"
			end
		end
		for _, sp in Catacombs.SPIKES do
			if math.abs(x - sp.x) < sp.w / 2 and math.abs(z - sp.z) < sp.d / 2 + 0.3 and up < 2.5 and Catacombs.spikeUp(sp, t) then
				return "spikes"
			end
		end
		for _, j in Catacombs.JETS do
			if j.level == 3 and math.abs(x - j.x) < 2.4 and math.abs(z - j.z) < 7 and up < 9 and Catacombs.jetOn(j, t) then
				return "fire"
			end
		end
		local gx, gz, gyaw = Catacombs.guardAt(t)
		local dx, dz = x - gx, z - gz
		local d = math.sqrt(dx * dx + dz * dz)
		if d < 2.5 then
			return "guard"
		end
		if d < Catacombs.GUARD.see then
			-- In front of him (his look: (-sin yaw, -cos yaw)).
			local fx, fz = -math.sin(gyaw), -math.cos(gyaw)
			if (dx * fx + dz * fz) / d > math.cos(Catacombs.GUARD.cone) then
				return "guard"
			end
		end
		return nil
	else
		if up < LAVA4 then
			return "lava"
		end
		for _, d in Catacombs.DROPS do
			if (x - d.x) ^ 2 + (z - d.z) ^ 2 < Catacombs.DROP_R ^ 2 and y < d.y + 6 and Catacombs.dropHits(d, t) then
				return "rock"
			end
		end
		for _, j in Catacombs.JETS do
			if j.level == 4 and (x - j.x) ^ 2 + (z - j.z) ^ 2 < 2.2 * 2.2 and y > j.y - 1 and y < j.y + 10 and Catacombs.jetOn(j, t) then
				return "fire"
			end
		end
		return nil
	end
end

-- What each catch says (client/Catacombs' toast).
Catacombs.CAUGHT = {
	fell = "The floor gave way! ☠",
	water = "The water dragged you under! ☠",
	swing = "Knocked off by a swinging coffin! ☠",
	spikes = "Spikes! ☠",
	fire = "Burnt! ☠",
	guard = "The guard caught you! ☠",
	lava = "Into the lava! ☠",
	blade = "Cut down by a swinging blade! ☠",
	rock = "Crushed by a falling rock! ☠",
	chase = "The fire caught up with you! ☠",
}

-- Each level's checkpoints in order (spots to stand by), and where each brings you back.
function Catacombs.checks(level: number): { Spot }
	return if level == 1 then Catacombs.L1_CHECKS elseif level == 2 then Catacombs.L2_CHECKS elseif level == 3 then Catacombs.L3_CHECKS else Catacombs.L4_CHECKS
end

return Catacombs
