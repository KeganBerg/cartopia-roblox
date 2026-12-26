--!strict
-- The Sundown Badlands' three everyday Side Quests (step 4 of the desert plan, Kegan's approved
-- list): where their givers stand and where each step is, and Gulch City's windmill well, which the
-- second one fills its barrels at. shared/SideQuests makes the quests from these, shared/QuestProps
-- draws their people and things, client/DesertQuests the bone finder and the hiker's signal.
--
-- - Fossil Dig: Dr. Flint at the Bone Ridge dig. Four of the skeleton's bones are out in the
--   badlands; a bone finder beeps quicker the nearer you are. Walk to the spot and hold E to dig.
-- - Water for the Spur: Cookie Bea, the Rusty Spur's cook. Fill the barrels at Gulch City's windmill
--   well, then race them back before the lunch rush (a timed run).
-- - Lost in the Canyon: Ranger Reyes at Last Chance Gas. After dark a hiker flashes their light up out of
--   Rattlesnake Canyon; drive them back to the Starlite Motor Inn.
--
-- Plain arithmetic, so the tests can check every spot. The windmill is a spot as client/Farmland
-- draws them (pieces in a frame at x, y, z turned yaw, each piece's y its middle; y includes SINK).

local function shared(name: string): any
	local env = getfenv(1) :: any
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end

local Desert = shared("Desert")
local Landscape = shared("Landscape")
local Kit = shared("IslandKit")
local Town = shared("DesertTown")

local DesertQuests = {}

type Piece = { [string]: any }
type Spot = { [string]: any }
export type Stand = { x: number, y: number, z: number }
-- A giver: where they stand and their frame (o: away from the way they face; a: across it), as
-- shared/QuestProps turns givers to -o.
export type Giver = Stand & { ax: number, az: number, ox: number, oz: number }

local HALF_PI = math.pi / 2
local SINK = 0.6
local FLOOR = Desert.JUNCTION.y + 0.6 -- Cactus Junction's shop floors and boardwalk
local box, post, span, rod = Kit.box, Kit.post, Kit.span, Kit.rod

local function stand(u: number, v: number, y: number?): Stand
	local x, z = Desert.toWorld(u, v)
	return { x = x, y = y or Desert.sample(x, z).h, z = z }
end
DesertQuests.stand = stand

-- A giver at (u, v) facing (fu, fv), all in the desert's frame.
local function giverAt(u: number, v: number, fu: number, fv: number, y: number?): Giver
	local s = stand(u, v, y)
	local fx, fz = Desert.toWorld(fu, fv)
	local l = math.sqrt(fx * fx + fz * fz)
	fx, fz = fx / l, fz / l
	return { x = s.x, y = s.y, z = s.z, ax = -fz, az = fx, ox = -fx, oz = -fz }
end

-- ---- Fossil Dig ---------------------------------------------------------------------------------

-- Where the four bones are buried, (u, v), each with nothing standing round it, and what Dr. Flint
-- calls each.
DesertQuests.BONES = {
	{ u = -880, v = 10800, name = "tail bone", where = "beside the railway, past the salt flats", short = "By the railway, past the salt flats" },
	{ u = 1010, v = 9700, name = "claw", where = "at the foot of Eagle Mesa, on the side facing Cactus Junction", short = "At the foot of Eagle Mesa" },
	{ u = 420, v = 11080, name = "horn", where = "by the tracks near the Coyote Trestle", short = "Near the Coyote Trestle" },
	{ u = -560, v = 11960, name = "giant tooth", where = "out in the Dune Sea, beyond the hoodoos and the sun dial", short = "Out in the Dune Sea" },
}
-- The finder: silent past FAR studs, a slow beep there, quickest at NEAR.
DesertQuests.FINDER = { far = 340, near = 8 }
DesertQuests.DIG_REACH = 11 -- how close (studs) you dig from
-- The saved key of a bone dug up (server/SideQuests' quest state), and its step's flag.
function DesertQuests.dugKey(k: number): string
	return `fossils.dug{k}`
end

-- How strong the finder's signal is at `d` studs from the bone: 0 (nothing) to 1 (right on it).
function DesertQuests.signal(d: number): number
	local F = DesertQuests.FINDER
	local k = math.clamp((F.far - d) / (F.far - F.near), 0, 1)
	return k * k * (0.35 + 0.65 * k)
end
-- Seconds from one beep to the next at a signal (nil: silent).
function DesertQuests.beepEvery(signal: number): number?
	if signal <= 0 then
		return nil
	end
	return 1.7 - 1.45 * math.sqrt(signal)
end

function DesertQuests.fossils(): { giver: Giver, bones: { Stand } }
	local G = Desert.PADS.dig
	local bones = {}
	for _, b in DesertQuests.BONES do
		table.insert(bones, stand(b.u, b.v))
	end
	-- (Beside the dig's sign, facing the Salt Road's end where you drive up.)
	local salt = Landscape.DESERT_ROADS.salt
	local su, sv = Desert.frame(salt[#salt][1], salt[#salt][2])
	local fu, fv = su - G.u, sv - G.v
	local l = math.sqrt(fu * fu + fv * fv)
	fu, fv = fu / l, fv / l
	local out, along = 13.5, 10
	return { giver = giverAt(G.u + fu * out - fv * along, G.v + fv * out + fu * along, fu, fv), bones = bones }
end

-- The dig's own frame (shared/DesertPlaces "dig": +z toward the Salt Road's end), for the bones
-- laid back in its skeleton.
function DesertQuests.digFrame(): (number, number, number, number)
	local G = Desert.PADS.dig
	local salt = Landscape.DESERT_ROADS.salt
	local x, z = Desert.toWorld(G.u, G.v)
	return x, Desert.PAD_Y, z, math.atan2(salt[#salt][1] - x, salt[#salt][2] - z)
end

-- ---- Water for the Spur -------------------------------------------------------------------------

-- The windmill well at Gulch City's far end, on the town's level pad, its front to the Gulch Road.
DesertQuests.WELL = { u = 808, v = 10544 }
-- The road's middle nearest the well, and the way from it to the well.
local function wellFrame(): (number, number, number, number, number)
	local wx, wz = Desert.toWorld(DesertQuests.WELL.u, DesertQuests.WELL.v)
	local road = Landscape.DESERT_ROADS.gulch
	local best, bi = math.huge, 1
	for i, p in road do
		local d = (p[1] - wx) ^ 2 + (p[2] - wz) ^ 2
		if d < best then
			best, bi = d, i
		end
	end
	local dx, dz = wx - road[bi][1], wz - road[bi][2]
	local l = math.sqrt(dx * dx + dz * dz)
	return wx, wz, dx / l, dz / l, bi
end

function DesertQuests.water(): any -- { giver, well, spur: where to stand, time: the run's seconds, length: its road, wellSide, side: the barrels' places }
	local wx, wz, dx, dz, bi = wellFrame()
	-- The barrels wait on the well's road side; you fill them pulled up beside the road.
	local well = { x = wx - dx * 15, y = Desert.PAD_Y, z = wz - dz * 15 }
	-- Bea on the boardwalk by the Rusty Spur's door; the drop is in front, where you park.
	local S = Town.SHOPS[1]
	local giver = giverAt(S.u + 5, S.v - 5, 1, 0, FLOOR)
	local spur = stand(S.u + 22, S.v)
	-- The barrels: beside the well's slab, out of the way of the car; then by the diner's window.
	local wellSide = { x = wx - dx * 9.5 + dz * 4, z = wz - dz * 9.5 - dx * 4 }
	local side = stand(S.u + 3.2, S.v - 14.2, FLOOR)
	local sx, sz = Desert.toWorld(1, 0)
	-- The run's time: the road's way from the well to the diner at a brisk drive, rounded up to 5 s
	-- (as Mango Key's Coconut Run).
	local road = Landscape.DESERT_ROADS.gulch
	local len = 0
	for i = 2, bi do
		len += math.sqrt((road[i][1] - road[i - 1][1]) ^ 2 + (road[i][2] - road[i - 1][2]) ^ 2)
	end
	len += math.sqrt((road[1][1] - spur.x) ^ 2 + (road[1][2] - spur.z) ^ 2)
	return { giver = giver, well = well, spur = spur, time = math.ceil((14 + len / 32) / 5) * 5, length = len, wellSide = wellSide, wellYaw = math.atan2(-dx, -dz), side = side, sideYaw = math.atan2(sx, sz) } :: any
end

-- ---- Lost in the Canyon -------------------------------------------------------------------------

-- How far up the hiker's beam reaches (the canyon's 40 deep), and how bright it is at time t: three
-- soft flashes, then a rest.
DesertQuests.SIGNAL_UP = 170
function DesertQuests.flash(t: number): number
	local s = t % 4.2
	if s >= 2.4 then
		return 0
	end
	local k = 0.5 - 0.5 * math.cos(s / 0.8 * math.pi * 2)
	return k * k * (3 - 2 * k)
end

function DesertQuests.hiker(): { giver: Giver, hiker: Stand, yaw: number, motel: Stand, home: Giver }
	-- In the canyon's second reach, off the rally's track, their back to the wall.
	local c = Desert.RATTLESNAKE
	local a, b = c[2], c[3]
	local du, dv = b[1] - a[1], b[2] - a[2]
	local l = math.sqrt(du * du + dv * dv)
	du, dv = du / l, dv / l
	local t, off = l * 0.42, 28
	local hiker = stand(a[1] + du * t + dv * off, a[2] + dv * t - du * off)
	local fx, fz = Desert.toWorld(-dv, du)
	-- Ranger Reyes on the mini mart's stoop, facing the pumps; the motel's drop is its car park, and
	-- the hiker waits by the rooms after.
	local G, M = Town.GAS, Town.MOTEL
	local giver = giverAt(G.u + 3, G.v - 5, 1, 0, FLOOR)
	local motel = stand(M.u0 - 22, (M.v0 + M.v1) / 2 + 10, Desert.JUNCTION.y + 0.2)
	local home = giverAt(M.u0 - 4, (M.v0 + M.v1) / 2 + 12, -1, 0, FLOOR)
	return { giver = giver, hiker = hiker, yaw = math.atan2(fx, fz), motel = motel, home = home }
end

-- ---- The windmill well ----------------------------------------------------------------------------

local STEEL, STEEL_DARK, RUST = "#9aa0a0", "#6f7472", "#9a5a38"
local WOOD, WOOD_DARK, WOOD_OLD = "#7a5d43", "#55402e", "#8d7b68"

-- An old farm windpump: a tapering lattice tower, a many-bladed fan and a tail vane up top, its
-- pump rod down to a stone well head, a round tank and a trough brimming with water, a hand pump, a
-- rack of barrels, a name board. (+z away from the road, -z out to it; y 0 the pad.)
local function wellPieces(): { Piece }
	local out: { Piece } = {}
	local H, FOOT, HEAD = 36, 5.2, 1.3 -- its height, half its foot's width, half its head's
	local DECK = 30
	local tz = 5 -- the tower stands this far back
	local function half(y: number): number
		return FOOT + (HEAD - FOOT) * y / H
	end
	for _, a in { -1, 1 } do
		for _, b in { -1, 1 } do
			box(out, "WellFooting", "Block", a * FOOT, 0.3, tz + b * FOOT, 2, 1.8, 2, "#b8a98f", "Concrete", { lod = "near", solid = true })
			span(out, "MillLeg", "Block", { a * FOOT, 0, tz + b * FOOT }, { a * HEAD, H, tz + b * HEAD }, 0.7, 0.7, STEEL, "Metal", { lod = "both", solid = true })
		end
	end
	-- Rings every storey, crossed braces between them.
	local rings = { 9, 18, 26, 29.6 }
	local below = 0.8
	for k, y in rings do
		local w, w0 = half(y), half(below)
		for _, s in { -1, 1 } do
			box(out, "MillRing", "Block", 0, y, tz + s * w, w * 2, 0.45, 0.45, STEEL_DARK, "Metal", { lod = "near" })
			box(out, "MillRing", "Block", s * w, y, tz, 0.45, 0.45, w * 2, STEEL_DARK, "Metal", { lod = "near" })
			for _, d in { -1, 1 } do
				span(out, "MillBrace", "Block", { -d * w0, below, tz + s * w0 }, { d * w, y, tz + s * w }, 0.25, 0.25, STEEL_DARK, "Metal", { lod = if k <= 2 then "near" else "fine" })
				span(out, "MillBrace", "Block", { s * w0, below, tz - d * w0 }, { s * w, y, tz + d * w }, 0.25, 0.25, STEEL_DARK, "Metal", { lod = "fine" })
			end
		end
		below = y
	end
	-- The platform under the head, with its rail, and the ladder up one side.
	-- (Climbable: an unseen truss up the ladder, a deck to stand on, a gap in its rail there.)
	box(out, "MillDeck", "Block", 0, DECK, tz, 7, 0.4, 7, WOOD, "WoodPlanks", { lod = "near", solid = true })
	for _, s in { -1, 1 } do
		box(out, "MillRail", "Block", 0, DECK + 2.8, tz + s * 3.4, 7, 0.2, 0.2, STEEL_DARK, "Metal", { lod = "fine" })
		box(out, "MillRail", "Block", 3.4, DECK + 2.8, tz + s * 2.4, 0.2, 0.2, 2, STEEL_DARK, "Metal", { lod = "fine" })
		post(out, "MillRailPost", 3.4, DECK + 0.2, tz + s * 1.4, 2.7, 0.2, STEEL_DARK, "Metal", { lod = "fine" })
		for _, b in { -1, 1 } do
			post(out, "MillRailPost", s * 3.4, DECK + 0.2, tz + b * 3.4, 2.7, 0.2, STEEL_DARK, "Metal", { lod = "fine" })
		end
	end
	box(out, "MillRail", "Block", -3.4, DECK + 2.8, tz, 0.2, 0.2, 7, STEEL_DARK, "Metal", { lod = "fine" })
	local TOP = DECK + 2.8
	local function ladderU(y: number): number
		return 6.6 + (4 - 6.6) * y / TOP
	end
	for k = 1, 20 do
		local y = k * 1.6
		box(out, "MillRung", "Block", ladderU(y), y, tz, 0.18, 0.18, 1.6, STEEL, "Metal", { lod = "fine" })
	end
	for _, e in { -0.85, 0.85 } do
		span(out, "MillLadder", "Block", { ladderU(0), 0, tz + e }, { ladderU(TOP), TOP, tz + e }, 0.2, 0.2, STEEL, "Metal", { lod = "near" })
	end
	box(out, "LadderTruss", "Truss", ladderU(TOP / 2), TOP / 2, tz, 2, 34, 2, WOOD, "Wood", { lod = "near", solid = true, t = 1, rz = math.atan2(2.6, TOP) })
	for _, y in { 9, 18, 26 } do
		for _, e in { -0.85, 0.85 } do
			rod(out, "LadderStay", { half(y), y, tz + e }, { ladderU(y), y, tz + e }, 0.18, STEEL_DARK, "Metal", { lod = "fine" })
		end
	end
	-- The head: gearbox, axle, the tail and its lettered vane behind.
	local hy = H + 1.4
	box(out, "MillHead", "Block", 0, hy, tz, 2, 2.4, 3.4, RUST, "Metal", { lod = "both" })
	box(out, "MillCap", "Block", 0, hy + 1.35, tz, 2.3, 0.3, 3.7, STEEL_DARK, "Metal", { lod = "near" })
	rod(out, "MillAxle", { 0, hy, tz - 1.4 }, { 0, hy, tz - 4.2 }, 0.8, STEEL_DARK, "Metal", { lod = "near" })
	rod(out, "MillTail", { 0, hy + 0.3, tz + 1.6 }, { 0, hy + 0.3, tz + 8.4 }, 0.4, STEEL_DARK, "Metal", { lod = "both" })
	for _, s in { -1, 1 } do
		box(out, "MillVane", "Block", s * 0.09, hy + 0.5, tz + 10.6, 7.4, 3.8, 0.14, "#b8412f", "Metal", { lod = if s > 0 then "both" else "near", ry = -s * HALF_PI, text = "GULCH CITY", tc = "#fff3d6", font = "LuckiestGuy", noFrame = true })
	end
	-- The fan: eighteen curved blades between two rims, turning in the desert wind.
	local fz, SPEED, N = tz - 4.1, 0.16, 18
	local function turning(n: string, s: string, rz: number, sy: number, w: number, h: number, d: number, c: string, dz: number, lod: string, ry: number?)
		table.insert(out, { n = n, s = s, u = 0, y = hy, v = fz + dz, w = w, h = h, d = d, rz = rz, su = 0, sy = sy, c = c, m = "Metal", lod = lod, spin = SPEED, ry = ry })
	end
	for k = 0, N - 1 do
		local rz = k / N * math.pi * 2
		turning("MillBlade", "Block", rz, 5.2, 1.25, 5, 0.12, if k % 6 == 0 then "#b8412f" elseif k % 2 == 0 then "#c3c8c6" else "#aeb4b2", if k % 2 == 0 then 0 else -0.14, "both")
		turning("MillRim", "Block", rz + math.pi / N, 7.35, 2.62, 0.22, 0.26, STEEL_DARK, 0.18, "near")
		if k % 2 == 0 then
			turning("MillRimInner", "Block", rz, 3, 2.16, 0.22, 0.26, STEEL_DARK, 0.18, "fine")
		end
	end
	for k = 0, 5 do
		turning("MillSpoke", "Block", k / 6 * math.pi * 2 + 0.17, 3.7, 0.22, 7.4, 0.22, STEEL_DARK, 0.3, "near")
	end
	box(out, "MillHub", "Cylinder", 0, hy, fz - 0.1, 0.7, 1.7, 1.7, RUST, "Metal", { lod = "both", ry = HALF_PI })
	-- The pump rod down the middle to the stone well head, its boards and the delivery pipe.
	rod(out, "PumpRod", { 0, 3.4, tz }, { 0, H, tz }, 0.3, STEEL, "Metal", { lod = "near" })
	post(out, "WellStone", 0, -0.6, tz, 2.8, 5, "#a08a72", "Cobblestone", { lod = "both", solid = true })
	post(out, "WellCope", 0, 2.1, tz, 0.4, 5.5, "#8a765f", "Slate", { lod = "near" })
	post(out, "WellLid", 0, 2.5, tz, 0.2, 4.6, WOOD_DARK, "WoodPlanks", { lod = "near" })
	post(out, "PumpBarrel", 0, 2.6, tz, 1.6, 0.9, STEEL_DARK, "Metal", { lod = "near" })
	rod(out, "WellPipe", { 0, 3.6, tz }, { -9.4, 3.6, tz }, 0.45, STEEL, "Metal", { lod = "near" })
	rod(out, "WellPipe", { -9.4, 3.7, tz }, { -9.4, 2.9, tz }, 0.45, STEEL, "Metal", { lod = "near" })
	-- The round steel tank it fills, water to the brim, and the stream running in.
	local ta = -11.5
	post(out, "StockTank", ta, -0.6, tz, 3.2, 9, STEEL, "CorrugatedPlate", { lod = "both", solid = true })
	post(out, "TankRim", ta, 2.4, tz, 0.3, 9.4, STEEL_DARK, "Metal", { lod = "near" })
	post(out, "TankWater", ta, 2.56, tz, 0.16, 8.8, "#4fa3bd", "Glass", { lod = "near", t = 0.1 })
	post(out, "TankStream", -9.4, 2.6, tz, 0.5, 0.3, "#bfe6f0", "Glass", { lod = "fine", t = 0.25 })
	post(out, "TankRipple", -9.4, 2.73, tz, 0.03, 1.8, "#d8f2f7", "SmoothPlastic", { lod = "fine", t = 0.45 })
	-- A wet patch and green reeds round its foot: the only green thing in the Gulch.
	for k = 0, 8 do
		local a = 2 + k * 0.42
		local ru, rv = ta + math.cos(a) * (4.9 + (k % 3) * 0.4), tz + math.sin(a) * (4.9 + (k % 3) * 0.4)
		for j = -1, 1 do
			span(out, "Reed", "Block", { ru + j * 0.2, -0.3, rv }, { ru + j * 0.55, 2 + (k % 3) * 0.5 + j * 0.3, rv + 0.2 * j }, 0.16, 0.3, if j == 0 then "#6f9a43" else "#87ad55", "Grass", { lod = "fine" })
		end
	end
	-- The hand pump over a trough on the road side, where you fill up.
	box(out, "FillSlab", "Block", 1, -0.1, -5, 13, 0.6, 5, "#a89c8a", "Concrete", { lod = "near", solid = true })
	for _, s in { -1, 1 } do
		box(out, "TroughSide", "Block", -1.4, 1.2, -5 + s * 1.05, 6.6, 1.8, 0.3, WOOD, "WoodPlanks", { lod = "near", solid = true })
		box(out, "TroughEnd", "Block", -1.4 + s * 3.2, 1.2, -5, 0.3, 1.8, 1.9, WOOD_DARK, "WoodPlanks", { lod = "near" })
		box(out, "TroughHoop", "Block", -1.4 + s * 1.7, 1.2, -5, 0.3, 1.9, 2.5, "#4a4542", "Metal", { lod = "fine" })
	end
	box(out, "TroughWater", "Block", -1.4, 1.75, -5, 6.2, 0.16, 1.8, "#4fa3bd", "Glass", { lod = "near", t = 0.1 })
	post(out, "HandPump", 3.4, 0.2, -5, 3.6, 0.9, "#b8412f", "Metal", { lod = "near", solid = true })
	post(out, "HandPumpCap", 3.4, 3.8, -5, 0.4, 1.2, "#8f2f22", "Metal", { lod = "near" })
	rod(out, "HandPumpSpout", { 3.1, 3.2, -5 }, { 1.6, 2.7, -5 }, 0.45, "#b8412f", "Metal", { lod = "near" })
	span(out, "HandPumpHandle", "Block", { 3.3, 4.3, -5 }, { 5.6, 3.1, -5 }, 0.25, 0.3, "#4a4542", "Metal", { lod = "near" })
	-- Barrels racked on their sides beside it, and two buckets.
	for _, r in { { 9.6, 1.6, 0 }, { 12.3, 1.6, 0 }, { 10.95, 3.75, 0 } } do
		box(out, "RackBarrel", "Cylinder", r[1], r[2], -3.6, 3.4, 2.5, 2.5, "#8a6544", "WoodPlanks", { lod = "near", ry = HALF_PI, solid = true })
		for _, hz in { -1.1, 1.1 } do
			box(out, "RackHoop", "Cylinder", r[1], r[2], -3.6 + hz, 0.2, 2.6, 2.6, "#4a4542", "Metal", { lod = "fine", ry = HALF_PI })
		end
	end
	for _, zz in { -4.8, -2.4 } do
		box(out, "BarrelRack", "Block", 10.95, 0.2, zz, 6.4, 0.5, 0.5, WOOD_DARK, "Wood", { lod = "near" })
	end
	for k, c in { "#8fa0a5", "#7a5a3a" } do
		post(out, "WellBucket", 5.4 + k * 1.5, 0.2, -3.7, 1.2, 1.1, c, "Metal", { lod = "fine" })
	end
	-- The name board on two posts at the roadside corner.
	for _, s in { -1, 1 } do
		post(out, "WellSignPost", -11 + s * 4.2, -0.8, -5.6, 7.2, 0.6, WOOD_DARK, "Wood", { lod = "near", solid = true })
	end
	box(out, "WellSign", "Block", -11, 5.2, -6.05, 9.6, 2.4, 0.35, WOOD_OLD, "Wood", { lod = "near", text = "WINDMILL WELL", tc = "#3b2416", font = "LuckiestGuy", frameEnds = false })
	return out
end

function DesertQuests.spots(_season: string?): { Spot }
	local wx, wz, dx, dz = wellFrame()
	return Kit.dressSpots({ { x = wx, y = Desert.PAD_Y + SINK, z = wz, yaw = math.atan2(dx, dz), kind = "windmill", make = wellPieces } })
end

return DesertQuests
